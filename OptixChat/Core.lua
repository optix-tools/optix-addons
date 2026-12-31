-- Optix Chat
-- Restyles the game's own chat windows in the Optix night-sky look and makes
-- them easier to read: shorter channel names, timestamps, class colors,
-- clickable web links, your name highlighted, and chat kept across reloads.
-- It works on the real chat frames, so other chat features keep working.
local ADDON, ns = ...
local CH = {}
ns.CH = CH
_G.OptixChat = CH
CH.version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version")
CH.ACCENT = { 0.733, 0.612, 1.0 }

local DEFAULTS = {
	mode = "window",        -- "window": the Optix chat window; "classic": the game's windows, restyled
	win = { point = "BOTTOMLEFT", rel = "BOTTOMLEFT", x = 16, y = 40, w = 620, h = 380, scale = 1, locked = false },
	fontSize = 13,
	quietUnread = false,    -- count unread in Loot, Combat, and System too
	combatView = "everyone", -- what the Combat channel shows: everyone, mine, or me
	collapsed = {},
	ungrouped = {},         -- channels taken out of the automatic "World" group
	whispersFirst = true,   -- Whispers above Channels in the sidebar
	skin = true,            -- night-sky background, tabs, and edit box
	bgAlpha = 0.55,         -- how solid the window background is
	font = "optix",         -- "optix" (Outfit) or "game"
	editTop = false,        -- edit box above the tabs instead of under the window
	hideButtons = false,    -- the menu, channel, voice, and social buttons
	channels = "names",     -- "full", "names" ([Guild], [Trade]), or "letters" ([G], [2])
	stamps = "24",          -- "off", "24", "24s", "12"
	classColors = true,
	noBrackets = true,      -- Randy: hi   instead of   [Randy]: hi
	links = true,           -- web addresses become clickable
	alertName = true,       -- highlight your name
	words = "",             -- more words to highlight, separated by commas
	alertSound = true,      -- a sound when someone says one of them
	history = true,         -- keep chat across reloads and logins
	historyLines = 150,
	historyWhispers = true,
	-- which conversations are kept across reloads and logins (Optix window)
	keep = { guild = true, officer = true, party = true, raid = true, instance = true, whispers = true,
		nearby = false, channels = false, loot = false, system = false },
	copyButton = true,      -- a Copy chip on the chat window when you point at it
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

function CH.Print(msg) print("|cffbb9cffOptix Chat|r: " .. msg) end
function CH.Secret(v) return issecretvalue and issecretvalue(v) or false end

-- the chat windows that exist right now, by name
function CH.Frames()
	local list = {}
	local names = CHAT_FRAMES
	if type(names) ~= "table" or #names == 0 then
		names = {}
		for i = 1, (NUM_CHAT_WINDOWS or 10) do names[#names + 1] = "ChatFrame" .. i end
	end
	for _, n in ipairs(names) do
		local f = _G[n]
		if f then list[#list + 1] = f end
	end
	return list
end

-- the chat window you're looking at
function CH.Current()
	if SELECTED_CHAT_FRAME then return SELECTED_CHAT_FRAME end
	if FCFDock_GetSelectedWindow and GENERAL_CHAT_DOCK then
		local f = FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
		if f then return f end
	end
	return DEFAULT_CHAT_FRAME or ChatFrame1
end

-- game settings we take over while an option is on, put back when it's off
local function SetCVarSaved(name, value, key)
	if not (C_CVar and C_CVar.GetCVar) then return end
	local cur = C_CVar.GetCVar(name)
	if cur == nil then return end
	local saved = CH.db.saved
	if value ~= nil then
		if saved[key] == nil and cur ~= value then saved[key] = cur end
		if cur ~= value then C_CVar.SetCVar(name, value) end
	elseif saved[key] ~= nil then
		C_CVar.SetCVar(name, saved[key])
		saved[key] = nil
	end
end

function CH.ApplyCVars()
	local db = CH.db
	-- ours replace the game's timestamps, so the game's go off while ours are on
	SetCVarSaved("showTimestamps", db.stamps ~= "off" and "none" or nil, "showTimestamps")
	-- "0" makes every chat type color names by class
	SetCVarSaved("chatClassColorOverride", db.classColors and "0" or nil, "classColor")
end

function CH.Refresh()
	CH.ApplyCVars()
	if CH.Msg then CH.Msg.Rebuild() end
	if CH.Skin then CH.Skin.All() end
	if CH.Win and CH.db.mode == "window" then CH.Win.ApplyLook() end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" and arg == ADDON then
		OptixChatDB = OptixChatDB or {}
		Fill(OptixChatDB, DEFAULTS)
		OptixChatDB.saved = OptixChatDB.saved or {}
		CH.db = OptixChatDB
		if OptixChatDB.historyWhispers == false and not OptixChatDB.keepMigrated then OptixChatDB.keep.whispers = false end
		OptixChatDB.keepMigrated = true
		OptixChatHistory = OptixChatHistory or {}
		CH.history = OptixChatHistory
	elseif event == "PLAYER_LOGIN" then
		CH.ApplyCVars()
		CH.Msg.Init()
		CH.Skin.Init()
		if CH.db.mode == "window" then
			CH.Win.Init()
		else
			CH.Msg.Replay()
		end
	end
end)

SLASH_OPTIXCHAT1 = "/ochat"
SlashCmdList.OPTIXCHAT = function(msg)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if msg == "copy" then
		local W = CH.Win
		if CH.db.mode == "window" and W.selected and W.selected.pane then W.ToggleSelect(true)
		else CH.Copy.Show(CH.Current()) end
	elseif msg == "show" or msg == "hide" or msg == "toggle" then
		if CH.db.mode == "window" then
			if msg == "toggle" then CH.Win.Toggle() else _G.OptixChatWindow:SetShown(msg == "show") end
		end
	elseif msg == "reset" then
		CH.Win.Reset()
		CH.Print("the chat window is back in the bottom-left corner.")
	elseif msg == "clear" then
		CH.Msg.ClearHistory()
		CH.Print("history cleared.")
	elseif msg == "help" then
		CH.Print("/ochat opens the settings. /ochat show, hide, or reset for the window. /ochat copy copies the chat you're looking at. /ochat clear forgets the saved chat history.")
	else
		OptixKit:Toggle("chat")
	end
end
