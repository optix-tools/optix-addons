-- Optix Angler: fishing helper
-- Everything here keeps you in control: every cast and every reel-in still
-- comes from your own key press or click. Angler just makes those one key,
-- makes the splash easy to hear, and keeps your lure and gear sorted.
local ADDON, ns = ...
local IsSecret, Bool = ns.IsSecret, ns.Bool
local floor, max, min = math.floor, math.max, math.min
local format = string.format
local wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end return t end

local A = {}
ns.Angler = A

local FISHING_IDS = { 7620, 7731, 7732, 18248 }
local FISHING_SKILL = 356
local CAST_BUTTON = "OptixAnglerButton"
local BIND = "CLICK " .. CAST_BUTTON .. ":LeftButton"
-- best first: item ID, fishing bonus
local LURES = {
	{ 6533, 100 }, -- Aquadynamic Fish Attractor
	{ 7307, 75 },  -- Flesh Eating Worm
	{ 6532, 75 },  -- Bright Baubles
	{ 6530, 50 },  -- Nightcrawlers
	{ 6811, 50 },  -- Aquadynamic Fish Lens
	{ 6529, 25 },  -- Shiny Bauble
}
-- shared with Optix so lures glow on its action bars
ns.LURE_IDS = {}
for _, l in ipairs(LURES) do ns.LURE_IDS[l[1]] = l[2] end

local OUTFIT_SLOTS = { 1, 8, 10, 16, 17 } -- head, feet, hands, main hand, off hand
local POLE_ICON = "Interface\\Icons\\INV_Fishingpole_02"
local FISH_ICON = "Interface\\Icons\\Trade_Fishing"
local LURE_ICON = "Interface\\Icons\\INV_Misc_Orb_03"

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------
local function CVar(name)
	local ok, v
	if C_CVar and C_CVar.GetCVar then ok, v = pcall(C_CVar.GetCVar, name) else ok, v = pcall(GetCVar, name) end
	return ok and v or nil
end

local function SetCVarSafe(name, value)
	if value == nil then return end
	if C_CVar and C_CVar.SetCVar then pcall(C_CVar.SetCVar, name, tostring(value)) else pcall(SetCVar, name, tostring(value)) end
end

local function ItemCount(id)
	local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
	local n = fn and Bool(fn, id)
	return type(n) == "number" and n or 0
end

local function ItemIcon(id)
	local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	return fn and Bool(fn, id) or nil
end

function A.FishingName()
	for _, id in ipairs(FISHING_IDS) do
		local n = ns.SpellName(id)
		if n then return n end
	end
	return "Fishing"
end

local function IsFishingSpell(spellID)
	if not spellID or IsSecret(spellID) then return false end
	for _, id in ipairs(FISHING_IDS) do if id == spellID then return true end end
	return ns.SpellName(spellID) == A.FishingName()
end

function A.PoleEquipped()
	local id = Bool(GetInventoryItemID, "player", 16)
	if not id then return false end
	local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if not fn then return false end
	local ok, _, _, _, _, _, classID, subclassID = pcall(fn, id)
	return ok and classID == 2 and subclassID == 20
end

function A.Skill()
	if C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID then
		local ok, info = pcall(C_SkillInfo.GetSkillLineInfoByID, FISHING_SKILL)
		if ok and type(info) == "table" and type(info.rank) == "number" and info.rank > 0 then
			return info.rank, type(info.modifier) == "number" and info.modifier or 0, info.maxRank
		end
	end
	if GetNumSkillLines and GetSkillLineInfo then
		local fish = A.FishingName()
		for i = 1, (Bool(GetNumSkillLines) or 0) do
			local ok, name, header, _, rank, _, mod, maxRank = pcall(GetSkillLineInfo, i)
			if ok and not header and name == fish then return rank or 0, mod or 0, maxRank end
		end
	end
end

