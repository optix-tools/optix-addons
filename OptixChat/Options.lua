-- Optix Chat: settings, in the shared Optix window (/ochat or /optix chat).
local ADDON, ns = ...
local CH = ns.CH
local K = OptixKit
local KEY = "chat"

local function Sw(F, label, key, tip, after)
	return K:Switch(F, label,
		function() return CH.db[key] and true or false end,
		function(v) CH.db[key] = v end,
		function() if after then after() end CH.Refresh() end, nil, tip)
end
local function PCT(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end

local function BuildLook()
	local p = K:NewPage("Look", "The chat windows in the Optix night-sky style.")
	local F = p.frame
	p:Header("Windows")
	p:Add(Sw(F, "Style the chat windows", "skin",
		"The dark rounded panel, chip tabs, and rounded edit box. Turning this off fully needs a /reload."))
	p:Add(K:Slider(F, "Background", function() return CH.db.bgAlpha end,
		function(v) CH.db.bgAlpha = v; CH.Skin.All() end, 0, 1, 0.05, nil, PCT))
	p:Add(K:Choice(F, "Font", function() return CH.db.font end, function(v) CH.db.font = v end,
		{ { value = "optix", text = "Optix" }, { value = "game", text = "Game" } }, function() CH.Skin.All() end,
		"Optix uses the Outfit typeface. The size is still the one you pick for each window in the game's chat menu."))
	p:Add(Sw(F, "Edit box above the tabs", "editTop", "Off puts it under the chat window, where the game puts it."))
	p:Add(Sw(F, "Hide the chat buttons", "hideButtons",
		"The menu, channel, voice, and social buttons beside the chat. Slash commands still work."))
	p:Add(Sw(F, "Copy chip when you point at chat", "copyButton",
		"A small Copy chip in the corner of the chat window. /ochat copy does the same."))
	p:Finish()
	return p
end

local function BuildMessages()
	local p = K:NewPage("Messages", "How each chat line reads.")
	local F = p.frame
	p:Header("Names and channels")
	p:Add(K:Dropdown(F, "Channel names", function() return CH.db.channels end, function(v) CH.db.channels = v end,
		{ { value = "names", text = "Short: [Guild] [Trade]" }, { value = "letters", text = "Letters: [G] [2]" },
		  { value = "full", text = "Full: [2. Trade - City]" } }, function() CH.Refresh() end))
	p:Add(K:Dropdown(F, "Timestamps", function() return CH.db.stamps end, function(v) CH.db.stamps = v end,
		{ { value = "24", text = "14:05" }, { value = "24s", text = "14:05:09" }, { value = "12", text = "2:05 pm" },
		  { value = "off", text = "None" } }, function() CH.Refresh() end))
	p:Add(Sw(F, "Class colours for names", "classColors", "Every kind of chat shows names in their class colour."))
	p:Add(Sw(F, "No brackets around names", "noBrackets", "Randy: hi instead of [Randy]: hi."))
	p:Add(Sw(F, "Clickable web links", "links", "Web addresses turn blue; click one to get it ready to copy."))
	p:Header("Alerts")
	p:Add(Sw(F, "Highlight my name", "alertName", nil, function() CH.Msg.Rebuild() end))
	p:Add(Sw(F, "Sound when someone says them", "alertSound",
		"Plays the whisper sound and flashes the game's taskbar icon. Not more than once every few seconds."))
	p:Add(K:TextField(F, "More words to highlight", function() return CH.db.words end,
		function(v) CH.db.words = v or "" end, function() CH.Msg.Rebuild() end,
		"Separate them with commas, for example: lfm, healer, Deadmines"))
	p:Finish()
	return p
end

local function BuildHistory()
	local p = K:NewPage("History and copy", "Chat that's still there after a reload or a new login.")
	local F = p.frame
	p:Header("History")
	p:Add(Sw(F, "Keep chat across reloads", "history",
		"Each chat window shows its last lines again when you log in or /reload, between an \"earlier\" and a \"now\" line."))
	p:Add(K:Slider(F, "Lines per window", function() return CH.db.historyLines end,
		function(v) CH.db.historyLines = v end, 50, 500, 25))
	p:Add(Sw(F, "Keep whispers too", "historyWhispers", "Off leaves whispers out of the saved history."))
	p:Add(K:Button(F, "Forget the saved chat", function() CH.Msg.ClearHistory(); CH.Print("history cleared.") end, nil, false,
		"Clears what's saved. What's on screen now stays until you reload."))
	p:Note("History is kept in this character's saved variables on your computer only. Lines the game hides from addons during some fights aren't kept.")
	p:Finish()
	return p
end

K:Register(KEY, {
	title = "Chat", order = 30, slashWord = "chat", accent = CH.ACCENT, addon = ADDON,
	version = CH.version,
	canOpen = function() return CH.db ~= nil end,
	pages = {
		{ key = "look", label = "Look", build = BuildLook },
		{ key = "messages", label = "Messages", build = BuildMessages },
		{ key = "history", label = "History and copy", build = BuildHistory },
	},
	actions = {
		{ text = "Copy chat", onClick = function() CH.Copy.Show(CH.Current()) end, tip = "Opens the chat you're looking at as text you can copy." },
	},
	slash = function(rest) SlashCmdList.OPTIXCHAT(rest) end,
})
