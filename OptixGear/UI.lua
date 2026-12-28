-- Optix Gear Inspector: the window
-- One row per slot: what you're wearing, the best thing in your bags for it,
-- how much better that is for your spec, which stats change, and a button to
-- put it on. "Equip all" puts on every upgrade at once. Picking up something
-- better shows a small note with its own Equip button.
local ADDON, ns = ...
local G = ns.G
local I = G.Items
local A = G.Advisor
local UI = {}
G.UI = UI

local K = OptixKit
local W, ROW, PAD = 700, 40, 14
local HEAD = 56              -- the window's header band
local TOP = HEAD + 72        -- where the list starts
local LINE = { 0.612, 0.816, 1, 0.08 }
local GOOD, BAD, DIM = { 0.45, 0.88, 0.6 }, { 1, 0.48, 0.42 }, K.C.dim

local function Text(parent, size, r, g, b)
	local t = K:Text(parent, "body", size or 12, { r or 0.902, g or 0.929, b or 0.973 })
	t:SetWordWrap(false)
	return t
end

-- the night-sky panel (menus and the upgrade note); the window itself gets a header too
local function Panel(f, opts)
	K:SkinPanel(f, opts or { accent = G.ACCENT, radius = 8, stars = false, glow = false })
end

-- rounded button; b.bg:SetColorTexture(r, g, b, a) still works (it tints)
local function Btn(parent, label, w, h, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h or 22)
	local bg = K:Round(b, "BACKGROUND", "Fill8", G.ACCENT[1], G.ACCENT[2], G.ACCENT[3], 0.22)
	bg:SetAllPoints()
	bg.SetColorTexture = function(self, r, g, bb, a) self:SetVertexColor(r, g, bb, a or 1) end
	b.bg = bg
	local edge = K:Round(b, "BORDER", "Edge8", G.ACCENT[1], G.ACCENT[2], G.ACCENT[3], 0.3)
	edge:SetAllPoints()
	b.edge = edge
	local hl = K:Round(b, "HIGHLIGHT", "Fill8", 1, 1, 1, 0.07)
	hl:SetAllPoints()
	b.text = K:Text(b, "med", 12)
	b.text:SetWordWrap(false)
	b.text:SetPoint("CENTER")
	b.text:SetText(label)
	b:SetScript("OnClick", onClick)
	b.SetEnabledLook = function(self, on)
		self:SetEnabled(on)
		self.bg:SetColorTexture(G.ACCENT[1], G.ACCENT[2], G.ACCENT[3], on and 0.22 or 0.06)
		self.text:SetTextColor(on and 0.92 or 0.45, on and 0.94 or 0.47, on and 0.97 or 0.5)
	end
	return b
end

local function QualityColor(item)
	local q = item and item.quality
	local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c then return c.r, c.g, c.b end
	return 0.92, 0.94, 0.97
end

local function ItemName(link)
	return link and link:match("%[(.-)%]") or ""
end

local function ShowItemTip(owner, item)
	if not item then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	local wh = item.where
	if wh and wh[1] == "inv" then
		GameTooltip:SetInventoryItem("player", wh[2])
	elseif wh then
		GameTooltip:SetBagItem(wh[1], wh[2])
	else
		GameTooltip:SetHyperlink(item.link)
	end
	GameTooltip:Show()
end

