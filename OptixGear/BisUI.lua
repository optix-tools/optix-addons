-- Optix Gear Inspector: the Best in slot view
-- For each slot: the best item you can get at your level (or a few levels
-- ahead) from the sources you've switched on, how much it beats what you
-- wear, and where it comes from. Click a slot to fan out its top 3-5 choices,
-- each with its stats, score and source: best in slot isn't always within
-- reach, so the next-best are right there. Right-click a choice you can't get
-- and it drops out of the list (and the next one moves up).
-- Below, where to go: each dungeon or raid and the slots it would upgrade.
local ADDON, ns = ...
local G = ns.G
local I = G.Items
local P = G.Planner
local UI = G.UI

local ROW, SUB = 32, 30
local MAXH = 560   -- the list scrolls past this
local Text, Btn = UI.Text, UI.Btn
local W, PAD, DIM, LINE = UI.W, UI.PAD, UI.DIM, UI.LINE
local IW = W - 2 * PAD - 14   -- (room for the scroll)

local function Quality(q)
	local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c then return c.r, c.g, c.b end
	return 0.92, 0.94, 0.97
end

local function GainText(gain, pct)
	if gain > 0.05 then
		return string.format("|cff5cdb6b%+.1f%s|r", gain, pct and string.format(" (%+.0f%%)", pct) or "")
	elseif gain < -0.05 then
		return string.format("|cffff6b59%+.1f%s|r", gain, pct and string.format(" (%+.0f%%)", pct) or "")
	end
	return "|cff8a93a6same as yours|r"
end

local function ItemTip(owner, it, source, extra)
	if not it then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink("item:" .. it.id)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("|cff5cabffWhere:|r " .. (source or P:Source(it)), 0.9, 0.9, 0.9, true)
	local f = it.fact or {}
	if f.instructions and f.sourceType == "quest_reward" then
		GameTooltip:AddLine(f.instructions, 0.65, 0.68, 0.75, true)
	end
	if extra then GameTooltip:AddLine(extra, 0.6, 0.64, 0.72, true) end
	GameTooltip:Show()
end

local function OnClickItem(it)
	if not it then return end
	local _, link = GetItemInfo(it.id)
	if not link then return end
	if IsModifiedClick and IsModifiedClick("CHATLINK") then ChatEdit_InsertLink(link)
	elseif IsModifiedClick and IsModifiedClick("DRESSUP") then DressUpItemLink(link) end
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function Line(r)
	local l = r:CreateTexture(nil, "BACKGROUND")
	l:SetColorTexture(LINE[1], LINE[2], LINE[3], LINE[4])
	l:SetPoint("BOTTOMLEFT"); l:SetPoint("BOTTOMRIGHT"); l:SetHeight(1)
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.04)
end

