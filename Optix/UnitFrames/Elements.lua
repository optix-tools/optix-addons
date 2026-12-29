-- Optix Unit Frames: frame visuals and element updates
local ADDON, root = ...
root.UF = root.UF or {}
local ns = root.UF
local IsSecret, Bool, Has = ns.IsSecret, ns.Bool, ns.Has
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max
local GetTime = GetTime

ns.powerColors = {
	MANA = { r = 0.25, g = 0.55, b = 1.00 },
	RAGE = { r = 0.90, g = 0.22, b = 0.22 },
	FOCUS = { r = 1.00, g = 0.58, b = 0.25 },
	ENERGY = { r = 1.00, g = 0.84, b = 0.27 },
	RUNIC_POWER = { r = 0.00, g = 0.80, b = 1.00 },
	LUNAR_POWER = { r = 0.33, g = 0.55, b = 0.95 },
	MAELSTROM = { r = 0.00, g = 0.55, b = 1.00 },
	INSANITY = { r = 0.62, g = 0.25, b = 0.95 },
	FURY = { r = 0.78, g = 0.26, b = 0.99 },
	PAIN = { r = 1.00, g = 0.61, b = 0.00 },
}
do
	local p = ns.powerColors
	p[0], p[1], p[2], p[3], p[6], p[8], p[11], p[13], p[17], p[18] =
		p.MANA, p.RAGE, p.FOCUS, p.ENERGY, p.RUNIC_POWER, p.LUNAR_POWER, p.MAELSTROM, p.INSANITY, p.FURY, p.PAIN
end

local REACTION = {
	{ 0.85, 0.22, 0.22 }, { 0.85, 0.22, 0.22 }, { 0.90, 0.45, 0.20 }, { 0.95, 0.80, 0.25 },
	{ 0.30, 0.78, 0.38 }, { 0.30, 0.78, 0.38 }, { 0.30, 0.78, 0.38 }, { 0.30, 0.78, 0.38 },
}
local DEBUFF = {
	Magic = { 0.20, 0.60, 1.00 }, Curse = { 0.60, 0.00, 1.00 }, Disease = { 0.60, 0.40, 0.00 },
	Poison = { 0.00, 0.60, 0.00 }, Bleed = { 0.80, 0.00, 0.00 }, none = { 0.80, 0.10, 0.10 },
}
local CAST_COLOR = { 0.98, 0.76, 0.29 }
local CHANNEL_COLOR = { 0.40, 0.78, 1.00 }
local FAIL_COLOR = { 0.85, 0.20, 0.20 }

