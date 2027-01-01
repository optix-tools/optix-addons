-- OptixKit: the shared settings window for every Optix addon.
--
-- Each Optix addon ships this same file (in its Kit folder) and registers its
-- settings with it. Whichever copy is newest runs; the rest step aside. All
-- addons then share one night-sky window: a sidebar of addons and their
-- sections, cards of settings on the right, and a search box that finds any
-- setting in any addon.
--
--   OptixKit:Register("dps", {
--       title = "DPS", addon = "OptixDPS", order = 20, version = "1.0.0",
--       accent = { 1, 0.71, 0.36 },
--       pages = { { key = "general", label = "General", build = function(K, page) ... end }, ... },
--       actions = { { text = "Unlock", onClick = fn } },  -- optional page-header buttons
--   })
--   OptixKit:Open("dps", "general")     OptixKit:Toggle("dps")
--
-- A page builder adds cards with page:Header("Card title"), then controls with
-- page:Add(K:Switch(page.frame, ...)) etc. Controls flow two to a row inside
-- the card; one marked .full takes the whole row.
local ADDON = ...
local VER = 3
local K = _G.OptixKit
if K and (K.ver or 0) >= VER then return end
K = K or {}
_G.OptixKit = K
K.ver = VER
K.modules = K.modules or {}
K.media = "Interface\\AddOns\\" .. ADDON .. "\\Kit\\"

local M = K.media
local floor, max, min = math.floor, math.max, math.min
local FALLBACK = "Fonts\\FRIZQT__.TTF"

K.FONT = {
	head = M .. "Cinzel-Bold.ttf",
	body = M .. "Outfit-Regular.ttf",
	med  = M .. "Outfit-Medium.ttf",
	semi = M .. "Outfit-SemiBold.ttf",
}

-- night sky palette, from the logos
local C = {
	text  = { 0.933, 0.957, 1.000 },
	body  = { 0.902, 0.929, 0.973 },
	muted = { 0.663, 0.737, 0.847 },
	dim   = { 0.498, 0.576, 0.706 },
	faint = { 0.435, 0.510, 0.639 },
	edge  = { 0.612, 0.816, 1.000 },
	gold  = { 0.949, 0.780, 0.400 },
	well  = { 0.020, 0.031, 0.086 },
	blue  = { 0.361, 0.671, 1.000 },
}
K.C = C

-- window geometry
local WIN_W, WIN_H = 920, 620
local HEAD_H, SIDE_W = 68, 214
local PADX = 26
local CARD_W = WIN_W - SIDE_W - PADX * 2          -- 654
local CARD_PAD = 18
local COL_GAP = 28
local COL_W = floor((CARD_W - CARD_PAD * 2 - COL_GAP) / 2)   -- 295
local FULL_W = CARD_W - CARD_PAD * 2
K.COL_W, K.FULL_W = COL_W, FULL_W

---------------------------------------------------------------------------
-- Primitives
---------------------------------------------------------------------------
-- the game loads a font file the first time it's used, and text set in that
-- moment can come out blank; so every kit font is used once, hidden, at load
do
	local pre = CreateFrame("Frame", nil, UIParent)
	pre:SetSize(1, 1)
	pre:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", 100, -100)
	pre:SetAlpha(0)
	K.preload = K.preload or {}
	for _, kind in ipairs({ "head", "body", "med", "semi" }) do
		for _, size in ipairs({ 11, 13, 19, 26 }) do
			local fs = pre:CreateFontString(nil, "OVERLAY")
			fs:SetFont(K.FONT[kind], size, "")
			fs:SetText("Optix Settings 0123456789")
			K.preload[#K.preload + 1] = fs
		end
	end
end

local function SetFont(fs, kind, size, flags)
	local ok = fs:SetFont(K.FONT[kind] or K.FONT.body, size, flags or "")
	if not ok then fs:SetFont(FALLBACK, size - 1, flags or "") end
end
K.SetFont = SetFont

function K:Text(parent, kind, size, col, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	SetFont(fs, kind or "body", size or 13)
	col = col or C.body
	fs:SetTextColor(col[1], col[2], col[3], col[4] or 1)
	fs:SetJustifyH("LEFT")
	fs:SetShadowOffset(0, -1)
	fs:SetShadowColor(0, 0, 0, 0.6)
	return fs
end

function K:Solid(parent, layer, r, g, b, a, sub)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	t:SetColorTexture(r, g, b, a or 1)
	return t
end

-- a rounded rectangle: file is Fill8/12/16, Edge8/12/16, Pill or PillEdge
function K:Round(parent, layer, file, r, g, b, a, sub)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	local margin = tonumber(file:match("%d+")) or 16
	if file:find("^Pill") then margin = 16 end
	if t.SetTextureSliceMargins then
		t:SetTexture(M .. file)
		t:SetTextureSliceMargins(margin, margin, margin, margin)
		if t.SetTextureSliceMode then t:SetTextureSliceMode(0) end
	elseif file:find("Edge") then
		t:SetColorTexture(1, 1, 1, 0)       -- no slicing on this client: skip outlines
	else
		t:SetColorTexture(1, 1, 1, 1)
	end
	t:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
	return t
end

function K:Icon(parent, file, size, col, layer)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	t:SetTexture(M .. file)
	t:SetSize(size, size)
	col = col or C.dim
	t:SetVertexColor(col[1], col[2], col[3], col[4] or 1)
	return t
end

local function Gradient(t, top, bottom)
	if not (t.SetGradient and CreateColor) then
		t:SetVertexColor(top[1], top[2], top[3], top[4] or 1)
		return
	end
	pcall(t.SetGradient, t, "VERTICAL",
		CreateColor(bottom[1], bottom[2], bottom[3], bottom[4] or 1),
		CreateColor(top[1], top[2], top[3], top[4] or 1))
end
K.Gradient = Gradient

function K:Accent()
	local m = self.active and self.modules[self.active]
	return (m and m.accent) or C.blue
end

local function Tip(owner, text)
	if not text or text == "" then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(text, 1, 1, 1, 1, true)
	GameTooltip:Show()
end
K.Tip = Tip
local function Untip() GameTooltip:Hide() end

-- every control tells the kit its label so search can find it
function K:Index(ctrl, label, extra)
	local pg = self.building
	if not (pg and label and label ~= "") then return end
	pg.index[#pg.index + 1] = { label = label, extra = extra, ctrl = ctrl }
end

-- accessors: a pair of functions, or one table {get=, set=} in their place
-- (the arguments after it then move up one)
local function GetSet(get, set)
	if type(get) == "table" then return get.get, get.set end
	return get, set
end
local function Shift(get, set, ...)
	if type(get) == "table" then return get.get, get.set, set, ... end
	return get, set, ...
end

-- a label (up to two lines) with an optional one-line description
local function LabelBlock(self, f, label, desc, rightPad, width)
	local w = (width or COL_W) - (rightPad or 56)
	local t = self:Text(f, "body", 13, C.body)
	t:SetPoint("TOPLEFT", 0, 0)
	t:SetWidth(w)
	t:SetWordWrap(true)
	if t.SetMaxLines then t:SetMaxLines(2) end
	t:SetSpacing(2)
	t:SetText(label)
	f.label = t
	local h = max(16, min(34, t:GetStringHeight() or 16))
	if desc and desc ~= "" then
		local d = self:Text(f, "body", 11, C.dim)
		d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3)
		d:SetWidth(w)
		d:SetWordWrap(false)
		d:SetText(desc)
		f.desc = d
		h = h + 17
	end
	return max(22, h + 2)
end

---------------------------------------------------------------------------
-- Controls (each has .Refresh(); width defaults to one column)
---------------------------------------------------------------------------

-- on/off switch with a label (replaces checkboxes)
-- width = K.FULL_W makes it span the card (descriptions can then run longer)
function K:Switch(parent, label, get, set, onChange, desc, tip, width)
	get, set, onChange, desc, tip, width = Shift(get, set, onChange, desc, tip, width)
	local f = CreateFrame("Button", nil, parent)
	f:SetWidth(width or COL_W)
	if width and width > COL_W then f.full = true end
	if desc and #desc > ((width and width > COL_W) and 110 or 52) then tip = tip or desc; desc = nil end
	f:SetHeight(LabelBlock(self, f, label, desc, nil, width))
	local sw = CreateFrame("Frame", nil, f)
	sw:SetSize(40, 22)
	sw:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	if f.desc then sw:SetPoint("RIGHT", f, "RIGHT", 0, 0) end
	local track = self:Round(sw, "BACKGROUND", "Pill", 1, 1, 1, 1)
	track:SetAllPoints()
	local edge = self:Round(sw, "BORDER", "PillEdge", C.edge[1], C.edge[2], C.edge[3], 0.25)
	edge:SetAllPoints()
	local glow = sw:CreateTexture(nil, "BACKGROUND", nil, -1)
	glow:SetTexture(M .. "Glow.tga")
	glow:SetPoint("TOPLEFT", -12, 10)
	glow:SetPoint("BOTTOMRIGHT", 12, -10)
	local knob = sw:CreateTexture(nil, "ARTWORK")
	knob:SetTexture(M .. "Circle.tga")
	knob:SetSize(18, 18)
	f.Refresh = function()
		local on = get() and true or false
		local a = K:Accent()
		knob:ClearAllPoints()
		if on then
			Gradient(track, { a[1], a[2], a[3] }, { a[1] * 0.8, a[2] * 0.8, a[3] * 0.85 })
			track:SetVertexColor(a[1], a[2], a[3], 1)
			edge:SetAlpha(0)
			glow:SetVertexColor(a[1], a[2], a[3], 0.45)
			glow:Show()
			knob:SetVertexColor(1, 1, 1, 1)
			knob:SetSize(18, 18)
			knob:SetPoint("RIGHT", sw, "RIGHT", -2, 0)
		else
			track:SetVertexColor(C.well[1], C.well[2], C.well[3], 0.9)
			edge:SetAlpha(1)
			glow:Hide()
			knob:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 1)
			knob:SetSize(16, 16)
			knob:SetPoint("LEFT", sw, "LEFT", 3, 0)
		end
	end
	f:SetScript("OnClick", function()
		set(not get())
		f.Refresh()
		if onChange then onChange(get()) end
	end)
	f:SetScript("OnEnter", function() f.label:SetTextColor(1, 1, 1); Tip(f, tip) end)
	f:SetScript("OnLeave", function() f.label:SetTextColor(C.body[1], C.body[2], C.body[3]); Untip() end)
	self:Index(f, label, desc)
	return f
end

-- slider: label and value above, glowing track below
function K:Slider(parent, label, get, set, lo, hi, step, onChange, fmt, tip)
	get, set, lo, hi, step, onChange, fmt, tip = Shift(get, set, lo, hi, step, onChange, fmt, tip)
	step = step or 1
	fmt = fmt or function(v)
		if step < 1 then return string.format(step < 0.1 and "%.2f" or "%.1f", v) end
		return tostring(floor(v + 0.5))
	end
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(COL_W, 42)
	local t = self:Text(f, "body", 12, C.muted)
	t:SetPoint("TOPLEFT")
	t:SetPoint("RIGHT", f, "RIGHT", -60, 0)
	t:SetWordWrap(false)
	t:SetText(label)
	f.label = t
	local val = self:Text(f, "semi", 13, C.text)
	val:SetPoint("TOPRIGHT")
	val:SetJustifyH("RIGHT")

	local s = CreateFrame("Slider", nil, f)
	s:SetOrientation("HORIZONTAL")
	s:SetHeight(18)
	s:SetPoint("BOTTOMLEFT", 0, 0)
	s:SetPoint("BOTTOMRIGHT", 0, 0)
	s:SetHitRectInsets(-4, -4, -6, -6)
	local track = self:Round(s, "BACKGROUND", "Pill", C.edge[1], C.edge[2], C.edge[3], 0.14)
	track:SetHeight(4)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	local thumb = s:CreateTexture(nil, "OVERLAY")
	thumb:SetTexture(M .. "Circle.tga")
	thumb:SetSize(16, 16)
	thumb:SetVertexColor(C.text[1], C.text[2], C.text[3])
	s:SetThumbTexture(thumb)
	local halo = s:CreateTexture(nil, "ARTWORK", nil, 2)
	halo:SetTexture(M .. "Glow.tga")
	halo:SetSize(36, 36)
	halo:SetPoint("CENTER", thumb, "CENTER")
	local fill = self:Round(s, "ARTWORK", "Pill", 1, 1, 1, 1)
	fill:SetHeight(4)
	fill:SetPoint("LEFT", track, "LEFT")
	fill:SetPoint("RIGHT", thumb, "CENTER")
	s:SetMinMaxValues(lo, hi)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	local function paint()
		local a = K:Accent()
		fill:SetVertexColor(a[1], a[2], a[3], 1)
		halo:SetVertexColor(a[1], a[2], a[3], 0.55)
	end
	s:SetScript("OnValueChanged", function(_, v)
		v = floor(v / step + 0.5) * step
		val:SetText(fmt(v))
		if f.busy then return end
		if get() ~= v then
			set(v)
			if onChange then onChange(v) end
		end
	end)
	s:SetScript("OnMouseWheel", function(_, d)
		s:SetValue(max(lo, min(hi, (get() or lo) + d * step)))
	end)
	s:EnableMouseWheel(false)
	s:SetScript("OnEnter", function() t:SetTextColor(1, 1, 1); Tip(f, tip) end)
	s:SetScript("OnLeave", function() t:SetTextColor(C.muted[1], C.muted[2], C.muted[3]); Untip() end)
	f.slider = s
	f.Refresh = function()
		paint()
		f.busy = true
		local v = get() or lo
		s:SetValue(v)
		val:SetText(fmt(v))
		f.busy = false
	end
	self:Index(f, label)
	return f
end

-- choice: 2-4 short options as a row of pills
function K:Choice(parent, label, get, set, items, onChange, tip)
	get, set, items, onChange, tip = Shift(get, set, items, onChange, tip)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(COL_W, 28)
	local t = self:Text(f, "body", 13, C.body)
	t:SetPoint("LEFT")
	t:SetWordWrap(false)
	t:SetText(label)
	f.label = t
	local box = CreateFrame("Frame", nil, f)
	box:SetHeight(28)
	box:SetPoint("RIGHT")
	local bg = self:Round(box, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85)
	bg:SetAllPoints()
	local edge = self:Round(box, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.16)
	edge:SetAllPoints()
	f.pills = {}
	local x, list = 2, type(items) == "function" and items() or items
	for i, it in ipairs(list) do
		local b = CreateFrame("Button", nil, box)
		b:SetHeight(24)
		b.sel = self:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 1)
		b.sel:SetAllPoints()
		b.text = self:Text(b, "med", 12, C.muted)
		b.text:SetPoint("CENTER")
		b.text:SetText(it.text)
		local w = max(28, floor(b.text:GetStringWidth() + 20.5))
		b:SetWidth(w)
		b:SetPoint("LEFT", box, "LEFT", x, 0)
		x = x + w
		b.value = it.value
		b:SetScript("OnClick", function()
			set(it.value)
			f.Refresh()
			if onChange then onChange(it.value) end
		end)
		b:SetScript("OnEnter", function() if get() ~= b.value then b.text:SetTextColor(1, 1, 1) end; Tip(b, tip) end)
		b:SetScript("OnLeave", function() f.Refresh(); Untip() end)
		f.pills[i] = b
	end
	box:SetWidth(x + 2)
	t:SetPoint("RIGHT", box, "LEFT", -10, 0)
	f.Refresh = function()
		local cur, a = get(), K:Accent()
		for _, b in ipairs(f.pills) do
			local on = b.value == cur
			b.sel:SetVertexColor(a[1], a[2], a[3], on and 0.32 or 0)
			local c = on and C.text or C.muted
			b.text:SetTextColor(c[1], c[2], c[3])
		end
	end
	self:Index(f, label)
	return f
