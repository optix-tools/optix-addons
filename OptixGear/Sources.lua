-- Optix Gear Inspector: its own item database, and where each item comes from
-- The item list and crafting come from WoW Forever's own game tables (Data\Items.lua,
-- Data\Crafted.lua). Drops, vendors and quest rewards aren't in the game's files,
-- so they come from what's been recorded as people play (Data\Recorded.lua, shipped,
-- plus your own OptixGearLog). Until those fill in, GearQuest Forever and Forever
-- Leveling BiS are asked too, when they're installed: read while the game runs,
-- never copied into Optix.
local ADDON, ns = ...
local G = ns.G
local S = {}
G.Sources = S
local D = ns.DATA or {}

---------------------------------------------------------------------------
-- The item list
---------------------------------------------------------------------------
local INV = { [1] = "INVTYPE_HEAD", [2] = "INVTYPE_NECK", [3] = "INVTYPE_SHOULDER", [5] = "INVTYPE_CHEST",
	[6] = "INVTYPE_WAIST", [7] = "INVTYPE_LEGS", [8] = "INVTYPE_FEET", [9] = "INVTYPE_WRIST", [10] = "INVTYPE_HAND",
	[11] = "INVTYPE_FINGER", [12] = "INVTYPE_TRINKET", [13] = "INVTYPE_WEAPON", [14] = "INVTYPE_SHIELD",
	[15] = "INVTYPE_RANGED", [16] = "INVTYPE_CLOAK", [17] = "INVTYPE_2HWEAPON", [20] = "INVTYPE_ROBE",
	[21] = "INVTYPE_WEAPONMAINHAND", [22] = "INVTYPE_WEAPONOFFHAND", [23] = "INVTYPE_HOLDABLE",
	[25] = "INVTYPE_THROWN", [26] = "INVTYPE_RANGEDRIGHT", [28] = "INVTYPE_RELIC" }
S.INV = INV

local items, crafted
function S:Items()
	if items then return items end
	items = {}
	for line in (D.items or ""):gmatch("[^\n]+") do
		local id, name, inv, c, sub, req, q, allow, bond, ilvl = strsplit(";", line)
		id = tonumber(id)
		if id then
			items[id] = { id = id, name = name, inv = tonumber(inv), class = tonumber(c), sub = tonumber(sub),
				req = tonumber(req) or 1, q = tonumber(q), allow = tonumber(allow) or -1, bond = tonumber(bond), ilvl = tonumber(ilvl) }
		end
	end
	return items
end
function S:Crafted(id)
	if not crafted then
		crafted = {}
		for line in (D.crafted or ""):gmatch("[^\n]+") do
			local i, skill, rank = strsplit(";", line)
			crafted[tonumber(i)] = { skill = tonumber(skill), rank = tonumber(rank) }
		end
	end
	return crafted[id]
end