-- seconds of lure left on the main hand, or nil
function A.LureLeft()
	if C_Item and C_Item.GetWeaponEnchantInfo then
		local ok, info = pcall(C_Item.GetWeaponEnchantInfo, 0)
		if ok and type(info) == "table" then
			local e = info[1] or info
			if e and e.hasEnchant == true and type(e.timeLeft) == "number" then return e.timeLeft / 1000 end
			if e and e.hasEnchant == false then return nil end
		end
	end
	if GetWeaponEnchantInfo then
		local ok, has, ms = pcall(GetWeaponEnchantInfo)
		if ok and has == true and type(ms) == "number" then return ms / 1000 end
	end
	return nil
end

function A.BestLure()
	for _, l in ipairs(LURES) do
		local n = ItemCount(l[1])
		if n > 0 then return l[1], n, l[2] end
	end
end

local function Fmt(sec)
	sec = max(0, floor(sec + 0.5))
	if sec >= 60 then return format("%d:%02d", floor(sec / 60), sec % 60) end
	return sec .. "s"
end

function A:Char()
	local all = ns.store.chars
	local c = all[ns.charKey]
	if not c then
		c = { outfit = {}, normal = {}, log = {}, total = 0 }
		all[ns.charKey] = c
	end
	c.outfit, c.normal, c.log = c.outfit or {}, c.normal or {}, c.log or {}
	return c
end

---------------------------------------------------------------------------
-- The fishing session: louder splash, interact key, auto-loot
-- Your own settings are saved first and put back when you stop.
---------------------------------------------------------------------------
local SAVED_CVARS = {
	"Sound_SFXVolume", "Sound_MusicVolume", "Sound_AmbienceVolume", "Sound_EnableSFX",
	"autoLootDefault", "SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc",
}

function A:StartSession()
	local cfg = ns.db.angler
	self.lastActive = GetTime()
	if self.inSession then return end
	self.inSession = true
	self.session = { caught = 0, start = GetTime() }
	-- remember the player's own values (kept in saved variables so a /reload
	-- or crash mid-session still restores them)
	local store = ns.store
	if not store.saved then
		local saved = {}
		for _, k in ipairs(SAVED_CVARS) do saved[k] = CVar(k) end
		store.saved = saved
	end
	if cfg.louder then
		SetCVarSafe("Sound_EnableSFX", 1)
		SetCVarSafe("Sound_SFXVolume", cfg.sfxVolume)
		if cfg.muteMusic then SetCVarSafe("Sound_MusicVolume", 0) end
		if cfg.muteAmbience then SetCVarSafe("Sound_AmbienceVolume", 0) end
	end
	if cfg.autoLoot then SetCVarSafe("autoLootDefault", 1) end
	if cfg.interactKey then
		SetCVarSafe("SoftTargetInteract", 3)
		SetCVarSafe("SoftTargetInteractRange", 30)
		SetCVarSafe("SoftTargetInteractArc", 2)
	end
	self:UpdatePanel()
end

function A:EndSession()
	self:RestoreSettings()
	if not self.inSession then return end
	self.inSession = false
	self:UpdatePanel()
end

function A:RestoreSettings()
	local saved = ns.store and ns.store.saved
	if not saved then return end
	for k, v in pairs(saved) do SetCVarSafe(k, v) end
	ns.store.saved = nil
end

---------------------------------------------------------------------------
-- One key: press to cast, press again to reel in
---------------------------------------------------------------------------
function A:KeyDownMode()
	local ok, v = pcall(GetCVarBool, "ActionButtonUseKeyDown")
	return ok and v
end

