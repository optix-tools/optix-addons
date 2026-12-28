-- Optix Map: the window, the terrain and the player.
-- Everything is drawn in world yards (Geometry.lua). Only what's on screen is drawn, from a
-- pool of textures that's reused as you pan and zoom, and nothing runs while the map is closed.
local _, ns = ...
local G = ns.Geo
local TILE = G.TILE
local floor, max, min = math.floor, math.max, math.min

local EK, KALIMDOR = 1415, 1414
local TILE_FROM = 48        -- show the game's terrain tiles once a tile is this many pixels wide
local TILE_MAX = 480        -- and never more than this many at once (a big window needs more)
local MAX_PPY = 2.4         -- deepest zoom, pixels per yard
local SEA_FAR = { 0.10, 0.16, 0.21 }      -- around Blizzard's painted map
local SEA_DARK = { 0.086, 0.094, 0.090 }  -- the terrain's own sea floor (water layer off)
local SEA_NEAR = { 16 / 255, 58 / 255, 110 / 255 }  -- deep sea, under the sea texture while it loads
local SEA_TEX = "Interface\\AddOns\\OptixMap\\Media\\Water\\Sea"   -- repeats every 4 terrain tiles
-- the water layer's colors (Data/Water.lua's kinds): r, g, b, alpha
local WATER = {
	{ 28 / 255, 74 / 255, 112 / 255, 0.93 },  -- ocean
	{ 40 / 255, 98 / 255, 140 / 255, 0.82 },  -- lakes and rivers
	{ 78 / 255, 92 / 255, 40 / 255, 0.80 },   -- green swamp
	{ 96 / 255, 78 / 255, 44 / 255, 0.80 },   -- brown swamp, dirty water
	{ 230 / 255, 80 / 255, 15 / 255, 0.90 },  -- lava
	{ 60 / 255, 190 / 255, 40 / 255, 0.85 },  -- fel and slime
	{ 18 / 255, 18 / 255, 22 / 255, 0.90 },   -- tar
}
local SHEET = "Interface\\AddOns\\OptixMap\\Media\\Water\\Water"

local view = { cont = nil, inst = nil, n = 0, w = 0, ppy = 0.05, dirty = true }
ns.view = view

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local f = CreateFrame("Frame", "OptixMapFrame", UIParent, "BackdropTemplate")
f:Hide()
f:SetFrameStrata("DIALOG")
f:SetToplevel(true)
f:SetClampedToScreen(true)
f:SetMovable(true)
f:SetResizable(true)
if f.SetResizeBounds then f:SetResizeBounds(480, 320) elseif f.SetMinResize then f:SetMinResize(480, 320) end
f:EnableMouse(true)
local K = OptixKit
local ACCENT = { 0.498, 0.839, 0.690 }   -- Map's green, from its logo
local BAR = 40                           -- the header band
ns.BAR = BAR
f:SetScript("OnDragStop", function()
	local p, _, rp, x, y = f:GetPoint()
	ns.db.point = { p, rp, x, y }
	ns.movedAside = false          -- where you put it is where it stays
end)
local bar = K:SkinWindow(f, { accent = ACCENT, title = "Map", head = BAR, radius = 8 })
if K.EscapeClose then K:EscapeClose(f) end
local title = bar.title
local where = K:Text(bar, "body", 12, K.C.muted)
where:SetPoint("LEFT", title, "RIGHT", 14, -1)
local close = bar.close
close:SetSize(26, 26)
close:SetScript("OnClick", function() f:Hide() end)

local function Btn(label, w, tip, onClick)
	local b = K:Button(bar, label, onClick, w + 4, false)
	b:SetHeight(24)
	b.SetText = function(self, t) self.text:SetText(t) end
	if tip then
		b:HookScript("OnEnter", function(s) GameTooltip:SetOwner(s, "ANCHOR_BOTTOM") GameTooltip:SetText(tip, 1, 1, 1, 1, true) GameTooltip:Show() end)
		b:HookScript("OnLeave", function() GameTooltip:Hide() end)
	end
	return b
end

-- status line under the map: what's under the cursor
local foot = K:Text(f, "body", 11, K.C.body)
foot:SetPoint("BOTTOMLEFT", 10, 7)
foot:SetJustifyH("LEFT")
local footR = K:Text(f, "body", 11, K.C.dim)
footR:SetPoint("BOTTOMRIGHT", -24, 7)
footR:SetText("Scroll or click a zone to zoom in, drag to move, right-click for waypoints and notes")
-- how far in you are, beside the hint
local zoomFS = K:Text(f, "body", 11, K.C.muted)
zoomFS:SetPoint("RIGHT", footR, "LEFT", -16, 0)
zoomFS:SetJustifyH("RIGHT")

local grip = CreateFrame("Button", nil, f)
grip:SetSize(16, 16)
grip:SetPoint("BOTTOMRIGHT", -2, 2)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
grip:SetScript("OnMouseUp", function()
	f:StopMovingOrSizing()
	ns.db.width, ns.db.height = f:GetSize()
	local p, _, rp, x, y = f:GetPoint()
	ns.db.point = { p, rp, x, y }
	ns.movedAside = false
end)

-- the map itself
local canvas = CreateFrame("Frame", nil, f)
canvas:SetPoint("TOPLEFT", 1, -BAR - 1)
canvas:SetPoint("BOTTOMRIGHT", -1, 24)
-- room on the right for the quest log: the map gives up that much of its width
function ns.SetSide(width)
	ns.sideWidth = width or 0
	canvas:ClearAllPoints()
	canvas:SetPoint("TOPLEFT", 1, -BAR - 1)
	canvas:SetPoint("BOTTOMRIGHT", -1 - (width or 0), 24)
end
canvas:SetClipsChildren(true)
canvas:EnableMouse(true)
canvas:EnableMouseWheel(true)
local sea = canvas:CreateTexture(nil, "BACKGROUND", nil, -8)
sea:SetAllPoints()
sea:SetColorTexture(0.10, 0.16, 0.21, 1)
-- the open sea close up: a wave pattern pinned to the world, so it moves with the map and meets
-- the coastal water tiles (which carry the same pattern) without a seam
local seaTex = canvas:CreateTexture(nil, "BACKGROUND", nil, -7)
seaTex:SetAllPoints()
seaTex:SetTexture(SEA_TEX, "REPEAT", "REPEAT")
seaTex:Hide()

local artLayer = CreateFrame("Frame", nil, canvas)
artLayer:SetAllPoints()
local tileLayer = CreateFrame("Frame", nil, canvas)
tileLayer:SetAllPoints()
local waterLayer = CreateFrame("Frame", nil, canvas)
waterLayer:SetAllPoints()
local labelLayer = CreateFrame("Frame", nil, canvas)
labelLayer:SetAllPoints()
local topLayer = CreateFrame("Frame", nil, canvas)
topLayer:SetAllPoints()
-- a fixed stacking order: art, terrain, pins, then you on top of everything
local base = canvas:GetFrameLevel()
artLayer:SetFrameLevel(base + 1)
tileLayer:SetFrameLevel(base + 2)
waterLayer:SetFrameLevel(base + 3)
labelLayer:SetFrameLevel(base + 4)
topLayer:SetFrameLevel(base + 40)
ns.canvas, ns.pinLayer, ns.topLayer, ns.frame = canvas, labelLayer, topLayer, f

