-- Optix DPS: talent builds
-- A build is the order to spend your points, level 10 to 60. Optix DPS
-- compares it with the talents you have, tells you where your next point
-- goes (in chat when you level up, and with a marker in the talent window),
-- and points out talents that differ from the build. It never spends points
-- for you.
--
-- Builds come from the class module:
--   builds = { affliction = { { key = "leveling", title = "...", source = "...",
--       order = { "Improved Corruption", 5, "Improved Drains", 3, ... } } } }
-- (a name followed by how many points, in the order you take them)
local ADDON, ns = ...
local DPS = ns.DPS
local Read = DPS.Read

local T = {}
DPS.Talents = T
T.byName = {}
T.tabs = {}

---------------------------------------------------------------------------
-- Your talents
---------------------------------------------------------------------------
local function FirstString(...)
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) == "string" and v ~= "" then return v end
	end
end

-- WoW Forever reads talents through C_SpecializationInfo.GetTalentInfo({
-- specializationIndex = tree, talentIndex = n }); older clients use the
-- global GetTalentInfo(tree, n). Both are tried.
local IsSecret = DPS.IsSecret
local function TalentInfo(tab, i)
	local C = C_SpecializationInfo
	if C and C.GetTalentInfo then
		local ok, r = pcall(C.GetTalentInfo, { specializationIndex = tab, talentIndex = i })
		if not (ok and type(r) == "table") then
			ok, r = pcall(C.GetTalentInfo, { specializationIndex = tab, talentIndex = i, groupIndex = 1 })
		end
		if not (ok and type(r) == "table") then
			ok, r = pcall(C.GetTalentInfo, { specializationIndex = tab, talentIndex = i, target = "player" })
		end
		if ok and type(r) == "table" and not IsSecret(r) and type(r.name) == "string" and not IsSecret(r.name) then
			T.api = "C_SpecializationInfo"
			local rank, max = r.rank, r.maxRank
			if IsSecret(rank) then rank = nil end
			if IsSecret(max) then max = nil end
			return r.name, r.icon, r.tier, r.column, rank or 0, max or 1
		end
	end
	if GetTalentInfo then
		local name, icon, tier, column, rank, maxRank = Read(GetTalentInfo, tab, i)
		if type(name) == "string" then
			T.api = "GetTalentInfo"
			return name, icon, tier, column, rank or 0, maxRank or 1
		end
	end
end

local function TreeName(tab)
	local n = FirstString(Read(GetTalentTabInfo, tab))
	if n then return n end
	local C = C_SpecializationInfo
	if C and C.GetSpecializationInfo then
		local ok, a, b = pcall(C.GetSpecializationInfo, tab)
		if ok then
			if type(a) == "table" and type(a.name) == "string" then return a.name end
			if type(b) == "string" and not IsSecret(b) then return b end
			if type(a) == "string" and not IsSecret(a) then return a end
		end
	end
	local m = DPS:Module()
	return m and m.treeNames and m.treeNames[tab] or ("Tree " .. tab)
end

-- WoW Forever's talent window (Apply Changes, search) may be built on the
-- trait system, like modern talents: read every node of the active loadout.
local function SpellName(id)
	if not id or IsSecret(id) or id == 0 then return nil end
	local n = C_Spell and C_Spell.GetSpellName and Read(C_Spell.GetSpellName, id)
	if not n and GetSpellInfo then n = Read(GetSpellInfo, id) end
	return type(n) == "string" and n or nil
end

function T:ReadTraits()
	local CT, TR = C_ClassTalents, C_Traits
	if not (CT and TR and CT.GetActiveConfigID and TR.GetConfigInfo and TR.GetTreeNodes and TR.GetNodeInfo) then return false end
	local configID = Read(CT.GetActiveConfigID)
	if not configID then return false end
	local cfg = Read(TR.GetConfigInfo, configID)
	local trees = type(cfg) == "table" and cfg.treeIDs
	if type(trees) ~= "table" or #trees == 0 then return false end
	local found = 0
	for ti, treeID in ipairs(trees) do
		local nodes = Read(TR.GetTreeNodes, treeID)
		if type(nodes) == "table" then
			for _, nodeID in ipairs(nodes) do
				local n = Read(TR.GetNodeInfo, configID, nodeID)
				if type(n) == "table" and (n.maxRanks or 0) > 0 then
					local entryID = (type(n.activeEntry) == "table" and n.activeEntry.entryID) or (type(n.entryIDs) == "table" and n.entryIDs[1])
					local e = entryID and TR.GetEntryInfo and Read(TR.GetEntryInfo, configID, entryID)
					local d = type(e) == "table" and e.definitionID and TR.GetDefinitionInfo and Read(TR.GetDefinitionInfo, e.definitionID)
					local name = type(d) == "table" and (d.overrideName or SpellName(d.spellID)) or nil
					if name and not IsSecret(name) then
						local tab = (n.subTreeID and n.subTreeID ~= 0 and n.subTreeID) or ti
						local rank = n.activeRank or n.ranksPurchased or (n.currentRank) or 0
						if IsSecret(rank) then rank = 0 end
						self.byName[name] = { tab = tab, index = nodeID, rank = rank, max = n.maxRanks or 1, tree = nil, node = true }
						found = found + 1
					end
				end
			end
		end
	end
	if found > 0 then self.api = "C_Traits" end
	return found > 0