function A:CreateCastButtons()
	local fish = self.FishingName()
	-- the button your keybind clicks
	local b = CreateFrame("Button", CAST_BUTTON, UIParent, "SecureActionButtonTemplate")
	b:SetSize(1, 1)
	b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -50, 50)
	b:SetAlpha(0)
	b:EnableMouse(false)
	b:SetAttribute("type", "spell")
	b:SetAttribute("spell", fish)
	b:RegisterForClicks(self:KeyDownMode() and "AnyDown" or "AnyUp")
	self.castButton = b

	-- double right-click on the world casts through this one
	local m = CreateFrame("Button", "OptixAnglerMouseButton", UIParent, "SecureActionButtonTemplate")
	m:SetSize(1, 1)
	m:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -50, 50)
	m:SetAlpha(0)
	m:EnableMouse(false)
	m:SetAttribute("type", "spell")
	m:SetAttribute("spell", fish)
	m:RegisterForClicks("AnyUp", "AnyDown")
	m:SetScript("PostClick", function() A:ClearMouseOverride() end)
	self.mouseButton = m

	self.keyOwner = CreateFrame("Frame")
	self.mouseOwner = CreateFrame("Frame")
end

-- While the bobber is out, your Angler key becomes Blizzard's
-- "Interact with target" key, which clicks the bobber for you.
function A:SetReelKey(on)
	if InCombatLockdown() then
		ns:RunOOC(function() A:SetReelKey(on and A.channeling) end)
		return
	end
	ClearOverrideBindings(self.keyOwner)
	if on and ns.db.angler.interactKey then
		for _, key in ipairs({ GetBindingKey(BIND) }) do
			SetOverrideBinding(self.keyOwner, true, key, "INTERACTTARGET")
		end
	end
end

function A:ClearMouseOverride()
	if self.mouseArmed and not InCombatLockdown() then
		ClearOverrideBindings(self.mouseOwner)
	end
	self.mouseArmed = nil
end

function A:HookDoubleClick()
	if self.doubleHooked or not WorldFrame then return end
	self.doubleHooked = true
	WorldFrame:HookScript("OnMouseDown", function(_, button)
		if button ~= "RightButton" then return end
		local cfg = ns.db and ns.db.angler
		if not cfg or not cfg.enabled or not cfg.doubleClick then return end
		local now = GetTime()
		local last = A.lastRightDown
		A.lastRightDown = now
		if not last or now - last > 0.4 then return end
		A.lastRightDown = nil
		if InCombatLockdown() or A.channeling or not A.PoleEquipped() then return end
		if IsMouselooking and IsMouselooking() then return end
		SetOverrideBindingClick(A.mouseOwner, true, "BUTTON2", "OptixAnglerMouseButton")
		A.mouseArmed = true
		C_Timer.After(1, function() A:ClearMouseOverride() end)
	end)
end

function A:BoundKeyText()
	local key = GetBindingKey(BIND)
	if not key then return nil end
	return (GetBindingText and GetBindingText(key)) or key
end

function A:SetBoundKey(key)
	if InCombatLockdown() then
		ns.Print("Can't change keybinds in combat.")
		return
	end
	for _, old in ipairs({ GetBindingKey(BIND) }) do SetBinding(old) end
	if key then SetBinding(key, BIND) end
	local set = GetCurrentBindingSet and GetCurrentBindingSet()
	if set and SaveBindings then SaveBindings(set) end
	self:UpdatePanel()
end

---------------------------------------------------------------------------
-- Lure: secure "apply best lure" button, reminder, action-bar glow
---------------------------------------------------------------------------
function A:UpdateLureButton()
	local b = self.panel and self.panel.lureBtn
	if not b then return end
	local id, count = self.BestLure()
	b.lureID = id
	b.icon:SetTexture(id and ItemIcon(id) or LURE_ICON)
	b.icon:SetDesaturated(not id)
	b.count:SetText(id and count or "")
	if InCombatLockdown() then
		ns:RunOOC(function() A:UpdateLureButton() end)
		return
	end
	if id then
		b:SetAttribute("type", "macro")
		b:SetAttribute("macrotext", "/use item:" .. id .. "\n/use 16")
	else
		b:SetAttribute("type", nil)
	end
end

function A:NeedsLure()
	local cfg = ns.db.angler
	if not cfg.enabled or not cfg.lureReminder then return false end
	if not self.PoleEquipped() then return false end
	return self.LureLeft() == nil
