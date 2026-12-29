-- Optix Bars: the character window (C) in the Optix night-sky look. It's still the game's own
-- window with all its tabs and buttons, and other addons that attach to it keep working: only
-- the art changes. The stone frame, portrait ring, parchment, and inset borders give way to the
-- night sky; gear slots get rounded wells; section titles and the stats take Optix's fonts.
-- Off under General in /optix bars (then /reload).
local ADDON, root = ...
local ns = root.Bars
local CW = {}
ns.Character = CW

local K = OptixKit
local C = K.C
local A = C.blue

local function Mine(t) t.optix = true return t end
local function IsTex(r) return type(r) == "table" and r.IsObjectType and r:IsObjectType("Texture") end

-- textures that are art, not content: the background and border layers
local ART = { BACKGROUND = true, BORDER = true }
local function StripArt(f)
	if not (f and f.GetRegions) then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if IsTex(r) and not r.optix and ART[r:GetDrawLayer() or ""] then r:SetAlpha(0) end
	end
end
local function StripAll(f)
	if not (f and f.GetRegions) then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if IsTex(r) and not r.optix then r:SetAlpha(0) end
	end
end
local function Off(x) if type(x) == "table" and x.SetAlpha then x:SetAlpha(0) end end

-- the window's decorations, by name: off wherever they're drawn (even on buttons and in the art layer)
local CHROME = {
	["UI-Character-Info-Stat-StoneBG3"] = true, ["_UI-Frame-InnerTopTile"] = true, ["UI-Character-Info-ScrollLine"] = true,
	["UI-Character-Info-ScrollLine-Long"] = true, ["UI-Character-Info-Title"] = true, ["UI-Character-Info-Line-Bounce2"] = true,
	["UI-Character-Info-GearSlot"] = true, ["common-insideframe"] = true, ["UI-Character-Info-Honor-LevelBG"] = true,
}
local HEADER = { ["common-button-list-collapseExpand"] = true }      -- a collapsible section's bar
local DIVIDER = { ["common-framedivider"] = true }
local KEYS = { "TopBackgroundStrip", "TopBackgroundStripBottomEdge", "StoneBg" }

local function Atlas(r) local ok, a = pcall(r.GetAtlas, r); return ok and a or nil end
local MarkKind, OptixMark      -- (below: the old plus and minus squares in Statistics)

-- a section bar (Alliance, Professions...): the gold bar off, a soft lit strip and light text on
local function HeaderBar(b)
	if b.optixHeader then return end
	b.optixHeader = true
	local bg = Mine(K:Round(b, "BACKGROUND", "Fill8", A[1], A[2], A[3], 0.12, -7))
	bg:SetPoint("TOPLEFT", 1, -1)
	bg:SetPoint("BOTTOMRIGHT", -1, 1)
	local edge = Mine(K:Round(b, "BORDER", "Edge8", A[1], A[2], A[3], 0.3, 7))
	edge:SetAllPoints(bg)
end

-- a bar of the game's stat-bar art (reputation standing, skill ranks): the unit frames' smooth bar
-- in Optix blue on a dark track, as on the professions window
-- reputation standings, each in its own color (Optix shades of the game's own order: red through
-- orange and gold to greens, blue and violet at the top)
local STANDING = {
	Hated = { 0.78, 0.22, 0.20 }, Hostile = { 0.86, 0.32, 0.25 }, Unfriendly = { 0.92, 0.52, 0.20 },
	Neutral = { 0.92, 0.76, 0.24 }, Friendly = { 0.36, 0.72, 0.30 }, Honored = { 0.22, 0.72, 0.56 },
	Revered = { 0.30, 0.60, 0.92 }, Exalted = { 0.66, 0.46, 0.96 },
}
-- the standing a bar belongs to: the word on its row (or on the details beside it)
local function StandingOf(t)
	local o = t:GetParent()
	for _ = 1, 4 do
		if not o or o == CharacterFrame then break end
		local function look(x)
			for _, r in ipairs({ x:GetRegions() }) do
				if r.IsObjectType and r:IsObjectType("FontString") then
					local s = r:GetText()
					if s and not (issecretvalue and issecretvalue(s)) and STANDING[s] then return s end
				end
			end
		end
		local hit = look(o)
		if not hit then for _, c in ipairs({ o:GetChildren() }) do hit = c.GetRegions and look(c); if hit then break end end end
		if hit then return hit end
		o = o:GetParent()
	end
end

