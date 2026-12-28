-- Optix Chat: what each chat line says. Every line a chat window shows passes
-- through here on its way in: channel names get shorter, names lose their
-- brackets, web addresses become links, your words are highlighted, and a
-- timestamp goes in front. Lines the game hides from addons (secret values,
-- in some fights) pass through untouched.
local ADDON, ns = ...
local CH = ns.CH
local M = {}
CH.Msg = M
local Secret = CH.Secret

---------------------------------------------------------------------------
-- Channel names
---------------------------------------------------------------------------
local LETTER = {
	GUILD = "G", OFFICER = "O", PARTY = "P", PARTY_LEADER = "PL", PARTY_GUIDE = "PG",
	RAID = "R", RAID_LEADER = "RL", RAID_WARNING = "RW",
	INSTANCE_CHAT = "I", INSTANCE_CHAT_LEADER = "IL",
}
local NAMED = {
	GUILD = "Guild", OFFICER = "Officer", PARTY = "Party", PARTY_LEADER = "Party", PARTY_GUIDE = "Party",
	RAID = "Raid", RAID_LEADER = "Raid", RAID_WARNING = "Warning",
	INSTANCE_CHAT = "Instance", INSTANCE_CHAT_LEADER = "Instance",
}
local SHORT = {
	general = "General", trade = "Trade", localdefense = "Defense", worlddefense = "World Defense",
	lookingforgroup = "LFG", guildrecruitment = "Recruiting", services = "Services",
	newcomerchat = "Newcomers", hardcoredeaths = "Deaths",
}

function M.NiceChannel(base)
	return SHORT[base:lower():gsub("%s", "")] or base
end

local function ShortChannel(key, label)
	local mode = CH.db.channels
	if mode == "full" then return nil end
	local up = key:upper()
	local num, rest = label:match("^(%d+)%.%s*(.*)$")
	if num then
		if mode == "letters" then return num end
		local word = (rest:match("^([^%-]+)") or rest):gsub("%s+$", "")
		return SHORT[word:lower():gsub("%s", "")] or word
	end
	if mode == "letters" then return LETTER[up] end
	return NAMED[up]
end

local function Channels(s)
	return (s:gsub("(|Hchannel:([^|]*)|h)%[([^%]]*)%](|h)", function(open, key, label, close)
		local short = ShortChannel(key, label)
		if not short then return nil end
		return open .. "[" .. short .. "]" .. close
	end))
end

