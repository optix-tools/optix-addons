-- Optix Chat: the look. The game's chat art is moved onto a hidden frame (so the
-- game's fading can't bring it back) and Optix's own drawn underneath: a dark
-- rounded panel, chip tabs, and a rounded edit box. The chat frames themselves
-- are untouched, so docking, moving, and resizing work as before.
local ADDON, ns = ...
local CH = ns.CH
local K = OptixKit
local C = K.C
local S = {}
CH.Skin = S

local Trash = CreateFrame("Frame")
Trash:Hide()

local function Kill(t)
	if type(t) == "table" and t.SetParent and not t.optixKeep then
		t:SetParent(Trash)
		if t.Hide then t:Hide() end
	end
end

-- every texture directly on a frame, except the ones listed
local function KillTextures(f, keep)
	if not (f and f.GetRegions) then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if r.IsObjectType and r:IsObjectType("Texture") and not (keep and keep[r]) and not r.optixOwn then Kill(r) end
	end
end

local function Own(t) t.optixOwn = true return t end

local CHAT_TEXTURES = { "Background", "TopLeftTexture", "BottomLeftTexture", "TopRightTexture", "BottomRightTexture",
	"LeftTexture", "RightTexture", "BottomTexture", "TopTexture" }

local function FontFile()
	return CH.db.font == "optix" and K.FONT.body or nil
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function SkinFrame(f)
	local name = f:GetName()
	if not f.optixBG then
		for _, suffix in ipairs(_G.CHAT_FRAME_TEXTURES or CHAT_TEXTURES) do Kill(_G[name .. suffix]) end
		if f.Background then Kill(f.Background) end
		local bg = CreateFrame("Frame", nil, f)
		bg:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
		bg:SetPoint("TOPLEFT", f, "TOPLEFT", -6, 4)
		bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 6, -6)
		bg.fill = Own(K:Round(bg, "BACKGROUND", "Fill12", 0.024, 0.039, 0.094, 1))
		bg.fill:SetAllPoints()
		bg.glow = Own(bg:CreateTexture(nil, "BACKGROUND", nil, 1))
		bg.glow:SetTexture(K.media .. "Glow.tga")
		bg.glow:SetSize(260, 90)
		bg.glow:SetPoint("CENTER", bg, "TOPRIGHT", -60, -4)
		bg.edge = Own(K:Round(bg, "BORDER", "Edge12", C.edge[1], C.edge[2], C.edge[3], 0.18))
		bg.edge:SetAllPoints()
		f.optixBG = bg
	end
	local a = CH.db.bgAlpha or 0.55
	local bg = f.optixBG
	bg.fill:SetVertexColor(0.024, 0.039, 0.094, a)
	bg.glow:SetVertexColor(CH.ACCENT[1], CH.ACCENT[2], CH.ACCENT[3], 0.12 * math.min(1, a * 1.6))
	bg.edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.08 + 0.18 * a)

	-- the chat font: Outfit at whatever size you picked for the window
	local file, size, flags = f:GetFont()
	if not f.optixFont then f.optixFont = file end
	local want = FontFile() or f.optixFont
	if want and size and file ~= want then f:SetFont(want, size, flags or "") end
	f:SetShadowOffset(1, -1)
	f:SetShadowColor(0, 0, 0, 0.8)

	-- the buttons down the side
	local bf = _G[name .. "ButtonFrame"] or f.buttonFrame
	if bf then
		KillTextures(bf)
		if bf.Background then Kill(bf.Background) end
	end
end

---------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------
local function IsSelected(f)
	if not f.isDocked then return true end
	if FCFDock_GetSelectedWindow and GENERAL_CHAT_DOCK then
		return FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK) == f
	end
	return f == CH.Current()
end

