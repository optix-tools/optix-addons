-- Optix Bars: button visuals and updates (action, pet, stance)
local ADDON, root = ...
root.Bars = root.Bars or {}
local ns = root.Bars
local IsSecret, Bool = ns.IsSecret, ns.Bool
local floor, max = math.floor, math.max
local AB = C_ActionBar or {}

-- Prefer the modern C_ActionBar API (what Forever's own buttons use),
-- falling back to the old globals where a function is missing.
local API = {
	HasAction = AB.HasAction or HasAction,
	GetTexture = AB.GetActionTexture or GetActionTexture,
	IsUsable = AB.IsUsableAction or IsUsableAction,
	IsCurrent = AB.IsCurrentAction or IsCurrentAction,
	IsAutoRepeat = AB.IsAutoRepeatAction or IsAutoRepeatAction,
	IsAttack = AB.IsAttackAction or IsAttackAction,
	IsEquipped = AB.IsEquippedAction or IsEquippedAction,
	GetText = AB.GetActionText or GetActionText,
	GetDisplayCount = AB.GetActionDisplayCount,
	GetCooldownDuration = AB.GetActionCooldownDuration,
	GetChargeDuration = AB.GetActionChargeDuration,
	GetCooldown = AB.GetActionCooldown or GetActionCooldown,
	GetCount = GetActionCount,
	EnableRange = AB.EnableActionRangeCheck,
	RegisterUI = AB.RegisterActionUIButton,
	ToggleAutoCast = AB.ToggleAutoCastPetAction or TogglePetAutocast,
}
ns.API = API

ns.rangeState = {}   -- [action] = false when the action is out of range
ns.glows = {}        -- [spellID] = true while a proc overlay is active

---------------------------------------------------------------------------
-- Shared look
---------------------------------------------------------------------------
local function Overlay(b, layer, r, g, bl, a)
	local t = b:CreateTexture(nil, layer or "OVERLAY")
	t:SetPoint("TOPLEFT", 1, -1)
	t:SetPoint("BOTTOMRIGHT", -1, 1)
	t:SetColorTexture(r, g, bl, a)
	return t
end

function ns:StyleButtonBase(b)
	self:CreateShadow(b)
	b.Bg = b:CreateTexture(nil, "BACKGROUND", nil, -6)
	b.Bg:SetAllPoints()
	b.Bg:SetColorTexture(0.045, 0.047, 0.055, 0.9)
	b.Icon = b:CreateTexture(nil, "ARTWORK")
	b.Icon:SetPoint("TOPLEFT", 1, -1)
	b.Icon:SetPoint("BOTTOMRIGHT", -1, 1)
	b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.Border = self:CreateBorder(b)

	b.CD = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.CD:SetPoint("TOPLEFT", 1, -1)
	b.CD:SetPoint("BOTTOMRIGHT", -1, 1)
	b.CD:SetDrawEdge(false)
	b.CD:SetSwipeColor(0, 0, 0, 0.75)
	b.ChargeCD = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.ChargeCD:SetAllPoints(b.CD)
	b.ChargeCD:SetDrawSwipe(false)
	b.ChargeCD:SetDrawEdge(true)
	b.ChargeCD:SetHideCountdownNumbers(true)

	-- text and state overlays sit above the cooldown swipe
	local top = CreateFrame("Frame", nil, b)
	top:SetAllPoints()
	top:SetFrameLevel(b.CD:GetFrameLevel() + 3)
	b.Top = top
	b.HotKey = self:NewText(top, 10, "RIGHT")
	b.HotKey:SetPoint("TOPRIGHT", -2, -2)
	b.Count = self:NewText(top, 11, "RIGHT")
	b.Count:SetPoint("BOTTOMRIGHT", -2, 2)
	b.Name = self:NewText(top, 9, "CENTER")
	b.Name:SetPoint("BOTTOMLEFT", 2, 2)
	b.Name:SetPoint("BOTTOMRIGHT", -2, 2)

	b.Hover = Overlay(top, "OVERLAY", 1, 1, 1, 0.12)
	b.Hover:SetBlendMode("ADD")
	b.Hover:Hide()
	b.Pushed = Overlay(top, "OVERLAY", 0, 0, 0, 0.35)
	b.Pushed:Hide()
	b.Active = self:CreateBorder(top, "OVERLAY", 6)
	self:ColorBorder(b.Active, 0.36, 0.67, 1.0, 1)
	self:ShowBorder(b.Active, false)
	b.Equipped = self:CreateBorder(top, "OVERLAY", 5)
	self:ColorBorder(b.Equipped, 0.25, 0.85, 0.35, 1)
	self:ShowBorder(b.Equipped, false)

	-- proc glow: a bright pulsing edge with a soft halo outside the button
	local glow = CreateFrame("Frame", nil, b)
	glow:SetPoint("TOPLEFT", -2, 2)
	glow:SetPoint("BOTTOMRIGHT", 2, -2)
	glow:SetFrameLevel(top:GetFrameLevel() + 1)
	glow.edge = self:CreateBorder(glow, "OVERLAY", 7)
	glow.edge[1]:SetHeight(2); glow.edge[2]:SetHeight(2)
	glow.edge[3]:SetWidth(2); glow.edge[4]:SetWidth(2)
	glow.halo = {}
	for ring = 1, 2 do
		local t = {}
		for j = 1, 4 do t[j] = glow:CreateTexture(nil, "BACKGROUND") end
		local inner, outer = ring == 1 and 0 or 3, ring == 1 and 3 or 7
		local w = outer - inner
		t[1]:SetPoint("BOTTOMLEFT", glow, "TOPLEFT", -outer, inner); t[1]:SetPoint("BOTTOMRIGHT", glow, "TOPRIGHT", outer, inner); t[1]:SetHeight(w)
		t[2]:SetPoint("TOPLEFT", glow, "BOTTOMLEFT", -outer, -inner); t[2]:SetPoint("TOPRIGHT", glow, "BOTTOMRIGHT", outer, -inner); t[2]:SetHeight(w)
		t[3]:SetPoint("TOPRIGHT", glow, "TOPLEFT", -inner, inner); t[3]:SetPoint("BOTTOMRIGHT", glow, "BOTTOMLEFT", -inner, -inner); t[3]:SetWidth(w)
		t[4]:SetPoint("TOPLEFT", glow, "TOPRIGHT", inner, inner); t[4]:SetPoint("BOTTOMLEFT", glow, "BOTTOMRIGHT", inner, -inner); t[4]:SetWidth(w)
		t.alpha = ring == 1 and 0.45 or 0.18
		glow.halo[ring] = t
	end
	ns:ColorGlow(glow)
	local ag = glow:CreateAnimationGroup()
	ag:SetLooping("BOUNCE")
	local fade = ag:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.25)
	fade:SetDuration(0.5)
	glow.anim = ag
	glow:Hide()
	glow:SetScript("OnShow", function(s) s.anim:Play() end)
	glow:SetScript("OnHide", function(s) s.anim:Stop() end)
	b.Glow = glow

	-- autocast marker (pet bar)
	b.AutoCast = self:CreateBorder(top, "OVERLAY", 4)
	self:ColorBorder(b.AutoCast, 1, 0.82, 0.25, 1)
	self:ShowBorder(b.AutoCast, false)

	-- keybind-mode tint
	b.BindTint = Overlay(top, "OVERLAY", 0.36, 0.67, 1.0, 0.28)
	b.BindTint:Hide()

	b:HookScript("OnMouseDown", function(s) s.Pushed:Show() end)
	b:HookScript("OnMouseUp", function(s) s.Pushed:Hide() end)
