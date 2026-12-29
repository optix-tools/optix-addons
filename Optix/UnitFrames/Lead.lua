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
		if cancel then Lead.Warn("Pull canceled") end
		return
	end
	if cancel then Lead.Warn("Pull canceled") return end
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

---------------------------------------------------------------------------
-- Ready check: its own Optix window. Everyone in the group, by party, with a mark
-- (ready, not ready, or still deciding), a count, and a bar for the time left. It
-- opens when a ready check starts, keeps the answers for a few seconds after it
-- ends, and can be dragged anywhere (it remembers where).
-- The hidden game raid frames' own ready check marks are kept out of sight.
---------------------------------------------------------------------------
local format = string.format
local RC = {}
Lead.RC = RC
local K = OptixKit
local KC = K and K.C or {}
local SMOOTH = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Smooth"
local ICON = {
	ready = "Interface\\RaidFrame\\ReadyCheck-Ready",
	notready = "Interface\\RaidFrame\\ReadyCheck-NotReady",
	waiting = "Interface\\RaidFrame\\ReadyCheck-Waiting",
}
local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end

local ROW_H, COL_W, PADX = 20, 150, 14

local function RCWindow()
	if RC.f then return RC.f end
	local f = CreateFrame("Frame", "OptixReadyCheck", UIParent)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(s)
		s:StopMovingOrSizing()
		local a, _, b, x, y = s:GetPoint(1)
		ns.db.global.readyPos = { a, b, x, y }
	end)
	K:SkinPanel(f, { accent = A, radius = 12, glow = false })
	f.title = K:Text(f, "head", 15, KC.text)
	f.title:SetPoint("TOP", 0, -12)
	f.title:SetText("Ready check")
	f.close = K:CloseButton(f, 18, function() f:Hide() end)
	f.close:SetPoint("TOPRIGHT", -8, -8)
	f.sub = K:Text(f, "body", 11, KC.muted)
	f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -4)
	-- the time left, as the smooth Optix bar
	f.bar = CreateFrame("StatusBar", nil, f)
	f.bar:SetStatusBarTexture(SMOOTH)
	f.bar:SetStatusBarColor(0.30, 0.58, 0.95)
	f.bar:SetHeight(4)
	f.bar:SetPoint("TOPLEFT", f, "TOPLEFT", PADX, -50)
	f.bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PADX, -50)
	local track = f.bar:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints()
	track:SetColorTexture(1, 1, 1, 0.06)
	f.count = K:Text(f, "semi", 13, KC.text)
	f.count:SetPoint("TOP", f.bar, "BOTTOM", 0, -8)
	f.rows, f.heads = {}, {}
	f:Hide()
	local p = ns.db.global.readyPos
	if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("TOP", UIParent, "TOP", 0, -140) end
	f:SetScript("OnUpdate", function(s, dt)
		s.acc = (s.acc or 0) + dt
		if s.acc < 0.1 then return end
		s.acc = 0
		if RC.ends and RC.total and RC.total > 0 then
			local left = math.max(0, RC.ends - GetTime())
			s.bar:SetMinMaxValues(0, RC.total)
			s.bar:SetValue(left)
			if RC.running then s.sub:SetText((RC.who and (RC.who .. " asked") or "Ready check") .. format("  ·  %ds left", math.ceil(left))) end
		end
	end)
	RC.f = f
	return f
end

local function Row(f, i)
	local r = f.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, f)
	r:SetSize(COL_W, ROW_H)
	r.bg = K:Round(r, "BACKGROUND", "Fill8", 1, 1, 1, 0.04, -7)
	r.bg:SetAllPoints()
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(14, 14)
	r.icon:SetPoint("LEFT", 5, 0)
	r.name = K:Text(r, "med", 12, KC.text)
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
	r.name:SetPoint("RIGHT", -4, 0)
	r.name:SetJustifyH("LEFT")
	f.rows[i] = r
	return r
end
local function GroupHead(f, i)
	local h = f.heads[i]
	if h then return h end
	h = K:Text(f, "semi", 10, KC.dim)
	h:SetJustifyH("LEFT")
	f.heads[i] = h
	return h
end

