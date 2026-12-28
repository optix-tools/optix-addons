-- Optix Questline: mini guide
-- A small, movable window with your next few stops from the "What next?"
-- planner, so the big window doesn't have to stay open while you quest.
local ADDON, QL = ...
local D = QL.Data
local R = QL.Route
local format, floor, max, min = string.format, math.floor, math.max, math.min

local K = OptixKit
local A = { 0.949, 0.714, 0.196 }
local WIDTH, ROW, HEAD = 310, 21, 28
local SORTS = { "ROUTE", "XP", "DISTANCE", "LEVEL" }
local SORT_NAME = { ROUTE = "Best route", XP = "Most XP", DISTANCE = "Closest", LEVEL = "Lowest level" }

local M = {}
QL.Mini = M

local DEFAULTS = { shown = false, steps = 5, locked = false, autoArrow = false, scale = 1, alpha = 0.92, showAlong = true }

function M.Settings()
	OptixQuestlineDB = OptixQuestlineDB or {}
	local db = OptixQuestlineDB
	db.mini = db.mini or {}
	for k, v in pairs(DEFAULTS) do if db.mini[k] == nil then db.mini[k] = v end end
	return db.mini
end

local function Text(parent, size, justify)
	local t = K:Text(parent, "body", size)
	t:SetJustifyH(justify or "LEFT")
	t:SetWordWrap(false)
	return t
end

local function Fill(parent, r, g, b, a, layer)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND")
	t:SetAllPoints()
	t:SetColorTexture(r, g, b, a)
	return t
end

local function Num(n)
	n = floor((n or 0) + 0.5)
	local s = tostring(n)
	while true do
		local k
		s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return s
end

local function Yards(d)
	if not d then return "?" end
	if d >= 1000 then return format("%.1fk yd", d / 1000) end
	return format("%d yd", floor(d / 10 + 0.5) * 10)
end

local ACT_COLOR
local function ActColor(action)
	return QL.ACT_COLOR[action]
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------
local function SavePoint(f)
	local p, _, rp, x, y = f:GetPoint(1)
	M.Settings().point = { p, rp, x, y }
end

local function HeadButton(parent, label, tip)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(20, 20)
	b.t = Text(b, 14, "CENTER")
	b.t:SetPoint("CENTER")
	b.t:SetText(label)
	b.t:SetTextColor(0.7, 0.74, 0.82)
	b:SetScript("OnEnter", function(s)
		s.t:SetTextColor(1, 1, 1)
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		GameTooltip:SetText(tip)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function(s) s.t:SetTextColor(0.7, 0.74, 0.82); GameTooltip:Hide() end)
	return b
end

local function MakeRow(f, i)
	local r = CreateFrame("Button", nil, f)
	r:SetHeight(ROW)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r.hl = r:CreateTexture(nil, "HIGHLIGHT")
	r.hl:SetAllPoints()
	r.hl:SetColorTexture(1, 1, 1, 0.07)
	r.first = Fill(r, A[1], A[2], A[3], 0.10)
	r.bar = r:CreateTexture(nil, "ARTWORK")
	r.bar:SetPoint("TOPLEFT", 0, -2); r.bar:SetPoint("BOTTOMLEFT", 0, 2); r.bar:SetWidth(3)
	r.act = Text(r, 11, "LEFT")
	r.act:SetPoint("LEFT", 8, 0)
	r.act:SetWidth(44)
	r.lvl = Text(r, 11, "CENTER")
	r.lvl:SetPoint("LEFT", 52, 0)
	r.lvl:SetWidth(28)
	r.dist = Text(r, 11, "RIGHT")
	r.dist:SetPoint("RIGHT", -6, 0)
	r.dist:SetWidth(54)
	r.dist:SetTextColor(0.6, 0.65, 0.75)
	r.name = Text(r, 12, "LEFT")
	r.name:SetPoint("LEFT", 82, 0)
	r.name:SetPoint("RIGHT", r.dist, "LEFT", -4, 0)
	r:SetScript("OnEnter", function(s)
		local j = s.job
		if not j then return end
		QL:QuestTooltip(s, j.id)
		QL:StopTooltipLines(j)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnClick", function(s, button)
		local j = s.job
		if not j then return end
		if button == "RightButton" then
			QL:RowMenu(s, j, true)
		elseif R.Waypoint(j, true) then
			print(format("|cff5cabffQuestline|r: waypoint set: %s %s.", R.ACTION[j.action]:lower(), D.Name(j.id)))
		end
	end)
	return r
end

