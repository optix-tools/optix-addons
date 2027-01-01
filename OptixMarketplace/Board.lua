-- Optix Marketplace: the board. Every open shop, by service, with the seller's price, where they're
-- standing, whether they want the gold first, and how long their line is. Book with a click.
local ADDON, ns = ...
local K = OptixKit
local C = K.C
local BD = {}
ns.Board = BD

local W, H, PAD, ROW = 680, 560, 16, 44
local floor, max = math.floor, math.max
local win

local function Price(p, pay)
	return ns.Money(p) .. "  " .. ns.PayTag(pay)
end

---------------------------------------------------------------------------
-- rows
---------------------------------------------------------------------------
local rows = {}
local function Row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, win.list)
	r:SetHeight(ROW)
	r.bg = K:Round(r, "BACKGROUND", "Fill8", 1, 1, 1, 0.03)
	r.bg:SetAllPoints()
	r.name = K:Text(r, "semi", 13, C.text)
	r.name:SetPoint("TOPLEFT", 12, -6)
	r.where = K:Text(r, "body", 11, C.muted)
	r.where:SetPoint("BOTTOMLEFT", 12, 6)
	r.where:SetPoint("RIGHT", r, "RIGHT", -110, 0)
	r.where:SetWordWrap(false)
	r.what = K:Text(r, "med", 12, C.body)
	r.what:SetPoint("TOPRIGHT", r, "TOPRIGHT", -110, -6)
	r.whatCraft = function(on) r.what:SetPoint("TOPRIGHT", r, "TOPRIGHT", on and -186 or -110, -6) end
	r.what:SetPoint("LEFT", r.name, "RIGHT", 10, 0)
	r.what:SetJustifyH("RIGHT")
	r.what:SetWordWrap(false)
	r.btn = K:Button(r, "Book", nil, 86, true)
	r.btn:SetHeight(28)
	r.btn:SetPoint("RIGHT", -10, 0)
	-- a craft's pattern: hover for the recipe and what it takes, shift-click to link it in chat
	r.pat = K:Chip(r, "Pattern", nil, ns.ACCENT, 70, 26)
	r.pat:SetPoint("RIGHT", r.btn, "LEFT", -6, 0)
	r.pat:Hide()
	rows[i] = r
	return r
end

