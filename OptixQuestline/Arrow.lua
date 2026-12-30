-- Optix Questline: the arrow
-- An Optix-styled arrow that points the way to a waypoint, with its name,
-- how far it is, and about how long until you're there. It turns from green
-- (straight ahead) through gold to red (behind you), shows a tick when you
-- arrive, and moves on to the next waypoint.
--
-- Waypoints come from Questline (the tracker, the route, quest givers), from
-- Optix Map, and from /way, which Optix answers first using TomTom's
-- syntax:  /way 45.2 33.1 Title   /way Elwynn Forest 42 65 Title
--          /way #1429 42 65   /way list   /way clear
-- It can also take over waypoints other addons send to TomTom (Questie's,
-- say) and hide TomTom's arrow, so there's one arrow on screen.
--
-- For other addons: OptixArrow.Set(uiMapID, x, y, title) with x, y from 0
-- to 1, OptixArrow.Clear().
local ADDON, QL = ...
local D = QL.Data
local R = QL.Route
local K = OptixKit
local C = K.C
local format, floor, max, min, abs, pi = string.format, math.floor, math.max, math.min, math.abs, math.pi
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
local sqrt = math.sqrt

local AR = {}
QL.Arrow = AR
_G.OptixArrow = AR

local MEDIA = "Interface\\AddOns\\OptixQuestline\\Media\\"
local GREEN, GOLD, RED = { 0.45, 0.88, 0.55 }, { 0.95, 0.75, 0.30 }, { 1.0, 0.45, 0.40 }

local DEFAULTS = {
	shown = true, locked = false, scale = 1, alpha = 1,
	arrive = 10,              -- yards: close enough counts as there
	eta = true,               -- about how long until you're there
	takeWay = true,           -- Optix answers /way before TomTom
	takeTomTom = true,        -- waypoints other addons send to TomTom come here, and TomTom's arrow hides
	points = {},              -- [character] = { {map, x, y, title}, ... }
}

function AR.Settings()
	OptixQuestlineDB = OptixQuestlineDB or {}
	local db = OptixQuestlineDB
	db.arrow = db.arrow or {}
	local t = db.arrow
	for k, v in pairs(DEFAULTS) do
		if t[k] == nil then t[k] = type(v) == "table" and {} or v end
	end
	return t
end

local function Secret(v) return issecretvalue and issecretvalue(v) == true end
local function Print(msg) print("|cff5cabffQuestline|r: " .. msg) end

local function CharKey()
	local n = UnitName and UnitName("player") or "player"
	local r = GetRealmName and GetRealmName() or ""
	return tostring(n) .. "-" .. tostring(r)
end

local function Points()
	local all = AR.Settings().points
	local k = CharKey()
	all[k] = all[k] or {}
	return all[k]
end

local function MapName(map)
	local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
	return info and info.name or ("map " .. tostring(map))
end

---------------------------------------------------------------------------
-- Positions (world yards: x grows to the north, y to the west)
---------------------------------------------------------------------------
local function WorldOf(p)
	if p.cont then return p.cont, p.wx, p.wy end
	local cont, wx, wy = R.RawWorld(p.map, p.x, p.y)
	if cont then p.cont, p.wx, p.wy = cont, wx, wy end
	return cont, wx, wy
end

local function Facing()
	if not GetPlayerFacing then return nil end
	local ok, f = pcall(GetPlayerFacing)
	if not ok or type(f) ~= "number" or Secret(f) then return nil end
	return f
end

-- distance in yards, and the angle to turn (radians, + is to your left), or nil
function AR.Vector(p, from)
	from = from or (R.PlayerPos and R.PlayerPos())
	if not from then return nil end
	local cont, wx, wy = WorldOf(p)
	if not cont then return nil end
	if cont ~= from.cont then return nil, nil, "elsewhere" end
	local dN, dW = wx - from.x, wy - from.y
	local dist = sqrt(dN * dN + dW * dW)
	local facing = Facing()
	if not facing then return dist, nil end
	local rel = atan2(dW, dN) - facing
	rel = (rel + pi) % (2 * pi) - pi
	return dist, rel
end

---------------------------------------------------------------------------
-- Waypoints
---------------------------------------------------------------------------
AR.cur = nil       -- the waypoint the arrow points at

local function MarkOnMap(p)
	local om = rawget(_G, "OptixMap")
	if p and om and om.Mark then pcall(om.Mark, p.map, p.x, p.y, p.title, false) end
end

