-- Optix DPS - Druid: the module
-- Spec detection, your choices, forms, combo points and energy, Eclipse,
-- and pre-fight checks.
local ADDON, ns = ...
local DPS = _G.OptixDPS
local Read, IsSecret = DPS.Read, DPS.IsSecret
local State = DPS.State

local M = {
	title = "Druid",
	specs = {},          -- filled in by Rotations.lua
	specOrder = { "feral", "bear", "balance" },
	treeNames = { "Balance", "Feral Combat", "Restoration" },
	builds = {},         -- filled in by Talents.lua
}
ns.M = M

local FORM = { cat = 1, bear = 5, direBear = 8, moonkin = 31 }

local function Form()
	return Read(GetShapeshiftFormID)
end
M.Form = Form

function M:DetectSpec()
	local f = Form()
	if f == FORM.bear or f == FORM.direBear then return "bear" end
	if f == FORM.cat then return "feral" end
	if f == FORM.moonkin then return "balance" end
	local T = DPS.Talents
	if T then
		if not T.stamp then T:Refresh() end
		local tree = T:MainTree()
		if tree == "Balance" then return "balance" end
		if tree == "Feral Combat" then return "feral" end
	end
	return "feral"   -- Feral is the usual leveling spec
end

---------------------------------------------------------------------------
-- Your choices (Settings tab)
---------------------------------------------------------------------------
M.options = {
	{ key = "behind", label = "I usually attack from behind (suggest Shred instead of Claw)",
		tip = "Shred only works from behind the target. While leveling you're usually in front, so Claw is the default." },
	{ key = "bearAoE", label = "Bear Form and Swipe on big pulls (Feral)" },
	{ key = "lowMana", label = "Balance: when mana is low, chain Wrath and drop Moonfire" },
}
M.optionDefaults = { behind = false, bearAoE = true, lowMana = true }

local function Opt(key)
	local v = DPS.char.options[key]
	if v == nil then v = M.optionDefaults[key] end
	return v
end
M.Opt = Opt

local function PlayerAura(name)
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return nil end
	local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
	if not ok or IsSecret(a) then return nil end
	return a and true or false
end
M.PlayerAura = PlayerAura

---------------------------------------------------------------------------
-- Extra state for the rules
---------------------------------------------------------------------------
M.eclipse = { n = 0, t = 0 }   -- Eclipse charges from Wrath (up to 4, 15 seconds)

function M:Snapshot(S)
	local cls = Read(UnitClassification, "target")
	S.elite = cls == "elite" or cls == "rareelite" or cls == "worldboss"
	S.grouped = (IsInGroup and Read(IsInGroup)) or false
	if DPS.PlayerHealth then
		S.myHpPct = DPS.PlayerHealth()
		S.manaPct = nil
	end
	local f = Form()
	S.form = f
	S.cat = f == FORM.cat
	S.bear = f == FORM.bear or f == FORM.direBear
	S.moonkin = f == FORM.moonkin
	S.stealthed = (Read(IsStealthed) and true) or false
	-- mana works out of forms too (Druids keep a mana bar in Cat Form)
	local mp, mmx = Read(UnitPower, "player", 0), Read(UnitPowerMax, "player", 0)
	S.manaPct = (mp and mmx and mmx > 0) and mp / mmx or nil
	S.energy = Read(UnitPower, "player", 3)
	S.combo = Read(UnitPower, "player", 4)
	S.rage = Read(UnitPower, "player", 1)
	if S.combo == nil and GetComboPoints then S.combo = Read(GetComboPoints, "player", "target") end
	-- procs: Optix's proc detection, Blizzard's glows, or Clearcasting itself
	local B = DPS.Bars()
	local procs = {}
	for k, v in pairs(S.procs or {}) do procs[k] = v end
	if B and B.glowNames then for k, v in pairs(B.glowNames) do procs[k] = v end end
	S.procs = procs
	S.clearcasting = PlayerAura("Clearcasting")
	-- Eclipse
	local e = M.eclipse
	S.eclipse = (GetTime() - e.t < 15) and e.n or 0
	S.close = S.target and Read(CheckInteractDistance, "target", 3) and true or false
end

---------------------------------------------------------------------------
-- Pre-fight checks
---------------------------------------------------------------------------
function M:Checks(S)
	local out = {}
	local K = State.Known
	if K("Mark of the Wild") and PlayerAura("Mark of the Wild") == false and PlayerAura("Gift of the Wild") == false then
		out[#out + 1] = { spell = "Mark of the Wild", title = "Mark of the Wild is missing", text = "Cast Mark of the Wild: armor, stats, and resistances for 30 minutes." }
	end
	if K("Thorns") and PlayerAura("Thorns") == false then
		out[#out + 1] = { spell = "Thorns", title = "Thorns is missing", text = "Cast Thorns: mobs that hit you take damage, which helps finish them while leveling." }
	end
	local spec = DPS:SpecKey()
	if spec == "balance" and K("Moonkin Form") and not S.moonkin then
		out[#out + 1] = { spell = "Moonkin Form", title = "Not in Moonkin Form", text = "Moonkin Form: 10% more Arcane and Nature damage, and Omen of Clarity procs twice as often." }
	elseif spec == "bear" and K("Bear Form") and not S.bear then
		out[#out + 1] = { spell = K("Dire Bear Form") and "Dire Bear Form" or "Bear Form", title = "Not in Bear Form", text = "Shift into Bear Form before the pull." }
	elseif spec == "feral" and K("Cat Form") and not (S.cat or S.bear) then
		out[#out + 1] = { spell = "Cat Form", title = "Not in Cat Form", text = "Shift into Cat Form before the pull (Prowl for a Ravage or Pounce opener)." }
	end
	return out
end

---------------------------------------------------------------------------
-- Activation
---------------------------------------------------------------------------
function M:OnActivate()
	local cd = State.cdLength
	cd["Tiger's Fury"] = 30
	cd["Faerie Fire"] = 6
	cd["Feral Charge"] = 15
	cd["Hurricane"] = 60
	cd["Shifting Power"] = 30
	local B = DPS.Bars()
	if B and B.TrackExtra then
		B:TrackExtra("Rake", 9)
		B:TrackExtra("Rip", 12)
		B:TrackExtra("Faerie Fire", 40)
		B:TrackExtra("Demoralizing Roar", 30)
		B:TrackExtra("Lacerate", 15)
	end
	if B and B.OnCast and not self.hooked then
		self.hooked = true
		B:OnCast(function(name)
			local e = M.eclipse
			if GetTime() - e.t >= 15 then e.n = 0 end
			if name == "Wrath" then
				e.n, e.t = math.min(4, e.n + 2), GetTime()
			elseif name == "Starfire" and e.n > 0 then
				e.n = e.n - 1
			end
		end)
	end
end

DPS:RegisterClass("DRUID", M)
