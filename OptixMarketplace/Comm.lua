-- Optix Marketplace: talking to other players running the addon.
-- Shops announce themselves on a hidden channel ("OptixMarket", addon messages only, so nothing
-- ever shows in chat) once a minute and whenever they change. Bookings go straight to the seller
-- as addon whispers. Nothing leaves the game.
local ADDON, ns = ...
local CM = {}
ns.Comm = CM

local PREFIX = "OPTXMKT"
local CHANNEL = "OptixMarket"
local VERSION = 1
local AD_EVERY = 60          -- seconds between a shop's announcements
local STALE = 150            -- a listing that hasn't been heard from in this long goes away

CM.listings = {}             -- [seller] = { name, class, zone, sub, items = { [code] = { price, first, name } }, queue, helpers, helperPay, note, seen }
CM.mine = {}                 -- my bookings as a buyer: [id] = { id, seller, code, qty, status, pos, t }

local function Now() return GetTime() end

---------------------------------------------------------------------------
-- Sending (a small queue keeps us under the game's addon-message limits)
---------------------------------------------------------------------------
local out, sending = {}, false
local function Pump()
	if #out == 0 then sending = false return end
	local m = table.remove(out, 1)
	local send = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
	if m.kind == "CHANNEL" then
		local id = CM.ChannelID()
		if id then pcall(send, PREFIX, m.text, "CHANNEL", id) end
	else
		pcall(send, PREFIX, m.text, "WHISPER", m.to)
	end
	C_Timer.After(0.35, Pump)
end
local function Send(text, kind, to)
	if #text > 250 then text = text:sub(1, 250) end
	out[#out + 1] = { text = text, kind = kind, to = to }
	if not sending then sending = true; C_Timer.After(0, Pump) end
end
function CM.Whisper(to, ...) Send(table.concat({ ... }, "|"), "WHISPER", to) end
function CM.Broadcast(...) Send(table.concat({ ... }, "|"), "CHANNEL") end

function CM.ChannelID()
	local id = GetChannelName and GetChannelName(CHANNEL)
	if id and id > 0 then return id end
end

-- join the channel quietly, and keep it out of every chat window and Optix Chat
local function Join()
	if CM.ChannelID() then return end
	if JoinTemporaryChannel then pcall(JoinTemporaryChannel, CHANNEL) end
	C_Timer.After(1, function()
		for i = 1, (NUM_CHAT_WINDOWS or 10) do
			local cf = _G["ChatFrame" .. i]
			if cf and ChatFrame_RemoveChannel then pcall(ChatFrame_RemoveChannel, cf, CHANNEL) end
		end
	end)
end
CM.CHANNEL = CHANNEL

---------------------------------------------------------------------------
-- Shop announcements
-- AD|v|class|zone|sub|queue|helpers|helperPay|items|note
--   items: code=price.first;...   (custom lines: C1~name=price.first)
---------------------------------------------------------------------------
local function Clean(s, n) return ((s or ""):gsub("[|;=~%.]", " "):sub(1, n or 40)) end

function CM:Announce()
	local shop = ns.db and ns.db.shop
	if not (shop and shop.open) then return end
	local parts = {}
	for _, e in ipairs(ns.Catalog.mine or {}) do
		local it = shop.items[e.code]
		if it and it.on and (it.price or 0) > 0 then
			parts[#parts + 1] = e.code .. "=" .. it.price .. "." .. (ns.Catalog.PAY_CODE[it.pay or "after"] or 0)
		end
	end
	for i, c in ipairs(shop.custom) do
		if c.on and c.name and c.name ~= "" and (c.price or 0) > 0 then
			parts[#parts + 1] = "C" .. i .. "~" .. Clean(c.name, 28) .. "=" .. c.price .. "." .. (ns.Catalog.PAY_CODE[c.pay or "trade"] or 2)
		end
	end
	local z, sub = ns.Zone()
	local queue = ns.Shop and ns.Shop:QueueCount() or 0
	local helpers = (ns.class == "WARLOCK" and shop.helpers) or 0
	CM.Broadcast("AD", VERSION, ns.class or "?", Clean(z), Clean(sub), queue, helpers, shop.helperPay or 0,
		table.concat(parts, ";"), Clean(shop.note, 60))
	if ns.Crafts then ns.Crafts:Announce() end
	self.lastAd = Now()
end

function CM:Closed() CM.Broadcast("CL", VERSION) end

local function ParseAd(sender, f)
	local l = CM.listings[sender] or {}
	l.name = sender
	l.class, l.zone, l.sub = f[3], f[4], f[5]
	l.queue, l.helpers, l.helperPay = tonumber(f[6]) or 0, tonumber(f[7]) or 0, tonumber(f[8]) or 0
	l.items = {}
	for part in (f[9] or ""):gmatch("[^;]+") do
		local code, price, first = part:match("^(.-)=(%d+)%.(%d)$")
		if code then
			local cname
			local c, nm = code:match("^(C%d)~(.+)$")
			if c then code, cname = c, nm end
			local pay = ns.Catalog.PAY_FROM[first] or "after"
			l.items[code] = { price = tonumber(price), pay = pay, first = pay == "first", name = cname }
		end
	end
	l.note = f[10] or ""
	l.seen = Now()
	CM.listings[sender] = l
end

---------------------------------------------------------------------------
-- Bookings
-- buyer -> seller  RQ|id|code|qty|note      CX|id            HO (offer to help summon)
-- seller -> buyer  AK|id|pos   NO|id|why    IN|id (invited)   DN|id (done)   HY|...(helper accepted)
---------------------------------------------------------------------------
local nextId = 0
function CM:Book(seller, code, qty, note)
	nextId = nextId + 1
	local id = tostring(math.floor(time() % 100000)) .. nextId
	self.mine[id] = { id = id, seller = seller, code = code, qty = qty or 1, status = "sent", t = Now() }
	CM.Whisper(seller, "RQ", id, code, qty or 1, Clean(note, 60))
	if ns.Board then ns.Board:Refresh() end
	return id
end
function CM:Cancel(id)
	local b = self.mine[id]
	if not b then return end
	CM.Whisper(b.seller, "CX", id)
	self.mine[id] = nil
	if ns.Board then ns.Board:Refresh() end
end
function CM:OfferHelp(seller)
	CM.Whisper(seller, "HO", ns.class or "?")
	ns.Print("Offered to help " .. ns.Short(seller) .. " summon. If they take you, they'll invite you.")
end

-- who's booked with whom: the seller whose invite we accept automatically
function CM:ExpectingInvite(from)
	for _, b in pairs(self.mine) do
		if ns.Same(b.seller, from) then return true end
	end
	return self.helping and ns.Same(self.helping, from)
end

local function OnMessage(text, kind, sender)
	if ns.Same(sender, ns.Me()) and kind ~= "WHISPER" then return end
	local f = {}
	for p in (text .. "|"):gmatch("([^|]*)|") do f[#f + 1] = p end
	local op = f[1]
	if op == "AD" then
		ParseAd(sender, f)
		if ns.Board then ns.Board:Dirty() end
	elseif op == "CL" then
		CM.listings[sender] = nil
		if ns.Board then ns.Board:Dirty() end
	elseif op == "CR" then
		if ns.Crafts then ns.Crafts:Heard(sender, f); if ns.Board then ns.Board:Dirty() end end
	elseif op == "RG" then
		if ns.Crafts then ns.Crafts:AskedFor(sender, f[2]) end
	elseif op == "RR" then
		if ns.Crafts then ns.Crafts:Answered(f[2], f[3]) end
	elseif op == "HI" then
		-- someone just opened the board: answer with our shop, a moment later
		if ns.db and ns.db.shop.open then C_Timer.After(math.random() * 4, function() CM:Announce() end) end
	elseif op == "RQ" then
		if ns.Shop then ns.Shop:Request(sender, f[2], f[3], tonumber(f[4]) or 1, f[5]) end
	elseif op == "CX" then
		if ns.Shop then ns.Shop:Cancelled(sender, f[2]) end
	elseif op == "HO" then
		if ns.Shop then ns.Shop:HelperOffer(sender, f[2]) end
	elseif op == "AK" or op == "NO" or op == "IN" or op == "DN" then
		local b = CM.mine[f[2]]
		if b then
			if op == "AK" then b.status, b.pos = "queued", tonumber(f[3])
			elseif op == "NO" then b.status, b.why = "declined", f[3]
			elseif op == "IN" then b.status = "invited"
			elseif op == "DN" then b.status = "done"; C_Timer.After(30, function() CM.mine[f[2]] = nil; if ns.Board then ns.Board:Refresh() end end)
			end
			if ns.Board then ns.Board:Refresh() end
			if op == "NO" then ns.Print(ns.Short(sender) .. " can't take your booking" .. ((f[3] and f[3] ~= "") and (": " .. f[3]) or ".")) end
		end
	elseif op == "HY" then
		CM.helping = sender
		ns.Print(ns.Short(sender) .. " took your help. Accept their invite, then click their summoning portal when it's up.")
	end
end

function CM:Start()
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
	Join()
	local f = CreateFrame("Frame")
	f:RegisterEvent("CHAT_MSG_ADDON")
	f:RegisterEvent("PARTY_INVITE_REQUEST")
	f:RegisterEvent("CHANNEL_UI_UPDATE")
	f:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
		if event == "CHAT_MSG_ADDON" then
			if a1 == PREFIX then pcall(OnMessage, a2, a3, a4) end
		elseif event == "PARTY_INVITE_REQUEST" then
			if ns.db.autoAccept and CM:ExpectingInvite(a1) and AcceptGroup then
				AcceptGroup()
				ns.Print("Joined " .. ns.Short(a1) .. "'s group for your booking.")
			end
		elseif event == "CHANNEL_UI_UPDATE" then
			if not CM.ChannelID() then C_Timer.After(2, Join) end
		end
	end)
	-- announce while the shop is open; drop listings we stopped hearing from
	C_Timer.NewTicker(5, function()
		local now = Now()
		if ns.db.shop.open and (not CM.lastAd or now - CM.lastAd >= AD_EVERY) then CM:Announce() end
		local changed = false
		for k, l in pairs(CM.listings) do
			if now - (l.seen or 0) > STALE then CM.listings[k] = nil; changed = true end
		end
		if changed and ns.Board then ns.Board:Dirty() end
	end)
	-- ask open shops to announce, once we're on the channel
	C_Timer.After(6, function() CM.Broadcast("HI", VERSION) end)
end

-- ask every open shop to announce now (the board's refresh button)
function CM:Ping() CM.Broadcast("HI", VERSION) end
