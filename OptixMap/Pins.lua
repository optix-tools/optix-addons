-- Optix Map: pins. Questie's quests, flight paths, herbs, ore and fishing pools.
-- Pins are laid out once for a zoom level around a center, on one root frame that slides as
-- the map moves, so following you moves a single frame instead of hundreds of pins. They're
-- collected again only when you zoom, move far, or their data changes.
local _, ns = ...
local G = ns.Geo
local view = ns.view
local TILE = G.TILE
local P = {}
ns.Pins = P

local MAX_PINS = 700
local layers, order = {}, {}

-- a layer: { key, label, Collect(add, box), minTile = pixels a map tile must be for it to show, Enabled() }
function P.AddLayer(def)
	layers[def.key] = def
	if def.first then table.insert(order, 1, def) else order[#order + 1] = def end
end

---------------------------------------------------------------------------
-- The root and the pin pool
---------------------------------------------------------------------------
local root = CreateFrame("Frame", nil, ns.pinLayer)
root:SetSize(1, 1)
local pool, used = {}, 0
local originN, originW, originPPY, originInst, originKey
local dataDirty = true

local function PinEnter(pin)
	if pin.tip then pin.tip(pin) end
end
local function PinLeave(pin)
	GameTooltip:Hide()
	if pin.data and type(pin.data) == "table" and pin.data.leave then pin.data.leave() end
end

local function PinClick(pin, button)
	if button == "LeftButton" and pin.click then pin.click(pin)
	elseif button == "RightButton" and pin.rclick then pin.rclick(pin) end
end

local function Pin(i)
	local p = pool[i]
	if p then return p end
	p = CreateFrame("Frame", nil, root)
	p.icon = p:CreateTexture(nil, "ARTWORK")
	p.icon:SetAllPoints()
	p.label = OptixKit:Text(p, "body", 11, OptixKit.C.body, "OVERLAY")
	p.label:SetPoint("TOP", p, "BOTTOM", 0, -1)
	p.label:SetShadowOffset(1, -1)
	p.num = OptixKit:Text(p, "semi", 11, OptixKit.C.gold, "OVERLAY")
	p.num:SetPoint("CENTER", -2, 2)
	p.num:SetTextColor(1, 0.85, 0.3)
	p:SetScript("OnEnter", PinEnter)
	p:SetScript("OnLeave", PinLeave)
	p:SetScript("OnMouseUp", PinClick)
	pool[i] = p
	return p
end

-- lines between pins (boat and zeppelin routes), laid out like the pins
local lines, lused = {}, 0
local function AddLine(n0, w0, n1, w1, r, g, b, a, thick)
	lused = lused + 1
	local l = lines[lused]
	if not l then
		l = root:CreateLine(nil, "BORDER")
		lines[lused] = l
	end
	l:SetThickness(thick or 2)
	l:SetColorTexture(r, g, b, a)
	l:SetStartPoint("CENTER", root, (originW - w0) * originPPY, (n0 - originN) * originPPY)
	l:SetEndPoint("CENTER", root, (originW - w1) * originPPY, (n1 - originN) * originPPY)
	l:Show()
end
P.AddLine = function(...) return AddLine(...) end

-- add one pin at world (n, w): texture, size, r, g, b, tooltip function, its data
local function Add(n, w, tex, size, r, g, b, tip, data, coords)
	if used >= MAX_PINS then return end
	used = used + 1
	local p = Pin(used)
	p:SetSize(size, size)
	if p.tex ~= tex then p.icon:SetTexture(tex) p.tex = tex end
	if coords then p.icon:SetTexCoord(unpack(coords)) else p.icon:SetTexCoord(0, 1, 0, 1) end
	p.icon:SetVertexColor(r or 1, g or 1, b or 1)
	p.tip, p.data = tip, data
	p.click = data and type(data) == "table" and data.click or nil
	p.label:SetText(data and type(data) == "table" and data.label or "")
	p.num:SetText(data and type(data) == "table" and data.num or "")
	p.rclick = data and type(data) == "table" and data.rclick or nil
	p:EnableMouse(tip ~= nil)
	p:SetFrameLevel(root:GetFrameLevel() + 1)
	p:ClearAllPoints()
	p:SetPoint("CENTER", root, "CENTER", (originW - w) * originPPY, (n - originN) * originPPY)
	p:Show()
end

local function Collect()
	originN, originW, originPPY, originInst = view.n, view.w, view.ppy, view.inst
	originKey = view.dungeon and (view.dungeon.inst * 100 + view.dungeon.floor) or view.cont
	dataDirty = false
	used = 0
	lused = 0
	local cw, ch = ns.canvas:GetSize()
	cw, ch = math.max(cw or 0, 400), math.max(ch or 0, 300)
	-- a box half again as big as the view, so small moves need no new layout
	local hw, hh = cw / view.ppy, ch / view.ppy
	local box = { n0 = view.n + hh, n1 = view.n - hh, w0 = view.w + hw, w1 = view.w - hw, inst = view.inst }
	local tilePx = view.ppy * TILE
	for _, L in ipairs(order) do
		if (not L.minTile or tilePx >= L.minTile) and L.Enabled() then
			local ok, err = pcall(L.Collect, Add, box)
			if not ok and ns.debug then ns.Print(L.key .. ": " .. tostring(err)) end
		end
	end
	for i = used + 1, #pool do pool[i]:Hide() end
	for i = lused + 1, #lines do lines[i]:Hide() end
	for _, fn in ipairs(P.after) do pcall(fn, box) end
end

-- for other modules placing their own frames with the pins: a world point's offset on the root
P.root = root
function P.Offset(n, w) return (originW - w) * originPPY, (n - originN) * originPPY end
P.after = {}

local function Slide()
	root:ClearAllPoints()
	root:SetPoint("CENTER", ns.canvas, "CENTER", (view.w - originW) * view.ppy, (originN - view.n) * view.ppy)
end

-- every redraw: lay out again only if needed, else just slide
local prevRedraw = ns.OnRedraw
function ns.OnRedraw(v)
	if prevRedraw then prevRedraw(v) end
	local key = view.dungeon and (view.dungeon.inst * 100 + view.dungeon.floor) or view.cont
	local cw, ch = ns.canvas:GetSize()
	local far = originN and (math.abs(view.n - originN) * view.ppy > (ch or 300) * 0.45 or math.abs(view.w - originW) * view.ppy > (cw or 400) * 0.45)
	if dataDirty or not originPPY or originPPY ~= view.ppy or originInst ~= view.inst or originKey ~= key or far then
		Collect()
	end
	Slide()
end

function P.Count() return used end
P.Add = function(...) return Add(...) end
P.MapPointWorld = function(box, mapID, x, y) return P.MapPoint(box, mapID, x, y) end

function P.Refresh()
	dataDirty = true
	view.dirty = true
end

function P.Clear()
	for i = 1, #pool do pool[i]:Hide() end
	for i = 1, #lines do lines[i]:Hide() end
	originPPY = nil
end

-- in a box? (pins are collected for the box around the view)
local function In(box, n, w)
	return n <= box.n0 and n >= box.n1 and w <= box.w0 and w >= box.w1
end

-- a map's 0..1 point to world yards, if it's on the instance being shown
local function MapPoint(box, uiMapID, x, y)
	local r = G.Rect(uiMapID)
	if not r or r.inst ~= box.inst then return nil end
	local n, w = G.FromMap(r, x, y)
	if In(box, n, w) then return n, w end
end
P.MapPoint = MapPoint

---------------------------------------------------------------------------
-- Dungeon and raid entrances: the swirls (Data/Entrances.lua)
---------------------------------------------------------------------------
local function EntranceTip(pin)
	local d = pin.data
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	local lvl = UnitLevel("player") or 1
	for i, it in ipairs(d.list) do
		local name, raid, lo, hi = it[2], it[3], it[4], it[5]
		local range = lo and (lo == hi and tostring(lo) or (lo .. "-" .. hi)) or ""
		local c = lo and GetQuestDifficultyColor and GetQuestDifficultyColor(math.floor((lo + (hi or lo)) / 2)) or { r = 1, g = 0.82, b = 0 }
		if i == 1 then GameTooltip:SetText(name, 1, 0.82, 0) else GameTooltip:AddLine(name, 1, 0.82, 0) end
		GameTooltip:AddLine((raid and "Raid" or "Dungeon") .. (range ~= "" and ("   Level " .. range) or ""), c.r, c.g, c.b)
	end
	local any = false
	for _, it in ipairs(d.list) do if ns.Dungeons and ns.Dungeons[it[1]] then any = true end end
	if any then GameTooltip:AddLine(" ") GameTooltip:AddLine("Click to see its map", 0.6, 0.6, 0.6) end
	GameTooltip:Show()
end

local function OpenDungeon(list)
	for _, it in ipairs(list) do
		if ns.Dungeons and ns.Dungeons[it[1]] and ns.Dungeon then
			ns.db.follow = false
			ns.Dungeon.ShowFloor(it[1], 1)
			return
		end
	end
end

P.AddLayer({ key = "instances", label = "Dungeon and raid entrances",
	Enabled = function() return ns.db.show.instances ~= false and not view.dungeon end,
	Collect = function(add, box)
		for _, e in ipairs(ns.Entrances or {}) do
			local n, w, list
			if e.map then
				list = e[3]
				local r = G.Rect(e.map)
				if r and r.inst == box.inst then n, w = G.FromMap(r, e[1], e[2]) end
			elseif e[1] == box.inst then
				n, w, list = e[2], e[3], e[4]
			end
			if n and In(box, n, w) then
				local raid = false
				for _, it in ipairs(list) do if it[3] then raid = true end end
				local d = { list = list, click = function() OpenDungeon(list) end }
				add(n, w, "Interface\\AddOns\\OptixMap\\Media\\" .. (raid and "Raid" or "Dungeon"), 24, 1, 1, 1, EntranceTip, d)
				local p = pool[used]
				if p then p:SetFrameLevel(root:GetFrameLevel() + 25) end
			end
		end
	end })

---------------------------------------------------------------------------
-- Your corpse, while you're dead or a ghost (the game's own corpse position, as TomTom uses)
---------------------------------------------------------------------------
local function CorpseAt()
	if not (C_DeathInfo and C_DeathInfo.GetCorpseMapPosition) then return nil end
	if not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return nil end
	local maps, seenMap = {}, {}
	local function try(m) if m and not seenMap[m] then seenMap[m] = true maps[#maps + 1] = m end end
	try(G.PlayerMap())
	try(view.cont)
	if view.cont then for _, z in ipairs(G.Zones(view.cont)) do try(z.id) end end
	for _, m in ipairs(maps) do
		local ok, pos = pcall(C_DeathInfo.GetCorpseMapPosition, m)
		if ok and pos then
			local x, y = pos:GetXY()
			if x and G.Clean(x, y) and (x ~= 0 or y ~= 0) and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
				local r = G.Rect(m)
				if r then
					local n, w = G.FromMap(r, x, y)
					return n, w, r.inst
				end
			end
		end
	end
end

local function CorpseTip(pin)
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:SetText("Your corpse", 0.8, 0.6, 1)
	local n, w, inst = G.Player()
	local d = pin.data
	if n and inst == d.inst then
		GameTooltip:AddLine(string.format("%d yards away", math.floor(math.sqrt((n - d.n) ^ 2 + (w - d.w) ^ 2) + 0.5)), 1, 1, 1)
	end
	GameTooltip:Show()
end

P.AddLayer({ key = "corpse", label = "Your corpse", first = true,
	Enabled = function() return ns.db.show.corpse ~= false and not view.dungeon end,
	Collect = function(add, box)
		local n, w, inst = CorpseAt()
		if n and inst == box.inst and In(box, n, w) then
			add(n, w, "Interface\\AddOns\\OptixMap\\Media\\Corpse", 30, 1, 1, 1, CorpseTip, { n = n, w = w, inst = inst })
			local p = pool[used]
			if p then p:SetFrameLevel(root:GetFrameLevel() + 40) end
		end
	end })

---------------------------------------------------------------------------
-- A marked spot: where Optix Questline (or any addon, through OptixMap.Mark) sends you.
-- Kept until you right-click it, mark another, or /omap unmark.
---------------------------------------------------------------------------
local function MarkTip(pin)
	local m = ns.db.mark
	if not m then return end
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:SetText(m.title or "Marked spot", 0.36, 0.67, 1)
	local n, w, inst = G.Player()
	local d = pin.data
	if n and inst == d.inst then
		GameTooltip:AddLine(string.format("%d yards away", math.floor(math.sqrt((n - d.n) ^ 2 + (w - d.w) ^ 2) + 0.5)), 1, 1, 1)
	end
	local st = ns.Path and ns.Path.Status()
	if st then GameTooltip:AddLine(st, 0.35, 0.78, 1) end
	GameTooltip:AddLine("Right-click to clear", 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

function P.Unmark()
	local m = ns.db.mark
	ns.db.mark = nil
	-- the arrow's waypoint there goes too, or it would mark the spot again
	local ar = rawget(_G, "OptixArrow")
	if m and ar and ar.RemoveAt then pcall(ar.RemoveAt, m.map, m.x, m.y) end
	P.Refresh()
end

P.AddLayer({ key = "mark", label = "Marked spot", first = true,
	Enabled = function() return ns.db.mark ~= nil and not view.dungeon end,
	Collect = function(add, box)
		local m = ns.db.mark
		local n, w = MapPoint(box, m.map, m.x, m.y)
		if n then
			add(n, w, "Interface\\AddOns\\OptixMap\\Media\\Mark", 32, 1, 1, 1, MarkTip, { n = n, w = w, inst = box.inst, rclick = P.Unmark })
			local p = pool[used]
			if p then
				p:SetFrameLevel(root:GetFrameLevel() + 45)
				-- the pin's point, not its middle, on the spot
				p:ClearAllPoints()
				p:SetPoint("BOTTOM", root, "CENTER", (originW - w) * originPPY, (n - originN) * originPPY - 1)
			end
		end
	end })

-- for other addons: OptixMap.Mark(uiMapID, x, y, title, open) with x, y from 0 to 1.
-- open = true also opens the map on that spot.
OptixMap = OptixMap or {}
function OptixMap.Mark(mapID, x, y, title, open)
	if not (ns.db and mapID and x and y) then return false end
	ns.db.mark = { map = mapID, x = x, y = y, title = title }
	if open and ns.ShowSpot then ns.ShowSpot(mapID, x, y) end
	P.Refresh()
	return true
end
function OptixMap.Unmark() if ns.db then P.Unmark() end end

local dev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD", "CORPSE_IN_RANGE", "CORPSE_OUT_OF_RANGE" }) do
	pcall(dev.RegisterEvent, dev, e)
end
dev:SetScript("OnEvent", function() P.Refresh() end)

---------------------------------------------------------------------------
-- Questie: the very pins Questie draws, read from its own list
---------------------------------------------------------------------------
local QMap, QTooltip
local function QuestieModules()
	if QMap then return QMap end
	if not QuestieLoader or not QuestieLoader.ImportModule then return nil end
	local ok, m = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieMap")
	if ok and m then QMap = m end
	local ok2, t = pcall(QuestieLoader.ImportModule, QuestieLoader, "MapIconTooltip")
	if ok2 then QTooltip = t end
	return QMap
end

local function QuestTip(pin)
	local icon = pin.data
	if QTooltip and QTooltip.ShowOnTooltip and icon then
		local ok = pcall(QTooltip.ShowOnTooltip, icon, GameTooltip, pin, { icon })
		if ok then return end
	end
	GameTooltip:SetOwner(pin, "ANCHOR_CURSOR")
	local d = icon and icon.data or {}
	GameTooltip:SetText(d.Name or "Quest", 1, 0.82, 0)
	GameTooltip:Show()
end

---------------------------------------------------------------------------
-- The "!" of quests you can pick up, from the game itself (the list Blizzard's own map uses):
-- only quests you have unlocked. Where the game has a list for a zone, Questie's "!" there are
-- left out (Questie's data can miss a quest's prerequisites); where it has none, Questie's stay.
---------------------------------------------------------------------------
local offerCache, asked = {}, {}
local HAS_OFFERS = C_QuestLine and C_QuestLine.GetAvailableQuestLines and true or false

-- the game's available quests in a zone: { { questID, x, y, name, line }, ... }, or nil for none
local function Offers(mapID)
	if not HAS_OFFERS or not mapID or ns.db.show.gameOffers == false then return nil end
	local c = offerCache[mapID]
	if c ~= nil then return c or nil end
	local now = GetTime()
	if C_QuestLine.RequestQuestLinesForMap and (not asked[mapID] or now - asked[mapID] > 30) then
		asked[mapID] = now
		pcall(C_QuestLine.RequestQuestLinesForMap, mapID)
	end
	local ok, list = pcall(C_QuestLine.GetAvailableQuestLines, mapID)
	local out = {}
	local same = Enum and Enum.QuestLineFloorLocation and Enum.QuestLineFloorLocation.Same or 2
	local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
	local onQuest = C_QuestLog and C_QuestLog.IsOnQuest
	if ok and type(list) == "table" then
		for _, q in ipairs(list) do
			local id = q.questID
			if id and q.x and q.y and not q.isHidden and not q.inProgress
				and (q.floorLocation == nil or q.floorLocation == same)
				and not (done and done(id)) and not (onQuest and onQuest(id)) then
				out[#out + 1] = { id, q.x, q.y, q.questName, q.questLineName }
			end
		end
	end
	offerCache[mapID] = #out > 0 and out or false
	return offerCache[mapID] or nil
end
P.Offers = Offers

local OFFER_TEX = "Interface\\AddOns\\Questie\\Icons\\available"
local function OfferTip(pin)
	local d = pin.data
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:SetText(d[4] or "Quest", 1, 0.82, 0)
	if d[5] and d[5] ~= d[4] then GameTooltip:AddLine(d[5], 0.8, 0.8, 0.8) end
	GameTooltip:AddLine("You can pick this up now", 0.3, 1, 0.3)
	GameTooltip:AddLine("Click for the quest's details", 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

P.AddLayer({ key = "offers", label = "Quests you can pick up (from the game)", minTile = 18,
	Enabled = function() return ns.db.show.quests and HAS_OFFERS and ns.db.show.gameOffers ~= false and not view.dungeon end,
	Collect = function(add, box)
		if not view.cont then return end
		local seenQ = {}
		local tex = (QuestieLoader and OFFER_TEX) or "Interface\\GossipFrame\\AvailableQuestIcon"
		for _, z in ipairs(G.Zones(view.cont)) do
			local list = Offers(z.id)
			for _, o in ipairs(list or {}) do
				if not seenQ[o[1]] then
					local n, w = MapPoint(box, z.id, o[2], o[3])
					if n then
						seenQ[o[1]] = true
						add(n, w, tex, 16, 1, 1, 1, OfferTip, o)
						local p = pool[used]
						if p and ns.Quests then
							local at = { map = z.id, x = o[2], y = o[3] }
							p.click = function() ns.Quests.Open(o[1], at) end
							p.questID = o[1]
						end
					end
				end
			end
		end
	end })

local oev = CreateFrame("Frame")
for _, e in ipairs({ "QUESTLINE_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA" }) do
	pcall(oev.RegisterEvent, oev, e)
end
local pendingOffers = false
oev:SetScript("OnEvent", function()
	wipe(offerCache)
	if pendingOffers then return end
	pendingOffers = true
	C_Timer.After(0.3, function() pendingOffers = false P.Refresh() end)
end)

local seen = {}
local function QuestCollect(add, box)
	local Q = QuestieModules()
	if not Q or not Q.questIdFrames then return end
	wipe(seen)
	for _, names in pairs(Q.questIdFrames) do
		for _, name in pairs(names) do
			local icon = _G[name]
			if icon and not seen[icon] and not icon.miniMapIcon and icon.data and icon.UiMapID and icon.x and not icon.hidden then
				seen[icon] = true
				local n, w = MapPoint(box, icon.UiMapID, icon.x / 100, icon.y / 100)
				local d = icon.data
				local turnIn = d.Type == "complete"
				-- an available quest where the game has its own list for the zone: the game's "!" are drawn instead
				if n and d.Type == "available" and Offers(icon.UiMapID) then n = nil end
				-- turn-ins are drawn by Quests.lua with the game's own "?" button, the same as its own markers
				if n and not (turnIn and ns.Quests) then
					local t = icon.texture
					local tex = t and t:GetTexture()
					local r, g, b = 1, 1, 1
					if t then r, g, b = t:GetVertexColor() end
					if tex then
						add(n, w, tex, 16, r, g, b, QuestTip, icon)
						if ns.Quests and d.Id then
							local p = pool[used]
							local at = { map = icon.UiMapID, x = icon.x / 100, y = icon.y / 100 }
							p.click = function() ns.Quests.Open(d.Id, at) end
							p.rclick = function() ns.Quests.ToggleWatch(d.Id) end
							p.questID = d.Id
						end
					end
				end
			end
		end
	end
end

-- Questie's turn-in spots on the instance shown: { { quest, n, w }, ... }
function P.QuestieTurnIns(box)
	local out = {}
	local Q = QuestieModules()
	if not Q or not Q.questIdFrames or not ns.db.show.quests then return out end
	local seenQ = {}
	for _, names in pairs(Q.questIdFrames) do
		for _, name in pairs(names) do
			local icon = _G[name]
			local d = icon and icon.data
			if d and d.Type == "complete" and d.Id and not seenQ[d.Id] and not icon.miniMapIcon and icon.UiMapID and icon.x and not icon.hidden then
				local n, w = MapPoint(box, icon.UiMapID, icon.x / 100, icon.y / 100)
				if n then
					seenQ[d.Id] = true
					out[#out + 1] = { d.Id, n, w }
				end
			end
		end
	end
	return out
end

P.AddLayer({ key = "quests", label = "Quests (Questie)", minTile = 18, Collect = QuestCollect,
	Enabled = function() return ns.db.show.quests and QuestieLoader ~= nil end })

---------------------------------------------------------------------------
-- Flight paths: every one on the map, bright if you know it
---------------------------------------------------------------------------
local taxiCache = {}      -- [continent or zone map] = { { name, n, w, faction }, ... }
local function Taxis(mapID)
	local list = taxiCache[mapID]
	if list then return list end
	list = {}
	local byName = {}
	local function take(m)
		local r = G.Rect(m)
		local ok, nodes = pcall(C_TaxiMap.GetTaxiNodesForMap, m)
		if not (ok and nodes and r) then return end
		for _, node in ipairs(nodes) do
			local pos = node.position
			local x, y
			if pos then x, y = pos:GetXY() end
			if x and node.name and not byName[node.name] then
				local n, w = G.FromMap(r, x, y)
				byName[node.name] = true
				list[#list + 1] = { node.name, n, w, node.faction }
			end
		end
	end
	if C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap then
		take(mapID)
		for _, z in ipairs(G.Zones(mapID)) do take(z.id) end
	end
	taxiCache[mapID] = list
	return list
end

-- Flight masters that exist in WoW Forever: from Questie's NPC data, which follows the game as
-- it is. The game's own list of flight points still has later expansions' (Northpass Tower and
-- the like), with no flight master there; those are left off. Built once in the background.
local masters                 -- [instance] = { n, w, n, w, ... }, or nil while it's being built
local mastersState
local mastersTried = 0
local function BuildMasters()
	-- (Questie's data not loaded yet: try again in a while)
	if mastersState == "none" and GetTime() - mastersTried > 15 then mastersState = nil end
	if mastersState then return end
	mastersTried = GetTime()
	local ok, lib = pcall(GetLibQuestieDB or error, 6, "OptixMap")
	local Z
	if QuestieLoader then
		local ok2, z = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")
		if ok2 then Z = z end
	end
	local flag = ok and lib and lib.Enum and lib.Enum.npcFlags and lib.Enum.npcFlags.FLIGHT_MASTER
	if not (ok and lib and lib.Npc and lib.Npc.GetAllIds and Z and Z.GetUiMapIdByAreaId and flag) then
		mastersState = "none"
		return
	end
	mastersState = "building"
	local co = coroutine.create(function()
		local out, rects, n = {}, {}, 0
		local band = bit and bit.band or function(a, b) return math.floor(a / b) % 2 == 1 and b or 0 end
		for _, id in ipairs(lib.Npc.GetAllIds()) do
			local fl = lib.Npc.npcFlags(id)
			if fl and band(fl, flag) ~= 0 then
				for area, pts in pairs(lib.Npc.spawns(id) or {}) do
					local r = rects[area]
					if r == nil then
						local okU, ui = pcall(Z.GetUiMapIdByAreaId, Z, area)
						r = okU and ui and G.Rect(ui) or false
						rects[area] = r
					end
					if r then
						for _, xy in ipairs(pts) do
							if xy[1] and xy[1] >= 0 then
								local wn, ww = G.FromMap(r, xy[1] / 100, xy[2] / 100)
								local t = out[r.inst] or {}
								out[r.inst] = t
								t[#t + 1] = wn t[#t + 1] = ww
							end
						end
					end
				end
			end
			n = n + 1
			if n % 500 == 0 then coroutine.yield() end
		end
		return out
	end)
	local tick
	tick = C_Timer.NewTicker(0, function()
		local okR, res = coroutine.resume(co)
		if not okR or coroutine.status(co) == "dead" then
			tick:Cancel()
			if okR and type(res) == "table" then masters = res mastersState = "done" else mastersState = "none" end
			P.Refresh()
		end
	end)
end

-- does a flight point have a flight master by it (within 80 yards)?
local function HasMaster(inst, n, w)
	local list = masters and masters[inst]
	if not list then return mastersState ~= "done" end    -- no data (yet): show it
	for k = 1, #list, 2 do
		local dn, dw = list[k] - n, list[k + 1] - w
		if dn * dn + dw * dw < 6400 then return true end
	end
	return false
end

P.HasMaster, P.BuildMasters = HasMaster, BuildMasters

local myFaction
local function FactionOK(f)
	if not f or f == 0 then return true end
	myFaction = myFaction or UnitFactionGroup("player")
	local fe = Enum and Enum.FlightPathFaction
	if fe then
		if f == fe.Horde then return myFaction == "Horde" end
		if f == fe.Alliance then return myFaction == "Alliance" end
		return true
	end
	return (f == 1 and myFaction == "Horde") or (f == 2 and myFaction == "Alliance")
end

local function CharKey() return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?") end

local function TaxiTip(pin)
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:SetText(pin.data.name, 1, 1, 1)
	GameTooltip:AddLine(pin.data.known and "Flight path you know" or "Flight path you haven't found yet", pin.data.known and 0.3 or 0.7, pin.data.known and 1 or 0.7, pin.data.known and 0.3 or 0.7)
	GameTooltip:Show()
end

P.AddLayer({ key = "flights", label = "Flight paths", Enabled = function() return ns.db.show.flights and not view.dungeon end,
	Collect = function(add, box)
		if not view.cont then return end
		local known = ns.db.taxi[CharKey()] or {}
		BuildMasters()
		local inst = view.inst
		for _, t in ipairs(Taxis(view.cont)) do
			local k = known[t[1]]
			if FactionOK(t[4]) and In(box, t[2], t[3]) and (k or HasMaster(inst, t[2], t[3])) then
				if k then
					add(t[2], t[3], "Interface\\Minimap\\Tracking\\FlightMaster", 18, 1, 1, 1, TaxiTip, { name = t[1], known = true })
				else
					add(t[2], t[3], "Interface\\Minimap\\Tracking\\FlightMaster", 13, 0.45, 0.45, 0.45, TaxiTip, { name = t[1] })
				end
			end
		end
	end })

-- learn which flight paths you know whenever you talk to a flight master
local tev = CreateFrame("Frame")
tev:RegisterEvent("TAXIMAP_OPENED")
tev:SetScript("OnEvent", function()
	if not ns.db or not NumTaxiNodes then return end
	local key = CharKey()
	ns.db.taxi[key] = ns.db.taxi[key] or {}
	for i = 1, NumTaxiNodes() do
		local name, kind = TaxiNodeName(i), TaxiNodeGetType(i)
		if name and (kind == "CURRENT" or kind == "REACHABLE") then ns.db.taxi[key][name] = true end
	end
	P.Refresh()
end)

---------------------------------------------------------------------------
-- Herbs, ore and fishing pools: every spawn point QuestieDB knows
---------------------------------------------------------------------------
local HERBS = {
	{ "Peacebloom", 1 }, { "Silverleaf", 1 }, { "Earthroot", 15 }, { "Mageroyal", 50 }, { "Briarthorn", 70 },
	{ "Stranglekelp", 85 }, { "Bruiseweed", 100 }, { "Wild Steelbloom", 115 }, { "Grave Moss", 120 },
	{ "Kingsblood", 125 }, { "Liferoot", 150 }, { "Fadeleaf", 160 }, { "Goldthorn", 170 },
	{ "Khadgar's Whisker", 185 }, { "Wintersbite", 195 }, { "Firebloom", 205 }, { "Purple Lotus", 210 },
	{ "Arthas' Tears", 220 }, { "Sungrass", 230 }, { "Blindweed", 235 }, { "Ghost Mushroom", 245 },
	{ "Gromsblood", 250 }, { "Golden Sansam", 260 }, { "Dreamfoil", 270 }, { "Mountain Silversage", 280 },
	{ "Plaguebloom", 285 }, { "Icecap", 290 }, { "Bloodvine", 300 }, { "Black Lotus", 300 },
}
local ORE = {
	{ "Copper Vein", 1 }, { "Tin Vein", 65 }, { "Incendicite Mineral Vein", 65 }, { "Silver Vein", 75 },
	{ "Ooze Covered Silver Vein", 75 }, { "Lesser Bloodstone Deposit", 75 }, { "Iron Deposit", 125 },
	{ "Indurium Mineral Vein", 150 }, { "Gold Vein", 155 }, { "Ooze Covered Gold Vein", 155 },
	{ "Mithril Deposit", 175 }, { "Ooze Covered Mithril Deposit", 175 }, { "Truesilver Deposit", 230 },
	{ "Ooze Covered Truesilver Deposit", 230 }, { "Dark Iron Deposit", 230 }, { "Small Thorium Vein", 245 },
	{ "Ooze Covered Thorium Vein", 245 }, { "Rich Thorium Vein", 275 }, { "Ooze Covered Rich Thorium Vein", 275 },
	{ "Hakkari Thorium Vein", 275 },
}
local POOLS = {
	{ "Floating Wreckage", 1 }, { "Floating Debris", 1 }, { "School of Deviate Fish", 1 }, { "Sagefish School", 1 },
	{ "Oily Blackmouth School", 1 }, { "Firefin Snapper School", 1 }, { "Greater Sagefish School", 1 },
	{ "Muddy Churning Waters", 1 }, { "Stonescale Eel Swarm", 1 }, { "Patch of Elemental Water", 1 },
	{ "Bloodsail Wreckage", 1 }, { "Schooner Wreckage", 1 }, { "Waterlogged Wreckage", 1 },
}
local KINDS = {
	herbs = { list = HERBS, skill = "Herbalism", tex = "Interface\\Icons\\INV_Misc_Flower_02", label = "Herbs" },
	ore = { list = ORE, skill = "Mining", tex = "Interface\\Icons\\INV_Ore_Copper_01", label = "Ore" },
	pools = { list = POOLS, skill = "Fishing", tex = "Interface\\Icons\\INV_Misc_Fish_02", label = "Fishing pools" },
}

-- your skill in a profession (nil if you don't have it)
local function Skill(name)
	if GetNumSkillLines and GetSkillLineInfo then
		for i = 1, GetNumSkillLines() do
			local n, header, _, rank = GetSkillLineInfo(i)
			if not header and n == name then return rank end
		end
	end
	if GetProfessions and GetProfessionInfo then
		for _, idx in ipairs({ GetProfessions() }) do
			if idx then
				local n, _, rank = GetProfessionInfo(idx)
				if n == name then return rank end
			end
		end
	end
end

local QDB, ZoneDB
local function DB()
	if QDB then return QDB end
	if GetLibQuestieDB then
		local ok, lib = pcall(GetLibQuestieDB, 6, "OptixMap")
		if ok and lib then QDB = lib end
	end
	if QuestieLoader then
		local ok, z = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")
		if ok then ZoneDB = z end
	end
	return QDB
end

-- spawn points, built once per kind and instance: flat { n, w, skill, nameIndex, ... }
local spawnCache = {}
local building = {}
local function Build(kind)
	local lib = DB()
	if not lib or not lib.Object or not ZoneDB then return nil end
	local K = KINDS[kind]
	local byInst = {}
	for idx, e in ipairs(K.list) do
		local ids = lib.Object.IdsByName(e[1])
		for _, id in ipairs(ids or {}) do
			local spawns = lib.Object.spawns(id)
			for area, pts in pairs(spawns or {}) do
				local ui = ZoneDB.GetUiMapIdByAreaId and ZoneDB:GetUiMapIdByAreaId(area)
				local r = ui and G.Rect(ui)
				if r then
					local t = byInst[r.inst] or {}
					byInst[r.inst] = t
					for _, xy in ipairs(pts) do
						if xy[1] and xy[1] >= 0 then
							local n, w = G.FromMap(r, xy[1] / 100, xy[2] / 100)
							t[#t + 1] = n t[#t + 1] = w t[#t + 1] = idx
						end
					end
				end
			end
		end
	end
	return byInst
end

-- QuestieDB's name index is a pass over every object: build it in the background, once
local function EnsureIndex(kind, after)
	local lib = DB()
	if not lib or not lib.Object then return end
	if spawnCache[kind] or building[kind] then return end
	building[kind] = true
	local co = coroutine.create(function()
		if lib.Object.BuildNameIndexAsync then lib.Object.BuildNameIndexAsync(300) else lib.Object.BuildNameIndex() end
		spawnCache[kind] = Build(kind) or {}
	end)
	local ticker
	ticker = C_Timer.NewTicker(0, function()
		local ok, err = coroutine.resume(co)
		if not ok or coroutine.status(co) == "dead" then
			ticker:Cancel()
			building[kind] = nil
			if not ok then spawnCache[kind] = {} if ns.debug then ns.Print(tostring(err)) end end
			if after then after() end
		end
	end)
end

local function GatherTip(pin)
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:SetText(pin.data.name, 1, 1, 1)
	local col = pin.data.can and "|cff40ff40" or "|cffff6060"
	GameTooltip:AddLine(col .. "Needs " .. pin.data.need .. " " .. pin.data.skill .. "|r")
	GameTooltip:Show()
end

local function GatherLayer(kind)
	local K = KINDS[kind]
	P.AddLayer({ key = kind, label = K.label, minTile = 64,
		Enabled = function()
			local mode = ns.db.show[kind]
			if mode == false then return false end
			if mode == "auto" and not Skill(K.skill) then return false end
			return not view.dungeon
		end,
		Collect = function(add, box)
			local cache = spawnCache[kind]
			if not cache then EnsureIndex(kind, P.Refresh) return end
			local t = cache[box.inst]
			if not t then return end
			local skill = Skill(K.skill) or 0
			for i = 1, #t, 3 do
				local n, w = t[i], t[i + 1]
				if n <= box.n0 and n >= box.n1 and w <= box.w0 and w >= box.w1 then
					local e = K.list[t[i + 2]]
					local can = kind == "pools" or e[2] <= skill
					if can or e[2] <= skill + 50 or ns.db.show[kind] == true then
						add(n, w, K.tex, 14, can and 1 or 0.55, can and 1 or 0.55, can and 1 or 0.55, GatherTip,
							{ name = e[1], need = e[2], skill = K.skill, can = can })
					end
				end
			end
		end })
end
GatherLayer("herbs")
GatherLayer("ore")
GatherLayer("pools")

---------------------------------------------------------------------------
-- Boats and zeppelins: where they leave from and where they go (Data/Transports.lua)
---------------------------------------------------------------------------
local CONT = { [0] = 1415, [1] = 1414 }
local INST_NAME = { [0] = "Eastern Kingdoms", [1] = "Kalimdor", [2991] = "Zephras Isle" }

local function TransportTip(pin)
	local d = pin.data
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:SetText((d.kind == "zeppelin" and "Zeppelin" or "Boat") .. " at " .. d.here, 1, 1, 1)
	for _, s in ipairs(d.to) do
		GameTooltip:AddLine("to " .. s[1] .. (s[2] ~= d.inst and INST_NAME[s[2]] and ("  |cff9d9d9d(" .. INST_NAME[s[2]] .. ")|r") or ""), 0.4, 0.8, 1)
	end
	if d.faction == "A" then GameTooltip:AddLine("Alliance", 0.4, 0.6, 1)
	elseif d.faction == "H" then GameTooltip:AddLine("Horde", 1, 0.3, 0.3) end
	if d.click then GameTooltip:AddLine("Click to see where it goes", 0.6, 0.6, 0.6) end
	GameTooltip:Show()
end

-- show the far end of a route: its continent, centered on that dock
local function GoTo(stop)
	local cont = CONT[stop[2]]
	if not cont or not ns.ShowMap then return end
	ns.db.follow = false
	ns.ShowMap(cont)
	view.n, view.w = stop[3], stop[4]
	ns.SetZoom(0.3)
end

P.AddLayer({ key = "transports", label = "Boats and zeppelins", Enabled = function() return ns.db.show.transports ~= false and not view.dungeon end,
	Collect = function(add, box)
		local me = UnitFactionGroup("player")
		for _, r in ipairs(ns.Transports or {}) do
			local ok = r.faction == "AH" or (r.faction == "A" and me == "Alliance") or (r.faction == "H" and me == "Horde")
			if ok then
				local col = r.kind == "zeppelin" and { 1, 0.75, 0.35 } or { 0.55, 0.85, 1 }
				for i, s in ipairs(r.stops) do
					if s[2] == box.inst then
						-- the route on this continent: a line to the next stop that's on it too
						local nx = r.stops[i + 1]
						if nx and nx[2] == box.inst then AddLine(s[3], s[4], nx[3], nx[4], col[1], col[2], col[3], 0.55, 2) end
						if In(box, s[3], s[4]) then
							local to, far = {}, nil
							for j, o in ipairs(r.stops) do
								if j ~= i then
									to[#to + 1] = o
									if not far and o[2] ~= box.inst then far = o end
								end
							end
							local dest = to[1]
							local d = { kind = r.kind, here = s[1], inst = box.inst, to = to, faction = r.faction,
								label = "to " .. (#to > 1 and (to[1][1] .. ", " .. to[2][1]) or dest[1]) }
							if far and CONT[far[2]] then d.click = function() GoTo(far) end
							elseif dest and CONT[dest[2]] then d.click = function() GoTo(dest) end end
							add(s[3], s[4], "Interface\\AddOns\\OptixMap\\Media\\" .. (r.kind == "zeppelin" and "Zeppelin" or "Boat"), 26, 1, 1, 1, TransportTip, d)
						end
					end
				end
			end
		end
	end })

---------------------------------------------------------------------------
-- Questie's pins change as quests move on: look again every few seconds while open
---------------------------------------------------------------------------
local qsig = 0
C_Timer.NewTicker(3, function()
	if not (ns.frame and ns.frame:IsShown()) then return end
	local Q = QMap or QuestieModules()
	if not Q or not Q.questIdFrames then return end
	local n = 0
	for id, names in pairs(Q.questIdFrames) do
		for _ in pairs(names) do n = n + 1 end
		n = n + id % 997
	end
	if n ~= qsig then qsig = n P.Refresh() end
end)

-- the Show menu
function P.Menu(owner)
	local function toggle(key, auto)
		return function()
			local v = ns.db.show[key]
			if auto then
				ns.db.show[key] = (v == "auto" and true) or (v == true and false) or "auto"
			else
				ns.db.show[key] = not v
			end
			P.Refresh()
			if ns.Redraw then ns.Redraw() end
		end
	end
	local function label(key, text, auto)
		local v = ns.db.show[key]
		if auto then return text .. ": " .. ((v == "auto" and "if you have the skill") or (v and "always") or "off") end
		return text
	end
	if MenuUtil and MenuUtil.CreateContextMenu then
		MenuUtil.CreateContextMenu(owner, function(_, root)
			root:CreateTitle("Show on the map")
			root:CreateCheckbox("Quests (Questie)", function() return ns.db.show.quests end, toggle("quests"))
			root:CreateCheckbox("Flight paths", function() return ns.db.show.flights end, toggle("flights"))
			root:CreateCheckbox("Boats and zeppelins", function() return ns.db.show.transports ~= false end, function() ns.db.show.transports = ns.db.show.transports == false P.Refresh() end)
			root:CreateButton(label("herbs", "Herbs", true), toggle("herbs", true))
			root:CreateButton(label("ore", "Ore", true), toggle("ore", true))
			root:CreateButton(label("pools", "Fishing pools", true), toggle("pools", true))
			root:CreateCheckbox("Zone names", function() return ns.db.labels end, function() ns.db.labels = not ns.db.labels ns.Redraw() end)
			root:CreateCheckbox("Boss names", function() return ns.db.bossNames ~= false end, function() ns.db.bossNames = ns.db.bossNames == false ns.Redraw() end)
			root:CreateCheckbox("Terrain close up", function() return ns.db.terrain end, function() ns.db.terrain = not ns.db.terrain ns.Redraw() end)
		end)
	else
		ns.Print("/omap quests, /omap flights, /omap herbs, /omap ore, /omap pools switch each on and off.")
	end
end
