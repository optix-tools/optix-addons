-- Optix Marketplace settings, in the Optix settings window (/optix market)
local ADDON, ns = ...
local K = OptixKit
local KEY = "market"

local function DB(k) return { get = function() return ns.db[k] end, set = function(v) ns.db[k] = v end } end

local function BuildMain()
	local p = K:NewPage("Optix Marketplace", "Buy and sell summons, portals, food and water, and other services, in game.")
	local F = p.frame
	p:Header("Buying")
	p:Add(K:Button(F, "Open the board", function() ns.Board:Show() end, nil, true))
	p:Add(K:Switch(F, "Join the seller's group by myself", DB("autoAccept"), nil, "Accepts the party invite from a seller you booked"))
	p:Note("The board lists every shop open right now among players running Optix Marketplace: who's selling, where they're standing, their price, whether they want the gold first, and how long their line is. Book with a click; the seller invites you, then summons you, opens your portal, or trades you what you ordered. Pay the way the seller asked: in the trade itself for things they hand you, or before or after for a summon, portal, or soulstone.")
	p:Header("Selling")
	p:Add(K:Button(F, "Open my shop", function() ns.Board:Show("shop") end))
	p:Add(K:Switch(F, "Sound when someone books me", DB("sound")))
	p:Add(K:Choice(F, "Advertise when I open", function() return ns.db.promo end, function(v) ns.db.promo = v end,
		{ { value = "auto", text = "Services channel" }, { value = "say", text = "Say" }, { value = "yell", text = "Yell" }, { value = "off", text = "Don't" } },
		nil, "Opening your shop posts one line listing your best services and where you are, and that buyers can book with Optix Marketplace. Services channel falls back to Trade, then General, then /say. At most once every 10 minutes; the Advertise button in your shop posts it any time."))
	p:Add(K:Switch(F, "Invite buyers as they book", DB("autoInvite"), nil, "Sends the party invite as soon as someone books you, when your group has room. Off: you invite from your line."))
	p:Add(K:Switch(F, "Whisper buyers when they book", DB("autoWhisper"), nil, "A short whisper confirming what they booked, the price, how to pay, and their place in line."))
	p:Note("Set your own price for each service you can sell (Optix Marketplace reads them from your spellbook), choose how each is paid (in the trade, first, or after), and add up to three services of your own, like enchants. Open the shop and bookings land in your line with a sound. Warlocks can also ask for helpers to click the summoning portal, and set what each helper gets. Money you receive by trade is logged, with a running total for today.")
	p:Header("Commands")
	p:Note("/omarket opens the board. /omarket shop opens your shop. /omarket open and /omarket close open or close it.")
	p:Finish()
	return p
end

K:Register(KEY, {
	title = "Marketplace", order = 75, slashWord = "market", accent = ns.ACCENT,
	version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version"),
	canOpen = function() return ns.db ~= nil end,
	pages = {
		{ key = "main", label = "Buying and selling", build = BuildMain },
	},
	titan = {
		{ text = "Open the board", onClick = function() ns.Board:Show() end },
		{ text = "My shop", onClick = function() ns.Board:Show("shop") end },
	},
	slash = function(rest) SlashCmdList.OPTIXMARKET(rest) end,
})
