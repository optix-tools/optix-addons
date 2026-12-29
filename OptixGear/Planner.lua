-- Optix Gear Inspector: best in slot, and where to get it
-- Every piece of gear your class can use on Forever, scored with your own
-- play style's weights: the best you can wear at your level for each slot
-- (or a few levels ahead), how much it beats what you wear, and exactly where
-- it comes from: the boss and dungeon (with its drop chance), the quest, the
-- profession, the vendor, or the Auction House for Bind on Equip drops.
-- You choose which sources count: dungeons, raids, crafting, BoE, quests,
-- vendors.
--
-- The item list is Optix's own (WoW Forever's game tables, in Data\Items.lua), and every
-- item's stats are read from the game itself. Where gear comes from is Optix's own too
-- (crafting from the game tables; vendors, quests and drops as recorded in play), with
-- GearQuest Forever and Forever Leveling BiS asked as well while they're loaded, until
-- Optix's notes fill in. Nothing from either is copied into this addon.
local ADDON, ns = ...
local G = ns.G
local I = G.Items
local P = {}
G.Planner = P

P.RAIDS = { ["Hyjal Summit"] = true, ["Barrow Deeps"] = true, ["The Barrow Deeps"] = true, ["Onyxia's Lair"] = true,
	["Molten Core"] = true, ["Blackwing Lair"] = true, ["Zul'Gurub"] = true, ["Ruins of Ahn'Qiraj"] = true,
	["Temple of Ahn'Qiraj"] = true, ["Naxxramas"] = true }

-- the kinds of source you can switch on and off, in the order the window lists them
P.KINDS = {
	{ key = "dungeon", label = "Dungeons" },
	{ key = "raid", label = "Raids" },
	{ key = "crafted", label = "Crafting" },
	{ key = "boe", label = "BoE / world" },
	{ key = "quest", label = "Quests" },
	{ key = "vendor", label = "Vendors" },
	{ key = "pvp", label = "PvP rep" },
}
P.DEFAULT_KINDS = { dungeon = true, raid = false, crafted = true, boe = true, quest = true, vendor = true, pvp = false }
P.PVP_REP = { ["The League of Arathor"] = true, ["The Defilers"] = true, ["Stormpike Guard"] = true,
	["Frostwolf Clan"] = true, ["Silverwing Sentinels"] = true, ["Warsong Outriders"] = true }
-- the battleground quartermasters: whatever they sell is a PvP reputation reward, wherever they stand
P.PVP_NPC = { ["Samuel Hawke"] = true, ["Rutherford Twing"] = true, ["Illiyana Moonblaze"] = true,
	["Kelm Hargunth"] = true, ["Thanthaldis Snowgleam"] = true, ["Jekyll Flandring"] = true }

local GQ_SLOT = { Back = 15, Chest = 5, Feet = 8, Finger = 11, Hands = 10, Head = 1, Legs = 7, MainHand = 16, Neck = 2,
	Ranged = 18, SecondaryHand = 17, Shoulder = 3, Trinket = 13, Waist = 6, Wrist = 9 }

---------------------------------------------------------------------------
-- The data
---------------------------------------------------------------------------
local function Loaded(name)
	if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) end
	return IsAddOnLoaded and IsAddOnLoaded(name)
end
local function Load(name)
	if Loaded(name) then return true end
	local fn = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
	if not fn then return false end
	local ok, loaded = pcall(fn, name)
	return ok and loaded and true or false
end

-- why the planner can't run, or nil when it can
function P:Missing()
	if not self.items then return "Reading the item list..." end
	return nil
end

local function Faction()
	local f = UnitFactionGroup("player")
	return f == "Horde" and "Horde" or "Alliance"
end