end

function T:Refresh()
	wipe(self.byName)
	wipe(self.tabs)
	self.api = nil
	local nTabs = Read(GetNumTalentTabs) or 3
	local total = 0
	for tab = 1, nTabs do
		local tabName = TreeName(tab)
		local spent = 0
		local n = Read(GetNumTalents, tab) or 60
		for i = 1, n do
			local name, icon, tier, column, rank, maxRank = TalentInfo(tab, i)
			if not name then break end
			rank = tonumber(rank) or 0
			spent = spent + rank
			self.byName[name] = { tab = tab, index = i, rank = rank, max = maxRank or 1, icon = icon, tier = tier, column = column, tree = tabName }
		end
		self.tabs[tab] = { name = tabName, spent = spent }
		total = total + spent
	end
	-- nothing from the classic functions: try the trait system
	if not next(self.byName) and self:ReadTraits() then
		total = 0
		for _, t in pairs(self.byName) do total = total + (t.rank or 0) end
		-- name each talent's tree from the class module's builds, when it can
		local m = DPS:Module()
		wipe(self.tabs)
		local map = m and m.TALENT_TREE or {}
		for name, t in pairs(self.byName) do t.tree = map[name] end
		local per = {}
		for _, t in pairs(self.byName) do
			if t.tree then per[t.tree] = (per[t.tree] or 0) + (t.rank or 0) end
		end
		for i, name in ipairs((m and m.treeNames) or {}) do self.tabs[i] = { name = name, spent = per[name] or 0 } end
	end
	self.spent = total
	local un = Read(UnitCharacterPoints, "player")
	if type(un) ~= "number" then
		-- one point per level from 10
		local level = UnitLevel("player") or 1
		un = math.max(0, (level >= 10 and (level - 9) or 0) - total)
	end
	self.unspent = un
	self.stamp = GetTime()
end