end

function A:CheckLure()
	local need = self:NeedsLure()
	if need ~= ns.needsLure then
		ns.needsLure = need
		ns:RefreshGlows()
		if need and self.hadLure then self:Alert("Your lure wore off", true) end
	end
	self.hadLure = not need and self.PoleEquipped() and self.LureLeft() ~= nil
	if self.panel then self:UpdatePanel() end
end

---------------------------------------------------------------------------
-- Big center-screen notice
---------------------------------------------------------------------------
function A:Alert(text, sound)
	local f = self.alert
	if not f then
		f = CreateFrame("Frame", nil, UIParent)
		f:SetSize(600, 60)
		f:SetPoint("TOP", UIParent, "TOP", 0, -180)
		f:SetFrameStrata("HIGH")
		f.text = f:CreateFontString(nil, "OVERLAY")
		f.text:SetFont(ns:FontPath(), 30, "OUTLINE")
		f.text:SetPoint("CENTER")
		f.text:SetTextColor(1, 0.82, 0.25)
		local ag = f:CreateAnimationGroup()
		local hold = ag:CreateAnimation("Alpha")
		hold:SetFromAlpha(1); hold:SetToAlpha(1); hold:SetDuration(2.5); hold:SetOrder(1)
		local fade = ag:CreateAnimation("Alpha")
		fade:SetFromAlpha(1); fade:SetToAlpha(0); fade:SetDuration(0.8); fade:SetOrder(2)
		ag:SetScript("OnFinished", function() f:Hide() end)
		f.anim = ag
		self.alert = f
	end
	f.text:SetText(text)
	f:SetAlpha(1)
	f:Show()
	f.anim:Stop()
	f.anim:Play()
	if sound and ns.db.angler.alertSound then
		local kit = SOUNDKIT and (SOUNDKIT.RAID_WARNING or SOUNDKIT.ALARM_CLOCK_WARNING_3)
		if not kit or not pcall(PlaySound, kit, "Master") then pcall(PlaySoundFile, 567397, "Master") end
	end
end

---------------------------------------------------------------------------
-- Gear: one button swaps your fishing outfit on and off
---------------------------------------------------------------------------
local function FindPoleInBags()
	local getSlots = C_Container and C_Container.GetContainerNumSlots
	local getID = C_Container and C_Container.GetContainerItemID
	local getLink = C_Container and C_Container.GetContainerItemLink
	if not getSlots or not getID then return nil end
	local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	for bag = 0, 4 do
		for slot = 1, (Bool(getSlots, bag) or 0) do
			local id = Bool(getID, bag, slot)
			if id and fn then
				local ok, _, _, _, _, _, classID, subclassID = pcall(fn, id)
				if ok and classID == 2 and subclassID == 20 then
					return (getLink and Bool(getLink, bag, slot)) or id
				end
			end
		end
	end
end

local function Equipped(slot)
	return Bool(GetInventoryItemLink, "player", slot)
end

local function Equip(item, slot)
	if not item then return end
	local fn = (C_Item and C_Item.EquipItemByName) or EquipItemByName
	if fn then pcall(fn, item, slot) end
end

function A:SaveOutfit()
	local c = self:Char()
	wipe(c.outfit)
	for _, slot in ipairs(OUTFIT_SLOTS) do c.outfit[slot] = Equipped(slot) end
	if not self.PoleEquipped() then
		ns.Print("Saved, but you aren't holding a fishing pole. Equip your pole and fishing gear, then save again.")
	else
		ns.Print("Fishing outfit saved.")
	end
end

