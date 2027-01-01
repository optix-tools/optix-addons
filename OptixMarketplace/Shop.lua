-- Optix Marketplace: your shop. Set a price for each service you can sell (read from your spellbook),
-- choose whether buyers pay first or after, add up to three services of your own, and open the
-- shop. Bookings land in your line; invite, cast, and mark them done from here. Payments you
-- receive by trade are logged.
local ADDON, ns = ...
local K = OptixKit
local C = K.C
local SH = {}
ns.Shop = SH

local floor, max = math.floor, math.max
SH.queue = {}          -- { id, buyer, code, qty, note, status, paid, t }
SH.helpers = {}        -- { name, class, taken }

---------------------------------------------------------------------------
-- the line
---------------------------------------------------------------------------
function SH:QueueCount()
	local n = 0
	for _, q in ipairs(self.queue) do if q.status ~= "done" then n = n + 1 end end
	return n
end
local function Find(buyer, id)
	for i, q in ipairs(SH.queue) do if q.id == id and ns.Same(q.buyer, buyer) then return q, i end end
end
local function Offered(code)
	local shop = ns.db.shop
	if code:match("^K:") then return ns.Crafts and ns.Crafts:Offered(code) end
	local cn = code:match("^C(%d)$")
	if cn then
		local c = shop.custom[tonumber(cn)]
		return c and c.on and (c.price or 0) > 0 and c or nil
	end
	local it = shop.items[code]
	return it and it.on and (it.price or 0) > 0 and it or nil
end

