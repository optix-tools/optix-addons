-- Optix Unit Frames: a raid leader's panel. Loot method and threshold (and who master loots),
-- ready check, a pull countdown, everyone-is-assistant, raid target marks on your target, and
-- raid warnings: type one and press Enter, or click one of your saved ones. It shows while you
-- lead the group or are an assistant in a raid, and moves with the other frames (/optix unlock).
local ADDON, root = ...
local ns = root.UF
local Lead = {}
ns.Lead = Lead

local FONT = "Fonts\\ARIALN.TTF"
local A = { 0.36, 0.67, 1.0 }
local W = 300

local function Tex(p, layer, r, g, b, a)
	local t = p:CreateTexture(nil, layer)
	t:SetColorTexture(r, g, b, a or 1)
	return t
end
local function Txt(p, size, r, g, b)
	local t = p:CreateFontString(nil, "OVERLAY")
	t:SetFont(FONT, size, "")
	t:SetTextColor(r or 0.85, g or 0.87, b or 0.9)
	t:SetShadowOffset(1, -1)
	return t
end
local function Edge(f, r, g, b, a)
	local e = {}
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = f:CreateTexture(nil, "BORDER")
		t:SetColorTexture(r, g, b, a or 1)
		if side == "TOP" or side == "BOTTOM" then
			t:SetHeight(1) t:SetPoint(side .. "LEFT") t:SetPoint(side .. "RIGHT")
		else
			t:SetWidth(1) t:SetPoint("TOP" .. side) t:SetPoint("BOTTOM" .. side)
		end
		e[#e + 1] = t
	end
	return e
end

local function Cfg() return ns.db.global.lead end

---------------------------------------------------------------------------
-- Group state and the game's loot settings (either the old or the newer API)
---------------------------------------------------------------------------
local function Bool(fn, ...)
	if not fn then return false end
	local ok, v = pcall(fn, ...)
	return ok and v and true or false
end
local function IsLeader() return Bool(UnitIsGroupLeader, "player") end
local function IsAssist() return Bool(UnitIsGroupAssistant, "player") end
local function InRaid() return Bool(IsInRaid) end
local function InGroup() return Bool(IsInGroup) end

local METHODS = {
	{ value = "freeforall", text = "Free for all", enum = "Freeforall", n = 0 },
	{ value = "roundrobin", text = "Round robin", enum = "Roundrobin", n = 1 },
	{ value = "master", text = "Master looter", enum = "Masterlooter", n = 2 },
	{ value = "group", text = "Group loot", enum = "Group", n = 3 },
	{ value = "needbeforegreed", text = "Need before greed", enum = "Needbeforegreed", n = 4 },
}
local QUALITY = {
	{ value = 2, text = "|cff1eff00Uncommon|r and up" },
	{ value = 3, text = "|cff0070ddRare|r and up" },
	{ value = 4, text = "|cffa335eeEpic|r and up" },
	{ value = 5, text = "|cffff8000Legendary|r only" },
}

local function MethodNow()
	local m
	if GetLootMethod then
		local ok, v = pcall(GetLootMethod)
		if ok then m = v end
	elseif C_PartyInfo and C_PartyInfo.GetLootMethod then
		local ok, v = pcall(C_PartyInfo.GetLootMethod)
		if ok then m = v end
	end
	if type(m) == "number" then
		for _, it in ipairs(METHODS) do
			local e = Enum and Enum.LootMethod and Enum.LootMethod[it.enum]
			if (e or it.n) == m then return it.value end
		end
	end
	return m
end

local function SetMethod(value, looter)
	if SetLootMethod then
		return pcall(SetLootMethod, value, looter)
	end
	if C_PartyInfo and C_PartyInfo.SetLootMethod then
		for _, it in ipairs(METHODS) do
			if it.value == value then
				local e = Enum and Enum.LootMethod and Enum.LootMethod[it.enum] or it.n
				return pcall(C_PartyInfo.SetLootMethod, e, looter)
			end
		end
	end
	return false
end

local function ThresholdNow()
	local fn = GetLootThreshold or (C_PartyInfo and C_PartyInfo.GetLootThreshold)
	if not fn then return nil end
	local ok, v = pcall(fn)
	return ok and v or nil
end
local function SetThreshold(q)
	local fn = SetLootThreshold or (C_PartyInfo and C_PartyInfo.SetLootThreshold)
	if fn then pcall(fn, q) end
end

local function MasterLooterName()
	if MethodNow() ~= "master" then return nil end
	-- (on Forever the loot method comes back as a number, so read the looter's place from
	-- whichever call there is, and fall back on the raid roster's master looter flag)
	local fn = GetLootMethod or (C_PartyInfo and C_PartyInfo.GetLootMethod)
	local partyIndex, raidIndex
	if fn then
		local ok, _, p, r = pcall(fn)
		if ok then partyIndex, raidIndex = p, r end
	end
	if type(raidIndex) == "number" and raidIndex > 0 then
		local name = GetRaidRosterInfo(raidIndex)
		if name then return name end
	end
	if partyIndex == 0 then return UnitName("player") end
	if type(partyIndex) == "number" and partyIndex > 0 then
		local name = UnitName("party" .. partyIndex)
		if name then return name end
	end
	if InRaid() then
		local ok, name = pcall(function()
			for i = 1, 40 do
				local n, _, _, _, _, _, _, _, _, _, isML = GetRaidRosterInfo(i)
				if n and isML == true then return n end
			end
		end)
		if ok and name then return name end
	end
end

local function Members()
	local t = {}
	if InRaid() then
		for i = 1, 40 do
			local name = GetRaidRosterInfo(i)
			if name then t[#t + 1] = { value = name, text = name } end
		end
	else
		t[#t + 1] = { value = UnitName("player"), text = UnitName("player") }
		for i = 1, 4 do
			local n = UnitName("party" .. i)
			if n then t[#t + 1] = { value = n, text = n } end
		end
	end
	table.sort(t, function(a, b) return a.text < b.text end)
	return t
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------
local function Chat(msg, channel)
	local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
	pcall(send, msg, channel)
end

function Lead.Warn(msg)
	msg = msg and strtrim(msg) or ""
	if msg == "" or not InGroup() then return end
	local channel = Cfg().channel
	if channel == "RAID_WARNING" and not (InRaid() and (IsLeader() or IsAssist())) then
		channel = InRaid() and "RAID" or "PARTY"
	elseif channel == "RAID" and not InRaid() then
		channel = "PARTY"
	end
	Chat(msg, channel)
end

local pullTimers = {}
local function CancelPull()
	for _, t in ipairs(pullTimers) do t:Cancel() end
	wipe(pullTimers)
end
function Lead.Pull(cancel)
	CancelPull()
	if C_PartyInfo and C_PartyInfo.DoCountdown then
		-- the game's own countdown: everyone in the group sees the big numbers
		pcall(C_PartyInfo.DoCountdown, cancel and 0 or Cfg().pull)
		if cancel then Lead.Warn("Pull cancelled") end
		return
	end
	if cancel then Lead.Warn("Pull cancelled") return end
	local n = Cfg().pull
	Lead.Warn("Pull in " .. n)
	for s = math.min(5, n - 1), 1, -1 do
		pullTimers[#pullTimers + 1] = C_Timer.NewTimer(n - s, function() Lead.Warn(tostring(s)) end)
	end
	pullTimers[#pullTimers + 1] = C_Timer.NewTimer(n, function() Lead.Warn("Pull!") end)
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------
local holder, panel, body
local controls = {}

local function Button(parent, text, w, onClick, tip)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, 22)
	local bg = Tex(b, "BACKGROUND", 0.12, 0.125, 0.145)
	bg:SetAllPoints()
	b.edge = Edge(b, 0.22, 0.23, 0.27)
	b.text = Txt(b, 12, 1, 1, 1)
	b.text:SetPoint("CENTER")
	b.text:SetText(text)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self)
		bg:SetColorTexture(0.18, 0.19, 0.22)
		if tip then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(tip, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", function() bg:SetColorTexture(0.12, 0.125, 0.145) GameTooltip:Hide() end)
	b.SetOn = function(self, on)
		self:SetEnabled(on)
		self.text:SetAlpha(on and 1 or 0.35)
	end
	return b
end

local function Picker(parent, w, items, current, onSelect, tip)
	local b = Button(parent, "", w, nil, tip)
	b.text:ClearAllPoints()
	b.text:SetPoint("LEFT", 6, 0)
	b.text:SetPoint("RIGHT", -16, 0)
	b.text:SetJustifyH("LEFT")
	b.text:SetWordWrap(false)
	local arrow = Txt(b, 10, A[1], A[2], A[3])
	arrow:SetPoint("RIGHT", -5, 0)
	arrow:SetText("v")
	b.Refresh = function()
		local cur, list = current(), type(items) == "function" and items() or items
		local txt = cur and tostring(cur) or "-"
		for _, it in ipairs(list) do if it.value == cur then txt = it.text end end
		b.text:SetText(txt)
	end
	b:SetScript("OnClick", function()
		local list = type(items) == "function" and items() or items
		if ns.Options and ns.Options.OpenPopup then
			ns.Options:OpenPopup(b, list, current(), function(v) onSelect(v) C_Timer.After(0.3, Lead.Refresh) end)
		end
	end)
	return b
end

local function Label(parent, text)
	local t = Txt(parent, 11, 0.6, 0.62, 0.68)
	t:SetText(text)
	return t
end

local function Build()
	if panel then return end
	local cfg = Cfg()
	holder = CreateFrame("Frame", "OptixUF_leadHolder", UIParent)
	holder:SetMovable(true)
	holder:SetClampedToScreen(true)
	holder:SetSize(W, 30)
	holder.key, holder.label = "lead", "Raid Lead"
	holder.pointTable = function() return Cfg().point end
	holder.showMover = function() return Cfg().enabled end
	ns.holders.lead = holder
	ns:PlaceHolder(holder)

	panel = CreateFrame("Frame", nil, holder)
	panel:SetPoint("TOPLEFT")
	panel:SetWidth(W)
	panel:EnableMouse(true)
	OptixKit:SkinPanel(panel, { accent = A, radius = 8, glow = false, alpha = 0.94 })

	-- title bar: click to fold
	local head = CreateFrame("Button", nil, panel)
	head:SetPoint("TOPLEFT") head:SetPoint("TOPRIGHT") head:SetHeight(20)
	local hline = head:CreateTexture(nil, "ARTWORK")
	hline:SetColorTexture(0.612, 0.816, 1, 0.12)
	hline:SetPoint("BOTTOMLEFT", 1, 0) hline:SetPoint("BOTTOMRIGHT", -1, 0) hline:SetHeight(1)
	local title = OptixKit:Text(head, "head", 12, OptixKit.C.gold)
	title:SetPoint("LEFT", 8, 0)
	title:SetText("Raid Lead")
	controls.state = Txt(head, 11, 0.7, 0.72, 0.78)
	controls.state:SetPoint("RIGHT", -22, 0)
	local fold = Txt(head, 13, 1, 1, 1)
	fold:SetPoint("RIGHT", -7, 0)
	controls.fold = fold
	head:SetScript("OnClick", function()
		cfg.collapsed = not cfg.collapsed
		Lead.Refresh()
	end)

	body = CreateFrame("Frame", nil, panel)
	body:SetPoint("TOPLEFT", 0, -20)
	body:SetPoint("TOPRIGHT", 0, -20)
	local y = -6
	local function Row(h) local at = y y = y - h return at end

	-- loot
	local r = Row(26)
	local l = Label(body, "Loot") l:SetPoint("TOPLEFT", 6, r - 5)
	controls.method = Picker(body, 124, METHODS, MethodNow, function(v)
		if v == "master" then
			SetMethod(v, UnitName("player"))
		else
			SetMethod(v)
		end
	end, "How loot is shared. Only the group leader can change it.")
	controls.method:SetPoint("TOPLEFT", 36, r)
	controls.threshold = Picker(body, 128, QUALITY, ThresholdNow, SetThreshold,
		"Items of this quality and better are rolled for (or go to the master looter).")
	controls.threshold:SetPoint("TOPLEFT", controls.method, "TOPRIGHT", 4, 0)
	r = Row(26)
	controls.looterLabel = Label(body, "Looter") controls.looterLabel:SetPoint("TOPLEFT", 6, r - 5)
	controls.looter = Picker(body, 124, Members, MasterLooterName, function(v)
		SetMethod("master", v)
		C_Timer.After(0.5, function() pcall(Lead.Refresh) end)   -- (in case no event says so)
	end,
		"Who hands out the loot.")
	controls.looter:SetPoint("TOPLEFT", 36, r)
	controls.looterRow = r

	-- group actions
	r = Row(26)
	controls.ready = Button(body, "Ready check", 90, function() if DoReadyCheck then DoReadyCheck() end end)
	controls.ready:SetPoint("TOPLEFT", 6, r)
	controls.pull = Button(body, "Pull", 60, function(_, btn) Lead.Pull(btn == "RightButton") end,
		"Counts down to the pull for everyone. Right-click to cancel.")
	controls.pull:SetPoint("TOPLEFT", controls.ready, "TOPRIGHT", 4, 0)
	controls.assist = Button(body, "All assist", 70, function()
		if SetEveryoneIsAssistant then pcall(SetEveryoneIsAssistant, not Bool(IsEveryoneAssistant)) end
		C_Timer.After(0.3, Lead.Refresh)
	end, "Make everyone in the raid an assistant (they can mark targets and send raid warnings). Click again to undo.")
	controls.assist:SetPoint("TOPLEFT", controls.pull, "TOPRIGHT", 4, 0)
	controls.convert = Button(body, "To raid", 58, function()
		local fn = (C_PartyInfo and C_PartyInfo.ConvertToRaid) or ConvertToRaid
		if fn then pcall(fn) end
	end, "Turn your party into a raid.")
	controls.convert:SetPoint("TOPLEFT", controls.assist, "TOPRIGHT", 4, 0)

	-- raid target marks on your target
	r = Row(26)
	local mk = Label(body, "Mark") mk:SetPoint("TOPLEFT", 6, r - 5)
	local prev
	for i = 1, 9 do
		-- (secure: marking is kept to the game's own code on Forever, but a /tm from a secure
		-- button is allowed, in combat too)
		local b = CreateFrame("Button", nil, body, "SecureActionButtonTemplate")
		b:RegisterForClicks("AnyUp", "AnyDown")
		b:SetAttribute("type", "macro")
		b:SetAttribute("macrotext", "/tm " .. (i <= 8 and i or 0))
		b:SetSize(22, 22)
		local t = b:CreateTexture(nil, "ARTWORK")
		t:SetAllPoints()
		if i <= 8 then
			t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i)
		else
			t:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
		end
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(i <= 8 and "Mark your target" or "Clear your target's mark", 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 36, r) end
		prev = b
	end

	-- raid warning: type and press Enter
	r = Row(28)
	local e = CreateFrame("EditBox", nil, body)
	e:SetPoint("TOPLEFT", 6, r)
	e:SetSize(W - 66, 22)
	e:SetAutoFocus(false)
	e:SetFont(FONT, 12, "")
	e:SetTextColor(1, 1, 1)
	e:SetTextInsets(6, 6, 0, 0)
	e:SetMaxLetters(255)
	Tex(e, "BACKGROUND", 0.10, 0.105, 0.12):SetAllPoints()
	Edge(e, 0.22, 0.23, 0.27)
	local hint = Txt(e, 11, 0.5, 0.52, 0.58)
	hint:SetPoint("LEFT", 7, 0)
	hint:SetText("Raid warning... (Enter to send)")
	e:SetScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEnterPressed", function(self)
		Lead.Warn(self:GetText())
		self:SetText("")
		self:ClearFocus()
	end)
	controls.edit = e
	controls.send = Button(body, "Send", 52, function() Lead.Warn(e:GetText()) e:SetText("") e:ClearFocus() end)
	controls.send:SetPoint("LEFT", e, "RIGHT", 4, 0)

	-- saved warnings: two rows of three
	controls.presets = {}
	for row = 0, 1 do
		r = Row(26)
		for col = 0, 2 do
			local i = row * 3 + col + 1
			local b = Button(body, "", (W - 20) / 3, function(_, btn)
				local msg = Cfg().messages[i] or ""
				if btn == "RightButton" then
					e:SetText(msg) e:SetFocus()
				else
					Lead.Warn(msg)
				end
			end)
			b:SetPoint("TOPLEFT", 6 + col * ((W - 20) / 3 + 4), r)
			b.text:SetFont(FONT, 11, "")
			b.text:SetWidth((W - 20) / 3 - 8)
			b.text:SetWordWrap(false)
			b:HookScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText(Cfg().messages[i] or "", 1, 1, 1, 1, true)
				GameTooltip:AddLine("Click to send. Right-click to edit it before sending. Change these under Raid Lead in /optix.", 0.6, 0.6, 0.6, true)
				GameTooltip:Show()
			end)
			controls.presets[i] = b
		end
	end
	body.height = -y + 4
	body:SetHeight(body.height)
end

function Lead.Refresh()
	if not ns.db then return end
	-- the panel holds secure buttons (the marks), so it can't be shown, hidden, moved or
	-- resized in combat: catch up when combat ends
	if InCombatLockdown() then
		Lead.pending = true
		return
	end
	Lead.pending = nil
	local cfg = Cfg()
	if not panel then
		if not cfg.enabled then return end
		Build()
	end
	ns:PlaceHolder(holder)
	holder:SetScale(ns.db.global.scale or 1)
	local leader, assist, raid, group = IsLeader(), IsAssist(), InRaid(), InGroup()
	local preview = ns.previewing or ns.unlocked
	local show = cfg.enabled and (preview or (group and (leader or (raid and assist)) and (raid or cfg.inParty)))
	panel:SetShown(show and true or false)
	if not show then return end

	local isMaster = MethodNow() == "master"
	controls.method:Refresh()
	controls.threshold:Refresh()
	controls.looter:Refresh()
	controls.method:SetOn(leader)
	controls.threshold:SetOn(leader)
	controls.looter:SetShown(isMaster)
	controls.looterLabel:SetShown(isMaster)
	controls.looter:SetOn(leader)
	controls.ready:SetOn(leader or assist)
	controls.pull:SetOn(leader or assist)
	controls.assist:SetOn(leader and raid)
	controls.assist.text:SetText(Bool(IsEveryoneAssistant) and "No assist" or "All assist")
	controls.convert:SetOn(leader and not raid)
	for i, b in ipairs(controls.presets) do
		local m = cfg.messages[i] or ""
		b.text:SetText(m ~= "" and m or "|cff666666(empty)|r")
		b:SetOn(m ~= "")
	end
	controls.pull.text:SetText("Pull " .. cfg.pull)
	controls.state:SetText(leader and "Leader" or (assist and "Assistant" or ""))
	controls.fold:SetText(cfg.collapsed and "+" or "-")
	body:SetShown(not cfg.collapsed)
	local h = 20 + (cfg.collapsed and 0 or body.height)
	panel:SetHeight(h)
	holder:SetSize(W, h)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PARTY_LOOT_METHOD_CHANGED",
	"PLAYER_ENTERING_WORLD", "PARTY_MEMBER_ENABLE", "PLAYER_REGEN_ENABLED" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function()
	C_Timer.After(0.1, function() pcall(Lead.Refresh) end)
end)
