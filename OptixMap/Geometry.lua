-- Where things are, in world yards. Optix Map works in each continent's own yards:
-- N grows to the north and W grows to the west (the same axes as UnitPosition), so the
-- game's minimap tiles, the player and every map's rectangle all line up without math
-- per zone.
local _, ns = ...
local G = {}
ns.Geo = G

G.TILE = 1600 / 3   -- yards per minimap tile

local issecret = issecretvalue or function() return false end
local function Clean(...)
	for i = 1, select("#", ...) do
		if issecret((select(i, ...))) then return false end
	end
	return true
end
G.Clean = Clean

---------------------------------------------------------------------------
-- The whole world (Blizzard's Azeroth map): its own yards, laid so that each continent sits
-- where the game draws it, at the same scale as its own yards (as near as the painting allows).
-- Going between it and a continent keeps the same spot under the cursor at the same size.
---------------------------------------------------------------------------
G.WORLD = 947
local world               -- { r = rect, conts = { { id, r, minX, maxX, minY, maxY, s }, ... } }, false if not drawn
function G.World()
	if world ~= nil then return world or nil end
	world = false
	if not (C_Map and C_Map.GetMapRectOnMap and C_Map.GetMapChildrenInfo) then return nil end
	local ok, kids = pcall(C_Map.GetMapChildrenInfo, G.WORLD, Enum.UIMapType.Continent)
	if not ok or not kids then return nil end
	local conts, ypu, ypv = {}, nil, nil
	for _, k in ipairs(kids) do
		local r = G.Rect(k.mapID)
		local okR, minX, maxX, minY, maxY = pcall(C_Map.GetMapRectOnMap, k.mapID, G.WORLD)
		if r and okR and minX and maxX and maxX > minX and maxY > minY then
			conts[#conts + 1] = { id = k.mapID, r = r, minX = minX, maxX = maxX, minY = minY, maxY = maxY }
			-- the world's size in yards, from the biggest continent's own scale
			local u, v = (r.W0 - r.W1) / (maxX - minX), (r.N0 - r.N1) / (maxY - minY)
			if not ypu or u > ypu then ypu, ypv = u, v end
		end
	end
	if #conts == 0 then return nil end
	local wr = { N0 = 0, N1 = -ypv, W0 = 0, W1 = -ypu, inst = -G.WORLD, world = true }
	for _, c in ipairs(conts) do
		-- world yards per continent yard
		c.s = ((c.maxX - c.minX) * ypu) / (c.r.W0 - c.r.W1)
	end
	world = { r = wr, conts = conts }
	return world
end

-- a continent's point (its own yards) on the world map, and back
local function ContOf(inst)
	local W = G.World()
	if not W then return nil end
	for _, c in ipairs(W.conts) do if c.r.inst == inst then return c, W end end
end
function G.ToWorld(inst, n, w)
	local c, W = ContOf(inst)
	if not c then return nil end
	local u = c.minX + (c.r.W0 - w) / (c.r.W0 - c.r.W1) * (c.maxX - c.minX)
	local v = c.minY + (c.r.N0 - n) / (c.r.N0 - c.r.N1) * (c.maxY - c.minY)
	local pn, pw = G.FromMap(W.r, u, v)
	return pn, pw, c
end
function G.FromWorld(c, pn, pw)
	local W = G.World()
	local u, v = G.ToMap(W.r, pn, pw)
	local cu, cv = (u - c.minX) / (c.maxX - c.minX), (v - c.minY) / (c.maxY - c.minY)
	return G.FromMap(c.r, cu, cv)
end
-- the continent under a point of the world map
function G.ContinentAtWorld(pn, pw)
	local W = G.World()
	if not W then return nil end
	local u, v = G.ToMap(W.r, pn, pw)
	for _, c in ipairs(W.conts) do
		if u >= c.minX and u <= c.maxX and v >= c.minY and v <= c.maxY then return c end
	end
end
function G.WorldPlace(inst) return (ContOf(inst)) end

-- a map's rectangle in world yards: N0 (north edge), W0 (west edge), N1, W1, instance
local rects = {}
function G.Rect(mapID)
	if mapID == G.WORLD then
		local W = G.World()
		return W and W.r or nil
	end
	local r = rects[mapID]
	if r ~= nil then return r or nil end
	r = false
	if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
		local ok0, i0, p0 = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(0, 0))
		local ok1, i1, p1 = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(1, 1))
		if ok0 and ok1 and p0 and p1 and i0 == i1 then
			local n0, w0 = p0:GetXY()
			local n1, w1 = p1:GetXY()
			if Clean(n0, w0, n1, w1) and n0 ~= n1 and w0 ~= w1 then
				r = { N0 = math.max(n0, n1), N1 = math.min(n0, n1), W0 = math.max(w0, w1), W1 = math.min(w0, w1), inst = i0 }
			end
		end
	end
	-- where the game won't place a map in the world itself (some zones on WoW Forever), it's
	-- worked out from where the game draws it on its continent's map
	if not r and C_Map and C_Map.GetMapRectOnMap then
		rects[mapID] = false            -- (no loop back here while the continent is looked up)
		local cont = G.ContinentOf(mapID)
		local cr = cont and cont ~= mapID and G.Rect(cont)
		if cr then
			local ok, minX, maxX, minY, maxY = pcall(C_Map.GetMapRectOnMap, mapID, cont)
			if ok and minX and maxX and maxY and maxX > minX and maxY > minY and Clean(minX, maxX, minY, maxY) then
				local n0, w0 = G.FromMap(cr, minX, minY)
				local n1, w1 = G.FromMap(cr, maxX, maxY)
				r = { N0 = math.max(n0, n1), N1 = math.min(n0, n1), W0 = math.max(w0, w1), W1 = math.min(w0, w1), inst = cr.inst, derived = true }
			end
		end
	end
	rects[mapID] = r
	return r or nil