canvas:SetScript("OnSizeChanged", function() view.dirty = true end)

---------------------------------------------------------------------------
-- Placing things
---------------------------------------------------------------------------
local function NoSnap(t)
	if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) t:SetTexelSnappingBias(0) end
end

-- put a region over the world rectangle N0..N1, W0..W1 (N0 > N1, W0 > W1)
local function Place(r, n0, w0, n1, w1, pad)
	local ppy = view.ppy
	pad = pad or 0
	r:ClearAllPoints()
	r:SetPoint("TOPLEFT", canvas, "CENTER", (view.w - w0) * ppy - pad, (n0 - view.n) * ppy + pad)
	r:SetSize(max(1, (w0 - w1) * ppy + pad * 2), max(1, (n0 - n1) * ppy + pad * 2))
end

-- the world yards under a point of the canvas, in canvas pixels from its center
local function WorldAt(dx, dy)
	return view.n + dy / view.ppy, view.w - dx / view.ppy
end

-- the canvas size, even on the first frame before the game has laid it out
-- (worked out from the window and the quest column beside it, so it's right even on the frame the
-- window opens, before the game has laid the canvas out again)
local function CanvasSize()
	local fw, fh = f:GetSize()
	if not fw or fw < 50 then fw, fh = (ns.db and ns.db.width or 960), (ns.db and ns.db.height or 660) end
	return fw - 2 - (ns.sideWidth or 0), fh - 52
end

local function HalfView()
	local cw, ch = CanvasSize()
	return cw / 2 / view.ppy, ch / 2 / view.ppy, cw, ch
end

ns.Place, ns.WorldAt = Place, WorldAt

-- are these world bounds on screen?
local function Visible(n0, w0, n1, w1)
	local hw, hh = HalfView()
	return not (n1 > view.n + hh or n0 < view.n - hh or w1 > view.w + hw or w0 < view.w - hw)
end
ns.Visible = Visible

---------------------------------------------------------------------------
-- Layer 1: Blizzard's continent art (the far view, and the sea under the tiles)
---------------------------------------------------------------------------
local artCache = {}     -- [mapID] = { { fid, n0, w0, n1, w1, tr, tb }, ... }
local artTex = {}

