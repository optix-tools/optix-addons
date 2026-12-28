-- Optix Map: dungeon and raid maps, with you on them live.
-- Each floor's picture is laid over the world box the game's own map tables give it
-- (Data/Dungeons.lua), so your arrow, your group and the bosses sit where they really are,
-- exactly as on the open-world map. The floor follows you as you move between levels.
local _, ns = ...
local G = ns.Geo
local view = ns.view
local D = {}
ns.Dungeon = D

-- WoW Forever's new instances: the floor maps players drew for OpenMap, read from OpenMap's folder
-- when it's installed (enabled or not). They have no place in the world, so each floor gets a
-- plain box of its own; the floor you're on is found by its name and your subzone.
do
	local A = C_AddOns or {}
	local info = A.GetAddOnInfo or GetAddOnInfo
	local ok, name, _, _, _, reason = pcall(info, "OpenMap")
	if ok and name and reason ~= "MISSING" and ns.DrawnDungeons then
		for inst, d in pairs(ns.DrawnDungeons) do
			if not ns.Dungeons[inst] then
				local floors = {}
				for _, f in ipairs(d.floors) do
					floors[#floors + 1] = { name = f.name or d.name, subzones = f.subzones, cols = 4, lw = 1002, lh = 668, tw = 256, th = 256,
						tiles = f.tiles, regions = { { 0, 0, 1, 1, 0, 0, -1e9, 668, 1002, 1e9, 0 } }, bosses = {} }
				end
				ns.Dungeons[inst] = { name = d.name, area = d.area, bossList = d.bossList, credit = d.credit, drawn = true, floors = floors }
			end
		end
	end
end

local GIANT = 10000          -- a region this wide is a catch-all, used only when nothing else fits
local floorRects, floorPieces = {}, {}
local manualFloor            -- a floor you picked by hand, kept until you move off it
local status = ""

-- the world box of a whole floor picture, from any one of its regions
local function FloorRect(inst, i)
	local key = inst * 100 + i
	if floorRects[key] ~= nil then return floorRects[key] or nil end
	local fl = ns.Dungeons[inst].floors[i]
	local pick
	for _, g in ipairs(fl.regions) do
		if g[8] - g[5] < GIANT and g[9] - g[6] < GIANT and g[3] > g[1] and g[4] > g[2] then pick = g break end
	end
	pick = pick or fl.regions[1]
	local r = false
	if pick then
		local uMin, vMin, uMax, vMax, minN, minW, _, maxN, maxW = unpack(pick)
		local ypw = (maxW - minW) / (uMax - uMin)
		local ypn = (maxN - minN) / (vMax - vMin)
		local W0, N0 = maxW + uMin * ypw, maxN + vMin * ypn
		r = { N0 = N0, N1 = N0 - ypn, W0 = W0, W1 = W0 - ypw, inst = inst }
	end
	floorRects[key] = r
	return r or nil
end

local function Pieces(inst, i)
	local key = inst * 100 + i
	local p = floorPieces[key]
	if p then return p end
	local fl = ns.Dungeons[inst].floors[i]
	p = ns.Pieces(FloorRect(inst, i), fl.lw, fl.lh, fl.tw, fl.th, fl.tiles, fl.cols)
	floorPieces[key] = p
	return p
end

-- the instance you're in, if Optix Map has its map
local function Here()
	if not IsInInstance() then return nil end
	local _, _, _, _, _, _, _, inst = GetInstanceInfo()
	if inst and G.Clean(inst) and ns.Dungeons[inst] then return inst end
end

local areaNames = {}
local function AreaName(id)
	if not id or id == 0 then return nil end
	if areaNames[id] == nil then
		local ok, name = pcall(C_Map.GetAreaInfo, id)
		areaNames[id] = (ok and name) or false
	end
	return areaNames[id] or nil
end

-- does this floor go by the name of the subzone you're in?
local function NamedHere(fl)
	local sub = GetSubZoneText() or ""
	local mini = GetMinimapZoneText() or ""
	local function same(x) return x and x ~= "" and (x == sub or x == mini) end
	if same(fl.name) then return true end
	for _, z in ipairs(fl.subzones or {}) do if same(z) then return true end end
	for _, g in ipairs(fl.regions) do
		if same(AreaName(g[11])) then return true end
	end
end