local function SkinTab(f)
	local tab = _G[f:GetName() .. "Tab"]
	if not tab then return end
	local text = tab.Text or _G[tab:GetName() .. "Text"] or (tab.GetFontString and tab:GetFontString())
	if not tab.optixChip then
		local keep = {}
		if tab.glow then keep[tab.glow] = true end
		if tab.conversationIcon then keep[tab.conversationIcon] = true end
		KillTextures(tab, keep)
		for _, k in ipairs({ "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight",
			"HighlightLeft", "HighlightMiddle", "HighlightRight", "SelectedLeft", "SelectedMiddle", "SelectedRight" }) do
			Kill(tab[k]); Kill(_G[tab:GetName() .. k])
		end
		if tab.GetHighlightTexture then Kill(tab:GetHighlightTexture()) end
		local chip = CreateFrame("Frame", nil, tab)
		chip:SetFrameLevel(math.max(0, tab:GetFrameLevel() - 1))
		chip:SetHeight(20)
		if text then
			chip:SetPoint("LEFT", text, "LEFT", -10, 0)
			chip:SetPoint("RIGHT", text, "RIGHT", 10, 0)
		else
			chip:SetPoint("LEFT", 4, -2)
			chip:SetPoint("RIGHT", -4, -2)
		end
		chip.fill = Own(K:Round(chip, "BACKGROUND", "Pill", 1, 1, 1, 1))
		chip.fill:SetAllPoints()
		chip.edge = Own(K:Round(chip, "BORDER", "PillEdge", 1, 1, 1, 1))
		chip.edge:SetAllPoints()
		tab.optixChip = chip
		if tab.glow then
			tab.glow:SetTexture(K.media .. "Glow.tga")
			tab.glow:ClearAllPoints()
			tab.glow:SetPoint("TOPLEFT", chip, "TOPLEFT", -6, 6)
			tab.glow:SetPoint("BOTTOMRIGHT", chip, "BOTTOMRIGHT", 6, -6)
			tab.glow:SetVertexColor(CH.ACCENT[1], CH.ACCENT[2], CH.ACCENT[3], 0.8)
		end
		tab:HookScript("OnEnter", function() tab.optixHover = true; S.PaintTab(f) end)
		tab:HookScript("OnLeave", function() tab.optixHover = false; S.PaintTab(f) end)
	end
	if text and CH.db.font == "optix" then
		local _, size = text:GetFont()
		text:SetFont(K.FONT.med, math.max(11, math.min(14, size or 12)), "")
	end
	S.PaintTab(f)
end

function S.PaintTab(f)
	local tab = _G[f:GetName() .. "Tab"]
	local chip = tab and tab.optixChip
	if not chip then return end
	local on, a = IsSelected(f), CH.ACCENT
	if on then
		chip.fill:SetVertexColor(a[1], a[2], a[3], 0.28)
		chip.edge:SetVertexColor(a[1], a[2], a[3], 0.6)
	elseif tab.optixHover then
		chip.fill:SetVertexColor(1, 1, 1, 0.08)
		chip.edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.3)
	else
		chip.fill:SetVertexColor(0.024, 0.039, 0.094, 0.6)
		chip.edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.16)
	end
end

function S.PaintTabs()
	if not CH.db.skin then return end
	for _, f in ipairs(CH.Frames()) do S.PaintTab(f) end
end

---------------------------------------------------------------------------
-- Edit box
---------------------------------------------------------------------------
local function PlaceEdit(f, eb)
	if CH.db.mode == "window" then return end
	if not CH.db.editTop then
		if eb.optixMoved then
			eb:ClearAllPoints()
			eb:SetPoint("TOPLEFT", f, "BOTTOMLEFT", -5, -2)
			eb:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 5, -2)
			eb.optixMoved = nil
		end
		return
	end
	eb:ClearAllPoints()
	eb:SetPoint("BOTTOMLEFT", f, "TOPLEFT", -5, 26)
	eb:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 5, 26)
	eb.optixMoved = true
end

local function PaintEdit(eb)
	local box = eb.optixBox
	if not box then return end
	local a = CH.ACCENT
	if eb:HasFocus() then
		box.fill:SetVertexColor(0.024, 0.039, 0.094, 0.92)
		box.edge:SetVertexColor(a[1], a[2], a[3], 0.65)
	else
		box.fill:SetVertexColor(0.024, 0.039, 0.094, 0.75)
		box.edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.2)
	end
end

