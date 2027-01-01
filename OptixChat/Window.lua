-- Optix Chat: the chat window, laid out like Microsoft Teams. A sidebar on the
-- left lists your channels under one header and your whispers under another;
-- the conversation you pick fills the right, with the message box under it.
--
-- Every line the game's chat windows would show is caught on its way in (they
-- stay loaded but hidden, so slash commands, links, and other addons keep
-- working) and sorted into a conversation by the kind of chat it is. The
-- message box is the game's own edit box, moved into this window.
local ADDON, ns = ...
local CH = ns.CH
local K = OptixKit
local C = K.C
local W = {}
CH.Win = W
local Secret = CH.Secret
local floor, max, min = math.floor, math.max, math.min

local SIDE_W, HEAD_H, COMPOSE_H, ROW_H = 168, 40, 34, 22

---------------------------------------------------------------------------
-- Conversations
---------------------------------------------------------------------------
-- the fixed channels, in sidebar order; chat types route to one of these
local FIXED = {
	{ key = "guild", label = "Guild", send = "GUILD", desc = "Your guild", when = function() return IsInGuild and IsInGuild() end },
	{ key = "officer", label = "Officers", send = "OFFICER", desc = "Guild officers" },
	{ key = "party", label = "Party", send = "PARTY", desc = "Your party", when = function() return IsInGroup and IsInGroup() end },
	{ key = "raid", label = "Raid", send = "RAID", desc = "Your raid, with raid warnings", when = function() return IsInRaid and IsInRaid() end },
	{ key = "instance", label = "Instance", send = "INSTANCE_CHAT", desc = "Your dungeon finder or battleground group" },
	{ key = "loot", label = "Loot", desc = "Loot, money, rolls, and crafting", quiet = true, always = true },
	{ key = "nearby", label = "Nearby", send = "SAY", desc = "Say, yell, and emotes around you" },
	-- numbered channels (General, Trade, ...) and your groups go here
	{ key = "combat", label = "Combat", desc = "Damage and healing from the combat log, plus experience and reputation", quiet = true, always = true, tail = true },
	{ key = "system", label = "System", desc = "Game and addon messages", quiet = true, always = true, tail = true },
}
local FIXED_BY = {}
for i, d in ipairs(FIXED) do d.order = i; FIXED_BY[d.key] = d end

local ROUTE = {
	SAY = "nearby", YELL = "nearby", EMOTE = "nearby", TEXT_EMOTE = "nearby",
	MONSTER_SAY = "nearby", MONSTER_YELL = "nearby", MONSTER_EMOTE = "nearby", MONSTER_PARTY = "party",
	MONSTER_WHISPER = "nearby", RAID_BOSS_EMOTE = "nearby", RAID_BOSS_WHISPER = "nearby",
	GUILD = "guild", GUILD_ACHIEVEMENT = "guild", GUILD_ITEM_LOOTED = "guild", OFFICER = "officer",
	PARTY = "party", PARTY_LEADER = "party", PARTY_GUIDE = "party",
	RAID = "raid", RAID_LEADER = "raid", RAID_WARNING = "raid",
	INSTANCE_CHAT = "instance", INSTANCE_CHAT_LEADER = "instance",
	LOOT = "loot", MONEY = "loot", CURRENCY = "loot", OPENING = "loot", TRADESKILLS = "loot",
	COMBAT_XP_GAIN = "combat", COMBAT_HONOR_GAIN = "combat", COMBAT_FACTION_CHANGE = "combat",
	COMBAT_MISC_INFO = "combat", COMBAT_GUILD_XP_GAIN = "combat", SKILL = "combat",
}
local WHISPER = { WHISPER = true, WHISPER_INFORM = true, BN_WHISPER = true, BN_WHISPER_INFORM = true, AFK = true, DND = true }
local BN = { BN_WHISPER = true, BN_WHISPER_INFORM = true }

-- the game's message groups each kind needs (added to the main chat window so
-- every line reaches us, wherever you had it before)
local GROUPS = { "SAY", "EMOTE", "YELL", "GUILD", "OFFICER", "GUILD_ACHIEVEMENT", "ACHIEVEMENT", "WHISPER", "BN_WHISPER",
	"PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER",
	"MONSTER_SAY", "MONSTER_EMOTE", "MONSTER_YELL", "MONSTER_WHISPER", "MONSTER_BOSS_EMOTE", "MONSTER_BOSS_WHISPER",
	"SYSTEM", "ERRORS", "IGNORED", "CHANNEL", "LOOT", "MONEY", "CURRENCY", "TRADESKILLS", "OPENING", "PET_INFO",
	"COMBAT_XP_GAIN", "COMBAT_HONOR_GAIN", "COMBAT_FACTION_CHANGE", "COMBAT_MISC_INFO", "SKILL", "BN_INLINE_TOAST_ALERT" }

W.convs = {}           -- [key] = conversation
W.selected = nil

local function BaseChannel(name)
	if type(name) ~= "string" or Secret(name) then return nil end
	return (name:match("^([^%-]+)") or name):gsub("%s+$", "")
end

local win                       -- the window, once built

local function NewPane(conv)
	local m = CreateFrame("ScrollingMessageFrame", nil, win.body)
	m:SetPoint("TOPLEFT", 12, -6)
	m:SetPoint("BOTTOMRIGHT", -10, 6)
	m:SetJustifyH("LEFT")
	m:SetFading(false)
	m:SetMaxLines(CH.db.paneLines or 500)
	if m.SetIndentedWordWrap then m:SetIndentedWordWrap(true) end
	m:SetHyperlinksEnabled(true)
	m:EnableMouseWheel(true)
	m:SetScript("OnMouseWheel", function(s, d)
		if IsShiftKeyDown() then if d > 0 then s:ScrollToTop() else s:ScrollToBottom() end
		elseif IsControlKeyDown() then for _ = 1, 5 do if d > 0 then s:ScrollUp() else s:ScrollDown() end end
		elseif d > 0 then s:ScrollUp() else s:ScrollDown() end
		W.UpdateJump()
	end)
	m:SetScript("OnHyperlinkClick", function(s, link, text, button)
		if type(SetItemRef) == "function" then SetItemRef(link, text, button, DEFAULT_CHAT_FRAME or ChatFrame1) end
	end)
	m:SetScript("OnHyperlinkEnter", function(s, link)
		if type(link) ~= "string" or Secret(link) then return end
		local kind = link:match("^(%a+):")
		if kind == "item" or kind == "spell" or kind == "quest" or kind == "achievement" or kind == "enchant" or kind == "talent" or kind == "currency" then
			GameTooltip:SetOwner(s, "ANCHOR_CURSOR")
			if pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Show() else GameTooltip:Hide() end
		end
	end)
	m:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
	m:Hide()
	conv.pane = m
	W.StyleText(m)
	return m
end

function W.StyleText(m)
	local file = CH.db.font == "optix" and K.FONT.body or (STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF")
	m:SetFont(file, CH.db.fontSize or 13, "")
	m:SetShadowOffset(1, -1)
	m:SetShadowColor(0, 0, 0, 0.85)
	if m.SetSpacing then m:SetSpacing(2) end
end

function W.Conv(key, init)
	local c = W.convs[key]
	if not c then
		c = { key = key, unread = 0, last = 0 }
		local fixed = FIXED_BY[key]
		if fixed then for k, v in pairs(fixed) do c[k] = v end end
		if init then for k, v in pairs(init) do c[k] = v end end
		W.convs[key] = c
		if win then NewPane(c) end
		W.Dirty()
	elseif init then
		for k, v in pairs(init) do c[k] = v end
	end
	return c
end

-- a channel conversation from its number (2) and/or its full name ("Trade - City")
local function ChannelConv(num, full)
	if num and not full and GetChannelName then
		local _, n = GetChannelName(num)
		full = n
	end
	local base = BaseChannel(full)
	if not base or W.HIDDEN_CHANNELS and W.HIDDEN_CHANNELS[base:lower()] then return W.Conv("system") end
	local c = W.Conv("ch:" .. base:lower(), { label = CH.Msg.NiceChannel(base), send = "CHANNEL", channel = num, fullName = full, isChannel = true })
	c.desc = full
	return c
end

local function WhisperConv(name, bn)
	local key = (bn and "bn:" or "w:") .. name:lower()
	local c = W.Conv(key, { label = name, whisper = true, bn = bn or nil, send = bn and "BN_WHISPER" or "WHISPER", target = name })
	if CH.db.history and CH.db.keep.whispers then
		local meta = CH.history.meta or {}
		CH.history.meta = meta
		local was = meta[key]
		meta[key] = { label = name, bn = bn or nil, last = max(c.last or 0, was and was.last or 0) }
	end
	return c
end

---------------------------------------------------------------------------
-- Sorting a line into a conversation
---------------------------------------------------------------------------
local ID2TYPE = {}
local function BuildIDs()
	wipe(ID2TYPE)
	if not ChatTypeInfo then return end
	for k, info in pairs(ChatTypeInfo) do
		if type(info) == "table" and info.id and not Secret(info.id) then ID2TYPE[info.id] = k end
	end
end

-- typed rolls ("Zell rolls 45 (1-100)") come as plain system lines: they go to Loot with the
-- need and greed rolls, so every roll is in one place
local ROLL
local function IsRoll(msg)
	if not ROLL then
		local f = type(RANDOM_ROLL_RESULT) == "string" and RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
		f = f:gsub("([%(%)%.%[%]%-%+%*%?%^%$])", "%%%1"):gsub("%%s", ".+"):gsub("%%d", "%%d+")
		ROLL = "^" .. f .. "$"
	end
	return msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):match(ROLL) ~= nil