-- add a waypoint and point at it. x, y from 0 to 1.
function AR.Set(map, x, y, title, source)
	if type(map) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then return false end
	if x > 1 or y > 1 then x, y = x / 100, y / 100 end
	local list = Points()
	-- the same spot again just moves the arrow to it
	for _, p in ipairs(list) do
		if p.map == map and abs(p.x - x) < 0.0005 and abs(p.y - y) < 0.0005 then
			p.title = title or p.title
			AR.cur = p
			MarkOnMap(p)
			AR.Show()
			return true
		end
	end
	local p = { map = map, x = x, y = y, title = title, source = source }
	list[#list + 1] = p
	AR.cur = p
	MarkOnMap(p)
	AR.Show()
	return true
end

-- TomTom keeps its own copy (and puts it back at every login), so a waypoint cleared here
-- is cleared there too
local function TomTomRemove(p)
	local tt = rawget(_G, "TomTom")
	if not (tt and type(tt.waypoints) == "table" and tt.RemoveWaypoint) then return end
	local list = tt.waypoints[p.map]
	if type(list) ~= "table" then return end
	local hit = {}
	for _, uid in pairs(list) do
		if type(uid) == "table" and type(uid[2]) == "number" and type(uid[3]) == "number"
			and abs(uid[2] - p.x) < 0.0005 and abs(uid[3] - p.y) < 0.0005 then hit[#hit + 1] = uid end
	end
	for _, uid in ipairs(hit) do pcall(tt.RemoveWaypoint, tt, uid) end
end

-- the waypoint at a spot, if there is one (Optix Map clearing its marked spot)
function AR.RemoveAt(map, x, y)
	for _, p in ipairs(Points()) do
		if p.map == map and abs(p.x - x) < 0.0005 and abs(p.y - y) < 0.0005 then AR.Remove(p) return true end
	end
end

-- arrived = true moves the arrow on to the next closest waypoint; clearing one yourself doesn't
function AR.Remove(p, arrived)
	TomTomRemove(p)
	local list = Points()
	for i = #list, 1, -1 do if list[i] == p then table.remove(list, i) end end
	if AR.cur == p then
		AR.cur = nil
		if arrived then AR.PickNext()
		else
			-- cleared by hand: its mark comes off Optix Map too
			local om = rawget(_G, "OptixMap")
			if om and om.Unmark then pcall(om.Unmark) end
			AR.Show()
		end
	end
end

function AR.Clear()
	for _, p in ipairs(Points()) do TomTomRemove(p) end
	wipe(Points())
	AR.cur = nil
	local om = rawget(_G, "OptixMap")
	if om and om.Unmark then pcall(om.Unmark) end
	AR.Show()
end

-- the closest one left on this continent, else the newest
function AR.PickNext()
	local list = Points()
	if #list == 0 then AR.cur = nil; AR.Show(); return end
	local from = R.PlayerPos and R.PlayerPos()
	local best, bestD
	for _, p in ipairs(list) do
		local d = AR.Vector(p, from)
		if d and (not bestD or d < bestD) then best, bestD = p, d end
	end
	AR.cur = best or list[#list]
	MarkOnMap(AR.cur)
	AR.Show()
end

---------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------
local f

local function Lerp(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t } end
local function AngleColor(rel)
	local t = abs(rel) / pi           -- 0 ahead, 1 behind
	if t < 0.08 then return GREEN end
	if t < 0.45 then return Lerp(GREEN, GOLD, (t - 0.08) / 0.37) end
	return Lerp(GOLD, RED, min(1, (t - 0.45) / 0.4))
end

local function ETA(sec)
	if sec >= 3600 then return format("%dh %02dm", floor(sec / 3600), floor(sec % 3600 / 60)) end
	return format("%d:%02d", floor(sec / 60), floor(sec % 60))
end

local function Yards(d)
	if d >= 10000 then return format("%.1fk yd", d / 1000) end
	return format("%d yd", floor(d + 0.5))
end

local function SavePoint()
	local p, _, rp, x, y = f:GetPoint(1)
	AR.Settings().point = { p, rp, floor(x + 0.5), floor(y + 0.5) }
end

local function Menu()
	local opt = AR.Settings()
	local list = Points()
	local items = {}
	if AR.cur then items[#items + 1] = { value = "done", text = "Clear this waypoint" } end
	if #list > 1 then
		items[#items + 1] = { value = "next", text = "Point to the next closest" }
		items[#items + 1] = { value = "all", text = format("Clear all %d waypoints", #list) }
	end
	items[#items + 1] = { value = "lock", text = opt.locked and "Unlock (drag to move)" or "Lock in place" }
	items[#items + 1] = { value = "settings", text = "Settings" }
	K:OpenPopup(f, items, nil, function(v)
		if v == "done" and AR.cur then AR.Remove(AR.cur)
		elseif v == "next" then
			local cur = AR.cur
			AR.cur = nil
			-- the closest other than this one
			local from = R.PlayerPos and R.PlayerPos()
			local best, bestD
			for _, p in ipairs(list) do
				local d = AR.Vector(p, from)
				if p ~= cur and d and (not bestD or d < bestD) then best, bestD = p, d end
			end
			AR.cur = best or cur
			MarkOnMap(AR.cur)
			AR.Show()
		elseif v == "all" then AR.Clear()
		elseif v == "lock" then opt.locked = not opt.locked
		elseif v == "settings" then K:Open("questline", "arrow") end
	end)
end

local function Build()
	local opt = AR.Settings()
	f = CreateFrame("Button", "OptixArrowFrame", UIParent)
	f:SetSize(170, 104)
	local p = opt.point
	if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("TOP", UIParent, "TOP", 0, -150) end
	f:SetFrameStrata("MEDIUM")
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:RegisterForClicks("RightButtonUp")
	f:SetScript("OnDragStart", function(s) if not AR.Settings().locked then s:StartMoving() end end)
	f:SetScript("OnDragStop", function(s) s:StopMovingOrSizing(); SavePoint() end)
	f:SetScript("OnClick", function(_, b) if b == "RightButton" then Menu() end end)
	f:SetScript("OnEnter", function(s)
		local list = Points()
		GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Waypoints", 1, 1, 1)
		local from = R.PlayerPos and R.PlayerPos()
		for _, w in ipairs(list) do
			local d = AR.Vector(w, from)
			local c = w == AR.cur and GREEN or C.muted
			GameTooltip:AddDoubleLine((w.title or "Waypoint") .. "  |cff7f93b4" .. MapName(w.map) .. format(" %.1f, %.1f|r", w.x * 100, w.y * 100),
				d and Yards(d) or "", c[1], c[2], c[3], 0.6, 0.65, 0.75)
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Right-click: clear, next, lock.  Drag to move.", 0.6, 0.65, 0.75, true)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)

	f.glow = f:CreateTexture(nil, "BACKGROUND")
	f.glow:SetTexture(MEDIA .. "ArrowGlow.tga")
	f.glow:SetSize(84, 84)
	f.glow:SetPoint("TOP", 0, 6)
	f.arrow = f:CreateTexture(nil, "ARTWORK")
	f.arrow:SetTexture(MEDIA .. "Arrow.tga")
	f.arrow:SetSize(56, 56)
	f.arrow:SetPoint("TOP", 0, -8)
	f.done = f:CreateTexture(nil, "ARTWORK")
	f.done:SetTexture(MEDIA .. "Arrived.tga")
	f.done:SetSize(48, 48)
	f.done:SetPoint("CENTER", f.arrow, "CENTER")
	f.done:SetVertexColor(GREEN[1], GREEN[2], GREEN[3])
	f.done:Hide()
	f.dot = K:Icon(f, "Circle.tga", 12, C.muted)
	f.dot:SetPoint("CENTER", f.arrow, "CENTER")
	f.dot:Hide()

	f.pill = CreateFrame("Frame", nil, f)
	f.pill:SetPoint("TOP", f.arrow, "BOTTOM", 0, -4)
	f.pill:SetSize(150, 36)
	f.pill.bg = K:Round(f.pill, "BACKGROUND", "Fill12", 0.024, 0.039, 0.094, 0.72)
	f.pill.bg:SetAllPoints()
	f.pill.edge = K:Round(f.pill, "BORDER", "Edge12", C.edge[1], C.edge[2], C.edge[3], 0.16)
	f.pill.edge:SetAllPoints()
	f.title = K:Text(f.pill, "med", 12, C.text)
	f.title:SetPoint("TOP", 0, -5)
	f.title:SetJustifyH("CENTER")
	f.title:SetWordWrap(false)
	f.info = K:Text(f.pill, "body", 11, C.muted)
	f.info:SetPoint("TOP", f.title, "BOTTOM", 0, -2)
	f.info:SetJustifyH("CENTER")
	f:Hide()
end

-- how fast you're closing in, for the time left
local samples = {}
local function Rate(dist)
	local now = GetTime()
	samples[#samples + 1] = { now, dist }
	while #samples > 2 and now - samples[1][1] > 3 do table.remove(samples, 1) end
	local a = samples[1]
	local dt = now - a[1]
	if dt < 0.8 then return nil end
	local r = (a[2] - dist) / dt
	return r > 0.5 and r or nil
end

local arrivedAt
function AR.Update()
	if not f then return end
	local opt = AR.Settings()
	local p = AR.cur
	if not (opt.shown and p) then f:Hide() return end
	f:Show()
	f:SetScale(opt.scale or 1)
	f:SetAlpha(opt.alpha or 1)
	f.title:SetText(p.title or format("%s %.1f, %.1f", MapName(p.map), p.x * 100, p.y * 100))
	local dist, rel, where = AR.Vector(p)
	f.done:Hide(); f.dot:Hide(); f.arrow:Show(); f.glow:Show()
	if where == "elsewhere" then
		f.arrow:SetRotation(0)
		f.arrow:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 0.6)
		f.glow:Hide()
		f.info:SetText("In " .. MapName(p.map))
	elseif not dist then
		f.arrow:Hide(); f.glow:Hide(); f.dot:Show()
		f.info:SetText("Can't tell where you are here")
	elseif dist <= (opt.arrive or 10) then
		f.arrow:Hide(); f.glow:Hide(); f.done:Show()
		f.info:SetText("You're there")
		arrivedAt = arrivedAt or GetTime()
		f.done:SetAlpha(0.6 + 0.4 * math.sin((GetTime() - arrivedAt) * 6))
		if GetTime() - arrivedAt > 2.5 then
			arrivedAt = nil
			wipe(samples)
			AR.Remove(p, true)
			return
		end
	else
		arrivedAt = nil
		local info = Yards(dist)
		if opt.eta then
			local r = Rate(dist)
			if r then info = info .. "  ·  " .. ETA(dist / r) end
		end
		f.info:SetText(info)
		if rel then
			f.arrow:SetRotation(rel)
			f.glow:SetRotation(rel)
			local c = AngleColor(rel)
			f.arrow:SetVertexColor(c[1], c[2], c[3], 1)
			f.glow:SetVertexColor(c[1], c[2], c[3], 0.35)
		else
			f.arrow:Hide(); f.glow:Hide(); f.dot:Show()
		end
	end
	local w = max(f.title:GetStringWidth() or 0, f.info:GetStringWidth() or 0) + 26
	f.pill:SetWidth(max(110, min(260, w)))
end

function AR.Show()
	if not f then return end
	wipe(samples)
	arrivedAt = nil
	AR.Update()
end

local tick = CreateFrame("Frame")
local acc = 0
tick:SetScript("OnUpdate", function(_, el)
	acc = acc + el
	if acc < 0.04 then return end
	acc = 0
	if f and AR.cur then AR.Update() end
end)

---------------------------------------------------------------------------
-- /way
---------------------------------------------------------------------------
local zoneIndex
local function Norm(s) return (s:lower():gsub("[%s%p]", "")) end
local function ZoneByName(name)
	if not zoneIndex then
		zoneIndex = {}
		local rank = { [3] = 1, [5] = 2, [4] = 3, [6] = 4, [2] = 5 }
		for id = 1, 3000 do
			local ok, info = pcall(C_Map.GetMapInfo, id)
			if ok and info and info.name and info.name ~= "" then
				local k = Norm(info.name)
				local r = rank[info.mapType] or 9
				local had = zoneIndex[k]
				if not had or r < had.r then zoneIndex[k] = { id = id, r = r, name = info.name } end
			end
		end
	end
	local k = Norm(name)
	if zoneIndex[k] then return zoneIndex[k].id end
	-- a start of a name is enough ("elwynn")
	local best
	for key, v in pairs(zoneIndex) do
		if key:sub(1, #k) == k and (not best or v.r < best.r or (v.r == best.r and #key < #best.key)) then
			best = { id = v.id, r = v.r, key = key }
		end
	end
	return best and best.id
end

local function List()
	local list = Points()
	if #list == 0 then Print("no waypoints.") return end
	for i, p in ipairs(list) do
		print(format("  %d. %s%s  |cff7f93b4%s %.1f, %.1f|r", i, p == AR.cur and "|cff73e08c>|r " or "", p.title or "Waypoint", MapName(p.map), p.x * 100, p.y * 100))
	end
end

function AR.Way(msg)
	msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local low = msg:lower()
	if low == "" or low == "help" then
		Print("/way 45.2 33.1 Title  |  /way Elwynn Forest 42 65 Title  |  /way #1429 42 65  |  /way list  |  /way clear")
		return
	end
	if low == "clear" or low == "reset" or low == "reset all" or low == "clear all" then AR.Clear(); Print("waypoints cleared.") return end
	if low == "list" then List() return end
	-- "45.2, 33.1" and "45,33" are both two numbers
	local s = msg:gsub("(%d)%s*,%s*(%d)", "%1 %2")
	local t = {}
	for w in s:gmatch("%S+") do t[#t + 1] = w end
	local at
	for i = 1, #t - 1 do
		if tonumber(t[i]) and tonumber(t[i + 1]) then at = i break end
	end
	if not at then Print("I couldn't find the coordinates in that. /way 45 50 Title") return end
	local x, y = tonumber(t[at]), tonumber(t[at + 1])
	local zone = table.concat(t, " ", 1, at - 1)
	local title = at + 2 <= #t and table.concat(t, " ", at + 2) or nil
	local map
	if zone == "" then
		map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	elseif zone:match("^#%d+$") then
		map = tonumber(zone:sub(2))
	else
		map = ZoneByName(zone)
		if not map then Print("I don't know a zone called \"" .. zone .. "\".") return end
	end
	if not map or Secret(map) then Print("I can't tell which zone you're in here.") return end
	if x < 0 or x > 100 or y < 0 or y > 100 then Print("coordinates go from 0 to 100.") return end
	AR.Set(map, x / 100, y / 100, title, "way")
	Print(format("waypoint: %s%s %.1f, %.1f.", title and (title .. " in ") or "", MapName(map), x, y))
end

-- /way is claimed as the addon loads; whether Optix or TomTom answers it is the setting
local tomtomWay
local function WayCommand(msg)
	if not AR.Settings().takeWay and tomtomWay then return tomtomWay(msg) end
	return AR.Way(msg)
end
SLASH_OPTIXWAY1 = "/oway"
SLASH_OPTIXWAY2 = "/way"
SlashCmdList.OPTIXWAY = WayCommand

local function TakeWay()
	local tw = SlashCmdList.TOMTOM_WAY
	if tw and tw ~= WayCommand then tomtomWay = tw end
	if tw then SlashCmdList.TOMTOM_WAY = WayCommand end
	if rawget(_G, "hash_SlashCmdList") then hash_SlashCmdList["/WAY"] = WayCommand end
end

local hooked
local function TakeTomTom()
	local tt = rawget(_G, "TomTom")
	if not tt then return end
	if not hooked and type(tt.AddWaypoint) == "function" then
		hooked = true
		hooksecurefunc(tt, "AddWaypoint", function(_, map, x, y, opts)
			if not AR.Settings().takeTomTom or AR.adding then return end
			-- (TomTom restoring the waypoints it saved, at login: not something you just asked for)
			if type(opts) == "table" and opts.silent and opts.from == "Anon" then return end
			if type(map) == "number" and type(x) == "number" and type(y) == "number" then
				AR.Set(map, x, y, type(opts) == "table" and opts.title or nil, "tomtom")
			end
		end)
	end
	local arrow = rawget(_G, "TomTomCrazyArrow")
	if arrow and not arrow.optixHook then
		arrow.optixHook = true
		arrow:HookScript("OnShow", function(s) if AR.Settings().takeTomTom then s:Hide() end end)
	end
	if arrow and AR.Settings().takeTomTom then arrow:Hide() end
end
AR.TakeTomTom = TakeTomTom

local E = CreateFrame("Frame")
E:RegisterEvent("PLAYER_LOGIN")
E:RegisterEvent("ADDON_LOADED")
E:RegisterEvent("ZONE_CHANGED_NEW_AREA")
E:SetScript("OnEvent", function(_, event, arg)
	if event == "PLAYER_LOGIN" then
		local opt = AR.Settings()
		if not opt.tomtomCleaned then
			opt.tomtomCleaned = true
			local list, gone = Points(), {}
			for i = #list, 1, -1 do
				if list[i].source == "tomtom" then gone[#gone + 1] = list[i]; table.remove(list, i) end
			end
			-- (TomTom may not have its saved waypoints back yet: cleared there a little later too)
			C_Timer.After(6, function() for _, p in ipairs(gone) do TomTomRemove(p) end end)
		end
		Build()
		TakeWay()
		TakeTomTom()
		AR.PickNext()
		-- other addons may register /way after us
		C_Timer.After(2, function() TakeWay(); TakeTomTom() end)
	elseif event == "ADDON_LOADED" and arg == "TomTom" then
		C_Timer.After(0, function() TakeWay(); TakeTomTom() end)
	elseif event == "ZONE_CHANGED_NEW_AREA" then
		wipe(samples)
	end
end)
