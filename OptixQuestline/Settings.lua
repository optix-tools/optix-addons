-- Optix Questline: settings, in the shared Optix window (/optix questline)
local ADDON, QL = ...
local K = OptixKit
local KEY = "questline"

local function Route() return QL.Route.Settings() end
local function Mini() return QL.Mini.Settings() end
local function Redraw()
	if QL.Render then pcall(QL.Render, QL) end
	if QL.Mini and QL.Mini.Update then pcall(QL.Mini.Update, QL.Mini) end
end
local function R(key) return function() return Route()[key] end, function(v) Route()[key] = v end end
local function Mn(key) return function() return Mini()[key] end, function(v) Mini()[key] = v end end

local function BuildRoute()
	local p = K:NewPage("Route", "How Questline picks and orders your next quests.")
	local F = p.frame
	p:Header("Order")
	local g, s = R("sort")
	p:Add(K:Dropdown(F, "Sort the route by", g, s, {
		{ value = "ROUTE", text = "Best route (most XP for the least running)" }, { value = "XP", text = "Most XP" },
		{ value = "DISTANCE", text = "Closest" }, { value = "LEVEL", text = "Lowest level" } }, Redraw))
	g, s = R("scope")
	p:Add(K:Choice(F, "Where", g, s, { { value = "ZONE", text = "This zone" }, { value = "CONTINENT", text = "Anywhere" } }, Redraw,
		"This zone only, or anywhere you can walk to on this continent."))
	g, s = R("maxAbove")
	p:Add(K:Slider(F, "Highest quest level above mine", g, s, 0, 10, 1, Redraw, function(v) return "+" .. math.floor(v + 0.5) end))
	g, s = R("steps")
	p:Add(K:Slider(F, "Route length", g, s, 5, 40, 1, Redraw, function(v) return math.floor(v + 0.5) .. " stops" end))
	p:Header("Leave out")
	g, s = R("skipElite")
	p:Add(K:Switch(F, "Elite (+) quests", g, s, Redraw, "Group quests"))
	g, s = R("skipDungeon")
	p:Add(K:Switch(F, "Dungeon and raid quests", g, s, Redraw))
	g, s = R("hideGrey")
	p:Add(K:Switch(F, "Grey quests", g, s, Redraw, "Too low to be worth much XP"))
	p:Add(K:Button(F, "Bring skipped quests back", function() SlashCmdList.OPTIXQUESTLINE("unskip") end, nil, false,
		"Quests you right-clicked and skipped come back into your route."))
	p:Finish()
	return p
end

local function BuildMini()
	local p = K:NewPage("Mini guide", "The small always-on guide with your next few stops.")
	local F = p.frame
	p:Header("Guide")
	p:Add(K:Switch(F, "Show the mini guide", function() return Mini().shown end,
		function(v) QL.Mini:Toggle(v and true or false) end))
	local g, s = Mn("locked")
	p:Add(K:Switch(F, "Lock it in place", g, s, Redraw))
	g, s = Mn("steps")
	p:Add(K:Slider(F, "Stops shown", g, s, 1, 10, 1, Redraw))
	g, s = Mn("showAlong")
	p:Add(K:Switch(F, "Quests along the way", g, s, Redraw, "Up to three on your path"))
	g, s = Mn("autoArrow")
	p:Add(K:Switch(F, "Waypoint to my next stop", g, s, Redraw, "Sets the arrow automatically"))
	p:Header("Look")
	g, s = Mn("scale")
	p:Add(K:Slider(F, "Scale", g, s, 0.6, 1.6, 0.05, Redraw, function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end))
	g, s = Mn("alpha")
	p:Add(K:Slider(F, "Background opacity", g, s, 0.2, 1, 0.02, Redraw, function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end))
	p:Finish()
	return p
end

K:Register(KEY, {
	title = "Questline", order = 50, slashWord = "questline", accent = { 0.949, 0.714, 0.196 },
	version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version"),
	pages = {
		{ key = "route", label = "Route", build = BuildRoute },
		{ key = "mini", label = "Mini guide", build = BuildMini },
	},
	actions = {
		{ text = "Open Questline", open = true, onClick = function() QL:Toggle() end, tip = "Your route, quest chains, and where to level: Questline has its own window." },
	},
	titan = {
		{ text = function() return (QL.Mini and QL.Mini.Settings().shown) and "Hide the mini guide" or "Show the mini guide" end,
			onClick = function() if QL.Mini then QL.Mini:Toggle() end end },
		{ text = "What next? (your route)", onClick = function() QL:ShowNext() end },
	},
	slash = function(rest) SlashCmdList.OPTIXQUESTLINE(rest) end,
})
K:Alias("quests", KEY)
K:Alias("quest", KEY)
K:Alias("oq", KEY)