end

local function Classify(msg, id, kind, chan)
	local t = kind
	if t == "CHANNEL" then t = (type(chan) == "number" and chan > 0) and ("CHANNEL" .. chan) or nil end
	if not t and id and not Secret(id) and type(id) == "number" then
		t = ID2TYPE[id]
		if not t then BuildIDs(); t = ID2TYPE[id] end
	end
	local plain = type(msg) == "string" and not Secret(msg)
	if not t and plain then
		local key = msg:match("|Hchannel:([^|]*)|h")
		if key then
			local n = key:match("^channel:(%d+)$") or key:match("^CHANNEL(%d+)$")
			t = n and ("CHANNEL" .. n) or key:upper()
		elseif msg:match("|Hplayer:[^|]*:WHISPER[:|]") then
			t = "WHISPER"
		elseif msg:match("|HBNplayer:") then
			t = "BN_WHISPER"
		end
	end
	t = t or "SYSTEM"
	local n = t:match("^CHANNEL(%d+)$")
	if n then
		local full = plain and msg:match("|Hchannel:[^|]*|h%[%d+%.%s*([^%]]*)%]|h")
		return ChannelConv(tonumber(n), full), t
	end
	if WHISPER[t] then
		if not plain then return W.Conv("system"), t end
		local name = msg:match("|HBNplayer:([^:|]+):") or msg:match("|Hplayer:([^:|]+)")
		if not name then return W.Conv("system"), t end
		if not BN[t] and not msg:match("|HBNplayer:") then
			local me = GetRealmName and GetRealmName()
			local short, realm = name:match("^([^%-]+)%-(.+)$")
			if short and me and realm:gsub("%s", "") == me:gsub("%s", "") then name = short end
		end
		return WhisperConv(name, BN[t] or msg:match("|HBNplayer:") ~= nil), t
	end
	if t == "SYSTEM" and plain and IsRoll(msg) then return W.Conv("loot"), "LOOT" end
	return W.Conv(ROUTE[t] or "system"), t
end

-- one line can reach several of the game's chat windows at once
local recent, recentN = {}, 0
-- The same line reaching Optix from two of the game's chat windows (both showing raid chat, say)
-- is shown once. Lines are compared as plain words, so a window that adds a timestamp or colors
-- its channel differently still counts as the same line, and so does one that arrives a frame
-- later (sorted without its chat event). Someone really saying the same thing again takes longer
-- than half a second, so it's kept.
local function Normal(msg)
	local ok, plain = pcall(function() return CH.Copy and CH.Copy.Plain and CH.Copy.Plain(msg) or msg end)
	local t = (ok and type(plain) == "string") and plain or msg
	t = t:gsub("^%s*%[?%d%d?:%d%d[:%d]*%s*[AaPp]?[Mm]?%]?%s*", "")   -- a leading timestamp
	return t
end
local function Seen(id, msg, frame)
	if Secret(msg) or Secret(id) then return false end
	-- only lines someone said (loot and system lines can repeat for real, like two of the same item)
	if not msg:find("|Hplayer:[^|]*|h%[.-%]|h:") then return false end   -- "[Name]: what they said"
	local key = Normal(msg)
	local now = GetTime()
	local prev = recent[key]
	if prev and now - prev.t < 0.5 then return true end
	recent[key] = { t = now, frame = frame }
	recentN = recentN + 1
	if recentN > 200 then
		for k, v in pairs(recent) do if now - v.t > 1 then recent[k] = nil end end
		recentN = 0
	end
	return false
end

local function FromMe(msg)
	local me = UnitName("player")
	local who = msg:match("|Hplayer:([^:|%-]+)")
	return who and who == me
end

local function Stamped(msg, t)
	-- in its own conversation a line doesn't need its channel tag
	msg = msg:gsub("|Hchannel:[^|]*|h%[[^%]]*%]|h%s*", "", 1)
	local ok, out = pcall(CH.Msg.Transform, msg)
	if ok and type(out) == "string" then msg = out end
	return msg
end

-- which "keep" setting a conversation goes by
function W.KeepGroup(key)
	if key:match("^w:") or key:match("^bn:") then return "whispers" end
	if key:match("^ch:") then return "channels" end
	return key
end

local function Keeps(key)
	local db = CH.db
	return db.history and key ~= "combat" and db.keep[W.KeepGroup(key)] == true
end

-- drop what's saved for the kinds you've chosen not to keep
function W.PruneHistory()
	local H = CH.history.convs
	if not H then return end
	for key in pairs(H) do
		if not Keeps(key) then H[key] = nil end
	end
	if CH.history.meta and not CH.db.keep.whispers then
		for key in pairs(CH.history.meta) do CH.history.meta[key] = nil end
	end
end

