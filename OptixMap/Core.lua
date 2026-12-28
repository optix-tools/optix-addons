-- Optix Map: settings, slash commands, and the M key.
local ADDON, ns = ...
ns.name = ADDON

local DEFAULTS = {
	point = { "CENTER", "CENTER", 0, 40 },
	width = 960, height = 660,
	scale = 1,
	alpha = 1,
	follow = true,
	ownM = true,         -- M opens Optix Map instead of Blizzard's map
	zoom = {},           -- [instance] = pixels per yard
	labels = true,
	openYards = 1100,
	areaFill = 0.15,
	makeRoom = true,     -- slide aside for a quest or gossip window opening over the map     -- how solid the highlighted quest area is (the outline stays strong)    -- the map opens around you this many yards across
	rememberZoom = false,
	terrain = true,
	water = true,
	show = { group = true, instances = true, corpse = true, quests = true, questlog = true, questAreas = true, flights = true, transports = true, path = true, pathMini = true, gameOffers = true, herbs = "auto", ore = "auto", pools = "auto" },
	taxi = {},           -- [character] = { [flight path] = true } once seen at a flight master
}

local function Fill(db, def)
	for k, v in pairs(def) do
		if type(v) == "table" then
			if type(db[k]) ~= "table" then db[k] = {} end
			Fill(db[k], v)
		elseif db[k] == nil then
			db[k] = v
		end
	end
end

function ns.Print(msg) print("|cff5cabffOptix Map|r: " .. msg) end

-- the M key: an override binding while ownM is on, so Blizzard's map stays on its own
-- key in the key bindings and comes back the moment this is turned off
local owner = CreateFrame("Frame")
local toggle = CreateFrame("Button", "OptixMapToggleButton", UIParent)
toggle:SetScript("OnClick", function() ns.Toggle() end)
local pendingBind
function ns.ApplyBinding()
	if InCombatLockdown() then pendingBind = true return end
	pendingBind = false
	ClearOverrideBindings(owner)
	if ns.db.ownM then
		for _, key in ipairs({ GetBindingKey("TOGGLEWORLDMAP") }) do
			if key then SetOverrideBindingClick(owner, true, key, "OptixMapToggleButton") end
		end
	end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("UPDATE_BINDINGS")
ev:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" and arg == ADDON then
		OptixMapDB = OptixMapDB or {}
		Fill(OptixMapDB, DEFAULTS)
		ns.db = OptixMapDB
	elseif event == "PLAYER_LOGIN" then
		ns.ApplyBinding()
		if ns.OnLogin then ns.OnLogin() end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pendingBind then ns.ApplyBinding() end
	elseif event == "UPDATE_BINDINGS" then
		if ns.db and not InCombatLockdown() then ns.ApplyBinding() end
	end
end)

SLASH_OPTIXMAP1 = "/omap"
SLASH_OPTIXMAP2 = "/optixmap"
SlashCmdList.OPTIXMAP = function(msg)
	msg = strtrim((msg or ""):lower())
	if msg == "m" or msg == "key" then
		ns.db.ownM = not ns.db.ownM
		ns.ApplyBinding()
		ns.Print("the M key now opens " .. (ns.db.ownM and "Optix Map" or "Blizzard's map") .. ".")
	elseif msg == "city" then
		if ns.CityReport then ns.CityReport() end
	elseif msg == "room" then
		if ns.RoomReport then ns.RoomReport() end
		if ns.MakeRoom then ns.MakeRoom() end
	elseif msg == "offers" then
		-- what the game says you can pick up here, against Questie's "!"
		local map = C_Map.GetBestMapForUnit("player")
		local list = ns.Pins and ns.Pins.Offers and ns.Pins.Offers(map)
		if not (C_QuestLine and C_QuestLine.GetAvailableQuestLines) then
			ns.Print("this game has no list of available quests; Questie's are shown.")
		elseif not list then
			ns.Print("the game lists no quests to pick up here (yet); Questie's \"!\" are shown for this zone. Try again in a few seconds.")
		else
			ns.Print(#list .. " quests you can pick up in this zone, by the game:")
			for _, o in ipairs(list) do print(string.format("   %s (%d)", o[4] or "?", o[1])) end
		end
	elseif msg == "unmark" or msg == "clear" then
		if OptixMap and OptixMap.Unmark then OptixMap.Unmark() end
		ns.Print("marked spot cleared.")
	elseif msg == "reset" then
		ns.db.point = { "CENTER", "CENTER", 0, 40 }
		ns.db.width, ns.db.height, ns.db.scale = 960, 660, 1
		if ns.ResetWindow then ns.ResetWindow() end
		ns.Print("window reset.")
	elseif msg == "config" or msg == "options" or msg == "opt" then
		if ns.Options then ns.Options.Toggle() end
	elseif msg == "mem" then
		UpdateAddOnMemoryUsage()
		ns.Print(string.format("%.0f KB of memory, %d textures in use.", GetAddOnMemoryUsage(ADDON), ns.TextureCount and ns.TextureCount() or 0))
	elseif msg == "quests" or msg == "flights" then
		ns.db.show[msg] = not ns.db.show[msg]
		if ns.Pins then ns.Pins.Refresh() end
		ns.Print(msg .. " " .. (ns.db.show[msg] and "on" or "off") .. ".")
	elseif msg == "herbs" or msg == "ore" or msg == "pools" then
		local v = ns.db.show[msg]
		ns.db.show[msg] = (v == "auto" and true) or (v == true and false) or "auto"
		if ns.Pins then ns.Pins.Refresh() end
		ns.Print(msg .. ": " .. ((ns.db.show[msg] == "auto" and "shown if you have the skill") or (ns.db.show[msg] and "always shown") or "off") .. ".")
	elseif msg == "debug" then
		ns.debug = not ns.debug
		ns.Print("debug " .. (ns.debug and "on" or "off") .. ".")
	elseif msg == "help" or msg == "?" then
		ns.Print("/omap opens the map. /omap m switches the M key between Optix Map and Blizzard's map. /omap reset puts the window back. /omap unmark clears a marked spot. /omap options opens the options. /omap mem shows its memory.")
	else
		ns.Toggle()
	end
end
