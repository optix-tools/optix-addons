-- Optix Bars: experience, reputation, and pet experience bars
local ADDON, root = ...
root.Bars = root.Bars or {}
local ns = root.Bars
local IsSecret, Bool = ns.IsSecret, ns.Bool
local floor, max, min = math.floor, math.max, math.min

ns.trackingDefs = {
	{ key = "xp", label = "XP Bar" },
	{ key = "rep", label = "Reputation Bar" },
	{ key = "petxp", label = "Pet XP Bar" },
}
ns.trackers = {}

local XP_COLOR = { 0.58, 0.30, 0.95 }
local XP_RESTED_COLOR = { 0.20, 0.55, 1.00 }
local PET_XP_COLOR = { 1.00, 0.72, 0.25 }
local REACTION = {
	{ 0.80, 0.22, 0.22 }, { 0.85, 0.30, 0.22 }, { 0.90, 0.45, 0.20 }, { 0.95, 0.80, 0.25 },
	{ 0.30, 0.75, 0.38 }, { 0.25, 0.72, 0.55 }, { 0.20, 0.68, 0.75 }, { 0.36, 0.67, 1.00 },
}

local function Num(v)
	if IsSecret(v) then return v end
	if BreakUpLargeNumbers then return BreakUpLargeNumbers(v or 0) end
	return tostring(v or 0)
end

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------
-- Forever keeps this under GameRulesUtil; older clients had a global.
local function AtMaxLevel()
	if GameRulesUtil and GameRulesUtil.IsPlayerAtEffectiveMaxLevel then
		local v = Bool(GameRulesUtil.IsPlayerAtEffectiveMaxLevel)
		if v ~= nil then return v end
	end
	if IsPlayerAtEffectiveMaxLevel then
		local v = Bool(IsPlayerAtEffectiveMaxLevel)
		if v ~= nil then return v end
	end
	local lvl, cap = Bool(UnitLevel, "player"), GetMaxLevelForPlayerExpansion and Bool(GetMaxLevelForPlayerExpansion)
	return (lvl and cap and lvl >= cap) and true or false
end
local function XPData()
	if Bool(IsXPUserDisabled) then return nil end
	if AtMaxLevel() then return nil end
	local cur, mx = Bool(UnitXP, "player"), Bool(UnitXPMax, "player")
	if not cur or not mx or mx <= 0 then return nil end
	local rested = Bool(GetXPExhaustion) or 0
	return { cur = cur, max = mx, rested = rested, level = Bool(UnitLevel, "player") }
end

local function RepData()
	local d
	if C_Reputation and C_Reputation.GetWatchedFactionData then
		local ok, data = pcall(C_Reputation.GetWatchedFactionData)
		if ok and data and data.factionID and data.factionID ~= 0 then
			d = {
				name = data.name, reaction = data.reaction,
				min = data.currentReactionThreshold, max = data.nextReactionThreshold,
				value = data.currentStanding, factionID = data.factionID,
			}
		end
	elseif GetWatchedFactionInfo then
		local name, reaction, mn, mx, value, id = GetWatchedFactionInfo()
		if name then d = { name = name, reaction = reaction, min = mn, max = mx, value = value, factionID = id } end
	end
	if not d then return nil end
	d.standing = (d.reaction and _G["FACTION_STANDING_LABEL" .. d.reaction]) or ""
	-- friendship-style factions report their own rank text
	if C_GossipInfo and C_GossipInfo.GetFriendshipReputation and d.factionID then
		local ok, f = pcall(C_GossipInfo.GetFriendshipReputation, d.factionID)
		if ok and type(f) == "table" and f.friendshipFactionID and f.friendshipFactionID > 0 then
			d.standing = f.reaction or d.standing
			if f.nextThreshold then
				d.min, d.max, d.value = f.reactionThreshold or 0, f.nextThreshold, f.standing or d.value
			end
		end
	end
	if d.max and d.min and d.max <= d.min then d.max = d.min + 1 end
	return d
end

local function PetXPData()
	if not Bool(UnitExists, "pet") then return nil end
	if HasPetUI and not Bool(HasPetUI) then return nil end
	local ok, cur, mx = pcall(GetPetExperience)
	if not ok or IsSecret(cur) or IsSecret(mx) or not cur or not mx or mx <= 0 then return nil end
	return { cur = cur, max = mx, level = Bool(UnitLevel, "pet") }
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
local function XPText(cfg, d)
	local pct = floor(d.cur / d.max * 1000 + 0.5) / 10
	local t
	if cfg.format == "pct" then t = pct .. "%"
	elseif cfg.format == "cur_max" then t = Num(d.cur) .. " / " .. Num(d.max)
	elseif cfg.format == "remaining" then t = Num(d.max - d.cur) .. " to level"
	else t = Num(d.cur) .. " / " .. Num(d.max) .. "  (" .. pct .. "%)" end
	if cfg.rested and d.rested and d.rested > 0 then
		t = t .. "  |cff5cabff+" .. Num(d.rested) .. " rested|r"
	end
	return t