-- which floor you're on: the floors whose box holds you, then the one named for your
-- subzone, then the one already showing, then the first
local function FloorHere(inst)
	local floors = ns.Dungeons[inst].floors
	if #floors == 1 then return 1 end
	local n, w, pinst, z = G.Player()
	local cands = {}
	if n and pinst == inst then
		for pass = 1, 2 do
			for i, fl in ipairs(floors) do
				for _, g in ipairs(fl.regions) do
					local giant = g[8] - g[5] >= GIANT
					if (pass == 2) == giant and n >= g[5] and n <= g[8] and w >= g[6] and w <= g[9] and (not z or (z >= g[7] and z <= g[10])) then
						cands[#cands + 1] = i
						break
					end
				end
			end
			if #cands > 0 then break end
		end
	end
	if #cands == 0 then for i = 1, #floors do cands[i] = i end end
	if #cands == 1 then return cands[1] end
	for _, i in ipairs(cands) do if NamedHere(floors[i]) then return i end end
	if manualFloor then for _, i in ipairs(cands) do if i == manualFloor then return i end end end
	if view.dungeon and view.dungeon.inst == inst then
		for _, i in ipairs(cands) do if i == view.dungeon.floor then return i end end
	end
	return cands[1]
end

---------------------------------------------------------------------------
-- Showing a floor
---------------------------------------------------------------------------
local bosses = {}
local function DrawBosses()
	local n = 0
	local d = view.dungeon
	if d then
		local fl = ns.Dungeons[d.inst].floors[d.floor]
		local r = FloorRect(d.inst, d.floor)
		for _, b in ipairs(r and fl.bosses or {}) do
		if ns.Boss and not ns.Boss.Valid(d.inst, b[1], b[4]) then
			-- (a journal boss WoW Forever doesn't have here: no pin)
		else
			n = n + 1
			local pin = bosses[n]
			if not pin then
				pin = CreateFrame("Frame", nil, ns.pinLayer)
				pin:SetSize(20, 20)
				pin.icon = pin:CreateTexture(nil, "ARTWORK")
				pin.icon:SetAllPoints()
				pin.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
				pin.label = OptixKit:Text(pin, "semi", 11, OptixKit.C.gold, "OVERLAY")
				pin.label:SetPoint("TOP", pin, "BOTTOM", 0, -1)
				pin.label:SetShadowOffset(1, -1)
				pin:EnableMouse(true)
				pin.glow = pin:CreateTexture(nil, "BACKGROUND")
				pin.glow:SetPoint("CENTER")
				pin.glow:SetSize(40, 40)
				pin.glow:SetTexture("Interface\\Minimap\\Ping\\ping4")
				pin.glow:SetBlendMode("ADD")
				pin.glow:Hide()
				pin:SetScript("OnEnter", function(s)
					s.glow:Show()
					if ns.Boss and view.dungeon then ns.Boss.Card(s, view.dungeon.inst, s.name)
					else
						GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
						GameTooltip:SetText(s.name, 1, 0.82, 0)
						GameTooltip:Show()
					end
				end)
				pin:SetScript("OnLeave", function(s) s.glow:Hide() end)
				pin:SetScript("OnMouseUp", function(s) if ns.Boss and view.dungeon then ns.Boss.Card(s, view.dungeon.inst, s.name, true) end end)
				bosses[n] = pin
			end
			local bn, bw = G.FromMap(r, b[2], b[3])
			pin.name = b[1]
			pin.label:SetText(b[1])
			pin.label:SetShown(ns.db.bossNames ~= false)
			pin:ClearAllPoints()
			pin:SetPoint("CENTER", ns.canvas, "CENTER", (view.w - bw) * view.ppy, (bn - view.n) * view.ppy)
			pin:Show()
		end
		end
	end
	for i = n + 1, #bosses do bosses[i]:Hide() end
end

-- the floor bar over the map: < name (2 of 4) >
local bar = CreateFrame("Frame", nil, ns.topLayer, "BackdropTemplate")
bar:SetPoint("TOP", ns.canvas, "TOP", 0, -6)
bar:SetSize(300, 26)
OptixKit:SkinPanel(bar, { accent = { 0.498, 0.839, 0.690 }, radius = 8, stars = false, glow = false, alpha = 0.85 })
bar:Hide()
local barText = OptixKit:Text(bar, "semi", 13, OptixKit.C.gold, "OVERLAY")
barText:SetPoint("CENTER")
local function Arrow(dir, point, x)
	local b = CreateFrame("Button", nil, bar)
	b:SetSize(24, 24)
	b:SetPoint(point, x, 0)
	b:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. dir .. "Page-Up")
	b:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. dir .. "Page-Down")
	b:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. dir .. "Page-Disabled")
	b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	return b
