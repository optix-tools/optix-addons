-- Optix Travel settings, in the Optix settings window (/optix travel)
local ADDON, ns = ...
local K = OptixKit
local KEY = "travel"

local function DB(k) return { get = function() return ns.db[k] end, set = function(v) ns.db[k] = v end } end

local function BuildMain()
	local p = K:NewPage("Optix Travel", "Buy and sell summons, portals, food and water, and other services, in game.")
	local F = p.frame
	p:Header("Buying")
	p:Add(K:Button(F, "Open the board", function() ns.Board:Show() end, nil, true))
	p:Add(K:Switch(F, "Join the seller's group by myself", DB("autoAccept"), nil, "Accepts the party invite from a seller you booked"))
	p:Note("The board lists every shop open right now among players running Optix Travel: who's selling, where they're standing, their price, whether they want the gold first, and how long their line is. Book with a click; the seller invites you, then summons you, opens your portal, or trades you what you ordered. Pay by trade, the way the seller asked.")
	p:Header("Selling")
	p:Add(K:Button(F, "Open my shop", function() ns.Board:Show("shop") end))
	p:Add(K:Switch(F, "Sound when someone books me", DB("sound")))
	p:Note("Set your own price for each service you can sell (Optix Travel reads them from your spellbook), choose pay first or pay after for each, and add up to three services of your own, like enchants. Open the shop and bookings land in your line with a sound. Warlocks can also ask for helpers to click the summoning portal, and set what each helper gets. Money you receive by trade is logged, with a running total for today.")
	p:Header("Commands")
	p:Note("/otravel opens the board. /otravel shop opens your shop. /otravel open and /otravel close open or close it.")
	p:Finish()
	return p
end

K:Register(KEY, {
	title = "Travel", order = 75, slashWord = "travel", accent = ns.ACCENT,
	version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version"),
	canOpen = function() return ns.db ~= nil end,
	pages = {
		{ key = "main", label = "Buying and selling", build = BuildMain },
	},
	titan = {
		{ text = "Open the board", onClick = function() ns.Board:Show() end },
		{ text = "My shop", onClick = function() ns.Board:Show("shop") end },
	},
	slash = function(rest) SlashCmdList.OPTIXTRAVEL(rest) end,
})
