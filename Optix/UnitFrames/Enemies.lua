-- Optix Unit Frames: Enemies panel
-- One compact frame per nearby hostile mob, built from nameplate units
-- (nameplate1..40), so it only knows about mobs whose nameplates exist.
-- Which slots show, and how they stack, is decided by a secure header so the
-- list keeps updating in combat. Each button is on Blizzard's unit watch
-- ("state-unitexists" = does this nameplate exist), plus a state driver that
-- sets "state-skip" to 1 for friendly or dead units. The header re-packs the
-- visible ones whenever either changes. If the game can't evaluate the
-- skip condition, nothing is skipped, so mobs still show.
local ADDON, root = ...
root.UF = root.UF or {}
local ns = root.UF

local RELAYOUT = [[
	local enabled = self:GetAttribute("optix-enabled")
	local preview = self:GetAttribute("optix-preview")
	local maxShown = self:GetAttribute("optix-max") or 8
	local w = self:GetAttribute("optix-w") or 190
	local h = self:GetAttribute("optix-h") or 24
	local sp = self:GetAttribute("optix-sp") or 4
	local grow = self:GetAttribute("optix-grow") or "DOWN"
	local n = 0
	for i = 1, 40 do
		local c = self:GetFrameRef("e" .. i)
		if c then
			local want
			if preview then
				want = i <= maxShown
			else
				local skip = c:GetAttribute("state-skip")
				want = c:GetAttribute("state-unitexists") and not (skip == 1 or skip == "1")
			end
			if enabled and want and n < maxShown then
				c:ClearAllPoints()
				if grow == "UP" then
					c:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 0, n * (h + sp))
				elseif grow == "RIGHT" then
					c:SetPoint("TOPLEFT", self, "TOPLEFT", n * (w + sp), 0)
				elseif grow == "LEFT" then
					c:SetPoint("TOPRIGHT", self, "TOPRIGHT", -n * (w + sp), 0)
				else
					c:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -n * (h + sp))
				end
				c:Show()
				n = n + 1
			else
				c:Hide()
			end
		end
	end
]]

-- runs inside the secure environment whenever a button's watch attributes change
local ON_ATTR = [[
	if name == "state-unitexists" or name == "state-skip" then owner:RunAttribute("optix-relayout") end
]]

function ns:CreateEnemyHeader(holder)
	local hdr = CreateFrame("Frame", "OptixUF_EnemiesHeader", holder, "SecureHandlerBaseTemplate")
	hdr:SetAllPoints(holder)
	hdr:SetAttribute("optix-relayout", RELAYOUT)
	hdr:SetAttribute("optix-enabled", true)
	self.enemyHeader = hdr
	return hdr
end

function ns:AttachEnemyButton(hdr, f, i)
	f:Hide()
	SecureHandlerSetFrameRef(hdr, "e" .. i, f)
	SecureHandlerWrapScript(f, "OnAttributeChanged", hdr, ON_ATTR)

	-- outline that marks your current target in the list
	local t = CreateFrame("Frame", nil, f)
	t:SetPoint("TOPLEFT", -2, 2)
	t:SetPoint("BOTTOMRIGHT", 2, -2)
	t:SetFrameLevel(f:GetFrameLevel() + 15)
	local edges = {}
	for j = 1, 4 do
		edges[j] = t:CreateTexture(nil, "OVERLAY", nil, 7)
		edges[j]:SetColorTexture(1, 1, 1, 0.95)
	end
	edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT"); edges[1]:SetHeight(2)
	edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT"); edges[2]:SetHeight(2)
	edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT"); edges[3]:SetWidth(2)
	edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT"); edges[4]:SetWidth(2)
	t:SetAlpha(0)
	f.TargetMark = t
	f:HookScript("OnShow", function(s) ns:UpdateEnemyTarget(s) end)
end

-- Out of combat only (called from Refresh / SetPreview).
function ns:LayoutEnemies()
	local hdr = self.enemyHeader
	if not hdr or InCombatLockdown() then return end
	local cfg = self.db.units.enemies
	local h = self.holders.enemies
	local max, w, hh, sp = cfg.maxShown or 8, cfg.width, cfg.height, cfg.spacing
	local vertical = cfg.growth == "DOWN" or cfg.growth == "UP"
	if vertical then
		h:SetSize(w, max * hh + (max - 1) * sp)
	else
		h:SetSize(max * w + (max - 1) * sp, hh)
	end
	hdr:SetAttribute("optix-enabled", cfg.enabled and true or false)
	hdr:SetAttribute("optix-preview", self.previewing and true or false)
	hdr:SetAttribute("optix-max", max)
	hdr:SetAttribute("optix-w", w)
	hdr:SetAttribute("optix-h", hh)
	hdr:SetAttribute("optix-sp", sp)
	hdr:SetAttribute("optix-grow", cfg.growth)
	SecureHandlerExecute(hdr, [[ self:RunAttribute("optix-relayout") ]])
	if cfg.enabled and not self.nameplateHintShown and not self:EnemyNameplatesOn() then
		self.nameplateHintShown = true
		C_Timer.After(3, function()
			if not ns:EnemyNameplatesOn() then
				ns.Print("The Enemies panel lists mobs from enemy nameplates, which are off. Press |cff5cabffV|r to turn them on.")
			end
		end)
	end
	if self.previewing then
		for _, f in ipairs(self.frames.enemies) do
			if f:IsShown() then self:UpdateFrame(f) end
		end
	end