---------------------------------------------------------------------------
-- Small builders
---------------------------------------------------------------------------
function ns:NewText(parent, size, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	self:SetFont(fs, size or 12)
	fs:SetJustifyH(justify or "LEFT")
	fs:SetWordWrap(false)
	return fs
end

function ns:CreateBorder(parent)
	local b = {}
	for i = 1, 4 do b[i] = parent:CreateTexture(nil, "BORDER", nil, 7) end
	b[1]:SetPoint("TOPLEFT"); b[1]:SetPoint("TOPRIGHT"); b[1]:SetHeight(1)
	b[2]:SetPoint("BOTTOMLEFT"); b[2]:SetPoint("BOTTOMRIGHT"); b[2]:SetHeight(1)
	b[3]:SetPoint("TOPLEFT"); b[3]:SetPoint("BOTTOMLEFT"); b[3]:SetWidth(1)
	b[4]:SetPoint("TOPRIGHT"); b[4]:SetPoint("BOTTOMRIGHT"); b[4]:SetWidth(1)
	return b
end

function ns:ColorBorder(b, r, g, bb, a)
	for i = 1, 4 do b[i]:SetColorTexture(r, g, bb, a or 1) end
end

function ns:CreateShadow(f)
	local o = f:CreateTexture(nil, "BACKGROUND", nil, -8)
	o:SetPoint("TOPLEFT", -4, 4); o:SetPoint("BOTTOMRIGHT", 4, -4)
	o:SetColorTexture(0, 0, 0, 0.16)
	local i = f:CreateTexture(nil, "BACKGROUND", nil, -7)
	i:SetPoint("TOPLEFT", -2, 2); i:SetPoint("BOTTOMRIGHT", 2, -2)
	i:SetColorTexture(0, 0, 0, 0.32)
	f.ShadowOuter, f.ShadowInner = o, i
end

local function SetBar(bar, maxv, cur)
	local ok = pcall(bar.SetMinMaxValues, bar, 0, maxv)
	if ok then ok = pcall(bar.SetValue, bar, cur) end
	if not ok then
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(0)
	end
end
ns.SetBar = SetBar

---------------------------------------------------------------------------
-- Build (once per frame)
---------------------------------------------------------------------------
function ns:BuildFrame(f)
	self:CreateShadow(f)
	f.Bg = f:CreateTexture(nil, "BACKGROUND", nil, -6)
	f.Bg:SetAllPoints()
	f.Border = self:CreateBorder(f)
	f.SepV = f:CreateTexture(nil, "BORDER")
	f.SepV:SetWidth(1)
	f.SepH = f:CreateTexture(nil, "BORDER")
	f.SepH:SetHeight(1)

	local hp = CreateFrame("StatusBar", nil, f)
	hp.bg = hp:CreateTexture(nil, "BACKGROUND")
	hp.bg:SetAllPoints()
	hp:SetClipsChildren(true)
	f.Health = hp
	f.HealPred = CreateFrame("StatusBar", nil, hp)
	f.Absorb = CreateFrame("StatusBar", nil, hp)
	-- DoT forecast, read the same way as DoesItDie: stripes start at the left
	-- edge of the bar and are as long as the damage your DoTs still have to do.
	-- They're cut off at your current health, so if they fill all of it, the
	-- DoTs will kill the mob; whatever solid health is left is what survives.
	local clip = CreateFrame("Frame", nil, hp)
	clip:SetClipsChildren(true)
	f.DotClip = clip
	local dp = CreateFrame("StatusBar", nil, clip)
	dp:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	dp:SetStatusBarColor(0.25, 0.15, 0.35, 0.85)
	dp.stripes = dp:CreateTexture(nil, "OVERLAY")
	dp.stripes:SetAllPoints(dp:GetStatusBarTexture())
	local okTile = pcall(dp.stripes.SetTexture, dp.stripes, "Interface\\RaidFrame\\Shield-Overlay", "REPEAT", "REPEAT")
	if okTile then
		dp.stripes:SetHorizTile(true)
		dp.stripes:SetVertTile(true)
	else
		dp.stripes:SetColorTexture(1, 1, 1, 0.35)
	end
	dp.stripes:SetBlendMode("BLEND")
	dp.edge = dp:CreateTexture(nil, "OVERLAY", nil, 1)
	dp.edge:SetWidth(2)
	dp.edge:SetPoint("TOPRIGHT", dp:GetStatusBarTexture(), "TOPRIGHT")
	dp.edge:SetPoint("BOTTOMRIGHT", dp:GetStatusBarTexture(), "BOTTOMRIGHT")
	dp.edge:SetColorTexture(1, 1, 1, 0.8)
	dp:Hide()
	f.DotPred = dp

	local pp = CreateFrame("StatusBar", nil, f)
	pp.bg = pp:CreateTexture(nil, "BACKGROUND")
	pp.bg:SetAllPoints()
	f.Power = pp

	local pf = CreateFrame("Frame", nil, f)
	pf.bg = pf:CreateTexture(nil, "BACKGROUND")
	pf.bg:SetAllPoints()
	pf.bg:SetColorTexture(0.08, 0.085, 0.10, 1)
	f.PortraitFrame = pf
	f.Model = CreateFrame("PlayerModel", nil, pf)
	f.Model:SetAllPoints()
	f.PortraitTex = pf:CreateTexture(nil, "ARTWORK")
	f.PortraitTex:SetAllPoints()

	local tl = CreateFrame("Frame", nil, f)
	tl:SetAllPoints()
	tl:SetFrameLevel(f:GetFrameLevel() + 8)
	f.TextLayer = tl
	f.Name = self:NewText(tl, 13)
	f.Level = self:NewText(tl, 13)
	f.HealthText = self:NewText(tl, 12, "RIGHT")
	f.PowerText = self:NewText(tl, 10, "RIGHT")

	f.RaidIcon = tl:CreateTexture(nil, "OVERLAY")
	f.RaidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	f.RaidIcon:SetSize(18, 18)
	f.Leader = tl:CreateTexture(nil, "OVERLAY")
	f.Leader:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
	f.Leader:SetSize(14, 14)
	f.Combat = tl:CreateTexture(nil, "OVERLAY")
	f.Combat:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
	f.Combat:SetTexCoord(0.5, 1, 0, 0.49)
	f.Combat:SetSize(20, 20)
	f.Resting = tl:CreateTexture(nil, "OVERLAY")
	f.Resting:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
	f.Resting:SetTexCoord(0, 0.5, 0, 0.421875)
	f.Resting:SetSize(20, 20)
	f.Role = tl:CreateTexture(nil, "OVERLAY")
	f.Role:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
	f.Role:SetSize(14, 14)
	for _, t in ipairs({ f.RaidIcon, f.Leader, f.Combat, f.Resting, f.Role }) do t:Hide() end

	-- Skull, just outside the frame's left edge. In combat the mob's health is
	-- hidden from addons, so Optix can't compare it with the DoT damage itself;
	-- a status bar can. A very long bar gets max = current health and value =
	-- DoT damage, and the skull rides the end of its fill. Only the last
	-- skull-width of the bar is visible (clipped), so the skull slides into
	-- view only when the damage reaches the mob's health.
	local sk = CreateFrame("Frame", nil, f)
	sk:SetSize(18, 18)
	sk:SetFrameLevel(f:GetFrameLevel() + 20)
	sk:SetClipsChildren(true)
	f.DotSkullFrame = sk
	local sb = CreateFrame("StatusBar", nil, sk)
	sb:SetPoint("TOPRIGHT", sk, "TOPRIGHT")
	sb:SetPoint("BOTTOMRIGHT", sk, "BOTTOMRIGHT")
	sb:SetWidth(10000)
	sb:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	sb:SetStatusBarColor(0, 0, 0, 0)
	sb:SetMinMaxValues(0, 1)
	sb:SetValue(0)
	f.DotSkullBar = sb
	f.DotSkull = sb:CreateTexture(nil, "OVERLAY")
	f.DotSkull:SetPoint("TOPRIGHT", sb:GetStatusBarTexture(), "TOPRIGHT")
	f.DotSkull:SetPoint("BOTTOMRIGHT", sb:GetStatusBarTexture(), "BOTTOMRIGHT")
	f.DotSkull:SetWidth(18)
	f.DotSkull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
	f.DotSkull:Hide()

	f.Highlight = tl:CreateTexture(nil, "OVERLAY")
	f.Highlight:SetColorTexture(1, 1, 1, 0.07)
	f.Highlight:SetBlendMode("ADD")
	f.Highlight:Hide()

	self:BuildCastbar(f)

	f.Buffs = CreateFrame("Frame", nil, f)
	f.Buffs.icons = {}
	f.Debuffs = CreateFrame("Frame", nil, f)
	f.Debuffs.icons = {}
	f.Debuffs.isDebuff = true
	for _, c in ipairs({ f.Buffs, f.Debuffs }) do
		c:SetSize(1, 1)
		c:SetPoint("CENTER")
	end
end

---------------------------------------------------------------------------
-- Layout (out of combat only; called through ns:Refresh)
---------------------------------------------------------------------------
function ns:LayoutFrame(f)
	local cfg = self.db.units[f.key]
	local g = self.db.global
	local tex = self:Texture()
	local bc = g.borderColor

	f:SetSize(cfg.width, cfg.height)
	f:SetAttribute("shift-type1", g.shiftFocus and "focus" or nil)
	f.ShadowOuter:SetShown(g.shadow)
	f.ShadowInner:SetShown(g.shadow)
	f.Bg:SetColorTexture(0.045, 0.047, 0.055, 0.94)
	self:ColorBorder(f.Border, bc.r, bc.g, bc.b, bc.a)
	if cfg.combatBorder then self:LayoutCombatBorder(f) end
	f.SepV:SetColorTexture(bc.r, bc.g, bc.b, bc.a)
	f.SepH:SetColorTexture(bc.r, bc.g, bc.b, bc.a)

	-- portrait
	local inset = 1
	local style = cfg.portrait.style
	local pw = (style ~= "NONE") and (cfg.height - inset * 2) or 0
	local left, right = inset, inset
	f.PortraitFrame:ClearAllPoints()
	f.SepV:ClearAllPoints()
	if pw > 0 then
		f.PortraitFrame:SetSize(pw, pw)
		if cfg.portrait.side == "RIGHT" then
			f.PortraitFrame:SetPoint("TOPRIGHT", -inset, -inset)
			f.SepV:SetPoint("TOPRIGHT", -(inset + pw), -inset)
			f.SepV:SetPoint("BOTTOMRIGHT", -(inset + pw), inset)
			right = inset + pw + 1
		else
			f.PortraitFrame:SetPoint("TOPLEFT", inset, -inset)
			f.SepV:SetPoint("TOPLEFT", inset + pw, -inset)
			f.SepV:SetPoint("BOTTOMLEFT", inset + pw, inset)
			left = inset + pw + 1
		end
		f.PortraitFrame:Show()
		f.SepV:Show()
		f.Model:SetShown(style == "3D")
		f.PortraitTex:SetShown(style ~= "3D")
		f.portraitGUID = nil
	else
		f.PortraitFrame:Hide()
		f.SepV:Hide()
	end

	-- bars
	local ph = cfg.power.enabled and cfg.power.height or 0
	if ph > cfg.height - 8 then ph = max(0, cfg.height - 8) end
	f.Health:ClearAllPoints()
	f.Health:SetPoint("TOPLEFT", left, -inset)
	f.Health:SetPoint("BOTTOMRIGHT", -right, inset + (ph > 0 and ph + 1 or 0))
	f.Power:ClearAllPoints()
	f.SepH:ClearAllPoints()
	if ph > 0 then
		f.Power:SetPoint("BOTTOMLEFT", left, inset)
		f.Power:SetPoint("BOTTOMRIGHT", -right, inset)
		f.Power:SetHeight(ph)
		f.Power:Show()
		f.SepH:SetPoint("BOTTOMLEFT", left, inset + ph)
		f.SepH:SetPoint("BOTTOMRIGHT", -right, inset + ph)
		f.SepH:Show()
	else
		f.Power:Hide()
		f.SepH:Hide()
	end

	for _, bar in ipairs({ f.Health, f.Power, f.HealPred, f.Absorb }) do
		bar:SetStatusBarTexture(tex)
	end
	f.Health.bg:SetTexture(tex)
	f.Power.bg:SetTexture(tex)

	local hw = cfg.width - left - right
	local ht = f.Health:GetStatusBarTexture()
	f.HealPred:ClearAllPoints()
	f.HealPred:SetPoint("TOPLEFT", ht, "TOPRIGHT")
	f.HealPred:SetPoint("BOTTOMLEFT", ht, "BOTTOMRIGHT")
	f.HealPred:SetWidth(hw)
	f.HealPred:SetStatusBarColor(0.30, 0.90, 0.50, 0.40)
	local pt = f.HealPred:GetStatusBarTexture()
	f.Absorb:ClearAllPoints()
	f.Absorb:SetPoint("TOPLEFT", pt, "TOPRIGHT")
	f.Absorb:SetPoint("BOTTOMLEFT", pt, "BOTTOMRIGHT")
	f.Absorb:SetWidth(hw)
	f.Absorb:SetStatusBarColor(0.80, 0.90, 1.00, 0.45)
	-- DoT forecast: from the bar's left edge, clipped to the current health
	f.DotClip:ClearAllPoints()
	f.DotClip:SetPoint("TOPLEFT", f.Health, "TOPLEFT")
	f.DotClip:SetPoint("BOTTOMRIGHT", ht, "BOTTOMRIGHT")
	f.DotClip:SetFrameLevel(f.Health:GetFrameLevel() + 2)
	f.DotPred:ClearAllPoints()
	f.DotPred:SetPoint("TOPLEFT", f.Health, "TOPLEFT")
	f.DotPred:SetPoint("BOTTOMLEFT", f.Health, "BOTTOMLEFT")
	f.DotPred:SetWidth(hw)
	local sz = math.max(14, math.min(22, (cfg.height or 24) * 0.6))
	f.DotSkullFrame:SetSize(sz, sz)
	f.DotSkull:SetWidth(sz)
	f.DotSkullFrame:ClearAllPoints()
	f.DotSkullFrame:SetPoint("RIGHT", f, "LEFT", -4, 0)

	-- text
	self:SetFont(f.Name, cfg.name.size)
	self:SetFont(f.Level, cfg.name.size)
	self:SetFont(f.HealthText, cfg.health.textSize)
	self:SetFont(f.PowerText, cfg.power.textSize)

	f.HealthText:ClearAllPoints()
	f.HealthText:SetPoint("RIGHT", f.Health, "RIGHT", -6, 0)
	f.HealthText:SetShown(cfg.health.text ~= "none")

	f.Level:ClearAllPoints()
	f.Level:SetPoint("LEFT", f.Health, "LEFT", 6, 0)
	f.Level:SetShown(cfg.name.level and cfg.name.enabled)

	f.Name:ClearAllPoints()
	if cfg.name.level then
		f.Name:SetPoint("LEFT", f.Level, "RIGHT", 4, 0)
	else
		f.Name:SetPoint("LEFT", f.Health, "LEFT", 6, 0)
	end
	if cfg.health.text ~= "none" then
		f.Name:SetPoint("RIGHT", f.HealthText, "LEFT", -6, 0)
	else
		f.Name:SetPoint("RIGHT", f.Health, "RIGHT", -6, 0)
	end
	f.Name:SetShown(cfg.name.enabled)

	f.PowerText:ClearAllPoints()
	f.PowerText:SetPoint("RIGHT", f.Power, "RIGHT", -4, 0)
	f.PowerText:SetShown(ph >= 8 and cfg.power.text ~= "none")

	-- indicators
	f.RaidIcon:ClearAllPoints()
	f.RaidIcon:SetPoint("CENTER", f, "TOP", 0, 0)
	f.Leader:ClearAllPoints()
	f.Leader:SetPoint("CENTER", f.Health, "TOPLEFT", 8, 0)
	f.Combat:ClearAllPoints()
	if pw > 0 then
		f.Combat:SetPoint("CENTER", f.PortraitFrame, "CENTER")
	else
		f.Combat:SetPoint("CENTER", f.Health, "LEFT", 10, 0)
	end
	f.Resting:ClearAllPoints()
	f.Resting:SetPoint("CENTER", f, "TOPLEFT", 0, 0)
	f.Role:ClearAllPoints()
	f.Role:SetPoint("CENTER", f.Health, "TOPRIGHT", -8, 0)

	f.Highlight:ClearAllPoints()
	f.Highlight:SetAllPoints(f.Health)

	self:LayoutCastbar(f)
	self:LayoutAuras(f)
end

---------------------------------------------------------------------------
-- Health
---------------------------------------------------------------------------
function ns:HealthPct(u)
	if UnitHealthPercent and self.Curve100 then
		local ok, p = pcall(UnitHealthPercent, u, true, self.Curve100)
		if ok then return p end
	end
	local c, m = UnitHealth(u), UnitHealthMax(u)
	if not IsSecret(c) and not IsSecret(m) and m and m > 0 then return c / m * 100 end
end

function ns:PowerPct(u)
	if UnitPowerPercent and self.Curve100 then
		local ok, p = pcall(UnitPowerPercent, u, nil, false, self.Curve100)
		if ok then return p end
	end
	local c, m = UnitPower(u), UnitPowerMax(u)
	if not IsSecret(c) and not IsSecret(m) and m and m > 0 then return c / m * 100 end
end

function ns:FormatText(fs, fmt, cur, maxv, pct, missing)
	local A = ns.Abbr
	if fmt == "cur" then
		fs:SetText(A(cur))
	elseif fmt == "pct" then
		if Has(pct) then fs:SetFormattedText("%.0f%%", pct) else fs:SetText(A(cur)) end
	elseif fmt == "cur_pct" then
		if Has(pct) then
			fs:SetFormattedText("%s  |cffa0a4ad%.0f%%|r", A(cur), pct)
		else
			fs:SetText(A(cur))
		end
	elseif fmt == "cur_max" then
		fs:SetFormattedText("%s / %s", A(cur), A(maxv))
	elseif fmt == "deficit" then
		if IsSecret(missing) then
			fs:SetFormattedText("-%s", A(missing))
		elseif missing and missing > 0 then
			fs:SetFormattedText("-%s", A(missing))
		else
			fs:SetText("")
		end
	else
		fs:SetText("")
	end
end

function ns:UnitColor(u)
	if Bool(UnitIsPlayer, u) then
		local r, g, b = ns.ClassColor(u)
		if r then return r, g, b end
	end
	local reaction = Bool(UnitReaction, u, "player")
	if type(reaction) == "number" and REACTION[reaction] then
		local c = REACTION[reaction]
		return c[1], c[2], c[3]
	end
	return 0.30, 0.78, 0.38
end

-- Applies a base color according to the chosen color mode.
function ns:ApplyHealthColor(f, r, g, b)
	local gl = self.db.global
	local hp = f.Health
	if gl.healthColor == "dark" then
		hp:SetStatusBarColor(0.16, 0.16, 0.18)
		hp.bg:SetVertexColor(r * 0.75, g * 0.75, b * 0.75, 1)
	else
		hp:SetStatusBarColor(r, g, b)
		local d = gl.bgDarkness
		hp.bg:SetVertexColor(r * d, g * d, b * d, gl.bgAlpha)
	end
end

function ns:ColorHealth(f, u, status)
	local gl = self.db.global
	local hp = f.Health
	if status then
		hp:SetStatusBarColor(0.35, 0.35, 0.37)
		hp.bg:SetVertexColor(0.10, 0.10, 0.11, gl.bgAlpha)
		return
	end
	if Bool(UnitIsTapDenied, u) then
		return self:ApplyHealthColor(f, 0.55, 0.55, 0.55)
	end
	local mode = gl.healthColor
	if mode == "custom" then
		local c = gl.customColor
		return self:ApplyHealthColor(f, c.r, c.g, c.b)
	elseif mode == "gradient" then
		local d = gl.bgDarkness
		hp.bg:SetVertexColor(0.9 * d, 0.9 * d, 0.9 * d, gl.bgAlpha)
		local c, m = UnitHealth(u), UnitHealthMax(u)
		if not IsSecret(c) and not IsSecret(m) then
			hp:SetStatusBarColor(ns.Gradient((m and m > 0) and c / m or 0))
			return
		end
		if UnitHealthPercent and self.ColorCurve then
			local ok = pcall(function()
				local col = UnitHealthPercent(u, true, self.ColorCurve)
				hp:SetStatusBarColor(col:GetRGB())
			end)
			if ok then return end
		end
		hp:SetStatusBarColor(0.22, 0.80, 0.32)
		return
	end
	self:ApplyHealthColor(f, self:UnitColor(u))
end

---------------------------------------------------------------------------
-- DoT forecast ("does it die?"): target and Enemies panel
---------------------------------------------------------------------------
local FORECAST = { target = true, enemies = true }

function ns:UpdateDotPred(f)
	local dp = f.DotPred
	if not dp then return end
	local gl = self.db.global
	local bars = ns.root and ns.root.Bars
	if not (gl.dotForecast and FORECAST[f.key] and bars and bars.DotDamage) or self.previewing then
		if not self.previewing then dp:Hide(); f.DotSkull:Hide() end
		return
	end
	local u = f.unit
	if not ns.Exists(u) or Bool(UnitIsDead, u) or not Bool(UnitCanAttack, "player", u) then
		dp:Hide(); f.DotSkull:Hide()
		return
	end
	local ok, dmg = pcall(bars.DotDamage, bars, u)
	if not ok or not dmg or dmg <= 0 then
		dp:Hide(); f.DotSkull:Hide()
		return
	end
	SetBar(dp, UnitHealthMax(u), dmg)
	dp:Show()
	-- the skull bar does the "damage >= health" check, even when health is hidden
	local cur = UnitHealth(u)
	if gl.dotForecastSkull then
		SetBar(f.DotSkullBar, cur, dmg)
		f.DotSkull:Show()
	else
		f.DotSkull:Hide()
	end
	-- when health is readable, the stripes turn gold too
	local dies = type(cur) == "number" and not IsSecret(cur) and dmg >= cur
	local c = dies and gl.dotForecastKill or gl.dotForecastColor
	-- a dark, tinted base so the section stands out from the health color,
	-- with bright stripes on top (like DoesItDie on nameplates)
	dp:SetStatusBarColor(c.r * 0.3, c.g * 0.3, c.b * 0.3, 0.85)
	dp.stripes:SetVertexColor(c.r, c.g, c.b, 0.95)
	dp.edge:SetColorTexture(c.r, c.g, c.b, 1)
end

function ns:UpdateHealth(f)
	local u = f.unit
	local cfg = self.db.units[f.key]
	local cur, maxv = UnitHealth(u), UnitHealthMax(u)
	SetBar(f.Health, maxv, cur)
	if FORECAST[f.key] then self:UpdateDotPred(f) end

	if UnitGetIncomingHeals then
		local ok, v = pcall(UnitGetIncomingHeals, u)
		SetBar(f.HealPred, maxv, (ok and Has(v)) and v or 0)
	end
	if UnitGetTotalAbsorbs then
		local ok, v = pcall(UnitGetTotalAbsorbs, u)
		SetBar(f.Absorb, maxv, (ok and Has(v)) and v or 0)
	end

	local status
	if Bool(UnitIsConnected, u) == false then
		status = PLAYER_OFFLINE or "Offline"
	elseif Bool(UnitIsGhost, u) then
		status = "Ghost"
	elseif Bool(UnitIsDead, u) then
		status = DEAD or "Dead"
	end
	self:ColorHealth(f, u, status)

	local fmt = cfg.health.text
	if fmt == "none" then return end
	if status then
		f.HealthText:SetText(status)
	else
		local missing
		if UnitHealthMissing then
			local ok, m = pcall(UnitHealthMissing, u, true)
			if ok then missing = m end
		end
		if not Has(missing) and not IsSecret(cur) and not IsSecret(maxv) then
			missing = maxv - cur
		end
		self:FormatText(f.HealthText, fmt, cur, maxv, self:HealthPct(u), missing)
	end
end

---------------------------------------------------------------------------
-- Power
---------------------------------------------------------------------------
function ns:UpdatePower(f)
	if not f.Power:IsShown() then return end
	local u = f.unit
	local cfg = self.db.units[f.key]
	local cur, maxv = UnitPower(u), UnitPowerMax(u)
	SetBar(f.Power, maxv, cur)

	local ok, ptype, token = pcall(UnitPowerType, u)
	local c
	if ok and not IsSecret(token) and token then c = self.powerColors[token] end
	if not c and ok and not IsSecret(ptype) and ptype then
		c = self.powerColors[ptype] or (PowerBarColor and PowerBarColor[ptype])
	end
	c = c or self.powerColors.MANA
	f.Power:SetStatusBarColor(c.r, c.g, c.b)
	local d = self.db.global.bgDarkness
	f.Power.bg:SetVertexColor(c.r * d, c.g * d, c.b * d, self.db.global.bgAlpha)

	if f.PowerText:IsShown() then
		self:FormatText(f.PowerText, cfg.power.text, cur, maxv, self:PowerPct(u))
	end
end

---------------------------------------------------------------------------
-- Name / level
---------------------------------------------------------------------------
function ns:UpdateName(f)
	local cfg = self.db.units[f.key].name
	if not cfg.enabled then return end
	local u = f.unit
	local name = UnitName(u)
	f.Name:SetText(name)
	if cfg.classColor then
		f.Name:SetTextColor(self:UnitColor(u))
	else
		f.Name:SetTextColor(0.95, 0.95, 0.97)
	end

	if not cfg.level then return end
	local lvl = UnitLevel(u)
	if IsSecret(lvl) then
		f.Level:SetText(lvl)
		f.Level:SetTextColor(1, 0.82, 0)
		return
	end
	local txt
	if not lvl or lvl < 0 then
		txt = "??"
		f.Level:SetTextColor(1, 0.25, 0.25)
	else
		txt = tostring(lvl)
		local c = GetCreatureDifficultyColor and GetCreatureDifficultyColor(lvl)
		if c then f.Level:SetTextColor(c.r, c.g, c.b) else f.Level:SetTextColor(1, 0.82, 0) end
	end
	local cl = Bool(UnitClassification, u)
	if cl == "elite" or cl == "worldboss" then txt = txt .. "+"
	elseif cl == "rareelite" then txt = txt .. "+ R"
	elseif cl == "rare" then txt = txt .. " R" end
	f.Level:SetText(txt)
end

---------------------------------------------------------------------------
-- Portrait
---------------------------------------------------------------------------
function ns:UpdatePortrait(f, force)
	local style = self.db.units[f.key].portrait.style
	if style == "NONE" then return end
	local u = f.unit
	local guid = UnitGUID(u)
	if not IsSecret(guid) then
		if not force and guid == f.portraitGUID then return end
		f.portraitGUID = guid
	end
	if style == "3D" then
		local m = f.Model
		m:ClearModel()
		m:SetUnit(u)
		m:SetPortraitZoom(1)
		m:SetPosition(0, 0, 0)
	elseif style == "CLASS" then
		local class = ns.ClassToken(u)
		local tc = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
		if tc then
			f.PortraitTex:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
			f.PortraitTex:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
		else
			SetPortraitTexture(f.PortraitTex, u)
			f.PortraitTex:SetTexCoord(0.1, 0.9, 0.1, 0.9)
		end
	else
		SetPortraitTexture(f.PortraitTex, u)
		f.PortraitTex:SetTexCoord(0.1, 0.9, 0.1, 0.9)
	end
end

function ns:UpdatePortraitForce(f)
	self:UpdatePortrait(f, true)
end

---------------------------------------------------------------------------
-- Indicators
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Combat border (player): a colored edge just outside the frame, with an
-- optional soft glow and pulse, shown while you are in combat.
---------------------------------------------------------------------------
local function BuildCombatBorder(f)
	local cb = CreateFrame("Frame", nil, f)
	cb:SetAllPoints()
	cb:SetFrameLevel(f:GetFrameLevel() + 20)
	cb.edges = {}
	for i = 1, 4 do cb.edges[i] = cb:CreateTexture(nil, "OVERLAY", nil, 7) end
	-- glow = three fading rings outside the border (rings, not filled
	-- rectangles, so nothing is drawn over the frame itself)
	cb.glow = {}
	for i = 1, 3 do
		local ring = {}
		for j = 1, 4 do ring[j] = cb:CreateTexture(nil, "BACKGROUND") end
		cb.glow[i] = ring
	end
	local ag = cb:CreateAnimationGroup()
	ag:SetLooping("BOUNCE")
	local a = ag:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.35)
	a:SetDuration(0.7)
	a:SetSmoothing("IN_OUT")
	cb.pulse = ag
	cb:Hide()
	f.CombatBorder = cb
	return cb