-- everyone in the group: { unit, name, class, sub = party number }
local function Members()
	local out = {}
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			local name, _, sub, _, _, class = GetRaidRosterInfo(i)
			if name then out[#out + 1] = { unit = "raid" .. i, name = name, class = class, sub = sub or 1 } end
		end
	else
		out[1] = { unit = "player", name = UnitName("player"), class = select(2, UnitClass("player")), sub = 1 }
		for i = 1, GetNumSubgroupMembers() do
			local u = "party" .. i
			out[#out + 1] = { unit = u, name = UnitName(u), class = select(2, UnitClass(u)), sub = 1 }
		end
	end
	return out
end

function RC.Paint()
	local f = RCWindow()
	local list = Members()
	table.sort(list, function(a, b) if a.sub ~= b.sub then return a.sub < b.sub end return tostring(a.name) < tostring(b.name) end)
	-- columns: one per party in a raid (up to 4 across, then a second band), one column in a party
	local groups, order = {}, {}
	for _, m in ipairs(list) do
		if not groups[m.sub] then groups[m.sub] = {}; order[#order + 1] = m.sub end
		table.insert(groups[m.sub], m)
	end
	local perBand = math.min(4, #order)
	local ready, total = 0, 0
	local ri, hi = 0, 0
	local top = -88
	local bandH = 0
	local maxRows = 0
	for gi, sub in ipairs(order) do
		local col = (gi - 1) % perBand
		local band = math.floor((gi - 1) / perBand)
		if col == 0 and gi > 1 then top = top - bandH - 10; bandH = 0 end
		local x = PADX + col * (COL_W + 8)
		local y = top
		if IsInRaid() then
			hi = hi + 1
			local h = GroupHead(f, hi)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f, "TOPLEFT", x + 2, y)
			h:SetText(("GROUP %d"):format(sub))
			h:Show()
			y = y - 16
		end
		for j, m in ipairs(groups[sub]) do
			ri = ri + 1
			local r = Row(f, ri)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", f, "TOPLEFT", x, y - (j - 1) * (ROW_H + 2))
			local st = RC.status[m.name] or (Plain(m.unit) and GetReadyCheckStatus and select(2, pcall(GetReadyCheckStatus, m.unit))) or "waiting"
			if not Plain(st) or not ICON[st] then st = "waiting" end
			if RC.running == false and st == "waiting" then st = "notready" end   -- it ended with no answer
			r.icon:SetTexture(ICON[st])
			local nm = Plain(m.name) and (Ambiguate and Ambiguate(m.name, "short") or m.name) or "?"
			r.name:SetText(nm)
			local cc = Plain(m.class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
			if cc then r.name:SetTextColor(cc.r, cc.g, cc.b) else r.name:SetTextColor(KC.text[1], KC.text[2], KC.text[3]) end
			if st == "notready" then r.bg:SetVertexColor(1, 0.3, 0.3, 0.10)
			elseif st == "ready" then r.bg:SetVertexColor(0.3, 0.9, 0.45, 0.08)
			else r.bg:SetVertexColor(1, 1, 1, 0.04) end
			r:Show()
			total = total + 1
			if st == "ready" then ready = ready + 1 end
		end
		local h = (IsInRaid() and 16 or 0) + #groups[sub] * (ROW_H + 2)
		if h > bandH then bandH = h end
	end
	for i = ri + 1, #f.rows do f.rows[i]:Hide() end
	for i = hi + 1, #f.heads do f.heads[i]:Hide() end
	f.count:SetText(("%d of %d ready"):format(ready, total))
	if ready == total and total > 0 then f.count:SetTextColor(0.4, 0.95, 0.5) else f.count:SetTextColor(KC.text[1], KC.text[2], KC.text[3]) end
	local w = PADX * 2 + perBand * COL_W + math.max(0, perBand - 1) * 8
	f:SetSize(math.max(w, 240), -top + bandH + 14)
end

function RC.Start(who, seconds)
	RC.status = {}
	RC.running = true
	RC.who = Plain(who) and (Ambiguate and Ambiguate(who, "short") or who) or nil
	RC.total = (Plain(seconds) and tonumber(seconds)) or 30
	RC.ends = GetTime() + RC.total
	if RC.hideTimer then RC.hideTimer:Cancel(); RC.hideTimer = nil end
	local f = RCWindow()
	f.sub:SetText((RC.who and (RC.who .. " asked") or "Ready check"))
	RC.Paint()
	f:Show()
end

function RC.Confirm(unit, isReady)
	if not RC.status then return end
	if Plain(unit) then
		local ok, name = pcall(GetUnitName, unit, true)
		if ok and Plain(name) and name then
			-- the roster lists names without a realm for your own realm
			local short = name:gsub("%-.*", "")
			RC.status[name] = isReady and "ready" or "notready"
			RC.status[short] = RC.status[name]
		end
	end
	if RC.f and RC.f:IsShown() then RC.Paint() end
end

function RC.Finish()
	RC.running = false
	RC.ends = nil
	if not RC.f then return end
	RC.Paint()
	RC.f.sub:SetText("Ready check over")
	RC.f.bar:SetValue(0)
	RC.hideTimer = C_Timer.NewTimer(8, function() RC.hideTimer = nil; if RC.f then RC.f:Hide() end end)
end

-- the game's own raid frames are hidden by Optix, but their ready check marks ignore that: hide them too
local function QuietGameMarks(frame)
	if not frame or not frame.readyCheckIcon then return end
	if not (CompactRaidFrameContainer and frame.GetParent) then return end
	local p, n = frame, 0
	while p and n < 6 do
		if p == CompactRaidFrameContainer then
			frame.readyCheckIcon:SetAlpha(0)
			return
		end
		p = p:GetParent(); n = n + 1
	end
end

-- every one of the game's raid and party frames (by name): their ready check marks, kept at no
-- opacity for good (the game shows and fades them itself)
local function HideGameMarks()
	local g = ns.db and ns.db.global.hideBlizzard
	if not (g and (g.raid or g.party)) then return end
	-- a piece that shows through its hidden frame: kept at no opacity for good
	local function zero(t)
		if t.optixQuiet then t:SetAlpha(0) return end
		t.optixQuiet = true
		t:SetAlpha(0)
		hooksecurefunc(t, "SetAlpha", function(x, a) if a ~= 0 and not x.optixZero then x.optixZero = true; x:SetAlpha(0); x.optixZero = nil end end)
	end
	-- the ready check mark, the target and threat boxes, and anything else on the frame that
	-- ignores the frame's own opacity (those are what showed through)
	local function quiet(fr)
		if not fr or (fr.IsForbidden and fr:IsForbidden()) then return end
		for _, k in ipairs({ "readyCheckIcon", "selectionHighlight", "aggroHighlight", "readyCheckDecline" }) do
			local t = fr[k]
			if type(t) == "table" and t.SetAlpha then zero(t) end
		end
		if fr.GetRegions then
			for _, r in ipairs({ fr:GetRegions() }) do
				if r.IsIgnoringParentAlpha then
					local ok, ign = pcall(r.IsIgnoringParentAlpha, r)
					if ok and ign == true then zero(r) end
				end
			end
		end
	end
	for i = 1, 40 do quiet(_G["CompactRaidFrame" .. i]) end
	for grp = 1, 8 do for m = 1, 5 do quiet(_G["CompactRaidGroup" .. grp .. "Member" .. m]) end end
	for m = 1, 5 do quiet(_G["CompactPartyFrameMember" .. m]) end
	-- and any others hanging off the game's raid frame container
	local function walk(f, d)
		if not f or d > 5 or (f.IsForbidden and f:IsForbidden()) then return end
		quiet(f)
		if f.GetChildren then for _, c in ipairs({ f:GetChildren() }) do walk(c, d + 1) end end
	end
	if CompactRaidFrameContainer then pcall(walk, CompactRaidFrameContainer, 0) end
end
RC.HideGameMarks = HideGameMarks

local rcev = CreateFrame("Frame")
for _, e in ipairs({ "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED", "PLAYER_LOGIN", "GROUP_ROSTER_UPDATE",
	"PLAYER_TARGET_CHANGED", "PLAYER_REGEN_ENABLED" }) do pcall(rcev.RegisterEvent, rcev, e) end
rcev:SetScript("OnEvent", function(_, event, a1, a2)
	if event == "PLAYER_LOGIN" then
		if type(CompactUnitFrame_UpdateReadyCheck) == "function" and ns.db and ns.db.global.hideBlizzard and ns.db.global.hideBlizzard.raid then
			hooksecurefunc("CompactUnitFrame_UpdateReadyCheck", function(fr) pcall(QuietGameMarks, fr) end)
		end
		C_Timer.After(2, function() pcall(HideGameMarks) end)
		return
	end
	if not (ns.db and ns.db.global) then return end
	pcall(HideGameMarks)
	C_Timer.After(0.1, function() pcall(HideGameMarks) end)
	if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_REGEN_ENABLED" then return end
	if ns.db.global.readyWindow == false then return end
	if event == "READY_CHECK" then pcall(RC.Start, a1, a2)
	elseif event == "READY_CHECK_CONFIRM" then pcall(RC.Confirm, a1, a2)
	elseif event == "READY_CHECK_FINISHED" then pcall(RC.Finish) end
end)
