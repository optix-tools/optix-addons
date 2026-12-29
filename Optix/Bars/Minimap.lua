-- Optix Bars: the minimap in Optix's style. A square map with a thin dark border and soft shadow,
-- a slim bar under it with the zone (colored like the game colors it), your coordinates, and the
-- clock, and the addon buttons gathered from around the edge into a tidy row of flat squares.
-- Blizzard's own pieces are hidden, moved, or restyled, never replaced; turn it off under Minimap
-- in /optixbars and /reload to get the game's minimap back.
local ADDON, root = ...
local ns = root.Bars
local MM = {}
ns.Minimap = MM

local SQUARE = "Interface\\ChatFrame\\ChatFrameBackground"
local A = { 0.36, 0.67, 1.0 }
local HEADER = 18
local BTN, GAP = 22, 3

local function Cfg() return ns.db.global.minimap end

-- keep a Blizzard piece out of sight, even when the game shows it again
local hidden = {}
local function Conceal(f)
	if not f or hidden[f] then return end
	hidden[f] = true
	pcall(f.Hide, f)
	if f.Show then
		hooksecurefunc(f, "Show", function(self) self:Hide() end)
	end
	if f.SetShown then
		hooksecurefunc(f, "SetShown", function(self, on) if on then self:Hide() end end)
	end
end

local function Fade(f)
	if not f or hidden[f] then return end
	hidden[f] = true
	pcall(f.SetAlpha, f, 0)
	if f.EnableMouse then pcall(f.EnableMouse, f, false) end
	hooksecurefunc(f, "SetAlpha", function(self, a) if a ~= 0 then self:SetAlpha(0) end end)
end

---------------------------------------------------------------------------
-- The map itself: square, bordered, wheel to zoom
---------------------------------------------------------------------------
local masking = false
local function Square()
	masking = true
	pcall(Minimap.SetMaskTexture, Minimap, SQUARE)
	masking = false
	if MinimapCompassTexture then MinimapCompassTexture:Hide() end
	if MinimapCompassTextureUnderlay then MinimapCompassTextureUnderlay:Hide() end
end