end

function ns:LayoutCombatBorder(f)
	local cfg = self.db.units[f.key].combatBorder
	if not cfg then return end
	local cb = rawget(f, "CombatBorder") or BuildCombatBorder(f)
	local c, s = cfg.color, math.max(1, math.floor((cfg.size or 2) + 0.5))
	local e = cb.edges
	for i = 1, 4 do e[i]:ClearAllPoints(); e[i]:SetColorTexture(c.r, c.g, c.b, 1) end
	-- sits outside the frame so it never covers the bars
	e[1]:SetPoint("BOTTOMLEFT", cb, "TOPLEFT", -s, 0); e[1]:SetPoint("BOTTOMRIGHT", cb, "TOPRIGHT", s, 0); e[1]:SetHeight(s)
	e[2]:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", -s, 0); e[2]:SetPoint("TOPRIGHT", cb, "BOTTOMRIGHT", s, 0); e[2]:SetHeight(s)
	e[3]:SetPoint("TOPRIGHT", cb, "TOPLEFT", 0, 0); e[3]:SetPoint("BOTTOMRIGHT", cb, "BOTTOMLEFT", 0, 0); e[3]:SetWidth(s)
	e[4]:SetPoint("TOPLEFT", cb, "TOPRIGHT", 0, 0); e[4]:SetPoint("BOTTOMLEFT", cb, "BOTTOMRIGHT", 0, 0); e[4]:SetWidth(s)
	local spread = { 3, 6, 10 }
	local alpha = { 0.35, 0.18, 0.07 }
	local inner = s
	for i, ring in ipairs(cb.glow) do
		local outer = s + spread[i]
		local w = outer - inner
		local t, b, l, r = ring[1], ring[2], ring[3], ring[4]
		for j = 1, 4 do
			ring[j]:ClearAllPoints()
			ring[j]:SetColorTexture(c.r, c.g, c.b, alpha[i])
			ring[j]:SetShown(cfg.glow and true or false)
		end
		-- top and bottom strips span the full width; sides fill between them
		t:SetPoint("BOTTOMLEFT", cb, "TOPLEFT", -outer, inner); t:SetPoint("BOTTOMRIGHT", cb, "TOPRIGHT", outer, inner); t:SetHeight(w)
		b:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", -outer, -inner); b:SetPoint("TOPRIGHT", cb, "BOTTOMRIGHT", outer, -inner); b:SetHeight(w)
		l:SetPoint("TOPRIGHT", cb, "TOPLEFT", -inner, inner); l:SetPoint("BOTTOMRIGHT", cb, "BOTTOMLEFT", -inner, -inner); l:SetWidth(w)
		r:SetPoint("TOPLEFT", cb, "TOPRIGHT", inner, inner); r:SetPoint("BOTTOMLEFT", cb, "BOTTOMRIGHT", inner, -inner); r:SetWidth(w)
		inner = outer
	end
	self:UpdateCombatBorder(f)
