-- Optix Meter: a damage meter in the Optix night-sky look.
-- WoW Forever keeps the numbers itself (damage, healing, and so on, per fight and overall), and
-- every meter just draws them; this one draws them the Optix way: class-colored bars, rank,
-- name, amount, per second, and share, in a small window you can move and size. Click the title
-- for what it shows, the chip beside it for this fight or overall, and Report to send it to chat.
--
-- During a fight the game hands addons the numbers sealed: they can be shown but not read. So
-- while you fight the bars and numbers still move (the game's order, its own number format),
-- and the share and per-second figures that need arithmetic fill in when the fight ends.
local ADDON, root = ...
local K = OptixKit
local C = K.C
local MT = {}
root.Meter = MT

local A = { 1.0, 0.71, 0.36 }                 -- the meter's accent: the DPS orange
local BAR = "Interface\\Buttons\\WHITE8X8"
local function secret(v) return issecretvalue and issecretvalue(v) end
local function anySecret(...)
	for i = 1, select("#", ...) do if secret((select(i, ...))) then return true end end
	return false
end

---------------------------------------------------------------------------
-- What it can show, by the game's own names
---------------------------------------------------------------------------
MT.KINDS = {
	{ key = "damage", label = "Damage", enum = "DamageDone", title = "Damage done" },
	{ key = "dps", label = "DPS", enum = "DamageDone", title = "Damage per second", rate = true },
	{ key = "healing", label = "Healing", enum = "HealingDone", title = "Healing done" },
	{ key = "hps", label = "HPS", enum = "HealingDone", title = "Healing per second", rate = true },
	{ key = "absorbs", label = "Absorbs", enum = "Absorbs", title = "Damage absorbed" },
	{ key = "taken", label = "Damage taken", enum = "DamageTaken", title = "Damage taken" },
	{ key = "interrupts", label = "Interrupts", enum = "Interrupts", title = "Interrupts", count = true },
	{ key = "dispels", label = "Dispels", enum = "Dispels", title = "Dispels", count = true },
}
MT.FIGHTS = {
	{ key = "current", label = "This fight", enum = "Current", title = "Current fight" },
	{ key = "overall", label = "Overall", enum = "Overall", title = "Overall" },
}
local function Find(list, key)
	for _, x in ipairs(list) do if x.key == key then return x end end
end
MT.Find = Find

function MT.Available()
	return C_DamageMeter and C_DamageMeter.GetCombatSessionFromType and Enum and Enum.DamageMeterType and true or false
end
function MT.KindOK(k) return Enum and Enum.DamageMeterType and Enum.DamageMeterType[k.enum] ~= nil end

local function SessionType(fight)
	local st = Enum and Enum.DamageMeterSessionType and Enum.DamageMeterSessionType[fight.enum]
	if st == nil then st = (fight.key == "overall") and 0 or 1 end
	return st
end

function MT.Short(n)
	if n >= 1e6 then return string.format("%.2fM", n / 1e6) end
	if n >= 1e4 then return string.format("%.1fK", n / 1e3) end
	if n >= 1e3 then return string.format("%.2fK", n / 1e3) end
	return string.format("%d", math.floor(n + 0.5))
end
function MT.Clock(s)
	s = math.floor((s or 0) + 0.5)
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- past fights the game still holds, newest first: { id, name, dur }
function MT:History()
	if self.histAt and GetTime() - self.histAt < 2 then return self.hist end
	local out = {}
	self.hist, self.histAt = out, GetTime()
	if not (C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions) then return out end
	local ok, list = pcall(C_DamageMeter.GetAvailableCombatSessions)
	if not ok or type(list) ~= "table" or (issecrettable and issecrettable(list)) then return out end
	for i = #list, 1, -1 do
		local e = list[i]
		local id = type(e) == "table" and e.sessionID
		if id and not secret(id) then
			local name = e.name
			if secret(name) or type(name) ~= "string" or name == "" then name = nil end
			local dur = e.durationSeconds
			if dur == nil and C_DamageMeter.GetCombatSessionFromID then
				local ok2, sx = pcall(C_DamageMeter.GetCombatSessionFromID, id, 0)
				dur = ok2 and type(sx) == "table" and sx.durationSeconds or nil
			end
			if secret(dur) then dur = nil end
			out[#out + 1] = { id = id, name = name or ("Fight " .. i), dur = dur }
		end
	end
	return out
end

-- a fight by its key: "current", "overall", or a past fight's id
function MT:Fight(key)
	if type(key) == "number" then
		for _, h in ipairs(self:History()) do
			if h.id == key then
				local label = h.name
				if #label > 14 then label = label:sub(1, 13) .. "…" end
				return { key = key, id = key, label = label, title = h.name }
			end
		end
		return nil
	end
	return Find(self.FIGHTS, key)
end

-- the game's session for a kind and fight: the session, its type, and whether it's sealed
function MT:Session(kindKey, fightKey)
	if not self.Available() then return nil end
	local kind, fight = Find(self.KINDS, kindKey) or self.KINDS[1], self:Fight(fightKey) or self.FIGHTS[1]
	if not self.KindOK(kind) then return nil end
	local ok, s, st
	if fight.id then
		if not C_DamageMeter.GetCombatSessionFromID then return nil end
		ok, s = pcall(C_DamageMeter.GetCombatSessionFromID, fight.id, Enum.DamageMeterType[kind.enum])
	else
		st = SessionType(fight)
		ok, s = pcall(C_DamageMeter.GetCombatSessionFromType, st, Enum.DamageMeterType[kind.enum])
	end
	if not ok or type(s) ~= "table" then return nil end
	local list = s.combatSources
	if type(list) ~= "table" or (issecrettable and issecrettable(list)) then return nil end
	return s, st, kind, fight
end

-- the rows, readable: { name, amount, rate, class, me } sorted, plus the total (nil while sealed)
function MT:Rows(kindKey, fightKey)
	local s, st, kind, fight = self:Session(kindKey, fightKey)
	if not s then return nil end
	local rows, total, sealed = {}, 0, false
	for _, src in ipairs(s.combatSources) do
		if anySecret(src.name, src.totalAmount, src.amountPerSecond) then sealed = true break end
		if src.name and (src.totalAmount or 0) > 0 then
			rows[#rows + 1] = { name = Ambiguate and Ambiguate(src.name, "short") or src.name, amount = src.totalAmount,
				rate = src.amountPerSecond or 0, class = not secret(src.classFilename) and src.classFilename or nil, src = src }
			total = total + src.totalAmount
		end
	end
	if sealed then return nil, s, kind, fight, st end
	table.sort(rows, function(a, b)
		if kind.rate then return a.rate > b.rate end
		return a.amount > b.amount
	end)
	local dur = s.durationSeconds
	if (dur == nil or secret(dur)) and st and C_DamageMeter.GetSessionDurationSeconds then
		local ok, d = pcall(C_DamageMeter.GetSessionDurationSeconds, st)
		dur = ok and not secret(d) and d or nil
	end
	return rows, s, kind, fight, st, total, dur
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
local DEFAULTS = {
	enabled = true, locked = false, kind = "damage", fight = "current",
	width = 260, height = 170, point = { "BOTTOMRIGHT", "BOTTOMRIGHT", -30, 220 },
	rowHeight = 18, fontSize = 12, classColors = true, showRank = true, showRate = true, showPercent = true,
	alpha = 0.92, scale = 1, hideOutOfGroup = false, hideOutOfCombat = false, resetOnInstance = true,
	report = { kind = "damage", fight = "current", channel = "PARTY", count = 5 },
}
local function Merge(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then dst[k] = type(v) == "table" and CopyTable(v) or v
		elseif type(v) == "table" and type(dst[k]) == "table" and not v[1] then Merge(dst[k], v) end
	end
	return dst
end
function MT:DB() return self.db end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local HEAD = 28

local function ClassColor(class)
	if not class then return nil end
	local c = (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class))
		or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
	if c then return c.r, c.g, c.b end
end

-- drag the window from anywhere on it (its title, chips, and bars included), unless it's locked
local function Drag(f, w)
	f:RegisterForDrag("LeftButton")
	f:HookScript("OnDragStart", function() if MT.db and (not MT.db.locked or MT.unlocked) then w:StartMoving() end end)
	f:HookScript("OnDragStop", function()
		MT.dragEnd = GetTime()
		w:StopMovingOrSizing()
		local a, _, b, x, y = w:GetPoint()
		MT.db.point = { a, b, x, y }
	end)
end

-- a click that ends a drag isn't a click
local function JustDragged() return MT.dragEnd and (GetTime() - MT.dragEnd) < 0.3 end

local function Row(self, i)
	local w = self.win
	local r = w.rows[i]
	if r then return r end
	r = CreateFrame("StatusBar", nil, w.body)
	r:SetStatusBarTexture(BAR)
	r:SetMinMaxValues(0, 1)
	local bg = r:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(1, 1, 1, 0.04)
	local sheen = r:CreateTexture(nil, "ARTWORK", nil, 2)
	sheen:SetPoint("TOPLEFT")
	sheen:SetPoint("TOPRIGHT")
	sheen:SetHeight(1)
	sheen:SetColorTexture(1, 1, 1, 0.12)
	r.left = K:Text(r, "med", 12, C.text)
	r.left:SetPoint("LEFT", 6, 0)
	r.left:SetJustifyH("LEFT")
	r.left:SetWordWrap(false)
	r.right = K:Text(r, "body", 12, C.text)
	r.right:SetPoint("RIGHT", -6, 0)
	r.right:SetJustifyH("RIGHT")
	r.left:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(s)
		if not s.data then return end
		GameTooltip:SetOwner(s, "ANCHOR_LEFT")
		local d = s.data
		GameTooltip:AddLine(d.name, 1, 1, 1)
		if d.amount then
			GameTooltip:AddDoubleLine("Total", BreakUpLargeNumbers and BreakUpLargeNumbers(math.floor(d.amount)) or tostring(d.amount), 0.7, 0.75, 0.85, 1, 1, 1)
			GameTooltip:AddDoubleLine("Per second", MT.Short(d.rate or 0), 0.7, 0.75, 0.85, 1, 1, 1)
			if d.pct then GameTooltip:AddDoubleLine("Share", string.format("%.1f%%", d.pct), 0.7, 0.75, 0.85, 1, 1, 1) end
		end
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	Drag(r, w)
	w.rows[i] = r
	return r
end

function MT:Build()
	if self.win then return self.win end
	local db = self.db
	local w = CreateFrame("Frame", "OptixMeterWindow", UIParent)
	w:SetSize(db.width, db.height)
	local p = db.point
	w:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	w:SetClampedToScreen(true)
	w:SetMovable(true)
	w:SetResizable(true)
	if w.SetResizeBounds then w:SetResizeBounds(180, 80, 600, 600) end
	w:EnableMouse(true)
	w:SetFrameStrata("MEDIUM")
	K:SkinPanel(w, { accent = A, radius = 8, glow = false, alpha = db.alpha })
	self.win = w
	w.rows = {}

	-- header: title (click for what), fight chip, report, and drag to move
	local head = CreateFrame("Frame", nil, w)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(HEAD)
	head:EnableMouse(true)
	Drag(head, w)
	Drag(w, w)
	local line = head:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetPoint("BOTTOMLEFT", 1, 0)
	line:SetPoint("BOTTOMRIGHT", -1, 0)
	line:SetColorTexture(C.edge[1], C.edge[2], C.edge[3], 0.12)
	local dot = K:Icon(head, "Circle.tga", 7, A)
	dot:SetPoint("LEFT", 10, 0)
	local title = CreateFrame("Button", nil, head)
	title:SetPoint("LEFT", dot, "RIGHT", 6, 0)
	title:SetHeight(HEAD)
	title.text = K:Text(title, "semi", 12, C.text)
	title.text:SetPoint("LEFT")
	local chev = K:Icon(title, "Chevron.tga", 9, C.muted)
	chev:SetPoint("LEFT", title.text, "RIGHT", 4, -1)
	title:SetScript("OnClick", function(b)
		if JustDragged() then return end
		local items = {}
		for _, k in ipairs(MT.KINDS) do if MT.KindOK(k) then items[#items + 1] = { value = k.key, text = k.title } end end
		K:OpenPopup(b, items, db.kind, function(v) db.kind = v; MT:Update() end)
	end)
	Drag(title, w)
	w.title = title
	local close = K:CloseButton(head, 18, function() db.enabled = false; MT:Apply() end)
	close:SetPoint("RIGHT", -5, 0)
	local reset = CreateFrame("Button", nil, head)
	reset:SetSize(18, 18)
	reset:SetPoint("RIGHT", close, "LEFT", -4, 0)
	local ri = reset:CreateTexture(nil, "ARTWORK")
	ri:SetSize(12, 12)
	ri:SetPoint("CENTER")
	if not (ri.SetAtlas and pcall(ri.SetAtlas, ri, "common-icon-undo")) then ri:SetTexture("Interface\\Buttons\\UI-RefreshButton") end
	ri:SetVertexColor(C.muted[1], C.muted[2], C.muted[3])
	reset:SetScript("OnEnter", function(b)
		ri:SetVertexColor(1, 1, 1)
		GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
		GameTooltip:SetText(b.armed and "Click again to clear every fight" or "Reset the meter", 1, 1, 1)
		GameTooltip:Show()
	end)
	reset:SetScript("OnLeave", function() ri:SetVertexColor(C.muted[1], C.muted[2], C.muted[3]); GameTooltip:Hide() end)
	reset:SetScript("OnClick", function(b)
		if JustDragged() then return end
		if not b.armed then
			-- a second click within 3 seconds clears it, so a stray click doesn't
			b.armed = true
			ri:SetVertexColor(A[1], A[2], A[3])
			if GameTooltip:IsOwned(b) then GameTooltip:SetText("Click again to clear every fight", 1, 1, 1) end
			C_Timer.After(3, function() b.armed = false; ri:SetVertexColor(C.muted[1], C.muted[2], C.muted[3]) end)
			return
		end
		b.armed = false
		GameTooltip:Hide()
		MT:Reset()
	end)
	w.reset = reset
	local report = K:Chip(head, "Report", function() if not JustDragged() then MT:ToggleReport() end end, A, nil, 18)
	report:SetPoint("RIGHT", reset, "LEFT", -4, 0)
	local fight
	fight = K:Chip(head, "This fight", function()
		if JustDragged() then return end
		local items = { { value = "current", text = "This fight" }, { value = "overall", text = "Overall" } }
		for _, h in ipairs(MT:History()) do
			items[#items + 1] = { value = h.id, text = h.name .. (h.dur and ("  |cff7f93b4" .. MT.Clock(h.dur) .. "|r") or "") }
		end
		K:OpenPopup(fight, items, db.fight, function(v) db.fight = v; w.scroll = 0; MT:Update() end)
	end, A, nil, 18)
	fight:SetPoint("RIGHT", report, "LEFT", -5, 0)

	Drag(fight, w)
	Drag(report, w)
	w.fight = fight

	-- body: the bars
	local body = CreateFrame("Frame", nil, w)
	body:SetPoint("TOPLEFT", 6, -HEAD - 5)
	body:SetPoint("BOTTOMRIGHT", -6, 6)
	body:SetClipsChildren(true)
	w.body = body
	w.scroll = 0
	w:EnableMouseWheel(true)
	w:SetScript("OnMouseWheel", function(_, d)
		w.scroll = math.max(0, (w.scroll or 0) - d)
		MT:Update()
	end)
	w.empty = K:Text(body, "body", 12, C.dim)
	w.empty:SetPoint("TOPLEFT", 4, -4)
	w.empty:SetPoint("RIGHT", -4, 0)
	w.empty:SetJustifyH("LEFT")

	-- resize grip
	local grip = CreateFrame("Button", nil, w)
	grip:SetSize(14, 14)
	grip:SetPoint("BOTTOMRIGHT", -2, 2)
	local gt = grip:CreateTexture(nil, "OVERLAY")
	gt:SetAllPoints()
	gt:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	gt:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], 0.6)
	grip:SetScript("OnMouseDown", function() if not db.locked then w:StartSizing("BOTTOMRIGHT") end end)
	grip:SetScript("OnMouseUp", function()
		w:StopMovingOrSizing()
		db.width, db.height = math.floor(w:GetWidth() + 0.5), math.floor(w:GetHeight() + 0.5)
		MT:Update()
	end)
	w.grip = grip

	-- shown while Optix is unlocked (/optix unlock): an outline and a label, like the frames and bars
	local mover = CreateFrame("Frame", nil, w)
	mover:SetAllPoints()
	mover:SetFrameLevel(w:GetFrameLevel() + 20)
	local mo = K:Round(mover, "OVERLAY", "Edge8", A[1], A[2], A[3], 0.9)
	mo:SetAllPoints()
	local mf = K:Round(mover, "ARTWORK", "Fill8", A[1], A[2], A[3], 0.12)
	mf:SetAllPoints()
	local ml = K:Text(mover, "semi", 12, C.text)
	ml:SetPoint("BOTTOM", mover, "TOP", 0, 4)
	ml:SetText("Meter: drag to move")
	mover:EnableMouse(false)
	mover:Hide()
	w.mover = mover

	-- keep up while it's showing
	local t = 0
	w:SetScript("OnUpdate", function(_, el)
		t = t + el
		if t >= 0.5 then t = 0; MT:Update() end
	end)
	return w
end

local function SetSecretText(fs, v, fmt, whole)
	if v == nil then fs:SetText("") return end
	if not secret(v) then fs:SetText(fmt and fmt(v) or tostring(v)) return end
	-- a sealed per-second number: one decimal, since the game's short format keeps every decimal under 1,000
	if whole then
		local ok, s = pcall(string.format, "%.1f", v)
		if ok and s ~= nil then fs:SetText(s) return end
	end
	-- sealed: the game's own short format if it takes a sealed number, else the number as is
	local ok, s = pcall(AbbreviateNumbers, v)
	if ok and s ~= nil then fs:SetText(s) else pcall(fs.SetText, fs, v) end
end

function MT:Update()
	local w, db = self.win, self.db
	if not w or not w:IsShown() then return end
	local kind = Find(self.KINDS, db.kind) or self.KINDS[1]
	local fight = self:Fight(db.fight)
	if not fight then db.fight = "current"; fight = self.FIGHTS[1] end      -- (that fight is gone)
	w.fight.text:SetText(fight.label)
	w.fight:SetWidth(math.max(40, math.floor(w.fight.text:GetStringWidth() + 18)))
	-- the full name ("Damage per second") when it fits before the buttons, else the short one ("DPS")
	w.title.text:SetText(kind.title)
	local l, r = w.title:GetLeft(), w.fight:GetLeft()
	if l and r and w.title.text:GetStringWidth() + 22 > r - l then w.title.text:SetText(kind.label or kind.title) end
	w.title:SetWidth(w.title.text:GetStringWidth() + 16)
	local rh, gap = db.rowHeight, 2
	local fits = math.max(1, math.floor((w.body:GetHeight() + gap) / (rh + gap)))
	local rows, s, _, _, st, total, dur = self:Rows(db.kind, db.fight)
	local list = {}
	if rows then
		for i, r in ipairs(rows) do
			r.pct = (total and total > 0) and (r.amount / total * 100) or nil
			list[i] = r
		end
	elseif s then
		-- sealed during a fight: the game's own order, shown as is
		for i, src in ipairs(s.combatSources) do list[i] = { src = src, sealed = true } end
	end
	local maxScroll = math.max(0, #list - fits)
	if (w.scroll or 0) > maxScroll then w.scroll = maxScroll end
	local top = list[1]
	local topVal = top and (top.sealed and (kind.rate and top.src.amountPerSecond or top.src.totalAmount) or (kind.rate and top.rate or top.amount)) or 1
	for i = 1, math.max(fits, #w.rows) do
		local d = list[i + (w.scroll or 0)]
		local r = (i <= fits) and Row(self, i) or w.rows[i]
		if r then
			if d and i <= fits then
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", 0, -(i - 1) * (rh + gap))
				r:SetPoint("TOPRIGHT", 0, -(i - 1) * (rh + gap))
				r:SetHeight(rh)
				K.SetFont(r.left, "med", db.fontSize)
				K.SetFont(r.right, "body", db.fontSize)
				local rank = i + (w.scroll or 0)
				local cr, cg, cb = 0.36, 0.67, 1.0
				local class = d.class or (d.src and not secret(d.src.classFilename) and d.src.classFilename)
				if db.classColors and class then
					local ok, a1, a2, a3 = pcall(ClassColor, class)
					if ok and a1 then cr, cg, cb = a1, a2, a3 end
				end
				r:SetStatusBarColor(cr, cg, cb, 0.55)
				pcall(r.SetMinMaxValues, r, 0, topVal or 1)
				if d.sealed then
					local v = kind.rate and d.src.amountPerSecond or d.src.totalAmount
					pcall(r.SetValue, r, v)
					local name = d.src.name
					if secret(name) then pcall(r.left.SetText, r.left, name)
					else r.left:SetText((db.showRank and (rank .. ". ") or "") .. (Ambiguate and Ambiguate(name or "?", "short") or name or "?")) end
					SetSecretText(r.right, v, kind.count and tostring or MT.Short, kind.rate)
					r.data = nil
				else
					local v = kind.rate and d.rate or d.amount
					r:SetValue(v)
					r.left:SetText((db.showRank and (rank .. ". ") or "") .. d.name)
					local main = kind.count and tostring(d.amount) or (kind.rate and v < 1e3 and string.format("%.1f", v)) or MT.Short(v)
					local extra = {}
					if db.showRate and not kind.count then extra[#extra + 1] = kind.rate and MT.Short(d.amount) or (MT.Short(d.rate) .. "/s") end
					if db.showPercent and d.pct then extra[#extra + 1] = string.format("%.0f%%", d.pct) end
					r.right:SetText(main .. (#extra > 0 and ("  |cff7f93b4" .. table.concat(extra, " · ") .. "|r") or ""))
					r.data = d
				end
				r:Show()
			else
				r:Hide()
			end
		end
	end
	if #list == 0 then
		w.empty:SetText(self.Available() and "Nothing yet. Fight something!" or "This game version has no meter for addons to read.")
		w.empty:Show()
	else
		w.empty:Hide()
	end
end

-- show, hide, size, and lock as the settings say
function MT:Apply()
	local db = self.db
	if not db then return end
	if not db.enabled then
		if self.win then self.win:Hide() end
		return
	end
	local w = self:Build()
	w:SetScale(db.scale)
	w:SetSize(db.width, db.height)
	w.grip:SetShown(not db.locked or self.unlocked)
	w.mover:SetShown(self.unlocked and true or false)
	local show = true
	if self.unlocked then show = true
	elseif db.hideOutOfGroup and not IsInGroup() then show = false end
	if not self.unlocked and db.hideOutOfCombat and not (InCombatLockdown() or UnitAffectingCombat("player")) then show = false end
	w:SetShown(show)
	self:Update()
end

-- /optix unlock and lock (and the Unit Frames' Unlock button): moved along with everything else
function MT:Unlock() self.unlocked = true; self:Apply() end
function MT:Lock() self.unlocked = false; self:Apply() end
function MT:ResetPositions()
	if not self.db then return end
	self.db.point = { "BOTTOMRIGHT", "BOTTOMRIGHT", -30, 220 }
	if self.win then
		self.win:ClearAllPoints()
		local p = self.db.point
		self.win:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	end
end

-- clear every fight (the game's own reset; Details and the built-in meter clear too)
function MT:Reset()
	if not (C_DamageMeter and C_DamageMeter.ResetAllCombatSessions) then return end
	if InCombatLockdown() then root.Print("the meter can be reset once the fight is over.") return end
	local ok = pcall(C_DamageMeter.ResetAllCombatSessions)
	self.histAt = nil
	if ok then
		self.db.fight = (self.db.fight == "overall") and "overall" or "current"
		if self.win then self.win.scroll = 0 end
		self:Update()
	end
end

function MT:Toggle()
	self.db.enabled = not self.db.enabled
	self:Apply()
end

-- A fresh meter for each new instance run. Going back into the same instance within 30 minutes
-- of leaving it (a corpse run, a repair trip mid-raid) keeps the numbers.
local inside, pendingReset
function MT:CheckInstance()
	if not (self.db and self.db.resetOnInstance) then return end
	local okI, inInst, kind = pcall(IsInInstance)
	if not okI then return end
	if not inInst or kind == "none" then
		if inside then self.db.leftAt = time() end
		inside = nil
		return
	end
	local okG, _, _, diff, _, _, _, _, id = pcall(GetInstanceInfo)
	if not okG or not id then return end
	local key = tostring(id) .. ":" .. tostring(diff)
	if inside == key then return end
	inside = key
	local same = self.db.lastInstance == key and self.db.leftAt and (time() - self.db.leftAt) < 1800
	self.db.lastInstance = key
	if same then return end
	if InCombatLockdown() then pendingReset = true return end
	self:Reset()
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:SetScript("OnEvent", function(_, event, arg)
	if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
		C_Timer.After(1, function() MT:CheckInstance() end)
		return
	end
	if event == "PLAYER_REGEN_ENABLED" and pendingReset then
		pendingReset = nil
		C_Timer.After(0.5, function() MT:Reset() end)
	end
	if event == "ADDON_LOADED" then
		if arg ~= ADDON then return end
		OptixMeterDB = Merge(OptixMeterDB or {}, DEFAULTS)
		MT.db = OptixMeterDB
	elseif event == "PLAYER_LOGIN" then
		MT:Apply()
		-- unlocking the unit frames or bars (from their own buttons) unlocks the meter too
		for _, key in ipairs({ "UF", "Bars" }) do
			local mod = root[key]
			if mod and mod.Unlock and mod.Lock then
				hooksecurefunc(mod, "Unlock", function() if not MT.unlocked then MT:Unlock() end end)
				hooksecurefunc(mod, "Lock", function() if MT.unlocked then MT:Lock() end end)
			end
		end
	elseif MT.db and MT.db.enabled then
		-- (showing it waits out combat only when it was hidden for being out of combat; it's not a protected frame)
		MT:Apply()
	end
end)