-- what this class can wear (classic proficiencies; mail and plate from level 40)
local ARMOR = {
	WARRIOR = { 1, 2, 3, 4, 6 }, PALADIN = { 1, 2, 3, 4, 6, 7 }, HUNTER = { 1, 2, 3 }, ROGUE = { 1, 2 },
	PRIEST = { 1 }, SHAMAN = { 1, 2, 3, 6, 9 }, MAGE = { 1 }, WARLOCK = { 1 }, DRUID = { 1, 2, 8 },
}
local WEAPON = {
	WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }, PALADIN = { 0, 1, 4, 5, 6, 7, 8 },
	HUNTER = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 }, ROGUE = { 2, 3, 4, 7, 13, 15, 16, 18 },
	PRIEST = { 4, 10, 15, 19 }, SHAMAN = { 0, 1, 4, 5, 10, 13, 15 }, MAGE = { 7, 10, 15, 19 },
	WARLOCK = { 7, 10, 15, 19 }, DRUID = { 4, 5, 10, 13, 15 },
}
local can
function S:CanWear(e, level)
	local _, class, idx = UnitClass("player")
	if not can then
		can = { armor = {}, weapon = {} }
		for _, s in ipairs(ARMOR[class] or {}) do can.armor[s] = true end
		for _, s in ipairs(WEAPON[class] or {}) do can.weapon[s] = true end
	end
	if e.allow and e.allow > 0 and idx and bit and bit.band then
		if bit.band(e.allow, bit.lshift(1, idx - 1)) == 0 then return false end
	end
	if e.class == 4 then
		if e.inv == 16 or e.sub == 0 then return true end                     -- cloaks, jewellery, trinkets
		if (e.sub == 3 or e.sub == 4) and (class == "WARRIOR" or class == "PALADIN" or class == "HUNTER" or class == "SHAMAN") then
			if e.sub == 4 and (class == "HUNTER" or class == "SHAMAN") then return false end
			if (level or 1) < 40 and e.req < 40 then
				return (e.sub == 3 and (class == "WARRIOR" or class == "PALADIN")) or false
			end
			return true
		end
		return can.armor[e.sub] or false
	elseif e.class == 2 then
		return can.weapon[e.sub] or false
	end
	return false
end

---------------------------------------------------------------------------
-- Where it comes from
---------------------------------------------------------------------------
local function Rec()
	local log, ship = OptixGearLog or {}, D.recorded or {}
	return log, ship
end
local function Money(c)
	c = tonumber(c) or 0
	local g, s = math.floor(c / 10000), math.floor(c / 100) % 100
	if g > 0 then return g .. "g" .. (s > 0 and (" " .. s .. "s") or "") end
	if s > 0 then return s .. "s" end
	return (c % 100) .. "c"