local function SlotRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r:SetSize(IW, ROW)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	Line(r)
	r.arrow = Text(r, 12, DIM[1], DIM[2], DIM[3])
	r.arrow:SetPoint("LEFT", 0, 0)
	r.slot = Text(r, 11, DIM[1], DIM[2], DIM[3])
	r.slot:SetPoint("LEFT", 12, 0)
	r.slot:SetWidth(58)
	r.slot:SetJustifyH("LEFT")
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ROW - 6, ROW - 6)
	r.icon:SetPoint("LEFT", 72, 0)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.name = Text(r, 12)
	r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, -1)
	r.name:SetWidth(260)
	r.name:SetJustifyH("LEFT")
	r.src = Text(r, 10, DIM[1], DIM[2], DIM[3])
	r.src:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 6, 1)
	r.src:SetWidth(320)
	r.src:SetJustifyH("LEFT")
	r.gain = Text(r, 12)
	r.gain:SetPoint("TOPRIGHT", r, "TOPRIGHT", -2, -3)
	r.gain:SetJustifyH("RIGHT")
	r.cur = Text(r, 10, DIM[1], DIM[2], DIM[3])
	r.cur:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -2, 3)
	r.cur:SetWidth(180)
	r.cur:SetJustifyH("RIGHT")
	r:SetScript("OnEnter", function(self)
		local d = self.data
		if d and d.best then ItemTip(self, d.best, d.source, "Click to see the top choices for this slot.") end
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnClick", function(self, button)
		local d = self.data
		if not d then return end
		if IsModifiedClick and (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP")) then
			OnClickItem(d.best)
			return
		end
		G.cdb.open = G.cdb.open or {}
		G.cdb.open[d.slot] = not G.cdb.open[d.slot] or nil
		UI:RenderBis()
	end)
	return r
end

local function OptionRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r:SetSize(IW, SUB)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	Line(r)
	local bg = r:CreateTexture(nil, "BACKGROUND", nil, -7)
	bg:SetAllPoints()
	bg:SetColorTexture(1, 1, 1, 0.025)
	r.rank = Text(r, 11, DIM[1], DIM[2], DIM[3])
	r.rank:SetPoint("LEFT", 72, 0)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(SUB - 8, SUB - 8)
	r.icon:SetPoint("LEFT", 90, 0)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.name = Text(r, 11)
	r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 0)
	r.name:SetWidth(230)
	r.name:SetJustifyH("LEFT")
	r.stats = Text(r, 10, 0.72, 0.77, 0.85)
	r.stats:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 6, 0)
	r.stats:SetWidth(300)
	r.stats:SetJustifyH("LEFT")
	r.src = Text(r, 10, DIM[1], DIM[2], DIM[3])
	r.src:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -2, 3)
	r.src:SetWidth(190)
	r.src:SetJustifyH("RIGHT")
	r.gain = Text(r, 11)
	r.gain:SetPoint("TOPRIGHT", r, "TOPRIGHT", -2, -2)
	r.gain:SetJustifyH("RIGHT")
	r:SetScript("OnEnter", function(self)
		local o = self.data
		if o then ItemTip(self, o.item, o.source, "Right-click if you can't get this: it leaves the list and the next one moves up.") end
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnClick", function(self, button)
		local o = self.data
		if not o then return end
		if button == "RightButton" then
			UI:ConfirmSkip(o.item)
			return
		end
		OnClickItem(o.item)
	end)
	return r
end

-- "Leave out Robe of the Void?" before an item goes on the can't-get list.
-- Our own box, not the game's popups: writing to StaticPopupDialogs taints
-- the Escape key, so Escape then fails to stop a cast ("blocked action").
local ask
local function AskBox()
	if ask then return ask end
	local K = OptixKit
	local f = CreateFrame("Frame", "OptixGearConfirm", UIParent)
	f:SetSize(360, 150)
	f:SetPoint("CENTER", 0, 120)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:Hide()
	K:SkinPanel(f, { accent = G.ACCENT, radius = 12, glow = false })
	f.text = K:Text(f, "body", 13, K.C.text)
	f.text:SetPoint("TOP", 0, -20)
	f.text:SetWidth(320)
	f.text:SetJustifyH("CENTER")
	f.note = K:Text(f, "body", 11, K.C.muted)
	f.note:SetPoint("TOP", f.text, "BOTTOM", 0, -10)
	f.note:SetWidth(320)
	f.note:SetJustifyH("CENTER")
	f.note:SetText("It won't be suggested again (the next choice moves up) until you bring it back from \"Can't get\" at the bottom of the list.")
	f.yes = K:Button(f, "Leave out", function()
		f:Hide()
		if f.id then P:ToggleSkip(f.id); UI:RenderBis(true) end
	end, 120, true)
	f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 16)
	f.no = K:Button(f, "Cancel", function() f:Hide() end, 120)
	f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 16)
	K:EscapeClose(f)
	ask = f
	return f
end

function UI:ConfirmSkip(it)
	local r, g, b = Quality(it.quality)
	local f = AskBox()
	f.id = it.id
	f.text:SetText(string.format("Leave out |cff%02x%02x%02x%s|r?", math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), it.name or "this item"))
	f:Show()