function SH:Request(buyer, id, code, qty, note)
	if not ns.db.shop.open then ns.Comm.Whisper(buyer, "NO", id, "shop is closed") return end
	if not Offered(code) then ns.Comm.Whisper(buyer, "NO", id, "not on my menu right now") return end
	if Find(buyer, id) then return end
	self.queue[#self.queue + 1] = { id = id, buyer = buyer, code = code, qty = math.max(1, math.min(qty or 1, 10)), note = note, status = "waiting", t = GetTime() }
	ns.Comm.Whisper(buyer, "AK", id, self:QueueCount())
	if ns.db.sound and PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.READY_CHECK or 8960) end
	local info = ns.Catalog:Info(code, code:match("^C%d$") and (ns.db.shop.custom[tonumber(code:sub(2))] or {}).name)
	ns.Print(ns.Short(buyer) .. " booked " .. info.name .. ((qty or 1) > 1 and (" ×" .. qty) or "") .. ".  /omarket shop")
	local q = self.queue[#self.queue]
	if ns.db.autoWhisper then
		local off = Offered(code)
		local pay = off and ns.Catalog.PAY_LABEL[off.pay or "trade"]
		local price = off and off.price and ns.MoneyPlain(off.price * q.qty)
		local pos = #self.queue
		ns.WhisperText(buyer, "Optix Marketplace: got your booking for " .. info.name .. (q.qty > 1 and (" x" .. q.qty) or "")
			.. (price and (", " .. price .. (pay and (", " .. pay:lower()) or "")) or "") .. ". "
			.. (pos > 1 and ("You're #" .. pos .. " in line.") or "You're next.")
			.. (ns.db.autoInvite and ns.RoomInGroup() and " Sending you an invite now." or " I'll invite you shortly."))
	end
	if ns.db.autoInvite and ns.RoomInGroup() then self:Invite(q) end
	ns.Comm:Announce()
	self:Redraw()
end
function SH:Cancelled(buyer, id)
	local q, i = Find(buyer, id)
	if q then table.remove(self.queue, i); ns.Comm:Announce(); self:Redraw() end
end
function SH:HelperOffer(name, class)
	for _, h in ipairs(self.helpers) do if ns.Same(h.name, name) then return end end
	self.helpers[#self.helpers + 1] = { name = name, class = class }
	ns.Print(ns.Short(name) .. " offered to help you summon.  /omarket shop")
	self:Redraw()
end

function ns.WhisperText(name, text)
	local f = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
	if f then pcall(f, text, "WHISPER", nil, name) end
end
-- is there a free spot in my party or raid for one more?
function ns.RoomInGroup()
	if IsInRaid and IsInRaid() then return (GetNumGroupMembers() or 0) < 40 end
	return (GetNumGroupMembers and GetNumGroupMembers() or 0) < 5
end
local function Invite(name)
	local f = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
	if f then pcall(f, name) end
end
function SH:Invite(q)
	Invite(q.buyer)
	q.status = "invited"
	ns.Comm.Whisper(q.buyer, "IN", q.id)
	self:Redraw()
end
function SH:Done(q)
	q.status = "done"
	ns.Comm.Whisper(q.buyer, "DN", q.id)
	for i, x in ipairs(self.queue) do if x == q then table.remove(self.queue, i) break end end
	if self.selected == q then self.selected = nil end
	ns.Comm:Announce()
	self:Redraw()
end
function SH:Remove(q)
	ns.Comm.Whisper(q.buyer, "NO", q.id, "removed from the line")
	for i, x in ipairs(self.queue) do if x == q then table.remove(self.queue, i) break end end
	if self.selected == q then self.selected = nil end
	ns.Comm:Announce()
	self:Redraw()
end
function SH:TakeHelper(h)
	h.taken = true
	ns.Comm.Whisper(h.name, "HY")
	Invite(h.name)
	self:Redraw()
end

-- ---------------------------------------------------------------- the public ad
-- One line in a public channel so players without the addon hear about the shop and the
-- addon. The game only lets addons post in public chat from a click or a typed command, so
-- it goes out when you open the shop (or press Advertise), never on a timer.
local PROMO_GAP, PROMO_MANUAL_GAP = 600, 60
local function PublicChannel()
	for _, name in ipairs({ "Services", "Trade", "General" }) do
		local id = GetChannelName and GetChannelName(name)
		if id and id > 0 then return id, name end
		for i = 1, 20 do
			local cid, cname = GetChannelName(i)
			if cid and cid > 0 and cname and cname:match("^" .. name) then return cid, cname end
		end
	end
end
function SH:AdText()
	local parts = {}
	for _, e in ipairs(ns.Catalog.mine or {}) do
		local it = ns.db.shop.items[e.code]
		if it and it.on and (it.price or 0) > 0 and #parts < 4 then
			parts[#parts + 1] = e.info.name .. " " .. ns.MoneyPlain(it.price)
		end
	end
	for _, c in ipairs(ns.db.shop.custom) do
		if c.on and (c.price or 0) > 0 and c.name and c.name ~= "" and #parts < 5 then parts[#parts + 1] = c.name .. " " .. ns.MoneyPlain(c.price) end
	end
	local crafts = {}
	for _, c in ipairs(ns.db.shop.crafts or {}) do
		local r = ns.db.recipes and ns.db.recipes[c.id]
		if r and ((c.mine or 0) > 0 or (c.yours or 0) > 0) and #crafts < 3 then crafts[#crafts + 1] = r.name end
	end
	if #crafts > 0 then parts[#parts + 1] = "crafting " .. table.concat(crafts, ", ") .. ((#(ns.db.shop.crafts) > 3) and " and more" or "") end
	if #parts == 0 then return end
	local z = ns.Zone()
	local text = "Open for business in " .. z .. ": " .. table.concat(parts, ", ") .. ". Whisper me, or book in one click with Optix Marketplace (free on CurseForge)."
	if #text > 250 then text = text:sub(1, 247) .. "..." end
	return text
end
function SH:Advertise(manual)
	local where = ns.db.promo or "auto"
	if where == "off" and not manual then return end
	local now = time()
	local gap = manual and PROMO_MANUAL_GAP or PROMO_GAP
	if now - (ns.db.lastPromo or 0) < gap then
		if manual then ns.Print("You advertised less than a minute ago.") end
		return
	end
	local text = self:AdText()
	if not text then return end
	local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
	local ok
	if where == "say" or where == "yell" then
		ok = pcall(send, text, where:upper())
	else
		local id = PublicChannel()
		if id then ok = pcall(send, text, "CHANNEL", nil, id) else ok = pcall(send, text, "SAY") end
	end
	if ok then ns.db.lastPromo = now end
end

function SH:SetOpen(on)
	ns.db.shop.open = on and true or false
	if on then
		ns.Catalog:Scan()
		local any = false
		for _, e in ipairs(ns.Catalog.mine or {}) do local it = ns.db.shop.items[e.code]; if it and it.on and (it.price or 0) > 0 then any = true end end
		for _, c in ipairs(ns.db.shop.custom) do if c.on and (c.price or 0) > 0 then any = true end end
		for _, c in ipairs(ns.db.shop.crafts or {}) do if (c.mine or 0) > 0 or (c.yours or 0) > 0 then any = true end end
		if not any then
			ns.db.shop.open = false
			ns.Print("Set a price on at least one service first (/omarket shop).")
		else
			ns.Comm:Announce()
			ns.Print("Your shop is open.")
			self:Advertise()
		end
	else
		ns.Comm:Closed()
		ns.Print("Your shop is closed.")
	end
	self:Redraw()
end

---------------------------------------------------------------------------
-- trade: log what you're paid (and what you pay helpers)
---------------------------------------------------------------------------
local trade = {}
local function Log(who, amount, what)
	local log = ns.db.log
	log[#log + 1] = { t = time(), who = who, amount = amount, what = what }
	while #log > 500 do table.remove(log, 1) end
end
function SH:Today()
	local start = time() - (tonumber(date("%H")) * 3600 + tonumber(date("%M")) * 60 + tonumber(date("%S")))
	local sum = 0
	for _, e in ipairs(ns.db.log) do if e.t >= start then sum = sum + e.amount end end
	return sum
end

local tev = CreateFrame("Frame")
tev:RegisterEvent("TRADE_SHOW")
tev:RegisterEvent("TRADE_MONEY_CHANGED")
tev:RegisterEvent("TRADE_ACCEPT_UPDATE")
tev:RegisterEvent("UI_INFO_MESSAGE")
tev:RegisterEvent("TRADE_CLOSED")
tev:RegisterEvent("PLAYER_REGEN_DISABLED")
tev:RegisterEvent("PLAYER_REGEN_ENABLED")
tev:SetScript("OnEvent", function(_, event, a1, a2)
	if event == "TRADE_SHOW" then
		trade = { who = UnitName("NPC"), got = 0, gave = 0 }
	elseif event == "TRADE_MONEY_CHANGED" or event == "TRADE_ACCEPT_UPDATE" then
		if trade.who then
			trade.got = (GetTargetTradeMoney and GetTargetTradeMoney()) or 0
			trade.gave = (GetPlayerTradeMoney and GetPlayerTradeMoney()) or 0
		end
	elseif event == "UI_INFO_MESSAGE" then
		local msg = a2 or a1
		if trade.who and (msg == ERR_TRADE_COMPLETE) then
			local q
			for _, x in ipairs(SH.queue) do if ns.Same(x.buyer, trade.who) then q = x break end end
			local helper
			for _, h in ipairs(SH.helpers) do if ns.Same(h.name, trade.who) then helper = h end end
			if trade.got and trade.got > 0 then
				Log(trade.who, trade.got, q and ns.Catalog:Info(q.code).name or "trade")
				if q then q.paid = true end
			end
			if trade.gave and trade.gave > 0 and helper then Log(trade.who, -trade.gave, "helper") end
			trade = {}
			SH:Redraw()
		end
	elseif event == "TRADE_CLOSED" then
		C_Timer.After(1, function() trade = {} end)
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- the cast button is a secure button: it must be hidden before combat locks it
		if SH.cast then SH.cast:Hide() end
	elseif event == "PLAYER_REGEN_ENABLED" then
		SH:Redraw()
	end
end)

---------------------------------------------------------------------------
-- the cast button: one secure button that casts the selected booking's spell (targeting the
-- buyer for a summon). It lives outside the board so the board can close in combat.
---------------------------------------------------------------------------
function SH:CastButton()
	if self.cast then return self.cast end
	local b = CreateFrame("Button", "OptixMarketplaceCast", UIParent, "SecureActionButtonTemplate")
	b:SetSize(200, 32)
	b:SetFrameStrata("DIALOG")
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("type", "macro")
	local bg = K:Round(b, "BACKGROUND", "Fill8", ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.9)
	bg:SetAllPoints()
	b.text = K:Text(b, "semi", 12, { 0.03, 0.02, 0.08 })
	b.text:SetPoint("CENTER")
	b:SetScript("OnEnter", function() bg:SetAlpha(1) end)
	b:SetScript("OnLeave", function() bg:SetAlpha(0.9) end)
	b:Hide()
	self.cast = b
	return b
end
function SH:HideCast()
	if self.cast and not InCombatLockdown() then self.cast:Hide() end
end

---------------------------------------------------------------------------
-- the page (drawn into the board's "My shop" tab)
---------------------------------------------------------------------------
local page, menuRows, lineRows, helperRows = nil, {}, {}, {}

-- text boxes remember whether you're typing in them (so a redraw never wipes what you type)
local function Track(e)
	e:HookScript("OnEditFocusGained", function(s) s.optixFocus = true end)
	e:HookScript("OnEditFocusLost", function(s) s.optixFocus = nil end)
	return e
end

local function Build(p)
	page = p
	-- top: open / close, where, today's earnings
	p.open = K:Button(p, "Open shop", function() SH:SetOpen(not ns.db.shop.open) end, 130, true)
	p.open:SetPoint("TOPLEFT", 0, 0)
	p.ad = K:Button(p, "Advertise", function() SH:Advertise(true) end, 96)
	p.ad:SetPoint("LEFT", p.open, "RIGHT", 8, 0)
	p.ad:HookScript("OnEnter", function(b)
		GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("Advertise", 1, 1, 1)
		GameTooltip:AddLine(SH:AdText() or "Set a price first.", 0.8, 0.8, 0.8, true)
		GameTooltip:AddLine("Posts this in the Services channel (or Trade, General, or /say), once a minute at most. Opening your shop posts it too; change where in /optix market.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	p.ad:HookScript("OnLeave", function() GameTooltip:Hide() end)
	p.status = K:Text(p, "body", 12, C.muted)
	p.status:SetPoint("LEFT", p.ad, "RIGHT", 12, 8)
	p.earn = K:Text(p, "body", 12, C.muted)
	p.earn:SetPoint("LEFT", p.ad, "RIGHT", 12, -9)
	for _, t in ipairs({ p.status, p.earn }) do t:SetWidth(205); t:SetJustifyH("LEFT"); t:SetWordWrap(false) end
	-- left: the price menu
	p.menuHead = K:Text(p, "head", 12, C.muted)
	p.menuHead:SetPoint("TOPLEFT", 0, -48)
	p.menuHead:SetText("PRICE MENU")
	p.menu = CreateFrame("Frame", nil, p)
	p.menu:SetPoint("TOPLEFT", 0, -68)
	p.menu:SetSize(362, 10)
	-- right: the line
	p.lineHead = K:Text(p, "head", 12, C.muted)
	p.lineHead:SetPoint("TOPLEFT", 380, -48)
	p.line = CreateFrame("Frame", nil, p)
	p.line:SetPoint("TOPLEFT", 380, -68)
	p.line:SetPoint("TOPRIGHT", 0, -68)
	p.line:SetHeight(10)
	p.lineEmpty = K:Text(p.line, "body", 12, C.dim)
	p.lineEmpty:SetPoint("TOPLEFT", 0, -4)
	p.lineEmpty:SetWidth(210)
	p.lineEmpty:SetJustifyH("LEFT")
	p.nothing = K:Text(p, "body", 13, C.dim)
	p.nothing:SetPoint("TOPLEFT", p.menu, "TOPLEFT", 0, -4)
	p.nothing:SetWidth(320)
	p.nothing:SetJustifyH("LEFT")
end

local function MenuRow(i)
	local r = menuRows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, page.menu)
	r:SetSize(362, 30)
	-- every control reads and writes through r.get / r.set, so a row can be rebound each draw
	r.on = K:Chip(r, "Off", nil, ns.ACCENT, 40, 24)
	r.on:SetPoint("LEFT", 0, 0)
	r.on:SetScript("OnClick", function() r.set("on", not r.get("on")); r.Paint(); ns.Comm:Announce() end)
	r.on:SetScript("OnLeave", function() r.on:SetOn(r.get("on")) end)
	r.name = K:Text(r, "med", 12, C.body)
	r.name:SetPoint("LEFT", r.on, "RIGHT", 8, 0)
	r.name:SetWidth(90)
	r.name:SetWordWrap(false)
	r.nameBox = Track(K:Input(r, 90, "your service"))
	r.nameBox:SetHeight(24)
	r.nameBox:SetPoint("LEFT", r.on, "RIGHT", 6, 0)
	r.nameBox:SetMaxLetters(28)
	r.nameBox:SetScript("OnEnterPressed", function(s) if r.nameSet then r.nameSet(s:GetText()) end; s:ClearFocus(); ns.Comm:Announce() end)
	r.nameBox:HookScript("OnEditFocusLost", function(s) if r.nameSet then r.nameSet(s:GetText()); ns.Comm:Announce() end end)
	r.price = ns.MoneyBox(r, function() return r.get("price") end, function(v) r.set("price", v or 0); r.Paint() end)
	r.price:SetPoint("LEFT", r, "LEFT", 138, 0)
	-- how it's paid: click to step through the ways this service allows
	r.pay = K:Chip(r, "Pay after", nil, ns.ACCENT, 86, 24)
	r.pay:SetPoint("LEFT", r.price, "RIGHT", 4, 0)
	r.pay:SetScript("OnClick", function()
		local modes, cur, nxt = r.modes or { "first", "after" }, r.get("pay"), nil
		for k, m in ipairs(modes) do if m == cur then nxt = modes[k % #modes + 1] end end
		r.set("pay", nxt or modes[1]); r.Paint(); ns.Comm:Announce()
	end)
	r.pay:SetScript("OnLeave", function() r.pay:SetOn(false) end)
	r.pay:SetScript("OnEnter", function(s)
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		GameTooltip:SetText("How buyers pay", 1, 1, 1)
		GameTooltip:AddLine("Click to change. Pay in trade is for things you hand over in a trade (water, healthstones, a lockbox), so the gold comes in the same trade. Summons, portals, and soulstones can't be traded, so they're paid first or after.", C.muted[1], C.muted[2], C.muted[3], true)
		GameTooltip:Show()
	end)
	r.pay:HookScript("OnLeave", function() GameTooltip:Hide() end)
	function r.Paint()
		local on, pay, v = r.get("on"), r.get("pay"), r.get("price")
		r.on.text:SetText(on and "On" or "Off"); r.on:SetOn(on)
		r.pay.text:SetText(ns.Catalog.PAY_LABEL[pay] or "Pay after"); r.pay:SetOn(false)
		r.price.Fill()
	end
	menuRows[i] = r
	return r
end

local function Bind(r, get, set, nameGet, nameSet, modes)
	r.get, r.set, r.nameSet, r.modes = get, set, nameSet, modes
	if nameGet then
		r.name:Hide(); r.nameBox:Show()
		if not r.nameBox.optixFocus then r.nameBox:SetText(nameGet() or "") end
	else
		r.nameBox:Hide(); r.name:Show()
	end
	r.Paint()
end

local function PriceBox(parent, get, set)
	local f = ns.MoneyBox(parent, get, set)
	f.Show2 = f.Fill
	f.Fill()
	return f
end

function SH:Draw(p)
	-- two views: your services and line, or your crafts
	if not p.views then
		p.views = {}
		p.svc = CreateFrame("Frame", nil, p); p.svc:SetAllPoints()
		p.crf = CreateFrame("Frame", nil, p); p.crf:SetPoint("TOPLEFT", 0, -34); p.crf:SetPoint("BOTTOMRIGHT")
		for i, v in ipairs({ { "svc", "Services" }, { "crf", "Crafting" } }) do
			local c = K:Chip(p, v[2], function() SH.view = v[1]; SH:Redraw() end, ns.ACCENT, 90, 26)
			c:SetPoint("TOPRIGHT", -(2 - i) * 96, 0)
			p.views[v[1]] = c
		end
	end
	SH.root = p
	SH.view = SH.view or "svc"
	for k, c in pairs(p.views) do c:SetOn(SH.view == k) end
	p.svc:SetShown(SH.view == "svc")
	p.crf:SetShown(SH.view == "crf")
	if SH.view == "crf" then
		if ns.Crafts then ns.Crafts:Draw(p.crf) end
		if self.cast and not InCombatLockdown() then self.cast:Hide() end
		return
	end
	p = p.svc
	if not page then Build(p) end
	local shop = ns.db.shop
	ns.Catalog:Scan()
	-- top
	page.open.text:SetText(shop.open and "Close shop" or "Open shop")
	page.ad:SetShown(shop.open and true or false)
	local z, sub = ns.Zone()
	page.status:SetText(shop.open and ("|cff8fd08fOpen|r in " .. z .. ((sub ~= "") and (" · " .. sub) or "")) or "Closed. Set your prices, then open.")
	page.earn:SetText("Today: " .. ns.Money(SH:Today()))

	-- price menu: your class's services, then your own
	local y, i = 0, 0
	for _, e in ipairs(ns.Catalog.mine or {}) do
		i = i + 1
		local r = MenuRow(i)
		local modes = ns.Catalog:PayModes(e.code)
		shop.items[e.code] = shop.items[e.code] or { on = false, price = 0 }
		local it = shop.items[e.code]
		-- (older saves kept a yes/no "first"; and a way of paying this service doesn't allow is reset)
		if it.pay == nil then it.pay = it.first and "first" or modes[1] end
		local okMode = false
		for _, m in ipairs(modes) do if m == it.pay then okMode = true end end
		if not okMode then it.pay = modes[1] end
		r.name:SetText(e.info.name)
		Bind(r, function(k) return it[k] end, function(k, v) it[k] = v end, nil, nil, modes)
		r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:Show()
		y = y + 32
	end
	page.nothing:SetShown(i == 0)
	if i == 0 then
		page.nothing:SetText("Your class has no services to sell. Add your own below (enchants, crafting, anything).")
		y = y + 44
	end
	for c = 1, 3 do
		i = i + 1
		local r = MenuRow(i)
		shop.custom[c] = shop.custom[c] or { on = false, price = 0, name = "" }
		local cu = shop.custom[c]
		if cu.pay == nil then cu.pay = cu.first and "first" or "trade" end
		Bind(r, function(k) return cu[k] end, function(k, v) cu[k] = v end,
			function() return cu.name end, function(v) cu.name = (v or ""):gsub("[|;=~]", "") end, { "trade", "first", "after" })
		r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:Show()
		y = y + 32
	end
	for k = i + 1, #menuRows do menuRows[k]:Hide() end

	-- summon helpers (warlocks)
	if not page.helpRow then
		local h = CreateFrame("Frame", nil, page.menu)
		h:SetSize(362, 30)
		h.label = K:Text(h, "med", 12, C.body)
		h.label:SetPoint("LEFT", 0, 0)
		h.label:SetText("Helpers wanted")
		h.chips = {}
		for n = 0, 2 do
			local c = K:Chip(h, tostring(n), function() ns.db.shop.helpers = n; SH:Redraw(); ns.Comm:Announce() end, ns.ACCENT, 28, 24)
			c:SetPoint("LEFT", 100 + n * 32, 0)
			h.chips[n] = c
		end
		h.pay = PriceBox(h, function() return ns.db.shop.helperPay end, function(v) ns.db.shop.helperPay = v end)
		h.pay:SetPoint("LEFT", 196, 0)
		h.each = K:Text(h, "body", 11, C.muted)
		h.each:SetPoint("LEFT", h.pay, "RIGHT", 6, 0)
		h.each:SetText("each")
		page.helpRow = h
	end
	page.helpRow:SetShown(ns.class == "WARLOCK")
	if ns.class == "WARLOCK" then
		y = y + 6
		page.helpRow:ClearAllPoints(); page.helpRow:SetPoint("TOPLEFT", 0, -y)
		for n, c in pairs(page.helpRow.chips) do c:SetOn((shop.helpers or 0) == n) end
		page.helpRow.pay.Show2()
		y = y + 34
	end
	-- a note buyers see
	if not page.note then
		page.note = Track(K:Input(page.menu, 362, "A note for buyers (optional)"))
		page.note:SetHeight(26)
		page.note:SetMaxLetters(60)
		page.note:SetScript("OnEnterPressed", function(s) ns.db.shop.note = s:GetText(); s:ClearFocus(); ns.Comm:Announce() end)
		page.note:HookScript("OnEditFocusLost", function(s) ns.db.shop.note = s:GetText() end)
	end
	if not page.note.optixFocus then page.note:SetText(shop.note or "") end
	page.note:ClearAllPoints(); page.note:SetPoint("TOPLEFT", 0, -(y + 6))

	-- the line
	page.lineHead:SetText("YOUR LINE" .. (#SH.queue > 0 and ("  ·  " .. #SH.queue) or ""))
	local ly = 0
	for qi, q in ipairs(SH.queue) do
		local r = lineRows[qi]
		if not r then
			r = CreateFrame("Button", nil, page.line)
			r:SetHeight(66)
			r.bg = K:Round(r, "BACKGROUND", "Fill8", 1, 1, 1, 0.04)
			r.bg:SetAllPoints()
			r.who = K:Text(r, "semi", 12, C.text)
			r.who:SetPoint("TOPLEFT", 8, -6)
			r.what = K:Text(r, "body", 11, C.muted)
			r.what:SetPoint("TOPLEFT", 8, -22)
			r.what:SetPoint("RIGHT", -8, 0)
			r.what:SetWordWrap(false)
			r.inv = K:Button(r, "Invite", nil, 62); r.inv:SetHeight(20); r.inv:SetPoint("BOTTOMLEFT", 6, 6)
			r.done = K:Button(r, "Done", nil, 56); r.done:SetHeight(20); r.done:SetPoint("LEFT", r.inv, "RIGHT", 4, 0)
			r.rem = K:Button(r, "Remove", nil, 66); r.rem:SetHeight(20); r.rem:SetPoint("LEFT", r.done, "RIGHT", 4, 0)
			lineRows[qi] = r
		end
		local cu = q.code:match("^C(%d)$") and shop.custom[tonumber(q.code:sub(2))]
		local info = ns.Catalog:Info(q.code, cu and cu.name)
		local offer = Offered(q.code)
		r.who:SetText(qi .. ".  " .. ns.Short(q.buyer))
		r.what:SetText(info.name .. (q.qty > 1 and (" ×" .. q.qty) or "") .. (offer and ("  ·  " .. ns.Money(offer.price * q.qty)) or "")
			.. (q.paid and "  |cff8fd08fpaid|r" or (offer and ("  " .. ns.PayTag(offer.pay)) or ""))
			.. (q.status == "invited" and "  ·  invited" or ""))
		if info.yours and ns.Crafts then
			local rec = ns.db.recipes[info.craft]
			if rec then r.what:SetText(r.what:GetText() .. "  ·  your mats: " .. ns.Crafts:ReagentText(rec.reagents)) end
		end
		r.inv:SetScript("OnClick", function() SH:Invite(q) end)
		r.done:SetScript("OnClick", function() SH:Done(q) end)
		r.rem:SetScript("OnClick", function() SH:Remove(q) end)
		r:SetScript("OnClick", function() SH.selected = q; SH:Redraw() end)
		r.bg:SetVertexColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], SH.selected == q and 0.22 or 0.06)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -ly)
		r:SetPoint("TOPRIGHT", 0, -ly)
		r:Show()
		ly = ly + 70
	end
	for k = #SH.queue + 1, #lineRows do lineRows[k]:Hide() end
	page.lineEmpty:SetShown(#SH.queue == 0)
	page.lineEmpty:SetText(shop.open and "No bookings yet. They'll show up here, with a sound." or "Open your shop to take bookings.")
	if #SH.queue == 0 then ly = 40 end

	-- helper offers
	local hy = ly + 8
	local open = {}
	for _, h in ipairs(SH.helpers) do if not h.taken then open[#open + 1] = h end end
	for hi, h in ipairs(open) do
		local r = helperRows[hi]
		if not r then
			r = CreateFrame("Frame", nil, page.line)
			r:SetHeight(28)
			r.text = K:Text(r, "med", 12, C.body)
			r.text:SetPoint("LEFT", 6, 0)
			r.take = K:Button(r, "Take", nil, 56); r.take:SetHeight(20); r.take:SetPoint("RIGHT", -4, 0)
			r.no = K:Button(r, "No", nil, 40); r.no:SetHeight(20); r.no:SetPoint("RIGHT", r.take, "LEFT", -4, 0)
			helperRows[hi] = r
		end
		r.text:SetText("Helper: " .. ns.Short(h.name))
		r.take:SetScript("OnClick", function() SH:TakeHelper(h) end)
		r.no:SetScript("OnClick", function() h.taken = true; SH:Redraw() end)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -hy)
		r:SetPoint("TOPRIGHT", 0, -hy)
		r:Show()
		hy = hy + 30
	end
	for k = #open + 1, #helperRows do helperRows[k]:Hide() end

	-- cast for the selected booking
	if not InCombatLockdown() then
		local b = self:CastButton()
		local q = SH.selected
		local macro = q and ns.Catalog:Macro(q.code, q.buyer)
		if macro and page:IsVisible() then
			b:SetAttribute("macrotext", macro)
			local info = ns.Catalog:Info(q.code)
			b.text:SetText((info.target and "Summon " or "Cast for ") .. ns.Short(q.buyer))
			b:ClearAllPoints()
			b:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
			b:Show()
		else
			b:Hide()
		end
	end
end

function SH:Redraw()
	if SH.root and SH.root:IsVisible() then self:Draw(SH.root) end
	if ns.Board then ns.Board:Dirty() end
end

function SH:Init()
	-- a shop left open at logout stays closed until you open it again
	ns.db.shop.open = false
end
