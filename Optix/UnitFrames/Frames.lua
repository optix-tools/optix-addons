-- Optix Unit Frames: spawning secure unit buttons, layout, movers, and events
local ADDON, root = ...
root.UF = root.UF or {}
local ns = root.UF
local floor, max, min = math.floor, math.max, math.min

ns.holders, ns.frames, ns.byUnit = {}, {}, {}
ns.unitOrder = { "player", "target", "targettarget", "focus", "pet", "party", "raid", "boss", "enemies" }
ns.unitLabels = {
	player = "Player", target = "Target", targettarget = "Target of Target",
	focus = "Focus", pet = "Pet", party = "Party", raid = "Raid", boss = "Boss", enemies = "Enemies",
}
-- enemies: one button per nameplate token; only the ones that exist are shown
ns.ENEMY_SLOTS = 40
ns.groupCount = { party = 4, raid = 40, boss = 5, enemies = ns.ENEMY_SLOTS }
ns.detachable = { player = true, target = true, focus = true }

local TEMPLATE = PingableUnitFrameMixin and "SecureUnitButtonTemplate,PingableUnitFrameTemplate" or "SecureUnitButtonTemplate"

---------------------------------------------------------------------------
-- Holders: plain frames that own a saved position; unit buttons hang off them
---------------------------------------------------------------------------
local function CreateHolder(key, label, pointFn)
	local h = CreateFrame("Frame", "OptixUF_" .. key .. "Holder", UIParent)
	h:SetSize(10, 10)
	h:SetPoint("CENTER")
	h:SetMovable(true)
	h:SetClampedToScreen(true)
	h.key, h.label, h.pointTable = key, label, pointFn
	ns.holders[key] = h
	return h
end

function ns:PlaceHolder(h)
	local p = h.pointTable()
	h:ClearAllPoints()
	h:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

---------------------------------------------------------------------------
-- Unit buttons
---------------------------------------------------------------------------
local function OnEnter(self)
	self.Highlight:Show()
	local mode = ns.db.units[self.key].tooltip
	if mode == "NEVER" or (mode == "OOC" and InCombatLockdown()) then return end
	if not ns.Exists(self.unit) then return end
	GameTooltip_SetDefaultAnchor(GameTooltip, self)
	GameTooltip:SetUnit(self.unit)
	GameTooltip:Show()
end

local function OnLeave(self)
	self.Highlight:Hide()
	GameTooltip:Hide()
end

function ns:CreateUnitButton(key, unit, holder, index)
	local f = CreateFrame("Button", "OptixUF_" .. key .. (index or ""), holder, TEMPLATE)
	f.key, f.unit, f.index = key, unit, index
	f:SetAttribute("unit", unit)
	f:SetAttribute("*type1", "target")
	f:SetAttribute("*type2", "togglemenu")
	if key == "enemies" then
		-- WoW Forever blocks targeting a mob through its nameplate unit, both
		-- with a unit frame's "target" action and with /target nameplateN, and
		-- a blocked attempt clears your target. So Enemies bars don't act on
		-- clicks; mobs that need a DoT are marked on their nameplates instead
		-- (Bars/Plates.lua), where clicking targets them.
		f:SetAttribute("*type1", nil)
		f:SetAttribute("*type2", nil)
	end
	f:RegisterForClicks("AnyUp")
	-- /optix debug click: report each click and whether it changed your target
	f:HookScript("PostClick", function(self, button)
		if not ns.clickTraceUntil or GetTime() > ns.clickTraceUntil then return end
		local u = self:GetAttribute("unit")
		local P = function(...) print("|cff5cabffOptix|r click:", ...) end
		local function show(fn, ...)
			local ok, v = pcall(fn, ...)
			if not ok then return "error" end
			if issecretvalue and issecretvalue(v) then return "secret" end
			return tostring(v)
		end
		P(format("%s %s on %s (unit %s, action %s, exists %s, in combat %s)", self:GetName() or "?", tostring(button),
			tostring(u), show(UnitName, u), tostring(self:GetAttribute("*type1")) .. (self:GetAttribute("*macrotext1") and (" '" .. self:GetAttribute("*macrotext1") .. "'") or ""), show(UnitExists, u), tostring(InCombatLockdown())))
		C_Timer.After(0.15, function()
			P(format("  your target is now %s; same as the clicked mob: %s", show(UnitName, "target"), show(UnitIsUnit, "target", u)))
		end)
	end)
	f:SetScript("OnEnter", OnEnter)
	f:SetScript("OnLeave", OnLeave)
	f:HookScript("OnShow", function(self) ns:UpdateFrame(self) end)
	ClickCastFrames = ClickCastFrames or {}
	ClickCastFrames[f] = true
	self:BuildFrame(f)
	self.byUnit[unit] = f
	return f
