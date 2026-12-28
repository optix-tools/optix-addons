-- Optix Questline: data layer
-- Reads Questie's quest database (prerequisites, chains, levels, XP, quest
-- givers) and your completed quests, then works out for every quest whether
-- it is done, in your log, available now, waiting on a level, blocked by a
-- missing earlier quest, or skipped because you took an alternative.
local ADDON, QL = ...
_G.OptixQuestline = QL

local D = {}
QL.Data = D

local format, floor, max, min = string.format, math.floor, math.max, math.min
local tinsert, tsort = table.insert, table.sort
local wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end return t end

QL.STATUS = {
	DONE = "DONE",               -- turned in
	ACTIVE = "ACTIVE",           -- in your quest log
	AVAILABLE = "AVAILABLE",     -- you can pick it up now
	LEVEL = "LEVEL",             -- everything done except your level
	BLOCKED = "BLOCKED",         -- an earlier quest is missing
	SKIPPED = "SKIPPED",         -- you took a mutually exclusive alternative
	UNAVAILABLE = "UNAVAILABLE", -- reputation, profession, or other requirement
}
local S = QL.STATUS

---------------------------------------------------------------------------
-- Questie access. Everything goes through pcall: Questie's internals are
-- not an official interface, so a change there degrades features instead
-- of throwing errors.
---------------------------------------------------------------------------
local M = {}
D.M = M

function D:Bind()
	local loader = rawget(_G, "QuestieLoader")
	if not loader or not loader.ImportModule then return false end
	local function imp(name)
		local ok, mod = pcall(loader.ImportModule, loader, name)
		return ok and mod or nil
	end
	M.DB = imp("QuestieDB")
	M.Zone = imp("ZoneDB")
	M.Player = imp("QuestiePlayer")
	M.XP = imp("QuestXP")
	M.Active = imp("ActiveQuests")
	M.Corrections = imp("QuestieCorrections")
	return M.DB ~= nil and M.DB.QueryQuestSingle ~= nil
end

function D:Ready()
	local q = rawget(_G, "Questie")
	return q and q.started and M.DB and M.DB.QuestPointers ~= nil
end