end

-- Applies size-dependent fonts and visibility of text elements.
function ns:StyleButton(b, cfg)
	local s = cfg.size
	local g = self.db.global
	local bc = g.borderColor
	b:SetSize(s, s)
	self:ColorBorder(b.Border, bc.r, bc.g, bc.b, bc.a)
	b.ShadowOuter:SetShown(g.shadow)
	b.ShadowInner:SetShown(g.shadow)
	local auto = function(v, f) return (v and v > 0) and v or max(7, floor(s * f + 0.5)) end
	self:SetFontEx(b.HotKey, auto(cfg.hotkeySize, 0.30))
	self:SetFontEx(b.Count, auto(cfg.countSize, 0.32))
	self:SetFontEx(b.Name, auto(cfg.macroSize, 0.26))
	b.HotKey:SetShown(cfg.hotkeys)
	b.Name:SetShown(cfg.macroNames)
	b.CD:SetHideCountdownNumbers(not cfg.cooldownText)
	local cdText = b.CD.GetCountdownFontString and b.CD:GetCountdownFontString()
	if cdText then self:SetFontEx(cdText, auto(cfg.cooldownSize, 0.40)) end
end

---------------------------------------------------------------------------
-- Hotkey text
---------------------------------------------------------------------------
local SHORT = {
	{ "ALT%-", "a" }, { "CTRL%-", "c" }, { "SHIFT%-", "s" }, { "META%-", "m" },
	{ "MOUSEWHEELUP", "WU" }, { "MOUSEWHEELDOWN", "WD" }, { "BUTTON", "M" },
	{ "NUMPAD", "N" }, { "PAGEUP", "PU" }, { "PAGEDOWN", "PD" }, { "SPACE", "Sp" },
	{ "INSERT", "Ins" }, { "DELETE", "Del" }, { "HOME", "Hm" }, { "END", "End" },
	{ "BACKSPACE", "Bs" }, { "CAPSLOCK", "Cap" }, { "TAB", "Tab" },
	{ "PLUS", "+" }, { "MINUS", "-" }, { "MULTIPLY", "*" }, { "DIVIDE", "/" }, { "DECIMAL", "." },
}
function ns.ShortKey(key)
	if not key then return "" end
	for _, p in ipairs(SHORT) do key = key:gsub(p[1], p[2]) end
	return key