local function StatBar(r, a)
	-- (drawn on the background and border layers, which the window's art clean-up clears:
	-- marked as ours so it stays, and shown again if it was already cleared)
	r.optix = true
	r:SetAlpha(1)
	if r.optixStat then
		if r.optixPaint then r.optixPaint(r) end      -- (rows are reused as you scroll: recolor)
		return
	end
	r.optixStat = true
	local W = ns.Windows
	if not (W and W.SMOOTH) then return end
	local bg = a:find("BG") ~= nil
	local function paint(t)
		if t.optixPainting then return end
		t.optixPainting = true
		t:SetTexture(W.SMOOTH)
		t:SetTexCoord(0, 1, 0, 1)
		local st = StandingOf(t)
		if st then t.optixStanding = st end
		local c = STANDING[t.optixStanding or ""] or W.BAR
		if bg then t:SetVertexColor(c[1] * 0.2, c[2] * 0.2, c[3] * 0.2, 1)
		else t:SetVertexColor(c[1], c[2], c[3], 1) end
		t.optixPainting = false
	end
	r.optixPaint = paint
	paint(r)
	hooksecurefunc(r, "SetAtlas", paint)
	hooksecurefunc(r, "SetVertexColor", function(t) if not t.optixPainting then paint(t) end end)
end

-- the game's old plus and minus squares (known by number): which one is showing
local MARK_IDS = { [130820] = "minus", [130821] = "minus", [130822] = "minus", [130819] = "minus",
	[130836] = "plus", [130837] = "plus", [130838] = "plus", [130835] = "plus" }
function MarkKind(t)
	if type(t) ~= "table" or not t.GetTexture then return nil end
	local ok, v = pcall(t.GetTexture, t)
	if not ok then return nil end
	if type(v) == "number" then return MARK_IDS[v] end
	if type(v) == "string" then
		if v:find("MinusButton") then return "minus" end
		if v:find("PlusButton") then return "plus" end
	end
end
-- the Optix mark in its place: the same minus and plus as on the section headers, in Optix gray
function OptixMark(holder, src)
	if type(src) ~= "table" then return end
	local kind = MarkKind(src)
	if not kind then
		-- (a number we don't know: at least gray, never the wrong symbol)
		if src.SetDesaturated then src:SetDesaturated(true) end
		src:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], 1)
		return
	end
	local m = holder.optixMarkTex
	if not m then
		m = Mine(holder:CreateTexture(nil, "OVERLAY", nil, 7))
		m:SetPoint("CENTER", src, "CENTER", 0, 0)
		holder.optixMarkTex = m
		local function again()
			local k = MarkKind(src)
			if k then
				m:SetAtlas(k == "minus" and "common-button-list-minus" or "common-button-list-plus", true)
				m:SetDesaturated(true)
				m:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], 1)
				src:SetAlpha(0)
			end
		end
		holder.optixMarkAgain = again
		-- the game swaps the picture as a group opens and closes
		hooksecurefunc(src, "SetTexture", again)
		if holder.SetNormalTexture then hooksecurefunc(holder, "SetNormalTexture", again) end
		local ht = holder.GetHighlightTexture and holder:GetHighlightTexture()
		if ht then ht:SetAlpha(0) end
		local pt = holder.GetPushedTexture and holder:GetPushedTexture()
		if pt then pt:SetAlpha(0) end
	end
	holder.optixMarkAgain()
end

-- does this button hold a section's open/close mark (it's a section header)?
local function HasMark(b)
	local W = ns.Windows
	if not (W and W.Mark) then return false end
	local function scan(o)
		for _, r in ipairs({ o:GetRegions() }) do if IsTex(r) and W.Mark(r) then return true end end
	end
	if scan(b) then return true end
	for _, c in ipairs({ b:GetChildren() }) do if c.GetRegions and scan(c) then return true end end
	return false
end

local function Decor(f)
	if not (f and f.GetRegions) then return end
	for _, k in ipairs(KEYS) do Off(f[k]) end
	local W = ns.Windows
	-- a section header the game draws with other art (Statistics): found by its open/close mark
	if f.IsObjectType and f:IsObjectType("Button") and not f.optixHeader and HasMark(f) then
		for _, r in ipairs({ f:GetRegions() }) do
			if IsTex(r) and not r.optix and r:GetDrawLayer() ~= "HIGHLIGHT" and (r:GetWidth() or 0) >= 100 then r:SetAlpha(0) end
		end
		local nt = f.GetNormalTexture and f:GetNormalTexture()
		if nt and (nt:GetWidth() or 0) >= 100 then nt:SetAlpha(0) end
		HeaderBar(f)
	end
	for _, r in ipairs({ f:GetRegions() }) do
		local sa = IsTex(r) and not r.optixStat and Atlas(r)
		if sa and sa:find("^common%-stat%-bar%-") and not sa:find("Mask") then StatBar(r, sa) end
		if IsTex(r) and not r.optix then
			local a = Atlas(r)
			if W and W.Mark and W.Mark(r) then
				-- (the open/close mark: Optix gray)
			elseif a and a:find("^common%-stat%-bar%-") and not a:find("Mask") then
				StatBar(r, a)
			elseif a and CHROME[a] then
				r:SetAlpha(0)
			elseif a and HEADER[a] and r:GetDrawLayer() ~= "HIGHLIGHT" then
				r:SetAlpha(0)
				HeaderBar(f)
			elseif a == "UI-Character-Info-GearSlot-Arrow" and not r.optixTint then
				-- the arrow by a slot that opens its gear choices: Optix gray-blue instead of gold
				r.optixTint = true
				if r.SetDesaturated then r:SetDesaturated(true) end
				r:SetVertexColor(0.62, 0.74, 0.92, 0.9)
			elseif a and DIVIDER[a] and not r.optixTint then
				r.optixTint = true
				if r.SetDesaturated then r:SetDesaturated(true) end
				r:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.35)
			end
		elseif r.IsObjectType and r:IsObjectType("FontString") and f.optixHeader and not r.optix then
			r:SetTextColor(C.text[1], C.text[2], C.text[3])
		elseif r.IsObjectType and r:IsObjectType("FontString") and not r.optix and W and W.Lift then
			W.Lift(r)                                  -- the game's gold text: Optix white
		end
	end