end

-- dropdown with a styled popup; kind "font" / "texture" previews each entry
local popup
local ROWS = 12
local function GetPopup()
	if popup then return popup end
	local blocker = CreateFrame("Button", nil, UIParent)
	blocker:SetAllPoints(UIParent)
	blocker:SetFrameStrata("FULLSCREEN_DIALOG")
	blocker:Hide()
	local p = CreateFrame("Frame", nil, blocker)
	p:SetFrameLevel(blocker:GetFrameLevel() + 5)
	p:EnableMouse(true)
	p:EnableMouseWheel(true)
	local bg = K:Round(p, "BACKGROUND", "Fill8", 0.035, 0.055, 0.13, 0.98)
	bg:SetAllPoints()
	p.edge = K:Round(p, "BORDER", "Edge8", 1, 1, 1, 0.5)
	p.edge:SetAllPoints()
	p.rows = {}
	for i = 1, ROWS do
		local r = CreateFrame("Button", nil, p)
		r:SetHeight(24)
		r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 24)
		r:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * 24)
		r.preview = r:CreateTexture(nil, "BACKGROUND")
		r.preview:SetPoint("TOPLEFT", 2, -2)
		r.preview:SetPoint("BOTTOMRIGHT", -2, 2)
		r.preview:SetAlpha(0.35)
		r.hl = K:Round(r, "HIGHLIGHT", "Fill8", 1, 1, 1, 0.08)
		r.hl:SetAllPoints()
		r.sel = K:Round(r, "ARTWORK", "Fill8", 1, 1, 1, 1)
		r.sel:SetAllPoints()
		r.text = K:Text(r, "body", 13, C.body)
		r.text:SetPoint("LEFT", 10, 0)
		r.text:SetPoint("RIGHT", -8, 0)
		r.text:SetWordWrap(false)
		r:SetScript("OnClick", function(self)
			blocker:Hide()
			p.onSelect(self.value)
		end)
		p.rows[i] = r
	end
	blocker:SetScript("OnClick", function() blocker:Hide() end)
	p:SetScript("OnMouseWheel", function(self, d)
		self.offset = max(0, min(#self.items - ROWS, self.offset - d))
		self:Render()
	end)
	function p:Render()
		local a = K:Accent()
		self.edge:SetVertexColor(a[1], a[2], a[3], 0.45)
		for i, r in ipairs(self.rows) do
			local it = self.items[i + self.offset]
			if it then
				r.value = it.value
				r.text:SetText(it.text)
				if self.kind == "font" and it.path then
					if not r.text:SetFont(it.path, 14, "") then SetFont(r.text, "body", 13) end
				else
					SetFont(r.text, "body", 13)
				end
				if self.kind == "texture" and it.path then
					r.preview:SetTexture(it.path)
					r.preview:SetVertexColor(a[1], a[2], a[3])
					r.preview:Show()
				else
					r.preview:Hide()
				end
				local on = it.value == self.current
				r.sel:SetVertexColor(a[1], a[2], a[3], on and 0.24 or 0)
				r:Show()
			else
				r:Hide()
			end
		end
	end
	p.blocker = blocker
	popup = p
	return p
end

function K:OpenPopup(anchor, items, current, onSelect, kind)
	local p = GetPopup()
	p.items, p.current, p.onSelect, p.kind = items, current, onSelect, kind
	p.offset = 0
	for i, it in ipairs(items) do
		if it.value == current then p.offset = max(0, min(#items - ROWS, i - floor(ROWS / 2))) end
	end
	p:SetSize(max(anchor:GetWidth(), 160), min(#items, ROWS) * 24 + 8)
	p:ClearAllPoints()
	p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
	p.blocker:Show()
	p:Render()
end

function K:PopupShown() return popup ~= nil and popup.blocker:IsShown() end

function K:ClosePopup()
	if popup then popup.blocker:Hide() end
end

-- short lists (2-4 items, no previews) become a row of pills; longer ones a menu
function K:Dropdown(parent, label, get, set, items, onChange, kind, tip)
	get, set, items, onChange, kind, tip = Shift(get, set, items, onChange, kind, tip)
	if not kind and type(items) == "table" and #items >= 2 and #items <= 4 then
		local chars = 0
		for _, it in ipairs(items) do chars = chars + #tostring(it.text) end
		if chars <= 26 then return self:Choice(parent, label, get, set, items, onChange, tip) end
	end
	get, set = GetSet(get, set)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(COL_W, 52)
	local t = self:Text(f, "body", 12, C.muted)
	t:SetPoint("TOPLEFT")
	t:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	t:SetWordWrap(false)
	t:SetText(label)
	f.label = t
	local b = CreateFrame("Button", nil, f)
	b:SetHeight(32)
	b:SetPoint("BOTTOMLEFT")
	b:SetPoint("BOTTOMRIGHT")
	local bg = self:Round(b, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.75)
	bg:SetAllPoints()
	local edge = self:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.2)
	edge:SetAllPoints()
	local v = self:Text(b, "body", 13, C.text)
	v:SetPoint("LEFT", 12, 0)
	v:SetPoint("RIGHT", -28, 0)
	v:SetWordWrap(false)
	local chev = self:Icon(b, "Chevron.tga", 14, C.dim)
	chev:SetPoint("RIGHT", -10, 0)
	local function list() return type(items) == "function" and items() or items end
	f.Refresh = function()
		local cur = get()
		local txt = cur == nil and "" or tostring(cur)
		for _, it in ipairs(list()) do
			if it.value == cur then txt = it.text end
		end
		v:SetText(txt)
	end
	b:SetScript("OnClick", function()
		K:OpenPopup(b, list(), get(), function(val)
			set(val)
			f.Refresh()
			if onChange then onChange(val) end
		end, kind)
	end)
	b:SetScript("OnEnter", function()
		local a = K:Accent()
		edge:SetVertexColor(a[1], a[2], a[3], 0.6)
		Tip(b, tip)
	end)
	b:SetScript("OnLeave", function() edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.2); Untip() end)
	f.button = b
	self:Index(f, label)
	return f
end

-- color swatch; get returns a table {r,g,b}; presets (optional) show as dots
function K:Color(parent, label, get, onChange, tip)
	local f = CreateFrame("Button", nil, parent)
	f:SetSize(COL_W, 24)
	local t = self:Text(f, "body", 13, C.body)
	t:SetPoint("LEFT")
	t:SetPoint("RIGHT", f, "RIGHT", -56, 0)
	t:SetWordWrap(false)
	t:SetText(label)
	f.label = t
	local sw = CreateFrame("Frame", nil, f)
	sw:SetSize(44, 24)
	sw:SetPoint("RIGHT")
	local well = self:Round(sw, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 1)
	well:SetAllPoints()
	local edge = self:Round(sw, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.3)
	edge:SetAllPoints()
	local chip = self:Round(sw, "ARTWORK", "Fill8", 1, 1, 1, 1)
	chip:SetPoint("TOPLEFT", 4, -4)
	chip:SetPoint("BOTTOMRIGHT", -4, 4)
	f.Refresh = function()
		local c = get()
		if c then chip:SetVertexColor(c.r or c[1] or 1, c.g or c[2] or 1, c.b or c[3] or 1, 1) end
	end
	f:SetScript("OnClick", function()
		local c = get()
		local pr, pg, pb = c.r, c.g, c.b
		local function changed()
			local r, g, bb = ColorPickerFrame:GetColorRGB()
			c.r, c.g, c.b = r, g, bb
			f.Refresh()
			if onChange then onChange() end
		end
		local function cancel()
			c.r, c.g, c.b = pr, pg, pb
			f.Refresh()
			if onChange then onChange() end
		end
		if ColorPickerFrame.SetupColorPickerAndShow then
			ColorPickerFrame:SetupColorPickerAndShow({
				r = c.r, g = c.g, b = c.b, hasOpacity = false,
				swatchFunc = changed, cancelFunc = cancel,
			})
		else
			ColorPickerFrame.func = changed
			ColorPickerFrame.cancelFunc = cancel
			ColorPickerFrame.hasOpacity = false
			ColorPickerFrame:SetColorRGB(c.r, c.g, c.b)
			ColorPickerFrame:Hide()
			ColorPickerFrame:Show()
		end
	end)
	f:SetScript("OnEnter", function()
		local a = K:Accent()
		edge:SetVertexColor(a[1], a[2], a[3], 0.8)
		t:SetTextColor(1, 1, 1)
		Tip(f, tip)
	end)
	f:SetScript("OnLeave", function()
		edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.3)
		t:SetTextColor(C.body[1], C.body[2], C.body[3])
		Untip()
	end)
	self:Index(f, label)
	return f
end

-- button: primary glows in the accent; secondary is quiet
function K:Button(parent, text, onClick, width, primary, tip)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width or COL_W, 32)
	local bg = self:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 1)
	bg:SetAllPoints()
	local edge = self:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.22)
	edge:SetAllPoints()
	b.text = self:Text(b, primary and "semi" or "med", 12, primary and { 0.02, 0.06, 0.12 } or { 0.81, 0.86, 0.94 })
	b.text:SetPoint("CENTER")
	b.text:SetJustifyH("CENTER")
	b.text:SetShadowOffset(0, 0)
	b.text:SetText(text)
	local hover = false
	local function paint()
		local a = K:Accent()
		if primary then
			Gradient(bg, { a[1], a[2], a[3] }, { a[1] * 0.78, a[2] * 0.8, a[3] * 0.88 })
			if not (bg.SetGradient and CreateColor) then bg:SetVertexColor(a[1], a[2], a[3]) end
			bg:SetAlpha(hover and 1 or 0.92)
			edge:SetAlpha(0)
		else
			bg:SetVertexColor(1, 1, 1, hover and 0.08 or 0.03)
			edge:SetVertexColor(hover and a[1] or C.edge[1], hover and a[2] or C.edge[2], hover and a[3] or C.edge[3], hover and 0.6 or 0.22)
		end
	end
	b.Refresh = paint
	b:SetScript("OnShow", paint)
	b:SetScript("OnEnter", function() hover = true; paint(); Tip(b, tip) end)
	b:SetScript("OnLeave", function() hover = false; paint(); Untip() end)
	b:SetScript("OnClick", onClick)
	paint()
	return b