end

function ns:ButtonKeys(b)
	local keys = { GetBindingKey("CLICK " .. b:GetName() .. ":LeftButton") }
	if #keys == 0 and b.bindCommand then keys = { GetBindingKey(b.bindCommand) } end
	return keys
end

function ns:UpdateHotkey(b)
	local key = self:ButtonKeys(b)[1]
	b.HotKey:SetText(ns.ShortKey(key))
	b.hasKey = key ~= nil
end

---------------------------------------------------------------------------
-- Cooldowns (duration objects first; they keep working when cooldown
-- numbers are secret in combat)
---------------------------------------------------------------------------
local function ApplyCooldown(cd, durFn, infoFn, id)
	if durFn and cd.SetCooldownFromDurationObject then
		local ok, d = pcall(durFn, id)
		if ok and d and pcall(cd.SetCooldownFromDurationObject, cd, d, true) then return end
	end
	if infoFn then
		local ok, a, b2 = pcall(infoFn, id)
		if ok then
			local start, dur = a, b2
			if type(a) == "table" and not IsSecret(a) then start, dur = a.startTime, a.duration end
			if not IsSecret(start) and not IsSecret(dur) and start and dur and dur > 0 then
				if pcall(cd.SetCooldown, cd, start, dur) then return end
			end
		end
	end
	pcall(cd.Clear, cd)
end
ns.ApplyCooldown = ApplyCooldown

---------------------------------------------------------------------------
-- Action buttons
---------------------------------------------------------------------------
local function ActionOnEnter(b)
	b.Hover:Show()
	if ns.bindMode then
		ns:BindHover(b)
		return
	end
	if not b.action then return end
	GameTooltip_SetDefaultAnchor(GameTooltip, b)
	if GameTooltip:SetAction(b.action) then GameTooltip:Show() end
end

local function ActionOnLeave(b)
	b.Hover:Hide()
	if ns.bindMode then ns:BindHover(nil) end
	GameTooltip:Hide()
end

---------------------------------------------------------------------------
-- The move key: hold it and drag a button to move its spell. While it's held, a click on
-- the button does nothing, so it can't cast by accident on the way to a drag.
---------------------------------------------------------------------------
local MOVE = { CTRL = IsControlKeyDown, ALT = IsAltKeyDown, SHIFT = IsShiftKeyDown }
function ns:MoveKeyDown()
	local key = self.db.global.moveKey
	local fn = MOVE[key]
	if fn then return fn() and true or false end
	return IsModifiedClick("PICKUPACTION")
end