-- a picture of LW x LH pixels in TW x TH tiles (row by row), laid over the world box r
function ns.Pieces(r, LW, LH, TW, TH, files, cols)
	local list = {}
	if r and files then
		cols = cols or math.ceil(LW / TW)
		for i, fid in ipairs(files) do
			local c, row = (i - 1) % cols, floor((i - 1) / cols)
			local u0, v0 = c * TW / LW, row * TH / LH
			local u1, v1 = min(1, (c + 1) * TW / LW), min(1, (row + 1) * TH / LH)
			local n0, w0 = G.FromMap(r, u0, v0)
			local n1, w1 = G.FromMap(r, u1, v1)
			if u1 > u0 and v1 > v0 then
				list[#list + 1] = { fid, n0, w0, n1, w1, (u1 - u0) * LW / TW, (v1 - v0) * LH / TH }
			end
		end
	end
	return list
end

local function ArtPieces(mapID)
	local list = artCache[mapID]
	if list then return list end
	local okL, layers = pcall(C_Map.GetMapArtLayers, mapID)
	local okT, files = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
	if okL and okT and layers and layers[1] then
		local L = layers[1]
		list = ns.Pieces(G.Rect(mapID), L.layerWidth, L.layerHeight, L.tileWidth, L.tileHeight, files)
	else
		list = {}
	end
	artCache[mapID] = list
	return list
end

local function DrawArt(hide)
	local pieces = (not hide and view.art) or {}
	for i, p in ipairs(pieces) do
		local t = artTex[i]
		if not t then
			t = artLayer:CreateTexture(nil, "BACKGROUND", nil, 1)
			NoSnap(t)
			artTex[i] = t
		end
		if Visible(p[2], p[3], p[4], p[5]) then
			if t.fid ~= p[1] then t:SetTexture(p[1], nil, nil, "LINEAR") t.fid = p[1] end
			t:SetTexCoord(0, p[6], 0, p[7])
			Place(t, p[2], p[3], p[4], p[5], 0.5)
			t:Show()
		else
			t:Hide()
		end
	end
	for i = #pieces + 1, #artTex do artTex[i]:Hide() end
end

-- Cities built inside a mountain or under the ground: the terrain shows only the rock over them,
-- so inside one the map shows the city's own map by itself, as the game's map does.
-- (Forever numbers its maps the classic way, 1455 and 1458; the modern client's are 87 and 90)
local CITY_IDS = { { 1455, 87 }, { 1458, 90 } }    -- Ironforge, Undercity
local cityList
local function Cities()
	if cityList then return cityList end
	cityList = {}
	for _, ids in ipairs(CITY_IDS) do
		for _, id in ipairs(ids) do
			if G.Rect(id) and #ArtPieces(id) > 0 then cityList[#cityList + 1] = id break end
		end
	end
	local list = cityList
	if #list == 0 then cityList = nil end    -- (asked too early: try again later)
	return list
end
function ns.CityReport()
	for _, ids in ipairs(CITY_IDS) do
		for _, id in ipairs(ids) do
			local ok, info = pcall(C_Map.GetMapInfo, id)
			local r = G.Rect(id)
			print(string.format("|cff33ccffOptix Map|r city %d: %s, rect %s, %d pictures", id, ok and info and info.name or "no map",
				r and string.format("%.0f..%.0f / %.0f..%.0f (%s)", r.N0, r.N1, r.W0, r.W1, tostring(r.inst)) or "none", #ArtPieces(id)))
		end
	end
	print("  showing now: " .. table.concat(Cities(), ", ") .. "; you're on map " .. tostring(G.PlayerMap()) .. ", continent " .. tostring(view.inst))
end
---------------------------------------------------------------------------
-- Layer 2: the game's minimap tiles, the real terrain, close up
---------------------------------------------------------------------------
local live, pool, wanted = {}, {}, {}
local liveCount = 0
local wlive, wpool, wwanted = {}, {}, {}

-- the water over one terrain tile: a plain color where it's all one liquid, else its picture
local function Water(key, wd, lk)
	local kind = wd.solid[key]
	local sheet = not kind and wd.sheet[key]
	if not kind and not sheet then return end
	wwanted[lk] = true
	local t = wlive[lk]
	if not t then
		t = tremove(wpool)
		if not t then
			t = waterLayer:CreateTexture(nil, "ARTWORK")
			NoSnap(t)
		end
		if kind then
			local c = WATER[kind] or WATER[2]
			t:SetColorTexture(c[1], c[2], c[3], c[4])
			t:SetTexCoord(0, 1, 0, 1)
		else
			-- 64 px slots, 16 to a row; or (from 100000) the sharper 128 px ones with docks cut out, 8 to a row
			local hi = sheet >= 100000
			local v = sheet % 100000
			local page, slot = floor(v / 1000), v % 1000
			local per = hi and 8 or 16
			local r, col = floor(slot / per), slot % per
			local e = 0.5 / 1024
			t:SetTexture(SHEET .. (hi and "Hi" or "") .. page, nil, nil, "LINEAR")
			t:SetVertexColor(1, 1, 1, 1)
			t:SetTexCoord(col / per + e, (col + 1) / per - e, r / per + e, (r + 1) / per - e)
		end
		wlive[lk] = t
	end
	return t
end

function ns.TextureCount()
	local n = liveCount
	for _, t in ipairs(artTex) do if t:IsShown() then n = n + 1 end end
	return n
end

local function DrawTiles()
	wipe(wanted)
	wipe(wwanted)
	local wd = ns.db.water ~= false and view.inst and ns.Water and ns.Water[view.inst]
	local active = false
	local list = ns.db.terrain and view.inst and not view.city and ns.Tiles[view.inst]
	if list and view.ppy * TILE >= TILE_FROM then
		local hw, hh = HalfView()
		local tx0, tx1 = floor(32 - (view.w + hw) / TILE), floor(32 - (view.w - hw) / TILE)
		local ty0, ty1 = floor(32 - (view.n + hh) / TILE), floor(32 - (view.n - hh) / TILE)
		if (tx1 - tx0 + 1) * (ty1 - ty0 + 1) <= TILE_MAX then
			active = true
			for tx = max(0, tx0), min(63, tx1) do
				for ty = max(0, ty0), min(63, ty1) do
					local key = tx * 64 + ty
					local lk = view.inst * 4096 + key      -- (a tile of this continent, not another's)
					local fid = list[key]
					local wt = wd and Water(key, wd, lk)
					if wt then
						Place(wt, (32 - ty) * TILE, (32 - tx) * TILE, (31 - ty) * TILE, (31 - tx) * TILE, 0.5)
						wt:Show()
					end
					if fid and wd and wd.deep and wd.deep[key] then fid = nil end   -- (deep sea: the sea texture, not the game's black)
					if fid then
						wanted[lk] = true
						local t = live[lk]
						if not t then
							t = tremove(pool)
							if not t then
								t = tileLayer:CreateTexture(nil, "ARTWORK")
								NoSnap(t)
							end
							t:SetTexture(fid, nil, nil, "LINEAR")
							live[lk] = t
							liveCount = liveCount + 1
						end
						Place(t, (32 - ty) * TILE, (32 - tx) * TILE, (31 - ty) * TILE, (31 - tx) * TILE, 0.5)
						t:Show()
					end
				end
			end
		end
	end
	for key, t in pairs(live) do
		if not wanted[key] then
			t:Hide()
			t:SetTexture(nil)
			live[key] = nil
			liveCount = liveCount - 1
			pool[#pool + 1] = t
		end
	end
	for key, t in pairs(wlive) do
		if not wwanted[key] then
			t:Hide()
			t:SetTexture(nil)
			wlive[key] = nil
			wpool[#wpool + 1] = t
		end
	end
	return active
end

---------------------------------------------------------------------------
-- Layer 3: zone names, when zoomed out
---------------------------------------------------------------------------
local zoneFont = CreateFont("OptixMapZoneFont")
zoneFont:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
zoneFont:SetTextColor(1, 0.96, 0.86)
zoneFont:SetShadowOffset(1, -1)
zoneFont:SetShadowColor(0, 0, 0, 0.8)

local labels, placed = {}, {}
local function DrawLabels()
	local n = 0
	wipe(placed)
	if ns.db.labels and view.cont and not view.dungeon and not view.city and view.ppy * TILE < TILE_FROM * 2 then
		local playerLevel = UnitLevel("player") or 1
		local zones = G.Zones(view.cont)
		-- big zones first; a name that would sit on one already placed is left out
		if not zones.sorted then
			table.sort(zones, function(a, b) return (a.r.N0 - a.r.N1) * (a.r.W0 - a.r.W1) > (b.r.N0 - b.r.N1) * (b.r.W0 - b.r.W1) end)
			zones.sorted = true
		end
		for _, z in ipairs(zones) do
			local r = z.r
			local cn, cw = (r.N0 + r.N1) / 2, (r.W0 + r.W1) / 2
			if Visible(cn, cw, cn, cw) then
				local l = labels[n + 1]
				if not l then
					l = labelLayer:CreateFontString(nil, "OVERLAY")
					l:SetFontObject(zoneFont)
					l:SetJustifyH("CENTER")
					labels[n + 1] = l
				end
				local text = z.name
				if z.lo then
					local col = (playerLevel < z.lo - 2 and "|cffff7070") or (playerLevel > z.hi + 2 and "|cffa0a0a0") or "|cffffd84a"
					text = text .. "\n" .. col .. (z.lo == z.hi and z.lo or (z.lo .. "-" .. z.hi)) .. "|r"
				end
				l:SetText(text)
				local x, y = (view.w - cw) * view.ppy, (cn - view.n) * view.ppy
				local hw, hh = (l:GetStringWidth() or 80) / 2 + 4, (l:GetStringHeight() or 14) / 2 + 2
				local clash = false
				for _, b in ipairs(placed) do
					if math.abs(b[1] - x) < b[3] + hw and math.abs(b[2] - y) < b[4] + hh then clash = true break end
				end
				if not clash then
					n = n + 1
					placed[#placed + 1] = { x, y, hw, hh }
					l:ClearAllPoints()
					l:SetPoint("CENTER", canvas, "CENTER", x, y)
					l:Show()
				end
			end
		end
	end
	for i = n + 1, #labels do labels[i]:Hide() end
end

-- Blizzard's own highlight of the zone under the cursor, when zoomed out
local hl = artLayer:CreateTexture(nil, "ARTWORK", nil, 7)
hl:SetBlendMode("ADD")
hl:SetAlpha(0.55)
hl:Hide()
NoSnap(hl)
local hlBox
local function PlaceHighlight()
	if hlBox then Place(hl, hlBox[1], hlBox[2], hlBox[3], hlBox[4]) end
end
local function Highlight(u, v)
	hlBox = nil
	if u and C_Map.GetMapHighlightInfoAtPosition then
		local res = { pcall(C_Map.GetMapHighlightInfoAtPosition, view.cont, u, v) }
		if res[1] then
			local fid, px, py, tx, ty, sx, sy
			if #res >= 9 then fid, _, px, py, tx, ty, sx, sy = unpack(res, 2)   -- (with an atlas, newer clients)
			else fid, px, py, tx, ty, sx, sy = unpack(res, 2) end
			if fid and fid ~= 0 and sx and tx and tx > 0 then
				local r = view.rect
				local n0, w0 = G.FromMap(r, sx, sy)
				local n1, w1 = G.FromMap(r, sx + tx, sy + ty)
				hlBox = { n0, w0, n1, w1 }
				if hl.fid ~= fid then hl:SetTexture(fid) hl.fid = fid end
				hl:SetTexCoord(0, px, 0, py)
				PlaceHighlight()
				hl:Show()
				return
			end
		end
	end
	hl:Hide()
end

---------------------------------------------------------------------------
-- The player
---------------------------------------------------------------------------
local ring = topLayer:CreateTexture(nil, "ARTWORK")
ring:SetTexture("Interface\\Minimap\\Ping\\ping4")
ring:SetBlendMode("ADD")
ring:SetSize(46, 46)
ring:SetVertexColor(0.4, 0.8, 1, 0.8)
local arrow = topLayer:CreateTexture(nil, "OVERLAY")
arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
arrow:SetSize(34, 34)
ring:SetPoint("CENTER", arrow, "CENTER")
local lastN, lastW, lastF, lastInst

local function DrawPlayer()
	local n, w, inst = G.Player()
	if n then lastN, lastW = n, w end
	if inst then lastInst = inst end
	local pn, pw = lastN, lastW
	if view.world and lastN and lastInst then
		pn, pw = G.ToWorld(lastInst, lastN, lastW)
	elseif not lastN or (inst and inst ~= view.inst) then
		pn = nil
	end
	if not pn then arrow:Hide() ring:Hide() return end
	arrow:ClearAllPoints()
	arrow:SetPoint("CENTER", canvas, "CENTER", (view.w - pw) * view.ppy, (pn - view.n) * view.ppy)
	local fc = G.Facing()
	if fc then arrow:SetRotation(fc) end
	arrow:Show()
	ring:Show()
end

---------------------------------------------------------------------------
-- The view
---------------------------------------------------------------------------
local function Fit(r)
	if type(r) == "number" then r = G.Rect(r) end
	if not r then return 0.05 end
	local cw, ch = CanvasSize()
	return min(cw / (r.W0 - r.W1), ch / (r.N0 - r.N1))
end

local function MinPPY()
	-- a dungeon floor fills the window at its farthest; a continent can go a little past
	return max(0.002, view.rect and Fit(view.rect) * ((view.dungeon or view.city) and 1 or 0.8) or 0.01)
end

local function SetZoom(ppy)
	local top = view.dungeon and MAX_PPY * 4 or (view.world and Fit(view.rect) * 8) or MAX_PPY
	view.ppy = max(MinPPY(), min(top, ppy or Fit(view.rect)))
	-- remember how close you like it (a zoomed-out look doesn't change where it opens)
	if view.inst and not view.dungeon and not view.world and not view.city and view.ppy * TILE >= TILE_FROM then ns.db.zoom[view.inst] = view.ppy end
	view.dirty = true
end

-- show a continent (or, away from one, the map you're on)
local function ShowMap(mapID, centerOnPlayer)
	local cont = G.ContinentOf(mapID) or mapID
	local r = G.Rect(cont)
	if not r then return false end
	view.cont, view.inst, view.rect, view.dungeon, view.city = cont, r.inst, r, nil, nil
	view.world = r.world or nil
	if view.world then ns.db.follow = false centerOnPlayer = false end
	view.art = ArtPieces(cont)
	if ns.OnMapChanged then ns.OnMapChanged() end
	local n, w, inst = G.Player()
	if centerOnPlayer and n and inst == r.inst then
		view.n, view.w = n, w
	else
		view.n, view.w = (r.N0 + r.N1) / 2, (r.W0 + r.W1) / 2
	end
	local saved = ns.db.zoom[r.inst]
	-- around you it opens at the zoom set in Options (or your last close zoom, if you chose that)
	if centerOnPlayer then
		if not (ns.db.rememberZoom and saved and saved * TILE >= TILE_FROM) then
			saved = CanvasSize() / max(200, ns.db.openYards or 1600)
		end
	end
	SetZoom(centerOnPlayer and saved or Fit(cont))
	return true
end

local cityCheck = 0
-- the city you're in, if it's one built inside the ground
local function CityHere()
	local id = G.PlayerMap()
	for _, c in ipairs(Cities()) do if c == id then return c end end
end

-- a city's own map, filling the window (zooming out past it goes on to the continent)
local function ShowCity(id, centerOnPlayer)
	local r = G.Rect(id)
	if not r then return false end
	view.cont, view.inst, view.rect, view.dungeon, view.world = G.ContinentOf(id) or view.cont, r.inst, r, nil, nil
	view.city = id
	view.art = ArtPieces(id)
	if ns.OnMapChanged then ns.OnMapChanged() end
	local n, w, inst = G.Player()
	if centerOnPlayer and n and inst == r.inst then view.n, view.w = n, w
	else view.n, view.w = (r.N0 + r.N1) / 2, (r.W0 + r.W1) / 2 end
	SetZoom(Fit(r))
	return true
end
ns.ShowCity = ShowCity

-- show wherever the player is: a dungeon's floor inside one, a city's map in one, else the continent
local function Locate(centerOnPlayer)
	if ns.Dungeon and ns.Dungeon.Locate(centerOnPlayer) then return true end
	local city = CityHere()
	if city and ShowCity(city, centerOnPlayer) then return true end
	local id = G.PlayerMap()
	return id and ShowMap(id, centerOnPlayer)
end

local function FollowPlayer()
	ns.db.follow = true
	Locate(true)
end
ns.ShowMap, ns.SetZoom, ns.Fit, ns.Locate, ns.FollowPlayer = ShowMap, SetZoom, Fit, Locate, FollowPlayer

-- Zooming, by `factor`, with the point `dx, dy` (canvas pixels from the middle) staying put. Past
-- a continent's whole view it carries on out to the world map; on the world map, in close enough
-- over a continent, it carries on into it. Either way the same spot stays under the cursor at the
-- same size, so it's one zoom.
local function ZoomAt(factor, dx, dy)
	dx, dy = dx or 0, dy or 0
	local target = view.ppy * factor
	local n, w = WorldAt(dx, dy)
	-- out past a city's map: the continent around it, the same spot under the cursor
	if view.city and factor < 1 and target < MinPPY() then
		ShowMap(view.cont)
		SetZoom(target)
		view.n, view.w = n - dy / view.ppy, w + dx / view.ppy
		view.dirty = true
		return
	end
	if not view.dungeon and not view.world and factor < 1 and target < MinPPY() then
		local pn, pw, c = G.ToWorld(view.inst, n, w)
		if pn and ShowMap(G.WORLD) then
			SetZoom(target / c.s)
			view.n, view.w = pn - dy / view.ppy, pw + dx / view.ppy
			view.dirty = true
			return
		end
	end
	if view.world and factor > 1 then
		local c = G.ContinentAtWorld(n, w)
		if c and target * c.s >= Fit(c.r) * 0.8 then
			local cn, cw = G.FromWorld(c, n, w)
			ShowMap(c.id)
			SetZoom(target * c.s)
			view.n, view.w = cn - dy / view.ppy, cw + dx / view.ppy
			view.dirty = true
			return
		end
	end
	SetZoom(target)
	view.n, view.w = n - dy / view.ppy, w + dx / view.ppy
end
ns.ZoomAt = ZoomAt

-- keep the picture in the window: centered when it's smaller than the view, else no
-- empty space past its edges
local function Clamp()
	local r = view.rect
	if not r then return end
	local hw, hh = HalfView()
	local mw, mn = (r.W0 + r.W1) / 2, (r.N0 + r.N1) / 2
	if (r.W0 - r.W1) / 2 <= hw then view.w = mw else view.w = max(r.W1 + hw, min(r.W0 - hw, view.w)) end
	if (r.N0 - r.N1) / 2 <= hh then view.n = mn else view.n = max(r.N1 + hh, min(r.N0 - hh, view.n)) end
end

local function Redraw()
	view.dirty = false
	if view.dungeon or not ns.db.follow then Clamp() end
	-- close up, the terrain alone: no painted map under it, and the sea is the terrain's own
	local terrain = DrawTiles()
	DrawArt(terrain)
	local wet = terrain and ns.db.water ~= false and ns.Water and ns.Water[view.inst]
	local c = terrain and (wet and SEA_NEAR or SEA_DARK) or SEA_FAR
	sea:SetColorTexture(c[1], c[2], c[3], 1)
	if wet then
		local hw, hh = HalfView()
		seaTex:SetTexCoord((32 - (view.w + hw) / TILE) / 4, (32 - (view.w - hw) / TILE) / 4,
			(32 - (view.n + hh) / TILE) / 4, (32 - (view.n - hh) / TILE) / 4)
		seaTex:Show()
	else
		seaTex:Hide()
	end
	DrawLabels()
	if hl:IsShown() then PlaceHighlight() end
	if ns.OnRedraw then ns.OnRedraw(view) end
end
ns.Redraw = function() view.dirty = true end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------
local bFollow = Btn("Follow", 64, "Keep the map centered on you.", function() FollowPlayer() end)
local bWorld = Btn("World", 52, "The whole world. Zooming out past a continent gets here too; scroll in or click a continent to go back.", function() ns.db.follow = false ShowMap(G.WORLD) end)
local bKal = Btn("Kalimdor", 74, nil, function() ns.db.follow = false ShowMap(KALIMDOR) end)
local bEK = Btn("Eastern Kingdoms", 120, nil, function() ns.db.follow = false ShowMap(EK) end)
local bOpt = K:Button(bar, "", nil, 26, false)
bOpt:SetHeight(24)
local gear = bOpt:CreateTexture(nil, "ARTWORK")
gear:SetTexture("Interface\\Buttons\\UI-OptionsButton")
gear:SetSize(16, 16)
gear:SetPoint("CENTER")
gear:SetDesaturated(true)
gear:SetVertexColor(0.8, 0.88, 1)
bOpt:SetScript("OnClick", function() if ns.Options then ns.Options.Toggle() end end)
bOpt:HookScript("OnEnter", function(s) GameTooltip:SetOwner(s, "ANCHOR_BOTTOM") GameTooltip:SetText("Settings", 1, 1, 1) GameTooltip:Show() end)
bOpt:HookScript("OnLeave", function() GameTooltip:Hide() end)
local bQuests = Btn("Quests", 60, "Show or hide your quest log beside the map.", function() if ns.Quests then ns.Quests.TogglePanel() end end)
local bShow = Btn("Show", 54, "Choose what's on the map: quests, flight paths, herbs, ore, fishing pools.", function(b) if ns.Pins then ns.Pins.Menu(b) end end)
local bDun = Btn("Dungeons", 76, "Every dungeon and raid map. Inside one, the map shows it by itself.", function(b) if ns.Dungeon then ns.Dungeon.Menu(b) end end)
local bIn = Btn("+", 24, "Zoom in", function() ns.db.follow = ns.db.follow and not view.world ZoomAt(1.5) end)
local bOut = Btn("-", 24, "Zoom out", function() ZoomAt(1 / 1.5) end)
local bKey = Btn("M", 26, nil, function()
	ns.db.ownM = not ns.db.ownM
	ns.ApplyBinding()
	ns.Print("the M key now opens " .. (ns.db.ownM and "Optix Map" or "Blizzard's map") .. ".")
end)
bKey:HookScript("OnEnter", function(s)
	GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
	GameTooltip:SetText("The M key opens " .. (ns.db.ownM and "Optix Map" or "Blizzard's map") .. ". Click to switch.", 1, 1, 1, 1, true)
	GameTooltip:Show()
end)
bOut:SetPoint("RIGHT", close, "LEFT", -8, 0)
bIn:SetPoint("RIGHT", bOut, "LEFT", -2, 0)
bFollow:SetPoint("RIGHT", bIn, "LEFT", -6, 0)
bEK:SetPoint("RIGHT", bFollow, "LEFT", -6, 0)
bKal:SetPoint("RIGHT", bEK, "LEFT", -2, 0)
bWorld:SetPoint("RIGHT", bKal, "LEFT", -2, 0)
bDun:SetPoint("RIGHT", bWorld, "LEFT", -2, 0)
bShow:SetPoint("RIGHT", bDun, "LEFT", -2, 0)
bQuests:SetPoint("RIGHT", bShow, "LEFT", -2, 0)
bKey:SetPoint("RIGHT", bQuests, "LEFT", -6, 0)
bOpt:SetPoint("RIGHT", bKey, "LEFT", -6, 0)
where:SetPoint("RIGHT", bOpt, "LEFT", -8, 0)
where:SetJustifyH("LEFT")
where:SetWordWrap(false)

-- the "where am I" button, top right of the map: back on you, close up, following
local home = CreateFrame("Button", nil, canvas)
home:SetSize(38, 38)
home:SetPoint("TOPRIGHT", -10, -10)
home:SetFrameLevel(canvas:GetFrameLevel() + 60)
home:SetNormalTexture("Interface\\AddOns\\OptixMap\\Media\\Locate")
home:SetHighlightTexture("Interface\\AddOns\\OptixMap\\Media\\Locate", "ADD")
local homeHL = home:GetHighlightTexture()
if homeHL then homeHL:SetAlpha(0.35) end
home:SetScript("OnClick", function()
	FollowPlayer()
	if ns.ApplyOpenZoom then ns.ApplyOpenZoom() end
end)
home:SetScript("OnEnter", function(s)
	GameTooltip:SetOwner(s, "ANCHOR_LEFT")
	GameTooltip:SetText("Back to me", 1, 1, 1)
	GameTooltip:AddLine("Centers on you, zooms in and follows you again.", 0.8, 0.8, 0.8, true)
	GameTooltip:Show()
end)
home:SetScript("OnLeave", function() GameTooltip:Hide() end)

---------------------------------------------------------------------------
-- Mouse: zoom at the cursor, drag to pan, right-click for a menu (shift-right-click steps out)
---------------------------------------------------------------------------
local function CursorOffset()
	local x, y = GetCursorPosition()
	local s = canvas:GetEffectiveScale()
	local cx, cy = canvas:GetCenter()
	return x / s - cx, y / s - cy
end

canvas:SetScript("OnMouseWheel", function(_, delta)
	local factor = delta > 0 and 1.3 or 1 / 1.3
	-- following you, the map zooms around you (out past the continent stops following)
	if ns.db.follow and (factor > 1 or view.ppy * factor >= MinPPY()) then SetZoom(view.ppy * factor) return end
	ZoomAt(factor, CursorOffset())
end)

local drag, rdown

-- the zone and its 0..1 coordinates under the cursor (nil in a dungeon or the world view).
-- The game is asked first; where it won't say (WoW Forever leaves some spots out), the
-- smallest zone whose rectangle holds the point is used.
function ns.CursorSpot()
	if view.dungeon or view.world or not view.cont then return nil end
	local dx, dy = CursorOffset()
	local n, w = WorldAt(dx, dy)
	local function inside(r)
		local u, v = G.ToMap(r, n, w)
		if u >= 0 and u <= 1 and v >= 0 and v <= 1 then return u, v end
	end
	if view.city then
		local r = G.Rect(view.city)
		if r then
			local u, v = inside(r)
			if u then return view.city, u, v end
		end
	end
	local info, u, v = G.ZoneAt(view.cont, n, w)
	if info and u then return info.mapID, u, v end
	local best, bu, bv, area
	for _, z in ipairs(G.Zones(view.cont) or {}) do
		local zu, zv = inside(z.r)
		if zu then
			local a = (z.r.N0 - z.r.N1) * (z.r.W0 - z.r.W1)
			if not area or a < area then best, bu, bv, area = z.id, zu, zv, a end
		end
	end
	if best then return best, bu, bv end
	local pm = G.PlayerMap()
	local pr = pm and G.Rect(pm)
	if pr and pr.inst == view.inst then
		local pu, pv = inside(pr)
		if pu then return pm, pu, pv end
	end
end

canvas:SetScript("OnMouseDown", function(_, button)
	if button == "LeftButton" then
		local dx, dy = CursorOffset()
		drag = { dx = dx, dy = dy, n = view.n, w = view.w, moved = false }
	end
end)
-- a click (not a drag) on a zone while zoomed out: zoom to that zone
local function ClickZone()
	if not view.cont or view.dungeon or view.city then return end
	local dx, dy = CursorOffset()
	local n, w = WorldAt(dx, dy)
	if view.world then
		local c = G.ContinentAtWorld(n, w)
		if c then ns.db.follow = false ShowMap(c.id) end
		return
	end
	local info = G.ZoneAt(view.cont, n, w)
	if not info then return end
	local zr = G.Rect(info.mapID)
	if not zr then
		-- (a zone the game won't place: zoom in on where you clicked instead)
		ns.db.follow = false
		view.n, view.w = n, w
		SetZoom(view.ppy * 2.5)
		return
	end
	local fit = Fit(zr)
	-- go to the zone unless you're already well inside it: a big zone (the Barrens, Ashenvale)
	-- can need little or no zoom from a region view, so it's centered on as well
	local cn, cw = (zr.N0 + zr.N1) / 2, (zr.W0 + zr.W1) / 2
	local off = math.max(math.abs(view.n - cn) / (zr.N0 - zr.N1), math.abs(view.w - cw) / (zr.W0 - zr.W1))
	if view.ppy < fit * 0.9 or (view.ppy < fit * 1.6 and off > 0.1) then
		ns.db.follow = false
		view.n, view.w = cn, cw
		SetZoom(fit * 0.95)
	end
end

canvas:SetScript("OnMouseUp", function(_, button)
	if button == "LeftButton" then
		if drag and not drag.moved then ClickZone() end
		drag = nil
	end
end)

-- Right-clicks: watched for the whole screen, so a frame lying over the map (a label, an
-- outline, another addon's layer) can't swallow them. One over a pin, a button, or an open
-- menu is left to that. Shift-right-click zooms straight out; a right-click opens the menu.
local function Name(fr)
	if not fr then return "nothing" end
	local n = fr.GetName and fr:GetName()
	if n then return n end
	local p = fr.GetParent and fr:GetParent()
	local pn = p and p.GetName and p:GetName()
	return (fr.GetObjectType and fr:GetObjectType() or "?") .. " in " .. tostring(pn or "?")
end
local function OverMap()
	if not (f:IsShown() and canvas:IsMouseOver()) then return false, "not over the map" end
	if OptixKit and OptixKit.PopupShown and OptixKit:PopupShown() then return false, "a menu is open" end
	local foc = (GetMouseFoci and GetMouseFoci()[1]) or (GetMouseFocus and GetMouseFocus())
	if foc and foc ~= canvas then
		if foc.rclick then return false, "a pin: " .. Name(foc) end                  -- a pin with its own right-click
		if foc.IsObjectType and foc:IsObjectType("EditBox") then return false, "a text box" end
	end
	return true, Name(foc)
end
local function RightUp()
	if not rdown then return end
	local dx, dy = CursorOffset()
	local still = math.abs(dx - rdown.dx) + math.abs(dy - rdown.dy) < 8
	rdown = nil
	if not still then return end
	local zoomOut = function() ZoomAt(1 / 1.8) end
	if IsShiftKeyDown() or not (ns.Notes and ns.Notes.MapMenu) then zoomOut() else ns.Notes.MapMenu(zoomOut) end
end
local mouse = CreateFrame("Frame")
local global = pcall(mouse.RegisterEvent, mouse, "GLOBAL_MOUSE_DOWN") and pcall(mouse.RegisterEvent, mouse, "GLOBAL_MOUSE_UP")
mouse:SetScript("OnEvent", function(_, event, button)
	if button ~= "RightButton" then return end
	if event == "GLOBAL_MOUSE_DOWN" then
		local ok, why = OverMap()
		-- (what the last right-click over the map found, kept for a bug report)
		if f:IsShown() and canvas:IsMouseOver() then
			local m, x, y = ns.CursorSpot()
			ns.db.lastRight = { ok = ok, why = why, spot = m and string.format("%d %.3f %.3f", m, x, y) or "none",
				cont = view.cont, city = view.city, dungeon = view.dungeon and true or nil, world = view.world }
		end
		if ok then
			local dx, dy = CursorOffset()
			rdown = { dx = dx, dy = dy }
		else
			rdown = nil
		end
	else
		RightUp()
	end
end)
if not global then
	-- (an older client without those events: the canvas's own clicks)
	canvas:HookScript("OnMouseDown", function(_, button)
		if button == "RightButton" then local dx, dy = CursorOffset(); rdown = { dx = dx, dy = dy } end
	end)
	canvas:HookScript("OnMouseUp", function(_, button) if button == "RightButton" then RightUp() end end)
end

---------------------------------------------------------------------------
-- The loop: runs only while the window is open
---------------------------------------------------------------------------
local hoverT, whereT = 0, 0
f:SetScript("OnUpdate", function(_, elapsed)
	if drag then
		if not IsMouseButtonDown("LeftButton") then
			if drag.moved then drag = nil end
		else
			local dx, dy = CursorOffset()
			if drag.moved or math.abs(dx - drag.dx) + math.abs(dy - drag.dy) > 3 then
				drag.moved = true
				ns.db.follow = false
				view.n = drag.n - (dy - drag.dy) / view.ppy
				view.w = drag.w + (dx - drag.dx) / view.ppy
				view.dirty = true
			end
		end
	end
	if ns.Dungeon then ns.Dungeon.Tick(elapsed) end
	if ns.db.follow then
		local n, w, inst = G.Player()
		if n then
			cityCheck = cityCheck + elapsed
			local moved = false
			if cityCheck > 0.5 then
				cityCheck = 0
				moved = not view.dungeon and (CityHere() or nil) ~= view.city
			end
			if inst ~= view.inst or moved then
				Locate(true)
			elseif n ~= view.n or w ~= view.w then
				view.n, view.w, view.dirty = n, w, true
			end
		end
	end
	if view.dirty then Redraw() end
	DrawPlayer()

	hoverT = hoverT + elapsed
	if hoverT > 0.1 then
		hoverT = 0
		if view.dungeon then
			foot:SetText(ns.Dungeon.Status())
		elseif canvas:IsMouseOver() and view.cont then
			local dx, dy = CursorOffset()
			local n, w = WorldAt(dx, dy)
			local info, u, v = G.ZoneAt(view.cont, n, w)
			if view.world then u = nil end
			if view.ppy * TILE < TILE_FROM * 1.5 and view.rect then
				local cu, cv = G.ToMap(view.rect, n, w)
				Highlight(cu, cv)
			elseif hl:IsShown() then
				Highlight()
			end
			if info and u then
				foot:SetText(string.format("%s  |cffffd200%.1f, %.1f|r", info.name, u * 100, v * 100))
			elseif info then
				foot:SetText(info.name)
			else
				foot:SetText("")
			end
		else
			foot:SetText("")
			if hl:IsShown() then Highlight() end
		end
	end
	-- the zoom, in words and in yards across the view
	if hoverT == 0 then
		local cw = CanvasSize()
		local across = cw / max(view.ppy, 1e-6)
		local level = (view.dungeon and "Dungeon") or (view.city and "City") or (view.world and "World")
			or (across > 9000 and "Continent") or (across > 3000 and "Region") or (across > 800 and "Zone") or "Close"
		local yards = across >= 10000 and string.format("%.0fk", across / 1000)
			or (across >= 1000 and string.format("%d,%03d", floor(across / 1000), floor(across % 1000))) or tostring(floor(across))
		zoomFS:SetText(string.format("|cff9d9d9dZoom|r  |cffffd200%s|r  |cff9d9d9d%s yd across|r", level, yards))
	end
	whereT = whereT + elapsed
	if whereT > 0.25 then
		whereT = 0
		local zone, sub = GetZoneText() or "", GetSubZoneText() or ""
		local text = (sub ~= "" and sub ~= zone) and (zone .. ": " .. sub) or zone
		local id = G.PlayerMap()
		if id then
			local ok, pos = pcall(C_Map.GetPlayerMapPosition, id, "player")
			if ok and pos then
				local x, y = pos:GetXY()
				if G.Clean(x, y) and x then text = string.format("%s  |cffffd200%.1f, %.1f|r", text, x * 100, y * 100) end
			end
		end
		where:SetText(text)
		bFollow:SetEnabled(not ns.db.follow)
	end
end)

f:SetScript("OnShow", function()
	-- the quest column first, so the map is laid out at its final size before anything is drawn
	if ns.PrepareSide then ns.PrepareSide() end
	-- it always opens on you, close up and following, however it was left (a quest clicked
	-- elsewhere, or a marked spot, moves it there right after)
	FollowPlayer()
	if not view.rect then ShowMap(KALIMDOR) end
	view.dirty = true
end)

-- closing lets every tile texture go: nothing is held while the map is shut
f:SetScript("OnHide", function()
	drag = nil
	for key, t in pairs(live) do
		t:Hide() t:SetTexture(nil)
		pool[#pool + 1] = t
		live[key] = nil
	end
	liveCount = 0
	for key, t in pairs(wlive) do
		t:Hide() t:SetTexture(nil)
		wpool[#wpool + 1] = t
		wlive[key] = nil
	end
	for _, t in ipairs(artTex) do t:Hide() end
	if ns.Pins then ns.Pins.Clear() end
end)

---------------------------------------------------------------------------
-- Making room: a quest or gossip window opening over the map (on the left, where the game puts
-- them) slides the map to its right; it goes back where you keep it when the window closes.
-- Only for a map on the left half of the screen; your saved spot never changes.
---------------------------------------------------------------------------
local ROOM_FOR = { "GossipFrame", "QuestFrame", "CharacterFrame", "ProfessionsFrame", "TradeSkillFrame",
	"SpellBookFrame", "PlayerSpellsFrame", "ProfessionsBookFrame", "ClassTalentFrame", "TalentFrame", "PlayerTalentFrame",
	"MerchantFrame", "TaxiFrame", "TrainerFrame", "ClassTrainerFrame", "FriendsFrame", "PVEFrame", "MailFrame",
	"AuctionHouseFrame", "BankFrame", "InspectFrame", "AchievementFrame", "CommunitiesFrame", "GuildFrame" }
local roomPending = false
-- addon windows that open beside the character window (Forever Leveling BiS and its lists)
local BESIDE_NAMES = { "ForeverLevelingBiSFrame", "ForeverLevelingBiSWishList", "ForeverLevelingBiSQuestPanel",
	"ForeverLevelingBiSWishDock" }
local BESIDE = {}
local HookOne             -- (set below: watch a window open and close)

-- the map itself, or something on it
local function Ours(w)
	local ok, mine = pcall(function()
		for _ = 1, 8 do
			if not w then return false end
			if w == f then return true end
			w = w:GetParent()
		end
		return false
	end)
	return not ok or mine
end

-- the right edge (screen pixels) of the game's windows open on the left, and of any window docked
-- flush against one (an addon's panel beside the character window, say)
local function RoomNeeded()
	local right, top, bottom
	-- (a frame's place can be hidden from addons on WoW Forever: any frame that can't be read is skipped)
	local function Box(w)
		local ok, l, r, t, b, s = pcall(function()
			if w:IsForbidden() or not w:IsVisible() then return nil end
			local l, r, t, b, s = w:GetLeft(), w:GetRight(), w:GetTop(), w:GetBottom(), w:GetEffectiveScale()
			if not (l and r and t and b and s) or not G.Clean(l, r, t, b, s) then return nil end
			return l * s, r * s, t * s, b * s
		end)
		if ok and l then return l, r, t, b end
	end
	local taken = {}
	local function take(w)
		if not w or w == f or type(w) ~= "table" or not w.GetRight then return end
		local _, r, t, b = Box(w)
		if not r then return end
		taken[w] = true
		if not right or r > right then right = r end
		top = top and max(top, t) or t
		bottom = bottom and min(bottom, b) or b
	end
	for _, n in ipairs(ROOM_FOR) do take(_G[n]) end
	if GetUIPanel then
		for _, key in ipairs({ "left", "center", "doublewide", "fullscreen" }) do
			local ok, w = pcall(GetUIPanel, key)
			if ok then take(w) end
		end
	end
	if not right then return nil end
	-- bits of those windows that stick out past their edge (the character window's side tabs for
	-- reputation, currency and the rest)
	local function OfTaken(w)
		local ok, yes = pcall(function()
			for _ = 1, 6 do
				w = w:GetParent()
				if not w then return false end
				if taken[w] then return true end
			end
			return false
		end)
		return ok and yes
	end
	do
		local edge = right
		local w = EnumerateFrames()
		while w do
			if not Ours(w) and OfTaken(w) then
				local l, r, t, b = Box(w)
				if l and r > edge and r < edge + 150 and l < edge + 20 and (r - l) < 400
					and t > bottom and b < top then
					if r > right then right = r end
				end
			end
			w = EnumerateFrames(w)
		end
	end
	-- windows docked against that edge, or just beside it (two passes, for a dock on a dock);
	-- addon panels known to sit next to the character window count from a little further off
	BESIDE = {}
	for _, n in ipairs(BESIDE_NAMES) do
		local w = _G[n]
		if w then
			BESIDE[w] = true
			if HookOne then HookOne(w) end   -- (made late, when first opened: watch it from now on)
		end
	end
	for _ = 1, 2 do
		local edge = right
		local w = EnumerateFrames()
		while w do
			if not Ours(w) then
				local l, r, t, b = Box(w)
				local near = BESIDE[w] and 160 or 48
				if l and l > edge - 14 and l < edge + near and r > edge + 60 and t > bottom and b < top
					and (r - l) < 700 and (t - b) > 100 then
					if r > right then right = r end
					ns.roomDocked = w
					if HookOne then HookOne(w) end   -- (closing it on its own slides the map back)
				end
			end
			w = EnumerateFrames(w)
		end
	end
	return right
end

local asideFrom           -- (where the map was, in screen pixels, before it moved aside)
local function MakeRoom()
	roomPending = false
	if not ns.db then return end
	local want = ns.db.makeRoom ~= false and f:IsShown() and RoomNeeded()
	if not want then
		if ns.movedAside then
			ns.movedAside = false
			asideFrom = nil
			local p = ns.db.point
			f:ClearAllPoints()
			f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
		end
		return
	end
	local fs = f:GetEffectiveScale()
	local left, top = f:GetLeft(), f:GetTop()
	if not (left and top) then return end
	local screen = UIParent:GetWidth() * UIParent:GetEffectiveScale()
	local fromLeft = ns.movedAside and asideFrom or left * fs
	-- only a map on the left that the windows would cover, where you keep it
	if fromLeft >= want or fromLeft > screen / 2 then
		if ns.movedAside then
			ns.movedAside, asideFrom = false, nil
			local p = ns.db.point
			f:ClearAllPoints()
			f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
		end
		return
	end
	local newLeft = want + 8 * UIParent:GetEffectiveScale()
	local width = f:GetWidth() * fs
	if newLeft + width > screen then newLeft = math.max(want, screen - width) end
	if ns.movedAside and math.abs(left * fs - newLeft) < 1 then return end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", newLeft / fs, top)
	if not ns.movedAside then asideFrom = fromLeft end
	ns.movedAside = true
end

local function Room()
	if roomPending then return end
	roomPending = true
	-- a beat later: one window often closes as the next opens, and docked panels show just after theirs
	C_Timer.After(0.05, function()
		local ok, err = pcall(MakeRoom)
		roomPending = false
		if not ok and ns.debug then ns.Print("make room: " .. tostring(err)) end
	end)
end

-- /omap room: what the map sees on the left
function ns.RoomReport()
	ns.roomDocked = nil
	local ok, right = pcall(RoomNeeded)
	local fs = f:GetEffectiveScale()
	ns.Print(string.format("windows on the left reach %s px; the map's left edge is at %s px; moved aside: %s; option: %s",
		ok and right and string.format("%.0f", right) or (ok and "none" or ("error: " .. tostring(right))),
		f:GetLeft() and string.format("%.0f", f:GetLeft() * fs) or "?", tostring(ns.movedAside), tostring(ns.db.makeRoom ~= false)))
	if ns.roomDocked then ns.Print("docked beside them: " .. tostring(ns.roomDocked:GetName() or "a panel")) end
	for _, n in ipairs(ROOM_FOR) do
		local w = _G[n]
		if w and w.IsShown and w:IsShown() then ns.Print("open: " .. n) end
	end
end
ns.MakeRoom = Room

local hooked = {}
HookOne = function(w)
	if hooked[w] or type(w) ~= "table" or not w.HookScript then return end
	hooked[w] = true
	pcall(w.HookScript, w, "OnShow", Room)
	pcall(w.HookScript, w, "OnHide", Room)
end
local function HookWindows()
	for _, n in ipairs(ROOM_FOR) do HookOne(_G[n]) end
	-- addon windows beside them: closing one slides the map back
	for _, n in ipairs(BESIDE_NAMES) do HookOne(_G[n]) end
end
local rf = CreateFrame("Frame")
rf:RegisterEvent("PLAYER_LOGIN")
rf:RegisterEvent("ADDON_LOADED")      -- (professions, talents and others load when first opened)
rf:SetScript("OnEvent", HookWindows)
if ShowUIPanel then hooksecurefunc("ShowUIPanel", Room) end
if HideUIPanel then hooksecurefunc("HideUIPanel", Room) end
f:HookScript("OnShow", Room)
f:HookScript("OnShow", function() ns.openedAt = GetTime() end)

---------------------------------------------------------------------------
-- Opening and closing
---------------------------------------------------------------------------
function ns.ResetWindow()
	ns.movedAside = false
	local p = ns.db.point
	f:ClearAllPoints()
	f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	f:SetSize(ns.db.width, ns.db.height)
	f:SetScale(ns.db.scale)
	view.dirty = true
end

-- re-open around you at the opening zoom (Options' slider shows it live)
function ns.ApplyOpenZoom()
	if f:IsShown() and view.rect and not view.dungeon and not view.city then
		local n, w, inst = G.Player()
		if n and inst == view.inst then view.n, view.w = n, w end
		SetZoom(CanvasSize() / max(200, ns.db.openYards or 1600))
	end
end

-- open the map on a spot (a zone's 0..1 point), close up like the opening view, and stop following you
function ns.ShowSpot(mapID, x, y)
	local r = G.Rect(mapID)
	if not r then return false end
	if not f:IsShown() then f:Show() end
	ns.db.follow = false
	if view.dungeon or view.city or not view.rect or view.inst ~= r.inst then ShowMap(mapID) end
	view.n, view.w = G.FromMap(r, x, y)
	SetZoom(CanvasSize() / max(200, ns.db.openYards or 1600))
	return true
end

function ns.Toggle()
	if f:IsShown() then f:Hide() else f:Show() end
end

-- Optix Map replaces Blizzard's map: whatever opens it (a quest in the tracker, a link, an addon)
-- opens Optix Map instead, with the quest it was opened for
local wantQuest, wantAt
function ns.SelectingQuest(on) ns.selectingQuest = on end   -- (Optix Map's own selections aren't a request)
local function Hijack()
	if not WorldMapFrame or WorldMapFrame.optixHooked then return end
	WorldMapFrame.optixHooked = true
	WorldMapFrame:HookScript("OnShow", function()
		if not ns.db or not ns.db.ownM or InCombatLockdown() then return end
		-- unseen at once, so it doesn't flash before it closes
		pcall(WorldMapFrame.SetAlpha, WorldMapFrame, 0)
		local q = wantQuest
		if q and wantAt and GetTime() - wantAt > 2 then q = nil end
		wantQuest = nil
		C_Timer.After(0, function()
			if WorldMapFrame:IsShown() and not InCombatLockdown() then
				if not pcall(HideUIPanel, WorldMapFrame) then WorldMapFrame:Hide() end
			end
			pcall(WorldMapFrame.SetAlpha, WorldMapFrame, 1)
			-- the quest log button or the map key a second time: a toggle, so it closes. (A quest
			-- being opened from the tracker, a link or Questie keeps the map open on that quest.)
			if not q and f:IsShown() and (GetTime() - (ns.openedAt or 0)) > 0.3 then
				f:Hide()
				return
			end
			f:Show()
			if q and ns.Quests then
				ns.Quests.ShowDetails(q)
				if ns.Quests.Select then ns.Quests.Select(q, false, true) ns.Quests.ShowDetails(q) end
			end
		end)
	end)
	if QuestMapFrame_OpenToQuestDetails then
		hooksecurefunc("QuestMapFrame_OpenToQuestDetails", function(id) wantQuest, wantAt = id, GetTime() end)
	end
	-- Questie (on Forever) picks the quest, then opens the map on its zone
	if C_QuestLog and C_QuestLog.SetSelectedQuest then
		hooksecurefunc(C_QuestLog, "SetSelectedQuest", function(id)
			if not ns.selectingQuest and id and id > 0 then wantQuest, wantAt = id, GetTime() end
		end)
	end
end
local hj = CreateFrame("Frame")
hj:RegisterEvent("PLAYER_LOGIN")
hj:RegisterEvent("ADDON_LOADED")
hj:SetScript("OnEvent", function() Hijack() end)

function ns.OnLogin()
	ns.ResetWindow()
end