end

function ns:UpdateCombatBorder(f)
	local cb = rawget(f, "CombatBorder")
	if not cb then return end
	local cfg = self.db.units[f.key].combatBorder
	local inCombat = InCombatLockdown() or Bool(UnitAffectingCombat, "player")
	-- also preview it while test mode is on or you're on the Player settings page
	local O = self.Options
	local previewing = self.testMode or (O and O.IsShowing and O:IsShowing("player"))
	local show = cfg and cfg.enabled and (inCombat or previewing)
	cb:SetShown(show and true or false)
	if show and cfg.pulse then
		if not cb.pulse:IsPlaying() then cb.pulse:Play() end
	else
		cb.pulse:Stop()
		cb:SetAlpha(1)
	end
end

function ns:RefreshCombatBorder()
	for _, f in ipairs(self.frames and self.frames.player or {}) do self:UpdateCombatBorder(f) end
end

function ns:UpdateIndicators(f)
	local ic = self.db.units[f.key].indicators
	local u = f.unit

	local idx = ic.raidIcon and Bool(GetRaidTargetIndex, u)
	if type(idx) == "number" then
		SetRaidTargetIconTexture(f.RaidIcon, idx)
		f.RaidIcon:Show()
	else
		f.RaidIcon:Hide()
	end

	f.Leader:SetShown(ic.leader and Bool(UnitIsGroupLeader, u) and true or false)

	if f.key == "player" then self:UpdateCombatBorder(f) end
	if u == "player" then
		local inCombat = Bool(UnitAffectingCombat, "player")
		f.Combat:SetShown(ic.combat and inCombat and true or false)
		f.Resting:SetShown(ic.resting and not inCombat and IsResting() and true or false)
	else
		f.Combat:Hide()
		f.Resting:Hide()
	end

	local role = ic.role and Bool(UnitGroupRolesAssigned, u)
	if role and role ~= "NONE" and GetTexCoordsForRoleSmallCircle then
		f.Role:SetTexCoord(GetTexCoordsForRoleSmallCircle(role))
		f.Role:Show()
	else
		f.Role:Hide()
	end
end

---------------------------------------------------------------------------
-- Range fading (party)
---------------------------------------------------------------------------
function ns:UpdateRange(f)
	local g = self.db.global
	if (f.key ~= "party" and f.key ~= "raid") or not g.rangeFade or self.previewing then
		f:SetAlpha(1)
		return
	end
	local ok, inRange, checked = pcall(UnitInRange, f.unit)
	if not ok then f:SetAlpha(1) return end
	if IsSecret(inRange) or IsSecret(checked) then
		if f.SetAlphaFromBoolean then
			pcall(f.SetAlphaFromBoolean, f, inRange, 1, g.oorAlpha)
		end
		return
	end
	if checked and not inRange then f:SetAlpha(g.oorAlpha) else f:SetAlpha(1) end
end

---------------------------------------------------------------------------
-- Cast bar
---------------------------------------------------------------------------
local CastingNow
local function ClearTimer(bar)
	if bar.ClearTimerDuration then pcall(bar.ClearTimerDuration, bar) end
end

local function CastOnUpdate(C, elapsed)
	if C.holdTime then
		C.holdTime = C.holdTime - elapsed
		if C.holdTime <= 0 then
			C.holdTime = nil
			-- (a cast or channel that's still going comes back, rather than the bar staying hidden
			-- until the next one starts)
			if not (C.owner and ns:CastStart(C.owner, false) or C.owner and ns:CastStart(C.owner, true)) then
				C:Hide()
			end
		end
		return
	end
	if C.mode == "manual" then
		local now = GetTime()
		C.Bar:SetValue(C.channel and (C.endT - now) or (now - C.startT))
	elseif C.mode == "preview" then
		C.pv = ((C.pv or 0) + elapsed) % 2.5
		C.Bar:SetValue(C.pv)
	end
	C.tick = (C.tick or 0) + elapsed
	if C.tick < 0.05 then return end
	C.tick = 0
	if not C.showTime then return end
	if C.mode == "timer" and C.duration and C.duration.GetRemainingDuration then
		local ok, rem = pcall(C.duration.GetRemainingDuration, C.duration)
		if ok then C.Time:SetFormattedText("%.1f", rem) end
	elseif C.mode == "manual" then
		C.Time:SetFormattedText("%.1f", max(0, C.endT - GetTime()))
	elseif C.mode == "preview" then
		C.Time:SetFormattedText("%.1f", 2.5 - (C.pv or 0))
	end
end

function ns:BuildCastbar(f)
	local C = CreateFrame("Frame", nil, f)
	self:CreateShadow(C)
	C.Bg = C:CreateTexture(nil, "BACKGROUND", nil, -6)
	C.Bg:SetAllPoints()
	C.Bg:SetColorTexture(0.045, 0.047, 0.055, 0.94)
	C.Border = self:CreateBorder(C)
	C.Icon = C:CreateTexture(nil, "ARTWORK")
	C.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	C.IconSep = C:CreateTexture(nil, "BORDER")
	C.IconSep:SetWidth(1)

	local bar = CreateFrame("StatusBar", nil, C)
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAllPoints()
	C.Bar = bar
	C.Spark = bar:CreateTexture(nil, "OVERLAY")
	C.Spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
	C.Spark:SetBlendMode("ADD")
	C.Lock = bar:CreateTexture(nil, "OVERLAY", nil, -1)
	C.Lock:SetAllPoints()
	C.Lock:SetColorTexture(0.55, 0.55, 0.6, 0.6)
	C.Lock:SetAlpha(0)

	local tl = CreateFrame("Frame", nil, C)
	tl:SetAllPoints()
	tl:SetFrameLevel(bar:GetFrameLevel() + 2)
	C.Text = self:NewText(tl, 11)
	C.Time = self:NewText(tl, 11, "RIGHT")

	C.owner = f
	C:Hide()
	C:SetScript("OnUpdate", ns.SafeUpdate("Cast bar", CastOnUpdate))
	C:HookScript("OnShow", function() ns:ShiftAuras(f) end)
	C:HookScript("OnHide", function() ns:ShiftAuras(f) end)
	f.Castbar = C
end