end

---------------------------------------------------------------------------
-- Gear slots: a dark rounded well with a thin edge; the item's quality border stays
---------------------------------------------------------------------------
local SLOTS = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist", "Legs", "Feet",
	"Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged", "Ammo" }
local isSlot = {}

-- the button beside a slot that opens its gear choices (with the equipment manager): a quiet
-- rounded strip with an Optix chevron pointing away from the slot, like the other Optix arrows
local function Popout(slot)
	local name = slot:GetName()
	local b = slot.popoutButton or (name and _G[name .. "PopoutButton"])
	if not b or b.optixPopout then return end
	b.optixPopout = true
	local function hide(t)
		if not t then return end
		t:SetAlpha(0)
		hooksecurefunc(t, "SetAlpha", function(self, a) if a ~= 0 and not self.optixZero then self.optixZero = true; self:SetAlpha(0); self.optixZero = false end end)
	end
	for _, r in ipairs({ b:GetRegions() }) do if IsTex(r) and not r.optix then hide(r) end end
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do hide(b[fn] and b[fn](b)) end
	local bg = Mine(K:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 0.05, -7))
	bg:SetPoint("TOPLEFT", 2, -2)
	bg:SetPoint("BOTTOMRIGHT", -2, 2)
	local edge = Mine(K:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.3, 7))
	edge:SetAllPoints(bg)
	local w, h = b:GetSize()
	local up = (w or 0) > (h or 0)
	local g = Mine(K:Icon(b, up and "Chevron.tga" or "ChevronRight.tga", 10, C.muted, "OVERLAY"))
	g:SetPoint("CENTER")
	local function aim()
		local bx, by = b:GetCenter()
		local sx, sy = slot:GetCenter()
		if up then g:SetTexCoord(0, 1, 1, 0)                                -- below the weapons: points up
		elseif bx and sx and bx < sx then g:SetTexCoord(1, 0, 0, 1)         -- left of its slot: points left
		else g:SetTexCoord(0, 1, 0, 1) end                                  -- right of its slot: points right
	end
	aim()
	b:HookScript("OnShow", aim)
	b:HookScript("OnEnter", function() g:SetVertexColor(C.text[1], C.text[2], C.text[3]); edge:SetVertexColor(A[1], A[2], A[3], 0.7) end)
	b:HookScript("OnLeave", function() g:SetVertexColor(C.muted[1], C.muted[2], C.muted[3]); edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.3) end)
end

local function Zero(t)
	if type(t) ~= "table" or not t.SetAlpha then return end
	t:SetAlpha(0)
	if t.optixZeroHook then return end
	t.optixZeroHook = true
	hooksecurefunc(t, "SetAlpha", function(self, a) if a ~= 0 and not self.optixZero then self.optixZero = true; self:SetAlpha(0); self.optixZero = false end end)
end

-- the model's zoom, turn and reset buttons: a quiet rounded square (like the Optix arrows) with
-- the game's icon in Optix gray, white when pointed at
local function Control(b)
	if not b or b.optixControl then return end
	b.optixControl = true
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do Zero(b[fn] and b[fn](b)) end
	Zero(b.NormalTexture); Zero(b.PushedTexture); Zero(b.HighlightTexture)
	local bg = Mine(K:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 0.06, -7))
	bg:SetPoint("TOPLEFT", 4, -4)
	bg:SetPoint("BOTTOMRIGHT", -4, 4)
	local edge = Mine(K:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.3, 7))
	edge:SetAllPoints(bg)
	local ic = type(b.Icon) == "table" and b.Icon or nil
	if ic then
		if ic.SetDesaturated then ic:SetDesaturated(true) end
		ic:SetVertexColor(C.muted[1], C.muted[2], C.muted[3])
	end
	b:HookScript("OnEnter", function()
		edge:SetVertexColor(A[1], A[2], A[3], 0.7)
		if ic then ic:SetVertexColor(C.text[1], C.text[2], C.text[3]) end
	end)
	b:HookScript("OnLeave", function()
		edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.3)
		if ic then ic:SetVertexColor(C.muted[1], C.muted[2], C.muted[3]) end
	end)
