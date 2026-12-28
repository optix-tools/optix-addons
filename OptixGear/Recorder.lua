-- Optix Gear Inspector: the recorder
-- Like the Wowhead Looter, it notes where gear comes from as you play, into
-- OptixGearLog (account wide):
--   vendors:  what each merchant sells, and for what (gold, items, or currency)
--   quests:   which items each quest rewards
--   drops:    what each creature or chest dropped, and how many you looted, for a drop chance
-- Only gear (anything you can wear) is noted. Gear Inspector reads it straight
-- away, and before each release the notes are merged into the database it ships.
local ADDON, ns = ...
local G = ns.G
local I = G.Items
local R = {}
G.Recorder = R

local function Log()
	OptixGearLog = OptixGearLog or {}
	local L = OptixGearLog
	L.v = 1
	L.vendor = L.vendor or {}
	L.quest = L.quest or {}
	L.drop = L.drop or {}
	L.kills = L.kills or {}
	return L
end
R.Log = Log

local function secret(v) return issecretvalue and issecretvalue(v) end
local function IdOf(link)
	if not link or secret(link) then return nil end
	return tonumber(link:match("item:(%d+)"))
end
-- only gear is worth noting
local function Wearable(id)
	if not id then return false end
	local _, _, _, loc = (C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant)(id)
	return loc and I.SLOTS[loc] and true or false
end
-- "Creature-0-1-2-3-<npcID>-<spawn>" -> "Creature", npcID
local function FromGUID(guid)
	if not guid or secret(guid) then return nil end
	local kind, _, _, _, _, id = strsplit("-", guid)
	return kind, tonumber(id)
end
local function Zone()
	local z = GetRealZoneText and GetRealZoneText()
	if secret(z) then return nil end
	return z
end
local function InstanceKind()
	local inside, t = IsInInstance()
	if inside and (t == "party" or t == "raid") then return t end
	return nil
end
local function Faction() return UnitFactionGroup("player") end
local function Now() return time and time() or 0 end
R.Wearable = Wearable

---------------------------------------------------------------------------
-- Merchants
---------------------------------------------------------------------------
local function Cost(i)
	local price, ext
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local ok, info = pcall(C_MerchantFrame.GetItemInfo, i)
		if ok and info then price, ext = info.price, info.hasExtendedCost end
	else
		local _, _, p, _, _, _, _, e = GetMerchantItemInfo(i)
		price, ext = p, e
	end
	local parts = {}
	if price and price > 0 then parts[#parts + 1] = tostring(price) end   -- copper
	if ext and GetMerchantItemCostInfo then
		local n = GetMerchantItemCostInfo(i) or 0
		for j = 1, n do
			local _, value, link, currency = GetMerchantItemCostItem(i, j)
			local what = (link and IdOf(link) and ("i" .. IdOf(link))) or currency or link
			if what and value then parts[#parts + 1] = value .. "x" .. tostring(what) end
		end
	end
	return table.concat(parts, "+")
end

function R:Merchant()
	local guid = UnitGUID("npc")
	local kind, npc = FromGUID(guid)
	if not npc then return end
	local L = Log()
	local name = UnitName("npc")
	if secret(name) then name = nil end
	for i = 1, (GetMerchantNumItems() or 0) do
		local id = IdOf(GetMerchantItemLink(i))
		if id and Wearable(id) then
			L.vendor[id] = L.vendor[id] or {}
			L.vendor[id][npc] = { n = name, z = Zone(), c = Cost(i), f = Faction(), t = Now() }
		end
	end
end

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------
function R:Quest()
	local qid = GetQuestID and GetQuestID()
	if not qid or qid == 0 then return end
	local L = Log()
	local title = GetTitleText and GetTitleText()
	if secret(title) then title = nil end
	local function note(kind, n)
		for i = 1, (n or 0) do
			local id = IdOf(GetQuestItemLink(kind, i))
			if id and Wearable(id) then
				L.quest[id] = L.quest[id] or {}
				L.quest[id][qid] = { n = title, z = Zone(), f = Faction(), t = Now() }
			end
		end
	end
	note("reward", GetNumQuestRewards and GetNumQuestRewards())
	note("choice", GetNumQuestChoices and GetNumQuestChoices())
end

---------------------------------------------------------------------------
-- Loot: what dropped, and how often (each corpse or chest counts once)
---------------------------------------------------------------------------
local looted = {}       -- corpses seen this session
function R:Loot()
	local L = Log()
	local zone, inst = Zone(), InstanceKind()
	local tname, tguid = UnitName("target"), UnitGUID("target")
	if secret(tname) or secret(tguid) then tname, tguid = nil, nil end
	local seen = {}
	for slot = 1, (GetNumLootItems() or 0) do
		local link = GetLootSlotLink(slot)
		local id = IdOf(link)
		local src = { GetLootSourceInfo(slot) }
		for k = 1, #src, 2 do
			local guid = src[k]
			local kind, npc = FromGUID(guid)
			if npc and (kind == "Creature" or kind == "GameObject" or kind == "Vehicle") then
				local key = (kind == "GameObject" and "o" or "") .. npc
				if not looted[guid] and not seen[guid] then
					seen[guid] = true
					local K = L.kills[key] or { k = 0 }
					K.k = (K.k or 0) + 1
					K.z = zone or K.z
					K.i = inst or K.i
					if guid == tguid and tname then K.n = tname end
					L.kills[key] = K
				end
				if id and Wearable(id) then
					L.drop[id] = L.drop[id] or {}
					L.drop[id][key] = (L.drop[id][key] or 0) + 1
				end
			end
		end
	end
	for guid in pairs(seen) do looted[guid] = true end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "MERCHANT_SHOW", "QUEST_DETAIL", "QUEST_COMPLETE", "LOOT_READY" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
	if G.db and G.db.record == false then return end
	if event == "MERCHANT_SHOW" then
		C_Timer.After(0.2, function() pcall(R.Merchant, R) end)
	elseif event == "QUEST_DETAIL" or event == "QUEST_COMPLETE" then
		pcall(R.Quest, R)
	elseif event == "LOOT_READY" then
		pcall(R.Loot, R)
	end
end)

-- how much has been noted: items, vendors, quests, creatures
function R:Counts()
	local L = Log()
	local n = { vendor = 0, quest = 0, drop = 0, kills = 0 }
	for k in pairs(n) do for _ in pairs(L[k]) do n[k] = n[k] + 1 end end
	return n
end