end

function ns:SpawnAll()
	if self.spawned then return end
	for _, key in ipairs(self.unitOrder) do
		local label = self.unitLabels[key]
		local h = CreateHolder(key, label, function() return ns.db.units[key].point end)
		local list = {}
		local n = self.groupCount[key]
		if key == "enemies" then
			local hdr = self:CreateEnemyHeader(h)
			for i = 1, n do
				list[i] = self:CreateUnitButton(key, "nameplate" .. i, hdr, i)
				self:AttachEnemyButton(hdr, list[i], i)
			end
		elseif n then
			for i = 1, n do list[i] = self:CreateUnitButton(key, key .. i, h, i) end
		else
			list[1] = self:CreateUnitButton(key, key, h)
		end
		self.frames[key] = list
		if key == "raid" then
			-- one mover per raid group; the raid's own holder only carries the scale
			for g = 1, 8 do
				local gh = CreateHolder("raid_g" .. g, "Raid group " .. g, function() return ns.db.units.raid.groupPoints[g] end)
				gh.groupOf = "raid"
			end
		end
		if self.detachable[key] then
			local ch = CreateHolder(key .. "_castbar", label .. " Cast Bar", function() return ns.db.units[key].castbar.point end)
			ch.castOf = key
		end
	end

	-- targettarget fires no UNIT_* events; poll it while shown
	local tot = self.frames.targettarget[1]
	tot:HookScript("OnUpdate", ns.SafeUpdate("Target of target", function(f, elapsed)
		f.t = (f.t or 0) + elapsed
		if f.t < 0.2 then return end
		f.t = 0
		if ns.Exists(f.unit) then
			ns:UpdateFrame(f, true)
			f.auraTick = (f.auraTick or 0) + 1
			if f.auraTick >= 3 then
				f.auraTick = 0
				ns:UpdateAuras(f)
			end
		end
	end))

	self:CreateClassPower(self.frames.player[1])
	C_Timer.NewTicker(0.3, function()
		for _, key in ipairs({ "party", "raid" }) do
			for _, f in ipairs(ns.frames[key]) do
				if f:IsVisible() then ns:UpdateRange(f) end
			end
		end
	end)
	-- DoT forecast shrinks as your DoTs tick, so redraw it a few times a second
	C_Timer.NewTicker(0.25, function()
		if not ns.db.global.dotForecast or ns.previewing then return end
		for _, key in ipairs({ "target", "enemies" }) do
			for _, f in ipairs(ns.frames[key] or {}) do
				if f:IsVisible() then ns:UpdateDotPred(f) end
			end
		end
	end)
	self.spawned = true
	self:RegisterEvents()
end

---------------------------------------------------------------------------
-- Layout + visibility
---------------------------------------------------------------------------
function ns:Activate(f)
	local cfg = self.db.units[f.key]
	UnregisterUnitWatch(f)
	UnregisterStateDriver(f, "visibility")
	UnregisterStateDriver(f, "skip")
	if not cfg.enabled then
		f:Hide()
		return
	end
	if self.previewing and f.key == "enemies" then return end -- header shows the preview set
	if self.previewing then
		f:Show()
		self:UpdateFrame(f)
		return
	end
	if f.key == "enemies" then
		-- the header decides which ones show and stacks them, in or out of combat
		RegisterUnitWatch(f, true)
		RegisterStateDriver(f, "skip", "[@" .. f.unit .. ",help][@" .. f.unit .. ",dead] 1; 0")
		return
	end
	if f.key == "raid" then
		RegisterStateDriver(f, "visibility", "[group:raid,@" .. f.unit .. ",exists] show; hide")
	elseif f.key == "party" then
		local cond = cfg.showInRaid and ("[@" .. f.unit .. ",exists] show; hide")
			or ("[group:raid] hide; [@" .. f.unit .. ",exists] show; hide")
		RegisterStateDriver(f, "visibility", cond)
	else
		RegisterUnitWatch(f)
	end
	if f:IsShown() then self:UpdateFrame(f) end
