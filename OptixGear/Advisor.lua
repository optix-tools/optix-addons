-- Optix Gear Inspector: the best you're carrying
-- For every slot: what you wear now, and the best thing in your bags you
-- could wear instead. Rings and trinkets are picked as a pair (and never two
-- of a unique item); weapons as a whole set: a two-hander against a main
-- hand plus a shield, off-hand, or second weapon if you can dual wield.
local ADDON, ns = ...
local G = ns.G
local I = G.Items
local A = {}
G.Advisor = A
A.rows = {}      -- one per slot shown in the window
A.upgrades = {}  -- the rows with something better to wear

local MIN_GAIN = 0.05   -- (ignore "upgrades" smaller than this many points)

-- the gear you're wearing: slot -> item, and the slots whose item couldn't be read yet.
-- A worn item is read from its equipped slot (the same tooltip you see when you point at
-- it); the item link alone can come back empty for a while, and a slot read as empty
-- would make anything look like an upgrade.
local function Equipped()
	local out, unread = {}, {}
	for slot = 1, 18 do
		local link = GetInventoryItemLink("player", slot)
		if link then
			local it = I:Read(link)
			if (not it or it.partial) and C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
				local ok, d = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
				local it2 = ok and d and I:Read(link, d)
				if it2 and not it2.partial then
					it = it2
					I.cache[link] = it2
				end
			end
			if it then
				it = setmetatable({ where = { "inv", slot } }, { __index = it })
				out[slot] = it
				if it.partial then unread[slot] = true end
			else
				unread[slot] = true
			end
		end
	end
	return out, unread
end