end

-- text box
function K:Input(parent, width, placeholder)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(width or COL_W, 32)
	e:SetAutoFocus(false)
	if not e:SetFont(K.FONT.body, 13, "") then e:SetFont(FALLBACK, 12, "") end
	e:SetTextColor(C.text[1], C.text[2], C.text[3])
	e:SetTextInsets(12, 12, 0, 0)
	local bg = self:Round(e, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.75)
	bg:SetAllPoints()
	local edge = self:Round(e, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.2)
	edge:SetAllPoints()
	if placeholder then
		local ph = self:Text(e, "body", 13, C.dim)
		ph:SetPoint("LEFT", 12, 0)
		ph:SetText(placeholder)
		e.placeholder = ph
		e:HookScript("OnTextChanged", function(s) ph:SetShown(s:GetText() == "") end)
	end
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:HookScript("OnEditFocusGained", function()
		local a = K:Accent()
		edge:SetVertexColor(a[1], a[2], a[3], 0.7)
	end)
	e:HookScript("OnEditFocusLost", function() edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.2) end)
	return e
end

-- a labelled text box that saves on Enter / focus loss
function K:TextField(parent, label, get, set, onChange, tip)
	get, set, onChange, tip = Shift(get, set, onChange, tip)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(COL_W, 52)
	local t = self:Text(f, "body", 12, C.muted)
	t:SetPoint("TOPLEFT")
	t:SetText(label)
	f.label = t
	local e = self:Input(f, COL_W)
	e:SetPoint("BOTTOMLEFT")
	e:SetPoint("BOTTOMRIGHT")
	local function save()
		local v = e:GetText()
		if v ~= (get() or "") then set(v); if onChange then onChange(v) end end
	end
	e:SetScript("OnEnterPressed", function(s) save(); s:ClearFocus() end)
	e:SetScript("OnEditFocusLost", save)
	e:SetScript("OnEnter", function() Tip(e, tip) end)
	e:SetScript("OnLeave", Untip)
	f.edit = e
	f.Refresh = function() if not e:HasFocus() then e:SetText(get() or "") end end
	self:Index(f, label)
	return f
end

-- read-only text inside a card (wraps across the card)
function K:Note(parent, text, width)
	local f = CreateFrame("Frame", nil, parent)
	f:SetWidth(width or FULL_W)
	local t = self:Text(f, "body", 12, C.dim)
	t:SetPoint("TOPLEFT")
	t:SetWidth(width or FULL_W)
	t:SetSpacing(3)
	t:SetText(text)
	f.text = t
	f:SetHeight(max(14, t:GetStringHeight()))
	f.full = true
	f.SetText = function(_, s) t:SetText(s); f:SetHeight(max(14, t:GetStringHeight())) end
	return f
end

---------------------------------------------------------------------------
-- Pages: a title, then cards of controls
---------------------------------------------------------------------------
local Page = {}
Page.__index = Page
K.PageMeta = Page

