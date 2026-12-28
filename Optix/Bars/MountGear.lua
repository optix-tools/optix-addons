-- Optix Bars: put on one gear set when you mount and another when you get off, however you get
-- off (clicked off, knocked off, attacked). The game won't change gear while you cast, so a
-- mount macro can't do it in one click; this waits for you to be mounted, then swaps. In combat
-- the swap waits until combat ends. Set names live under Behavior in /optixbars.
local ADDON, root = ...
local ns = root.Bars
local M = {}
ns.MountGear = M

local was, pending

local function SetID(name)
	if not (C_EquipmentSet and C_EquipmentSet.GetEquipmentSetID and name) then return end
	name = strtrim(name)
	if name == "" then return end
	local ok, id = pcall(C_EquipmentSet.GetEquipmentSetID, name)
	if ok and id then return id end
end

local function Wear(name)
	local id = SetID(name)
	if not id then pending = nil return end
	if InCombatLockdown() or UnitIsDeadOrGhost("player") then pending = name return end
	pending = nil
	pcall(C_EquipmentSet.UseEquipmentSet, id)
end

local function Mounted()
	local ok, m = pcall(IsMounted)
	if not ok or (issecretvalue and issecretvalue(m)) then return nil end
	return m and true or false
end

function M.Check()
	local g = ns.db and ns.db.global
	if not (g and g.mountGear) then was = nil return end
	local m = Mounted()
	if m == nil then return end
	if was == nil then was = m return end
	if m ~= was then
		was = m
		Wear(m and g.mountSet or g.groundSet)
	end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_UNGHOST", "PLAYER_ALIVE" }) do
	pcall(ev.RegisterEvent, ev, e)
end
pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player")
ev:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_ENTERING_WORLD" then was = nil end
	if pending and not InCombatLockdown() and not UnitIsDeadOrGhost("player") then
		-- whatever was waiting, as long as you're still mounted (or not) the same way
		local g = ns.db and ns.db.global
		if g and g.mountGear then
			local m = Mounted()
			Wear(m and g.mountSet or g.groundSet)
		else pending = nil end
	end
	M.Check()
end)
-- (a slow check too, for a client that doesn't say when you mount)
C_Timer.NewTicker(1, M.Check)