function ns:LayoutCastbar(f)
	local cfg = self.db.units[f.key]
	local cb = cfg.castbar
	local C = f.Castbar
	local g = self.db.global
	C.enabled = cb.enabled
	C.showTime = cb.time
	if not cb.enabled then
		C:Hide()
		return
	end
	local h = cb.height
	C:ClearAllPoints()
	if cb.detached and self.detachable[f.key] then
		local holder = self.holders[f.key .. "_castbar"]
		C:SetParent(holder)
		C:SetPoint("TOPLEFT", holder, "TOPLEFT")
		C:SetSize(cb.width, h)
	else
		C:SetParent(f)
		C:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4)
		C:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -4)
		C:SetHeight(h)
	end
	C:SetFrameLevel(f:GetFrameLevel() + 2)

	local bc = g.borderColor
	self:ColorBorder(C.Border, bc.r, bc.g, bc.b, bc.a)
	C.IconSep:SetColorTexture(bc.r, bc.g, bc.b, bc.a)
	C.ShadowOuter:SetShown(g.shadow)
	C.ShadowInner:SetShown(g.shadow)

	C.Icon:ClearAllPoints()
	C.Bar:ClearAllPoints()
	C.IconSep:ClearAllPoints()
	if cb.icon then
		C.Icon:SetPoint("TOPLEFT", 1, -1)
		C.Icon:SetSize(h - 2, h - 2)
		C.Icon:Show()
		C.IconSep:SetPoint("TOPLEFT", h - 1, -1)
		C.IconSep:SetPoint("BOTTOMLEFT", h - 1, 1)
		C.IconSep:Show()
		C.Bar:SetPoint("TOPLEFT", h, -1)
	else
		C.Icon:Hide()
		C.IconSep:Hide()
		C.Bar:SetPoint("TOPLEFT", 1, -1)
	end
	C.Bar:SetPoint("BOTTOMRIGHT", -1, 1)

	local tex = self:Texture()
	C.Bar:SetStatusBarTexture(tex)
	C.Bar.bg:SetTexture(tex)
	C.Bar.bg:SetVertexColor(0.12, 0.12, 0.14, 1)
	C.Spark:ClearAllPoints()
	C.Spark:SetSize(10, h * 2)
	C.Spark:SetPoint("CENTER", C.Bar:GetStatusBarTexture(), "RIGHT", 0, 0)

	local fs = (cb.textSize and cb.textSize > 0) and cb.textSize or max(9, floor(h * 0.55))
	self:SetFont(C.Text, fs)
	self:SetFont(C.Time, fs)
	C.Text:ClearAllPoints()
	C.Text:SetPoint("LEFT", C.Bar, "LEFT", 5, 0)
	C.Text:SetPoint("RIGHT", C.Time, "LEFT", -4, 0)
	C.Time:ClearAllPoints()
	C.Time:SetPoint("RIGHT", C.Bar, "RIGHT", -5, 0)
	C.Time:SetShown(cb.time)
end

-- whether the unit is casting or channeling right now (a hidden name still counts)
CastingNow = function(u)
	for _, get in ipairs({ UnitCastingInfo, UnitChannelInfo }) do
		local ok, name = pcall(get, u)
		if ok and (IsSecret(name) or name) then return true end
	end
	return false
end

-- Channel ticks: how many times each channel hits (or heals), so the bar can mark them.
-- By name; a few by spell ID where the count changes with rank.
local CHANNEL_TICKS = {
	["Mind Flay"] = 3, ["Drain Life"] = 5, ["Drain Soul"] = 5, ["Drain Mana"] = 5, ["Health Funnel"] = 10,
	["Hellfire"] = 15, ["Rain of Fire"] = 4, ["Arcane Missiles"] = 5, ["Blizzard"] = 8, ["Evocation"] = 4,
	["Tranquility"] = 5, ["Hurricane"] = 10, ["Volley"] = 6, ["First Aid"] = 8,
}
local TICKS_BY_ID = { [5143] = 3, [5144] = 4 }   -- Arcane Missiles ranks 1 and 2

local function ChannelTicks(name, spellID)
	if spellID and not IsSecret(spellID) and TICKS_BY_ID[spellID] then return TICKS_BY_ID[spellID] end
	if (not name or IsSecret(name)) and spellID and not IsSecret(spellID) and C_Spell and C_Spell.GetSpellName then
		local ok, n = pcall(C_Spell.GetSpellName, spellID)
		if ok and n and not IsSecret(n) then name = n end
	end
	if not name or IsSecret(name) then return nil end
	if CHANNEL_TICKS[name] then return CHANNEL_TICKS[name] end
	if name:find("Bandage") then return 8 end
end

-- marks on the bar where each tick of a channel lands
local function ShowTicks(C, n)
	C.TickMarks = C.TickMarks or {}
	local w = C.Bar:GetWidth()
	local show = n and n > 1 and w and w > 0
	for i = 1, math.max(#C.TickMarks, show and (n - 1) or 0) do
		local t = C.TickMarks[i]
		if show and i < n then
			if not t then
				-- a solid white line in a thin dark outline: clear on the bright fill and on the drained part
				t = C.Bar:CreateTexture(nil, "OVERLAY", nil, 6)
				t:SetColorTexture(0, 0, 0, 0.7)
				t.line = C.Bar:CreateTexture(nil, "OVERLAY", nil, 7)
				t.line:SetColorTexture(1, 1, 1, 1)
				C.TickMarks[i] = t
			end
			local x = math.floor(w * i / n + 0.5)
			t:ClearAllPoints()
			t:SetWidth(4)
			t:SetPoint("TOP", C.Bar, "TOPLEFT", x, 0)
			t:SetPoint("BOTTOM", C.Bar, "BOTTOMLEFT", x, 0)
			t:Show()
			t.line:ClearAllPoints()
			t.line:SetWidth(2)
			t.line:SetPoint("TOP", C.Bar, "TOPLEFT", x, 0)
			t.line:SetPoint("BOTTOM", C.Bar, "BOTTOMLEFT", x, 0)
			t.line:Show()
		elseif t then
			t:Hide()
			if t.line then t.line:Hide() end
		end
	end
end

function ns:CastStart(f, channel)
	local C, u = f.Castbar, f.unit
	if not C.enabled then return false end
	local name, _, icon, startMS, endMS, castID, notInt, chanID
	if channel then
		name, _, icon, startMS, endMS, _, notInt, chanID = UnitChannelInfo(u)
	else
		name, _, icon, startMS, endMS, _, castID, notInt = UnitCastingInfo(u)
	end
	if not IsSecret(name) and not name then return false end

	C.channel = channel
	C.castID = castID
	C.holdTime = nil
	C.Text:SetText(name)
	C.Icon:SetTexture(icon)
	local col = channel and CHANNEL_COLOR or CAST_COLOR
	C.Bar:SetStatusBarColor(col[1], col[2], col[3])

	if IsSecret(notInt) then
		if C.Lock.SetAlphaFromBoolean then
			pcall(C.Lock.SetAlphaFromBoolean, C.Lock, notInt, 1, 0)
		else
			C.Lock:SetAlpha(0)
		end
	else
		C.Lock:SetAlpha(notInt and 1 or 0)
	end

	C.mode, C.duration = nil, nil
	ClearTimer(C.Bar)
	local getter = channel and UnitChannelDuration or UnitCastingDuration
	if getter and C.Bar.SetTimerDuration then
		local ok, dur = pcall(getter, u)
		if ok and dur then
			local interp = Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate
			local dir = channel and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime or nil
			if pcall(C.Bar.SetTimerDuration, C.Bar, dur, interp, dir) then
				C.mode, C.duration = "timer", dur
			end
		end
	end
	if not C.mode and not IsSecret(startMS) and not IsSecret(endMS) and startMS and endMS then
		C.mode = "manual"
		C.startT, C.endT = startMS / 1000, endMS / 1000
		C.Bar:SetMinMaxValues(0, max(0.001, C.endT - C.startT))
	end
	if not C.mode then
		C:Hide()
		return false
	end
	C.Time:SetText("")
	C:SetAlpha(1)
	C:Show()
	local cb = self.db.units[f.key] and self.db.units[f.key].castbar
	ShowTicks(C, channel and not (cb and cb.ticks == false) and ChannelTicks(name, chanID) or nil)
	return true
end

function ns:CastStop(f)
	local C = f.Castbar
	if C.holdTime then return end
	if self:CastStart(f, false) or self:CastStart(f, true) then return end
	ClearTimer(C.Bar)
	C.mode = nil
	C:Hide()
end

function ns:CastFail(f, event)
	local C = f.Castbar
	if not C:IsShown() or C.mode == "preview" then return end
	ClearTimer(C.Bar)
	C.mode = nil
	C.Bar:SetMinMaxValues(0, 1)
	C.Bar:SetValue(1)
	C.Bar:SetStatusBarColor(FAIL_COLOR[1], FAIL_COLOR[2], FAIL_COLOR[3])
	C.Text:SetText(event == "UNIT_SPELLCAST_INTERRUPTED" and (INTERRUPTED or "Interrupted") or (FAILED or "Failed"))
	C.Time:SetText("")
	C.Lock:SetAlpha(0)
	C.holdTime = 0.6
end

function ns:CastCheck(f)
	local C = f.Castbar
	if not C.enabled then return end
	if not self:CastStart(f, false) and not self:CastStart(f, true) then
		if not C.holdTime then C:Hide() end
	end
end

function ns:CastEvent(f, event, castGUID)
	local C = f.Castbar
	if not C.enabled then return end
	if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_DELAYED" then
		self:CastStart(f, false)
	elseif event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE"
		or event == "UNIT_SPELLCAST_EMPOWER_START" or event == "UNIT_SPELLCAST_EMPOWER_UPDATE" then
		self:CastStart(f, true)
	elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" or event == "UNIT_SPELLCAST_EMPOWER_STOP" then
		self:CastStop(f)
	elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
		if not IsSecret(C.castID) and not IsSecret(castGUID) and C.castID and castGUID and C.castID ~= castGUID then
			return
		end
		-- a failed press while you're still casting or channeling (a key pressed during the
		-- cast, "not ready yet") isn't the cast failing: it used to flash "Failed" and hide the
		-- bar for the rest of the cast
		if CastingNow(f.unit) then
			if not C:IsShown() then self:CastCheck(f) end
			return
		end
		self:CastFail(f, event)
	elseif event == "UNIT_SPELLCAST_INTERRUPTIBLE" or event == "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" then
		if C:IsShown() and not C.holdTime then self:CastStart(f, C.channel) end
	end
end

---------------------------------------------------------------------------
-- Auras
---------------------------------------------------------------------------
local function AuraOnEnter(b)
	GameTooltip:SetOwner(b, "ANCHOR_BOTTOMRIGHT")
	local ok = false
	if GameTooltip.SetUnitAuraByAuraInstanceID and b.auraInstanceID then
		ok = pcall(GameTooltip.SetUnitAuraByAuraInstanceID, GameTooltip, b.unit, b.auraInstanceID)
	end
	if not ok and b.index then
		pcall(GameTooltip.SetUnitAura, GameTooltip, b.unit, b.index, b.filter)
	end
	GameTooltip:Show()
