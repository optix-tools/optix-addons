-- Optix DPS: raid buff check
-- In a raid (or a dungeon, if you choose), out of combat, a small Optix panel lists what you're
-- missing: buffs the classes in your raid can give you, your flask, your elixirs (they stack, so
-- each kind is its own line), food, and a weapon oil or stone. Each line says how many you have
-- in your bags. It folds away in combat and when you have everything.
local ADDON, ns = ...
local DPS = ns.DPS
local K = OptixKit
local C = K.C

local RB = {}
DPS.RaidBuffs = RB
local ACCENT = { 1.0, 0.706, 0.361 }
local floor, max = math.floor, math.max

---------------------------------------------------------------------------
-- What counts. Each check matches your buffs by spell ID or by name (either is enough), and
-- lists the items that give it, so the panel can count them in your bags. Names are the buff's
-- name, which is not always the item's name (Mageblood Potion's buff is "Mana Regeneration").
---------------------------------------------------------------------------
-- role groups: "caster" (spell damage), "healer", "melee", "ranged" (hunters), "tank"
local MANA = { caster = true, healer = true }
local PHYS = { melee = true, ranged = true, tank = true }

-- buffs other players give you; "who" is the class that casts it. "seen" checks only ask for it
-- when someone in the raid already has it (a talent, or a buff not every raid hands out).
local RAID = {
	{ id = "int", label = "Arcane Intellect", who = "MAGE", roles = MANA,
		names = { "Arcane Intellect", "Arcane Brilliance" }, spells = { 1459, 1460, 1461, 10156, 10157, 23028 }, icon = 135932 },
	{ id = "fort", label = "Power Word: Fortitude", who = "PRIEST",
		names = { "Power Word: Fortitude", "Prayer of Fortitude" }, spells = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 }, icon = 135987 },
	{ id = "spirit", label = "Divine Spirit", who = "PRIEST", roles = MANA, seen = true,
		names = { "Divine Spirit", "Prayer of Spirit" }, spells = { 14752, 14818, 14819, 27841, 27681 }, icon = 135898 },
	{ id = "motw", label = "Mark of the Wild", who = "DRUID",
		names = { "Mark of the Wild", "Gift of the Wild" }, spells = { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 21849, 21850 }, icon = 136078 },
	{ id = "kings", label = "Blessing of Kings", who = "PALADIN", seen = true,
		names = { "Blessing of Kings", "Greater Blessing of Kings" }, spells = { 20217, 25898 }, icon = 135995 },
	{ id = "wisdom", label = "Blessing of Wisdom", who = "PALADIN", roles = MANA,
		names = { "Blessing of Wisdom", "Greater Blessing of Wisdom" }, spells = { 19742, 19850, 19852, 19853, 19854, 25290, 25894, 25918 }, icon = 135970 },
	{ id = "might", label = "Blessing of Might", who = "PALADIN", roles = { melee = true, ranged = true },
		names = { "Blessing of Might", "Greater Blessing of Might" }, spells = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916 }, icon = 135906 },
	{ id = "salv", label = "Blessing of Salvation", who = "PALADIN", roles = { caster = true, healer = true, melee = true, ranged = true }, seen = true,
		names = { "Blessing of Salvation", "Greater Blessing of Salvation" }, spells = { 1038, 25895 }, icon = 135967 },
}

