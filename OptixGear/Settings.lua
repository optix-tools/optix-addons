-- Optix Gear Inspector: settings, in the shared Optix window (/optix gear)
local ADDON, ns = ...
local G = ns.G
local K = OptixKit
local KEY = "gear"

local function Again() if G.ready and G.Refresh then G:Refresh(true) end end
local function DB(k) return function() return G.db[k] end, function(v) G.db[k] = v end end

local function BuildGeneral()
	local p = K:NewPage("General", "Scoring your gear for your talents and the way you play.")
	local F = p.frame
	p:Header("Play style")
	local items = { { value = "", text = "Follow my talents" } }
	for _, c in ipairs(G.Weights:Choices()) do items[#items + 1] = { value = c.key, text = c.title } end
	p:Add(K:Dropdown(F, "Score my gear for", function() return G.cdb.style or "" end,
		function(v) G.cdb.style = (v ~= "" and v) or nil end, items, Again))
	p:NewRow()
	local cur = G.Weights:Current()
	p:Note((cur.note and cur.note ~= "" and cur.note) or "Following your talents picks the style that fits the tree you've spent the most points in.")
	p:Header("Telling you")
	local g, s = DB("toast")
	p:Add(K:Switch(F, "A note when I pick up an upgrade", g, s))
	g, s = DB("tooltip")
	p:Add(K:Switch(F, "Score on item tooltips", g, s, nil, "How much better or worse for you"))
	p:Add(K:Switch(F, "Include gear in my bank", function() return G.db.bank ~= false end,
		function(v) G.db.bank = v end, Again, "Noted each time you visit a banker"))
	g, s = DB("showAll")
	p:Add(K:Switch(F, "Show every slot, not just upgrades", g, s, function() if G.UI and G.UI.Render then G.UI:Render() end end))
	local n = 0
	for _ in pairs(G.db.ignore or {}) do n = n + 1 end
	p:Add(K:Button(F, n > 0 and string.format("Suggest %d item%s again", n, n == 1 and "" or "s") or "No items set aside", function()
		G.db.ignore = {}
		Again()
		K:Rebuild(KEY, "general")
	end, nil, false, "Items you clicked \"Not for me\" on come back into the upgrade suggestions."))
	p:Finish()
	return p
end

local function BuildBis()
	local P = G.Planner
	local p = K:NewPage("Best in slot", "Where the gear you're after can come from, and how far ahead to look.")
	local F = p.frame
	p:Header("Sources")
	local kinds = P:Kinds()
	for _, k in ipairs(P.KINDS) do
		p:Add(K:Switch(F, k.label, function() return P:Kinds()[k.key] end, function(v) P:Kinds()[k.key] = v end, Again))
	end
	p:Header("Choices")
	p:Add(K:Slider(F, "Look this many levels ahead", function() return G.cdb.ahead or 0 end,
		function(v) G.cdb.ahead = v end, 0, 10, 1, Again, function(v) v = math.floor(v + 0.5); return v == 0 and "My level" or ("+" .. v) end))
	p:Add(K:Choice(F, "Choices per slot", function() return G.cdb.options or 5 end, function(v) G.cdb.options = v end,
		{ { value = 3, text = "3" }, { value = 4, text = "4" }, { value = 5, text = "5" } }, Again))
	local n = 0
	for _ in pairs(P:Skipped()) do n = n + 1 end
	p:Add(K:Button(F, n > 0 and string.format("Bring back %d left-out item%s", n, n == 1 and "" or "s") or "Nothing left out", function()
		local sk = P:Skipped()
		for id in pairs(sk) do sk[id] = nil end
		Again()
		K:Rebuild(KEY, "bis")
	end, nil, false, "Items you right-clicked as can't-get come back into the suggestions."))
	p:Header("Gear Inspector's own notes")
	p:Add(K:Switch(F, "Note where gear comes from as I play", function() return G.db.record ~= false end,
		function(v) G.db.record = v end, nil, "Vendors, quest rewards and drops"))
	local c = G.Recorder and G.Recorder:Counts() or {}
	local seen, crafted = 0, 0
	if G.Sources then seen, crafted = G.Sources:Coverage() end
	p:Note(string.format("Optix knows %d crafted items from the game's own data, and you've noted %d items so far: %d sold by vendors, %d quest rewards and %d drops, from %d creatures and chests. Until its notes fill in, GearQuest Forever and Forever Leveling BiS are asked too, when they're installed.",
		crafted, seen, c.vendor or 0, c.quest or 0, c.drop or 0, c.kills or 0))
	p:Finish()
	return p
end

K:Register(KEY, {
	title = "Gear Inspector", order = 30, slashWord = "gear", accent = { 0.612, 0.816, 1.0 },
	version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version"),
	canOpen = function() return G.db ~= nil end,
	onOpen = function()
		local m = K.modules[KEY]
		for id, pg in pairs(m.built) do pg.frame:Hide(); m.built[id] = nil; if K.current == pg then K.current = nil end end
	end,
	pages = {
		{ key = "general", label = "General", build = BuildGeneral },
		{ key = "bis", label = "Best in slot", build = BuildBis },
	},
	actions = {
		{ text = "Open Gear Inspector", open = true, onClick = function() if G.UI then G.UI:Toggle() end end, tip = "Your upgrades and best in slot: Gear Inspector has its own window." },
	},
	titan = {
		{ text = "Equip every upgrade", onClick = function() if G.UI then G.UI:EquipAll() end end },
	},
	slash = function(rest) SlashCmdList.OPTIXGEAR(rest) end,
})
