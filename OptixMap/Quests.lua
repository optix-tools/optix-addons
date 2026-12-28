-- Optix Map: your quest log on the map, the way the game's own map shows it. Blizzard's quest
-- markers where the game puts each quest, the game's highlight of the area for the quest you
-- hover or pick, and a quest log beside the map: your zone's quests with their objectives and
-- a box to track each. Left-click a quest to pick it, right-click to open it in your quest log.
local _, ns = ...
local G = ns.Geo
local view = ns.view
local Q = {}
ns.Quests = Q

local QL = C_QuestLog or {}
local hovered, selected

local function LogIndex(id)
	if QL.GetLogIndexForQuestID then return QL.GetLogIndexForQuestID(id) end
	if GetQuestLogIndexByID then return GetQuestLogIndexByID(id) end
end

local function IsComplete(id)
	if QL.IsComplete then return QL.IsComplete(id) end
	local i = LogIndex(id)
	if i and GetQuestLogTitle then return select(6, GetQuestLogTitle(i)) == 1 end
end

function Q.IsWatched(id)
	if QL.GetQuestWatchType then return QL.GetQuestWatchType(id) ~= nil end
	local i = LogIndex(id)
	return i and IsQuestWatched and IsQuestWatched(i) and true or false
end

function Q.ToggleWatch(id)
	if Q.IsWatched(id) then
		if QL.RemoveQuestWatch then QL.RemoveQuestWatch(id) else local i = LogIndex(id) if i and RemoveQuestWatch then RemoveQuestWatch(i) end end
	else
		if QL.AddQuestWatch then QL.AddQuestWatch(id) else local i = LogIndex(id) if i and AddQuestWatch then AddQuestWatch(i) end end
	end
	Q.Changed()
end

local list, byId = {}, {}     -- the quests in your log (filled by Q.List)