end

function ns:UpdateEnemyTarget(f)
	local t = f and rawget(f, "TargetMark")
	if not t then return end
	local cfg = self.db.units.enemies
	if not cfg.highlightTarget then t:SetAlpha(0) return end
	if self.previewing and not ns.Exists(f.unit) then
		t:SetAlpha(f.index == 1 and 1 or 0)
		return
	end
	local ok, same = pcall(UnitIsUnit, f.unit, "target")
	if not ok then t:SetAlpha(0) return end
	if t.SetAlphaFromBoolean and ns.IsSecret(same) then
		pcall(t.SetAlphaFromBoolean, t, same, 1, 0)
	else
		t:SetAlpha((not ns.IsSecret(same) and same) and 1 or 0)
	end
end

-- Enemy nameplates must be on for mobs to appear in the list.
function ns:EnemyNameplatesOn()
	local ok, v = pcall(GetCVar, "nameplateShowEnemies")
	return ok and v == "1"
end

function ns:TurnOnEnemyNameplates()
	if InCombatLockdown() then
		ns.Print("Can't change nameplate settings in combat.")
		return
	end
	pcall(SetCVar, "nameplateShowEnemies", "1")
	ns.Print("Enemy nameplates turned on (V toggles them).")
end

-- /optix debug enemies: what the game reports for each nameplate vs. the panel
function ns:DebugEnemies(auto)
	local P = function(...) ns.Print(...) end
	local cfg = self.db.units.enemies
	local hdr = self.enemyHeader
	P(("Enemies panel: enabled=%s  nameplates=%s  in combat=%s  header shown=%s"):format(
		tostring(cfg.enabled), tostring(self:EnemyNameplatesOn()), tostring(InCombatLockdown()),
		tostring(hdr and hdr:IsVisible())))
	local plates = C_NamePlate and C_NamePlate.GetNamePlates and select(2, pcall(C_NamePlate.GetNamePlates))
	P("Blizzard nameplates showing: " .. (type(plates) == "table" and #plates or "?"))
	local any = false
	for i, f in ipairs(self.frames.enemies or {}) do
		local okE, ex = pcall(UnitExists, f.unit)
		ex = okE and not ns.IsSecret(ex) and ex
		if ex or f:IsShown() then
			any = true
			local okP, parse = pcall(SecureCmdOptionParse, "[@" .. f.unit .. ",harm,nodead] enemy; other")
			P(("  %s exists=%s watch=%s skip=%s cond=%s shown=%s"):format(f.unit, tostring(ex),
				tostring(f:GetAttribute("state-unitexists")), tostring(f:GetAttribute("state-skip")),
				tostring(okP and parse), tostring(f:IsShown())))
		end
	end
	if not any then P("  no nameplate units exist right now") end
end

-- If a mob's nameplate exists but its bar never appeared, report once.
local watch = CreateFrame("Frame")
watch:RegisterEvent("NAME_PLATE_UNIT_ADDED")
watch:SetScript("OnEvent", function(_, _, unit)
	if ns.enemyDebugShown or not ns.db or not ns.db.units.enemies.enabled then return end
	C_Timer.After(1.5, function()
		local f = ns.byUnit[unit]
		if not f or f:IsShown() or ns.enemyDebugShown then return end
		local ok, ex = pcall(UnitExists, unit)
		if not ok or ns.IsSecret(ex) or not ex then return end
		local okC, enemy = pcall(SecureCmdOptionParse, "[@" .. unit .. ",harm,nodead] 1; 0")
		if okC and enemy ~= "1" then return end -- friendly or dead: correctly hidden
		local shownCount = 0
		for _, g in ipairs(ns.frames.enemies) do if g:IsShown() then shownCount = shownCount + 1 end end
		if shownCount >= (ns.db.units.enemies.maxShown or 8) then return end
		ns.enemyDebugShown = true
		ns.Print("|cffffd060An enemy nameplate appeared but its Enemies bar didn't. Please screenshot this:|r")
		ns:DebugEnemies(true)
	end)
end)