end

function ns:LayoutUnit(key)
	local cfg = self.db.units[key]
	local h = self.holders[key]
	local list = self.frames[key]
	local scale = cfg.scale * self.db.global.scale
	h:SetScale(scale)
	self:PlaceHolder(h)

	local w, hh = cfg.width, cfg.height
	local n = #list
	if key == "enemies" then
		for _, f in ipairs(list) do
			self:LayoutFrame(f)
			self:Activate(f)
		end
		self:LayoutEnemies()
		return
	end
	if key == "raid" then
		for _, f in ipairs(list) do
			self:LayoutFrame(f)
			self:Activate(f)
		end
		self:LayoutRaid()
		return
	end
	if n > 1 then
		local sp, grow = cfg.spacing, cfg.growth
		local vertical = (grow == "DOWN" or grow == "UP")
		for i, f in ipairs(list) do
			f:ClearAllPoints()
			local off = (i - 1) * (vertical and (hh + sp) or (w + sp))
			if grow == "DOWN" then f:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -off)
			elseif grow == "UP" then f:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, off)
			elseif grow == "RIGHT" then f:SetPoint("TOPLEFT", h, "TOPLEFT", off, 0)
			else f:SetPoint("TOPRIGHT", h, "TOPRIGHT", -off, 0) end
		end
		if vertical then h:SetSize(w, n * hh + (n - 1) * sp) else h:SetSize(n * w + (n - 1) * sp, hh) end
	else
		h:SetSize(w, hh)
		list[1]:ClearAllPoints()
		list[1]:SetPoint("CENTER", h, "CENTER")
	end

	local ch = self.holders[key .. "_castbar"]
	if ch then
		ch:SetScale(scale)
		ch:SetSize(cfg.castbar.width, cfg.castbar.height)
		self:PlaceHolder(ch)
	end

	for _, f in ipairs(list) do
		self:LayoutFrame(f)
		self:Activate(f)
	end
end

function ns:Refresh(key)
	if not self.spawned then return end
	if InCombatLockdown() then
		self.needsRefresh = true
		return
	end
	if key then
		self:LayoutUnit(key)
	else
		for _, k in ipairs(self.unitOrder) do self:LayoutUnit(k) end
	end
	self:LayoutClassPower()
	self:ApplyStrata()
	if self.unlocked then self:UpdateMovers() end
end

-- Keep the unit frames above ordinary windows (out of combat only: the frames
-- are secure). Some map and minimap addons leave an invisible map layer
-- across the whole screen that catches clicks meant for frames below it.
-- The big world map opens at the same layer as the raised unit frames, so
-- the frames drop down while it's open. The game won't let addons move unit
-- frames in combat: a map opened in combat is fixed as soon as combat ends.
-- The same goes for Blizzard's windows (quest dialogs, quest log, character,
-- spellbook, vendors, and the like) that open over the left side of the screen.
local PANELS = { "WorldMapFrame", "QuestFrame", "QuestLogFrame", "QuestLogDetailFrame", "GossipFrame",
	"CharacterFrame", "SpellBookFrame", "PlayerSpellsFrame", "PlayerTalentFrame", "TalentFrame", "ClassTalentFrame",
	"FriendsFrame", "MerchantFrame", "MailFrame", "OpenMailFrame", "TradeFrame", "BankFrame", "GuildBankFrame",
	"AuctionFrame", "AuctionHouseFrame", "ClassTrainerFrame", "TaxiFrame", "FlightMapFrame", "TradeSkillFrame",
	"ProfessionsFrame", "CraftFrame", "PetStableFrame", "DressUpFrame", "LFGParentFrame", "PVEFrame",
	"PVPFrame", "CommunitiesFrame", "GuildFrame", "AchievementFrame", "CollectionsJournal", "EncounterJournal",
	"ItemTextFrame", "TabardFrame", "GuildRegistrarFrame", "PetitionFrame", "InspectFrame", "KeyBindingFrame",
	"SettingsPanel", "GameMenuFrame", "MacroFrame", "HelpFrame", "TimeManagerFrame", "BarberShopFrame" }
