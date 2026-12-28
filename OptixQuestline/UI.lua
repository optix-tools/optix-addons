-- Optix Questline: window
-- Left: "Where to go" plus every zone with quests for you. Right: the plan,
-- or a zone's chain trees, missing quests, and best XP.
local ADDON, QL = ...
local D, S = QL.Data, QL.STATUS
local format, floor, max, min = string.format, math.floor, math.max, math.min
local wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end return t end

local K = OptixKit
local A = { 0.949, 0.714, 0.196 }   -- Questline's gold, from its logo
local W, H, NAV = 980, 620, 240
local HEAD = 56

QL.COLORS = {
	DONE = { 0.36, 0.80, 0.45 },
	ACTIVE = { 1.00, 0.82, 0.25 },
	AVAILABLE = { 0.36, 0.67, 1.00 },
	LEVEL = { 0.60, 0.62, 0.68 },
	BLOCKED = { 0.92, 0.38, 0.32 },
	SKIPPED = { 0.40, 0.41, 0.45 },
	UNAVAILABLE = { 0.55, 0.45, 0.70 },
}
local C = QL.COLORS
local LABEL = {
	DONE = "Done", ACTIVE = "In your log", AVAILABLE = "Available now", LEVEL = "Needs a higher level",
	BLOCKED = "Missing an earlier quest", SKIPPED = "Skipped (alternative taken)",
	UNAVAILABLE = "Not available to you",
}

local function Num(n)
	n = floor((n or 0) + 0.5)
	if BreakUpLargeNumbers then
		local ok, s = pcall(BreakUpLargeNumbers, n)
		if ok and s then return s end
	end
	local s = tostring(n)
	while true do
		local k
		s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return s
end

local function Hex(c) return format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end

local function LevelColor(level)
	if GetQuestDifficultyColor then
		local ok, c = pcall(GetQuestDifficultyColor, level)
		if ok and type(c) == "table" and c.r then return { c.r, c.g, c.b } end
	end
	local d = level - D.PlayerLevel()
	if d >= 5 then return { 1, 0.1, 0.1 } elseif d >= 3 then return { 1, 0.5, 0.25 }
	elseif d >= -2 then return { 1, 1, 0 } elseif d >= -8 then return { 0.25, 0.75, 0.25 } end
	return { 0.5, 0.5, 0.5 }
end
QL.LevelColor = LevelColor

local function Text(parent, size, justify, layer)
	local t = K:Text(parent, "body", size, nil, layer)
	t:SetJustifyH(justify or "LEFT")
	t:SetWordWrap(false)
	return t
end
QL.Text = Text

-- a rounded fill (buttons); :SetColorTexture still works and tints it
local function RoundFill(parent, r, g, b, a, layer)
	local t = K:Round(parent, layer or "BACKGROUND", "Fill8", r, g, b, a)
	t:SetAllPoints()
	t.SetColorTexture = function(self, rr, gg, bb, aa) self:SetVertexColor(rr, gg, bb, aa or 1) end
	return t
end
QL.RoundFill = RoundFill

local function Fill(parent, r, g, b, a, layer)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND")
	t:SetAllPoints()
	t:SetColorTexture(r, g, b, a)
	return t
end

local function Edge(f, r, g, b, a)
	local e = {}
	for i = 1, 4 do e[i] = f:CreateTexture(nil, "BORDER") e[i]:SetColorTexture(r, g, b, a) end
	e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(1)
	e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(1)
	e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(1)
	e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(1)
	return e
end

---------------------------------------------------------------------------
-- Quest tooltip: everything you need to know about one quest
---------------------------------------------------------------------------
function QL:QuestTooltip(owner, id)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	local ql = D.Levels(id)
	local lc = LevelColor(ql)
	local tag = D.Tag(id)
	GameTooltip:SetText(format("%s[%s]|r %s%s", Hex(lc), D.LevelText(id), D.Name(id), tag and (" |cff8a93a6(" .. tag .. ")|r") or ""), 1, 1, 1)
	local st, det = D:Status(id)
	local c = C[st]
	if st == S.LEVEL then
		GameTooltip:AddLine(format("Requires level %d", det), c[1], c[2], c[3])
	elseif st == S.BLOCKED then
		GameTooltip:AddLine(det.any and "Do any one of these first:" or "Do these first:", c[1], c[2], c[3])
		for _, p in ipairs(det) do
			local pst = D:Status(p)
			local pz = D.zoneOf[p]
			local pc = C[pst]
			GameTooltip:AddDoubleLine("  " .. D.Name(p) .. (pz and pz ~= D.zoneOf[id] and (" |cff8a93a6(" .. D.ZoneName(pz) .. ")|r") or ""),
				LABEL[pst], 0.85, 0.87, 0.92, pc[1], pc[2], pc[3])
		end
	elseif st == S.SKIPPED then
		GameTooltip:AddLine("Skipped: you did " .. D.Name(det) .. " instead", c[1], c[2], c[3], true)
	elseif st == S.UNAVAILABLE then
		GameTooltip:AddLine("Not available to you (reputation, profession, or another requirement)", c[1], c[2], c[3], true)
	else
		GameTooltip:AddLine(LABEL[st], c[1], c[2], c[3])
	end
	local xp = D.XP(id)
	if xp > 0 and st ~= S.DONE then GameTooltip:AddDoubleLine("XP for you", Num(xp), 0.75, 0.78, 0.85, 1, 1, 1) end
	local name, z, x, y = D.Starter(id)
	if name then
		local where = (z and x and y) and format("%s %.1f, %.1f", D.ZoneName(z), x, y) or (z and D.ZoneName(z) or "")
		GameTooltip:AddDoubleLine("Starts with", name, 0.75, 0.78, 0.85, 1, 1, 1)
		if where ~= "" then GameTooltip:AddDoubleLine(" ", where, 0, 0, 0, 0.6, 0.65, 0.75) end
	end
	local nxt = D.Q(id, "nextQuestInChain")
	if type(nxt) == "number" and nxt > 0 then
		GameTooltip:AddDoubleLine("Leads to", D.Name(nxt), 0.75, 0.78, 0.85, 0.85, 0.87, 0.92)
	end
	if st ~= S.DONE and z and x then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click to set a waypoint to the quest giver", A[1], A[2], A[3])
	end
	GameTooltip:Show()
end

local function QuestClick(id)
	local ok, name = D.Waypoint(id)
	if ok then
		print(format("|cff5cabffQuestline|r: waypoint set to %s for %s.", name or "the quest giver", D.Name(id)))
	else
		print(format("|cff5cabffQuestline|r: no map location for the start of %s.", D.Name(id)))
	end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
