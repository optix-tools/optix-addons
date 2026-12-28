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
	p:Add(K:Switch(F, "Gray quests", g, s, Redraw, "Too low to be worth much XP"))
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

local function Tr() return QL.Tracker.Settings() end
local function Tk(key) return function() return Tr()[key] end, function(v) Tr()[key] = v end end
local function TrRedraw() if QL.Tracker then QL.Tracker.ApplyOthers(); QL.Tracker:Update() end end

local function BuildTracker()
	local p = K:NewPage("Quest tracker", "Your quests on the right side of the screen, in place of Questie's tracker.")
	local F = p.frame
	p:Header("Tracker")
	p:Add(K:Switch(F, "Show the quest tracker", function() return Tr().shown end,
		function(v) QL.Tracker:Toggle(v and true or false) end))
	local g, s = Tk("locked")
	p:Add(K:Switch(F, "Lock it in place", g, s, TrRedraw, "Unlocked, drag its title to move it."))
	g, s = Tk("which")
	p:Add(K:Choice(F, "Show", g, s, { { value = "all", text = "All quests" }, { value = "watched", text = "Tracked only" } }, TrRedraw,
		"All quests in your log, or only the ones you track (shift-click in the quest log)."))
	g, s = Tk("order")
	p:Add(K:Dropdown(F, "Order", g, s, { { value = "log", text = "By zone" }, { value = "ready", text = "Ready to turn in first" },
		{ value = "near", text = "Closest first" } }, TrRedraw, nil,
		"By zone, as in your quest log; quests you can hand in first (closest first), then the rest by zone; or every quest by how close its next step is."))
	g, s = Tk("distance")
	p:Add(K:Switch(F, "Distance to each quest", g, s, TrRedraw, "How far away its next step is"))
	g, s = Tk("hideDone")
	p:Add(K:Switch(F, "Hide finished objectives", g, s, TrRedraw))
	p:Add(K:Button(F, "Reset its position", function() QL.Tracker.ResetPosition() end, nil, false, "Back to the top right, under the minimap."))
	p:Header("Other trackers")
	g, s = Tk("hideQuestie")
	p:Add(K:Switch(F, "Turn off Questie's tracker", g, s, TrRedraw,
		"Questie keeps its map pins and everything else. Turning this back off brings its tracker back after a /reload."))
	g, s = Tk("hideGame")
	p:Add(K:Switch(F, "Hide the game's quest tracker", g, s, TrRedraw))
	p:Header("Look")
	g, s = Tk("width")
	p:Add(K:Slider(F, "Width", g, s, 200, 400, 10, TrRedraw))
	g, s = Tk("maxHeight")
	p:Add(K:Slider(F, "Tallest it gets", g, s, 200, 900, 20, TrRedraw, function(v) return math.floor(v + 0.5) .. " px" end))
	g, s = Tk("scale")
	p:Add(K:Slider(F, "Scale", g, s, 0.6, 1.6, 0.05, TrRedraw, function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end))
	g, s = Tk("alpha")
	p:Add(K:Slider(F, "Background", g, s, 0, 1, 0.05, TrRedraw, function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end))
	p:Note("Click a quest for a waypoint to its next step, shift-click to link it, right-click to track, untrack, share, or abandon it. Click a zone to fold it. /questline tracker shows or hides it.")
	p:Finish()
	return p
end

local function Ar() return QL.Arrow.Settings() end
local function Ak(key) return function() return Ar()[key] end, function(v) Ar()[key] = v end end
local function ArRedraw() if QL.Arrow then QL.Arrow.TakeTomTom(); QL.Arrow.Show() end end

local function BuildArrow()
	local p = K:NewPage("Arrow", "An arrow that points the way to your waypoint, with how far it is and how long until you're there.")
	local F = p.frame
	p:Header("Arrow")
	local g, s = Ak("shown")
	p:Add(K:Switch(F, "Show the arrow", g, s, ArRedraw, "When you have a waypoint"))
	g, s = Ak("locked")
	p:Add(K:Switch(F, "Lock it in place", g, s, ArRedraw, "Unlocked, drag it to move it."))
	g, s = Ak("eta")
	p:Add(K:Switch(F, "Time until you're there", g, s, ArRedraw, "Worked out from how fast you're closing in"))
	g, s = Ak("arrive")
	p:Add(K:Slider(F, "Close enough counts as there", g, s, 3, 40, 1, ArRedraw, function(v) return math.floor(v + 0.5) .. " yd" end))
	g, s = Ak("scale")
	p:Add(K:Slider(F, "Scale", g, s, 0.6, 1.8, 0.05, ArRedraw, function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end))
	g, s = Ak("alpha")
	p:Add(K:Slider(F, "Opacity", g, s, 0.3, 1, 0.05, ArRedraw, function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end))
	p:Header("Waypoints from other addons")
	g, s = Ak("takeWay")
	p:Add(K:Switch(F, "Answer /way (before TomTom)", g, s, ArRedraw,
		"Same as TomTom's: /way 45 50 Title, /way Elwynn Forest 42 65, /way #1429 42 65, /way list, /way clear. Off hands /way back to TomTom."))
	g, s = Ak("takeTomTom")
	p:Add(K:Switch(F, "Take over TomTom's waypoints", g, s, ArRedraw,
		"Waypoints other addons (Questie, say) send to TomTom point the Optix arrow instead, and TomTom's arrow stays hidden."))
	p:Add(K:Button(F, "Clear all waypoints", function() QL.Arrow.Clear() end, nil, false))
	p:Add(K:Button(F, "Reset its position", function()
		Ar().point = nil
		if OptixArrowFrame then OptixArrowFrame:ClearAllPoints(); OptixArrowFrame:SetPoint("TOP", UIParent, "TOP", 0, -150) end
	end, nil, false))
	p:Note("Right-click the arrow to clear its waypoint, point to the next closest, or lock it. Click a quest in the tracker to point the arrow at it.")
	p:Finish()
	return p
end

K:Register(KEY, {
	title = "Questline", order = 50, slashWord = "questline", accent = { 0.949, 0.714, 0.196 },
	version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version"),
	pages = {
		{ key = "route", label = "Route", build = BuildRoute },
		{ key = "tracker", label = "Quest tracker", build = BuildTracker },
		{ key = "arrow", label = "Arrow", build = BuildArrow },
		{ key = "mini", label = "Mini guide", build = BuildMini },
	},
	actions = {
		{ text = "Open Questline", open = true, onClick = function() QL:Toggle() end, tip = "Your route, quest chains, and where to level: Questline has its own window." },
	},
	titan = {
		{ text = function() return (QL.Tracker and QL.Tracker.Settings().shown) and "Hide the quest tracker" or "Show the quest tracker" end,
			onClick = function() if QL.Tracker then QL.Tracker:Toggle() end end },
		{ text = function() return (QL.Mini and QL.Mini.Settings().shown) and "Hide the mini guide" or "Show the mini guide" end,
			onClick = function() if QL.Mini then QL.Mini:Toggle() end end },
		{ text = "What next? (your route)", onClick = function() QL:ShowNext() end },
		{ text = "Clear all waypoints", onClick = function() if QL.Arrow then QL.Arrow.Clear() end end },
	},
	slash = function(rest) SlashCmdList.OPTIXQUESTLINE(rest) end,
})
K:Alias("quests", KEY)
K:Alias("quest", KEY)
K:Alias("oq", KEY)