end

local function AuraOnLeave()
	GameTooltip:Hide()
end

function ns:CreateAuraIcon(c)
	local b = CreateFrame("Frame", nil, c)
	b:EnableMouse(true)
	b.Bg = b:CreateTexture(nil, "BACKGROUND")
	b.Bg:SetAllPoints()
	b.Bg:SetColorTexture(0, 0, 0, 1)
	b.Border = self:CreateBorder(b)
	b.Icon = b:CreateTexture(nil, "ARTWORK")
	b.Icon:SetPoint("TOPLEFT", 1, -1)
	b.Icon:SetPoint("BOTTOMRIGHT", -1, 1)
	b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.CD = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.CD:SetAllPoints(b.Icon)
	b.CD:SetReverse(true)
	b.CD:SetDrawEdge(false)
	local over = CreateFrame("Frame", nil, b)
	over:SetAllPoints()
	over:SetFrameLevel(b.CD:GetFrameLevel() + 2)
	b.Count = self:NewText(over, 10, "RIGHT")
	b.Count:SetPoint("BOTTOMRIGHT", 0, 1)
	b:SetScript("OnEnter", AuraOnEnter)
	b:SetScript("OnLeave", AuraOnLeave)
	return b
end

-- Effective icon size: "fit" makes perRow icons span the frame width exactly.
function ns:AuraIconSize(f, a)
	if a.fit and (a.position == "TOP" or a.position == "BOTTOM") then
		local w = self.db.units[f.key].width
		return max(8, (w - (a.perRow - 1) * a.spacing) / a.perRow)
	end
	return a.size
end

function ns:AuraTimerSize(a, s)
	return (a.timerSize and a.timerSize > 0) and a.timerSize or max(7, floor(s * 0.36 + 0.5))
end

function ns:AuraCountSize(a, s)
	return (a.countSize and a.countSize > 0) and a.countSize or max(7, floor(s * 0.38 + 0.5))
end

function ns:SetFontEx(fs, size, outline)
	local flags = outline or "OUTLINE"
	if flags == "NONE" then flags = "" end
	fs:SetFont(self:Font(), size, flags)
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.9)
end

-- Places an aura timer string relative to its icon.
function ns:PlaceTimer(fs, b, pos)
	fs:ClearAllPoints()
	if pos == "TOP" then fs:SetPoint("TOP", b, "TOP", 0, -1)
	elseif pos == "BOTTOM" then fs:SetPoint("BOTTOM", b, "BOTTOM", 0, 1)
	elseif pos == "BELOW" then fs:SetPoint("TOP", b, "BOTTOM", 0, -1)
	else fs:SetPoint("CENTER", b, "CENTER", 0, 0) end
end

function ns:PositionIcon(c, b, i)
	local a = c.cfg
	local s = c.iconSize or a.size
	local step = s + a.spacing
	local col = (i - 1) % a.perRow
	local row = floor((i - 1) / a.perRow)
	local f = c:GetParent()
	local off = c.offset
	local right = a.growth ~= "LEFT"
	b:SetSize(s, s)
	b:ClearAllPoints()
	if c.side == "TOP" then
		if right then b:SetPoint("BOTTOMLEFT", f, "TOPLEFT", col * step, off + row * step)
		else b:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -col * step, off + row * step) end
	elseif c.side == "BOTTOM" then
		if right then b:SetPoint("TOPLEFT", f, "BOTTOMLEFT", col * step, -(off + row * step))
		else b:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", -col * step, -(off + row * step)) end
	elseif c.side == "INSIDE" then
		b:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(off + col * step), off + row * step)
	elseif c.side == "RIGHT" then
		b:SetPoint("TOPLEFT", f, "TOPRIGHT", off + col * step, -row * step)
	else
		b:SetPoint("TOPRIGHT", f, "TOPLEFT", -(off + col * step), -row * step)
	end
	self:SetFontEx(b.Count, self:AuraCountSize(a, s), a.timerOutline)
	b.CD:SetHideCountdownNumbers(not a.showTimer)
	local cdText = b.CD.GetCountdownFontString and b.CD:GetCountdownFontString()
	if cdText then
		self:SetFontEx(cdText, self:AuraTimerSize(a, s), a.timerOutline)
		self:PlaceTimer(cdText, b, a.timerPos)
	end
end

function ns:LayoutAuras(f)
	local cfg = self.db.units[f.key]
	local gap = 4
	local offs = { TOP = gap, BOTTOM = gap, LEFT = gap, RIGHT = gap, INSIDE = 2 }
	-- Class resource bar (player): reserve its space above the frame only
	-- while it is actually showing (a warlock on Forever never has one).
	local cpShift = 0
	if f.key == "player" and self.db.global.classPower.enabled then
		cpShift = self.db.global.classPower.height + gap
		if self.auraShiftBlocked then
			offs.TOP = offs.TOP + cpShift
			cpShift = 0
		end
	end
	-- Attached cast bar: auras below the frame slide down by this much while
	-- a cast is showing, and sit flush against the frame otherwise. If the game
	-- ever refuses to move the aura container in combat, fall back to always
	-- reserving the space so a cast bar never covers the debuffs.
	local cb = cfg.castbar
	local castShift = 0
	if cb.enabled and not (cb.detached and self.detachable[f.key]) then
		castShift = cb.height + gap
		if self.auraShiftBlocked then
			offs.BOTTOM = offs.BOTTOM + castShift
			castShift = 0
		end
	end
	local lastOnSide = {}
	for _, which in ipairs({ "debuffs", "buffs" }) do
		local a = cfg[which]
		local c = which == "buffs" and f.Buffs or f.Debuffs
		c.cfg = a
		c.chainTo = nil
		if a.enabled then
			c.chainTo = lastOnSide[a.position]
			lastOnSide[a.position] = c
			c.side = a.position
			c.baseOffset = offs[a.position] + (a.nudge or 0)
			c.castShift = (a.position == "BOTTOM") and castShift or 0
			c.cpShift = (a.position == "TOP") and cpShift or 0
			c.offset = self:AuraOffset(f, c)
			c.iconSize = self:AuraIconSize(f, a)
			local step = c.iconSize + a.spacing
			if a.showTimer and a.timerPos == "BELOW" then
				step = step + self:AuraTimerSize(a, c.iconSize) + 1
			end
			if a.position == "INSIDE" then
				-- inside the frame's bottom-right corner, over the health bar (raid frames)
			elseif a.position == "TOP" or a.position == "BOTTOM" then
				offs[a.position] = offs[a.position] + ceil(a.max / a.perRow) * step
			else
				offs[a.position] = offs[a.position] + a.perRow * step
			end
			c:Show()
			for i, b in ipairs(c.icons) do self:PositionIcon(c, b, i) end
			self:LayoutEngine(f, c, a, which == "debuffs")
		else
			c:Hide()
			if c.engine then pcall(c.engine.Hide, c.engine) end
		end
	end
end


---------------------------------------------------------------------------
-- Aura engine (WoW Forever / 12.1+): Blizzard's CustomAuraContainerTemplate.
-- Addon code may not list auras while they are secret (always in combat),
-- so we configure Blizzard's container and let the game draw the icons,
-- swipes, stacks, and dispel-colored borders itself.
---------------------------------------------------------------------------
local function AuraFilter(a, isDebuff)
	-- Match Blizzard's own target frame: debuffs must explicitly include
	-- nameplate-only auras, or the game filters them out (that drops most DoTs).
	local filter = isDebuff and "HARMFUL|INCLUDE_NAME_PLATE_ONLY" or "HELPFUL"
	if a.onlyMine then filter = filter .. "|PLAYER" end
	if isDebuff and a.dispellable then filter = filter .. "|RAID" end
	return filter
end

local function DispelColorMap()
	if not CreateColor then return nil end
	local m = {}
	for k, c in pairs(DEBUFF) do
		m[k == "none" and "None" or k] = CreateColor(c[1], c[2], c[3])
	end
	return m
end

