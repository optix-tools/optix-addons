-- Optix Bars: micro menu and bag bar
-- Each Optix button "adopts" the real Blizzard button: the Blizzard button is laid
-- over the Optix one, fully transparent, so your click lands on Blizzard's own
-- button and runs Blizzard's own code (no forwarding that can be blocked, no
-- taint). Rule that keeps it taint-free: a Blizzard button is only moved when its
-- visibility stays the same, so its OnShow/OnHide scripts never run from addon code.
local ADDON, root = ...
root.Bars = root.Bars or {}
local ns = root.Bars
local IsSecret, Bool = ns.IsSecret, ns.Bool

-- Optix icon and label for each Blizzard micro button (look only; which buttons
-- appear, and in what order, comes from the game itself at runtime)
ns.microIcons = {
	CharacterMicroButton = { "PORTRAIT", "Character" },
	ProfessionMicroButton = { "Interface\\Icons\\Trade_BlackSmithing", "Professions" },
	SpellbookMicroButton = { "Interface\\Icons\\INV_Misc_Book_09", "Spellbook" },
	TalentMicroButton = { "Interface\\Icons\\Ability_Marksmanship", "Talents" },
	PlayerSpellsMicroButton = { "Interface\\Icons\\INV_Misc_Book_09", "Spellbook & Talents" },
	LegacyMicroButton = { "Interface\\Icons\\Achievement_General", "Legacy" },
	AchievementMicroButton = { "Interface\\Icons\\Achievement_General", "Achievements" },
	QuestLogMicroButton = { "Interface\\Icons\\INV_Misc_Note_06", "Quest Log" },
	HousingMicroButton = { "Interface\\Icons\\INV_Misc_Key_14", "Housing" },
	GuildMicroButton = { "Interface\\Icons\\INV_Shirt_GuildTabard_01", "Guild & Communities" },
	LFDMicroButton = { "Interface\\Icons\\INV_Misc_GroupNeedMore", "Group Finder" },
	CollectionsMicroButton = { "Interface\\Icons\\Ability_Mount_RidingHorse", "Collections" },
	EJMicroButton = { "Interface\\Icons\\INV_Misc_Head_Dragon_01", "Adventure Guide" },
	StoreMicroButton = { "Interface\\Icons\\INV_Misc_Coin_01", "Shop" },
	MainMenuMicroButton = { "Interface\\Icons\\INV_Misc_Gear_01", "Game Menu" },
	HelpMicroButton = { "Interface\\Icons\\INV_Misc_QuestionMark", "Help" },
}
-- used only if the game's own list is unavailable
local FALLBACK_ORDER = { "CharacterMicroButton", "ProfessionMicroButton", "SpellbookMicroButton", "TalentMicroButton",
	"PlayerSpellsMicroButton", "LegacyMicroButton", "AchievementMicroButton", "QuestLogMicroButton", "GuildMicroButton",
	"LFDMicroButton", "CollectionsMicroButton", "HelpMicroButton", "StoreMicroButton", "MainMenuMicroButton" }

