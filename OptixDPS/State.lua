-- Optix DPS: what the game looks like right now
-- A snapshot the rotation rules read from. WoW Forever hides a lot from
-- addons in combat (the mob's health, its debuffs, often your own buffs and
-- mana), so each value comes from the most reliable source still readable:
--  * your DoTs on the target: Optix's DoT tracking (it follows your casts);
--  * cooldowns: the game when readable, otherwise Optix DPS's own record of
--    when you cast each spell;
--  * "can I afford it": the game's usable check, which stays readable;
--  * procs: Optix's proc detection (Nightfall and friends).
local ADDON, ns = ...
local DPS = ns.DPS
local Read, IsSecret = DPS.Read, DPS.IsSecret

local State = {}
DPS.State = State

---------------------------------------------------------------------------
-- Spells you know, with their cast time and icon (refreshed when your
-- spellbook changes)
---------------------------------------------------------------------------
local spellCache = {}
function State.SpellInfo(name)
	local c = spellCache[name]
	if c ~= nil then return c or nil end
	local info
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, i = pcall(C_Spell.GetSpellInfo, name)
		if ok and type(i) == "table" and not IsSecret(i) and i.spellID and not IsSecret(i.spellID) then
			info = { id = i.spellID, icon = i.iconID, cast = (type(i.castTime) == "number" and not IsSecret(i.castTime)) and i.castTime / 1000 or 0 }
		end
	elseif GetSpellInfo then
		local n, _, icon, castMS, _, _, id = Read(GetSpellInfo, name)
		if n and id then info = { id = id, icon = icon, cast = (castMS or 0) / 1000 } end
	end
	spellCache[name] = info or false
	return info
end

function State.Known(name)
	local i = State.SpellInfo(name)
	if not i then return false end
	if IsPlayerSpell then
		local ok, v = pcall(IsPlayerSpell, i.id)
		if ok and v ~= nil and not IsSecret(v) then return v and true or false end
	end
	return true
end

-- cast time right now (procs like Nightfall make it 0)
function State.CastTime(name)
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, i = pcall(C_Spell.GetSpellInfo, name)
		if ok and type(i) == "table" and type(i.castTime) == "number" and not IsSecret(i.castTime) then return i.castTime / 1000 end
	end
	local i = State.SpellInfo(name)
	return i and i.cast or 0
end

---------------------------------------------------------------------------
-- Cooldowns
---------------------------------------------------------------------------
State.lastCast = {}   -- [name] = GetTime() of your last successful cast
State.blocked = {}    -- [name] = time until which the game said "not ready yet"
State.cdLength = {}   -- [name] = seconds (from the class module), for when the game hides it

local function GameCooldown(name)
	if C_Spell and C_Spell.GetSpellCooldown then
		local ok, cd = pcall(C_Spell.GetSpellCooldown, name)
		if ok and type(cd) == "table" and not IsSecret(cd) then
			local s, d = cd.startTime, cd.duration
			if type(s) == "number" and type(d) == "number" and not IsSecret(s) and not IsSecret(d) then
				return s, d
			end
		end
	elseif GetSpellCooldown then
		local s, d = Read(GetSpellCooldown, name)
		if s and d then return s, d end
	end
end

-- seconds until the spell is ready, ignoring the global cooldown
function State.Cooldown(name, now)
	now = now or GetTime()
	local s, d = GameCooldown(name)
	if s and d and d > 1.6 then return math.max(0, s + d - now) end
	if s and d then return 0 end
	local wait = 0
	local len = State.cdLength[name]
	local last = State.lastCast[name]
	if len and last then wait = math.max(0, last + len - now) end
	-- you pressed it and the game said it isn't ready
	local b = State.blocked[name]
	if b and b > now then wait = math.max(wait, b - now) end
	return wait
end