-- "+1-3 Shadow Spell Power, +4 Intellect" -> stats (the middle of each range)
local SUFFIX = {
	intellect = "int", stamina = "sta", spirit = "spi", agility = "agi", strength = "str", armor = "armor",
	["spell power"] = "sp", ["spell damage"] = "sp", healing = "heal", ["attack power"] = "ap",
	["ranged attack power"] = "rap", defense = "def", ["shadow spell power"] = "shadow", ["fire spell power"] = "fire",
	["frost spell power"] = "frost", ["arcane spell power"] = "arcane", ["nature spell power"] = "nature",
	["holy spell power"] = "holy", ["shadow damage"] = "shadow", ["fire damage"] = "fire", ["frost damage"] = "frost",
	["arcane damage"] = "arcane", ["nature damage"] = "nature", ["holy damage"] = "holy",
}
local function AddSuffix(st, range)
	for part in (range .. ","):gmatch("%s*(.-),") do
		local a, b, label = part:match("^%+(%d+)%-(%d+) (.+)$")
		if not a then a, label = part:match("^%+(%d+) (.+)$"); b = a end
		local k = label and SUFFIX[label:lower()]
		if k then st[k] = (st[k] or 0) + (tonumber(a) + tonumber(b)) / 2 end
	end
end

local PRIM = { str = "str", agi = "agi", sta = "sta", int = "int", spi = "spi", armor = "armor" }
-- stats with no "Equip:" text to read them from (GearQuest's own fields)
local EXTRA = { damageDone = "sp", spShadow = "shadow", spFire = "fire", spFrost = "frost", spArcane = "arcane",
	spNature = "nature", spHoly = "holy", crit = "crit", hit = "hit", defense = "def", dodge = "dodge", parry = "parry",
	blockPct = "block", blockValue = "blockv", ap = "ap", rap = "rap", feralAp = "feralap", spellPen = "pen" }

local function DpsKindFor(loc, sub)
	if sub == "Wands" then return "wdps" end
	if loc == "INVTYPE_RANGED" or loc == "INVTYPE_RANGEDRIGHT" or loc == "INVTYPE_THROWN" then return "rdps" end
	return "dps"
end

-- what kind of source a GearQuest entry is, for the filters
local function Kind(f)
	f = f or {}
	local t = f.sourceType
	if t == "boss_drop" or t == "raid_trash" then
		return (f.zone and P.RAIDS[f.zone]) and "raid" or "dungeon"
	elseif t == "profession" then return "crafted"
	elseif t == "rare_npc" and f.zone and P.instances and P.instances[f.zone] then
		return P.RAIDS[f.zone] and "raid" or "dungeon"
	elseif t == "world_drop" or t == "rare_npc" or t == "container" then return "boe"
	elseif t == "quest_reward" then return "quest"
	elseif t == "vendor" then
		-- battleground reputation vendors are their own switch
		for _, r in ipairs(f.reqRep or {}) do
			if r[1] and P.PVP_REP[r[1]] then return "pvp" end
		end
		if f.zone == "Alterac Valley" or f.zone == "Arathi Basin" or f.zone == "Warsong Gulch" then return "pvp" end
		if f.npc and P.PVP_NPC[f.npc] then return "pvp" end
		return "vendor"
	end
	return "other"
end

P.Kind = Kind

-- build the list once: every item your class can use, for your faction
function P:Build()
	if self.items then return self.items end
	local _, class = UnitClass("player")
	if not class then return nil end
	local lower = class:lower()
	local S = G.Sources
	local level = UnitLevel("player") or 1
	-- GearQuest Forever, when it's installed: its notes on where things come from (read, not copied)
	local facts, early, stats, slotOf, mine = {}, {}, {}, {}, {}
	if _G.GearQuest then
		Load("GearQuestForever_" .. class)
		Load("GearQuestForever_ItemStats")
		local D = _G.GearQuest.Data or {}
		facts = D[lower .. "ItemFacts"] or {}
		early = D[lower .. "Early1to9Facts"] or {}
		stats = D.itemStats or {}
		local packed = D[lower .. "PicksPacked"]
		if packed and packed.rows and packed.slots then
			local rows = packed.rows[Faction()]
			if type(rows) == "string" then
				for sid, si in rows:gmatch("(%d+) (%d+)[^\n]*") do
					local id = tonumber(sid)
					mine[id] = true
					slotOf[id] = slotOf[id] or GQ_SLOT[packed.slots[tonumber(si)]]
				end
			end
		end
	end
	-- every dungeon or raid GearQuest names, so a rare inside one counts as that dungeon
	local instances = {}
	for _, f in pairs(facts) do
		if (f.sourceType == "boss_drop" or f.sourceType == "raid_trash") and f.zone then instances[f.zone] = true end
	end
	self.instances = instances

	local items = {}
	-- the list GearQuest's facts give for an item: its stats until the game sends the real ones
	local function FactStats(id, f)
		local st, row = {}, stats[id] or {}
		for k, key in pairs(PRIM) do
			if row[k] then st[key] = row[k] end
		end
		if f and f.proc then
			for raw in (f.proc:gsub("Equip:%s*", "\1") .. "\1"):gmatch("\1([^\1]*)") do
				local eq = raw:gsub("%s+$", ""):gsub("%.$", "")
				if eq ~= "" then I.ParseEffectText(st, eq:lower()) end
			end
		end
		for k, key in pairs(EXTRA) do
			if row[k] and not st[key] then st[key] = row[k] end
		end
		if f and f.suffixRange then AddSuffix(st, f.suffixRange) end
		return st, row.dps
	end
	local function Put(id, e, f, loc, sub, icon)
		local slots = loc and I.SLOTS[loc]
		if not slots then return end
		-- the icon from the item's ID (the game knows it before the item has ever been seen)
		if not icon then
			if C_Item and C_Item.GetItemIconByID then icon = C_Item.GetItemIconByID(id) end
			if not icon and C_Item and C_Item.GetItemInfoInstant then icon = select(5, C_Item.GetItemInfoInstant(id)) end
			if not icon and GetItemInfoInstant then icon = select(5, GetItemInfoInstant(id)) end
		end
		local st, dps = FactStats(id, f)
		items[id] = {
			id = id, link = "item:" .. id, name = (e and e.name) or (f and f.name), quality = (e and e.q) or (f and f.quality),
			icon = icon, loc = loc, sub = sub, slots = slots, stats = st, dps = dps,
			dpsKind = (e and e.class == 2 and e.sub == 19) and "wdps" or DpsKindFor(loc, sub),
			reqLevel = (e and e.req) or (f and f.reqLevel) or 1, fact = f, entry = e, bond = e and e.bond,
			unique = (slots[1] == 11 or slots[1] == 13) and "item" or nil,
		}
	end
	-- 1. Optix's own list: everything this class can wear
	for id, e in pairs(S:Items()) do
		if S:CanWear(e, level) then
			local f = facts[id] or early[id]
			if f and f.pvpRank then f = nil end
			Put(id, e, f, S.INV[e.inv], nil, nil)
		end
	end
	-- 2. Forever's newer gear that only GearQuest knows so far
	for _, list in ipairs({ facts, early }) do
		for id, f in pairs(list) do
			if not items[id] and f.sourceType ~= "unsourced" and not f.pvpRank and (not next(mine) or mine[id] or early[id]) then
				local loc, sub, icon, x1, x2
				if C_Item and C_Item.GetItemInfoInstant then x1, x2, sub, loc, icon = C_Item.GetItemInfoInstant(id) end
				if not (loc and I.SLOTS[loc]) then
					local s = slotOf[id]
					loc = s and ((s == 16 and (f.hand == "two" and "INVTYPE_2HWEAPON" or "INVTYPE_WEAPONMAINHAND"))
						or (s == 17 and "INVTYPE_HOLDABLE") or (s == 11 and "INVTYPE_FINGER") or (s == 13 and "INVTYPE_TRINKET")) or nil
					if s and not loc then
						for l, sl in pairs(I.SLOTS) do if sl[1] == s then loc = l break end end
					end
				end
				Put(id, nil, f, loc, sub, icon)
			end
		end
	end
	-- 3. gear that's been recorded in play but isn't in either list yet
	for _, R in ipairs({ OptixGearLog or {}, (ns.DATA or {}).recorded or {} }) do
		for _, k in ipairs({ "vendor", "quest", "drop" }) do
			for id in pairs(R[k] or {}) do
				if not items[id] then
					local _, _, _, loc, icon, classID, subID = (C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant)(id)
					local name, _, q, _, req = GetItemInfo(id)
					if loc and I.SLOTS[loc] and req and S:CanWear({ class = classID, sub = subID, inv = 0, req = req, allow = -1 }, level) then
						Put(id, { name = name, q = q, req = req, class = classID, sub = subID, allow = -1 }, nil, loc, nil, icon)
					elseif not req and C_Item and C_Item.RequestLoadItemDataByID then
						pcall(C_Item.RequestLoadItemDataByID, id)
					end
				end
			end
		end
	end
	self.items = items
	return items
end

-- which "Unique-Equipped" group an item is in (two from one group can't be worn together):
-- from its tooltip once the game has the item, else a guess from the same seller and name
-- ("Warden's" and "Watcher's Signet of Brilliance" are both Watcher's Rings)
function P.UniqueGroup(it)
	if it._group ~= nil then return it._group or nil end
	local g
	local full = I:Read("item:" .. it.id)
	if full and full.unique and full.unique ~= "item" then
		g = full.unique
	elseif not full or not full.stats or not next(full.stats) then
		if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, it.id) end
		local f = it.fact or {}
		local tail = it.name and it.name:match("(%S+ %S+)$")
		if f.npc and f.reqRep and tail then g = f.npc .. "|" .. tail end
	end
	rawset(it, "_group", g or false)
	return g
end

---------------------------------------------------------------------------
-- Where it comes from
---------------------------------------------------------------------------
-- GearQuest's note as a short line: "Twilight Lord Kelris, Blackfathom Deeps (4%)"
function P.FactLine(f, id)
	local t = f.sourceType
	local pct
	local FLB = _G.ForeverLevelingBiS_API
	if FLB and FLB.GetSources and (t == "boss_drop" or t == "raid_trash" or t == "rare_npc") then
		local ok, src = pcall(FLB.GetSources, id)
		if ok and type(src) == "table" then
			for _, s in ipairs(src) do
				if s.type == "drop" and s.pct and (not f.npc or s.npc == f.npc) then pct = s.pct break end
			end
		end
	end
	local p = pct and string.format(" (%s%%)", pct >= 1 and string.format("%.0f", pct) or string.format("%.1f", pct)) or ""
	if t == "boss_drop" then return (f.npc or "Boss") .. ", " .. (f.zone or "?") .. p
	elseif t == "raid_trash" then return (f.npc and (f.npc .. ", ") or "Trash, ") .. (f.zone or "?") .. p
	elseif t == "rare_npc" then return "Rare: " .. (f.npc or "?") .. (f.zone and (", " .. f.zone) or "") .. p
	elseif t == "quest_reward" then return "Quest: " .. (f.questName or "?") .. (f.zone and (", " .. f.zone) or "")
	elseif t == "vendor" then return "Vendor: " .. (f.npc or "?") .. (f.zone and (", " .. f.zone) or "") .. (f.reqRep and " (reputation)" or "")
	elseif t == "profession" then return "Crafted: " .. (f.profession or "?") .. (f.instructions and f.instructions:match("skill (%d+)") and (" " .. f.instructions:match("skill (%d+)")) or "")
	elseif t == "world_drop" then return "BoE world drop" .. (f.zone and not f.zoneOpen and (", " .. f.zone) or "") .. "  |cff8a93a6(Auction House)|r"
	elseif t == "container" then return "Found in a container"
	end
	return f.instructions or "?"
end

-- every known source for an item (cached), and the one to show given your source switches
function P:Sources(it)
	if not it.srcs then it.srcs = G.Sources:For(it.id, it.entry, it.fact, P) end
	return it.srcs
end
function P:Pick(it, kinds)
	for _, s in ipairs(self:Sources(it)) do
		if kinds[s.kind] then return s end
	end
end
function P:Source(it)
	local s = it.src or self:Sources(it)[1]
	return s and s.line or "Source not known yet"
end

---------------------------------------------------------------------------
-- The best for each slot
---------------------------------------------------------------------------
local function Have()
	local have = {}
	for slot = 1, 18 do
		local l = GetInventoryItemLink("player", slot)
		local id = l and tonumber(l:match("item:(%d+)"))
		if id then have[id] = "worn" end
	end
	local C = C_Container
	local num = C and C.GetContainerNumSlots or GetContainerNumSlots
	local getLink = C and C.GetContainerItemLink or GetContainerItemLink
	for bag = 0, (NUM_BAG_SLOTS or 4) do
		for s = 1, (num(bag) or 0) do
			local l = getLink(bag, s)
			local id = l and tonumber(l:match("item:(%d+)"))
			if id and not have[id] then have[id] = "bags" end
		end
	end
	return have
end

-- items you've marked as out of reach (a raid your guild doesn't run, a reputation you won't grind)
function P:Skipped()
	G.cdb.skip = G.cdb.skip or {}
	return G.cdb.skip
end

function P:ToggleSkip(id)
	local s = self:Skipped()
	s[id] = not s[id] or nil
end

-- an item's main stats for your style, biggest first: "+18 Spell Power, +1% Crit, +10 Stamina"
function P.Summary(it, w)
	local list = {}
	for k, v in pairs(it.stats or {}) do
		local wt = I.Weight(w, k) or 0
		if v ~= 0 then list[#list + 1] = { k = k, v = v, e = math.abs(v * wt) } end
	end
	if it.dps and it.dps > 0 then
		list[#list + 1] = { k = it.dpsKind or "dps", v = it.dps, e = math.abs(it.dps * (w[it.dpsKind or "dps"] or 0)) }
	end
	table.sort(list, function(a, b) return a.e > b.e end)
	local out = {}
	for i = 1, math.min(5, #list) do
		local s = list[i]
		if s.e >= 0.5 or i == 1 then
			local pct = s.k == "crit" or s.k == "hit" or s.k == "scrit" or s.k == "shit" or s.k == "dodge" or s.k == "parry" or s.k == "block"
			local num = (math.abs(s.v - math.floor(s.v)) > 0.05) and string.format("%.1f", s.v) or string.format("%d", s.v)
			local label = (I.LABELS[s.k] or s.k):gsub(" %%$", "")
			out[#out + 1] = (s.v > 0 and "+" or "") .. num .. (pct and "% " or " ") .. label
		end
	end
	return table.concat(out, ", ")
end

function P:Kinds()
	G.cdb.kinds = G.cdb.kinds or CopyTable(P.DEFAULT_KINDS)
	for k, v in pairs(P.DEFAULT_KINDS) do
		if G.cdb.kinds[k] == nil then G.cdb.kinds[k] = v end
	end
	return G.cdb.kinds
end

-- the plan: for each slot, the best item and two runners-up, with what you wear
-- the game's own tooltip is the truth: once it has an item, its stats replace the
-- list's (random-suffix items keep the list's, since their plain tooltip has no suffix)
local asked = {}
local budget = 0          -- tooltip reads left this pass; the rest come on the next
P.pending = false
function P.Live(it)
	if it.live then return end
	if it.fact and it.fact.suffixRange then return end
	G.db.statCache = G.db.statCache or {}
	local cached = G.db.statCache[it.id]
	if cached and cached.v == 1 then
		it.stats, it.dps, it.live = cached.s, cached.d or it.dps, true
		if cached.u then it.unique = cached.u end
		return
	end
	if budget <= 0 then P.pending = true return end
	budget = budget - 1
	local live = I:Read("item:" .. it.id)
	if live and live.stats and next(live.stats) then
		it.stats = live.stats
		it.dps = live.dps or it.dps
		it.live = true
		if live.unique then it.unique = live.unique end
		G.db.statCache[it.id] = { v = 1, s = live.stats, d = live.dps, u = live.unique }
	elseif not asked[it.id] and C_Item and C_Item.RequestLoadItemDataByID then
		asked[it.id] = true
		pcall(C_Item.RequestLoadItemDataByID, it.id)
	end
end

-- when the game sends an item we asked for, look again (only while Best in slot is open)
local got = CreateFrame("Frame")
pcall(got.RegisterEvent, got, "GET_ITEM_INFO_RECEIVED")
got:SetScript("OnEvent", function(_, _, id)
	if id and asked[id] and G.UI and G.UI.f and G.UI.f:IsShown() and G.db.tab == "bis" and G.Soon then G.Soon() end
end)

function P:Run()
	budget, P.pending = 250, false
	self.rows, self.byZone = {}, {}
	if not self:Build() then return end
	local style = G.Weights:Current()
	local w = style.w
	local kinds = self:Kinds()
	local level = (UnitLevel("player") or 1) + (G.cdb.ahead or 0)
	local have = Have()
	local skip = self:Skipped()
	local dual = G.Advisor.CanDualWield and G.Advisor.CanDualWield() or false
	local per = {}   -- slot -> sorted candidates
	local floor = math.max(1, level - 20)     -- anything far below your level can't be best
	for _, it in pairs(self.items) do
		if it.reqLevel <= level and (it.reqLevel >= floor or have[it.id]) and not skip[it.id] then
			local src = self:Pick(it, kinds)
			if src or have[it.id] then
				P.Live(it)
				local s = I.Score(it, w)
				if s > 0 then
					local c = setmetatable({ score = s, have = have[it.id], src = src, kind = src and src.kind or "other" }, { __index = it })
					for _, slot in ipairs(it.slots) do
						if slot ~= 12 and slot ~= 14 then
							per[slot] = per[slot] or {}
							table.insert(per[slot], c)
						end
					end
				end
			end
		end
	end
	for slot, list in pairs(per) do
		table.sort(list, function(a, b) return a.score > b.score end)
		-- one entry per item name: the item lists can hold several versions of the same item (different
		-- stats under one name), and only the best of them is a real choice
		local seen, out = {}, {}
		for _, c in ipairs(list) do
			local key = c.name or c.id
			if not seen[key] then seen[key] = true; out[#out + 1] = c end
		end
		per[slot] = out
	end

	local worn = {}
	for slot = 1, 18 do
		local l = GetInventoryItemLink("player", slot)
		local it = l and I:Read(l)
		if it then worn[slot] = { item = it, score = I.Score(it, w, slot == 17) } end
	end

	local rows = {}
	local N = math.max(3, math.min(5, G.cdb.options or 5))
	local function Row(slot, name, opts, cur, curScore)
		local best = opts[1]
		local r = { slot = slot, name = name, best = best, cur = cur, curScore = curScore or 0, options = {} }
		r.bestScore = best and best.score or 0
		r.gain = best and (r.bestScore - r.curScore) or 0
		r.pct = r.curScore > 0 and (r.gain / r.curScore * 100) or nil
		r.source = best and self:Source(best)
		for i = 1, math.min(N, #opts) do
			local o = opts[i]
			local g = o.score - r.curScore
			r.options[i] = { item = o, score = o.score, gain = g, pct = r.curScore > 0 and (g / r.curScore * 100) or nil,
				source = self:Source(o), stats = P.Summary(o, w) }
		end
		r.alts = { opts[2], opts[3] }
		rows[#rows + 1] = r
		return r
	end
	local function top(list, n, skip)
		local out = {}
		for _, c in ipairs(list or {}) do
			if not (skip and skip(c)) then out[#out + 1] = c end
			if #out >= n then break end
		end
		return out
	end

	for _, slot in ipairs({ 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 18 }) do
		local cw = worn[slot]
		Row(slot, I.SLOT_NAMES[slot], top(per[slot], N), cw and cw.item, cw and cw.score)
	end
	-- rings and trinkets: the best two that can be worn together
	for _, pair in ipairs({ { 11, 12 }, { 13, 14 } }) do
		local first = top(per[pair[1]], N)
		local a = first[1]
		local ga = a and P.UniqueGroup(a)
		local second = top(per[pair[1]], N, function(c)
			if not a then return false end
			local g = P.UniqueGroup(c)
			return c.id == a.id or (ga and g and ga == g)
		end)
		local w1, w2 = worn[pair[1]], worn[pair[2]]
		-- (the second is compared with the weaker piece you wear)
		local lo, hi = w1, w2
		if (w1 and w1.score or 0) > (w2 and w2.score or 0) then lo, hi = w2, w1 end
		Row(pair[1], I.SLOT_NAMES[pair[1]], first, hi and hi.item, hi and hi.score)
		Row(pair[2], I.SLOT_NAMES[pair[2]], second, lo and lo.item, lo and lo.score)
	end
	-- weapons: a two-hander, or a main hand with an off hand
	local mains, offs, twos = {}, {}, {}
	for _, c in ipairs(per[16] or {}) do
		if c.loc == "INVTYPE_2HWEAPON" then twos[#twos + 1] = c else mains[#mains + 1] = c end
	end
	for _, c in ipairs(per[17] or {}) do
		if c.loc ~= "INVTYPE_WEAPON" or dual then
			offs[#offs + 1] = setmetatable({ score = I.Score(c, w, true) }, { __index = c })
		end
	end
	table.sort(offs, function(a, b) return a.score > b.score end)
	local bestMain = mains[1]
	local offList = top(offs, N, function(c) return bestMain and c.id == bestMain.id end)
	local setScore = (bestMain and bestMain.score or 0) + (offList[1] and offList[1].score or 0)
	local curW = (worn[16] and worn[16].score or 0) + (worn[17] and worn[17].score or 0)
	if twos[1] and twos[1].score >= setScore then
		local r = Row(16, "Weapons", top(twos, N), worn[16] and worn[16].item, curW)
		r.two = true
	else
		Row(16, "Main Hand", top(mains, N), worn[16] and worn[16].item, worn[16] and worn[16].score)
		Row(17, "Off Hand", offList, worn[17] and worn[17].item, worn[17] and worn[17].score)
	end

	-- where to go: each dungeon or raid, and the slots it would upgrade
	local zones = {}
	for _, r in ipairs(rows) do
		local b = r.best
		if b and not b.have and r.gain > 0.05 and (b.kind == "dungeon" or b.kind == "raid") then
			local z = (b.src and b.src.zone) or "?"
			zones[z] = zones[z] or { zone = z, raid = b.kind == "raid", rows = {}, gain = 0 }
			table.insert(zones[z].rows, r)
			zones[z].gain = zones[z].gain + r.gain
		end
	end
	local list = {}
	for _, z in pairs(zones) do list[#list + 1] = z end
	table.sort(list, function(a, b) return a.gain > b.gain end)
	self.rows, self.byZone, self.style = rows, list, style
	-- more items still to read from the game: carry on shortly
	if P.pending and G.Soon and G.UI and G.UI.f and G.UI.f:IsShown() and G.db.tab == "bis" then
		C_Timer.After(0.6, G.Soon)
	end
end