function QL:CreateWindow()
	local f = CreateFrame("Frame", "OptixQuestlineFrame", UIParent)
	f:SetSize(W, H)
	f:SetFrameStrata("DIALOG")   -- above unit frames (Optix keeps them on the HIGH layer)
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	local db = OptixQuestlineDB
	if db.point then
		f:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
	else
		f:SetPoint("CENTER")
	end
	f:SetScript("OnDragStop", function()
		local p, _, rp, x, y = f:GetPoint(1)
		OptixQuestlineDB.point = { p, rp, x, y }
	end)
	local tb = K:SkinWindow(f, { accent = A, title = "Questline", head = HEAD })
	if UISpecialFrames then table.insert(UISpecialFrames, "OptixQuestlineFrame") end
	f.sub = Text(tb, 12, "LEFT")
	f.sub:SetPoint("BOTTOMLEFT", tb.title, "BOTTOMRIGHT", 14, 2)
	f.sub:SetTextColor(K.C.dim[1], K.C.dim[2], K.C.dim[3])
	local close = tb.close
	local here = CreateFrame("Button", nil, tb)
	here:SetSize(116, 28)
	here:SetPoint("RIGHT", close, "LEFT", -10, 0)
	RoundFill(here, 1, 1, 1, 0.05)
	K:Round(here, "BORDER", "Edge8", 0.612, 0.816, 1, 0.2):SetAllPoints()
	here.t = Text(here, 12, "CENTER")
	here.t:SetPoint("CENTER")
	here.t:SetText("Current zone")
	here:SetScript("OnClick", function() QL:ShowZone(QL:CurrentZone()) end)
	local mini = CreateFrame("Button", nil, tb)
	mini:SetSize(104, 28)
	mini:SetPoint("RIGHT", here, "LEFT", -8, 0)
	RoundFill(mini, A[1], A[2], A[3], 0.2)
	K:Round(mini, "BORDER", "Edge8", A[1], A[2], A[3], 0.45):SetAllPoints()
	mini.t = Text(mini, 12, "CENTER")
	mini.t:SetPoint("CENTER")
	mini.t:SetText("Mini guide")
	mini:SetScript("OnClick", function() if QL.Mini then QL.Mini:Toggle() end end)
	mini:SetScript("OnEnter", function(s)
		GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Mini guide")
		GameTooltip:AddLine("A small, movable window with your next few stops, so you can close this one while you quest.", 0.8, 0.82, 0.88, true)
		GameTooltip:Show()
	end)
	mini:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- left navigation
	local nav = CreateFrame("Frame", nil, f)
	nav:SetPoint("TOPLEFT", 1, -HEAD - 1)
	nav:SetPoint("BOTTOMLEFT", 1, 1)
	nav:SetWidth(NAV)
	Fill(nav, 0.012, 0.024, 0.063, 0.5)
	local navLine = nav:CreateTexture(nil, "BORDER")
	navLine:SetColorTexture(0.612, 0.816, 1, 0.1)
	navLine:SetPoint("TOPRIGHT"); navLine:SetPoint("BOTTOMRIGHT"); navLine:SetWidth(1)
	f.nav = nav
	local nxt = CreateFrame("Button", nil, nav)
	nxt:SetPoint("TOPLEFT", 10, -12)
	nxt:SetPoint("TOPRIGHT", -10, -12)
	nxt:SetHeight(34)
	nxt.bg = RoundFill(nxt, A[1], A[2], A[3], 0.16)
	nxt.t = Text(nxt, 13, "LEFT")
	nxt.t:SetPoint("LEFT", 10, 0)
	nxt.t:SetText("What next?  |cff8a93a6your route|r")
	nxt:SetScript("OnClick", function() QL:ShowNext() end)
	f.nextBtn = nxt
	local plan = CreateFrame("Button", nil, nav)
	plan:SetPoint("TOPLEFT", nxt, "BOTTOMLEFT", 0, -6)
	plan:SetPoint("TOPRIGHT", nxt, "BOTTOMRIGHT", 0, -6)
	plan:SetHeight(34)
	plan.bg = RoundFill(plan, A[1], A[2], A[3], 0.16)
	plan.t = Text(plan, 13, "LEFT")
	plan.t:SetPoint("LEFT", 10, 0)
	plan.t:SetText("Where to go for XP")
	plan:SetScript("OnClick", function() QL:ShowPlan() end)
	f.planBtn = plan
	local zl = Text(nav, 11, "LEFT")
	zl:SetPoint("TOPLEFT", plan, "BOTTOMLEFT", 2, -12)
	zl:SetText("ZONES  |cff7f93b4(most XP first)|r")
	zl:SetTextColor(K.C.gold[1], K.C.gold[2], K.C.gold[3])

	local zs = CreateFrame("ScrollFrame", "OptixQuestlineZoneScroll", nav, "UIPanelScrollFrameTemplate")
	zs:SetPoint("TOPLEFT", zl, "BOTTOMLEFT", -2, -6)
	zs:SetPoint("BOTTOMRIGHT", -18, 8)
	K:SlimScroll(zs, A)
	local zc = CreateFrame("Frame", nil, zs)
	zc:SetSize(NAV - 34, 10)
	zs:SetScrollChild(zc)
	f.zoneChild = zc
	f.zoneRows = {}

	-- content
	local body = CreateFrame("Frame", nil, f)
	body:SetPoint("TOPLEFT", NAV, -HEAD)
	body:SetPoint("BOTTOMRIGHT")
	f.body = body
	f.head = K:Text(body, "head", 20)
	f.head:SetPoint("TOPLEFT", 18, -14)
	f.headSub = Text(body, 12, "LEFT")
	f.headSub:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -5)
	f.headSub:SetTextColor(0.65, 0.7, 0.8)

	f.tabs = {}
	local prev
	for _, t in ipairs({ { "chains", "Quest chains" }, { "missing", "What I'm missing" }, { "xp", "Best XP here" } }) do
		local b = CreateFrame("Button", nil, body)
		b:SetSize(130, 28)
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("TOPRIGHT", body, "TOPRIGHT", -16 - 2 * 136, -14) end
		RoundFill(b, 1, 1, 1, 0.04)
		K:Round(b, "BORDER", "Edge8", 0.612, 0.816, 1, 0.16):SetAllPoints()
		b.sel = RoundFill(b, A[1], A[2], A[3], 0.3, "ARTWORK")
		b.t = Text(b, 12, "CENTER")
		b.t:SetPoint("CENTER")
		b.t:SetText(t[2])
		b:SetScript("OnClick", function() QL.zoneTab = t[1]; OptixQuestlineDB.tab = t[1]; QL:Render() end)
		f.tabs[t[1]] = b
		prev = b
	end

	local sf = CreateFrame("ScrollFrame", "OptixQuestlineScroll", body, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 12, -64)
	sf:SetPoint("BOTTOMRIGHT", -22, 10)
	K:SlimScroll(sf, A)
	local canvas = CreateFrame("Frame", nil, sf)
	canvas:SetSize(W - NAV - 50, 10)
	sf:SetScrollChild(canvas)
	f.scroll, f.canvas = sf, canvas

	f.pool = { row = {}, node = {}, line = {}, head = {}, job = {}, used = {} }
	-- keep distances fresh while you walk
	f:SetScript("OnUpdate", function(s, el)
		if QL.view ~= "next" then return end
		s.acc = (s.acc or 0) + el
		if s.acc < 4 then return end
		s.acc = 0
		QL:Render()
	end)
	f:SetScript("OnShow", function() QL:Render() end)
	f:Hide()
	self.win = f
	return f
end

---------------------------------------------------------------------------
-- Pooled widgets on the canvas
---------------------------------------------------------------------------
local function Release(f)
	for kind, list in pairs(f.pool.used) do
		for _, w in ipairs(list) do w:Hide(); table.insert(f.pool[kind], w) end
	end
	wipe(f.pool.used)
end

local function Take(f, kind, make)
	local w = table.remove(f.pool[kind]) or make()
	f.pool.used[kind] = f.pool.used[kind] or {}
	table.insert(f.pool.used[kind], w)
	w:ClearAllPoints()
	w:Show()
	return w