function ns:ApplyMoveKey()
	if InCombatLockdown() then return end
	local key = self.db.global.moveKey
	for _, def in ipairs(self.barDefs or {}) do
		local bar = self.bars[def.key]
		for _, b in ipairs(bar and bar.buttons or {}) do
			if b.kind == "action" or b.kind == "pet" then
				for m in pairs(MOVE) do b:SetAttribute(m:lower() .. "-type1", nil) end
				if MOVE[key] and self.db.global.lockButtons then b:SetAttribute(key:lower() .. "-type1", "") end
			end
		end
	end
end

function ns:CreateActionButton(bar, i)
	local b = CreateFrame("CheckButton", bar:GetName() .. "Button" .. i, bar, "SecureActionButtonTemplate")
	b:SetID(i)
	b.kind, b.optixBar = "action", bar
	b:SetAttribute("type", "action")
	b:SetAttribute("useparent-actionpage", true)
	b:SetAttribute("checkselfcast", true)
	b:SetAttribute("checkfocuscast", true)
	b:SetAttribute("checkmouseovercast", true)
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:RegisterForDrag("LeftButton")
	self:StyleButtonBase(b)
	b:SetScript("OnEnter", ActionOnEnter)
	b:SetScript("OnLeave", ActionOnLeave)
	b:SetScript("OnDragStart", function(s)
		if InCombatLockdown() then return end
		if not ns.db.global.lockButtons or ns:MoveKeyDown() then
			PickupAction(s.action)
			ns:UpdateAction(s, true)
		end
	end)
	b:SetScript("OnReceiveDrag", function(s)
		if InCombatLockdown() then return end
		PlaceAction(s.action)
		ns:UpdateAction(s, true)
	end)
	b:HookScript("PostClick", function(s) ns:UpdateActionState(s) end)
	return b
end

-- Recomputes which action slot a button shows (bar page + button ID).
function ns:UpdateAction(b, force)
	local page = tonumber(b.optixBar:GetAttribute("actionpage")) or 1
	local action = b:GetID() + (page - 1) * 12
	if action ~= b.action or force then
		if b.action and b.action ~= action and API.EnableRange then pcall(API.EnableRange, b.action, false) end
		b.action = action
		if API.EnableRange then pcall(API.EnableRange, action, true) end
		if API.RegisterUI then pcall(API.RegisterUI, b, action, b.CD) end
	end
	self:UpdateActionButton(b)
end

function ns:ActionSpellID(action)
	local ok, t, id = pcall(GetActionInfo, action)
	if not ok or IsSecret(t) or IsSecret(id) then return nil end
	if t == "spell" then return id end
	if t == "macro" and GetMacroSpell then
		local ok2, sid = pcall(GetMacroSpell, id)
		if ok2 and not IsSecret(sid) then return sid end
	end
end

function ns:UpdateActionButton(b)
	local a = b.action
	if not a then return end
	local has = Bool(API.HasAction, a)
	b.hasAction = has and true or false
	if has then
		b.Icon:SetTexture(API.GetTexture(a))
		b.Icon:Show()
	else
		b.Icon:Hide()
	end
	-- stack / charge count
	if has and API.GetDisplayCount then
		local ok, txt = pcall(API.GetDisplayCount, a)
		if ok then b.Count:SetText(txt) else b.Count:SetText("") end
	elseif has and API.GetCount then
		local n = Bool(API.GetCount, a)
		b.Count:SetText((n and n > 1) and n or "")
	else
		b.Count:SetText("")
	end
	-- macro name
	if has and b.Name:IsShown() then
		local ok, txt = pcall(API.GetText, a)
		b.Name:SetText(ok and txt or "")
	else
		b.Name:SetText("")
	end
	self:UpdateHotkey(b)
	self:UpdateActionCooldown(b)
	self:UpdateActionState(b)
	self:UpdateUsable(b)
	self:UpdateGlow(b)
	self:UpdateEmpty(b)
end

function ns:UpdateActionCooldown(b)
	if not b.hasAction then
		pcall(b.CD.Clear, b.CD)
		pcall(b.ChargeCD.Clear, b.ChargeCD)
		return
	end
	ApplyCooldown(b.CD, API.GetCooldownDuration, API.GetCooldown, b.action)
	if API.GetChargeDuration then
		ApplyCooldown(b.ChargeCD, API.GetChargeDuration, nil, b.action)
	end
end