local function NewCard(pg, title)
	local card = CreateFrame("Frame", nil, pg.frame)
	card:SetWidth(CARD_W)
	card:SetPoint("TOPLEFT", pg.frame, "TOPLEFT", PADX, pg.y)
	local bg = K:Round(card, "BACKGROUND", "Fill12", 1, 1, 1, 1)
	bg:SetAllPoints()
	Gradient(bg, { 0.086, 0.161, 0.353, 0.40 }, { 0.043, 0.086, 0.212, 0.32 })
	if not (bg.SetGradient and CreateColor) then bg:SetVertexColor(0.07, 0.13, 0.29, 0.36) end
	local edge = K:Round(card, "BORDER", "Edge12", C.edge[1], C.edge[2], C.edge[3], 0.14)
	edge:SetAllPoints()
	card.cy = -CARD_PAD
	if title and title ~= "" then
		local h = K:Text(card, "head", 13, C.gold)
		h:SetPoint("TOPLEFT", CARD_PAD, -CARD_PAD + 1)
		h:SetText(title:upper())
		local rule = card:CreateTexture(nil, "ARTWORK")
		rule:SetTexture(M .. "Fade.tga")
		rule:SetHeight(1)
		rule:SetPoint("LEFT", h, "RIGHT", 10, 0)
		rule:SetWidth(max(10, FULL_W - (h:GetStringWidth() or 60) - 10))
		rule:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.45)
		card.title, card.rule = h, rule
		card.cy = -CARD_PAD - 30
	end
	card.col, card.rowH = 0, 0
	pg.card = card
	pg.cards[#pg.cards + 1] = card
	return card
end

local function EndRow(card)
	if card.col > 0 then
		-- center shorter controls against the tallest one in the row
		for _, c in ipairs(card.row or {}) do
			local h = c[1]:GetHeight() or 0
			if h < card.rowH - 2 then
				c[1]:ClearAllPoints()
				c[1]:SetPoint("TOPLEFT", card, "TOPLEFT", c[2], card.cy - floor((card.rowH - h) / 2 + 0.5))
			end
		end
		card.cy = card.cy - card.rowH - 14
		card.col, card.rowH = 0, 0
	end
	card.row = {}
end

local function CloseCard(pg)
	local card = pg.card
	if not card then return end
	EndRow(card)
	local h = -card.cy - 14 + CARD_PAD
	card:SetHeight(max(h, 40))
	pg.y = pg.y - card:GetHeight() - 14
	pg.card = nil
end

function Page:Header(text)
	CloseCard(self)
	NewCard(self, text)
end

function Page:NewRow()
	if self.card then EndRow(self.card) end
end

function Page:Add(ctrl)
	local card = self.card or NewCard(self, nil)
	ctrl:SetParent(card)
	ctrl:ClearAllPoints()
	local full = ctrl.full or (ctrl:GetWidth() > COL_W + 1)
	if full then EndRow(card) end
	if ctrl.full and ctrl:GetWidth() < FULL_W - 1 and not ctrl.keepWidth then ctrl:SetWidth(FULL_W) end
	local x = CARD_PAD + (full and 0 or card.col * (COL_W + COL_GAP))
	ctrl:SetPoint("TOPLEFT", card, "TOPLEFT", x, card.cy)
	card.rowH = max(card.rowH, ctrl:GetHeight())
	card.row = card.row or {}
	card.row[#card.row + 1] = { ctrl, x }
	self.controls[#self.controls + 1] = ctrl
	if full then
		card.col = 2
		EndRow(card)
	else
		card.col = card.col + 1
		if card.col >= 2 then EndRow(card) end
	end
	return ctrl
end

function Page:Note(text)
	self:Add(K:Note(self.frame, text))
end

-- room for a custom block: returns a frame of the given height to draw into
function Page:Block(height, width)
	local f = CreateFrame("Frame", nil, self.frame)
	f:SetSize(width or FULL_W, height)
	f.full = true
	f.keepWidth = width and true or nil
	return self:Add(f)
end

function Page:Finish()
	self.finished = true
	CloseCard(self)
	self.frame:SetHeight(-self.y + 24)
end

function Page:Refresh()
	for _, card in ipairs(self.cards) do
		if card.rule then card.rule:SetWidth(max(10, FULL_W - (card.title:GetStringWidth() or 60) - 10)) end
	end
	for _, c in ipairs(self.controls) do
		if c.Refresh then c.Refresh() end
	end
	if self.onRefresh then self.onRefresh(self) end
end

-- builders that used the old two-column API call this with (title, subtitle)
function K:NewPage(title, subtitle)
	local pg = setmetatable({ controls = {}, cards = {}, index = {} }, Page)
	local parent = self.child or UIParent
	pg.frame = CreateFrame("Frame", nil, parent)
	pg.frame:SetPoint("TOPLEFT")
	pg.frame:SetWidth(WIN_W - SIDE_W)
	pg.frame:Hide()
	pg.title, pg.subtitle = title, subtitle
	local m = self.buildingModule
	local eyebrow = self:Text(pg.frame, "med", 11, m and m.accent or C.blue)
	eyebrow:SetPoint("TOPLEFT", PADX, -22)
	eyebrow:SetText(((m and m.title) or "Optix"):upper())
	pg.eyebrow = eyebrow
	local h = self:Text(pg.frame, "head", 26, C.text)
	h:SetPoint("TOPLEFT", eyebrow, "BOTTOMLEFT", 0, -6)
	h:SetText(title or "")
	pg.heading = h
	pg.y = -72
	if subtitle and subtitle ~= "" then
		local s = self:Text(pg.frame, "body", 13, C.muted)
		s:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8)
		s:SetWidth(CARD_W)
		s:SetSpacing(2)
		s:SetText(subtitle)
		pg.y = -72 - 8 - max(16, s:GetStringHeight())
		pg.sub = s
	end
	pg.y = pg.y - 18
	if self.buildingDef and self.buildingDef.variants then
		pg.pillsY = pg.y + 4
		pg.y = pg.y - 40
	end
	self.building = pg
	return pg
end

---------------------------------------------------------------------------
-- Registering addons
---------------------------------------------------------------------------
function K:Register(key, spec)
	spec.key = key
	spec.order = spec.order or 50
	spec.accent = spec.accent or C.blue
	spec.built = spec.built or {}
	self.modules[key] = spec
	if self.win then self:BuildNav() end
	return spec
end

function K:Sorted()
	local list = {}
	for _, m in pairs(self.modules) do list[#list + 1] = m end
	table.sort(list, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return a.title < b.title
	end)
	return list
end

local function FindPage(m, key)
	for _, p in ipairs(m.pages) do
		if p.key == key then return p, nil end
		if p.variants then
			for _, v in ipairs(p.variants) do
				if v.key == key then return p, v end
			end
		end
	end
end

-- build (once) the frame for one page or variant
function K:Build(m, def, variant)
	local id = variant and variant.key or def.key
	local pg = m.built[id]
	if pg then return pg end
	self:Create()
	self.buildingModule, self.buildingDef = m, def
	local fn = (variant and (variant.build or def.build)) or def.build
	local ok, res = pcall(fn, self, variant and variant.key or def.key, def, variant)
	self.buildingModule, self.buildingDef = nil, nil
	if not ok then
		geterrorhandler()(res)
		res = self:NewPage(def.label, "This page couldn't be built: " .. tostring(res))
		res:Finish()
	end
	pg = res or self.building
	if not pg.finished then pg:Finish() end
	pg.module, pg.def, pg.variant = m, def, variant
	if def.variants then self:AddVariantPills(pg, m, def) end
	m.built[id] = pg
	self.building = nil
	return pg
end

-- a row of pills under the page title that switches between related pages
function K:AddVariantPills(pg, m, def)
	local row = CreateFrame("Frame", nil, pg.frame)
	row:SetHeight(28)
	row:SetPoint("TOPLEFT", pg.frame, "TOPLEFT", PADX, pg.pillsY or -40)
	local bg = self:Round(row, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85)
	bg:SetAllPoints()
	local edge = self:Round(row, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.16)
	edge:SetAllPoints()
	local x = 2
	for _, v in ipairs(def.variants) do
		local b = CreateFrame("Button", nil, row)
		b:SetHeight(24)
		local sel = self:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 1)
		sel:SetAllPoints()
		local t = self:Text(b, "med", 12, C.muted)
		t:SetPoint("CENTER")
		t:SetText(v.short or v.label)
		local w = max(30, floor(t:GetStringWidth() + 22.5))
		b:SetWidth(w)
		b:SetPoint("LEFT", row, "LEFT", x, 0)
		x = x + w
		local on = pg.variant and pg.variant.key == v.key
		local a = m.accent
		sel:SetVertexColor(a[1], a[2], a[3], on and 0.32 or 0)
		if on then t:SetTextColor(C.text[1], C.text[2], C.text[3]) end
		b:SetScript("OnClick", function() K:Open(m.key, v.key) end)
		b:SetScript("OnEnter", function() if not on then t:SetTextColor(1, 1, 1) end end)
		b:SetScript("OnLeave", function() if not on then t:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end end)
	end
	row:SetWidth(x + 2)
	if pg.heading then pg.heading:SetText(pg.variant and pg.variant.label or def.label) end
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
function K:Create()
	if self.win then return end
	local w = CreateFrame("Frame", "OptixKitWindow", UIParent)
	w:SetSize(WIN_W, WIN_H)
	w:SetPoint("CENTER", 0, 20)
	w:SetFrameStrata("DIALOG")
	w:SetToplevel(true)
	w:EnableMouse(true)
	w:SetMovable(true)
	w:SetClampedToScreen(true)
	w:Hide()
	self:EscapeClose(w)
	self.win = w

	-- sky
	local shadow = w:CreateTexture(nil, "BACKGROUND", nil, -8)
	shadow:SetTexture(M .. "Glow.tga")
	shadow:SetVertexColor(0, 0, 0, 0.7)
	shadow:SetPoint("TOPLEFT", -60, 50)
	shadow:SetPoint("BOTTOMRIGHT", 60, -70)
	local base = self:Round(w, "BACKGROUND", "Fill16", 0.024, 0.039, 0.094, 0.98)
	base:SetAllPoints()
	local sky = self:Round(w, "BACKGROUND", "Fill16", 1, 1, 1, 1, 1)
	sky:SetAllPoints()
	Gradient(sky, { 0.043, 0.086, 0.212, 0.95 }, { 0.024, 0.039, 0.094, 0.0 })
	if not (sky.SetGradient and CreateColor) then sky:Hide() end
	local stars = w:CreateTexture(nil, "BACKGROUND", nil, 2)
	stars:SetTexture(M .. "Stars.tga", "REPEAT", "REPEAT")
	stars:SetPoint("TOPLEFT", 8, -8)
	stars:SetPoint("BOTTOMRIGHT", -8, 8)
	stars:SetTexCoord(0, (WIN_W - 16) / 256, 0, (WIN_H - 16) / 256)
	stars:SetVertexColor(0.85, 0.92, 1, 0.22)
	self.moonGlow = w:CreateTexture(nil, "BACKGROUND", nil, 3)
	self.moonGlow:SetTexture(M .. "Glow.tga")
	self.moonGlow:SetSize(420, 200)
	self.moonGlow:SetPoint("CENTER", w, "TOPRIGHT", -90, -10)
	local edge = self:Round(w, "BORDER", "Edge16", C.edge[1], C.edge[2], C.edge[3], 0.24)
	edge:SetAllPoints()
	self.winEdge = edge

	-- header
	local head = CreateFrame("Frame", nil, w)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(HEAD_H)
	head:EnableMouse(true)
	head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function() w:StartMoving() end)
	head:SetScript("OnDragStop", function() w:StopMovingOrSizing() end)
	local badge = CreateFrame("Frame", nil, head)
	badge:SetSize(40, 40)
	badge:SetPoint("LEFT", 22, 0)
	local bglow = badge:CreateTexture(nil, "BACKGROUND", nil, -2)
	bglow:SetTexture(M .. "Glow.tga")
	bglow:SetPoint("TOPLEFT", -18, 18)
	bglow:SetPoint("BOTTOMRIGHT", 18, -18)
	local bbg = self:Round(badge, "BACKGROUND", "Fill12", 1, 1, 1, 1)
	bbg:SetAllPoints()
	Gradient(bbg, { 0.020, 0.031, 0.086 }, { 0.086, 0.161, 0.353 })
	if not (bbg.SetGradient and CreateColor) then bbg:SetVertexColor(0.05, 0.09, 0.2) end
	local bedge = self:Round(badge, "BORDER", "Edge12", 1, 1, 1, 0.3)
	bedge:SetAllPoints()
	local mglow = badge:CreateTexture(nil, "ARTWORK")
	mglow:SetTexture(M .. "Glow.tga")
	mglow:SetSize(34, 34)
	mglow:SetPoint("CENTER")
	local moon = badge:CreateTexture(nil, "OVERLAY")
	moon:SetTexture(M .. "Circle.tga")
	moon:SetSize(17, 17)
	moon:SetPoint("CENTER")
	moon:SetVertexColor(0.93, 0.97, 1)
	self.badge = { glow = bglow, edge = bedge, mglow = mglow }
	local eyebrow = self:Text(head, "med", 11, C.blue)
	eyebrow:SetPoint("BOTTOMLEFT", badge, "RIGHT", 14, 3)
	self.eyebrow = eyebrow
	local title = self:Text(head, "head", 22, C.text)
	title:SetPoint("TOPLEFT", badge, "RIGHT", 14, -1)
	title:SetText("Settings")

	local close = CreateFrame("Button", nil, head)
	close:SetSize(32, 32)
	close:SetPoint("RIGHT", -20, 0)
	local cbg = self:Round(close, "BACKGROUND", "Fill8", 1, 1, 1, 0.03)
	cbg:SetAllPoints()
	local cedge = self:Round(close, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.16)
	cedge:SetAllPoints()
	local x = self:Icon(close, "Close.tga", 14, C.muted)
	x:SetPoint("CENTER")
	close:SetScript("OnEnter", function() x:SetVertexColor(1, 0.55, 0.5); cbg:SetAlpha(2) end)
	close:SetScript("OnLeave", function() x:SetVertexColor(C.muted[1], C.muted[2], C.muted[3]) end)
	close:SetScript("OnClick", function() w:Hide() end)
	local ver = self:Text(head, "body", 12, C.dim)
	ver:SetPoint("RIGHT", close, "LEFT", -12, 0)
	ver:SetJustifyH("RIGHT")
	self.verText = ver

	-- search
	local search = self:Input(head, 240, "Search settings")
	search:SetHeight(34)
	search:SetPoint("RIGHT", ver, "LEFT", -14, 0)
	search:SetTextInsets(32, 10, 0, 0)
	if search.placeholder then
		search.placeholder:ClearAllPoints()
		search.placeholder:SetPoint("LEFT", 32, 0)
	end
	local si = self:Icon(search, "Search.tga", 14, C.dim, "OVERLAY")
	si:SetPoint("LEFT", 11, 0)
	search:HookScript("OnTextChanged", function(s, user) if user then K:Search(s:GetText()) end end)
	search:SetScript("OnEnterPressed", function(s)
		local r = K.results and K.results[1]
		s:ClearFocus()
		if r then K:Jump(r) end
	end)
	search:HookScript("OnEscapePressed", function(s) s:SetText(""); K:Search("") end)
	self.searchBox = search

	local hline = self:Solid(w, "ARTWORK", C.edge[1], C.edge[2], C.edge[3], 0.12)
	hline:SetHeight(1)
	hline:SetPoint("TOPLEFT", 1, -HEAD_H)
	hline:SetPoint("TOPRIGHT", -1, -HEAD_H)

	-- sidebar (scrolls when a long addon is open)
	local side = CreateFrame("ScrollFrame", nil, w)
	side:SetPoint("TOPLEFT", 1, -HEAD_H - 1)
	side:SetPoint("BOTTOMLEFT", 1, 1)
	side:SetWidth(SIDE_W - 1)
	local sbg = self:Solid(w, "BACKGROUND", 0.012, 0.024, 0.063, 0.55, 4)
	sbg:SetPoint("TOPLEFT", side, "TOPLEFT")
	sbg:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT")
	local sline = self:Solid(w, "ARTWORK", C.edge[1], C.edge[2], C.edge[3], 0.10)
	sline:SetWidth(1)
	sline:SetPoint("TOPLEFT", side, "TOPRIGHT")
	sline:SetPoint("BOTTOMLEFT", side, "BOTTOMRIGHT")
	local nav = CreateFrame("Frame", nil, side)
	nav:SetSize(SIDE_W - 1, 10)
	side:SetScrollChild(nav)
	side:EnableMouseWheel(true)
	side:SetScript("OnMouseWheel", function(s, d)
		s:SetVerticalScroll(max(0, min(s:GetVerticalScrollRange(), s:GetVerticalScroll() - d * 40)))
	end)
	self.side, self.nav, self.navButtons = side, nav, {}

	-- content
	local sf = CreateFrame("ScrollFrame", nil, w)
	sf:SetPoint("TOPLEFT", SIDE_W, -HEAD_H - 1)
	sf:SetPoint("BOTTOMRIGHT", -2, 2)
	local child = CreateFrame("Frame", nil, sf)
	child:SetSize(WIN_W - SIDE_W, 10)
	sf:SetScrollChild(child)
	self.sf, self.child = sf, child
	local track = self:Round(w, "ARTWORK", "Pill", 1, 1, 1, 0.05)
	track:SetPoint("TOPRIGHT", -8, -HEAD_H - 14)
	track:SetPoint("BOTTOMRIGHT", -8, 14)
	track:SetWidth(4)
	local thumb = self:Round(w, "OVERLAY", "Pill", 1, 1, 1, 0.6)
	thumb:SetWidth(4)
	self.track, self.thumb = track, thumb
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(s, d)
		s:SetVerticalScroll(max(0, min(s:GetVerticalScrollRange(), s:GetVerticalScroll() - d * 60)))
		K:UpdateScrollbar()
	end)

	-- page header buttons (each addon's actions, e.g. Unlock / Test mode)
	self.actions = {}

	-- search results
	local res = CreateFrame("Frame", nil, w)
	res:SetFrameStrata("FULLSCREEN_DIALOG")
	res:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -4)
	res:SetWidth(340)
	local rbg = self:Round(res, "BACKGROUND", "Fill8", 0.035, 0.055, 0.13, 0.98)
	rbg:SetAllPoints()
	res.edge = self:Round(res, "BORDER", "Edge8", 1, 1, 1, 0.4)
	res.edge:SetAllPoints()
	res.rows = {}
	for i = 1, 9 do
		local r = CreateFrame("Button", nil, res)
		r:SetHeight(38)
		r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 38)
		r:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * 38)
		local hl = self:Round(r, "HIGHLIGHT", "Fill8", 1, 1, 1, 0.08)
		hl:SetAllPoints()
		r.top = self:Text(r, "body", 13, C.text)
		r.top:SetPoint("TOPLEFT", 10, -5)
		r.top:SetPoint("RIGHT", -8, 0)
		r.top:SetWordWrap(false)
		r.sub = self:Text(r, "body", 11, C.dim)
		r.sub:SetPoint("TOPLEFT", r.top, "BOTTOMLEFT", 0, -2)
		r:SetScript("OnClick", function(s) K:Jump(s.hit) end)
		res.rows[i] = r
	end
	res.none = self:Text(res, "body", 12, C.dim)
	res.none:SetPoint("TOPLEFT", 14, -12)
	res.none:SetText("Nothing matches.")
	res:Hide()
	self.resultsFrame = res

	w:SetScript("OnHide", function()
		K:ClosePopup()
		res:Hide()
		if K.onHide then K.onHide() end
		local m = K.active and K.modules[K.active]
		if m and m.onHide then pcall(m.onHide) end
	end)
	self:BuildNav()
