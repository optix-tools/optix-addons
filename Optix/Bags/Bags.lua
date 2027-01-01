-- Optix Bags: every bag in one Optix window, the bank in a second one beside it.
-- Items are grouped by type (Equipment, Consumables, Trade goods, Quest, Other, Junk), with a
-- search box that dims what doesn't match, a Clean up button (the game's own sort), and a row of
-- your bags at the foot: point at a bag and the items in it light up. Every character's bags and
-- bank are remembered, so you can look through an alt's from anywhere.
--
-- The game's own bag and bank windows still open and close as always (the B key, a vendor, the
-- mailbox, the banker): they're just kept out of sight, and the Optix windows follow them. The item
-- buttons are the game's own container buttons, so using, moving, and selling items work as usual.
local ADDON, root = ...
local K = OptixKit
local C = K.C
local B = {}
root.Bags = B

local A = C.blue
local floor, max, min = math.floor, math.max, math.min
local CC = C_Container or {}
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

---------------------------------------------------------------------------
-- The game's containers
---------------------------------------------------------------------------
local BI = Enum and Enum.BagIndex or {}
local BACKPACK = BI.Backpack or BACKPACK_CONTAINER or 0
local NBAGS = NUM_BAG_SLOTS or 4
-- the reagent bag slot (after the four bags) is yours, not the bank's: the bank's bags come after it
local NREAG = NUM_REAGENTBAG_SLOTS or (BI.ReagentBag and 1 or 0)
local LASTBAG = BI.ReagentBag or (BACKPACK + NBAGS + NREAG)
-- the keyring (WoW Forever keeps it): yours, with your bags, as its own section
local KEYRING = BI.Keyring
-- the bank: WoW Forever's bank is made of bank tabs (the first is the bank's own slots, the rest
-- the ones you buy). The older games had one bank container plus bank bags.
local TABS = BI.CharacterBankTab_1 ~= nil
local BANK = TABS and BI.CharacterBankTab_1 or (BI.Bank or BANK_CONTAINER or -1)
local FIRSTBANK = TABS and BI.CharacterBankTab_1 or (BI.BankBag_1 or (LASTBAG + 1))
local NBANK = TABS and 9 or (NUM_BANKBAGSLOTS or 6)
for i = 2, 20 do if TABS and BI["CharacterBankTab_" .. i] then NBANK = i end end

local function NumSlots(bag)
	local f = CC.GetContainerNumSlots or GetContainerNumSlots
	local ok, n = pcall(f, bag)
	return ok and n or 0