-- your own consumables. Within one check any of the buffs is enough (Elixir of the Giants and
-- Juju Power don't stack, so they're one line).
local MINE = {
	{ id = "flask", label = "Flask", roles = { caster = true }, choices = {
		{ name = "Supreme Power", spell = 17628, item = 13512, label = "Flask of Supreme Power" } } },
	{ id = "flask", label = "Flask", roles = { healer = true }, choices = {
		{ name = "Distilled Wisdom", spell = 17627, item = 13511, label = "Flask of Distilled Wisdom" } } },
	{ id = "flask", label = "Flask", roles = { tank = true }, choices = {
		{ name = "Flask of the Titans", spell = 17626, item = 13510, label = "Flask of the Titans" } } },

	{ id = "arcane", label = "Spell power elixir", roles = { caster = true }, choices = {
		{ name = "Greater Arcane Elixir", spell = 17539, item = 13454, label = "Greater Arcane Elixir" } } },
	{ id = "school", label = "School elixir", roles = { caster = true }, school = true },
	-- on Forever the Mongoose's +2% crit counts for spells too, and elixirs stack
	{ id = "crit", label = "Crit elixir", roles = { caster = true }, choices = {
		{ name = "Elixir of the Mongoose", spell = 17538, item = 13452, label = "Elixir of the Mongoose" } } },
	{ id = "mana", label = "Mana elixir", roles = MANA, choices = {
		{ spell = 24363, item = 20007, label = "Mageblood Potion" } } },

	{ id = "agi", label = "Agility elixir", roles = PHYS, choices = {
		{ name = "Elixir of the Mongoose", spell = 17538, item = 13452, label = "Elixir of the Mongoose" },
		{ name = "Elixir of Greater Agility", spell = 11334, item = 9187, label = "Elixir of Greater Agility" } } },
	{ id = "str", label = "Strength elixir", roles = { melee = true, tank = true }, choices = {
		{ name = "Elixir of the Giants", spell = 11405, item = 9206, label = "Elixir of the Giants" },
		{ name = "Juju Power", spell = 16323, item = 12451, label = "Juju Power" } } },
	{ id = "ap", label = "Attack power", roles = { melee = true, tank = true }, choices = {
		{ name = "Winterfall Firewater", spell = 17038, item = 12820, label = "Winterfall Firewater" },
		{ name = "Juju Might", spell = 16329, item = 12460, label = "Juju Might" } } },
	{ id = "armor", label = "Armor elixir", roles = { tank = true }, choices = {
		{ name = "Greater Armor", spell = 11348, item = 13445, label = "Elixir of Superior Defense" } } },
	{ id = "hp", label = "Health elixir", roles = { tank = true }, choices = {
		{ name = "Health II", spell = 3593, item = 3825, label = "Elixir of Fortitude" } } },

	{ id = "food", label = "Food buff", food = true, choices = {
		{ name = "Well Fed" },
		-- on Forever, Lobster Stew gives +28 spell damage; Runn Tum Tuber Surprise +15 Intellect
		{ item = 13933, label = "Lobster Stew", roles = { caster = true } },
		{ spell = 22730, item = 18254, label = "Runn Tum Tuber Surprise", roles = { caster = true } },
		{ spell = 18194, item = 13931, label = "Nightfin Soup", roles = { healer = true } },
		{ spell = 18192, item = 13928, label = "Grilled Squid", roles = { melee = true, ranged = true } },
		{ spell = 24799, item = 20452, label = "Smoked Desert Dumplings", roles = { melee = true } },
		{ spell = 25661, item = 21023, label = "Dirge's Kickin' Chimaerok Chops", roles = { tank = true } } } },
}

-- the school elixir that fits your class and spec
local SCHOOL = {
	WARLOCK = { { name = "Shadow Power", spell = 11474, item = 9264, label = "Elixir of Shadow Power" } },
	shadow  = { { name = "Shadow Power", spell = 11474, item = 9264, label = "Elixir of Shadow Power" } },
	fire    = { { name = "Greater Firepower", spell = 26276, item = 21546, label = "Elixir of Greater Firepower" } },
	frost   = { { name = "Frost Power", spell = 21920, item = 17708, label = "Elixir of Frost Power" } },
}
SCHOOL.destruction = SCHOOL.WARLOCK