function S.SkinEdit(f)
	local eb = _G[f:GetName() .. "EditBox"] or f.editBox
	if not eb then return end
	if not eb.optixBox then
		KillTextures(eb)
		for _, k in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight", "focusLeft", "focusMid", "focusRight" }) do
			Kill(eb[k]); Kill(_G[eb:GetName() .. k])
		end
		local box = CreateFrame("Frame", nil, eb)
		box:SetFrameLevel(math.max(0, eb:GetFrameLevel() - 1))
		box:SetPoint("TOPLEFT", 4, -3)
		box:SetPoint("BOTTOMRIGHT", -4, 3)
		box.fill = Own(K:Round(box, "BACKGROUND", "Fill8", 1, 1, 1, 1))
		box.fill:SetAllPoints()
		box.edge = Own(K:Round(box, "BORDER", "Edge8", 1, 1, 1, 1))
		box.edge:SetAllPoints()
		eb.optixBox = box
		eb:HookScript("OnEditFocusGained", PaintEdit)
		eb:HookScript("OnEditFocusLost", PaintEdit)
		eb:HookScript("OnShow", function(s)
			PaintEdit(s)
			if CH.db.mode == "window" then if eb.optixBox then eb.optixBox:Hide() end return end
			if CH.db.skin then PlaceEdit(f, s) end
		end)
	end
	-- in the Optix window the box and its label ("Guild:", "Tell Zell:") match the chat text
	local win = CH.db.mode == "window"
	if win or CH.db.font == "optix" then
		local file = CH.db.font == "optix" and K.FONT.body or (STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF")
		local _, size = eb:GetFont()
		if win then size = CH.db.fontSize or 13 end
		eb:SetFont(file, size or 14, "")
		eb:SetShadowOffset(1, -1)
		eb:SetShadowColor(0, 0, 0, 0.85)
		for _, fs in ipairs({ eb.header or _G[eb:GetName() .. "Header"], eb.headerSuffix or _G[eb:GetName() .. "HeaderSuffix"], eb.prompt }) do
			if fs and fs.SetFont then
				local _, hs = fs:GetFont()
				fs:SetFont(file, win and size or (hs or 14), "")
				fs:SetShadowOffset(1, -1)
				fs:SetShadowColor(0, 0, 0, 0.85)
			end
		end
	end
	PlaceEdit(f, eb)
	PaintEdit(eb)
end

---------------------------------------------------------------------------
-- Buttons beside the chat
---------------------------------------------------------------------------
local BUTTONS = { "ChatFrameMenuButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton",
	"ChatFrameToggleVoiceMuteButton", "QuickJoinToastButton", "TextToSpeechButton", "TextToSpeechButtonFrame" }

local function Buttons()
	local hide = CH.db.hideButtons and CH.db.skin
	local list = {}
	for _, n in ipairs(BUTTONS) do if _G[n] then list[#list + 1] = _G[n] end end
	for _, f in ipairs(CH.Frames()) do
		local bf = _G[f:GetName() .. "ButtonFrame"] or f.buttonFrame
		if bf then list[#list + 1] = bf end
	end
	for _, b in ipairs(list) do
		if not b.optixHook and b.HookScript then
			b.optixHook = true
			b:HookScript("OnShow", function(s) if CH.db.hideButtons and CH.db.skin then s:Hide() end end)
		end
		if hide then b:Hide() elseif b.optixHidden then b:Show() end
		b.optixHidden = hide or nil
	end
end

---------------------------------------------------------------------------
-- The Copy chip, shown while you point at a chat window
---------------------------------------------------------------------------
local function CopyChip(f)
	if f.optixCopy then return f.optixCopy end
	local b = K:Chip(f, "Copy", function() CH.Copy.Show(f) end, CH.ACCENT, nil, 18)
	b.text:SetFont(K.FONT.med, 11, "")
	b:SetWidth(46)
	b:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 0)
	b:SetFrameStrata(f:GetFrameStrata())
	b:SetFrameLevel(f:GetFrameLevel() + 8)
	b:SetAlpha(0)
	f.optixCopy = b
	return b
end

local hover = CreateFrame("Frame")
local acc = 0
hover:SetScript("OnUpdate", function(_, el)
	acc = acc + el
	if acc < 0.15 then return end
	acc = 0
	if not CH.db.copyButton then return end
	for _, f in ipairs(CH.Frames()) do
		local b = f.optixCopy
		if b then
			local over = f:IsVisible() and (MouseIsOver(f) or b:IsMouseOver())
			b:SetAlpha(over and 1 or 0)
			b:EnableMouse(over and true or false)
		end
	end
end)

---------------------------------------------------------------------------
function S.All()
	local db = CH.db
	if db.mode == "window" then
		for _, f in ipairs(CH.Frames()) do S.SkinEdit(f) end
		return
	end
	for _, f in ipairs(CH.Frames()) do
		if db.skin then
			SkinFrame(f)
			SkinTab(f)
			S.SkinEdit(f)
		end
		if f.optixBG then f.optixBG:SetShown(db.skin and true or false) end
		if db.copyButton then CopyChip(f) elseif f.optixCopy then f.optixCopy:SetAlpha(0); f.optixCopy:EnableMouse(false) end
	end
	Buttons()
end

function S.Init()
	S.All()
	for _, fn in ipairs({ "FCF_Tab_OnClick", "FCFDock_SelectWindow", "FCF_DockFrame", "FCF_UnDockFrame",
		"FCF_DockUpdate", "FCFTab_UpdateColors", "FCF_StartAlertFlash", "FCF_StopAlertFlash" }) do
		if type(_G[fn]) == "function" then hooksecurefunc(fn, S.PaintTabs) end
	end
	for _, fn in ipairs({ "FCF_OpenTemporaryWindow", "FCF_OpenNewWindow", "FCF_SetWindowAlpha" }) do
		if type(_G[fn]) == "function" then hooksecurefunc(fn, function() S.All() end) end
	end
	if type(FCF_SetChatWindowFontSize) == "function" then
		hooksecurefunc("FCF_SetChatWindowFontSize", function() S.All() end)
	end
end
