-- Optix DPS: the priority engine
-- A spec's rotation is an ordered list of rules. The first rule whose spell
-- you know, is ready, and whose condition holds is the suggestion. To show
-- what comes after it, the engine pretends you cast it (its DoT goes up, its
-- cooldown starts, time moves on by its cast time) and asks the list again.
--
-- A rule:
--   { id = "corruption", spell = "Corruption",
--     when = function(S) return S:Missing("Corruption", 1.5) end,
--     why = "Corruption is missing or about to fall off",
--     dot = true,              -- casting it puts the DoT on the target
--     channel = 6,             -- seconds it channels (for the look-ahead)
--     aoe = true / single = true,   -- only with 3+ enemies / only below that
--     apply = function(S) end, -- extra effects for the look-ahead
--     resource = true,         -- a mana spell (Life Tap): allowed when others can't be afforded
--   }
local ADDON, ns = ...
local DPS = ns.DPS
local State = DPS.State

local Engine = {}
DPS.Engine = Engine

local GCD = 1.5

---------------------------------------------------------------------------
-- Helpers the rules call as S:Method(...)
---------------------------------------------------------------------------
local H = {}
-- the DoT is missing or will be gone by the time this cast lands (plus a margin)
function H:Missing(name, margin)
	local r = self.dots[name]
	local castTime = State.CastTime(name)
	return not r or r <= castTime + (margin or 0)
end
function H:Has(name) return (self.dots[name] or 0) > 0 end
function H:Left(name) return self.dots[name] or 0 end
function H:Proc(name) return self.procs[name] and not self.flags["used:" .. name] end
function H:Talent(name)
	local T = DPS.Talents
	return T and T:Rank(name) or 0
end
function H:Option(key)
	local c = DPS.char.options
	local m = DPS:Module()
	if c[key] ~= nil then return c[key] end
	return m and m.optionDefaults and m.optionDefaults[key]
end
-- seconds the fight will probably last; unknown health counts as long enough
function H:WorthDoT(seconds)
	if DPS.db.skipDying and self.dying then return false end
	-- dies before the DoT does enough to beat a filler cast
	if self.ttk and not self.boss and self.ttk - (self.t or 0) < math.min(8, (seconds or 12) * 0.4) then return false end
	if self.hpPct and not self.boss and self.hpPct < 0.15 and (seconds or 12) > 9 then return false end
	return true
end
function H:AoE()
	return DPS.db.aoe ~= "off" and (self.enemies or 1) >= 3
end
Engine.Helpers = H
local Meta = { __index = H }

---------------------------------------------------------------------------
-- Evaluation
---------------------------------------------------------------------------
local function DotDuration(name)
	local B = DPS.Bars()
	local d = B and B.DotDuration and B:DotDuration(name)
	return d or 15
end

local function Ready(rule, S)
	local spell = rule.spell
	local at = S.now + S.t
	local sim = S.simCD and S.simCD[spell]
	if sim and sim > at + S.gcd + 0.1 then return false, "on cooldown" end
	local cd = State.Cooldown(spell, at)
	if cd > (S.gcd or 0) + 0.15 then return false, string.format("on cooldown (%.0fs)", cd) end
	return true
end