function M:Create()
	if self.f then return self.f end
	local opt = M.Settings()
	local f = CreateFrame("Frame", "OptixQuestlineMini", UIParent)
	f:SetSize(WIDTH, HEAD + ROW)
	f:SetFrameStrata("HIGH")   -- same layer as Optix unit frames, drawn above them
	f:SetFrameLevel(40)
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f.bg = K:SkinPanel(f, { accent = A, radius = 8, glow = false })
	local p = opt.point
	if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("RIGHT", UIParent, "RIGHT", -60, 120) end

	-- header: drag to move, right-click to change the sort
	local h = CreateFrame("Button", nil, f)
	h:SetPoint("TOPLEFT"); h:SetPoint("TOPRIGHT"); h:SetHeight(HEAD)
	local hl = h:CreateTexture(nil, "BORDER")
	hl:SetColorTexture(0.612, 0.816, 1, 0.1)
	hl:SetPoint("BOTTOMLEFT", 1, 0); hl:SetPoint("BOTTOMRIGHT", -1, 0); hl:SetHeight(1)
	h:RegisterForDrag("LeftButton")
	h:RegisterForClicks("RightButtonUp")
	h:SetScript("OnDragStart", function() if not M.Settings().locked then f:StartMoving() end end)
	h:SetScript("OnDragStop", function() f:StopMovingOrSizing(); SavePoint(f) end)
	h:SetScript("OnClick", function(_, button)
		if button ~= "RightButton" then return end
		local plan = R.Settings()
		local nextI = 1
		for i, k in ipairs(SORTS) do if k == plan.sort then nextI = i % #SORTS + 1 end end
		plan.sort = SORTS[nextI]
		M:Update()
		if QL.win and QL.win:IsShown() then QL:Render() end
	end)
	h:SetScript("OnEnter", function(s)
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		GameTooltip:SetText("What next?")
		GameTooltip:AddLine(M.Settings().locked and "Locked: /questline mini lock to unlock" or "Drag to move", 0.8, 0.82, 0.88)
		GameTooltip:AddLine("Right-click: change the sort", 0.8, 0.82, 0.88)
		GameTooltip:AddLine("Mouse wheel: show more or fewer stops", 0.8, 0.82, 0.88)
		GameTooltip:Show()
	end)
	h:SetScript("OnLeave", function() GameTooltip:Hide() end)
	h:EnableMouseWheel(true)
	h:SetScript("OnMouseWheel", function(_, delta)
		local o = M.Settings()
		o.steps = max(1, min(10, o.steps + (delta > 0 and 1 or -1)))
		M:Update()
	end)
	f.title = K:Text(h, "head", 12, K.C.gold)
	f.title:SetWordWrap(false)
	f.title:SetPoint("LEFT", 10, 0)
	f.sum = Text(h, 11, "RIGHT")
	f.sum:SetTextColor(0.6, 0.65, 0.75)
	local close = HeadButton(h, "×", "Hide the mini guide (/questline mini)")
	close:SetPoint("RIGHT", -2, 0)
	close:SetScript("OnClick", function() M:Toggle(false) end)
	local open = HeadButton(h, "+", "Open Questline")
	open:SetPoint("RIGHT", close, "LEFT", 0, 0)
	open:SetScript("OnClick", function() QL:ShowNext() end)
	f.sum:SetPoint("RIGHT", open, "LEFT", -4, 0)
	f.title:SetPoint("RIGHT", f.sum, "LEFT", -6, 0)

	f.rows = {}
	f.msg = Text(f, 11, "LEFT")
	f.msg:SetPoint("TOPLEFT", 8, -(HEAD + 4))
	f.msg:SetPoint("RIGHT", -8, 0)
	f.msg:SetWordWrap(true)
	f.msg:SetTextColor(0.6, 0.65, 0.75)

	f:SetScript("OnUpdate", function(s, el)
		s.acc = (s.acc or 0) + el
		if s.acc < 3 then return end
		s.acc = 0
		M:Update()
	end)
	f:Hide()
	self.f = f
	return f
end

