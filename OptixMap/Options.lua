-- Optix Map: settings, in the shared Optix window
-- (/optix map, /omap options, or the gear in the map's title bar).
local ADDON, ns = ...
local K = OptixKit
local O = {}
ns.Options = O
local KEY = "map"

local function Redraw() if ns.Redraw then ns.Redraw() end end
local function Pins() if ns.Pins then ns.Pins.Refresh() end end
-- a switch bound to ns.db[key] (or ns.db.show[key]); missing counts as on unless offByDefault
local function DBSwitch(F, label, path, after, tip, offByDefault)
	local t, k = ns, nil
	local function tbl() return path:find("^show%.") and ns.db.show or ns.db end
	k = path:gsub("^show%.", "")
	return K:Switch(F, label,
		function() local v = tbl()[k]; if v == nil then return not offByDefault end return v and true or false end,
		function(v) tbl()[k] = v end,
		function() if after then after() end Redraw() end, nil, tip)
end
local function PCT(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end
local function Yards(v)
	return string.format("%s yd  (%.1f mi)", BreakUpLargeNumbers and BreakUpLargeNumbers(v) or v, v / 1760)
end

local function BuildGeneral()
	local p = K:NewPage("General", "How the map opens and where it sits.")
	local F = p.frame
	p:Header("Opening")
	p:Add(K:Slider(F, "Opening zoom (across)", function() return ns.db.openYards end,
		function(v) ns.db.openYards = v; if ns.ApplyOpenZoom then ns.ApplyOpenZoom() end end, 400, 6000, 100, nil, Yards))
	p:Add(DBSwitch(F, "Open at my last close-up zoom instead", "rememberZoom", nil,
		"When on, the map opens at the zoom you last used close up. When off, it always opens at the opening zoom.", true))
	p:Add(DBSwitch(F, "Use Optix Map instead of Blizzard's map", "ownM", function() ns.ApplyBinding() end,
		"On: the M key, quests clicked in the tracker and anything else that opens Blizzard's map open Optix Map instead. Off gives them back to Blizzard's map; /omap still opens Optix Map.", true))
	p:Add(DBSwitch(F, "Move aside for game windows", "makeRoom", function() if ns.MakeRoom then ns.MakeRoom() end end,
		"When a window opens over the map on the left (quests, your character, professions, the spellbook, a vendor and the like, with any addon panel docked beside it), the map slides to its right, and goes back when it closes."))
	p:Header("Window")
	p:Add(K:Slider(F, "Window scale", function() return ns.db.scale end,
		function(v) ns.db.scale = v; if OptixMapFrame then OptixMapFrame:SetScale(v) end end, 0.6, 1.5, 0.05, nil, PCT))
	p:Add(K:Button(F, "Reset the window", function() SlashCmdList.OPTIXMAP("reset") end, nil, false,
		"Puts the map back in the middle of the screen at its normal size."))
	p:Finish()
	return p
end

local function BuildLayers()
	local p = K:NewPage("On the map", "What the map draws.")
	local F = p.frame
	p:Header("Land and labels")
	p:Add(DBSwitch(F, "Terrain close up", "terrain", nil, "The game's real terrain when you zoom in. Off shows Blizzard's painted map at every zoom.", true))
	p:Add(DBSwitch(F, "Water, lava and slime", "water", nil, "Colors the sea, lakes, rivers, lava and slime from the game's own map files, close up."))
	p:Add(DBSwitch(F, "Zone names", "labels", nil, nil, true))
	p:Header("People and places")
	p:Add(DBSwitch(F, "Party and raid members", "show.group"))
	p:Add(DBSwitch(F, "Flight paths", "show.flights", Pins, nil, true))
	p:Add(DBSwitch(F, "Boats and zeppelins", "show.transports", Pins))
	p:Add(DBSwitch(F, "Dungeon and raid entrances", "show.instances", Pins))
	p:Add(DBSwitch(F, "Your corpse (while you're dead)", "show.corpse", Pins))
	p:Add(DBSwitch(F, "Your notes", "show.notes", Pins, "Right-click the map to add one."))
	p:Header("Dungeons")
	p:Add(DBSwitch(F, "Boss list on dungeon maps", "bossPanel", function() if ns.Dungeon then ns.Dungeon.FillPanel() end end))
	p:Add(DBSwitch(F, "Boss names in dungeons", "bossNames"))
	p:Finish()
	return p
end

local function BuildQuests()
	local p = K:NewPage("Quests", "Quest givers, your quests, and the areas to do them in.")
	local F = p.frame
	local blobs = function() if ns.Quests then ns.Quests.DrawBlobs() end end
	p:Header("Markers")
	p:Add(DBSwitch(F, "Quests (Questie)", "show.quests", Pins, nil, true))
	p:Add(DBSwitch(F, "My quests (Blizzard's markers)", "show.questlog", Pins))
	p:Add(DBSwitch(F, "Only quests you can pick up now", "show.gameOffers", Pins,
		"On: the \"!\" come from the game, so quests whose earlier steps you haven't done don't show. In a zone the game lists nothing for, Questie's \"!\" are shown. Off: always Questie's."))
	p:Add(DBSwitch(F, "Quest log beside the map", "questPanel", function() if ns.Quests then ns.Quests.FillPanel() end end))
	p:Header("Quest areas")
	p:Add(DBSwitch(F, "The area of the quest you hover or pick", "show.questAreas", blobs))
	p:Add(DBSwitch(F, "Every tracked quest's area too", "trackedAreas", blobs, nil, true))
	p:Add(K:Slider(F, "Area shading", function() return ns.db.areaFill or 0.15 end,
		function(v) ns.db.areaFill = v; if ns.Quests and ns.Quests.SetAreaFill then ns.Quests.SetAreaFill() end end, 0, 0.6, 0.05, nil, PCT))
	p:Finish()
	return p
end

local MODES = { { value = "auto", text = "If I have the skill" }, { value = true, text = "Always" }, { value = false, text = "Off" } }
local function BuildTravel()
	local p = K:NewPage("Paths and gathering", "The safest way to a marked spot, and herbs, ore and fishing pools.")
	local F = p.frame
	p:Header("Paths")
	p:Add(DBSwitch(F, "Safest path to a marked spot", "show.path"))
	p:Add(DBSwitch(F, "Show that path on the minimap too", "show.pathMini"))
	p:Note("Right-click the map to point the arrow at a spot or add a note there. /omap unmark clears a marked spot.")
	p:Header("Gathering")
	for _, it in ipairs({ { "Herbs", "herbs" }, { "Ore", "ore" }, { "Fishing pools", "pools" } }) do
		local k = it[2]
		p:Add(K:Choice(F, it[1], function() return ns.db.show[k] end, function(v) ns.db.show[k] = v end, MODES, Pins))
	end
	p:Finish()
	return p
end

K:Register(KEY, {
	title = "Map", order = 40, slashWord = "map", accent = { 0.498, 0.839, 0.690 },
	version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version"),
	canOpen = function() return ns.db ~= nil end,
	pages = {
		{ key = "general", label = "General", build = BuildGeneral },
		{ key = "layers", label = "On the map", build = BuildLayers },
		{ key = "quests", label = "Quests", build = BuildQuests },
		{ key = "travel", label = "Paths and gathering", build = BuildTravel },
	},
	actions = {
		{ text = "Open the map", open = true, onClick = function() if ns.Toggle then ns.Toggle() end end, tip = "The map has its own window. Click to open it." },
	},
	slash = function(rest) SlashCmdList.OPTIXMAP(rest) end,
})

function O.Toggle() K:Toggle(KEY) end

-- also listed under Options > AddOns, as a button that opens these settings
if Settings and Settings.RegisterCanvasLayoutCategory then
	local panel = CreateFrame("Frame")
	local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	b:SetSize(200, 26)
	b:SetPoint("TOPLEFT", 16, -16)
	b:SetText("Open Optix Map settings")
	b:SetScript("OnClick", function()
		if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
		K:Open(KEY)
	end)
	local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, "Optix Map")
	if ok and cat then pcall(Settings.RegisterAddOnCategory, cat) end
end