local hooked = {}

local SLOTS = { "left", "center", "right", "doublewide", "fullscreen" }
local function MapOpen()
	-- any window in Blizzard's panel slots, whatever its name
	local get = rawget(_G, "GetUIPanel")
	if get then
		for _, slot in ipairs(SLOTS) do
			local ok, f = pcall(get, slot)
			if ok and f and f.IsShown and f:IsShown() then return true end
		end
	end
	for _, name in ipairs(PANELS) do
		local m = rawget(_G, name)
		if m and m.IsShown then
			local ok, shown = pcall(m.IsShown, m)
			if ok and shown == true then return true end
		end
	end
	return false
end

-- In combat the game won't let addons move unit frames, so the window comes
-- up to them instead: a window opened in combat is lifted above the unit
-- frames while it's open, then put back where it was. Only windows the game
-- doesn't protect are touched.
local lifted = {}
local function Lift(f)
	if not InCombatLockdown() or not f or lifted[f] then return end
	if not (f.GetFrameStrata and f.SetFrameStrata) then return end
	local okP, prot = pcall(f.IsProtected, f)
	if okP and prot then return end
	-- A window with pieces the game pins to their own layer (the macro window's icon grid and
	-- buttons) isn't lifted: raised past them, the window's own background would cover them.
	local okS0, own = pcall(f.GetFrameStrata, f)
	if okS0 and f.GetChildren then
		for _, c in ipairs({ f:GetChildren() }) do
			local okC, cs = pcall(c.GetFrameStrata, c)
			if okC and cs ~= own then return end
		end
	end
	local ok, strata = pcall(f.GetFrameStrata, f)
	if not ok or strata == "DIALOG" or strata == "FULLSCREEN" or strata == "FULLSCREEN_DIALOG" or strata == "TOOLTIP" then return end
	if pcall(f.SetFrameStrata, f, "DIALOG") then lifted[f] = strata end
end
local function Lower(f)
	local strata = f and lifted[f]
	if not strata then return end
	lifted[f] = nil
	pcall(f.SetFrameStrata, f, strata)
end
ns.LiftWindow, ns.LowerWindow = Lift, Lower

function ns:WatchWorldMap()
	for _, name in ipairs(PANELS) do
		local m = rawget(_G, name)
		if m and not hooked[m] and m.HookScript then
			hooked[m] = true
			pcall(m.HookScript, m, "OnShow", function(f) Lift(f); ns:ApplyStrata() end)
			pcall(m.HookScript, m, "OnHide", function(f) Lower(f); ns:ApplyStrata() end)
		end
	end
end

do
	local ev = CreateFrame("Frame")
	ev:RegisterEvent("PLAYER_LOGIN")
	ev:RegisterEvent("ADDON_LOADED")
	ev:RegisterEvent("PLAYER_REGEN_ENABLED")
	-- catches windows opened in ways the hooks don't see; changes nothing
	-- unless the answer changed
	C_Timer.NewTicker(0.5, function()
		if ns.db and not InCombatLockdown() then ns:ApplyStrata() end
	end)
	if hooksecurefunc then
		if rawget(_G, "ShowUIPanel") then
			hooksecurefunc("ShowUIPanel", function(f) Lift(f); if ns.db then ns:ApplyStrata() end end)
		end
		if rawget(_G, "HideUIPanel") then
			hooksecurefunc("HideUIPanel", function(f) Lower(f); if ns.db then ns:ApplyStrata() end end)
		end
	end
	ev:SetScript("OnEvent", function(_, event, name)
		if event == "PLAYER_REGEN_ENABLED" then
			for f in pairs(lifted) do Lower(f) end
			if ns.db then ns:ApplyStrata() end
		else
			ns:WatchWorldMap()   -- Blizzard loads many of these windows on demand
		end
	end)
end

