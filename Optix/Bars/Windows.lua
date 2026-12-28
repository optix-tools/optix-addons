-- Optix Bars: the game's other windows in the Optix night-sky look, the same way as the
-- character window: professions, the spellbook, talents, friends and guild, vendors, mail,
-- trainers, crafting, inspect, achievements, collections, dungeon finder, macros, trade,
-- flight maps, and books. They stay the game's own windows (every tab,
-- button, and list works as before, and other addons that attach to them keep working);
-- only the art changes: parchment, stone, and gilded borders give way to the night sky,
-- icon buttons get rounded wells, tabs become chips, bars go flat, and dark text written
-- for parchment turns light.
-- Off under General in /optix bars (then /reload).
local ADDON, root = ...
local ns = root.Bars
local WS = {}
ns.Windows = WS

local K = OptixKit
local C = K.C
local A = C.blue
local floor = math.floor

-- window frame name -> the addon that brings it (nil: always there)
local WINDOWS = {
	{ "ProfessionsBookFrame", "Blizzard_ProfessionsBook" },
	{ "SpellBookFrame" },
	{ "PlayerSpellsFrame", "Blizzard_PlayerSpells" },
	{ "PlayerTalentFrame", "Blizzard_TalentUI" },
	{ "TalentFrame", "Blizzard_TalentUI" },
	{ "ClassTalentFrame", "Blizzard_ClassTalentUI" },
	{ "FriendsFrame" },
	{ "MerchantFrame" },
	{ "MailFrame" },
	{ "OpenMailFrame" },
	{ "ClassTrainerFrame", "Blizzard_TrainerUI" },
	{ "TradeSkillFrame", "Blizzard_TradeSkillUI" },
	{ "CraftFrame", "Blizzard_CraftUI" },
	{ "ProfessionsFrame", "Blizzard_Professions" },
	{ "InspectFrame", "Blizzard_InspectUI" },
	{ "GuildFrame", "Blizzard_GuildUI" },
	{ "CommunitiesFrame", "Blizzard_Communities" },
	{ "AchievementFrame", "Blizzard_AchievementUI" },
	{ "CollectionsJournal", "Blizzard_Collections" },
	{ "PVEFrame" },
	{ "LFGParentFrame" },
	{ "HonorFrame" },
	{ "DressUpFrame" },
	{ "MacroFrame", "Blizzard_MacroUI" },
	{ "TradeFrame" },
	{ "TaxiFrame" },
	{ "ItemTextFrame" },
	{ "TabardFrame" },
	{ "PetStableFrame" },
	{ "EncounterJournal", "Blizzard_EncounterJournal" },
	{ "WeeklyRewardsFrame", "Blizzard_WeeklyRewards" },
}

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------
local function Mine(t) t.optix = true return t end
local function IsTex(r) return type(r) == "table" and r.IsObjectType and r:IsObjectType("Texture") end
local function IsFS(r) return type(r) == "table" and r.IsObjectType and r:IsObjectType("FontString") end
local function Off(x) if type(x) == "table" and x.SetAlpha then x:SetAlpha(0) end end
local function Atlas(r) local ok, a = pcall(r.GetAtlas, r); return ok and a or nil end
local function TexFile(r) local ok, t = pcall(r.GetTexture, r); return ok and t or nil end
local function Size(r) local ok, w, h = pcall(r.GetSize, r); if ok then return w or 0, h or 0 end return 0, 0 end

-- other addons' frames docked on these windows are left alone
local THEIRS = { "^Optix", "^FLB", "^ForeverLeveling", "^GearQuest", "^Pawn", "^Atlas", "^Questie", "^TomTom", "^Details",
	"^DBM", "^Leatrix", "^Titan", "^Auctionator", "^Bagnon", "^BagBrother", "^LibDB", "^AceGUI", "^RareScanner", "^Attune",
	"^GatherMate", "^Socialite", "^MapWise", "^OpenMap", "^LOF", "^LayerSwap", "^QuestPilot", "^ShortestPath", "^DoesItDie" }
local function Theirs(n)
	if not n then return false end
	for _, p in ipairs(THEIRS) do if n:match(p) then return true end end
	return false
end
local function Keyed(parent, c)
	for k, v in pairs(parent) do if v == c and type(k) == "string" then return true end end
	return false