end

local function RepText(cfg, d)
	local cur, span = (d.value or 0) - (d.min or 0), (d.max or 1) - (d.min or 0)
	local pct = span > 0 and (floor(cur / span * 1000 + 0.5) / 10) or 0
	if cfg.format == "name" then return d.name .. ": " .. d.standing
	elseif cfg.format == "pct" then return d.name .. ": " .. pct .. "%"
	end
	return d.name .. ": " .. d.standing .. "  " .. Num(cur) .. " / " .. Num(span)
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local function FadeOnUpdate(f, elapsed)
	f.t = (f.t or 0) + elapsed
	if f.t < 0.05 then return end
	f.t = 0
	local cfg = ns.db.tracking[f.key]
	local over = f:IsMouseOver()
	if cfg.text == "MOUSEOVER" then f.Text:SetShown(over or ns.unlocked) end
	local target = cfg.alpha
	if cfg.fade and not ns.unlocked then target = over and cfg.alpha or cfg.fadeAlpha end
	local cur = f:GetAlpha()
	if math.abs(cur - target) < 0.02 then f:SetAlpha(target) else f:SetAlpha(cur + (target - cur) * 0.35) end
end

local function OnEnter(f)
	local d = f.data
	if not d then return end
	GameTooltip:SetOwner(f, "ANCHOR_TOP")
	if f.key == "rep" then
		local cur, span = (d.value or 0) - (d.min or 0), (d.max or 1) - (d.min or 0)
		GameTooltip:SetText(d.name, 1, 1, 1)
		GameTooltip:AddLine(d.standing, 0.36, 0.67, 1)
		GameTooltip:AddDoubleLine("Progress", Num(cur) .. " / " .. Num(span), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Remaining", Num(span - cur), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddLine("Click to open your character window", 0.5, 0.5, 0.55)
	else
		GameTooltip:SetText(f.key == "petxp" and "Pet experience" or "Experience", 1, 1, 1)
		if d.level then GameTooltip:AddLine("Level " .. d.level, 0.36, 0.67, 1) end
		GameTooltip:AddDoubleLine("Current", Num(d.cur) .. " / " .. Num(d.max), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Remaining", Num(d.max - d.cur), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Percent", (floor(d.cur / d.max * 1000 + 0.5) / 10) .. "%", 0.8, 0.8, 0.8, 1, 1, 1)
		if d.rested and d.rested > 0 then
			GameTooltip:AddDoubleLine("Rested", Num(d.rested), 0.8, 0.8, 0.8, 0.36, 0.67, 1)
		end
	end
	GameTooltip:Show()
end

local function OnClick(f)
	if f.key == "rep" and not InCombatLockdown() and ToggleCharacter then
		pcall(ToggleCharacter, "ReputationFrame")
	end
end

function ns:CreateTracker(def)
	local f = CreateFrame("Frame", "OptixBars_" .. def.key, UIParent)
	f.key, f.label, f.insecure = def.key, def.label, true
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f.pointTable = function() return ns.db.tracking[def.key].point end
	self:CreateShadow(f)
	f.Bg = f:CreateTexture(nil, "BACKGROUND", nil, -6)
	f.Bg:SetAllPoints()
	f.Bg:SetColorTexture(0.045, 0.047, 0.055, 0.92)
	f.Border = self:CreateBorder(f)

	f.Rested = CreateFrame("StatusBar", nil, f)
	f.Rested:SetPoint("TOPLEFT", 1, -1)
	f.Rested:SetPoint("BOTTOMRIGHT", -1, 1)
	f.Bar = CreateFrame("StatusBar", nil, f)
	f.Bar:SetAllPoints(f.Rested)
	f.Bar:SetFrameLevel(f.Rested:GetFrameLevel() + 1)

	local top = CreateFrame("Frame", nil, f)
	top:SetAllPoints()
	top:SetFrameLevel(f.Bar:GetFrameLevel() + 2)
	f.Top = top
	f.ticks = {}
	for i = 1, 19 do
		local t = top:CreateTexture(nil, "ARTWORK")
		t:SetColorTexture(0, 0, 0, 0.45)
		t:SetWidth(1)
		f.ticks[i] = t
	end
	f.Text = self:NewText(top, 10, "CENTER")
	f.Text:SetPoint("CENTER", 0, 0)

	f:SetScript("OnEnter", OnEnter)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- the reputation bar: a click opens your character window through the game's own Character
	-- button (a secure click), so the game opens it itself and Optix leaves no mark on it
	if def.key == "rep" and _G.CharacterMicroButton then
		local sb = CreateFrame("Button", nil, f, "SecureActionButtonTemplate")
		sb:SetAllPoints(f)
		sb:RegisterForClicks("LeftButtonUp")
		sb:SetAttribute("type1", "click")
		sb:SetAttribute("clickbutton1", _G.CharacterMicroButton)
		sb:SetScript("OnEnter", function() OnEnter(f) end)
		sb:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.secureClick = sb
	end
	f:SetScript("OnUpdate", ns.SafeUpdate(def.label, FadeOnUpdate))
	self.trackers[def.key] = f
	return f
end

function ns:CreateTracking()
	for _, def in ipairs(self.trackingDefs) do self:CreateTracker(def) end
	local E = CreateFrame("Frame")
	for _, ev in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "PLAYER_UPDATE_RESTING",
		"UPDATE_FACTION", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "UNIT_PET_EXPERIENCE", "UNIT_PET",
		"PET_BAR_UPDATE", "DISABLE_XP_GAIN", "ENABLE_XP_GAIN", "PLAYER_ENTERING_WORLD",
		"PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
		pcall(E.RegisterEvent, E, ev)
	end
	E:SetScript("OnEvent", function() ns:UpdateTracking() end)
end

function ns:LayoutTracking()
	if not self.trackers then return end
	local tex = self:TexturePath(self.db.global.texture)
	local bc = self.db.global.borderColor
	for key, f in pairs(self.trackers) do
		local cfg = self.db.tracking[key]
		f:SetScale(cfg.scale * self.db.global.scale)
		self:PlaceBar(f)
		f:SetSize(cfg.width, cfg.height)
		f.Bar:SetStatusBarTexture(tex)
		f.Rested:SetStatusBarTexture(tex)
		self:ColorBorder(f.Border, bc.r, bc.g, bc.b, bc.a)
		f.ShadowOuter:SetShown(self.db.global.shadow)
		f.ShadowInner:SetShown(self.db.global.shadow)
		self:SetFontEx(f.Text, cfg.textSize)
		f.Text:SetShown(cfg.text == "ALWAYS")
		local inner = cfg.width - 2
		for i, t in ipairs(f.ticks) do
			t:ClearAllPoints()
			if cfg.ticks and i <= 19 then
				local x = 1 + inner * i / 20
				t:SetPoint("TOPLEFT", f, "TOPLEFT", x, -1)
				t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, 1)
				t:Show()
			else
				t:Hide()
			end
		end
		if not cfg.fade then f:SetAlpha(cfg.alpha) end
	end
	self:UpdateTracking()