-- the listings for a tab, as rows: { seller, text, where, button, onClick }
local function Lines(tab)
	local out = {}
	local myZone = ns.Zone()
	for seller, l in pairs(ns.Comm.listings) do
		local where = (l.zone or "?") .. ((l.sub and l.sub ~= "") and (" · " .. l.sub) or "")
		if l.queue and l.queue > 0 then where = where .. "  ·  " .. l.queue .. " in line" end
		local near = l.zone == myZone
		if not (ns.db.showNear and not near) then
			if tab == "summon" then
				local it = l.items.SUM
				if it then
					out[#out + 1] = { l = l, near = near, price = it.price, where = where,
						what = "Summon to " .. (l.zone or "?") .. "  " .. Price(it.price, it.pay),
						label = "Book", click = function() ns.Comm:Book(seller, "SUM", 1) end }
				end
				if (l.helpers or 0) > 0 then
					out[#out + 1] = { l = l, near = near, price = -1, where = where, helper = true,
						what = "|cff9fe0a0Needs " .. l.helpers .. (l.helpers == 1 and " helper" or " helpers") .. " to click the portal: " .. ns.Money(l.helperPay) .. " each|r",
						label = "Help", click = function() ns.Comm:OfferHelp(seller) end }
				end
			elseif tab == "portal" then
				local list, cheapest = {}, nil
				for code, it in pairs(l.items) do
					local city = code:match("^P:(%u%u)$")
					if city then
						list[#list + 1] = { code = code, city = city, it = it }
						cheapest = cheapest and math.min(cheapest, it.price) or it.price
					end
				end
				if #list > 0 then
					table.sort(list, function(a, b) return a.city < b.city end)
					local names = {}
					for _, p in ipairs(list) do names[#names + 1] = p.city end
					out[#out + 1] = { l = l, near = near, price = cheapest, where = where,
						what = table.concat(names, " · ") .. "  from " .. ns.Money(cheapest),
						label = "Book", click = function(btn)
							local items = {}
							for _, p in ipairs(list) do
								items[#items + 1] = { value = p.code, text = (ns.Catalog.CITY_NAME[p.city] or p.city) .. "   " .. ns.Money(p.it.price) .. "  (" .. (ns.Catalog.PAY_LABEL[p.it.pay] or ""):lower() .. ")" }
							end
							K:OpenPopup(btn, items, nil, function(v) ns.Comm:Book(seller, v, 1) end)
						end }
				end
			elseif tab == "food" then
				local wat, foo = l.items.WAT, l.items.FOO
				if wat or foo then
					local bits = {}
					if wat then bits[#bits + 1] = "Water " .. ns.Money(wat.price) end
					if foo then bits[#bits + 1] = "Food " .. ns.Money(foo.price) end
					local pay = (wat or foo).pay
					out[#out + 1] = { l = l, near = near, price = (wat or foo).price, where = where,
						what = table.concat(bits, " · ") .. " a stack  " .. ns.PayTag(pay),
						label = "Order", click = function(btn)
							local items = {}
							for _, kind in ipairs({ { "WAT", "Water", wat }, { "FOO", "Food", foo } }) do
								if kind[3] then
									for n = 1, 5 do
										items[#items + 1] = { value = kind[1] .. ":" .. n, text = kind[2] .. ", " .. n .. (n == 1 and " stack" or " stacks") .. "   " .. ns.Money(kind[3].price * n) }
									end
								end
							end
							K:OpenPopup(btn, items, nil, function(v)
								local code, n = v:match("^(%u+):(%d)$")
								ns.Comm:Book(seller, code, tonumber(n))
							end)
						end }
				end
			elseif tab == "craft" then
				for _, c in ipairs(l.crafts or {}) do
					local bits = {}
					if (c.mine or 0) > 0 then bits[#bits + 1] = "My mats " .. ns.Money(c.mine) end
					if (c.yours or 0) > 0 then bits[#bits + 1] = "Your mats " .. ns.Money(c.yours) end
					out[#out + 1] = { l = l, near = near, price = math.min(c.mine > 0 and c.mine or 1e9, c.yours > 0 and c.yours or 1e9), where = where,
						what = ns.Crafts:Colored(c.id) .. "  " .. table.concat(bits, " · ") .. "  " .. ns.PayTag(c.pay),
						craft = c,
						label = "Order", click = function(btn)
							local items = {}
							if (c.mine or 0) > 0 then items[#items + 1] = { value = "m", text = "My mats (the crafter's)   " .. ns.Money(c.mine) } end
							if (c.yours or 0) > 0 then items[#items + 1] = { value = "y", text = "Your mats (you bring them)   " .. ns.Money(c.yours) } end
							K:OpenPopup(btn, items, nil, function(v) ns.Comm:Book(seller, "K:" .. c.id .. ":" .. v, 1) end)
						end }
				end
			else
				for code, it in pairs(l.items) do
					local info = ns.Catalog:Info(code, it.name)
					if info.tab == "other" then
						out[#out + 1] = { l = l, near = near, price = it.price, where = where,
							what = (it.name or info.name) .. "  " .. ns.Money(it.price) .. " " .. (info.unit or "") .. "  " .. ns.PayTag(it.pay),
							label = "Book", click = function() ns.Comm:Book(seller, code, 1) end }
					end
				end
			end
		end
	end
	table.sort(out, function(a, b)
		if a.near ~= b.near then return a.near end
		if (a.helper or false) ~= (b.helper or false) then return not a.helper end
		return (a.price or 0) < (b.price or 0)
	end)
	return out
end

---------------------------------------------------------------------------
-- your bookings, along the bottom
---------------------------------------------------------------------------
local STATUS = {
	sent = "waiting for an answer",
	queued = "in line",
	invited = "invited: accept the group invite",
	declined = "declined",
	done = "done",
}
local function BookingText(b)
	local info = ns.Catalog:Info(b.code)
	local what = info.name .. ((b.qty or 1) > 1 and (" ×" .. b.qty) or "")
	local st = STATUS[b.status] or b.status
	if b.status == "queued" and b.pos then st = "#" .. b.pos .. " in line" end
	local l = ns.Comm.listings[b.seller]
	local it = l and l.items[b.code]
	if info.craft and l then
		for _, c in ipairs(l.crafts or {}) do
			if c.id == info.craft then it = { price = info.yours and c.yours or c.mine, pay = c.pay } end
		end
		if info.yours then
			local rg = ns.Crafts:Reagents(b.seller, info.craft)
			if rg and #rg > 0 then st = st .. " · bring " .. ns.Crafts:ReagentText(rg) end
		end
	end
	if it and b.status ~= "done" then
		local amt = ns.Money(it.price * (b.qty or 1))
		if it.pay == "first" then st = st .. " · trade " .. amt .. " first"
		elseif it.pay == "trade" then st = st .. " · pay " .. amt .. " in the trade"
		else st = st .. " · pay " .. amt .. " after" end
	end
	return what .. " from " .. ns.Short(b.seller) .. ":  " .. st
end

---------------------------------------------------------------------------
-- the window
---------------------------------------------------------------------------
local function Create()
	local f = CreateFrame("Frame", "OptixMarketplaceBoard", UIParent)
	f:SetSize(W, H)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(s)
		s:StopMovingOrSizing()
		local p, _, rp, x, y = s:GetPoint()
		ns.db.boardPos = { p, rp, floor(x + 0.5), floor(y + 0.5) }
	end)
	local pos = ns.db.boardPos
	if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER", 0, 40) end
	K:SkinPanel(f, { accent = ns.ACCENT, radius = 12 })
	f.title = K:Text(f, "head", 18, C.text)
	f.title:SetPoint("TOPLEFT", PAD + 4, -16)
	f.title:SetText("Optix Marketplace")
	f.sub = K:Text(f, "body", 11, C.muted)
	f.sub:SetPoint("LEFT", f.title, "RIGHT", 12, -1)
	local close = CreateFrame("Button", nil, f)
	close:SetSize(26, 26)
	close:SetPoint("TOPRIGHT", -12, -12)
	close.x = K:Icon(close, "Close.tga", 12, C.muted)
	close.x:SetPoint("CENTER")
	close:SetScript("OnClick", function() f:Hide() end)
	K:EscapeClose(f)

	-- tabs
	f.tabs = {}
	local x = PAD
	local tabs = {}
	for _, t in ipairs(ns.Catalog.TABS) do tabs[#tabs + 1] = t end
	tabs[#tabs + 1] = { key = "shop", label = "My shop" }
	for _, t in ipairs(tabs) do
		local c = K:Chip(f, t.label, function() BD:Show(t.key) end, ns.ACCENT, nil, 26)
		c:SetPoint("TOPLEFT", x, -52)
		x = x + c:GetWidth() + 6
		f.tabs[t.key] = c
	end
	f.refresh = K:Chip(f, "Refresh", function() ns.Comm:Ping(); C_Timer.After(2, function() BD:Refresh() end) end, ns.ACCENT, nil, 26)
	f.refresh:SetPoint("TOPRIGHT", -PAD, -52)
	f.near = K:Chip(f, "Near me", function()
		ns.db.showNear = not ns.db.showNear
		f.near:SetOn(ns.db.showNear)
		BD:Refresh()
	end, ns.ACCENT, nil, 26)
	f.near:SetPoint("RIGHT", f.refresh, "LEFT", -6, 0)
	f.near:SetOn(ns.db.showNear)

	-- the list
	f.list = CreateFrame("Frame", nil, f)
	f.list:SetPoint("TOPLEFT", PAD, -90)
	f.list:SetPoint("TOPRIGHT", -PAD, -90)
	f.list:SetHeight(10)
	f.empty = K:Text(f, "body", 13, C.dim)
	f.empty:SetPoint("TOP", f.list, "TOP", 0, -40)
	f.empty:SetWidth(W - 80)
	f.empty:SetJustifyH("CENTER")
	f.scroll = 0
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, d)
		f.scroll = max(0, f.scroll - d)
		BD:Refresh()
	end)

	-- your bookings
	f.foot = CreateFrame("Frame", nil, f)
	f.foot:SetPoint("BOTTOMLEFT", PAD, PAD)
	f.foot:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	f.foot:SetHeight(10)
	f.foot.rows = {}

	-- the shop tab's page
	f.shop = CreateFrame("Frame", nil, f)
	f.shop:SetPoint("TOPLEFT", PAD, -90)
	f.shop:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	f.shop:Hide()
	f:SetScript("OnHide", function() if ns.Shop then ns.Shop:HideCast() end end)
	f:Hide()
	return f
end

function BD:Dirty()
	if win and win:IsShown() and not self.pending then
		self.pending = true
		C_Timer.After(0.3, function() BD.pending = nil; BD:Refresh() end)
	end
end

function BD:Show(tab)
	win = win or Create()
	-- opened from the Optix settings window: close it so the board isn't hidden behind it
	local kw = (K and K.win) or _G.OptixKitWindow
	if kw and kw:IsShown() then kw:Hide() end
	self.tab = tab or self.tab or ((ns.class == "MAGE" and "portal") or "summon")
	for k, c in pairs(win.tabs) do c:SetOn(k == self.tab) end
	win.scroll = 0
	if not win:IsShown() then win:Show(); ns.Comm:Ping() end
	self:Refresh()
end
function BD:Toggle()
	if win and win:IsShown() then win:Hide() else self:Show() end
end

function BD:Refresh()
	if not (win and win:IsShown()) then return end
	local n = 0
	for _ in pairs(ns.Comm.listings) do n = n + 1 end
	win.sub:SetText(n == 0 and "no shops open right now" or (n == 1 and "1 shop open" or (n .. " shops open")))
	local shopTab = self.tab == "shop"
	win.shop:SetShown(shopTab)
	win.list:SetShown(not shopTab)
	win.near:SetShown(not shopTab)
	if shopTab then
		for _, r in ipairs(rows) do r:Hide() end
		win.empty:Hide()
		win.foot:Hide()
		if ns.Shop then ns.Shop:Draw(win.shop) end
		return
	end
	if ns.Shop then ns.Shop:HideCast() end
	win.foot:Show()

	-- bookings first (they set how much room the list has)
	local books = {}
	for _, b in pairs(ns.Comm.mine) do books[#books + 1] = b end
	table.sort(books, function(a, b) return a.t < b.t end)
	for i, b in ipairs(books) do
		local r = win.foot.rows[i]
		if not r then
			r = CreateFrame("Frame", nil, win.foot)
			r:SetHeight(30)
			r.bg = K:Round(r, "BACKGROUND", "Fill8", ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.12)
			r.bg:SetAllPoints()
			r.text = K:Text(r, "med", 12, C.text)
			r.text:SetPoint("LEFT", 10, 0)
			r.text:SetPoint("RIGHT", -90, 0)
			r.text:SetWordWrap(false)
			r.btn = K:Button(r, "Cancel", nil, 74)
			r.btn:SetHeight(22)
			r.btn:SetPoint("RIGHT", -4, 0)
			win.foot.rows[i] = r
		end
		r:ClearAllPoints()
		r:SetPoint("BOTTOMLEFT", 0, (i - 1) * 34)
		r:SetPoint("BOTTOMRIGHT", 0, (i - 1) * 34)
		r.text:SetText(BookingText(b))
		r.btn.text:SetText(b.status == "done" and "Clear" or "Cancel")
		r.btn:SetScript("OnClick", function() ns.Comm:Cancel(b.id) end)
		r:Show()
	end
	for i = #books + 1, #win.foot.rows do win.foot.rows[i]:Hide() end
	local footH = #books * 34

	local lines = Lines(self.tab)
	local room = floor((H - 90 - PAD - footH - 8) / (ROW + 4))
	win.scroll = math.min(win.scroll, max(0, #lines - room))
	local shown = 0
	for i = 1, room do
		local e = lines[i + win.scroll]
		local r = rows[i] or Row(i)
		if e then
			shown = shown + 1
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -(i - 1) * (ROW + 4))
			r:SetPoint("TOPRIGHT", 0, -(i - 1) * (ROW + 4))
			local cr, cg, cb = ns.ClassColor(e.l.class)
			r.name:SetText(ns.Short(e.l.name))
			r.name:SetTextColor(cr, cg, cb)
			r.where:SetText(e.where .. ((e.l.note and e.l.note ~= "") and ("  ·  " .. e.l.note) or ""))
			r.what:SetText(e.what)
			r.btn.text:SetText(e.label)
			local mine = ns.Same(e.l.name, ns.Me())
			r.btn:SetShown(not mine)
			r.btn:SetScript("OnClick", function(btn) e.click(btn) end)
			r:EnableMouse(e.craft ~= nil)
			r:SetScript("OnEnter", e.craft and function(s) ns.Crafts:Tip(s, e.l.name, e.craft) end or nil)
			r:SetScript("OnLeave", e.craft and function() GameTooltip:Hide() end or nil)
			r.whatCraft(e.craft ~= nil)
			r.pat:SetShown(e.craft ~= nil)
			if e.craft then
				r.pat:SetScript("OnEnter", function(s) ns.Crafts:PatternTip(s, e.l.name, e.craft) end)
				r.pat:SetScript("OnLeave", function() GameTooltip:Hide(); r.pat:SetOn(false) end)
				r.pat:SetScript("OnClick", function()
					if IsShiftKeyDown() then ns.Crafts:LinkInChat(e.craft) else ns.Crafts:PatternTip(r.pat, e.l.name, e.craft) end
				end)
			end
			r.bg:SetVertexColor(1, 1, 1, e.near and 0.06 or 0.03)
			r:Show()
		else
			r:Hide()
		end
	end
	for i = room + 1, #rows do rows[i]:Hide() end
	if shown == 0 then
		local what = ({ summon = "warlocks summoning", portal = "mages making portals", food = "mages selling food and water", craft = "crafters", other = "other services" })[self.tab] or "shops"
		win.empty:SetText("No " .. what .. (ns.db.showNear and " in your zone" or "") .. " right now.\n\nShops appear here when players running Optix Marketplace open them. Sell your own from My shop.")
		win.empty:Show()
	else
		win.empty:Hide()
	end
end
