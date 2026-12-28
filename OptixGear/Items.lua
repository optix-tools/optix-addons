-- Optix Gear Inspector: reading items
-- Stats come from the item's tooltip, the same text you read: primary stats,
-- armor, every "Equip:" line, the enchant, weapon damage per second. Whether
-- you can wear it comes from the tooltip too: anything the game prints in red
-- (level, class, a weapon skill you don't have) rules it out.
local ADDON, ns = ...
local G = ns.G
local I = {}
G.Items = I
I.cache = {}    -- link -> parsed stats (an item's stats don't change)
I.usable = {}   -- "bag:slot" or "inv:slot" -> true/false (until bags or level change)

-- where each kind of item goes
I.SLOTS = {
	INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
	INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
	INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
	INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
	INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
	INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
I.SLOT_NAMES = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
	[9] = "Wrist", [10] = "Hands", [11] = "Finger", [12] = "Finger", [13] = "Trinket", [14] = "Trinket", [15] = "Back",
	[16] = "Main Hand", [17] = "Off Hand", [18] = "Ranged" }

local function N(s) return tonumber(s) or 0 end
local W   -- (a stat's weight: below)

-- one line of tooltip text -> stats added to t
local SCHOOLS = { shadow = "shadow", fire = "fire", frost = "frost", arcane = "arcane", nature = "nature", holy = "holy" }
local PRIMARY = { strength = "str", agility = "agi", stamina = "sta", intellect = "int", spirit = "spi" }

local function Add(t, k, v) t[k] = (t[k] or 0) + v end

local function ParseEffect(t, s)
	-- (order matters: the narrower wording first)
	local v
	v = s:match("increases damage and healing done by magical spells and effects by up to (%d+)")
		or s:match("spell damage and healing by up to (%d+)")
		or s:match("increases spell power by (%d+)")
		or s:match("increases spell damage by up to (%d+)")
		or s:match("increases damage done by magical spells and effects by up to (%d+)")
	if v then Add(t, "sp", N(v)) return true end
	v = s:match("increases healing done by spells and effects by up to (%d+)") or s:match("increases healing by up to (%d+)")
	if v then Add(t, "heal", N(v)) return true end
	local school
	school, v = s:match("increases damage done by (%a+) spells and effects by up to (%d+)")
	if school and SCHOOLS[school] then Add(t, SCHOOLS[school], N(v)) return true end
	v = s:match("critical strike chance with all spells and attacks by ([%d%.]+)%%")
	if v then Add(t, "scrit", N(v)); Add(t, "crit", N(v)) return true end
	v = s:match("critical strike with spells by ([%d%.]+)%%") or s:match("critical strike chance with spells by ([%d%.]+)%%")
	if v then Add(t, "scrit", N(v)) return true end
	v = s:match("chance to get a critical strike by ([%d%.]+)%%")
	if v then Add(t, "crit", N(v)) return true end
	v = s:match("chance to hit with spells by ([%d%.]+)%%")
	if v then Add(t, "shit", N(v)) return true end
	v = s:match("chance to hit by ([%d%.]+)%%")
	if v then Add(t, "hit", N(v)) return true end
	v = s:match("restores (%d+) mana per 5 sec") or s:match("(%d+) mana every 5 sec") or s:match("mana regen %+?(%d+)")
	if v then Add(t, "mp5", N(v)) return true end
	v = s:match("restores (%d+) health per 5 sec") or s:match("(%d+) health every 5 sec")
	if v then Add(t, "hp5", N(v)) return true end
	v = s:match("%+(%d+) attack power in cat")
	if v then Add(t, "feralap", N(v)) return true end
	v = s:match("%+(%d+) ranged attack power")
	if v then Add(t, "rap", N(v)) return true end
	v = s:match("%+(%d+) attack power")
	if v then Add(t, "ap", N(v)) return true end
	v = s:match("increased defense %+(%d+)") or s:match("defense skill by (%d+)") or s:match("%+(%d+) defense")
	if v then Add(t, "def", N(v)) return true end
	v = s:match("chance to dodge an attack by ([%d%.]+)%%")
	if v then Add(t, "dodge", N(v)) return true end
	v = s:match("chance to parry an attack by ([%d%.]+)%%")
	if v then Add(t, "parry", N(v)) return true end
	v = s:match("chance to block attacks with a shield by ([%d%.]+)%%")
	if v then Add(t, "block", N(v)) return true end
	v = s:match("block value of your shield by (%d+)")
	if v then Add(t, "blockv", N(v)) return true end
	v = s:match("spells pierce (%d+)") or s:match("magical resistances of your spell targets by (%d+)")
	if v then Add(t, "pen", N(v)) return true end
	return false
end

I.ParseEffectText = function(t, s) return ParseEffect(t, s) end

-- an enchant's text: "Spell Power +6 and Armor +40", "+7 Agility", "Minor Speed"...
local function ParseEnchant(t, s)
	for chunk in (s .. " and "):gmatch("(.-) and ") do
		local part = chunk:gsub("^%s+", ""):gsub("%s+$", "")
		local v, stat = part:match("^%+(%d+) (.+)$")
		if not v then stat, v = part:match("^(.-) %+(%d+)$") end
		if v and stat then
			stat = stat:gsub("^all stats$", "all")
			if PRIMARY[stat] then Add(t, PRIMARY[stat], N(v))
			elseif stat == "all" then for _, k in pairs(PRIMARY) do Add(t, k, N(v)) end
			elseif stat == "armor" then Add(t, "armor", N(v))
			elseif stat == "spell power" or stat == "spell damage" or stat == "spell damage and healing" then Add(t, "sp", N(v))
			elseif stat == "healing" or stat == "healing power" or stat == "healing spells" then Add(t, "heal", N(v))
			elseif stat == "attack power" then Add(t, "ap", N(v))
			elseif stat == "defense" then Add(t, "def", N(v))
			elseif stat:match("mana") then Add(t, "mp5", N(v))
			elseif stat == "damage" or stat == "weapon damage" then Add(t, "dmg", N(v))
			end
		else
			ParseEffect(t, part)
		end
	end
end

-- an on-use effect counts for what it gives on average: its stats times the share
-- of the time it's up (20 sec out of every 90 is 22%). One that ends early ("or
-- until you deal a critical effect") counts half of that.
local function UseEffect(t, s)
	local dur = tonumber(s:match("for (%d+) sec")) or ((tonumber(s:match("for (%d+) min")) or 0) * 60)
	local cd = 0
	local cds = s:match("%(([^%(%)]-)cooldown%)")
	if cds then
		cd = (tonumber(cds:match("(%d+) hour")) or 0) * 3600 + (tonumber(cds:match("(%d+) min")) or 0) * 60
			+ (tonumber(cds:match("(%d+) sec")) or 0)
	end
	if dur <= 0 or cd <= 0 then return false end
	local tmp = {}
	if not ParseEffect(tmp, (s:gsub(" for %d+ %a+.*$", ""))) then return false end
	local share = math.min(1, dur / cd) * (s:find("or until", 1, true) and 0.5 or 1)
	for k, v in pairs(tmp) do Add(t, k, v * share) end
	return true
end

local function Red(c)
	return type(c) == "table" and c.r and c.r > 0.95 and (c.g or 1) < 0.2 and (c.b or 1) < 0.2
end

local function LineText(l, side)
	local s = l[side .. "Text"]
	if type(s) ~= "string" or G.IsSecret(s) then return nil end
	return s
end

-- tooltip data -> stats, whether you can wear it, its "unique" group
function I.Parse(data, link)
	local t = { stats = {}, red = false }
	local st = t.stats
	if type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
	for i, l in ipairs(data.lines) do
		if Red(l.leftColor) or Red(l.rightColor) then
			-- (a red line under the name: something you can't meet)
			if i > 1 then t.red = true end
		end
		local raw = LineText(l, "left")
		-- custom Forever items can put "Use: ..." and "Equip: ..." in one line (or one
		-- line with line breaks), so every "Equip:" in a line is read, wherever it sits
		if raw and i > 1 and not raw:lower():match("^equip: ") and raw:lower():find("equip: ", 2, true) then
			for seg in (raw:lower() .. "\n"):gmatch("(.-)\n") do
				local u = seg:match("^use: (.-)%s*equip: ")
				if u then t.onuse = true; UseEffect(st, u) end
				for eff in (seg .. " use: "):gmatch("equip: (.-)%s*use: ") do
					for part in (eff .. " equip: "):gmatch("(.-)%s*equip: ") do
						if part ~= "" then ParseEffect(st, part) end
					end
				end
			end
			raw = nil
		end
		if raw and i > 1 then
			local s = raw:lower()
			local v, stat = s:match("^([%+%-]%d+) (%a+)$")
			if v and PRIMARY[stat] then
				Add(st, PRIMARY[stat], N(v))
			elseif s:match("^%d+ armor$") then
				Add(st, "armor", N(s:match("^(%d+)")))
			elseif s:match("^%d+ block$") then
				Add(st, "blockv", N(s:match("^(%d+)")))
			elseif s:match("^equip: ") then
				ParseEffect(st, s:sub(8))
			elseif s:match("^enchanted: ") then
				ParseEnchant(st, s:sub(12))
				t.enchant = raw:sub(12)
			elseif s:match("^%(([%d%.]+) damage per second%)$") then
				t.dps = tonumber(s:match("([%d%.]+)"))
			elseif s == "unique" then
				t.unique = "item"
			elseif s:match("^unique%-equipped") then
				t.unique = s:match("^unique%-equipped: (.-) %(") or "item"
			elseif s:match("^use: ") then
				t.onuse = true
				UseEffect(st, s:sub(6))
			elseif s:match("^%(%d%) set") then
				-- set bonuses aren't counted
			end
		end
	end
	return t
end

-- what kind of weapon damage an item's DPS counts as
local RANGED_SUB = { Bows = "rdps", Guns = "rdps", Crossbows = "rdps", Thrown = "rdps", Wands = "wdps" }
local function DpsKind(equipLoc, subType)
	if subType and RANGED_SUB[subType] then return RANGED_SUB[subType] end
	if equipLoc == "INVTYPE_RANGED" or equipLoc == "INVTYPE_RANGEDRIGHT" or equipLoc == "INVTYPE_THROWN" then
		return subType == "Wands" and "wdps" or "rdps"
	end
	return "dps"
end

local function Info(link)
	if not link then return nil end
	if C_Item and C_Item.GetItemInfoInstant then
		local id, _, sub, loc, icon = C_Item.GetItemInfoInstant(link)
		return id, sub, loc, icon
	end
	if not GetItemInfoInstant then return nil end
	local id, _, sub, loc, icon = GetItemInfoInstant(link)
	return id, sub, loc, icon
end

local function Quality(link)
	local q
	if C_Item and C_Item.GetItemQualityByID then q = C_Item.GetItemQualityByID(link) end
	if not q then q = select(3, GetItemInfo(link)) end
	return q
end

-- an item, read once: { link, id, loc, sub, icon, stats, dps, dpsKind, unique, red, slots }
function I:Read(link, tipData)
	if not link then return nil end
	local c = self.cache[link]
	if c and not tipData then return c end
	local id, sub, loc, icon = Info(link)
	if not (loc and I.SLOTS[loc]) then return nil end
	local data = tipData
	if not data and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
		local ok, d = pcall(C_TooltipInfo.GetHyperlink, link)
		data = ok and d or nil
	end
	local p = I.Parse(data, link)
	if not p then return nil end
	local item = {
		link = link, id = id, loc = loc, sub = sub, icon = icon, quality = Quality(link),
		stats = p.stats, dps = p.dps, dpsKind = DpsKind(loc, sub), unique = p.unique, enchant = p.enchant, onuse = p.onuse,
		slots = I.SLOTS[loc],
	}
	-- right after login the game may not have the item yet, and its tooltip comes back as little
	-- more than a name: that read isn't kept, the game is asked for the item, and it's read again
	-- when the item arrives (GET_ITEM_INFO_RECEIVED)
	local complete = type(data) == "table" and type(data.lines) == "table" and #data.lines >= 3
	-- a half-loaded tooltip can still have three lines (name, Soulbound, Unique) and no
	-- stats, so a read only counts once it shows the slot line ("Trinket", "Finger", ...)
	if complete then
		local slotText = _G[loc]
		if type(slotText) == "string" and slotText ~= "" then
			local found = false
			for _, l in ipairs(data.lines) do
				local a, b = LineText(l, "left"), LineText(l, "right")
				if a == slotText or b == slotText then found = true break end
			end
			if not found then complete = false end
		end
	end
	if complete and C_Item and C_Item.IsItemDataCachedByID and id then
		local ok, cached = pcall(C_Item.IsItemDataCachedByID, id)
		if ok and cached == false then complete = false end
	end
	item.partial = not complete or nil
	if not complete then
		if id and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
		self.waiting = true
	elseif not tipData then
		self.cache[link] = item
	end
	return item, p.red
end

-- whether you can wear the item in this bag slot (or equipped slot), from its tooltip's red lines
function I:Usable(bag, slot, link)
	local key = (bag == "inv" and "inv:" or (bag .. ":")) .. slot
	local u = self.usable[key]
	if u ~= nil then return u end
	local data
	if C_TooltipInfo then
		local ok, d
		if bag == "inv" then ok, d = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
		else ok, d = pcall(C_TooltipInfo.GetBagItem, bag, slot) end
		data = ok and d or nil
	end
	local p = data and I.Parse(data, link)
	u = not (p and p.red)
	self.usable[key] = u
	return u
end

function I:ClearUsable() wipe(self.usable) end

---------------------------------------------------------------------------
-- Scoring
---------------------------------------------------------------------------
-- a stat's weight. On Forever, gear that says "critical strike" or "chance to hit" without
-- "with spells" counts for spells too (its gear finder scores it so for casters), so for a
-- style with only spell crit/hit those take the spell weights.
W = function(w, k)
	local v = w[k]
	if v then return v end
	if k == "crit" then return w.scrit end
	if k == "hit" then return w.shit end
end
I.Weight = W

-- an item's worth to you: the sum of each stat times its weight. off = it's going in the off hand
-- (a dual-wielder's off-hand weapon hits for half). Returns score, and each stat's share.
function I.Score(item, w, off)
	if not item then return 0 end
	local s = 0
	for k, v in pairs(item.stats) do
		local wt = W(w, k)
		if wt then s = s + wt * v end
	end
	if item.dps and item.dpsKind then
		local wt = w[item.dpsKind] or 0
		if off and item.dpsKind == "dps" then wt = wt * 0.5 end
		s = s + wt * item.dps
	end
	return s
end

-- the stats that differ between two items, biggest effect first: { { key, diff, effect } }
function I.Diff(a, b, w)
	local keys = {}
	for k in pairs(a and a.stats or {}) do keys[k] = true end
	for k in pairs(b and b.stats or {}) do keys[k] = true end
	local out = {}
	for k in pairs(keys) do
		local d = ((a and a.stats[k]) or 0) - ((b and b.stats[k]) or 0)
		if d ~= 0 then out[#out + 1] = { key = k, diff = d, effect = d * (W(w, k) or 0) } end
	end
	local ad, bd = a and a.dps, b and b.dps
	if (ad or bd) and (ad or 0) ~= (bd or 0) then
		local kind = (a and a.dpsKind) or (b and b.dpsKind)
		local d = (ad or 0) - (bd or 0)
		out[#out + 1] = { key = kind, diff = d, effect = d * (w[kind] or 0) }
	end
	table.sort(out, function(x, y) return math.abs(x.effect) > math.abs(y.effect) end)
	return out
end

I.LABELS = {
	str = "Strength", agi = "Agility", sta = "Stamina", int = "Intellect", spi = "Spirit", armor = "Armor",
	ap = "Attack Power", rap = "Ranged AP", feralap = "Feral AP", sp = "Spell Power", heal = "Healing",
	shadow = "Shadow Damage", fire = "Fire Damage", frost = "Frost Damage", arcane = "Arcane Damage",
	nature = "Nature Damage", holy = "Holy Damage", crit = "Crit %", hit = "Hit %", scrit = "Spell Crit %",
	shit = "Spell Hit %", mp5 = "Mana per 5", hp5 = "Health per 5", def = "Defense", dodge = "Dodge %",
	parry = "Parry %", block = "Block %", blockv = "Block Value", dps = "Weapon DPS", rdps = "Ranged DPS",
	wdps = "Wand DPS", pen = "Spell Penetration", dmg = "Weapon Damage",
}