-- Optix tells us about your casts even when WoW Forever hides the spell, and
-- when a press failed because the spell is still cooling down.
function State.HookOptix()
	local B = DPS.Bars()
	if State.hooked or not (B and B.OnCast) then return end
	State.hooked = true
	B:OnCast(function(name)
		State.lastCast[name] = GetTime()
		State.blocked[name] = nil
	end)
	if B.OnCastFailed then
		B:OnCastFailed(function(name, reason)
			if reason ~= "cooldown" then return end
			local len = State.cdLength[name]
			local last = State.lastCast[name]
			if len and last and last + len > GetTime() then return end   -- already known
			-- the remaining time is unknown: hold it back a few seconds, then try again
			State.blocked[name] = GetTime() + (len and math.max(3, math.min(len / 3, 30)) or 4)
		end)
	end
end

function State.GCD(now)
	local s, d = GameCooldown(61304)
	if s and d and d > 0 then return math.max(0, s + d - (now or GetTime())) end
	return 0
end

-- true when you can't afford it (the game's own check stays readable)
function State.NoMana(name)
	local fn = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
	if not fn then return false end
	local ok, usable, noMana = pcall(fn, name)
	if not ok or IsSecret(noMana) then return false end
	return noMana and true or false
end

function State.InRange(name)
	local fn = (C_Spell and C_Spell.IsSpellInRange) or IsSpellInRange
	if not fn then return true end
	local ok, r = pcall(fn, name, "target")
	if not ok or r == nil or IsSecret(r) then return true end
	return r == true or r == 1
end

---------------------------------------------------------------------------
-- Snapshot
---------------------------------------------------------------------------
local function Bool(fn, ...)
	local ok, v = pcall(fn, ...)
	if not ok or IsSecret(v) then return nil end
	return v and true or false
end
State.Bool = Bool

-- Whether you have a pet out. The game can hide UnitExists("pet") from addons, so the pet bar
-- and the pet's name are asked too; any one of them seeing the pet is enough.
local function PetOut()
	if Bool(UnitExists, "pet") then return true end
	for _, fn in ipairs({ HasPetUI, PetHasActionBar }) do
		if fn and Bool(fn) then return true end
	end
	local ok, name = pcall(UnitName, "pet")
	if ok and name ~= nil and (IsSecret(name) or name ~= "") then return true end
	return false
end
State.PetOut = PetOut

local function EnemiesInFight(B)
	local units = B and B.plateUnits
	if not units then return 1 end
	local n = 0
	for unit in pairs(units) do
		if Bool(UnitCanAttack, "player", unit) and not Bool(UnitIsDead, unit) and Bool(UnitAffectingCombat, unit) then n = n + 1 end
	end
	return math.max(n, 1)
end

function State:Snapshot()
	local B = DPS.Bars()
	local now = GetTime()
	local S = {
		now = now, t = 0,                   -- t: seconds ahead of now (for the 2nd and 3rd suggestion)
		level = UnitLevel("player") or 1,
		combat = InCombatLockdown() or Bool(UnitAffectingCombat, "player") or false,
		moving = (Read(GetUnitSpeed, "player") or 0) > 0,
		pet = PetOut(),
		petDead = Bool(UnitIsDead, "pet") or false,
		petFamily = Read(UnitCreatureFamily, "pet"),
		shards = Read(GetItemCount, 6265) or 0,
		gcd = State.GCD(now),
		dots = {},                         -- [name] = seconds left on the target
		spent = {},                        -- spells already used in this queue
		buffs = {},                        -- [name] = seconds left, for buffs the module tracks itself
		flags = {},                        -- module scratch space (e.g. a proc used up)
	}
	-- what you're casting right now: the queue starts after it
	local cName, _, _, _, cEnd = Read(UnitCastingInfo, "player")
	if not cName then cName, _, _, _, cEnd = Read(UnitChannelInfo, "player") end
	S.casting = cName
	S.castLeft = (cEnd and (cEnd / 1000 - now)) or 0
	if S.castLeft < 0 then S.castLeft = 0 end

	S.target = Bool(UnitExists, "target") and Bool(UnitCanAttack, "player", "target") and not Bool(UnitIsDead, "target") or false
	if S.target then
		S.targetLevel = Read(UnitLevel, "target")
		S.boss = S.targetLevel == -1 or (Read(UnitClassification, "target") == "worldboss")
		local hp, mx = Read(UnitHealth, "target"), Read(UnitHealthMax, "target")
		if hp and mx and mx > 0 then S.hp, S.hpMax, S.hpPct = hp, mx, hp / mx end
		if B and B.DotRemains then
			local ok, rem = pcall(B.DotRemains, B, "target")
			if ok and rem then for k, v in pairs(rem) do S.dots[k] = v end end
		end
		if B and B.DotDamage then
			local ok, dmg = pcall(B.DotDamage, B, "target")
			if ok and type(dmg) == "number" then S.dotDamage = dmg end
		end
		-- your DoTs will finish it (only knowable when its health is readable)
		S.dying = S.hp and S.dotDamage and S.dotDamage >= S.hp or false
		S.key = B and B.DotTargetKey and B.DotTargetKey()
		S.coe = B and B.coeOn and S.key and B.coeOn[S.key] and B.coeOn[S.key] > now or false
		State.TimeToKill(S)
	end
	S.procs = (B and B.procNames) or {}
	S.enemies = EnemiesInFight(B)
	local m = DPS:Module()
	if m and m.Snapshot then pcall(m.Snapshot, m, S) end
	return S