end
local function CostText(cost)
	if not cost or cost == "" then return nil end
	local out = {}
	for part in (cost .. "+"):gmatch("([^+]*)%+") do
		local n, what = part:match("^(%d+)x(.+)$")
		if n then
			local iid = tonumber(what:match("^i(%d+)$") or "")
			local name = iid and (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(iid)) or (not iid and what) or "items"
			out[#out + 1] = n .. " " .. tostring(name)
		elseif part ~= "" then
			out[#out + 1] = Money(part)
		end
	end
	return table.concat(out, " + ")
end
local function Dim(s) return "  |cff7f93b4(" .. s .. ")|r" end
local PVP_ZONES = { ["Alterac Valley"] = true, ["Arathi Basin"] = true, ["Warsong Gulch"] = true }

-- every known source for an item, best first: { kind, line, zone, from }
function S:For(id, e, fact, P)
	local out = {}
	local mine = UnitFactionGroup("player")
	-- crafting, from the game's own tables
	local c = self:Crafted(id)
	if c then
		out[#out + 1] = { kind = "crafted", line = "Crafted: " .. ((D.professions or {})[c.skill] or "?") .. " " .. (c.rank or ""), from = "game" }
	end
	-- what's been recorded: yours, then the shipped notes
	local log, ship = Rec()
	for _, R in ipairs({ log, ship }) do
		for npc, v in pairs((R.vendor or {})[id] or {}) do
			if not v.f or v.f == mine then
				local pvp = PVP_ZONES[v.z or ""] or (v.c and v.c:find("x[^+]*Honor")) or (P and P.PVP_NPC and v.n and P.PVP_NPC[v.n])
				out[#out + 1] = { kind = pvp and "pvp" or "vendor", zone = v.z, from = "seen",
					line = "Vendor: " .. (v.n or ("#" .. npc)) .. (v.z and (", " .. v.z) or "") ..
						((CostText(v.c) and ("  " .. CostText(v.c))) or "") }
			end
		end
		for qid, v in pairs((R.quest or {})[id] or {}) do
			if not v.f or v.f == mine then
				out[#out + 1] = { kind = "quest", zone = v.z, from = "seen",
					line = "Quest: " .. (v.n or ("#" .. qid)) .. (v.z and (", " .. v.z) or "") }
			end
		end
		local best
		for key, n in pairs((R.drop or {})[id] or {}) do
			local K = (R.kills or {})[key] or {}
			local pct = (K.k or 0) >= 3 and (n / K.k * 100) or nil
			if not best or (pct or 0) > (best.pct or 0) then best = { key = key, K = K, pct = pct } end
		end
		if best then
			local K = best.K
			local kind = (K.i == "raid" and "raid") or (K.i == "party" and "dungeon") or "boe"
			local p = best.pct and string.format(" (%s%%)", best.pct >= 1 and string.format("%.0f", best.pct) or string.format("%.1f", best.pct)) or ""
			local who = K.n or (tostring(best.key):sub(1, 1) == "o" and "A chest" or "A creature")
			out[#out + 1] = { kind = kind, zone = K.z, from = "seen", line = who .. (K.z and (", " .. K.z) or "") .. p }
		end
	end
	-- until those fill in: GearQuest Forever's note, when it's loaded
	if fact and P and not (c and P.Kind(fact) == "crafted") then
		out[#out + 1] = { kind = P.Kind(fact), zone = fact.zone, from = "GearQuest", line = P.FactLine(fact, id) }
	end
	-- or Forever Leveling BiS's sources
	if #out == 0 then
		local FLB = _G.ForeverLevelingBiS_API
		if FLB and FLB.GetSources then
			local ok, src = pcall(FLB.GetSources, id)
			if ok and type(src) == "table" then
				for _, s in ipairs(src) do
					if not s.side or s.side == "Both" or s.side == mine then
						local t = s.type
						local kind = (t == "drop" and ((s.zone and P and P.RAIDS[s.zone]) and "raid" or (s.zone and "dungeon") or "boe"))
							or (t == "quest" and "quest") or (t == "vendor" and "vendor") or (t == "craft" and "crafted") or "boe"
						local p = s.pct and string.format(" (%s%%)", s.pct >= 1 and string.format("%.0f", s.pct) or string.format("%.1f", s.pct)) or ""
						local where = s.npc or s.name or s.quest or "?"
						out[#out + 1] = { kind = kind, zone = s.zone, from = "Forever BiS",
							line = (t == "quest" and "Quest: " or t == "vendor" and "Vendor: " or "") .. where .. (s.zone and (", " .. s.zone) or "") .. p }
					end
				end
			end
		end
	end
	-- nothing known, but it's a bind-on-pickup epic at 60 from the raid tier (item level 65 and up, above
	-- every dungeon's epics): a raid drop, so the Raids switch brings it in
	if #out == 0 and e and e.bond == 1 and (e.q or 0) >= 4 and (e.req or 0) >= 60 and (e.ilvl or 0) >= 65 then
		out[#out + 1] = { kind = "raid", zone = "A raid", from = "game",
			line = "Raid drop  |cff7f93b4(which boss isn't known yet)|r" }
	end
	-- nothing known, but it binds when worn: it can be bought and sold
	if #out == 0 and e and e.bond == 2 then
		out[#out + 1] = { kind = "boe", from = "game", line = "Bind on Equip  |cff7f93b4(Auction House or world drop)|r" }
	end
	for _, s in ipairs(out) do
		if s.from == "seen" then s.line = s.line .. Dim("seen")
		elseif s.from == "GearQuest" then s.line = s.line .. Dim("GearQuest")
		elseif s.from == "Forever BiS" then s.line = s.line .. Dim("Forever BiS") end
	end
	return out
end

-- how much of the list Optix knows on its own (for the settings page)
function S:Coverage()
	local log, ship = Rec()
	local n = 0
	for _, R in ipairs({ log, ship }) do
		for _, k in ipairs({ "vendor", "quest", "drop" }) do
			for _ in pairs(R[k] or {}) do n = n + 1 end
		end
	end
	local c = 0
	for _ in (D.crafted or ""):gmatch("[^\n]+") do c = c + 1 end
	return n, c
end