UI.Text, UI.Btn, UI.Panel, UI.QualityColor, UI.ItemName = Text, Btn, Panel, QualityColor, ItemName
UI.W, UI.PAD, UI.GOOD, UI.BAD, UI.DIM, UI.LINE, UI.TOP, UI.HEAD = W, PAD, GOOD, BAD, DIM, LINE, TOP, HEAD

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function ItemCell(parent)
	local c = CreateFrame("Button", nil, parent)
	c:SetSize(220, ROW - 6)
	c.icon = c:CreateTexture(nil, "ARTWORK")
	c.icon:SetSize(ROW - 8, ROW - 8)
	c.icon:SetPoint("LEFT")
	c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	c.name = Text(c, 12)
	c.name:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 6, -2)
	c.name:SetPoint("RIGHT", c, "RIGHT", 0, 0)
	c.name:SetJustifyH("LEFT")
	c.sub = Text(c, 11, DIM[1], DIM[2], DIM[3])
	c.sub:SetPoint("BOTTOMLEFT", c.icon, "BOTTOMRIGHT", 6, 2)
	c:SetScript("OnEnter", function(self) ShowItemTip(self, self.item) end)
	c:SetScript("OnLeave", function() GameTooltip:Hide() end)
	c.Set = function(self, item, score, empty)
		self.item = item
		if item then
			self.icon:SetTexture(item.icon or 134400)
			self.icon:SetDesaturated(false)
			self.name:SetText(ItemName(item.link))
			self.name:SetTextColor(QualityColor(item))
			if item.inBank then
				self.sub:SetText(string.format("|cffffd27ain your bank|r  score %.1f", score or 0))
			else
				self.sub:SetText(string.format("score %.1f", score or 0))
			end
		else
			self.icon:SetTexture(134400)
			self.icon:SetDesaturated(true)
			self.name:SetText(empty or "empty")
			self.name:SetTextColor(DIM[1], DIM[2], DIM[3])
			self.sub:SetText("")
		end
	end
	return c
end

local function NewRow(f, i)
	local r = CreateFrame("Frame", nil, f.body)
	r:SetSize(W - 2 * PAD, ROW)
	r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
	r.line = r:CreateTexture(nil, "BACKGROUND")
	r.line:SetColorTexture(LINE[1], LINE[2], LINE[3], LINE[4])
	r.line:SetPoint("BOTTOMLEFT"); r.line:SetPoint("BOTTOMRIGHT"); r.line:SetHeight(1)
	r.slot = Text(r, 11, DIM[1], DIM[2], DIM[3])
	r.slot:SetPoint("LEFT", 0, 0)
	r.slot:SetWidth(62)
	r.slot:SetJustifyH("LEFT")
	r.cur = ItemCell(r)
	r.cur:SetPoint("LEFT", 64, 0)
	r.cur:SetWidth(190)
	r.arrow = Text(r, 14, DIM[1], DIM[2], DIM[3])
	r.arrow:SetPoint("LEFT", r.cur, "RIGHT", 4, 0)
	r.arrow:SetText(">")
	r.best = ItemCell(r)
	r.best:SetPoint("LEFT", r.arrow, "RIGHT", 6, 0)
	r.best:SetWidth(190)
	r.gain = Text(r, 13)
	r.gain:SetPoint("TOPRIGHT", r, "TOPRIGHT", -72, -4)
	r.gain:SetJustifyH("RIGHT")
	r.stats = Text(r, 10, DIM[1], DIM[2], DIM[3])
	r.stats:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -72, 5)
	r.stats:SetPoint("LEFT", r.best, "RIGHT", 4, 0)
	r.stats:SetJustifyH("RIGHT")
	r.equip = Btn(r, "Equip", 60, 22, function(self) UI:EquipRow(self:GetParent().data) end)
	r.equip:SetPoint("RIGHT", 0, 0)
	r.stats:SetPoint("BOTTOMRIGHT", r.equip, "BOTTOMLEFT", -8, -4)
	r.gain:SetPoint("TOPRIGHT", r.equip, "TOPLEFT", -8, 6)
	return r
end