end

-- sidebar: each addon, with its sections folded open when it is the active one
function K:BuildNav()
	if not self.nav then return end
	for _, b in ipairs(self.navButtons) do b:Hide() end
	for _, b in ipairs(self.launchers or {}) do b:Hide() end
	self.nl = 0
	local i, y = 0, -14
	local function Btn()
		i = i + 1
		local b = self.navButtons[i]
		if not b then
			b = CreateFrame("Button", nil, self.nav)
			b.sel = self:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 1)
			b.sel:SetAllPoints()
			b.edge = self:Round(b, "BORDER", "Edge8", 1, 1, 1, 0.35)
			b.edge:SetAllPoints()
			b.hl = self:Round(b, "HIGHLIGHT", "Fill8", 1, 1, 1, 0.05)
			b.hl:SetAllPoints()
			b.dot = b:CreateTexture(nil, "ARTWORK")
			b.dot:SetTexture(M .. "Circle.tga")
			b.dot:SetSize(8, 8)
			b.text = self:Text(b, "med", 13, C.muted)
			b.chev = self:Icon(b, "ChevronRight.tga", 12, C.faint)
			b.chev:SetPoint("RIGHT", -10, 0)
			self.navButtons[i] = b
		end
		b:Show()
		return b
	end
	for _, m in ipairs(self:Sorted()) do
		local open = m.key == self.active
		local b = Btn()
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 10, y)
		b:SetSize(SIDE_W - 21, 34)
		b.sel:SetVertexColor(1, 1, 1, 0)
		b.edge:SetAlpha(0)
		b.dot:Show()
		b.dot:ClearAllPoints()
		b.dot:SetPoint("LEFT", 12, 0)
		b.dot:SetVertexColor(m.accent[1], m.accent[2], m.accent[3], open and 1 or 0.75)
		b.text:ClearAllPoints()
		b.text:SetPoint("LEFT", 30, 0)
		SetFont(b.text, open and "semi" or "med", 13)
		local c = open and C.text or C.muted
		b.text:SetTextColor(c[1], c[2], c[3])
		b.text:SetText(m.title)
		b.chev:Show()
		b.chev:SetTexture(M .. (open and "Chevron.tga" or "ChevronRight.tga"))
		local ca = open and m.accent or C.faint
		b.chev:SetVertexColor(ca[1], ca[2], ca[3])
		b:SetScript("OnClick", function()
			if K.active == m.key then K.collapsed = not K.collapsed; K:BuildNav()
			else K:Open(m.key) end
		end)
		y = y - 36
		if open and not self.collapsed then
			local x0 = 28
			local first = y
			for _, p in ipairs(m.pages) do
				local sb = Btn()
				sb:ClearAllPoints()
				sb:SetPoint("TOPLEFT", x0, y)
				sb:SetSize(SIDE_W - x0 - 11, 28)
				local on = self.current and (self.current.def == p)
				local a = m.accent
				sb.sel:SetVertexColor(a[1], a[2], a[3], on and 0.2 or 0)
				sb.edge:SetVertexColor(a[1], a[2], a[3], on and 0.4 or 0)
				sb.edge:SetAlpha(on and 1 or 0)
				sb.dot:Hide()
				sb.chev:Hide()
				sb.text:ClearAllPoints()
				sb.text:SetPoint("LEFT", 12, 0)
				SetFont(sb.text, on and "med" or "body", 13)
				local tc = on and C.text or C.muted
				sb.text:SetTextColor(tc[1], tc[2], tc[3])
				sb.text:SetText(p.label)
				sb:SetScript("OnClick", function()
					local key = p.key
					if p.variants then
						key = (p.lastVariant) or p.variants[1].key
					end
					K:Open(m.key, key)
				end)
				y = y - 29
			end
			-- a button for the addon's own window, if it has one
			for _, act in ipairs(m.actions or {}) do
				if act.open then
					self.launchers = self.launchers or {}
					self.nl = (self.nl or 0) + 1
					local lb = self.launchers[self.nl]
					if not lb then
						lb = CreateFrame("Button", nil, self.nav)
						lb.bg = self:Round(lb, "BACKGROUND", "Fill8", 1, 1, 1, 1)
						lb.bg:SetAllPoints()
						lb.edge = self:Round(lb, "BORDER", "Edge8", 1, 1, 1, 1)
						lb.edge:SetAllPoints()
						lb.hl = self:Round(lb, "HIGHLIGHT", "Fill8", 1, 1, 1, 0.08)
						lb.hl:SetAllPoints()
						lb.text = self:Text(lb, "semi", 12, C.text)
						lb.text:SetPoint("LEFT", 12, 0)
						lb.arrow = self:Icon(lb, "ChevronRight.tga", 11, C.text)
						lb.arrow:SetPoint("RIGHT", -10, 0)
						self.launchers[self.nl] = lb
					end
					local a = m.accent
					lb.bg:SetVertexColor(a[1], a[2], a[3], 0.22)
					lb.edge:SetVertexColor(a[1], a[2], a[3], 0.6)
					lb.arrow:SetVertexColor(a[1], a[2], a[3])
					lb.text:SetText(type(act.text) == "function" and act.text() or act.text)
					lb:ClearAllPoints()
					lb:SetPoint("TOPLEFT", x0, y - 4)
					lb:SetSize(SIDE_W - x0 - 11, 30)
					lb:SetScript("OnClick", function() act.onClick() end)
					lb:Show()
					y = y - 38
				end
			end
			-- thin guide line beside the open section list
			if not self.guide then
				self.guide = self:Solid(self.nav, "ARTWORK", C.edge[1], C.edge[2], C.edge[3], 0.12)
				self.guide:SetWidth(1)
			end
			self.guide:ClearAllPoints()
			self.guide:SetPoint("TOPLEFT", self.nav, "TOPLEFT", 20, first)
			self.guide:SetPoint("BOTTOMLEFT", self.nav, "TOPLEFT", 20, y + 1)
			self.guide:Show()
			y = y - 8
		end
	end
	if self.guide and (not self.active or self.collapsed) then self.guide:Hide() end
	-- report a bug, under the addons
	if not self.bugLink then
		local b = CreateFrame("Button", nil, self.nav)
		b:SetSize(SIDE_W - 21, 28)
		b.text = self:Text(b, "body", 12, C.dim)
		b.text:SetPoint("LEFT", 12, 0)
		b.text:SetText("Report a bug")
		b:SetScript("OnEnter", function() b.text:SetTextColor(C.text[1], C.text[2], C.text[3]) end)
		b:SetScript("OnLeave", function() b.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end)
		b:SetScript("OnClick", function() K:BugReport() end)
		self.bugLink = b
	end
	y = y - 10
	self.bugLink:ClearAllPoints()
	self.bugLink:SetPoint("TOPLEFT", 10, y)
	y = y - 30
	self.nav:SetHeight(-y + 14)
end

function K:Paint(m)
	local a = m.accent
	self.eyebrow:SetText(m.title == "Optix" and "OPTIX" or ("OPTIX  ·  " .. m.title:upper()))
	self.eyebrow:SetTextColor(a[1], a[2], a[3])
	self.verText:SetText(m.version and ("v" .. m.version) or "")
	self.moonGlow:SetVertexColor(a[1], a[2], a[3], 0.2)
	self.winEdge:SetVertexColor(a[1] * 0.5 + 0.3, a[2] * 0.5 + 0.4, a[3] * 0.5 + 0.5, 0.24)
	self.badge.glow:SetVertexColor(a[1], a[2], a[3], 0.35)
	self.badge.edge:SetVertexColor(a[1], a[2], a[3], 0.35)
	self.badge.mglow:SetVertexColor(a[1], a[2], a[3], 0.9)
	self.resultsFrame.edge:SetVertexColor(a[1], a[2], a[3], 0.45)
	self.thumb:SetVertexColor(a[1], a[2], a[3], 0.6)
end

-- page-header buttons: an addon's actions. One marked open = true opens the
-- addon's own window, so it's drawn bold in the accent with an arrow.
local function ActionButton(self, primary)
	local b = self:Button(self.child, "", nil, 120, primary)
	b:SetHeight(primary and 34 or 30)
	if primary then
		b.arrow = self:Icon(b, "ChevronRight.tga", 12, { 0.02, 0.06, 0.12 }, "OVERLAY")
		b.arrow:SetPoint("RIGHT", -10, 0)
		b.text:ClearAllPoints()
		b.text:SetPoint("CENTER", -6, 0)
	end
	b:SetScript("OnClick", function(s) if s.act then s.act.onClick() end K:LayoutActions(s.m, s.pg) end)
	b:HookScript("OnEnter", function(s) if s.act then Tip(s, s.act.tip) end end)
	b:HookScript("OnLeave", Untip)
	return b
end

function K:LayoutActions(m, pg)
	self.pactions = self.pactions or {}
	for _, b in ipairs(self.actions) do b:Hide() end
	for _, b in ipairs(self.pactions) do b:Hide() end
	if not m.actions then return end
	local prev
	local ns, np = 0, 0
	for i = #m.actions, 1, -1 do
		local act = m.actions[i]
		local b
		if act.open then
			np = np + 1
			b = self.pactions[np] or ActionButton(self, true)
			self.pactions[np] = b
		else
			ns = ns + 1
			b = self.actions[ns] or ActionButton(self, false)
			self.actions[ns] = b
		end
		b.act, b.m, b.pg = act, m, pg
		b:SetParent(pg.frame)
		local txt = type(act.text) == "function" and act.text() or act.text
		b.text:SetText(txt)
		b:SetWidth(max(96, floor(b.text:GetStringWidth() + (act.open and 46.5 or 28.5))))
		b:ClearAllPoints()
		if prev then b:SetPoint("RIGHT", prev, "LEFT", -8, 0)
		else b:SetPoint("TOPRIGHT", pg.frame, "TOPRIGHT", -PADX, act.open and -38 or -40) end
		b:Show()
		b.Refresh()
		prev = b
	end