local function Probe()
	local out = {}
	local function show(label, ...)
		local parts = {}
		for i = 1, math.min(select("#", ...), 8) do
			local v = select(i, ...)
			if IsSecret(v) then parts[#parts + 1] = "secret"
			elseif type(v) == "table" then
				local keys = {}
				for k in pairs(v) do keys[#keys + 1] = tostring(k) if #keys >= 10 then break end end
				parts[#parts + 1] = "{" .. table.concat(keys, ",") .. "}"
			else parts[#parts + 1] = tostring(v) end
		end
		out[#out + 1] = label .. ": " .. table.concat(parts, ", ")
	end
	local function try(label, fn, ...)
		if type(fn) ~= "function" then out[#out + 1] = label .. ": missing" return end
		local r = { pcall(fn, ...) }
		if not r[1] then out[#out + 1] = label .. ": error " .. tostring(r[2]) return end
		show(label, unpack(r, 2, math.max(2, table.maxn(r))))
	end
	try("GetNumTalentTabs", GetNumTalentTabs)
	try("GetTalentTabInfo(1)", GetTalentTabInfo, 1)
	try("GetNumTalents(1)", GetNumTalents, 1)
	try("GetTalentInfo(1,1)", GetTalentInfo, 1, 1)
	local C = C_SpecializationInfo
	try("C_Spec.GetTalentInfo", C and C.GetTalentInfo, { specializationIndex = 1, talentIndex = 1 })
	try("C_Spec.GetTalentInfo group", C and C.GetTalentInfo, { specializationIndex = 1, talentIndex = 1, groupIndex = 1 })
	try("C_Spec.GetTalentInfo tier", C and C.GetTalentInfo, { specializationIndex = 1, tier = 1, column = 1 })
	try("C_Spec.GetNumSpecializations", C and C.GetNumSpecializationsForClassID, 9)
	try("GetActiveTalentGroup", GetActiveTalentGroup)
	try("C_Spec.GetSpecializationInfo(1)", C and C.GetSpecializationInfo, 1)
	try("GetSpecialization", GetSpecialization)
	local CT = C_ClassTalents
	try("C_ClassTalents.GetActiveConfigID", CT and CT.GetActiveConfigID)
	local cid = CT and CT.GetActiveConfigID and Read(CT.GetActiveConfigID)
	if cid and C_Traits then try("C_Traits.GetConfigInfo", C_Traits.GetConfigInfo, cid) end
	return out
end

function T:Debug()
	for _, line in ipairs(Probe()) do print("  |cff8a93a6" .. line .. "|r") end
	self:Refresh()
	local n = 0
	for _ in pairs(self.byName) do n = n + 1 end
	DPS:Print("talents: read %d talents through %s; points spent %d, unspent %d.", n, self.api or "nothing (no talent API answered)", self.spent or 0, self.unspent or 0)
	for i, t in ipairs(self.tabs) do print(string.format("  %d. %s: %d points", i, t.name, t.spent)) end
	local p = self:Progress()
	if p then
		local missing, seen = {}, {}
		for _, st in ipairs(p.steps) do
			if st.state == "unknown" and not seen[st.name] then seen[st.name] = true; missing[#missing + 1] = st.name end
		end
		if #missing > 0 then print("  |cffff6060In the build but not in your trees: " .. table.concat(missing, ", ") .. "|r") end
	end
end

function T:Rank(name)
	local t = self.byName[name]
	return t and t.rank or 0
end

-- the tree with the most points (by name), or nil before level 10
function T:MainTree()
	local best, bestN = nil, 0
	for _, t in ipairs(self.tabs) do
		if t.spent > bestN then best, bestN = t.name, t.spent end
	end
	return best
end

---------------------------------------------------------------------------
-- Builds
---------------------------------------------------------------------------
-- { "Bane", 5, "Aftermath", 5 } -> { {name="Bane", rank=1, level=10}, ... }
function T.Expand(order)
	local steps, level, count = {}, 10, {}
	local i = 1
	while i <= #order do
		local name, n = order[i], order[i + 1]
		if type(n) ~= "number" then n = 1; i = i + 1 else i = i + 2 end
		for _ = 1, n do
			count[name] = (count[name] or 0) + 1
			steps[#steps + 1] = { name = name, rank = count[name], level = level }
			level = level + 1
		end
	end
	return steps
end

function T:Builds(specKey)
	local m = DPS:Module()
	return m and m.builds and m.builds[specKey or DPS:SpecKey()] or {}
end

function T:Build(specKey)
	specKey = specKey or DPS:SpecKey()
	local list = self:Builds(specKey)
	local want = DPS.char.build[specKey]
	for _, b in ipairs(list) do if b.key == want then return b end end
	return list[1]
end

-- each step marked done / next / later, plus talents you have that the build doesn't
function T:Progress(build)
	build = build or self:Build()
	if not build then return nil end
	if not self.stamp then self:Refresh() end
	build.steps = build.steps or T.Expand(build.order)
	local out = { steps = {}, extra = {}, missing = {}, next = nil }
	local planned = {}
	for _, st in ipairs(build.steps) do
		local have = self:Rank(st.name)
		local known = self.byName[st.name] ~= nil
		local state = have >= st.rank and "done" or "todo"
		if not known then state = "unknown" end
		if state == "todo" and not out.next then out.next = st end
		out.steps[#out.steps + 1] = { name = st.name, rank = st.rank, level = st.level, state = state,
			max = known and self.byName[st.name].max, tree = known and self.byName[st.name].tree }
		planned[st.name] = math.max(planned[st.name] or 0, st.rank)
	end
	for name, t in pairs(self.byName) do
		local over = t.rank - (planned[name] or 0)
		if over > 0 then out.extra[#out.extra + 1] = { name = name, points = over, tree = t.tree } end
	end
	table.sort(out.extra, function(a, b) return a.name < b.name end)
	return out
end

function T:NextText()
	local p = self:Progress()
	if not p or not p.next then return nil end
	local st = p.next
	local t = self.byName[st.name]
	return string.format("%s %d/%d%s", st.name, st.rank, t and t.max or st.rank, t and (" (" .. t.tree .. ")") or "")
end

---------------------------------------------------------------------------
-- Reminder and talent-window marker
---------------------------------------------------------------------------
function T:Remind(force)
	if not DPS.db.talentReminder and not force then return end
	self:Refresh()
	if (self.unspent or 0) <= 0 and not force then return end
	local txt = self:NextText()
	local b = self:Build()
	if txt then
		DPS:Print("you have %d talent point%s. Next in your %s build: |cff4cf2bf%s|r.", self.unspent, self.unspent == 1 and "" or "s", b and b.title or "", txt)
	end
end

local marker
local function TalentButton(tab, index)
	for _, pat in ipairs({ "PlayerTalentFrameTalent%d", "TalentFrameTalent%d" }) do
		for i = 1, 40 do
			local btn = _G[pat:format(i)]
			if not btn then break end
			if btn:IsVisible() and btn.GetID and btn:GetID() == index then return btn end
		end
	end
end

local function SelectedTab()
	for _, f in ipairs({ "PlayerTalentFrame", "TalentFrame" }) do
		local frame = _G[f]
		if frame and frame:IsShown() then
			local ok, t = pcall(PanelTemplates_GetSelectedTab, frame)
			if ok and t then return t, frame end
		end
	end
end

function T:UpdateMarker()
	local tab, frame = SelectedTab()
	if not tab then if marker then marker:Hide() end return end
	self:Refresh()
	local p = self:Progress()
	local st = p and p.next
	local t = st and self.byName[st.name]
	local btn = t and t.tab == tab and TalentButton(tab, t.index)
	if not btn then if marker then marker:Hide() end return end
	if not marker then
		marker = CreateFrame("Frame", nil, UIParent)
		marker:SetFrameStrata("DIALOG")
		marker.t = {}
		for i = 1, 4 do
			marker.t[i] = marker:CreateTexture(nil, "OVERLAY")
			marker.t[i]:SetColorTexture(0.30, 0.95, 0.75, 1)
		end
		marker.t[1]:SetPoint("TOPLEFT", -3, 3); marker.t[1]:SetPoint("TOPRIGHT", 3, 3); marker.t[1]:SetHeight(3)
		marker.t[2]:SetPoint("BOTTOMLEFT", -3, -3); marker.t[2]:SetPoint("BOTTOMRIGHT", 3, -3); marker.t[2]:SetHeight(3)
		marker.t[3]:SetPoint("TOPLEFT", -3, 3); marker.t[3]:SetPoint("BOTTOMLEFT", -3, -3); marker.t[3]:SetWidth(3)
		marker.t[4]:SetPoint("TOPRIGHT", 3, 3); marker.t[4]:SetPoint("BOTTOMRIGHT", 3, -3); marker.t[4]:SetWidth(3)
		marker.label = marker:CreateFontString(nil, "OVERLAY")
		marker.label:SetFont("Fonts\\ARIALN.TTF", 11, "OUTLINE")
		marker.label:SetPoint("BOTTOM", marker, "TOP", 0, 4)
		marker.label:SetTextColor(0.30, 0.95, 0.75)
		marker.label:SetText("Next")
	end
	marker:ClearAllPoints()
	marker:SetAllPoints(btn)
	marker:Show()
end

local E = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "PLAYER_ENTERING_WORLD", "ADDON_LOADED" }) do
	pcall(E.RegisterEvent, E, e)
end
E:SetScript("OnEvent", function(_, event, arg)
	if not DPS.active then return end
	if event == "ADDON_LOADED" then
		if arg == "Blizzard_TalentUI" then
			for _, f in ipairs({ "PlayerTalentFrame", "TalentFrame" }) do
				local frame = _G[f]
				if frame and not frame.optixHooked then
					frame.optixHooked = true
					frame:HookScript("OnShow", function() C_Timer.After(0, function() T:UpdateMarker() end) end)
					frame:HookScript("OnHide", function() if marker then marker:Hide() end end)
				end
			end
		end
		return
	end
	T:Refresh()
	if event == "PLAYER_LEVEL_UP" then
		C_Timer.After(1, function() T:Remind() end)
	elseif event == "PLAYER_ENTERING_WORLD" then
		if not T.greeted then T.greeted = true; C_Timer.After(4, function() T:Remind() end) end
	end
	T:UpdateMarker()
end)
-- the talent window's tabs don't fire events: check while it's open
local acc = 0
E:SetScript("OnUpdate", function(_, el)
	acc = acc + el
	if acc < 0.5 then return end
	acc = 0
	if DPS.active and SelectedTab() then T:UpdateMarker() end
end)
