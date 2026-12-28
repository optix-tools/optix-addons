-- Optix Map: who the bosses are. Level, rank, title, what they drop and which quests need them,
-- from QuestieDB, worked out once per dungeon in the background the first time you open its map.
local _, ns = ...
local B = {}
ns.Boss = B

local RANK = { [1] = "Elite", [2] = "Rare Elite", [3] = "Boss", [4] = "Rare" }
local QUALITY = ITEM_QUALITY_COLORS
local info = {}          -- [instance] = { ready, bosses = { [name] = boss } }
local building = {}

local lib
local function DB()
	if lib == nil then
		lib = false
		if GetLibQuestieDB then
			local ok, l = pcall(GetLibQuestieDB, 6, "OptixMap")
			if ok and l then lib = l end
		end
	end
	return lib or nil
end

-- every boss name a dungeon's map knows: its pins on every floor, and its list
function B.Names(inst)
	local d = ns.Dungeons[inst]
	local out, seen = {}, {}
	local function add(name, floor, x, y, journal)
		if not seen[name] then
			seen[name] = { name = name, floor = floor, x = x, y = y, journal = journal }
			out[#out + 1] = seen[name]
		end
	end
	for fi, fl in ipairs(d.floors) do
		for _, b in ipairs(fl.bosses) do add(b[1], fi, b[2], b[3], b[4]) end
	end
	for _, n in ipairs(d.bossList or {}) do add(n) end
	return out
end

local function Pick(ids, area)
	local Npc = lib.Npc
	local best, bestScore
	for _, id in ipairs(ids or {}) do
		local here = area and area > 0 and Npc.zoneID(id) == area
		local score = (here and 1000 or 0) + (Npc.rank(id) or 0) * 100 + (Npc.maxLevel(id) or 0)
		if not bestScore or score > bestScore then best, bestScore = id, score end
	end
	return best, best and area and area > 0 and Npc.zoneID(best) == area
end

local function Build(inst, done)
	local L = DB()
	if not L or not L.Npc or building[inst] then return end
	building[inst] = true
	local d = ns.Dungeons[inst]
	local co = coroutine.create(function()
		local Npc, Item, Quest = L.Npc, L.Item, L.Quest
		if Npc.BuildNameIndexAsync then Npc.BuildNameIndexAsync(400) else Npc.BuildNameIndex() end
		local bosses, byNpc = {}, {}
		for _, e in ipairs(B.Names(inst)) do
			local id, here = Pick(Npc.IdsByName(e.name), d.area)
			-- a boss from MoP's journal counts only if WoW Forever has it in this dungeon
			if id and (here or not e.journal) then
				local b = { name = e.name, id = id, here = here, sub = Npc.subName(id), lo = Npc.minLevel(id), hi = Npc.maxLevel(id),
					rank = Npc.rank(id), loot = {}, quests = {}, qseen = {} }
				bosses[e.name] = b
				byNpc[id] = b
			end
		end
		-- what they drop: one pass over every item
		local itemBoss = {}
		local n = 0
		for _, item in ipairs(Item.GetAllIds() or {}) do
			local drops = Item.npcDrops(item)
			if drops then
				for _, npc in ipairs(drops) do
					local b = byNpc[npc]
					if b then
						b.loot[#b.loot + 1] = item
						itemBoss[item] = itemBoss[item] or {}
						itemBoss[item][#itemBoss[item] + 1] = b
					end
				end
			end
			n = n + 1
			if n % 400 == 0 then coroutine.yield() end
		end
		-- which quests need them: kill them, bring something they drop, or start from their loot
		local function addQuest(b, q)
			if not b.qseen[q] then b.qseen[q] = true b.quests[#b.quests + 1] = q end
		end
		for item, list in pairs(itemBoss) do
			local q = Item.startQuest(item)
			if q then for _, b in ipairs(list) do addQuest(b, q) end end
		end
		n = 0
		for _, q in ipairs(Quest.GetAllIds() or {}) do
			local obj = Quest.objectives(q)
			if obj then
				for _, c in ipairs(obj[1] or {}) do
					local b = byNpc[c[1]]
					if b then addQuest(b, q) end
				end
				for _, it in ipairs(obj[3] or {}) do
					for _, b in ipairs(itemBoss[it[1]] or {}) do addQuest(b, q) end
				end
			end
			n = n + 1
			if n % 300 == 0 then coroutine.yield() end
		end
		for _, b in pairs(bosses) do
			table.sort(b.loot, function(a, c) return (Item.itemLevel(a) or 0) > (Item.itemLevel(c) or 0) end)
			b.qseen = nil
		end
		info[inst] = { ready = true, bosses = bosses }
	end)
	local ticker
	ticker = C_Timer.NewTicker(0, function()
		local ok, err = coroutine.resume(co)
		if not ok or coroutine.status(co) == "dead" then
			ticker:Cancel()
			building[inst] = nil
			if not ok then
				info[inst] = { ready = true, bosses = {}, failed = true }
				if ns.debug then ns.Print("bosses: " .. tostring(err)) end
			end
			if done then done() end
		end
	end)
end

-- start working a dungeon out (opening its map does this)
function B.Prepare(inst)
	if info[inst] or building[inst] then return end
	if not DB() then info[inst] = { ready = true, bosses = {}, noDB = true } return end
	Build(inst, function()
		if ns.Pins then ns.Pins.Refresh() end
		ns.Redraw()
		if B.OnReady then B.OnReady(inst) end
		if B.RefreshCard then B.RefreshCard() end
		if B.tipOwner and B.tipOwner:IsMouseOver() and B.tipOwner.bossName then B.Show(B.tipOwner, inst, B.tipOwner.bossName) end
	end)
end

-- is this boss really here (a journal boss needs WoW Forever to have it)?
function B.Valid(inst, name, journal)
	if not journal then return true end
	local i = info[inst]
	return i and i.ready and i.bosses[name] ~= nil and i.bosses[name].here
end

function B.Get(inst, name)
	local i = info[inst]
	return i and i.bosses[name], i and i.ready
end

local function QuestState(q)
	if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(q) then return "done" end
	if C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(q) then return "log" end
	if GetQuestLogIndexByID and (GetQuestLogIndexByID(q) or 0) > 0 then return "log" end
end

local pending = {}
local MAX_LOOT = 14

function B.Show(owner, inst, name)
	B.tipOwner = owner
	owner.bossName = name
	local GT = GameTooltip
	GT:SetOwner(owner, "ANCHOR_RIGHT")
	local b, ready = B.Get(inst, name)
	GT:SetText(name, 1, 0.82, 0)
	if not b then
		local i = info[inst]
		if i and i.noDB then GT:AddLine("Install QuestieDB for this boss's level, loot and quests.", 0.7, 0.7, 0.7, true)
		elseif not ready then GT:AddLine("Looking up this boss...", 0.7, 0.7, 0.7) B.Prepare(inst)
		else GT:AddLine("No details for this one.", 0.7, 0.7, 0.7) end
		GT:Show()
		return
	end
	if b.sub and b.sub ~= "" then GT:AddLine("<" .. b.sub .. ">", 0.8, 0.8, 0.8) end
	local lvl = b.lo and (b.lo == b.hi and tostring(b.lo) or (b.lo .. "-" .. b.hi)) or "?"
	local c = { r = 1, g = 1, b = 1 }
	if b.hi and GetQuestDifficultyColor then c = GetQuestDifficultyColor(b.hi) or c end
	GT:AddLine("Level " .. lvl .. (RANK[b.rank] and ("  " .. RANK[b.rank]) or ""), c.r, c.g, c.b)

	if #b.quests > 0 then
		GT:AddLine(" ")
		GT:AddLine("Quests", 1, 0.82, 0)
		for _, q in ipairs(b.quests) do
			local qn = lib.Quest.name(q) or ("Quest " .. q)
			local ql = lib.Quest.questLevel(q)
			local st = QuestState(q)
			local right = st == "done" and "|cff7f7f7fdone|r" or st == "log" and "|cff40ff40in your log|r" or ""
			local col = st == "done" and 0.5 or 1
			GT:AddDoubleLine((ql and ("[" .. ql .. "] ") or "") .. qn, right, col, col, st == "done" and 0.5 or 0.6)
		end
	end

	if #b.loot > 0 then
		GT:AddLine(" ")
		GT:AddLine("Loot", 1, 0.82, 0)
		local shown, waiting = 0, false
		-- best first: by quality (once the game has the item), then item level
		local list = {}
		for _, item in ipairs(b.loot) do
			local nm, _, q = C_Item.GetItemInfo(item)
			if not nm then
				waiting = true
				if not pending[item] and C_Item.RequestLoadItemDataByID then pending[item] = true C_Item.RequestLoadItemDataByID(item) end
			end
			list[#list + 1] = { item, nm, q or 1 }
		end
		table.sort(list, function(x, y) if x[3] ~= y[3] then return x[3] > y[3] end return false end)
		for _, e in ipairs(list) do
			if shown >= MAX_LOOT then break end
			local item, nm, q = e[1], e[2], e[3]
			if nm and q >= 2 or (#list <= MAX_LOOT and nm) then
				local qc = QUALITY and QUALITY[q] or { r = 1, g = 1, b = 1 }
				local il = lib.Item.itemLevel(item)
				local rl = lib.Item.requiredLevel(item)
				local right = (rl and rl > 1) and ("|cff9d9d9dreq " .. rl .. "|r") or (il and ("|cff9d9d9dilvl " .. il .. "|r")) or ""
				GT:AddDoubleLine(nm, right, qc.r, qc.g, qc.b)
				shown = shown + 1
			end
		end
		local rest = #list - shown
		if waiting then GT:AddLine("Loading item names...", 0.6, 0.6, 0.6)
		elseif rest > 0 then GT:AddLine("and " .. rest .. " more (common and below)", 0.6, 0.6, 0.6) end
	elseif #b.quests == 0 then
		GT:AddLine(" ")
		GT:AddLine("No loot or quests known.", 0.6, 0.6, 0.6)
	end
	GT:Show()
end

-- item names arrive a moment later: refresh the open boss tooltip once they do
local ev = CreateFrame("Frame")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
local again = false
ev:SetScript("OnEvent", function(_, _, item)
	if not pending[item] then return end
	pending[item] = nil
	if again then return end
	again = true
	C_Timer.After(0.15, function()
		again = false
		local o = B.tipOwner
		if o and o:IsMouseOver() and o.bossName and GameTooltip:IsOwned(o) and ns.view.dungeon then
			B.Show(o, ns.view.dungeon.inst, o.bossName)
		end
	end)
end)

---------------------------------------------------------------------------
-- The boss card: a panel you can move onto, with every quest and item you can hover and click
---------------------------------------------------------------------------
local CW = 320
local card = CreateFrame("Frame", "OptixMapBossCard", ns.frame, "BackdropTemplate")
card:SetSize(CW, 420)
card:SetFrameStrata("DIALOG")
card:SetFrameLevel(ns.frame:GetFrameLevel() + 80)
OptixKit:SkinPanel(card, { accent = { 0.498, 0.839, 0.690 }, radius = 12, glowW = 260, glowH = 120 })
card:EnableMouse(true)
card:Hide()

local cTitle = OptixKit:Text(card, "head", 15, OptixKit.C.text, "OVERLAY")
cTitle:SetPoint("TOPLEFT", 10, -8)
cTitle:SetPoint("TOPRIGHT", -30, -8)
cTitle:SetJustifyH("LEFT")
local cSub = OptixKit:Text(card, "body", 11, OptixKit.C.body, "OVERLAY")
cSub:SetPoint("TOPLEFT", cTitle, "BOTTOMLEFT", 0, -3)
local cClose = CreateFrame("Button", nil, card, "UIPanelCloseButton")
cClose:SetPoint("TOPRIGHT", 2, 2)
cClose:SetScript("OnClick", function() card.pinned = false card:Hide() end)
local cPin = OptixKit:Text(card, "body", 11, OptixKit.C.dim, "OVERLAY")
cPin:SetPoint("BOTTOMRIGHT", -8, 5)

local cScroll = CreateFrame("ScrollFrame", "OptixMapBossCardScroll", card, "UIPanelScrollFrameTemplate")
cScroll:SetPoint("TOPLEFT", 6, -50)
cScroll:SetPoint("BOTTOMRIGHT", -26, 20)
local cBody = CreateFrame("Frame", nil, cScroll)
cBody:SetSize(CW - 34, 10)
cScroll:SetScrollChild(cBody)

local headers, qrows, irows = {}, {}, {}

local function Header(i)
	local h = headers[i]
	if not h then
		h = OptixKit:Text(cBody, "semi", 13, OptixKit.C.gold, "OVERLAY")
		h:SetJustifyH("LEFT")
		headers[i] = h
	end
	return h
end

local function RowBase(parent)
	local r = CreateFrame("Button", nil, parent)
	r:SetSize(CW - 34, 18)
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(0.36, 0.67, 1, 0.18)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	return r
end

local function ItemLink(id)
	local _, link = C_Item.GetItemInfo(id)
	return link or ("item:" .. id)
end

local function QRow(i)
	local r = qrows[i]
	if r then return r end
	r = RowBase(cBody)
	r.text = OptixKit:Text(r, "body", 11, OptixKit.C.body, "OVERLAY")
	r.text:SetPoint("LEFT", 4, 0)
	r.text:SetPoint("RIGHT", -70, 0)
	r.text:SetJustifyH("LEFT")
	r.text:SetWordWrap(false)
	r.state = OptixKit:Text(r, "body", 11, OptixKit.C.body, "OVERLAY")
	r.state:SetPoint("RIGHT", -4, 0)
	r:SetScript("OnEnter", function(self)
		local q = self.quest
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(lib.Quest.name(q) or ("Quest " .. q), 1, 0.82, 0)
		local ql, rl = lib.Quest.questLevel(q), lib.Quest.requiredLevel(q)
		if ql then GameTooltip:AddLine("Level " .. ql .. ((rl and rl > 0) and ("   (needs level " .. rl .. ")") or ""), 0.8, 0.8, 0.8) end
		local st = self.st
		if st == "log" and C_QuestLog and C_QuestLog.GetQuestObjectives then
			GameTooltip:AddLine("In your quest log", 0.3, 1, 0.3)
			for _, o in ipairs(C_QuestLog.GetQuestObjectives(q) or {}) do
				if o.text then GameTooltip:AddLine("- " .. o.text, 1, 1, 1, true) end
			end
		else
			if st == "done" then GameTooltip:AddLine("Done", 0.5, 0.5, 0.5) end
			for _, line in ipairs(lib.Quest.objectivesText(q) or {}) do GameTooltip:AddLine(line, 1, 1, 1, true) end
		end
		if st == "log" then GameTooltip:AddLine("Click to open it", 0.6, 0.6, 0.6) end
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnClick", function(self)
		if self.st == "log" and ns.Quests then ns.Quests.ShowDetails(self.quest) end
	end)
	qrows[i] = r
	return r
end

local function IRow(i)
	local r = irows[i]
	if r then return r end
	r = RowBase(cBody)
	r:SetHeight(22)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(20, 20)
	r.icon:SetPoint("LEFT", 2, 0)
	r.text = OptixKit:Text(r, "body", 11, OptixKit.C.body, "OVERLAY")
	r.text:SetPoint("LEFT", r.icon, "RIGHT", 5, 0)
	r.text:SetPoint("RIGHT", -52, 0)
	r.text:SetJustifyH("LEFT")
	r.text:SetWordWrap(false)
	r.req = OptixKit:Text(r, "body", 11, OptixKit.C.dim, "OVERLAY")
	r.req:SetPoint("RIGHT", -4, 0)
	r:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.item) else GameTooltip:SetHyperlink("item:" .. self.item) end
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnClick", function(self)
		local link = ItemLink(self.item)
		if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(link) return end
		if IsModifiedClick and IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(link) return end
		if ItemRefTooltip then
			ShowUIPanel(ItemRefTooltip)
			if not ItemRefTooltip:IsShown() then ItemRefTooltip:SetOwner(UIParent, "ANCHOR_PRESERVE") end
			ItemRefTooltip:SetHyperlink(link)
		end
	end)
	irows[i] = r
	return r
end

local cardInst, cardName, cardOwner, away = nil, nil, nil, 0

local function FillCard()
	local inst, name = cardInst, cardName
	local b, ready = B.Get(inst, name)
	cTitle:SetText(name)
	local nh, nq, ni, y = 0, 0, 0, 0
	local function head(text)
		nh = nh + 1
		local h = Header(nh)
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", cBody, "TOPLEFT", 2, -y - 2)
		h:SetText(text)
		h:Show()
		y = y + 20
	end
	if not b then
		local i = info[inst]
		cSub:SetText(i and i.noDB and "Install QuestieDB for this boss's details." or (not ready and "Looking up this boss..." or "No details for this one."))
		if not ready then B.Prepare(inst) end
	else
		local lvl = b.lo and (b.lo == b.hi and tostring(b.lo) or (b.lo .. "-" .. b.hi)) or "?"
		local c = (b.hi and GetQuestDifficultyColor) and GetQuestDifficultyColor(b.hi) or { r = 1, g = 1, b = 1 }
		cSub:SetText(string.format("|cff%02x%02x%02xLevel %s%s|r%s", c.r * 255, c.g * 255, c.b * 255, lvl, RANK[b.rank] and ("  " .. RANK[b.rank]) or "",
			(b.sub and b.sub ~= "") and ("   |cffc0c0c0<" .. b.sub .. ">|r") or ""))
		-- quests, once each by name (class and faction copies share one), none without a name
		local seen, qs = {}, {}
		for _, q in ipairs(b.quests) do
			local qn = q and q > 0 and lib.Quest.name(q)
			if qn and not seen[qn] then
				seen[qn] = true
				qs[#qs + 1] = q
			elseif qn and QuestState(q) == "log" then
				-- (the copy you actually have wins)
				for k, o in ipairs(qs) do if lib.Quest.name(o) == qn then qs[k] = q end end
			end
		end
		if #qs > 0 then
			head("Quests")
			for _, q in ipairs(qs) do
				nq = nq + 1
				local r = QRow(nq)
				r.quest, r.st = q, QuestState(q)
				local ql = lib.Quest.questLevel(q)
				r.text:SetText((ql and ("[" .. ql .. "] ") or "") .. lib.Quest.name(q))
				r.text:SetTextColor(r.st == "done" and 0.5 or 1, r.st == "done" and 0.5 or 0.82, r.st == "done" and 0.5 or 0)
				r.state:SetText(r.st == "done" and "|cff7f7f7fdone|r" or r.st == "log" and "|cff40ff40in your log|r" or "")
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", cBody, "TOPLEFT", 0, -y)
				r:Show()
				y = y + 18
			end
			y = y + 6
		end
		if #b.loot > 0 then
			head("Loot")
			local list = {}
			for _, item in ipairs(b.loot) do
				local nm, _, q, _, _, _, _, _, _, tex = C_Item.GetItemInfo(item)
				if not nm and C_Item.RequestLoadItemDataByID and not pending[item] then pending[item] = true C_Item.RequestLoadItemDataByID(item) end
				list[#list + 1] = { item, nm, q or -1, tex }
			end
			table.sort(list, function(x, z) if x[3] ~= z[3] then return x[3] > z[3] end return x[1] < z[1] end)
			for _, e in ipairs(list) do
				ni = ni + 1
				local r = IRow(ni)
				r.item = e[1]
				r.icon:SetTexture(e[4] or (C_Item.GetItemIconByID and C_Item.GetItemIconByID(e[1])) or 134400)
				local qc = (e[3] >= 0 and QUALITY and QUALITY[e[3]]) or { r = 0.7, g = 0.7, b = 0.7 }
				r.text:SetText(e[2] or ("Item " .. e[1]))
				r.text:SetTextColor(qc.r, qc.g, qc.b)
				local rl, il = lib.Item.requiredLevel(e[1]), lib.Item.itemLevel(e[1])
				r.req:SetText((rl and rl > 1) and ("req " .. rl) or (il and il > 1 and ("ilvl " .. il)) or "")
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", cBody, "TOPLEFT", 0, -y)
				r:Show()
				y = y + 22
			end
		end
		if #qs == 0 and #b.loot == 0 then head("|cff9d9d9dNo loot or quests known.|r") end
	end
	for k = nh + 1, #headers do headers[k]:Hide() end
	for k = nq + 1, #qrows do qrows[k]:Hide() end
	for k = ni + 1, #irows do irows[k]:Hide() end
	cBody:SetHeight(math.max(10, y))
	local h = math.min(math.max(140, y + 74), (ns.canvas:GetHeight() or 500) - 20)
	card:SetHeight(h)
	cPin:SetText(card.pinned and "pinned: X to close" or "click the boss to pin")
end

-- open the card for a boss: beside the boss list, or beside the map
function B.Card(owner, inst, name, pin)
	if card.pinned and not pin and card:IsShown() and cardName ~= name then return end
	cardInst, cardName, cardOwner = inst, name, owner
	if pin then card.pinned = true end
	card:ClearAllPoints()
	local anchor = B.cardAnchor
	if anchor and anchor:IsShown() then card:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 6, 0)
	else card:SetPoint("TOPLEFT", ns.canvas, "TOPLEFT", 8, -8) end
	cScroll:SetVerticalScroll(0)
	FillCard()
	card:Show()
	away = 0
end

-- a hovered (not pinned) card closes a moment after the mouse leaves both it and the boss
card:SetScript("OnUpdate", function(self, el)
	if self.pinned then return end
	if self:IsMouseOver() or (cardOwner and cardOwner:IsMouseOver()) then away = 0 return end
	away = away + el
	if away > 0.35 then self:Hide() end
end)
card:SetScript("OnHide", function(self) self.pinned = false end)
ns.frame:HookScript("OnHide", function() card:Hide() end)

-- refresh when the boss's details or item names arrive
local prevReady = B.OnReady
local function refreshCard()
	if card:IsShown() then FillCard() end
end
local evc = CreateFrame("Frame")
evc:RegisterEvent("GET_ITEM_INFO_RECEIVED")
local soon = false
evc:SetScript("OnEvent", function()
	if not card:IsShown() or soon then return end
	soon = true
	C_Timer.After(0.2, function() soon = false refreshCard() end)
end)
B.RefreshCard = refreshCard
function B.HideCard() if not card.pinned then card:Hide() end end
function B.Close() card:Hide() end