end

function K:Open(key, pageKey)
	local m = self.modules[key]
	if not m then
		-- not registered: open the first addon instead
		local list = self:Sorted()
		m = list[1]
		if not m then return end
		pageKey = nil
	end
	if m.canOpen and not m.canOpen() then return end
	self:Create()
	if m.onOpen then pcall(m.onOpen) end
	local def, variant
	if pageKey then def, variant = FindPage(m, pageKey) end
	if not def then
		local last = m.lastPage and FindPage(m, m.lastPage)
		def = last or m.pages[1]
		if def and def.variants then
			local _, v = FindPage(m, m.lastPage or "")
			variant = v or def.variants[1]
		end
	end
	if not def then return end
	if def.variants and not variant then variant = def.variants[1] end
	if self.active ~= m.key then
		self.collapsed = false
		local old = self.active and self.modules[self.active]
		if old and old.onHide and self.win:IsShown() then pcall(old.onHide) end
	end
	self.active = m.key
	local pg = self:Build(m, def, variant)
	if self.current and self.current ~= pg then self.current.frame:Hide() end
	self.current = pg
	m.lastPage = variant and variant.key or def.key
	if variant then def.lastVariant = variant.key end
	self:Paint(m)
	pg:Refresh()
	pg.frame:Show()
	self:LayoutActions(m, pg)
	if m.onPage then pcall(m.onPage, pg) end
	self.child:SetHeight(pg.frame:GetHeight())
	self.sf:SetVerticalScroll(0)
	if self.sf.UpdateScrollChildRect then self.sf:UpdateScrollChildRect() end
	self:BuildNav()
	self.win:Show()
	self.win:Raise()
	C_Timer.After(0, function() K:UpdateScrollbar() end)
	if not self.retexted then          -- the first time only: fonts may have loaded late
		self.retexted = true
		C_Timer.After(0.1, function()
			K:Retext(K.win)
			if K.current then K.current:Refresh() end
			K:BuildNav()
			K:UpdateScrollbar()
		end)
	end
	return pg
end

-- re-set every text in a frame (a font that finished loading late then draws)
function K:Retext(frame)
	if not frame then return end
	for _, r in ipairs({ frame:GetRegions() }) do
		if r.GetObjectType and r:GetObjectType() == "FontString" then
			local t = r:GetText()
			if t and t ~= "" then r:SetText(""); r:SetText(t) end
		end
	end
	for _, c in ipairs({ frame:GetChildren() }) do self:Retext(c) end
end

function K:Toggle(key, pageKey)
	if self.win and self.win:IsShown() and (not key or key == self.active) then
		self.win:Hide()
	else
		self:Open(key or self.active or (self:Sorted()[1] or {}).key, pageKey)
	end
end

function K:IsShown(key)
	return self.win and self.win:IsShown() and (not key or self.active == key) or false
end

-- throw away built pages (all of an addon's, or one) so they're drawn fresh;
-- the page on screen is rebuilt straight away
function K:Rebuild(key, pageKey)
	local m = self.modules[key]
	if not m then return end
	local cur = self.current
	for id, pg in pairs(m.built) do
		if not pageKey or id == pageKey then
			pg.frame:Hide()
			m.built[id] = nil
		end
	end
	self.allBuilt = nil
	if cur and cur.module == m and not m.built[(cur.variant and cur.variant.key) or cur.def.key] then
		local scroll = self.sf:GetVerticalScroll()
		self.current = nil
		self:Open(key, (cur.variant and cur.variant.key) or cur.def.key)
		self.sf:SetVerticalScroll(max(0, min(self.sf:GetVerticalScrollRange(), scroll)))
		self:UpdateScrollbar()
	end
end

-- re-read every built page of one addon (after a profile change, etc.)
function K:Refresh(key)
	for k, m in pairs(self.modules) do
		if not key or k == key then
			for _, pg in pairs(m.built) do pg:Refresh() end
		end
	end
	if self.current and self.actions then self:LayoutActions(self.current.module, self.current) end
end

function K:UpdateScrollbar()
	local sf = self.sf
	local range = sf:GetVerticalScrollRange() or 0
	local th = self.track:GetHeight() or 0
	if range <= 0 or th <= 0 then
		self.thumb:Hide()
		self.track:Hide()
		return
	end
	self.track:Show()
	local view = sf:GetHeight()
	local h = max(30, th * view / (view + range))
	local pos = (th - h) * (sf:GetVerticalScroll() / range)
	self.thumb:SetHeight(h)
	self.thumb:ClearAllPoints()
	self.thumb:SetPoint("TOPRIGHT", self.track, "TOPRIGHT", 0, -pos)
	self.thumb:Show()
end

---------------------------------------------------------------------------
-- Search: every setting in every addon
---------------------------------------------------------------------------
function K:BuildAll()
	if self.allBuilt then return end
	for _, m in ipairs(self:Sorted()) do
		for _, def in ipairs(m.pages) do
			if def.variants then
				for _, v in ipairs(def.variants) do self:Build(m, def, v) end
			else
				self:Build(m, def)
			end
		end
	end
	if self.current then self.current.frame:Show() end
	self.allBuilt = true
end

function K:Search(text)
	local res = self.resultsFrame
	text = strtrim((text or ""):lower())
	if text == "" then res:Hide(); return end
	self:BuildAll()
	local hits = {}
	for _, m in ipairs(self:Sorted()) do
		for _, pg in pairs(m.built) do
			for _, e in ipairs(pg.index) do
				local l = e.label:lower()
				local at = l:find(text, 1, true)
				if at or (e.extra and e.extra:lower():find(text, 1, true)) then
					hits[#hits + 1] = { e = e, m = m, pg = pg, score = (at == 1 and 0 or at and 1 or 2) }
				end
			end
		end
	end
	table.sort(hits, function(a, b)
		if a.score ~= b.score then return a.score < b.score end
		if a.m.order ~= b.m.order then return a.m.order < b.m.order end
		return a.e.label < b.e.label
	end)
	self.results = hits
	local n = min(#hits, #res.rows)
	for i, r in ipairs(res.rows) do
		local h = hits[i]
		if h then
			r.hit = h
			r.top:SetText(h.e.label)
			local where = h.pg.variant and h.pg.variant.label or h.pg.def.label
			r.sub:SetText(h.m.title .. "  ›  " .. where)
			r:Show()
		else
			r:Hide()
		end
	end
	res.none:SetShown(n == 0)
	res:SetHeight(n == 0 and 40 or n * 38 + 8)
	res:Show()
end

function K:Jump(hit)
	self.resultsFrame:Hide()
	local key = hit.pg.variant and hit.pg.variant.key or hit.pg.def.key
	self:Open(hit.m.key, key)
	-- scroll to the control and flash it
	local ctrl = hit.e.ctrl
	C_Timer.After(0, function()
		local top = hit.pg.frame:GetTop()
		local ct = ctrl and ctrl:GetTop()
		if top and ct then
			local off = top - ct - 120
			self.sf:SetVerticalScroll(max(0, min(self.sf:GetVerticalScrollRange(), off)))
			self:UpdateScrollbar()
		end
		if ctrl then
			if not ctrl.flash then
				ctrl.flash = self:Round(ctrl, "BACKGROUND", "Fill8", 1, 1, 1, 1)
				ctrl.flash:SetPoint("TOPLEFT", -8, 6)
				ctrl.flash:SetPoint("BOTTOMRIGHT", 8, -6)
			end
			local a = hit.m.accent
			ctrl.flash:SetVertexColor(a[1], a[2], a[3], 0.22)
			ctrl.flash:Show()
			C_Timer.After(1.6, function() ctrl.flash:Hide() end)
		end
	end)
end

---------------------------------------------------------------------------
-- Skins: the same night sky for each addon's own windows
---------------------------------------------------------------------------
-- a styled close button (x)
-- Escape closes the window. (Not through the game's UISpecialFrames list: closing an addon's
-- window from there runs addon code in the middle of the game's own Escape handling, and on
-- WoW Forever the game then refuses to stop your casting and blames the addon.) The window
-- takes the Escape key itself and lets every other key through to the game; in combat the
-- game won't let a window choose which keys it takes, so there Escape is left to the game.
function K:EscapeClose(f)
	if not f or f.optixEscape or not f.SetPropagateKeyboardInput then return end
	f.optixEscape = true
	f:EnableKeyboard(true)
	f:SetPropagateKeyboardInput(true)
	f:HookScript("OnKeyDown", function(s, key)
		if InCombatLockdown() then return end
		if key == "ESCAPE" then
			s:SetPropagateKeyboardInput(false)
			s:Hide()
			C_Timer.After(0, function() if not InCombatLockdown() then s:SetPropagateKeyboardInput(true) end end)
		else
			s:SetPropagateKeyboardInput(true)
		end
	end)
	f:HookScript("OnShow", function(s) if not InCombatLockdown() then s:SetPropagateKeyboardInput(true) end end)
end

function K:CloseButton(parent, size, onClick)
	local b = CreateFrame("Button", nil, parent)
	size = size or 28
	b:SetSize(size, size)
	local bg = self:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 0.03)
	bg:SetAllPoints()
	local edge = self:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.16)
	edge:SetAllPoints()
	local x = self:Icon(b, "Close.tga", floor(size / 2), C.muted)
	x:SetPoint("CENTER")
	b:SetScript("OnEnter", function() x:SetVertexColor(1, 0.55, 0.5) end)
	b:SetScript("OnLeave", function() x:SetVertexColor(C.muted[1], C.muted[2], C.muted[3]) end)
	b:SetScript("OnClick", onClick or function() parent:Hide() end)
	return b
end

-- the sky behind a window: rounded, gradient, stars, a moon glow and an edge.
-- opts: accent, radius (8/12/16), stars (default true), glow (default true)
function K:SkinPanel(f, opts)
	opts = opts or {}
	local a = opts.accent or C.blue
	local r = opts.radius or 12
	local base = self:Round(f, "BACKGROUND", "Fill" .. r, 0.024, 0.039, 0.094, opts.alpha or 0.97, -8)
	base:SetAllPoints()
	local sky = self:Round(f, "BACKGROUND", "Fill" .. r, 1, 1, 1, 1, -7)
	sky:SetAllPoints()
	Gradient(sky, { 0.043, 0.086, 0.212, 0.9 * (opts.alpha or 0.97) }, { 0.024, 0.039, 0.094, 0 })
	if not (sky.SetGradient and CreateColor) then sky:Hide() end
	if opts.stars ~= false then
		local st = f:CreateTexture(nil, "BACKGROUND", nil, -6)
		st:SetTexture(M .. "Stars.tga", "REPEAT", "REPEAT")
		st:SetPoint("TOPLEFT", 6, -6)
		st:SetPoint("BOTTOMRIGHT", -6, 6)
		st:SetVertexColor(0.85, 0.92, 1, 0.2)
		local function tile()
			local w, h = f:GetWidth() or 256, f:GetHeight() or 256
			st:SetTexCoord(0, max(0.1, (w - 12) / 256), 0, max(0.1, (h - 12) / 256))
		end
		tile()
		f:HookScript("OnSizeChanged", tile)
		f:HookScript("OnShow", tile)
		f.skinStars = st
	end
	if opts.glow ~= false then
		local g = f:CreateTexture(nil, "BACKGROUND", nil, -5)
		g:SetTexture(M .. "Glow.tga")
		g:SetSize(opts.glowW or 360, opts.glowH or 160)
		g:SetPoint("CENTER", f, "TOPRIGHT", -80, -6)
		g:SetVertexColor(a[1], a[2], a[3], 0.18)
		f.skinGlow = g
	end
	local edge = self:Round(f, "BORDER", "Edge" .. r, a[1] * 0.5 + 0.3, a[2] * 0.5 + 0.4, a[3] * 0.5 + 0.5, 0.26, -8)
	edge:SetAllPoints()
	f.skinEdge = edge
	return base
end

-- a window: the sky, plus a header with the moon badge, "OPTIX" over a Cinzel
-- title, and a close button. Returns the header frame (height opts.head or 56);
-- it also drags the window when the window is movable.
function K:SkinWindow(f, opts)
	opts = opts or {}
	local a = opts.accent or C.blue
	self:SkinPanel(f, { accent = a, radius = opts.radius or 16, alpha = opts.alpha })
	local H = opts.head or 56
	local head = CreateFrame("Frame", nil, f)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(H)
	head:EnableMouse(true)
	head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function() if f:IsMovable() then f:StartMoving() end end)
	head:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		local fn = f:GetScript("OnDragStop")
		if fn then fn(f) end
	end)
	local badge = CreateFrame("Frame", nil, head)
	local bs = H >= 50 and 34 or 26
	badge:SetSize(bs, bs)
	badge:SetPoint("LEFT", 14, 0)
	local bglow = badge:CreateTexture(nil, "BACKGROUND", nil, -2)
	bglow:SetTexture(M .. "Glow.tga")
	bglow:SetPoint("TOPLEFT", -14, 14)
	bglow:SetPoint("BOTTOMRIGHT", 14, -14)
	bglow:SetVertexColor(a[1], a[2], a[3], 0.35)
	local bbg = self:Round(badge, "BACKGROUND", "Fill8", 1, 1, 1, 1)
	bbg:SetAllPoints()
	Gradient(bbg, { 0.020, 0.031, 0.086 }, { 0.086, 0.161, 0.353 })
	if not (bbg.SetGradient and CreateColor) then bbg:SetVertexColor(0.05, 0.09, 0.2) end
	local bedge = self:Round(badge, "BORDER", "Edge8", a[1], a[2], a[3], 0.35)
	bedge:SetAllPoints()
	local mg = badge:CreateTexture(nil, "ARTWORK")
	mg:SetTexture(M .. "Glow.tga")
	mg:SetSize(bs - 6, bs - 6)
	mg:SetPoint("CENTER")
	mg:SetVertexColor(a[1], a[2], a[3], 0.9)
	local moon = badge:CreateTexture(nil, "OVERLAY")
	moon:SetTexture(M .. "Circle.tga")
	moon:SetSize(floor(bs * 0.42), floor(bs * 0.42))
	moon:SetPoint("CENTER")
	moon:SetVertexColor(0.93, 0.97, 1)
	head.badge = badge
	local eb = self:Text(head, "med", 10, a)
	eb:SetPoint("BOTTOMLEFT", badge, "RIGHT", 10, 2)
	eb:SetText(opts.eyebrow or "OPTIX")
	head.eyebrow = eb
	local t = self:Text(head, "head", H >= 50 and 19 or 15, C.text)
	t:SetPoint("TOPLEFT", badge, "RIGHT", 10, 0)
	t:SetText(opts.title or "")
	head.title = t
	if opts.close ~= false then
		head.close = self:CloseButton(head, 28, opts.onClose or function() f:Hide() end)
		head.close:SetPoint("RIGHT", -12, 0)
	end
	local line = self:Solid(f, "ARTWORK", C.edge[1], C.edge[2], C.edge[3], 0.12)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", 1, -H)
	line:SetPoint("TOPRIGHT", -1, -H)
	head.line = line
	f.skinHead = head
	return head