end
-- one of the game's own pieces of this window: named (and not another addon's), or held under a key
local function Ours(parent, c)
	local n = c.GetName and c:GetName()
	if n then return not Theirs(n) end
	return Keyed(parent, c)
end

---------------------------------------------------------------------------
-- Text written for parchment: dark ink turns light
---------------------------------------------------------------------------
local function Dark(r, g, b) return r and g and b and (r + g + b) < 1.2 end
local function Ink(fs)
	if fs.optixInk then return end
	fs.optixInk = true
	local function lift(s, r, g, b, a)
		if s.optixLifting or not Dark(r, g, b) then return end
		s.optixLifting = true
		s:SetTextColor(C.body[1], C.body[2], C.body[3], a or 1)
		s.optixLifting = false
	end
	hooksecurefunc(fs, "SetTextColor", lift)
	local r, g, b, a = fs:GetTextColor()
	lift(fs, r, g, b, a)
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
-- the art layers of a frame: background and border always; big artwork too (parchment,
-- book pages, class backdrops), never talent branches and arrows or anything small
local KEEP = { "Branch", "Arrow", "Icon", "icon", "Highlight", "Glow", "Flash", "Shine", "Cooldown", "Check" }
local function Keep(r)
	local n = r.GetName and r:GetName()
	if n then for _, k in ipairs(KEEP) do if n:find(k, 1, true) then return true end end end
	return false
end
local function StripArt(f, big)
	if not (f and f.GetRegions) then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if IsTex(r) and not r.optix and not Keep(r) then
			local layer = r:GetDrawLayer()
			if layer == "BACKGROUND" or layer == "BORDER" then
				r:SetAlpha(0)
			elseif big and layer == "ARTWORK" then
				local w, h = Size(r)
				if w >= 180 or h >= 180 then r:SetAlpha(0) end
			end
		elseif IsFS(r) then
			Ink(r)
		end
	end
end
local function StripAll(f)
	if not (f and f.GetRegions) then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if IsTex(r) and not r.optix then r:SetAlpha(0) end
	end
end

-- a window-wide list of decorations by atlas or file, off wherever they are
local CHROME_ATLAS = { "^UI%-Frame", "^_UI%-Frame", "^UI%-Character%-Info", "^common%-insideframe", "^Professions%-",
	"^spellbook%-", "^Spellbook%-", "^talents%-background", "^Talent%-", "^collections%-background", "^UI%-HUD%-", "^Options_",
	"^ui%-frame", "^ClassTrainer", "^Tradeskill", "^QuestLog", "^parchment", "^Parchment", "^BookPage" }
local CHROME_FILE = { "Parchment", "BookFrame", "Spellbook%-Page", "SpellBook%-SkillLineTab", "UI%-Quickslot", "UI%-EmptySlot",
	"Spellbook%-Parts", "UI%-Character%-General", "UI%-Panel%-Button", "UI%-DialogBox", "PaperDollInfoFrame", "UI%-TalentFrame",
	"UI%-TrainerFrame", "UI%-TradeSkill", "UI%-MerchantFrame", "UI%-FriendsFrame", "UI%-HonorFrame", "Inbox", "UI%-Macro",
	"UI%-ProfessionsBook", "Professions" }
local function Chrome(r)
	local a = Atlas(r)
	if a then for _, p in ipairs(CHROME_ATLAS) do if a:match(p) then return true end end end
	local t = TexFile(r)
	if type(t) == "string" then for _, p in ipairs(CHROME_FILE) do if t:match(p) then return true end end end
	return false
end
local function Decor(f)
	if not (f and f.GetRegions) then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if IsTex(r) and not r.optix and not Keep(r) and r:GetDrawLayer() ~= "HIGHLIGHT" and Chrome(r) then r:SetAlpha(0) end
	end
end

-- an icon button (a spell, a profession, a reward): a dark rounded well under the icon
local function IconOf(b)
	local n = b.GetName and b:GetName()
	for _, i in ipairs({ b.icon, b.Icon, b.IconTexture, n and _G[n .. "IconTexture"], n and _G[n .. "Icon"] }) do
		if IsTex(i) then return i end
	end
