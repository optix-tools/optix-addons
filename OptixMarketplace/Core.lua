-- Optix Marketplace: summons, portals, food and water, and other class services, bought and sold in
-- game. Sellers open a shop with their own price menu; buyers see every open shop on a live board
-- and book with a click. Everything travels between players running the addon over a hidden
-- channel; nothing leaves the game.
local ADDON, ns = ...
_G.OptixMarketplace = ns
local K = OptixKit
ns.K = K
ns.ACCENT = K.C.blue            -- the Optix blue, like every other Optix window

local DEFAULTS = {
	shop = {
		open = false,
		items = {},            -- [code] = { on = true, price = copper, first = bool }
		custom = {},           -- { { name = "...", price = copper, first = bool, on = true }, ... } (up to 3)
		crafts = {},           -- { { id = itemID, mine = copper, yours = copper, pay = "trade" }, ... }
		helpers = 0,           -- summon helpers wanted (0-2)
		helperPay = 2000,      -- what each helper gets, in copper
		note = "",
	},
	autoAccept = true,         -- accept the party invite from the seller you booked
	sound = true,              -- a sound when someone books you
	boardPos = nil,
	log = {},                  -- earnings: { t, who, what, amount }
	recipes = {},              -- what you can craft, learned from your profession windows
	showNear = false,          -- board: only sellers in my zone
}
ns.DEFAULTS = DEFAULTS

local function Fill(t, d)
	for k, v in pairs(d) do
		if t[k] == nil then
			if type(v) == "table" then t[k] = {}; Fill(t[k], v) else t[k] = v end
		elseif type(v) == "table" and type(t[k]) == "table" and next(v) then
			Fill(t[k], v)
		end
	end
	return t
end

function ns.Print(...) print("|cff5cabffOptix Marketplace|r:", ...) end

-- money: copper in, "5g 20s" out (and "50s", "75c")
function ns.Money(c)
	c = math.floor((c or 0) + 0.5)
	local g, s, cc = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. "|cffffd700g|r" end
	if s > 0 then out[#out + 1] = s .. "|cffc7c7cfs|r" end
	if cc > 0 or #out == 0 then out[#out + 1] = cc .. "|cffeda55fc|r" end
	return table.concat(out, " ")
end
-- the same, without color codes (for typing into boxes)
function ns.MoneyPlain(c)
	c = math.floor((c or 0) + 0.5)
	local g, s, cc = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. "g" end
	if s > 0 then out[#out + 1] = s .. "s" end
	if cc > 0 or #out == 0 then out[#out + 1] = cc .. "c" end
	return table.concat(out, " ")
end
-- "5g 20s", "5.2g", "520s", "52000", "50" (silver when no unit) -> copper
function ns.ParseMoney(txt)
	txt = (txt or ""):lower():gsub(",", "")
	if txt:match("^%s*$") then return nil end
	local total, any = 0, false
	for n, u in txt:gmatch("([%d%.]+)%s*([gsc]?)") do
		local v = tonumber(n)
		if v then
			any = true
			if u == "g" then total = total + v * 10000
			elseif u == "c" then total = total + v
			else total = total + v * 100 end      -- silver by default
		end
	end
	if not any then return nil end
	return math.floor(total + 0.5)
end

-- how a listing wants to be paid, as a short colored tag
function ns.PayTag(pay)
	if pay == "first" then return "|cffffb070pay first|r"
	elseif pay == "trade" then return "|cff9fc8ffpay in trade|r" end
	return "|cff8fd08fpay after|r"
end

function ns.Me() return UnitName("player") end
-- "Name" from "Name-Realm" when the realm is ours
function ns.Short(name)
	if not name then return "?" end
	local n, r = name:match("^([^%-]+)%-(.+)$")
	if n and r == (GetNormalizedRealmName and GetNormalizedRealmName() or r) then return n end
	return name
end
function ns.Same(a, b)
	return a and b and ns.Short(a) == ns.Short(b)
end

function ns.Zone()
	local z = GetRealZoneText and GetRealZoneText() or ""
	local sub = GetSubZoneText and GetSubZoneText() or ""
	return z, sub
end

local CLASS_COLOR = {}
function ns.ClassColor(cls)
	local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
	if c then return c.r, c.g, c.b end
	return 0.9, 0.9, 0.9
end
ns.CLASS_COLOR = CLASS_COLOR

local ev = CreateFrame("Frame")
ns.ev = ev
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, a1)
	if event == "ADDON_LOADED" then
		if a1 ~= ADDON then return end
		OptixMarketplaceDB = Fill(OptixMarketplaceDB or {}, DEFAULTS)
		ns.db = OptixMarketplaceDB
	elseif event == "PLAYER_LOGIN" then
		ns.class = select(2, UnitClass("player"))
		if ns.Catalog then ns.Catalog:Scan() end
		if ns.Comm then ns.Comm:Start() end
		if ns.Shop then ns.Shop:Init() end
	end
end)

SLASH_OPTIXMARKET1 = "/omarket"
SLASH_OPTIXMARKET2 = "/market"
SlashCmdList.OPTIXMARKET = function(msg)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if msg == "shop" then
		if ns.Board then ns.Board:Show("shop") end
	elseif msg == "open" then
		if ns.Shop then ns.Shop:SetOpen(true) end
	elseif msg == "close" then
		if ns.Shop then ns.Shop:SetOpen(false) end
	elseif msg == "settings" or msg == "options" then
		K:Open("market")
	elseif msg == "help" then
		ns.Print("/omarket  the board  |  shop  your shop  |  open / close  your shop  |  settings")
	else
		if ns.Board then ns.Board:Toggle() end
	end
end