function A:SwapGear()
	if InCombatLockdown() then
		ns.Print("Can't change gear in combat.")
		return
	end
	local c = self:Char()
	if self.PoleEquipped() then
		-- back to normal gear
		local any = false
		for _, slot in ipairs(OUTFIT_SLOTS) do
			if c.normal[slot] then Equip(c.normal[slot], slot); any = true end
		end
		if not any then ns.Print("No saved normal gear to switch back to; equip it by hand once and Angler will remember it.") end
		return
	end
	-- remember what you're wearing, then put on the fishing outfit
	wipe(c.normal)
	local outfit = c.outfit
	local hasOutfit = next(outfit) ~= nil
	for _, slot in ipairs(OUTFIT_SLOTS) do
		if (hasOutfit and outfit[slot]) or (not hasOutfit and (slot == 16 or slot == 17)) then
			c.normal[slot] = Equipped(slot)
		end
	end
	if hasOutfit then
		for _, slot in ipairs(OUTFIT_SLOTS) do
			if outfit[slot] then Equip(outfit[slot], slot) end
		end
	else
		local pole = FindPoleInBags()
		if pole then Equip(pole, 16) else ns.Print("No fishing pole found in your bags.") end
	end
end

---------------------------------------------------------------------------
-- Catch log
---------------------------------------------------------------------------
function A:OnLoot()
	if not (IsFishingLoot and Bool(IsFishingLoot)) then return end
	local c = self:Char()
	local zone = (GetRealZoneText and Bool(GetRealZoneText)) or "?"
	c.log[zone] = c.log[zone] or {}
	for i = 1, (Bool(GetNumLootItems) or 0) do
		local ok, icon, name, qty = pcall(GetLootSlotInfo, i)
		if ok and name and not IsSecret(name) then
			qty = (type(qty) == "number" and not IsSecret(qty)) and qty or 1
			c.log[zone][name] = (c.log[zone][name] or 0) + qty
			c.total = (c.total or 0) + qty
			if self.session then self.session.caught = self.session.caught + qty end
			self.lastCatch = { name = name, icon = icon }
		end
	end
	self:UpdatePanel()
end

function A:ClearLog()
	local c = self:Char()
	wipe(c.log)
	c.total = 0
	self:UpdatePanel()
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------
local function IconButton(parent, name, secure)
	local b = CreateFrame("Button", name, parent, secure and "SecureActionButtonTemplate" or nil)
	b:SetSize(30, 30)
	ns:CreateShadow(b)
	local bg = b:CreateTexture(nil, "BACKGROUND", nil, -6)
	bg:SetAllPoints()
	bg:SetColorTexture(0.045, 0.047, 0.055, 0.9)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.Border = ns:CreateBorder(b)
	ns:ColorBorder(b.Border, 0, 0, 0, 1)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetPoint("TOPLEFT", 1, -1)
	hl:SetPoint("BOTTOMRIGHT", -1, 1)
	hl:SetColorTexture(1, 1, 1, 0.15)
	b.count = ns:NewText(b, 10, "RIGHT")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	b:RegisterForClicks("AnyUp")
	return b
end

