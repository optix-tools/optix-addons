-- Optix Questline: "What next?" planner
-- Builds a list of jobs (pick up a quest, do its objectives, turn it in),
-- places each one on the map, filters them by your settings, and orders them
-- into a route that earns the most XP for the least running around.
local ADDON, QL = ...
local D, S = QL.Data, QL.STATUS
local R = {}
QL.Route = R

local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt
local M = D.M
local Q = D.Q

R.defaults = {
	sort = "ROUTE",      -- ROUTE, XP, DISTANCE, LEVEL
	maxAbove = 2,        -- highest quest level = your level + this
	skipElite = true,    -- quests marked + (group quests)
	skipDungeon = true,  -- dungeon and raid quests
	hideGrey = true,     -- quests too low to be worth much XP
	scope = "CONTINENT", -- ZONE or CONTINENT
	steps = 20,          -- route length
}

function R.Settings()
	OptixQuestlineDB = OptixQuestlineDB or {}
	local db = OptixQuestlineDB
	db.plan = db.plan or {}
	for k, v in pairs(R.defaults) do if db.plan[k] == nil then db.plan[k] = v end end
	return db.plan
end

---------------------------------------------------------------------------
-- Quest facts used by the planner
---------------------------------------------------------------------------
function D.IsElite(id)
	if not (M.DB and M.DB.IsGroupQuest) then return false end
	local ok, v = pcall(M.DB.IsGroupQuest, id)
	return ok and v and true or false
end

local function IsInstanceQuest(id)
	for _, fn in ipairs({ "IsDungeonQuest", "IsRaidQuest" }) do
		if M.DB and M.DB[fn] then
			local ok, v = pcall(M.DB[fn], id)
			if ok and v then return true end
		end
	end
	return false
end

-- level text the way the quest log writes it: "39+" for elite quests
function D.LevelText(id)
	local ql = D.Levels(id)
	return tostring(ql) .. (D.IsElite(id) and "+" or "")
end

function D.IsComplete(id)
	if C_QuestLog and C_QuestLog.IsComplete then
		local ok, v = pcall(C_QuestLog.IsComplete, id)
		if ok then return v and true or false end
	end
	if IsQuestComplete then
		local ok, v = pcall(IsQuestComplete, id)
		if ok then return v and true or false end
	end
	return false
end

local function GreyCutoff(level)
	if UnitQuestTrivialLevelRange then
		local ok, range = pcall(UnitQuestTrivialLevelRange, "player")
		if ok and type(range) == "number" then return level - range end
	end
	-- classic rule of thumb
	if level <= 5 then return 0 elseif level <= 39 then return level - 5 - floor(level / 10) end
	return level - 1 - floor(level / 5)
end

---------------------------------------------------------------------------
-- Positions: everything is converted to world coordinates (yards) so
-- distances work across zone borders on the same continent
---------------------------------------------------------------------------
local mapOfZone = {}

local function UiMap(areaId)
	if mapOfZone[areaId] ~= nil then return mapOfZone[areaId] or nil end
	local m
	if M.Zone and M.Zone.GetUiMapIdByAreaId then
		local ok, v = pcall(M.Zone.GetUiMapIdByAreaId, M.Zone, areaId)
		if ok then m = v end
	end
	mapOfZone[areaId] = m or false
	return m
end

-- spawn points never move, so their world positions are worked out once
local worldCache = {}
local RawWorld
local function World(uiMap, x, y)
	local key = uiMap and (uiMap * 1e8 + floor(x * 1e4) * 1e4 + floor(y * 1e4))
	if not key then return nil end
	local hit = worldCache[key]
	if hit then if hit[1] then return hit[1], hit[2], hit[3] end return nil end
	local cont, wx, wy = RawWorld(uiMap, x, y)
	worldCache[key] = { cont, wx, wy }
	return cont, wx, wy
end

function RawWorld(uiMap, x, y)
	if not (uiMap and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
	local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, uiMap, CreateVector2D(x, y))
	if not ok or not cont or not pos then return nil end
	local wx, wy = pos:GetXY()
	if type(wx) ~= "number" or D.Secret(wx) then return nil end
	return cont, wx, wy
end

R.RawWorld = RawWorld

function D.Secret(v) return issecretvalue and issecretvalue(v) == true end