end

-- one row of the can't-get list: the item, its slot and source, and Bring back
local function SkipRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(IW, 26)
	local bg = r:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.55, 0.18, 0.16, 0.10)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(20, 20)
	r.icon:SetPoint("LEFT", 12, 0)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.icon:SetDesaturated(true)
	r.name = Text(r, 11, 0.75, 0.75, 0.78)
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
	r.name:SetWidth(200)
	r.name:SetJustifyH("LEFT")
	r.src = Text(r, 10, DIM[1], DIM[2], DIM[3])
	r.src:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
	r.src:SetWidth(250)
	r.src:SetJustifyH("LEFT")
	r.back = Btn(r, "Bring back", 82, 18, function(self)
		local id = self:GetParent().id
		if id then P:ToggleSkip(id); UI:RenderBis(true) end
	end)
	r.back:SetPoint("RIGHT", -4, 0)
	return r
end

---------------------------------------------------------------------------
-- The view
---------------------------------------------------------------------------
function UI:CreateBis()
	local f = self.f
	local v = CreateFrame("Frame", nil, f)
	self.bis = v
	v:SetPoint("TOPLEFT", PAD, -UI.TOP)
	v:SetSize(W - 2 * PAD, 10)
	-- source switches
	v.chips = {}
	local x = 0
	for i, k in ipairs(P.KINDS) do
		local b = Btn(v, k.label, 0, 20, function()
			local kinds = P:Kinds()
			kinds[k.key] = not kinds[k.key]
			UI:RenderBis(true)
		end)
		local bw = math.max(#k.label * 6.2 + 12, (b.text:GetStringWidth() or 0) + 14)
		b:SetWidth(bw)
		b:SetPoint("TOPLEFT", x, 0)
		x = x + bw + 4
		b.key = k.key
		v.chips[i] = b
	end
	-- levels ahead
	v.ahead = Text(v, 11, DIM[1], DIM[2], DIM[3])
	v.ahead:SetPoint("TOPRIGHT", -52, -4)
	v.minus = Btn(v, "-", 22, 20, function()
		G.cdb.ahead = math.max(0, (G.cdb.ahead or 0) - 1)
		UI:RenderBis(true)
	end)
	v.minus:SetPoint("TOPRIGHT", -26, 0)
	v.plus = Btn(v, "+", 22, 20, function()
		G.cdb.ahead = math.min(10, (G.cdb.ahead or 0) + 1)
		UI:RenderBis(true)
	end)
	v.plus:SetPoint("TOPRIGHT", 0, 0)
	-- second line: how many choices, open all, skipped items
	v.optLabel = Text(v, 11, DIM[1], DIM[2], DIM[3])
	v.optLabel:SetPoint("TOPLEFT", 0, -30)
	v.optLabel:SetText("Choices per slot:")
	v.opt = {}
	for i, n in ipairs({ 3, 4, 5 }) do
		local b = Btn(v, tostring(n), 24, 18, function()
			G.cdb.options = n
			UI:RenderBis(true)
		end)
		b:SetPoint("TOPLEFT", 100 + (i - 1) * 28, -28)
		b.n = n
		v.opt[i] = b
	end
	v.openAll = Btn(v, "Open all", 76, 18, function()
		G.cdb.open = G.cdb.open or {}
		local any = next(G.cdb.open) ~= nil
		wipe(G.cdb.open)
		if not any then for _, r in ipairs(P.rows or {}) do G.cdb.open[r.slot] = true end end
		UI:RenderBis()
	end)
	v.openAll:SetPoint("TOPLEFT", 196, -28)
	v.skipped = Btn(v, "", 150, 18, function()
		-- (jump to the can't-get list at the bottom)
		local max = math.max(0, v.list:GetHeight() - v.scroll:GetHeight())
		v.scroll:SetVerticalScroll(max)
		UI:RenderBisBar()
	end)
	v.skipped:SetPoint("TOPRIGHT", 0, -28)
	v.skipped:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Items you can't get")
		GameTooltip:AddLine("Right-click a choice to leave it out. Click here to jump to the list, where each has a Bring back button.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	v.skipped:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- the list, scrolling
	v.scroll = CreateFrame("ScrollFrame", nil, v)
	v.scroll:SetPoint("TOPLEFT", 0, -54)
	v.scroll:SetSize(W - 2 * PAD, 100)
	v.scroll:EnableMouseWheel(true)
	v.list = CreateFrame("Frame", nil, v.scroll)
	v.list:SetSize(IW, 10)
	v.scroll:SetScrollChild(v.list)
	v.scroll:SetScript("OnMouseWheel", function(self, delta)
		local max = math.max(0, v.list:GetHeight() - self:GetHeight())
		self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - delta * 40)))
	end)
	v.bar = v.scroll:CreateTexture(nil, "OVERLAY")
	v.bar:SetColorTexture(G.ACCENT[1], G.ACCENT[2], G.ACCENT[3], 0.5)
	v.bar:SetWidth(3)
	v.slotRows, v.optRows, v.skipRows = {}, {}, {}
	-- the can't-get list's header: a red band, hard to miss
	v.skipHead = CreateFrame("Frame", nil, v.list)
	v.skipHead:SetSize(IW, 26)
	local shb = v.skipHead:CreateTexture(nil, "BACKGROUND")
	shb:SetAllPoints()
	shb:SetColorTexture(0.75, 0.22, 0.18, 0.35)
	local shl = v.skipHead:CreateTexture(nil, "BORDER")
	shl:SetColorTexture(1, 0.42, 0.35, 0.9)
	shl:SetPoint("TOPLEFT"); shl:SetPoint("BOTTOMLEFT"); shl:SetWidth(3)
	v.skipHead.text = Text(v.skipHead, 12, 1, 0.85, 0.82)
	v.skipHead.text:SetPoint("LEFT", 10, 0)
	v.skipHead.all = Btn(v.skipHead, "Bring all back", 104, 18, function()
		wipe(P:Skipped())
		UI:RenderBis(true)
	end)
	v.skipHead.all:SetPoint("RIGHT", -4, 0)
	v.msg = Text(v, 12, DIM[1], DIM[2], DIM[3])
	v.msg:SetPoint("TOPLEFT", 0, -60)
	v.msg:SetWidth(W - 2 * PAD)
	v.msg:SetJustifyH("LEFT")
	v.msg:SetWordWrap(true)
	v.farmHead = Text(v, 12, G.ACCENT[1], G.ACCENT[2], G.ACCENT[3])
	v.farmHead:SetText("Where to go")
	v.farm = {}
	v.credit = Text(v, 10, DIM[1], DIM[2], DIM[3])
	v.credit:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, 8)
	v.credit:SetWidth(W - 2 * PAD)
	v.credit:SetJustifyH("LEFT")
