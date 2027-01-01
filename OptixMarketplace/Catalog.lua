-- Optix Marketplace: the services. Each has a short code (sent between players), a name, a board tab,
-- what it's priced by, and how the seller performs it. What you can sell is read from your
-- spellbook, so new Forever portals (Theramore, Stonard, Dalaran...) appear by themselves.
local ADDON, ns = ...
local CAT = {}
ns.Catalog = CAT

-- board tabs
CAT.TABS = {
	{ key = "summon", label = "Summons" },
	{ key = "portal", label = "Portals" },
	{ key = "food", label = "Food & water" },
	{ key = "craft", label = "Crafting" },
	{ key = "other", label = "Other" },
}

-- portal cities: short codes keep messages small
local CITY = {
	Stormwind = "SW", Ironforge = "IF", Darnassus = "DN", Exodar = "EX", ["The Exodar"] = "EX", Theramore = "TH",
	Orgrimmar = "OG", Undercity = "UC", ["Thunder Bluff"] = "TB", Silvermoon = "SM", Stonard = "ST",
	Shattrath = "SH", Dalaran = "DL",
}
local CITY_NAME = {}
for n, c in pairs(CITY) do if not CITY_NAME[c] or #n < #CITY_NAME[c] then CITY_NAME[c] = n end end
CITY_NAME.EX = "The Exodar"
CAT.CITY_NAME = CITY_NAME

-- fixed services (codes) and the tab they show on
local FIXED = {
	SUM = { name = "Summon", tab = "summon", class = "WARLOCK", spell = "Ritual of Summoning", unit = "summon", target = true,
		desc = "Brings you to where the warlock is standing" },
	-- trade = true: handed over (or done) in the trade window, so it can be paid for in the same trade
	WAT = { name = "Water", tab = "food", class = "MAGE", spell = "Conjure Water", unit = "stack of 20", qty = true, trade = true },
	FOO = { name = "Food", tab = "food", class = "MAGE", spell = "Conjure Food", unit = "stack of 20", qty = true, trade = true },
	HS  = { name = "Healthstone", tab = "other", class = "WARLOCK", spell = "Create Healthstone", unit = "each", qty = true, prefix = true, trade = true },
	-- a soulstone can't be traded: the warlock puts it on you
	SS  = { name = "Soulstone", tab = "other", class = "WARLOCK", spell = "Create Soulstone", unit = "each", prefix = true, target = true, useItem = "Soulstone" },
	LP  = { name = "Open a lockbox", tab = "other", class = "ROGUE", spell = "Pick Lock", unit = "box", qty = true, trade = true },
}
CAT.FIXED = FIXED

-- a service's details from its code (P:OG is a portal to Orgrimmar, C1..C3 custom lines)
function CAT:Info(code, custom)
	if FIXED[code] then return FIXED[code] end
	if code:match("^K:") and ns.Crafts then return ns.Crafts:Info(code) or { name = code, tab = "craft", unit = "each" } end
	local city = code:match("^P:(%u%u)$")
	if city then
		local n = CITY_NAME[city] or city
		return { name = "Portal to " .. n, tab = "portal", class = "MAGE", spell = "Portal: " .. n, unit = "portal", city = city }
	end
	if code:match("^C%d$") then
		return { name = custom or "Service", tab = "other", unit = "each", custom = true, trade = true }
	end
	return { name = code, tab = "other", unit = "each" }
end

-- your spellbook: every spell name you know (highest rank wins), for what you can sell
local function Spellbook()
	local known = {}
	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and Enum and Enum.SpellBookSpellBank then
		local bank = Enum.SpellBookSpellBank.Player
		for l = 1, C_SpellBook.GetNumSpellBookSkillLines() do
			local info = C_SpellBook.GetSpellBookSkillLineInfo(l)
			if info then
				for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
					local ok, it = pcall(C_SpellBook.GetSpellBookItemInfo, i, bank)
					if ok and it and it.name then known[it.name] = it.spellID or true end
				end
			end
		end
	elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
		for t = 1, GetNumSpellTabs() do
			local _, _, off, num = GetSpellTabInfo(t)
			for i = off + 1, off + num do
				local name = GetSpellBookItemName(i, BOOKTYPE_SPELL or "spell")
				if name then known[name] = true end
			end
		end
	end
	return known
end

-- what you can sell: a list of { code, info, spell (the exact name to cast) }
function CAT:Scan()
	local known = Spellbook()
	local out = {}
	for code, info in pairs(FIXED) do
		local spell
		if info.prefix then
			for name in pairs(known) do
				if name:sub(1, #info.spell) == info.spell and (not spell or #name > #spell) then spell = name end
			end
		elseif known[info.spell] then
			spell = info.spell
		end
		if spell then out[#out + 1] = { code = code, info = info, spell = spell } end
	end
	for name in pairs(known) do
		local city = name:match("^Portal: (.+)$")
		if city then
			local code = CITY[city]
			if not code then code = city:gsub("[^%a]", ""):sub(1, 2):upper() end
			CITY_NAME[code] = CITY_NAME[code] or city
			out[#out + 1] = { code = "P:" .. code, info = self:Info("P:" .. code), spell = name }
		end
	end
	local order = { SUM = 1, WAT = 3, FOO = 4, HS = 5, SS = 6, LP = 7 }
	table.sort(out, function(a, b)
		local oa, ob = order[a.code] or 2, order[b.code] or 2
		if oa ~= ob then return oa < ob end
		return a.info.name < b.info.name
	end)
	self.mine = out
	return out
end

-- the macro that performs a service for a buyer (targets them when the spell needs it)
function CAT:Macro(code, buyer)
	local entry
	for _, e in ipairs(self.mine or {}) do if e.code == code then entry = e break end end
	if not entry then return nil end
	-- a soulstone: use the one in your bags on them (make one first if you have none)
	if entry.info.useItem and buyer then
		local item = CAT:BagItem(entry.info.useItem)
		if item then return "/target " .. buyer .. "\n/use " .. item end
		return "/cast " .. entry.spell
	end
	if entry.info.target and buyer then
		return "/target " .. buyer .. "\n/cast " .. entry.spell
	end
	return "/cast " .. entry.spell
end

-- the name of an item in your bags whose name contains this ("Major Soulstone")
function CAT:BagItem(part)
	local CC = C_Container
	local num = CC and CC.GetContainerNumSlots or GetContainerNumSlots
	local link = CC and CC.GetContainerItemLink or GetContainerItemLink
	if not (num and link) then return nil end
	for bag = 0, 4 do
		for slot = 1, (num(bag) or 0) do
			local l = link(bag, slot)
			local name = l and l:match("%[(.-)%]")
			if name and name:find(part, 1, true) then return name end
		end
	end
end

-- how a service can be paid for: first or after, and in the trade itself when it's handed over in one
function CAT:PayModes(code)
	local info = self:Info(code)
	if info.trade then return { "trade", "first", "after" } end
	return { "first", "after" }
end
CAT.PAY_LABEL = { first = "Pay first", after = "Pay after", trade = "Pay in trade" }
CAT.PAY_CODE = { after = 0, first = 1, trade = 2 }
CAT.PAY_FROM = { ["0"] = "after", ["1"] = "first", ["2"] = "trade" }