function ns:ApplyStrata()
	if InCombatLockdown() then return end
	local strata = (self.db.global.frameAbove == false or MapOpen()) and "MEDIUM" or "HIGH"
	for _, h in pairs(self.holders) do
		if h.GetFrameStrata and h:GetFrameStrata() ~= strata then pcall(h.SetFrameStrata, h, strata) end
	end
end

---------------------------------------------------------------------------
-- Preview / test mode / unlock
---------------------------------------------------------------------------
function ns:SetPreview(on)
	if InCombatLockdown() then
		ns.Print("Can't change test mode in combat.")
		return
	end
	self.previewing = on and true or false
	for _, key in ipairs(self.unitOrder) do
		for _, f in ipairs(self.frames[key]) do
			if not on and f.Castbar.mode == "preview" then
				f.Castbar.mode = nil
				f.Castbar:Hide()
			end
			local ok, err = pcall(self.Activate, self, f)
			if not ok and not self.previewErrorShown then
				self.previewErrorShown = true
				ns.Print("|cffff6060preview error|r (please report): " .. tostring(err))
			end
		end
	end
	pcall(self.LayoutEnemies, self)
	pcall(self.LayoutRaid, self)
	if self.Lead then pcall(self.Lead.Refresh) end
end

function ns:ToggleTest()
	self.testMode = not self.testMode
	self:SetPreview(self.testMode or self.unlocked)
	self:RefreshCombatBorder()
	if self.Options then self.Options:UpdateFooter() end
end

local function GetMover(h)
	if h.mover then return h.mover end
	local m = CreateFrame("Frame", nil, UIParent)
	m:SetAllPoints(h)
	m:SetFrameStrata("DIALOG")
	m:EnableMouse(true)
	local bg = m:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.36, 0.67, 1.0, 0.22)
	m.edge = ns:CreateBorder(m)
	ns:ColorBorder(m.edge, 0.36, 0.67, 1.0, 0.9)
	m.label = m:CreateFontString(nil, "OVERLAY")
	m.label:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
	m.label:SetPoint("CENTER")
	m.label:SetText(h.label)
	m.coords = m:CreateFontString(nil, "OVERLAY")
	m.coords:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
	m.coords:SetPoint("BOTTOM", m, "TOP", 0, 3)
	m.coords:SetTextColor(0.7, 0.85, 1)

	local function Save()
		local p, _, rp, x, y = h:GetPoint(1)
		local t = h.pointTable()
		t[1], t[2], t[3], t[4] = p, rp, floor(x + 0.5), floor(y + 0.5)
		ns:PlaceHolder(h)
		m.coords:SetFormattedText("%s  %d, %d", t[1], t[3], t[4])
	end
	m:SetScript("OnMouseDown", function(_, btn)
		if btn == "LeftButton" then h:StartMoving() end
	end)
	m:SetScript("OnMouseUp", function(_, btn)
		h:StopMovingOrSizing()
		Save()
		if btn == "RightButton" and ns.Options then
			root:OpenModule("UF", h.castOf or h.groupOf or h.key)
		end
	end)
	m:EnableMouseWheel(true)
	m:SetScript("OnMouseWheel", function(_, d)
		-- nudge: wheel = vertical, shift+wheel = horizontal
		local t = h.pointTable()
		if IsShiftKeyDown() then t[3] = t[3] + d else t[4] = t[4] + d end
		ns:PlaceHolder(h)
		m.coords:SetFormattedText("%s  %d, %d", t[1], t[3], t[4])
	end)
	m:SetScript("OnShow", function()
		local t = h.pointTable()
		m.coords:SetFormattedText("%s  %d, %d", t[1], t[3], t[4])
	end)
	m:Hide()
	h.mover = m
	return m
end