local function Tip(b, title, ...)
	local lines = { ... }
	b:SetScript("OnEnter", function(s)
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		GameTooltip:SetText(type(title) == "function" and title() or title, 1, 1, 1)
		for _, l in ipairs(lines) do
			local t = type(l) == "function" and l() or l
			if t then GameTooltip:AddLine(t, 0.75, 0.78, 0.85, true) end
		end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function A:CreatePanel()
	local f = CreateFrame("Frame", "OptixAnglerPanel", UIParent)
	f.key, f.label, f.insecure = "angler", "Angler", true
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f.pointTable = function() return ns.db.angler.point end
	-- drag the panel to move it (unless locked in settings)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(s)
		if ns.db.angler.locked or InCombatLockdown() then return end
		s:StartMoving()
	end)
	f:SetScript("OnDragStop", function(s)
		s:StopMovingOrSizing()
		local p, _, rp, x, y = s:GetPoint(1)
		ns.db.angler.point = { p, rp, floor(x + 0.5), floor(y + 0.5) }
	end)
	OptixKit:SkinPanel(f, { accent = { 0.31, 0.765, 0.851 }, radius = 8, glowW = 220, glowH = 100 })

	f.title = OptixKit:Text(f, "head", 13, { 0.31, 0.765, 0.851 })
	f.title:SetPoint("TOPLEFT", 10, -8)
	f.title:SetText("Angler")
	f.skill = ns:NewText(f, 11, "RIGHT")
	f.skill:SetPoint("TOPRIGHT", -10, -9)

	-- cast bar
	f.bar = CreateFrame("StatusBar", nil, f)
	f.bar:SetPoint("TOPLEFT", 10, -28)
	f.bar:SetPoint("TOPRIGHT", -10, -28)
	f.bar:SetHeight(20)
	f.bar:SetMinMaxValues(0, 1)
	f.bar.bg = f.bar:CreateTexture(nil, "BACKGROUND")
	f.bar.bg:SetAllPoints()
	f.bar.bg:SetColorTexture(1, 1, 1, 0.05)
	f.bar.Border = ns:CreateBorder(f.bar)
	ns:ColorBorder(f.bar.Border, 0, 0, 0, 1)
	f.bar.text = ns:NewText(f.bar, 12, "LEFT")
	f.bar.text:SetPoint("LEFT", 6, 0)
	f.bar.time = ns:NewText(f.bar, 13, "RIGHT")
	f.bar.time:SetPoint("RIGHT", -6, 0)

	f.lure = ns:NewText(f, 11, "LEFT")
	f.lure:SetPoint("TOPLEFT", f.bar, "BOTTOMLEFT", 0, -7)
	f.catch = ns:NewText(f, 11, "LEFT")
	f.catch:SetPoint("TOPLEFT", f.lure, "BOTTOMLEFT", 0, -4)
	f.catch:SetPoint("RIGHT", f, "RIGHT", -112, 0)
	f.catch:SetWordWrap(false)

	-- buttons: cast, lure, gear
	local cast = IconButton(f, "OptixAnglerCastButton", true)
	cast:SetAttribute("type", "spell")
	cast:SetAttribute("spell", self.FishingName())
	cast.icon:SetTexture(FISH_ICON)
	Tip(cast, "Cast", function()
		local k = A:BoundKeyText()
		return k and ("Your Angler key: |cffffffff" .. k .. "|r. Press it to cast, then press it again to reel in.")
			or "Set an Angler key in /angler for one-key fishing."
	end, "Or double right-click anywhere with your pole equipped.")
	local lure = IconButton(f, "OptixAnglerLureButton", true)
	Tip(lure, "Apply lure", function()
		local id, n, bonus = A.BestLure()
		if not id then return "You have no lures in your bags." end
		local name = (C_Item and C_Item.GetItemNameByID and Bool(C_Item.GetItemNameByID, id)) or ("item " .. id)
		return format("Uses %s (+%d fishing, %d left) on your pole.", tostring(name), bonus, n)
	end)
	local gear = IconButton(f, "OptixAnglerGearButton", false)
	gear.icon:SetTexture(POLE_ICON)
	gear:SetScript("OnClick", function() A:SwapGear() end)
	Tip(gear, function() return A.PoleEquipped() and "Put normal gear back on" or "Equip fishing gear" end,
		"Swaps between your fishing outfit and what you were wearing.",
		"Save your outfit in /angler.")
	gear:SetPoint("BOTTOMRIGHT", -10, 9)
	lure:SetPoint("RIGHT", gear, "LEFT", -5, 0)
	cast:SetPoint("RIGHT", lure, "LEFT", -5, 0)
	f.castBtn, f.lureBtn, f.gearBtn = cast, lure, gear

	f:SetScript("OnEnter", function(s)
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		local zone = (GetRealZoneText and Bool(GetRealZoneText)) or "?"
		local base, bonus, mx = A.Skill()
		if base then
			GameTooltip:SetText("Fishing skill", 1, 1, 1)
			GameTooltip:AddDoubleLine("Base skill", format("%d / %d", base, mx or 0), 0.75, 0.78, 0.85, 1, 1, 1)
			local left = A.LureLeft()
			GameTooltip:AddDoubleLine(left and "Bonus (lure and gear)" or "Bonus (gear)", format("%+d", bonus or 0), 0.75, 0.78, 0.85, 0.5, 0.88, 0.54)
			GameTooltip:AddDoubleLine("Effective skill", base + (bonus or 0), 0.75, 0.78, 0.85, 1, 0.82, 0.25)
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Catches in " .. zone, 1, 1, 1)
		else
			GameTooltip:SetText("Catches in " .. zone, 1, 1, 1)
		end
		local log = A:Char().log[zone]
		local list = {}
		if log then for name, n in pairs(log) do list[#list + 1] = { name, n } end end
		table.sort(list, function(x, y) return x[2] > y[2] end)
		if #list == 0 then GameTooltip:AddLine("Nothing yet.", 0.7, 0.7, 0.7) end
		for i = 1, min(12, #list) do GameTooltip:AddDoubleLine(list[i][1], list[i][2], 0.85, 0.87, 0.92, 1, 1, 1) end
		GameTooltip:AddLine(" ")
		GameTooltip:AddDoubleLine("All-time catches", A:Char().total or 0, 0.6, 0.65, 0.75, 1, 1, 1)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f:SetScript("OnUpdate", ns.SafeUpdate("Angler", function(s, el)
		s.acc = (s.acc or 0) + el
		if s.acc < 0.05 then return end
		s.acc = 0
		A:UpdateBar()
	end))
	self.panel = f
	return f
end

function A:LayoutPanel()
	local f = self.panel
	if not f then return end
	local cfg = ns.db.angler
	local tex = ns:TexturePath()
	f:SetScale(cfg.scale)
	f:SetSize(cfg.width, 104)
	ns:PlaceBar(f)
	if f.Border then ns:ColorBorder(f.Border, ns:BorderColor()) end
	f.bar:SetStatusBarTexture(tex)
	if not InCombatLockdown() then
		f.castBtn:SetAttribute("spell", self.FishingName())
		self.castButton:SetAttribute("spell", self.FishingName())
		self.mouseButton:SetAttribute("spell", self.FishingName())
		self.castButton:RegisterForClicks(self:KeyDownMode() and "AnyDown" or "AnyUp")
	end
	self:UpdateLureButton()
	self:UpdatePanel()
end

function A:ShouldShow()
	local cfg = ns.db.angler
	if not cfg.enabled or cfg.panel == "HIDDEN" then return ns.unlocked and cfg.enabled end
	if cfg.panel == "ALWAYS" or ns.unlocked then return true end
	return self.inSession or self.PoleEquipped()
end

function A:UpdatePanel()
	local f = self.panel
	if not f or not ns.db then return end
	-- (the panel holds a secure cast button, so the game won't let it be shown or hidden in
	-- combat: it keeps its state until combat ends)
	local want = self:ShouldShow() and true or false
	if want ~= (f:IsShown() and true or false) and not InCombatLockdown() then f:SetShown(want) end
	if not f:IsShown() then return end
	local base, bonus, mx = self.Skill()
	if base then
		-- base skill in white, bonus from lure and gear in green
		f.skill:SetText(format("Fishing |cffffffff%d|r", base)
			.. ((bonus and bonus ~= 0) and format(" |cff7fe08a%+d|r", bonus) or "")
			.. format(" / %d", mx or 0))
	else
		f.skill:SetText("")
	end
	-- lure line
	local left = self.LureLeft()
	if not self.PoleEquipped() then
		f.lure:SetText("|cff8a93a6No fishing pole equipped|r")
	elseif left then
		f.lure:SetText("Lure: |cff7fe08a" .. Fmt(left) .. " left|r")
	elseif ns.db.angler.lureReminder then
		f.lure:SetText("|cffff6a4dNo lure on your pole|r")
	else
		f.lure:SetText("No lure")
	end
	local c = self:Char()
	local s = self.session
	local last = self.lastCatch and ("|T" .. tostring(self.lastCatch.icon or FISH_ICON) .. ":0|t " .. self.lastCatch.name) or "nothing yet"
	f.catch:SetText(format("Caught %d  |cff8a93a6%s|r", s and s.caught or 0, last))
	f.gearBtn.icon:SetDesaturated(false)
	self:UpdateBar()
end

function A:UpdateBar()
	local f = self.panel
	if not f or not f:IsShown() then return end
	local bar = f.bar
	if self.channeling and self.castEnd then
		local now = GetTime()
		local total = max(0.1, self.castEnd - self.castStart)
		local remain = max(0, self.castEnd - now)
		bar:SetValue(remain / total)
		bar:SetStatusBarColor(0.36, 0.67, 1.0)
		bar.text:SetText("Listen for the splash")
		bar.time:SetText(format("%.0f", remain))
	else
		bar:SetValue(0)
		bar:SetStatusBarColor(0.36, 0.67, 1.0)
		local k = self:BoundKeyText()
		bar.text:SetText(k and ("Press |cffffffff" .. k .. "|r to cast") or "Ready")
		bar.time:SetText("")
	end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
function A:OnChannelStart(spellID)
	if not IsFishingSpell(spellID) then return end
	self.channeling = true
	local ok, _, _, _, startMS, endMS = pcall(UnitChannelInfo, "player")
	if ok and type(startMS) == "number" and type(endMS) == "number" and not IsSecret(startMS)
		and not IsSecret(endMS) and endMS > startMS then
		self.castStart, self.castEnd = startMS / 1000, endMS / 1000
	else
		self.castStart, self.castEnd = GetTime(), GetTime() + 20
	end
	self:StartSession()
	self:SetReelKey(true)
	self:UpdatePanel()
end

function A:OnChannelStop(spellID)
	if not self.channeling then return end
	if spellID and not IsSecret(spellID) and not IsFishingSpell(spellID) then return end
	self.channeling = false
	self.lastActive = GetTime()
	self:SetReelKey(false)
	self:UpdatePanel()
end

-- the session ends after a quiet spell, or when the pole comes off
function A:Tick()
	if not self.inSession or self.channeling then return end
	local timeout = ns.db.angler.sessionTimeout or 45
	if not self.PoleEquipped() or (self.lastActive and GetTime() - self.lastActive > timeout) then
		self:EndSession()
	end
end

function A:Init()
	if self.ready or not ns.db then return end
	self.ready = true
	-- a session cut short by a /reload or crash: put settings back now
	self:RestoreSettings()
	self:CreateCastButtons()
	self:CreatePanel()
	self:HookDoubleClick()
	local E = CreateFrame("Frame")
	for _, ev in ipairs({ "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "LOOT_OPENED",
		"UNIT_INVENTORY_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED",
		"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT" }) do
		pcall(E.RegisterEvent, E, ev)
	end
	E:SetScript("OnEvent", function(_, event, a1, a2, a3)
		if event == "UNIT_SPELLCAST_CHANNEL_START" then
			if a1 == "player" then A:OnChannelStart(a3) end
		elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
			if a1 == "player" then A:OnChannelStop(a3) end
		elseif event == "LOOT_OPENED" then
			A:OnLoot()
		elseif event == "PLAYER_REGEN_DISABLED" then
			A:EndSession()
		elseif event == "PLAYER_LOGOUT" then
			A:RestoreSettings()
		elseif event == "BAG_UPDATE_DELAYED" then
			A:UpdateLureButton()
			A:CheckLure()
		elseif event == "UPDATE_BINDINGS" then
			A:UpdatePanel()
		else
			A:CheckLure()
			A:UpdatePanel()
		end
	end)
	C_Timer.NewTicker(1, function()
		A:Tick()
		A:CheckLure()
	end)
	self:LayoutPanel()
end