end
local function SkinIcon(b)
	if b.optixIcon then return end
	local icon = IconOf(b)
	if not icon then return end
	local w, h = Size(icon)
	if w < 14 or w > 72 or math.abs(w - h) > 4 then return end
	b.optixIcon = true
	for _, r in ipairs({ b:GetRegions() }) do
		if IsTex(r) and r ~= icon and not r.optix and not Keep(r) then
			local layer = r:GetDrawLayer()
			if layer == "BACKGROUND" or layer == "BORDER" or Chrome(r) then r:SetAlpha(0) end
		end
	end
	local nt = b.GetNormalTexture and b:GetNormalTexture()
	if nt and nt ~= icon and TexFile(nt) ~= TexFile(icon) then nt:SetAlpha(0) end
	local n = b.GetName and b:GetName()
	Off(n and _G[n .. "SlotFrame"]); Off(b.SlotFrame); Off(b.SlotBorder); Off(b.BorderFrame)
	local well = Mine(b:CreateTexture(nil, "BACKGROUND", nil, -7))
	well:SetTexture(K.media .. "Fill8.tga")
	if well.SetTextureSliceMargins then well:SetTextureSliceMargins(8, 8, 8, 8) end
	well:SetVertexColor(1, 1, 1, 0.06)
	well:SetPoint("TOPLEFT", icon, "TOPLEFT", -2, 2)
	well:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 2, -2)
	local edge = Mine(b:CreateTexture(nil, "OVERLAY", nil, 6))
	edge:SetTexture(K.media .. "Edge8.tga")
	if edge.SetTextureSliceMargins then edge:SetTextureSliceMargins(8, 8, 8, 8) end
	edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.32)
	edge:SetAllPoints(well)
	b:HookScript("OnEnter", function() edge:SetVertexColor(A[1], A[2], A[3], 0.7) end)
	b:HookScript("OnLeave", function() edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.32) end)
end

-- a progress bar (profession skill, reputation, experience): a flat Optix bar in a well
local function SkinBar(s)
	if s.optixBar then return end
	s.optixBar = true
	for _, r in ipairs({ s:GetRegions() }) do
		if IsTex(r) and r ~= s:GetStatusBarTexture() and not r.optix then r:SetAlpha(0) end
		if IsFS(r) then K.SetFont(r, "med", 11); r:SetTextColor(C.text[1], C.text[2], C.text[3]) end
	end
	for _, c in ipairs({ s:GetChildren() }) do
		if not (c.IsObjectType and c:IsObjectType("Button")) then StripAll(c) end
		if c.GetRegions then for _, r in ipairs({ c:GetRegions() }) do if IsFS(r) then K.SetFont(r, "med", 11); r:SetTextColor(C.text[1], C.text[2], C.text[3]) end end end
	end
	local r, g, b = s:GetStatusBarColor()
	s:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	-- the bar keeps the color the game gives it, a little softened
	if r then s:SetStatusBarColor(r * 0.8 + 0.1, g * 0.8 + 0.1, b * 0.8 + 0.1) else s:SetStatusBarColor(A[1], A[2], A[3]) end
	-- the game sets its own bar art again as it updates: keep it flat
	hooksecurefunc(s, "SetStatusBarTexture", function(self)
		if self.optixSetting then return end
		self.optixSetting = true
		self:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		self.optixSetting = false
	end)
	local well = Mine(K:Round(s, "BACKGROUND", "Fill8", 1, 1, 1, 0.07, -7))
	well:SetPoint("TOPLEFT", -2, 2)
	well:SetPoint("BOTTOMRIGHT", 2, -2)
	local edge = Mine(K:Round(s, "OVERLAY", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.3, 7))
	edge:SetAllPoints(well)
end

-- a search or text box
local function SkinEdit(e)
	if e.optixEdit then return end
	e.optixEdit = true
	StripAll(e)
	for _, k in ipairs({ "Left", "Middle", "Right", "Mid" }) do Off(e[k]) end
	local well = Mine(K:Round(e, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.8, -7))
	well:SetPoint("TOPLEFT", -4, 0)
	well:SetPoint("BOTTOMRIGHT", 2, 0)
	local edge = Mine(K:Round(e, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.2, 7))
	edge:SetAllPoints(well)
	for _, r in ipairs({ e:GetRegions() }) do if IsTex(r) and (r == e.searchIcon or r == e.SearchIcon) then r:SetAlpha(0.7) end end
	if e.searchIcon then e.searchIcon:SetAlpha(0.7) end
end

