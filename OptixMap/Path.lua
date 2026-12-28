-- Optix Map: the safest way to the marked spot, drawn on the map and the minimap.
-- The route is found on a grid between you and the spot (A*), where every square costs more for
-- steep ground (cliffs and mountains, from the game's own terrain heights), deep water or lava,
-- and hostile mobs (from Questie's spawn data, with a wider and costlier berth the higher their
-- level is above yours). It's worked out a little each frame, and again whenever you leave it.
local _, ns = ...
local G = ns.Geo
local view = ns.view
local floor, max, min, sqrt, abs = math.floor, math.max, math.min, math.sqrt, math.abs

local Path = {}
ns.Path = Path

local TILE = 1600 / 3
local CHUNK = TILE / 16
local LINE_COLOR = { 0.35, 0.78, 1 }

---------------------------------------------------------------------------
-- Ground: one character per 33-yard chunk (Data/Terrain.lua)
---------------------------------------------------------------------------
local DEC = {}
do
	local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, 64 do DEC[B64:byte(i)] = i - 1 end
end

-- steepness 0-15 and water 0-3 at a world point, or nil off the map's land
local function Ground(T, n, w)
	local fx, fy = 32 - w / TILE, 32 - n / TILE
	local tx, ty = floor(fx), floor(fy)
	local s = T[tx * 64 + ty]
	if s == nil then return nil end
	if s == true then return 0, 0 end
	local ix, iy = floor((fx - tx) * 16), floor((fy - ty) * 16)
	local b = DEC[s:byte(iy * 16 + ix + 1)] or 0
	return floor(b / 4), b % 4
end

-- is there road within the square of side 2 * half around a point? (roads: 4 x 4 cells per chunk)
local SUB = CHUNK / 4
local function Road(R, n, w, half)
	if not R then return false end
	local k = max(1, floor(half / SUB))
	local step = (2 * half) / (2 * k)
	for a = -k, k do
		for b = -k, k do
			local pn, pw = n + a * step, w + b * step
			local fx, fy = 32 - pw / TILE, 32 - pn / TILE
			local tx, ty = floor(fx), floor(fy)
			local s = R[tx * 64 + ty]
			if s then
				local cx, cy = (fx - tx) * 16, (fy - ty) * 16
				local ix, iy = floor(cx), floor(cy)
				local o = (iy * 16 + ix) * 3
				local v = DEC[s:byte(o + 1)] * 4096 + DEC[s:byte(o + 2)] * 64 + DEC[s:byte(o + 3)]
				if v > 0 then
					local q = floor((cy - iy) * 4) * 4 + floor((cx - ix) * 4)
					if floor(v / 2 ^ q) % 2 == 1 then return true end
				end
			end
		end
	end
	return false
end
Path.Road = Road

local ROAD_COST = 0.3
local function GroundCost(T, R, n, w, half)
	local steep, water = Ground(T, n, w)
	if not steep then return 40 end                       -- open sea past the land
	if Road(R, n, w, half) then return ROAD_COST end      -- roads go where you can walk
	local c = 1 + steep * steep * 0.6                     -- 2: +2.4, 4: +9.6, 6: +21.6, 9: +48.6
	if water == 3 then c = c + 22 elseif water == 2 then c = c + 9 elseif water == 1 then c = c + 2 end
	return c
end
Path.Ground = Ground

---------------------------------------------------------------------------
-- Hostile mobs: NPCs indexed by zone once, then each zone's spawns as they're needed
---------------------------------------------------------------------------
local lib, ZoneDB
local function DB()
	if lib then return lib end
	if GetLibQuestieDB then
		local ok, l = pcall(GetLibQuestieDB, 6, "OptixMap")
		if ok and l and l.Npc then lib = l end
	end
	if not ZoneDB and QuestieLoader then
		local ok, z = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")
		if ok then ZoneDB = z end
	end
	return lib
end

local byUi                 -- [uiMapID] = { npc ids hostile to you }
local indexState           -- nil, "building", "done"
local zoneMobs = {}        -- [uiMapID] = { n, w, level, ... } (elites count 3 levels higher)

local function UiOf(area)
	if not (ZoneDB and ZoneDB.GetUiMapIdByAreaId) then return nil end
	local ok, ui = pcall(ZoneDB.GetUiMapIdByAreaId, ZoneDB, area)
	return ok and ui or nil
end

local function BuildIndex()
	local L = DB()
	if not (L and L.Npc and L.Npc.GetAllIds and ZoneDB) then return end
	local me = (UnitFactionGroup("player") or ""):sub(1, 1)
	local Npc = L.Npc
	local areaUi, idx, n = {}, {}, 0
	for _, id in ipairs(Npc.GetAllIds()) do
		local f = Npc.friendlyToFaction(id)
		if not (f and me ~= "" and f:find(me, 1, true)) then
			local area = Npc.zoneID(id)
			if area and area > 0 then
				local ui = areaUi[area]
				if ui == nil then ui = UiOf(area) or false areaUi[area] = ui end
				if ui then
					local t = idx[ui]
					if not t then t = {} idx[ui] = t end
					t[#t + 1] = id
				end
			end
		end
		n = n + 1
		if n % 400 == 0 then coroutine.yield() end
	end
	byUi = idx
end

local function LoadZone(ui)
	local cached = zoneMobs[ui]
	if cached then return cached end
	local out = {}
	local Npc = lib.Npc
	local rects = {}
	for k, id in ipairs(byUi[ui] or {}) do
		local lvl = Npc.maxLevel(id) or Npc.minLevel(id)
		local spawns = Npc.spawns(id)
		if lvl and lvl > 0 and spawns then
			local rank = Npc.rank(id) or 0
			if rank == 1 or rank == 2 then lvl = lvl + 3 elseif rank == 3 then lvl = lvl + 10 end
			for area, pts in pairs(spawns) do
				local r = rects[area]
				if r == nil then
					local u = UiOf(area)
					r = u and G.Rect(u) or false
					rects[area] = r
				end
				if r then
					for _, xy in ipairs(pts) do
						if xy[1] and xy[1] >= 0 then
							local mn, mw = G.FromMap(r, xy[1] / 100, xy[2] / 100)
							out[#out + 1] = mn out[#out + 1] = mw out[#out + 1] = lvl
						end
					end
				end
			end
		end
		if k % 60 == 0 then coroutine.yield() end
	end
	zoneMobs[ui] = out
	return out
end

-- the highest level that shows grey to you (those don't attack)
local function GreyLevel(L)
	if L <= 5 then return 0 end
	if L <= 39 then return L - floor(L / 10) - 5 end
	if L <= 59 then return L - floor(L / 5) - 1 end
	return L - 9
end

---------------------------------------------------------------------------
-- The search
---------------------------------------------------------------------------
local plan = {}            -- the route being shown: { inst, points = { n, w, ... }, key }
local job                  -- the search under way
Path.plan = plan

local function Heap()
	local h, pri = {}, {}
	local size = 0
	local H = {}
	function H.push(i, p)
		size = size + 1
		local k = size
		h[k], pri[k] = i, p
		while k > 1 do
			local q = floor(k / 2)
			if pri[q] <= pri[k] then break end
			h[q], h[k] = h[k], h[q] pri[q], pri[k] = pri[k], pri[q]
			k = q
		end
	end
	function H.pop()
		if size == 0 then return nil end
		local top = h[1]
		h[1], pri[1] = h[size], pri[size]
		h[size], pri[size] = nil, nil
		size = size - 1
		local k = 1
		while true do
			local l, r, s = k * 2, k * 2 + 1, k
			if l <= size and pri[l] < pri[s] then s = l end
			if r <= size and pri[r] < pri[s] then s = r end
			if s == k then break end
			h[s], h[k] = h[k], h[s] pri[s], pri[k] = pri[k], pri[s]
			k = s
		end
		return top
	end
	function H.size() return size end
	return H
end

local function Search(inst, cont, n0, w0, n1, w1, level)
	local T = ns.Terrain and ns.Terrain[inst]
	if not T then return nil end
	local R = ns.Roads and ns.Roads[inst]
	local dist = sqrt((n1 - n0) ^ 2 + (w1 - w0) ^ 2)
	local cs = max(10, min(70, dist / 110))
	local margin = max(250, dist * 0.3)
	local top, bot = max(n0, n1) + margin, min(n0, n1) - margin
	local west, east = max(w0, w1) + margin, min(w0, w1) - margin
	local cols, rows = floor((west - east) / cs) + 1, floor((top - bot) / cs) + 1
	while cols * rows > 36000 do
		cs = cs * 1.2
		cols, rows = floor((west - east) / cs) + 1, floor((top - bot) / cs) + 1
	end
	local function Center(i)
		local c, r = (i - 1) % cols, floor((i - 1) / cols)
		return top - (r + 0.5) * cs, west - (c + 0.5) * cs
	end
	local function Index(n, w)
		local c = min(cols - 1, max(0, floor((west - w) / cs)))
		local r = min(rows - 1, max(0, floor((top - n) / cs)))
		return r * cols + c + 1
	end

	-- ground
	local cost = {}
	for i = 1, cols * rows do
		local n, w = Center(i)
		cost[i] = GroundCost(T, R, n, w, cs / 2)
		if i % 1500 == 0 then coroutine.yield() end
	end

	-- mobs, from every zone the box touches
	local mobs = 0
	if indexState == "done" and byUi then
		local grey = GreyLevel(level)
		for _, z in ipairs(G.Zones(cont)) do
			local r = z.r
			local zt, zb = max(r.N0, r.N1), min(r.N0, r.N1)
			local zw, ze = max(r.W0, r.W1), min(r.W0, r.W1)
			if zt >= bot and zb <= top and zw >= east and ze <= west and byUi[z.id] then
				local list = LoadZone(z.id)
				for k = 1, #list, 3 do
					local mn, mw, lvl = list[k], list[k + 1], list[k + 2]
					if lvl > grey and mn <= top and mn >= bot and mw <= west and mw >= east then
						local diff = lvl - level
						local rad = min(45, max(10, 20 + diff * 1.5))
						local wgt = diff >= 3 and 30 or (diff >= -2 and 10 or 4)
						local reach = floor(rad / cs) + 1
						local ci, ri = floor((west - mw) / cs), floor((top - mn) / cs)
						for dr = -reach, reach do
							local rr = ri + dr
							if rr >= 0 and rr < rows then
								for dc = -reach, reach do
									local cc = ci + dc
									if cc >= 0 and cc < cols then
										local cn, cw = top - (rr + 0.5) * cs, west - (cc + 0.5) * cs
										local d = sqrt((cn - mn) ^ 2 + (cw - mw) ^ 2)
										if d < rad then
											local i = rr * cols + cc + 1
											cost[i] = cost[i] + wgt * (1.3 - d / rad)
										end
									end
								end
							end
						end
						mobs = mobs + 1
						if mobs % 200 == 0 then coroutine.yield() end
					end
				end
			end
		end
	end

	-- A*, eight ways
	local start, goal = Index(n0, w0), Index(n1, w1)
	cost[start], cost[goal] = min(cost[start], 1), min(cost[goal], 1)
	local g, from, shut = { [start] = 0 }, {}, {}
	local open = Heap()
	local gn, gw = Center(goal)
	local function H(i)
		local n, w = Center(i)
		return sqrt((n - gn) ^ 2 + (w - gw) ^ 2) / cs * ROAD_COST
	end
	open.push(start, H(start))
	local steps = 0
	local D = { { -1, 0, 1 }, { 1, 0, 1 }, { 0, -1, 1 }, { 0, 1, 1 }, { -1, -1, 1.4142 }, { -1, 1, 1.4142 }, { 1, -1, 1.4142 }, { 1, 1, 1.4142 } }
	local found = false
	while open.size() > 0 do
		local cur = open.pop()
		if cur == goal then found = true break end
		if not shut[cur] then
			shut[cur] = true
			local c, r = (cur - 1) % cols, floor((cur - 1) / cols)
			for _, d in ipairs(D) do
				local cc, rr = c + d[1], r + d[2]
				if cc >= 0 and cc < cols and rr >= 0 and rr < rows then
					local nb = rr * cols + cc + 1
					if not shut[nb] then
						local ng = g[cur] + d[3] * (cost[cur] + cost[nb]) / 2
						if not g[nb] or ng < g[nb] then
							g[nb], from[nb] = ng, cur
							open.push(nb, ng + H(nb))
						end
					end
				end
			end
			steps = steps + 1
			if steps % 1200 == 0 then coroutine.yield() end
		end
	end
	if not found then return nil end

	-- back from the spot, then straightened wherever a straight line is just as safe
	local cells = {}
	local i = goal
	while i do cells[#cells + 1] = i i = from[i] end
	local rev = {}
	for k = #cells, 1, -1 do rev[#rev + 1] = cells[k] end
	-- a straight line from a to b may replace the route between them only if it crosses nothing
	-- worse than the route itself did (so it never cuts off a road or across a hill)
	local function Clear(a, b, worst)
		local an, aw = Center(a)
		local bn, bw = Center(b)
		local len = sqrt((bn - an) ^ 2 + (bw - aw) ^ 2)
		local steps2 = max(1, floor(len / (cs * 0.5)))
		for s = 0, steps2 do
			local t = s / steps2
			if cost[Index(an + (bn - an) * t, aw + (bw - aw) * t)] > worst + 0.01 then return false end
		end
		return true
	end
	local worstTo = {}                    -- worst ground on the route from k up to each j
	local pts = { n0, w0 }
	local k = 1
	while k < #rev do
		local worst = cost[rev[k]]
		for q = k, #rev do
			if cost[rev[q]] > worst then worst = cost[rev[q]] end
			worstTo[q] = worst
		end
		local j = #rev
		while j > k + 1 and not Clear(rev[k], rev[j], worstTo[j]) do j = j - 1 end
		local n, w = Center(rev[j])
		if j == #rev then n, w = n1, w1 end
		pts[#pts + 1] = n pts[#pts + 1] = w
		k = j
		if k % 20 == 0 then coroutine.yield() end
	end
	local yards = 0
	for q = 3, #pts, 2 do yards = yards + sqrt((pts[q] - pts[q - 2]) ^ 2 + (pts[q + 1] - pts[q - 1]) ^ 2) end
	return pts, yards, mobs
end

---------------------------------------------------------------------------
-- When to search again
---------------------------------------------------------------------------
local function Target()
	local m = ns.db and ns.db.mark
	if not m then return nil end
	local r = G.Rect(m.map)
	if not r then return nil end
	local n, w = G.FromMap(r, m.x, m.y)
	return n, w, r.inst, m
end

-- how far you are from the drawn route
local function OffRoute(pn, pw)
	local p = plan.points
	if not p or #p < 4 then return 1e9 end
	local best = 1e9
	for k = 1, #p - 3, 2 do
		local an, aw, bn, bw = p[k], p[k + 1], p[k + 2], p[k + 3]
		local dn, dw = bn - an, bw - aw
		local L2 = dn * dn + dw * dw
		local t = L2 > 0 and max(0, min(1, ((pn - an) * dn + (pw - aw) * dw) / L2)) or 0
		local d = sqrt((pn - an - t * dn) ^ 2 + (pw - aw - t * dw) ^ 2)
		if d < best then best = d end
	end
	return best
end

local function Enabled()
	return ns.db and ns.db.show.path ~= false and ns.db.mark ~= nil
end

local function StartIndex()
	if indexState or not DB() or not ZoneDB then return end
	indexState = "building"
	local co = coroutine.create(BuildIndex)
	local ticker
	ticker = C_Timer.NewTicker(0, function()
		local ok, err = coroutine.resume(co)
		if not ok or coroutine.status(co) == "dead" then
			ticker:Cancel()
			indexState = "done"
			if not ok and ns.debug then ns.Print("path mobs: " .. tostring(err)) end
			plan.key = nil              -- search again, now with the mobs
		end
	end)
end

local function Tick()
	if not Enabled() then
		if plan.points then wipe(plan) end
		job = nil
		return
	end
	StartIndex()
	local tn, tw, tinst, m = Target()
	local pn, pw, pinst = G.Player()
	if not (tn and pn) or pinst ~= tinst then
		if plan.points then wipe(plan) end
		plan.why = (tn and pn and pinst ~= tinst) and "other" or nil
		return
	end
	local here = sqrt((tn - pn) ^ 2 + (tw - pw) ^ 2)
	if here < 25 then
		if plan.points then wipe(plan) end
		plan.arrived = true
		return
	end
	local key = string.format("%s:%.4f:%.4f:%d", m.map, m.x, m.y, UnitLevel("player") or 0)
	if job then
		local ok, pts, yards, mobs = coroutine.resume(job.co)
		if not ok then
			if ns.debug then ns.Print("path: " .. tostring(pts)) end
			job = nil
		elseif coroutine.status(job.co) == "dead" then
			wipe(plan)
			plan.key, plan.inst, plan.points, plan.yards, plan.mobs = job.key, tinst, pts, yards, mobs
			plan.fromN, plan.fromW = job.n, job.w
			plan.failed = pts == nil
			job = nil
			Path.changed = true
		end
		return
	end
	if plan.key ~= key or (not plan.failed and OffRoute(pn, pw) > 60) then
		local level = UnitLevel("player") or 1
		local cont = G.ContinentOf(m.map) or m.map
		job = { key = key, n = pn, w = pw,
			co = coroutine.create(function() return Search(tinst, cont, pn, pw, tn, tw, level) end) }
	end
end

local ticker = CreateFrame("Frame")
local acc = 0
ticker:SetScript("OnUpdate", function(_, el)
	if job then Tick() return end
	acc = acc + el
	if acc >= 0.5 then acc = 0 Tick() end
end)

Path._Search = Search
Path._BuildIndex = function() indexState = "building" BuildIndex() indexState = "done" end

function Path.Status()
	if not Enabled() then return nil end
	if plan.points then
		return string.format("Safest path: about %d yards", floor((plan.yards or 0) + 0.5))
	end
	if job then return "Finding the safest path..." end
	if plan.why == "other" then return "No path: it's on another continent" end
	if plan.failed then return "No safe path found" end
end

---------------------------------------------------------------------------
-- On the map: a dashed line from you along the route
---------------------------------------------------------------------------
local layer = CreateFrame("Frame", nil, ns.canvas)
layer:SetAllPoints()
layer:SetFrameLevel(ns.canvas:GetFrameLevel() + 30)
local dashes, dused = {}, 0
local MAX_DASH = 900

local function Dash(x0, y0, x1, y1, thick, r, g, b, a)
	if dused >= MAX_DASH then return end
	dused = dused + 1
	local l = dashes[dused]
	if not l then
		l = layer:CreateLine(nil, "ARTWORK")
		dashes[dused] = l
	end
	l:SetThickness(thick)
	l:SetColorTexture(r, g, b, a)
	l:SetStartPoint("CENTER", ns.canvas, x0, y0)
	l:SetEndPoint("CENTER", ns.canvas, x1, y1)
	l:Show()
end

-- the route from where you are now: your spot, then the rest of it past the nearest point
local function Route(pn, pw)
	local p = plan.points
	if not p then return nil end
	-- the leg of the route nearest you; the line picks up at its far end
	local best, bk = 1e18, #p - 1
	for k = 1, #p - 3, 2 do
		local an, aw, bn, bw = p[k], p[k + 1], p[k + 2], p[k + 3]
		local dn, dw = bn - an, bw - aw
		local L2 = dn * dn + dw * dw
		local t = L2 > 0 and max(0, min(1, ((pn - an) * dn + (pw - aw) * dw) / L2)) or 0
		local d = (pn - an - t * dn) ^ 2 + (pw - aw - t * dw) ^ 2
		if d < best then best, bk = d, k + 2 end
	end
	local out = { pn, pw }
	for k = bk, #p - 1, 2 do out[#out + 1] = p[k] out[#out + 1] = p[k + 1] end
	return out
end
Path.Route = Route

local lastSig
local function DrawMap()
	if not (ns.frame:IsShown() and plan.points) or view.dungeon or view.inst ~= plan.inst then
		if dused > 0 then for i = 1, dused do dashes[i]:Hide() end dused = 0 end
		lastSig = nil
		return
	end
	local pn, pw = G.Player()
	if not pn then return end
	local sig = string.format("%.1f:%.1f:%.4f:%.0f:%.0f:%s", view.n, view.w, view.ppy, pn, pw, tostring(plan.points))
	if sig == lastSig then return end
	lastSig = sig
	for i = 1, dused do dashes[i]:Hide() end
	dused = 0
	local route = Route(pn, pw)
	local ppy = view.ppy
	local cw, ch = ns.canvas:GetSize()
	local hw, hh = (cw or 800) / 2 + 20, (ch or 600) / 2 + 20
	local DASH, GAP = 10, 7
	local carry = 0
	for k = 1, #route - 3, 2 do
		local x0, y0 = (view.w - route[k + 1]) * ppy, (route[k] - view.n) * ppy
		local x1, y1 = (view.w - route[k + 3]) * ppy, (route[k + 2] - view.n) * ppy
		local len = sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
		if len > 0 then
			local ux, uy = (x1 - x0) / len, (y1 - y0) / len
			local t = -carry
			while t < len do
				local a, b = max(0, t), min(len, t + DASH)
				if b > a then
					local ax, ay, bx, by = x0 + ux * a, y0 + uy * a, x0 + ux * b, y0 + uy * b
					if not ((ax < -hw and bx < -hw) or (ax > hw and bx > hw) or (ay < -hh and by < -hh) or (ay > hh and by > hh)) then
						Dash(ax, ay, bx, by, 6, 0, 0, 0, 0.55)
						Dash(ax, ay, bx, by, 3.5, LINE_COLOR[1], LINE_COLOR[2], LINE_COLOR[3], 1)
					end
				end
				t = t + DASH + GAP
			end
			carry = t - len
		end
	end
end

local macc = 0
layer:SetScript("OnUpdate", function(_, el)
	macc = macc + el
	if macc < 0.05 then return end
	macc = 0
	DrawMap()
end)

---------------------------------------------------------------------------
-- On the minimap: dots along the route, north up (as the game shows it unless you rotate it)
---------------------------------------------------------------------------
local OUT = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local IN = { [0] = 300, 240, 180, 120, 80, 50 }
local mini, mdots, mused

local function MiniDot(i)
	local d = mdots[i]
	if d then return d end
	d = mini:CreateTexture(nil, "OVERLAY")
	d:SetTexture("Interface\\AddOns\\OptixMap\\Media\\Dot")
	d:SetSize(6, 6)
	d:SetVertexColor(LINE_COLOR[1], LINE_COLOR[2], LINE_COLOR[3], 1)
	mdots[i] = d
	return d
end

local function DrawMini()
	if not mini then return end
	for i = 1, mused do mdots[i]:Hide() end
	mused = 0
	if not (plan.points and ns.db.show.pathMini ~= false) then return end
	local pn, pw, pinst = G.Player()
	if not pn or pinst ~= plan.inst then return end
	local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
	local facing = rotate and G.Facing() or nil
	if rotate and not facing then return end
	local zoom = Minimap:GetZoom() or 0
	local indoors = IsIndoors and IsIndoors()
	local yards = ((indoors and IN or OUT)[zoom] or 466.67)
	local size = Minimap:GetWidth() or 140
	local ppy = size / yards
	local R = size / 2 - 4
	local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
	local cosf, sinf = 1, 0
	if facing then cosf, sinf = math.cos(facing), math.sin(facing) end
	local route = Route(pn, pw)
	local STEP = 9
	for k = 1, #route - 3, 2 do
		local x0, y0 = (pw - route[k + 1]) * ppy, (route[k] - pn) * ppy
		local x1, y1 = (pw - route[k + 3]) * ppy, (route[k + 2] - pn) * ppy
		local len = sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
		local count = floor(len / STEP)
		for s = (k == 1) and 2 or 0, count do
			local t = count > 0 and s / count or 0
			local x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
			if facing then x, y = x * cosf - y * sinf, x * sinf + y * cosf end
			local inside = square and (abs(x) <= R and abs(y) <= R) or (x * x + y * y <= R * R)
			if inside then
				mused = mused + 1
				local d = MiniDot(mused)
				d:ClearAllPoints()
				d:SetPoint("CENTER", Minimap, "CENTER", x, y)
				d:Show()
			end
			if mused >= 200 then return end
		end
	end
end

local function MakeMini()
	if mini or not Minimap then return end
	mini = CreateFrame("Frame", nil, Minimap)
	mini:SetAllPoints()
	mini:SetFrameLevel(Minimap:GetFrameLevel() + 5)
	mdots, mused = {}, 0
	local acc2 = 0
	mini:SetScript("OnUpdate", function(_, el)
		acc2 = acc2 + el
		if acc2 < 0.1 then return end
		acc2 = 0
		DrawMini()
	end)
end
local mk = CreateFrame("Frame")
mk:RegisterEvent("PLAYER_LOGIN")
mk:SetScript("OnEvent", MakeMini)
if IsLoggedIn and IsLoggedIn() then MakeMini() end
