-- Optix: learning your real damage
-- Spell tooltips give base numbers only. Optix learns how hard your spells
-- really hit (with your spell damage, talents, crits, and resists), so the
-- DoT forecast, and anything else that asks, can use your real numbers.
--
-- WoW Forever hides most numbers from addons in combat, so learning works
-- from what stays readable:
--  * Your own casts, and which of your DoTs landed (DoTs.lua).
--  * UNIT_COMBAT: every hit on a mob that has a unit (your target, focus, or
--    a nameplate) fires this event with its timing and spell school. Optix
--    matches those to your DoTs' tick rhythm to count your ticks. When the
--    amount is readable (often out of combat), each tick teaches its size.
--  * Blizzard's damage meter: after a fight, its total for each of your
--    spells is readable. Total / (ticks and casts counted) = your real
--    average, compared with the tooltip's to learn a multiplier.
--
-- What it stores (per spell name, in OptixBarsDB): a multiplier on the
-- tooltip's numbers and how many fights taught it. A new rank or new gear
-- keeps working, since the multiplier applies to the current tooltip.
local ADDON, root = ...
local ns = root.Bars
local IsSecret, Bool = ns.IsSecret, ns.Bool
local floor, abs, max, min = math.floor, math.abs, math.max, math.min
local format = string.format

local L = {}
ns.Learn = L
root.Learn = L   -- usable from anywhere in Optix: root.Learn:Scale("Corruption")

local TICK_WINDOW = 0.45          -- seconds either side of an expected tick
local MIN_SCALE, MAX_SCALE = 0.4, 4
local BLEND = 0.35                -- weight of each new fight's result
local METER_TRIES, METER_WAIT = 20, 0.5

-- spell school number (as used by GetSpellBonusDamage) -> UNIT_COMBAT school mask
local MASK = { [1] = 1, [2] = 2, [3] = 4, [4] = 8, [5] = 16, [6] = 32, [7] = 64 }

local function DB()
	local g = ns.db and ns.db.global
	if not g then return nil end
	g.learn = g.learn or {}
	return g.learn
end

-- multiplier on the tooltip for a spell, and how many samples taught it
function L:Scale(name)
	local db = DB()
	local e = db and db[name]
	if e and e.s and (e.n or 0) >= 1 then return e.s, e.n end
end

-- your real average hit for a spell's upfront damage (nil until learned)
function L:Hit(name)
	local s = self:Scale(name)
	if not s then return nil end
	local id = ns.SpellIDByName(name)
	local base = ns.ParseDirect(id and ns.SpellDescription(id))
	return base and base * s or nil
end

local function Teach(name, sample, weight)
	if not sample or sample ~= sample or sample < MIN_SCALE or sample > MAX_SCALE then return false end
	local db = DB()
	if not db then return false end
	local e = db[name] or { n = 0 }
	if e.s then
		local w = BLEND * (weight or 1)
		e.s = e.s * (1 - w) + sample * w
	else
		e.s = sample
	end
	e.n = (e.n or 0) + 1
	db[name] = e
	return true
end
L.Teach = Teach

---------------------------------------------------------------------------
-- This fight's tally
---------------------------------------------------------------------------
-- tally[name] = { expected = tooltip damage of everything counted, ticks, casts }
local tally = {}
local CheckTicked   -- defined below
local active = {}   -- [key] = { [name] = { start, interval, ticks = {}, dur, descTick, amp } }

local function Ampl(key)
	if not key then return 1 end
	local exp = ns.coeOn and ns.coeOn[key]
	if exp and exp > GetTime() then
		local id = ns.SpellIDByName("Curse of the Elements")
		local d = id and ns.SpellDescription(id)
		local pct = d and d:match("[Mm]agic damage taken by (%d+)%%")
		return 1 + (pct and tonumber(pct) / 100 or 0.04)
	end
	return 1
end

local function T(name)
	local t = tally[name]
	if not t then t = { expected = 0, ticks = 0, casts = 0 }; tally[name] = t end
	return t
end

