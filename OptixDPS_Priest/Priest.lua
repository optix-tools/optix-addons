-- Optix DPS - Priest: the module (WoW Forever, patch 1.60.1)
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
	title = "Priest",
	specs = {},
	specOrder = { "shadow" },
	treeNames = { "Discipline", "Holy", "Shadow Magic" },
	builds = {},
}
ns.M = M
M.PlayerAura, M.Usable, M.Since, M.Lives = PlayerAura, Usable, Since, Lives

function M:DetectSpec() return "shadow" end

M.options = {
	{ key = "wand", label = "Suggest your wand to finish mobs and when you're low on mana",
		tip = "Needs a wand equipped. Before Shadowform, the wand does a lot of your leveling damage." },
	{ key = "swd", label = "Shadow Word: Death to finish mobs and while moving",
		tip = "If the target survives, you take 30% of your maximum health, so it's only suggested when the mob should die or while you're moving." },
}
M.optionDefaults = { wand = true, swd = true }
local function Opt(key)
	local v = DPS.char.options[key]
	if v == nil then v = M.optionDefaults[key] end
	return v
end
M.Opt = Opt

function M:Snapshot(S)
	BaseSnapshot(S)
	S.wand = (Read(HasWandEquipped) and true) or false
	local f = Read(GetShapeshiftFormID)
	local sf = PlayerAura("Shadowform")
	if sf == nil then sf = (f ~= nil and f ~= 0) end
	S.shadowform = sf
	local ve = PlayerAura("Vampiric Embrace")
	if ve == nil then ve = Since("Vampiric Embrace") < 30 end
	S.embrace = ve
end

function M:Checks(S)
	local out = {}
	local K = State.Known
	if K("Power Word: Fortitude") and PlayerAura("Power Word: Fortitude") == false and PlayerAura("Prayer of Fortitude") == false then
		out[#out + 1] = { spell = "Power Word: Fortitude", title = "Fortitude is missing", text = "Cast Power Word: Fortitude: more Stamina for 30 minutes." }
	end
	if K("Inner Fire") and PlayerAura("Inner Fire") == false then
		out[#out + 1] = { spell = "Inner Fire", title = "Inner Fire is missing", text = "Cast Inner Fire: armor and attack power." }
	end
	if K("Shadowform") and not S.shadowform then
		out[#out + 1] = { spell = "Shadowform", title = "Not in Shadowform", text = "Shadowform costs 40% of your base mana: enter it before you drink to full." }
	end
	return out
end

function M:OnActivate()
	local cd = State.cdLength
	cd["Mind Blast"] = 6
	cd["Shadow Word: Death"] = 18
	cd["Devouring Plague"] = 24
	cd["Vampiric Embrace"] = 30
	cd["Silence"] = 45
	cd["Psychic Scream"] = 30
	cd["Inner Focus"] = 180
	local B = DPS.Bars()
	if B and B.TrackExtra then B:TrackExtra("Vampiric Embrace", 30) end
end

DPS:RegisterClass("PRIEST", M)