local function Record(c, msg, r, g, b)
	if not Keeps(c.key) then return end
	for _, v in ipairs({ r, g, b }) do if Secret(v) then return end end
	local H = CH.history.convs or {}
	CH.history.convs = H
	local list = H[c.key]
	if not list then list = {}; H[c.key] = list end
	list.label = c.label
	list[#list + 1] = { t = time(), m = msg, r = r, g = g, b = b }
	local cap = CH.db.historyLines or 150
	while #list > cap do table.remove(list, 1) end
end

-- a line from one of the game's chat windows
-- Each kind of chat (raid, guild, a numbered channel...) is taken from one of the game's chat
-- windows only: the first window that delivers it. Any other window showing the same kind would
-- hand Optix a second copy of every line, and in a boss fight the game hides the words, so the
-- copies can't be told apart by what they say.
W.kindOwner = {}
function W.ResetOwners() wipe(W.kindOwner) end
function W.Receive(frame, msg, r, g, b, id, kind, chan)
	if type(msg) ~= "string" then return end
	if type(kind) == "string" and frame then
		local k = kind .. (chan and (":" .. chan) or "")
		local owner = W.kindOwner[k]
		if owner == nil then
			W.kindOwner[k] = frame
		elseif owner ~= frame then
			return
		end
	end
	if Seen(kind or id, msg, frame) then return end
	local c, t = Classify(msg, id, kind, chan)
	local line = msg
	if not Secret(msg) then
		line = Stamped(msg)
		Record(c, line, r, g, b)
		if not c.quiet and CH.Msg.Mentions(CH.Copy.Plain(msg)) and not FromMe(msg) then c.mention = true end
		line = CH.Msg.Stamp(line)
	end
	c.last = time()
	if c.whisper and CH.history.meta and CH.history.meta[c.key] then CH.history.meta[c.key].last = c.last end
	if c.pane then pcall(c.pane.AddMessage, c.pane, line, r, g, b) end
	if c ~= W.selected or not (win and win:IsShown()) then
		if not c.quiet or CH.db.quietUnread then c.unread = c.unread + 1 end
	end
	W.Dirty()
end

-- Lines are held for a moment and sorted by the chat event that made them: the
-- game's chat windows add their lines while handling an event, and a hook that
-- runs right after tells us which event it was. Lines no event made (addon
-- messages, mostly) are sorted on the next frame.
local queue = {}            -- [frame] = { {msg, r, g, b, id}, ... }
local flusher = CreateFrame("Frame")
flusher:Hide()

function W.Queue(frame, msg, r, g, b, id)
	local q = queue[frame]
	if not q then q = {}; queue[frame] = q end
	q[#q + 1] = { msg, r, g, b, id }
	flusher:Show()
end

function W.Flush(frame, event, ...)
	local q = queue[frame]
	if not q or #q == 0 then return end
	queue[frame] = nil
	local kind, chan
	if type(event) == "string" then
		kind = event:match("^CHAT_MSG_(.+)$") or "SYSTEM"
		if kind == "CHANNEL" then
			local n = select(8, ...)
			if type(n) == "number" and not Secret(n) then chan = n end
		end
	end
	for _, e in ipairs(q) do
		local ok, err = pcall(W.Receive, frame, e[1], e[2], e[3], e[4], e[5], kind, chan)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end
end

function W.FlushAll()
	flusher:Hide()
	for f in pairs(queue) do W.Flush(f, nil) end
end
flusher:SetScript("OnUpdate", W.FlushAll)

-- a line from the combat log window
W.combatSeen, W.combatFailed = 0, 0
function W.ReceiveCombat(msg, r, g, b)
	W.combatSeen = W.combatSeen + 1
	local c = W.Conv("combat")
	if c.pane then
		local ok, err = pcall(c.pane.AddMessage, c.pane, msg, r, g, b)
		if not ok then
			W.combatFailed = W.combatFailed + 1
			W.combatErr = tostring(err)
		end
	end
end

---------------------------------------------------------------------------
-- The sidebar
---------------------------------------------------------------------------
local rows, heads = {}, {}

local function Avatar(row, text, key)
	-- a soft colored circle with the first letter, like Teams' initials
	local h = 0
	for i = 1, #key do h = (h * 31 + key:byte(i)) % 997 end
	local hues = { { 0.49, 0.72, 1 }, { 0.73, 0.61, 1 }, { 0.5, 0.84, 0.69 }, { 1, 0.71, 0.36 }, { 1, 0.55, 0.6 }, { 0.95, 0.85, 0.45 } }
	local col = hues[h % #hues + 1]
	row.dot:SetVertexColor(col[1], col[2], col[3], 0.32)
	row.glyph:SetTextColor(col[1] * 0.4 + 0.6, col[2] * 0.4 + 0.6, col[3] * 0.4 + 0.6)
	row.glyph:SetText((text:match("[%w]") or "?"):upper())
end

local function Row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, win.list)
	r:SetHeight(ROW_H)
	r.fill = K:Round(r, "BACKGROUND", "Fill8", 1, 1, 1, 0)
	r.fill:SetPoint("TOPLEFT", 6, 0)
	r.fill:SetPoint("BOTTOMRIGHT", -6, 0)
	r.bar = K:Round(r, "ARTWORK", "Pill", CH.ACCENT[1], CH.ACCENT[2], CH.ACCENT[3], 1)
	r.bar:SetSize(3, 14)
	r.bar:SetPoint("LEFT", 6, 0)
	r.dot = K:Icon(r, "Circle.tga", 16, { 1, 1, 1 })
	r.dot:SetPoint("LEFT", 14, 0)
	r.glyph = K:Text(r, "semi", 9, C.text)
	r.glyph:SetPoint("CENTER", r.dot, "CENTER", 0, 0)
	r.glyph:SetJustifyH("CENTER")
	r.hash = K:Text(r, "med", 13, C.dim)
	r.hash:SetPoint("CENTER", r.dot, "CENTER", 0, 0)
	r.hash:SetJustifyH("CENTER")
	r.hash:SetText("#")
	r.text = K:Text(r, "med", 12, C.muted)
	r.text:SetPoint("LEFT", r.dot, "RIGHT", 7, 0)
	r.text:SetPoint("RIGHT", -34, 0)
	r.text:SetWordWrap(false)
	r.badge = CreateFrame("Frame", nil, r)
	r.badge:SetSize(22, 15)
	r.badge:SetPoint("RIGHT", -12, 0)
	r.badge.bg = K:Round(r.badge, "BACKGROUND", "Pill", CH.ACCENT[1], CH.ACCENT[2], CH.ACCENT[3], 0.85)
	r.badge.bg:SetAllPoints()
	r.badge.text = K:Text(r.badge, "semi", 10, { 0.06, 0.05, 0.12 })
	r.badge.text:SetPoint("CENTER", 0, 0)
	r.badge.text:SetJustifyH("CENTER")
	r.close = CreateFrame("Button", nil, r)
	r.close:SetSize(16, 16)
	r.close:SetPoint("RIGHT", -10, 0)
	local x = K:Icon(r.close, "Close.tga", 9, C.dim)
	x:SetPoint("CENTER")
	r.close:SetScript("OnEnter", function() x:SetVertexColor(1, 0.55, 0.5); r.hover = true; W.PaintRow(r) end)
	r.close:SetScript("OnLeave", function() x:SetVertexColor(C.dim[1], C.dim[2], C.dim[3]); r.hover = false; W.PaintRow(r) end)
	r.close:SetScript("OnClick", function() if r.conv then W.CloseWhisper(r.conv) end end)
	r:SetScript("OnEnter", function(s)
		s.hover = true; W.PaintRow(s)
		if s.conv and s.conv.desc then
			GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
			GameTooltip:AddLine(s.conv.label, 1, 1, 1)
			GameTooltip:AddLine(s.conv.desc, C.muted[1], C.muted[2], C.muted[3], true)
			GameTooltip:Show()
		end
	end)
	r:SetScript("OnLeave", function(s) s.hover = false; W.PaintRow(s); GameTooltip:Hide() end)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r:SetScript("OnClick", function(s, btn)
		if not s.conv then return end
		if btn == "RightButton" and not s.conv.whisper then W.GroupMenu(s) return end
		W.Select(s.conv)
	end)
	rows[i] = r
	return r
end

local function Head(i, text, key)
	local h = heads[i]
	if not h then
		h = CreateFrame("Button", nil, win.list)
		h:SetHeight(22)
		h.chev = K:Icon(h, "Chevron.tga", 9, C.dim)
		h.chev:SetPoint("LEFT", 12, 0)
		h.text = K:Text(h, "semi", 10, C.dim)
		h.text:SetPoint("LEFT", h.chev, "RIGHT", 6, 0)
		h:SetScript("OnClick", function(s)
			CH.db.collapsed[s.key] = not CH.db.collapsed[s.key] or nil
			W.Dirty()
		end)
		h:SetScript("OnEnter", function(s) s.text:SetTextColor(C.text[1], C.text[2], C.text[3]) end)
		h:SetScript("OnLeave", function(s) s.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end)
		h.badge = CreateFrame("Frame", nil, h)
		h.badge:SetSize(22, 15)
		h.badge:SetPoint("RIGHT", -12, 0)
		h.badge.bg = K:Round(h.badge, "BACKGROUND", "Pill", CH.ACCENT[1], CH.ACCENT[2], CH.ACCENT[3], 0.85)
		h.badge.bg:SetAllPoints()
		h.badge.text = K:Text(h.badge, "semi", 10, { 0.06, 0.05, 0.12 })
		h.badge.text:SetPoint("CENTER", 0, 0)
		heads[i] = h
	end
	h.key = key
	h.text:SetText(text)
	local closed = CH.db.collapsed[key]
	h.chev:SetTexture(K.media .. (closed and "ChevronRight.tga" or "Chevron.tga"))
	h.badge:Hide()
	return h, closed
end

-- a collapsed header carries the unread count of what's folded inside it (an @ if your name came up)
local function HeadBadge(h, list, closed)
	local n, at = 0, false
	if closed then
		for _, c in ipairs(list) do
			if c ~= W.selected then
				n = n + (c.unread or 0)
				if c.mention then at = true end
			end
		end
	end
	if n == 0 and not at then h.badge:Hide() return end
	h.badge.text:SetText(at and "@" or (n > 99 and "99+" or tostring(n)))
	h.badge:SetWidth(max(18, floor(h.badge.text:GetStringWidth() + 10)))
	local a = CH.ACCENT
	if at then h.badge.bg:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.95)
	else h.badge.bg:SetVertexColor(a[1], a[2], a[3], 0.6) end
	h.badge:Show()
end

---------------------------------------------------------------------------
-- Channel groups: your own folders of channels inside Channels, each folding away on its own.
-- A "World" group starts out holding the numbered channels (General, Trade, Defense...).
---------------------------------------------------------------------------
function W.Groups()
	local db = CH.db
	if not db.groups then
		db.groups = { { name = "World", auto = true, keys = {} } }
		db.collapsed["g:World"] = true
	end
	return db.groups
end
function W.GroupOf(c)
	if c.whisper then return nil end
	local gs = W.Groups()
	for _, g in ipairs(gs) do if g.keys[c.key] then return g end end
	if c.isChannel and not CH.db.ungrouped[c.key] then
		for _, g in ipairs(gs) do if g.auto then return g end end
	end
end
local function FindGroup(name)
	for i, g in ipairs(W.Groups()) do if g.name == name then return g, i end end
end
function W.MoveToGroup(c, name)
	for _, g in ipairs(W.Groups()) do g.keys[c.key] = nil end
	CH.db.ungrouped[c.key] = nil
	if name then
		local g = FindGroup(name)
		if g then g.keys[c.key] = true end
	elseif c.isChannel then
		CH.db.ungrouped[c.key] = true
	end
	W.Dirty()
end

-- a small Optix box asking for a group's name
local nameBox
local function AskName(title, start, done)
	if not nameBox then
		local f = CreateFrame("Frame", "OptixChatGroupName", UIParent)
		f:SetSize(300, 132)
		f:SetPoint("CENTER", 0, 140)
		f:SetFrameStrata("DIALOG")
		f:SetToplevel(true)
		f:EnableMouse(true)
		f:Hide()
		K:SkinPanel(f, { accent = CH.ACCENT, radius = 12, glow = false })
		f.title = K:Text(f, "head", 14, C.text)
		f.title:SetPoint("TOP", 0, -16)
		f.input = K:Input(f, 252, "Group name")
		f.input:SetPoint("TOP", 0, -42)
		local function ok()
			local v = (f.input:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
			f:Hide()
			if v ~= "" and f.done then f.done(v) end
		end
		f.input:SetScript("OnEnterPressed", ok)
		f.input:SetScript("OnEscapePressed", function() f:Hide() end)
		f.ok = K:Button(f, "Save", ok, 110, true)
		f.ok:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 14)
		f.no = K:Button(f, "Cancel", function() f:Hide() end, 110)
		f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 14)
		if K.EscapeClose then K:EscapeClose(f) end
		nameBox = f
	end
	nameBox.title:SetText(title)
	nameBox.done = done
	nameBox.input:SetText(start or "")
	nameBox:Show()
	nameBox.input:SetFocus()
	nameBox.input:HighlightText()