-- a tab: a rounded chip, lit when it's the open one
local function SkinTab(t)
	if not t or t.optixTab then return end
	t.optixTab = true
	StripArt(t)
	for _, k in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive", "LeftHighlight", "MiddleHighlight",
		"RightHighlight", "LeftDisabled", "MiddleDisabled", "RightDisabled", "TabBg", "Background" }) do Off(t[k]) end
	local name = t:GetName()
	if name then
		for _, k in ipairs({ "Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled", "HighlightTexture" }) do Off(_G[name .. k]) end
	end
	local ht = t.GetHighlightTexture and t:GetHighlightTexture()
	if ht then ht:SetAlpha(0) end
	local bg = Mine(K:Round(t, "BACKGROUND", "Fill8", 1, 1, 1, 0.04, -7))
	bg:SetPoint("TOPLEFT", 3, -3)
	bg:SetPoint("BOTTOMRIGHT", -3, 3)
	local edge = Mine(K:Round(t, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.18, 7))
	edge:SetAllPoints(bg)
	t.optixBg, t.optixEdge = bg, edge
	local fs = t.GetFontString and t:GetFontString() or (type(t.Text) == "table" and t.Text)
	if fs and fs.SetFont then K.SetFont(fs, "med", 12) end
	t:HookScript("OnEnter", function(s) if not s.optixOn then s.optixBg:SetVertexColor(1, 1, 1, 0.08) end end)
	t:HookScript("OnLeave", function(s) WS.PaintTab(s) end)
end

function WS.PaintTab(t)
	if not t.optixBg then return end
	local on = t.optixOn
	t.optixBg:SetVertexColor(on and A[1] or 1, on and A[2] or 1, on and A[3] or 1, on and 0.28 or 0.04)
	t.optixEdge:SetVertexColor(on and A[1] or C.edge[1], on and A[2] or C.edge[2], on and A[3] or C.edge[3], on and 0.6 or 0.18)
end

