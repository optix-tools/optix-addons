-- Optix DPS: the next-spell box
-- Now (large), then the next two (smaller), with the key bound to each, a
-- short reason under the box, and out of combat a row of pre-fight checks
-- (missing armor buff, no pet, no healthstone...). Drag it to move it while
-- unlocked (/optixdps unlock).
local ADDON, ns = ...
local DPS = ns.DPS
local State = DPS.State

local Display = {}
DPS.Display = Display

local FONT = "Fonts\\ARIALN.TTF"
local A = { 0.30, 0.95, 0.75 }
local BIG, SMALL, GAP = 46, 32, 4

local function Text(parent, size, justify)
	local t = parent:CreateFontString(nil, "OVERLAY")
	t:SetFont(FONT, size, "OUTLINE")
	t:SetJustifyH(justify or "CENTER")
	t:SetTextColor(1, 1, 1)
	return t
end

local function Border(f, r, g, b, a, th)
	th = th or 1
	local t = {}
	for i = 1, 4 do
		t[i] = f:CreateTexture(nil, "OVERLAY", nil, 7)
		t[i]:SetColorTexture(r, g, b, a)
	end
	t[1]:SetPoint("TOPLEFT"); t[1]:SetPoint("TOPRIGHT"); t[1]:SetHeight(th)
	t[2]:SetPoint("BOTTOMLEFT"); t[2]:SetPoint("BOTTOMRIGHT"); t[2]:SetHeight(th)
	t[3]:SetPoint("TOPLEFT"); t[3]:SetPoint("BOTTOMLEFT"); t[3]:SetWidth(th)
	t[4]:SetPoint("TOPRIGHT"); t[4]:SetPoint("BOTTOMRIGHT"); t[4]:SetWidth(th)
	return t
end

local function Icon(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	f.bg:SetColorTexture(0, 0, 0, 0.85)
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetPoint("TOPLEFT", 1, -1)
	f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
	f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.range = f:CreateTexture(nil, "ARTWORK", nil, 2)
	f.range:SetAllPoints(f.tex)
	f.range:SetColorTexture(0.8, 0.1, 0.1, 0.45)
	f.range:Hide()
	f.key = Text(f, size >= 40 and 13 or 10, "RIGHT")
	f.key:SetPoint("TOPRIGHT", -2, -2)
	f:Hide()
	return f
end

function Display:Create()
	if self.f then return self.f end
	local f = CreateFrame("Frame", "OptixDPSBox", UIParent)
	f:SetSize(BIG + 2 * (SMALL + GAP), BIG)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(s) if not DPS.db.boxLocked then s:StartMoving() end end)
	f:SetScript("OnDragStop", function(s)
		s:StopMovingOrSizing()
		local p, _, rp, x, y = s:GetPoint(1)
		DPS.db.boxPoint = { p, rp, x, y }
	end)
	f:SetScript("OnEnter", function(s)
		-- (not in combat: the tooltip would sit over the fight)
		if InCombatLockdown() or UnitAffectingCombat("player") then return end
		local q = Display.queue
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		GameTooltip:SetText("Optix DPS")
		if q and q[1] then
			for i, e in ipairs(q) do
				GameTooltip:AddDoubleLine((i == 1 and "Now: " or i == 2 and "Next: " or "Then: ") .. e.spell, e.why or "", 1, 1, 1, 0.75, 0.8, 0.85)
			end
		end
		GameTooltip:AddLine(DPS.db.boxLocked and "/optixdps unlock to move" or "Drag to move. /optixdps lock when done.", 0.55, 0.6, 0.7)
		GameTooltip:AddLine("/optixdps why  explains the suggestion", 0.55, 0.6, 0.7)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.edge = Border(f, A[1], A[2], A[3], 0.0)
	-- the frame around the box: a dark panel a few pixels out from the icons, a thin black edge,
	-- and a faint Optix-blue line along the top; it fits the icons that are showing
	local PAD = 4
	local K = OptixKit
	f.panel = K:Round(f, "BACKGROUND", "Fill8", 0.024, 0.039, 0.094, 0.9, -8)
	f.panel:SetPoint("TOPLEFT", f, "TOPLEFT", -PAD, PAD)
	f.panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", PAD, -PAD)
	local P = f.panel
	local sky = K:Round(f, "BACKGROUND", "Fill8", 1, 1, 1, 1, -7)
	sky:SetAllPoints(P)
	K.Gradient(sky, { 0.086, 0.161, 0.353, 0.55 }, { 0.024, 0.039, 0.094, 0 })
	local edge = K:Round(f, "BORDER", "Edge8", 1.0, 0.706, 0.361, 0.35, -8)
	edge:SetAllPoints(P)
	f.frame = { sky, edge }    -- shown with the panel
	f.PAD = PAD
	f.icons = { Icon(f, BIG), Icon(f, SMALL), Icon(f, SMALL) }
	f.icons[1]:SetPoint("LEFT")
	f.icons[2]:SetPoint("BOTTOMLEFT", f.icons[1], "BOTTOMRIGHT", GAP, 0)
	f.icons[3]:SetPoint("BOTTOMLEFT", f.icons[2], "BOTTOMRIGHT", GAP, 0)
	f.icons[1].edge = Border(f.icons[1], A[1], A[2], A[3], 1, 2)
	f.reason = Text(f, 11, "LEFT")
	f.reason:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -8)
	f.reason:SetWidth(240)
	f.reason:SetWordWrap(true)
	f.reason:SetTextColor(0.8, 0.85, 0.92)
	-- pre-fight checks, above the box
	f.checks = {}
	for i = 1, 6 do
		local c = Icon(f, 22)
		if i == 1 then c:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 9) else c:SetPoint("LEFT", f.checks[i - 1], "RIGHT", 3, 0) end
		c.edge = Border(c, 1, 0.45, 0.25, 1, 1)
		c:EnableMouse(true)
		c:SetScript("OnEnter", function(s)
			if not s.text or InCombatLockdown() or UnitAffectingCombat("player") then return end
			GameTooltip:SetOwner(s, "ANCHOR_TOP")
			GameTooltip:SetText(s.title or "Check")
			GameTooltip:AddLine(s.text, 0.85, 0.88, 0.92, true)
			GameTooltip:Show()
		end)
		c:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.checks[i] = c
	end
	self.f = f
	self:ApplySettings()
	return f