local grid
local function ShowGrid(on)
	if not on then
		if grid then grid:Hide() end
		return
	end
	if not grid then
		grid = CreateFrame("Frame", nil, UIParent)
		grid:SetAllPoints(UIParent)
		grid:SetFrameStrata("BACKGROUND")
		local w, h = UIParent:GetWidth(), UIParent:GetHeight()
		local step = 32
		for x = 0, floor(w / 2), step do
			for _, sx in ipairs({ -1, 1 }) do
				local t = grid:CreateTexture(nil, "BACKGROUND")
				local center = x == 0
				t:SetColorTexture(center and 0.36 or 1, center and 0.67 or 1, 1, center and 0.6 or 0.08)
				t:SetPoint("TOP", grid, "TOP", sx * x, 0)
				t:SetPoint("BOTTOM", grid, "BOTTOM", sx * x, 0)
				t:SetWidth(1)
			end
		end
		for y = 0, floor(h / 2), step do
			for _, sy in ipairs({ -1, 1 }) do
				local t = grid:CreateTexture(nil, "BACKGROUND")
				local center = y == 0
				t:SetColorTexture(center and 0.36 or 1, center and 0.67 or 1, 1, center and 0.6 or 0.08)
				t:SetPoint("LEFT", grid, "LEFT", 0, sy * y)
				t:SetPoint("RIGHT", grid, "RIGHT", 0, sy * y)
				t:SetHeight(1)
			end
		end
	end
	grid:Show()
end

function ns:UpdateMovers()
	for key, h in pairs(self.holders) do
		local m = GetMover(h)
		local show
		if h.castOf then
			local cfg = self.db.units[h.castOf]
			show = cfg.enabled and cfg.castbar.enabled and cfg.castbar.detached
		elseif h.showMover then
			show = h.showMover()
		elseif h.groupOf then
			show = self.db.units[h.groupOf].enabled
		elseif key == "raid" then
			show = false                  -- the groups move one by one
		else
			show = self.db.units[key].enabled
		end
		m:SetShown(self.unlocked and show and true or false)
	end
end

function ns:Unlock()
	if InCombatLockdown() then
		ns.Print("Can't unlock frames in combat.")
		return
	end
	self.unlocked = true
	ShowGrid(true)
	self:UpdateMovers()
	self:SetPreview(true)
	ns.Print("Frames unlocked. Drag to move, mouse wheel to nudge (Shift = horizontal), right-click for settings. /optix lock when done.")
	if self.Options then self.Options:UpdateFooter() end
end

function ns:Lock()
	self.unlocked = false
	ShowGrid(false)
	self:UpdateMovers()
	if not InCombatLockdown() then self:SetPreview(self.testMode) end
	if self.Options then self.Options:UpdateFooter() end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local UNIT_EVENTS = {
	UNIT_HEALTH = "UpdateHealth", UNIT_MAXHEALTH = "UpdateHealth",
	UNIT_ABSORB_AMOUNT_CHANGED = "UpdateHealth", UNIT_HEAL_PREDICTION = "UpdateHealth",
	UNIT_FLAGS = "UpdateHealth",
	UNIT_POWER_FREQUENT = "UpdatePower", UNIT_MAXPOWER = "UpdatePower", UNIT_DISPLAYPOWER = "UpdatePower",
	UNIT_NAME_UPDATE = "UpdateName", UNIT_LEVEL = "UpdateName", UNIT_CLASSIFICATION_CHANGED = "UpdateName",
	UNIT_FACTION = "UpdateFrame", UNIT_CONNECTION = "UpdateFrame",
	UNIT_PORTRAIT_UPDATE = "UpdatePortraitForce", UNIT_MODEL_CHANGED = "UpdatePortraitForce",
	UNIT_AURA = "UpdateAuras",
}
local CAST_EVENTS = {
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
	"UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
	"UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_UPDATE", "UNIT_SPELLCAST_EMPOWER_STOP",
}
local IS_CAST = {}
for _, e in ipairs(CAST_EVENTS) do IS_CAST[e] = true end

