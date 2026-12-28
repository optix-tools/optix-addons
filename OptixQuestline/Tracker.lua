-- Optix Questline: quest tracker
-- Your quest log on the right side of the screen, in the Optix look: quests
-- grouped under their zones (click a zone to fold it), each with its level and
-- dungeon or raid tag, its objectives, how far away the next step is, and
-- "Ready to turn in" with who to take it to. Click a quest for a waypoint to its
-- next step; right-click for more. It can turn off Questie's tracker and the
-- game's own, so this is the only one on screen.
local ADDON, QL = ...
local D = QL.Data
local R = QL.Route
local K = OptixKit
local C = K.C
local format, floor, max, min = string.format, math.floor, math.max, math.min

local T = {}
QL.Tracker = T

local A = { 0.949, 0.714, 0.196 }     -- Questline's gold
local HEAD = 34

local DEFAULTS = {
	shown = true, locked = false, width = 270, maxHeight = 520, alpha = 0.9, scale = 1,
	which = "all",            -- "all" quests in your log, or only "watched" ones
	order = "log",            -- "log": by zone, as in your quest log; "near": closest first; "ready": turn-ins first
	distance = true,          -- how far away each quest's next step is
	hideDone = false,         -- leave out objectives you've finished
	hideQuestie = true,       -- turn off Questie's tracker
	hideGame = true,          -- hide the game's own tracker
	collapsed = false,
	zones = {},               -- [zone name] = true when folded
}

function T.Settings()
	OptixQuestlineDB = OptixQuestlineDB or {}
	local db = OptixQuestlineDB
	db.tracker = db.tracker or {}
	local t = db.tracker
	for k, v in pairs(DEFAULTS) do
		if t[k] == nil then t[k] = type(v) == "table" and {} or v end
	end
	if not t.solid then          -- the first build was too see-through
		t.solid = true
		if t.alpha and t.alpha < 0.9 then t.alpha = 0.9 end
	end
	return t
end

local function Secret(v) return issecretvalue and issecretvalue(v) == true end

---------------------------------------------------------------------------
-- Reading the quest log (the newer C_QuestLog calls on Forever, the older
-- ones elsewhere)
---------------------------------------------------------------------------
local Q = C_QuestLog or {}

local function NumEntries()
	if Q.GetNumQuestLogEntries then return Q.GetNumQuestLogEntries() or 0 end
	return GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
end

local function Entry(i)
	if Q.GetInfo then
		local info = Q.GetInfo(i)
		if not info then return nil end
		local done, failed
		if not info.isHeader and info.questID then
			failed = Q.IsFailed and Q.IsFailed(info.questID)
			done = not failed and Q.IsComplete and Q.IsComplete(info.questID)
		end
		return info.title, info.level, info.isHeader, info.questID, done, failed
	end
	if GetQuestLogTitle then
		local title, level, _, header, _, comp, _, id = GetQuestLogTitle(i)
		return title, level, header, id, comp == 1, comp == -1
	end
end

local function Watched(i, id)
	if Q.GetQuestWatchType then return Q.GetQuestWatchType(id) ~= nil end
	if IsQuestWatched then return IsQuestWatched(i) and true or false end
	return true
end