function ns:UpdateActionState(b)
	local a = b.action
	if not a or not b.hasAction then
		self:ShowBorder(b.Active, false)
		self:ShowBorder(b.Equipped, false)
		return
	end
	local current = Bool(API.IsCurrent, a) or Bool(API.IsAutoRepeat, a)
	self:ShowBorder(b.Active, current and true or false)
	self:ShowBorder(b.Equipped, Bool(API.IsEquipped, a) and true or false)
end

function ns:UpdateUsable(b)
	local g = self.db.global
	local a = b.action
	if not a or not b.hasAction then return end
	local outOfRange = ns.rangeState[a] == false
	local ok, usable, noMana = pcall(API.IsUsable, a)
	local r, gg, bl = 1, 1, 1
	local mode = g.rangeIndicator
	if outOfRange and (mode == "ICON" or mode == "BOTH") then
		local c = g.rangeColor
		r, gg, bl = c.r, c.g, c.b
	elseif ok and not IsSecret(usable) and not IsSecret(noMana) then
		if not usable then
			local c = noMana and g.manaColor or g.unusableColor
			r, gg, bl = c.r, c.g, c.b
		end
	end
	b.Icon:SetVertexColor(r, gg, bl)
	if outOfRange and (mode == "HOTKEY" or mode == "BOTH") then
		local c = g.rangeHotkeyColor
		b.HotKey:SetTextColor(c.r, c.g, c.b)
	else
		local c = g.hotkeyColor
		b.HotKey:SetTextColor(c.r, c.g, c.b)
	end
end

function ns:ColorGlow(glow)
	local c = (self.db and self.db.global.procColor) or { r = 1, g = 0.82, b = 0.25 }
	self:ColorBorder(glow.edge, c.r, c.g, c.b, 1)
	for _, t in ipairs(glow.halo) do
		for j = 1, 4 do t[j]:SetColorTexture(c.r, c.g, c.b, t.alpha) end
	end
end

---------------------------------------------------------------------------
-- Procs. A button glows when any of these says its spell just procced:
--  1. Blizzard's own proc event (SPELL_ACTIVATION_OVERLAY_GLOW_SHOW), if the
--     game sends one for it;
--  2. a known proc buff on you (procRules below);
--  3. the rule's spell suddenly having no cast time (works even when buff
--     details are hidden from addons in combat).
-- Matching is by spell name, so every rank of Shadow Bolt lights up.
---------------------------------------------------------------------------
ns.procRules = {
	-- Nightfall: Shadow Trance makes the next Shadow Bolt instant
	{ aura = 17941, spell = 686, instant = true },
}
ns.procNames = {}   -- [spell name] = true while its rule is active
ns.glowNames = {}   -- [spell name] = true while Blizzard's overlay is up

function ns.SpellName(id)
	if not id or IsSecret(id) then return nil end
	local ok, name
	if C_Spell and C_Spell.GetSpellName then
		ok, name = pcall(C_Spell.GetSpellName, id)
	elseif GetSpellInfo then
		ok, name = pcall(GetSpellInfo, id)
	end
	if ok and name and not IsSecret(name) then return name end
end

local function HasPlayerAura(id)
	if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
		local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
		if ok and aura ~= nil then return true end
	end
	if UnitBuff then -- older API fallback
		for i = 1, 40 do
			local ok, name, _, _, _, _, _, _, _, sid = pcall(UnitBuff, "player", i)
			if not ok or not name then break end
			if not IsSecret(sid) and sid == id then return true end
		end
	end
	return false
end

local function IsInstantNow(id)
	local ok, castTime
	if C_Spell and C_Spell.GetSpellInfo then
		local ok2, info = pcall(C_Spell.GetSpellInfo, id)
		ok, castTime = ok2, ok2 and info and info.castTime
	elseif GetSpellInfo then
		local r = { pcall(GetSpellInfo, id) }
		ok, castTime = r[1], r[5]
	end
	return ok and type(castTime) == "number" and not IsSecret(castTime) and castTime == 0
end

function ns:CheckProcs()
	local changed, lit = false, false
	for _, r in ipairs(self.procRules) do
		local name = self.SpellName(r.spell)
		if name then
			local on = HasPlayerAura(r.aura) or (r.instant and IsInstantNow(r.spell))
			if (self.procNames[name] or false) ~= on then
				changed = true
				if on then lit = true end
				self.procNames[name] = on or nil
			end
		end
	end
	if changed then self:ForEachAction(function(b) ns:UpdateGlow(b) end) end
	if lit then self:ProcAlert() end