end

function UI:RenderBis(rerun)
	local f = self.f
	if not self.bis then self:CreateBis() end
	local v = self.bis
	if rerun or not P.rows or P.styleKey ~= (G.Weights:Current().key) then
		local ok, err = pcall(P.Run, P)
		if not ok then G.lastError = err end
		P.styleKey = G.Weights:Current().key
	end
	local kinds = P:Kinds()
	for _, b in ipairs(v.chips) do
		local on = kinds[b.key]
		b.bg:SetColorTexture(G.ACCENT[1], G.ACCENT[2], G.ACCENT[3], on and 0.32 or 0.05)
		if b.edge then b.edge:SetVertexColor(G.ACCENT[1], G.ACCENT[2], G.ACCENT[3], on and 0.6 or 0.16) end
		b.text:SetTextColor(on and 1 or 0.5, on and 1 or 0.53, on and 1 or 0.6)
	end
	local nOpt = G.cdb.options or 5
	for _, b in ipairs(v.opt) do
		local on = b.n == nOpt
		b.bg:SetColorTexture(G.ACCENT[1], G.ACCENT[2], G.ACCENT[3], on and 0.32 or 0.05)
		if b.edge then b.edge:SetVertexColor(G.ACCENT[1], G.ACCENT[2], G.ACCENT[3], on and 0.6 or 0.16) end
	end
	G.cdb.open = G.cdb.open or {}
	v.openAll.text:SetText(next(G.cdb.open) and "Close all" or "Open all")
	local nSkip = 0
	for _ in pairs(P:Skipped()) do nSkip = nSkip + 1 end
	v.skipped.text:SetText(nSkip > 0 and string.format("|cffff9a8fCan't get: %d|r  (see list)", nSkip) or "Can't get: none")
	v.skipped:SetEnabledLook(nSkip > 0)
	local level = UnitLevel("player") or 1
	local ahead = G.cdb.ahead or 0
	v.ahead:SetText(ahead > 0 and string.format("Level %d +%d", level, ahead) or ("Level " .. level))

	-- the list: each slot, and under an open one its choices
	local missing = P:Missing()
	local y, ns_, no = 0, 0, 0
	if missing and not (P.rows and P.rows[1]) then
		v.msg:SetText(missing)
		v.msg:Show()
	else
		v.msg:Hide()
		for _, data in ipairs(P.rows or {}) do
			ns_ = ns_ + 1
			local r = v.slotRows[ns_] or SlotRow(v.list)
			v.slotRows[ns_] = r
			r.data = data
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -y)
			y = y + ROW
			local open = G.cdb.open[data.slot]
			r.arrow:SetText(#data.options > 0 and (open and "v" or ">") or "")
			r.slot:SetText(data.name or "")
			local b = data.best
			if b then
				r.icon:SetTexture(b.icon or 134400)
				r.icon:SetDesaturated(false)
				r.name:SetText(b.name .. (b.have == "worn" and "  |cff5cdb6b(wearing)|r" or b.have and "  |cff5cdb6b(in your bags)|r" or ""))
				r.name:SetTextColor(Quality(b.quality))
				r.src:SetText(data.source or "")
				r.gain:SetText(b.have == "worn" and "|cff5cdb6bbest in slot|r" or GainText(data.gain, data.pct))
				r.cur:SetText(data.cur and ("you: " .. UI.ItemName(data.cur.link) .. string.format(" %.1f", data.curScore)) or "you: nothing")
			else
				r.icon:SetTexture(134400)
				r.icon:SetDesaturated(true)
				r.name:SetText("nothing found for these sources")
				r.name:SetTextColor(DIM[1], DIM[2], DIM[3])
				r.src:SetText(""); r.gain:SetText(""); r.cur:SetText("")
			end
			r:Show()
			if open then
				for i, o in ipairs(data.options) do
					no = no + 1
					local s = v.optRows[no] or OptionRow(v.list)
					v.optRows[no] = s
					s.data = o
					s:ClearAllPoints()
					s:SetPoint("TOPLEFT", 0, -y)
					y = y + SUB
					local it = o.item
					s.rank:SetText(tostring(i))
					s.icon:SetTexture(it.icon or 134400)
					s.name:SetText(it.name .. (it.have == "worn" and "  |cff5cdb6b(wearing)|r" or it.have and "  |cff5cdb6b(in bags)|r" or ""))
					s.name:SetTextColor(Quality(it.quality))
					s.stats:SetText(string.format("|cffffffff%.1f|r  %s", o.score, o.stats or ""))
					s.src:SetText(o.source or "")
					s.gain:SetText(it.have == "worn" and "|cff5cdb6bwearing|r" or GainText(o.gain, o.pct))
					s:Show()
				end
			end
		end
	end
	-- the items you've left out, each with Bring back
	local nk = 0
	local skipped = {}
	for id in pairs(P:Skipped()) do skipped[#skipped + 1] = id end
	table.sort(skipped)
	if #skipped > 0 and P.items then
		y = y + 8
		v.skipHead:ClearAllPoints()
		v.skipHead:SetPoint("TOPLEFT", 0, -y)
		v.skipHead.text:SetText(string.format("Can't get (%d): left out of every suggestion", #skipped))
		v.skipHead:Show()
		y = y + 28
		for _, id in ipairs(skipped) do
			local it = P.items[id]
			nk = nk + 1
			local r = v.skipRows[nk] or SkipRow(v.list)
			v.skipRows[nk] = r
			r.id = id
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -y)
			y = y + 28
			r.icon:SetTexture(it and it.icon or 134400)
			local slot = it and it.slots and I.SLOT_NAMES[it.slots[1]] or ""
			r.name:SetText((it and it.name or ("item " .. id)) .. (slot ~= "" and ("  |cff8a93a6" .. slot .. "|r") or ""))
			r.src:SetText(it and P:Source(it) or "")
			r:Show()
		end
	else
		v.skipHead:Hide()
	end
	for i = nk + 1, #v.skipRows do v.skipRows[i]:Hide() end
	for i = ns_ + 1, #v.slotRows do v.slotRows[i]:Hide() end
	for i = no + 1, #v.optRows do v.optRows[i]:Hide() end
	v.list:SetHeight(math.max(1, y))
	local h = math.min(MAXH, math.max(ROW, y))
	v.scroll:SetHeight(h)
	local max = math.max(0, y - h)
	if v.scroll:GetVerticalScroll() > max then v.scroll:SetVerticalScroll(max) end
	if max > 0 then
		v.bar:Show()
		v.bar:ClearAllPoints()
		local frac = h / y
		local top = (v.scroll:GetVerticalScroll() / y) * h
		v.bar:SetPoint("TOPRIGHT", v.scroll, "TOPRIGHT", 0, -top)
		v.bar:SetHeight(math.max(20, h * frac))
	else
		v.bar:Hide()
	end
	v.scroll:SetScript("OnVerticalScroll", function() UI:RenderBisBar() end)

	-- where to go
	local fy = 54 + h + 10
	v.farmHead:ClearAllPoints()
	v.farmHead:SetPoint("TOPLEFT", 0, -fy)
	local zones = P.byZone or {}
	v.farmHead:SetShown(#zones > 0)
	fy = fy + 18
	for i = 1, math.max(#v.farm, math.min(#zones, 5)) do
		local t = v.farm[i]
		if not t then
			t = Text(v, 11)
			t:SetWidth(W - 2 * PAD)
			t:SetJustifyH("LEFT")
			v.farm[i] = t
		end
		local z = zones[i]
		if z and i <= 5 then
			local names = {}
			for _, r in ipairs(z.rows) do names[#names + 1] = r.name end
			t:SetText(string.format("|cffffffff%s|r%s  |cff5cdb6b+%.1f|r  |cff8a93a6%s|r", z.zone, z.raid and " (raid)" or "",
				z.gain, table.concat(names, ", ")))
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", 0, -fy)
			fy = fy + 15
			t:Show()
		else
			t:Hide()
		end
	end
	v.credit:SetText("Click a slot for its top choices; right-click one you can't get. Shift-click: link. Ctrl-click: try on. Sources: Optix" .. (_G.GearQuest and ", GearQuest" or "") .. (_G.ForeverLevelingBiS_API and ", Forever BiS" or "") .. ".")
	f:SetHeight(UI.TOP + fy + 34)
end

function UI:RenderBisBar()
	local v = self.bis
	if not v or not v.bar:IsShown() then return end
	local y, h = v.list:GetHeight(), v.scroll:GetHeight()
	v.bar:ClearAllPoints()
	v.bar:SetPoint("TOPRIGHT", v.scroll, "TOPRIGHT", 0, -(v.scroll:GetVerticalScroll() / y) * h)
end
