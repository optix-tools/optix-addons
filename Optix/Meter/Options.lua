-- Optix Meter: its page in the Optix settings window (/optix meter)
local ADDON, root = ...
local K = OptixKit
local MT = root.Meter
local KEY = "meter"

local function DB(k)
	return function() return MT.db and MT.db[k] end, function(v) MT.db[k] = v; MT:Apply() end
end

local function Build()
	local p = K:NewPage("Meter", "Damage, healing, and more, from the game's own meter, in the Optix look.")
	local F = p.frame
	p:Header("Window")
	p:Add(K:Switch(F, "Show the meter", DB("enabled")))
	p:Add(K:Switch(F, "Lock it in place", DB("locked")))
	p:Add(K:Switch(F, "Only in a group", DB("hideOutOfGroup")))
	p:Add(K:Switch(F, "Only in combat", DB("hideOutOfCombat")))
	local g, s = DB("scale")
	p:Add(K:Slider(F, "Size", g, s, 0.6, 1.6, 0.05, nil, function(v) return math.floor(v * 100 + 0.5) .. "%" end))
	g, s = DB("alpha")
	p:Add(K:Slider(F, "Background (after /reload)", g, s, 0.3, 1, 0.05, nil, function(v) return math.floor(v * 100 + 0.5) .. "%" end))

	p:Header("Bars")
	g, s = DB("rowHeight")
	p:Add(K:Slider(F, "Bar height", g, s, 14, 30, 1))
	g, s = DB("fontSize")
	p:Add(K:Slider(F, "Text size", g, s, 9, 16, 1))
	p:Add(K:Switch(F, "Class colors", DB("classColors")))
	p:Add(K:Switch(F, "Rank numbers", DB("showRank")))
	p:Add(K:Switch(F, "Per second (or total, on DPS and HPS)", DB("showRate")))
	p:Add(K:Switch(F, "Share of the total", DB("showPercent")))

	p:Add(K:Switch(F, "Start fresh in each new instance", DB("resetOnInstance")))

	p:Header("Showing")
	local kinds = {}
	for _, k in ipairs(MT.KINDS) do if MT.KindOK(k) then kinds[#kinds + 1] = { value = k.key, text = k.title } end end
	if #kinds > 0 then
		p:Add(K:Dropdown(F, "What it shows", function() return MT.db.kind end, function(v) MT.db.kind = v; MT:Update() end, kinds, nil, "list"))
	end
	p:Add(K:Choice(F, "Which fight", function() return MT.db.fight end, function(v) MT.db.fight = v; MT:Update() end,
		{ { value = "current", text = "This fight" }, { value = "overall", text = "Overall" } }))
	p:Note("Click the meter's title to change what it shows, and the chip beside it for this fight or overall. "
		.. "During a fight the game seals the numbers: bars and amounts still move, and the share and per-second figures fill in when it ends. "
		.. "It reads the same numbers as the game's own meter and Details, so you can turn those off and use this one, or keep both.")
	p:Finish()
	return p
end

K:Register(KEY, {
	title = "Meter", order = 15, slashWord = "meter", accent = { 1, 0.71, 0.36 }, version = root.version,
	canOpen = function() return MT.db ~= nil end,
	pages = { { key = "general", label = "Meter", build = Build } },
	actions = {
		{ text = function() return MT.db and MT.db.enabled and "Hide the meter" or "Show the meter" end, onClick = function() MT:Toggle() end },
		{ text = "Report to chat", onClick = function() MT:ToggleReport() end },
	},
	titan = {
		{ text = function() return MT.db and MT.db.enabled and "Hide the meter" or "Show the meter" end, onClick = function() MT:Toggle() end },
		{ text = "Report the meter to chat", onClick = function() MT:ToggleReport() end },
	},
	-- /optix meter: show or hide it; /optix meter report [kind] [channel]: to chat
	slash = function(rest)
		local word, more = (rest or ""):match("^(%S*)%s*(.*)$")
		if word == "report" then MT.ReportSlash(more)
		elseif word == "show" or word == "hide" or word == "toggle" then
			MT.db.enabled = (word == "show") or (word == "toggle" and not MT.db.enabled); MT:Apply()
		else K:Open(KEY) end
	end,
})