-- everything in your bags you can wear: list of items, each with .where = { bag, slot }
local function Carried()
	local out = {}
	local C = C_Container
	local num = C and C.GetContainerNumSlots or GetContainerNumSlots
	local getLink = C and C.GetContainerItemLink or GetContainerItemLink
	for bag = 0, (NUM_BAG_SLOTS or 4) do
		for slot = 1, (num(bag) or 0) do
			local link = getLink(bag, slot)
			if link then
				local it = I:Read(link)
				if it and I:Usable(bag, slot, link) then
					out[#out + 1] = setmetatable({ where = { bag, slot } }, { __index = it })
				end
			end
		end
	end
	return out
end

local function CanDualWield()
	if CanDualWield then
		local ok, v = pcall(CanDualWield)
		if ok and v ~= nil then return v and true or false end
	end
	local _, class = UnitClass("player")
	if class == "ROGUE" then return true end
	if class == "WARRIOR" or class == "HUNTER" then return (UnitLevel("player") or 1) >= 20 end
	return false
end

A.CanDualWield = CanDualWield

-- the best two of a list, never two from the same unique group
local function BestPair(list, w)
	table.sort(list, function(a, b) return a.score > b.score end)
	local a = list[1]
	if not a then return nil, nil end
	for i = 2, #list do
		local b = list[i]
		local clash = a.unique and b.unique and (a.unique ~= "item" and a.unique == b.unique or a.id == b.id)
		if not clash and not (b.where[1] == a.where[1] and b.where[2] == a.where[2]) then return a, b end
	end
	return a, nil
end

function A:Run()
	local style = G.Weights:Current()
	local w = style.w
	self.style = style
	local worn, unread = Equipped()
	local bags = Carried()
	-- nothing is suggested for a slot (or its pair) while what you wear there is still loading
	local blocked = {}
	for slot in pairs(unread) do
		blocked[slot] = true
		if slot == 11 or slot == 12 then blocked[11], blocked[12] = true, true end
		if slot == 13 or slot == 14 then blocked[13], blocked[14] = true, true end
		if slot == 16 or slot == 17 then blocked[16], blocked[17] = true, true end
	end
	self.partial = next(unread) ~= nil
	if self.partial then
		G.Items.waiting = true
		if not self.retry and C_Timer and G.Soon then
			self.retry = true
			C_Timer.After(2, function() self.retry = false; G.Soon() end)
		end
	end
	if G.Bank then
		for _, it in ipairs(G.Bank:Items()) do bags[#bags + 1] = it end
	end
	local rows, upgrades = {}, {}

	-- items you've said not to suggest
	local ignore = G.db.ignore or {}
	for i = #bags, 1, -1 do
		if bags[i].id and ignore[bags[i].id] then table.remove(bags, i) end
	end
	for _, it in ipairs(bags) do it.score = I.Score(it, w) end
	for _, it in pairs(worn) do it.score = I.Score(it, w, it.where[2] == 17) end

	local function Row(slot, cur, best, extra)
		local r = { slot = slot, name = I.SLOT_NAMES[slot], cur = cur, best = best, extra = extra }
		r.curScore = cur and cur.score or 0
		r.bestScore = best and best.score or r.curScore
		r.gain = best and (r.bestScore - r.curScore) or 0
		r.pct = r.curScore > 0 and (r.gain / r.curScore * 100) or nil
		if best then r.diff = I.Diff(best, cur, w) end
		rows[#rows + 1] = r
		-- (never against a worn piece the game hasn't fully sent yet: it reads as worth nothing)
		if best and r.gain > MIN_GAIN and not blocked[slot] and not (cur and cur.partial) then upgrades[#upgrades + 1] = r end
		return r
	end

	-- one-slot pieces
	for _, slot in ipairs({ 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 18 }) do
		local cur, best = worn[slot], nil
		for _, it in ipairs(bags) do
			for _, s in ipairs(it.slots) do
				if s == slot and (not best or it.score > best.score) then best = it end
			end
		end
		if best and cur and best.score <= cur.score then best = nil end
		Row(slot, cur, best)
	end

	-- rings and trinkets: the best pair from what you wear and carry
	for _, pair in ipairs({ { 11, 12 }, { 13, 14 } }) do
		local s1, s2 = pair[1], pair[2]
		local pool = {}
		-- a worn trinket with an on-use effect stays: when it's worth pressing is your call,
		-- and its average value undersells it, so nothing is suggested in its place
		local pinned = {}
		for _, s in ipairs(pair) do
			if worn[s] and s >= 13 and worn[s].onuse then pinned[s] = worn[s] end
		end
		if worn[s1] then pool[#pool + 1] = worn[s1] end
		if worn[s2] then pool[#pool + 1] = worn[s2] end
		for _, it in ipairs(bags) do
			if it.slots[1] == s1 then pool[#pool + 1] = it end
		end
		local a, b
		if pinned[s1] and pinned[s2] then
			a, b = worn[s1], worn[s2]
		elseif pinned[s1] or pinned[s2] then
			local p = pinned[s1] or pinned[s2]
			local rest = {}
			for _, it in ipairs(pool) do
				local clash = it.unique and p.unique and (p.unique ~= "item" and it.unique == p.unique or it.id == p.id)
				if it ~= p and not clash then rest[#rest + 1] = it end
			end
			table.sort(rest, function(x, y) return x.score > y.score end)
			a, b = p, rest[1]
		else
			a, b = BestPair(pool, w)
		end
		-- keep what's already worn where it is; put new pieces in the other slots
		local keep, place = {}, {}
		for _, it in ipairs({ a, b }) do
			if it then
				if it.where[1] == "inv" then keep[it.where[2]] = it else place[#place + 1] = it end
			end
		end
		local free = {}
		for _, s in ipairs(pair) do if not keep[s] then free[#free + 1] = s end end
		-- (fill the slot holding the weaker piece first)
		table.sort(free, function(x, y) return (worn[x] and worn[x].score or -1) < (worn[y] and worn[y].score or -1) end)
		for i, s in ipairs(free) do
			local new = place[i]
			if new and worn[s] and new.score <= worn[s].score then new = nil end
			Row(s, worn[s], new)
		end
		for s, it in pairs(keep) do Row(s, it, nil) end
	end

	-- weapons: the best whole set
	local dual = CanDualWield()
	local mains, offs, twos = {}, {}, {}
	local function consider(it, fromSlot)
		local loc = it.loc
		if loc == "INVTYPE_2HWEAPON" then twos[#twos + 1] = it
		elseif loc == "INVTYPE_WEAPONMAINHAND" then mains[#mains + 1] = it
		elseif loc == "INVTYPE_WEAPON" then
			mains[#mains + 1] = it
			if dual then offs[#offs + 1] = it end
		elseif loc == "INVTYPE_SHIELD" or loc == "INVTYPE_HOLDABLE" or (loc == "INVTYPE_WEAPONOFFHAND" and dual) then
			offs[#offs + 1] = it
		end
	end
	if worn[16] then consider(worn[16]) end
	if worn[17] then consider(worn[17]) end
	for _, it in ipairs(bags) do consider(it) end
	local function sc(it, off) return it and I.Score(it, w, off) or 0 end
	local bestSet, bestScore = nil, -1
	for _, t in ipairs(twos) do
		local v = sc(t)
		if v > bestScore then bestSet, bestScore = { main = t }, v end
	end
	for _, m in ipairs(mains) do
		local v = sc(m)
		if v > bestScore then bestSet, bestScore = { main = m }, v end
		for _, o in ipairs(offs) do
			if o ~= m and not (o.where[1] == m.where[1] and o.where[2] == m.where[2]) then
				local v2 = v + sc(o, true)
				if v2 > bestScore then bestSet, bestScore = { main = m, off = o }, v2 end
			end
		end
	end
	local curScore = sc(worn[16]) + sc(worn[17], true)
	local mainCur, offCur = worn[16], worn[17]
	local function same(x, slot) return x and x.where[1] == "inv" and x.where[2] == slot end
	if bestSet and bestScore > curScore + MIN_GAIN and not (same(bestSet.main, 16) and (bestSet.off == nil and offCur == nil or same(bestSet.off, 17))) then
		-- one row for the whole set: what goes in each hand, and the gain for both together
		local m, o = bestSet.main, bestSet.off
		local r = Row(16, mainCur, m)
		r.name = "Weapons"
		r.cur2, r.best2 = offCur, o
		r.curScore, r.bestScore = curScore, bestScore
		r.gain = bestScore - curScore
		r.pct = curScore > 0 and (r.gain / curScore * 100) or nil
		r.diff = I.Diff(m, mainCur, w)
		r.weapons = true
		r.two = m.loc == "INVTYPE_2HWEAPON"
		if r.gain > MIN_GAIN then
			local listed = false
			for _, u in ipairs(upgrades) do if u == r then listed = true end end
			if not listed then upgrades[#upgrades + 1] = r end
		end
		rows[#rows + 1] = { slot = 17, name = "Off Hand", cur = offCur, curScore = sc(offCur, true), gain = 0, hiddenBy = r }
	else
		Row(16, mainCur, nil)
		Row(17, offCur, nil)
	end

	table.sort(rows, function(a, b)
		local order = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
		local pos = {}
		for i, s in ipairs(order) do pos[s] = i end
		return (pos[a.slot] or 99) < (pos[b.slot] or 99)
	end)
	-- (dedupe: a pair slot added twice)
	local seen, clean = {}, {}
	for _, r in ipairs(rows) do
		if not seen[r.slot] then seen[r.slot] = true; clean[#clean + 1] = r end
	end
	local up, once = {}, {}
	for _, r in ipairs(upgrades) do
		if seen[r.slot] and not once[r] and r.gain > MIN_GAIN then once[r] = true; up[#up + 1] = r end
	end
	self.rows, self.upgrades = clean, up
	return clean
end

---------------------------------------------------------------------------
-- Equipping
---------------------------------------------------------------------------
local function Put(item, slot)
	local wh = item.where
	local C = C_Container
	ClearCursor()
	if wh[1] == "inv" then
		if wh[2] == slot then return end
		PickupInventoryItem(wh[2])
	else
		(C and C.PickupContainerItem or PickupContainerItem)(wh[1], wh[2])
	end
	EquipCursorItem(slot)
	ClearCursor()
end

-- whether a row's pick can be put on right now (gear noted from a closed bank can't)
function A.CanEquip(r)
	if not (r and r.best) then return false end
	if r.best.where[1] == "bank" or (r.best2 and r.best2.where[1] == "bank") then return false end
	return true
end

-- put the row's best item on (both hands, for a weapon set). Gear can't be changed in combat.
function A:Equip(r)
	if not (r and r.best) then return false end
	if not A.CanEquip(r) then
		G:Print("%s is in your bank. Visit a banker to put it on (or take it out first).", r.best.link or "That")
		return false
	end
	if InCombatLockdown() then
		G:Print("can't change gear in combat.")
		return false
	end
	if r.weapons then
		Put(r.best, 16)
		if r.best2 then
			C_Timer.After(0.35, function()
				if InCombatLockdown() then return end
				local o = A:Find(r.best2)
				if o then Put(o, 17) end
			end)
		end
		return true
	end
	local wh = r.best.where
	local C = C_Container
	ClearCursor()
	if wh[1] == "inv" then
		PickupInventoryItem(wh[2])
	else
		(C and C.PickupContainerItem or PickupContainerItem)(wh[1], wh[2])
	end
	EquipCursorItem(r.slot)
	ClearCursor()
	return true
end

-- every upgrade, one after another (the game needs a moment between each)
function A:EquipAll()
	if InCombatLockdown() then G:Print("can't change gear in combat.") return end
	local list = {}
	for _, r in ipairs(self.upgrades) do if A.CanEquip(r) then list[#list + 1] = r end end
	if #list == 0 then G:Print("nothing in your bags beats what you're wearing.") return end
	-- (main hand before off hand, so a two-hander doesn't knock a new off-hand back out)
	table.sort(list, function(a, b) return a.slot < b.slot end)
	local i = 0
	local function step()
		i = i + 1
		local r = list[i]
		if not r then
			G:Refresh(true)
			return
		end
		-- (bag positions move as things go on: find this item again by its link)
		if r.weapons then r.best = A:Find(r.best) or r.best else A:Locate(r) end
		A:Equip(r)
		C_Timer.After(0.35, step)
	end
	step()
end

-- where an item is now (bags or worn): a copy with .where, or nil
function A:Find(item)
	local link = item and item.link
	if not link then return nil end
	for slot = 16, 17 do
		if GetInventoryItemLink("player", slot) == link then
			return setmetatable({ where = { "inv", slot } }, { __index = item })
		end
	end
	local C = C_Container
	local num = C and C.GetContainerNumSlots or GetContainerNumSlots
	local getLink = C and C.GetContainerItemLink or GetContainerItemLink
	local bagList = {}
	for bag = 0, (NUM_BAG_SLOTS or 4) do bagList[#bagList + 1] = bag end
	if G.Bank and G.Bank.open then for _, b in ipairs(G.Bank.Bags()) do bagList[#bagList + 1] = b end end
	for _, bag in ipairs(bagList) do
		for slot = 1, (num(bag) or 0) do
			if getLink(bag, slot) == link then
				return setmetatable({ where = { bag, slot } }, { __index = item })
			end
		end
	end
end

-- find a row's best item again (its bag slot may have changed)
function A:Locate(r)
	local link = r.best and r.best.link
	if not link then return end
	local C = C_Container
	local num = C and C.GetContainerNumSlots or GetContainerNumSlots
	local getLink = C and C.GetContainerItemLink or GetContainerItemLink
	local bagList = {}
	for bag = 0, (NUM_BAG_SLOTS or 4) do bagList[#bagList + 1] = bag end
	if G.Bank and G.Bank.open then for _, b in ipairs(G.Bank.Bags()) do bagList[#bagList + 1] = b end end
	for _, bag in ipairs(bagList) do
		for slot = 1, (num(bag) or 0) do
			if getLink(bag, slot) == link then
				r.best = setmetatable({ where = { bag, slot } }, { __index = r.best })
				return
			end
		end
	end
end