-- share with your group, and abandon (with the game's own "Abandon ...?" confirmation)
function Q.Share(id)
	local i = LogIndex(id)
	if QL.SetSelectedQuest then QL.SetSelectedQuest(id) elseif i and SelectQuestLogEntry then SelectQuestLogEntry(i) end
	if QuestLogPushQuest then QuestLogPushQuest(i) end
end

function Q.Abandon(id)
	local i = LogIndex(id)
	if QL.SetSelectedQuest then QL.SetSelectedQuest(id) elseif i and SelectQuestLogEntry then SelectQuestLogEntry(i) end
	if QL.SetAbandonQuest then QL.SetAbandonQuest() elseif SetAbandonQuest then SetAbandonQuest() end
	local title = QL.GetTitleForQuestID and QL.GetTitleForQuestID(id) or (GetAbandonQuestName and GetAbandonQuestName()) or ""
	StaticPopup_Show("ABANDON_QUEST", title)
end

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

function Q.Link(id)
	local q = byId and byId[id]
	local title = (q and q.title) or (QL.GetTitleForQuestID and QL.GetTitleForQuestID(id))
	InsertLink(QuestLink(id, LogIndex(id), title, q and q.level))
end

-- right-click on a quest in the list
function Q.Menu(anchor, id)
	local items = {
		{ value = "track", text = Q.IsWatched(id) and "Stop tracking" or "Track" },
		{ value = "details", text = "Show details" },
		{ value = "link", text = "Link in chat" },
	}
	if IsInGroup and IsInGroup() then table.insert(items, 3, { value = "share", text = "Share with group" }) end
	items[#items + 1] = { value = "abandon", text = "|cffff7a6eAbandon...|r" }
	OptixKit:OpenPopup(anchor, items, nil, function(v)
		if v == "track" then Q.ToggleWatch(id)
		elseif v == "details" then Q.Select(id, false, true) Q.ShowDetails(id)
		elseif v == "share" then Q.Share(id)
		elseif v == "link" then Q.Link(id)
		elseif v == "abandon" then Q.Abandon(id) end
	end)
end


-- open the quest: its details in Optix Map's own quest log (never Blizzard's map). A quest you
-- haven't picked up (a "!" on the map) gets a preview instead. `at` = { map, x, y } of its "!".
function Q.Open(id, at)
	Q.List()
	if byId[id] then Q.ShowDetails(id) elseif Q.Preview then Q.Preview(id, at) end
end

local function Objectives(id)
	return QL.GetQuestObjectives and QL.GetQuestObjectives(id) or {}
end

-- the quests in your log
function Q.List()
	wipe(list) wipe(byId)
	local n = QL.GetNumQuestLogEntries and QL.GetNumQuestLogEntries() or (GetNumQuestLogEntries and GetNumQuestLogEntries()) or 0
	local area
	for i = 1, n do
		local id, title, level, header, tag
		if QL.GetInfo then
			local info = QL.GetInfo(i)
			if info then id, title, level, header = info.questID, info.title, info.level, info.isHeader end
		elseif GetQuestLogTitle then
			local t, l, _, h, _, _, _, qid = GetQuestLogTitle(i)
			id, title, level, header = qid, t, l, h
		end
		if header and title then area = title end
		if id and id > 0 and not header and title then
			if QL.GetQuestTagInfo then
				local ok, ti = pcall(QL.GetQuestTagInfo, id)
				if ok and ti and ti.tagName then tag = ti.tagName end
			end
			local q = { id = id, title = title, level = level, done = IsComplete(id), tag = tag, area = area or "Other", index = i }
			list[#list + 1] = q
			byId[id] = q
		end
	end
	return list
end

-- where the game puts each quest on the zones of the continent shown: { [quest] = { zone, x, y } }
local where = {}
local function Where()
	wipe(where)
	if not (QL.GetQuestsOnMap and view.cont) then return where end
	for _, z in ipairs(G.Zones(view.cont)) do
		for _, row in ipairs(QL.GetQuestsOnMap(z.id) or {}) do
			if row.x and not where[row.questID] then where[row.questID] = { z.id, row.x, row.y } end
		end
	end
	return where
end

---------------------------------------------------------------------------
-- Markers: Blizzard's own quest buttons (in progress, or ready to turn in)
---------------------------------------------------------------------------
local markers, mused = {}, 0
function Q.MarkerCount() return mused end
local useBlizzard = POIButtonUtil and POIButtonUtil.Style and true

local function MarkerEnter(b)
	hovered = b.questID
	Q.DrawBlobs()
	Q.Highlight(b.questID)
	local q = byId[b.questID]
	GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
	GameTooltip:SetText(q and q.title or (QL.GetTitleForQuestID and QL.GetTitleForQuestID(b.questID)) or "", 1, 0.82, 0)
	if q and q.done then GameTooltip:AddLine("Ready to turn in", 0.3, 1, 0.3)
	else
		for _, o in ipairs(Objectives(b.questID)) do
			if o.text then GameTooltip:AddLine("- " .. o.text, o.finished and 0.5 or 1, o.finished and 0.5 or 1, o.finished and 0.5 or 1) end
		end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Click: pick this quest and read it    Right-click: track", 0.6, 0.6, 0.6)
	GameTooltip:Show()
end
local function MarkerLeave()
	hovered = nil
	GameTooltip:Hide()
	Q.DrawBlobs()
	Q.Highlight(selected)
end
local function MarkerClick(b, button)
	if button == "RightButton" then Q.ToggleWatch(b.questID)
	else Q.Select(b.questID, true) Q.ShowDetails(b.questID) end
end

local function Marker(i)
	local b = markers[i]
	if b then return b end
	if useBlizzard then
		local ok, f = pcall(CreateFrame, "Button", nil, ns.Pins.root, "POIButtonTemplate")
		if ok and f then b = f else useBlizzard = false end
	end
	if not b then
		b = CreateFrame("Button", nil, ns.Pins.root)
		b:SetSize(22, 22)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		b:SetHighlightTexture("Interface\\AddOns\\OptixMap\\Media\\QuestDone", "ADD")
		pcall(function() b:GetHighlightTexture():SetAlpha(0.25) end)
	end
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnEnter", MarkerEnter)
	b:SetScript("OnLeave", MarkerLeave)
	b:SetScript("OnClick", MarkerClick)
	b:SetScript("OnMouseUp", nil)
	b:SetScript("OnMouseDown", nil)
	markers[i] = b
	return b
end

local function Style(b, q)
	if useBlizzard and b.SetQuestID then
		pcall(b.SetQuestID, b, q.id)
		pcall(b.SetStyle, b, q.done and POIButtonUtil.Style.QuestComplete or POIButtonUtil.Style.QuestInProgress)
		pcall(b.SetSelected, b, q.id == selected)
		pcall(b.UpdateButtonStyle, b)
	else
		-- "?" ready to turn in, "..." still in progress
		b.icon:SetTexture("Interface\\AddOns\\OptixMap\\Media\\" .. (q.done and "QuestDone" or "QuestBusy.tga"))
		b:SetSize(q.id == selected and 28 or 22, q.id == selected and 28 or 22)
	end
end

-- laid out with the other pins (Pins.lua calls this after collecting)
table.insert(ns.Pins.after, function(box)
	mused = 0
	if ns.db.show.questlog ~= false and view.cont and not view.dungeon then
		Q.List()
		local placed = {}
		local function place(q, n, wy)
			mused = mused + 1
			local b = Marker(mused)
			b.questID = q.id
			Style(b, q)
			b:SetFrameLevel(ns.Pins.root:GetFrameLevel() + (q.id == selected and 30 or 20))
			b:ClearAllPoints()
			b:SetPoint("CENTER", ns.Pins.root, "CENTER", ns.Pins.Offset(n, wy))
			b:Show()
		end
		-- the game's own marker for each quest
		for id, w in pairs(Where()) do
			local q = byId[id]
			if q then
				placed[id] = true
				local r = G.Rect(w[1])
				if r and r.inst == view.inst then
					local n, wy = G.FromMap(r, w[2], w[3])
					if n <= box.n0 and n >= box.n1 and wy <= box.w0 and wy >= box.w1 then place(q, n, wy) end
				end
			end
		end
		-- and, for turn-ins the game doesn't mark, Questie's: drawn with the same "?" button
		if ns.Pins.QuestieTurnIns then
			for _, t in ipairs(ns.Pins.QuestieTurnIns(box)) do
				local id = t[1]
				if not placed[id] then
					placed[id] = true
					local q = byId[id] or { id = id, title = QL.GetTitleForQuestID and QL.GetTitleForQuestID(id), done = true }
					if q.done or not byId[id] then
						local qq = q.done and q or setmetatable({ done = true }, { __index = q })
						place(qq, t[2], t[3])
					end
				end
			end
		end
	end
	for i = mused + 1, #markers do markers[i]:Hide() end
end)


---------------------------------------------------------------------------
-- Quest areas: the game's own highlight, over each zone
---------------------------------------------------------------------------
local blobs = {}
local function Blob(zone)
	local b = blobs[zone]
	if b == false then return nil end
	if b then return b end
	local ok, f = pcall(CreateFrame, "QuestPOIFrame", nil, ns.pinLayer)
	if not ok or not f then blobs[zone] = false return nil end
	f:SetFrameLevel(ns.pinLayer:GetFrameLevel())
	pcall(f.SetFillTexture, f, "Interface\\WorldMap\\UI-QuestBlob-Inside")
	pcall(f.SetBorderTexture, f, "Interface\\WorldMap\\UI-QuestBlob-Outside")
	-- see-through, so the ground shows: the fill is light, the outline does the work
	pcall(f.SetFillAlpha, f, math.floor((ns.db.areaFill or 0.15) * 255 + 0.5))
	pcall(f.SetBorderAlpha, f, 230)
	pcall(f.SetBorderScalar, f, 1)
	f:EnableMouse(false)
	f.GetMap = function() return { GetNormalizedCursorPosition = function() return -1, -1 end } end
	pcall(f.SetMapID, f, zone)
	blobs[zone] = f
	return f
end

-- lit: the quest under the mouse and the one you picked (and, if you like, every tracked one)
-- after the shading setting changes
function Q.SetAreaFill()
	for _, f in pairs(blobs) do
		if f then pcall(f.SetFillAlpha, f, math.floor((ns.db.areaFill or 0.15) * 255 + 0.5)) end
	end
	Q.DrawBlobs()
end

function Q.DrawBlobs()
	local show = ns.db.show.questAreas ~= false and view.cont and not view.dungeon and ns.frame:IsShown()
	local want = {}
	if show then
		if hovered then want[hovered] = true end
		if selected then want[selected] = true end
		if ns.db.trackedAreas then
			for _, q in ipairs(list) do if not q.done and Q.IsWatched(q.id) then want[q.id] = true end end
		end
	end
	for _, f in pairs(blobs) do if f then f:Hide() end end
	if not show or not next(want) then return end
	for _, z in ipairs(G.Zones(view.cont)) do
		local r = z.r
		if ns.Visible(r.N0, r.W0, r.N1, r.W1) then
			local rows = QL.GetQuestsOnMap and QL.GetQuestsOnMap(z.id)
			local any = false
			for _, row in ipairs(rows or {}) do if want[row.questID] then any = true break end end
			if any then
				local f = Blob(z.id)
				if f then
					ns.Place(f, r.N0, r.W0, r.N1, r.W1)
					pcall(f.DrawNone, f)
					for _, row in ipairs(rows) do
						if want[row.questID] then pcall(f.DrawBlob, f, row.questID, true) end
					end
					f:Show()
				end
			end
		end
	end
end

local prevRedraw = ns.OnRedraw
function ns.OnRedraw(v)
	if prevRedraw then prevRedraw(v) end
	for zone, f in pairs(blobs) do
		if f and f:IsShown() then
			if not view.cont or view.dungeon then f:Hide()
			else
				local r = G.Rect(zone)
				if r then ns.Place(f, r.N0, r.W0, r.N1, r.W1) end
			end
		end
	end
end

---------------------------------------------------------------------------
-- The quest log: a column on the window's right, beside the map (not over it)
---------------------------------------------------------------------------
local W = 300
local panel = CreateFrame("Frame", "OptixMapQuestPanel", ns.frame, "BackdropTemplate")
panel:SetPoint("TOPRIGHT", ns.frame, "TOPRIGHT", -1, -(ns.BAR or 40) - 1)
panel:SetPoint("BOTTOMRIGHT", ns.frame, "BOTTOMRIGHT", -1, 24)
panel:SetWidth(W)
do   -- night sky, with a line between it and the map
	local bg = panel:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints()
	bg:SetColorTexture(0.024, 0.039, 0.094, 0.98)
	local line = panel:CreateTexture(nil, "BORDER")
	line:SetColorTexture(0.612, 0.816, 1, 0.12)
	line:SetPoint("TOPLEFT"); line:SetPoint("BOTTOMLEFT"); line:SetWidth(1)
end
panel:EnableMouse(true)
panel:Hide()
panel:SetScript("OnShow", function()
	-- the first time, make the window wider by the column, so the map keeps its size
	if not ns.db.questWidened then
		ns.db.questWidened = true
		ns.frame:SetWidth(ns.frame:GetWidth() + W)
		ns.db.width = ns.frame:GetWidth()
	end
	ns.SetSide(W + 1)
end)
-- (closing the map hides the column too: the map keeps its narrower size, ready for next time)
panel:SetScript("OnHide", function() if ns.frame:IsShown() then ns.SetSide(0) end end)

-- before the map draws: the column shown (and filled) at once, if it's wanted
function ns.PrepareSide()
	if ns.db.questPanel ~= false and not view.dungeon then
		panel:Show()
		ns.SetSide(W + 1)
	else
		ns.SetSide(0)
	end
end

-- (styled like Optix Questline's quest tracker, so the two match)
local K = OptixKit
local KC = K.C
local GOLD = { 0.949, 0.714, 0.196 }
local eyebrow = K:Text(panel, "med", 9, GOLD, "OVERLAY")
eyebrow:SetPoint("TOPLEFT", 14, -6)
eyebrow:SetText("QUESTS")
local head = K:Text(panel, "head", 13, KC.text, "OVERLAY")
head:SetPoint("TOPLEFT", eyebrow, "BOTTOMLEFT", 0, -1)
head:SetPoint("RIGHT", panel, "RIGHT", -70, 0)
head:SetJustifyH("LEFT")
head:SetWordWrap(false)
local count = K:Text(panel, "med", 11, KC.muted, "OVERLAY")
count:SetPoint("TOPRIGHT", -14, -14)
do
	local l = panel:CreateTexture(nil, "ARTWORK")
	l:SetColorTexture(KC.edge[1], KC.edge[2], KC.edge[3], 0.1)
	l:SetHeight(1)
	l:SetPoint("TOPLEFT", 1, -34)
	l:SetPoint("TOPRIGHT", -1, -34)
end

local scroll = CreateFrame("ScrollFrame", "OptixMapQuestScroll", panel, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 14, -40)
scroll:SetPoint("BOTTOMRIGHT", -16, 6)
local body = CreateFrame("Frame", nil, scroll)
body:SetSize(W - 30, 10)
scroll:SetScrollChild(body)
K:SlimScroll(scroll, GOLD)

local entries, heads = {}, {}
local function EntryEnter(e)
	hovered = e.id
	Q.DrawBlobs()
	e.bg:Show()
end
local function EntryLeave(e)
	hovered = nil
	Q.DrawBlobs()
	if e.id ~= selected then e.bg:Hide() end
end
local BW = W - 30

-- a zone heading: click to fold or open it
local function Head(i)
	local h = heads[i]
	if h then return h end
	h = CreateFrame("Button", nil, body)
	h:SetSize(BW, 18)
	h.sign = K:Icon(h, "Chevron.tga", 8, KC.dim)
	h.sign:SetPoint("LEFT", 0, 0)
	h.text = K:Text(h, "semi", 11, KC.muted, "OVERLAY")
	h.text:SetPoint("LEFT", 12, 0)
	h.text:SetPoint("RIGHT", -30, 0)
	h.text:SetWordWrap(false)
	h.num = K:Text(h, "body", 11, KC.dim, "OVERLAY")
	h.num:SetPoint("RIGHT", 0, 0)
	h.num:SetJustifyH("RIGHT")
	h:SetScript("OnEnter", function(self) self.text:SetTextColor(KC.text[1], KC.text[2], KC.text[3]) end)
	h:SetScript("OnLeave", function(self) self.text:SetTextColor(KC.muted[1], KC.muted[2], KC.muted[3]) end)
	h:SetScript("OnClick", function(self)
		ns.db.questOpen = ns.db.questOpen or {}
		ns.db.questOpen[self.area] = not self.open
		Q.FillPanel()
	end)
	heads[i] = h
	return h
end

local function Entry(i)
	local e = entries[i]
	if e then return e end
	e = CreateFrame("Button", nil, body)
	e:SetWidth(BW)
	e:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	e.bg = K:Round(e, "BACKGROUND", "Fill8", GOLD[1], GOLD[2], GOLD[3], 0.12)
	e.bg:SetPoint("TOPLEFT", -6, 1)
	e.bg:SetPoint("BOTTOMRIGHT", 4, -1)
	e.bg:Hide()
	e.title = K:Text(e, "med", 12, KC.text, "OVERLAY")
	e.title:SetPoint("TOPLEFT", 0, 0)
	e.title:SetPoint("TOPRIGHT", -22, 0)
	e.title:SetJustifyH("LEFT")
	e.obj = K:Text(e, "body", 11, KC.muted, "OVERLAY")
	e.obj:SetPoint("TOPLEFT", e.title, "BOTTOMLEFT", 12, -2)
	e.obj:SetPoint("RIGHT", e, "RIGHT", 0, 0)
	e.obj:SetJustifyH("LEFT")
	e.obj:SetSpacing(2)
	-- tracked: a small round toggle instead of the game's checkbox
	e.check = CreateFrame("Button", nil, e)
	e.check:SetSize(14, 14)
	e.check:SetPoint("TOPRIGHT", 0, -1)
	e.check.box = K:Round(e.check, "BACKGROUND", "Fill8", KC.well[1], KC.well[2], KC.well[3], 0.9)
	e.check.box:SetAllPoints()
	e.check.edge = K:Round(e.check, "BORDER", "Edge8", KC.edge[1], KC.edge[2], KC.edge[3], 0.3)
	e.check.edge:SetAllPoints()
	e.check.dot = K:Icon(e.check, "Circle.tga", 6, GOLD)
	e.check.dot:SetPoint("CENTER")
	function e.check.SetChecked(c, on)
		c.dot:SetShown(on and true or false)
		if on then c.edge:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.7) else c.edge:SetVertexColor(KC.edge[1], KC.edge[2], KC.edge[3], 0.3) end
	end
	e.check:SetScript("OnClick", function(c) Q.ToggleWatch(c:GetParent().id) end)
	e.check:SetScript("OnEnter", function(c)
		GameTooltip:SetOwner(c, "ANCHOR_LEFT")
		GameTooltip:SetText(Q.IsWatched(c:GetParent().id) and "Stop tracking" or "Track this quest", 1, 1, 1)
		GameTooltip:Show()
	end)
	e.check:SetScript("OnLeave", function() GameTooltip:Hide() end)
	e:SetScript("OnEnter", EntryEnter)
	e:SetScript("OnLeave", EntryLeave)
	e:SetScript("OnClick", function(self, button)
		if button == "RightButton" then Q.Menu(self, self.id)
		elseif IsShiftKeyDown() then Q.Link(self.id)
		else Q.Select(self.id, false, true) Q.ShowDetails(self.id) end
	end)
	entries[i] = e
	return e
end

local function Fill(e, q)
	e.id = q.id
	local c = (q.level and GetQuestDifficultyColor) and GetQuestDifficultyColor(q.level) or { r = 1, g = 0.82, b = 0 }
	-- the level with Questline's tag when it's there ("60D" dungeon, "60R" raid), else "+" for elite
	local tag = tostring(q.level or "?") .. (q.tag and "+" or "")
	local QLd = rawget(_G, "OptixQuestline") and OptixQuestline.Data
	if QLd and QLd.LevelText then
		local ok, t = pcall(QLd.LevelText, q.id)
		if ok and type(t) == "string" and t ~= "" then tag = t end
	end
	e.title:SetText(string.format("|cff%02x%02x%02x[%s]|r %s", math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255), tag, q.title))
	if q.done then e.title:SetTextColor(0.45, 0.88, 0.55) else e.title:SetTextColor(KC.text[1], KC.text[2], KC.text[3]) end
	local lines = {}
	if q.done then
		lines[1] = "|cff73e08cReady to turn in|r"
	else
		for _, o in ipairs(Objectives(q.id)) do
			if o.text then lines[#lines + 1] = o.finished and ("|cff73b385" .. o.text .. "|r") or o.text end
		end
	end
	e.obj:SetText(table.concat(lines, "\n"))
	e.obj:SetShown(#lines > 0)
	e.check:SetChecked(Q.IsWatched(q.id))
	e.bg:SetShown(q.id == selected or q.id == hovered)
	local h = (e.title:GetStringHeight() or 14) + ((#lines > 0) and ((e.obj:GetStringHeight() or 12) + 3) or 0)
	e:SetHeight(math.max(16, h))
end

-- the area you're in: the zone under the map's center (where you are, when following)
local function CurrentArea()
	if view.cont then
		local info = G.ZoneAt(view.cont, view.n, view.w)
		if info then return info.name, info.mapID end
	end
	return GetRealZoneText and GetRealZoneText() or GetZoneText()
end

local details -- (the details view, below)

function Q.FillPanel()
	if ns.db.questPanel == false or view.dungeon or not ns.frame:IsShown() then panel:Hide() return end
	panel:Show()
	if details and details:IsShown() then return end
	Q.List()
	Where()
	local areaName, areaID = CurrentArea()
	-- group by the log's own zone headings; a quest the game marks in the zone you're in joins it
	local groups, order = {}, {}
	for _, q in ipairs(list) do
		local w = where[q.id]
		local a = (w and areaID and w[1] == areaID) and areaName or q.area
		if not groups[a] then groups[a] = {} order[#order + 1] = a end
		table.insert(groups[a], q)
	end
	table.sort(order, function(x, y)
		if x == areaName then return true end
		if y == areaName then return false end
		return x < y
	end)
	head:SetText(areaName or "Quests")
	local maxQ = (C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept()) or 25
	count:SetText(string.format("%d/%d", #list, maxQ))
	ns.db.questOpen = ns.db.questOpen or {}
	local y, n, nh = 0, 0, 0
	for _, a in ipairs(order) do
		local qs = groups[a]
		local open = ns.db.questOpen[a]
		if open == nil then open = (a == areaName) end
		nh = nh + 1
		local h = Head(nh)
		h.area, h.open = a, open
		h.text:SetText(a)
		h.num:SetText(#qs)
		h.sign:SetTexture(K.media .. (open and "Chevron.tga" or "ChevronRight.tga"))
		if nh > 1 then y = y + 4 end
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
		h:Show()
		y = y + 20
		if open then
			for _, q in ipairs(qs) do
				n = n + 1
				local e = Entry(n)
				Fill(e, q)
				e:ClearAllPoints()
				e:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
				e:Show()
				e.top = y
				y = y + e:GetHeight() + 6
			end
		end
	end
	for i = n + 1, #entries do entries[i]:Hide() end
	for i = nh + 1, #heads do heads[i]:Hide() end
	body:SetHeight(math.max(10, y))
	scroll:Show()
end

---------------------------------------------------------------------------
-- Quest details, in the same column: what to do, what you get, and Track, Share, Abandon
---------------------------------------------------------------------------
details = CreateFrame("Frame", nil, panel)
details:SetPoint("TOPLEFT", 6, -30)
details:SetPoint("BOTTOMRIGHT", -6, 6)
details:Hide()
local back = CreateFrame("Button", nil, details, "UIPanelButtonTemplate")
back:SetSize(70, 20)
back:SetPoint("TOPLEFT", 0, 0)
back:SetText("< Back")
back:SetScript("OnClick", function() details:Hide() scroll:Show() Q.FillPanel() end)
local dscroll = CreateFrame("ScrollFrame", "OptixMapQuestDetailScroll", details, "UIPanelScrollFrameTemplate")
dscroll:SetPoint("TOPLEFT", 0, -26)
dscroll:SetPoint("BOTTOMRIGHT", -20, 30)
local dbody = CreateFrame("Frame", nil, dscroll)
dbody:SetSize(W - 40, 10)
dscroll:SetScrollChild(dbody)
local dtitle = OptixKit:Text(dbody, "head", 15, OptixKit.C.text, "OVERLAY")
dtitle:SetPoint("TOPLEFT", 2, -2)
dtitle:SetWidth(W - 44)
dtitle:SetJustifyH("LEFT")
local dtext = OptixKit:Text(dbody, "body", 12, OptixKit.C.body, "OVERLAY")
dtext:SetPoint("TOPLEFT", dtitle, "BOTTOMLEFT", 0, -8)
dtext:SetWidth(W - 44)
dtext:SetJustifyH("LEFT")
dtext:SetSpacing(2)

local function DButton(label, x, fn)
	local b = CreateFrame("Button", nil, details, "UIPanelButtonTemplate")
	b:SetSize(84, 22)
	b:SetPoint("BOTTOMLEFT", x, 2)
	b:SetText(label)
	b:SetScript("OnClick", fn)
	return b
end
local dTrack = DButton("Track", 0, function() if details.id then Q.ToggleWatch(details.id) Q.ShowDetails(details.id) end end)
local dShare = DButton("Share", 90, function() if details.id then Q.Share(details.id) end end)
local dMark = DButton("Mark on map", 0, function()
	local at = details.at
	if at and rawget(_G, "OptixArrow") and OptixArrow.Set then OptixArrow.Set(at.map, at.x, at.y, details.markTitle, "map")
	elseif at and OptixMap and OptixMap.Mark then OptixMap.Mark(at.map, at.x, at.y, details.markTitle, false) end
end)
dMark:SetWidth(110)
dMark:Hide()
local dAbandon = DButton("Abandon", 180, function() if details.id then Q.Abandon(details.id) end end)

-- money with the game's coin icons: 1 [gold] 25 [silver] 30 [copper]
local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:14:14:2:0|t"
local function Money(c)
	if not c or c <= 0 then return nil end
	local g, sv, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local out = {}
	if g > 0 then out[#out + 1] = "|cffffffff" .. g .. "|r" .. COIN:format("Gold") end
	if sv > 0 then out[#out + 1] = "|cffffffff" .. sv .. "|r" .. COIN:format("Silver") end
	if cp > 0 then out[#out + 1] = "|cffffffff" .. cp .. "|r" .. COIN:format("Copper") end
	return table.concat(out, "  ")
end

-- item rewards: big buttons like the game's own; hover for the item, click to pin its description,
-- shift-click to link it, ctrl-click to try it on
local itemButtons, choiceLabel = {}, nil
local function ItemButton(i)
	local b = itemButtons[i]
	if b then return b end
	b = CreateFrame("Button", nil, dbody, "BackdropTemplate")
	b:SetSize((W - 52) / 2, 42)
	b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
	b:SetBackdropColor(0, 0, 0, 0.35)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(36, 36)
	b.icon:SetPoint("LEFT", 3, 0)
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -1, 2)
	b.name = OptixKit:Text(b, "body", 11, OptixKit.C.body, "OVERLAY")
	b.name:SetPoint("LEFT", b.icon, "RIGHT", 5, 0)
	b.name:SetPoint("RIGHT", -3, 0)
	b.name:SetJustifyH("LEFT")
	b.name:SetMaxLines(3)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.link then GameTooltip:SetHyperlink(self.link)
		elseif GameTooltip.SetQuestLogItem then pcall(GameTooltip.SetQuestLogItem, GameTooltip, self.kind, self.index, self.questID)
		end
		GameTooltip:Show()
		if IsModifiedClick and IsModifiedClick("DRESSUP") and ShowInspectCursor then ShowInspectCursor() end
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() if ResetCursor then ResetCursor() end end)
	b:SetScript("OnClick", function(self)
		if not self.link then return end
		if IsModifiedClick and IsModifiedClick("CHATLINK") then InsertLink(self.link) return end
		if IsModifiedClick and IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(self.link) return end
		-- pin its description, as clicking an item link in chat does
		if ItemRefTooltip then
			ShowUIPanel(ItemRefTooltip)
			if not ItemRefTooltip:IsShown() then ItemRefTooltip:SetOwner(UIParent, "ANCHOR_PRESERVE") end
			ItemRefTooltip:SetHyperlink(self.link)
		end
	end)
	itemButtons[i] = b
	return b
end

-- what the open quest's text depends on: its objectives and whether it's done
local function DetailSig(id)
	local t = { QL.IsComplete and QL.IsComplete(id) and "done" or "" }
	for _, o in ipairs(Objectives(id)) do
		t[#t + 1] = tostring(o.text) .. (o.finished and "+" or "") .. tostring(o.numFulfilled)
	end
	return table.concat(t, "|")
end

function Q.ShowDetails(id)
	if not id then return end
	details.sig = DetailSig(id)
	Q.List()
	if not byId[id] then return end
	if ns.db.questPanel == false then ns.db.questPanel = true end
	Q.List()
	local q = byId[id]
	details.id = id
	panel:Show()
	scroll:Hide()
	details:Show()
	local i = LogIndex(id)
	if ns.SelectingQuest then ns.SelectingQuest(true) end
	if QL.SetSelectedQuest then pcall(QL.SetSelectedQuest, id) end
	if i and SelectQuestLogEntry then pcall(SelectQuestLogEntry, i) end
	if ns.SelectingQuest then ns.SelectingQuest(false) end
	local c = (q and q.level and GetQuestDifficultyColor) and GetQuestDifficultyColor(q.level) or { r = 1, g = 0.82, b = 0 }
	dtitle:SetText(q and string.format("[%s] %s", q.level or "?", q.title) or (QL.GetTitleForQuestID and QL.GetTitleForQuestID(id)) or "")
	dtitle:SetTextColor(c.r, c.g, c.b)
	head:SetText(q and q.area or "Quest")
	local t = {}
	local function try(fn) local ok, err = pcall(fn) if not ok and ns.debug then ns.Print("quest details: " .. tostring(err)) end end
	-- the story and the summary: the selected quest's text (newer clients take no index, older take one)
	local desc, objText
	try(function()
		if GetQuestLogQuestText then
			desc, objText = GetQuestLogQuestText()
			if (not desc or desc == "") and i then desc, objText = GetQuestLogQuestText(i) end
		end
		if (not desc or desc == "") and QL.GetQuestLogQuestText then desc, objText = QL.GetQuestLogQuestText(id) end
	end)
	if q and q.done then t[#t + 1] = "|cff40ff40Ready to turn in.|r" t[#t + 1] = "" end
	if objText and objText ~= "" then t[#t + 1] = objText t[#t + 1] = "" end
	try(function()
		local objs = Objectives(id)
		if #objs > 0 then
			t[#t + 1] = "|cffffd200Objectives|r"
			for _, o in ipairs(objs) do
				if o.text then t[#t + 1] = (o.finished and "|cff808080- " or "- ") .. o.text .. (o.finished and "|r" or "") end
			end
			t[#t + 1] = ""
		end
	end)
	if desc and desc ~= "" then
		t[#t + 1] = "|cffffd200Description|r"
		t[#t + 1] = desc
		t[#t + 1] = ""
	end
	-- rewards (each asked both the new way, by quest, and the old way, by the selected quest)
	local rew = {}
	local function item(name, tex, num, quality)
		local col = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		local hex = col and col.hex or (col and string.format("|cff%02x%02x%02x", col.r * 255, col.g * 255, col.b * 255)) or "|cffffffff"
		return (tex and ("|T" .. tex .. ":16:16:0:0|t ") or "") .. hex .. name .. "|r" .. ((num and num > 1) and (" x" .. num) or "")
	end
	try(function()
		local xp = GetQuestLogRewardXP and (GetQuestLogRewardXP(id) or GetQuestLogRewardXP())
		if xp and xp > 0 then rew[#rew + 1] = "Experience: |cffffffff" .. (BreakUpLargeNumbers and BreakUpLargeNumbers(xp) or xp) .. "|r" end
	end)
	try(function()
		local m = Money(GetQuestLogRewardMoney and (GetQuestLogRewardMoney(id) or GetQuestLogRewardMoney()))
		if m then rew[#rew + 1] = "Money: " .. m end
	end)
	local items, choices = {}, {}
	local function link(kind, r)
		if GetQuestLogItemLink then
			local ok, l = pcall(GetQuestLogItemLink, kind, r, id)
			if ok and l then return l end
			ok, l = pcall(GetQuestLogItemLink, kind, r)
			if ok and l then return l end
		end
	end
	try(function()
		local nc = GetNumQuestLogChoices and (GetNumQuestLogChoices(id, true) or GetNumQuestLogChoices()) or 0
		for r = 1, nc do
			local nm, tex, num, quality = GetQuestLogChoiceInfo(r)
			if nm then choices[#choices + 1] = { kind = "choice", index = r, name = nm, tex = tex, num = num, quality = quality, link = link("choice", r) } end
		end
	end)
	try(function()
		local nr = GetNumQuestLogRewards and (GetNumQuestLogRewards(id) or GetNumQuestLogRewards()) or 0
		for r = 1, nr do
			local nm, tex, num, quality = GetQuestLogRewardInfo(r, id)
			if not nm then nm, tex, num, quality = GetQuestLogRewardInfo(r) end
			if nm then items[#items + 1] = { kind = "reward", index = r, name = nm, tex = tex, num = num, quality = quality, link = link("reward", r) } end
		end
	end)
	try(function()
		local sp = GetQuestLogRewardSpell and GetQuestLogRewardSpell()
		if sp and sp ~= "" then rew[#rew + 1] = "Spell: " .. sp end
	end)
	if #rew > 0 or #items > 0 or #choices > 0 then
		t[#t + 1] = "|cffffd200Rewards|r"
		for _, r in ipairs(rew) do t[#t + 1] = r end
	end
	if #t == 0 then t[1] = "|cff9d9d9dThe game hasn't sent this quest's text yet; open it again in a moment.|r" end
	dtext:SetText(table.concat(t, "\n"))
	local y = (dtitle:GetStringHeight() or 20) + 8 + (dtext:GetStringHeight() or 100) + 8
	local nb = 0
	choiceLabel = choiceLabel or OptixKit:Text(dbody, "body", 11, OptixKit.C.body, "OVERLAY")
	choiceLabel:Hide()
	local function group(list, label)
		if #list == 0 then return end
		if label then
			choiceLabel:ClearAllPoints()
			choiceLabel:SetPoint("TOPLEFT", dbody, "TOPLEFT", 2, -y)
			choiceLabel:SetText(label)
			choiceLabel:Show()
			y = y + 16
		end
		for k, it in ipairs(list) do
			nb = nb + 1
			local b = ItemButton(nb)
			b.kind, b.index, b.link, b.questID = it.kind, it.index, it.link, id
			b.icon:SetTexture(it.tex)
			b.count:SetText((it.num and it.num > 1) and it.num or "")
			local col = it.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
			b.name:SetText(it.name)
			if col then b.name:SetTextColor(col.r, col.g, col.b) b:SetBackdropBorderColor(col.r, col.g, col.b, 0.7)
			else b.name:SetTextColor(1, 1, 1) b:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.7) end
			local col2 = (k - 1) % 2
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", dbody, "TOPLEFT", 2 + col2 * ((W - 52) / 2 + 4), -y)
			b:Show()
			if col2 == 1 or k == #list then y = y + 46 end
		end
		y = y + 4
	end
	group(choices, #choices > 1 and "Choose one of these:" or (#choices == 1 and "You will receive:" or nil))
	group(items, #choices > 0 and "You will also receive:" or nil)
	for k = nb + 1, #itemButtons do itemButtons[k]:Hide() end
	dbody:SetHeight(y + 10)
	dscroll:SetVerticalScroll(0)
	dTrack:SetText(Q.IsWatched(id) and "Untrack" or "Track")
	dTrack:Show() dShare:Show() dAbandon:Show() dMark:Hide()
	details.at = nil
	if not details.again then
		details.again = true
		C_Timer.After(0.4, function()
			if details:IsShown() and details.id == id then Q.ShowDetails(id) end
			details.again = nil
		end)
	end
	dShare:SetEnabled(IsInGroup and IsInGroup() or false)
	selected = id
	Q.DrawBlobs()
end

---------------------------------------------------------------------------
-- A quest you haven't picked up: what Questie knows of it (the game sends a quest's story and
-- rewards only once it's in your log), and what you still need before you can take it
---------------------------------------------------------------------------
local qlib
local function QDB()
	if qlib then return qlib end
	if GetLibQuestieDB then
		local ok, l = pcall(GetLibQuestieDB, 6, "OptixMap")
		if ok and l and l.Quest then qlib = l end
	end
	return qlib
end
local function Field(kind, field, id)
	local L = QDB()
	local t = L and L[kind]
	local fn = t and t[field]
	if not fn then return nil end
	local ok, v = pcall(fn, id)
	return ok and v or nil
end
local function QName(id) return Field("Quest", "name", id) or (QL.GetTitleForQuestID and QL.GetTitleForQuestID(id)) or ("Quest " .. id) end
local YES = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14:0:0|t "
local NO = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14:0:0|t "
local function Done(id) return QL.IsQuestFlaggedCompleted and QL.IsQuestFlaggedCompleted(id) or false end

function Q.Preview(id, at)
	if not id then return end
	if ns.db.questPanel == false then ns.db.questPanel = true end
	details.id, details.at = id, at
	panel:Show()
	scroll:Hide()
	details:Show()
	for k = 1, #itemButtons do itemButtons[k]:Hide() end
	if choiceLabel then choiceLabel:Hide() end
	local name = QName(id)
	local qlevel = Field("Quest", "questLevel", id)
	local rlevel = Field("Quest", "requiredLevel", id) or 0
	local lvl = (qlevel and qlevel > 0) and qlevel or rlevel
	local c = (lvl and lvl > 0 and GetQuestDifficultyColor) and GetQuestDifficultyColor(lvl) or { r = 1, g = 0.82, b = 0 }
	dtitle:SetText((lvl and lvl > 0) and string.format("[%d] %s", lvl, name) or name)
	dtitle:SetTextColor(c.r, c.g, c.b)
	head:SetText("Quest")
	details.markTitle = "Pick up: " .. name

	local t, missing = {}, {}
	local me = UnitLevel("player") or 1
	-- what it needs
	local needs = {}
	if rlevel > 0 then
		local ok = me >= rlevel
		needs[#needs + 1] = (ok and YES or NO) .. "Level " .. rlevel
		if not ok then missing[#missing + 1] = "level " .. rlevel end
	end
	local single = Field("Quest", "preQuestSingle", id)
	if type(single) == "table" and #single > 0 then
		local any = false
		for _, p in ipairs(single) do if Done(p) then any = true end end
		local names = {}
		for _, p in ipairs(single) do names[#names + 1] = QName(p) end
		needs[#needs + 1] = (any and YES or NO) .. (#single > 1 and "One of: " or "") .. table.concat(names, ", ")
		if not any then missing[#missing + 1] = (#single > 1 and "one of " or "") .. table.concat(names, ", ") end
	end
	local group = Field("Quest", "preQuestGroup", id)
	if type(group) == "table" then
		for _, p in ipairs(group) do
			local ok = Done(p)
			needs[#needs + 1] = (ok and YES or NO) .. QName(p)
			if not ok then missing[#missing + 1] = QName(p) end
		end
	end
	-- can you take it? the game's word first, then the checks above
	local offered = false
	if at and ns.Pins and ns.Pins.Offers then
		for _, o in ipairs(ns.Pins.Offers(at.map) or {}) do if o[1] == id then offered = true end end
	end
	if Done(id) then
		t[#t + 1] = "|cff9d9d9dYou've already done this quest.|r"
	elseif offered or #missing == 0 then
		t[#t + 1] = "|cff40ff40You can pick this up.|r"
	else
		t[#t + 1] = "|cffff9a30Not available yet:|r needs " .. table.concat(missing, "; ")
	end
	t[#t + 1] = ""
	-- who gives it
	local starts = Field("Quest", "startedBy", id)
	if type(starts) == "table" then
		local who = {}
		for _, nid in ipairs(starts[1] or {}) do who[#who + 1] = Field("Npc", "name", nid) or ("NPC " .. nid) end
		for _, oid in ipairs(starts[2] or {}) do who[#who + 1] = Field("Object", "name", oid) or ("Object " .. oid) end
		for _, iid in ipairs(starts[3] or {}) do
			local nm = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(iid)) or Field("Item", "name", iid) or ("Item " .. iid)
			who[#who + 1] = nm .. " (an item)"
		end
		if #who > 0 then t[#t + 1] = "|cffffd200Quest giver|r" t[#t + 1] = table.concat(who, ", ") t[#t + 1] = "" end
	end
	-- what to do
	local obj = Field("Quest", "objectivesText", id)
	if type(obj) == "table" and #obj > 0 then
		t[#t + 1] = "|cffffd200Objectives|r"
		for _, line in ipairs(obj) do t[#t + 1] = line end
		t[#t + 1] = ""
	end
	if #needs > 0 then
		t[#t + 1] = "|cffffd200Requires|r"
		for _, l in ipairs(needs) do t[#t + 1] = l end
		t[#t + 1] = ""
	end
	local nextQ = Field("Quest", "nextQuestInChain", id)
	if nextQ and nextQ > 0 then t[#t + 1] = "|cffffd200Leads to|r" t[#t + 1] = QName(nextQ) t[#t + 1] = "" end
	local rep = Field("Quest", "reputationReward", id)
	if type(rep) == "table" and #rep > 0 then
		local parts = {}
		for _, pr in ipairs(rep) do
			local fid, amt = pr[1], pr[2]
			local fname
			if C_Reputation and C_Reputation.GetFactionDataByID then
				local ok, fd = pcall(C_Reputation.GetFactionDataByID, fid)
				fname = ok and fd and fd.name
			end
			if not fname and GetFactionInfoByID then fname = GetFactionInfoByID(fid) end
			if fname and amt then parts[#parts + 1] = string.format("%s %+d", fname, amt) end
		end
		if #parts > 0 then t[#t + 1] = "|cffffd200Reputation|r" t[#t + 1] = table.concat(parts, ", ") t[#t + 1] = "" end
	end
	t[#t + 1] = "|cff9d9d9dThe quest's story and item rewards show once you pick it up (the game sends them only then).|r"
	if not QDB() then t = { "|cff9d9d9dNothing known about this quest yet (Questie's data isn't loaded).|r" } end
	dtext:SetText(table.concat(t, "\n"))
	dbody:SetHeight((dtitle:GetStringHeight() or 20) + 8 + (dtext:GetStringHeight() or 100) + 18)
	dscroll:SetVerticalScroll(0)
	dTrack:Hide() dShare:Hide() dAbandon:Hide()
	dMark:SetShown(at ~= nil)
end

-- pick a quest: its area lit, its entry shown, and (from the list) the map moved to it
-- where a quest is turned in: the NPC (or object) that ends it, from Questie's data, at the spawn
-- nearest you. Returns uiMapID, x, y (0..1) and its name.
local zoneDB
local function TurnInSpot(id)
	if not zoneDB and QuestieLoader then
		local ok, z = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")
		if ok then zoneDB = z end
	end
	local fin = Field("Quest", "finishedBy", id)
	if type(fin) ~= "table" or not (zoneDB and zoneDB.GetUiMapIdByAreaId) then return nil end
	local pn, pw, pinst = G.Player()
	local best, bd
	for kind, list in pairs({ Npc = fin[1], Object = fin[2] }) do
		for _, who in ipairs(list or {}) do
			for area, pts in pairs(Field(kind, "spawns", who) or {}) do
				local okU, ui = pcall(zoneDB.GetUiMapIdByAreaId, zoneDB, area)
				local r = okU and ui and G.Rect(ui)
				if r then
					for _, xy in ipairs(pts) do
						if xy[1] and xy[1] >= 0 then
							local n, w = G.FromMap(r, xy[1] / 100, xy[2] / 100)
							local d = (pn and pinst == r.inst) and ((n - pn) ^ 2 + (w - pw) ^ 2) or 1e12
							if not bd or d < bd then
								best, bd = { ui, xy[1] / 100, xy[2] / 100, Field(kind, "name", who) or "" }, d
							end
						end
					end
				end
			end
		end
	end
	if best then return best[1], best[2], best[3], best[4] end
end
local turnCache = {}
function Q.TurnInSpot(id)
	local c = turnCache[id]
	if c == nil then
		local ui, x, y, name = TurnInSpot(id)
		c = ui and { ui, x, y, name } or false
		turnCache[id] = c
	end
	if c then return c[1], c[2], c[3], c[4] end
end
function Q.IsComplete(id) return QL.IsComplete and QL.IsComplete(id) or false end
function Q.Selected() return selected end
-- where the game puts a quest's own marker (uiMapID, x, y), if it shows one
function Q.MarkerSpot(id)
	local w = where[id]
	if w then return w[1], w[2], w[3] end
end

-- bring a spot into view: the right continent, close enough to see it
local function LookAt(ui, x, y)
	local r = G.Rect(ui)
	if not r then return false end
	ns.db.follow = false
	if r.inst ~= view.inst or view.dungeon or view.world or view.city or not view.cont then ns.ShowMap(ui) end
	view.n, view.w = G.FromMap(r, x, y)
	-- (zoomed far out, come in to the opening zoom)
	local w = ns.frame:GetWidth() - 2 - (ns.sideWidth or 0)
	local close = w / math.max(200, ns.db.openYards or 1100)
	if view.ppy < close * 0.35 then ns.SetZoom(close) end
	view.dirty = true
	return true
end

function Q.Select(id, fromMap, move)
	selected = (selected == id and fromMap) and nil or id
	if selected and C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, id) end
	-- ready to turn in: to the quest giver who takes it
	if move and QL.IsComplete and QL.IsComplete(id) then
		local ui, x, y = TurnInSpot(id)
		if ui and LookAt(ui, x, y) then move = false end
	end
	if move then
		local zone = QL.GetQuestUiMapID and QL.GetQuestUiMapID(id)
		local cands = {}
		if zone and zone > 0 then cands[1] = zone end
		if view.cont then for _, z in ipairs(G.Zones(view.cont)) do cands[#cands + 1] = z.id end end
		for _, zid in ipairs(cands) do
			for _, row in ipairs(QL.GetQuestsOnMap and QL.GetQuestsOnMap(zid) or {}) do
				if row.questID == id and row.x then
					if LookAt(zid, row.x, row.y) then move = false end
					cands = {}
					break
				end
			end
		end
		-- the game has no spot for it: where it's turned in, then
		if move then
			local ui, x, y = TurnInSpot(id)
			if ui then LookAt(ui, x, y) end
		end
	end
	Q.Changed()
	Q.ScrollTo(selected)
end

function Q.ScrollTo(id)
	if not id then return end
	C_Timer.After(0.3, function()
		for _, e in ipairs(entries) do
			if e:IsShown() and e.id == id then
				local maxs = scroll:GetVerticalScrollRange() or 0
				scroll:SetVerticalScroll(math.min(maxs, math.max(0, e.top - 20)))
				return
			end
		end
	end)
end

-- light up the entry of the quest under the mouse on the map
function Q.Highlight(id)
	for _, e in ipairs(entries) do
		if e:IsShown() then e.bg:SetShown(e.id == id or e.id == selected) end
	end
end

-- the Quests button on the title bar
-- for other addons (Optix Questline's tracker): open the map on a quest's details
OptixMap = OptixMap or {}
function OptixMap.OpenQuest(id)
	if not ns.frame then return false end
	if not ns.frame:IsShown() then ns.frame:Show() end
	Q.Select(id, false, true)
	Q.ShowDetails(id)
	return true
end

function Q.TogglePanel()
	ns.db.questPanel = ns.db.questPanel == false
	if ns.db.questPanel == false then panel:Hide() else Q.FillPanel() end
end

local pending = false
function Q.Changed()
	if pending then return end
	pending = true
	C_Timer.After(0.2, function()
		pending = false
		if not ns.frame:IsShown() then return end
		if ns.Pins then ns.Pins.Refresh() end
		-- the quest open in the panel: redrawn as its objectives move on, where you'd scrolled to
		local id = details:IsShown() and details.id
		if id and LogIndex(id) and details.sig ~= DetailSig(id) then
			local at = dscroll:GetVerticalScroll()
			pcall(Q.ShowDetails, id)
			dscroll:SetVerticalScroll(math.min(at, dscroll:GetVerticalScrollRange() or at))
		end
		Q.FillPanel()
		Q.DrawBlobs()
	end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "QUEST_WATCH_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "ZONE_CHANGED_NEW_AREA" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function() Q.Changed() end)

ns.frame:HookScript("OnShow", function()
	if panel:IsShown() then pcall(Q.FillPanel) end    -- filled now, not a moment later
	Q.Changed()
end)
ns.frame:HookScript("OnHide", function()
	panel:Hide()
	details:Hide()
	for _, f in pairs(blobs) do if f then f:Hide() end end
end)

local prevChanged = ns.OnMapChanged
function ns.OnMapChanged()
	if prevChanged then prevChanged() end
	Q.Changed()
end

-- the zone heading follows the map as you pan
local lastZone
C_Timer.NewTicker(0.5, function()
	if not ns.frame:IsShown() or not view.cont then return end
	local info = G.ZoneAt(view.cont, view.n, view.w)
	local z = info and info.mapID
	if z ~= lastZone then lastZone = z Q.FillPanel() end
end)