end

-- an equipment set in the list (Default, Mount): an Optix list row, the set's icon in a gear-slot
-- well; the chosen set lit blue, as rows are on the other Optix windows
local function SetRow(b)
	if not b or b.optixSetRow then return end
	b.optixSetRow = true
	local function tex(x) return type(x) == "table" and IsTex(x) and x or nil end
	local icon = tex(b.icon) or tex(b.Icon)
	local sel = tex(b.SelectedBar)
	local hl = tex(b.HighlightBar) or tex(b.GetHighlightTexture and b:GetHighlightTexture())
	for _, r in ipairs({ b:GetRegions() }) do
		if IsTex(r) and not r.optix and r ~= icon and r ~= sel and r ~= hl then Zero(r) end
	end
	local band = Mine(K:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 0.05, -7))
	band:SetPoint("TOPLEFT", icon or b, icon and "TOPRIGHT" or "TOPLEFT", icon and 6 or 0, 0)
	band:SetPoint("BOTTOMRIGHT", 0, 1)
	if icon then band:SetPoint("BOTTOM", icon, "BOTTOM", 0, 0) end
	local edge = Mine(K:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.22, 7))
	edge:SetAllPoints(band)
	for _, t in ipairs({ sel, hl }) do
		if t and t.SetVertexColor then
			if t.SetDesaturated then t:SetDesaturated(true) end
			if t.SetTexture then t:SetTexture(K.media .. "Fill8.tga") end
			if t.SetTextureSliceMargins then t:SetTextureSliceMargins(8, 8, 8, 8) end
			t:ClearAllPoints()
			t:SetAllPoints(band)
		end
	end
	if sel then sel:SetVertexColor(A[1], A[2], A[3], 0.28) end
	if hl then hl:SetVertexColor(A[1], A[2], A[3], 0.14) end
	if icon then
		local well = Mine(K:Round(b, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85, -7))
		well:SetPoint("TOPLEFT", icon, "TOPLEFT", -2, 2)
		well:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 2, -2)
		local ie = Mine(K:Round(b, "OVERLAY", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.22, 6))
		ie:SetAllPoints(well)
	end
end

-- New Set: an Optix button, its plus in Optix white
local function NewSet(b)
	if not b or b.optixNewSet then return end
	b.optixNewSet = true
	for _, r in ipairs({ b:GetRegions() }) do
		if IsTex(r) and not r.optix then
			if Atlas(r) == "UI-Character-Info-Icon-Add" then
				if r.SetDesaturated then r:SetDesaturated(true) end
				r:SetVertexColor(C.text[1], C.text[2], C.text[3])
			else
				Zero(r)
			end
		elseif r.IsObjectType and r:IsObjectType("FontString") then
			K.SetFont(r, "med", 12)
			r:SetTextColor(C.text[1], C.text[2], C.text[3])
		end
	end
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do Zero(b[fn] and b[fn](b)) end
	local bg = Mine(K:Round(b, "BACKGROUND", "Fill8", A[1], A[2], A[3], 0.2, -7))
	bg:SetPoint("TOPLEFT", 1, -3)
	bg:SetPoint("BOTTOMRIGHT", -1, 3)
	local edge = Mine(K:Round(b, "BORDER", "Edge8", A[1], A[2], A[3], 0.36, 7))
	edge:SetAllPoints(bg)
	b:HookScript("OnEnter", function() bg:SetVertexColor(A[1], A[2], A[3], 0.34); edge:SetVertexColor(A[1], A[2], A[3], 0.7) end)
	b:HookScript("OnLeave", function() bg:SetVertexColor(A[1], A[2], A[3], 0.2); edge:SetVertexColor(A[1], A[2], A[3], 0.36) end)
end

local function SkinSlot(b)
	if not b or b.optixSkinned then return end
	b.optixSkinned = true
	isSlot[b] = true
	Popout(b)
	local name = b:GetName()
	Off(name and _G[name .. "Frame"])
	Off(b.SlotFrame)
	Off(b.BorderFrame)          -- the ornate gold square around each slot
	local nt = b.GetNormalTexture and b:GetNormalTexture()
	if nt then nt:SetAlpha(0) end
	local well = Mine(K:Round(b, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85, -7))
	well:SetPoint("TOPLEFT", -2, 2)
	well:SetPoint("BOTTOMRIGHT", 2, -2)
	local edge = Mine(K:Round(b, "OVERLAY", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.22, 6))
	edge:SetPoint("TOPLEFT", -2, 2)
	edge:SetPoint("BOTTOMRIGHT", 2, -2)
	b:HookScript("OnEnter", function() edge:SetVertexColor(A[1], A[2], A[3], 0.7) end)
	b:HookScript("OnLeave", function() edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.22) end)