end

local function MakeRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r:SetHeight(24)
	r.bg = Fill(r, 1, 1, 1, 0.025)
	r.hl = r:CreateTexture(nil, "HIGHLIGHT")
	r.hl:SetAllPoints()
	r.hl:SetColorTexture(1, 1, 1, 0.06)
	r.bar = r:CreateTexture(nil, "ARTWORK")
	r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(3)
	r.lvl = Text(r, 12, "CENTER")
	r.lvl:SetPoint("LEFT", 6, 0)
	r.lvl:SetWidth(30)
	r.name = Text(r, 13, "LEFT")
	r.name:SetPoint("LEFT", 40, 0)
	r.right = Text(r, 12, "RIGHT")
	r.right:SetPoint("RIGHT", -10, 0)
	r.mid = Text(r, 11, "RIGHT")
	r.mid:SetPoint("RIGHT", r.right, "LEFT", -14, 0)
	r.mid:SetTextColor(0.6, 0.65, 0.75)
	r.name:SetPoint("RIGHT", r.mid, "LEFT", -10, 0)
	return r
end

local function MakeNode(parent)
	local n = CreateFrame("Button", nil, parent)
	n:SetSize(196, 24)
	n.bg = Fill(n, 1, 1, 1, 0.05)
	n.edge = Edge(n, 0, 0, 0, 1)
	n.hl = n:CreateTexture(nil, "HIGHLIGHT")
	n.hl:SetAllPoints()
	n.hl:SetColorTexture(1, 1, 1, 0.08)
	n.bar = n:CreateTexture(nil, "ARTWORK")
	n.bar:SetPoint("TOPLEFT", 1, -1); n.bar:SetPoint("BOTTOMLEFT", 1, 1); n.bar:SetWidth(4)
	n.t = Text(n, 12, "LEFT")
	n.t:SetPoint("LEFT", 10, 0)
	n.t:SetPoint("RIGHT", -6, 0)
	return n
end

local function MakeHead(parent)
	local h = CreateFrame("Frame", nil, parent)
	h:SetHeight(30)
	h.t = Text(h, 14, "LEFT")
	h.t:SetPoint("BOTTOMLEFT", 2, 6)
	h.r = Text(h, 12, "RIGHT")
	h.r:SetPoint("BOTTOMRIGHT", -8, 6)
	h.r:SetTextColor(0.65, 0.7, 0.8)
	h.line = h:CreateTexture(nil, "ARTWORK")
	h.line:SetPoint("BOTTOMLEFT"); h.line:SetPoint("BOTTOMRIGHT"); h.line:SetHeight(1)
	h.line:SetColorTexture(1, 1, 1, 0.08)
	return h
end

local function MakeLine(parent)
	if parent.CreateLine then
		local ok, l = pcall(parent.CreateLine, parent, nil, "BACKGROUND")
		if ok and l then
			l:SetThickness(2)
			return l
		end
	end
	local t = parent:CreateTexture(nil, "BACKGROUND")
	t.fallback = true
	return t
end

---------------------------------------------------------------------------
-- Layout helpers used by the views
---------------------------------------------------------------------------
local Y
local function Head(f, text, right)
	local h = Take(f, "head", function() return MakeHead(f.canvas) end)
	h:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", 6, -Y)
	h:SetPoint("RIGHT", f.canvas, "RIGHT", -6, 0)
	h.t:SetText(text)
	h.r:SetText(right or "")
	Y = Y + 36
	return h
end

local function Note(f, text)
	local h = Head(f, "|cff8a93a6" .. text .. "|r")
	h.line:Hide()
	K.SetFont(h.t, "body", 12)
	Y = Y - 8
	return h
end