end
function B.BagIDs()
	local t = {}
	for i = BACKPACK, LASTBAG do t[#t + 1] = i end
	if KEYRING and NumSlots(KEYRING) > 0 then t[#t + 1] = KEYRING end
	return t
end
function B.BankIDs()
	local t = {}
	if TABS then
		-- only the tabs you have (the rest have no slots yet)
		for i = FIRSTBANK, FIRSTBANK + NBANK - 1 do
			if i == FIRSTBANK or NumSlots(i) > 0 or not B.atBank then t[#t + 1] = i end
		end
	else
		t[1] = BANK
		for i = FIRSTBANK, FIRSTBANK + NBANK - 1 do t[#t + 1] = i end
	end
	return t
end
local function IsBank(bag)
	if TABS then return bag >= FIRSTBANK and bag < FIRSTBANK + NBANK end
	return bag == BANK or (bag >= FIRSTBANK and bag < FIRSTBANK + NBANK)
end

-- one slot: { icon, count, locked, quality, link, id } or nil when it's empty
local function SlotInfo(bag, slot)
	if CC.GetContainerItemInfo then
		local ok, i = pcall(CC.GetContainerItemInfo, bag, slot)
		if not ok or type(i) ~= "table" then return nil end
		return { icon = i.iconFileID, count = i.stackCount or 1, locked = i.isLocked, quality = i.quality,
			link = i.hyperlink, id = i.itemID, bound = i.isBound }
	elseif GetContainerItemInfo then
		local icon, count, locked, quality, _, _, link, _, _, id = GetContainerItemInfo(bag, slot)
		if not icon then return nil end
		return { icon = icon, count = count or 1, locked = locked, quality = quality, link = link, id = id }
	end
end
-- a special bag (the reagent bag slot, or a soul, herb, enchanting, ammo or quiver bag): what's in
-- it gets a section of its own, named for the bag
local function Family(bag)
	local f = CC.GetContainerNumFreeSlots or GetContainerNumFreeSlots
	if not f then return 0 end
	local ok, _, fam = pcall(f, bag)
	return ok and fam or 0
end
local function Special(bag, fam)
	if KEYRING and bag == KEYRING then return true end
	if bag == BACKPACK or bag == BANK then return false end
	if BI.ReagentBag and bag == BI.ReagentBag then return true end
	fam = fam or Family(bag)
	return fam ~= nil and fam ~= 0
end
local function QuestItem(bag, slot)
	local f = CC.GetContainerItemQuestInfo or GetContainerItemQuestInfo
	if not f then return false end
	local ok, a, b = pcall(f, bag, slot)
	if not ok then return false end
	if type(a) == "table" then return a.isQuestItem or a.questID ~= nil end
	return a or b ~= nil
end
local function BagInv(bag)
	if bag == BACKPACK or bag == BANK or (KEYRING and bag == KEYRING) then return nil end
	local f = CC.ContainerIDToInventoryID or ContainerIDToInventoryID
	if not f then return nil end
	-- bank slots: real bag slots on clients that have them (the game says which); true bank tabs aren't
	local ok, id = pcall(f, bag)
	if TABS and IsBank(bag) and not (ok and type(id) == "number" and id > 0) then return nil end
	return ok and id or nil
end

---------------------------------------------------------------------------
-- What an item is: its section
---------------------------------------------------------------------------
B.SECTIONS = {
	{ key = "equip", label = "Equipment" },
	{ key = "use", label = "Consumables" },
	{ key = "trade", label = "Trade goods" },
	{ key = "quest", label = "Quest" },
	{ key = "other", label = "Other" },
	{ key = "junk", label = "Junk" },
	{ key = "empty", label = "Empty" },
}
local CLASS = { [2] = "equip", [4] = "equip", [0] = "use", [7] = "trade", [5] = "trade", [3] = "trade", [9] = "trade", [12] = "quest" }
local function Section(link, quality, quest)
	if not link then return "empty" end
	if quality == 0 then return "junk" end
	if quest then return "quest" end
	local classID, subID
	if C_Item and C_Item.GetItemInfoInstant then
		local ok, _, _, _, _, _, cid, sid = pcall(C_Item.GetItemInfoInstant, link)
		if ok then classID, subID = cid, sid end
	elseif GetItemInfoInstant then
		local _, _, _, _, _, cid, sid = GetItemInfoInstant(link)
		classID, subID = cid, sid
	end
	-- a trade good you use from your bags (a mana oil, say: the game files it with materials, while its
	-- twin, wizard oil, is a consumable) goes with the consumables; materials have no use
	-- Enchanting and elemental materials stay with the trade goods even though some have a "use":
	-- that use only combines them (three lesser essences into a greater one, motes into a primal)
	if classID == 7 and subID ~= 12 and subID ~= 10 then
		local spell = (C_Item and C_Item.GetItemSpell and C_Item.GetItemSpell(link)) or (GetItemSpell and GetItemSpell(link))
		if spell then return "use" end
	end
	-- the game's own "item enhancement" kind (oils, stones, kits) is a consumable too
	if classID == 8 then return "use" end
	return CLASS[classID or -1] or "other"
end
local function ItemName(link)
	if not link then return nil end
	local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local ok, name = pcall(f, link)
	if ok and name then return name end
	return link:match("%[(.-)%]")
end
local function Quality(q)
	local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c then return c.r, c.g, c.b end
	return C.edge[1], C.edge[2], C.edge[3]
end

---------------------------------------------------------------------------
-- Every character's bags and bank, remembered
---------------------------------------------------------------------------
local function Me() return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?") end
B.Me = Me
local function Store(list, where)
	local db = B.db
	if not db then return end
	db.chars = db.chars or {}
	local me = db.chars[Me()] or {}
	db.chars[Me()] = me
	me.name = UnitName("player")
	me.realm = GetRealmName()
	me.class = select(2, UnitClass("player"))
	me.money = GetMoney()
	local out = {}
	for _, bag in ipairs(list) do
		local n = NumSlots(bag)
		local items = {}
		for s = 1, n do
			local i = SlotInfo(bag, s)
			if i and i.link then items[s] = { l = i.link, c = i.count, q = i.quality, t = i.icon } end
		end
		local inv = BagInv(bag)
		out[bag] = { size = n, items = items, icon = inv and GetInventoryItemTexture("player", inv) or nil,
			link = inv and GetInventoryItemLink("player", inv) or nil, fam = Family(bag) }
	end
	me[where] = out
	if where == "bank" then me.bankAt = time() end
end
function B.SaveBags() Store(B.BagIDs(), "bags") end
function B.SaveBank() Store(B.BankIDs(), "bank") end

---------------------------------------------------------------------------
-- Item buttons: the game's container buttons (so clicks use, move, and sell items as always),
-- in the gear-slot well with the item's quality on the edge
---------------------------------------------------------------------------
local holders, buttons, pending = {}, {}, false
local count = 0
local function Holder(bag, parent)
	local h = holders[bag]
	if not h then
		h = CreateFrame("Frame", nil, parent)
		h:SetID(bag)
		h:SetSize(1, 1)
		h:SetPoint("TOPLEFT")
		holders[bag] = h
	end
	if h:GetParent() ~= parent then h:SetParent(parent) end
	return h
end
local function Zero(t)
	if type(t) ~= "table" or not t.SetAlpha then return end
	t:SetAlpha(0)
	if t.optixZero then return end
	t.optixZero = true
	hooksecurefunc(t, "SetAlpha", function(s, a) if a ~= 0 and not s.optixZeroing then s.optixZeroing = true; s:SetAlpha(0); s.optixZeroing = false end end)
end
local function IsTex(x) return type(x) == "table" and x.IsObjectType and x:IsObjectType("Texture") end
local function IsFS(x) return type(x) == "table" and x.IsObjectType and x:IsObjectType("FontString") end
local function Dress(b)
	b:SetSize(B.size, B.size)
	Zero(b.GetNormalTexture and b:GetNormalTexture())
	for _, k in ipairs({ "IconBorder", "NewItemTexture", "BattlepayItemTexture", "flash" }) do if IsTex(b[k]) then Zero(b[k]) end end
	local name = b:GetName()
	if name then Zero(_G[name .. "NormalTexture"]) end
	local icon = (IsTex(b.icon) and b.icon) or (IsTex(b.Icon) and b.Icon) or (name and IsTex(_G[name .. "IconTexture"]) and _G[name .. "IconTexture"])
	if not icon then icon = b:CreateTexture(nil, "ARTWORK"); b.icon = icon end
	b.optixIcon = icon
	if icon then
		icon:ClearAllPoints()
		icon:SetPoint("TOPLEFT", 2, -2)
		icon:SetPoint("BOTTOMRIGHT", -2, 2)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
	local well = K:Round(b, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85, -7)
	well:SetAllPoints()
	well.optix = true
	local edge = K:Round(b, "OVERLAY", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.22, 6)
	edge:SetAllPoints()
	edge.optix = true
	b.optixEdge = edge
	local cnt = (IsFS(b.Count) and b.Count) or (name and IsFS(_G[name .. "Count"]) and _G[name .. "Count"])
	if not cnt then cnt = b:CreateFontString(nil, "OVERLAY"); b.Count = cnt end
	b.optixCount = cnt
	if cnt then
		K.SetFont(cnt, "semi", 12, "OUTLINE")
		cnt:ClearAllPoints()
		cnt:SetPoint("BOTTOMRIGHT", -3, 3)
	end
	local ht = b.GetHighlightTexture and b:GetHighlightTexture()
	if ht then
		ht:SetTexture(K.media .. "Fill8.tga")
		if ht.SetTextureSliceMargins then ht:SetTextureSliceMargins(8, 8, 8, 8) end
		ht:SetTexCoord(0, 1, 0, 1)
		ht:SetVertexColor(1, 1, 1, 0.1)
		ht:SetAllPoints()
	end
	local pt = b.GetPushedTexture and b:GetPushedTexture()
	if pt then Zero(pt) end
end
-- the button for a slot, made out of combat (the game's buttons can't be made during one)
local function Slot(bag, slot, parent)
	local key = bag * 1000 + slot
	local b = buttons[key]
	if b then
		local h = Holder(bag, parent)
		if b:GetParent() ~= h then b:SetParent(h) end
		return b
	end
	if InCombatLockdown() then pending = true return nil end
	count = count + 1
	local h = Holder(bag, parent)
	local ok, nb = pcall(CreateFrame, "ItemButton", "OptixBagsSlot" .. count, h, "ContainerFrameItemButtonTemplate")
	if not ok or not nb then
		ok, nb = pcall(CreateFrame, "Button", "OptixBagsSlot" .. count, h, "ContainerFrameItemButtonTemplate")
	end
	if not ok or not nb then return nil end
	b = nb
	b:SetID(slot)
	b.bag, b.slot = bag, slot
	Dress(b)
	buttons[key] = b
	return b
end
B.Slot = Slot

local function Paint(b, info)
	local icon = b.optixIcon
	if info then
		if SetItemButtonTexture then SetItemButtonTexture(b, info.icon) elseif icon then icon:SetTexture(info.icon) end
		if SetItemButtonCount then SetItemButtonCount(b, info.count)
		elseif b.optixCount then b.optixCount:SetText((info.count or 1) > 1 and info.count or "") end
		if SetItemButtonDesaturated then SetItemButtonDesaturated(b, info.locked) end
		local r, g, bl = Quality(info.quality)
		if info.quality and info.quality >= 2 then b.optixEdge:SetVertexColor(r, g, bl, 0.9)
		elseif info.quality == 0 then b.optixEdge:SetVertexColor(0.45, 0.45, 0.45, 0.6)
		else b.optixEdge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.3) end
	else
		if SetItemButtonTexture then SetItemButtonTexture(b, nil) elseif icon then icon:SetTexture(nil) end
		if SetItemButtonCount then SetItemButtonCount(b, 0) elseif b.optixCount then b.optixCount:SetText("") end
		b.optixEdge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.22)
	end
	-- cooldowns
	local cd = (type(b.Cooldown) == "table" and b.Cooldown) or (b:GetName() and _G[b:GetName() .. "Cooldown"])
	if cd and CooldownFrame_Set then
		local f = CC.GetContainerItemCooldown or GetContainerItemCooldown
		local ok, start, dur, on = pcall(f, b.bag, b.slot)
		if ok and info and start then CooldownFrame_Set(cd, start, dur, on) else CooldownFrame_Set(cd, 0, 0, 0) end
	end
	-- quest items: the game's own mark
	local qt = (IsTex(b.IconQuestTexture) and b.IconQuestTexture) or (b:GetName() and IsTex(_G[b:GetName() .. "IconQuestTexture"]) and _G[b:GetName() .. "IconQuestTexture"])
	if qt then qt:SetShown(info and QuestItem(b.bag, b.slot) or false) end
end

---------------------------------------------------------------------------
-- Tiles for remembered items (an alt's bags, the bank away from the banker): look, don't touch
---------------------------------------------------------------------------
local function Tile(win, i)
	win.tiles = win.tiles or {}
	local t = win.tiles[i]
	if t then return t end
	t = CreateFrame("Button", nil, win.content)
	t:SetSize(B.size, B.size)
	local well = K:Round(t, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85, -7)
	well:SetAllPoints()
	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetPoint("TOPLEFT", 2, -2)
	t.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	t.edge = K:Round(t, "OVERLAY", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.22, 6)
	t.edge:SetAllPoints()
	t.count = K:Text(t, "semi", 12, C.text, "OVERLAY")
	K.SetFont(t.count, "semi", 12, "OUTLINE")
	t.count:SetPoint("BOTTOMRIGHT", -3, 3)
	t:SetScript("OnEnter", function(s)
		if not s.link then return end
		GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
		pcall(GameTooltip.SetHyperlink, GameTooltip, s.link)
		GameTooltip:Show()
	end)
	t:SetScript("OnLeave", function() GameTooltip:Hide() end)
	t:SetScript("OnClick", function(s)
		if s.link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(s.link) end
	end)
	win.tiles[i] = t
	return t
end

---------------------------------------------------------------------------
-- The windows
---------------------------------------------------------------------------
local PAD, GAP, HEAD, FOOT, SEC = 14, 4, 92, 44, 22

local function Move(win, key)
	win:SetMovable(true)
	win:SetClampedToScreen(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", function(s) s:StartMoving() end)
	win:SetScript("OnDragStop", function(s)
		s:StopMovingOrSizing()
		local x, y = s:GetLeft(), s:GetTop()
		if x and y then B.db.pos[key] = { x, y } end
	end)
end
local function Place(win, key)
	local p = B.db.pos[key]
	win:ClearAllPoints()
	if p then
		win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
	elseif key == "bank" and B.bags and B.bags:IsShown() then
		win:SetPoint("TOPRIGHT", B.bags, "TOPLEFT", -12, 0)       -- beside the bags
	elseif key == "bank" then
		win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 60, -120)
	else
		win:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 120)
	end
end

local function Window(kind)
	local win = CreateFrame("Frame", "OptixBags" .. (kind == "bank" and "Bank" or "Inventory"), UIParent)
	win.kind = kind
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:Hide()
	K:SkinPanel(win, { accent = A, radius = 12 })
	Move(win, kind)
	-- title
	win.title = K:Text(win, "head", 15, C.text)
	win.title:SetPoint("TOPLEFT", PAD + 2, -16)
	win.title:SetPoint("RIGHT", win, "RIGHT", -48, 0)
	win.title:SetJustifyH("LEFT")
	win.close = K:CloseButton(win, 26, function()
		if kind == "bank" then
			win:Hide()
		else
			win:Hide()
		end
	end)
	win.close:SetPoint("TOPRIGHT", -10, -10)
	-- tools: whose bags, search, clean up, (bank)
	win.who = K:Chip(win, "Me", function(s) B.PickChar(s, win) end, A, 110, 26)
	win.who:SetPoint("TOPLEFT", PAD, -48)
	win.search = K:Input(win, 150, "Search")
	win.search:HookScript("OnTextChanged", function(s)
		B.find = (s:GetText() or ""):lower()
		local other = (kind == "bags") and B.bank or B.bags
		if other and other.search and other.search:GetText() ~= s:GetText() then other.search:SetText(s:GetText()) end
		B.Dim()
	end)
	win.sort = K:Button(win, "Clean up", function() B.Sort(kind) end, 84, false, "Sort these bags (the game's own sort)")
	win.sort:SetHeight(26)
	win.sort:SetPoint("TOPRIGHT", -PAD, -48)
	if kind == "bags" then
		win.bankChip = K:Chip(win, "Bank", function() B.ToggleBankView() end, A, 60, 26)
		win.bankChip:SetPoint("RIGHT", win.sort, "LEFT", -6, 0)
	end
	-- the search box fills the space between
	win.search:ClearAllPoints()
	win.search:SetPoint("TOPLEFT", win.who, "TOPRIGHT", 8, 0)
	win.search:SetPoint("BOTTOMRIGHT", win.bankChip or win.sort, "BOTTOMLEFT", -8, 0)
	-- items
	win.content = CreateFrame("Frame", nil, win)
	win.content:SetPoint("TOPLEFT", PAD, -HEAD)
	win.content:SetPoint("TOPRIGHT", -PAD, -HEAD)
	win.content:SetHeight(10)
	win.heads = {}
	-- foot: bag row, free slots, money
	win.bagRow = CreateFrame("Frame", nil, win)
	win.bagRow:SetPoint("BOTTOMLEFT", PAD, 10)
	win.bagRow:SetSize(10, 26)
	win.bagButtons = {}
	win.free = K:Text(win, "med", 12, C.muted)
	win.free:SetPoint("LEFT", win.bagRow, "RIGHT", 10, 0)
	win.money = K:Text(win, "med", 12, C.text)
	win.money:SetPoint("BOTTOMRIGHT", -PAD, 16)
	-- what everything in the window would sell for on the auction house (hover for the details)
	win.worth = CreateFrame("Button", nil, win)
	win.worth:SetHeight(20)
	win.worth.text = K:Text(win.worth, "med", 12, C.muted)
	win.worth.text:SetPoint("RIGHT")
	-- (in the bags window it sits over your gold: the bag row, free count, and gold fill the line)
	if kind == "bags" then win.worth:SetPoint("BOTTOMRIGHT", win.money, "TOPRIGHT", 0, 2)
	else win.worth:SetPoint("BOTTOMRIGHT", -PAD, 12) end
	win.worth:SetScript("OnEnter", function(s) B.WorthTip(s, win) end)
	win.worth:SetScript("OnLeave", function() GameTooltip:Hide() end)
	win:HookScript("OnShow", function(s) Place(s, kind); B.Refresh() end)
	win:HookScript("OnHide", function()
		if kind == "bags" then
			B.hl = nil
		elseif B.atBank and CloseBankFrame then
			CloseBankFrame()                       -- (closing the bank window ends the visit)
		end
	end)
	K:EscapeClose(win)
	return win
end

-- a section's header: its name in Optix small caps and a hairline
local function Head(win, i)
	local h = win.heads[i]
	if h then return h end
	h = CreateFrame("Frame", nil, win.content)
	h:SetHeight(SEC)
	h.text = K:Text(h, "head", 11, C.muted)
	h.text:SetPoint("LEFT", 2, 0)
	h.line = h:CreateTexture(nil, "ARTWORK")
	h.line:SetColorTexture(C.edge[1], C.edge[2], C.edge[3], 0.3)
	h.line:SetHeight(1)
	h.n = K:Text(h, "body", 11, C.dim)
	h.n:SetPoint("RIGHT", h, "RIGHT", 0, 0)
	h.line:SetPoint("LEFT", h.text, "RIGHT", 8, 0)
	h.line:SetPoint("RIGHT", h.n, "LEFT", -8, 0)
	win.heads[i] = h
	return h
end

-- a bag in the row at the foot: point at it to light up what's in it; click to leave it out
local function BagButton(win, i)
	local b = win.bagButtons[i]
	if b then return b end
	b = CreateFrame("Button", nil, win.bagRow)
	b:SetSize(26, 26)
	b:SetPoint("LEFT", (i - 1) * 30, 0)
	local well = K:Round(b, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85, -7)
	well:SetAllPoints()
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 2, -2)
	b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.edge = K:Round(b, "OVERLAY", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.3, 6)
	b.edge:SetAllPoints()
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnEnter", function(s)
		B.hl = s.bag
		B.Dim()
		s.edge:SetVertexColor(A[1], A[2], A[3], 0.8)
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		if s.inv and B.Live(win) then pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", s.inv)
		elseif s.link then pcall(GameTooltip.SetHyperlink, GameTooltip, s.link)
		elseif s.bag == BANK then
			GameTooltip:SetText("The bank's own slots", 1, 1, 1)
			local n = B.Live(win) and NumSlots(BANK) or nil
			GameTooltip:AddLine((n and n > 0 and (n .. " slots, ") or "") .. "built into the bank (not a bag)", C.muted[1], C.muted[2], C.muted[3])
		elseif KEYRING and s.bag == KEYRING then
			GameTooltip:SetText("Keyring", 1, 1, 1)
		elseif TABS and IsBank(s.bag) then
			GameTooltip:SetText("Bank tab " .. (s.bag - FIRSTBANK + 1), 1, 1, 1)
			local n = B.Live(win) and NumSlots(s.bag) or nil
			if n and n > 0 then GameTooltip:AddLine(n .. " slots", C.muted[1], C.muted[2], C.muted[3]) end
		else GameTooltip:SetText(s.bag == BACKPACK and "Backpack" or "Empty bag slot", 1, 1, 1) end
		GameTooltip:AddLine(B.db.hidden[s.bag] and "Click to show this bag's items." or "Click to leave this bag's items out.", C.muted[1], C.muted[2], C.muted[3])
		if s.inv and B.Live(win) then GameTooltip:AddLine("Right-click to empty it into your other bags.", C.muted[1], C.muted[2], C.muted[3]) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function(s)
		B.hl = nil
		B.Dim()
		B.PaintBag(s)
		GameTooltip:Hide()
	end)
	b:SetScript("OnClick", function(s, button)
		if button == "RightButton" and s.inv and B.Live(win) then
			GameTooltip:Hide()
			K:OpenPopup(s, {
				{ value = "empty", text = "Empty bag" },
				{ value = "toggle", text = B.db.hidden[s.bag] and "Show its items" or "Leave its items out" },
			}, nil, function(v)
				if v == "empty" then B.EmptyBag(s.bag)
				else B.db.hidden[s.bag] = not B.db.hidden[s.bag] or nil; B.Refresh() end
			end)
			return
		end
		if s.inv and B.Live(win) and CursorHasItem and CursorHasItem() then
			PutItemInBag(s.inv)
			return
		end
		B.db.hidden[s.bag] = not B.db.hidden[s.bag] or nil
		B.Refresh()
	end)
	b:SetScript("OnDragStart", function(s)
		if s.inv and B.Live(win) and PickupBagFromSlot then
			PickupBagFromSlot(s.inv)
			-- while it's on the cursor, the empty tile points at a slot in some other bag
			B.draggingBag = s.bag
			B.Refresh()
		end
	end)
	b:SetScript("OnReceiveDrag", function(s) if s.inv and B.Live(win) and PutItemInBag then PutItemInBag(s.inv) end end)
	win.bagButtons[i] = b
	return b