-- weapon oils and stones, by role
local WEAPON = {
	-- oils: only asked for once you carry one (Forever doesn't have them all yet)
	caster = { carried = true, { item = 20749, label = "Brilliant Wizard Oil" }, { item = 20750, label = "Wizard Oil" },
		{ item = 20746, label = "Lesser Wizard Oil" }, { item = 20744, label = "Minor Wizard Oil" } },
	healer = { carried = true, { item = 20748, label = "Brilliant Mana Oil" }, { item = 20747, label = "Lesser Mana Oil" },
		{ item = 20745, label = "Minor Mana Oil" } },
	melee  = { { item = 18262, label = "Elemental Sharpening Stone" }, { item = 12404, label = "Dense Sharpening Stone" }, { item = 12643, label = "Dense Weightstone" } },
	tank   = { { item = 12404, label = "Dense Sharpening Stone" }, { item = 12643, label = "Dense Weightstone" } },
}

---------------------------------------------------------------------------
-- Reading the game
---------------------------------------------------------------------------
local function Read(fn, ...)
	if not fn then return nil end
	local ok, a, b, c, d = pcall(fn, ...)
	if ok then return a, b, c, d end
end
local function Secret(v) return issecretvalue and issecretvalue(v) end

-- a unit's helpful buffs: { [spellId] = true, [lowercased name] = true }
local function Buffs(unit)
	local have = {}
	for i = 1, 60 do
		local name, id
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local a = Read(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
			if not a then break end
			name, id = a.name, a.spellId
		elseif UnitBuff then
			local n, _, _, _, _, _, _, _, _, sid = Read(UnitBuff, unit, i)
			if not n then break end
			name, id = n, sid
		else
			break
		end
		if id and not Secret(id) then have[id] = true end
		if name and not Secret(name) then have[name:lower()] = true end
	end
	return have
end

local function Has(have, names, spells)
	for _, s in ipairs(spells or {}) do if have[s] then return true end end
	for _, n in ipairs(names or {}) do if have[n:lower()] then return true end end
	return false
end
local function HasChoice(have, ch)
	if ch.spell and have[ch.spell] then return true end
	if ch.name and have[ch.name:lower()] then return true end
	return false
end

local function Count(item)
	if not item then return 0 end
	local n = (C_Item and C_Item.GetItemCount and Read(C_Item.GetItemCount, item)) or (GetItemCount and Read(GetItemCount, item)) or 0
	return (type(n) == "number" and not Secret(n)) and n or 0
end

local function GroupUnits()
	local list = {}
	local n = Read(GetNumGroupMembers) or 0
	if Read(IsInRaid) then
		for i = 1, n do list[#list + 1] = "raid" .. i end
	else
		list[1] = "player"
		for i = 1, max(0, n - 1) do list[#list + 1] = "party" .. i end
	end
	return list
end

-- your role: what you picked in the settings, else the role you were given in the group, else
-- your talents (most points in Holy, Restoration, or Discipline is a healer, Protection a tank),
-- else your Optix DPS spec
function RB.Role()
	local pick = DPS.db.raidRole
	if pick and pick ~= "auto" then return pick end
	local assigned = Read(UnitGroupRolesAssigned, "player")
	if assigned == "HEALER" then return "healer" end
	if assigned == "TANK" then return "tank" end
	local class = DPS.class
	if GetNumTalentTabs and GetTalentTabInfo then
		local best, bestName = -1, nil
		for t = 1, (Read(GetNumTalentTabs) or 0) do
			local a, b, c, d = Read(GetTalentTabInfo, t)
			-- classic gives (name, icon, points); newer clients (id, name, desc, icon, points...)
			local name, points = a, c
			if type(a) == "number" then name, points = b, nil end
			if type(points) ~= "number" then
				local r = { Read(GetTalentTabInfo, t) }
				for k = #r, 1, -1 do if type(r[k]) == "number" and k > 1 then points = r[k] break end end
			end
			if type(points) == "number" and points > best then best, bestName = points, name end
		end
		if best > 0 and type(bestName) == "string" then
			if bestName:find("Holy") or bestName:find("Restoration") or bestName:find("Discipline") then
				if class == "PRIEST" or class == "PALADIN" or class == "DRUID" or class == "SHAMAN" then return "healer" end
			end
			if bestName:find("Protection") and (class == "WARRIOR" or class == "PALADIN") then return "tank" end
		end
	end
	local spec = DPS.SpecKey and DPS:SpecKey()
	if spec == "bear" then return "tank" end
	if class == "MAGE" or class == "WARLOCK" then return "caster" end
	if spec == "shadow" or spec == "balance" or spec == "elemental" then return "caster" end
	if class == "HUNTER" then return "ranged" end
	if class == "PRIEST" then return "healer" end
	return "melee"
end

local function Fits(roles, role) return not roles or roles[role] end

-- everything you're missing right now: a list of { label, icon, note, have }
function RB.Missing()
	local role = RB.Role()
	local mine = Buffs("player")
	local out = {}

	-- who's here, and which buffs anyone has (for the "seen" checks)
	local classes, seen = {}, {}
	for _, u in ipairs(GroupUnits()) do
		local _, cls = Read(UnitClass, u)
		if cls and not Secret(cls) then classes[cls] = true end
		if u ~= "player" and Read(UnitIsConnected, u) then
			for _, b in ipairs(RAID) do
				if b.seen and not seen[b.id] then
					local h = Buffs(u)
					if Has(h, b.names, b.spells) then seen[b.id] = true end
				end
			end
		end
	end
	for _, b in ipairs(RAID) do
		if classes[b.who] and Fits(b.roles, role) and (not b.seen or seen[b.id] or Has(mine, b.names, b.spells)) then
			if not Has(mine, b.names, b.spells) then
				local who = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[b.who]) or b.who
				out[#out + 1] = { label = b.label, icon = b.icon, note = "ask a " .. who, kind = "raid" }
			end
		end
	end

	local spec = DPS.SpecKey and DPS:SpecKey()
	local done = {}
	for _, m in ipairs(MINE) do
		if Fits(m.roles, role) and not done[m.id] then
			local choices = m.choices
			if m.school then choices = SCHOOL[spec or ""] or SCHOOL[DPS.class or ""] end
			if choices then
				done[m.id] = true
				local ok = false
				for _, ch in ipairs(choices) do if HasChoice(mine, ch) then ok = true break end end
				if not ok and not (m.food and DPS.db.raidFood == false) then
					-- what to use: the first one you're carrying, else the first that fits you
					local pick, n
					for _, ch in ipairs(choices) do
						if ch.item and Fits(ch.roles, role) then
							local c = Count(ch.item)
							if c > 0 then pick, n = ch, c break end
							pick = pick or ch
						end
					end
					local icon = pick and pick.item and (C_Item and C_Item.GetItemIconByID and Read(C_Item.GetItemIconByID, pick.item)
						or GetItemIcon and Read(GetItemIcon, pick.item))
					out[#out + 1] = { label = pick and pick.label or m.label, icon = icon or 134400,
						note = n and (n .. " in bags") or "none in bags", have = n, kind = "mine" }
				end
			end
		end
	end

	-- a weapon oil or stone
	if DPS.db.raidWeapon ~= false and WEAPON[role] then
		local hasMain = Read(GetWeaponEnchantInfo)
		local pick, n
		for _, w in ipairs(WEAPON[role]) do
			local c = Count(w.item)
			if c > 0 then pick, n = w, c break end
			pick = pick or w
		end
		if not hasMain and (n or not WEAPON[role].carried) then
			local icon = C_Item and C_Item.GetItemIconByID and Read(C_Item.GetItemIconByID, pick.item)
			out[#out + 1] = { label = pick.label, icon = icon or 134400,
				note = n and (n .. " in bags") or "none in bags", have = n, kind = "mine" }
		end
	end
	return out, role
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------
local ROW, W = 24, 320
local panel, rows = nil, {}

local function Row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, panel)
	r:SetHeight(ROW)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(18, 18)
	r.icon:SetPoint("LEFT", 2, 0)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.label = K:Text(r, "semi", 12, C.text)
	r.label:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
	r.note = K:Text(r, "body", 11, C.muted)
	r.note:SetPoint("RIGHT", -2, 0)
	r.note:SetPoint("LEFT", r.label, "RIGHT", 10, 0)
	r.note:SetJustifyH("RIGHT")
	r.note:SetWordWrap(false)
	rows[i] = r
	return r
end

function RB:Create()
	if panel then return panel end
	local f = CreateFrame("Frame", "OptixDPSRaidBuffs", UIParent)
	f:SetSize(W, 80)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(s) if not DPS.db.raidLocked then s:StartMoving() end end)
	f:SetScript("OnDragStop", function(s)
		s:StopMovingOrSizing()
		local p, _, rp, x, y = s:GetPoint()
		DPS.db.raidPos = { p, rp, floor(x + 0.5), floor(y + 0.5) }
	end)
	K:SkinPanel(f, { accent = ACCENT, radius = 12, glow = false })
	f.title = K:Text(f, "head", 14, C.text)
	f.title:SetPoint("TOPLEFT", 14, -12)
	f.sub = K:Text(f, "body", 11, C.muted)
	f.sub:SetPoint("TOPRIGHT", -34, -14)
	f.close = CreateFrame("Button", nil, f)
	f.close:SetSize(18, 18)
	f.close:SetPoint("TOPRIGHT", -10, -10)
	f.close.x = K:Text(f.close, "semi", 13, C.muted)
	f.close.x:SetPoint("CENTER", 0, 1)
	f.close.x:SetText("×")
	f.close:SetScript("OnClick", function() RB.dismissed = true; f:Hide() end)
	f.close:SetScript("OnEnter", function(s) s.x:SetTextColor(1, 1, 1) end)
	f.close:SetScript("OnLeave", function(s) s.x:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end)
	f:Hide()
	local pos = DPS.db.raidPos
	if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("TOP", UIParent, "TOP", 0, -140) end
	panel = f
	return f
end

local ROLE_NAME = { caster = "Caster", healer = "Healer", melee = "Melee", ranged = "Ranged", tank = "Tank" }

-- where the check runs: "raid" (raids), "group" (raids and dungeons), "off"
local function Wanted()
	local where = DPS.db.raidCheck or "raid"
	if where == "off" then return false end
	if Read(InCombatLockdown) or Read(UnitIsDeadOrGhost, "player") then return false end
	if RB.forced then return true end
	local inInst, kind = Read(IsInInstance)
	if where == "raid" then return Read(IsInRaid) and true or false end
	if where == "group" then return Read(IsInRaid) or (Read(IsInGroup) and inInst and kind == "party") end
	return false
end

function RB:Refresh()
	if not DPS.db then return end
	if not Wanted() then if panel then panel:Hide() end return end
	local list, role = RB.Missing()
	local f = self:Create()
	if #list == 0 then
		if f:IsShown() then
			f.title:SetText("Raid buffs: all set")
			for _, r in ipairs(rows) do r:Hide() end
			f:SetHeight(44)
			C_Timer.After(3, function() if panel and #(select(1, RB.Missing())) == 0 then panel:Hide() end end)
		end
		return
	end
	if RB.dismissed and not RB.forced then return end
	f.title:SetText(#list == 1 and "Raid buffs: 1 missing" or ("Raid buffs: " .. #list .. " missing"))
	f.sub:SetText(ROLE_NAME[role] or "")
	local y = -40
	for i, e in ipairs(list) do
		local r = Row(i)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 14, y)
		r:SetPoint("TOPRIGHT", -14, y)
		r.icon:SetTexture(e.icon or 134400)
		r.label:SetText(e.label)
		r.note:SetText(e.note or "")
		if e.kind == "mine" and not e.have then
			r.note:SetTextColor(C.faint[1], C.faint[2], C.faint[3])
		elseif e.kind == "mine" then
			r.note:SetTextColor(0.55, 0.9, 0.6)
		else
			r.note:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
		end
		r:Show()
		y = y - ROW
	end
	for i = #list + 1, #rows do rows[i]:Hide() end
	f:SetHeight(-y + 12)
	f:Show()
end

local pending
function RB:Queue()
	if pending then return end
	pending = true
	C_Timer.After(0.5, function() pending = nil; RB:Refresh() end)
end

-- /optixdps buffs: show the panel now, wherever you are
function RB:Toggle()
	if panel and panel:IsShown() then RB.forced = nil; panel:Hide() return end
	RB.forced, RB.dismissed = true, nil
	self:Refresh()
	if panel and not panel:IsShown() then
		-- nothing missing: show the all-set line anyway
		panel.title:SetText("Raid buffs: all set")
		panel.sub:SetText(ROLE_NAME[RB.Role()] or "")
		for _, r in ipairs(rows) do r:Hide() end
		panel:SetHeight(44)
		panel:Show()
	end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
	"READY_CHECK", "BAG_UPDATE_DELAYED", "UNIT_INVENTORY_CHANGED", "PLAYER_DEAD", "PLAYER_UNGHOST", "PLAYER_ALIVE" }) do
	ev:RegisterEvent(e)
end
ev:RegisterUnitEvent("UNIT_AURA", "player")
ev:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_DISABLED" then
		if panel then panel:Hide() end
		return
	end
	if event == "READY_CHECK" then RB.dismissed = nil end
	if event == "GROUP_ROSTER_UPDATE" and not Read(IsInGroup) then RB.dismissed, RB.forced = nil, nil end
	RB:Queue()
end)