---------------------------------------------------------------------------
-- Raid: one column per raid group (or one row, growing sideways), in group order.
-- Where a raid member sits can only change out of combat; someone joining or
-- moving groups mid-fight still shows, and their spot is fixed when combat ends.
---------------------------------------------------------------------------
function ns:LayoutRaid()
	if InCombatLockdown() then
		self.needsRaidLayout = true
		return
	end
	self.needsRaidLayout = nil
	local cfg = self.db.units.raid
	local list = self.frames.raid
	local w, hh, sp = cfg.width, cfg.height, cfg.spacing
	local grow = cfg.growth
	local vertical = grow == "DOWN" or grow == "UP"
	local scale = cfg.scale * self.db.global.scale
	-- each group's holder: where you put it, sized for five
	local len = 5 * (vertical and hh or w) + 4 * sp
	for g = 1, 8 do
		local gh = self.holders["raid_g" .. g]
		gh:SetScale(scale)
		self:PlaceHolder(gh)
		if vertical then gh:SetSize(w, len) else gh:SetSize(len, hh) end
	end
	-- which group and place in it for each raid slot
	local count = {}
	for i, f in ipairs(list) do
		local g
		if self.previewing then
			g = floor((i - 1) / 5) + 1
		else
			local ok, name, _, sub = pcall(GetRaidRosterInfo, i)
			if ok and name and sub then g = sub end
		end
		g = g or 1
		count[g] = (count[g] or 0) + 1
		local along = (min(count[g], 5) - 1) * ((vertical and hh or w) + sp)
		local gh = self.holders["raid_g" .. g]
		f:ClearAllPoints()
		if grow == "DOWN" then f:SetPoint("TOPLEFT", gh, "TOPLEFT", 0, -along)
		elseif grow == "UP" then f:SetPoint("BOTTOMLEFT", gh, "BOTTOMLEFT", 0, along)
		elseif grow == "RIGHT" then f:SetPoint("TOPLEFT", gh, "TOPLEFT", along, 0)
		else f:SetPoint("TOPRIGHT", gh, "TOPRIGHT", -along, 0) end
	end
	self:LabelRaidGroups()
end

-- "Group 3" over each raid group that has anyone in it (beside it, for groups that grow
-- sideways). Plain text on the group's holder, so it can change in combat too.
function ns:LabelRaidGroups(count)
	local cfg = self.db.units.raid
	if not count then
		count = {}
		for i = 1, 40 do
			local g
			if self.previewing then
				g = floor((i - 1) / 5) + 1
			else
				local ok, name, _, sub = pcall(GetRaidRosterInfo, i)
				if ok and name and sub and not ns.IsSecret(sub) then g = sub end
			end
			if g then count[g] = (count[g] or 0) + 1 end
		end
	end
	local inRaid = self.previewing or (IsInRaid and IsInRaid())
	for g = 1, 8 do
		local gh = self.holders["raid_g" .. g]
		if gh then
			if not gh.groupLabel then
				gh.groupLabel = gh:CreateFontString(nil, "OVERLAY")
				gh.groupLabel:SetTextColor(0.72, 0.77, 0.85)
				gh.groupLabel:SetShadowOffset(1, -1)
			end
			local t = gh.groupLabel
			self:SetFont(t, math.max(9, (cfg.name and cfg.name.size or 10)))
			t:SetText("Group " .. g)
			t:ClearAllPoints()
			local grow = cfg.growth
			if grow == "DOWN" then t:SetPoint("BOTTOMLEFT", gh, "TOPLEFT", 1, 2)
			elseif grow == "UP" then t:SetPoint("TOPLEFT", gh, "BOTTOMLEFT", 1, -2)
			elseif grow == "RIGHT" then t:SetPoint("RIGHT", gh, "LEFT", -4, 0)
			else t:SetPoint("LEFT", gh, "RIGHT", 4, 0) end
			t:SetShown(cfg.groupLabels ~= false and inRaid and (count[g] or 0) > 0)
		end
	end
end

-- put the groups back side by side (or one under another, for sideways groups), from group 1's spot
function ns:LineUpRaidGroups()
	local cfg = self.db.units.raid
	local first = cfg.groupPoints[1]
	local vertical = cfg.growth == "DOWN" or cfg.growth == "UP"
	local gap = cfg.groupSpacing or 8
	for g = 2, 8 do
		local t = cfg.groupPoints[g]
		t[1], t[2] = first[1], first[2]
		if vertical then
			t[3], t[4] = first[3] + (g - 1) * (cfg.width + gap), first[4]
		else
			t[3], t[4] = first[3], first[4] - (g - 1) * (cfg.height + gap)
		end
	end
	self:Refresh("raid")
end

