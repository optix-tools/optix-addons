-- Optix Bars: bars, paging, visibility, fading, movers, keybinds, events
local ADDON, root = ...
root.Bars = root.Bars or {}
local ns = root.Bars
local IsSecret, Bool = ns.IsSecret, ns.Bool
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max

-- Each Optix bar reads the same action slots as a Blizzard bar and answers
-- that bar's existing keybinds, so spells and keys carry over untouched.
ns.barDefs = {
	{ key = "bar1", label = "Bar 1", page = 1, bind = "ACTIONBUTTON", paged = true },
	{ key = "bar2", label = "Bar 2", page = 6, bind = "MULTIACTIONBAR1BUTTON" },
	{ key = "bar3", label = "Bar 3", page = 5, bind = "MULTIACTIONBAR2BUTTON" },
	{ key = "bar4", label = "Bar 4", page = 3, bind = "MULTIACTIONBAR3BUTTON" },
	{ key = "bar5", label = "Bar 5", page = 4, bind = "MULTIACTIONBAR4BUTTON" },
	{ key = "bar6", label = "Bar 6", page = 2 },
	{ key = "pet", label = "Pet Bar", kind = "pet", count = 10, bind = "BONUSACTIONBUTTON" },
	{ key = "stance", label = "Stance Bar", kind = "stance", count = 10, bind = "SHAPESHIFTBUTTON" },
	{ key = "micro", label = "Micro Menu", kind = "micro" },
	{ key = "bags", label = "Bags", kind = "bags" },
}
ns.bars = {}
ns.barLabels = {}
for _, d in ipairs(ns.barDefs) do ns.barLabels[d.key] = d.label end