function R.PlayerPos()
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
	local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
	if not ok or not map or D.Secret(map) then return nil end
	local ok2, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
	if not ok2 or not pos then return nil end
	local x, y = pos:GetXY()
	if type(x) ~= "number" or D.Secret(x) then return nil end
	local cont, wx, wy = RawWorld(map, x, y)
	if not cont then return nil end
	return { cont = cont, x = wx, y = wy, map = map }
end

-- nearest spawn point of a spawn list {[zoneId] = {{x, y}, ...}}
local function NearestSpawn(spawns, from)
	if type(spawns) ~= "table" then return nil end
	local best, bestD
	for zone, list in pairs(spawns) do
		local m = UiMap(zone)
		if m and type(list) == "table" then
			for i = 1, min(#list, 25) do
				local p = list[i]
				if type(p) == "table" and type(p[1]) == "number" and p[1] >= 0 then
					local cont, wx, wy = World(m, p[1] / 100, p[2] / 100)
					if cont then
						local d
						if from and from.cont == cont then d = sqrt((wx - from.x) ^ 2 + (wy - from.y) ^ 2) end
						if not best or (d and (not bestD or d < bestD)) then
							best = { cont = cont, x = wx, y = wy, zone = zone, mx = p[1], my = p[2], map = m }
							bestD = d
						end
					end
				end
			end
		end
	end
	return best
end

local function Spawns(kind, id)
	if not M.DB then return nil end
	local fn = kind == "npc" and M.DB.QueryNPCSingle or M.DB.QueryObjectSingle
	if not fn then return nil end
	local ok, v = pcall(fn, id, "spawns")
	if ok then return v end
end

-- where to go for each step of a quest
local function NearestOf(list, kind, from, best)
	for _, id in ipairs(list or {}) do
		local p = NearestSpawn(Spawns(kind, id), from)
		if p and (not best or (from and p.cont == from.cont and
			sqrt((p.x - from.x) ^ 2 + (p.y - from.y) ^ 2) < sqrt((best.x - from.x) ^ 2 + (best.y - from.y) ^ 2))) then
			best = p
		end
	end
	return best
end

function R.StartSpot(id, from)
	local by = Q(id, "startedBy")
	if type(by) ~= "table" then return nil end
	local p = NearestOf(by[1], "npc", from)
	return NearestOf(by[2], "obj", from, p)
end

function R.EndSpot(id, from)
	local by = Q(id, "finishedBy")
	if type(by) ~= "table" then return nil end
	local p = NearestOf(by[1], "npc", from)
	return NearestOf(by[2], "obj", from, p)
end

function R.ObjectiveSpot(id, from)
	local o = Q(id, "objectives")
	if type(o) ~= "table" then return nil end
	local p
	-- creatures to kill
	for _, c in ipairs(o[1] or {}) do p = NearestOf({ c[1] }, "npc", from, p) end
	-- objects to use
	for _, c in ipairs(o[2] or {}) do p = NearestOf({ c[1] }, "obj", from, p) end
	-- items to collect: whoever drops them
	if M.DB and M.DB.QueryItemSingle then
		for _, c in ipairs(o[3] or {}) do
			local okN, npcs = pcall(M.DB.QueryItemSingle, c[1], "npcDrops")
			local okO, objs = pcall(M.DB.QueryItemSingle, c[1], "objectDrops")
			if okN then p = NearestOf(npcs, "npc", from, p) end
			if okO then p = NearestOf(objs, "obj", from, p) end
		end
	end
	-- nothing to kill or collect (talk-to and delivery quests): go to the turn-in
	return p
end

---------------------------------------------------------------------------
-- Jobs
---------------------------------------------------------------------------
R.ACTION = { PICKUP = "Pick up", DO = "Do", TURNIN = "Turn in", ALONG = "Along" }

---------------------------------------------------------------------------
-- Quests done "along the way" (in parallel), and stops skipped for now
---------------------------------------------------------------------------
-- Some quests (kill any beast, collect drops from all over a zone) aren't a
-- place to go; you finish them while you do everything else. Those leave the
-- route after you pick them up and come back as a turn-in once complete.
local function CharKey()
	local n = UnitName and UnitName("player") or "player"
	local r = GetRealmName and GetRealmName() or ""
	return tostring(n) .. "-" .. tostring(r)
end

local function ParallelSet()
	OptixQuestlineDB = OptixQuestlineDB or {}
	local db = OptixQuestlineDB
	db.parallel = db.parallel or {}
	local k = CharKey()
	db.parallel[k] = db.parallel[k] or {}
	return db.parallel[k]
end

-- how many different mobs can complete a quest's objectives
local roamCache = {}
local ROAM_MOBS = 10
function R.RoamCount(id)
	if roamCache[id] then return roamCache[id] end
	local seen, n = {}, 0
	local function add(list)
		for _, npc in ipairs(list or {}) do
			if not seen[npc] then seen[npc] = true; n = n + 1 end
		end
	end
	local o = Q(id, "objectives")
	if type(o) == "table" then
		for _, c in ipairs(o[1] or {}) do add({ c[1] }) end
		if M.DB and M.DB.QueryItemSingle then
			for _, c in ipairs(o[3] or {}) do
				local ok, npcs = pcall(M.DB.QueryItemSingle, c[1], "npcDrops")
				if ok and type(npcs) == "table" then add(npcs) end
			end
		end
	end
	roamCache[id] = n
	return n
end

-- true when you marked it, or when so many kinds of mobs count that there's
-- no single place to go (unless you put it back in the route).
-- Second return: true when that was decided automatically.
function D.IsParallel(id)
	local v = ParallelSet()[id]
	if v ~= nil then return v, false end
	if R.RoamCount(id) >= ROAM_MOBS then return true, true end
	return false, false
end

function R.SetParallel(id, on)
	ParallelSet()[id] = on and true or false
end

R.snoozed = {}
function R.Snooze(id) R.snoozed[id] = true end
function R.Unsnooze()
	local n = 0
	for _ in pairs(R.snoozed) do n = n + 1 end
	R.snoozed = {}
	return n
end

-- objective progress lines ("Ironjaw Basilisk guts: 4/10"), when the game shares them
function R.Progress(id)
	if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
	local ok, objs = pcall(C_QuestLog.GetQuestObjectives, id)
	if not ok or type(objs) ~= "table" then return nil end
	local out = {}
	for _, o in ipairs(objs) do
		if type(o) == "table" and type(o.text) == "string" then out[#out + 1] = { text = o.text, done = o.finished and true or false } end
	end
	return #out > 0 and out or nil
end

local function Dist(a, b)
	if not (a and b) or a.cont ~= b.cont then return nil end
	return sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end
R.Dist = Dist

-- every job you could do right now, after your filters
function R:Jobs(from)
	local opt = R.Settings()
	local lvl = D.PlayerLevel()
	local cap = lvl + (opt.maxAbove or 2)
	local grey = GreyCutoff(lvl)
	local here = QL.CurrentZone and QL:CurrentZone()
	local jobs, along = {}, {}
	local skipped = { elite = 0, level = 0, dungeon = 0, grey = 0, snoozed = 0 }
	for z, zone in pairs(D.zones) do
		if opt.scope ~= "ZONE" or z == here then
			for _, id in ipairs(zone.quests) do
				local st = D:Status(id)
				if (st == S.AVAILABLE or st == S.ACTIVE) and R.snoozed[id] then
					skipped.snoozed = skipped.snoozed + 1
				elseif st == S.AVAILABLE or st == S.ACTIVE then
					local ql = D.Levels(id)
					local keep = true
					if ql > cap then keep = false; skipped.level = skipped.level + 1
					elseif opt.skipElite and D.IsElite(id) then keep = false; skipped.elite = skipped.elite + 1
					elseif opt.skipDungeon and IsInstanceQuest(id) then keep = false; skipped.dungeon = skipped.dungeon + 1
					elseif opt.hideGrey and ql < grey and st == S.AVAILABLE then keep = false; skipped.grey = skipped.grey + 1 end
					if keep then
						local job = { id = id, level = ql, xp = D.XP(id), zone = z }
						if st == S.AVAILABLE then
							job.action, job.spot = "PICKUP", R.StartSpot(id, from)
						elseif D.IsComplete(id) then
							job.action, job.spot = "TURNIN", R.EndSpot(id, from)
						elseif D.IsParallel(id) then
							-- in your log, done while you do everything else
							job.action, job.along = "ALONG", true
							job.spot = R.ObjectiveSpot(id, from)
						else
							-- talk-to and delivery quests have nothing to "do": go straight to the turn-in
							local spot = R.ObjectiveSpot(id, from)
							if spot then job.action, job.spot = "DO", spot
							else job.action, job.spot = "TURNIN", R.EndSpot(id, from) end
						end
						if job.along then
							job.dist = Dist(from, job.spot)
							along[#along + 1] = job
						elseif opt.scope == "CONTINENT" and from and job.spot and job.spot.cont ~= from.cont then
							-- other continents are out of reach for a route
						else
							job.dist = Dist(from, job.spot)
							jobs[#jobs + 1] = job
						end
					end
				end
			end
		end
	end
	table.sort(along, function(x, y) if x.xp ~= y.xp then return x.xp > y.xp end return x.id < y.id end)
	return jobs, skipped, along
end

-- value of a stop: turning in pays now, doing pays soon, picking up pays later
local WEIGHT = { TURNIN = 1.0, DO = 0.8, PICKUP = 0.55 }
local OVERHEAD = 250 -- yards' worth of time each stop takes on its own

-- Greedy route: from where you stand, repeatedly go to the stop that pays
-- the most XP per yard, and follow each quest through pick up, do, turn in.
function R:Route(jobs, from, steps)
	local pool = {}
	for _, j in ipairs(jobs) do pool[#pool + 1] = j end
	local route, pos, total, travel = {}, from, 0, 0
	while #route < (steps or 20) and #pool > 0 do
		local bestI, bestScore
		for i, j in ipairs(pool) do
			local d = Dist(pos, j.spot)
			local score = (max(j.xp, 1) * WEIGHT[j.action]) / ((d or 3000) + OVERHEAD)
			if not bestScore or score > bestScore then bestI, bestScore = i, score end
		end
		local j = table.remove(pool, bestI)
		local d = Dist(pos, j.spot)
		j.legDist = d
		route[#route + 1] = j
		if d then travel = travel + d end
		if j.spot then pos = j.spot end
		-- the quest's next step joins the pool
		if j.action == "PICKUP" and D.IsParallel(j.id) then
			-- done along the way; it comes back as a turn-in once complete
		elseif j.action == "PICKUP" then
			local nxt = { id = j.id, level = j.level, xp = j.xp, zone = j.zone, action = "DO", spot = R.ObjectiveSpot(j.id, pos) }
			if not nxt.spot then nxt.action, nxt.spot = "TURNIN", R.EndSpot(j.id, pos) end
			pool[#pool + 1] = nxt
		elseif j.action == "DO" then
			pool[#pool + 1] = { id = j.id, level = j.level, xp = j.xp, zone = j.zone, action = "TURNIN", spot = R.EndSpot(j.id, pos) }
		else
			total = total + j.xp
		end
	end
	return route, total, travel
end

-- the list the window shows, in the order you picked
function R:Plan()
	local opt = R.Settings()
	local from = R.PlayerPos()
	local jobs, skipped, along = self:Jobs(from)
	if opt.sort == "ROUTE" then
		local route, total, travel = self:Route(jobs, from, opt.steps)
		return route, { total = total, travel = travel, skipped = skipped, from = from, count = #jobs, along = along }
	end
	local key = opt.sort
	table.sort(jobs, function(a, b)
		if key == "XP" then
			if a.xp ~= b.xp then return a.xp > b.xp end
		elseif key == "DISTANCE" then
			local da, db = a.dist or 1e9, b.dist or 1e9
			if da ~= db then return da < db end
		elseif key == "LEVEL" then
			if a.level ~= b.level then return a.level < b.level end
		end
		return a.id < b.id
	end)
	local total = 0
	for _, j in ipairs(jobs) do total = total + j.xp end
	return jobs, { total = total, skipped = skipped, from = from, count = #jobs, along = along }
end

-- open = true (you clicked it) also opens Optix Map on the spot, when it's installed
function R.Waypoint(job, open)
	local s = job.spot
	if not s then return false end
	local title = R.ACTION[job.action] .. ": " .. D.Name(job.id)
	-- the Optix arrow first (it also marks Optix Map)
	local ar = QL.Arrow
	if ar and ar.Settings().shown and ar.Set(s.map, s.mx / 100, s.my / 100, title, "questline") then
		local om = rawget(_G, "OptixMap")
		if open and om and om.Mark then pcall(om.Mark, s.map, s.mx / 100, s.my / 100, title, true) end
		return true
	end
	local om = rawget(_G, "OptixMap")
	local marked = om and om.Mark and select(2, pcall(om.Mark, s.map, s.mx / 100, s.my / 100, title, open)) == true
	local tomtom = rawget(_G, "TomTom")
	if tomtom and tomtom.AddWaypoint then
		pcall(tomtom.AddWaypoint, tomtom, s.map, s.mx / 100, s.my / 100, { title = title })
		return true
	end
	if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
		local ok = pcall(function()
			C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(s.map, s.mx / 100, s.my / 100))
			if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
		end)
		return ok or marked
	end
	return marked
end