end

function Display:ApplySettings()
	local f = self.f
	if not f then return end
	local db = DPS.db
	f:ClearAllPoints()
	local p = db.boxPoint
	if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("CENTER", UIParent, "CENTER", 0, -170) end
	f:SetScale(db.boxScale or 1)
	for _, t in ipairs(f.edge) do t:SetColorTexture(A[1], A[2], A[3], db.boxLocked and 0 or 0.6) end
end

local function SpellIcon(name)
	local i = State.SpellInfo(name)
	return i and i.icon or 134400
end

function Display:Render(queue, S)
	local f = self.f
	if not f then return end
	local db = DPS.db
	if not (db.enabled and db.showBox) then
		f:Hide()
		self.queue = nil
		return
	end
	local active = S and (S.target or S.combat) or false
	if db.onlyInCombat and S and not S.combat then active = false end
	queue = (active and queue) or {}
	self.queue = queue
	local B = DPS.Bars()
	local n = math.max(1, math.min(3, db.boxQueue or 3))
	for i, ic in ipairs(f.icons) do
		local e = queue[i]
		if e and i <= n then
			ic.tex:SetTexture(SpellIcon(e.spell))
			ic.range:SetShown(e.outOfRange and true or false)
			ic.key:SetText(db.showKeys and B and B.KeyForSpell and B:KeyForSpell(e.spell) or "")
			ic:Show()
		else
			ic:Hide()
		end
	end
	-- the frame: around the icons showing (all of the box while you're placing it)
	local last
	for i, ic in ipairs(f.icons) do if ic:IsShown() then last = ic end end
	if not db.boxLocked then last = f.icons[n] end
	-- the rhythm lane under the box (Rhythm.lua), while there's something to press
	local below = 0
	if DPS.Rhythm then
		DPS.Rhythm:Place(f, f.icons[1]:IsShown() and f.icons[1] or nil, last, active and queue[1] ~= nil)
	end
	local framed = db.boxFrame ~= false and last ~= nil
	f.panel:SetShown(framed)
	for _, t in ipairs(f.frame) do t:SetShown(framed) end
	if framed then
		f.panel:ClearAllPoints()
		f.panel:SetPoint("TOPLEFT", f, "TOPLEFT", -f.PAD, f.PAD)
		-- (with the rhythm lane showing, the frame takes it in too: one panel, edges lined up)
		local lane = f.lane and f.lane:IsShown() and f.lane
		if lane then
			f.panel:SetPoint("BOTTOMRIGHT", lane, "BOTTOMRIGHT", f.PAD, -f.PAD)
		else
			f.panel:SetPoint("BOTTOMRIGHT", last, "BOTTOMRIGHT", f.PAD, -f.PAD - below)
		end
	end
	f.reason:ClearAllPoints()
	f.reason:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -8 - (DPS.Rhythm and DPS.Rhythm:Below(f) or 0))
	local e = queue[1]
	if e and db.showReason then
		f.reason:SetText("|cff4cf2bf" .. e.spell .. "|r  " .. (e.why or "") .. (e.outOfRange and "  |cffff6060(out of range)|r" or ""))
	elseif active and db.showReason then
		f.reason:SetText("|cff8a93a6Nothing to cast right now|r")
	elseif not db.boxLocked then
		f.reason:SetText("|cff8a93a6Optix DPS: drag to move, /optixdps lock when done|r")
	else
		f.reason:SetText("")
	end
	self:RenderChecks(S)
	f:SetShown(active or #self.checks > 0 or not db.boxLocked)
end

-- pre-fight checks from the class module: { icon, title, text }
function Display:RenderChecks(S)
	local f = self.f
	local list = {}
	local m = DPS:Module()
	if DPS.db.checklist and m and m.Checks and S and not S.combat then
		local ok, r = pcall(m.Checks, m, S)
		if ok and type(r) == "table" then list = r end
	end
	for i, c in ipairs(f.checks) do
		local item = list[i]
		if item then
			c.tex:SetTexture(item.icon or SpellIcon(item.spell or ""))
			c.title, c.text = item.title, item.text
			c:Show()
		else
			c:Hide()
		end
	end
	self.checks = list
end