---------------------------------------------------------------------------
-- Paging for bar 1 (no secure snippets: buttons inherit the bar's
-- "actionpage" attribute, which Blizzard's attribute driver sets)
---------------------------------------------------------------------------
local function BarIndex(name, default)
	local fn = C_ActionBar and C_ActionBar[name] or _G[name]
	local v = fn and Bool(fn)
	if type(v) == "number" and v > 0 then return v end
	return default
end

local FORM_PAGE = {
	[768] = 7, [5487] = 9, [9634] = 9, [24858] = 10, -- cat, bear, dire bear, moonkin
	[2457] = 7, [71] = 8, [2458] = 9,                  -- battle, defensive, berserker
}

function ns:PageCondition()
	local O = BarIndex("GetOverrideBarIndex", 14)
	local V = BarIndex("GetVehicleBarIndex", 12)
	local T = BarIndex("GetTempShapeshiftBarIndex", 13)
	local c = string.format("[overridebar] %d; [vehicleui] %d; [possessbar] %d; [shapeshift] %d; [bonusbar:5] 11; ", O, V, V, T)
	local class = select(2, UnitClass("player"))
	if self.db.global.stancePaging and (class == "WARRIOR" or class == "DRUID" or class == "ROGUE") then
		-- Forever doesn't page the bar for forms (bear form leaves the bonus bar at 0), so page by
		-- the form you're in, using the same pages the game would: cat 7 (prowling 8), bear 9,
		-- moonkin 10; battle 7, defensive 8, berserker 9; stealth 7
		local n = Bool(GetNumShapeshiftForms) or 0
		for i = 1, n do
			local ok, _, _, _, id = pcall(GetShapeshiftFormInfo, i)
			local page = ok and not IsSecret(id) and FORM_PAGE[id]
			if page == 7 and class == "DRUID" then
				c = c .. string.format("[form:%d,stealth] 8; ", i)
			end
			if page then c = c .. string.format("[form:%d] %d; ", i, page) end
		end
		if class == "ROGUE" then c = c .. "[stealth] 7; " end
		c = c .. "[bonusbar:1] 7; [bonusbar:2] 8; [bonusbar:3] 9; [bonusbar:4] 10; "
	end
	return c .. "[bar:2] 2; [bar:3] 3; [bar:4] 4; [bar:5] 5; [bar:6] 6; 1"
end

---------------------------------------------------------------------------
-- Creation
---------------------------------------------------------------------------
local function FadeOnUpdate(bar, elapsed)
	bar.t = (bar.t or 0) + elapsed
	if bar.t < 0.05 then return end
	bar.t = 0
	local cfg = ns.db.bars[bar.key]
	local target = cfg.alpha
	if cfg.fade and not ns.unlocked and not ns.bindMode and not ns.showGrid then
		local over = bar:IsMouseOver() or (SpellFlyout and SpellFlyout:IsShown() and SpellFlyout:GetParent() and
			SpellFlyout:GetParent():GetParent() == bar)
		target = over and cfg.alpha or cfg.fadeAlpha
	end
	local cur = bar:GetAlpha()
	if math.abs(cur - target) < 0.02 then
		bar:SetAlpha(target)
	else
		bar:SetAlpha(cur + (target - cur) * 0.35)
	end
end

function ns:CreateBar(def)
	-- Protected bar frame: its "actionpage" attribute feeds the secure click
	-- path, so it must not be an ordinary (taintable) frame.
	local bar = CreateFrame("Frame", "OptixBars_" .. def.key, UIParent, "SecureFrameTemplate")
	bar.key, bar.def, bar.label = def.key, def, def.label
	bar:SetMovable(true)
	bar:SetClampedToScreen(true)
	bar:SetSize(10, 10)
	bar:SetPoint("CENTER")
	bar.pointTable = function() return ns.db.bars[def.key].point end
	bar.buttons = {}
	local n = def.count or 12
	if def.kind == "micro" then
		self:CreateMicroButtons(bar)
		n = 0
	elseif def.kind == "bags" then
		self:CreateBagButtons(bar)
		n = 0
	end
	for i = 1, n do
		local b
		if def.kind == "pet" then
			b = self:CreatePetButton(bar, i)
		elseif def.kind == "stance" then
			b = self:CreateStanceButton(bar, i)
		else
			b = self:CreateActionButton(bar, i)
		end
		if def.bind then b.bindCommand = def.bind .. i end
		bar.buttons[i] = b
	end
	if not def.kind then
		if def.paged then
			RegisterAttributeDriver(bar, "actionpage", self:PageCondition())
		else
			bar:SetAttribute("actionpage", def.page)
		end
		bar:HookScript("OnAttributeChanged", function(self, name)
			if name == "actionpage" then
				for _, b in ipairs(self.buttons) do ns:UpdateAction(b) end
			end
		end)
	end
	bar:SetScript("OnUpdate", ns.SafeUpdate(def.label .. " fade", FadeOnUpdate))
	if def.kind == "micro" or def.kind == "bags" then
		bar:HookScript("OnShow", function() ns:QueueMicroLayout() end)
	end
	self.bars[def.key] = bar
	return bar
end

function ns:SpawnAll()
	if self.spawned then return end
	for _, def in ipairs(self.barDefs) do self:CreateBar(def) end
	if self.CreateTracking then self:CreateTracking() end
	if self.InitDots then self:InitDots() end
	self.spawned = true
	self:RegisterEvents()
	C_Timer.NewTicker(0.5, function() ns:PollRange() end)
end

---------------------------------------------------------------------------
-- Layout and visibility (out of combat only)
---------------------------------------------------------------------------
-- where each anchor sits across a bar (0 = left/bottom, 1 = right/top)
local FX = { LEFT = 0, TOPLEFT = 0, BOTTOMLEFT = 0, RIGHT = 1, TOPRIGHT = 1, BOTTOMRIGHT = 1 }
local FY = { BOTTOM = 0, BOTTOMLEFT = 0, BOTTOMRIGHT = 0, TOP = 1, TOPLEFT = 1, TOPRIGHT = 1 }

-- dx, dy: how far to shift so a bar that's smaller than its unlocked size (the stance bar
-- shows only your forms) keeps its top-left corner where you put it
function ns:PlaceBar(bar, dx, dy)
	local p = bar.pointTable()
	bar:ClearAllPoints()
	bar:SetPoint(p[1], UIParent, p[2], p[3] + (dx or 0), p[4] + (dy or 0))
end

local function Span(n, perRow, s, sp)
	perRow = max(1, min(perRow, max(n, 1)))
	local rows = max(1, ceil(max(n, 1) / perRow))
	return perRow * s + (perRow - 1) * sp, rows * s + (rows - 1) * sp