end

-- world yards to a map's 0..1 position, and back
function G.ToMap(r, n, w) return (r.W0 - w) / (r.W0 - r.W1), (r.N0 - n) / (r.N0 - r.N1) end
function G.FromMap(r, u, v) return r.N0 - v * (r.N0 - r.N1), r.W0 - u * (r.W0 - r.W1) end

-- the continent map a map belongs to
local contOf = {}
function G.ContinentOf(mapID)
	if not mapID then return nil end
	if contOf[mapID] ~= nil then return contOf[mapID] or nil end
	local id, found = mapID, false
	for _ = 1, 8 do
		local info = C_Map.GetMapInfo(id)
		if not info then break end
		if info.mapType == Enum.UIMapType.Continent then found = id break end
		if not info.parentMapID or info.parentMapID == 0 then break end
		id = info.parentMapID
	end
	contOf[mapID] = found
	return found or nil
end

-- the player's position: north, west, instance, height. UnitPosition first; where the game
-- doesn't give it (WoW Forever outdoors), your spot on your zone's map turned into world yards.
function G.Player()
	local ok, n, w, z, inst = pcall(UnitPosition, "player")
	if ok and n and Clean(n, w, z, inst) and not (n == 0 and w == 0 and z == 0) then
		return n, w, inst, z
	end
	local id = G.PlayerMap()
	if not id then return nil end
	local okP, pos = pcall(C_Map.GetPlayerMapPosition, id, "player")
	if not okP or not pos then return nil end
	local x, y = pos:GetXY()
	if not x or not Clean(x, y) or (x == 0 and y == 0) then return nil end
	local r = G.Rect(id)
	if not r then return nil end
	n, w = G.FromMap(r, x, y)
	return n, w, r.inst, nil
end

function G.Facing()
	local f = GetPlayerFacing and GetPlayerFacing()
	if f and Clean(f) then return f end
end

function G.PlayerMap()
	local id = C_Map.GetBestMapForUnit("player")
	if id and Clean(id) then return id end
end

-- the zone at a world point of a continent, and the player-style coordinates in it
function G.ZoneAt(contID, n, w)
	local r = G.Rect(contID)
	if not r then return nil end
	local u, v = G.ToMap(r, n, w)
	if u < 0 or u > 1 or v < 0 or v > 1 then return nil end
	local ok, info = pcall(C_Map.GetMapInfoAtPosition, contID, u, v)
	if not ok or not info or info.mapID == contID then return nil end
	local zr = G.Rect(info.mapID)
	if not zr then return info end
	local zu, zv = G.ToMap(zr, n, w)
	return info, zu, zv
end

-- the zones of a continent with their rectangles, once
local zones = {}
function G.Zones(contID)
	local list = zones[contID]
	if list then return list end
	list = {}
	local ok, kids = pcall(C_Map.GetMapChildrenInfo, contID, Enum.UIMapType.Zone)
	if ok and kids then
		for _, z in ipairs(kids) do
			local r = G.Rect(z.mapID)
			if r and r.inst == (G.Rect(contID) or {}).inst then
				local lo, hi
				if C_Map.GetMapLevels then
					local okL, a, b = pcall(C_Map.GetMapLevels, z.mapID)
					if okL and a and a > 0 then lo, hi = a, b end
				end
				list[#list + 1] = { id = z.mapID, name = z.name, r = r, lo = lo, hi = hi }
			end
		end
	end
	-- an island that's a zone in its own right, with no continent over it (Zephras Isle): it's
	-- its own only zone, so its quests, their areas and its name still show
	if #list == 0 then
		local okI, info = pcall(C_Map.GetMapInfo, contID)
		local r = G.Rect(contID)
		if okI and info and info.mapType == Enum.UIMapType.Zone and r then
			list[1] = { id = contID, name = info.name, r = r }
		end
	end
	zones[contID] = list
	return list
end