end
-- Empty a bag: move everything in it into free slots in your other bags (or, for a bank bag, the
-- bank's other bags), one item at a time, so the bag can be swapped out. Special bags (soul, herb,
-- quiver...) only take what fits them; the reagent bag and keyring are left out.
local format = string.format
local function Say(msg) print("|cff5cabffOptix Bags:|r " .. msg) end
local function Fits(id, fam)
	if fam == 0 then return true end
	local f = (C_Item and C_Item.GetItemFamily) or GetItemFamily
	if not (f and id) then return false end
	local ok, ifam = pcall(f, id)
	if not ok or type(ifam) ~= "number" then return false end
	return bit and bit.band and bit.band(ifam, fam) ~= 0 or false
end
function B.EmptyBag(bag)
	if B.emptying then Say("already emptying a bag; one moment."); return end
	local pick = CC.PickupContainerItem or PickupContainerItem
	if not pick then return end
	local targets = {}
	if IsBank(bag) then
		if not B.atBank then Say("you need to be at the bank to empty a bank bag."); return end
		for _, b in ipairs(B.BankIDs()) do targets[#targets + 1] = b end
	else
		for b = BACKPACK, LASTBAG do targets[#targets + 1] = b end
	end
	local dests = {}
	for _, b in ipairs(targets) do
		local reagent = BI.ReagentBag and b == BI.ReagentBag
		if b ~= bag and not reagent and NumSlots(b) > 0 then dests[#dests + 1] = { bag = b, fam = Family(b) or 0 } end
	end
	local name = (bag == BACKPACK) and "your backpack" or "that bag"
	local inv = BagInv(bag)
	local link = inv and GetInventoryItemLink and GetInventoryItemLink("player", inv)
	if link then name = link end
	local done, taken, tries, noRoom = {}, {}, 0, {}
	-- a step-by-step record (saved with Optix's settings on /reload) for when it doesn't go to plan
	_G.OptixDevDump = _G.OptixDevDump or {}
	local log = {}
	_G.OptixDevDump["empty bag"] = log
	local function Log(fmt, ...) log[#log + 1] = format("%.2f ", GetTime()) .. format(fmt, ...) end
	do
		local d = {}
		for _, x in ipairs(dests) do
			local free = 0
			for s2 = 1, NumSlots(x.bag) do if not SlotInfo(x.bag, s2) then free = free + 1 end end
			d[#d + 1] = format("bag %d (%d slots, %d free, family %s)", x.bag, NumSlots(x.bag), free, tostring(x.fam))
		end
		local n = 0
		for s2 = 1, NumSlots(bag) do if SlotInfo(bag, s2) then n = n + 1 end end
		Log("emptying bag %d (%s): %d slots, %d items; into: %s", bag, tostring(link), NumSlots(bag), n, table.concat(d, "; "))
	end
	B.emptying = true
	if ClearCursor then ClearCursor() end
	local function finish(msg)
		local n = 0
		for s2 = 1, NumSlots(bag) do if SlotInfo(bag, s2) then n = n + 1 end end
		Log("finished: %s (%d items still in bag %d)", tostring(msg), n, bag)
		B.emptying = nil
		if msg then Say(msg) end
		B.Refresh()
	end
	C_Timer.NewTicker(0.12, function(tk)
		tries = tries + 1
		if tries > 600 then tk:Cancel(); finish("stopped (it was taking too long)."); return end
		if CursorHasItem and CursorHasItem() then
			-- the last move didn't drop: put it back and try again
			if tries % 5 == 0 then Log("an item is still on the cursor: putting it back"); if ClearCursor then ClearCursor() end end
			return
		end
		-- the next item still in the bag
		local slot, info
		local left, waiting = 0, false
		for s2 = 1, NumSlots(bag) do
			local i = SlotInfo(bag, s2)
			if i then
				left = left + 1
				if i.locked then waiting = true
				elseif not slot and not done[s2] then slot, info = s2, i end
			end
		end
		if left == 0 then tk:Cancel(); finish(name .. " is empty: you can swap it out now."); return end
		if not slot then
			if waiting then return end
			-- every item tried once: the ones with nowhere to go stay; give any others another go
			local retry = false
			for s2 = 1, NumSlots(bag) do
				if SlotInfo(bag, s2) and not noRoom[s2] then retry = true end
			end
			if not retry then
				tk:Cancel()
				finish(("no room left for the last %d item%s in %s: free up a slot and try again."):format(left, left == 1 and "" or "s", name))
				return
			end
			done = {}
			for k in pairs(noRoom) do done[k] = true end
			return
		end
		-- a free slot it can go in
		local db, ds
		for _, d in ipairs(dests) do
			if Fits(info.id, d.fam) then
				for s2 = 1, NumSlots(d.bag) do
					local k = d.bag .. ":" .. s2
					if not taken[k] and not SlotInfo(d.bag, s2) then db, ds = d.bag, s2; taken[k] = true break end
				end
			end
			if db then break end
		end
		if not db then
			-- nowhere for this one (a special bag may still take others): skip it
			noRoom[slot] = true
			done[slot] = true
			return
		end
		done[slot] = true
		Log("move %s from %d:%d to %d:%d", tostring(info.link), bag, slot, db, ds)
		pick(bag, slot)
		local held = CursorHasItem and CursorHasItem()
		pick(db, ds)
		Log("  picked up: %s; after drop, cursor holds an item: %s; source now %s, target now %s", tostring(held),
			tostring(CursorHasItem and CursorHasItem()), SlotInfo(bag, slot) and "full" or "empty", SlotInfo(db, ds) and "full" or "empty")
	end)
end

function B.PaintBag(b)
	if B.db.hidden[b.bag] then
		b.icon:SetDesaturated(true); b.icon:SetAlpha(0.4)
		b.edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.2)
	else
		b.icon:SetDesaturated(false); b.icon:SetAlpha(1)
		b.edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.3)
	end
end

---------------------------------------------------------------------------
-- What each window shows: live (your own, at hand) or remembered
---------------------------------------------------------------------------
B.viewing = nil      -- whose bags (nil: yours)
function B.Live(win)
	if B.viewing and B.viewing ~= Me() then return false end
	if win.kind == "bank" then return B.atBank and true or false end
	return true
end

---------------------------------------------------------------------------
-- What it's worth: auction prices from Auctionator's last scan (per item), and vendor prices
---------------------------------------------------------------------------
local function AHPrice(link)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and link) then return nil end
	local p
	if api.GetAuctionPriceByItemLink then
		local ok, v = pcall(api.GetAuctionPriceByItemLink, "Optix", link)
		if ok then p = v end
	end
	if not p and api.GetAuctionPriceByItemID then
		local id = tonumber(link:match("item:(%d+)"))
		if id then
			local ok, v = pcall(api.GetAuctionPriceByItemID, "Optix", id)
			if ok then p = v end
		end
	end
	return (type(p) == "number" and p > 0) and p or nil
end
B.AHPrice = AHPrice
local function ItemFacts(link)
	local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not (f and link) then return nil end
	local ok, name, _, _, _, _, _, _, maxStack, _, _, sell = pcall(f, link)
	if not ok then return nil end
	return name, maxStack, sell
end
B.ItemFacts = ItemFacts
-- a short gold amount: 1,234g, or 12g 34s, or 56s under a gold
local function Short(c)
	c = floor((c or 0) + 0.5)
	local g, sv = floor(c / 10000), floor(c / 100) % 100
	if g >= 100 then
		local t = tostring(g):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
		return t .. "|cffffd700g|r"
	elseif g >= 1 then return g .. "|cffffd700g|r " .. sv .. "|cffc7c7cfs|r"
	else return sv .. "|cffc7c7cfs|r " .. (c % 100) .. "|cffeda55fc|r" end
end
B.Short = Short

-- the worth of a window's items: auction and vendor totals, the most valuable stacks, and how many
-- items have no auction price. Soulbound items count only toward the vendor total.
function B.Worth(items)
	local ah, vendor, unpriced, bound = 0, 0, 0, 0
	local stacks = {}
	for _, e in ipairs(items) do
		local link = e.link or (e.info and e.info.link)
		if link then
			local n = (e.info and e.info.count) or e.count or 1
			local name, _, sell = ItemFacts(link)
			if type(sell) == "number" then vendor = vendor + sell * n end
			if e.info and e.info.bound then
				bound = bound + 1
			else
				local p = AHPrice(link)
				if p then
					ah = ah + p * n
					local key = name or link
					local st = stacks[key]
					if not st then st = { name = name or link, n = 0, v = 0, q = e.quality }; stacks[key] = st end
					st.n, st.v = st.n + n, st.v + p * n
				else
					unpriced = unpriced + 1
				end
			end
		end
	end
	local top = {}
	for _, st in pairs(stacks) do top[#top + 1] = st end
	table.sort(top, function(a, b) return a.v > b.v end)
	return { ah = ah, vendor = vendor, unpriced = unpriced, bound = bound, top = top }
end

-- the slots a window shows: { bag, slot, link, count, quality, icon, sec, name }
local function Gather(win)
	local out, total, free = {}, 0, 0
	local list = (win.kind == "bank") and B.BankIDs() or B.BagIDs()
	if B.Live(win) then
		for _, bag in ipairs(list) do
			local n = NumSlots(bag)
			total = total + n
			for s = 1, n do
				local i = SlotInfo(bag, s)
				if not i then free = free + 1 end
				if not B.db.hidden[bag] then
					local sec = Special(bag) and ("bag" .. bag) or Section(i and i.link, i and i.quality, i and QuestItem(bag, s))
					out[#out + 1] = { bag = bag, slot = s, info = i, link = i and i.link, quality = i and i.quality, sec = sec }
				end
			end
		end
	else
		local who = B.db.chars and B.db.chars[B.viewing or Me()]
		local data = who and who[win.kind == "bank" and "bank" or "bags"] or {}
		for _, bag in ipairs(list) do
			local d = data[bag]
			if d then
				total = total + (d.size or 0)
				for s = 1, d.size or 0 do
					local it = d.items and d.items[s]
					if not it then free = free + 1 end
					if not B.db.hidden[bag] then
						local sec = Special(bag, d.fam or 0) and ("bag" .. bag) or Section(it and it.l, it and it.q, false)
						out[#out + 1] = { bag = bag, slot = s, link = it and it.l, count = it and it.c, quality = it and it.q,
							icon = it and it.t, sec = sec }
					end
				end
			end
		end
	end
	return out, total, free
end

local function Protected()
	for _, b in pairs(buttons) do return b:IsProtected() end
	return false
end
function B.Layout(win)
	if not win or not win:IsShown() then return end
	local live = B.Live(win)
	if live and win.laidOut and InCombatLockdown() and Protected() then
		-- (the game's item buttons can't be moved in a fight: what's in them updates, the layout after)
		B.afterCombat = true
		for _, w in ipairs(win.shown or {}) do
			if w.bag and w.slot then Paint(w, SlotInfo(w.bag, w.slot)) end
		end
		B.Dim()
		return
	end
	win.laidOut = live
	local items, total, free = Gather(win)
	local cols, S = B.db.columns, B.size
	local width = cols * S + (cols - 1) * GAP
	win:SetWidth(width + PAD * 2)
	-- sort into sections
	local by = {}
	for _, e in ipairs(items) do
		by[e.sec] = by[e.sec] or {}
		table.insert(by[e.sec], e)
	end
	-- hide everything, then place what shows
	for _, b in pairs(buttons) do if (win.kind == "bank") == IsBank(b.bag) then b:Hide() end end
	for _, t in ipairs(win.tiles or {}) do t:Hide() end
	for _, h in ipairs(win.heads) do h:Hide() end
	local y, hi, ti = 0, 0, 0
	win.shown = {}
	-- the order: the type sections, then each special bag (named for it), then Junk and Empty
	local order = {}
	for _, sec in ipairs(B.SECTIONS) do
		if sec.key == "junk" then
			local bags = (win.kind == "bank") and B.BankIDs() or B.BagIDs()
			for _, bag in ipairs(bags) do
				if by["bag" .. bag] then order[#order + 1] = { key = "bag" .. bag, label = B.BagName(win, bag), bag = bag } end
			end
		end
		order[#order + 1] = sec
	end
	for _, sec in ipairs(order) do
		local list = by[sec.key]
		if list and #list > 0 then
			-- empty slots: one tile with the count (it's a real slot: drop an item on it), unless every one is wanted
			local empties = sec.key == "empty"
			local bagFree = 0
			if sec.bag then
				-- a special bag: its items, then its own empty tile
				local items, gaps = {}, {}
				for _, e in ipairs(list) do if e.link then items[#items + 1] = e else gaps[#gaps + 1] = e end end
				bagFree = #gaps
				if B.db.allEmpty then for _, e in ipairs(gaps) do items[#items + 1] = e end
				elseif gaps[1] then gaps[1].freeTile = #gaps; items[#items + 1] = gaps[1] end
				list = items
			end
			if empties and not B.db.allEmpty then
				-- the one tile is a real slot: take it from your fullest bag, and never from a bag you're
				-- holding on the cursor (a bag can't go inside itself, and an emptied bag is all free slots)
				local free = {}
				for _, e in ipairs(list) do free[e.bag] = (free[e.bag] or 0) + 1 end
				local pick
				for _, e in ipairs(list) do
					if e.bag ~= B.draggingBag then
						if not pick or free[e.bag] < free[pick.bag] or (free[e.bag] == free[pick.bag] and e.bag < pick.bag) then pick = e end
					end
				end
				list = { pick or list[1], n = #list }
			end
			hi = hi + 1
			local h = Head(win, hi)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, -y)
			h:SetPoint("RIGHT", win.content, "RIGHT", 0, 0)
			h.text:SetText(sec.label:upper())
			if sec.bag then
				local n = 0
				for _, e in ipairs(list) do if e.link then n = n + 1 end end
				h.n:SetText(bagFree > 0 and (n .. "  ·  " .. bagFree .. " free") or tostring(n))
			else
				local normalFree = 0
				for _, e in ipairs(by.empty or {}) do normalFree = normalFree + 1 end
				h.n:SetText(empties and (normalFree .. " free") or tostring(#list))
			end
			h:Show()
			y = y + SEC
			for i, e in ipairs(list) do
				local col = (i - 1) % cols
				local row = floor((i - 1) / cols)
				local x, yy = col * (S + GAP), y + row * (S + GAP)
				local w
				if live then
					w = Slot(e.bag, e.slot, win.content)
					if w then
						Paint(w, e.info)
						local nfree = (empties and not B.db.allEmpty and #(by.empty or {})) or e.freeTile
						if nfree and w.optixCount then
							-- the free count on the one empty tile
							w.optixCount:SetText(nfree > 1 and tostring(nfree) or "")
							w.optixCount:Show()
						end
					end
				else
					ti = ti + 1
					w = Tile(win, ti)
					w.link = e.link
					w.icon:SetTexture(e.icon)
					local nfree = (empties and not B.db.allEmpty and #(by.empty or {})) or e.freeTile
					w.count:SetText((e.count and e.count > 1) and e.count or (nfree and nfree > 1 and nfree) or "")
					local r, g, b = Quality(e.quality)
					if e.quality and e.quality >= 2 then w.edge:SetVertexColor(r, g, b, 0.9)
					else w.edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.25) end
				end
				if w then
					w:SetSize(S, S)
					w:ClearAllPoints()
					w:SetPoint("TOPLEFT", win.content, "TOPLEFT", x, -yy)
					w:Show()
					w.optixEntry = e
					win.shown[#win.shown + 1] = w
				end
			end
			y = y + (floor((#list - 1) / cols) + 1) * (S + GAP) + 6
		end
	end
	win.content:SetHeight(max(10, y))
	win:SetHeight(HEAD + max(10, y) + FOOT + (win.kind == "bags" and 16 or 0))
	-- foot
	local who = (B.viewing and B.db.chars and B.db.chars[B.viewing]) or nil
	local money = (who and who.money) or GetMoney()
	local coin = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString and C_CurrencyInfo.GetCoinTextureString(money))
		or (GetCoinTextureString and GetCoinTextureString(money)) or tostring(money)
	win.money:SetText(win.kind == "bags" and coin or "")
	-- worth
	win.worthData = B.Worth(items)
	local wd = win.worthData
	if wd.ah > 0 then
		win.worth.text:SetText("|cff8fa3c7AH|r  " .. Short(wd.ah))
	elseif wd.vendor > 0 then
		win.worth.text:SetText("|cff8fa3c7Vendor|r  " .. Short(wd.vendor))
	else
		win.worth.text:SetText("")
	end
	win.worth:SetWidth(max(20, win.worth.text:GetStringWidth() + 2))
	win.worth:SetShown(win.worth.text:GetText() ~= "")
	win.free:SetText(free .. " free of " .. total)
	B.BagRow(win)
	-- title and tools
	local name = (who and who.name) or UnitName("player")
	win.title:SetText(win.kind == "bank" and (name .. "'s bank") or (name .. "'s bags"))
	local cls = (who and who.class) or select(2, UnitClass("player"))
	local cc = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
	win.who.text:SetText(name)
	if cc then win.who.text:SetTextColor(cc.r, cc.g, cc.b) end
	win.sort:SetShown(live and ((win.kind == "bags" and CC.SortBags) or (win.kind == "bank" and CC.SortBankBags)) and true or false)
	if win.bankChip then win.bankChip:SetOn(B.bank and B.bank:IsShown()) end
	if win.kind == "bank" and not live then
		local at = who and who.bankAt or (B.db.chars and B.db.chars[Me()] and B.db.chars[Me()].bankAt)
		win.free:SetText(at and ("as of " .. date("%b %d, %I:%M %p", at)) or "Visit a banker once to see it here")
	end
	B.Dim()
end

-- a bag's name (for its section): the bag item's own name
function B.WorthTip(owner, win)
	local wd = win.worthData
	if not wd then return end
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	GameTooltip:SetText(win.kind == "bank" and "What your bank is worth" or "What your bags are worth", 1, 1, 1)
	local hasAH = Auctionator and Auctionator.API and Auctionator.API.v1
	if hasAH then
		GameTooltip:AddDoubleLine("On the auction house", Short(wd.ah), C.text[1], C.text[2], C.text[3], 1, 1, 1)
	end
	GameTooltip:AddDoubleLine("Sold to a vendor", Short(wd.vendor), C.text[1], C.text[2], C.text[3], 1, 1, 1)
	if hasAH and #wd.top > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Most valuable", C.muted[1], C.muted[2], C.muted[3])
		for k = 1, math.min(8, #wd.top) do
			local st = wd.top[k]
			local r, g, b = Quality(st.q)
			GameTooltip:AddDoubleLine((st.n > 1 and (st.n .. " × ") or "") .. st.name, Short(st.v), r, g, b, 1, 1, 1)
		end
	end
	GameTooltip:AddLine(" ")
	if not hasAH then
		GameTooltip:AddLine("Install Auctionator and scan the auction house to see auction prices.", C.muted[1], C.muted[2], C.muted[3], true)
	else
		GameTooltip:AddLine("Auction prices from your last Auctionator scan.", C.muted[1], C.muted[2], C.muted[3], true)
		if wd.unpriced > 0 then
			GameTooltip:AddLine(wd.unpriced .. (wd.unpriced == 1 and " item has" or " items have") .. " no auction price.", C.muted[1], C.muted[2], C.muted[3], true)
		end
		if wd.bound > 0 then
			GameTooltip:AddLine("Soulbound items count only toward the vendor price.", C.muted[1], C.muted[2], C.muted[3], true)
		end
	end
	GameTooltip:Show()
end

-- an item's tooltip in Optix Bags also says what its stack, and a full stack, sell for
local function StackLines(tt)
	local okO, owner = pcall(tt.GetOwner, tt)
	local e = okO and owner and owner.optixEntry
	if not e and okO and owner and B.GuildSlotEntry then e = B.GuildSlotEntry(owner) end
	if not e then return end
	local link = e.link or (e.info and e.info.link)
	if not link then return end
	if e.info and e.info.bound then return end
	local p = AHPrice(link)
	if not p then return end
	local n = (e.info and e.info.count) or e.count or 1
	local _, maxStack = ItemFacts(link)
	if n > 1 then
		tt:AddDoubleLine("This stack (" .. n .. ")", Short(p * n), C.muted[1], C.muted[2], C.muted[3], 1, 1, 1)
	end
	if type(maxStack) == "number" and maxStack > 1 and maxStack ~= n then
		tt:AddDoubleLine("A full stack (" .. maxStack .. ")", Short(p * maxStack), C.muted[1], C.muted[2], C.muted[3], 1, 1, 1)
	end
	if n > 1 or (type(maxStack) == "number" and maxStack > 1) then tt:Show() end
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt)
		if tt == GameTooltip then pcall(StackLines, tt) end
	end)
elseif GameTooltip.HookScript then
	GameTooltip:HookScript("OnTooltipSetItem", function(tt) pcall(StackLines, tt) end)
end

function B.BagName(win, bag)
	if KEYRING and bag == KEYRING then return "Keyring" end
	if B.Live(win) then
		local inv = BagInv(bag)
		local link = inv and GetInventoryItemLink("player", inv)
		local n = link and ItemName(link)
		if n then return n end
	else
		local who = B.db.chars and B.db.chars[B.viewing or Me()]
		local d = who and who[win.kind == "bank" and "bank" or "bags"]
		local link = d and d[bag] and d[bag].link
		local n = link and ItemName(link)
		if n then return n end
	end
	if KEYRING and bag == KEYRING then return "Keyring" end
	return "Reagent bag"
end

-- the foot row of bags
function B.BagRow(win)
	local all = (win.kind == "bank") and B.BankIDs() or B.BagIDs()
	local live = B.Live(win)
	local who = B.db.chars and B.db.chars[B.viewing or Me()]
	local data = who and who[win.kind == "bank" and "bank" or "bags"] or {}
	-- only what's there: bags you have slots for (an empty bag slot still shows, to drop a bag in)
	local list = {}
	for _, bag in ipairs(all) do
		local n = live and NumSlots(bag) or (data[bag] and data[bag].size or 0)
		local isTab = TABS and IsBank(bag)
		-- a bought bank bag slot with no bag in it yet still shows, so a bag can be dropped in
		local bought = false
		if isTab and live and bag ~= BANK and GetNumBankSlots and BagInv(bag) then
			local ok, num = pcall(GetNumBankSlots)
			bought = ok and type(num) == "number" and (bag - FIRSTBANK) <= num
		end
		if n > 0 or bought or (not isTab and bag ~= KEYRING) then list[#list + 1] = bag end
	end
	for i, bag in ipairs(list) do
		local b = BagButton(win, i)
		b.bag = bag
		b.inv = BagInv(bag)
		b.link = nil
		local tex
		if bag == BACKPACK then tex = "Interface\\Buttons\\Button-Backpack-Up"
		elseif KEYRING and bag == KEYRING then tex = "Interface\\Icons\\INV_Misc_Key_14"
		elseif bag == BANK then tex = "Interface\\Icons\\INV_Box_04"   -- (the bank's own slots, not a bag)
		elseif live and b.inv then
			-- a real bag slot (bank ones too): the bag in it, or the empty bag-slot picture
			tex = GetInventoryItemTexture("player", b.inv); b.link = GetInventoryItemLink("player", b.inv)
		elseif TABS and IsBank(bag) then tex = "Interface\\Icons\\INV_Misc_Bag_08"
		else tex = data[bag] and data[bag].icon; b.link = data[bag] and data[bag].link end
		b.icon:SetTexture(tex or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
		B.PaintBag(b)
		b:Show()
	end
	for i = #list + 1, #win.bagButtons do win.bagButtons[i]:Hide() end
	local shown = #list
	-- at the bank: one more slot at the end to buy the next bank slot (or tab), when there is one
	local buy = (win.kind == "bank") and live and B.BankBuyInfo()
	local bb = B.BuyButton(win)
	if buy then
		bb:ClearAllPoints()
		bb:SetPoint("LEFT", shown * 30, 0)
		bb.cost = buy.cost
		bb:Show()
		shown = shown + 1
	else
		bb:Hide()
	end
	win.bagRow:SetWidth(shown * 30 - 4)
end

-- Buying bank space: the next bag slot (or tab) and its price, whichever way this client sells it
function B.BankBuyInfo()
	if GetNumBankSlots and GetBankSlotCost then
		local ok, num, full = pcall(GetNumBankSlots)
		if ok and type(num) == "number" and not full then
			local ok2, cost = pcall(GetBankSlotCost, num)
			if ok2 and type(cost) == "number" and cost > 0 then return { cost = cost, how = "slot" } end
		end
	end
	local bt = Enum and Enum.BankType and Enum.BankType.Character
	if C_Bank and bt and C_Bank.CanPurchaseBankTab then
		local ok, can = pcall(C_Bank.CanPurchaseBankTab, bt)
		if ok and can then
			local cost
			if C_Bank.FetchNextPurchasableBankTabData then
				local ok2, d = pcall(C_Bank.FetchNextPurchasableBankTabData, bt)
				if ok2 and type(d) == "table" then cost = d.tabCost end
			end
			return { cost = cost or 0, how = "tab", type = bt }
		end
	end
end

local function Coins(c)
	if GetCoinTextureString then return GetCoinTextureString(c) end
	return format("%dg %ds %dc", floor(c / 10000), floor(c / 100) % 100, c % 100)
end

-- "Buy another bank slot?" in Optix's own box, not the game's popups. Writing the game's
-- StaticPopupDialogs table from an addon marks it as the addon's, and every popup, bag item use
-- and Escape press that reads it afterward is blocked ("Optix has been blocked from an action").
local buyAsk
local function BuyBox()
	if buyAsk then return buyAsk end
	local f = CreateFrame("Frame", "OptixBankBuyConfirm", UIParent)
	f:SetSize(340, 120)
	f:SetPoint("CENTER", 0, 120)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:Hide()
	K:SkinPanel(f, { accent = A, radius = 12, glow = false })
	f.text = K:Text(f, "body", 13, C.text)
	f.text:SetPoint("TOP", 0, -24)
	f.text:SetWidth(300)
	f.text:SetJustifyH("CENTER")
	f.yes = K:Button(f, "Buy", function()
		f:Hide()
		local info = B.BankBuyInfo()
		if not info then return end
		if info.how == "slot" and PurchaseSlot then PurchaseSlot()
		elseif info.how == "tab" and C_Bank and C_Bank.PurchaseBankTab then C_Bank.PurchaseBankTab(info.type) end
		C_Timer.After(0.5, function() B.Refresh() end)
	end, 110, true)
	f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 16)
	f.no = K:Button(f, "Cancel", function() f:Hide() end, 110)
	f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 16)
	K:EscapeClose(f)
	buyAsk = f
	return f
end

function B.BuyButton(win)
	if win.buyButton then return win.buyButton end
	local b = CreateFrame("Button", nil, win.bagRow)
	b:SetSize(26, 26)
	local well = K:Round(b, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85, -7)
	well:SetAllPoints()
	b.edge = K:Round(b, "OVERLAY", "Edge8", A[1], A[2], A[3], 0.45, 6)
	b.edge:SetAllPoints()
	b.plus = K:Text(b, "semi", 18, A)
	b.plus:SetPoint("CENTER", 0, 1)
	b.plus:SetText("+")
	b:SetScript("OnEnter", function(s)
		s.edge:SetVertexColor(A[1], A[2], A[3], 0.9)
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		GameTooltip:SetText("Buy another bank slot", 1, 1, 1)
		if s.cost and s.cost > 0 then GameTooltip:AddLine("Costs " .. Coins(s.cost), C.muted[1], C.muted[2], C.muted[3]) end
		GameTooltip:AddLine("Click to buy it (you'll be asked first).", C.muted[1], C.muted[2], C.muted[3])
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function(s)
		s.edge:SetVertexColor(A[1], A[2], A[3], 0.45)
		GameTooltip:Hide()
	end)
	b:SetScript("OnClick", function(s)
		local info = B.BankBuyInfo()
		if not info then return end
		if GetMoney and info.cost > GetMoney() then
			print("|cff5cabffOptix Bags:|r you need " .. Coins(info.cost) .. " to buy the next bank slot.")
			return
		end
		local f = BuyBox()
		f.text:SetText("Buy another bank slot for " .. Coins(info.cost) .. "?")
		f:Show()
	end)
	win.buyButton = b
	return b
end

-- dim what doesn't match the search, or isn't in the bag being pointed at
function B.Dim()
	for _, win in ipairs({ B.bags, B.bank }) do
		if win and win.shown then
			for _, w in ipairs(win.shown) do
				local e = w.optixEntry
				local on = true
				if B.find and B.find ~= "" then
					local n = e and e.link and ItemName(e.link)
					on = n and n:lower():find(B.find, 1, true) and true or false
				end
				if B.hl ~= nil and e and e.bag ~= B.hl then on = false end
				w:SetAlpha(on and 1 or 0.22)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Refreshing (a little after the game's updates settle)
---------------------------------------------------------------------------
local queued
function B.Refresh()
	if queued then return end
	queued = true
	C_Timer.After(0.05, function()
		queued = false
		if B.bags and B.bags:IsShown() then pcall(B.Layout, B.bags) end
		if B.bank and B.bank:IsShown() then pcall(B.Layout, B.bank) end
	end)
end

function B.Sort(kind)
	if kind == "bank" then
		if CC.SortBankBags then CC.SortBankBags() end
	elseif CC.SortBags then
		CC.SortBags()
	end
end

-- whose bags: every character remembered on this account
function B.PickChar(anchor, win)
	local items = {}
	for key, c in pairs(B.db.chars or {}) do
		local cc = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
		local hex = cc and string.format("|cff%02x%02x%02x", floor(cc.r * 255), floor(cc.g * 255), floor(cc.b * 255)) or ""
		items[#items + 1] = { value = key, text = hex .. (c.name or key) .. "|r  " .. (c.realm or ""), sort = (key == Me()) and "" or key }
	end
	table.sort(items, function(a, b) return a.sort < b.sort end)
	K:OpenPopup(anchor, items, B.viewing or Me(), function(v)
		B.viewing = (v ~= Me()) and v or nil
		B.Refresh()
	end)
end

-- the bank window away from the banker: what it held when you were last there
function B.ToggleBankView()
	if not B.bank then return end
	if B.bank:IsShown() then B.bank:Hide() else B.bank:Show() end
	if B.bags and B.bags.bankChip then B.bags.bankChip:SetOn(B.bank:IsShown()) end
end

---------------------------------------------------------------------------
-- The game's own bag and bank windows: kept, out of sight; ours follow them
---------------------------------------------------------------------------
local hider = CreateFrame("Frame")
hider:Hide()
local function GameBagFrames()
	local t = {}
	if ContainerFrameCombinedBags then t[#t + 1] = ContainerFrameCombinedBags end
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f then t[#t + 1] = f end
	end
	return t
end
function B.GameBagsOpen()
	for _, f in ipairs(GameBagFrames()) do
		if f:IsShown() then
			local id = f.GetBagID and f:GetBagID() or f:GetID()
			if id == nil or not IsBank(id) then return true end
		end
	end
	return false
end
local function Sync()
	if not B.bags then return end
	if GetTime() < (B.syncSkipUntil or 0) then return end   -- (a bag key press just decided it)
	local open = B.GameBagsOpen()
	if open and not B.bags:IsShown() then B.bags:Show()
	elseif not open and B.bags:IsShown() and not B.keepOpen then B.bags:Hide() end
end
function B.TakeOver()
	if B.took then return end
	B.took = true
	-- (out of sight their own OnShow and OnHide never run, so ours follow their Show and Hide)
	local function later() C_Timer.After(0, Sync) end
	for _, f in ipairs(GameBagFrames()) do
		f:SetParent(hider)
		hooksecurefunc(f, "Show", later)
		hooksecurefunc(f, "Hide", later)
		hooksecurefunc(f, "SetShown", later)
	end
	-- the bag key (and the backpack button): toggles our window by what you see, whatever the game's
	-- hidden bag frames think. (Optix never opens or closes the game's bag frames itself: doing that
	-- from addon code leaves Optix's mark on them, and the game's Escape menu then gets blocked.)
	local function toggled()
		if not B.bags then return end
		local was = B.bags:IsShown()
		B.syncSkipUntil = GetTime() + 0.1
		if was then B.bags:Hide() else B.bags:Show() end
	end
	for _, fn in ipairs({ "ToggleAllBags", "ToggleBackpack" }) do
		if type(_G[fn]) == "function" then hooksecurefunc(fn, toggled) end
	end
	-- the game's bank window never opens (the banker's own events open ours instead), so it
	-- doesn't take a place among the windows and push the others aside
	if BankFrame then
		BankFrame:UnregisterAllEvents()
		BankFrame:SetParent(hider)
	end
end
function B.BankOpened()
	B.atBank = true
	B.SaveBank()
	for _, bag in ipairs(B.BankIDs()) do for sl = 1, NumSlots(bag) do Slot(bag, sl, B.bank.content) end end
	if B.bags and not B.bags:IsShown() then B.bags:Show() end
	B.bank:Show()
	B.Refresh()
end
function B.BankClosed()
	B.atBank = false
	if B.bank and B.bank:IsShown() then B.bank:Hide() end
	B.Refresh()
end

-- Optix's own ways in (/optix bags, the Titan button): just our window
function B.Toggle()
	if not B.bags then return end
	if B.bags:IsShown() then B.bags:Hide() else B.bags:Show() end
end

-- /optix bags debug: what the game says about every container (written out on /reload)
function B.Debug()
	local out = {}
	local en = {}
	for k, v in pairs(BI) do en[#en + 1] = k .. "=" .. tostring(v) end
	table.sort(en)
	out[#out + 1] = "BagIndex: " .. table.concat(en, ", ")
	out[#out + 1] = "NUM_BAG_SLOTS=" .. tostring(NUM_BAG_SLOTS) .. " NUM_REAGENTBAG_SLOTS=" .. tostring(NUM_REAGENTBAG_SLOTS)
		.. " NUM_BANKBAGSLOTS=" .. tostring(NUM_BANKBAGSLOTS) .. " BANK_CONTAINER=" .. tostring(BANK_CONTAINER) .. " atBank=" .. tostring(B.atBank)
	out[#out + 1] = "mine: bags " .. table.concat(B.BagIDs(), ",") .. "  bank " .. table.concat(B.BankIDs(), ",")
	for id = -5, 20 do
		local n = NumSlots(id)
		if n and n > 0 then
			local name = CC.GetBagName and select(2, pcall(CC.GetBagName, id)) or "?"
			local inv = BagInv(id)
			local items, first = 0, {}
			for s = 1, n do
				local i = SlotInfo(id, s)
				if i then
					items = items + 1
					if #first < 3 and i.link then first[#first + 1] = (i.link:match("%[(.-)%]") or "?") end
				end
			end
			out[#out + 1] = string.format("bag %d: %d slots, %d items, fam %s, inv %s, name %s, first: %s", id, n, items,
				tostring(Family(id)), tostring(inv), tostring(name), table.concat(first, " / "))
		end
	end
	OptixDevDump = OptixDevDump or {}
	OptixDevDump["bags debug"] = out
	print("|cff5cabffOptix Bags:|r noted every container. /reload to write it out.")
end

---------------------------------------------------------------------------
-- Bagnon: Optix Bags takes over; a note (once a session) offers to turn Bagnon off
---------------------------------------------------------------------------
local BAGNON = { "Bagnon", "Bagnon_Config", "Bagnon_GuildBank", "Bagnon_VoidStorage", "BagBrother" }
local function Loaded(n)
	local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	return f and f(n)
end
function B.BagnonNote()
	if not Loaded("Bagnon") or B.db.bagnonOK then return end
	local f = CreateFrame("Frame", "OptixBagsBagnon", UIParent)
	f:SetSize(400, 150)
	f:SetPoint("CENTER", 0, 140)
	f:SetFrameStrata("DIALOG")
	f:EnableMouse(true)
	K:SkinPanel(f, { accent = A, radius = 12, glow = false })
	local t = K:Text(f, "head", 15, C.text)
	t:SetPoint("TOP", 0, -18)
	t:SetText("Optix Bags is ready")
	local n = K:Text(f, "body", 12, C.muted)
	n:SetPoint("TOP", t, "BOTTOM", 0, -10)
	n:SetWidth(360)
	n:SetJustifyH("CENTER")
	n:SetText("Bagnon is still on, so both will open with your bags. Turn Bagnon off to use Optix Bags alone (the game reloads).")
	local off = K:Button(f, "Turn Bagnon off", function()
		local dis = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn
		for _, a in ipairs(BAGNON) do pcall(dis, a) end
		ReloadUI()
	end, 150, true)
	off:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 16)
	local later = K:Button(f, "Not now", function() f:Hide() end, 150)
	later:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 16)
	f:Show()
end

---------------------------------------------------------------------------
-- Settings and start-up
---------------------------------------------------------------------------
local DEFAULTS = { enabled = true, columns = 10, slot = 36, allEmpty = false, hidden = {}, pos = {}, chars = {} }
local function Merge(t, d)
	for k, v in pairs(d) do
		if t[k] == nil then t[k] = type(v) == "table" and {} or v end
	end
	return t
end
function B.Apply()
	B.size = B.db.slot
	for _, b in pairs(buttons) do b:SetSize(B.size, B.size) end
	B.Refresh()
end

---------------------------------------------------------------------------
-- The guild bank: what the open tab is worth (and every tab you've opened this visit), and stack
-- prices on its item tooltips, the same as Optix Bags
---------------------------------------------------------------------------
local GB_SLOTS = 98
local gbSeen = {}         -- [tab] = worth, for tabs opened this visit
local function GuildOpen() return GuildBankFrame and GuildBankFrame:IsShown() end
local function GuildTab()
	return GetCurrentGuildBankTab and GetCurrentGuildBankTab() or 1
end
-- a guild bank slot button's item, in the shape B.Worth and the tooltip lines expect
function B.GuildSlotEntry(owner)
	if not GuildOpen() then return nil end
	local col = owner.GetParent and owner:GetParent()
	if not (col and col.GetParent and col:GetParent() == GuildBankFrame) then return nil end
	local slot = owner.GetID and owner:GetID()
	if not slot or slot < 1 then return nil end
	local tab = GuildTab()
	local link = GetGuildBankItemLink and GetGuildBankItemLink(tab, slot)
	if not link then return nil end
	local _, n = GetGuildBankItemInfo(tab, slot)
	return { link = link, count = n or 1 }
end
local function GuildItems(tab)
	local out, any = {}, false
	for i = 1, GB_SLOTS do
		local link = GetGuildBankItemLink and GetGuildBankItemLink(tab, i)
		if link then
			any = true
			local _, n, _, _, q = GetGuildBankItemInfo(tab, i)
			out[#out + 1] = { link = link, count = n or 1, quality = q }
		end
	end
	return out, any
end
local gb
local function GuildWidget()
	if gb or not GuildBankFrame then return gb end
	gb = CreateFrame("Button", nil, GuildBankFrame)
	gb:SetHeight(18)
	gb:SetPoint("BOTTOM", GuildBankFrame, "BOTTOM", 0, 6)
	gb:SetFrameLevel(GuildBankFrame:GetFrameLevel() + 20)
	gb.text = K:Text(gb, "med", 12, C.muted)
	gb.text:SetPoint("CENTER")
	gb:SetScript("OnEnter", function(s)
		local cur = gbSeen[GuildTab()]
		if not cur then return end
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		GameTooltip:SetText("What the guild bank is worth", 1, 1, 1)
		GameTooltip:AddDoubleLine("This tab on the auction house", Short(cur.ah), C.text[1], C.text[2], C.text[3], 1, 1, 1)
		GameTooltip:AddDoubleLine("This tab sold to a vendor", Short(cur.vendor), C.text[1], C.text[2], C.text[3], 1, 1, 1)
		local tabs, total, n = {}, 0, 0
		for t, w in pairs(gbSeen) do tabs[#tabs + 1] = t; total = total + w.ah; n = n + 1 end
		if n > 1 then
			table.sort(tabs)
			GameTooltip:AddLine(" ")
			for _, t in ipairs(tabs) do
				local nm = GetGuildBankTabInfo and GetGuildBankTabInfo(t) or ("Tab " .. t)
				GameTooltip:AddDoubleLine(nm, Short(gbSeen[t].ah), C.muted[1], C.muted[2], C.muted[3], 1, 1, 1)
			end
			GameTooltip:AddDoubleLine("Tabs opened this visit", Short(total), C.text[1], C.text[2], C.text[3], 1, 1, 1)
		end
		if #cur.top > 0 then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Most valuable on this tab", C.muted[1], C.muted[2], C.muted[3])
			for k = 1, math.min(8, #cur.top) do
				local st = cur.top[k]
				local r, g, b = Quality(st.q)
				GameTooltip:AddDoubleLine((st.n > 1 and (st.n .. " × ") or "") .. st.name, Short(st.v), r, g, b, 1, 1, 1)
			end
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Auction prices from your last Auctionator scan. Open a tab to count it in the total.", C.muted[1], C.muted[2], C.muted[3], true)
		if cur.unpriced > 0 then
			GameTooltip:AddLine(cur.unpriced .. (cur.unpriced == 1 and " item has" or " items have") .. " no auction price.", C.muted[1], C.muted[2], C.muted[3], true)
		end
		GameTooltip:Show()
	end)
	gb:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return gb
end
function B.GuildUpdate()
	if not GuildOpen() then return end
	local w = GuildWidget()
	if not w then return end
	if GuildBankFrame.mode and GuildBankFrame.mode ~= "bank" then w:Hide() return end
	local tab = GuildTab()
	local items, any = GuildItems(tab)
	if any then gbSeen[tab] = B.Worth(items) end
	local cur = gbSeen[tab]
	if not cur then w:Hide() return end
	local label = (Auctionator and Auctionator.API and Auctionator.API.v1) and "This tab  |cff8fa3c7AH|r  " .. Short(cur.ah)
		or "This tab  |cff8fa3c7Vendor|r  " .. Short(cur.vendor)
	w.text:SetText(label)
	w:SetWidth(w.text:GetStringWidth() + 4)
	w:Show()
end
local gev = CreateFrame("Frame")
for _, e in ipairs({ "GUILDBANKBAGSLOTS_CHANGED", "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED",
	"PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }) do
	pcall(gev.RegisterEvent, gev, e)
end
gev:SetScript("OnEvent", function(_, event)
	if event == "GUILDBANKFRAME_CLOSED" then wipe(gbSeen) return end
	-- (the guild bank fills its slots a moment after it opens or changes tab)
	C_Timer.After(0.3, function() pcall(B.GuildUpdate) end)
end)
-- switching to a tab the game already has doesn't always say GUILDBANKBAGSLOTS_CHANGED
if SetCurrentGuildBankTab then
	hooksecurefunc("SetCurrentGuildBankTab", function() C_Timer.After(0.3, function() pcall(B.GuildUpdate) end) end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, a1, a2)
	if event == "ADDON_LOADED" then
		if a1 ~= ADDON then return end
		OptixBagsDB = Merge(OptixBagsDB or {}, DEFAULTS)
		B.db = OptixBagsDB
		B.size = B.db.slot
	elseif event == "PLAYER_LOGIN" then
		if not B.db or not B.db.enabled then return end
		B.on = true
		B.bags = Window("bags")
		B.bank = Window("bank")
		B.TakeOver()
		-- make the buttons for your bags now, out of combat
		for _, bag in ipairs(B.BagIDs()) do for s = 1, NumSlots(bag) do Slot(bag, s, B.bags.content) end end
		B.SaveBags()
		for _, e in ipairs({ "BAG_UPDATE", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY",
			"PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED", "GET_ITEM_INFO_RECEIVED", "QUEST_ACCEPTED",
			"UNIT_QUEST_LOG_CHANGED", "PLAYER_REGEN_ENABLED", "BAG_CONTAINER_UPDATE", "PLAYER_EQUIPMENT_CHANGED",
			"BANKFRAME_OPENED", "BANKFRAME_CLOSED", "CURSOR_CHANGED" }) do
			pcall(ev.RegisterEvent, ev, e)
		end
		C_Timer.After(3, B.BagnonNote)
	elseif B.on then
		if event == "CURSOR_CHANGED" then
			-- the bag you were holding was put down (or dropped back)
			if B.draggingBag and not (CursorHasItem and CursorHasItem()) then B.draggingBag = nil; B.Refresh() end
			return
		end
		if event == "BANKFRAME_OPENED" then B.BankOpened() return end
		if event == "BANKFRAME_CLOSED" then B.BankClosed() return end
		if event == "PLAYER_REGEN_ENABLED" then
			pending, B.afterCombat = false, false
			B.Refresh()
			return
		end
		if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_MONEY" then B.SaveBags() end
		if (event == "PLAYERBANKSLOTS_CHANGED" or event == "BAG_UPDATE_DELAYED") and B.atBank then B.SaveBank() end
		B.Refresh()
	end
end)