local function StatLine(diff)
	if not diff then return "" end
	local parts = {}
	for i = 1, math.min(4, #diff) do
		local d = diff[i]
		local label = I.LABELS[d.key] or d.key
		local v = d.diff
		local s = (math.abs(v - math.floor(v)) > 0.05) and string.format("%+.1f", v) or string.format("%+d", v)
		local c = d.effect >= 0 and "|cff5cdb6b" or "|cffff6b59"
		if d.effect == 0 then c = "|cff8a93a6" end
		parts[#parts + 1] = c .. s .. " " .. label .. "|r"
	end
	return table.concat(parts, "  ")
end

function UI:Create()
	if self.f then return end
	local f = CreateFrame("Frame", "OptixGearFrame", UIParent)
	self.f = f
	f:SetSize(W, 200)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(s)
		s:StopMovingOrSizing()
		local p, _, rp, x, y = s:GetPoint()
		G.db.point = { p, rp, x, y }
	end)
	local p = G.db.point
	f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	local head = K:SkinWindow(f, { accent = G.ACCENT, title = "Gear Inspector", head = HEAD })
	if K.EscapeClose then K:EscapeClose(f) end
	f.title = head.title
	-- two views: what's in your bags, and best in slot with where to get it
	f.tabs = {}
	for i, t in ipairs({ { "bags", "Bags & bank" }, { "bis", "Best in slot" } }) do
		local b = Btn(head, t[2], 110, 26, function()
			G.db.tab = t[1]
			UI:Render()
		end)
		b.key = t[1]
		b:SetPoint("RIGHT", head.close, "LEFT", -12 - (2 - i) * 116, 0)
		f.tabs[i] = b
	end

	-- what you're scored for, and the choice of play style
	f.styleBtn = Btn(f, "", 260, 26, function(self) UI:StyleMenu(self) end)
	f.styleBtn:SetPoint("TOPLEFT", PAD, -HEAD - 12)
	f.styleBtn.text:ClearAllPoints()
	f.styleBtn.text:SetPoint("LEFT", 8, 0)
	f.auto = Text(f, 11, DIM[1], DIM[2], DIM[3])
	f.auto:SetPoint("LEFT", f.styleBtn, "RIGHT", 8, 0)
	f.auto:SetWidth(W - 2 * PAD - 260 - 8 - 150)
	f.auto:SetJustifyH("LEFT")
	f.note = Text(f, 11, 0.75, 0.79, 0.86)
	f.note:SetPoint("TOPLEFT", f.styleBtn, "BOTTOMLEFT", 0, -6)
	f.note:SetWidth(W - 2 * PAD)
	f.note:SetJustifyH("LEFT")
	f.note:SetWordWrap(true)

	f.all = Btn(f, "Equip all", 130, 26, function() UI:EquipAll() end)
	f.all:SetPoint("TOPRIGHT", -PAD, -HEAD - 12)
	-- "Show all slots": a plain toggle in the bottom right (its whole label clicks)
	f.showAll = CreateFrame("Button", nil, f)
	f.showAll:SetSize(110, 18)
	f.showAll:SetPoint("BOTTOMRIGHT", -PAD, 6)
	f.showAll.box = f.showAll:CreateTexture(nil, "ARTWORK")
	f.showAll.box:SetSize(12, 12)
	f.showAll.box:SetPoint("LEFT", 0, 0)
	f.showAll.boxEdge = f.showAll:CreateTexture(nil, "BORDER")
	f.showAll.boxEdge:SetSize(14, 14)
	f.showAll.boxEdge:SetPoint("CENTER", f.showAll.box)
	f.showAll.boxEdge:SetColorTexture(1, 1, 1, 0.35)
	f.showAll.text = Text(f.showAll, 11, DIM[1], DIM[2], DIM[3])
	f.showAll.text:SetPoint("LEFT", f.showAll.box, "RIGHT", 6, 0)
	f.showAll.text:SetText("Show all slots")
	f.showAll:SetScript("OnClick", function()
		G.db.showAll = not G.db.showAll
		UI:Render()
	end)

	f.body = CreateFrame("Frame", nil, f)
	f.body:SetPoint("TOPLEFT", PAD, -TOP)
	f.body:SetSize(W - 2 * PAD, ROW)
	f.empty = Text(f.body, 12, DIM[1], DIM[2], DIM[3])
	f.empty:SetPoint("TOPLEFT", 0, -8)
	f.empty:SetWidth(W - 2 * PAD)
	f.empty:SetJustifyH("LEFT")
	f.empty:SetWordWrap(true)
	f.rows = {}
	f.foot = Text(f, 10, DIM[1], DIM[2], DIM[3])
	f.foot:SetPoint("BOTTOMLEFT", PAD, 8)
	f.foot:SetPoint("RIGHT", f, "RIGHT", -PAD - 120, 0)
	f.foot:SetJustifyH("LEFT")
	f.foot:SetText("Scores weigh each stat for your play style. Hover an item to see it. Shift-hover compares.")
	f:Hide()
	self:CreateToast()
end

function UI:Toggle()
	self:Create()
	if self.f:IsShown() then self.f:Hide() else self:Render(); self.f:Show() end
end

function UI:Render()
	local f = self.f
	if not f then return end
	local bis = G.db.tab == "bis"
	for _, b in ipairs(f.tabs) do
		local on = (b.key == "bis") == bis
		b.bg:SetColorTexture(G.ACCENT[1], G.ACCENT[2], G.ACCENT[3], on and 0.32 or 0.05)
		b.edge:SetVertexColor(G.ACCENT[1], G.ACCENT[2], G.ACCENT[3], on and 0.6 or 0.18)
		b.text:SetTextColor(on and 1 or 0.6, on and 1 or 0.64, on and 1 or 0.72)
	end
	self:RenderHeader()
	f.body:SetShown(not bis)
	f.all:SetShown(not bis)
	f.showAll:SetShown(not bis)
	f.foot:SetShown(not bis)
	if self.bis then self.bis:SetShown(bis) end
	if bis then
		self:RenderBis()
	else
		self:RenderBags()
	end
end

function UI:RenderHeader()
	local f = self.f
	local style = G.Weights:Current()
	f.styleBtn.text:SetText("Scoring for: |cffffffff" .. (style.title or "?") .. "|r  v")
	if G.cdb.style then
		local s = G.Weights.styles[select(2, UnitClass("player"))]
		f.auto:SetText("your choice (talents say " .. ((s and s[style.auto]) or {}).title .. ")")
	elseif style.tree then
		f.auto:SetText("from your talents: " .. style.tree)
	else
		f.auto:SetText("no talents yet: the usual leveling style")
	end
	f.note:SetText(style.note or "")
end

function UI:RenderBags()
	local f = self.f
	local style = A.style or G.Weights:Current()
	if G.db.showAll then
		f.showAll.box:SetColorTexture(G.ACCENT[1], G.ACCENT[2], G.ACCENT[3], 1)
		f.showAll.text:SetTextColor(0.92, 0.94, 0.97)
	else
		f.showAll.box:SetColorTexture(0.05, 0.055, 0.065, 1)
		f.showAll.text:SetTextColor(DIM[1], DIM[2], DIM[3])
	end

	local list = G.db.showAll and A.rows or A.upgrades
	local n = 0
	for i, data in ipairs(list) do
		n = i
		local r = f.rows[i] or NewRow(f, i)
		f.rows[i] = r
		r.data = data
		r.slot:SetText(data.name or "")
		r.cur:Set(data.cur, data.curScore, data.cur == nil and "nothing worn" or nil)
		if data.weapons and data.cur2 then
			r.cur.name:SetText(ItemName(data.cur and data.cur.link) .. " + " .. ItemName(data.cur2.link))
		end
		if data.best then
			r.best:Set(data.best, data.bestScore)
			if data.weapons then
				if data.best2 then
					r.best.name:SetText(ItemName(data.best.link) .. " + " .. ItemName(data.best2.link))
				elseif data.two and data.cur2 then
					r.best.sub:SetText(string.format("score %.1f  |cff8a93a6(two-hander: off hand comes off)|r", data.bestScore))
				end
			end
			local pct = data.pct and string.format("  (%+.0f%%)", data.pct) or ""
			r.gain:SetText(string.format("%+.1f%s", data.gain, pct))
			r.gain:SetTextColor(GOOD[1], GOOD[2], GOOD[3])
			r.stats:ClearAllPoints()
			r.stats:SetPoint("LEFT", r.best, "RIGHT", 4, 0)
			r.stats:SetPoint("BOTTOMRIGHT", r.equip, "BOTTOMLEFT", -8, -4)
			r.stats:SetJustifyH("RIGHT")
			r.stats:SetText(StatLine(data.diff))
			local can = A.CanEquip(data)
			r.equip.text:SetText(can and "Equip" or "In bank")
			r.equip:SetEnabledLook(can and not InCombatLockdown())
			r.equip:Show()
			r.arrow:Show()
			r.best:Show()
		else
			r.best:Hide()
			r.arrow:Hide()
			r.stats:ClearAllPoints()
			r.stats:SetPoint("LEFT", r.cur, "RIGHT", 16, 0)
			r.stats:SetPoint("RIGHT", r.equip, "LEFT", -8, 0)
			r.stats:SetJustifyH("LEFT")
			r.gain:SetText("")
			r.stats:SetText(data.hiddenBy and "|cff8a93a6changes with Weapons above|r"
				or data.cur and "|cff8a93a6nothing better in your bags|r" or "")
			r.equip:Hide()
		end
		r:Show()
	end
	for i = n + 1, #f.rows do f.rows[i]:Hide() end
	if n == 0 then
		f.empty:SetText(G.db.showAll and "Nothing to show yet." or
			"Nothing in your bags or bank beats what you're wearing for " .. (style.title or "your spec") ..
			". Loot something and it shows up here (tick \"Show all slots\" to see every slot).")
		f.empty:Show()
	else
		f.empty:Hide()
	end
	f:SetHeight(TOP + math.max(1, n) * ROW + (n == 0 and 30 or 0) + 34)
	local ups = 0
	for _, r in ipairs(A.upgrades) do if A.CanEquip(r) then ups = ups + 1 end end
	local B = G.Bank
	if B and G.db.bank ~= false then
		if B.open then
			f.foot:SetText("Your bank is open: anything better in it can be put on from here.")
		elseif B:Known() then
			f.foot:SetText("Bank gear as of your last visit (" .. (B:Age() or "?") .. "). Visit a banker to put it on.")
		else
			f.foot:SetText("Visit a banker once and Gear Inspector checks your bank too.")
		end
	end
	f.all.text:SetText(ups > 0 and ("Equip all (" .. ups .. ")") or "Equip all")
	f.all:SetEnabledLook(ups > 0 and not InCombatLockdown())
	if self.toast and self.toast:IsShown() and self.toast.row then
		self.toast.equip:SetEnabledLook(not InCombatLockdown())
	end
end

function UI:EquipRow(data)
	if A:Equip(data) then C_Timer.After(0.4, function() G:Refresh(true) end) end
end

function UI:EquipAll()
	A:EquipAll()
	if self.toast then self.toast:Hide() end
end

-- the play style menu
function UI:StyleMenu(owner)
	local m = self.menu
	if not m then
		m = CreateFrame("Frame", nil, self.f)
		m:SetFrameStrata("DIALOG")
		Panel(m)
		m.items = {}
		self.menu = m
	end
	if m:IsShown() then m:Hide() return end
	local choices = G.Weights:Choices()
	table.insert(choices, 1, { key = false, title = "Follow my talents" })
	for i, c in ipairs(choices) do
		local b = m.items[i]
		if not b then
			b = Btn(m, "", 240, 22)
			b.bg:SetColorTexture(0, 0, 0, 0)
			b.text:ClearAllPoints()
			b.text:SetPoint("LEFT", 8, 0)
			b:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 22)
			m.items[i] = b
		end
		local cur = (c.key == false and not G.cdb.style) or (c.key and G.cdb.style == c.key)
		b.text:SetText((cur and "|cff5cabff> |r" or "   ") .. c.title)
		b:SetScript("OnClick", function()
			G.cdb.style = c.key or nil
			m:Hide()
			G:Refresh(true)
			if G.db.tab == "bis" then UI:Render() end
		end)
		b:Show()
	end
	for i = #choices + 1, #m.items do m.items[i]:Hide() end
	m:SetSize(242, #choices * 22 + 2)
	m:ClearAllPoints()
	m:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
	m:Show()
end

---------------------------------------------------------------------------
-- "Upgrade found"
---------------------------------------------------------------------------
local seen = {}

function UI:CreateToast()
	local t = CreateFrame("Frame", "OptixGearToast", UIParent)
	self.toast = t
	t:SetSize(420, 68)
	t:SetPoint("TOP", UIParent, "TOP", 0, -140)
	t:SetFrameStrata("HIGH")
	Panel(t, { accent = G.ACCENT, radius = 12, glowW = 220, glowH = 100 })
	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetSize(44, 44)
	t.icon:SetPoint("LEFT", 12, 0)
	t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	t.head = Text(t, 11, G.ACCENT[1], G.ACCENT[2], G.ACCENT[3])
	t.head:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 10, 1)
	t.head:SetWidth(236)
	t.head:SetJustifyH("LEFT")
	t.name = Text(t, 13)
	t.name:SetPoint("LEFT", t.icon, "RIGHT", 10, 0)
	t.name:SetWidth(236)
	t.name:SetJustifyH("LEFT")
	t.gain = Text(t, 11, GOOD[1], GOOD[2], GOOD[3])
	t.gain:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 10, -1)
	t.gain:SetWidth(236)
	t.gain:SetJustifyH("LEFT")
	t.equip = Btn(t, "Equip", 66, 26, function()
		local r = t.row
		t:Hide()
		if r then A:Locate(r); UI:EquipRow(r) end
	end)
	t.equip:SetPoint("RIGHT", -36, 8)
	local x = K:CloseButton(t, 20)
	x:SetPoint("TOPRIGHT", -6, -6)
	-- "not for me": never suggest this item again (Settings brings them back)
	local no = CreateFrame("Button", nil, t)
	no:SetSize(66, 16)
	no:SetPoint("TOP", t.equip, "BOTTOM", 0, -3)
	no.text = K:Text(no, "body", 11, K.C.dim)
	no.text:SetPoint("CENTER")
	no.text:SetText("Not for me")
	no:SetScript("OnEnter", function()
		no.text:SetTextColor(1, 1, 1)
		GameTooltip:SetOwner(no, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Don't suggest this item again", 1, 1, 1)
		GameTooltip:AddLine("Bring it back under Settings, General.", 0.7, 0.75, 0.85, true)
		GameTooltip:Show()
	end)
	no:SetScript("OnLeave", function() no.text:SetTextColor(K.C.dim[1], K.C.dim[2], K.C.dim[3]); GameTooltip:Hide() end)
	no:SetScript("OnClick", function()
		local r = t.row
		t:Hide()
		if r and r.best and r.best.id then
			G.db.ignore = G.db.ignore or {}
			G.db.ignore[r.best.id] = true
			if G.Soon then G.Soon() end
		end
	end)
	t.notForMe = no
	t.icon:SetScript("OnEnter", nil)
	t:EnableMouse(true)
	t:SetScript("OnEnter", function(self) if self.row then ShowItemTip(self, self.row.best) end end)
	t:SetScript("OnLeave", function() GameTooltip:Hide() end)
	t:Hide()
end

-- remember what's already been offered, so only new finds pop up
function UI:MarkSeen()
	for _, r in ipairs(A.upgrades) do
		if r.best then seen[r.best.link] = true end
	end
end

function UI:MaybeToast()
	if not (G.db.toast and self.toast) then return end
	if A.partial then return end      -- something you wear is still loading; wait for the re-read
	local pick
	for _, r in ipairs(A.upgrades) do
		if r.best and not r.best.inBank and not seen[r.best.link] and (not pick or r.gain > pick.gain) then pick = r end
	end
	self:MarkSeen()
	if not pick then return end
	local t = self.toast
	t.row = pick
	t.icon:SetTexture(pick.best.icon or 134400)
	t.head:SetText("Upgrade found: " .. (pick.name or ""))
	t.name:SetText(ItemName(pick.best.link))
	t.name:SetTextColor(QualityColor(pick.best))
	t.gain:SetText(string.format("%+.1f%s for %s", pick.gain,
		pick.pct and string.format(" (%+.0f%%)", pick.pct) or "", A.style and A.style.title or "you"))
	t.equip:SetEnabledLook(not InCombatLockdown())
	t:Show()
	if t.timer then t.timer:Cancel() end
	t.timer = C_Timer.NewTimer(20, function() t:Hide() end)
end