end
local prev = Arrow("Prev", "LEFT", 2)
local nextB = Arrow("Next", "RIGHT", -2)

---------------------------------------------------------------------------
-- The Bosses panel: every boss of the dungeon, hover for its details, click to find it
---------------------------------------------------------------------------
local panel = CreateFrame("Frame", nil, ns.topLayer, "BackdropTemplate")
panel:SetPoint("TOPLEFT", ns.canvas, "TOPLEFT", 8, -8)
panel:SetWidth(200)
OptixKit:SkinPanel(panel, { accent = { 0.498, 0.839, 0.690 }, radius = 8, glow = false, alpha = 0.88 })
panel:Hide()
if ns.Boss then ns.Boss.cardAnchor = panel end
local ptitle = OptixKit:Text(panel, "semi", 13, OptixKit.C.gold, "OVERLAY")
ptitle:SetPoint("TOPLEFT", 8, -6)
ptitle:SetText("Bosses")
local rows = {}
local flash

local function Row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, panel)
	r:SetSize(188, 18)
	r:SetPoint("TOPLEFT", 6, -24 - (i - 1) * 18)
	r.text = OptixKit:Text(r, "body", 11, OptixKit.C.body, "OVERLAY")
	r.text:SetPoint("LEFT", 2, 0)
	r.text:SetPoint("RIGHT", -34, 0)
	r.text:SetJustifyH("LEFT")
	r.text:SetWordWrap(false)
	r.lvl = OptixKit:Text(r, "body", 11, OptixKit.C.dim, "OVERLAY")
	r.lvl:SetPoint("RIGHT", -2, 0)
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(0.36, 0.67, 1, 0.22)
	r:SetScript("OnEnter", function(self)
		if ns.Boss and view.dungeon then ns.Boss.Card(self, view.dungeon.inst, self.name) end
		for _, p in ipairs(bosses) do if p:IsShown() and p.name == self.name then p.glow:Show() end end
	end)
	r:SetScript("OnLeave", function()
		GameTooltip:Hide()
		for _, p in ipairs(bosses) do p.glow:Hide() end
	end)
	r:SetScript("OnClick", function(self)
		local d = view.dungeon
		if ns.Boss and d then ns.Boss.Card(self, d.inst, self.name, true) end
		if d and self.floor and self.floor ~= d.floor then
			manualFloor = self.floor
			D.ShowFloor(d.inst, self.floor)
		end
	end)
	rows[i] = r
	return r
end

function D.FillPanel()
	local d = view.dungeon
	if not d or ns.db.bossPanel == false then panel:Hide() return end
	local n = 0
	for _, e in ipairs(ns.Boss and ns.Boss.Names(d.inst) or {}) do
		if not ns.Boss or ns.Boss.Valid(d.inst, e.name, e.journal) then
			n = n + 1
			local r = Row(n)
			r.name, r.floor = e.name, e.floor
			local b = ns.Boss and ns.Boss.Get(d.inst, e.name)
			local here = e.floor == d.floor
			r.text:SetText((here and "|cffffd200" or (e.floor and "|cffd0d0d0" or "|cff9d9d9d")) .. e.name .. "|r")
			r.lvl:SetText(b and b.hi and tostring(b.hi) or "")
			r:Show()
		end
	end
	for i = n + 1, #rows do rows[i]:Hide() end
	if n == 0 then panel:Hide() return end
	panel:SetHeight(30 + n * 18)
	panel:Show()
end

