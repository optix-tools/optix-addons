-- Optix DPS - Paladin: the module (WoW Forever, patch 1.60.1)
local ADDON, ns = ...
local DPS = _G.OptixDPS
local Read, IsSecret = DPS.Read, DPS.IsSecret
local State = DPS.State

local function PlayerAura(name)
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return nil end
	local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
	if not ok or IsSecret(a) then return nil end
	return a and true or false
end

-- the game says this spell can be used right now (reactive abilities such as
-- Overpower, Execute, and Riposte); nil when the game won't say
local function Usable(name)
	local fn = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
	if not fn then return nil end
	local ok, usable = pcall(fn, name)
	if not ok or IsSecret(usable) then return nil end
	return usable and true or false
end

local function Since(spell)
	local t = State.lastCast[spell]
	return t and (GetTime() - t) or math.huge
end

-- the mob will live at least this many more seconds (unknown counts as yes)
local function Lives(S, secs)
	if S.ttk then return S.ttk - (S.t or 0) >= secs end
	if S.hpPct and not S.boss and S.hpPct < 0.2 then return false end
	return true
end

local function BaseSnapshot(S)
	local cls = Read(UnitClassification, "target")
	S.elite = cls == "elite" or cls == "rareelite" or cls == "worldboss"
	S.grouped = (IsInGroup and Read(IsInGroup)) or false
	if DPS.PlayerHealth then
		S.myHpPct = DPS.PlayerHealth()
		S.manaPct = DPS.PlayerMana()
	end
	S.close = S.target and Read(CheckInteractDistance, "target", 3) and true or false
	S.creature = S.target and Read(UnitCreatureType, "target") or nil
	local B = DPS.Bars()
	local procs = {}
	for k, v in pairs(S.procs or {}) do procs[k] = v end
	if B and B.glowNames then for k, v in pairs(B.glowNames) do procs[k] = v end end
	S.procs = procs
end

local M = {
	title = "Paladin",
	specs = {},
	specOrder = { "retribution" },
	treeNames = { "Holy", "Protection", "Retribution" },
	builds = {},
}
ns.M = M
M.PlayerAura, M.Usable, M.Since, M.Lives = PlayerAura, Usable, Since, Lives

function M:DetectSpec() return "retribution" end

M.options = {
	{ key = "consecration", label = "Consecration on single targets when mana allows",
		tip = "On 3+ enemies it's always suggested. On one target it's the first thing to drop when mana runs low." },
	{ key = "seal", label = "Your main Seal", choices = {
		{ "Seal of Command", "Seal of Command (once you have it)" },
		{ "Seal of Righteousness", "Seal of Righteousness" },
	} },
}
M.optionDefaults = { consecration = true, seal = "Seal of Command" }
local function Opt(key)
	local v = DPS.char.options[key]
	if v == nil then v = M.optionDefaults[key] end
	return v
end
M.Opt = Opt

local SEALS = { "Seal of Command", "Seal of Righteousness", "Seal of the Crusader", "Seal of Fury", "Seal of Wisdom", "Seal of Light", "Seal of Justice" }

function M:SealName()
	local want = Opt("seal")
	if want == "Seal of Command" and not State.Known("Seal of Command") then want = "Seal of Righteousness" end
	return want
end

function M:Snapshot(S)
	BaseSnapshot(S)
	-- a Seal is up: read the buff when the game shows it, otherwise trust your
	-- last Seal cast (Judgement no longer removes the Seal in WoW Forever)
	local any
	for _, s in ipairs(SEALS) do
		local a = PlayerAura(s)
		if a then any = true; break elseif a == false then any = any or false end
	end
	if any == nil then
		any = false
		for _, s in ipairs(SEALS) do if Since(s) < 1800 then any = true; break end end
	end
	S.seal = any
	S.undeadOrDemon = S.creature == "Undead" or S.creature == "Demon"
end

function M:Checks(S)
	local out = {}
	local K = State.Known
	local blessing = (K("Blessing of Might") and "Blessing of Might")
	if blessing and PlayerAura("Blessing of Might") == false and PlayerAura("Greater Blessing of Might") == false
		and PlayerAura("Blessing of Kings") == false and PlayerAura("Blessing of Wisdom") == false then
		out[#out + 1] = { spell = blessing, title = "No Blessing", text = "Blessing of Might: more attack power for Retribution." }
	end
	local auras = { "Retribution Aura", "Devotion Aura", "Concentration Aura", "Fire Resistance Aura", "Frost Resistance Aura", "Shadow Resistance Aura", "Crusader Aura" }
	local anyAura
	for _, a in ipairs(auras) do local v = PlayerAura(a); if v then anyAura = true; break elseif v == false then anyAura = anyAura or false end end
	if anyAura == false and (K("Retribution Aura") or K("Devotion Aura")) then
		local a = K("Retribution Aura") and "Retribution Aura" or "Devotion Aura"
		out[#out + 1] = { spell = a, title = "No Aura", text = "Turn on " .. a .. "." }
	end
	if not S.seal then
		local seal = M:SealName()
		if K(seal) then out[#out + 1] = { spell = seal, title = "No Seal", text = "Put up " .. seal .. " before the pull." } end
	end
	return out
end

function M:OnActivate()
	local cd = State.cdLength
	cd["Judgement"] = 8
	cd["Holy Strike"] = 10
	cd["Exorcism"] = 15
	cd["Hammer of Wrath"] = 6
	cd["Consecration"] = 8
	cd["Holy Wrath"] = 60
	cd["Hammer of Justice"] = 60
	cd["Divine Shield"] = 300
	cd["Lay on Hands"] = 3600
end

DPS:RegisterClass("PALADIN", M)