end

function ns:ProcAlert()
	local g = self.db.global
	if not g.procGlow or not g.procSound then return end
	if self.lastProcSound and GetTime() - self.lastProcSound < 1 then return end
	self.lastProcSound = GetTime()
	local kit = SOUNDKIT and (SOUNDKIT.ALARM_CLOCK_WARNING_3 or SOUNDKIT.RAID_WARNING)
	if not kit or not pcall(PlaySound, kit, "Master") then
		pcall(PlaySoundFile, 567458, "Master") -- AlarmClockWarning3
	end
end

function ns:UpdateGlow(b)
	if not self.db.global.procGlow or not b.hasAction then
		b.Glow:Hide()
		return
	end
	local sid = self:ActionSpellID(b.action)
	local on = false
	if sid then
		local name = self.SpellName(sid)
		on = ns.glows[sid] or (name and (ns.procNames[name] or ns.glowNames[name])) or false
		if not on and C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed then
			local ok, v = pcall(C_SpellActivationOverlay.IsSpellOverlayed, sid)
			on = ok and not IsSecret(v) and v or false
		end
	end
	-- Optix Angler (separate addon): lures glow while your pole has no lure
	local AN = rawget(_G, "OptixAngler")
	if not on and AN and AN.needsLure and AN.LURE_IDS then
		local ok, t, id = pcall(GetActionInfo, b.action)
		if ok and t == "item" and not IsSecret(id) and AN.LURE_IDS[id] then on = true end
	end
	b.Glow:SetShown(on and true or false)
end

function ns:UpdateEmpty(b)
	local cfg = self.db.bars[b.optixBar.key]
	local show = b.hasAction or cfg.showEmpty or ns.showGrid or ns.unlocked or ns.bindMode
	b:SetAlpha(show and 1 or 0)
end

---------------------------------------------------------------------------
-- Pet buttons
---------------------------------------------------------------------------
local function PetOnEnter(b)
	b.Hover:Show()
	if ns.bindMode then ns:BindHover(b) return end
	GameTooltip_SetDefaultAnchor(GameTooltip, b)
	if GameTooltip:SetPetAction(b:GetID()) then GameTooltip:Show() end
end

function ns:CreatePetButton(bar, i)
	local b = CreateFrame("CheckButton", bar:GetName() .. "Button" .. i, bar, "SecureActionButtonTemplate")
	b:SetID(i)
	b.kind, b.optixBar = "pet", bar
	b:SetAttribute("type", "pet")
	b:SetAttribute("action", i)
	b:SetAttribute("type2", "")
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:RegisterForDrag("LeftButton")
	self:StyleButtonBase(b)
	b:SetScript("OnEnter", PetOnEnter)
	b:SetScript("OnLeave", ActionOnLeave)
	b:HookScript("PostClick", function(s, button, down)
		if button == "RightButton" and not down and API.ToggleAutoCast then
			pcall(API.ToggleAutoCast, s:GetID())
		end
		ns:UpdatePetButton(s)
	end)
	b:SetScript("OnDragStart", function(s)
		if InCombatLockdown() then return end
		if not ns.db.global.lockButtons or ns:MoveKeyDown() then PickupPetAction(s:GetID()) end
	end)
	b:SetScript("OnReceiveDrag", function(s)
		if InCombatLockdown() then return end
		if GetCursorInfo() == "petaction" then PickupPetAction(s:GetID()) end
	end)
	return b
end

