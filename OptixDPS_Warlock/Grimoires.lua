-- Optix DPS - Warlock: which demon grimoires you're missing.
-- Each demon you summon has its spellbook read (what it knows, and at which rank). At the demon
-- trainer, grimoires are tagged: NEED (the best rank you can use, and your demon hasn't got it),
-- HAVE (it knows that rank or better), SKIP (a better rank is there for you), LEVEL N (not yet),
-- and "summon" when that demon hasn't been out since this was installed. The trainer's list is
-- remembered, so /grimoires lists what's missing anywhere.
local ADDON, ns = ...

-- (which demon each ability belongs to; a name that isn't here is matched against what each
-- demon has been seen to know)
local OWNER = {
	["Firebolt"] = "Imp", ["Blood Pact"] = "Imp", ["Fire Shield"] = "Imp", ["Phase Shift"] = "Imp",
	["Torment"] = "Voidwalker", ["Sacrifice"] = "Voidwalker", ["Consume Shadows"] = "Voidwalker", ["Suffering"] = "Voidwalker",
	["Lash of Pain"] = "Succubus", ["Seduction"] = "Succubus", ["Soothing Kiss"] = "Succubus", ["Lesser Invisibility"] = "Succubus",
	["Devour Magic"] = "Felhunter", ["Tainted Blood"] = "Felhunter", ["Spell Lock"] = "Felhunter", ["Paranoia"] = "Felhunter",
}
local ORDER = { "Imp", "Voidwalker", "Succubus", "Felhunter", "Felguard" }

local db
local function DB()
	if not db then
		OptixDPSWarlockPets = OptixDPSWarlockPets or {}
		db = OptixDPSWarlockPets
		db.pets = db.pets or {}       -- [demon] = { [ability] = rank }
		db.trainer = db.trainer or {} -- [ability] = { [rank] = required level }
	end
	return db
end

local function Clean(v)
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

local function RankOf(sub)
	sub = Clean(sub)
	return tonumber(type(sub) == "string" and sub:match("(%d+)") or "") or 1
end

-- what the demon that's out knows
local function ReadPet()
	local ok, family = pcall(UnitCreatureFamily, "pet")
	family = ok and Clean(family)
	if not family or family == "" then return end
	local known = {}
	local n = 0
	if C_SpellBook and C_SpellBook.HasPetSpells then
		local okN, num = pcall(C_SpellBook.HasPetSpells)
		n = okN and Clean(num) or 0
	elseif HasPetSpells then
		n = Clean((HasPetSpells())) or 0
	end
	for i = 1, n or 0 do
		local name, sub
		if C_SpellBook and C_SpellBook.GetSpellBookItemName and Enum and Enum.SpellBookSpellBank then
			local okS
			okS, name, sub = pcall(C_SpellBook.GetSpellBookItemName, i, Enum.SpellBookSpellBank.Pet)
			if not okS then name = nil end
		elseif GetSpellBookItemName then
			name, sub = GetSpellBookItemName(i, BOOKTYPE_PET or "pet")
		end
		name = Clean(name)
		if name then
			local r = RankOf(sub)
			if not known[name] or r > known[name] then known[name] = r end
		end
	end
	if next(known) then DB().pets[family] = known end
end

local function OwnerOf(ability)
	if OWNER[ability] then return OWNER[ability] end
	for pet, known in pairs(DB().pets) do
		if known[ability] then return pet end
	end
end

-- a grimoire's ability and rank, from its name ("Grimoire of Firebolt (Rank 3)")
local function ParseGrimoire(name)
	name = Clean(name)
	if type(name) ~= "string" then return end
	local ability, rank = name:match("^Grimoire of (.+) %(Rank (%d+)%)$")
	if ability then return ability, tonumber(rank) end
	ability = name:match("^Grimoire of (.+)$")
	if ability then return ability, 1 end
end

-- (the merchant's item names: the old call, or the newer table one)
local function ItemName(i)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local ok, info = pcall(C_MerchantFrame.GetItemInfo, i)
		if ok and type(info) == "table" then return info.name end
	end
	if GetMerchantItemInfo then return (GetMerchantItemInfo(i)) end
end

local function MinLevel(i)
	local link = GetMerchantItemLink(i)
	if link then
		local lvl = select(5, (C_Item and C_Item.GetItemInfo or GetItemInfo)(link))
		lvl = Clean(lvl)
		if lvl and lvl > 0 then return lvl end
	end
end

-- verdict for one grimoire: "need", "have", "later", "summon" (and the demon's name)
local function Verdict(ability, rank, level)
	local pet = OwnerOf(ability)
	local me = UnitLevel("player")
	if level and level > me then return "later", pet end
	-- the best rank of this you can use
	local best = rank
	for r, l in pairs(DB().trainer[ability] or {}) do
		if l <= me and r > best then best = r end
	end
	local known = pet and DB().pets[pet]
	if not known then return "summon", pet end
	local has = known[ability] or 0
	if has >= rank then return "have", pet end
	if rank < best then return "skip", pet end
	return "need", pet
end

---------------------------------------------------------------------------
-- At the trainer
---------------------------------------------------------------------------
local TAG = {
	need = { "NEED", 0.25, 1, 0.3, 1 },
	have = { "HAVE", 0.6, 0.6, 0.6, 0.45 },
	skip = { "SKIP", 0.6, 0.6, 0.6, 0.45 },
	later = { "LEVEL %d", 1, 0.45, 0.35, 0.7 },
	summon = { "SUMMON %s", 1, 0.82, 0, 1 },
}
local tags = {}

local function ScanTrainer()
	local found = false
	for i = 1, GetMerchantNumItems() do
		local ability, rank = ParseGrimoire(ItemName(i))
		if ability then
			found = true
			local t = DB().trainer[ability] or {}
			t[rank] = MinLevel(i) or t[rank] or 1
			DB().trainer[ability] = t
		end
	end
	return found
end

local function Mark()
	if not MerchantFrame or not MerchantFrame:IsShown() or (MerchantFrame.selectedTab or 1) ~= 1 then
		for _, t in pairs(tags) do t:Hide() end
		return
	end
	ScanTrainer()
	local per = MERCHANT_ITEMS_PER_PAGE or 10
	local page = MerchantFrame.page or 1
	for slot = 1, per do
		local item = _G["MerchantItem" .. slot]
		local tag = tags[slot]
		local i = (page - 1) * per + slot
		local ability, rank
		if item and i <= GetMerchantNumItems() then ability, rank = ParseGrimoire(ItemName(i)) end
		if ability then
			if not tag then
				tag = item:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				tag:SetPoint("TOPRIGHT", item, "TOPRIGHT", -2, -1)
				tags[slot] = tag
			end
			local verdict, pet = Verdict(ability, rank, MinLevel(i))
			local s = TAG[verdict]
			tag:SetText(verdict == "later" and s[1]:format(MinLevel(i) or 0) or verdict == "summon" and s[1]:format((pet or "demon"):upper()) or s[1])
			tag:SetTextColor(s[2], s[3], s[4])
			tag:Show()
			item:SetAlpha(s[5])
		else
			if tag then tag:Hide() end
			if item then item:SetAlpha(1) end
		end
	end
end

if MerchantFrame_UpdateMerchantInfo then hooksecurefunc("MerchantFrame_UpdateMerchantInfo", Mark) end
if MerchantFrame_Update then hooksecurefunc("MerchantFrame_Update", Mark) end

---------------------------------------------------------------------------
-- /grimoires: what's missing, demon by demon
---------------------------------------------------------------------------
local function Report()
	local me = UnitLevel("player")
	local head = "|cff5cabffOptix DPS|r grimoires"
	if not next(DB().trainer) then
		print(head .. ": visit a demon trainer once so I can see what they sell.")
		return
	end
	local missing, unseen = {}, {}
	for ability, ranks in pairs(DB().trainer) do
		local best
		for r, l in pairs(ranks) do if l <= me and (not best or r > best) then best = r end end
		if best then
			local pet = OwnerOf(ability) or "?"
			local known = DB().pets[pet]
			if not known then
				unseen[pet] = true
			elseif (known[ability] or 0) < best then
				missing[pet] = missing[pet] or {}
				table.insert(missing[pet], best > 1 and (ability .. " (Rank " .. best .. ")") or ability)
			end
		end
	end
	local any = false
	for _, pet in ipairs(ORDER) do
		if missing[pet] then
			table.sort(missing[pet])
			print(head .. " for your |cffffd200" .. pet .. "|r: " .. table.concat(missing[pet], ", "))
			any = true
		end
	end
	local need = {}
	for _, pet in ipairs(ORDER) do if unseen[pet] then need[#need + 1] = pet end end
	if not any then print(head .. ": your demons have everything the trainer sells for your level.") end
	if #need > 0 then print(head .. ": summon your " .. table.concat(need, ", ") .. " once so I can check them.") end
end
SLASH_OPTIXGRIMOIRES1 = "/grimoires"
SlashCmdList.OPTIXGRIMOIRES = Report

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("SPELLS_CHANGED")
ev:RegisterEvent("PET_BAR_UPDATE")
ev:RegisterUnitEvent("UNIT_PET", "player")
ev:SetScript("OnEvent", function()
	C_Timer.After(0.5, function() pcall(ReadPet) if MerchantFrame and MerchantFrame:IsShown() then Mark() end end)
end)
-- (loaded after you've logged in: read the demon that's already out)
C_Timer.After(1, function() pcall(ReadPet) end)