end

---------------------------------------------------------------------------
-- Tabs (Character, Reputation, Skills...): a rounded chip, lit when it's the open one
---------------------------------------------------------------------------
local function SkinTab(t)
	if not t or t.optixSkinned then return end
	t.optixSkinned = true
	StripArt(t)
	for _, k in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive", "LeftHighlight", "MiddleHighlight",
		"RightHighlight", "LeftDisabled", "MiddleDisabled", "RightDisabled", "TabBg" }) do Off(t[k]) end
	local name = t:GetName()
	if name then
		for _, k in ipairs({ "Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled" }) do Off(_G[name .. k]) end
	end
	local bg = Mine(K:Round(t, "BACKGROUND", "Fill8", 1, 1, 1, 0.04, -7))
	bg:SetPoint("TOPLEFT", 3, -3)
	bg:SetPoint("BOTTOMRIGHT", -3, 3)
	local edge = Mine(K:Round(t, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.18, 7))
	edge:SetAllPoints(bg)
	t.optixBg, t.optixEdge = bg, edge
	local fs = t.GetFontString and t:GetFontString() or (type(t.Text) == "table" and t.Text)
	if fs and fs.SetFont then K.SetFont(fs, "med", 12) end
end

local function PaintTabs()
	local sel = PanelTemplates_GetSelectedTab and CharacterFrame and PanelTemplates_GetSelectedTab(CharacterFrame)
	for i = 1, 12 do
		local t = _G["CharacterFrameTab" .. i]
		if not t then break end
		if t.optixBg then
			local on = (sel == i)
			t.optixBg:SetVertexColor(on and A[1] or 1, on and A[2] or 1, on and A[3] or 1, on and 0.28 or 0.04)
			t.optixEdge:SetVertexColor(on and A[1] or C.edge[1], on and A[2] or C.edge[2], on and A[3] or C.edge[3], on and 0.6 or 0.18)
		end
	end
end

---------------------------------------------------------------------------
-- The art everywhere else in the window: background and border layers off, deep down
---------------------------------------------------------------------------
-- (other addons' frames attached to the window are left alone: only the game's own,
-- which are unnamed or named Character..., PaperDoll..., and so on)
local OURS = { "^Character", "^PaperDoll", "^Reputation", "^Skill", "^Honor", "^Token", "^GearManager", "^Equipment", "^Titles?",
	"^PVP", "^Statistics" }
local function Ours(f)
	local n = f.GetName and f:GetName()
	if not n then return true end
	for _, p in ipairs(OURS) do if n:match(p) then return true end end
	return false
end
local MODEL = { Model = true, PlayerModel = true, DressUpModel = true, ModelScene = true, CinematicModel = true }

local function KeyOf2(o)
	local p = o.GetParent and o:GetParent()
	if not p then return nil end
	for k, v in pairs(p) do if v == o and type(k) == "string" then return k end end
end