-- Agony is back-loaded: the tick's share of an even tick
local function TickFactor(name, k, total)
	if not name:find("Agony") then return 1 end
	local third = total / 3
	if k <= third then return 0.5 elseif k <= 2 * third then return 1 end
	return 1.5
end

-- a DoT of yours landed (DoTs.lua confirmed it)
function L:OnDotLanded(p)
	local raw, dur, direct = ns:DotRaw(p.name)
	local every = ns.DotInterval[p.name]
	if not (raw and dur and every) then return end
	local amp = Ampl(p.key)
	local n = max(1, floor(dur / every + 0.5))
	active[p.key] = active[p.key] or {}
	local d = { start = p.t, interval = every, ticks = {}, total = n, descTick = raw / n, amp = amp,
		school = ns.DotSchool[p.name], exp = p.exp }
	active[p.key][p.name] = d
	if not p.refresh then
		C_Timer.After(every * 2 + 0.6, function() CheckTicked(p.key, p.name, d) end)
	end
	if direct and direct > 0 then
		local t = T(p.name)
		t.casts = t.casts + 1
		t.expected = t.expected + direct * amp
	end
end

-- a DoT that turned out not to land
function L:Forget(p)
	local dots = active[p.key]
	local d = dots and dots[p.name]
	if d and d.start == p.t then dots[p.name] = nil end
end

function ns.DotSchoolMask(name)
	return MASK[ns.DotSchool[name] or 6]
end

-- A DoT that never ticks was resisted or the mob is immune: once hits on that
-- mob are reaching Optix and two of its ticks have gone missing, drop it.
local seenHits = {}   -- [key] = time of the last UNIT_COMBAT hit on that mob
function CheckTicked(key, name, d)
	local dots = active[key]
	if not dots or dots[name] ~= d then return end
	if next(d.ticks) then return end
	local last = seenHits[key]
	if not last or last < d.start + d.interval then return end   -- can't see hits on it
	local times = ns.dotTimes[key]
	if times and times[name] == d.exp then
		times[name] = nil
		ns:UpdateDots()
	end
	dots[name] = nil
end

-- any spell you cast: direct-damage spells are tallied for learning too
function L:OnCast(name, spellID)
	if ns.dotSet and ns.dotSet[name] then return end   -- DoTs are tallied when they land
	if not (InCombatLockdown() or Bool(UnitAffectingCombat, "player")) then return end
	local id = (spellID and not IsSecret(spellID)) and spellID or ns.SpellIDByName(name)
	local base = ns.ParseDirect(id and ns.SpellDescription(id))
	if not base then return end
	local t = T(name)
	t.casts = t.casts + 1
	t.expected = t.expected + base * Ampl(ns.DotTargetKey())
end

---------------------------------------------------------------------------
-- Counting ticks from UNIT_COMBAT
---------------------------------------------------------------------------
local function UnitKey(unit)
	if ns.UnitDotKey then return ns.UnitDotKey(unit) end
	if Bool(UnitIsUnit, unit, "target") then return ns.DotTargetKey() end
	return Bool(UnitGUID, unit)
end

local AVOIDED = { MISS = true, RESIST = true, IMMUNE = true, DODGE = true, PARRY = true, EVADE = true, DEFLECT = true, REFLECT = true }

function L:OnUnitCombat(unit, action, flag, amount, school)
	if Bool(UnitIsUnit, unit, "target") then
		ns:Trace("hit on target: %s, school %s, amount %s", ns.TraceValue(action), ns.TraceValue(school), ns.TraceValue(amount))
	end
	if IsSecret(action) then return end
	local key = UnitKey(unit)
	if not key then return end
	if AVOIDED[action] then
		ns:OnCastAvoided(key, school, action)
		return
	end
	if action ~= "WOUND" then return end
	seenHits[key] = GetTime()
	ns:OnCastHit(key, school)
	if IsSecret(school) or type(school) ~= "number" then return end
	local dots = active[key]
	if not dots then return end
	local now = GetTime()
	for name, d in pairs(dots) do
		if MASK[d.school or 6] == school and now <= d.exp + TICK_WINDOW then
			local k = floor((now - d.start) / d.interval + 0.5)
			if k >= 1 and k <= d.total and not d.ticks[k] and abs(now - (d.start + k * d.interval)) <= TICK_WINDOW then
				d.ticks[k] = true
				local f = TickFactor(name, k, d.total)
				local t = T(name)
				t.ticks = t.ticks + f
				t.expected = t.expected + d.descTick * f * d.amp
				-- readable amount: learn from this tick right away (crits aside)
				if type(amount) == "number" and not IsSecret(amount) and amount > 0 and flag ~= "CRITICAL" then
					Teach(name, amount / (d.descTick * f * d.amp), 0.3)
					t.taughtLive = true
				end
				return
			end
		end
	end