end

local VIS = {
	ALWAYS = "show",
	COMBAT = "[combat] show; hide",
	NOCOMBAT = "[combat] hide; show",
	HIDDEN = "hide",
}

function ns:VisibilityCondition(bar)
	local cfg = self.db.bars[bar.key]
	if not cfg.enabled then return "hide" end
	if self.unlocked or self.bindMode then return "show" end
	local base = VIS[cfg.visibility] or "show"
	local prefix = "[petbattle] hide; "
	if bar.def.kind == "pet" then
		prefix = prefix .. "[nopet] hide; [overridebar][vehicleui][possessbar] hide; "
	elseif bar.def.kind == "stance" then
		if (Bool(GetNumShapeshiftForms) or 0) == 0 then return "hide" end
		prefix = prefix .. "[overridebar][vehicleui][possessbar] hide; "
	end
	return prefix .. base
end

function ns:VisibleButtonCount(bar)
	if bar.def.kind == "micro" or bar.def.kind == "bags" then return #bar.buttons end
	local cfg = self.db.bars[bar.key]
	local n = min(cfg.buttons, #bar.buttons)
	if bar.def.kind == "stance" and not self.unlocked then
		local forms = Bool(GetNumShapeshiftForms) or 0
		n = min(n, max(forms, 0))
	end
	return n
end

function ns:LayoutBar(bar)
	local cfg = self.db.bars[bar.key]
	bar:SetScale(cfg.scale * self.db.global.scale)

	-- ordered list of buttons to place; micro/bag bars mirror what Blizzard shows
	local list = {}
	if bar.def.kind == "micro" or bar.def.kind == "bags" then
		list = self:ForwardVisible(bar)
	else
		for i = 1, self:VisibleButtonCount(bar) do list[i] = bar.buttons[i] end
	end
	local placed = {}
	for _, b in ipairs(list) do placed[b] = true end
	local n = #list
	local perRow = max(1, min(cfg.perRow, max(n, 1)))
	local s, sp = cfg.size, cfg.spacing
	for i, b in ipairs(list) do
		local col = (i - 1) % perRow
		local row = floor((i - 1) / perRow)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", bar, "TOPLEFT", col * (s + sp), -row * (s + sp))
		self:StyleButton(b, cfg)
		b:Show()
	end
	-- micro/bag bars: hand back Blizzard buttons for slots you've hidden
	-- before our button hides, so their visibility never changes in our code
	self:SyncAdoption(bar, placed)
	for _, b in ipairs(bar.buttons) do
		if not placed[b] then
			-- (a hidden button still keeps a position, for anything anchored to it)
			if not b:GetPoint() then b:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0) end
			b:Hide()
		end
	end
	self:AdoptPlaced(bar, list)
	local w, h = Span(n, cfg.perRow, s, sp)
	bar:SetSize(w, h)
	local dx, dy = 0, 0
	if bar.def.kind == "stance" then
		local W, H = Span(min(cfg.buttons, #bar.buttons), cfg.perRow, s, sp)
		local a = bar.pointTable()[1]
		dx = (FX[a] or 0.5) * (w - W)
		dy = (1 - (FY[a] or 0.5)) * (H - h)
	end
	self:PlaceBar(bar, dx, dy)

	if bar.def.kind == "stance" then self:UpdateStanceAttributes(bar) end
	RegisterStateDriver(bar, "visibility", self:VisibilityCondition(bar))
	if not cfg.fade then bar:SetAlpha(cfg.alpha) end
	for _, b in ipairs(list) do self:UpdateButton(b) end
end

function ns:Refresh(key)
	if not self.spawned then return end
	if InCombatLockdown() then
		self.needsRefresh = true
		return
	end
	local paged = self.bars.bar1
	if paged then RegisterAttributeDriver(paged, "actionpage", self:PageCondition()) end
	if key then
		self:LayoutBar(self.bars[key])
	else
		for _, def in ipairs(self.barDefs) do self:LayoutBar(self.bars[def.key]) end
	end
	self:ApplyBindings()
	self:ApplyMoveKey()
	if self.LayoutTracking then self:LayoutTracking() end
	if self.dotsReady then self:RefreshDotButtons() end
	if self.unlocked then self:UpdateMovers() end
end

function ns:ForEachButton(fn)
	for _, def in ipairs(self.barDefs) do
		local bar = self.bars[def.key]
		if bar and self.db.bars[def.key].enabled then
			for i = 1, self:VisibleButtonCount(bar) do fn(bar.buttons[i]) end
		end
	end
end

function ns:ForEachAction(fn)
	self:ForEachButton(function(b) if b.kind == "action" then fn(b) end end)
end

---------------------------------------------------------------------------
-- Keybindings
---------------------------------------------------------------------------
local bindOwner = CreateFrame("Frame")

-- Redirects keys bound to Blizzard's bar commands to the matching Optix button.
function ns:ApplyBindings()
	if InCombatLockdown() then
		self:RunOOC(function() ns:ApplyBindings() end)
		return
	end
	-- Override changes can themselves fire UPDATE_BINDINGS; ignore our own echo.
	self.lastBindApply = GetTime()
	ClearOverrideBindings(bindOwner)
	self:ForEachButton(function(b)
		if b.bindCommand then
			for _, key in ipairs({ GetBindingKey(b.bindCommand) }) do
				SetOverrideBindingClick(bindOwner, false, key, b:GetName(), "LeftButton")
			end
		end
		self:UpdateHotkey(b)
	end)
end

-- Keybind mode: hover a button, press a key. Esc clears.
local binder = CreateFrame("Frame", "OptixBarsBinder", UIParent)
binder:SetFrameStrata("TOOLTIP")
binder:EnableKeyboard(false)
binder:Hide()
local IGNORE = { LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1, LMETA = 1, RMETA = 1, UNKNOWN = 1 }

local function BindTooltip(b)
	GameTooltip:SetOwner(b, "ANCHOR_TOP")
	GameTooltip:SetText(b.optixBar.label .. " button " .. b:GetID(), 1, 1, 1)
	local keys = ns:ButtonKeys(b)
	if #keys > 0 then
		GameTooltip:AddLine("Bound: " .. table.concat(keys, ", "), 0.36, 0.67, 1)
	else
		GameTooltip:AddLine("Not bound", 0.6, 0.6, 0.6)
	end
	GameTooltip:AddLine("Press a key to bind it. Esc clears.", 0.8, 0.8, 0.8)
	GameTooltip:Show()
end

function ns:BindHover(b)
	self.bindTarget = b
	if b then
		binder:SetPropagateKeyboardInput(false)
		BindTooltip(b)
	else
		binder:SetPropagateKeyboardInput(true)
		GameTooltip:Hide()
	end
end

local function Unbind(b)
	for _, key in ipairs(ns:ButtonKeys(b)) do SetBinding(key) end
	if b.bindCommand then
		for _, key in ipairs({ GetBindingKey(b.bindCommand) }) do SetBinding(key) end
	end
end

binder:SetScript("OnKeyDown", function(self, key)
	local b = ns.bindTarget
	if not b or InCombatLockdown() then return end
	if IGNORE[key] then return end
	if key == "ESCAPE" then
		Unbind(b)
	else
		local mods = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
			.. (IsShiftKeyDown() and "SHIFT-" or "") .. ((IsMetaKeyDown and IsMetaKeyDown()) and "META-" or "")
		SetBinding(mods .. key, "CLICK " .. b:GetName() .. ":LeftButton")
	end
	SaveBindings(GetCurrentBindingSet())
	ns:ApplyBindings()
	BindTooltip(b)
end)

function ns:SetBindMode(on)
	if on and InCombatLockdown() then
		ns.Print("Can't bind keys in combat.")
		return
	end
	self.bindMode = on and true or false
	binder:SetShown(self.bindMode)
	binder:EnableKeyboard(self.bindMode)
	binder:SetPropagateKeyboardInput(true)
	self.bindTarget = nil
	self:ForEachButton(function(b)
		b.BindTint:SetShown(self.bindMode)
		if b.kind == "action" then self:UpdateEmpty(b) end
	end)
	if not InCombatLockdown() then
		for _, def in ipairs(self.barDefs) do
			RegisterStateDriver(self.bars[def.key], "visibility", self:VisibilityCondition(self.bars[def.key]))
		end
	end
	if self.bindMode then
		ns.Print("Keybind mode on. Hover a button and press a key; Esc clears. Type /optix kb again to finish.")
	else
		GameTooltip:Hide()
		ns.Print("Keybind mode off.")
	end
	if self.Options then self.Options:UpdateFooter() end
end

---------------------------------------------------------------------------
-- Movers and grid
---------------------------------------------------------------------------
local function GetMover(bar)
	if bar.mover then return bar.mover end
	local m = CreateFrame("Frame", nil, UIParent)
	m:SetAllPoints(bar)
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
	m.label:SetText(bar.label)
	m.coords = m:CreateFontString(nil, "OVERLAY")
	m.coords:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
	m.coords:SetPoint("BOTTOM", m, "TOP", 0, 3)
	m.coords:SetTextColor(0.7, 0.85, 1)
	local function ShowCoords()
		local t = bar.pointTable()
		m.coords:SetFormattedText("%s  %d, %d", t[1], t[3], t[4])
	end
	m:SetScript("OnMouseDown", function(_, btn)
		if btn == "LeftButton" and (bar.insecure or not InCombatLockdown()) then bar:StartMoving() end
	end)
	m:SetScript("OnMouseUp", function(_, btn)
		bar:StopMovingOrSizing()
		local p, _, rp, x, y = bar:GetPoint(1)
		local t = bar.pointTable()
		t[1], t[2], t[3], t[4] = p, rp, floor(x + 0.5), floor(y + 0.5)
		if bar.insecure or not InCombatLockdown() then ns:PlaceBar(bar) end
		ShowCoords()
		if btn == "RightButton" then root:OpenModule("Bars", bar.key) end
	end)
	m:EnableMouseWheel(true)
	m:SetScript("OnMouseWheel", function(_, d)
		if InCombatLockdown() and not bar.insecure then return end
		local t = bar.pointTable()
		if IsShiftKeyDown() then t[3] = t[3] + d else t[4] = t[4] + d end
		ns:PlaceBar(bar)
		ShowCoords()
	end)
	m:SetScript("OnShow", ShowCoords)
	m:Hide()
	bar.mover = m
	return m
end
ns.GetMover = GetMover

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
		for x = 0, floor(w / 2), 32 do
			for _, sx in ipairs({ -1, 1 }) do
				local t = grid:CreateTexture(nil, "BACKGROUND")
				local c = x == 0
				t:SetColorTexture(c and 0.36 or 1, c and 0.67 or 1, 1, c and 0.6 or 0.08)
				t:SetPoint("TOP", grid, "TOP", sx * x, 0)
				t:SetPoint("BOTTOM", grid, "BOTTOM", sx * x, 0)
				t:SetWidth(1)
			end
		end
		for y = 0, floor(h / 2), 32 do
			for _, sy in ipairs({ -1, 1 }) do
				local t = grid:CreateTexture(nil, "BACKGROUND")
				local c = y == 0
				t:SetColorTexture(c and 0.36 or 1, c and 0.67 or 1, 1, c and 0.6 or 0.08)
				t:SetPoint("LEFT", grid, "LEFT", 0, sy * y)
				t:SetPoint("RIGHT", grid, "RIGHT", 0, sy * y)
				t:SetHeight(1)
			end
		end
	end
	grid:Show()
end

function ns:UpdateMovers()
	for _, def in ipairs(self.barDefs) do
		local bar = self.bars[def.key]
		GetMover(bar):SetShown(self.unlocked and self.db.bars[def.key].enabled and true or false)
	end
	if self.trackers then
		for key, f in pairs(self.trackers) do
			GetMover(f):SetShown(self.unlocked and self.db.tracking[key].enabled and true or false)
		end
	end
	local mh = self.Minimap and self.Minimap.holder
	if mh then GetMover(mh):SetShown(self.unlocked and true or false) end
end

function ns:Unlock()
	if InCombatLockdown() then
		ns.Print("Can't unlock bars in combat.")
		return
	end
	self.unlocked = true
	ShowGrid(true)
	self:UpdateMovers()
	pcall(self.Refresh, self)
	ns.Print("Bars unlocked. Drag to move, mouse wheel to nudge (Shift = horizontal), right-click for settings. /optix lock when done.")
	if self.Options then self.Options:UpdateFooter() end
end

function ns:Lock()
	self.unlocked = false
	ShowGrid(false)
	self:UpdateMovers()
	if not InCombatLockdown() then pcall(self.Refresh, self) end
	if self.Options then self.Options:UpdateFooter() end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
-- Backup for the range event: ask the game directly. Only runs work when
-- there is a target, and only touches buttons whose state actually changed.
local IsInRange = C_ActionBar and C_ActionBar.IsActionInRange or IsActionInRange
function ns:PollRange()
	if not IsInRange or not self.db then return end
	local hasTarget = Bool(UnitExists, "target")
	self:ForEachAction(function(b)
		if not b.hasAction or not b.action then return end
		local state = nil
		if hasTarget then
			local ok, inRange = pcall(IsInRange, b.action)
			if ok and not IsSecret(inRange) and inRange == false then state = false end
		end
		if ns.rangeState[b.action] ~= state then
			ns.rangeState[b.action] = state
			ns:UpdateUsable(b)
		end
	end)
end

local function UpdateSlot(slot)
	ns:ForEachAction(function(b)
		if b.action == slot then ns:UpdateActionButton(b) end
	end)
end

local throttled = {}
local function Throttle(key, fn)
	if throttled[key] then return end
	throttled[key] = true
	C_Timer.After(0.1, function()
		throttled[key] = nil
		fn()
	end)
end

local function AllActions(fn) return function() ns:ForEachAction(fn) end end

local H = {
	PLAYER_ENTERING_WORLD = function() ns:ForEachButton(function(b) ns:UpdateButton(b) end); ns:CheckProcs() end,
	ACTIONBAR_SLOT_CHANGED = function(slot)
		if type(slot) == "number" and slot > 0 then UpdateSlot(slot)
		else ns:ForEachAction(function(b) ns:UpdateActionButton(b) end) end
	end,
	ACTIONBAR_UPDATE_STATE = AllActions(function(b) ns:UpdateActionState(b) end),
	ACTIONBAR_UPDATE_USABLE = function() Throttle("usable", AllActions(function(b) ns:UpdateUsable(b) end)) end,
	SPELL_UPDATE_USABLE = function() Throttle("usable", AllActions(function(b) ns:UpdateUsable(b) end)) end,
	ACTIONBAR_UPDATE_COOLDOWN = function() Throttle("cd", AllActions(function(b) ns:UpdateActionCooldown(b) end)) end,
	SPELL_UPDATE_COOLDOWN = function() Throttle("cd", AllActions(function(b) ns:UpdateActionCooldown(b) end)) end,
	SPELL_UPDATE_CHARGES = function() Throttle("cd", AllActions(function(b) ns:UpdateActionCooldown(b) end)) end,
	UPDATE_BINDINGS = function()
		if ns.lastBindApply and GetTime() - ns.lastBindApply < 0.5 then
			ns:ForEachButton(function(b) ns:UpdateHotkey(b) end)
			return
		end
		Throttle("binds", function() ns:ApplyBindings() end)
	end,
	UPDATE_MACROS = function() Throttle("full", AllActions(function(b) ns:UpdateActionButton(b) end)) end,
	BAG_UPDATE_DELAYED = function() Throttle("full", AllActions(function(b) ns:UpdateActionButton(b) end)) end,
	SPELLS_CHANGED = function() Throttle("full", AllActions(function(b) ns:UpdateActionButton(b) end)) end,
	UNIT_INVENTORY_CHANGED = function(unit)
		if unit == "player" then Throttle("full", AllActions(function(b) ns:UpdateActionButton(b) end)) end
	end,
	PLAYER_TARGET_CHANGED = function() Throttle("usable", AllActions(function(b) ns:UpdateUsable(b) end)) end,
	START_AUTOREPEAT_SPELL = AllActions(function(b) ns:UpdateActionState(b) end),
	STOP_AUTOREPEAT_SPELL = AllActions(function(b) ns:UpdateActionState(b) end),
	PLAYER_ENTER_COMBAT = AllActions(function(b) ns:UpdateActionState(b) end),
	PLAYER_LEAVE_COMBAT = AllActions(function(b) ns:UpdateActionState(b) end),
	ACTION_RANGE_CHECK_UPDATE = function(slot, inRange, checksRange)
		if IsSecret(slot) or IsSecret(inRange) or IsSecret(checksRange) then return end
		if checksRange and not inRange then
			ns.rangeState[slot] = false
		else
			ns.rangeState[slot] = nil
		end
		ns:ForEachAction(function(b) if b.action == slot then ns:UpdateUsable(b) end end)
	end,
	ACTIONBAR_SHOWGRID = function()
		ns.showGrid = true
		AllActions(function(b) ns:UpdateEmpty(b) end)()
	end,
	ACTIONBAR_HIDEGRID = function()
		ns.showGrid = false
		AllActions(function(b) ns:UpdateEmpty(b) end)()
	end,
	SPELL_ACTIVATION_OVERLAY_GLOW_SHOW = function(spellID)
		if IsSecret(spellID) or not spellID then return end
		ns.glows[spellID] = true
		local name = ns.SpellName(spellID)
		if name then ns.glowNames[name] = true end
		AllActions(function(b) ns:UpdateGlow(b) end)()
		ns:ProcAlert()
	end,
	SPELL_ACTIVATION_OVERLAY_GLOW_HIDE = function(spellID)
		if IsSecret(spellID) or not spellID then return end
		ns.glows[spellID] = nil
		local name = ns.SpellName(spellID)
		if name then ns.glowNames[name] = nil end
		AllActions(function(b) ns:UpdateGlow(b) end)()
	end,
}

local PET_EVENTS = {
	PET_BAR_UPDATE = true, PET_BAR_UPDATE_COOLDOWN = true, PET_BAR_UPDATE_USABLE = true,
	PET_UI_UPDATE = true, PLAYER_CONTROL_LOST = true, PLAYER_CONTROL_GAINED = true,
	PLAYER_FARSIGHT_FOCUS_CHANGED = true, PET_SPECIALIZATION_CHANGED = true,
}
local STANCE_EVENTS = {
	UPDATE_SHAPESHIFT_FORM = true, UPDATE_SHAPESHIFT_USABLE = true, UPDATE_SHAPESHIFT_COOLDOWN = true,
}

local function UpdateBarButtons(key)
	local bar = ns.bars[key]
	if not bar or not ns.db.bars[key].enabled then return end
	for i = 1, ns:VisibleButtonCount(bar) do ns:UpdateButton(bar.buttons[i]) end
end

function ns:RegisterEvents()
	local E = CreateFrame("Frame")
	local function Reg(ev) pcall(E.RegisterEvent, E, ev) end
	for ev in pairs(H) do Reg(ev) end
	for ev in pairs(PET_EVENTS) do Reg(ev) end
	for ev in pairs(STANCE_EVENTS) do Reg(ev) end
	Reg("UNIT_PET")
	Reg("UNIT_FLAGS")
	Reg("UPDATE_SHAPESHIFT_FORMS")
	Reg("UNIT_AURA")
	Reg("UNIT_SPELLCAST_SUCCEEDED")
	self:RegisterMicroEvents()
	E:SetScript("OnEvent", function(_, event, a1, a2, a3)
		local h = H[event]
		if h then
			h(a1, a2, a3)
		elseif PET_EVENTS[event] or ((event == "UNIT_PET" or event == "UNIT_FLAGS") and (a1 == "player" or a1 == "pet")) then
			Throttle("pet", function() UpdateBarButtons("pet") end)
		elseif STANCE_EVENTS[event] then
			UpdateBarButtons("stance")
		elseif event == "UPDATE_SHAPESHIFT_FORMS" then
			-- number of forms changed: relayout (secure, out of combat)
			ns:RunOOC(function() ns:Refresh("stance") end)
		elseif event == "UNIT_AURA" and a1 == "player" then
			ns:CheckProcs()
		elseif event == "UNIT_SPELLCAST_SUCCEEDED" and a1 == "player" then
			ns:CheckProcs()
		elseif event == "UNIT_AURA" and a1 == "pet" then
			Throttle("pet", function() UpdateBarButtons("pet") end)
		end
	end)
end