-- the tabs of a window: Name..Tab1.., or its Tabs list
local function Tabs(f)
	local list, name = {}, f:GetName()
	if name then
		for i = 1, 16 do
			local t = _G[name .. "Tab" .. i]
			if not t then break end
			list[#list + 1] = t
		end
	end
	if type(f.Tabs) == "table" then
		for _, t in pairs(f.Tabs) do if type(t) == "table" and t.GetObjectType then list[#list + 1] = t end end
	end
	if type(f.TabSystem) == "table" and f.TabSystem.GetChildren then
		for _, t in ipairs({ f.TabSystem:GetChildren() }) do list[#list + 1] = t end
	end
	return list
end

local function PaintTabs(f)
	local sel = f.selectedTab or (PanelTemplates_GetSelectedTab and PanelTemplates_GetSelectedTab(f))
	for i, t in ipairs(f.optixTabs or {}) do
		local on
		if sel ~= nil then on = (sel == i or sel == (t.GetID and t:GetID()))
		elseif type(t.isSelected) == "boolean" then on = t.isSelected
		elseif type(t.IsSelected) == "function" then local ok, v = pcall(t.IsSelected, t); on = ok and v end
		t.optixOn = on and true or false
		WS.PaintTab(t)
	end
end

-- the close button: the Optix one's look over the game's (clicks still go to the game's)
local function Close(b)
	if not b or b.optixClose then return end
	b.optixClose = true
	StripAll(b)
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then t:SetAlpha(0) end
	end
	local look = K:CloseButton(b, 22)
	look:SetPoint("CENTER")
	look:EnableMouse(false)
	look:SetFrameLevel(b:GetFrameLevel() + 1)
	for _, r in ipairs({ look:GetRegions() }) do r.optix = true end
	b:HookScript("OnEnter", function() local x = look:GetScript("OnEnter"); if x then x(look) end end)
	b:HookScript("OnLeave", function() local x = look:GetScript("OnLeave"); if x then x(look) end end)
end

-- the game's red square buttons (maximize, minimize): quieter, in the Optix blue-grey
local function Quiet(b)
	if b.optixQuiet then return end
	local a = false
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture" }) do
		local t = b[fn] and b[fn](b)
		local at = t and Atlas(t)
		if at and at:match("^RedButton") then a = true end
	end
	if not a then return end
	b.optixQuiet = true
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then
			if t.SetDesaturated then t:SetDesaturated(true) end
			t:SetVertexColor(0.55, 0.65, 0.85)
		end
	end
end

-- the game's standard buttons (Filter, Create, Accept): a rounded Optix button over them
local PANEL = { "RedButton", "UI%-Panel%-Button", "UI%-DialogBox%-Button", "UIPanelButton" }
local function ArtMatch(t, list)
	if not IsTex(t) then return false end
	local a, f = Atlas(t), TexFile(t)
	for _, p in ipairs(list) do
		if (a and a:match(p)) or (type(f) == "string" and f:match(p)) then return true end
	end
	return false
end
local function Label(b)
	local fs = b.GetFontString and b:GetFontString()
	if IsFS(fs) then return fs end
	if IsFS(b.Text) then return b.Text end
	local n = b.GetName and b:GetName()
	if n and IsFS(_G[n .. "Text"]) then return _G[n .. "Text"] end
end
local function PaintButton(b)
	if not b.optixBg then return end
	local on = b:IsEnabled()
	local hot = on and b.optixHot
	b.optixBg:SetVertexColor(A[1], A[2], A[3], not on and 0.06 or hot and 0.34 or 0.2)
	b.optixEdge:SetVertexColor(A[1], A[2], A[3], not on and 0.12 or hot and 0.7 or 0.36)
	local fs = Label(b)
	if fs then
		if on then fs:SetTextColor(C.text[1], C.text[2], C.text[3]) else fs:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end
	end
end
local function SkinButton(b)
	if b.optixButton then return true end
	local n = b.GetName and b:GetName()
	local parts = (IsTex(b.Left) and IsTex(b.Right)) or (n and IsTex(_G[n .. "Left"]) and IsTex(_G[n .. "Right"]))
	local art = ArtMatch(b.GetNormalTexture and b:GetNormalTexture(), PANEL) or ArtMatch(b.Left, PANEL) or ArtMatch(n and _G[n .. "Left"], PANEL)
	if not (parts or art) or not Label(b) or IconOf(b) then return false end
	b.optixButton = true
	for _, k in ipairs({ "Left", "Middle", "Right", "Center" }) do Off(b[k]); Off(n and _G[n .. k]) end
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then t:SetAlpha(0) end
	end
	for _, r in ipairs({ b:GetRegions() }) do if IsTex(r) and not r.optix then r:SetAlpha(0) end end
	b.optixBg = Mine(K:Round(b, "BACKGROUND", "Fill8", A[1], A[2], A[3], 0.2, -7))
	b.optixBg:SetPoint("TOPLEFT", 1, -1)
	b.optixBg:SetPoint("BOTTOMRIGHT", -1, 1)
	b.optixEdge = Mine(K:Round(b, "BORDER", "Edge8", A[1], A[2], A[3], 0.36, 7))
	b.optixEdge:SetAllPoints(b.optixBg)
	local fs = Label(b)
	if fs then K.SetFont(fs, "med", 12) end
	b:HookScript("OnEnter", function(s) s.optixHot = true; PaintButton(s) end)
	b:HookScript("OnLeave", function(s) s.optixHot = false; PaintButton(s) end)
	b:HookScript("OnEnable", PaintButton)
	b:HookScript("OnDisable", PaintButton)
	PaintButton(b)
	return true
end

-- a check box: a small rounded well, the check in Optix blue
local function SkinCheck(b)
	if b.optixCheck then return end
	b.optixCheck = true
	local nt = b.GetNormalTexture and b:GetNormalTexture()
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then t:SetAlpha(0) end
	end
	local box = Mine(K:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 0.07, -7))
	box:SetPoint("TOPLEFT", nt or b, "TOPLEFT", 4, -4)
	box:SetPoint("BOTTOMRIGHT", nt or b, "BOTTOMRIGHT", -4, 4)
	local edge = Mine(K:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.4, 7))
	edge:SetAllPoints(box)
	b:HookScript("OnEnter", function() edge:SetVertexColor(A[1], A[2], A[3], 0.8) end)
	b:HookScript("OnLeave", function() edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.4) end)
	local ct = b.GetCheckedTexture and b:GetCheckedTexture()
	if ct then
		if ct.SetDesaturated then ct:SetDesaturated(true) end
		ct:SetVertexColor(math.min(1, A[1] * 1.3), math.min(1, A[2] * 1.3), math.min(1, A[3] * 1.3))
	end
	for _, r in ipairs({ b:GetRegions() }) do if IsFS(r) then Ink(r) end end
end

-- scroll bars: a slim track and a rounded thumb; the arrows go quiet
local function QuietArrows(b)
	if type(b) ~= "table" or not b.GetRegions or b.optixArrow then return end
	b.optixArrow = true
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then
			if t.SetDesaturated then t:SetDesaturated(true) end
			t:SetVertexColor(0.62, 0.74, 0.92, 0.8)
		end
	end
	for _, r in ipairs({ b:GetRegions() }) do
		if IsTex(r) and not r.optix then
			local layer = r:GetDrawLayer()
			if layer == "BACKGROUND" or layer == "BORDER" then r:SetAlpha(0)
			elseif r.SetDesaturated then r:SetDesaturated(true); r:SetVertexColor(0.62, 0.74, 0.92, 0.8) end
		end
	end
	local ht = b.GetHighlightTexture and b:GetHighlightTexture()
	if ht then ht:SetAlpha(0.3) end
end
local function Rail(f)
	local r = Mine(K:Round(f, "BACKGROUND", "Fill8", 1, 1, 1, 0.05, -7))
	r:SetPoint("TOP", 0, 0)
	r:SetPoint("BOTTOM", 0, 0)
	r:SetWidth(8)
	return r
end
local function SkinScroll(f)
	if f.optixScroll then return end
	f.optixScroll = true
	local n = f.GetName and f:GetName()
	if f:GetObjectType() == "Slider" then
		local th = f.GetThumbTexture and f:GetThumbTexture()
		for _, r in ipairs({ f:GetRegions() }) do if IsTex(r) and r ~= th then r:SetAlpha(0) end end
		if th then
			th:SetTexture(K.media .. "Fill8.tga")
			if th.SetTextureSliceMargins then th:SetTextureSliceMargins(8, 8, 8, 8) end
			th:SetTexCoord(0, 1, 0, 1)
			th:SetVertexColor(A[1], A[2], A[3], 0.55)
			th:SetWidth(8)
		end
		Rail(f)
	else
		local track = type(f.Track) == "table" and f.Track or f
		local thumb = (type(f.Thumb) == "table" and f.Thumb) or (type(track.Thumb) == "table" and track.Thumb)
		StripAll(track)
		if f ~= track then StripAll(f) end
		Rail(track)
		if thumb and thumb.GetRegions then
			StripAll(thumb)
			for _, k in ipairs({ "Begin", "Middle", "End" }) do Off(thumb[k]) end
			local t = Mine(K:Round(thumb, "ARTWORK", "Fill8", A[1], A[2], A[3], 0.55, 2))
			t:SetPoint("TOP", 0, -1)
			t:SetPoint("BOTTOM", 0, 1)
			t:SetWidth(8)
			if thumb.HookScript then
				thumb:HookScript("OnEnter", function() t:SetVertexColor(A[1], A[2], A[3], 0.85) end)
				thumb:HookScript("OnLeave", function() t:SetVertexColor(A[1], A[2], A[3], 0.55) end)
			end
		end
	end
	for _, k in ipairs({ "Back", "Forward", "ScrollUpButton", "ScrollDownButton", "UpButton", "DownButton" }) do
		QuietArrows(f[k])
		QuietArrows(n and _G[n .. k])
	end
	if f.GetChildren then
		for _, c in ipairs({ f:GetChildren() }) do
			if c.IsObjectType and c:IsObjectType("Button") then QuietArrows(c) end
		end
	end
end

-- a list row or a category header (the gold bars): its wide art gives way to a quiet
-- band with an Optix-blue edge on the left; the selected row is lit blue, not gold
local function Wide(r)
	local w, h = Size(r)
	return w >= 90 and w >= 3 * h
end
local SELECTED = { "Selected", "SelectedTexture", "SelectedOverlay", "SelectedHighlight", "selectedTex" }
local function IsSelected(b, r)
	for _, k in ipairs(SELECTED) do if b[k] == r then return true end end
	return false
end
local function SkinRow(b)
	if b.optixRow then return end
	local ht = b.GetHighlightTexture and b:GetHighlightTexture()
	local nt = b.GetNormalTexture and b:GetNormalTexture()
	local wide = nt and Wide(nt)
	for _, r in ipairs({ b:GetRegions() }) do
		if IsTex(r) and not r.optix and not Keep(r) and r ~= ht and r:GetDrawLayer() ~= "HIGHLIGHT" and not IsSelected(b, r) and Wide(r) then wide = true end
	end
	b.optixRow = true
	for _, k in ipairs(SELECTED) do
		local t = b[k]
		if IsTex(t) then
			if t.SetDesaturated then t:SetDesaturated(true) end
			t:SetVertexColor(A[1], A[2], A[3], 0.5)
		end
	end
	if ht and Wide(ht) then
		if ht.SetDesaturated then ht:SetDesaturated(true) end
		ht:SetVertexColor(A[1], A[2], A[3], 0.35)
	end
	if not wide or not Label(b) then return end
	for _, r in ipairs({ b:GetRegions() }) do
		if IsTex(r) and not r.optix and not Keep(r) and r ~= ht and r:GetDrawLayer() ~= "HIGHLIGHT" and not IsSelected(b, r) and Wide(r) then r:SetAlpha(0) end
	end
	if nt and Wide(nt) then nt:SetAlpha(0) end
	local pt = b.GetPushedTexture and b:GetPushedTexture()
	if pt and Wide(pt) then pt:SetAlpha(0) end
	local band = Mine(K:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 0.05, -7))
	band:SetPoint("TOPLEFT", 0, -1)
	band:SetPoint("BOTTOMRIGHT", 0, 1)
	local bar = Mine(b:CreateTexture(nil, "BORDER", nil, 6))
	bar:SetColorTexture(A[1], A[2], A[3], 0.75)
	bar:SetPoint("TOPLEFT", 0, -3)
	bar:SetPoint("BOTTOMLEFT", 0, 3)
	bar:SetWidth(2)