local function SkinMap()
	Square()
	hooksecurefunc(Minimap, "SetMaskTexture", function() if not masking then Square() end end)
	if MinimapCompassTexture then hooksecurefunc(MinimapCompassTexture, "Show", Square) end
	if MinimapCompassTextureUnderlay then hooksecurefunc(MinimapCompassTextureUnderlay, "Show", Square) end
	_G.GetMinimapShape = function() return "SQUARE" end
	for _, fn in ipairs({ "SetArchBlobRingScalar", "SetArchBlobRingAlpha", "SetQuestBlobRingScalar", "SetQuestBlobRingAlpha" }) do
		if Minimap[fn] then pcall(Minimap[fn], Minimap, 0) end
	end
	if EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_HybridMinimap", function()
			pcall(function()
				HybridMinimap.MapCanvas:SetUseMaskTexture(false)
				HybridMinimap.CircleMask:SetTexture(SQUARE)
				HybridMinimap.MapCanvas:SetUseMaskTexture(true)
			end)
		end)
	end

	-- the round frame, its north arrow, the zoom buttons, the day/night badge
	-- (some of these don't exist on every client, so each is looked up on its own)
	local MC = MinimapCluster or {}
	for _, f in pairs({ MinimapBorder or false, MinimapBorderTop or false, MinimapNorthTag or false,
		MiniMapWorldMapButton or false, MinimapZoomIn or false, MinimapZoomOut or false, Minimap.ZoomIn or false,
		Minimap.ZoomOut or false, MC.DielFrame or false, MC.BorderTop or false }) do
		if f then Conceal(f) end
	end
	Minimap:EnableMouseWheel(true)
	Minimap:SetScript("OnMouseWheel", function(self, d)
		local z = self:GetZoom() + (d > 0 and 1 or -1)
		self:SetZoom(math.max(0, math.min(self:GetZoomLevels() - 1, z)))
	end)

	-- border and shadow, just outside the map
	local frame = CreateFrame("Frame", nil, Minimap)
	frame:SetPoint("TOPLEFT", -1, 1)
	frame:SetPoint("BOTTOMRIGHT", 1, -1)
	frame:SetFrameLevel(math.max(0, Minimap:GetFrameLevel() - 1))
	ns:CreateShadow(frame)
	local edge = ns:CreateBorder(frame, "OVERLAY")
	local c = ns.db.global.borderColor
	ns:ColorBorder(edge, c.r, c.g, c.b, c.a)
	MM.frame = frame
end

---------------------------------------------------------------------------
-- The bar under it: zone, coordinates, clock
---------------------------------------------------------------------------
local PVP = {
	sanctuary = { 0.41, 0.80, 0.94 }, arena = { 1.0, 0.1, 0.1 }, combat = { 1.0, 0.1, 0.1 },
	friendly = { 0.1, 1.0, 0.1 }, hostile = { 1.0, 0.1, 0.1 }, contested = { 1.0, 0.7, 0.0 },
}

local function Coords()
	local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	if not map then return nil end
	local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
	if not ok or not pos then return nil end
	local x, y = pos:GetXY()
	if not x or (issecretvalue and issecretvalue(x)) or (x == 0 and y == 0) then return nil end
	return x * 100, y * 100
end

local function Clock()
	if GameTime_GetTime then
		local ok, t = pcall(GameTime_GetTime, true)
		if ok and t then return t end
	end
	return date("%H:%M")
end

local function BuildHeader()
	-- a secure button: a right-click runs the game's own calendar button, so the
	-- game opens its window itself (opening the game's windows from addon code leaves Optix's mark
	-- on them, and the game's Escape menu then gets blocked)
	local bar = CreateFrame("Button", nil, Minimap, "SecureActionButtonTemplate")
	-- laid over the bottom edge of the map, flush with its border
	bar:SetPoint("BOTTOMLEFT", Minimap, "BOTTOMLEFT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", 0, 0)
	bar:SetHeight(HEADER)
	bar:SetFrameLevel(Minimap:GetFrameLevel() + 5)
	bar:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local bg = bar:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.062, 0.066, 0.078, 0.85)
	local accent = bar:CreateTexture(nil, "ARTWORK")
	accent:SetPoint("TOPLEFT") accent:SetPoint("TOPRIGHT") accent:SetHeight(1)
	accent:SetColorTexture(A[1], A[2], A[3], 0.55)

	local zone = ns:NewText(bar, 11, "LEFT")
	zone:SetPoint("LEFT", 6, 0)
	local clock = ns:NewText(bar, 11, "RIGHT")
	clock:SetPoint("RIGHT", -6, 0)
	clock:SetTextColor(0.85, 0.87, 0.9)
	local coords = ns:NewText(bar, 10, "RIGHT")
	coords:SetPoint("RIGHT", clock, "LEFT", -8, 0)
	coords:SetTextColor(A[1], A[2], A[3])
	zone:SetPoint("RIGHT", coords, "LEFT", -6, 0)

	-- right-click: the game's own calendar button. (Left-click no longer opens the world map: the
	-- game has no button of its own for that here to hand the click to; press M.)
	if _G.GameTimeFrame then
		bar:SetAttribute("type2", "click")
		bar:SetAttribute("clickbutton2", _G.GameTimeFrame)
	end
	bar:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		local sub = GetMinimapZoneText and GetMinimapZoneText() or ""
		GameTooltip:SetText(sub, 1, 1, 1)
		local real = GetRealZoneText and GetRealZoneText()
		if real and real ~= sub then GameTooltip:AddLine(real, 0.8, 0.8, 0.8) end
		GameTooltip:AddLine("Right-click: calendar   (M: world map)", 0.6, 0.6, 0.6)
		GameTooltip:AddLine("Mouse wheel over the map zooms it", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	bar:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local acc = 1
	bar:SetScript("OnUpdate", function(_, el)
		acc = acc + el
		if acc < 0.2 then return end
		acc = 0
		local cfg = Cfg()
		local z = GetMinimapZoneText and GetMinimapZoneText() or ""
		local kind = GetZonePVPInfo and GetZonePVPInfo()
		local col = PVP[kind] or { 1, 0.86, 0.55 }
		zone:SetText(z)
		zone:SetTextColor(col[1], col[2], col[3])
		local x, y
		if cfg.coords then x, y = Coords() end
		coords:SetText(x and string.format("%.1f, %.1f", x, y) or "")
		clock:SetText(cfg.clock and Clock() or "")
	end)
	MM.header = bar

	-- Blizzard's header pieces this bar takes over
	if MinimapCluster then
		Fade(MinimapCluster.ZoneTextButton)
		local mc = MinimapCluster.MinimapContainer
		if mc and mc.PlayerCoords then Conceal(mc.PlayerCoords) end
	end
	Fade(MinimapZoneTextButton)
	Fade(TimeManagerClockButton)
end

---------------------------------------------------------------------------
-- Blizzard's own buttons: tracking and calendar in the top corners, mail bottom left
---------------------------------------------------------------------------
local function Place(f, point, x, y, scale)
	if not f then return end
	local busy = false
	local function put()
		if busy then return end
		busy = true
		pcall(function()
			f:ClearAllPoints()
			f:SetPoint(point, Minimap, point, x, y)
			if scale then f:SetScale(scale) end
			f:SetFrameLevel(Minimap:GetFrameLevel() + 6)
		end)
		busy = false
	end
	put()
	hooksecurefunc(f, "SetPoint", put)
end

local function PlaceBlizzard()
	Place(MinimapCluster and MinimapCluster.Tracking or MiniMapTracking, "TOPLEFT", 2, -2, 0.8)
	Place(GameTimeFrame, "TOPRIGHT", -2, -2, 0.75)
	Place(MinimapCluster and MinimapCluster.IndicatorFrame or MiniMapMailFrame, "BOTTOMLEFT", 2, HEADER + 2, 0.8)
end

---------------------------------------------------------------------------
-- Addon buttons (LibDBIcon, and other addons' own map buttons): flat squares in rows under the bar
---------------------------------------------------------------------------
local buttons, known = {}, {}
local placing = false
local drawer

local RING = { [136430] = true, [136467] = true }    -- the gold ring and the round background
local function IsRing(t)
	local tex = t.GetTexture and t:GetTexture()
	if RING[tex] then return true end
	if type(tex) == "string" then
		local s = tex:lower()
		return s:find("minimap%-trackingborder") or s:find("ui%-minimap%-background") or s:find("minimap%-tracking%-background")
	end
	return false
end

local function Restyle(b)
	for _, r in ipairs({ b:GetRegions() }) do
		if r.IsObjectType and r:IsObjectType("Texture") and IsRing(r) then
			r:SetTexture(nil)
			r:Hide()
		end
	end
	if b.border then b.border:SetTexture(nil) b.border:Hide() end
	if b.background then b.background:SetTexture(nil) b.background:Hide() end
	local bg = b:CreateTexture(nil, "BACKGROUND", nil, -7)
	bg:SetAllPoints()
	bg:SetColorTexture(0.10, 0.105, 0.12, 0.95)
	local edge = ns:CreateBorder(b, "OVERLAY")
	ns:ColorBorder(edge, 0, 0, 0, 1)
	b.optixEdge = edge
	if b.icon then
		b.icon:ClearAllPoints()
		b.icon:SetPoint("TOPLEFT", 2, -2)
		b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
		pcall(b.icon.SetTexCoord, b.icon, 0.08, 0.92, 0.08, 0.92)
		-- LibDBIcon nudges the icon on click; keep it framed
		if not b.optixIconHook then
			b.optixIconHook = true
			hooksecurefunc(b.icon, "SetTexCoord", function(icon, l)
				if l ~= 0.08 then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
			end)
		end
	end
	local hl = b.GetHighlightTexture and b:GetHighlightTexture()
	if hl then hl:SetColorTexture(A[1], A[2], A[3], 0.25) hl:SetAllPoints() end
	b:SetScript("OnDragStart", nil)
	b:SetScript("OnDragStop", nil)
	b:SetSize(BTN, BTN)
end

local function Layout()
	if placing or not drawer then return end
	placing = true
	local list = {}
	for _, b in ipairs(buttons) do
		if b:IsShown() then list[#list + 1] = b end
	end
	table.sort(list, function(a, b) return (a:GetName() or "") < (b:GetName() or "") end)
	local width = Minimap:GetWidth() or 140
	local per = math.max(1, math.floor((width + GAP) / (BTN + GAP)))
	for i, b in ipairs(list) do
		local col, row = (i - 1) % per, math.floor((i - 1) / per)
		pcall(function()
			b:SetParent(drawer)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", drawer, "TOPLEFT", col * (BTN + GAP), -row * (BTN + GAP))
			b:SetSize(BTN, BTN)
		end)
	end
	local rows = math.max(1, math.ceil(#list / per))
	drawer:SetHeight(#list > 0 and (rows * (BTN + GAP) - GAP) or 1)
	placing = false
end

local function Collect()
	local found = false
	local function take(b)
		if known[b] or not (b and b.GetName) then return end
		known[b] = true
		buttons[#buttons + 1] = b
		Restyle(b)
		hooksecurefunc(b, "SetPoint", function() if not placing then C_Timer.After(0, Layout) end end)
		b:HookScript("OnShow", function() C_Timer.After(0, Layout) end)
		b:HookScript("OnHide", function() C_Timer.After(0, Layout) end)
		found = true
	end
	local lib = LibStub and LibStub("LibDBIcon-1.0", true)
	if lib and lib.objects then
		for _, b in pairs(lib.objects) do take(b) end
	end
	-- and addon buttons made by hand rather than through LibDBIcon (Quest Pilot's, for one):
	-- named buttons on the map's edge with an icon, that aren't the game's own
	local GAME = { "^MiniMap", "^Minimap", "^GameTime", "^QueueStatus", "^Garrison", "^ExpansionLanding",
		"^Calendar", "^TimeManager", "^HybridMinimap", "^OptixBars" }
	local function addonButton(child, n)
		if not (n and child.IsObjectType and child:IsObjectType("Button") and child.icon) then return false end
		for _, pat in ipairs(GAME) do if n:find(pat) then return false end end
		return true
	end
	for _, parent in ipairs({ Minimap, MinimapBackdrop }) do
		if parent then
			for _, child in ipairs({ parent:GetChildren() }) do
				local n = child:GetName()
				if n and (n:find("^LibDBIcon10_") or addonButton(child, n)) then take(child) end
			end
		end
	end
	if found then Layout() end
end

local function BuildDrawer()
	drawer = CreateFrame("Frame", nil, Minimap)
	drawer:SetPoint("TOPLEFT", Minimap, "BOTTOMLEFT", 0, -4)
	drawer:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT", 0, -4)
	drawer:SetHeight(1)
	MM.drawer = drawer
	-- only on mouseover, if chosen
	local function wanted()
		if Cfg().buttons ~= "HOVER" then return 1 end
		return (Minimap:IsMouseOver() or drawer:IsMouseOver(4, -4, -4, 4) or (MM.header and MM.header:IsMouseOver())) and 1 or 0
	end
	-- a watcher outside the drawer, so it keeps running while the drawer is hidden
	local watch = CreateFrame("Frame", nil, Minimap)
	local acc = 0
	watch:SetScript("OnUpdate", function(_, el)
		acc = acc + el
		if acc < 0.1 then return end
		acc = 0
		local self = drawer
		local none = Cfg().buttons == "NONE"
		self:SetShown(not none)
		if none then return end
		local want = wanted()
		local a = self:GetAlpha()
		if a ~= want then self:SetAlpha(want == 1 and math.min(1, a + 0.34) or math.max(0, a - 0.34)) end
	end)
	Collect()
	local lib = LibStub and LibStub("LibDBIcon-1.0", true)
	if lib and lib.RegisterCallback then
		pcall(lib.RegisterCallback, MM, "LibDBIcon_IconCreated", function() C_Timer.After(0, Collect) end)
	end
	-- addons that make their button late
	local n = 0
	C_Timer.NewTicker(2, function() n = n + 1 Collect() end, 15)
end

---------------------------------------------------------------------------
-- Moving it: the map hangs off a holder that moves with Unlock bars, like a bar does
---------------------------------------------------------------------------
local function BuildHolder()
	local cfg = Cfg()
	local h = CreateFrame("Frame", "OptixBars_MinimapHolder", UIParent)
	h:SetMovable(true)
	h:SetClampedToScreen(true)
	h.key, h.label, h.insecure = "minimap", "Minimap", true
	h.pointTable = function() return Cfg().point end
	-- first time: right where the game had it, so nothing jumps
	if not cfg.point then
		local us, ms = UIParent:GetEffectiveScale(), Minimap:GetEffectiveScale()
		local right, top = Minimap:GetRight(), Minimap:GetTop()
		if right and top then
			cfg.point = { "TOPRIGHT", "TOPRIGHT", math.floor(right * ms / us - UIParent:GetWidth() + 0.5),
				math.floor(top * ms / us - UIParent:GetHeight() + 0.5) }
		else
			cfg.point = { "TOPRIGHT", "TOPRIGHT", -24, -24 }
		end
	end
	local function Size()
		local k = Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
		h:SetSize((Minimap:GetWidth() or 140) * k, (Minimap:GetHeight() or 140) * k)
	end
	MM.Size = Size
	pcall(Minimap.SetScale, Minimap, cfg.scale or 1)
	Size()
	hooksecurefunc(Minimap, "SetSize", Size)
	hooksecurefunc(Minimap, "SetScale", Size)
	ns:PlaceBar(h)
	-- keep the map on the holder, even when the game lays its corner out again
	local busy = false
	local function Anchor()
		if busy then return end
		busy = true
		pcall(function()
			Minimap:ClearAllPoints()
			Minimap:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
		end)
		busy = false
	end
	Anchor()
	hooksecurefunc(Minimap, "SetPoint", Anchor)
	MM.holder = h
	-- The game's corner frame stays behind, empty, once the map is out of it, and it can be laid
	-- out much larger than the map (on a new character it covered half the screen): it mustn't
	-- catch clicks, or right-click turning stops working under it.
	local function Through()
		if MinimapCluster then pcall(MinimapCluster.EnableMouse, MinimapCluster, false) end
	end
	Through()
	if MinimapCluster then
		hooksecurefunc(MinimapCluster, "EnableMouse", function(_, on) if on then C_Timer.After(0, Through) end end)
		if MinimapCluster.Layout then hooksecurefunc(MinimapCluster, "Layout", Through) end
	end
	local ev = CreateFrame("Frame")
	ev:RegisterEvent("PLAYER_ENTERING_WORLD")
	ev:SetScript("OnEvent", Through)
end

function MM.ResetPosition()
	Cfg().point = nil
	if MM.holder then
		Cfg().point = { "TOPRIGHT", "TOPRIGHT", -24, -24 }
		ns:PlaceBar(MM.holder)
	end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
-- another addon already reshaping the minimap? then leave it to that one
local function Conflict()
	if LeaPlusDB and LeaPlusDB["MinimapModder"] == "On" then return "Leatrix Plus (Enhance minimap)" end
	local A2 = C_AddOns or {}
	local loaded = A2.IsAddOnLoaded or IsAddOnLoaded
	for _, name in ipairs({ "SexyMap", "BasicMinimap", "MinimapButtonButton" }) do
		if loaded and loaded(name) then return name end
	end
end

function MM.Init()
	if MM.done or not ns.db or not Cfg().enabled or not Minimap then return end
	local other = Conflict()
	if other then
		ns.Print("Minimap styling is off because " .. other .. " already restyles the minimap. Turn one of them off to use the other.")
		return
	end
	MM.done = true
	local ok, err = pcall(function()
		SkinMap()
		BuildHolder()
		BuildHeader()
		PlaceBlizzard()
		BuildDrawer()
	end)
	if not ok then ns.Print("|cffff6060Minimap styling stopped after an error|r (please report): " .. tostring(err)) end
	if ns.unlocked and ns.UpdateMovers then ns:UpdateMovers() end
end

function MM.Apply()
	if not MM.done then return end
	pcall(Minimap.SetScale, Minimap, Cfg().scale or 1)
	if MM.Size then MM.Size() end
	if drawer then
		drawer:SetShown(Cfg().buttons ~= "NONE")
		drawer:SetAlpha(Cfg().buttons == "HOVER" and 0 or 1)
		Layout()
	end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
	-- after the other addons have made their buttons and Leatrix has read its settings
	C_Timer.After(0.5, MM.Init)
end)