function D.ShowFloor(inst, i, centerOnPlayer)
	local data = ns.Dungeons[inst]
	if not data or not data.floors[i] then return false end
	local r = FloorRect(inst, i)
	if not r then return false end
	local changed = not view.dungeon or view.dungeon.inst ~= inst or view.dungeon.floor ~= i
	view.dungeon = { inst = inst, floor = i }
	view.world = nil
	view.cont, view.inst, view.rect = nil, inst, r
	view.art = Pieces(inst, i)
	local n, w, pinst = G.Player()
	if centerOnPlayer and n and pinst == inst then
		view.n, view.w = n, w
	elseif changed or not centerOnPlayer then
		view.n, view.w = (r.N0 + r.N1) / 2, (r.W0 + r.W1) / 2
	end
	if changed then ns.SetZoom(ns.Fit(r)) end
	local floors = data.floors
	barText:SetText(#floors > 1 and string.format("%s  |cff9d9d9d(%d of %d)|r", floors[i].name, i, #floors) or floors[i].name)
	bar:SetWidth(math.max(220, (barText:GetStringWidth() or 150) + 70))
	prev:SetEnabled(i > 1)
	nextB:SetEnabled(i < #floors)
	prev:SetShown(#floors > 1)
	nextB:SetShown(#floors > 1)
	bar:Show()
	if ns.Boss then ns.Boss.Prepare(inst) end
	D.FillPanel()
	view.dirty = true
	return true
end

prev:SetScript("OnClick", function()
	local d = view.dungeon
	if d and d.floor > 1 then manualFloor = d.floor - 1 D.ShowFloor(d.inst, d.floor - 1) end
end)
nextB:SetScript("OnClick", function()
	local d = view.dungeon
	if d and d.floor < #ns.Dungeons[d.inst].floors then manualFloor = d.floor + 1 D.ShowFloor(d.inst, d.floor + 1) end
end)

-- leaving a dungeon's map (for a continent) hides its bar
function ns.OnMapChanged()
	bar:Hide()
	panel:Hide()
	if ns.Boss and ns.Boss.Close then ns.Boss.Close() end
	manualFloor = nil
	for _, p in ipairs(bosses) do p:Hide() end
end

-- called by Map.lua when following: inside a mapped dungeon, show its floor
function D.Locate(centerOnPlayer)
	local inst = Here()
	if not inst then return false end
	return D.ShowFloor(inst, FloorHere(inst), centerOnPlayer)
end

-- every half second while the map is open: keep the floor you're on showing
local acc = 0
function D.Tick(elapsed)
	acc = acc + elapsed
	if acc < 0.5 then return end
	acc = 0
	local inst = Here()
	if not inst then
		if view.dungeon and (ns.db.follow or view.dungeon.auto) then ns.Locate(true) end
		return
	end
	if not ns.db.follow and view.dungeon and view.dungeon.inst ~= inst then return end
	local want = FloorHere(inst)
	if manualFloor and want ~= manualFloor then manualFloor = nil end
	if not view.dungeon or view.dungeon.inst ~= inst or view.dungeon.floor ~= want then
		local auto = not view.dungeon or view.dungeon.inst ~= inst or view.dungeon.auto
		D.ShowFloor(inst, want, ns.db.follow or auto)
		view.dungeon.auto = auto
	end
	local n = G.Player()
	if n then status = "" else status = "|cffff9060The game isn't giving your position in here, so the floor follows your subzone.|r" end
end

function D.Status()
	local d = view.dungeon
	if not d then return "" end
	local data = ns.Dungeons[d.inst]
	local name = data.name .. (data.credit and ("   |cff9d9d9dmap drawn by " .. data.credit .. " for OpenMap|r") or "")
	local here = Here() == d.inst
	return name .. (here and "" or "  |cff9d9d9d(you're not inside)|r") .. (here and status ~= "" and ("   " .. status) or "")
end

-- the Dungeons button: every map, by name
function D.Menu(owner)
	local list = {}
	for inst, data in pairs(ns.Dungeons) do list[#list + 1] = { inst = inst, name = data.name } end
	table.sort(list, function(a, b) return a.name < b.name end)
	local function open(inst)
		ns.db.follow = false
		D.ShowFloor(inst, 1)
	end
	if MenuUtil and MenuUtil.CreateContextMenu then
		MenuUtil.CreateContextMenu(owner, function(_, root)
			root:CreateTitle("Dungeons and raids")
			for _, e in ipairs(list) do root:CreateButton(e.name, function() open(e.inst) end) end
		end)
	else
		-- no menu system: step through them
		local cur = view.dungeon and view.dungeon.inst
		local pick = list[1]
		for k, e in ipairs(list) do if e.inst == cur then pick = list[k % #list + 1] break end end
		open(pick.inst)
	end
end

-- boss pins follow the view
local prevRedraw = ns.OnRedraw
function ns.OnRedraw(v)
	if prevRedraw then prevRedraw(v) end
	DrawBosses()
end

-- once a dungeon's bosses are worked out, fill in levels and the journal's bosses
if ns.Boss then
	ns.Boss.OnReady = function(inst)
		if view.dungeon and view.dungeon.inst == inst then D.FillPanel() view.dirty = true end
	end
end