-- returns the rule to cast and a note per skipped rule (for /optixdps why)
function Engine:Pick(spec, S, notes)
	local disabled = DPS.char.disabled[S.specKey] or {}
	local aoe = S:AoE()
	for _, rule in ipairs(spec.rules) do
		local skip
		if disabled[rule.id] then skip = "turned off"
		elseif rule.aoe and not aoe then skip = "single target"
		elseif rule.single and aoe then skip = "3+ enemies"
		elseif rule.minLevel and S.level < rule.minLevel then skip = "level " .. rule.minLevel
		elseif not State.Known(rule.spell) then skip = "not learned"
		elseif rule.once and S.spent[rule.id] then skip = "already queued"
		elseif rule.needsTarget ~= false and not S.target and not rule.noTarget then skip = "no target"
		else
			local ok, why = Ready(rule, S)
			if not ok then skip = why
			elseif S.t == 0 and not rule.resource and State.NoMana(rule.spell) then
				skip = "not enough mana"
				S.needMana = true
			else
				local okW, yes = pcall(rule.when or function() return true end, S)
				if not okW then skip = "error: " .. tostring(yes)
				elseif not yes then skip = "not needed"
				else
					if notes then notes[#notes + 1] = { rule = rule, pick = true } end
					return rule
				end
			end
		end
		if notes then notes[#notes + 1] = { rule = rule, skip = skip } end
	end
end

local function Apply(rule, S)
	local spell = rule.spell
	S.spent[rule.id] = true
	local castTime = rule.channel or State.CastTime(spell)
	if S.t > 0 and rule.instantWhen and rule.instantWhen(S) then castTime = 0 end
	if rule.dot then S.dots[type(rule.dot) == "string" and rule.dot or spell] = DotDuration(type(rule.dot) == "string" and rule.dot or spell) end
	local len = State.cdLength[spell]
	if len then
		S.simCD = S.simCD or {}
		S.simCD[spell] = S.now + S.t + len
	end
	if rule.apply then pcall(rule.apply, S) end
	State.Advance(S, math.max(castTime, rule.offGCD and 0 or GCD))
end

-- up to three suggestions: { rule, rule, rule }
function Engine:Queue(n)
	local spec, key = DPS:Spec()
	if not spec then return {} end
	local S = State:Snapshot()
	S.specKey = key
	setmetatable(S, Meta)
	-- the queue starts after your current cast
	if S.castLeft > 0 then State.Advance(S, S.castLeft) end
	S.gcd = math.max(S.gcd or 0, 0)
	local out = {}
	local look = S
	for i = 1, n do
		local rule = self:Pick(spec, look)
		if not rule then break end
		out[i] = { rule = rule, spell = rule.spell, why = type(rule.why) == "function" and rule.why(look) or rule.why,
			outOfRange = i == 1 and S.target and not State.InRange(rule.spell) or false }
		if i < n then
			look = State.Copy(look)
			setmetatable(look, Meta)
			Apply(rule, look)
			look.gcd = 0
		end
	end
	self.lastState = S
	return out, S
end

-- /optixdps why
function Engine:Explain()
	local spec, key = DPS:Spec()
	if not spec then DPS:Print("no rotation for your class yet.") return end
	local S = State:Snapshot()
	S.specKey = key
	setmetatable(S, Meta)
	local notes = {}
	self:Pick(spec, S, notes)
	DPS:Print("%s rotation, %s:", spec.title, S.target and "your target" or "no target")
	for _, n in ipairs(notes) do
		if n.pick then
			print(string.format("  |cff4cf2bf> %s|r: %s", n.rule.spell, type(n.rule.why) == "function" and n.rule.why(S) or (n.rule.why or "")))
		else
			print(string.format("  |cff8a93a6%s: %s|r", n.rule.spell, n.skip or "?"))
		end
	end
	local dots = {}
	for k, v in pairs(S.dots) do dots[#dots + 1] = string.format("%s %.0fs", k, v) end
	print("  |cff8a93a6DoTs on target: " .. (#dots > 0 and table.concat(dots, ", ") or "none") ..
		string.format("; enemies in the fight: %d; shards: %d|r", S.enemies or 1, S.shards or 0))
	local function pct(v, src) return v and string.format("%d%%", math.floor(v * 100 + 0.5)) or ("unreadable (" .. (src or "hidden") .. ")") end
	print(string.format("  |cff8a93a6You: health %s, mana %s; survival %s%s|r", pct(S.myHpPct, S.myHpSource), pct(S.manaPct, S.manaSource),
		S.survival and "on" or "off", S.survival and "" or (S.healer and " (a healer is with you)" or (S.incomingHeal and " (a heal is coming in)" or ""))))
	if S.ttk then
		print(string.format("  |cff8a93a6Time to kill: about %.0fs (your damage %d per second%s)|r", S.ttk, math.floor((S.myDPS or 0) + 0.5), S.hpGuess and "; its health is estimated" or ""))
	else
		print("  |cff8a93a6Time to kill: unknown (Optix learns your damage per second after a few fights)|r")
	end
end

---------------------------------------------------------------------------
-- Update loop
---------------------------------------------------------------------------
local acc = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, el)
	acc = acc + el
	if acc < 0.1 then return end
	acc = 0
	if not DPS.active then return end
	Engine:Tick()
end)

function Engine:Tick()
	local db = DPS.db
	local B = DPS.Bars()
	if not db.enabled then
		if B and B.SetSuggestion then B:SetSuggestion(nil) end
		if DPS.Display then DPS.Display:Render(nil) end
		return
	end
	local ok, queue, S = pcall(self.Queue, self, math.max(1, math.min(3, db.boxQueue or 3)))
	if not ok then
		local err = queue
		queue = {}
		if not self.warned then self.warned = true; DPS:Print("rotation error: %s", tostring(err)) end
	end
	self.queue = queue
	local first = queue[1]
	if B and B.SetSuggestion then
		B:SetSuggestion((db.barGlow and first and S and (S.target or first.rule.noTarget)) and first.spell or nil)
	end
	if DPS.Display then DPS.Display:Render(queue, S) end
end