-- The buttons Forever's own micro menu would show: Blizzard's list, filtered by
-- the same game rules Blizzard checks (e.g. Housing and Adventure Guide are off).
function ns:BlizzardMicroList()
	local ok, infos = pcall(function()
		return MicroMenu and MicroMenu.GenerateButtonInfos and MicroMenu:GenerateButtonInfos()
	end)
	if not ok or type(infos) ~= "table" or #infos == 0 then return nil end
	local list = {}
	for _, info in ipairs(infos) do
		local add = info.button ~= nil
		if add and info.gameRule and C_GameRules and C_GameRules.IsGameRuleActive then
			local okR, active = pcall(C_GameRules.IsGameRuleActive, info.gameRule)
			if okR and active and not IsSecret(active) then add = false end
		end
		if add and info.callback then
			local okC, disabled = pcall(info.callback)
			if okC and disabled and not IsSecret(disabled) then add = false end
		end
		if add then list[#list + 1] = info.button end
	end
	return list
end

-- Blizzard button name, container (bag) ID, label; nil container = keyring
ns.bagDefs = {
	{ "MainMenuBarBackpackButton", 0, "Backpack" },
	{ "CharacterBag0Slot", 1, "Bag 1" },
	{ "CharacterBag1Slot", 2, "Bag 2" },
	{ "CharacterBag2Slot", 3, "Bag 3" },
	{ "CharacterBag3Slot", 4, "Bag 4" },
	{ "CharacterReagentBag0Slot", 5, "Reagent Bag" },
	{ "KeyRingButton", nil, "Keyring" },
}

local EMPTY_BAG = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
local BACKPACK_ICON = "Interface\\Buttons\\Button-Backpack-Up"
local KEYRING_ICON = "Interface\\Icons\\INV_Misc_Key_03"

local function InvSlot(bagID)
	if not bagID or bagID == 0 then return nil end
	local fn = C_Container and C_Container.ContainerIDToInventoryID or ContainerIDToInventoryID
	return fn and Bool(fn, bagID)
end

-- Is the Blizzard button one the game currently wants shown?
function ns:DelegateShown(b)
	local d = b.delegate
	if not d then return false end
	local ok, shown = pcall(d.IsShown, d)
	return ok and shown and true or false
end

---------------------------------------------------------------------------
-- Creation
---------------------------------------------------------------------------
-- Each Optix button hands its click to the game's own button through the game's secure click
-- (a "click" action): the game's button runs its own code, untouched. The game's buttons stay
-- where the game keeps them (hidden); Optix never moves or re-parents them. (It used to lay
-- them over its own buttons, and a game button sitting on an Optix-made parent made the game's
-- own code read Optix's frame: windows opened that way carried Optix's mark, which later blocked
-- the Escape menu and flooded errors from the character window's bars in combat.)
local function ForwardButton(bar, i, kind, delegate)
	local b = CreateFrame("Button", bar:GetName() .. "Button" .. i, bar, "SecureActionButtonTemplate")
	b.kind, b.optixBar, b.delegate = kind, bar, delegate
	-- both down and up: the game acts on whichever one its "act on key down" setting picks
	-- (on by default), and a button that only hears "up" then does nothing
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("type", "click")
	b:SetAttribute("clickbutton", delegate)
	b:EnableMouse(true)
	ns:StyleButtonBase(b)
	b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b:HookScript("OnEnter", function(s)
		s.Hover:Show()
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		GameTooltip:SetText(s.label or "", 1, 1, 1)
		GameTooltip:Show()
	end)
	b:HookScript("OnLeave", function(s) s.Hover:Hide(); GameTooltip:Hide() end)
	b:HookScript("OnMouseDown", function(s) s.Pushed:Show() end)
	b:HookScript("OnMouseUp", function(s) s.Pushed:Hide() end)
	if kind == "bag" then
		-- drop a bag on a bag slot to put it on (the game's own call, which addons may use)
		b:SetScript("OnReceiveDrag", function(s)
			if InCombatLockdown() or not s.bagID or s.bagID == 0 then return end
			local f = (C_Container and C_Container.ContainerIDToInventoryID) or ContainerIDToInventoryID
			local ok, inv = pcall(f, s.bagID)
			if ok and inv and PutItemInBag then PutItemInBag(inv) end
		end)
	end
	return b
end

function ns:CreateMicroButtons(bar)
	local delegates = self:BlizzardMicroList()
	if not delegates then
		delegates = {}
		for _, name in ipairs(FALLBACK_ORDER) do
			if _G[name] then delegates[#delegates + 1] = _G[name] end
		end
	end
	for i, delegate in ipairs(delegates) do
		local name = delegate.GetName and delegate:GetName() or ""
		local look = self.microIcons[name] or { "Interface\\Icons\\INV_Misc_QuestionMark", name }
		local b = ForwardButton(bar, i, "micro", delegate)
		b.optixIcon, b.label = look[1], look[2]
		bar.buttons[i] = b
		-- relayout if Blizzard shows/hides/enables one
		for _, m in ipairs({ "Show", "Hide", "SetShown", "Enable", "Disable" }) do
			if delegate[m] then
				hooksecurefunc(delegate, m, function() ns:QueueMicroLayout() end)
			end
		end
	end
end

function ns:CreateBagButtons(bar)
	local i = 0
	for _, d in ipairs(self.bagDefs) do
		local delegate = _G[d[1]]
		if delegate then
			i = i + 1
			local b = ForwardButton(bar, i, "bag", delegate)
			b.bagID, b.label, b.isKeyring = d[2], d[3], d[2] == nil
			bar.buttons[i] = b
			for _, m in ipairs({ "Show", "Hide", "SetShown" }) do
				if delegate[m] then hooksecurefunc(delegate, m, function() ns:QueueMicroLayout() end) end
			end
		end
	end
end

function ns:WatchBlizzardLayout()
	if MainMenuBarBagManager and MainMenuBarBagManager.OnExpandBarChanged then
		hooksecurefunc(MainMenuBarBagManager, "OnExpandBarChanged", function()
			ns:EnforceConcealed()
			ns:QueueMicroLayout()
		end)
	end
	for _, d in ipairs(self.bagDefs) do
		local f = _G[d[1]]
		if f and f.SetBarExpanded then
			hooksecurefunc(f, "SetBarExpanded", function() ns:EnforceConcealed() end)
		end
	end
	for _, holder in ipairs({ MicroMenu, BagsBar }) do
		if holder and holder.Layout then
			hooksecurefunc(holder, "Layout", function() ns:QueueMicroLayout() end)
		end
		if holder and holder.AddButton then
			hooksecurefunc(holder, "AddButton", function() ns:QueueMicroLayout() end)
		end
	end
end

function ns:QueueMicroLayout()
	if self.microQueued or not self.spawned then return end
	self.microQueued = true
	C_Timer.After(0.1, function()
		ns:RunOOC(function()
			ns.microQueued = nil
			if ns.bars.micro then ns:LayoutBar(ns.bars.micro) end
			if ns.bars.bags then ns:LayoutBar(ns.bars.bags) end
		end)
	end)
end

---------------------------------------------------------------------------
-- Which buttons a bar shows (layout uses this list, in order)
---------------------------------------------------------------------------
function ns:ForwardVisible(bar)
	local cfg = self.db.bars[bar.key]
	local out = {}
	for _, b in ipairs(bar.buttons) do
		local show = self:DelegateShown(b) or self.unlocked
		if b.kind == "bag" then
			if b.bagID ~= 0 and not b.isKeyring and not cfg.bagSlots then show = false end
			if b.isKeyring and not cfg.keyring then show = false end
			if b.bagID == 5 and not self:DelegateShown(b) then show = false end
		end
		if show then out[#out + 1] = b end
	end
	return out
end

---------------------------------------------------------------------------
-- Adoption
---------------------------------------------------------------------------
local function Visible(f)
	local ok, v = pcall(f.IsVisible, f)
	return ok and v and true or false
end

function ns:Adopt(b)
	do return true end   -- (no longer: see ForwardButton)
	local d = b.delegate
	if not d or InCombatLockdown() then return false end
	if d:GetParent() == b then
		-- already ours: Blizzard's BagsBar/MicroMenu Layout re-anchors its buttons,
		-- so pin it back onto our button every pass
		pcall(function()
			d:ClearAllPoints()
			d:SetAllPoints(b)
			d:SetFrameStrata(b:GetFrameStrata())
			d:SetFrameLevel(b:GetFrameLevel() + 8)
			d:EnableMouse(true)
		end)
		ns.KeepTransparent(d)
		return true
	end
	-- visibility before (in Blizzard's concealed bar) and after (on our button)
	local ok, shown = pcall(d.IsShown, d)
	local before = Visible(d)
	local after = (ok and shown) and Visible(b) or false
	if before ~= after then
		b.adoptPending = true   -- try again once both sides match
		return false
	end
	local adopted = pcall(function()
		d:SetParent(b)
		d:ClearAllPoints()
		d:SetAllPoints(b)
		d:SetFrameStrata(b:GetFrameStrata())
		d:SetFrameLevel(b:GetFrameLevel() + 8)
		d:SetHitRectInsets(0, 0, 0, 0)
		d:EnableMouse(true)
		ns.KeepTransparent(d)
	end)
	b.adoptPending = not adopted
	return adopted
end

-- Hands a Blizzard button back (when you hide that slot in settings).
function ns:Release(b)
	do return end   -- (no longer: see ForwardButton)
	local d = b.delegate
	if not d or d:GetParent() ~= b or InCombatLockdown() then return end
	local parent = b.origParent or UIParent
	local ok, shown = pcall(d.IsShown, d)
	local before = Visible(d)
	local after = (ok and shown) and Visible(parent) or false
	if before ~= after then return end
	pcall(function()
		d:EnableMouse(false)
		d:SetParent(parent)
		-- give it a place of its own back there: left pinned to our (now hidden) button, it
		-- can come back with no position at all, and the game's micro menu compares button
		-- positions as windows open. A button with none made that code error partway through
		-- opening a window (MicroMenuContainer.lua:137), which left tabs like Currency empty.
		d:ClearAllPoints()
		d:SetPoint("CENTER", parent, "CENTER", 0, 0)
	end)
end

function ns:SyncAdoption(bar, placed)
	do return end   -- (the game's buttons are no longer moved, so there's nothing to hand back)
	if bar.def.kind ~= "micro" and bar.def.kind ~= "bags" then return end
	for _, b in ipairs(bar.buttons) do
		if not placed[b] then self:Release(b) end
		-- a game button left in its own bar with no position at all (one it never lays out
		-- because it's hidden, like Help on Forever): once Optix has taken the others, it's
		-- the only button the game's micro menu finds there, and it compares that button's
		-- position as windows open. With none, its code errored partway through opening a
		-- window (MicroMenuContainer.lua:137), leaving tabs like Currency empty.
		local d = b.delegate
		if d and d:GetParent() ~= b then
			pcall(function()
				if not d:GetPoint() then d:SetPoint("CENTER", d:GetParent() or UIParent, "CENTER", 0, 0) end
			end)
		end
	end
	-- (and any other button of the game's micro menu Optix doesn't carry)
	if bar.def.kind == "micro" and MicroMenu and MicroMenu.GetChildren then
		pcall(function()
			for _, c in ipairs({ MicroMenu:GetChildren() }) do
				if c.layoutIndex and not c:GetPoint() then c:SetPoint("CENTER", MicroMenu, "CENTER", 0, 0) end
			end
		end)
	end
end

function ns:AdoptPlaced(bar, list)
	if bar.def.kind ~= "micro" and bar.def.kind ~= "bags" then return end
	local pending = false
	for _, b in ipairs(list) do
		if not self:Adopt(b) then pending = true end
	end
	if pending then
		C_Timer.After(1, function() ns:RunOOC(function() ns:AdoptPlaced(bar, list) end) end)
	end
end

---------------------------------------------------------------------------
-- Updates
---------------------------------------------------------------------------
function ns:BagSpace()
	local free, total = 0, 0
	local getFree = C_Container and C_Container.GetContainerNumFreeSlots or GetContainerNumFreeSlots
	local getSlots = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
	for bag = 0, 4 do
		local f = getFree and Bool(getFree, bag)
		local t = getSlots and Bool(getSlots, bag)
		if type(f) == "number" then free = free + f end
		if type(t) == "number" then total = total + t end
	end
	return free, total
end

function ns:UpdateMicroButton(b)
	local cfg = self.db.bars.micro
	if cfg.iconStyle == "BLIZZARD" then
		local ok, atlas = pcall(function() return b.delegate:GetNormalTexture():GetAtlas() end)
		if ok and atlas and not IsSecret(atlas) then
			b.Icon:SetAtlas(atlas)
			b.Icon:SetTexCoord(0, 1, 0, 1)
		else
			b.Icon:SetTexture(b.optixIcon ~= "PORTRAIT" and b.optixIcon or "Interface\\Icons\\INV_Misc_QuestionMark")
		end
	elseif b.optixIcon == "PORTRAIT" then
		SetPortraitTexture(b.Icon, "player")
		b.Icon:SetTexCoord(0.12, 0.88, 0.12, 0.88)
	else
		b.Icon:SetTexture(b.optixIcon)
		b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
	b.Icon:Show()
	local ok, enabled = pcall(b.delegate.IsEnabled, b.delegate)
	b.Icon:SetDesaturated(ok and not enabled)
	b.Icon:SetVertexColor(1, 1, 1, (ok and not enabled) and 0.5 or 1)
	b.hasAction = true
	b:SetAlpha(1)
end

function ns:UpdateBagButton(b)
	local cfg = self.db.bars.bags
	local bc = self.db.global.borderColor
	local tex
	if b.isKeyring then
		tex = KEYRING_ICON
	elseif b.bagID == 0 then
		tex = BACKPACK_ICON
	else
		local inv = InvSlot(b.bagID)
		tex = inv and Bool(GetInventoryItemTexture, "player", inv) or EMPTY_BAG
		local q = inv and Bool(GetInventoryItemQuality, "player", inv)
		if q and q > 1 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
			local c = ITEM_QUALITY_COLORS[q]
			self:ColorBorder(b.Border, c.r, c.g, c.b, 1)
		else
			self:ColorBorder(b.Border, bc.r, bc.g, bc.b, bc.a)
		end
	end
	b.Icon:SetTexture(tex)
	b.Icon:Show()
	if b.bagID == 0 and cfg.freeSlots then
		local free = self:BagSpace()
		b.Count:SetText(free)
	else
		b.Count:SetText("")
	end
	b.hasAction = true
	b:SetAlpha(1)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
-- Watchdog: after loading screens, death, release, and resurrection, make sure
-- Blizzard's bars and bag buttons are still hidden and ours still hold theirs.
-- Every Blizzard frame that belongs to the bag bar / micro menu. Optix draws its
-- own buttons, so these stay at alpha 0 whether or not they're adopted.
function ns:BlizzardBarFrames()
	local list = {}
	local db = self.db
	if not db then return list end
	local hb = db.global.hideBlizzard
	local function add(f) if f then list[#list + 1] = f end end
	if hb.bags then add(BagsBar); add(BagSlotCluster); add(BagBarExpandToggle) end
	if hb.bags or db.bars.bags.enabled then
		for _, d in ipairs(self.bagDefs) do add(_G[d[1]]) end
	end
	if hb.micro then add(MicroMenuContainer); add(MicroMenu) end
	if hb.micro or db.bars.micro.enabled then
		local bar = self.bars and self.bars.micro
		if bar then for _, b in ipairs(bar.buttons) do add(b.delegate) end end
	end
	return list
end

local function EffectiveAlpha(f)
	local ok, a = pcall(f.GetEffectiveAlpha, f)
	if ok and type(a) == "number" then return a end
	return 0
end

-- Re-zero alpha on everything above (alpha changes run no Blizzard code).
-- Returns the frames that were actually showing.
-- Optix draws its own bag buttons, so none of a Blizzard bag button's art is
-- ever needed: zero every texture and child frame inside it too. That way the
-- slot frames stay invisible even if something brings the button's own
-- alpha back, or a texture ignores its parent's alpha.
local function ConcealParts(f, depth, leaked)
	if depth > 4 or not f then return end
	if f.GetRegions then
		for _, r in ipairs({ f:GetRegions() }) do
			if r.SetAlpha then
				local okI, ign = pcall(function() return r.IsIgnoringParentAlpha and r:IsIgnoringParentAlpha() end)
				if okI and ign == true then
					pcall(r.SetIgnoreParentAlpha, r, false)
					if leaked then leaked[#leaked + 1] = f end
				end
				ns.KeepTransparent(r)
			end
		end
	end
	if f.GetChildren then
		for _, c in ipairs({ f:GetChildren() }) do
			ns.KeepTransparent(c)
			ConcealParts(c, depth + 1, leaked)
		end
	end
end

function ns:IsBagDelegate(f)
	for _, d in ipairs(self.bagDefs) do
		if _G[d[1]] == f then return true end
	end
	return false
end

function ns:EnforceConcealed()
	local leaked = {}
	for _, f in ipairs(self:BlizzardBarFrames()) do
		local okV, vis = pcall(f.IsVisible, f)
		if okV and vis and EffectiveAlpha(f) > 0.01 then leaked[#leaked + 1] = f end
		ns.KeepTransparent(f)
		if self:IsBagDelegate(f) or f == BagsBar or f == BagSlotCluster then
			ConcealParts(f, 0, leaked)
		end
	end
	return leaked
end

-- Says once per session which Blizzard frame slipped through, so a screenshot
-- of chat pins it down.
function ns:ReportLeaks(leaked, when)
	if #leaked == 0 or self.leakReported then return end
	self.leakReported = true
	local names, seen = {}, {}
	for _, f in ipairs(leaked) do
		if not seen[f] then
			seen[f] = true
			local ok, n = pcall(f.GetName, f)
			names[#names + 1] = (ok and n) or tostring(f)
		end
	end
	ns.Print("re-hid Blizzard frames that came back (" .. when .. "): " .. table.concat(names, ", "))
end

-- Catch Blizzard re-showing any of them the instant it happens.
function ns:WatchConcealed()
	self.watchedShow = self.watchedShow or {}
	for _, f in ipairs(self:BlizzardBarFrames()) do
		if not self.watchedShow[f] and f.HookScript then
			self.watchedShow[f] = true
			pcall(f.HookScript, f, "OnShow", function(s) pcall(s.SetAlpha, s, 0) end)
		end
	end
end

function ns:Reassert()
	self:EnforceConcealed()
	if InCombatLockdown() then
		self:RunOOC(function() ns:Reassert() end)
		return
	end
	pcall(self.HideBlizzard, self)
	self:WatchConcealed()
	self:QueueMicroLayout()
end

-- For 30 seconds after any loading screen or resurrection, keep checking.
-- If something did come back, name it in chat (once per session).
function ns:GuardAfterLoad()
	self.guardTicks = 0
	if self.guardTicker then return end
	self.guardTicker = C_Timer.NewTicker(1, function()
		ns.guardTicks = ns.guardTicks + 1
		ns:ReportLeaks(ns:EnforceConcealed(), "after loading")
		if ns.guardTicks >= 30 and ns.guardTicker then
			ns.guardTicker:Cancel()
			ns.guardTicker = nil
		end
	end)
end

-- /optix debug bags: every visible bag-related frame that isn't Optix's.
function ns:DebugBags()
	ns.Print("visible Blizzard bag frames:")
	local found = 0
	local f = EnumerateFrames and EnumerateFrames()
	while f do
		local okN, name = pcall(f.GetName, f)
		if okN and type(name) == "string" and (name:find("Bag") or name:find("KeyRing") or name:find("Backpack"))
			and not name:find("^OptixBars_") then
			local okV, vis = pcall(f.IsVisible, f)
			local okA, alpha = pcall(f.GetEffectiveAlpha, f)
			if okV and vis and okA and type(alpha) == "number" and alpha > 0.01 then
				local chain, p = {}, f:GetParent()
				while p and #chain < 4 do
					local pn = p.GetName and p:GetName() or "?"
					local pa = p.GetAlpha and p:GetAlpha() or 1
					chain[#chain + 1] = string.format("%s(%.2f)", tostring(pn), type(pa) == "number" and pa or -1)
					p = p:GetParent()
				end
				local own = f.GetAlpha and f:GetAlpha() or -1
				print(string.format("  %s  eff=%.2f own=%.2f  in %s", name, alpha,
					type(own) == "number" and own or -1, table.concat(chain, " < ")))
				found = found + 1
			end
		end
		f = EnumerateFrames(f)
	end
	if found == 0 then print("  none (all hidden)") end
end

function ns:RegisterMicroEvents()
	self:WatchBlizzardLayout()
	local W = CreateFrame("Frame")
	for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
		"ZONE_CHANGED_NEW_AREA", "EDIT_MODE_LAYOUTS_UPDATED" }) do
		pcall(W.RegisterEvent, W, ev)
	end
	-- Picking up an item makes Blizzard expand its bag bar so you can drop
	-- into a bag slot; hide that again at once and re-pin our adopted slots.
	local C = CreateFrame("Frame")
	pcall(C.RegisterEvent, C, "CURSOR_CHANGED")
	C:SetScript("OnEvent", function()
		ns:ReportLeaks(ns:EnforceConcealed(), "item picked up")
		C_Timer.After(0, function() ns:ReportLeaks(ns:EnforceConcealed(), "item picked up") end)
		ns:QueueMicroLayout()
	end)
	W:SetScript("OnEvent", function(_, event)
		ns:EnforceConcealed()
		C_Timer.After(0.5, function() ns:Reassert() end)
		if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
			ns:GuardAfterLoad()
		end
	end)
	self:WatchConcealed()
	local E = CreateFrame("Frame")
	for _, ev in ipairs({ "UNIT_PORTRAIT_UPDATE", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED",
		"UNIT_INVENTORY_CHANGED", "PLAYER_LEVEL_UP", "UPDATE_BINDINGS" }) do
		pcall(E.RegisterEvent, E, ev)
	end
	E:SetScript("OnEvent", function(_, event, unit)
		if event == "UNIT_PORTRAIT_UPDATE" and unit ~= "player" then return end
		for _, key in ipairs({ "micro", "bags" }) do
			local bar = ns.bars[key]
			if bar and ns.db.bars[key].enabled then
				for _, b in ipairs(bar.buttons) do ns:UpdateButton(b) end
			end
		end
	end)
end