local function UpdateUnit(unit)
	local f = ns.byUnit[unit]
	if f and f:IsShown() then ns:UpdateFrame(f) end
end

local function UpdateIndicatorsFor(keys)
	for _, key in ipairs(keys) do
		for _, f in ipairs(ns.frames[key]) do
			if f:IsShown() and ns.Exists(f.unit) then ns:UpdateIndicators(f) end
		end
	end
end

local CLASSPOWER_LAYOUT = {
	UPDATE_SHAPESHIFT_FORM = true, PLAYER_SPECIALIZATION_CHANGED = true,
	PLAYER_TALENT_UPDATE = true, TRAIT_CONFIG_UPDATED = true,
}

local HANDLERS = {
	PLAYER_ENTERING_WORLD = function()
		for _, key in ipairs(ns.unitOrder) do
			for _, f in ipairs(ns.frames[key]) do
				if f:IsShown() then ns:UpdateFrame(f) end
			end
		end
		ns:LayoutClassPower()
	end,
	PLAYER_TARGET_CHANGED = function()
		UpdateUnit("target")
		UpdateUnit("targettarget")
		for _, f in ipairs(ns.frames.enemies or {}) do ns:UpdateEnemyTarget(f) end
	end,
	UNIT_TARGET = function(unit)
		if unit == "target" then UpdateUnit("targettarget") end
	end,
	PLAYER_FOCUS_CHANGED = function() UpdateUnit("focus") end,
	UNIT_PET = function(unit) if unit == "player" then UpdateUnit("pet") end end,
	GROUP_ROSTER_UPDATE = function()
		pcall(ns.LabelRaidGroups, ns)
		for i = 1, 4 do UpdateUnit("party" .. i) end
		for i = 1, 40 do UpdateUnit("raid" .. i) end
		ns:LayoutRaid()
		UpdateIndicatorsFor({ "player" })
	end,
	NAME_PLATE_UNIT_ADDED = function(unit) UpdateUnit(unit); ns:UpdateEnemyTarget(ns.byUnit[unit]) end,
	NAME_PLATE_UNIT_REMOVED = function(unit) UpdateUnit(unit) end,
	INSTANCE_ENCOUNTER_ENGAGE_UNIT = function()
		for i = 1, 5 do UpdateUnit("boss" .. i) end
	end,
	RAID_TARGET_UPDATE = function() UpdateIndicatorsFor(ns.unitOrder) end,
	PARTY_LEADER_CHANGED = function() UpdateIndicatorsFor({ "player", "party", "raid" }) end,
	PLAYER_ROLES_ASSIGNED = function() UpdateIndicatorsFor({ "player", "party", "raid" }) end,
	PLAYER_REGEN_DISABLED = function() UpdateIndicatorsFor({ "player" }) end,
	PLAYER_REGEN_ENABLED = function() UpdateIndicatorsFor({ "player" }) end,
	PLAYER_UPDATE_RESTING = function() UpdateIndicatorsFor({ "player" }) end,
}

function ns:RegisterEvents()
	local E = CreateFrame("Frame")
	local function Reg(ev) pcall(E.RegisterEvent, E, ev) end
	for ev in pairs(UNIT_EVENTS) do Reg(ev) end
	for _, ev in ipairs(CAST_EVENTS) do Reg(ev) end
	for ev in pairs(HANDLERS) do Reg(ev) end
	for ev in pairs(CLASSPOWER_LAYOUT) do Reg(ev) end
	E:SetScript("OnEvent", function(_, event, unit, ...)
		local method = UNIT_EVENTS[event]
		if method then
			local f = ns.byUnit[unit]
			if f and f:IsVisible() then ns[method](ns, f) end
			if unit == "player" then
				if event == "UNIT_POWER_FREQUENT" then
					ns:UpdateClassPower()
				elseif event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
					ns:LayoutClassPower()
				end
			end
			return
		end
		if IS_CAST[event] then
			local f = ns.byUnit[unit]
			if f and f:IsVisible() then ns:CastEvent(f, event, ...) end
			return
		end
		if CLASSPOWER_LAYOUT[event] then
			ns:LayoutClassPower()
			return
		end
		local h = HANDLERS[event]
		if h then h(unit, ...) end
	end)
end