ns.auraErrors = {}
function ns:AuraError(label, err)
	local msg = label .. ": " .. tostring(err)
	if self.auraErrors[msg] then return end
	self.auraErrors[msg] = true
	self.auraErrors[#self.auraErrors + 1] = msg
	if #self.auraErrors <= 3 then
		ns.Print("|cffff6060aura display problem|r (please report): " .. msg)
	end
end

local function Try(label, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then ns:AuraError(label, err) end
	return ok
end

function ns:InitEngineButton(e, b)
	local s = e.size or 24
	local entry = { b = b }
	Try("icon", function()
		b:SetSize(s, s)
		local bg = b:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		if e.isDebuff then bg:SetColorTexture(0.62, 0.08, 0.08, 1) else bg:SetColorTexture(0, 0, 0, 1) end
		local icon = b:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", 1, -1)
		icon:SetPoint("BOTTOMRIGHT", -1, 1)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b:SetIcon(icon)
	end)
	Try("timer", function()
		local cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
		cd:SetPoint("TOPLEFT", 1, -1)
		cd:SetPoint("BOTTOMRIGHT", -1, 1)
		cd:SetReverse(true)
		cd:SetDrawEdge(false)
		cd:SetHideCountdownNumbers(true)
		b:SetDurationCooldown(cd)
		entry.cd = cd
		local over = CreateFrame("Frame", nil, b)
		over:SetAllPoints()
		over:SetFrameLevel(cd:GetFrameLevel() + 2)
		entry.over = over
		-- Fonts must be set before handing text to the game: it draws
		-- immediately, and SetText on a font-less string throws.
		local a = e.cfg or {}
		local count = over:CreateFontString(nil, "OVERLAY")
		ns:SetFontEx(count, ns:AuraCountSize(a, s), a.timerOutline)
		count:SetPoint("BOTTOMRIGHT", 0, 1)
		entry.count = count
		local timer = over:CreateFontString(nil, "OVERLAY")
		ns:SetFontEx(timer, ns:AuraTimerSize(a, s), a.timerOutline)
		ns:PlaceTimer(timer, b, a.timerPos)
		entry.timer = timer
		b:SetApplicationCount(count)
	end)
	if e.isDebuff and ns.db.global.dispelColors then
		Try("dispel border", function()
			local border = b:CreateTexture(nil, "BACKGROUND", nil, 1)
			border:SetAllPoints()
			border:SetColorTexture(1, 1, 1, 1)
			local style = Enum.CustomAuraButtonDispelTypeTextureStyle
			b:AddDispelTypeTexture(border, {
				style = style and style.PreserveAsset or nil,
				showWithoutDispelType = true,
				customDispelColorMap = DispelColorMap(),
			})
		end)
	end
	e.buttons[#e.buttons + 1] = entry
	ns:StyleEngineButton(e, entry)
end

function ns:StyleEngineButton(e, entry)
	local a, s = e.cfg, e.size or 24
	if not a then return end
	pcall(entry.b.SetSize, entry.b, s, s)
	if entry.count then pcall(ns.SetFontEx, ns, entry.count, ns:AuraCountSize(a, s), a.timerOutline) end
	local t = entry.timer
	if t then
		pcall(ns.SetFontEx, ns, t, ns:AuraTimerSize(a, s), a.timerOutline)
		pcall(ns.PlaceTimer, ns, t, entry.b, a.timerPos)
		if a.showTimer and not entry.timerBound then
			entry.timerBound = pcall(entry.b.SetDurationText, entry.b, t)
		elseif not a.showTimer and entry.timerBound then
			if pcall(entry.b.ClearDurationText, entry.b) then entry.timerBound = false end
			pcall(t.SetText, t, "")
		end
	end
end

local engineAvailable
function ns:CreateEngine(f, isDebuff, a, c_iconSize)
	if engineAvailable == false then return nil end
	local ok, e = pcall(CreateFrame, "AuraContainer", nil, f, "CustomAuraContainerTemplate")
	if not ok or not e or not e.AddAuraGroup then
		engineAvailable = false
		return nil
	end
	e.isDebuff, e.buttons, e.size, e.cfg = isDebuff, {}, c_iconSize or a.size, a
	local added = Try("create " .. (isDebuff and "debuffs" or "buffs") .. " on " .. f.key, e.AddAuraGroup, e, "auras", AuraFilter(a, isDebuff), {
		maxFrameCount = a.max,
		initializeFrame = function(b) ns:InitEngineButton(e, b) end,
		layout = { elementSpacing = a.spacing, lineSpacing = a.spacing },
	})
	if not added then
		pcall(e.Hide, e)
		return nil
	end
	pcall(e.SetEditModePreviewEnabled, e, false)
	Try("set unit " .. f.unit, e.SetUnit, e, f.unit)
	engineAvailable = true
	return e
end

function ns:LayoutEngine(f, c, a, isDebuff)
	local e = c.engine
	if not e then
		e = self:CreateEngine(f, isDebuff, a, c.iconSize)
		if not e then return end
		c.engine = e
	end
	e.size, e.cfg = c.iconSize or a.size, a
	pcall(e.SetAuraGroupFilterString, e, "auras", AuraFilter(a, isDebuff))
	pcall(e.SetAuraGroupMaxFrameCount, e, "auras", a.max)
	pcall(e.SetAuraGroupLayout, e, "auras", { elementSpacing = a.spacing, lineSpacing = a.spacing })

	local FD = AnchorUtil and AnchorUtil.FlowDirection or { Left = -1, Right = 1, Up = 1, Down = -1 }
	local right = a.growth ~= "LEFT"
	local side, off = c.side, c.offset
	local point, rel, h, v, dx, dy
	if side == "TOP" then
		point, rel = right and "BOTTOMLEFT" or "BOTTOMRIGHT", right and "TOPLEFT" or "TOPRIGHT"
		h, v, dx, dy = right and FD.Right or FD.Left, FD.Up, 0, 1
	elseif side == "BOTTOM" then
		point, rel = right and "TOPLEFT" or "TOPRIGHT", right and "BOTTOMLEFT" or "BOTTOMRIGHT"
		h, v, dx, dy = right and FD.Right or FD.Left, FD.Down, 0, -1
	elseif side == "INSIDE" then
		point, rel, h, v, dx, dy = "BOTTOMRIGHT", "BOTTOMRIGHT", FD.Left, FD.Up, -1, 1
	elseif side == "RIGHT" then
		point, rel, h, v, dx, dy = "TOPLEFT", "TOPRIGHT", FD.Right, FD.Down, 1, 0
	else
		point, rel, h, v, dx, dy = "TOPRIGHT", "TOPLEFT", FD.Left, FD.Down, -1, 0
	end
	pcall(e.SetFlowLayoutAnchorPoint, e, point)
	pcall(e.SetFlowLayoutGrowthDirection, e, h, v)
	local below = (a.showTimer and a.timerPos == "BELOW") and (self:AuraTimerSize(a, e.size) + 1) or 0
	pcall(e.SetAuraGroupLayout, e, "auras", { elementSpacing = a.spacing, lineSpacing = a.spacing + below })
	pcall(e.SetFlowLayoutMaximumLineSize, e, a.perRow * e.size + (a.perRow - 1) * a.spacing + 0.5)
	-- When another group sits closer on this side, attach to its outer edge so
	-- this row moves up flush whenever that group is empty.
	local prev = c.chainTo
	local chained = false
	if prev and prev.engine and prev.cfg and prev.cfg.growth == a.growth then
		local gap = 3 + (a.nudge or 0)
		local prel
		if side == "TOP" then prel = right and "TOPLEFT" or "TOPRIGHT"
		elseif side == "BOTTOM" then prel = right and "BOTTOMLEFT" or "BOTTOMRIGHT"
		elseif side == "RIGHT" then prel = "TOPRIGHT"
		else prel = "TOPLEFT" end
		chained = pcall(function()
			e:ClearAllPoints()
			e:SetPoint(point, prev.engine, prel, dx * gap, dy * gap)
		end)
	end
	c.engineChained = chained
	c.anchor = { point, rel, dx, dy }
	if not chained then
		pcall(function()
			e:ClearAllPoints()
			e:SetPoint(point, f, rel, dx * off, dy * off)
		end)
	end

	-- Restyle existing buttons (only possible while auras aren't secret).
	for _, entry in ipairs(e.buttons) do self:StyleEngineButton(e, entry) end
	pcall(e.UpdateAllAuras, e)
end

-- Where an aura group sits: its base spot plus room for whatever is currently
-- showing between it and the frame (attached cast bar below, class bar above).
function ns:AuraOffset(f, c)
	local off = c.baseOffset or 0
	if (c.castShift or 0) > 0 and f.Castbar and f.Castbar:IsShown() then off = off + c.castShift end
	if (c.cpShift or 0) > 0 and f.key == "player" and self.ClassPower and self.ClassPower:IsShown() then off = off + c.cpShift end
	return off
end

-- Re-places aura groups when the cast bar or class bar appears or disappears.
function ns:ShiftAuras(f)
	for _, c in ipairs({ f.Debuffs, f.Buffs }) do
		if c:IsShown() and c.baseOffset and ((c.castShift or 0) > 0 or (c.cpShift or 0) > 0) then
			c.offset = self:AuraOffset(f, c)
			for i, b in ipairs(c.icons) do
				if b:IsShown() then self:PositionIcon(c, b, i) end
			end
			local e = c.engine
			if e and not c.engineChained and c.anchor then
				local a = c.anchor
				local ok = pcall(function()
					e:ClearAllPoints()
					e:SetPoint(a[1], f, a[2], a[3] * c.offset, a[4] * c.offset)
				end)
				if not ok and not self.auraShiftBlocked then
					-- the game won't let us move it now: reserve the space instead
					self.auraShiftBlocked = true
					self:RunOOC(function() ns:Refresh() end)
				end
			end
		end
	end
end

local scratch, scratchIdx = {}, {}
local function CollectAuras(u, filter, limit)
	wipe(scratch)
	wipe(scratchIdx)
	local n = 0
	if C_UnitAuras.GetUnitAuras then
		local ok = pcall(function()
			local sort = Enum.UnitAuraSortRule and Enum.UnitAuraSortRule.Default
			local res = C_UnitAuras.GetUnitAuras(u, filter, limit, sort)
			for i = 1, #res do
				if n >= limit then break end
				n = n + 1
				scratch[n] = res[i]
			end
		end)
		if ok then return n end
		wipe(scratch)
		n = 0
	end
	for i = 1, 40 do
		if n >= limit then break end
		local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, u, i, filter)
		if not ok or not a then break end
		n = n + 1
		scratch[n] = a
		scratchIdx[n] = i
	end
	return n
end

local function ApplyAura(b, u, aura, isDebuff, filter, index)
	b.unit, b.filter = u, filter
	b.index = index
	b.auraInstanceID = aura.auraInstanceID
	b.Icon:SetTexture(aura.icon)

	local done = false
	if C_UnitAuras.GetAuraDuration and b.CD.SetCooldownFromDurationObject then
		local ok, dur = pcall(C_UnitAuras.GetAuraDuration, u, aura.auraInstanceID)
		if ok and dur then done = pcall(b.CD.SetCooldownFromDurationObject, b.CD, dur, true) end
	end
	if not done then
		local d, e = aura.duration, aura.expirationTime
		if not IsSecret(d) and not IsSecret(e) and d and e and d > 0 then
			b.CD:SetCooldown(e - d, d)
		else
			b.CD:Clear()
		end
	end

	local okc = false
	if C_UnitAuras.GetAuraApplicationDisplayCount then
		local ok, txt = pcall(C_UnitAuras.GetAuraApplicationDisplayCount, u, aura.auraInstanceID, 2, 99)
		if ok then
			b.Count:SetText(txt)
			okc = true
		end
	end
	if not okc then
		local n = aura.applications
		if not IsSecret(n) and n and n > 1 then b.Count:SetText(n) else b.Count:SetText("") end
	end

	local c = isDebuff and DEBUFF.none or nil
	if isDebuff then
		local dn = aura.dispelName
		if not IsSecret(dn) and dn and DEBUFF[dn] then c = DEBUFF[dn] end
		ns:ColorBorder(b.Border, c[1], c[2], c[3], 1)
	else
		ns:ColorBorder(b.Border, 0, 0, 0, 1)
	end
end

function ns:UpdateAuraGroup(f, c, isDebuff)
	if not c:IsShown() then return end
	local a = c.cfg
	local u = f.unit
	local e = c.engine
	if e then
		for i = 1, #c.icons do c.icons[i]:Hide() end
		pcall(e.Show, e)
		Try("refresh " .. u, e.UpdateAllAuras, e)
		return
	end
	local filter = AuraFilter(a, isDebuff)

	local n = CollectAuras(u, filter, a.max)
	for i = 1, n do
		local b = c.icons[i]
		if not b then
			b = self:CreateAuraIcon(c)
			c.icons[i] = b
			self:PositionIcon(c, b, i)
		end
		if not pcall(ApplyAura, b, u, scratch[i], isDebuff, filter, scratchIdx[i]) then
			b.Icon:SetTexture(134400)
		end
		b:Show()
	end
	for i = n + 1, #c.icons do c.icons[i]:Hide() end
end

function ns:UpdateAuras(f)
	self:UpdateAuraGroup(f, f.Buffs, false)
	self:UpdateAuraGroup(f, f.Debuffs, true)
end

---------------------------------------------------------------------------
-- Full update + preview
---------------------------------------------------------------------------
function ns:UpdateFrame(f, light)
	if not self.db or not self.db.units[f.key].enabled then return end
	if self.previewing and not ns.Exists(f.unit) then
		if not light then self:PreviewFrame(f) end
		return
	end
	self:UpdateHealth(f)
	self:UpdatePower(f)
	self:UpdateName(f)
	self:UpdateIndicators(f)
	if light then return end
	self:UpdatePortrait(f, true)
	self:UpdateAuras(f)
	if f.Castbar.mode == "preview" then
		f.Castbar.mode = nil
		f.Castbar:Hide()
	end
	self:CastCheck(f)
	self:UpdateRange(f)
end

local PREVIEW_CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local PREVIEW_ICONS = { 136085, 135987, 136207, 132302, 135817, 135848, 136075, 135940 }

function ns:PreviewFrame(f)
	local cfg = self.db.units[f.key]
	local i = f.index or 1
	local class = PREVIEW_CLASSES[((i * 3 + #f.key) % #PREVIEW_CLASSES) + 1]
	local pct = 0.35 + ((i * 0.17 + #f.key * 0.05) % 0.6)
	local maxhp = 412000
	local cur = floor(maxhp * pct)

	SetBar(f.Health, maxhp, cur)
	SetBar(f.HealPred, maxhp, 30000)
	SetBar(f.Absorb, maxhp, 25000)
	if FORECAST[f.key] and self.db.global.dotForecast then
		local gl2 = self.db.global
		local dies = i % 2 == 0
		local c = dies and gl2.dotForecastKill or gl2.dotForecastColor
		SetBar(f.DotPred, maxhp, floor(maxhp * (dies and 0.9 or 0.18)))
		f.DotPred:SetStatusBarColor(c.r * 0.3, c.g * 0.3, c.b * 0.3, 0.85)
		f.DotPred.stripes:SetVertexColor(c.r, c.g, c.b, 0.95)
		f.DotPred.edge:SetColorTexture(c.r, c.g, c.b, 1)
		f.DotPred:Show()
		SetBar(f.DotSkullBar, 1, dies and 1 or 0.5)
		f.DotSkull:SetShown(gl2.dotForecastSkull and true or false)
	else
		f.DotPred:Hide()
		f.DotSkull:Hide()
	end
	local gl = self.db.global
	if gl.healthColor == "gradient" then
		f.Health:SetStatusBarColor(ns.Gradient(pct))
		local d = gl.bgDarkness
		f.Health.bg:SetVertexColor(0.9 * d, 0.9 * d, 0.9 * d, gl.bgAlpha)
	elseif gl.healthColor == "custom" then
		local c = gl.customColor
		self:ApplyHealthColor(f, c.r, c.g, c.b)
	else
		local r, g, b = ns.ClassColor(nil, class)
		self:ApplyHealthColor(f, r or 0.30, g or 0.78, b or 0.38)
	end
	if cfg.health.text ~= "none" then
		self:FormatText(f.HealthText, cfg.health.text, cur, maxhp, pct * 100, maxhp - cur)
	end

	SetBar(f.Power, 100, 60)
	local pc = self.powerColors.MANA
	f.Power:SetStatusBarColor(pc.r, pc.g, pc.b)
	if f.PowerText:IsShown() then self:FormatText(f.PowerText, cfg.power.text, 60000, 100000, 60) end

	if f.key == "enemies" and gl.healthColor ~= "gradient" and gl.healthColor ~= "custom" then
		self:ApplyHealthColor(f, 0.85, 0.22, 0.20)
	end
	local label = (f.key == "enemies" and "Enemy" or self.unitLabels[f.key]) .. (f.index and (" " .. f.index) or "")
	f.Name:SetText(label)
	local nr, ng, nb = ns.ClassColor(nil, class)
	if cfg.name.classColor and nr then f.Name:SetTextColor(nr, ng, nb) else f.Name:SetTextColor(0.95, 0.95, 0.97) end
	local plvl = UnitLevel("player")
	f.Level:SetText(IsSecret(plvl) and plvl or tostring(plvl or 60))
	f.Level:SetTextColor(1, 0.82, 0)

	local style = cfg.portrait.style
	if style == "3D" then
		f.Model:ClearModel()
		f.Model:SetUnit("player")
		f.Model:SetPortraitZoom(1)
	elseif style == "CLASS" and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class] then
		local tc = CLASS_ICON_TCOORDS[class]
		f.PortraitTex:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
		f.PortraitTex:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
	elseif style == "2D" then
		SetPortraitTexture(f.PortraitTex, "player")
		f.PortraitTex:SetTexCoord(0.1, 0.9, 0.1, 0.9)
	end
	f.portraitGUID = nil

	local ic = cfg.indicators
	if ic.raidIcon then
		SetRaidTargetIconTexture(f.RaidIcon, (i % 8) + 1)
		f.RaidIcon:Show()
	end
	f.Leader:SetShown(ic.leader and i == 1)
	if ic.role and GetTexCoordsForRoleSmallCircle then
		local roles = { "TANK", "HEALER", "DAMAGER", "DAMAGER", "DAMAGER" }
		f.Role:SetTexCoord(GetTexCoordsForRoleSmallCircle(roles[i] or "DAMAGER"))
		f.Role:Show()
	end

	for _, c in ipairs({ f.Buffs, f.Debuffs }) do
		if c.engine then pcall(c.engine.Hide, c.engine) end
		if c:IsShown() then
			local n = min(c.cfg.max, 6)
			for k = 1, n do
				local b = c.icons[k]
				if not b then
					b = self:CreateAuraIcon(c)
					c.icons[k] = b
					self:PositionIcon(c, b, k)
				end
				b.Icon:SetTexture(PREVIEW_ICONS[((k + i) % #PREVIEW_ICONS) + 1])
				b.CD:Clear()
				b.Count:SetText(k == 2 and "3" or "")
				b.auraInstanceID, b.index = nil, nil
				if c.isDebuff then
					local d = ({ DEBUFF.Magic, DEBUFF.Poison, DEBUFF.Curse, DEBUFF.none })[(k % 4) + 1]
					self:ColorBorder(b.Border, d[1], d[2], d[3], 1)
				end
				b:Show()
			end
			for k = n + 1, #c.icons do c.icons[k]:Hide() end
		end
	end

	local C = f.Castbar
	if C.enabled then
		ClearTimer(C.Bar)
		C.mode = "preview"
		C.holdTime = nil
		C.Bar:SetMinMaxValues(0, 2.5)
		C.Bar:SetStatusBarColor(CAST_COLOR[1], CAST_COLOR[2], CAST_COLOR[3])
		C.Lock:SetAlpha(0)
		C.Text:SetText("Preview Cast")
		C.Icon:SetTexture(135907)
		C:Show()
	end
end

---------------------------------------------------------------------------
-- /optix debug: aura display diagnostics
---------------------------------------------------------------------------
function ns:DebugAuras()
	ns.Print("aura diagnostics:")
	for _, key in ipairs({ "player", "target", "targettarget", "focus", "pet" }) do
		local f = self.frames[key] and self.frames[key][1]
		if f then
			for _, which in ipairs({ "debuffs", "buffs" }) do
				local a = self.db.units[key][which]
				local c = which == "buffs" and f.Buffs or f.Debuffs
				local line
				if not a.enabled then
					line = "off"
				elseif not c.engine then
					line = "|cffff6060fallback mode (no Blizzard container)|r"
				else
					local e = c.engine
					local okC, count = pcall(e.GetAuraGroupFrameCount, e, "auras")
					local okE, en = pcall(e.IsAuraGroupEnabled, e, "auras")
					local okU, unit = pcall(e.GetUnit, e)
					local okS, shown = pcall(e.IsShown, e)
					local okW, w, h = pcall(e.GetSize, e)
					line = string.format("container ok, unit=%s, enabled=%s, shown=%s, buttons=%s, size=%s, pos=%s",
						okU and tostring(unit) or "?", okE and tostring(en) or "?", okS and tostring(shown) or "?",
						okC and tostring(count) or "?",
						okW and (ns.IsSecret(w) and "hidden" or string.format("%dx%d", w or 0, h or 0)) or "?",
						a.position)
				end
				print(string.format("  %s %s: %s", key, which, line))
			end
		end
	end
	print("  spacing (pixels from frame):")
	for _, key in ipairs({ "player", "target", "focus", "pet" }) do
		local f = self.frames[key] and self.frames[key][1]
		if f then
			for _, which in ipairs({ "debuffs", "buffs" }) do
				local c = which == "buffs" and f.Buffs or f.Debuffs
				if self.db.units[key][which].enabled and c.baseOffset then
					local e = c.engine
					local okS, w, h = false
					if e then okS, w, h = pcall(e.GetSize, e) end
					print(string.format("    %s %s: %s, offset=%s (base %s, +cast %s, +classbar %s), %s, container=%s, classbar shown=%s",
						key, which, tostring(c.side), tostring(c.offset), tostring(c.baseOffset),
						tostring(c.castShift or 0), tostring(c.cpShift or 0),
						c.engineChained and "stacked on the other group" or "anchored to frame",
						(okS and not ns.IsSecret(w)) and string.format("%dx%d", w or 0, h or 0) or "?",
						tostring(key == "player" and self.ClassPower and self.ClassPower:IsShown() or false)))
				end
			end
		end
	end
	if #self.auraErrors == 0 then
		print("  no aura errors recorded")
	else
		for _, m in ipairs(self.auraErrors) do print("  |cffff6060error|r " .. m) end
	end
end