local function Q(id, field)
	if not (M.DB and M.DB.QueryQuestSingle) then return nil end    -- (Questie isn't ready yet)
	local ok, v = pcall(M.DB.QueryQuestSingle, id, field)
	if ok then return v end
end
D.Q = Q

local function NPC(id, field)
	if not (M.DB and M.DB.QueryNPCSingle) then return nil end
	local ok, v = pcall(M.DB.QueryNPCSingle, id, field)
	if ok then return v end
end

local function OBJ(id, field)
	if not (M.DB and M.DB.QueryObjectSingle) then return nil end
	local ok, v = pcall(M.DB.QueryObjectSingle, id, field)
	if ok then return v end
end

local function ITEM(id, field)
	if not (M.DB and M.DB.QueryItemSingle) then return nil end
	local ok, v = pcall(M.DB.QueryItemSingle, id, field)
	if ok then return v end
end

function D.PlayerLevel()
	if M.Player and M.Player.GetPlayerLevel then
		local ok, l = pcall(M.Player.GetPlayerLevel)
		if ok and type(l) == "number" then return l end
	end
	return UnitLevel("player") or 1
end

local function Completed()
	local q = rawget(_G, "Questie")
	return (q and q.db and q.db.char and q.db.char.complete) or {}
end

local function InLog(id)
	if M.Active and M.Active.GetAll then
		local ok, all = pcall(M.Active.GetAll)
		if ok and type(all) == "table" and all[id] then return true end
	end
	if C_QuestLog and C_QuestLog.IsOnQuest then
		local ok, v = pcall(C_QuestLog.IsOnQuest, id)
		if ok and v then return true end
	end
	return false
end

local function Hidden(id)
	local h = M.Corrections and M.Corrections.hiddenQuests
	if h and h[id] then return true end
	local q = rawget(_G, "Questie")
	local mine = q and q.db and q.db.char and q.db.char.hidden
	return mine and mine[id] and true or false
end

local function ForPlayer(id)
	if not M.Player then return true end
	local okR, race = pcall(M.Player.HasRequiredRace, Q(id, "requiredRaces"))
	local okC, class = pcall(M.Player.HasRequiredClass, Q(id, "requiredClasses"))
	return (not okR or race) and (not okC or class)
end

function D.ZoneName(zoneId)
	if not zoneId then return "?" end
	D.zoneNames = D.zoneNames or {}
	if D.zoneNames[zoneId] then return D.zoneNames[zoneId] end
	local name
	if C_Map and C_Map.GetAreaInfo then
		local ok, n = pcall(C_Map.GetAreaInfo, zoneId)
		if ok and type(n) == "string" and n ~= "" then name = n end
	end
	if not name and GetAreaInfo then
		local ok, n = pcall(GetAreaInfo, zoneId)
		if ok and type(n) == "string" and n ~= "" then name = n end
	end
	name = name or ("Zone " .. zoneId)
	D.zoneNames[zoneId] = name
	return name
end

---------------------------------------------------------------------------
-- Index: every quest for your race and class, grouped by zone.
-- Built a slice at a time so logging in never hitches.
---------------------------------------------------------------------------
D.zones = {}      -- [zoneId] = { id, name, quests = { questId, ... } }
D.zoneOf = {}     -- [questId] = zoneId
D.built = false

local function ZoneFor(id)
	local z = Q(id, "zoneOrSort")
	if type(z) ~= "number" or z <= 0 then return nil end
	if M.Zone and M.Zone.GetParentZoneId then
		local ok, parent = pcall(M.Zone.GetParentZoneId, M.Zone, z)
		if ok and parent then return parent end
	end
	return z
end

function D:Build(onDone)
	if self.building then return end
	self.building = true
	wipe(self.zones); wipe(self.zoneOf)
	local ids = {}
	for id in pairs(M.DB.QuestPointers or {}) do ids[#ids + 1] = id end
	tsort(ids)
	local i, n = 1, #ids
	local function step()
		local stop = min(n, i + 249)
		for k = i, stop do
			local id = ids[k]
			if not Hidden(id) and ForPlayer(id) then
				local z = ZoneFor(id)
				if z then
					local zone = self.zones[z]
					if not zone then
						zone = { id = z, quests = {} }
						self.zones[z] = zone
					end
					tinsert(zone.quests, id)
					self.zoneOf[id] = z
				end
			end
		end
		i = stop + 1
		if i <= n then
			C_Timer.After(0, step)
		else
			for z, zone in pairs(self.zones) do zone.name = D.ZoneName(z) end
			self.building = false
			self.built = true
			self.dirty = true
			if onDone then onDone() end
		end
	end
	step()
end

---------------------------------------------------------------------------
-- Per-quest facts
---------------------------------------------------------------------------
local function List(v)
	if type(v) == "table" then return v end
	if type(v) == "number" then return { v } end
	return nil
end

-- prerequisites as { any = {ids} (one of), all = {ids} (every one) }
function D.Prereqs(id)
	local single = List(Q(id, "preQuestSingle"))
	local group = List(Q(id, "preQuestGroup"))
	local out = {}
	if single and #single > 0 then
		out.any = {}
		for _, p in ipairs(single) do out.any[#out.any + 1] = math.abs(p) end
	end
	if group and #group > 0 then
		out.all = {}
		for _, p in ipairs(group) do out.all[#out.all + 1] = math.abs(p) end
	end
	return out
end

function D.Name(id)
	local n = Q(id, "name")
	return (type(n) == "string" and n ~= "") and n or ("Quest " .. id)
end

function D.Levels(id)
	local ql = Q(id, "questLevel")
	local rl = Q(id, "requiredLevel")
	ql = (type(ql) == "number" and ql > 0) and ql or nil
	rl = (type(rl) == "number" and rl > 0) and rl or nil
	return ql or rl or 1, rl or ql or 1
end

function D.XP(id)
	if not (M.XP and M.XP.GetQuestLogRewardXP) then return 0 end
	local ok, xp = pcall(M.XP.GetQuestLogRewardXP, M.XP, id, false)
	return (ok and type(xp) == "number") and xp or 0
end

-- what makes this quest special
function D.Tag(id)
	local DB = M.DB
	local function is(fn)
		if not DB[fn] then return false end
		local ok, v = pcall(DB[fn], id)
		return ok and v
	end
	if is("IsRaidQuest") then return "Raid" end
	if is("IsDungeonQuest") then return "Dungeon" end
	if is("IsPvPQuest") then return "PvP" end
	if is("IsRepeatable") then return "Repeatable" end
	return nil
end

-- who starts it: name, zoneId, x, y
function D.Starter(id)
	local by = Q(id, "startedBy")
	if type(by) ~= "table" then return nil end
	local qzone = D.zoneOf[id]
	local function spot(spawns)
		if type(spawns) ~= "table" then return nil end
		local z, list = qzone, qzone and spawns[qzone]
		if not list then z, list = next(spawns) end
		if type(list) == "table" and type(list[1]) == "table" then return z, list[1][1], list[1][2] end
		return z
	end
	if type(by[1]) == "table" and by[1][1] then
		local npc = by[1][1]
		local z, x, y = spot(NPC(npc, "spawns"))
		return NPC(npc, "name") or ("NPC " .. npc), z, x, y
	end
	if type(by[2]) == "table" and by[2][1] then
		local obj = by[2][1]
		local z, x, y = spot(OBJ(obj, "spawns"))
		return OBJ(obj, "name") or ("Object " .. obj), z, x, y
	end
	if type(by[3]) == "table" and by[3][1] then
		local item = by[3][1]
		return (ITEM(item, "name") or ("Item " .. item)) .. " (item)"
	end
end

---------------------------------------------------------------------------
-- Status: the heart of "what am I missing"
---------------------------------------------------------------------------
D.cache = {}

function D:Invalidate()
	wipe(self.cache)
	self.dirty = true
end

-- returns status, detail
--   BLOCKED -> detail = list of missing prerequisite quest IDs (and .any = true
--              when any single one of them would do)
--   LEVEL   -> detail = required level
--   SKIPPED -> detail = the alternative you completed
function D:Status(id)
	local c = self.cache[id]
	if c then return c[1], c[2] end
	local status, detail
	local done = Completed()
	if done[id] then
		status = S.DONE
	elseif InLog(id) then
		status = S.ACTIVE
	else
		local excl = List(Q(id, "exclusiveTo"))
		if excl then
			for _, e in ipairs(excl) do
				if done[e] or InLog(e) then status, detail = S.SKIPPED, e; break end
			end
		end
		if not status then
			local pre = D.Prereqs(id)
			local missing = {}
			if pre.any then
				local okAny = false
				for _, p in ipairs(pre.any) do if done[p] then okAny = true; break end end
				if not okAny then
					for _, p in ipairs(pre.any) do missing[#missing + 1] = p end
					missing.any = #pre.any > 1
				end
			end
			if pre.all then
				for _, p in ipairs(pre.all) do if not done[p] then missing[#missing + 1] = p end end
			end
			if #missing > 0 then
				status, detail = S.BLOCKED, missing
			else
				local _, req = D.Levels(id)
				if req > D.PlayerLevel() then
					status, detail = S.LEVEL, req
				else
					local ok, doable = pcall(M.DB.IsDoable, id)
					if ok and not doable then
						status = S.UNAVAILABLE
					else
						status = S.AVAILABLE
					end
				end
			end
		end
	end
	self.cache[id] = { status, detail }
	return status, detail
end

---------------------------------------------------------------------------
-- Zone summaries and chains
---------------------------------------------------------------------------
function D:ZoneSummary(z)
	local zone = self.zones[z]
	local s = { total = 0, done = 0, available = 0, active = 0, xpNow = 0, xpLog = 0, soon = 0, soonXP = 0 }
	if not zone then return s end
	local lvl = D.PlayerLevel()
	for _, id in ipairs(zone.quests) do
		local st, det = self:Status(id)
		if st ~= S.SKIPPED and st ~= S.UNAVAILABLE then s.total = s.total + 1 end
		if st == S.DONE then
			s.done = s.done + 1
		elseif st == S.AVAILABLE then
			s.available = s.available + 1
			s.xpNow = s.xpNow + D.XP(id)
		elseif st == S.ACTIVE then
			s.active = s.active + 1
			s.xpLog = s.xpLog + D.XP(id)
		elseif st == S.LEVEL and det <= lvl + 2 then
			s.soon = s.soon + 1
		end
	end
	return s
end

-- zones you can quest in, best XP first
function D:RankZones()
	local out = {}
	for z, zone in pairs(self.zones) do
		local s = self:ZoneSummary(z)
		if s.total > 0 then out[#out + 1] = { zone = zone, s = s } end
	end
	tsort(out, function(a, b)
		local xa, xb = a.s.xpNow + a.s.xpLog, b.s.xpNow + b.s.xpLog
		if xa ~= xb then return xa > xb end
		return a.zone.name < b.zone.name
	end)
	return out
end

-- every quest you can pick up right now, best XP first
function D:BestQuests(limit)
	local out = {}
	for z, zone in pairs(self.zones) do
		for _, id in ipairs(zone.quests) do
			if self:Status(id) == S.AVAILABLE then
				local xp = D.XP(id)
				out[#out + 1] = { id = id, xp = xp, zone = zone }
			end
		end
	end
	tsort(out, function(a, b)
		if a.xp ~= b.xp then return a.xp > b.xp end
		return a.id < b.id
	end)
	if limit then for i = #out, limit + 1, -1 do out[i] = nil end end
	return out
end

-- Chains in a zone: connected groups of quests linked by prerequisites or
-- "next in chain". Quests from other zones that a chain depends on are
-- included and marked external.
function D:Chains(z)
	local zone = self.zones[z]
	if not zone then return {}, {} end
	local inZone = {}
	for _, id in ipairs(zone.quests) do inZone[id] = true end

	local parents, children = {}, {}
	local nodes = {}
	local function addNode(id) nodes[id] = true; parents[id] = parents[id] or {}; children[id] = children[id] or {} end
	local function link(p, c)
		if p == c then return end
		addNode(p); addNode(c)
		parents[c][p] = true
		children[p][c] = true
	end
	for _, id in ipairs(zone.quests) do
		addNode(id)
		local pre = D.Prereqs(id)
		for _, list in ipairs({ pre.any or {}, pre.all or {} }) do
			for _, p in ipairs(list) do if self.zoneOf[p] or inZone[p] then link(p, id) end end
		end
		local nxt = Q(id, "nextQuestInChain")
		if type(nxt) == "number" and nxt > 0 and (inZone[nxt] or self.zoneOf[nxt]) then link(id, nxt) end
	end
	-- next-in-chain links can pull in quests from other zones; keep only
	-- the ones that touch this zone's quests
	-- connected components
	local comp, seen = {}, {}
	for id in pairs(nodes) do
		if not seen[id] and inZone[id] then
			local list, stack = {}, { id }
			seen[id] = true
			while #stack > 0 do
				local cur = table.remove(stack)
				list[#list + 1] = cur
				for nb in pairs(parents[cur]) do if not seen[nb] then seen[nb] = true; stack[#stack + 1] = nb end end
				for nb in pairs(children[cur]) do if not seen[nb] then seen[nb] = true; stack[#stack + 1] = nb end end
			end
			comp[#comp + 1] = list
		end
	end

	local chains, singles = {}, {}
	for _, list in ipairs(comp) do
		if #list == 1 then
			singles[#singles + 1] = list[1]
		else
			-- depth = longest path from a root (guarded against bad data loops)
			local depth = {}
			local function D_(id, guard)
				if depth[id] then return depth[id] end
				if guard > 40 then return 0 end
				local d = 0
				for p in pairs(parents[id]) do d = max(d, D_(p, guard + 1) + 1) end
				depth[id] = d
				return d
			end
			local maxDepth, done, total = 0, 0, 0
			for _, id in ipairs(list) do
				maxDepth = max(maxDepth, D_(id, 0))
				if inZone[id] then
					local st = self:Status(id)
					if st ~= S.SKIPPED and st ~= S.UNAVAILABLE then
						total = total + 1
						if st == S.DONE then done = done + 1 end
					end
				end
			end
			-- name the chain after its first quest
			tsort(list, function(a, b)
				if depth[a] ~= depth[b] then return depth[a] < depth[b] end
				local la, lb = D.Levels(a), D.Levels(b)
				if la ~= lb then return la < lb end
				return a < b
			end)
			-- name it after its first quest given in this zone
			local root = list[1]
			for _, id in ipairs(list) do if inZone[id] then root = id; break end end
			chains[#chains + 1] = {
				name = D.Name(root), quests = list, depth = depth, maxDepth = maxDepth,
				parents = parents, children = children, inZone = inZone, done = done, total = total,
				level = D.Levels(root),
			}
		end
	end
	tsort(chains, function(a, b)
		if a.level ~= b.level then return a.level < b.level end
		return a.name < b.name
	end)
	tsort(singles, function(a, b)
		local la, lb = D.Levels(a), D.Levels(b)
		if la ~= lb then return la < lb end
		return a < b
	end)
	return chains, singles
end

---------------------------------------------------------------------------
-- Waypoint to a quest giver
---------------------------------------------------------------------------
function D.Waypoint(id)
	local name, z, x, y = D.Starter(id)
	if not (z and x and y) then return false, name end
	local mapId
	if M.Zone and M.Zone.GetUiMapIdByAreaId then
		local ok, m = pcall(M.Zone.GetUiMapIdByAreaId, M.Zone, z)
		if ok then mapId = m end
	end
	if not mapId then return false, name end
	-- the Optix arrow first
	local ar = QL.Arrow
	if ar and ar.Settings().shown and ar.Set(mapId, x / 100, y / 100, "Pick up: " .. D.Name(id) .. " (" .. (name or "?") .. ")", "questline") then
		local om = rawget(_G, "OptixMap")
		if om and om.Mark then pcall(om.Mark, mapId, x / 100, y / 100, "Pick up: " .. D.Name(id) .. " (" .. (name or "?") .. ")", true) end
		return true, name
	end
	-- Optix Map: open it on the quest giver
	local om = rawget(_G, "OptixMap")
	local marked = om and om.Mark and select(2, pcall(om.Mark, mapId, x / 100, y / 100, "Pick up: " .. D.Name(id) .. " (" .. (name or "?") .. ")", true)) == true
	local tomtom = rawget(_G, "TomTom")
	if tomtom and tomtom.AddWaypoint then
		pcall(tomtom.AddWaypoint, tomtom, mapId, x / 100, y / 100, { title = D.Name(id) .. ": " .. name })
		return true, name
	end
	if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
		local ok = pcall(function()
			C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapId, x / 100, y / 100))
			if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
		end)
		return ok or marked, name
	end
	return marked, name
end