local function Deep(f, depth)
	if not f or depth > 7 or f.optixPanel then return end
	if isSlot[f] then
		-- the little arrow that opens a slot's gear choices sits in a child frame: Optix gray-blue
		for _, c in ipairs({ f:GetChildren() }) do
			if c.GetRegions then
				for _, r in ipairs({ c:GetRegions() }) do
					if IsTex(r) and not r.optixTint and Atlas(r) == "UI-Character-Info-GearSlot-Arrow" then
						r.optixTint = true
						if r.SetDesaturated then r:SetDesaturated(true) end
						r:SetVertexColor(0.62, 0.74, 0.92, 0.9)
					end
				end
			end
		end
		return
	end
	local name = f.GetName and f:GetName()
	if name and name:match("^Character.+Slot$") then SkinSlot(f) return end
	if f.GetObjectType then
		local t = f:GetObjectType()
		if t == "Slider" or (name and name:find("ScrollBar")) or f.isScrollBar or (type(f.Track) == "table" and type(f.Back) == "table") then
			if ns.Windows and ns.Windows.SkinScroll then pcall(ns.Windows.SkinScroll, f) end
			return
		end
		-- buttons keep their own art: it's their icon (the sidebar tabs, the model's zoom and turn);
		-- only the window's named decorations come off them
		if t == "Button" then
			local par = f:GetParent()
			local key
			if par then for k, v in pairs(par) do if v == f and type(k) == "string" then key = k break end end end
			if name == "PaperDollFrameNewSet" then NewSet(f) return end
			if key and key:find("Button$") and par and KeyOf2(par) == "ControlFrame" then Control(f) return end
			if f.SelectedBar or (par and KeyOf2(par) == "ScrollTarget" and (f.icon or f.Icon) and f:GetParent():GetParent() and _G.PaperDollFrame and f:GetParent():GetParent():GetParent() == _G.PaperDollFrame.EquipmentManagerPane) then
				SetRow(f)
				return
			end
		end
		if (t == "Button" or t == "CheckButton") and not f.optixSkinned then
			-- the game's standard buttons (Equip, Save, New Set): the same Optix button as every window
			local W = ns.Windows
			-- a check box (At War, Show on Backpack): the Optix check well. (Icon tabs are check
			-- buttons too, and keep their own look.)
			if t == "CheckButton" and W and W.SkinCheck and not (IsTex(f.icon) or IsTex(f.Icon)) then
				pcall(W.SkinCheck, f)
			end
			if t == "Button" and W and W.SkinButton then
				local ok, done = pcall(W.SkinButton, f)
				-- a button with words in other art (Next Rewards): the Optix button too, unless it's a
				-- section header (it holds an open/close mark) or a list row
				if not (ok and done) and W.ForceButton and not HasMark(f) and (f:GetHeight() or 99) <= 40 then
					local wide = false
					for _, r in ipairs({ f:GetRegions() }) do
						if IsTex(r) and r:GetDrawLayer() ~= "HIGHLIGHT" and (r:GetWidth() or 0) >= 100 and not (Atlas(r) or ""):find("common%-stat%-bar") and not (Atlas(r) or ""):find("collapseExpand") then wide = true end
					end
					if wide then pcall(W.ForceButton, f) end
				end
				-- the small open/close squares beside Statistics' groups (Wealth, Gear): Optix gray, like
				-- the marks on the section headers. (The game's art for them is known only by number.)
				local w, h = f:GetSize()
				if w and h and w >= 10 and w <= 24 and math.abs(w - h) <= 3 and not f.optixMarkButton then
					local q = f
					while q and q ~= CharacterFrame and q ~= _G.StatisticsFrame do q = q:GetParent() end
					local label = f.GetFontString and f:GetFontString()
					if q == _G.StatisticsFrame and not (label and (label:GetText() or "") ~= "") then
						f.optixMarkButton = true
						OptixMark(f, f.GetNormalTexture and f:GetNormalTexture())
					end
				end
				-- (or drawn right on a group's row: any small square picture there, grayed the same way)
				do
					local q = f
					while q and q ~= CharacterFrame and q ~= _G.StatisticsFrame do q = q:GetParent() end
					if q == _G.StatisticsFrame then
						for _, r in ipairs({ f:GetRegions() }) do
							if IsTex(r) and not r.optixGray and r:GetDrawLayer() ~= "HIGHLIGHT" then
								local rw, rh = r:GetSize()
								if rw and rh and rw >= 10 and rw <= 24 and math.abs(rw - rh) <= 3 and MarkKind(r) then
									r.optixGray = true
									OptixMark(f, r)
								end
							end
						end
					end
				end
				-- the reward icon on the PvP tab: a gear-slot well
				local p = f
				while p and p ~= CharacterFrame do
					if p == _G.PVPRankFrame then pcall(W.SkinIcon, f) break end
					p = p:GetParent()
				end
			end
			Decor(f)
			if f.GetChildren then
				for _, c in ipairs({ f:GetChildren() }) do if Ours(c) then Deep(c, depth + 1) end end
			end
			return
		end
		if MODEL[t] then StripAll(f) end      -- the class backdrop behind your character
	end
	StripArt(f)
	Decor(f)
	Off(f.NineSlice)
	-- section headers: Optix title text with a hairline
	if type(f.Title) == "table" and f.Title.SetFont and type(f.Background) == "table" and not f.optixHead then
		f.optixHead = true
		Off(f.Background)
		K.SetFont(f.Title, "head", 13)
		f.Title:SetTextColor(C.text[1], C.text[2], C.text[3])
		local line = Mine(f:CreateTexture(nil, "ARTWORK"))
		line:SetHeight(1)
		line:SetPoint("LEFT", f, "LEFT", 6, -10)
		line:SetPoint("RIGHT", f, "RIGHT", -6, -10)
		line:SetColorTexture(C.edge[1], C.edge[2], C.edge[3], 0.14)
	end
	-- stat rows: muted label, bright value
	if type(f.Label) == "table" and type(f.Value) == "table" and f.Label.SetTextColor and not f.optixRow then
		f.optixRow = true
		Off(f.Background)
		f.Label:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
		f.Value:SetTextColor(C.text[1], C.text[2], C.text[3])
	end
	if f.GetChildren then
		for _, c in ipairs({ f:GetChildren() }) do
			if Ours(c) then Deep(c, depth + 1) end
		end
	end
end

local function Close(b)
	if not b or b.optixSkinned then return end
	b.optixSkinned = true
	StripAll(b)
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then t:SetAlpha(0) end
	end
	-- in the title row, like the title bar of every Optix window
	b:SetSize(26, 26)
	b:ClearAllPoints()
	b:SetPoint("TOPRIGHT", CharacterFrame, "TOPRIGHT", -10, -10)
	-- the Optix close button's look, on top; clicks still go to the game's button underneath
	local look = K:CloseButton(b, 26)
	look:SetPoint("CENTER")
	look:EnableMouse(false)
	look:SetFrameLevel(b:GetFrameLevel() + 1)
	for _, r in ipairs({ look:GetRegions() }) do r.optix = true end
	b:HookScript("OnEnter", function() local x = look:GetScript("OnEnter"); if x then x(look) end end)
	b:HookScript("OnLeave", function() local x = look:GetScript("OnLeave"); if x then x(look) end end)
	b.optixLook = look
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function Frame()
	local f = CharacterFrame
	if f.optixSkinned then return end
	f.optixSkinned = true
	StripAll(f)
	for _, k in ipairs({ "NineSlice", "Bg", "Background", "TopTileStreaks", "PortraitContainer", "portrait", "PortraitFrame" }) do Off(f[k]) end
	for _, n in ipairs({ "CharacterFramePortrait", "CharacterFrameBg", "CharacterFramePortraitFrame" }) do Off(_G[n]) end
	if type(f.TitleContainer) == "table" then StripAll(f.TitleContainer) end
	for _, k in ipairs({ "Inset", "InsetRight", "InsetLeft" }) do
		local i = f[k]
		if type(i) == "table" then StripAll(i); Off(i.NineSlice); Off(i.Bg) end
	end
	-- the night sky, drawn on the window itself (beneath all of its panes)
	local before = {}
	for _, r in ipairs({ f:GetRegions() }) do before[r] = true end
	K:SkinPanel(f, { accent = A, radius = 16 })
	for _, r in ipairs({ f:GetRegions() }) do if not before[r] then r.optix = true end end
	-- title and level
	local title = (type(f.TitleContainer) == "table" and f.TitleContainer.TitleText) or (type(f.TitleText) == "table" and f.TitleText) or _G.CharacterFrameTitleText
	if title then
		K.SetFont(title, "head", 15)
		title:SetTextColor(C.text[1], C.text[2], C.text[3])
		-- the game turns the title gold on the other tabs: keep it Optix white
		hooksecurefunc(title, "SetTextColor", function(s, r, g, b)
			if s.optixLift or not (r and r > 0.9 and g and g < 0.92 and b and b < 0.3) then return end
			s.optixLift = true
			s:SetTextColor(C.text[1], C.text[2], C.text[3])
			s.optixLift = false
		end)
	end
	local lvl = _G.CharacterLevelText or (type(f.LevelText) == "table" and f.LevelText)
	if lvl then
		K.SetFont(lvl, "med", 13)
		lvl:SetTextColor(C.text[1], C.text[2], C.text[3])
	end
	Close(_G.CharacterFrameCloseButton or (type(f.CloseButton) == "table" and f.CloseButton))
	for _, n in ipairs(SLOTS) do SkinSlot(_G["Character" .. n .. "Slot"]) end
	for i = 1, 12 do
		local t = _G["CharacterFrameTab" .. i]
		if not t then break end
		SkinTab(t)
	end
	-- the mode tabs down the right side: the game's own look, outlined when not open (as on the professions window)
	if ns.Windows and ns.Windows.SideTab then
		for i = 1, 10 do
			local t = _G["CharacterFrameModeTab" .. i]
			if t then ns.Windows.SideTab(t) end
		end
	end
	-- the arrow that shows and hides the stats pane
	if ns.Windows and ns.Windows.Arrow and _G.CharacterFrameRightPaneToggleButton then
		ns.Windows.Arrow(_G.CharacterFrameRightPaneToggleButton)
	end
	-- the stats / titles / equipment tabs at the top right: outlined icons, the open one lit
	if ns.Windows and ns.Windows.SkinIcon then
		for i = 1, 6 do
			local t = _G["PaperDollSidebarTab" .. i]
			if t then ns.Windows.SkinIcon(t) end
		end
	end
	if PanelTemplates_SetTab then hooksecurefunc("PanelTemplates_SetTab", function(fr) if fr == CharacterFrame then PaintTabs() end end) end
end

local function Keyed(parent, c)
	for k, v in pairs(parent) do if v == c and type(k) == "string" then return true end end
	return false
end

-- a list's rows are made as you scroll: each one styled the moment the game makes or fills it,
-- so a new row never shows the game's art first
local function HookBoxes(f, depth)
	if not f or depth > 6 or not f.GetChildren then return end
	if type(f.ScrollTarget) == "table" and not f.optixBoxHook then
		f.optixBoxHook = true
		if ScrollUtil and ScrollUtil.AddAcquiredFrameCallback then
			pcall(ScrollUtil.AddAcquiredFrameCallback, f, function(_, row)
				C_Timer.After(0, function() pcall(Deep, row, 3) end)
			end, f, true)
		end
		if f.RegisterCallback and type(f.Event) == "table" and f.Event.OnDataRangeChanged then
			pcall(f.RegisterCallback, f, f.Event.OnDataRangeChanged, function()
				for _, row in ipairs({ f.ScrollTarget:GetChildren() }) do pcall(Deep, row, 3) end
			end, f)
		end
	end
	for _, c in ipairs({ f:GetChildren() }) do HookBoxes(c, depth + 1) end
end

function CW.Pass()
	if not CharacterFrame or not CharacterFrame:IsShown() then return end
	pcall(HookBoxes, CharacterFrame, 0)
	local ok, err = pcall(function()
		Frame()
		-- the window's own panes: named, or held under a key. An unnamed, unkeyed frame on it
		-- belongs to another addon (a BiS list docked to its side, say), and is left as it is.
		for _, c in ipairs({ CharacterFrame:GetChildren() }) do
			local n = c.GetName and c:GetName()
			if (n and Ours(c)) or (not n and Keyed(CharacterFrame, c)) then Deep(c, 1) end
		end
		PaintTabs()
	end)
	if not ok and not CW.said then
		CW.said = true
		ns.Print("|cffff6060Character window styling stopped after an error|r (/optix bug to report it): " .. tostring(err))
	end
end

-- the gear choices that open beside a slot (EquipmentFlyoutFrame, outside the window): the Optix
-- navy panel behind them, each choice in a gear-slot well, and the highlight on the slot in Optix blue
local function Flyout()
	local f = _G.EquipmentFlyoutFrame
	if not f then return end
	local bf = f.buttonFrame or _G.EquipmentFlyoutFrameButtons
	if bf and not bf.optixPanel then
		bf.optixPanel = true
		StripAll(bf)
		local before = {}
		for _, r in ipairs({ bf:GetRegions() }) do before[r] = true end
		K:SkinPanel(bf, { accent = A, radius = 8, stars = false, glow = false })
		for _, r in ipairs({ bf:GetRegions() }) do if not before[r] then r.optix = true end end
	end
	if bf and bf.GetRegions then
		-- the game draws its frame pieces as it sizes the panel: keep them off
		for _, r in ipairs({ bf:GetRegions() }) do if IsTex(r) and not r.optix then r:SetAlpha(0) end end
	end
	for _, r in ipairs({ f:GetRegions() }) do
		if IsTex(r) and not r.optix and not r.optixTint then
			r.optixTint = true
			if r.SetDesaturated then r:SetDesaturated(true) end
			r:SetVertexColor(A[1], A[2], A[3], 0.9)
		end
	end
	local hl = f.Highlight or _G.EquipmentFlyoutFrameHighlight
	if hl and hl.GetObjectType and hl:GetObjectType() == "Texture" and not hl.optixTint then
		hl.optixTint = true
		if hl.SetDesaturated then hl:SetDesaturated(true) end
		hl:SetVertexColor(A[1], A[2], A[3], 0.9)
	end
	for i = 1, 40 do
		local b = _G["EquipmentFlyoutFrameButton" .. i]
		if not b then break end
		SkinSlot(b)
	end
end
CW.Flyout = Flyout

local function Init()
	if CW.done or not ns.db or not CharacterFrame then return end
	CW.done = true
	if ns.db.global.characterSkin == false or (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded)("ElvUI") then return end
	-- panes and stat rows are made as they're first shown, so each opening gets a pass
	local function Soon() C_Timer.After(0, CW.Pass) end
	CharacterFrame:HookScript("OnShow", Soon)
	local t = 0
	CharacterFrame:HookScript("OnUpdate", function(_, el)
		t = t + el
		if t > 1 then t = 0; CW.Pass() end
	end)
	for _, fn in ipairs({ "PaperDollFrame_UpdateStats", "ToggleCharacter", "CharacterFrame_ShowSubFrame" }) do
		if _G[fn] then hooksecurefunc(fn, Soon) end
	end
	if CharacterFrame:IsShown() then Soon() end
	-- the gear choices beside a slot
	local function Fly() pcall(Flyout) end
	for _, fn in ipairs({ "EquipmentFlyout_Show", "EquipmentFlyout_DisplayButton", "EquipmentFlyout_UpdateItems" }) do
		if _G[fn] then hooksecurefunc(fn, function() Fly(); C_Timer.After(0, Fly) end) end
	end
	if _G.EquipmentFlyoutFrame then _G.EquipmentFlyoutFrame:HookScript("OnShow", function() C_Timer.After(0, Fly) end) end
end
CW.Init = Init

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() C_Timer.After(0.3, Init) end)