---------------------------------------------------------------------------
-- Contents
---------------------------------------------------------------------------
function M:Update()
	local f = self.f
	if not (f and f:IsShown()) then return end
	local opt = M.Settings()
	local plan = R.Settings()
	f:SetScale(opt.scale or 1)
	f.bg:SetAlpha(opt.alpha or 0.92)
	f.title:SetText("Next  |cff7f93b4" .. SORT_NAME[plan.sort] .. "|r")

	local list, info = {}, nil
	if D.built then list, info = R:Plan() end
	local along = info and info.along or {}
	local n = min(opt.steps, #list)
	local nAlong = opt.showAlong and min(3, #along) or 0
	local y = HEAD
	local used = 0
	local function Row(j, first)
		used = used + 1
		local r = f.rows[used] or MakeRow(f, used)
		f.rows[used] = r
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -y)
		r:SetPoint("RIGHT", f, "RIGHT", -1, 0)
		r.job = j
		local c = ActColor(j.action)
		r.bar:SetColorTexture(c[1], c[2], c[3])
		r.first:SetShown(first and true or false)
		r.act:SetText(R.ACTION[j.action])
		r.act:SetTextColor(c[1], c[2], c[3])
		local lc = QL.LevelColor(j.level)
		r.lvl:SetText(D.LevelText(j.id))
		r.lvl:SetTextColor(lc[1], lc[2], lc[3])
		r.name:SetText(D.Name(j.id))
		if j.action == "ALONG" then
			-- show progress instead of a distance
			local prog = R.Progress(j.id)
			local p = prog and prog[1] and prog[1].text:match("(%d+%s*/%s*%d+)")
			r.dist:SetText(p or "")
		else
			r.dist:SetText(Yards(plan.sort == "ROUTE" and j.legDist or j.dist))
		end
		r:Show()
		y = y + ROW
	end
	for i = 1, n do Row(list[i], i == 1) end
	if nAlong > 0 then
		f.alongHead = f.alongHead or Text(f, 10, "LEFT")
		f.alongHead:ClearAllPoints()
		f.alongHead:SetPoint("TOPLEFT", 8, -(y + 3))
		f.alongHead:SetText("|cffbd8fffALONG THE WAY|r")
		f.alongHead:Show()
		y = y + 16
		for i = 1, nAlong do Row(along[i]) end
	elseif f.alongHead then
		f.alongHead:Hide()
	end
	for i = used + 1, #f.rows do f.rows[i]:Hide(); f.rows[i].job = nil end

	if not D.built then
		f.msg:SetText("Waiting for Questie to finish loading...")
		f.msg:Show()
		f.sum:SetText("")
		f:SetHeight(HEAD + 26)
	elseif n == 0 and nAlong == 0 then
		f.msg:SetText("Nothing matches your filters. Open Questline to raise the max level or widen the area.")
		f.msg:Show()
		f.sum:SetText("")
		f:SetHeight(HEAD + 40)
	else
		f.msg:Hide()
		if plan.sort == "ROUTE" then
			f.sum:SetText(Num(info.total) .. " XP")
		else
			f.sum:SetText(#list .. " to do")
		end
		f:SetHeight(y + 2)
	end

	-- optional: keep the map arrow on the first stop
	local first = list[1]
	if opt.autoArrow and first then
		local key = first.action .. ":" .. first.id
		if key ~= self.arrowKey then
			self.arrowKey = key
			R.Waypoint(first)
		end
	end
end

function M:Toggle(show)
	local opt = M.Settings()
	if show == nil then show = not (self.f and self.f:IsShown()) end
	opt.shown = show and true or false
	if show then
		self:Create():Show()
		self.f.acc = 0
		self:Update()
	elseif self.f then
		self.f:Hide()
	end
end

---------------------------------------------------------------------------
-- Events and commands
---------------------------------------------------------------------------
local E = CreateFrame("Frame")
E:RegisterEvent("PLAYER_LOGIN")
for _, ev in ipairs({ "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_LEVEL_UP", "QUEST_LOG_UPDATE", "ZONE_CHANGED_NEW_AREA" }) do
	pcall(E.RegisterEvent, E, ev)
end
E:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		if M.Settings().shown then M:Toggle(true) end
	elseif M.f and M.f:IsShown() and not M.queued then
		-- let Questline's index catch up first
		M.queued = true
		C_Timer.After(0.6, function() M.queued = false; M:Update() end)
	end
end)

local base = SlashCmdList.OPTIXQUESTLINE
SlashCmdList.OPTIXQUESTLINE = function(msg)
	local m = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local arg = m:match("^mini%s*(.*)$")
	if not arg then return base(msg) end
	local opt = M.Settings()
	if arg == "" then
		M:Toggle()
	elseif arg == "lock" or arg == "unlock" then
		opt.locked = (arg == "lock")
		print("|cff5cabffQuestline|r: mini guide " .. (opt.locked and "locked." or "unlocked; drag its title to move it."))
	elseif arg == "arrow" then
		opt.autoArrow = not opt.autoArrow
		M.arrowKey = nil
		print("|cff5cabffQuestline|r: auto waypoint to your next stop " .. (opt.autoArrow and "on." or "off."))
		M:Update()
	elseif arg == "along" then
		opt.showAlong = not opt.showAlong
		print("|cff5cabffQuestline|r: along-the-way quests in the mini guide " .. (opt.showAlong and "shown." or "hidden."))
		M:Update()
	elseif arg == "reset" then
		opt.point = nil
		if M.f then M.f:ClearAllPoints(); M.f:SetPoint("RIGHT", UIParent, "RIGHT", -60, 120) end
	elseif tonumber(arg) then
		opt.steps = max(1, min(10, floor(tonumber(arg))))
		M:Toggle(true)
	elseif arg:match("^scale") then
		local v = tonumber(arg:match("([%d%.]+)"))
		if v then opt.scale = max(0.6, min(1.6, v)); M:Update() end
	else
		print("|cff5cabffQuestline|r mini guide: /questline mini  show or hide  |  mini 3  number of stops (1 to 10)  |  mini lock / unlock  |  mini arrow  auto waypoint to your next stop  |  mini along  show or hide along-the-way quests  |  mini scale 1.2  |  mini reset  position")
	end
end