local function QuestRow(f, id, mid, right)
	local r = Take(f, "row", function() return MakeRow(f.canvas) end)
	r:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", 6, -Y)
	r:SetPoint("RIGHT", f.canvas, "RIGHT", -6, 0)
	local st = D:Status(id)
	local c = C[st]
	r.bar:SetColorTexture(c[1], c[2], c[3])
	local ql = D.Levels(id)
	local lc = LevelColor(ql)
	r.lvl:SetText(D.LevelText(id))
	r.lvl:SetTextColor(lc[1], lc[2], lc[3])
	local tag = D.Tag(id)
	r.name:SetText(D.Name(id) .. (tag and (" |cff8a93a6(" .. tag .. ")|r") or ""))
	r.name:SetTextColor(st == S.SKIPPED and 0.55 or 0.9, st == S.SKIPPED and 0.56 or 0.92, st == S.SKIPPED and 0.6 or 0.96)
	r.mid:SetText(mid or "")
	r.right:SetText(right or "")
	r:SetScript("OnEnter", function(s) QL:QuestTooltip(s, id) end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnClick", function() QuestClick(id) end)
	Y = Y + 26
	return r
end

local function ZoneRow(f, entry, rank)
	local r = Take(f, "row", function() return MakeRow(f.canvas) end)
	r:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", 6, -Y)
	r:SetPoint("RIGHT", f.canvas, "RIGHT", -6, 0)
	r.bar:SetColorTexture(A[1], A[2], A[3])
	r.lvl:SetText(rank)
	r.lvl:SetTextColor(0.6, 0.65, 0.75)
	r.name:SetText(entry.zone.name)
	r.name:SetTextColor(0.9, 0.92, 0.96)
	local s = entry.s
	local parts = {}
	if s.available > 0 then parts[#parts + 1] = s.available .. " to pick up" end
	if s.active > 0 then parts[#parts + 1] = s.active .. " in your log" end
	if s.soon > 0 then parts[#parts + 1] = s.soon .. " soon" end
	r.mid:SetText(table.concat(parts, ", "))
	r.right:SetText(Num(s.xpNow + s.xpLog) .. " XP")
	r:SetScript("OnEnter", function(row)
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(entry.zone.name, 1, 1, 1)
		GameTooltip:AddDoubleLine("Quests done", s.done .. " / " .. s.total, 0.75, 0.78, 0.85, 1, 1, 1)
		GameTooltip:AddDoubleLine("Available now", s.available .. "  (" .. Num(s.xpNow) .. " XP)", 0.75, 0.78, 0.85, 1, 1, 1)
		GameTooltip:AddDoubleLine("In your log", s.active .. "  (" .. Num(s.xpLog) .. " XP)", 0.75, 0.78, 0.85, 1, 1, 1)
		GameTooltip:AddDoubleLine("Unlock within 2 levels", s.soon, 0.75, 0.78, 0.85, 1, 1, 1)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click to open this zone", A[1], A[2], A[3])
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnClick", function() QL:ShowZone(entry.zone.id) end)
	Y = Y + 26
end

---------------------------------------------------------------------------
-- Views
---------------------------------------------------------------------------
function QL:RenderPlan(f)
	local lvl = D.PlayerLevel()
	f.head:SetText("Where to go for XP")
	f.headSub:SetText(format("Level %d. Zones ranked by XP from quests you can pick up now plus quests already in your log.", lvl))
	local zones = D:RankZones()
	local anyXP = false
	Head(f, "Best zones for you", "XP waiting")
	local shown = 0
	for i, e in ipairs(zones) do
		if e.s.available + e.s.active > 0 then
			shown = shown + 1
			if shown > 10 then break end
			ZoneRow(f, e, shown)
			if e.s.xpNow + e.s.xpLog > 0 then anyXP = true end
		end
	end
	if shown == 0 then Note(f, "Nothing to pick up right now. Check \"Unlocking soon\" below.") end
	Y = Y + 8
	Head(f, "Best quests you can pick up now", "XP for you")
	local best = D:BestQuests(25)
	for _, q in ipairs(best) do
		QuestRow(f, q.id, q.zone.name, q.xp > 0 and Num(q.xp) or "?")
	end
	if #best == 0 then Note(f, "No quests are available to pick up right now.") end
	Y = Y + 8
	-- unlocking in the next two levels
	local soon = {}
	for _, zone in pairs(D.zones) do
		for _, id in ipairs(zone.quests) do
			local st, det = D:Status(id)
			if st == S.LEVEL and det <= lvl + 2 then soon[#soon + 1] = { id = id, lvl = det, zone = zone } end
		end
	end
	table.sort(soon, function(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return a.id < b.id end)
	Head(f, "Unlocking in the next 2 levels", #soon > 0 and (#soon .. " quests") or "")
	for i = 1, min(15, #soon) do QuestRow(f, soon[i].id, soon[i].zone.name, "level " .. soon[i].lvl) end
	if #soon == 0 then Note(f, "Nothing new unlocks in the next two levels.") end
	if not anyXP and shown > 0 then
		Y = Y + 6
		Note(f, "Questie has no XP data for some of these quests yet (common for new Forever quests).")
	end
end

local ORDER_MISSING = { S.AVAILABLE, S.ACTIVE, S.BLOCKED, S.LEVEL, S.SKIPPED, S.UNAVAILABLE }

function QL:RenderMissing(f, zone)
	local groups = {}
	for _, st in ipairs(ORDER_MISSING) do groups[st] = {} end
	for _, id in ipairs(zone.quests) do
		local st, det = D:Status(id)
		if groups[st] then table.insert(groups[st], { id = id, det = det }) end
	end
	local any = false
	for _, st in ipairs(ORDER_MISSING) do
		local list = groups[st]
		if #list > 0 then
			any = true
			table.sort(list, function(a, b)
				local la, lb = D.Levels(a.id), D.Levels(b.id)
				if la ~= lb then return la < lb end
				return a.id < b.id
			end)
			local c = C[st]
			Head(f, Hex(c) .. LABEL[st] .. "|r", #list .. (#list == 1 and " quest" or " quests"))
			if st == S.UNAVAILABLE then
				Note(f, "These need a reputation, profession, or other requirement you don't meet. Hover for details.")
			end
			for _, q in ipairs(list) do
				local mid
				if st == S.BLOCKED then
					local names = {}
					for i, p in ipairs(q.det) do if i <= 2 then names[#names + 1] = D.Name(p) end end
					mid = (q.det.any and "needs one of: " or "needs: ") .. table.concat(names, ", ") .. (#q.det > 2 and ", ..." or "")
				elseif st == S.LEVEL then
					mid = "level " .. q.det
				elseif st == S.SKIPPED then
					mid = "did " .. D.Name(q.det)
				end
				local xp = D.XP(q.id)
				QuestRow(f, q.id, mid, (st ~= S.SKIPPED and st ~= S.UNAVAILABLE and xp > 0) and (Num(xp) .. " XP") or "")
			end
			Y = Y + 8
		end
	end
	if not any then Note(f, "Nothing missing here. Every quest in this zone is done.") end
end

function QL:RenderXP(f, zone)
	local list = {}
	for _, id in ipairs(zone.quests) do
		local st = D:Status(id)
		if st == S.AVAILABLE or st == S.ACTIVE then list[#list + 1] = { id = id, xp = D.XP(id), st = st } end
	end
	table.sort(list, function(a, b) if a.xp ~= b.xp then return a.xp > b.xp end return a.id < b.id end)
	Head(f, "Quests you can do here, most XP first", "XP for you")
	for _, q in ipairs(list) do
		local name, z, x, y = D.Starter(q.id)
		local mid = q.st == S.ACTIVE and "in your log" or (name and (x and format("%s  %.0f, %.0f", name, x, y) or name) or "")
		QuestRow(f, q.id, mid, q.xp > 0 and Num(q.xp) or "?")
	end
	if #list == 0 then Note(f, "No quests to pick up here right now. Try \"What I'm missing\" to see what's locked.") end
end

local GAPX, ROWH, NODEH = 14, 38, 24

-- Chains are drawn top to bottom like Attune: each step down is the next
-- quest in the line, side-by-side boxes are quests at the same step.
function QL:RenderChains(f, zone)
	local chains, singles = D:Chains(zone.id)
	local canvasW = f.canvas:GetWidth()
	for _, ch in ipairs(chains) do
		local pct = ch.total > 0 and floor(ch.done / ch.total * 100) or 0
		Head(f, ch.name, format("%d / %d done  (%d%%)", ch.done, ch.total, pct))
		local rowsAt, pos = {}, {}
		for _, id in ipairs(ch.quests) do
			local d = ch.depth[id] or 0
			rowsAt[d] = (rowsAt[d] or 0) + 1
			pos[id] = { d, rowsAt[d] - 1 }
		end
		local cols = 1
		for _, n in pairs(rowsAt) do cols = max(cols, n) end
		local nodeW = min(260, floor((canvasW - 20 - (cols - 1) * GAPX) / cols))
		local top = Y
		local function X(d, i)
			-- center each step's boxes
			local n = rowsAt[d]
			local span = n * nodeW + (n - 1) * GAPX
			return floor((canvasW - span) / 2) + i * (nodeW + GAPX)
		end
		for _, id in ipairs(ch.quests) do
			local p = pos[id]
			local n = Take(f, "node", function() return MakeNode(f.canvas) end)
			n:SetSize(nodeW, NODEH)
			n:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", X(p[1], p[2]), -(top + p[1] * ROWH))
			local st = D:Status(id)
			local c = C[st]
			n.bar:SetColorTexture(c[1], c[2], c[3])
			n.bg:SetColorTexture(c[1], c[2], c[3], st == S.DONE and 0.10 or (st == S.SKIPPED and 0.03 or 0.16))
			local ext = not ch.inZone[id]
			local ql = D.Levels(id)
			n.t:SetText(format("|cff8a93a6%s|r  %s%s", D.LevelText(id), D.Name(id), ext and " |cff8a93a6*|r" or ""))
			n.t:SetTextColor(st == S.SKIPPED and 0.55 or 0.92, st == S.SKIPPED and 0.56 or 0.94, st == S.SKIPPED and 0.6 or 0.98)
			n:SetScript("OnEnter", function(s)
				QL:QuestTooltip(s, id)
				if ext then
					GameTooltip:AddLine("* Given in " .. D.ZoneName(D.zoneOf[id]), 0.6, 0.65, 0.75)
					GameTooltip:Show()
				end
			end)
			n:SetScript("OnLeave", function() GameTooltip:Hide() end)
			n:SetScript("OnClick", function() QuestClick(id) end)
		end
		-- connectors: bottom of each quest to the top of the quests it unlocks
		for _, id in ipairs(ch.quests) do
			for child in pairs(ch.children[id] or {}) do
				local a, b = pos[id], pos[child]
				if a and b then
					local l = Take(f, "line", function() return MakeLine(f.canvas) end)
					local c = C[D:Status(id)]
					l:SetColorTexture(c[1], c[2], c[3], 0.55)
					local x1 = X(a[1], a[2]) + floor(nodeW / 2)
					local x2 = X(b[1], b[2]) + floor(nodeW / 2)
					local y1 = top + a[1] * ROWH + NODEH
					local y2 = top + b[1] * ROWH
					if l.SetStartPoint then
						l:SetStartPoint("TOPLEFT", f.canvas, x1, -y1)
						l:SetEndPoint("TOPLEFT", f.canvas, x2, -y2)
					else
						l:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", x2 - 1, -y1)
						l:SetSize(2, max(2, y2 - y1))
					end
				end
			end
		end
		Y = top + (ch.maxDepth + 1) * ROWH + 10
	end
	if #singles > 0 then
		Head(f, "Standalone quests", #singles .. " quests")
		for _, id in ipairs(singles) do
			local st, det = D:Status(id)
			local mid = LABEL[st]
			if st == S.LEVEL then mid = "level " .. det end
			local xp = D.XP(id)
			QuestRow(f, id, mid, (st ~= S.DONE and xp > 0) and (Num(xp) .. " XP") or "")
		end
	end
	if #chains == 0 and #singles == 0 then Note(f, "No quests for you in this zone.") end
	Y = Y + 6
	Note(f, "Blue: available now.  Yellow: in your log.  Green: done.  Grey: higher level.  Red: missing an earlier quest.  * given in another zone.")
end


---------------------------------------------------------------------------
-- "What next?": your route, filtered and sortable
---------------------------------------------------------------------------
local SORTS = { { "ROUTE", "Best route" }, { "XP", "Most XP" }, { "DISTANCE", "Closest" }, { "LEVEL", "Lowest level" } }
QL.ALONG_COLOR = { 0.74, 0.56, 1.0 }
local ACT_COLOR = { PICKUP = C.AVAILABLE, DO = C.ACTIVE, TURNIN = C.DONE, ALONG = QL.ALONG_COLOR }
QL.ACT_COLOR = ACT_COLOR

---------------------------------------------------------------------------
-- Right-click menu for a stop (shared with the mini guide)
---------------------------------------------------------------------------
local menu
local function MenuItem(m, i)
	local b = CreateFrame("Button", nil, m)
	b:SetHeight(22)
	b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 22)
	b:SetPoint("RIGHT", -4, 0)
	b.hl = b:CreateTexture(nil, "HIGHLIGHT")
	b.hl:SetAllPoints()
	b.hl:SetColorTexture(1, 1, 1, 0.08)
	b.t = Text(b, 12, "LEFT")
	b.t:SetPoint("LEFT", 8, 0)
	b.t:SetPoint("RIGHT", -6, 0)
	return b
end

function QL:RowMenu(anchor, job, fromMini)
	local Rt = QL.Route
	if not menu then
		menu = CreateFrame("Frame", "OptixQuestlineRowMenu", UIParent)
		menu:SetFrameStrata("DIALOG")
		menu:SetWidth(230)
		menu:SetClampedToScreen(true)
		menu:EnableMouse(true)
		K:SkinPanel(menu, { accent = A, radius = 8, stars = false, glow = false })
		menu.items = {}
		-- Stays open until you click somewhere else or press Escape; as a
		-- fallback it closes after the mouse has been away for 15 seconds.
		-- Outside clicks are checked on mouse-up, one frame later, so a click
		-- on a menu item always runs before anything can close the menu.
		local function Over(m)
			if m.IsMouseOver then
				local ok, v = pcall(m.IsMouseOver, m)
				if ok and v then return true end
			end
			return MouseIsOver and MouseIsOver(m) and true or false
		end
		menu.Over = Over
		pcall(menu.RegisterEvent, menu, "GLOBAL_MOUSE_UP")
		menu:SetScript("OnEvent", function(m, event)
			if event ~= "GLOBAL_MOUSE_UP" or not m:IsShown() then return end
			-- ignore the release of the right-click that opened it
			if GetTime and m.openedAt and GetTime() - m.openedAt < 0.2 then return end
			C_Timer.After(0, function()
				if m:IsShown() and not Over(m) then m:Hide() end
			end)
		end)
		menu:SetScript("OnUpdate", function(m, el)
			if Over(m) or (m.anchor and MouseIsOver and MouseIsOver(m.anchor)) then m.away = 0; return end
			m.away = (m.away or 0) + el
			if m.away > 15 then m:Hide() end
		end)
		if UISpecialFrames then table.insert(UISpecialFrames, "OptixQuestlineRowMenu") end
	end
	local list = {}
	local function add(label, fn) list[#list + 1] = { label, fn } end
	local name = D.Name(job.id)
	local par, auto = D.IsParallel(job.id)
	local function changed() QL:Render(); if QL.Mini then QL.Mini:Update() end end
	if par then
		add("Put back in the route", function()
			Rt.SetParallel(job.id, false)
			print(format("|cff5cabffQuestline|r: %s is back in your route.", name))
			changed()
		end)
	elseif job.action ~= "TURNIN" then
		add("Do along the way", function()
			Rt.SetParallel(job.id, true)
			print(format("|cff5cabffQuestline|r: %s will be done along the way. It comes back as a turn-in once it's complete.", name))
			changed()
		end)
	end
	add("Skip for now", function()
		Rt.Snooze(job.id)
		print(format("|cff5cabffQuestline|r: skipping %s until you /reload or type /questline unskip.", name))
		changed()
	end)
	if job.spot then add("Set waypoint", function() Rt.Waypoint(job, true) end) end
	add("Show its quest chain", function()
		QL.zoneTab = "chains"
		QL:ShowZone(job.zone)
	end)
	if fromMini then add("Open Questline", function() QL:ShowNext() end) end
	for i, it in ipairs(list) do
		local b = menu.items[i] or MenuItem(menu, i)
		menu.items[i] = b
		b.t:SetText(it[1])
		b:SetScript("OnClick", function() menu:Hide(); it[2]() end)
		b:Show()
	end
	for i = #list + 1, #menu.items do menu.items[i]:Hide() end
	menu:SetHeight(#list * 22 + 8)
	menu:ClearAllPoints()
	local x, y = GetCursorPosition and GetCursorPosition()
	if x and y then
		local sc = UIParent:GetEffectiveScale()
		menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / sc - 10, y / sc + 10)
	else
		menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
	end
	menu.anchor, menu.away = anchor, 0
	menu.openedAt = GetTime and GetTime() or nil
	menu:Show()
	return menu
end

-- objectives and progress lines for a stop's tooltip
function QL:StopTooltipLines(j)
	local Rt = QL.Route
	local ac = ACT_COLOR[j.action]
	GameTooltip:AddLine(" ")
	if j.action == "PICKUP" then
		GameTooltip:AddLine("Next: pick this quest up", ac[1], ac[2], ac[3])
		if D.IsParallel(j.id) then GameTooltip:AddLine("Marked to do along the way: once you have it, it leaves the route until it's complete.", 0.74, 0.56, 1, true) end
	elseif j.action == "DO" or j.action == "ALONG" then
		GameTooltip:AddLine(j.action == "ALONG" and "Doing this along the way" or "Next: work on the objectives", ac[1], ac[2], ac[3])
		local prog = Rt.Progress(j.id)
		if prog then
			for _, o in ipairs(prog) do
				if o.done then GameTooltip:AddLine(o.text, 0.36, 0.8, 0.45, true) else GameTooltip:AddLine(o.text, 0.8, 0.82, 0.88, true) end
			end
		else
			local txt = D.Q(j.id, "objectivesText")
			if type(txt) == "table" then for _, l in ipairs(txt) do GameTooltip:AddLine(l, 0.8, 0.82, 0.88, true) end end
		end
		if j.action == "ALONG" then
			local _, auto = D.IsParallel(j.id)
			if auto then GameTooltip:AddLine("Questline put this here because many kinds of mobs count toward it.", 0.6, 0.65, 0.75, true) end
		end
	else
		GameTooltip:AddLine("Next: turn it in", ac[1], ac[2], ac[3])
	end
	if j.xp and j.xp > 0 then GameTooltip:AddLine(Num(j.xp) .. " XP", 0.8, 0.82, 0.88) end
	if j.spot then
		GameTooltip:AddLine(format("%s %.1f, %.1f%s", D.ZoneName(j.spot.zone), j.spot.mx, j.spot.my, j.action == "ALONG" and " (closest spot)" or ""), 0.6, 0.65, 0.75)
		GameTooltip:AddLine("Click: waypoint   Right-click: more options", A[1], A[2], A[3])
	else
		GameTooltip:AddLine("Right-click: more options", A[1], A[2], A[3])
	end
end

local function SmallButton(parent, w, label)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, 24)
	b.bg = RoundFill(b, 1, 1, 1, 0.05)
	K:Round(b, "BORDER", "Edge8", 0.612, 0.816, 1, 0.16):SetAllPoints()
	b.hl = K:Round(b, "HIGHLIGHT", "Fill8", 1, 1, 1, 0.06)
	b.hl:SetAllPoints()
	b.sel = RoundFill(b, A[1], A[2], A[3], 0.3, "ARTWORK")
	b.sel:Hide()
	b.t = Text(b, 12, "CENTER")
	b.t:SetPoint("CENTER")
	b.t:SetText(label)
	return b
end

local function CheckBox(parent, label, key)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(22)
	b.box = b:CreateTexture(nil, "ARTWORK")
	b.box:SetSize(14, 14)
	b.box:SetPoint("LEFT")
	b.box:SetColorTexture(1, 1, 1, 0.1)
	b.mark = b:CreateTexture(nil, "OVERLAY")
	b.mark:SetSize(8, 8)
	b.mark:SetPoint("CENTER", b.box, "CENTER")
	b.mark:SetColorTexture(A[1], A[2], A[3])
	b.t = Text(b, 12, "LEFT")
	b.t:SetPoint("LEFT", b.box, "RIGHT", 6, 0)
	b.t:SetText(label)
	b:SetWidth((b.t:GetStringWidth() or 120) + 26)
	b.key = key
	b:SetScript("OnClick", function()
		local opt = QL.Route.Settings()
		opt[key] = not opt[key]
		QL:Render()
	end)
	return b
end

function QL:BuildControls(f)
	local c = CreateFrame("Frame", nil, f.canvas)
	c:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", 6, -4)
	c:SetPoint("RIGHT", f.canvas, "RIGHT", -6, 0)
	c:SetHeight(84)
	local lab = Text(c, 11, "LEFT")
	lab:SetPoint("TOPLEFT", 0, -6)
	lab:SetText("SORT")
	lab:SetTextColor(0.6, 0.65, 0.75)
	c.sorts = {}
	local prev
	for _, s in ipairs(SORTS) do
		local b = SmallButton(c, 100, s[2])
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 44, 0) end
		b:SetScript("OnClick", function() QL.Route.Settings().sort = s[1]; QL:Render() end)
		c.sorts[s[1]] = b
		prev = b
	end
	-- max level above you
	local ml = Text(c, 11, "LEFT")
	ml:SetPoint("TOPLEFT", 0, -38)
	ml:SetText("MAX LEVEL")
	ml:SetTextColor(0.6, 0.65, 0.75)
	local minus = SmallButton(c, 24, "-")
	minus:SetPoint("TOPLEFT", 70, -32)
	c.lvl = Text(c, 13, "CENTER")
	c.lvl:SetPoint("LEFT", minus, "RIGHT", 4, 0)
	c.lvl:SetWidth(92)
	local plus = SmallButton(c, 24, "+")
	plus:SetPoint("LEFT", c.lvl, "RIGHT", 4, 0)
	local function step(d)
		local opt = QL.Route.Settings()
		opt.maxAbove = math.max(0, math.min(10, (opt.maxAbove or 2) + d))
		QL:Render()
	end
	minus:SetScript("OnClick", function() step(-1) end)
	plus:SetScript("OnClick", function() step(1) end)
	-- filters
	c.toggles = {
		CheckBox(c, "Skip elite (+) quests", "skipElite"),
		CheckBox(c, "Skip dungeon quests", "skipDungeon"),
		CheckBox(c, "Hide grey quests", "hideGrey"),
	}
	c.toggles[1]:SetPoint("LEFT", plus, "RIGHT", 18, 0)
	c.toggles[2]:SetPoint("LEFT", c.toggles[1], "RIGHT", 14, 0)
	c.toggles[3]:SetPoint("LEFT", c.toggles[2], "RIGHT", 14, 0)
	-- scope
	local sl = Text(c, 11, "LEFT")
	sl:SetPoint("TOPLEFT", 0, -68)
	sl:SetText("WHERE")
	sl:SetTextColor(0.6, 0.65, 0.75)
	c.scope = {}
	local zoneB = SmallButton(c, 120, "This zone only")
	zoneB:SetPoint("TOPLEFT", 70, -62)
	local contB = SmallButton(c, 150, "Anywhere I can walk")
	contB:SetPoint("LEFT", zoneB, "RIGHT", 4, 0)
	zoneB:SetScript("OnClick", function() QL.Route.Settings().scope = "ZONE"; QL:Render() end)
	contB:SetScript("OnClick", function() QL.Route.Settings().scope = "CONTINENT"; QL:Render() end)
	c.scope.ZONE, c.scope.CONTINENT = zoneB, contB
	f.controls = c
	return c
end

local function MakeJobRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r:SetHeight(26)
	r.bg = Fill(r, 1, 1, 1, 0.025)
	r.hl = r:CreateTexture(nil, "HIGHLIGHT")
	r.hl:SetAllPoints()
	r.hl:SetColorTexture(1, 1, 1, 0.06)
	r.bar = r:CreateTexture(nil, "ARTWORK")
	r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(3)
	r.num = Text(r, 12, "RIGHT"); r.num:SetPoint("LEFT", 4, 0); r.num:SetWidth(22)
	r.act = Text(r, 12, "LEFT"); r.act:SetPoint("LEFT", 34, 0); r.act:SetWidth(58)
	r.lvl = Text(r, 12, "CENTER"); r.lvl:SetPoint("LEFT", 94, 0); r.lvl:SetWidth(34)
	r.xp = Text(r, 12, "RIGHT"); r.xp:SetPoint("RIGHT", -8, 0); r.xp:SetWidth(64)
	r.dist = Text(r, 12, "RIGHT"); r.dist:SetPoint("RIGHT", r.xp, "LEFT", -6, 0); r.dist:SetWidth(64)
	r.zone = Text(r, 11, "LEFT"); r.zone:SetPoint("RIGHT", r.dist, "LEFT", -8, 0); r.zone:SetWidth(120)
	r.zone:SetTextColor(0.6, 0.65, 0.75)
	r.name = Text(r, 13, "LEFT"); r.name:SetPoint("LEFT", 132, 0); r.name:SetPoint("RIGHT", r.zone, "LEFT", -8, 0)
	return r
end

local function Yards(d)
	if not d then return "?" end
	if d >= 1000 then return format("%.1fk yd", d / 1000) end
	return format("%d yd", floor(d / 10 + 0.5) * 10)
end

function QL:RenderNext(f)
	local Rt = QL.Route
	local opt = Rt.Settings()
	local c = f.controls or self:BuildControls(f)
	c:Show()
	for key, b in pairs(c.sorts) do
		b.sel:SetShown(opt.sort == key)
		b.t:SetTextColor(opt.sort == key and 1 or 0.65, opt.sort == key and 1 or 0.68, opt.sort == key and 1 or 0.75)
	end
	local lvl = D.PlayerLevel()
	c.lvl:SetText(format("up to %d  |cff8a93a6(+%d)|r", lvl + opt.maxAbove, opt.maxAbove))
	for _, t in ipairs(c.toggles) do t.mark:SetShown(opt[t.key] and true or false) end
	for key, b in pairs(c.scope) do
		b.sel:SetShown(opt.scope == key)
		b.t:SetTextColor(opt.scope == key and 1 or 0.65, opt.scope == key and 1 or 0.68, opt.scope == key and 1 or 0.75)
	end
	Y = 96

	local list, info = Rt:Plan()
	f.head:SetText("What next?")
	local cur, need = UnitXP and UnitXP("player"), UnitXPMax and UnitXPMax("player")
	local toLevel = (type(cur) == "number" and type(need) == "number" and not D.Secret(cur) and not D.Secret(need)) and (need - cur) or nil
	local parts = {}
	if opt.sort == "ROUTE" then
		parts[#parts + 1] = format("%d stops", #list)
		parts[#parts + 1] = Num(info.total) .. " XP from turn-ins"
		if info.travel and info.travel > 0 then parts[#parts + 1] = "about " .. Yards(info.travel) .. " of travel" end
	else
		parts[#parts + 1] = format("%d things to do", #list)
	end
	if toLevel and toLevel > 0 then
		parts[#parts + 1] = format("%s XP to level %d", Num(toLevel), lvl + 1)
	end
	f.headSub:SetText(table.concat(parts, "  ·  "))

	if not info.from then
		Note(f, "Your position isn't available here (for example inside a dungeon), so distances are unknown and the route uses XP only.")
	end
	-- column headers (click to sort)
	local h = Take(f, "head", function() return MakeHead(f.canvas) end)
	h:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", 6, -Y)
	h:SetPoint("RIGHT", f.canvas, "RIGHT", -6, 0)
	h.t:SetText(opt.sort == "ROUTE" and "|cff8a93a6Step   Action      Lvl     Quest|r" or "|cff8a93a6          Action      Lvl     Quest|r")
	h.r:SetText("|cff8a93a6Zone                         Distance           XP|r")
	Y = Y + 34

	local function JobRow(j, num)
		local r = Take(f, "job", function() return MakeJobRow(f.canvas) end)
		r:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", 6, -Y)
		r:SetPoint("RIGHT", f.canvas, "RIGHT", -6, 0)
		local ac = ACT_COLOR[j.action]
		r.bar:SetColorTexture(ac[1], ac[2], ac[3])
		r.num:SetText(num or "")
		r.act:SetText(Rt.ACTION[j.action])
		r.act:SetTextColor(ac[1], ac[2], ac[3])
		local lc = LevelColor(j.level)
		r.lvl:SetText(D.LevelText(j.id))
		r.lvl:SetTextColor(lc[1], lc[2], lc[3])
		local name = D.Name(j.id)
		if j.action == "ALONG" then
			local prog = Rt.Progress(j.id)
			if prog and prog[1] then name = name .. "  |cff8a93a6" .. prog[1].text .. "|r" end
		end
		r.name:SetText(name)
		r.zone:SetText(j.spot and j.spot.zone and D.ZoneName(j.spot.zone) or D.ZoneName(j.zone))
		local d = (opt.sort == "ROUTE" and j.legDist) or j.dist
		r.dist:SetText(Yards(d))
		r.xp:SetText(j.xp > 0 and Num(j.xp) or "?")
		r:SetScript("OnEnter", function(s)
			QL:QuestTooltip(s, j.id)
			QL:StopTooltipLines(j)
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		r:SetScript("OnClick", function(s, button)
			if button == "RightButton" then QL:RowMenu(s, j); return end
			if Rt.Waypoint(j, true) then
				print(format("|cff5cabffQuestline|r: waypoint set: %s %s.", Rt.ACTION[j.action]:lower(), D.Name(j.id)))
			else
				print(format("|cff5cabffQuestline|r: no map location for %s.", D.Name(j.id)))
			end
		end)
		Y = Y + 28
	end
	for i, j in ipairs(list) do JobRow(j, opt.sort == "ROUTE" and i or nil) end
	if info.along and #info.along > 0 then
		Y = Y + 10
		Head(f, "|cffbd8fffAlong the way|r", #info.along .. " in your log")
		for _, j in ipairs(info.along) do JobRow(j) end
		Note(f, "Quests you finish while doing everything else, like killing any beast you meet. They come back into the route as a turn-in once complete. Right-click one to put it back in the route.")
	end
	if #list == 0 then
		Note(f, "Nothing matches your filters. Try raising the max level or choosing \"Anywhere I can walk\".")
	end
	local sk = info.skipped
	local hidden = {}
	if sk.elite > 0 then hidden[#hidden + 1] = sk.elite .. " elite" end
	if sk.level > 0 then hidden[#hidden + 1] = sk.level .. " above your max level" end
	if sk.dungeon > 0 then hidden[#hidden + 1] = sk.dungeon .. " dungeon" end
	if sk.grey > 0 then hidden[#hidden + 1] = sk.grey .. " grey" end
	if sk.snoozed > 0 then hidden[#hidden + 1] = sk.snoozed .. " skipped for now (/questline unskip)" end
	Y = Y + 6
	if #hidden > 0 then Note(f, "Hidden by your filters: " .. table.concat(hidden, ", ") .. ".") end
	if opt.sort == "ROUTE" then
		Note(f, "The route starts where you're standing and picks the stop that earns the most XP for the distance, following each quest through pick up, objectives, and turn-in. It updates as you move. Right-click a stop to do it along the way or skip it for now.")
	end
end

function QL:RenderZoneList(f)
	local zones = D:RankZones()
	local child = f.zoneChild
	for _, r in ipairs(f.zoneRows) do r:Hide() end
	local y = 0
	for i, e in ipairs(zones) do
		local r = f.zoneRows[i]
		if not r then
			r = CreateFrame("Button", nil, child)
			r:SetHeight(38)
			r.sel = Fill(r, A[1], A[2], A[3], 0.14)
			r.hl = r:CreateTexture(nil, "HIGHLIGHT")
			r.hl:SetAllPoints()
			r.hl:SetColorTexture(1, 1, 1, 0.05)
			r.name = Text(r, 13, "LEFT")
			r.name:SetPoint("TOPLEFT", 8, -5)
			r.name:SetPoint("RIGHT", -8, 0)
			r.info = Text(r, 11, "LEFT")
			r.info:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
			r.info:SetTextColor(0.6, 0.65, 0.75)
			r.prog = r:CreateTexture(nil, "ARTWORK")
			r.prog:SetPoint("BOTTOMLEFT", 8, 3)
			r.prog:SetHeight(2)
			r.track = r:CreateTexture(nil, "BORDER")
			r.track:SetPoint("BOTTOMLEFT", 8, 3)
			r.track:SetPoint("BOTTOMRIGHT", -8, 3)
			r.track:SetHeight(2)
			r.track:SetColorTexture(1, 1, 1, 0.08)
			f.zoneRows[i] = r
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("RIGHT", child, "RIGHT", 0, 0)
		r:Show()
		local s = e.s
		r.name:SetText(e.zone.name)
		local xp = s.xpNow + s.xpLog
		r.info:SetText(format("%d/%d done%s", s.done, s.total, xp > 0 and ("  ·  " .. Num(xp) .. " XP") or ""))
		local frac = s.total > 0 and s.done / s.total or 0
		r.prog:SetWidth(max(1, (child:GetWidth() - 16) * frac))
		r.prog:SetColorTexture(C.DONE[1], C.DONE[2], C.DONE[3])
		r.sel:SetShown(self.view == "zone" and self.zone == e.zone.id)
		r:SetScript("OnClick", function() QL:ShowZone(e.zone.id) end)
		y = y + 40
	end
	child:SetHeight(max(10, y))
end

function QL:Render()
	local f = self.win
	if not f or not f:IsShown() then return end
	Release(f)
	f.canvas:SetWidth(W - NAV - 50)
	Y = 4
	local lvl = D.PlayerLevel()
	if not D.built then
		f.sub:SetText("")
		f.head:SetText(D.building and "Reading Questie's quest database..." or "Waiting for Questie to finish loading...")
		f.headSub:SetText("")
		for _, b in pairs(f.tabs) do b:Hide() end
		f.canvas:SetHeight(10)
		return
	end
	f.sub:SetText(format("Level %d", lvl))
	self:RenderZoneList(f)
	f.planBtn.bg:SetAlpha(self.view == "plan" and 1 or 0.4)
	f.nextBtn.bg:SetAlpha(self.view == "next" and 1 or 0.4)
	if f.controls then f.controls:SetShown(self.view == "next") end
	if self.view == "next" then
		for _, b in pairs(f.tabs) do b:Hide() end
		self:RenderNext(f)
	elseif self.view == "zone" and D.zones[self.zone] then
		local zone = D.zones[self.zone]
		local s = D:ZoneSummary(zone.id)
		f.head:SetText(zone.name)
		f.headSub:SetText(format("%d of %d quests done  ·  %d to pick up (%s XP)  ·  %d in your log",
			s.done, s.total, s.available, Num(s.xpNow), s.active))
		local tab = self.zoneTab or "chains"
		for key, b in pairs(f.tabs) do
			b:Show()
			b.sel:SetShown(key == tab)
			b.t:SetTextColor(key == tab and 1 or 0.6, key == tab and 1 or 0.62, key == tab and 1 or 0.68)
		end
		if tab == "missing" then self:RenderMissing(f, zone)
		elseif tab == "xp" then self:RenderXP(f, zone)
		else self:RenderChains(f, zone) end
	else
		self.view = "plan"
		for _, b in pairs(f.tabs) do b:Hide() end
		self:RenderPlan(f)
	end
	f.canvas:SetHeight(max(10, Y + 10))
end

function QL:ShowNext()
	self.view = "next"
	if not self.win then self:CreateWindow() end
	self.win:Show()
	if self.win.scroll.SetVerticalScroll then self.win.scroll:SetVerticalScroll(0) end
	self:Render()
end

function QL:ShowPlan()
	self.view = "plan"
	if not self.win then self:CreateWindow() end
	self.win:Show()
	self:Render()
end

function QL:ShowZone(z)
	if not z then return self:ShowPlan() end
	self.view, self.zone = "zone", z
	OptixQuestlineDB.zone = z
	if not self.win then self:CreateWindow() end
	self.win:Show()
	if self.win.scroll.SetVerticalScroll then self.win.scroll:SetVerticalScroll(0) end
	self:Render()
end

function QL:CurrentZone()
	local M = D.M
	if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
	local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
	if not ok or not map then return nil end
	if M.Zone and M.Zone.GetAreaIdByUiMapId then
		local ok2, area = pcall(M.Zone.GetAreaIdByUiMapId, M.Zone, map)
		if ok2 and area and D.zones[area] then return area end
		if ok2 and area and M.Zone.GetParentZoneId then
			local ok3, parent = pcall(M.Zone.GetParentZoneId, M.Zone, area)
			if ok3 and parent and D.zones[parent] then return parent end
		end
	end
	return nil
end

function QL:Toggle()
	if self.win and self.win:IsShown() then
		self.win:Hide()
	else
		self:ShowNext()
	end
end

function OptixQuestline_OnCompartmentClick() QL:Toggle() end

---------------------------------------------------------------------------
-- Startup and refresh
---------------------------------------------------------------------------
local function Refresh()
	D:Invalidate()
	if QL.win and QL.win:IsShown() and not QL.refreshQueued then
		QL.refreshQueued = true
		C_Timer.After(0.5, function()
			QL.refreshQueued = false
			QL:Render()
		end)
	end
end
QL.Refresh = Refresh

local E = CreateFrame("Frame")
E:RegisterEvent("ADDON_LOADED")
E:RegisterEvent("PLAYER_LOGIN")
for _, ev in ipairs({ "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_LEVEL_UP", "QUEST_LOG_UPDATE" }) do
	pcall(E.RegisterEvent, E, ev)
end
E:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		OptixQuestlineDB = OptixQuestlineDB or {}
		QL.zoneTab = OptixQuestlineDB.tab
	elseif event == "PLAYER_LOGIN" then
		-- Questie loads its database in the background; wait for it
		local tries = 0
		local ticker
		ticker = C_Timer.NewTicker(1, function()
			tries = tries + 1
			if D:Bind() and D:Ready() then
				ticker:Cancel()
				D:Build(function() QL:Render() end)
			elseif tries >= 180 then
				ticker:Cancel()
				print("|cff5cabffQuestline|r: Questie didn't finish loading, so Questline can't read its quest data.")
			end
		end)
	elseif D.built then
		Refresh()
	end
end)

SLASH_OPTIXQUESTLINE1 = "/questline"
SLASH_OPTIXQUESTLINE2 = "/oq"
SlashCmdList.OPTIXQUESTLINE = function(msg)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if msg == "zone" or msg == "here" then
		QL:ShowZone(QL:CurrentZone())
	elseif msg == "plan" or msg == "xp" then
		QL:ShowPlan()
	elseif msg == "next" or msg == "route" then
		QL:ShowNext()
	elseif msg == "unskip" then
		local n = QL.Route.Unsnooze()
		print(format("|cff5cabffQuestline|r: %d skipped quest%s back in your route.", n, n == 1 and " is" or "s are"))
		QL:Render()
		if QL.Mini then QL.Mini:Update() end
	elseif msg == "help" then
		print("|cff5cabffQuestline|r: /questline  open or close  |  /questline here  current zone  |  /questline xp  where to go  |  /questline next  your route  |  /questline mini  small guide")
	else
		QL:Toggle()
	end
end