end

---------------------------------------------------------------------------
-- After the fight: Blizzard's damage meter totals
---------------------------------------------------------------------------
local function Readable(v)
	if IsSecret(v) or type(v) ~= "table" then return false end
	if type(canaccesstable) ~= "function" then return true end
	local ok, yes = pcall(canaccesstable, v)
	return ok and yes == true
end

function L.MeterTotals()
	local DM = C_DamageMeter
	if type(DM) ~= "table" or type(DM.GetCombatSessionSourceFromType) ~= "function" then return nil, "no damage meter" end
	if type(DM.IsDamageMeterAvailable) == "function" then
		local ok, on = pcall(DM.IsDamageMeterAvailable)
		if ok and on == false then return nil, "damage meter switched off" end
	end
	local kind = Enum and Enum.DamageMeterType and Enum.DamageMeterType.DamageDone or 0
	local session = Enum and Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current or 1
	local ok, rows, why = pcall(function()
		local src = DM.GetCombatSessionSourceFromType(session, kind, UnitGUID("player"))
		if not Readable(src) or not Readable(src.combatSpells) then return nil, "wait" end
		local list = src.combatSpells
		local n = #list
		if IsSecret(n) or n == 0 then return nil, "wait" end
		local out = {}
		for i = 1, n do
			local sp = list[i]
			if Readable(sp) then
				if IsSecret(sp.totalAmount) or IsSecret(sp.spellID) then return nil, "wait" end
				local name = ns.SpellName(sp.spellID)
				if name then out[name] = (out[name] or 0) + (sp.totalAmount or 0) end
			end
		end
		return out
	end)
	if not ok then return nil, "unreadable" end
	return rows, why
end

L.lastReport = nil

---------------------------------------------------------------------------
-- Your damage per second, learned from whole fights (meter total / fight
-- length). Optix DPS uses it to estimate how long a mob will live.
---------------------------------------------------------------------------
function L:DPS()
	local g = ns.db and ns.db.global
	local d = g and g.learnDPS
	if d and d.v and (d.n or 0) >= 1 then return d.v, d.n end
end

local function TeachDPS(total, seconds)
	if not total or not seconds or seconds < 5 or total <= 0 then return end
	local g = ns.db and ns.db.global
	if not g then return end
	local sample = total / seconds
	local d = g.learnDPS or { n = 0 }
	d.v = d.v and (d.v * 0.7 + sample * 0.3) or sample
	d.n = (d.n or 0) + 1
	g.learnDPS = d
	return sample
end