end

---------------------------------------------------------------------------
-- How long the target will live: its health (read when the game allows it,
-- otherwise remembered from the last time it could be read, minus what you've
-- dealt since) divided by your damage per second, which Optix learns from
-- your fights (/optix learn).
---------------------------------------------------------------------------
State.hpSeen = {}   -- [targetKey] = { hp, t }

function State.TimeToKill(S)
	local O = DPS.Optix()
	local L = O and O.Learn
	local dps = L and L.DPS and L:DPS()
	S.myDPS = dps
	local key = S.key
	local hp = S.hp
	if hp and key then
		State.hpSeen[key] = { hp = hp, t = S.now }
	elseif key and State.hpSeen[key] and dps then
		local seen = State.hpSeen[key]
		hp = math.max(0, seen.hp - dps * (S.now - seen.t))
		S.hpGuess = true
	end
	if hp and dps and dps > 0 then S.ttk = hp / dps end
end

-- copy for looking ahead
function State.Copy(S)
	local c = {}
	for k, v in pairs(S) do c[k] = v end
	c.dots, c.spent, c.buffs, c.flags = {}, {}, {}, {}
	for k, v in pairs(S.dots) do c.dots[k] = v end
	for k, v in pairs(S.spent) do c.spent[k] = v end
	for k, v in pairs(S.buffs) do c.buffs[k] = v end
	for k, v in pairs(S.flags) do c.flags[k] = v end
	return c
end

-- move a looked-ahead state forward in time
function State.Advance(S, dt)
	if dt <= 0 then return end
	S.t = S.t + dt
	for k, v in pairs(S.dots) do
		local r = v - dt
		S.dots[k] = r > 0 and r or nil
	end
	for k, v in pairs(S.buffs) do
		local r = v - dt
		S.buffs[k] = r > 0 and r or nil
	end
	S.gcd = math.max(0, (S.gcd or 0) - dt)
end

-- remember your casts (for cooldowns the game hides)
local E = CreateFrame("Frame")
E:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
E:RegisterEvent("SPELLS_CHANGED")
pcall(E.RegisterEvent, E, "LEARNED_SPELL_IN_TAB") -- not in every client; SPELLS_CHANGED covers it
E:SetScript("OnEvent", function(_, event, unit, _, spellID)
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		if unit ~= "player" then return end
		local name
		if spellID and not IsSecret(spellID) then
			local B = DPS.Bars()
			name = B and B.SpellName and B.SpellName(spellID)
		end
		if name then State.lastCast[name] = GetTime() end
	else
		wipe(spellCache)
	end
end)