end

-- the profession book's sections (each profession) get a card, so they read apart
local function Card(f)
	if f.optixCard then return end
	f.optixCard = true
	local c = Mine(K:Round(f, "BACKGROUND", "Fill12", 1, 1, 1, 0.035, -8))
	c:SetPoint("TOPLEFT", -10, 8)
	c:SetPoint("BOTTOMRIGHT", 10, -8)
	local e = Mine(K:Round(f, "BORDER", "Edge12", C.edge[1], C.edge[2], C.edge[3], 0.22, -8))
	e:SetAllPoints(c)
end

local MODEL = { Model = true, PlayerModel = true, DressUpModel = true, ModelScene = true, CinematicModel = true, TabardModel = true }

---------------------------------------------------------------------------
-- Walking a window
---------------------------------------------------------------------------
local function Deep(f, depth)
	if not f or depth > 9 or f.optix then return end
	local t = f.GetObjectType and f:GetObjectType()
	local name = f.GetName and f:GetName()
	if t == "Slider" or f.isScrollBar or (name and name:find("ScrollBar")) or (type(f.Track) == "table" and (type(f.Thumb) == "table" or type(f.Track.Thumb) == "table")) then
		SkinScroll(f)
		return
	end
	if t == "StatusBar" then SkinBar(f) return end
	if t == "EditBox" then SkinEdit(f) return end
	if name and name:find("CloseButton$") then Close(f) return end
	if t == "Button" or t == "CheckButton" then
		-- buttons keep their own art (it's their icon, or their look): an icon gets a well,
		-- window decorations come off, the red squares go quiet, dark captions turn light
		if not f.optixTab then
			if t == "CheckButton" and not IconOf(f) then
				SkinCheck(f)
			elseif not SkinButton(f) then
				SkinIcon(f)
				SkinRow(f)
				Decor(f)
				Quiet(f)
			end
			for _, r in ipairs({ f:GetRegions() }) do if IsFS(r) then Ink(r) end end
		end
		if f.GetChildren then
			for _, c in ipairs({ f:GetChildren() }) do if Ours(f, c) then Deep(c, depth + 1) end end
		end
		return
	end
	if MODEL[t] then StripAll(f) end
	if name and name:match("Profession%d$") then Card(f) end
	StripArt(f, true)
	Decor(f)
	Off(f.NineSlice)
	if f.GetChildren then
		for _, c in ipairs({ f:GetChildren() }) do
			if Ours(f, c) then Deep(c, depth + 1) end
		end
	end
end

local function Window(f)
	if f.optixWindow then return end
	f.optixWindow = true
	StripAll(f)
	for _, k in ipairs({ "NineSlice", "Bg", "Background", "TopTileStreaks", "PortraitContainer", "portrait", "PortraitFrame", "PortraitButton" }) do Off(f[k]) end
	local name = f:GetName()
	if name then
		for _, k in ipairs({ "Portrait", "PortraitFrame", "Bg", "TopTileStreaks", "TitleBg", "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Top", "Bottom", "Left", "Right" }) do
			local x = _G[name .. k]
			if IsTex(x) then x:SetAlpha(0) end
		end
	end
	if type(f.TitleContainer) == "table" then StripAll(f.TitleContainer) end
	for _, k in ipairs({ "Inset", "InsetRight", "InsetLeft", "LeftInset", "RightInset" }) do
		local i = f[k]
		if type(i) == "table" then StripAll(i); Off(i.NineSlice); Off(i.Bg) end
	end
	-- the night sky, on the window itself, beneath all of its panes
	local before = {}
	for _, r in ipairs({ f:GetRegions() }) do before[r] = true end
	K:SkinPanel(f, { accent = A, radius = 16 })
	for _, r in ipairs({ f:GetRegions() }) do if not before[r] then r.optix = true end end
	local title = (type(f.TitleContainer) == "table" and f.TitleContainer.TitleText) or (type(f.TitleText) == "table" and f.TitleText)
		or (name and (_G[name .. "TitleText"] or _G[name .. "Title"]))
	if IsFS(title) then
		K.SetFont(title, "head", 15)
		title:SetTextColor(C.text[1], C.text[2], C.text[3])
	end
	Close((type(f.CloseButton) == "table" and f.CloseButton) or (name and _G[name .. "CloseButton"]))
	f.optixTabs = Tabs(f)
	for _, t in ipairs(f.optixTabs) do SkinTab(t) end
end

-- each window's layout, before and after styling, noted once a session for working on its
-- look (/reload writes it out); off with global.windowDump = false
local function Note(f, when)
	if ns.db.global.windowDump == false or not root.DumpFrame then return end
	OptixDevDump = OptixDevDump or {}
	local ok, out = pcall(root.DumpFrame, f, 3000)
	if ok then OptixDevDump["auto " .. (f:GetName() or "?") .. " " .. when] = out end
end

function WS.Pass(f)
	if not (f and f:IsShown()) then return end
	f.optixPasses = (f.optixPasses or 0) + 1
	if f.optixPasses == 1 then Note(f, "before") end
	local ok, err = pcall(function()
		Window(f)
		for _, c in ipairs({ f:GetChildren() }) do
			if Ours(f, c) then Deep(c, 1) end
		end
		-- tabs that came along later (a window that adds them as it opens)
		for _, t in ipairs(Tabs(f)) do
			if not t.optixTab then SkinTab(t); table.insert(f.optixTabs, t) end
		end
		PaintTabs(f)
	end)
	if f.optixPasses == 4 then Note(f, "after") end
	if not ok and not WS.said then
		WS.said = true
		ns.Print("|cffff6060Window styling stopped after an error|r (/optix bug to report it): " .. tostring(err))
	end
end

local hooked = {}
local function Hook(name)
	local f = _G[name]
	if hooked[name] or type(f) ~= "table" or not f.HookScript then return end
	hooked[name] = true
	local function Soon() C_Timer.After(0, function() WS.Pass(f) end) end
	f:HookScript("OnShow", Soon)
	-- lists and pages are filled as they're shown, so an open window gets a pass each second
	local t = 0
	f:HookScript("OnUpdate", function(_, el)
		t = t + el
		if t > 1 then t = 0; WS.Pass(f) end
	end)
	if f:IsShown() then Soon() end
end

function WS.HookAll()
	for _, w in ipairs(WINDOWS) do Hook(w[1]) end
	if PanelTemplates_SetTab and not WS.tabHook then
		WS.tabHook = true
		hooksecurefunc("PanelTemplates_SetTab", function(fr) if fr and fr.optixTabs then PaintTabs(fr) end end)
	end
end

local function Init()
	if WS.done or not ns.db then return end
	WS.done = true
	if ns.db.global.windowSkin == false or (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded)("ElvUI") then return end
	WS.on = true
	WS.HookAll()
end
WS.Init = Init

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, event, arg)
	if event == "PLAYER_LOGIN" then C_Timer.After(0.4, Init)
	elseif WS.on then C_Timer.After(0, WS.HookAll) end     -- a window that loads when it's first opened
end)