end

-- a Blizzard template scroll frame, with its scroll bar swapped for a thin glowing thumb
function K:SlimScroll(sf, accent)
	local sb = sf.ScrollBar or (sf:GetName() and _G[sf:GetName() .. "ScrollBar"])
	if type(sb) == "table" and sb.SetAlpha then sb:SetAlpha(0) end
	local a = accent or C.blue
	local track = self:Round(sf, "OVERLAY", "Pill", 1, 1, 1, 0.05)
	track:SetWidth(4)
	track:SetPoint("TOPLEFT", sf, "TOPRIGHT", 8, -2)
	track:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 8, 2)
	local thumb = self:Round(sf, "OVERLAY", "Pill", a[1], a[2], a[3], 0.6, 1)
	thumb:SetWidth(4)
	local function upd()
		local range = sf:GetVerticalScrollRange() or 0
		local th = track:GetHeight() or 0
		if range <= 0 or th <= 0 then thumb:Hide(); track:Hide(); return end
		track:Show()
		local view = sf:GetHeight() or 1
		local h = max(24, th * view / (view + range))
		thumb:SetHeight(h)
		thumb:ClearAllPoints()
		thumb:SetPoint("TOP", track, "TOP", 0, -(th - h) * ((sf:GetVerticalScroll() or 0) / range))
		thumb:Show()
	end
	sf:HookScript("OnVerticalScroll", upd)
	sf:HookScript("OnScrollRangeChanged", upd)
	sf:HookScript("OnShow", upd)
	sf.UpdateSlim = upd
	upd()
	return thumb
end

-- a pill-shaped toggle chip (tabs, source filters); .SetOn(bool)
function K:Chip(parent, text, onClick, accent, width, height)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(height or 24)
	local sel = self:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 1)
	sel:SetAllPoints()
	local edge = self:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.18)
	edge:SetAllPoints()
	b.text = self:Text(b, "med", 12, C.muted)
	b.text:SetPoint("CENTER")
	b.text:SetJustifyH("CENTER")
	b.text:SetText(text)
	b:SetWidth(width or max(40, floor(b.text:GetStringWidth() + 24.5)))
	b.on = false
	function b.SetOn(_, on)
		b.on = on and true or false
		local a = accent or K:Accent()
		sel:SetVertexColor(a[1], a[2], a[3], b.on and 0.3 or 0.04)
		edge:SetVertexColor(b.on and a[1] or C.edge[1], b.on and a[2] or C.edge[2], b.on and a[3] or C.edge[3], b.on and 0.55 or 0.18)
		local c = b.on and C.text or C.muted
		b.text:SetTextColor(c[1], c[2], c[3])
	end
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function() if not b.on then b.text:SetTextColor(1, 1, 1) end end)
	b:SetScript("OnLeave", function() b:SetOn(b.on) end)
	b:SetOn(false)
	return b
end

---------------------------------------------------------------------------
-- Bug reports: /optix bug
-- Optix notes any Lua error or blocked action that comes from an Optix addon
-- (nothing from other addons), and the report window gathers them with your
-- addon versions into text you can copy and paste into a GitHub issue.
-- Nothing ever leaves the game unless you copy it yourself.
---------------------------------------------------------------------------
K.REPO = "https://github.com/optix-tools/optix-addons"
K.errors = K.errors or {}
local MAXERR = 25

local function secret(v) return issecretvalue and issecretvalue(v) end
local function FromOptix(s)
	if type(s) ~= "string" or secret(s) then return nil end
	return s:match("AddOns[\\/](Optix[%w_]*)[\\/]")
end
local function Clock() return date and date("%H:%M:%S") or "" end

-- one entry per distinct error, counted
function K:NoteError(addon, msg, stack, kind)
	local E = self.errors
	for _, e in ipairs(E) do
		if e.msg == msg then
			e.count = e.count + 1
			e.last = Clock()
			if stack then e.stack = stack end   -- the latest context
			return
		end
	end
	table.insert(E, 1, { addon = addon, msg = msg, stack = stack, kind = kind, count = 1, first = Clock(), last = Clock() })
	while #E > MAXERR do table.remove(E) end
	if not self.errorSaid then
		self.errorSaid = true
		print("|cff5cabffOptix|r: something went wrong in " .. (addon or "Optix") ..
			". Type |cff5cabff/optix bug|r to see it and send a report.")
	end
end