end
local function UniqueName(v)
	local base, n = v, 2
	while FindGroup(v) do v = base .. " " .. n; n = n + 1 end
	return v
end

-- right-click a channel: put it in a group, start a new group with it, or take it out
function W.GroupMenu(row)
	local c = row.conv
	local cur = W.GroupOf(c)
	local items = {}
	for _, g in ipairs(W.Groups()) do
		if g ~= cur then items[#items + 1] = { value = "g:" .. g.name, text = "Move to " .. g.name } end
	end
	items[#items + 1] = { value = "new", text = "New group..." }
	if cur then items[#items + 1] = { value = "out", text = "Take out of " .. cur.name } end
	K:OpenPopup(row, items, nil, function(v)
		if v == "new" then
			AskName("New group", "", function(name)
				name = UniqueName(name)
				table.insert(W.Groups(), { name = name, keys = {} })
				W.MoveToGroup(c, name)
			end)
		elseif v == "out" then
			W.MoveToGroup(c, nil)
		elseif v and v:sub(1, 2) == "g:" then
			W.MoveToGroup(c, v:sub(3))
		end
	end)
end

-- right-click a group: rename it, move it up or down, or remove it (its channels stay, ungrouped)
function W.GroupHeadMenu(h)
	local g, i = FindGroup(h.group)
	if not g then return end
	local gs = W.Groups()
	local items = { { value = "rename", text = "Rename" } }
	if i > 1 then items[#items + 1] = { value = "up", text = "Move up" } end
	if i < #gs then items[#items + 1] = { value = "down", text = "Move down" } end
	items[#items + 1] = { value = "del", text = "Remove group" }
	K:OpenPopup(h, items, nil, function(v)
		if v == "rename" then
			AskName("Rename group", g.name, function(name)
				if name == g.name then return end
				name = UniqueName(name)
				CH.db.collapsed["g:" .. name] = CH.db.collapsed["g:" .. g.name]
				CH.db.collapsed["g:" .. g.name] = nil
				g.name = name
				W.Dirty()
			end)
		elseif v == "up" then
			gs[i], gs[i - 1] = gs[i - 1], gs[i]; W.Dirty()
		elseif v == "down" then
			gs[i], gs[i + 1] = gs[i + 1], gs[i]; W.Dirty()
		elseif v == "del" then
			if g.auto then
				-- its channels stay where they are, outside any group
				for _, c in pairs(W.convs) do if W.GroupOf(c) == g then CH.db.ungrouped[c.key] = true end end
			end
			CH.db.collapsed["g:" .. g.name] = nil
			table.remove(gs, i)
			W.Dirty()
		end
	end)
end

local gheads = {}
local function GroupHead(i, g)
	local h = gheads[i]
	if not h then
		h = CreateFrame("Button", nil, win.list)
		h:SetHeight(ROW_H)
		h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		h.chev = K:Icon(h, "Chevron.tga", 8, C.dim)
		h.chev:SetPoint("LEFT", 18, 0)
		h.text = K:Text(h, "semi", 12, C.muted)
		h.text:SetPoint("LEFT", h.chev, "RIGHT", 6, 0)
		h.text:SetPoint("RIGHT", -40, 0)
		h.text:SetWordWrap(false)
		h.fill = K:Round(h, "BACKGROUND", "Fill8", 1, 1, 1, 0)
		h.fill:SetPoint("TOPLEFT", 6, 0)
		h.fill:SetPoint("BOTTOMRIGHT", -6, 0)
		h.badge = CreateFrame("Frame", nil, h)
		h.badge:SetSize(22, 15)
		h.badge:SetPoint("RIGHT", -12, 0)
		h.badge.bg = K:Round(h.badge, "BACKGROUND", "Pill", CH.ACCENT[1], CH.ACCENT[2], CH.ACCENT[3], 0.85)
		h.badge.bg:SetAllPoints()
		h.badge.text = K:Text(h.badge, "semi", 10, { 0.06, 0.05, 0.12 })
		h.badge.text:SetPoint("CENTER", 0, 0)
		h:SetScript("OnClick", function(s, btn)
			if btn == "RightButton" then W.GroupHeadMenu(s) return end
			local k = "g:" .. s.group
			CH.db.collapsed[k] = not CH.db.collapsed[k] or nil
			W.Dirty()
		end)
		h:SetScript("OnEnter", function(s)
			s.fill:SetVertexColor(1, 1, 1, 0.06)
			GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
			GameTooltip:AddLine(s.group, 1, 1, 1)
			GameTooltip:AddLine("Click to fold or unfold. Right-click to rename, move, or remove it. Right-click a channel to put it in a group.", C.muted[1], C.muted[2], C.muted[3], true)
			GameTooltip:Show()
		end)
		h:SetScript("OnLeave", function(s) s.fill:SetVertexColor(1, 1, 1, 0); GameTooltip:Hide() end)
		gheads[i] = h
	end
	h.group = g.name
	h.text:SetText(g.name)
	local closed = CH.db.collapsed["g:" .. g.name]
	h.chev:SetTexture(K.media .. (closed and "ChevronRight.tga" or "Chevron.tga"))
	h.badge:Hide()
	return h, closed
end

function W.PaintRow(r)
	local c = r.conv
	if not c then return end
	local sel = c == W.selected
	local a = CH.ACCENT
	if sel then r.fill:SetVertexColor(a[1], a[2], a[3], 0.2)
	elseif r.hover then r.fill:SetVertexColor(1, 1, 1, 0.06)
	else r.fill:SetVertexColor(1, 1, 1, 0) end
	r.bar:SetShown(sel)
	local strong = sel or c.unread > 0 or c.mention
	local col = sel and C.text or (strong and C.body or C.muted)
	r.text:SetTextColor(col[1], col[2], col[3])
	K.SetFont(r.text, strong and "semi" or "med", 12)
	local n = c.unread
	local showClose = c.whisper and r.hover
	r.close:SetShown(showClose and true or false)
	if (n > 0 or c.mention) and not showClose then
		r.badge:Show()
		r.badge.text:SetText(c.mention and "@" or (n > 99 and "99+" or tostring(n)))
		r.badge:SetWidth(max(18, floor(r.badge.text:GetStringWidth() + 10)))
		if c.mention then r.badge.bg:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.95)
		else r.badge.bg:SetVertexColor(a[1], a[2], a[3], c.quiet and 0.4 or 0.85) end
	else
		r.badge:Hide()
	end
end

local function Visible(c)
	if c.always or c == W.selected then return true end
	if c.when and c.when() then return true end
	if c.isChannel then return c.joined or c.last > 0 end
	return c.last > 0
end

function W.Layout()
	if not win then return end
	W.dirty = false
	local chans, whispers = {}, {}
	for _, c in pairs(W.convs) do
		if c.whisper then whispers[#whispers + 1] = c
		elseif Visible(c) then chans[#chans + 1] = c end
	end
	-- fixed ones in their order, numbered channels after Nearby by number, Combat and System last
	local function rank(c)
		if c.order then return c.tail and (100 + c.order) or c.order end
		return 50 + (c.channel or 40)
	end
	table.sort(chans, function(x, y)
		local a, b = rank(x), rank(y)
		if a ~= b then return a < b end
		return x.label < y.label
	end)
	table.sort(whispers, function(x, y)
		if x.last ~= y.last then return x.last > y.last end
		return x.label < y.label
	end)
	local y, ri, gi = -8, 0, 0
	local function row(c, indent)
		ri = ri + 1
		local r = Row(ri)
		r.conv = c
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, y)
		r:SetPoint("TOPRIGHT", 0, y)
		r.dot:ClearAllPoints()
		r.dot:SetPoint("LEFT", 14 + indent, 0)
		r.text:SetText(c.label)
		local isPerson = c.whisper
		r.dot:SetShown(isPerson)
		r.glyph:SetShown(isPerson)
		r.hash:SetShown(not isPerson)
		if isPerson then Avatar(r, c.label, c.key) end
		r.hash:SetText(c.key == "loot" and "$" or c.key == "combat" and "!" or c.key == "system" and "i" or c.key == "nearby" and "~" or "#")
		W.PaintRow(r)
		r:Show()
		y = y - ROW_H
	end
	-- a folded section or group still shows the conversation you're in
	local function shown(list, closed)
		if not closed then return list end
		local keep = {}
		for _, c in ipairs(list) do if c == W.selected then keep[#keep + 1] = c end end
		return keep
	end
	local function place(list, hi, title, key)
		local h, closed = Head(hi, title, key)
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", 0, y)
		h:SetPoint("TOPRIGHT", 0, y)
		h:Show()
		HeadBadge(h, list, closed)
		y = y - 24
		if key == "channels" then
			-- channels outside any group first, then each group under its own folding header
			-- (Combat and System stay at the very bottom, under the groups)
			local loose, byGroup, tail = {}, {}, {}
			for _, c in ipairs(list) do
				local g = W.GroupOf(c)
				if g then
					byGroup[g] = byGroup[g] or {}
					table.insert(byGroup[g], c)
				elseif c.tail then
					tail[#tail + 1] = c
				else
					loose[#loose + 1] = c
				end
			end
			for _, c in ipairs(shown(loose, closed)) do row(c, 0) end
			for _, g in ipairs(W.Groups()) do
				local members = byGroup[g]
				if members then
					if closed then
						for _, c in ipairs(members) do if c == W.selected then row(c, 10) end end
					else
						gi = gi + 1
						local gh, gclosed = GroupHead(gi, g)
						gh:ClearAllPoints()
						gh:SetPoint("TOPLEFT", 0, y)
						gh:SetPoint("TOPRIGHT", 0, y)
						gh:Show()
						HeadBadge(gh, members, gclosed)
						y = y - ROW_H
						for _, c in ipairs(shown(members, gclosed)) do row(c, 10) end
					end
				end
			end
			for _, c in ipairs(shown(tail, closed)) do row(c, 0) end
		else
			for _, c in ipairs(shown(list, closed)) do row(c, 0) end
		end
		if #list == 0 and key == "whispers" and not closed then
			ri = ri + 1
			local r = Row(ri)
			r.conv = nil
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, y)
			r:SetPoint("TOPRIGHT", 0, y)
			r.dot:Hide(); r.glyph:Hide(); r.hash:Hide(); r.badge:Hide(); r.close:Hide(); r.bar:Hide()
			r.fill:SetVertexColor(1, 1, 1, 0)
			r.text:SetText("No whispers yet")
			r.text:SetTextColor(C.faint[1], C.faint[2], C.faint[3])
			K.SetFont(r.text, "body", 12)
			r:Show()
			y = y - ROW_H
		end
		y = y - 8
	end
	if CH.db.whispersFirst then
		place(whispers, 2, "WHISPERS", "whispers")
		place(chans, 1, "CHANNELS", "channels")
	else
		place(chans, 1, "CHANNELS", "channels")
		place(whispers, 2, "WHISPERS", "whispers")
	end
	for i = gi + 1, #gheads do gheads[i]:Hide() end
	for i = ri + 1, #rows do rows[i]:Hide(); rows[i].conv = nil end
	win.list:SetHeight(max(1, -y))
	if win.side.UpdateSlim then win.side.UpdateSlim() end
	W.PaintHeader()
end

local pending = CreateFrame("Frame")
pending:Hide()
pending:SetScript("OnUpdate", function(s) s:Hide(); W.Layout() end)
function W.Dirty()
	W.dirty = true
	if win then pending:Show() end
end

---------------------------------------------------------------------------
-- Picking a conversation, and where your messages go
---------------------------------------------------------------------------
local function EditBox()
	local eb = ChatEdit_ChooseBoxForSend and ChatEdit_ChooseBoxForSend()
	return eb or (ChatFrame1 and ChatFrame1.editBox) or _G.ChatFrame1EditBox
end

local function Aim(c)
	if not c or not c.send then return end
	local eb = EditBox()
	if not eb or not eb.SetAttribute then return end
	local t = c.send
	if t == "CHANNEL" then
		local num = c.channel
		if c.fullName and GetChannelName then
			local id = GetChannelName(c.fullName)
			if type(id) == "number" and id > 0 then num = id end
		end
		if not num then return end
		pcall(eb.SetAttribute, eb, "channelTarget", num)
	elseif t == "WHISPER" or t == "BN_WHISPER" then
		pcall(eb.SetAttribute, eb, "tellTarget", c.target)
	end
	pcall(eb.SetAttribute, eb, "chatType", t)
	pcall(eb.SetAttribute, eb, "stickyType", t)
	if ChatEdit_UpdateHeader then pcall(ChatEdit_UpdateHeader, eb) end
end

-- switch the open conversation between its normal view and the select view
function W.ToggleSelect(on)
	if not win then return end
	if on == nil then on = not W.selecting end
	local c = W.selected
	if on and not (c and c.pane) then on = false end
	W.selecting = on
	win.selectChip.text:SetText(on and "Done" or "Select")
	win.selectChip:SetOn(on)
	if not on then
		win.sel:Hide()
		win.selEdit:ClearFocus()
		if c and c.pane then c.pane:Show() end
		W.PaintHeader()
		return
	end
	local lines, sealed = {}, 0
	for i = 1, c.pane:GetNumMessages() do
		local t = c.pane:GetMessageInfo(i)
		if type(t) == "string" and not Secret(t) then
			-- lines the game seals (combat log text comes as |K...|k) can be shown but not read
			-- a sealed piece (a Battle.net name) reads as "?"; a line that's nothing but sealed pieces is left out
			local plain = CH.Copy.Plain(t)
			if plain:gsub("[%s%?]", "") ~= "" then lines[#lines + 1] = plain
			else sealed = sealed + 1 end
		else
			sealed = sealed + 1
		end
	end
	if sealed > 0 then
		table.insert(lines, 1, string.format("(%d line%s the game protects can't be copied and %s left out.)",
			sealed, sealed == 1 and "" or "s", sealed == 1 and "is" or "are"))
	end
	local text = table.concat(lines, "\n")
	local se = win.selEdit
	local file = CH.db.font == "optix" and K.FONT.body or (STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF")
	se:SetFont(file, CH.db.fontSize or 13, "")
	se:SetTextColor(C.body[1], C.body[2], C.body[3])
	se.text = text
	se:SetText(text)
	c.pane:Hide()
	win.sel:Show()
	win.sub:SetText("Drag over the text you want, then Ctrl+C")
	se:SetFocus()
	se:SetCursorPosition(#text)
	C_Timer.After(0, function() win.sel:SetVerticalScroll(win.sel:GetVerticalScrollRange()) end)
end

function W.Select(c)
	if not c then return end
	if W.selecting then W.ToggleSelect(false) end
	if W.selected and W.selected.pane then W.selected.pane:Hide() end
	W.selected = c
	CH.db.selected = c.key
	c.unread, c.mention = 0, nil
	if c.pane then c.pane:Show() end
	-- Combat's lines are protected by the game (they can be shown but not read), so no Select there
	if win and win.selectChip then win.selectChip:SetShown(c.key ~= "combat") end
	Aim(c)
	W.Layout()
	W.UpdateJump()
end

function W.CloseWhisper(c)
	if c.pane then c.pane:Hide(); c.pane:Clear() end
	W.convs[c.key] = nil
	if CH.history.meta then CH.history.meta[c.key] = nil end
	if CH.history.convs then CH.history.convs[c.key] = nil end
	if W.selected == c then W.selected = nil; W.Select(W.convs.nearby) else W.Layout() end
end

function W.PaintHeader()
	if not win then return end
	local c = W.selected
	win.title:SetText(c and c.label or "")
	local sub = c and (c.whisper and (c.bn and "Battle.net whisper" or "Whisper") or c.desc) or ""
	if c and c.key == "guild" and GetNumGuildMembers then
		local total, online = GetNumGuildMembers()
		if type(online) == "number" and online > 0 then sub = string.format("%d online", online) end
	end
	win.sub:SetText(sub or "")
	local placeholder
	if not c or not c.send then placeholder = "Pick a channel or whisper to write in it"
	elseif c.whisper then placeholder = "Message " .. c.label
	else placeholder = "Message " .. c.label end
	win.hint:SetText(placeholder)
end

function W.UpdateJump()
	if not win then return end
	local p = W.selected and W.selected.pane
	local up = p and p.GetScrollOffset and p:GetScrollOffset() > 0
	win.jump:SetShown(up and true or false)
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function Save()
	local p, _, rp, x, y = win:GetPoint()
	local d = CH.db.win
	d.point, d.rel, d.x, d.y = p, rp, floor(x + 0.5), floor(y + 0.5)
	d.w, d.h = floor(win:GetWidth() + 0.5), floor(win:GetHeight() + 0.5)
end

function W.ApplyLook()
	if not win then return end
	local a = CH.db.bgAlpha or 0.55
	win.base:SetVertexColor(0.024, 0.039, 0.094, 0.35 + 0.6 * a)
	win.sideFill:SetVertexColor(0.012, 0.02, 0.06, 0.25 + 0.5 * a)
	win:SetScale(CH.db.win.scale or 1)
	for _, c in pairs(W.convs) do if c.pane then W.StyleText(c.pane) end end
end

local function Build()
	local d = CH.db.win
	win = CreateFrame("Frame", "OptixChatWindow", UIParent)
	win:SetSize(d.w or 620, d.h or 380)
	win:SetPoint(d.point or "BOTTOMLEFT", UIParent, d.rel or d.point or "BOTTOMLEFT", d.x or 16, d.y or 40)
	win:SetFrameStrata("LOW")
	win:SetMovable(true)
	win:SetResizable(true)
	if win.SetResizeBounds then win:SetResizeBounds(380, 180, 1400, 900) elseif win.SetMinResize then win:SetMinResize(380, 180) end
	win:SetClampedToScreen(true)
	win:EnableMouse(true)
	win.base = K:SkinPanel(win, { accent = CH.ACCENT, radius = 12, glowW = 300, glowH = 120 })

	-- sidebar
	local side = CreateFrame("ScrollFrame", nil, win)
	side:SetPoint("TOPLEFT", 0, -HEAD_H)
	side:SetPoint("BOTTOMLEFT", 0, 6)
	side:SetWidth(SIDE_W)
	side:EnableMouseWheel(true)
	side:SetScript("OnMouseWheel", function(s, dlt)
		local v = s:GetVerticalScroll() - dlt * 24
		s:SetVerticalScroll(max(0, min(v, s:GetVerticalScrollRange())))
	end)
	win.side = side
	local list = CreateFrame("Frame", nil, side)
	list:SetSize(SIDE_W, 10)
	side:SetScrollChild(list)
	win.list = list
	K:SlimScroll(side, CH.ACCENT)
	win.sideFill = K:Round(win, "BACKGROUND", "Fill12", 1, 1, 1, 1, 2)
	win.sideFill:SetPoint("TOPLEFT", 1, -1)
	win.sideFill:SetPoint("BOTTOMLEFT", 1, 1)
	win.sideFill:SetWidth(SIDE_W)
	local split = K:Solid(win, "ARTWORK", C.edge[1], C.edge[2], C.edge[3], 0.1)
	split:SetWidth(1)
	split:SetPoint("TOPLEFT", SIDE_W, -1)
	split:SetPoint("BOTTOMLEFT", SIDE_W, 1)

	-- the top bar: Optix badge over the sidebar, the conversation's name on the right
	local head = CreateFrame("Frame", nil, win)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(HEAD_H)
	head:EnableMouse(true)
	head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function() if not CH.db.win.locked then win:StartMoving() end end)
	head:SetScript("OnDragStop", function() win:StopMovingOrSizing(); Save() end)
	local eb = K:Text(head, "med", 10, CH.ACCENT)
	eb:SetPoint("LEFT", 16, 6)
	eb:SetText("OPTIX")
	local brand = K:Text(head, "head", 13, C.text)
	brand:SetPoint("LEFT", 16, -7)
	brand:SetText("Chat")
	win.title = K:Text(head, "head", 15, C.text)
	win.title:SetPoint("LEFT", head, "LEFT", SIDE_W + 14, 6)
	win.sub = K:Text(head, "body", 11, C.dim)
	win.sub:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -1)
	win.sub:SetPoint("RIGHT", head, "RIGHT", -150, 0)
	win.sub:SetWordWrap(false)
	local gear = K:Chip(head, "Settings", function() OptixKit:Toggle("chat") end, CH.ACCENT, nil, 20)
	K.SetFont(gear.text, "med", 11)
	gear:SetWidth(62)
	gear:SetPoint("RIGHT", -10, 0)
	local copy = K:Chip(head, "Select", function() W.ToggleSelect() end, CH.ACCENT, nil, 20)
	K.SetFont(copy.text, "med", 11)
	copy:SetWidth(52)
	copy:SetPoint("RIGHT", gear, "LEFT", -6, 0)
	win.selectChip = copy
	local line = K:Solid(win, "ARTWORK", C.edge[1], C.edge[2], C.edge[3], 0.1)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", SIDE_W, -HEAD_H)
	line:SetPoint("TOPRIGHT", -1, -HEAD_H)

	-- the conversation
	local body = CreateFrame("Frame", nil, win)
	body:SetPoint("TOPLEFT", SIDE_W + 1, -HEAD_H - 1)
	body:SetPoint("BOTTOMRIGHT", 0, COMPOSE_H + 10)
	win.body = body
	local jump = K:Chip(body, "Jump to latest", function()
		if W.selected and W.selected.pane then W.selected.pane:ScrollToBottom() end
		W.UpdateJump()
	end, CH.ACCENT, nil, 20)
	K.SetFont(jump.text, "med", 11)
	jump:SetWidth(98)
	jump:SetPoint("BOTTOMRIGHT", -12, 6)
	jump:SetFrameLevel(body:GetFrameLevel() + 10)
	jump:SetOn(true)
	jump:Hide()
	win.jump = jump

	-- the select view: the conversation as plain text you can drag across and copy
	local sv = CreateFrame("ScrollFrame", nil, body, "UIPanelScrollFrameTemplate")
	sv:SetPoint("TOPLEFT", 12, -6)
	sv:SetPoint("BOTTOMRIGHT", -24, 6)
	K:SlimScroll(sv, CH.ACCENT)
	local se = CreateFrame("EditBox", nil, sv)
	se:SetMultiLine(true)
	se:SetAutoFocus(false)
	se:SetWidth(400)
	se:SetScript("OnEscapePressed", function() W.ToggleSelect(false) end)
	se:SetScript("OnTextChanged", function(e, user) if user and e.text then e:SetText(e.text) end end)
	sv:SetScrollChild(se)
	sv:HookScript("OnSizeChanged", function(_, w) if w and w > 0 then se:SetWidth(w) end end)
	sv:Hide()
	win.sel, win.selEdit = sv, se

	-- the message box: the game's edit box sits in here while it's open
	local compose = CreateFrame("Button", nil, win)
	compose:SetPoint("BOTTOMLEFT", SIDE_W + 10, 8)
	compose:SetPoint("BOTTOMRIGHT", -10, 8)
	compose:SetHeight(COMPOSE_H)
	local cf = K:Round(compose, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85)
	cf:SetAllPoints()
	compose.edge = K:Round(compose, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.2)
	compose.edge:SetAllPoints()
	win.hint = K:Text(compose, "body", 13, C.dim)
	win.hint:SetPoint("LEFT", 12, 0)
	compose:SetScript("OnClick", function() W.OpenCompose("") end)
	local acc = 0
	compose:SetScript("OnUpdate", function(_, el)
		acc = acc + el
		if acc < 0.05 then return end
		acc = 0
		W.WatchCompose()
	end)
	win.compose = compose

	-- resize grip
	local grip = CreateFrame("Button", nil, win)
	grip:SetSize(14, 14)
	grip:SetPoint("BOTTOMRIGHT", -2, 2)
	grip:SetFrameLevel(win:GetFrameLevel() + 20)
	local gt = K:Icon(grip, "Fade.tga", 10, C.dim)
	gt:SetPoint("BOTTOMRIGHT", -2, 2)
	gt:SetAlpha(0.25)
	grip:SetScript("OnMouseDown", function() if not CH.db.win.locked then win:StartSizing("BOTTOMRIGHT") end end)
	grip:SetScript("OnMouseUp", function() win:StopMovingOrSizing(); Save() end)

	for _, c in pairs(W.convs) do NewPane(c) end
	W.ApplyLook()
	return win
end

-- open the message box on the conversation you're in; text (a link, say) goes in it
function W.OpenCompose(text)
	Aim(W.selected)
	text = type(text) == "string" and text or ""
	if ChatFrame_OpenChat then ChatFrame_OpenChat(text)
	elseif ChatFrameUtil and ChatFrameUtil.OpenChat then ChatFrameUtil.OpenChat(text)
	else
		local eb = EditBox()
		if eb then eb:Show(); eb:SetFocus(); if text ~= "" then eb:Insert(text) end end
	end
end

---------------------------------------------------------------------------
-- Putting the game's chat away
---------------------------------------------------------------------------
local function KeepHidden(f)
	if not f or f.optixHidden then return end
	f.optixHidden = true
	f:HookScript("OnShow", function(s) if CH.db.mode == "window" then s:Hide() end end)
	f:Hide()
end

-- the game's combat log window: it only keeps its log moving while it's shown, so instead of being
-- hidden it stays "shown" but invisible, tiny, and out of the mouse's way
local function Ghost(f)
	if not f or f.optixGhost then return end
	f.optixGhost = true
	local function apply()
		if CH.db.mode ~= "window" then return end
		f.optixGhosting = true
		f:SetAlpha(0)
		f:SetScale(0.01)
		f:EnableMouse(false)
		if f.EnableMouseWheel then f:EnableMouseWheel(false) end
		if f.SetHyperlinksEnabled then pcall(f.SetHyperlinksEnabled, f, false) end
		f.optixGhosting = false
	end
	hooksecurefunc(f, "SetAlpha", function(s, a) if a ~= 0 and not s.optixGhosting and CH.db.mode == "window" then apply() end end)
	hooksecurefunc(f, "SetScale", function(s, a) if a ~= 0.01 and not s.optixGhosting and CH.db.mode == "window" then apply() end end)
	f:HookScript("OnHide", function(s)
		if CH.db.mode == "window" then C_Timer.After(0, function() if not s:IsShown() then s:Show() end end) end
	end)
	apply()
	f:Show()
end

local function PlaceEditBox(eb)
	if not eb or not win then return end
	eb:SetParent(win.compose)
	eb:ClearAllPoints()
	eb:SetPoint("TOPLEFT", win.compose, "TOPLEFT", -4, 0)
	eb:SetPoint("BOTTOMRIGHT", win.compose, "BOTTOMRIGHT", 4, 0)
	eb:SetFrameLevel(win.compose:GetFrameLevel() + 2)
	if eb.optixBox then eb.optixBox:Hide() end
	if not eb.optixWin then
		eb.optixWin = true
		eb:HookScript("OnShow", function(s) if CH.db.mode == "window" then PlaceEditBox(s) end end)
		eb:HookScript("OnEditFocusLost", function() if CH.db.mode == "window" then Aim(W.selected) end end)
	end
	W.boxes = W.boxes or {}
	W.boxes[eb] = true
end

-- while you type, the edit box shows and the "Message ..." hint hides; otherwise
-- the hint shows and the edit box (which the game can leave up, with its last
-- channel and text) is see-through
local typing
function W.WatchCompose()
	local focus
	for eb in pairs(W.boxes or {}) do
		local has = eb:IsShown() and eb:HasFocus()
		if has then focus = eb end
		eb:SetAlpha(has and 1 or 0)
	end
	if (focus ~= nil) == typing then return end
	typing = focus ~= nil
	win.hint:SetShown(not typing)
	local a = CH.ACCENT
	if typing then win.compose.edge:SetVertexColor(a[1], a[2], a[3], 0.65)
	else win.compose.edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.2) end
end

local function AddGroups(f)
	for _, g in ipairs(GROUPS) do
		if f.AddMessageGroup then pcall(f.AddMessageGroup, f, g)
		elseif ChatFrame_AddMessageGroup then pcall(ChatFrame_AddMessageGroup, f, g) end
	end
end

-- channels other addons use for their own messages (Optix Travel's); never shown
local HIDDEN = { optixtravel = true, optixmarket = true }
W.HIDDEN_CHANNELS = HIDDEN
local function Channels()
	if not GetChannelList then return end
	local t = { GetChannelList() }
	for _, c in pairs(W.convs) do if c.isChannel then c.joined = nil end end
	local i = 1
	while i <= #t do
		local num, name = t[i], t[i + 1]
		if type(num) == "number" and type(name) == "string" and not Secret(name) and not HIDDEN[name:lower()] then
			local _, full = GetChannelName(num)
			local c = ChannelConv(num, type(full) == "string" and full or name)
			c.joined = true
			if ChatFrame1 then
				if ChatFrame1.AddChannel then pcall(ChatFrame1.AddChannel, ChatFrame1, name)
				elseif ChatFrame_AddChannel then pcall(ChatFrame_AddChannel, ChatFrame1, name) end
			end
		end
		i = i + 3
	end
	W.Dirty()
end

function W.HideGame()
	for _, f in ipairs(CH.Frames()) do
		if not f.optixEvent and f.HookScript then
			f.optixEvent = true
			f:HookScript("OnEvent", function(s, e, ...) W.Flush(s, e, ...) end)
		end
		if f == (_G.COMBATLOG or ChatFrame2) then Ghost(f) else KeepHidden(f) end
		KeepHidden(_G[f:GetName() .. "Tab"])
		local eb = _G[f:GetName() .. "EditBox"] or f.editBox
		PlaceEditBox(eb)
	end
	for _, n in ipairs({ "CombatLogQuickButtonFrame_Custom", "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton",
		"ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton", "TextToSpeechButtonFrame" }) do
		KeepHidden(_G[n])
	end
end

local function HookCombatLog()
	-- the game fills its combat log window only once its combat log addon is loaded
	local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
	local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	if load and loaded and not loaded("Blizzard_CombatLog") then pcall(load, "Blizzard_CombatLog") end
	local f = _G.COMBATLOG or ChatFrame2
	if not f or f.optixCombat then return end
	f.optixCombat = true
	-- the game adds its combat log lines without going through the frame's AddMessage, so instead
	-- its line buffer is read a few times a second and the new lines are passed on
	local buf = f.historyBuffer
	if not (buf and buf.GetEntryAtIndex and buf.GetNumElements) then
		W.combatErr = "no line buffer on " .. tostring(f:GetName())
		return
	end
	-- every line already there counts as seen; each tick, unseen lines at either end are the new
	-- ones (whichever end the game adds to), passed on oldest first
	local seen = setmetatable({}, { __mode = "k" })
	for k = 1, buf:GetNumElements() do local e = buf:GetEntryAtIndex(k); if type(e) == "table" then seen[e] = true end end
	C_Timer.NewTicker(0.2, function()
		local n = buf:GetNumElements()
		if n == 0 then return end
		local top, bottom = {}, {}
		for k = 1, math.min(n, 200) do
			local e = buf:GetEntryAtIndex(k)
			if type(e) ~= "table" or seen[e] then break end
			top[#top + 1] = e
		end
		for k = n, math.max(1, n - 199), -1 do
			local e = buf:GetEntryAtIndex(k)
			if type(e) ~= "table" or seen[e] then break end
			bottom[#bottom + 1] = e
		end
		local fresh = #top > 0 and #bottom == 0 and top or #bottom > 0 and #top == 0 and bottom or nil
		for _, e in ipairs(top) do seen[e] = true end
		for _, e in ipairs(bottom) do seen[e] = true end
		if fresh then
			W.combatEnd = fresh == top and "top" or "bottom"
			W.combatBatches = (W.combatBatches or 0) + 1
			W.combatBiggest = math.max(W.combatBiggest or 0, #fresh)
		end
		if not fresh or CH.db.mode ~= "window" then return end
		for k = #fresh, 1, -1 do
			local e = fresh[k]
			W.ReceiveCombat(e.message, e.r, e.g, e.b)
		end
	end)
end

-- what the Combat channel shows: the game's combat log filter. "Everyone" is a filter Optix Chat adds
-- to the game's list (every kind of line, from anyone); the other two are the game's own.
local EVERYONE = "Everyone (Optix)"
local VIEW_NAMES = { mine = "My actions", me = "What happened to me?" }
local function Copy(t)
	if CopyTable then return CopyTable(t) end
	local o = {}
	for k, v in pairs(t) do o[k] = type(v) == "table" and Copy(v) or v end
	return o
end
function W.CombatView()
	local F = rawget(_G, "Blizzard_CombatLog_Filters")
	if type(F) ~= "table" or type(F.filters) ~= "table" or not F.filters[1] then
		W.viewResult = "no filter list (" .. type(F) .. ")"
		return
	end
	local want = CH.db.combatView or "everyone"
	local idx
	if want == "everyone" then
		for i, f in ipairs(F.filters) do if f.name == EVERYONE then idx = i end end
		if not idx then
			local events = {}
			for _, f in ipairs(F.filters) do
				for _, sub in ipairs(f.filters or {}) do
					for ev in pairs(sub.eventList or {}) do events[ev] = true end
				end
			end
			local copy = Copy(F.filters[1])
			copy.name, copy.quickButtonName = EVERYONE, "Everyone"
			copy.tooltip = "Everything in the combat log, from everyone (added by Optix Chat)."
			copy.onQuickBar = false
			copy.filters = { { eventList = events } }
			F.filters[#F.filters + 1] = copy
			idx = #F.filters
		end
	else
		for i, f in ipairs(F.filters) do if f.name == VIEW_NAMES[want] then idx = i end end
	end
	W.viewResult = "wanted " .. tostring(want) .. ", filter " .. tostring(idx) .. " of " .. #F.filters .. ", current " .. tostring(F.currentFilter)
	if not idx or F.currentFilter == idx then return end
	-- switching the game's combat log from addon code trips its protected code, so the choice is only
	-- saved here; the game picks it up as it loads, on the next /reload
	F.currentFilter = idx
	W.viewPending = true
	CH.Print("Combat will show " .. (want == "everyone" and "everyone's actions" or want == "mine" and "your actions" or "what's done to you") .. " after a /reload.")
end

function W.Replay()
	W.PruneHistory()
	local H = CH.history.convs
	if not (CH.db.history and H) then return end
	CH.Msg.replaying = true
	for key, list in pairs(H) do
		if #list > 0 then
			local meta = CH.history.meta and CH.history.meta[key]
			local c
			if meta then
				-- newest whisper on top: the time of its last line, if the saved time is missing
				local t = meta.last or 0
				if t == 0 and list[#list] then t = list[#list].t or 0 end
				c = WhisperConv(meta.label, meta.bn); c.last = t
				CH.history.meta[key].last = t
			elseif key:match("^ch:") then c = W.Conv(key, { label = list.label or key:sub(4), isChannel = true, send = "CHANNEL" })
			else c = W.Conv(key) end
			if c.pane then
				c.pane:AddMessage("|cff6f82a3— earlier —|r")
				for _, e in ipairs(list) do pcall(c.pane.AddMessage, c.pane, CH.Msg.Stamp(e.m, e.t), e.r, e.g, e.b) end
				c.pane:AddMessage("|cff6f82a3— now —|r")
			end
		end
	end
	CH.Msg.replaying = false
end

function W.Init()
	BuildIDs()
	for _, d in ipairs(FIXED) do W.Conv(d.key) end
	CH.db.collapsed = CH.db.collapsed or {}
	Build()
	W.HideGame()
	if ChatFrame1 then AddGroups(ChatFrame1) end
	Channels()
	HookCombatLog()
	C_Timer.After(1, function()
		local ok, err = pcall(W.CombatView)
		if not ok then W.viewResult = "error: " .. tostring(err) end
	end)
	W.Replay()
	local start = W.convs[CH.db.selected or ""] or W.convs.nearby
	W.Select(start)
	win:Show()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "CHANNEL_UI_UPDATE", "CHAT_MSG_CHANNEL_NOTICE", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE",
		"PLAYER_GUILD_UPDATE", "GUILD_ROSTER_UPDATE", "ADDON_LOADED", "UPDATE_CHAT_WINDOWS" }) do pcall(ev.RegisterEvent, ev, e) end
	pcall(ev.RegisterEvent, ev, "PLAYER_LOGOUT")
	ev:SetScript("OnEvent", function(_, e, arg)
		if e == "PLAYER_LOGOUT" then
			-- how the combat log fared this session, saved for working on it (/reload writes it out)
			local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
			local f = _G.COMBATLOG or ChatFrame2
			OptixDevDump = OptixDevDump or {}
			OptixDevDump["chat combat"] = {
				"Blizzard_CombatLog loaded: " .. tostring(loaded and loaded("Blizzard_CombatLog")),
				"COMBATLOG: " .. tostring(_G.COMBATLOG and (_G.COMBATLOG:GetName() or "unnamed")),
				"hooked frame: " .. tostring(f and f:GetName()) .. ", hooked " .. tostring(f and f.optixCombat),
				"lines seen " .. W.combatSeen .. ", failed " .. W.combatFailed .. ", last error " .. tostring(W.combatErr),
				"frame lines: " .. tostring(f and f.GetNumMessages and f:GetNumMessages()),
				"view: " .. tostring(W.viewResult),
				"new lines arrive at the " .. tostring(W.combatEnd) .. "; batches " .. tostring(W.combatBatches) .. ", biggest " .. tostring(W.combatBiggest),
			}
			return
		end
		if e == "ADDON_LOADED" then
			if arg == "Blizzard_CombatLog" then HookCombatLog(); C_Timer.After(1, function() pcall(W.CombatView) end) end
			return
		end
		if e == "CHANNEL_UI_UPDATE" or e == "CHAT_MSG_CHANNEL_NOTICE" or e == "PLAYER_ENTERING_WORLD" then
			C_Timer.After(0.5, Channels)
		end
		if e == "UPDATE_CHAT_WINDOWS" or e == "PLAYER_ENTERING_WORLD" then W.HideGame() end
		if e == "UPDATE_CHAT_WINDOWS" then W.ResetOwners() end   -- chat window settings changed
		W.Dirty()
	end)
	-- the first time you whisper someone (typing /w), their conversation opens too
	if type(ChatEdit_SendText) == "function" then
		hooksecurefunc("ChatEdit_SendText", function(eb)
			local t = eb and eb.GetAttribute and eb:GetAttribute("chatType")
			if (t == "WHISPER" or t == "BN_WHISPER") and not Secret(t) then
				local who = eb:GetAttribute("tellTarget")
				if type(who) == "string" and not Secret(who) then
					local c = W.convs[(t == "BN_WHISPER" and "bn:" or "w:") .. who:lower()]
					if c and c ~= W.selected then W.Select(c) end
				end
			end
		end)
	end
end

function W.Shown() return win and win:IsShown() end
function W.Toggle() if win then win:SetShown(not win:IsShown()) end end
function W.Reset()
	CH.db.win = { point = "BOTTOMLEFT", rel = "BOTTOMLEFT", x = 16, y = 40, w = 620, h = 380, scale = 1 }
	if win then
		win:ClearAllPoints()
		win:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 16, 40)
		win:SetSize(620, 380)
		win:SetScale(1)
	end
end