function ns:UpdatePetButton(b)
	local i = b:GetID()
	local ok, name, texture, isToken, isActive, autoAllowed, autoEnabled, spellID = pcall(GetPetActionInfo, i)
	if not ok or (not IsSecret(name) and not name and not IsSecret(texture) and not texture) then
		b.Icon:Hide()
		b.hasAction = false
		self:ShowBorder(b.Active, false)
		self:ShowBorder(b.AutoCast, false)
		pcall(b.CD.Clear, b.CD)
		self:UpdateHotkey(b)
		self:UpdateEmpty(b)
		return
	end
	b.hasAction = true
	if not IsSecret(isToken) and isToken and not IsSecret(texture) then
		b.Icon:SetTexture(_G[texture] or texture)
	else
		b.Icon:SetTexture(texture)
	end
	b.Icon:Show()
	self:ShowBorder(b.Active, (not IsSecret(isActive) and isActive) and true or false)
	self:ShowBorder(b.AutoCast, (not IsSecret(autoEnabled) and autoEnabled) and true or false)
	local usable = Bool(GetPetActionSlotUsable, i)
	if usable == false then b.Icon:SetVertexColor(0.4, 0.4, 0.42) else b.Icon:SetVertexColor(1, 1, 1) end
	local durFn = (not IsSecret(spellID) and spellID and C_Spell and C_Spell.GetSpellCooldownDuration)
		and function() return C_Spell.GetSpellCooldownDuration(spellID) end or nil
	ApplyCooldown(b.CD, durFn, GetPetActionCooldown, i)
	self:UpdateHotkey(b)
	self:UpdateEmpty(b)
end

---------------------------------------------------------------------------
-- Stance buttons
---------------------------------------------------------------------------
local function StanceOnEnter(b)
	b.Hover:Show()
	if ns.bindMode then ns:BindHover(b) return end
	GameTooltip_SetDefaultAnchor(GameTooltip, b)
	if GameTooltip:SetShapeshift(b:GetID()) then GameTooltip:Show() end
end

function ns:CreateStanceButton(bar, i)
	local b = CreateFrame("CheckButton", bar:GetName() .. "Button" .. i, bar, "SecureActionButtonTemplate")
	b:SetID(i)
	b.kind, b.optixBar = "stance", bar
	b:SetAttribute("type", "spell")
	b:RegisterForClicks("AnyUp", "AnyDown")
	self:StyleButtonBase(b)
	b:SetScript("OnEnter", StanceOnEnter)
	b:SetScript("OnLeave", ActionOnLeave)
	b:HookScript("PostClick", function(s) ns:UpdateStanceButton(s) end)
	return b
end

-- Secure attribute: only out of combat.
-- A form button casts its form by name, the way typing /cast Bear Form does: that toggles you
-- out when you're already in it, where casting the same form by spell ID does nothing on Forever.
function ns:UpdateStanceAttributes(bar)
	for i, b in ipairs(bar.buttons) do
		local ok, _, _, _, spellID = pcall(GetShapeshiftFormInfo, i)
		spellID = (ok and not IsSecret(spellID)) and spellID or nil
		local name = spellID and ns.SpellName(spellID)
		if name then
			b:SetAttribute("type", "macro")
			b:SetAttribute("macrotext", "/cast " .. name)
		else
			b:SetAttribute("type", "spell")
			b:SetAttribute("macrotext", nil)
		end
		b:SetAttribute("spell", spellID)
	end
end

function ns:UpdateStanceButton(b)
	local i = b:GetID()
	local ok, icon, active, castable, spellID = pcall(GetShapeshiftFormInfo, i)
	if not ok or (not IsSecret(icon) and not icon) then
		b.Icon:Hide()
		b.hasAction = false
		self:ShowBorder(b.Active, false)
		pcall(b.CD.Clear, b.CD)
		return
	end
	b.hasAction = true
	b.Icon:SetTexture(icon)
	b.Icon:Show()
	self:ShowBorder(b.Active, (not IsSecret(active) and active) and true or false)
	if not IsSecret(castable) and castable == false then
		b.Icon:SetVertexColor(0.4, 0.4, 0.42)
	else
		b.Icon:SetVertexColor(1, 1, 1)
	end
	local durFn = (not IsSecret(spellID) and spellID and C_Spell and C_Spell.GetSpellCooldownDuration)
		and function() return C_Spell.GetSpellCooldownDuration(spellID) end or nil
	ApplyCooldown(b.CD, durFn, GetShapeshiftFormCooldown, i)
	self:UpdateHotkey(b)
	b:SetAlpha(1)
end

function ns:UpdateButton(b)
	if b.kind == "action" then
		self:UpdateAction(b)
	elseif b.kind == "pet" then
		self:UpdatePetButton(b)
	elseif b.kind == "micro" then
		self:UpdateMicroButton(b)
	elseif b.kind == "bag" then
		self:UpdateBagButton(b)
	else
		self:UpdateStanceButton(b)
	end
end
