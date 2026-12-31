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
	local p = K:NewPage("Window", "Chat laid out like Teams: channels and whispers down the side, the conversation on the right.")
	local F = p.frame
	p:Header("Chat window")
	p:Add(K:Choice(F, "Layout", function() return CH.db.mode end, function(v) CH.db.mode = v end,
		{ { value = "window", text = "Optix window" }, { value = "classic", text = "Game's windows" } },
		function() CH.Print("the new layout takes effect after a /reload.") end,
		"Optix window: one window with a sidebar of channels and whispers. Game's windows: the game's own chat windows and tabs, restyled. Needs a /reload."))
	p:Add(K:Slider(F, "Background", function() return CH.db.bgAlpha end,
		function(v) CH.db.bgAlpha = v; CH.Refresh() end, 0, 1, 0.05, nil, PCT))
	p:Add(K:Choice(F, "Font", function() return CH.db.font end, function(v) CH.db.font = v end,
		{ { value = "optix", text = "Optix" }, { value = "game", text = "Game" } }, function() CH.Refresh() end,
		"Optix uses the Outfit typeface."))
	p:Add(K:Slider(F, "Text size", function() return CH.db.fontSize end,
		function(v) CH.db.fontSize = v; CH.Refresh() end, 10, 18, 1))
	p:Add(K:Slider(F, "Window scale", function() return CH.db.win.scale or 1 end,
		function(v) CH.db.win.scale = v; CH.Refresh() end, 0.7, 1.4, 0.05, nil, PCT))
	p:Add(K:Switch(F, "Lock the window", function() return CH.db.win.locked end, function(v) CH.db.win.locked = v end,
		nil, nil, "Stops the window moving or resizing. Drag its top bar to move it; drag the bottom-right corner to resize it."))
	p:Add(Sw(F, "Whispers above channels", "whispersFirst",
		"Puts Whispers at the top of the sidebar, newest first. Right-click a channel to put it in a group; click a group to fold it away."))
	p:Add(Sw(F, "Unread counts for Loot, Combat, and System", "quietUnread",
		"Off: those three just go bold. Your name always shows an @ wherever it's said."))
	p:Add(K:Button(F, "Reset the window", function() CH.Win.Reset() end, nil, false, "Back to the bottom-left corner at its normal size."))
	p:Header("Game's windows layout")
	p:Note("These apply when Layout is set to Game's windows.")
	p:Add(Sw(F, "Style the chat windows", "skin",
		"The dark rounded panel, chip tabs, and rounded edit box. Turning this off fully needs a /reload."))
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
	p:Add(Sw(F, "Class colors for names", "classColors", "Every kind of chat shows names in their class color."))
	p:Header("Combat channel")
	p:Add(K:Choice(F, "Combat shows", function() return CH.db.combatView or "everyone" end, function(v) CH.db.combatView = v end,
		{ { value = "everyone", text = "Everyone" }, { value = "mine", text = "My actions" }, { value = "me", text = "Done to me" } },
		function() pcall(CH.Win.CombatView) end,
		"Everyone: all damage, healing, and casts in the combat log. My actions: what you do. Done to me: what's done to you. This sets the game's own combat log filter too, and takes effect after a /reload."))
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
		"Each channel and whisper shows its last lines again when you log in or /reload, between an \"earlier\" and a \"now\" line."))
	p:Add(K:Slider(F, "Lines kept per channel", function() return CH.db.historyLines end,
		function(v) CH.db.historyLines = v end, 50, 500, 25))
	p:Add(K:Button(F, "Forget the saved chat", function() CH.Msg.ClearHistory(); CH.Print("history cleared.") end, nil, false,
		"Clears what's saved. What's on screen now stays until you reload."))
	p:Header("What to keep")
	p:Note("Guild and whispers are worth keeping; busy public channels like Trade and General would save a lot of lines nobody reads again. Turning one off also forgets what's saved for it.")
	local function Keep(label, key, tip)
		p:Add(K:Switch(F, label, function() return CH.db.keep[key] == true end, function(v) CH.db.keep[key] = v and true or false end,
			function() if CH.Win and CH.Win.PruneHistory then CH.Win.PruneHistory() end end, nil, tip))
	end
	Keep("Guild", "guild")
	Keep("Whispers", "whispers", "Your whisper conversations, and the list of people in the sidebar.")
	Keep("Officers", "officer")
	Keep("Party", "party")
	Keep("Raid", "raid")
	Keep("Instance", "instance")
	Keep("Nearby", "nearby", "Say, yell, and emotes around you.")
	Keep("Trade, General, and other channels", "channels", "Every numbered channel you've joined.")
	Keep("Loot", "loot")
	Keep("System", "system", "Game and addon messages.")
	p:Note("Combat isn't kept: it's far too busy. History is kept in this character's saved variables on your computer only. Lines the game hides from addons during some fights aren't kept.")
	p:Finish()
	return p
end

K:Register(KEY, {
	title = "Chat", order = 30, slashWord = "chat", accent = CH.ACCENT, addon = ADDON,
	version = CH.version,
	canOpen = function() return CH.db ~= nil end,
	pages = {
		{ key = "look", label = "Window", build = BuildLook },
		{ key = "messages", label = "Messages", build = BuildMessages },
		{ key = "history", label = "History and copy", build = BuildHistory },
	},
	actions = {
		{ text = "Copy chat", onClick = function() SlashCmdList.OPTIXCHAT("copy") end, tip = "Shows the chat you're looking at as text you can select with the mouse and copy." },
	},
	slash = function(rest) SlashCmdList.OPTIXCHAT(rest) end,
})