end

local function Visible(cfg)
	if not cfg.enabled or cfg.visibility == "HIDDEN" then return false end
	if cfg.visibility == "NOCOMBAT" and InCombatLockdown() then return false end
	return true
end

function ns:UpdateTracking()
	if not self.trackers or not self.db then return end
	-- XP
	local f, cfg = self.trackers.xp, self.db.tracking.xp
	local d = XPData()
	if self.unlocked and not d then d = { cur = 6, max = 10, rested = 2, level = 1 } end
	f.data = d
	if d and Visible(cfg) then
		f.Bar:SetMinMaxValues(0, d.max)
		f.Bar:SetValue(d.cur)
		local restedOn = d.rested and d.rested > 0
		local c = restedOn and XP_RESTED_COLOR or XP_COLOR
		f.Bar:SetStatusBarColor(c[1], c[2], c[3])
		f.Rested:SetMinMaxValues(0, d.max)
		f.Rested:SetValue(min(d.max, d.cur + (d.rested or 0)))
		f.Rested:SetStatusBarColor(c[1], c[2], c[3], 0.35)
		f.Rested:SetShown(restedOn and true or false)
		f.Text:SetText(XPText(cfg, d))
		f:Show()
	else
		f:Hide()
	end

	-- Reputation
	f, cfg = self.trackers.rep, self.db.tracking.rep
	d = RepData()
	if self.unlocked and not d then
		d = { name = "Watched faction", standing = "Friendly", reaction = 5, min = 0, max = 6000, value = 2400 }
	end
	f.data = d
	if d and Visible(cfg) then
		f.Bar:SetMinMaxValues(d.min or 0, d.max or 1)
		f.Bar:SetValue(d.value or 0)
		local c = REACTION[d.reaction or 4] or REACTION[4]
		f.Bar:SetStatusBarColor(c[1], c[2], c[3])
		f.Rested:Hide()
		f.Text:SetText(RepText(cfg, d))
		f:Show()
	else
		f:Hide()
	end

	-- Pet XP
	f, cfg = self.trackers.petxp, self.db.tracking.petxp
	d = PetXPData()
	if self.unlocked and not d then d = { cur = 3, max = 10, level = 1 } end
	f.data = d
	if d and Visible(cfg) then
		f.Bar:SetMinMaxValues(0, d.max)
		f.Bar:SetValue(d.cur)
		f.Bar:SetStatusBarColor(PET_XP_COLOR[1], PET_XP_COLOR[2], PET_XP_COLOR[3])
		f.Rested:Hide()
		f.Text:SetText(XPText(cfg, d))
		f:Show()
	else
		f:Hide()
	end
end