---------------------------------------------------------------------------
-- The plain text of a line, outside links, colours, and icons
---------------------------------------------------------------------------
local CLOSE = { T = "|t", A = "|a", K = "|k" }
local function MapPlain(s, fn)
	local out, buf, n, i, depth = {}, {}, #s, 1, 0
	local function flush()
		if #buf > 0 then
			local p = table.concat(buf)
			buf = {}
			out[#out + 1] = depth == 0 and fn(p) or p
		end
	end
	while i <= n do
		if s:byte(i) == 124 and i < n then           -- "|"
			local x = s:sub(i + 1, i + 1)
			if x == "H" then
				flush()
				local e = s:find("|h", i + 2, true)
				if not e then out[#out + 1] = s:sub(i); break end
				out[#out + 1] = s:sub(i, e + 1)
				depth, i = depth + 1, e + 2
			elseif x == "h" then
				flush()
				out[#out + 1] = "|h"
				if depth > 0 then depth = depth - 1 end
				i = i + 2
			elseif x == "c" then
				flush()
				local e = i + 9
				if s:sub(i + 2, i + 2) == "n" then e = s:find(":", i + 3, true) or n end
				out[#out + 1] = s:sub(i, e)
				i = e + 1
			elseif x == "r" then
				flush()
				out[#out + 1] = "|r"
				i = i + 2
			elseif CLOSE[x] then
				flush()
				local e = s:find(CLOSE[x], i + 2, true)
				if not e then out[#out + 1] = s:sub(i); break end
				out[#out + 1] = s:sub(i, e + 1)
				i = e + 2
			else
				buf[#buf + 1] = s:sub(i, i + 1)     -- "||", "|n" and the like stay as they are
				i = i + 2
			end
		else
			local j = s:find("|", i, true) or (n + 1)
			buf[#buf + 1] = s:sub(i, j - 1)
			i = j
		end
	end
	flush()
	return table.concat(out)
end
M.MapPlain = MapPlain

---------------------------------------------------------------------------
-- Web links and highlighted words, a word at a time
---------------------------------------------------------------------------
local TLD = {}
for t in ("com net org gg io tv co uk us de fr eu ru ca au nz me info app dev gov edu wiki ly be nl es it se no pl jp cn kr br"):gmatch("%S+") do TLD[t] = true end

local function IsURL(w)
	if w:find("|", 1, true) then return false end
	if w:match("^%a[%w+.%-]*://[^%s]+$") then return true end
	if w:match("^www%.[%w%-]+%.%a%a") then return true end
	if w:match("^%d+%.%d+%.%d+%.%d+[:/]?") then
		for o in w:gmatch("%d+") do if tonumber(o) > 255 then return false end end
		return true
	end
	local host, tld, tail = w:match("^([%w%-%.]-)%.(%a%a%a?%a?)([/:]?.*)$")
	if host and host ~= "" and TLD[tld:lower()] and not host:find("%.%.") and host:find("%a") then
		return tail == "" or tail:sub(1, 1) == "/" or tail:sub(1, 1) == ":"
	end
	return false
end
M.IsURL = IsURL

local LINK_COLOR = "ff7fb8ff"
local function WrapURL(url)
	return "|c" .. LINK_COLOR .. "|Haddon:OptixChat:url:" .. url .. "|h[" .. url .. "]|h|r"
end

local words = {}            -- lowercased words to highlight
function M.Rebuild()
	wipe(words)
	if CH.db.alertName then
		local me = UnitName and UnitName("player")
		if type(me) == "string" and not Secret(me) and me ~= "" then words[me:lower()] = true end
	end
	for raw in (CH.db.words or ""):gmatch("[^,;]+") do
		local w = raw:gsub("^%s+", ""):gsub("%s+$", ""):lower()
		if w ~= "" then words[w] = true end
	end
end

-- the word itself, without punctuation around it or a trailing 's
local function Core(w)
	local lead, core, trail = w:match("^([^%w]*)(.-)([^%w]*)$")
	if core and core:lower():sub(-2) == "'s" then core, trail = core:sub(1, -3), core:sub(-2) .. trail end
	return lead or "", core or w, trail or ""
end

local HIGHLIGHT = "ffffd36b"
local function Words(p)
	local doLinks, doWords = CH.db.links, next(words) ~= nil
	if not (doLinks or doWords) then return p end
	return (p:gsub("%S+", function(w)
		if doLinks then
			local url, trail = w:match("^(.-)([%.,!%?%)%]]*)$")
			if url and url ~= "" and IsURL(url) then return WrapURL(url) .. trail end
		end
		if doWords then
			local lead, core, trail = Core(w)
			if core ~= "" and words[core:lower()] then
				return lead .. "|c" .. HIGHLIGHT .. core .. "|r" .. trail
			end
		end
	end))
end

-- does this message say one of your words? (for the alert sound)
function M.Mentions(msg)
	if type(msg) ~= "string" or Secret(msg) or not next(words) then return false end
	for w in msg:gmatch("%S+") do
		local _, core = Core(w)
		if words[core:lower()] then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- The whole line
---------------------------------------------------------------------------
function M.Transform(s)
	local db = CH.db
	if db.channels ~= "full" then s = Channels(s) end
	if db.noBrackets then
		s = s:gsub("(|HB?N?player[^|]*|h)%[(.-)%](|h)", "%1%2%3")
	end
	if db.links or next(words) then s = MapPlain(s, Words) end
	return s
end

local STAMP = "ff7f93b4"
function M.Stamp(s, t)
	local mode = CH.db.stamps
	if mode == "off" or not date then return s end
	local txt
	if mode == "24s" then txt = date("%H:%M:%S", t)
	elseif mode == "12" then txt = date("%I:%M %p", t):gsub("^0", ""):lower()
	else txt = date("%H:%M", t) end
	return "|c" .. STAMP .. txt .. "|r " .. s
end

---------------------------------------------------------------------------
-- History: the last lines of each chat window, kept across reloads
---------------------------------------------------------------------------
local WHISPER = {}
local function WhisperIDs()
	if not ChatTypeInfo then return end
	for _, k in ipairs({ "WHISPER", "WHISPER_INFORM", "BN_WHISPER", "BN_WHISPER_INFORM" }) do
		local info = ChatTypeInfo[k]
		if info and info.id then WHISPER[info.id] = true end
	end
end

local function Keeps(f)
	local name = f:GetName()
	local idx = name and tonumber(name:match("^ChatFrame(%d+)$"))
	return idx and idx <= (NUM_CHAT_WINDOWS or 10)
end

local function Record(f, msg, r, g, b, id)
	local db = CH.db
	if not db.history or M.replaying or not Keeps(f) then return end
	if not db.historyWhispers and id and WHISPER[id] then return end
	for _, v in ipairs({ r, g, b, id }) do if Secret(v) then return end end
	local name = f:GetName()
	local list = CH.history[name]
	if not list then list = {}; CH.history[name] = list end
	list[#list + 1] = { t = time and time() or 0, m = msg, r = r, g = g, b = b }
	local cap = db.historyLines or 150
	while #list > cap do table.remove(list, 1) end
end

function M.ClearHistory() wipe(CH.history) end

function M.Replay()
	if not CH.db.history then return end
	M.replaying = true
	for _, f in ipairs(CH.Frames()) do
		local list = CH.history[f:GetName()]
		local add = f.optixAdd
		if list and #list > 0 and add then
			add(f, "|cff6f82a3— earlier —|r")
			for _, e in ipairs(list) do
				local ok = pcall(add, f, M.Stamp(e.m, e.t), e.r, e.g, e.b)
				if not ok then break end
			end
			add(f, "|cff6f82a3— now —|r")
		end
	end
	M.replaying = false
end

---------------------------------------------------------------------------
-- Hooking each chat window
---------------------------------------------------------------------------
local function IsCombatLog(f)
	return f == _G.COMBATLOG or (f.GetName and f:GetName() == "ChatFrame2" and _G.CombatLogQuickButtonFrame_Custom ~= nil)
end

function M.Hook(f)
	if f.optixAdd or IsCombatLog(f) or type(f.AddMessage) ~= "function" then return end
	local orig = f.AddMessage
	f.optixAdd = orig
	f.AddMessage = function(self, msg, r, g, b, id, ...)
		if M.replaying or type(msg) ~= "string" then
			return orig(self, msg, r, g, b, id, ...)
		end
		if Secret(msg) then
			if CH.db.mode == "window" and CH.Win then pcall(CH.Win.Receive, self, msg, r, g, b, id) end
			return orig(self, msg, r, g, b, id, ...)
		end
		if CH.db.mode == "window" and CH.Win then
			local ok, err = pcall(CH.Win.Receive, self, msg, r, g, b, id)
			if not ok and geterrorhandler then geterrorhandler()(err) end
			return orig(self, msg, r, g, b, id, ...)
		end
		local ok, out = pcall(M.Transform, msg)
		if ok and type(out) == "string" then msg = out end
		Record(self, msg, r, g, b, id)
		return orig(self, M.Stamp(msg), r, g, b, id, ...)
	end
end

function M.HookAll()
	for _, f in ipairs(CH.Frames()) do M.Hook(f) end
end

---------------------------------------------------------------------------
-- Clicking a web link, and the alert sound
---------------------------------------------------------------------------
local lastClick = 0
local function OnLink(link)
	if type(link) ~= "string" or Secret(link) then return end
	local url = link:match("^addon:OptixChat:url:(.+)$")
	if not url then return end
	local now = GetTime()
	if now - lastClick < 0.2 then return end       -- both hooks below can fire for one click
	lastClick = now
	CH.Copy.ShowURL(url)
end

local lastSound = 0
local ALERT = {
	"CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
	"CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
	"CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_CHANNEL",
}
local alerts = CreateFrame("Frame")
alerts:SetScript("OnEvent", function(_, _, msg, sender)
	if not CH.db.alertSound or Secret(msg) or Secret(sender) or type(sender) ~= "string" then return end
	local me = UnitName("player")
	if sender == me or sender:match("^([^%-]+)") == me then return end
	if not M.Mentions(msg) then return end
	local now = GetTime()
	if now - lastSound < 3 then return end
	lastSound = now
	PlaySound((SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081, "Master")
	if FlashClientIcon then FlashClientIcon() end
end)

function M.Init()
	WhisperIDs()
	M.Rebuild()
	M.HookAll()
	for _, e in ipairs(ALERT) do pcall(alerts.RegisterEvent, alerts, e) end
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("SetItemRef", function(_, link) OnLink(link) end, M)
	end
	if type(SetItemRef) == "function" then hooksecurefunc("SetItemRef", function(link) OnLink(link) end) end
	for _, fn in ipairs({ "FCF_OpenTemporaryWindow", "FCF_OpenNewWindow" }) do
		if type(_G[fn]) == "function" then
			hooksecurefunc(fn, function()
				M.HookAll()
				if CH.db.mode == "window" and CH.Win and CH.Win.HideGame then CH.Win.HideGame() end
			end)
		end
	end
end