if not K.errHooked and seterrorhandler and geterrorhandler then
	K.errHooked = true
	local prev = geterrorhandler()
	local seen, seenN = {}, 0
	seterrorhandler(function(msg, ...)
		pcall(function()
			-- cheap checks first: an error flood (hundreds a second) must cost next to nothing.
			-- The file named in the message decides; another addon's or the game's own file: not ours.
			local plain = type(msg) == "string" and not secret(msg)
			local named = plain and msg:match("AddOns[\\/]([%w_]+)[\\/]")
			if named and not named:match("^Optix") then return end
			-- the same error again: just count it
			if plain then
				local e = seen[msg]
				if e then e.count = e.count + 1; return end
			end
			local stack = debugstack and debugstack(3) or ""
			if secret(stack) then stack = "" end
			local addon
			if named then addon = named else addon = FromOptix(stack) end
			if plain then
				seenN = seenN + 1
				if seenN > 200 then seen, seenN = {}, 0 end
				seen[msg] = { count = 1 }
			end
			if addon then
				local lines, n = {}, 0
				for line in tostring(stack):gmatch("[^\n]+") do
					if not line:find("^%s*%[C%]") then
						n = n + 1
						lines[n] = line:gsub("^%s+", ""):gsub("Interface[\\/]AddOns[\\/]", "")
						if n >= 8 then break end
					end
				end
				K:NoteError(addon, tostring(msg):gsub("Interface[\\/]AddOns[\\/]", ""), table.concat(lines, "\n"), "error")
			end
		end)
		if prev then return prev(msg, ...) end
	end)
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "ADDON_LOADED", "PLAYER_LOGOUT" }) do pcall(ev.RegisterEvent, ev, e) end
	ev:SetScript("OnEvent", function(_, event, a1, a2)
		if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
			if type(a1) == "string" and not secret(a1) and a1:match("^Optix") then
				-- what was going on when it happened: in combat or not, and which game windows were open
				local ctx = {}
				ctx[#ctx + 1] = "in combat: " .. tostring(InCombatLockdown and InCombatLockdown() and true or false)
				if GetUIPanel then
					for _, side in ipairs({ "left", "center", "right", "doublewide", "fullscreen" }) do
						local ok, f = pcall(GetUIPanel, side)
						if ok and f and f.GetName then ctx[#ctx + 1] = side .. ": " .. tostring(f:GetName()) end
					end
				end
				local open = {}
				for _, n in ipairs({ "GameMenuFrame", "SettingsPanel", "CharacterFrame", "PlayerSpellsFrame", "LFGParentFrame",
					"DressUpFrame", "MailFrame", "TradeFrame", "LootFrame", "LegacySystemFrame", "CollectionsJournal",
					"FriendsFrame", "CommunitiesFrame", "MerchantFrame", "BankFrame", "WorldMapFrame", "QuestLogFrame" }) do
					local f = _G[n]
					if f and f.IsShown and f:IsShown() then open[#open + 1] = n end
				end
				ctx[#ctx + 1] = "open: " .. (#open > 0 and table.concat(open, ", ") or "none")
				if Menu and Menu.GetManager then
					local ok, mgr = pcall(Menu.GetManager)
					local m = ok and type(mgr) == "table" and mgr.GetOpenMenu and select(2, pcall(mgr.GetOpenMenu, mgr))
					ctx[#ctx + 1] = "dropdown menu open: " .. tostring(m and true or false)
				end
				K:NoteError(a1, (event == "ADDON_ACTION_FORBIDDEN" and "Forbidden action: " or "Blocked action: ") .. tostring(a2),
					table.concat(ctx, " | ") .. "\n" .. (debugstack and debugstack(2) or ""), "blocked")
			end
		elseif event == "ADDON_LOADED" and a1 == "Optix" then
			-- what went wrong last session, kept by Optix (so a /reload doesn't lose it)
			local saved = _G.OptixBugLog
			if type(saved) == "table" then
				for i = #saved, 1, -1 do
					local e = saved[i]
					if type(e) == "table" and e.msg then
						e.previous = true
						table.insert(K.errors, e)
					end
				end
				while #K.errors > MAXERR do table.remove(K.errors) end
			end
		elseif event == "PLAYER_LOGOUT" then
			if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Optix") then
				local keep = {}
				for i = 1, math.min(10, #K.errors) do keep[i] = K.errors[i] end
				_G.OptixBugLog = keep
			end
		end
	end)
end

local function AddOnList()
	local optix, other = {}, {}
	local num = (C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns)()
	local info = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	local meta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
	for i = 1, num do
		local name = info(i)
		if name and loaded(name) then
			if name:match("^Optix") then
				optix[#optix + 1] = name .. " " .. tostring(meta(name, "Version") or "?")
			else
				other[#other + 1] = name
			end
		end
	end
	table.sort(optix)
	table.sort(other)
	return optix, other
end

function K:ReportText()
	local ver, build, _, iface = GetBuildInfo()
	local _, class = UnitClass("player")
	local optix, other = AddOnList()
	local out = {
		"Game: " .. tostring(ver) .. " (" .. tostring(build) .. "), Interface " .. tostring(iface) .. ", " .. tostring(GetLocale and GetLocale() or ""),
		"Character: level " .. tostring(UnitLevel("player")) .. " " .. tostring(class),
		"Optix: " .. (#optix > 0 and table.concat(optix, ", ") or "none"),
		"Other addons (" .. #other .. "): " .. (#other > 0 and table.concat(other, ", ", 1, math.min(#other, 60)) or "none"),
		"",
	}
	if #self.errors == 0 then
		out[#out + 1] = "No Optix errors this session."
	else
		out[#out + 1] = "Errors (" .. #self.errors .. "):"
		for _, e in ipairs(self.errors) do
			out[#out + 1] = string.format("[%s%s] %s%s", e.previous and "last session " or "", e.last or e.first or "",
				e.count > 1 and ("x" .. e.count .. " ") or "", e.msg)
			if e.stack and e.stack ~= "" then
				for line in e.stack:gmatch("[^\n]+") do out[#out + 1] = "    " .. line end
			end
		end
	end
	return table.concat(out, "\n")
end

local function Enc(s)
	return (s:gsub("\r", ""):gsub("[^%w%-%._~]", function(c) return string.format("%%%02X", c:byte()) end))
end

-- the link to a new, filled-in issue (the report only fits when it's short)
function K:ReportLink(what, report)
	local base = self.REPO .. "/issues/new?template=bug_report.yml"
	local url = base
	if what and what ~= "" then url = url .. "&what=" .. Enc(what) end
	local full = url .. "&report=" .. Enc(report)
	if #full <= 6000 then return full, true end
	return url, false
end

local function ScrollBox(self, parent, height, size)
	local sf = CreateFrame("ScrollFrame", nil, parent)
	sf:SetHeight(height)
	local bg = self:Round(sf, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.75)
	bg:SetPoint("TOPLEFT", -6, 6)
	bg:SetPoint("BOTTOMRIGHT", 6, -6)
	local edge = self:Round(sf, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.2)
	edge:SetAllPoints(bg)
	local e = CreateFrame("EditBox", nil, sf)
	e:SetMultiLine(true)
	e:SetAutoFocus(false)
	if not e:SetFont(K.FONT.body, size or 12, "") then e:SetFont(FALLBACK, size or 12, "") end
	e:SetTextColor(C.text[1], C.text[2], C.text[3])
	e:SetScript("OnEscapePressed", e.ClearFocus)
	sf:SetScrollChild(e)
	sf:HookScript("OnSizeChanged", function(s, w) e:SetWidth(w) end)
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(s, d)
		s:SetVerticalScroll(max(0, min(s:GetVerticalScrollRange(), s:GetVerticalScroll() - d * 40)))
	end)
	e:SetScript("OnCursorChanged", function(_, _, y, _, h)
		local top, hgt = sf:GetVerticalScroll(), sf:GetHeight()
		y = -y
		if y < top then sf:SetVerticalScroll(y) elseif y + h > top + hgt then sf:SetVerticalScroll(y + h - hgt) end
	end)
	local hit = CreateFrame("Button", nil, sf)
	hit:SetAllPoints(sf)
	hit:SetFrameLevel(e:GetFrameLevel() - 1)
	hit:SetScript("OnClick", function() e:SetFocus() end)
	sf.edit = e
	return sf
end

function K:BugReport()
	if InCombatLockdown and InCombatLockdown() then
		print("|cff5cabffOptix|r: the bug report opens after combat.")
		local f = CreateFrame("Frame")
		f:RegisterEvent("PLAYER_REGEN_ENABLED")
		f:SetScript("OnEvent", function(s) s:UnregisterAllEvents(); K:BugReport() end)
		return
	end
	local f = self.bugWin
	if not f then
		f = CreateFrame("Frame", "OptixBugReport", UIParent)
		f:SetSize(660, 600)
		f:SetPoint("CENTER", 0, 20)
		f:SetFrameStrata("DIALOG")
		f:SetToplevel(true)
		f:EnableMouse(true)
		f:SetMovable(true)
		f:SetClampedToScreen(true)
		self:EscapeClose(f)
		self:SkinWindow(f, { title = "Report a bug", eyebrow = "OPTIX" })
		self.bugWin = f
		local L = 24
		local W = 660 - L * 2
		local intro = self:Text(f, "body", 13, C.muted)
		intro:SetPoint("TOPLEFT", L, -74)
		intro:SetWidth(W)
		intro:SetJustifyH("LEFT")
		intro:SetText("Say what happened, copy the link into your browser, and submit. Optix fills in your versions and any recent Optix errors. Nothing is sent from the game; you see everything that goes in the report.")

		local l1 = self:Text(f, "semi", 13, C.text)
		l1:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -16)
		l1:SetText("1. What happened?")
		local what = ScrollBox(self, f, 54, 13)
		what:SetPoint("TOPLEFT", l1, "BOTTOMLEFT", 6, -12)
		what:SetWidth(W - 12)
		what.edit:SetWidth(W - 12)
		local ph = self:Text(what, "body", 13, C.dim)
		ph:SetPoint("TOPLEFT", 0, 0)
		ph:SetText("What you were doing, what you expected, and what you saw instead")
		what.edit:SetScript("OnTextChanged", function(s) ph:SetShown(s:GetText() == ""); if f.Update then f.Update() end end)
		f.what = what.edit

		local l2 = self:Text(f, "semi", 13, C.text)
		l2:SetPoint("TOPLEFT", what, "BOTTOMLEFT", -6, -18)
		l2:SetText("2. Copy this link and paste it into your browser")
		local link = self:Input(f, 100)
		link:SetPoint("TOPLEFT", l2, "BOTTOMLEFT", 0, -8)
		link:SetWidth(W)
		link:SetScript("OnEditFocusGained", function(s) s:HighlightText() end)
		link:SetScript("OnMouseUp", function(s) s:SetFocus(); s:HighlightText() end)
		link:SetScript("OnTextChanged", function(s, user) if user and f.url then s:SetText(f.url); s:HighlightText() end end)
		f.link = link
		local hint = self:Text(f, "body", 12, C.dim)
		hint:SetPoint("TOPLEFT", link, "BOTTOMLEFT", 2, -6)
		hint:SetWidth(W - 4)
		hint:SetJustifyH("LEFT")
		f.hint = hint

		local l3 = self:Text(f, "semi", 13, C.text)
		l3:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", -2, -16)
		l3:SetText("The report")
		local rep = ScrollBox(self, f, 200, 11)
		rep:SetPoint("TOPLEFT", l3, "BOTTOMLEFT", 6, -12)
		rep:SetWidth(W - 12)
		rep.edit:SetWidth(W - 12)
		rep.edit:SetTextColor(C.body[1], C.body[2], C.body[3])
		rep.edit:SetScript("OnTextChanged", function(s, user) if user and f.report then s:SetText(f.report) end end)
		rep.edit:SetScript("OnEditFocusGained", function(s) s:HighlightText() end)
		f.rep = rep.edit

		local sel = self:Button(f, "Select the report", function() f.rep:SetFocus(); f.rep:HighlightText() end, 170)
		sel:SetPoint("TOPLEFT", rep, "BOTTOMLEFT", -6, -16)
		local clr = self:Button(f, "Clear errors", function() wipe(K.errors); _G.OptixBugLog = nil; f.Update() end, 130)
		clr:SetPoint("LEFT", sel, "RIGHT", 10, 0)
		local gh = self:Text(f, "body", 12, C.dim)
		gh:SetPoint("LEFT", clr, "RIGHT", 16, 0)
		gh:SetText("Ctrl+C copies what's selected")

		function f.Update()
			f.report = K:ReportText()
			f.rep:SetText(f.report)
			local url, fits = K:ReportLink(f.what:GetText(), f.report)
			f.url = url
			f.link:SetText(url)
			f.link:SetCursorPosition(0)
			f.hint:SetText(fits and "Click the link and press Ctrl+C. It opens a bug report on GitHub with all of this filled in."
				or "Click the link and press Ctrl+C. The report is too long to fit in a link: once the page opens, select the report below, copy it, and paste it into the form.")
		end
		f:SetScript("OnShow", function() f.Update() end)
	end
	f:Show()
	f.Update()
	if self.Retext then C_Timer.After(0.1, function() K:Retext(f) end) end
end

---------------------------------------------------------------------------
-- /optix <addon>: the hub. Optix itself routes its own /optix through
-- OptixKit:Slash(); without Optix installed, the kit answers /optix.
---------------------------------------------------------------------------
K.aliases = K.aliases or {}
function K:Alias(word, key) self.aliases[word] = key end
-- /optix <word> runs fn(rest) (a shortcut an addon adds, like /optix meter)
K.commands = K.commands or {}
function K:Command(word, fn) self.commands[word] = fn end

-- returns true when msg named an addon (or was empty) and was handled
function K:Route(msg)
	msg = strtrim((msg or ""):lower())
	local word, rest = msg:match("^(%S+)%s*(.*)$")
	if not word then self:Toggle(); return true end
	if word == "bug" or word == "bugs" then self:BugReport(); return true end
	if self.commands[word] then self.commands[word](rest); return true end
	local key = self.aliases[word] or (self.modules[word] and word)
	if not key then return false end
	local m = self.modules[key]
	if rest ~= "" and m and m.slash then
		m.slash(rest)
	else
		self:Toggle(key)
	end
	return true
end

function K:Help()
	local names = {}
	for _, m in ipairs(self:Sorted()) do names[#names + 1] = m.slashWord or m.key end
	print("|cff5cabffOptix|r: |cff5cabff/optix|r opens every Optix addon's settings. Straight to one: |cff5cabff/optix " ..
		table.concat(names, "|r, |cff5cabff/optix ") .. "|r. Found a bug? |cff5cabff/optix bug|r")
end

if not K.slashSet then
	K.slashSet = true
	local f = CreateFrame("Frame")
	f:RegisterEvent("PLAYER_LOGIN")
	f:SetScript("OnEvent", function()
		if SlashCmdList.OPTIX then return end     -- Optix is installed and owns /optix
		SLASH_OPTIXKIT1 = "/optix"
		SlashCmdList.OPTIXKIT = function(msg)
			if not K:Route(msg) then K:Help() end
		end
	end)
end