local function Objectives(i, id)
	local out = {}
	if Q.GetQuestObjectives then
		local list = Q.GetQuestObjectives(id)
		for _, o in ipairs(list or {}) do
			if type(o.text) == "string" and not Secret(o.text) and o.text ~= "" then
				out[#out + 1] = { text = o.text, done = o.finished and true or false }
			end
		end
	elseif GetNumQuestLeaderBoards then
		for j = 1, GetNumQuestLeaderBoards(i) or 0 do
			local text, _, finished = GetQuestLogLeaderBoard(j, i)
			if type(text) == "string" and text ~= "" then out[#out + 1] = { text = text, done = finished and true or false } end
		end
	end
	return out
end

local function MaxQuests()
	if Q.GetMaxNumQuestsCanAccept then
		local ok, n = pcall(Q.GetMaxNumQuestsCanAccept)
		if ok and type(n) == "number" and n > 0 then return n end
	end
	return MAX_QUESTLOG_QUESTS or 25
end

-- who to hand a finished quest to (from Questie's database)
local turnIn = {}
local function TurnInName(id)
	if turnIn[id] ~= nil then return turnIn[id] or nil end
	local name = false
	local M = D.M
	if M and M.DB and M.DB.QueryQuestSingle then
		local ok, by = pcall(M.DB.QueryQuestSingle, id, "finishedBy")
		if ok and type(by) == "table" then
			local npc = by[1] and by[1][1]
			local obj = by[2] and by[2][1]
			if npc and M.DB.QueryNPCSingle then
				local ok2, n = pcall(M.DB.QueryNPCSingle, npc, "name")
				if ok2 and type(n) == "string" then name = n end
			elseif obj and M.DB.QueryObjectSingle then
				local ok2, n = pcall(M.DB.QueryObjectSingle, obj, "name")
				if ok2 and type(n) == "string" then name = n end
			end
		end
	end
	turnIn[id] = name
	return name or nil
end

function T:Read()
	local list, zone = {}, nil
	local total = 0
	for i = 1, NumEntries() do
		local title, level, header, id, done, failed = Entry(i)
		if type(title) == "string" and not Secret(title) then
			if header then
				zone = title
			elseif id then
				total = total + 1
				list[#list + 1] = { index = i, id = id, title = title, level = level, zone = zone or "Other",
					done = done, failed = failed, watched = Watched(i, id) }
			end
		end
	end
	return list, total
end

---------------------------------------------------------------------------
-- Where each quest's next step is (worked out now and then; the distance to
-- it is updated every second)
---------------------------------------------------------------------------
local spots, spotAt = {}, {}
local function Spot(q, from)
	local now = GetTime()
	local key = q.id .. (q.done and ":t" or ":o")
	if spotAt[key] and now - spotAt[key] < 15 then return spots[key] end
	local s
	if q.done then s = R.EndSpot(q.id, from) else s = R.ObjectiveSpot(q.id, from) or R.EndSpot(q.id, from) end
	spots[key], spotAt[key] = s or false, now
	return s
end

local function Distance(q, from)
	if not from then return nil end
	local ok, s = pcall(Spot, q, from)
	if not ok or not s or s.cont ~= from.cont then return nil, s end
	return math.sqrt((s.x - from.x) ^ 2 + (s.y - from.y) ^ 2), s
end

local function Yards(d)
	if not d then return "" end
	if d >= 1000 then return format("%.1fk yd", d / 1000) end
	return format("%d yd", floor(d / 10 + 0.5) * 10)
end

---------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------
local f
local rows = {}

local function SavePoint()
	local p, _, rp, x, y = f:GetPoint(1)
	T.Settings().point = { p, rp, floor(x + 0.5), floor(y + 0.5) }
end

local function LevelColor(level)
	if GetQuestDifficultyColor and type(level) == "number" then
		local c = GetQuestDifficultyColor(level)
		if c then return c.r, c.g, c.b end
	end
	return 1, 0.82, 0
end

local function Row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, f.child)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r.hl = K:Round(r, "BACKGROUND", "Fill8", 1, 1, 1, 0)
	r.hl:SetPoint("TOPLEFT", -6, 1)
	r.hl:SetPoint("BOTTOMRIGHT", 4, -1)
	r.chev = K:Icon(r, "Chevron.tga", 8, C.dim)
	r.chev:SetPoint("LEFT", 0, 0)
	r.text = K:Text(r, "body", 12, C.body)
	r.text:SetJustifyH("LEFT")
	r.right = K:Text(r, "body", 11, C.dim)
	r.right:SetJustifyH("RIGHT")
	r.right:SetPoint("TOPRIGHT", 0, -1)
	r:SetScript("OnEnter", function(s)
		if s.kind ~= "zone" then s.hl:SetVertexColor(1, 1, 1, 0.05) end
		if s.q then
			if QL.QuestTooltip then pcall(QL.QuestTooltip, QL, s, s.q.id) else GameTooltip:SetOwner(s, "ANCHOR_LEFT"); GameTooltip:SetText(s.q.title) end
			GameTooltip:ClearAllPoints()
			GameTooltip:SetPoint("TOPRIGHT", s, "TOPLEFT", -12, 0)
			if s.q.dist then GameTooltip:AddLine(Yards(s.q.dist) .. " to the next step", C.muted[1], C.muted[2], C.muted[3]) end
			GameTooltip:AddLine("Click: waypoint to the next step.  Right-click: track, details, share, abandon.", 0.6, 0.65, 0.75, true)
			GameTooltip:Show()
		end
	end)
	r:SetScript("OnLeave", function(s) s.hl:SetVertexColor(1, 1, 1, 0); GameTooltip:Hide() end)
	r:SetScript("OnClick", function(s, button) T.Click(s, button) end)
	rows[i] = r
	return r
end

local function Build()
	local opt = T.Settings()
	f = CreateFrame("Frame", "OptixQuestTracker", UIParent)
	f:SetSize(opt.width, 200)
	local p = opt.point
	if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -230) end
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f.base = K:SkinPanel(f, { accent = A, radius = 12, glowW = 220, glowH = 90 })

	local head = CreateFrame("Button", nil, f)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(HEAD)
	head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function() if not T.Settings().locked then f:StartMoving() end end)
	head:SetScript("OnDragStop", function() f:StopMovingOrSizing(); SavePoint() end)
	head:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	head:SetScript("OnClick", function(_, button)
		local o = T.Settings()
		if button == "RightButton" then
			K:OpenPopup(head, {
				{ value = "log", text = "By zone" },
				{ value = "ready", text = "Ready to turn in first" },
				{ value = "near", text = "Closest first" },
			}, o.order, function(v) o.order = v; T:Update() end)
			return
		end
		o.collapsed = not o.collapsed
		T:Update()
	end)
	local eb = K:Text(head, "med", 9, A)
	eb:SetPoint("TOPLEFT", 14, -6)
	eb:SetText("OPTIX")
	f.title = K:Text(head, "head", 13, C.text)
	f.title:SetPoint("TOPLEFT", eb, "BOTTOMLEFT", 0, -1)
	f.title:SetText("Quests")
	f.count = K:Text(head, "med", 11, C.muted)
	f.count:SetPoint("RIGHT", -30, -1)
	f.fold = K:Icon(head, "Chevron.tga", 10, C.muted)
	f.fold:SetPoint("RIGHT", -12, -1)
	head:SetScript("OnEnter", function()
		GameTooltip:SetOwner(head, "ANCHOR_LEFT")
		GameTooltip:SetText("Quests", 1, 1, 1)
		GameTooltip:AddLine("Click to fold or unfold. Right-click to change the order. Drag to move (unless locked).", 0.6, 0.65, 0.75, true)
		GameTooltip:Show()
	end)
	head:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.head = head
	f.line = K:Solid(f, "ARTWORK", C.edge[1], C.edge[2], C.edge[3], 0.1)
	f.line:SetHeight(1)
	f.line:SetPoint("TOPLEFT", 1, -HEAD)
	f.line:SetPoint("TOPRIGHT", -1, -HEAD)

	local sf = CreateFrame("ScrollFrame", nil, f)
	sf:SetPoint("TOPLEFT", 14, -HEAD - 6)
	sf:SetPoint("BOTTOMRIGHT", -12, 8)
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(s, d)
		local v = s:GetVerticalScroll() - d * 40
		s:SetVerticalScroll(max(0, min(v, s:GetVerticalScrollRange())))
	end)
	local child = CreateFrame("Frame", nil, sf)
	child:SetSize(opt.width - 26, 10)
	sf:SetScrollChild(child)
	K:SlimScroll(sf, A)
	f.scroll, f.child = sf, child
	f:Hide()
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
function T:Update()
	if not f then return end
	local opt = T.Settings()
	if not opt.shown then f:Hide() return end
	f:SetScale(opt.scale or 1)
	f:SetWidth(opt.width)
	local a = opt.alpha or 0.9
	f.base:SetVertexColor(0.024, 0.039, 0.094, a)
	if f.skinStars then f.skinStars:SetAlpha(a) end

	local list, total = self:Read()
	f.count:SetText(format("%d/%d", total, MaxQuests()))
	f.fold:SetTexture(K.media .. (opt.collapsed and "ChevronRight.tga" or "Chevron.tga"))
	if total == 0 then f:Hide() return end
	f:Show()
	if opt.collapsed then
		for _, r in ipairs(rows) do r:Hide() end
		f.scroll:Hide(); f.line:Hide()
		f:SetHeight(HEAD)
		return
	end
	f.scroll:Show(); f.line:Show()

	local shown = {}
	for _, q in ipairs(list) do
		if opt.which ~= "watched" or q.watched then shown[#shown + 1] = q end
	end
	local from = (opt.distance or opt.order ~= "log") and R.PlayerPos and R.PlayerPos() or nil
	for _, q in ipairs(shown) do
		if from then q.dist = Distance(q, from) end
	end

	local W = opt.width - 26
	f.child:SetWidth(W)
	local y, n = 0, 0
	local function Put(kind, text, q, extra)
		if kind == "zone" and n > 0 then y = y + 4 end
		n = n + 1
		local r = Row(n)
		r.kind, r.q = kind, q
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", f.child, "TOPLEFT", 0, -y)
		r:SetWidth(W)
		r.text:ClearAllPoints()
		r.right:SetText("")
		r.chev:Hide()
		if kind == "zone" then
			K.SetFont(r.text, "semi", 11)
			r.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
			r.text:SetPoint("TOPLEFT", 12, 0)
			r.text:SetPoint("RIGHT", r, "RIGHT", -40, 0)
			r.text:SetWordWrap(false)
			r.text:SetText(text)
			r.chev:Show()
			r.chev:SetTexture(K.media .. (extra.folded and "ChevronRight.tga" or "Chevron.tga"))
			r.right:SetText(extra.count)
			r.zone = text
			r:SetHeight(18)
			y = y + 20
		elseif kind == "quest" then
			K.SetFont(r.text, "med", 12)
			r.text:SetPoint("TOPLEFT", 0, 0)
			r.text:SetPoint("RIGHT", r, "RIGHT", opt.distance and -52 or 0, 0)
			r.text:SetWordWrap(true)
			local lr, lg, lb = LevelColor(q.level)
			local tag = D.LevelText and D.LevelText(q.id) or tostring(q.level or "")
			r.text:SetText(format("|cff%02x%02x%02x[%s]|r %s", floor(lr * 255), floor(lg * 255), floor(lb * 255), tag, q.title))
			if q.done then r.text:SetTextColor(0.45, 0.88, 0.55) elseif q.failed then r.text:SetTextColor(0.92, 0.38, 0.32)
			else r.text:SetTextColor(C.text[1], C.text[2], C.text[3]) end
			if opt.distance and q.dist then r.right:SetText(Yards(q.dist)) end
			local h = max(16, r.text:GetStringHeight() + 2)
			r:SetHeight(h)
			y = y + h + 1
		else
			K.SetFont(r.text, "body", 11)
			r.text:SetPoint("TOPLEFT", 12, 0)
			r.text:SetPoint("RIGHT", r, "RIGHT", 0, 0)
			r.text:SetWordWrap(true)
			r.text:SetText(text)
			local c = extra.color
			r.text:SetTextColor(c[1], c[2], c[3])
			local h = max(14, r.text:GetStringHeight() + 1)
			r:SetHeight(h)
			y = y + h
		end
		r:Show()
		return r
	end
	local function Quest(q)
		Put("quest", nil, q)
		if q.done then
			local who = TurnInName(q.id)
			Put("obj", who and ("Ready to turn in to " .. who) or "Ready to turn in", q, { color = { 0.45, 0.88, 0.55 } })
		elseif q.failed then
			Put("obj", "Failed", q, { color = { 0.92, 0.38, 0.32 } })
		else
			for _, o in ipairs(Objectives(q.index, q.id)) do
				if not (o.done and opt.hideDone) then
					Put("obj", o.text, q, { color = o.done and { 0.45, 0.70, 0.52 } or C.muted })
				end
			end
		end
		y = y + 5
	end

	if opt.order == "near" then
		table.sort(shown, function(a, b)
			if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
			if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
			return a.index < b.index
		end)
		for _, q in ipairs(shown) do Quest(q) end
	else
		-- "Ready first": everything you can hand in, closest first, above the zones
		local rest = shown
		if opt.order == "ready" then
			local ready
			ready, rest = {}, {}
			for _, q in ipairs(shown) do
				if q.done then ready[#ready + 1] = q else rest[#rest + 1] = q end
			end
			if #ready > 0 then
				table.sort(ready, function(a, b)
					if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
					if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
					return a.index < b.index
				end)
				local key = "Ready to turn in"
				local folded = opt.zones[key]
				local h = Put("zone", key, nil, { folded = folded, count = tostring(#ready) })
				h.text:SetTextColor(0.45, 0.88, 0.55)
				if not folded then for _, q in ipairs(ready) do Quest(q) end end
			end
		end
		local zones, order = {}, {}
		for _, q in ipairs(rest) do
			if not zones[q.zone] then zones[q.zone] = {}; order[#order + 1] = q.zone end
			table.insert(zones[q.zone], q)
		end
		for _, z in ipairs(order) do
			local folded = opt.zones[z]
			Put("zone", z, nil, { folded = folded, count = tostring(#zones[z]) })
			if not folded then for _, q in ipairs(zones[z]) do Quest(q) end end
		end
	end
	for i = n + 1, #rows do rows[i]:Hide(); rows[i].q = nil end
	f.child:SetHeight(max(1, y))
	local h = min(opt.maxHeight or 520, HEAD + 6 + y + 8)
	f:SetHeight(h)
	if f.scroll.UpdateSlim then f.scroll.UpdateSlim() end
end

---------------------------------------------------------------------------
-- Clicking
---------------------------------------------------------------------------
-- a quest's chat link, put into the message box (opening it, on the chat you're in, when it's closed)
local function QuestLink(id, index, title, level)
	local link
	if GetQuestLink then
		local ok, l = pcall(GetQuestLink, id)
		if ok and type(l) == "string" and l:find("|Hquest:", 1, true) then link = l end
		if not link and index then
			ok, l = pcall(GetQuestLink, index)
			if ok and type(l) == "string" and l:find("|Hquest:", 1, true) then link = l end
		end
	end
	if not link and C_QuestLog and C_QuestLog.GetQuestLink then
		local ok, l = pcall(C_QuestLog.GetQuestLink, id)
		if ok and type(l) == "string" then link = l end
	end
	if not link and title then
		link = string.format("|cffffff00|Hquest:%d:%d|h[%s]|h|r", id, tonumber(level) or -1, title)
	end
	return link
end

-- the message box you're typing in: the one with the keyboard focus (Optix Chat stacks every
-- chat window's box in one place, so "shown" isn't enough to tell which one it is)
local function TypingBox()
	local fb = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
	if fb and fb.Insert and fb.GetName then
		local n = fb:GetName()
		if n and n:match("EditBox$") then return fb end
	end
	local eb = (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()) or rawget(_G, "ACTIVE_CHAT_EDIT_BOX")
	if eb and eb.HasFocus and eb:HasFocus() and eb.Insert then return eb end
end

local function InsertLink(link)
	if not link then return false end
	local eb = TypingBox()
	if eb then eb:Insert(link) return true end
	-- the message box is closed: open it (in Optix Chat, on the conversation you're in), then
	-- put the link in once it has the focus
	local oc = rawget(_G, "OptixChat")
	if oc and oc.Win and oc.Win.OpenCompose and oc.db and oc.db.mode == "window" then oc.Win.OpenCompose(link)
	elseif ChatFrame_OpenChat then ChatFrame_OpenChat(link)
	elseif ChatFrameUtil and ChatFrameUtil.OpenChat then ChatFrameUtil.OpenChat(link) end
	local tries = 0
	local function put()
		local box = TypingBox()
		if box then
			local t = box.GetText and box:GetText()
			if not (type(t) == "string" and t:find(link, 1, true)) then box:Insert(link) end
			return
		end
		tries = tries + 1
		if tries < 5 then C_Timer.After(0.05, put) end
	end
	put()
	return true
end

local function OpenLog(q)
	local om = rawget(_G, "OptixMap")
	if om and om.OpenQuest and om.OpenQuest(q.id) then return end
	if QuestMapFrame_OpenToQuestDetails then pcall(QuestMapFrame_OpenToQuestDetails, q.id) return end
	if QuestLogFrame and ShowUIPanel then
		ShowUIPanel(QuestLogFrame)
		if Q.SetSelectedQuest then pcall(Q.SetSelectedQuest, q.id) elseif SelectQuestLogEntry then pcall(SelectQuestLogEntry, q.index) end
		if QuestLog_Update then pcall(QuestLog_Update) end
		return
	end
	if ToggleQuestLog then ToggleQuestLog() end
end

local function Waypoint(q)
	local from = R.PlayerPos and R.PlayerPos()
	local _, s = Distance(q, from or { cont = -1, x = 0, y = 0 })
	if not s then
		print("|cff5cabffQuestline|r: no location known for " .. q.title .. ".")
		return
	end
	R.Waypoint({ spot = s, action = q.done and "TURNIN" or "DO", id = q.id }, true)
	print(format("|cff5cabffQuestline|r: waypoint set: %s %s.", q.done and "turn in" or "do", q.title))
end

local function SetWatched(q, on)
	if Q.AddQuestWatch then
		if on then pcall(Q.AddQuestWatch, q.id) else pcall(Q.RemoveQuestWatch, q.id) end
	elseif AddQuestWatch then
		if on then pcall(AddQuestWatch, q.index) else pcall(RemoveQuestWatch, q.index) end
	end
	C_Timer.After(0.1, function() T:Update() end)
end

function T.Click(r, button)
	if r.kind == "zone" then
		local opt = T.Settings()
		opt.zones[r.zone] = not opt.zones[r.zone] or nil
		T:Update()
		return
	end
	local q = r.q
	if not q then return end
	if button == "LeftButton" and IsShiftKeyDown() then
		InsertLink(QuestLink(q.id, q.index, q.title, q.level))
		return
	end
	if button == "LeftButton" then Waypoint(q) return end
	local watched = q.watched
	local items = {
		{ value = "way", text = q.done and "Waypoint to the turn-in" or "Waypoint to the next step" },
		{ value = "track", text = watched and "Stop tracking" or "Track" },
		{ value = "log", text = "Show details" },
	}
	if QL.ShowZone and D.zoneOf and D.zoneOf[q.id] then items[#items + 1] = { value = "chain", text = "Show its chain in Questline" } end
	if IsInGroup and IsInGroup() then items[#items + 1] = { value = "share", text = "Share with group" } end
	items[#items + 1] = { value = "link", text = "Link in chat" }
	items[#items + 1] = { value = "abandon", text = "|cffff7a6eAbandon...|r" }
	K:OpenPopup(r, items, nil, function(v)
		if v == "way" then Waypoint(q)
		elseif v == "track" then SetWatched(q, not watched)
		elseif v == "log" then OpenLog(q)
		elseif v == "chain" then QL:ShowZone(D.zoneOf[q.id])
		elseif v == "share" then T.Share(q)
		elseif v == "link" then
			InsertLink(QuestLink(q.id, q.index, q.title, q.level))
		elseif v == "abandon" then T.Abandon(q) end
	end)
end

local function SelectQuest(q)
	if Q.SetSelectedQuest then pcall(Q.SetSelectedQuest, q.id) elseif SelectQuestLogEntry then pcall(SelectQuestLogEntry, q.index) end
end

function T.Share(q)
	SelectQuest(q)
	if QuestLogPushQuest then pcall(QuestLogPushQuest, q.index) end
end

-- the game's own "Abandon ...?" confirmation
function T.Abandon(q)
	SelectQuest(q)
	if Q.SetAbandonQuest then Q.SetAbandonQuest() elseif SetAbandonQuest then SetAbandonQuest() end
	StaticPopup_Show("ABANDON_QUEST", q.title)
end

---------------------------------------------------------------------------
-- The other trackers
---------------------------------------------------------------------------
local function QuestieTracker()
	local loader = rawget(_G, "QuestieLoader")
	if loader and loader.ImportModule then
		local ok, m = pcall(loader.ImportModule, loader, "QuestieTracker")
		if ok then return m end
	end
end

function T.ApplyOthers()
	local opt = T.Settings()
	-- Questie: its own setting, so it stays off after a reload; its frame goes now
	local Qs = rawget(_G, "Questie")
	if Qs and Qs.db and Qs.db.profile then
		if opt.shown and opt.hideQuestie then
			if Qs.db.profile.trackerEnabled then
				Qs.db.profile.trackerEnabled = false
				T.changedQuestie = true
			end
			for _, n in ipairs({ "Questie_BaseFrame", "Questie_HeaderFrame" }) do
				local fr = _G[n]
				if fr and fr.Hide and not InCombatLockdown() then fr:Hide() end
			end
		elseif opt.questieWasOff == false and not Qs.db.profile.trackerEnabled then
			-- you've let Questie have its tracker back: it returns after a /reload
			Qs.db.profile.trackerEnabled = true
			print("|cff5cabffQuestline|r: Questie's tracker comes back after a /reload.")
		end
	end
	-- the game's own tracker
	for _, n in ipairs({ "ObjectiveTrackerFrame", "QuestWatchFrame", "WatchFrame" }) do
		local fr = _G[n]
		if fr and fr.Hide then
			if not fr.optixHook then
				fr.optixHook = true
				fr:HookScript("OnShow", function(s)
					local o = T.Settings()
					if o.shown and o.hideGame and not InCombatLockdown() then s:Hide() end
				end)
			end
			if not InCombatLockdown() then
				if opt.shown and opt.hideGame then fr:Hide() elseif fr.optixHid then fr:Show() end
				fr.optixHid = opt.shown and opt.hideGame or nil
			end
		end
	end
end

function T:Toggle(show)
	local opt = T.Settings()
	if show == nil then show = not opt.shown end
	opt.shown = show and true or false
	if not f then Build() end
	T.ApplyOthers()
	self:Update()
end

function T.ResetPosition()
	T.Settings().point = nil
	if f then f:ClearAllPoints(); f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -230) end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local E = CreateFrame("Frame")
E:RegisterEvent("PLAYER_LOGIN")
for _, ev in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN",
	"UNIT_QUEST_LOG_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED" }) do
	pcall(E.RegisterEvent, E, ev)
end
local queued
E:SetScript("OnEvent", function(_, event, unit)
	if event == "PLAYER_LOGIN" then
		local opt = T.Settings()
		local Qs = rawget(_G, "Questie")
		if opt.questieWasOff == nil and Qs and Qs.db and Qs.db.profile then opt.questieWasOff = not Qs.db.profile.trackerEnabled end
		Build()
		C_Timer.After(1, function() T.ApplyOthers(); T:Update() end)
		return
	end
	if event == "UNIT_QUEST_LOG_CHANGED" and unit ~= "player" then return end
	if event == "PLAYER_REGEN_ENABLED" then T.ApplyOthers() end
	if event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN" or event == "QUEST_ACCEPTED" then wipe(spotAt) end
	if not queued then
		queued = true
		C_Timer.After(0.25, function() queued = false; T:Update() end)
	end
end)

-- distances, once a second while you move
local tick = CreateFrame("Frame")
local acc = 0
tick:SetScript("OnUpdate", function(_, el)
	acc = acc + el
	if acc < 1 then return end
	acc = 0
	local opt = T.Settings()
	if f and f:IsShown() and not opt.collapsed and (opt.distance or opt.order ~= "log") then T:Update() end
end)

local base = SlashCmdList.OPTIXQUESTLINE
SlashCmdList.OPTIXQUESTLINE = function(msg)
	local m = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local arg = m:match("^tracker%s*(.*)$")
	if not arg then return base(msg) end
	if arg == "" then T:Toggle()
	elseif arg == "reset" then T.ResetPosition()
	elseif arg == "lock" or arg == "unlock" then T.Settings().locked = arg == "lock"
	else print("|cff5cabffQuestline|r tracker: /questline tracker  show or hide  |  tracker lock / unlock  |  tracker reset  position") end
end