local function LearnFromMeter(counted, tries, seconds)
	if InCombatLockdown() then return end
	local totals, why = L.MeterTotals()
	if not totals and why == "wait" and tries > 0 then
		C_Timer.After(METER_WAIT, function() LearnFromMeter(counted, tries - 1, seconds) end)
		return
	end
	local report = { time = time and time() or 0, why = (not totals) and why or nil, spells = {} }
	L.lastReport = report
	if not totals then return end
	local sum = 0
	for _, v in pairs(totals) do sum = sum + v end
	report.dps = TeachDPS(sum, seconds)
	-- the fight's damage by spell, into the fight record (read with the DoT record afterwards)
	if ns.Record then
		local parts = {}
		for name, v in pairs(totals) do parts[#parts + 1] = { name, v } end
		table.sort(parts, function(x, y) return x[2] > y[2] end)
		local txt = {}
		for _, p in ipairs(parts) do txt[#txt + 1] = format("%s %d", p[1], floor(p[2] + 0.5)) end
		pcall(ns.Record, ns, format("fight end: %s s, total %d, %s dps | %s", seconds and format("%.1f", seconds) or "?",
			floor(sum + 0.5), seconds and seconds > 0 and format("%.0f", sum / seconds) or "?", table.concat(txt, ", ")), true)
	end
	report.seconds = seconds
	for name, t in pairs(counted) do
		local dmg = totals[name]
		local line = { name = name, ticks = t.ticks, casts = t.casts, expected = t.expected, damage = dmg }
		if dmg and t.expected > 0 and (t.ticks >= 2 or t.casts >= 1) and not t.taughtLive then
			local sample = dmg / t.expected
			line.sample = sample
			line.learned = Teach(name, sample)
			if not line.learned then line.note = "out of range, ignored" end
		elseif t.taughtLive then
			line.note = "learned from readable ticks this fight"
		else
			line.note = dmg and "too little to go on" or "no damage meter row"
		end
		report.spells[#report.spells + 1] = line
	end
end

local function EndFight()
	local counted = tally
	tally = {}
	-- drop DoTs that have run out; keep ones still ticking into the next fight
	local now = GetTime()
	for key, dots in pairs(active) do
		for name, d in pairs(dots) do if now > d.exp + 1 then dots[name] = nil end end
		if not next(dots) then active[key] = nil end
	end
	local seconds = L.fightStart and (now - L.fightStart) or nil
	L.fightStart = nil
	if next(counted) or (seconds and seconds >= 5) then
		C_Timer.After(METER_WAIT, function() LearnFromMeter(counted, METER_TRIES, seconds) end)
	end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
pcall(ev.RegisterEvent, ev, "UNIT_COMBAT")
ev:SetScript("OnEvent", function(_, event, ...)
	if event == "UNIT_COMBAT" then
		local ok = pcall(L.OnUnitCombat, L, ...)
	elseif event == "PLAYER_REGEN_DISABLED" then
		L.fightStart = GetTime()
		if ns.Record then pcall(ns.Record, ns, "fight start", true) end
	elseif event == "PLAYER_REGEN_ENABLED" then
		EndFight()
	end
end)

---------------------------------------------------------------------------
-- /optix learn
---------------------------------------------------------------------------
function L:Print(arg)
	local P = function(...) print("|cff5cabffOptix|r", ...) end
	if arg == "reset" then
		local g = ns.db and ns.db.global
		if g then g.learn = {}; g.learnDPS = nil end
		P("learning: forgot everything learned. Optix uses tooltip estimates until it learns again.")
		return
	end
	local db = DB() or {}
	local names = {}
	for name in pairs(db) do names[#names + 1] = name end
	table.sort(names)
	if #names == 0 then
		P("learning: nothing learned yet. Fight a few mobs with your DoTs and spells; Optix learns after each fight.")
	else
		P("learning: your real damage compared with the tooltips")
		for _, name in ipairs(names) do
			local e = db[name]
			P(format("  %s: x%.2f (%d sample%s)", name, e.s or 0, e.n or 0, (e.n or 0) == 1 and "" or "s"))
		end
	end
	local dps, n = self:DPS()
	if dps then P(format("  your damage per second: %d (from %d fight%s)", floor(dps + 0.5), n, n == 1 and "" or "s")) end
	local r = self.lastReport
	if r then
		if r.why then
			P("  last fight: damage meter not readable (" .. tostring(r.why) .. ")")
		else
			for _, l in ipairs(r.spells) do
				P(format("  last fight, %s: %s damage vs %d expected from %s%s", l.name, l.damage and tostring(floor(l.damage)) or "?",
					floor(l.expected + 0.5), l.ticks > 0 and format("%.0f ticks", l.ticks) or format("%d casts", l.casts),
					l.note and (" (" .. l.note .. ")") or (l.sample and format(" -> x%.2f", l.sample) or "")))
			end
		end
	end
end
