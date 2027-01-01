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
local SMOOTH = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Smooth"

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
	{ "GuildBankFrame", "Blizzard_GuildBankUI" },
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
	{ "LootFrame" },
	{ "LegacySystemFrame" },
	{ "ItemTextFrame" },
	{ "TabardFrame" },
	{ "PetStableFrame" },
	{ "EncounterJournal", "Blizzard_EncounterJournal" },
	{ "WeeklyRewardsFrame", "Blizzard_WeeklyRewards" },
}

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------
local Glyph   -- (defined with the arrow buttons below; scroll bars use it first)
local function Mine(t) t.optix = true return t end
local function IsTex(r) return type(r) == "table" and r.IsObjectType and r:IsObjectType("Texture") end
local function IsFS(r) return type(r) == "table" and r.IsObjectType and r:IsObjectType("FontString") end
-- off for good: the game sets some pieces' alpha again as it updates (spell borders, tabs)
local function Gone(x)
	if type(x) ~= "table" or not x.SetAlpha then return end
	x:SetAlpha(0)
	if x.optixGone then return end
	x.optixGone = true
	hooksecurefunc(x, "SetAlpha", function(self, a)
		if a ~= 0 and not self.optixZero and not self.optixKeep then
			self.optixZero = true
			self:SetAlpha(0)
			self.optixZero = false
		end
	end)
end
local Off = Gone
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
	for k, v in pairs(parent) do
		if type(k) == "string" and not (issecretvalue and (issecretvalue(k) or issecretvalue(v))) and v == c then return true end
	end
	return false
end
-- one of the game's own pieces of this window: anything not named for another addon (lists
-- and pages come from pools, so many of the game's pieces have no name or key)
local function Ours(parent, c)
	-- the game's protected pieces (the trade window's money boxes) can't be touched
	if c.IsForbidden and c:IsForbidden() then return false end
	if c.optix then return false end
	local n = c.GetName and c:GetName()
	if n then return not Theirs(n) end
	return true
end

---------------------------------------------------------------------------
-- Text: the Optix fonts throughout; dark ink written for parchment and the game's
-- gold turn to the Optix text colors
---------------------------------------------------------------------------
local function SetF(fs, kind, size, flags)
	fs.optixFont = { kind, size, flags }
	fs.optixSetting = true
	K.SetFont(fs, kind, size, flags)
	fs.optixSetting = false
	if not fs.optixFontHook then
		fs.optixFontHook = true
		local function again(self)
			if self.optixSetting or not self.optixFont then return end
			self.optixSetting = true
			K.SetFont(self, self.optixFont[1], self.optixFont[2], self.optixFont[3])
			self.optixSetting = false
			-- a new font object brings its own color (the game's gold): light it again
			if self.optixLiftFn then self.optixLiftFn(self, self:GetTextColor()) end
		end
		hooksecurefunc(fs, "SetFontObject", again)
		hooksecurefunc(fs, "SetFont", again)
	end
end
local function AutoFont(fs)
	if fs.optixFont or fs.optix then return end
	local ok, file, size, flags = pcall(fs.GetFont, fs)
	size = ok and tonumber(size) or 12
	flags = ok and type(flags) == "string" and flags or ""
	local px = math.floor(size + 0.5)
	-- numbers on icons (talent ranks, stack counts) keep their outline and get the bolder face
	if flags:find("OUTLINE") then SetF(fs, "semi", math.max(10, px), flags)
	elseif px >= 17 then SetF(fs, "med", 17)
	elseif px >= 14 then SetF(fs, "med", px)
	else SetF(fs, "body", math.max(10, px)) end
end
-- (colors the game hides from addons are left alone: comparing them would be an error, and an
-- error inside the game's own windows marks them as touched by Optix)
local function Hidden(...)
	if not issecretvalue then return false end
	for i = 1, select("#", ...) do if issecretvalue((select(i, ...))) then return true end end
	return false
end
local function Dark(r, g, b) return r and g and b and not Hidden(r, g, b) and (r + g + b) < 1.2 end
-- the game's gold (normal text) and its bright yellow headers
local function Gold(r, g, b) return r and g and b and not Hidden(r, g, b) and r > 0.9 and g > 0.65 and g < 0.92 and b < 0.25 end
local function Ink(fs)
	if fs.optixInk then return end
	fs.optixInk = true
	AutoFont(fs)
	local function lift(s, r, g, b, a)
		if s.optixLifting then return end
		local to = Dark(r, g, b) and C.body or Gold(r, g, b) and C.text or nil
		if not to then return end
		s.optixLifting = true
		s:SetTextColor(to[1], to[2], to[3], a or 1)
		s.optixLifting = false
	end
	fs.optixLiftFn = lift
	hooksecurefunc(fs, "SetTextColor", lift)
	local r, g, b, a = fs:GetTextColor()
	lift(fs, r, g, b, a)
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
-- the art layers of a frame: background and border always; big artwork too (parchment,
-- book pages, class backdrops), never talent branches and arrows or anything small
local KEEP = { "Branch", "Arrow", "Icon", "icon", "Highlight", "Glow", "Flash", "Shine", "Cooldown", "Check", "Fill", "Flare", "Portrait", "TaxiMap", "RouteMap", "TaxiRoute" }
local function KeyOf(r)
	if r.optixKey == nil then
		r.optixKey = false
		local p = r.GetParent and r:GetParent()
		if p then for k, v in pairs(p) do if type(k) == "string" and not Hidden(k, v) and v == r then r.optixKey = k break end end end
	end
	return r.optixKey or nil
end
local function Keep(r)
	for _, n in ipairs({ r.GetName and r:GetName() or "", KeyOf(r) or "" }) do
		for _, k in ipairs(KEEP) do if n:find(k, 1, true) then return true end end
	end
	return false
end
local function StripArt(f, big)
	if not (f and f.GetRegions) then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if IsTex(r) and not r.optix and not Keep(r) then
			local layer = r:GetDrawLayer()
			local w, h = Size(r)
			local iconish = w >= 14 and w <= 72 and math.abs(w - h) <= 4
			if layer == "BACKGROUND" or (layer == "BORDER" and not iconish) then
				Gone(r)
			elseif big and layer == "ARTWORK" then
				local w, h = Size(r)
				if w >= 180 or h >= 180 then Gone(r) end
			end
		elseif IsFS(r) then
			Ink(r)
		end
	end
end
local function StripAll(f)
	if not (f and f.GetRegions) then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if IsTex(r) and not r.optix then Gone(r) end
	end
end

-- a window-wide list of decorations by atlas or file, off wherever they are
local CHROME_ATLAS = { "^UI%-Frame", "^_UI%-Frame", "^UI%-Character%-Info", "^common%-insideframe", "^Professions%-",
	"^spellbook%-", "^Spellbook%-", "^talents%-background", "^Talent%-", "^collections%-background", "^UI%-HUD%-", "^Options_",
	"^ui%-frame", "^ClassTrainer", "^Tradeskill", "^QuestLog", "^parchment", "^Parchment", "^BookPage",
	"^Talents%-inner", "^Talents%-Square%-Box", "^Talents%-Background", "^common%-button%-tertiary", "^newplayertutorial",
"^uiframe%-", "^_uiframe%-", "^common%-dropdown%-textholder", "^common%-dropdown%-bg" }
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
-- a gilded divider becomes a thin Optix line
local function Line(r)
	local a = Atlas(r)
	if not (a and (a:lower():find("divider") or a:lower():find("scrollline"))) then return false end
	if r.optixLine then return true end
	r.optixLine = true
	local w, h = Size(r)
	-- a window's tall section divider (the group finder's, between panels it doesn't always show):
	-- just off, since a line there cuts through whatever is on screen
	if w < h and a:lower():find("framedivider") then
		Gone(r)
		return true
	end
	-- the group finder's list lines: the top one (under the filters) stays, kept inside the window's
	-- edges; the lower ones fall across the list, so they're off
	if a:lower():find("scrollline") then
		local nm = r:GetName() or ""
		if not nm:find("BarTop$") then
			Gone(r)
			return true
		end
		local par = r:GetParent()
		local line = Mine(par:CreateTexture(nil, "ARTWORK", nil, 1))
		line:SetColorTexture(A[1], A[2], A[3], 0.28)
		line:SetHeight(1)
		local _, ry = r:GetCenter()
		local _, py = par:GetCenter()
		local y = (ry and py) and (ry - py) or 0
		line:SetPoint("LEFT", par, "LEFT", 12, y)
		line:SetPoint("RIGHT", par, "RIGHT", -12, y)
		Gone(r)
		return true
	end
	local line = Mine(r:GetParent():CreateTexture(nil, "ARTWORK", nil, 1))
	line:SetColorTexture(A[1], A[2], A[3], 0.28)
	if w >= h then
		line:SetHeight(1)
		local at = h > 12 and "BOTTOM" or ""
		line:SetPoint(at .. "LEFT", r, at .. "LEFT", 0, h > 12 and math.floor(h * 0.3) or 0)
		line:SetPoint(at .. "RIGHT", r, at .. "RIGHT", 0, h > 12 and math.floor(h * 0.3) or 0)
	else
		line:SetWidth(1)
		line:SetPoint("TOP", r, "TOP", 0, 0)
		line:SetPoint("BOTTOM", r, "BOTTOM", 0, 0)
	end
	Gone(r)
	return true
end
-- the minus and plus marks that open and close a list's sections: Optix gray, not gold or red
local function Mark(r)
	if r.optixMark then return true end
	local a, t = Atlas(r), TexFile(r)
	local hit = (a and (a:find("list%-minus") or a:find("list%-plus")))
		or (type(t) == "string" and (t:find("MinusButton") or t:find("PlusButton")))
	if not hit then return false end
	r.optixMark = true
	if r.SetDesaturated then r:SetDesaturated(true) end
	r:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], 1)
	return true
end
local function Decor(f)
	if not (f and f.GetRegions) then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if IsTex(r) and not r.optix and not Keep(r) and r:GetDrawLayer() ~= "HIGHLIGHT" and not Mark(r) then
			if not Line(r) and Chrome(r) then Gone(r) end
		end
	end
end

-- an icon button (a spell, a profession, a reward): a dark rounded well under the icon
local function IconOf(b)
	local n = b.GetName and b:GetName()
	-- (a list that may hold nils: walked by count, since ipairs stops at the first nil)
	local list = { b.icon, b.Icon, b.IconTexture, n and _G[n .. "IconTexture"], n and _G[n .. "Icon"] }
	for i = 1, 5 do
		if IsTex(list[i]) then return list[i] end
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
			if layer == "BACKGROUND" or layer == "BORDER" or Chrome(r) then Gone(r) end
		end
	end
	local nt = b.GetNormalTexture and b:GetNormalTexture()
	if nt and nt ~= icon and TexFile(nt) ~= TexFile(icon) then Gone(nt) end
	local n = b.GetName and b:GetName()
	Off(n and _G[n .. "SlotFrame"]); Off(b.SlotFrame); Off(b.SlotBorder); Off(b.BorderFrame)
	for _, k in ipairs({ "Border", "SquareBackground", "SquareBackgroundActive", "SquareBackgroundActiveGlow", "SlotBackground",
		"IconBorder", "BorderShadow", "IconHighlight", "BorderSheen", "HighlightTexture", "TabGlow", "Background" }) do
		local t = b[k]
		if IsTex(t) and t ~= icon then
			local at = Atlas(t)
			-- item quality borders stay (they say something)
			if not (k == "IconBorder" and at and at:find("itemicon%-border")) then Gone(t) end
		end
	end
	b.optixSel = (IsTex(b.SquareBackgroundActive) and b.SquareBackgroundActive) or (IsTex(b.SelectedTexture) and b.SelectedTexture) or nil
	if not b.optixSel then
		for _, r in ipairs({ b:GetRegions() }) do
			local at = IsTex(r) and Atlas(r)
			if at and at:find("[Ss]elected") then b.optixSel = r break end
		end
	end
	if b.optixSel then
		Gone(b.optixSel)
		local function repaint() WS.PaintIcon(b) end
		hooksecurefunc(b.optixSel, "Show", repaint)
		hooksecurefunc(b.optixSel, "Hide", repaint)
		hooksecurefunc(b.optixSel, "SetShown", repaint)
	end
	-- two looks, both the character window's own: an icon tab (one with an open state) like its
	-- stats and equipment tabs; any other icon like its gear slots
	local par = b.GetParent and b:GetParent()
	local pn = par and par.GetName and par:GetName() or ""
	if b.GetObjectType and b:GetObjectType() == "CheckButton" and pn:find("Tab%d+$") and b.GetCheckedTexture then
		local ct = b:GetCheckedTexture()
		if ct then Gone(ct) end
		b.optixCheckTab = true
	end
	b.optixTabIcon = (b.optixSel ~= nil) or b.optixTile or b.optixCheckTab or false
	if b.optixTabIcon and b.GetChecked then
		b:HookScript("OnClick", function(s) WS.PaintIcon(s) end)
		hooksecurefunc(b, "SetChecked", function(s) WS.PaintIcon(s) end)
	end
	local well = Mine(b:CreateTexture(nil, "BACKGROUND", nil, -7))
	well:SetTexture(K.media .. "Fill8.tga")
	if well.SetTextureSliceMargins then well:SetTextureSliceMargins(8, 8, 8, 8) end
	if b.optixTabIcon and b.GetObjectType and b:GetObjectType() == "CheckButton" then
		-- the game sizes these icons unevenly (the equipment tab's is bigger): all the same here
		icon:ClearAllPoints()
		icon:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
		icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
		well:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
		well:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
	else
		well:SetPoint("TOPLEFT", icon, "TOPLEFT", -2, 2)
		well:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 2, -2)
	end
	local edge = Mine(b:CreateTexture(nil, "OVERLAY", nil, 6))
	edge:SetTexture(K.media .. "Edge8.tga")
	if edge.SetTextureSliceMargins then edge:SetTextureSliceMargins(8, 8, 8, 8) end
	edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.5)
	edge:SetAllPoints(well)
	b.optixIconEdge = edge
	b.optixIconWell = well
	b:HookScript("OnEnter", function(s) s.optixHot = true; WS.PaintIcon(s) end)
	b:HookScript("OnLeave", function(s) s.optixHot = false; WS.PaintIcon(s) end)
	WS.icons[#WS.icons + 1] = b
	WS.PaintIcon(b)
end
WS.icons = {}
WS.SkinIcon = SkinIcon

function WS.PaintIcon(b)
	local e = b.optixIconEdge
	if not e then return end
	local w = b.optixIconWell
	if not b.optixTabIcon then
		-- the character window's gear slots: a dark well, a faint edge, blue when pointed at
		w:SetVertexColor(C.well[1], C.well[2], C.well[3], 0.85)
		if b.optixHot then e:SetVertexColor(A[1], A[2], A[3], 0.7) else e:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.22) end
		return
	end
	-- the character window's stats and equipment tabs
	local sel = (b.optixSel and b.optixSel:IsShown()) or (b.GetChecked and b:GetChecked() and not b.optixNoCheck)
	if sel then e:SetVertexColor(A[1], A[2], A[3], 1)
	elseif b.optixHot then e:SetVertexColor(A[1], A[2], A[3], 0.7)
	else e:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.5) end
	if sel then w:SetVertexColor(A[1], A[2], A[3], 0.22) else w:SetVertexColor(1, 1, 1, 0.06) end
end

-- a progress bar (profession skill, reputation, experience): a flat Optix bar in a well
local function SkinBar(s)
	if s.optixBar then return end
	s.optixBar = true
	for _, r in ipairs({ s:GetRegions() }) do
		if IsTex(r) and r ~= s:GetStatusBarTexture() and not r.optix then Gone(r) end
		if IsFS(r) then SetF(r, "med", 11); r:SetTextColor(C.text[1], C.text[2], C.text[3]) end
	end
	for _, c in ipairs({ s:GetChildren() }) do
		if not (c.IsObjectType and c:IsObjectType("Button")) then StripAll(c) end
		if c.GetRegions then for _, r in ipairs({ c:GetRegions() }) do if IsFS(r) then SetF(r, "med", 11); r:SetTextColor(C.text[1], C.text[2], C.text[3]) end end end
	end
	local r, g, b = s:GetStatusBarColor()
	s:SetStatusBarTexture(SMOOTH)
	-- the bar keeps the color the game gives it, a little softened
	if r then s:SetStatusBarColor(r * 0.8 + 0.1, g * 0.8 + 0.1, b * 0.8 + 0.1) else s:SetStatusBarColor(A[1], A[2], A[3]) end
	-- the game sets its own bar art again as it updates: keep it flat
	hooksecurefunc(s, "SetStatusBarTexture", function(self)
		if self.optixSetting then return end
		self.optixSetting = true
		self:SetStatusBarTexture(SMOOTH)
		self.optixSetting = false
	end)
	local well = Mine(K:Round(s, "BACKGROUND", "Fill8", 0, 0, 0, 0.55, -8))
	well:SetPoint("TOPLEFT", -2, 2)
	well:SetPoint("BOTTOMRIGHT", 2, -2)
	local track = Mine(s:CreateTexture(nil, "BACKGROUND", nil, -6))
	track:SetTexture(SMOOTH)
	track:SetVertexColor(0.07, 0.11, 0.2, 1)
	track:SetAllPoints(s)
	local edge = Mine(K:Round(s, "OVERLAY", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.3, 7))
	edge:SetAllPoints(well)
end

WS.BAR = { 0.30, 0.58, 0.95 }
-- a profession skill bar (a frame with Fill, Background and Border art). The game's fill is
-- an animated flipbook, so it gives way to an Optix bar built like the unit frames' bars:
-- a dark border, a dark track and the smooth fill, with the text centered on it
local function SkillBar(f)
	if f.optixBar then return true end
	if not (IsTex(f.Fill) and (IsTex(f.Border) or IsTex(f.Background))) then return false end
	f.optixBar = true
	Gone(f.Border); Gone(f.Background); Gone(f.Flare); Gone(f.Fill)
	local src = type(f.Rank) == "table" and f.Rank.Text or nil
	if not IsFS(src) then
		for _, c in ipairs({ f:GetChildren() }) do
			for _, r in ipairs({ c:GetRegions() }) do if IsFS(r) then src = r end end
		end
	end
	local h = CreateFrame("Frame", nil, f)
	h.optix = true
	h:SetPoint("LEFT", f, "LEFT", 0, 0)
	h:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	h:SetHeight(22)
	h:SetFrameLevel(f:GetFrameLevel() + 3)
	f.optixHolder = h
	local border = h:CreateTexture(nil, "BACKGROUND", nil, -8)
	border:SetColorTexture(0, 0, 0, 0.9)
	border:SetAllPoints()
	local bar = CreateFrame("StatusBar", nil, h)
	bar.optix = true
	bar:SetPoint("TOPLEFT", 1, -1)
	bar:SetPoint("BOTTOMRIGHT", -1, 1)
	bar:SetStatusBarTexture(SMOOTH)
	bar:SetStatusBarColor(WS.BAR[1], WS.BAR[2], WS.BAR[3])
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	local bg = bar:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture(SMOOTH)
	bg:SetVertexColor(WS.BAR[1] * 0.2, WS.BAR[2] * 0.2, WS.BAR[3] * 0.2, 1)
	bg:SetAllPoints()
	local txt = K:Text(bar, "med", 13, C.text, "OVERLAY")
	txt:SetPoint("CENTER", bar, "CENTER", 0, 0)
	txt:SetJustifyH("CENTER")
	txt:SetJustifyV("MIDDLE")
	txt:SetShadowOffset(1, -1)
	txt:SetShadowColor(0, 0, 0, 0.9)
	local function read()
		local t = src and src:GetText()
		if not t or (issecretvalue and issecretvalue(t)) then return end
		txt:SetText(t)
		local v, m = t:match("(%d+)%s*/%s*(%d+)")
		v, m = tonumber(v), tonumber(m)
		if v and m and m > 0 then bar:SetMinMaxValues(0, m); bar:SetValue(v) end
	end
	if src then
		Gone(src)
		hooksecurefunc(src, "SetText", read)
		if src.SetFormattedText then hooksecurefunc(src, "SetFormattedText", read) end
	end
	f:HookScript("OnShow", read)
	read()
	f.optixSkill = read
	return true
end

-- a search or text box
local function SkinEdit(e)
	if e.optixEdit then return end
	e.optixEdit = true
	StripAll(e)
	for _, k in ipairs({ "Left", "Middle", "Right", "Mid" }) do Off(e[k]) end
	-- a box of many lines (the guild bank's info): the well goes on its whole scrolling area, since
	-- the box itself is only as tall as what's written in it
	local host = e
	local par = e:GetParent()
	if e.IsMultiLine and e:IsMultiLine() and par and par.GetObjectType and par:GetObjectType() == "ScrollFrame" then host = par end
	local well = Mine(K:Round(host, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.8, -7))
	well:SetPoint("TOPLEFT", host, "TOPLEFT", -4, host == e and 0 or 4)
	well:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 2, host == e and 0 or -4)
	local edge = Mine(K:Round(host, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.2, 7))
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
	if ht then Gone(ht) end
	local bg = Mine(K:Round(t, "BACKGROUND", "Fill8", 1, 1, 1, 0.04, -7))
	bg:SetPoint("TOPLEFT", 3, -3)
	bg:SetPoint("BOTTOMRIGHT", -3, 3)
	local edge = Mine(K:Round(t, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.18, 7))
	edge:SetAllPoints(bg)
	t.optixBg, t.optixEdge = bg, edge
	local fs = t.GetFontString and t:GetFontString() or (type(t.Text) == "table" and t.Text)
	if fs and fs.SetFont then
		SetF(fs, "med", 12)
		Ink(fs)                                       -- (the open tab's gold text: Optix white)
		-- wide enough for its name in the Optix font (the game sizes tabs for its own)
		if fs.SetWidth then fs:SetWidth(0) end
		local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
		if w and w > 0 then
			t.optixMinW = math.floor(w + 30)
			local function fit(s)
				if s.optixFitting or InCombatLockdown() or (s:IsProtected()) then return end
				if (s:GetWidth() or 0) < s.optixMinW then
					s.optixFitting = true
					s:SetWidth(s.optixMinW)
					s.optixFitting = false
				end
			end
			fit(t)
			hooksecurefunc(t, "SetWidth", fit)
		end
	end
	t.optixLabel = fs
	-- the game recolors and nudges a tab's words as it's picked (by swapping the button's font, and
	-- moving the words down): kept the Optix way, centered, every time
	local function again() C_Timer.After(0, function() WS.PaintTab(t) end) end
	for _, fn in ipairs({ "SetNormalFontObject", "SetHighlightFontObject", "SetDisabledFontObject", "Enable", "Disable", "SetEnabled" }) do
		if t[fn] then hooksecurefunc(t, fn, again) end
	end
	if fs and fs.SetPoint then
		hooksecurefunc(fs, "SetPoint", function(f)
			if f.optixCentering then return end
			f.optixCentering = true
			f:ClearAllPoints()
			f:SetPoint("CENTER", t, "CENTER", 0, 0)
			f.optixCentering = false
		end)
		fs:ClearAllPoints()
		fs:SetPoint("CENTER", t, "CENTER", 0, 0)
	end
	t:HookScript("OnEnter", function(s)
		if not s.optixOn then
			s.optixBg:SetVertexColor(0.07, 0.12, 0.22, 0.96)
			if s.optixLabel then s.optixLabel:SetTextColor(1, 1, 1) end
		end
	end)
	t:HookScript("OnLeave", function(s) WS.PaintTab(s) end)
end

function WS.PaintTab(t)
	if not t.optixBg then return end
	local on = t.optixOn
	-- solid, so the world behind doesn't wash them out: the open one Optix blue, the others dark navy
	if on then
		t.optixBg:SetVertexColor(0.13, 0.25, 0.48, 0.96)
		t.optixEdge:SetVertexColor(A[1], A[2], A[3], 0.85)
	else
		t.optixBg:SetVertexColor(0.03, 0.05, 0.11, 0.94)
		t.optixEdge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.3)
	end
	-- the words: as on the Optix chips, muted when not open, white when open
	local fs = t.optixLabel
	if fs then
		if fs.optixFont then
			fs.optixSetting = true
			K.SetFont(fs, fs.optixFont[1], fs.optixFont[2], fs.optixFont[3])
			fs.optixSetting = false
		end
		local c = on and C.text or C.muted
		fs.optixLifting = true
		fs:SetTextColor(c[1], c[2], c[3])
		fs.optixLifting = false
	end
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
		if IsTex(t.LeftActive) then on = t.LeftActive:IsShown()
		elseif sel ~= nil then on = (sel == i or sel == (t.GetID and t:GetID()))
		elseif type(t.isSelected) == "boolean" then on = t.isSelected
		elseif type(t.IsSelected) == "function" then local ok, v = pcall(t.IsSelected, t); on = ok and v end
		t.optixOn = on and true or false
		WS.PaintTab(t)
	end
end

-- the close button: the Optix one's look over the game's (clicks still go to the game's)
local function Close(b, w)
	if not b or b.optixClose then return end
	b.optixClose = true
	StripAll(b)
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then Gone(t) end
	end
	local look = K:CloseButton(b, 26)
	look:SetPoint("CENTER")
	b:SetSize(26, 26)
	if w and not (b:IsProtected() and InCombatLockdown()) then
		b:ClearAllPoints()
		b:SetPoint("TOPRIGHT", w, "TOPRIGHT", -10, -10)
	end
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
		if t then Gone(t) end
	end
	for _, r in ipairs({ b:GetRegions() }) do if IsTex(r) and not r.optix then Gone(r) end end
	b.optixBg = Mine(K:Round(b, "BACKGROUND", "Fill8", A[1], A[2], A[3], 0.2, -7))
	b.optixBg:SetPoint("TOPLEFT", 1, -1)
	b.optixBg:SetPoint("BOTTOMRIGHT", -1, 1)
	b.optixEdge = Mine(K:Round(b, "BORDER", "Edge8", A[1], A[2], A[3], 0.36, 7))
	b.optixEdge:SetAllPoints(b.optixBg)
	local fs = Label(b)
	if fs then SetF(fs, "med", 12) end
	b:HookScript("OnEnter", function(s) s.optixHot = true; PaintButton(s) end)
	b:HookScript("OnLeave", function(s) s.optixHot = false; PaintButton(s) end)
	b:HookScript("OnEnable", PaintButton)
	b:HookScript("OnDisable", PaintButton)
	PaintButton(b)
	return true
end

-- a check box: a small rounded well, the check in Optix blue
local SkinCheck
function SkinCheck(b, square)
	if b.optixCheck then return end
	local bw = select(1, Size(b))
	if bw and bw > 40 then return end
	b.optixCheck = true
	local nt = b.GetNormalTexture and b:GetNormalTexture()
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then Gone(t) end
	end
	-- every bit of the game's own art goes (whatever it is), all but the check mark itself
	local ct0 = b.GetCheckedTexture and b:GetCheckedTexture()
	local dct = b.GetDisabledCheckedTexture and b:GetDisabledCheckedTexture()
	for _, r in ipairs({ b:GetRegions() }) do
		if IsTex(r) and r ~= ct0 and r ~= dct then
			if r.optix then r:Hide() else Gone(r) end
		end
	end
	-- a fixed small square, whatever size the game gives the button: dark when off, Optix blue with a
	-- white check when on
	local S = 14
	local box, edge
	if square then
		-- plain flat squares for check boxes in scrolling lists, where the rounded art doesn't hold its
		-- shape: a dark fill with an edge exactly one screen pixel wide on all four sides (pixel-snapped,
		-- so every side is the same thickness wherever the row scrolls to)
		local px = 1
		if PixelUtil and PixelUtil.GetPixelToUIUnitFactor then
			px = PixelUtil.GetPixelToUIUnitFactor() / math.max(0.01, b:GetEffectiveScale())
		end
		local size = math.floor(S / px + 0.5) * px
		box = Mine(b:CreateTexture(nil, "BACKGROUND", nil, -7))
		box:SetColorTexture(1, 1, 1, 1)
		box:SetSize(size, size)
		box:SetPoint("CENTER", b, "CENTER", 0, 0)
		local sides = {}
		for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
			local l = Mine(b:CreateTexture(nil, "BORDER", nil, 7))
			l:SetColorTexture(1, 1, 1, 1)
			l:SetPoint(pts[1], box, pts[1], 0, 0)
			l:SetPoint(pts[2], box, pts[2], 0, 0)
			if i <= 2 then l:SetHeight(px) else l:SetWidth(px) end
			for _, t in ipairs({ l, box }) do
				if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(true) end
				if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
			end
			sides[i] = l
		end
		-- one object that colors all four sides at once, so the paint code below stays the same
		edge = { SetVertexColor = function(_, r, g, bb, a) for _, l in ipairs(sides) do l:SetVertexColor(r, g, bb, a) end end }
	else
		box = Mine(K:Round(b, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.9, -7))
		box:SetSize(S, S)
		box:SetPoint("CENTER", nt or b, "CENTER", 0, 0)
		edge = Mine(K:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.45, 7))
		edge:SetAllPoints(box)
	end
	local ct = b.GetCheckedTexture and b:GetCheckedTexture()
	if ct and not ct.optixCheckMark then
		ct.optixCheckMark = true
		if ct.SetDesaturated then ct:SetDesaturated(true) end
		ct:SetVertexColor(1, 1, 1)
		ct:ClearAllPoints()
		ct:SetPoint("CENTER", box, "CENTER", 1, 1)
		ct:SetSize(S + 4, S + 4)
		ct:SetDrawLayer("OVERLAY", 7)
	end
	local function paint(hot)
		local on = b.GetChecked and b:GetChecked()
		if on then
			box:SetVertexColor(0.16, 0.33, 0.62, 1)
			edge:SetVertexColor(A[1], A[2], A[3], 0.95)
		else
			box:SetVertexColor(C.well[1], C.well[2], C.well[3], 0.9)
			if hot then edge:SetVertexColor(A[1], A[2], A[3], 0.8)
			else edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], square and 0.7 or 0.45) end
		end
	end
	b.optixPaintCheck = paint
	hooksecurefunc(b, "SetChecked", function() paint() end)
	b:HookScript("OnClick", function() paint() end)
	b:HookScript("OnShow", function() paint() end)
	b:HookScript("OnEnter", function() paint(true) end)
	b:HookScript("OnLeave", function() paint() end)
	paint()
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
			if layer == "BACKGROUND" or layer == "BORDER" then Gone(r)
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
		for _, r in ipairs({ f:GetRegions() }) do if IsTex(r) and r ~= th then Gone(r) end end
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
	for k, d in pairs({ Back = "up", Forward = "down", ScrollUpButton = "up", ScrollDownButton = "down", UpButton = "up", DownButton = "down" }) do
		local list = { f[k], n and _G[n .. k] }
		for i = 1, 2 do
			local b = list[i]
			if type(b) == "table" and b.GetRegions then Glyph(b, d) end
		end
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
	-- (a row not filled in yet is looked at again next time)
	local function said(o)
		for _, r in ipairs({ o:GetRegions() }) do
			if IsFS(r) then
				local t = r:GetText()
				if t and not (issecretvalue and issecretvalue(t)) and t ~= "" then return true end
			end
		end
	end
	local filled = wide or said(b)
	if not filled then for _, c in ipairs({ b:GetChildren() }) do if c.GetRegions and said(c) then filled = true break end end end
	if not filled then return end
	b.optixRow = true
	for _, k in ipairs(SELECTED) do
		local t = b[k]
		if IsTex(t) and not t.optixBlue then
			t.optixBlue = true
			local function blue(x)
				if x.optixBluing then return end
				x.optixBluing = true
				if x.SetDesaturated then x:SetDesaturated(true) end
				x:SetVertexColor(A[1], A[2], A[3], 0.5)
				x.optixBluing = false
			end
			blue(t)
			hooksecurefunc(t, "SetAtlas", blue)
			hooksecurefunc(t, "SetVertexColor", blue)
			hooksecurefunc(t, "SetDesaturated", blue)
		end
	end
	local hl = { ht, b.HighlightOverlay, b.HighlightTexture }
	for i = 1, 3 do
		local t = hl[i]
		if IsTex(t) and Wide(t) then
			if t.SetDesaturated then t:SetDesaturated(true) end
			t:SetVertexColor(A[1], A[2], A[3], 0.35)
		end
	end
	if not wide or not Label(b) then return end
	for _, r in ipairs({ b:GetRegions() }) do
		if IsTex(r) and not r.optix and not Keep(r) and r ~= ht and r:GetDrawLayer() ~= "HIGHLIGHT" and not IsSelected(b, r) and Wide(r) then Gone(r) end
	end
	if nt and Wide(nt) then Gone(nt) end
	local pt = b.GetPushedTexture and b:GetPushedTexture()
	if pt and Wide(pt) then Gone(pt) end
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
	local c = Mine(K:Round(f, "BACKGROUND", "Fill12", 1, 1, 1, 0.04, -8))
	c:SetPoint("TOPLEFT", 6, -2)
	c:SetPoint("BOTTOMRIGHT", -6, 2)
	local e = Mine(K:Round(f, "BORDER", "Edge12", C.edge[1], C.edge[2], C.edge[3], 0.22, -8))
	e:SetAllPoints(c)
end


-- small arrow buttons (dropdown, page, scroll, step): an Optix chevron in a quiet well
local PAGE_IDS = { [130864] = "next", [130865] = "next", [130866] = "next", [130867] = "prev", [130868] = "prev", [130869] = "prev" }
local function AnyAtlas(b, pat)
	for _, r in ipairs({ b:GetRegions() }) do
		local a = IsTex(r) and Atlas(r)
		if a and a:lower():find(pat) then return true end
	end
	return false
end
local function PaintGlyph(b)
	if not b.optixGlyph then return end
	local on = b:IsEnabled()
	local c = (on and b.optixHot) and C.text or b.optixGlyphCol or C.muted
	b.optixGlyph:SetVertexColor(c[1], c[2], c[3], on and 1 or 0.35)
	b.optixGlyphEdge:SetVertexColor(b.optixHot and on and A[1] or C.edge[1], b.optixHot and on and A[2] or C.edge[2], b.optixHot and on and A[3] or C.edge[3], b.optixHot and on and 0.7 or 0.3)
end
function Glyph(b, dir, keepText, file0, col)
	if b.optixGlyph then return end
	for _, r in ipairs({ b:GetRegions() }) do if IsTex(r) and not r.optix then Gone(r) end end
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then Gone(t) end
	end
	local w, h = Size(b)
	local bg = Mine(K:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 0.06, -7))
	if keepText then
		bg:SetAllPoints()
	else
		local sz = math.max(14, math.min(w, h, 26))
		bg:SetSize(sz, sz)
		bg:SetPoint("CENTER")
	end
	b.optixGlyphBg = bg
	b.optixGlyphEdge = Mine(K:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.3, 7))
	b.optixGlyphEdge:SetAllPoints(bg)
	local file = file0 or ((dir == "down" or dir == "up") and "Chevron.tga" or "ChevronRight.tga")
	local g = Mine(K:Icon(b, file, file0 and 10 or 12, C.muted, "OVERLAY"))
	b.optixGlyphCol = col
	if keepText then g:SetPoint("RIGHT", bg, "RIGHT", -7, 0) else g:SetPoint("CENTER") end
	if dir == "up" then g:SetTexCoord(0, 1, 1, 0) elseif dir == "prev" then g:SetTexCoord(1, 0, 0, 1) end
	b.optixGlyph = g
	b:HookScript("OnEnter", function(s) s.optixHot = true; PaintGlyph(s) end)
	b:HookScript("OnLeave", function(s) s.optixHot = false; PaintGlyph(s) end)
	b:HookScript("OnEnable", PaintGlyph)
	b:HookScript("OnDisable", PaintGlyph)
	PaintGlyph(b)
end
-- which way an arrow button points, or nil when it isn't one
local function ArrowDir(b)
	local key
	local p = b.GetParent and b:GetParent()
	if p then for k, v in pairs(p) do if type(k) == "string" and not Hidden(k, v) and v == b then key = k break end end end
	local n = (b.GetName and b:GetName() or "") .. (key or "")
	if n:find("Prev") or n:find("Decrement") then return "prev" end
	if n:find("Next") or n:find("Increment") then return "next" end
	if key == "Back" or n:find("ScrollUp") or n:find("UpButton") then return "up" end
	if key == "Forward" or n:find("ScrollDown") or n:find("DownButton") then return "down" end
	local nt = b.GetNormalTexture and b:GetNormalTexture()
	local id = nt and TexFile(nt)
	if PAGE_IDS[id] then
		-- two page buttons side by side: the left one goes back
		local mine, other = b:GetLeft()
		if p and mine then
			for _, c in ipairs({ p:GetChildren() }) do
				local cn = c ~= b and c.GetNormalTexture and c:GetNormalTexture()
				if cn and PAGE_IDS[TexFile(cn)] and c:GetLeft() then other = c:GetLeft() end
			end
		end
		if other then return mine < other and "prev" or "next" end
		return PAGE_IDS[id]
	end
	local f = type(nt) == "table" and TexFile(nt)
	if type(f) == "string" then
		if f:find("PrevPage") or f:find("ArrowLeft") then return "prev" end
		if f:find("NextPage") or f:find("ArrowRight") then return "next" end
	end
	local a = nt and Atlas(nt)
	if a then
		a = a:lower()
		if a:find("arrow%-top") or a:find("arrow%-up") then return "up" end
		if a:find("arrow%-bottom") or a:find("arrow%-down") then return "down" end
	end
end

function WS.Arrow(b)
	-- an arrow button that flips (show/hide a pane): an Optix chevron that follows the game's arrow
	if not b or b.optixGlyph then return end
	Glyph(b, ArrowDir(b) or "prev")
	local function flip()
		local d = ArrowDir(b)
		if b.optixGlyph and d then
			if d == "prev" then b.optixGlyph:SetTexCoord(1, 0, 0, 1) else b.optixGlyph:SetTexCoord(0, 1, 0, 1) end
		end
	end
	for _, fn in ipairs({ "SetNormalTexture", "SetNormalAtlas" }) do if b[fn] then hooksecurefunc(b, fn, flip) end end
	b:HookScript("OnClick", function() C_Timer.After(0, flip) end)
end
WS.SkinScroll = SkinScroll
WS.SkinButton = SkinButton
WS.Ink = function(fs) if IsFS(fs) then Ink(fs) end end
WS.SkinCheck = SkinCheck
WS.Mark = function(r) return IsTex(r) and Mark(r) end
WS.SMOOTH = SMOOTH
-- the game's gold text turns Optix white (the font is left alone)
function WS.Lift(fs)
	if not IsFS(fs) or fs.optixLiftOnly or fs.optixInk then return end
	fs.optixLiftOnly = true
	local function lift(s, r, g, b, a)
		if s.optixLifting or not Gold(r, g, b) then return end
		s.optixLifting = true
		s:SetTextColor(C.text[1], C.text[2], C.text[3], a or 1)
		s.optixLifting = false
	end
	hooksecurefunc(fs, "SetTextColor", lift)
	hooksecurefunc(fs, "SetFontObject", function(s) lift(s, s:GetTextColor()) end)
	lift(fs, fs:GetTextColor())
end
-- a button with words but not the game's standard art (Next Rewards): the Optix button all the same
function WS.ForceButton(b)
	if b.optixButton or not Label(b) then return false end
	b.optixButton = true
	for _, r in ipairs({ b:GetRegions() }) do
		if IsTex(r) and not r.optix and r:GetDrawLayer() ~= "HIGHLIGHT" then Gone(r) end
	end
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then Gone(t) end
	end
	b.optixBg = Mine(K:Round(b, "BACKGROUND", "Fill8", A[1], A[2], A[3], 0.2, -7))
	b.optixBg:SetPoint("TOPLEFT", 1, -1)
	b.optixBg:SetPoint("BOTTOMRIGHT", -1, 1)
	b.optixEdge = Mine(K:Round(b, "BORDER", "Edge8", A[1], A[2], A[3], 0.36, 7))
	b.optixEdge:SetAllPoints(b.optixBg)
	SetF(Label(b), "med", 12)
	b:HookScript("OnEnter", function(s) s.optixHot = true; PaintButton(s) end)
	b:HookScript("OnLeave", function(s) s.optixHot = false; PaintButton(s) end)
	b:HookScript("OnEnable", PaintButton)
	b:HookScript("OnDisable", PaintButton)
	PaintButton(b)
	return true
end
WS.SkinEdit = SkinEdit

-- the game's confirmation boxes ("Would you like to save the equipment set?"): the Optix panel,
-- buttons and fonts. Only their look changes: the game's popups themselves (StaticPopupDialogs)
-- are never touched, since an addon writing there breaks the Escape key.
function WS.Popup(p)
	if not p or p.optixPopup then return end
	p.optixPopup = true
	local name = p:GetName()
	for _, k in ipairs({ "Border", "NineSlice", "BG", "Bg", "Background" }) do Gone(p[k]) end
	if name then for _, k in ipairs({ "Border", "BG", "Bg" }) do Gone(_G[name .. k]) end end
	for _, r in ipairs({ p:GetRegions() }) do
		if IsTex(r) and not r.optix then
			local w = Size(r)
			if w >= 100 then Gone(r) end            -- the dialog's art, not its icons
		elseif IsFS(r) then
			Ink(r)
		end
	end
	local before = {}
	for _, r in ipairs({ p:GetRegions() }) do before[r] = true end
	K:SkinPanel(p, { accent = A, radius = 12, glow = false })
	for _, r in ipairs({ p:GetRegions() }) do if not before[r] then r.optix = true end end
	local list = {}
	for i = 1, 4 do
		list[#list + 1] = p["button" .. i]
		list[#list + 1] = name and _G[name .. "Button" .. i]
		if type(p.ButtonContainer) == "table" then list[#list + 1] = p.ButtonContainer["Button" .. i] end
	end
	for i = 1, #list do
		local b = list[i]
		if type(b) == "table" and b.GetObjectType then SkinButton(b) end
	end
	local e = p.editBox or p.EditBox or (name and _G[name .. "EditBox"])
	if type(e) == "table" and e.GetObjectType then SkinEdit(e) end
	local fs = p.text or p.Text or (name and _G[name .. "Text"])
	if IsFS(fs) then SetF(fs, "body", 13); fs:SetTextColor(C.text[1], C.text[2], C.text[3]) end
end
function WS.Popups()
	for i = 1, 4 do
		local p = _G["StaticPopup" .. i]
		if p and p:IsShown() then pcall(WS.Popup, p) end
	end
end

-- a side tab (the professions and the character window's mode tabs): the game's own look, the
-- same on both windows, with an outline traced from the game's frame on the tabs that aren't open
function WS.SideTab(f, black)
	if not f or f.optixSide then return end
	f.optixSide = true
	if IsTex(f.Background) then
		-- the game's frame, its bronze turned the navy of the Optix windows (the same on every window)
		if f.Background.SetDesaturated then f.Background:SetDesaturated(true) end
		f.Background:SetVertexColor(0.16, 0.26, 0.52)
	end
	for _, k in ipairs({ "Background", "Icon", "SelectedTexture", "TabGlow", "HighlightTexture" }) do
		if IsTex(f[k]) then
			f[k].optix = true
			-- kept even if a window-wide pass already turned it off
			if k ~= "TabGlow" then f[k].optixKeep = true end
			if k ~= "TabGlow" then f[k]:SetAlpha(1) end
		end
	end
	local sel = f.SelectedTexture
	local line = Mine(f:CreateTexture(nil, "OVERLAY", nil, -1))
	line:SetAtlas("common-sidetab-selected")
	line:SetAllPoints(sel)
	if line.SetDesaturated then line:SetDesaturated(true) end
	line:SetVertexColor(0.62, 0.74, 0.92, 0.45)
	local function paint() line:SetShown(not sel:IsShown()) end
	hooksecurefunc(sel, "Show", paint)
	hooksecurefunc(sel, "Hide", paint)
	hooksecurefunc(sel, "SetShown", paint)
	paint()
end

local MODEL = { Model = true, PlayerModel = true, DressUpModel = true, ModelScene = true, CinematicModel = true, TabardModel = true }

---------------------------------------------------------------------------
-- Walking a window
---------------------------------------------------------------------------
local Deep
-- one piece at a time: an error in one is noted once and the rest of the window still gets styled
local function Safe(c, depth)
	local ok, err = pcall(Deep, c, depth)
	if not ok and not WS.noted then
		WS.noted = true
		if K.NoteError then K:NoteError("Optix", "Window styling: " .. tostring(err), debugstack and debugstack() or nil, "error") end
	end
end
function WS.Walk(f)
	if not f or not f.GetChildren then return end
	for _, c in ipairs({ f:GetChildren() }) do
		if Ours(f, c) then Safe(c, 1) end
	end
	StripArt(f, true)
	Decor(f)
end

-- a list's rows are made as you scroll: each one styled the moment the game makes or fills it
local function HookBox(f)
	if type(f.ScrollTarget) ~= "table" or f.optixBoxHook then return end
	f.optixBoxHook = true
	if ScrollUtil and ScrollUtil.AddAcquiredFrameCallback then
		-- (the game hands a row over before filling it in: styled right after, once it's filled)
		pcall(ScrollUtil.AddAcquiredFrameCallback, f, function(a, b)
			-- the row comes first or second depending on the list; never the data that follows it
			local row = (type(b) == "table" and b.GetObjectType and b) or (type(a) == "table" and a.GetObjectType and a ~= f and a)
			if row then C_Timer.After(0, function() Safe(row, 3) end) end
		end, f, true)
	end
	if f.RegisterCallback and type(f.Event) == "table" and f.Event.OnDataRangeChanged then
		pcall(f.RegisterCallback, f, f.Event.OnDataRangeChanged, function()
			for _, row in ipairs({ f.ScrollTarget:GetChildren() }) do Safe(row, 3) end
		end, f)
	end
end

function Deep(f, depth)
	if not f or depth > 9 or (f.IsForbidden and f:IsForbidden()) or f.optix then return end
	HookBox(f)
	local t = f.GetObjectType and f:GetObjectType()
	local name = f.GetName and f:GetName()
	if t == "Slider" or f.isScrollBar or (name and name:find("ScrollBar")) or (type(f.Track) == "table" and (type(f.Thumb) == "table" or type(f.Track.Thumb) == "table")) then
		SkinScroll(f)
		return
	end
	if t == "StatusBar" then SkinBar(f) return end
	if t == "EditBox" then
		SkinEdit(f)
		local n = (name or "") .. (KeyOf(f) or "")
		if WS.cur and n:find("Search") then WS.cur.optixSearch = WS.cur.optixSearch or {}; WS.cur.optixSearch[f] = true end
		return
	end
	if name and name:find("CloseButton$") then Close(f) return end
	if t == "Button" or t == "CheckButton" then
		-- buttons keep their own art (it's their icon, or their look): an icon gets a well,
		-- window decorations come off, the red squares go quiet, dark captions turn light
		local key
		local par = f:GetParent()
		if par then for k, v in pairs(par) do if type(k) == "string" and not Hidden(k, v) and v == f then key = k break end end end
		-- (only the icon-only link button: a link button with its own words, like the dressing room's
		-- "Link Custom Set", is an ordinary text button)
		local ownText = f.GetText and f:GetText()
		local iconOnly = not (type(ownText) == "string" and not (issecretvalue and issecretvalue(ownText)) and ownText ~= "")
		if (key == "LinkButton" and iconOnly) or (IsTex(f.Icon) and Atlas(f.Icon) == "common-icon-chatlink") then
			-- "link this profession in chat": an Optix button (the look of Create and Filter), the
			-- bar's height, just right of the bar
			if not f.optixLink then
				f.optixLink = true
				for _, r in ipairs({ f:GetRegions() }) do if IsTex(r) and not r.optix then Gone(r) end end
				for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do
					local x = f[fn] and f[fn](f)
					if x then Gone(x) end
				end
				local bg = Mine(K:Round(f, "BACKGROUND", "Fill8", A[1], A[2], A[3], 0.2, -7))
				bg:SetAllPoints()
				local edge = Mine(K:Round(f, "BORDER", "Edge8", A[1], A[2], A[3], 0.36, 7))
				edge:SetAllPoints()
				local txt = K:Text(f, "med", 12, C.text)
				txt.optix = true
				txt:SetPoint("CENTER")
				txt:SetText("Link")
				f:HookScript("OnEnter", function() bg:SetVertexColor(A[1], A[2], A[3], 0.34); edge:SetVertexColor(A[1], A[2], A[3], 0.7) end)
				f:HookScript("OnLeave", function() bg:SetVertexColor(A[1], A[2], A[3], 0.2); edge:SetVertexColor(A[1], A[2], A[3], 0.36) end)
			end
			-- next to the skill bar beside it
			if not InCombatLockdown() and par then
				for _, c in ipairs({ par:GetChildren() }) do
					if c.optixHolder and c.optixHolder:IsShown() then
						f:SetSize(56, 22)
						f:ClearAllPoints()
						f:SetPoint("LEFT", c.optixHolder, "RIGHT", 8, 0)
						break
					end
				end
			end
			return
		end
		if key == "UnlearnButton" then
			if not f.optixUnlearn then
				f.optixUnlearn = true
				for _, r in ipairs({ f:GetRegions() }) do if IsTex(r) and not r.optix then Gone(r) end end
				for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do
					local x = f[fn] and f[fn](f)
					if x then Gone(x) end
				end
				local txt = K:Text(f, "body", 11, C.dim)
				txt.optix = true
				txt:SetText("Unlearn")
				txt:SetPoint("RIGHT", 0, 0)
				f:SetSize(math.max(48, (txt:GetStringWidth() or 40) + 4), 18)
				if not (f:IsProtected() and InCombatLockdown()) then
					f:ClearAllPoints()
					f:SetPoint("TOPRIGHT", par, "TOPRIGHT", -18, -10)
				end
				f:HookScript("OnEnter", function() txt:SetTextColor(1, 0.5, 0.45) end)
				f:HookScript("OnLeave", function() txt:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end)
			end
			return
		end
		if key == "MaximizeButton" or key == "MinimizeButton" then
			-- the spellbook's expand/shrink (one page or two): not wanted, so it's made invisible
			-- and unclickable (not hidden, so the game's own code never sees it change)
			WS.GoneButton(f)
			return
		end
		if not f.optixTab and (IsTex(f.LeftActive) or (IsTex(f.Left) and Atlas(f.Left) and Atlas(f.Left):find("tab"))) then
			SkinTab(f)
			if WS.cur and WS.cur.optixTabs then table.insert(WS.cur.optixTabs, f) end
		end
		local dir = not f.optixTab and ArrowDir(f)
		if not f.optixTab and AnyAtlas(f, "dropdown") then
			local w = Size(f)
			Glyph(f, "down", w >= 50)
			if WS.HookDropdown then WS.HookDropdown(f) end
			if w < 50 and WS.cur then WS.cur.optixDrops = WS.cur.optixDrops or {}; WS.cur.optixDrops[f] = true end
			for _, r in ipairs({ f:GetRegions() }) do if IsFS(r) then Ink(r) end end
		elseif dir and not Label(f) then
			Glyph(f, dir)
		elseif not f.optixTab then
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
			for _, c in ipairs({ f:GetChildren() }) do if Ours(f, c) then Safe(c, depth + 1) end end
		end
		return
	end
	if MODEL[t] then StripAll(f) end
	local fkey = KeyOf(f)
	if IsTex(f.Icon) and IsTex(f.SelectedTexture) and IsTex(f.Background) then
		WS.SideTab(f, true)
		return
	end
	if (name and name:match("Profession%d$")) or (fkey and fkey:match("Profession%d$")) then Card(f) end
	-- the secondary professions: their spells right under the bar, not pinned to the card's foot
	if fkey and fkey:match("^SecondaryProfession%d$") and type(f.StatusBar) == "table" and not InCombatLockdown() then
		local list = {}
		for _, k in ipairs({ "SpellButton1", "SpellButton2" }) do
			local b = f[k]
			if type(b) == "table" and b:IsShown() and b:GetTop() then list[#list + 1] = b end
		end
		table.sort(list, function(x, y) return x:GetTop() > y:GetTop() end)
		local prev = f.StatusBar
		for i, b in ipairs(list) do
			if not (b:IsProtected() and InCombatLockdown()) then
				b:ClearAllPoints()
				if i == 1 then b:SetPoint("TOPLEFT", f.StatusBar, "BOTTOMLEFT", 0, -16)
				else b:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -8) end
			end
			prev = b
		end
	end
	SkillBar(f)
	StripArt(f, true)
	Decor(f)
	Off(f.NineSlice)
	if f.GetChildren then
		for _, c in ipairs({ f:GetChildren() }) do
			if Ours(f, c) then Safe(c, depth + 1) end
		end
	end
end

-- panels that aren't windows (the party and raid tools that slide out from the left edge): the
-- Optix look, but no title line, close button or dragging of their own
local LITE = {}
local function Window(f)
	if f.optixWindow then return end
	f.optixWindow = true
	local lite = LITE[f:GetName() or ""]
	StripAll(f)
	for _, k in ipairs({ "NineSlice", "Bg", "Background", "TopTileStreaks", "PortraitContainer", "portrait", "PortraitFrame", "PortraitButton" }) do Off(f[k]) end
	local name = f:GetName()
	if name then
		for _, k in ipairs({ "Portrait", "PortraitFrame", "Bg", "TopTileStreaks", "TitleBg", "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Top", "Bottom", "Left", "Right" }) do
			local x = _G[name .. k]
			if IsTex(x) then Gone(x) end
		end
	end
	if type(f.TitleContainer) == "table" then StripAll(f.TitleContainer) end
	-- the guild bank's crest above the window
	if type(f.Emblem) == "table" then Gone(f.Emblem) end
	for _, k in ipairs({ "Inset", "InsetRight", "InsetLeft", "LeftInset", "RightInset" }) do
		local i = f[k]
		if type(i) == "table" then StripAll(i); Off(i.NineSlice); Off(i.Bg) end
	end
	-- the night sky, on the window itself, beneath all of its panes
	local before = {}
	for _, r in ipairs({ f:GetRegions() }) do before[r] = true end
	local opts = { accent = A, radius = 16 }
	if lite then opts.radius, opts.glow = 10, false end
	K:SkinPanel(f, opts)
	for _, r in ipairs({ f:GetRegions() }) do if not before[r] then r.optix = true end end
	if lite then
		f.optixTabs = Tabs(f)
		for _, t in ipairs(f.optixTabs) do SkinTab(t) end
		return
	end
	local title = (type(f.TitleContainer) == "table" and f.TitleContainer.TitleText) or (type(f.TitleText) == "table" and f.TitleText)
		or (name and (_G[name .. "TitleText"] or _G[name .. "Title"]))
	if IsFS(title) then
		SetF(title, "head", 15)
		title:SetTextColor(C.text[1], C.text[2], C.text[3])
		-- on one line with the close button
		title:ClearAllPoints()
		title:SetPoint("TOP", f, "TOP", 0, -17)
		title:SetPoint("LEFT", f, "LEFT", 60, 0)
		title:SetPoint("RIGHT", f, "RIGHT", -60, 0)
		title:SetJustifyH("CENTER")
	end
	Close((type(f.CloseButton) == "table" and f.CloseButton) or (name and _G[name .. "CloseButton"]), f)
	f.optixTabs = Tabs(f)
	for _, t in ipairs(f.optixTabs) do SkinTab(t) end
	if type(f.MaximizeMinimizeButton) == "table" then
		local m = f.MaximizeMinimizeButton
		-- the expand / shrink control isn't wanted: its art and buttons are made invisible
		for _, r in ipairs({ m:GetRegions() }) do if IsTex(r) then Gone(r) end end
		if m.GetChildren then for _, c in ipairs({ m:GetChildren() }) do WS.GoneButton(c) end end
		m:SetAlpha(0)
		if m.EnableMouse then m:EnableMouse(false) end
	end
	WS.Movable(f)
end

-- a game button nobody needs: invisible and unclickable, but still "shown" to the game's code
function WS.GoneButton(b)
	if not b or b.optixGone then return end
	b.optixGone = true
	b:SetAlpha(0)
	if b.EnableMouse then b:EnableMouse(false) end
	hooksecurefunc(b, "SetAlpha", function(s, a) if a ~= 0 then s:SetAlpha(0) end end)
end

-- a small game button kept as it is, only recolored to the Optix gray (its own icon, size and place)
function WS.QuietButton(b)
	if not b or b.optixQuiet or not b.GetNormalTexture then return end
	b.optixQuiet = true
	for _, t in ipairs({ b:GetNormalTexture(), b:GetPushedTexture(), b:GetDisabledTexture() }) do
		if t then
			t.optixKeep = true
			if t.SetDesaturated then t:SetDesaturated(true) end
			t:SetVertexColor(0.62, 0.74, 0.92)
			t:SetAlpha(1)
		end
	end
	local h = b:GetHighlightTexture()
	if h then h.optixKeep = true; h:SetAlpha(0.35) end
	b:SetAlpha(1)
	b:EnableMouse(true)
end

-- every styled window can be dragged by any empty spot, and stays where it's put
local function Spot(f)
	local db = ns.db.global
	db.winPos = db.winPos or {}
	return db.winPos, f:GetName()
end
local function Place(f)
	local list, name = Spot(f)
	local p = name and list[name]
	if not p or (f:IsProtected() and InCombatLockdown()) then return end
	f:ClearAllPoints()
	f:SetPoint(p[1], UIParent, p[1], p[2], p[3])
end
WS.Place = Place
-- windows the game places itself (the loot window opens at the cursor): not made draggable
local NOMOVE = { LootFrame = true }
function WS.Movable(f)
	if f.optixMove or not f:GetName() or NOMOVE[f:GetName()] then return end
	if f:IsProtected() and InCombatLockdown() then return end
	f.optixMove = true
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:HookScript("OnDragStart", function(s)
		if s:IsProtected() and InCombatLockdown() then return end
		s:StartMoving()
	end)
	f:HookScript("OnDragStop", function(s)
		s:StopMovingOrSizing()
		local x, y = s:GetCenter()
		local ux, uy = UIParent:GetCenter()
		if not x then return end
		local sc = s:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local list, name = Spot(s)
		list[name] = { "CENTER", floor(x * sc - ux + 0.5), floor(y * sc - uy + 0.5) }
		Place(s)
	end)
	-- the game puts its windows back in their slots as others open: put ours back after
	f:HookScript("OnShow", function(s) C_Timer.After(0, function() Place(s) end) end)
	Place(f)
end

-- each window's layout, before and after styling, noted once a session for working on its
-- look (/reload writes it out); off with global.windowDump = false
local function Note(f, when)
	if ns.db.global.windowDump == false or not root.DumpFrame then return end
	OptixDevDump = OptixDevDump or {}
	local ok, out = pcall(root.DumpFrame, f, 3000)
	OptixDevDump["auto " .. (f:GetName() or "?") .. " " .. when] = ok and out or { "dump failed: " .. tostring(out) }
end

local function OpenTab(f)
	for _, t in ipairs(f.optixTabs or {}) do
		if t.optixOn and t:IsShown() then
			local fs = Label(t)
			local txt = fs and fs:GetText()
			if txt and not (issecretvalue and issecretvalue(txt)) then return (txt:gsub("|A.-|a", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+$", "")) end
		end
	end
	return ""
end

local function Header(f)
	if InCombatLockdown() then return end
	local top, right = f:GetTop(), f:GetRight()
	if not top then return end
	for e in pairs(f.optixSearch or {}) do
		if e:IsVisible() and not e.optixAligned and e:GetTop() and top - e:GetTop() < 110 then
			local ey = select(2, e:GetCenter())
			for d in pairs(f.optixDrops or {}) do
				local dy = d:IsVisible() and select(2, d:GetCenter())
				if dy and math.abs(dy - ey) < 20 and d:GetLeft() >= e:GetRight() - 12 and d:GetLeft() - e:GetRight() < 40
					and not (d:IsProtected() or e:IsProtected()) then
					e.optixAligned = true
					local y = (f.optixHeadY or -44)
					d:SetSize(26, 26)
					d:ClearAllPoints()
					d:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, y)
					e:ClearAllPoints()
					e:SetHeight(22)
					e:SetPoint("RIGHT", d, "LEFT", -8, 0)
					e:SetWidth(math.max(140, (e:GetWidth() or 160)))
					for _, t in ipairs({ d.optixGlyphBg, d.optixGlyphEdge }) do
						t:ClearAllPoints()
						t:SetAllPoints(d)
					end
				end
			end
		end
	end
end

function WS.Pass(f)
	if not (f and f:IsShown()) then return end
	f.optixPasses = (f.optixPasses or 0) + 1
	if f.optixPasses == 1 then Note(f, "before") end
	WS.cur = f
	local ok, err = pcall(function()
		Window(f)
		for _, c in ipairs({ f:GetChildren() }) do
			if Ours(f, c) then Safe(c, 1) end
		end
		-- tabs that came along later (a window that adds them as it opens)
		for _, t in ipairs(Tabs(f)) do
			if not t.optixTab then SkinTab(t); table.insert(f.optixTabs, t) end
		end
		PaintTabs(f)
		if f == _G.TaxiFrame then WS.TaxiMap() end
		if f == _G.LootFrame then WS.LootWindow() end
		if f == _G.TradeFrame then WS.Trade() end
		if f == _G.MailFrame or f == _G.OpenMailFrame then WS.Mail() end
		if f == _G.LFGParentFrame then WS.LFG() end
		if f == _G.LegacySystemFrame then WS.Legacy() end
		if f == _G.DressUpFrame then WS.DressUp() end
		if f == _G.MacroFrame then WS.Macro() end
	end)
	WS.cur = nil
	pcall(Header, f)
	for _, b in ipairs(WS.icons) do if b:IsVisible() then WS.PaintIcon(b) end end
	-- the layout after styling, for each tab once it has settled
	local tab = OpenTab(f)
	if tab ~= f.optixTab0 then f.optixTab0, f.optixTabAt = tab, f.optixPasses end
	f.optixNoted = f.optixNoted or {}
	if f.optixPasses - (f.optixTabAt or 0) >= 3 and not f.optixNoted[tab] then
		f.optixNoted[tab] = true
		Note(f, tab == "" and "after" or ("after " .. tab))
	end
	if not ok and K.NoteError then K:NoteError("Optix", "Window styling (" .. (f:GetName() or "?") .. "): " .. tostring(err), debugstack and debugstack() or nil, "error") end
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
	-- styled at once, then quickly again while its pages and lists fill in, then each second
	local t, quick = 0, 0
	local function Soon()
		quick = 8
		WS.Pass(f)
		C_Timer.After(0, function() WS.Pass(f) end)
	end
	f:HookScript("OnShow", Soon)
	-- a click inside (a tab, a side tab, a recipe) changes the page: quick passes again
	WS.quick = WS.quick or {}
	WS.quick[f] = function() quick = 8; t = 0.15 end
	f:HookScript("OnUpdate", function(_, el)
		t = t + el
		if t > (quick > 0 and 0.15 or 1) then
			t = 0
			if quick > 0 then quick = quick - 1 end
			WS.Pass(f)
		end
	end)
	if f:IsShown() then Soon() end
end

-- the game's tooltips: the Optix panel behind them (navy, with its edge) in place of the dark box
-- and silver border. What they say, and their colors, stay the game's.
local TIPS = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1",
	"ItemRefShoppingTooltip2", "EmbeddedItemTooltip", "WorldMapTooltip", "SmallTextTooltip" }
-- the game's own frame on a tooltip, off (it's drawn again each time a tooltip opens)
local function TipArt(t)
	Gone(t.NineSlice)
	for _, k in ipairs({ "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge",
		"BottomEdge", "LeftEdge", "RightEdge", "Center", "Background", "Bg" }) do Gone(t[k]) end
	for _, r in ipairs({ t:GetRegions() }) do
		if IsTex(r) and not r.optix then
			local layer = r:GetDrawLayer()
			-- inside the game's protected code the answer can come back hidden: leave those alone
			if not (issecretvalue and issecretvalue(layer)) and (layer == "BACKGROUND" or layer == "BORDER") then Gone(r) end
		end
	end
end
function WS.Tip(t)
	if not t or t.optixTip then return end
	t.optixTip = true
	TipArt(t)
	t:HookScript("OnShow", TipArt)
	if t.SetBackdrop then hooksecurefunc(t, "SetBackdrop", TipArt) end
	if t.ApplyBackdrop then hooksecurefunc(t, "ApplyBackdrop", TipArt) end
	if t.NineSlice and t.NineSlice.Show then hooksecurefunc(t.NineSlice, "Show", function() Gone(t.NineSlice) end) end
	local before = {}
	for _, r in ipairs({ t:GetRegions() }) do before[r] = true end
	K:SkinPanel(t, { accent = A, radius = 8, glow = false, stars = false })
	for _, r in ipairs({ t:GetRegions() }) do if not before[r] then r.optix = true end end
end
function WS.Tips()
	for _, n in ipairs(TIPS) do pcall(WS.Tip, _G[n]) end
end

-- the party and raid tools that slide out from the left edge (CompactRaidFrameManager), built from
-- the game's group manager art: the Optix panel, its filters and tabs as Optix chips, the markers in
-- gear-slot wells, Optix buttons, chevrons and check boxes
local function RaidChip(b, tex)
	if not b or b.optixChip then return end
	b.optixChip = true
	Gone(tex)
	local bg = Mine(K:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 0.04, -7))
	bg:SetPoint("TOPLEFT", 2, -2)
	bg:SetPoint("BOTTOMRIGHT", -2, 2)
	local edge = Mine(K:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.18, 7))
	edge:SetAllPoints(bg)
	local function paint()
		local a = (Atlas(tex) or ""):lower()
		local on = a:find("selected") ~= nil
		bg:SetVertexColor(on and A[1] or 1, on and A[2] or 1, on and A[3] or 1, on and 0.28 or 0.04)
		edge:SetVertexColor(on and A[1] or C.edge[1], on and A[2] or C.edge[2], on and A[3] or C.edge[3], on and 0.6 or 0.18)
		for _, r in ipairs({ b:GetRegions() }) do
			if IsFS(r) then
				local c = on and C.text or C.muted
				r.optixLifting = true
				r:SetTextColor(c[1], c[2], c[3])
				r.optixLifting = false
			end
		end
	end
	hooksecurefunc(tex, "SetAtlas", function() C_Timer.After(0, paint) end)
	b:HookScript("OnEnter", function() edge:SetVertexColor(A[1], A[2], A[3], 0.7) end)
	b:HookScript("OnLeave", paint)
	paint()
end
local function RaidMarker(b, tex)
	if not b or b.optixMarker then return end
	b.optixMarker = true
	Gone(tex)
	local well = Mine(K:Round(b, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85, -7))
	well:SetPoint("TOPLEFT", 1, -1)
	well:SetPoint("BOTTOMRIGHT", -1, 1)
	local edge = Mine(K:Round(b, "OVERLAY", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.3, 6))
	edge:SetAllPoints(well)
	local function paint()
		local on = ((Atlas(tex) or ""):find("available")) ~= nil
		edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], on and 0.45 or 0.18)
	end
	hooksecurefunc(tex, "SetAtlas", function() C_Timer.After(0, paint) end)
	b:HookScript("OnEnter", function() edge:SetVertexColor(A[1], A[2], A[3], 0.7) end)
	b:HookScript("OnLeave", paint)
	paint()
end
local function RaidWalk(o, depth)
	if depth > 8 or not o or o.optix then return end
	local t = o.GetObjectType and o:GetObjectType()
	if t == "Button" or t == "CheckButton" then
		if t == "CheckButton" and not IconOf(o) and not o.optixCheck then
			local any = false
			for _, r in ipairs({ o:GetRegions() }) do if IsTex(r) and TexFile(r) == 130755 then any = true end end
			if any then SkinCheck(o) end
		end
		SkinButton(o)
	end
	if o.GetRegions then
		for _, r in ipairs({ o:GetRegions() }) do
			if IsTex(r) and not r.optix then
				local a = Atlas(r)
				local al = a and a:lower() or ""
				if al:find("^gm%-bgopen%-regulars") or al == "gm-tab-body" then Gone(r)
				elseif al:find("divider") then Line(r)
				elseif al:find("common%-button%-tertiary") or al:find("^gm%-tab%-") then RaidChip(o, r)
				elseif al:find("^gm%-button%-marker") then RaidMarker(o, r)
				elseif al:find("^gm%-btnforward") or al:find("^gm%-btnback") then
					if not o.optixGlyph then Glyph(o, al:find("forward") and "next" or "prev") end
				elseif al:find("common%-dropdown") then
					if not o.optixGlyph then Glyph(o, "down", (Size(o)) >= 50) end
				end
			elseif IsFS(r) then
				Ink(r)
			end
		end
	end
	if o.GetChildren then
		for _, c in ipairs({ o:GetChildren() }) do RaidWalk(c, depth + 1) end
	end
end
-- the loot roll frames (need, greed, pass): an Optix panel edged in the item's quality color, the
-- item in a gear-slot well, the Optix font, the smooth blue timer bar, and the roll buttons in quiet
-- Optix squares (keeping the game's dice, coin and X so they read at a glance)
local function QualityColor(f)
	local q
	if f.rollID and GetLootRollItemInfo then
		local ok, _, _, _, quality = pcall(GetLootRollItemInfo, f.rollID)
		if ok then q = quality end
	end
	local c = q and ((C_Item and C_Item.GetItemQualityColor and { C_Item.GetItemQualityColor(q) }) or nil)
	if c and c[1] then return c[1], c[2], c[3] end
	c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c then return c.r, c.g, c.b end
	return C.edge[1], C.edge[2], C.edge[3]
end
local function RollButton(b)
	if not b or b.optixRoll then return end
	b.optixRoll = true
	local well = Mine(K:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 0.06, -7))
	well:SetPoint("TOPLEFT", -2, 2)
	well:SetPoint("BOTTOMRIGHT", 2, -2)
	local edge = Mine(K:Round(b, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.5, 7))
	edge:SetAllPoints(well)
	b:HookScript("OnEnter", function() edge:SetVertexColor(A[1], A[2], A[3], 1); well:SetVertexColor(A[1], A[2], A[3], 0.22) end)
	b:HookScript("OnLeave", function() edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.5); well:SetVertexColor(1, 1, 1, 0.06) end)
end
function WS.Loot(f)
	if not f then return end
	local name = f:GetName() or ""
	local function part(key, suffix) local v = f[key]; if type(v) ~= "table" then v = _G[name .. (suffix or key)] end; return type(v) == "table" and v or nil end
	local iconFrame = part("IconFrame")
	local icon = iconFrame and (iconFrame.Icon or _G[name .. "IconFrameIcon"])
	local count = iconFrame and (iconFrame.Count or _G[name .. "IconFrameCount"])
	local label = part("Name")
	local timer = part("Timer")
	local buttons = { part("NeedButton", "RollButton") or part("RollButton"), part("GreedButton"), part("DisenchantButton"), part("PassButton") }
	if not f.optixLoot then
		f.optixLoot = true
		Note(f, "before")
		StripAll(f)
		local nameFrame = part("NameFrame")
		if nameFrame then if IsTex(nameFrame) then Gone(nameFrame) else StripAll(nameFrame) end end
		-- every other decoration piece (corners, borders, glows): off
		local skip = { [iconFrame or 0] = true, [timer or 0] = true }
		for i = 1, 4 do if buttons[i] then skip[buttons[i]] = true end end
		for _, c in ipairs({ f:GetChildren() }) do
			if not skip[c] and c.GetObjectType and c:GetObjectType() ~= "Button" then StripAll(c) end
		end
		local before = {}
		for _, r in ipairs({ f:GetRegions() }) do before[r] = true end
		K:SkinPanel(f, { accent = A, radius = 12, glow = false, stars = false })
		for _, r in ipairs({ f:GetRegions() }) do if not before[r] then r.optix = true end end
		-- the item, in the gear-slot well
		if iconFrame and IsTex(icon) then
			for _, r in ipairs({ iconFrame:GetRegions() }) do if IsTex(r) and r ~= icon then Gone(r) end end
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			icon:ClearAllPoints()
			icon:SetPoint("TOPLEFT", iconFrame, "TOPLEFT", 3, -3)
			icon:SetPoint("BOTTOMRIGHT", iconFrame, "BOTTOMRIGHT", -3, 3)
			local well = Mine(K:Round(iconFrame, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85, -7))
			well:SetAllPoints()
			f.optixIconEdge = Mine(K:Round(iconFrame, "OVERLAY", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.7, 6))
			f.optixIconEdge:SetAllPoints()
		end
		if IsFS(count) then SetF(count, "semi", 12, "OUTLINE") end
		if IsFS(label) then SetF(label, "med", 13) end
		-- the timer: the smooth blue bar, on a dark track with a quiet edge
		if timer and timer.SetStatusBarTexture then
			local bar = timer:GetStatusBarTexture()
			for _, r in ipairs({ timer:GetRegions() }) do if IsTex(r) and r ~= bar then Gone(r) end end
			timer:SetStatusBarTexture(WS.SMOOTH)
			timer:SetStatusBarColor(WS.BAR[1], WS.BAR[2], WS.BAR[3])
			local nb = timer:GetStatusBarTexture()
			if nb then nb.optix = true; nb.optixKeep = true end
			local track = timer:CreateTexture(nil, "BACKGROUND", nil, -8)
			track:SetColorTexture(0, 0, 0, 0.55)
			track:SetPoint("TOPLEFT", -1, 1)
			track:SetPoint("BOTTOMRIGHT", 1, -1)
			track.optix = true
			hooksecurefunc(timer, "SetStatusBarColor", function(t, r, g, b)
				if t.optixColoring then return end
				t.optixColoring = true
				t:SetStatusBarColor(WS.BAR[1], WS.BAR[2], WS.BAR[3])
				t.optixColoring = false
			end)
		end
		for i = 1, 4 do RollButton(buttons[i]) end
	end
	-- the item's quality: the panel's edge and the icon's edge
	local r, g, b = QualityColor(f)
	if f.skinEdge then f.skinEdge:SetVertexColor(r, g, b, 0.7) end
	if f.optixIconEdge then f.optixIconEdge:SetVertexColor(r, g, b, 0.9) end
end
function WS.LootAll()
	for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do
		local f = _G["GroupLootFrame" .. i]
		if f and not f.optixLootHook then
			f.optixLootHook = true
			f:HookScript("OnShow", function(s) C_Timer.After(0, function() pcall(WS.Loot, s) end) end)
			if f:IsShown() then pcall(WS.Loot, f) end
		end
	end
end

-- the loot window: short, with its title on a strip above the items, so the Optix panel reaches up
-- to make a header for the title and the X; each item gets a quiet card that lights on hover
function WS.LootWindow()
	local f = _G.LootFrame
	if not f then return end
	local HEAD = 16
	-- the header's middle: between the panel's top and the top of the items
	local mid = (HEAD - 20) / 2
	local box0 = f.ScrollBox
	if box0 and box0.GetTop and box0:GetTop() and f:GetTop() then mid = (HEAD - (f:GetTop() - box0:GetTop())) / 2 end
	if not f.optixLootHead then
		f.optixLootHead = true
		for _, r in ipairs({ f:GetRegions() }) do
			if IsTex(r) and r.optix and r ~= f.skinGlow then
				r:ClearAllPoints()
				if r == f.skinStars then
					r:SetPoint("TOPLEFT", f, "TOPLEFT", 6, HEAD - 6)
					r:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 6)
				else
					r:SetPoint("TOPLEFT", f, "TOPLEFT", 0, HEAD)
					r:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
				end
			end
		end
		if f.skinGlow then f.skinGlow:Hide() end
		if type(f.ClosePanelButton) == "table" then Close(f.ClosePanelButton, f) end
	end
	local title = _G.LootFrameTitleText or (f.TitleContainer and f.TitleContainer.TitleText)
	if IsFS(title) then
		title:ClearAllPoints()
		title:SetPoint("CENTER", f, "TOP", 0, mid)
	end
	local b = f.ClosePanelButton
	if type(b) == "table" and not (b:IsProtected() and InCombatLockdown()) then
		b:ClearAllPoints()
		b:SetPoint("CENTER", f, "TOPRIGHT", -18, mid)
	end
	-- the item cards: styled as the game makes each one (a loot with more items makes more of them)
	local function LootRow(row)
		if not row or not row.NameFrame then return end
		-- every bit of the card's own art goes, whatever the game shows for the item's quality (its
		-- plain-quality cards use art the first version missed); run again each time, it's cheap
		local hl = row.HighlightNameFrame
		for _, r in ipairs({ row:GetRegions() }) do
			if IsTex(r) and not r.optix and r ~= hl and r ~= row.IconQuestTexture then Gone(r) end
		end
		if IsTex(hl) and not hl.optixLootHL then
			-- the hover glow: always Optix blue, whatever color the game gives it for the quality
			hl.optixLootHL = true
			hl.optix = true
			local function tint(t)
				if t.optixTinting then return end
				t.optixTinting = true
				if t.SetDesaturated then t:SetDesaturated(true) end
				t:SetVertexColor(A[1], A[2], A[3], 1)
				t.optixTinting = false
			end
			hooksecurefunc(hl, "SetVertexColor", tint)
			hooksecurefunc(hl, "SetDesaturated", tint)
			hooksecurefunc(hl, "SetAtlas", tint)
			tint(hl)
		end
		local it = row.Item
		if type(it) == "table" and it.GetRegions then
			for _, fn in ipairs({ "GetNormalTexture", "GetHighlightTexture" }) do
				local t = it[fn] and it[fn](it)
				if t then Gone(t) end
			end
			if IsTex(it.IconBorder) then Gone(it.IconBorder) end
			if not it.optixIconWell then pcall(WS.SkinIcon, it) end
		end
		if row.optixCard then return end
		row.optixCard = true
		-- the card lives on its own small frame over the row: the game resets every picture on a card
		-- (to full white) when it reuses one, and it only touches the card's own pictures
		local card = CreateFrame("Frame", nil, row)
		card:SetAllPoints(row)
		card:EnableMouse(false)
		card:SetFrameLevel(row:GetFrameLevel())
		local bg = K:Round(card, "BACKGROUND", "Fill8", 1, 1, 1, 0.04, -7)
		bg:SetAllPoints(card); bg.optix = true
		local edge = K:Round(card, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.18, 7)
		edge:SetAllPoints(card); edge.optix = true
		row.optixCardFrame = card
		if IsFS(row.QualityText) then SetF(row.QualityText, "semi", 10) end
		if IsFS(row.Text) then SetF(row.Text, "med", 13) end
	end
	local box = f.ScrollBox
	local target = box and box.ScrollTarget
	if target then
		for _, row in ipairs({ target:GetChildren() }) do pcall(LootRow, row) end
	end
	if box and not box.optixLootHook and ScrollUtil and ScrollUtil.AddAcquiredFrameCallback then
		box.optixLootHook = true
		ScrollUtil.AddAcquiredFrameCallback(box, function(_, row) C_Timer.After(0, function() pcall(LootRow, row) end) end, box, true)
	end
	-- and once more a moment after the window fills (the game sets each card up after making it)
	if not f.optixLootShow then
		f.optixLootShow = true
		f:HookScript("OnShow", function()
			for _, d in ipairs({ 0, 0.1, 0.3 }) do
				C_Timer.After(d, function()
					local t = f.ScrollBox and f.ScrollBox.ScrollTarget
					if t then for _, row in ipairs({ t:GetChildren() }) do pcall(LootRow, row) end end
				end)
			end
		end)
	end
end

-- the trade window: the accepted glow as a soft green Optix card, the money boxes as Optix wells,
-- and the item names in the Optix font
local function TradeWell(holder, anchor, inset)
	if not holder or holder.optixTradeWell then return end
	holder.optixTradeWell = true
	anchor = anchor or holder
	inset = inset or 0
	local w = Mine(K:Round(holder, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85, -7))
	w:SetPoint("TOPLEFT", anchor, "TOPLEFT", -inset, inset)
	w:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", inset, -inset)
	local e = Mine(K:Round(holder, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.22, 7))
	e:SetAllPoints(w)
end
local function CoinOrIcon(r)
	local t = TexFile(r)
	if type(t) == "string" and t:lower():find("money") then return true end
	local a = Atlas(r)
	if a and a:lower():find("coin") then return true end
	local w, h = Size(r)
	return w > 0 and w <= 16 and math.abs(w - h) <= 2
end
function WS.Trade()
	local f = _G.TradeFrame
	if not f then return end
	-- the money boxes let go of the keyboard when the window closes, so Enter reaches the chat again
	if not f.optixTradeFocus then
		f.optixTradeFocus = true
		f:HookScript("OnHide", function()
			for _, n in ipairs({ "TradePlayerInputMoneyFrameGold", "TradePlayerInputMoneyFrameSilver", "TradePlayerInputMoneyFrameCopper" }) do
				local eb = _G[n]
				if eb and eb.ClearFocus and not (eb.IsForbidden and eb:IsForbidden()) then pcall(eb.ClearFocus, eb) end
			end
		end)
	end
	-- the header like every Optix window: "Trade" as the title, no portrait, and each name as the
	-- heading over its own side (money, then items)
	if type(f.RecipientOverlay) == "table" then Gone(f.RecipientOverlay) end
	if type(f.PortraitContainer) == "table" then Gone(f.PortraitContainer) end
	local title = _G.TradeFrameTitleText
	if IsFS(title) then
		local t = title:GetText()
		if not t or (not (issecretvalue and issecretvalue(t)) and t == "") then title:SetText(TRADE or "Trade") end
		title:SetHeight(20)
	end
	for _, side in ipairs({ { "TradeFramePlayerNameText", "TradePlayerInputMoneyInset" }, { "TradeFrameRecipientNameText", "TradeRecipientMoneyInset" } }) do
		local name, inset = _G[side[1]], _G[side[2]]
		if IsFS(name) and inset and not (inset.IsForbidden and inset:IsForbidden()) then
			SetF(name, "semi", 13)
			name:SetTextColor(C.text[1], C.text[2], C.text[3])
			name.optixLiftFn = function(fs) fs:SetTextColor(C.text[1], C.text[2], C.text[3]) end
			name:ClearAllPoints()
			local bar = inset.optixNameBar
			if bar then
				name:SetPoint("LEFT", bar, "LEFT", 8, 0)
				name:SetPoint("RIGHT", bar, "RIGHT", -8, 0)
				name:SetJustifyH("CENTER")
			else
				name:SetPoint("BOTTOMLEFT", inset, "TOPLEFT", 2, 6)
				name:SetPoint("BOTTOMRIGHT", inset, "TOPRIGHT", -2, 6)
				name:SetJustifyH("LEFT")
			end
			if name.SetWordWrap then name:SetWordWrap(false) end
		end
	end
	-- yours and theirs: each side on its own card, from its name down to its "will not be traded" slot
	if not f.optixTradeCards then
		local sides = {
			{ "TradePlayerInputMoneyInset", "TradePlayerItem7", 0.03, "TradePlayerItem" },
			{ "TradeRecipientMoneyInset", "TradeRecipientItem7", 0.065, "TradeRecipientItem" },
		}
		local made = 0
		for _, sd in ipairs(sides) do
			local top, bottom = _G[sd[1]], _G[sd[2]]
			if top and bottom and not (top.IsForbidden and top:IsForbidden()) then
				local card = Mine(K:Round(f, "BACKGROUND", "Fill8", 1, 1, 1, sd[3], -4))
				-- each side takes its half of the window, under the title and above the buttons
				card.optixLeft = made == 0
				local edge = Mine(K:Round(f, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.2, -4))
				edge:SetAllPoints(card)
				card.optixTop, card.optixBottom = top, bottom
				-- the player's name on a section header bar across the card's top
				local bar = Mine(K:Round(f, "BORDER", "Fill8", A[1], A[2], A[3], 0.12, -3))
				bar:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -4)
				bar:SetPoint("TOPRIGHT", card, "TOPRIGHT", -4, -4)
				bar:SetHeight(20)
				local barEdge = Mine(K:Round(f, "BORDER", "Edge8", A[1], A[2], A[3], 0.3, -2))
				barEdge:SetAllPoints(bar)
				top.optixNameBar = bar
				-- a quiet bar beside each item slot, where the item's name shows
				for i = 1, 7 do
					local row = _G[sd[4] .. i]
					local btn = _G[sd[4] .. i .. "ItemButton"]
					if row and btn and not (row.IsForbidden and row:IsForbidden()) and not row.optixRowBar then
						row.optixRowBar = true
						local rb = Mine(K:Round(row, "BACKGROUND", "Fill8", 1, 1, 1, 0.04, -6))
						rb:SetPoint("TOPLEFT", btn, "TOPRIGHT", 4, 0)
						rb:SetPoint("BOTTOMLEFT", btn, "BOTTOMRIGHT", 4, 0)
						rb:SetPoint("RIGHT", card, "RIGHT", -6, 0)
						local re = Mine(K:Round(row, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.14, -6))
						re:SetAllPoints(rb)
						local nm = _G[sd[4] .. i .. "Name"]
						if IsFS(nm) then
							nm:ClearAllPoints()
							nm:SetPoint("LEFT", rb, "LEFT", 8, 0)
							nm:SetPoint("RIGHT", rb, "RIGHT", -6, 0)
							nm:SetJustifyH("LEFT")
						end
					end
				end
				f.optixTradeCardList = f.optixTradeCardList or {}
				table.insert(f.optixTradeCardList, card)
				made = made + 1
			end
		end
		f.optixTradeCards = made > 0
	end
	-- the panels start just above the name bars, which sit just above the money (the game fixes where
	-- the money goes, and your side's boxes can't be moved), and reach down to just above the buttons
	local ref = _G.TradeRecipientMoneyInset
	if ref and ref:GetTop() and f:GetTop() then
		local y = math.floor(ref:GetTop() - f:GetTop() + 28 + 0.5)
		-- the window's own top is taken by the panels, so the Optix panel reaches up to make a header,
		-- with the title and the X centered in it
		-- tall enough that the header matches every other Optix window (content about 44 below the top)
		local HEAD = math.max(0, 44 + math.min(y, 0))
		if not f.optixTradeHead then
			f.optixTradeHead = true
			for _, r in ipairs({ f:GetRegions() }) do
				if IsTex(r) and r.optix and r ~= f.skinGlow and not (f.optixTradeCardList and tContains and tContains(f.optixTradeCardList, r)) and (r == f.skinEdge or r == f.skinStars or (Size(r)) >= f:GetWidth() - 2) then
					r:ClearAllPoints()
					if r == f.skinStars then
						r:SetPoint("TOPLEFT", f, "TOPLEFT", 6, HEAD - 6)
						r:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 6)
					else
						r:SetPoint("TOPLEFT", f, "TOPLEFT", 0, HEAD)
						r:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
					end
				end
			end
			if f.skinGlow then f.skinGlow:Hide() end
		end
		local mid = (HEAD + math.min(y, 0)) / 2
		local title = _G.TradeFrameTitleText
		if IsFS(title) then
			title:ClearAllPoints()
			title:SetPoint("CENTER", f, "TOP", 0, mid)
		end
		local close = _G.TradeFrameCloseButton
		if close and not (close.IsForbidden and close:IsForbidden()) and not (close:IsProtected() and InCombatLockdown()) then
			close:ClearAllPoints()
			close:SetPoint("CENTER", f, "TOPRIGHT", -20, mid)
		end
		for _, card in ipairs(f.optixTradeCardList or {}) do
			card:ClearAllPoints()
			if card.optixLeft then
				card:SetPoint("TOPLEFT", f, "TOPLEFT", 6, y)
				card:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -4, 32)
			else
				card:SetPoint("TOPLEFT", f, "TOP", 4, y)
				card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 32)
			end
		end
	end

	-- their money: "No money offered" until they put some in
	local money = _G.TradeRecipientMoneyFrame
	local well = _G.TradeRecipientMoneyBg or _G.TradeRecipientMoneyInset
	if money and well and not f.optixNoMoney then
		local fs = K:Text(f, "body", 12, C.muted)
		fs:SetPoint("CENTER", well, "CENTER", 0, 0)
		fs:SetText("No money offered")
		fs.optix = true
		f.optixNoMoney = fs
		local t = 0
		local watcher = CreateFrame("Frame", nil, f)
		watcher:SetScript("OnUpdate", function(_, el)
			t = t + el
			if t < 0.2 then return end
			t = 0
			local any = false
			for _, k in ipairs({ "Gold", "Silver", "Copper" }) do
				local b = _G["TradeRecipientMoneyFrame" .. k .. "Button"]
				if b and b:IsShown() then any = true end
			end
			fs:SetShown(not any)
		end)
	end
	-- the accepted glow
	for _, n in ipairs({ "TradeHighlightPlayer", "TradeHighlightRecipient", "TradeHighlightPlayerEnchant", "TradeHighlightRecipientEnchant" }) do
		local h = _G[n]
		if h and not h.optixGlow then
			h.optixGlow = true
			for _, r in ipairs({ h:GetRegions() }) do if IsTex(r) and not r.optix then Gone(r) end end
			local fill = Mine(K:Round(h, "BACKGROUND", "Fill8", 0.30, 0.85, 0.45, 0.10, -6))
			fill:SetAllPoints()
			local edge = Mine(K:Round(h, "BORDER", "Edge8", 0.35, 0.9, 0.5, 0.6, 7))
			edge:SetAllPoints()
		end
	end
	-- the money boxes, found by what they are (any typing box, and the box behind the other player's
	-- money), skipping the game's protected pieces
	local function moneyWalk(o, depth)
		if depth > 6 or not o or (o.IsForbidden and o:IsForbidden()) then return end
		local t = o.GetObjectType and o:GetObjectType()
		local name = (o.GetName and o:GetName()) or ""
		if t == "EditBox" and not o.optixMoney then
			o.optixMoney = true
			for _, r in ipairs({ o:GetRegions() }) do
				if IsTex(r) and not r.optix and not CoinOrIcon(r) then Gone(r) end
			end
			TradeWell(o, o, 2)
		elseif name:find("MoneyInset") then
			-- the frame around a money box: its art off, no box of its own (one box per amount)
			if not o.optixMoney then
				o.optixMoney = true
				for _, r in ipairs({ o:GetRegions() }) do if IsTex(r) and not r.optix then Gone(r) end end
				if o.GetChildren then
					for _, c in ipairs({ o:GetChildren() }) do
						if not (c.IsForbidden and c:IsForbidden()) and c.GetRegions and not c.GetText then
							for _, r in ipairs({ c:GetRegions() }) do if IsTex(r) and not r.optix then Gone(r) end end
						end
					end
				end
			end
		elseif name:find("MoneyBg") then
			if not o.optixMoney then
				o.optixMoney = true
				if IsTex(o) then
					Gone(o)
					TradeWell(o:GetParent() or f, o)
				else
					for _, r in ipairs({ o:GetRegions() }) do if IsTex(r) and not r.optix then Gone(r) end end
					TradeWell(o)
				end
			end
			return
		end
		if o.GetRegions and t ~= "EditBox" then
			for _, r in ipairs({ o:GetRegions() }) do
				local rn = (r.GetName and r:GetName()) or ""
				if IsTex(r) and not r.optix and rn:find("MoneyBg") and not r.optixMoney then
					r.optixMoney = true
					Gone(r)
					TradeWell(o, r)
				end
			end
		end
		if o.GetChildren then
			for _, c in ipairs({ o:GetChildren() }) do pcall(moneyWalk, c, depth + 1) end
		end
	end
	pcall(moneyWalk, f, 0)
	local bg = _G.TradeRecipientMoneyBg
	if bg and not bg.optixMoney and not (bg.IsForbidden and bg:IsForbidden()) then
		bg.optixMoney = true
		if IsTex(bg) then
			Gone(bg)
			TradeWell(bg:GetParent() or f, bg)
		else
			for _, r in ipairs({ bg:GetRegions() }) do if IsTex(r) and not r.optix then Gone(r) end end
			TradeWell(bg)
		end
	end
	for _, n in ipairs({ "TradeRecipientMoneyBgLeft", "TradeRecipientMoneyBgMiddle", "TradeRecipientMoneyBgRight" }) do Gone(_G[n]) end
	-- item names
	for i = 1, 7 do
		for _, who in ipairs({ "Player", "Recipient" }) do
			local name = _G["Trade" .. who .. "Item" .. i .. "Name"]
			if IsFS(name) and not name.optixTradeFont then
				name.optixTradeFont = true
				SetF(name, "med", 12)
			end
			Gone(_G["Trade" .. who .. "Item" .. i .. "NameFrame"])
		end
	end
end

-- the mailbox: each mail a whole clickable row, the message in a darker box (like any mail client),
-- attachment slots in gear-slot wells, and the labels in Optix white
local function MailBox(holder, anchor, inset, alpha)
	if not holder or holder.optixMailBox then return end
	holder.optixMailBox = true
	inset = inset or 0
	local w = Mine(K:Round(holder, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], alpha or 0.9, -7))
	w:SetPoint("TOPLEFT", anchor or holder, "TOPLEFT", -inset, inset)
	w:SetPoint("BOTTOMRIGHT", anchor or holder, "BOTTOMRIGHT", inset, -inset)
	local e = Mine(K:Round(holder, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.25, 7))
	e:SetAllPoints(w)
	return w, e
end
local function LiftAll(o)
	if not o or (o.IsForbidden and o:IsForbidden()) or not o.GetRegions then return end
	for _, r in ipairs({ o:GetRegions() }) do if IsFS(r) then WS.Lift(r) end end
end
local function SlotWell(b)
	if not b or b.optixSlot or (b.IsForbidden and b:IsForbidden()) then return end
	b.optixSlot = true
	for _, r in ipairs({ b:GetRegions() }) do
		if IsTex(r) and not r.optix and r:GetDrawLayer() == "BACKGROUND" then Gone(r) end
	end
	-- (the slot's own texture shows the attached item's icon, so it stays)
	local w = Mine(K:Round(b, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85, -7))
	w:SetPoint("TOPLEFT", -1, 1)
	w:SetPoint("BOTTOMRIGHT", 1, -1)
	local e = Mine(K:Round(b, "OVERLAY", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.22, 6))
	e:SetAllPoints(w)
	b:HookScript("OnEnter", function() e:SetVertexColor(A[1], A[2], A[3], 0.7) end)
	b:HookScript("OnLeave", function() e:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.22) end)
end
function WS.Mail()
	-- the inbox: each mail a row you can click anywhere on
	for i = 1, 7 do
		local row, btn = _G["MailItem" .. i], _G["MailItem" .. i .. "Button"]
		if row and btn and not row.optixMailRow then
			row.optixMailRow = true
			local bg = Mine(K:Round(row, "BACKGROUND", "Fill8", 1, 1, 1, 0.035, -6))
			bg:SetPoint("TOPLEFT", -4, 2)
			bg:SetPoint("BOTTOMRIGHT", 2, -2)
			local edge = Mine(K:Round(row, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.16, -6))
			edge:SetAllPoints(bg)
			row.optixBg, row.optixEdge = bg, edge
			btn:HookScript("OnEnter", function() edge:SetVertexColor(A[1], A[2], A[3], 0.6); bg:SetVertexColor(A[1], A[2], A[3], 0.10) end)
			btn:HookScript("OnLeave", function() edge:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.16); bg:SetVertexColor(1, 1, 1, 0.035) end)
		end
		if row and btn and not InCombatLockdown() then
			local rw, bw = row:GetWidth(), btn:GetWidth()
			if rw and bw and rw > bw then btn:SetHitRectInsets(0, -(rw - bw - 6), 0, 0) end
			-- an empty row shows no card
			local sender = _G["MailItem" .. i .. "Sender"]
			local t = IsFS(sender) and sender:GetText()
			local has = t and not (issecretvalue and issecretvalue(t)) and t ~= ""
			if row.optixBg then row.optixBg:SetShown(has and true or false); row.optixEdge:SetShown(has and true or false) end
		end
	end
	local inbox = _G.InboxFrame
	if inbox then LiftAll(inbox.PrevPageButton); LiftAll(inbox.NextPageButton) end
	-- send mail: the labels, the message box, and the attachment slots
	LiftAll(_G.SendMailNameEditBox)
	LiftAll(_G.SendMailSubjectEditBox)
	local body, scroll = _G.SendMailBodyEditBox, _G.SendMailScrollFrame
	if body and scroll and not scroll.optixMailBox then
		for _, r in ipairs({ body:GetRegions() }) do if IsTex(r) and r.optix then r:Hide() end end
		local bar = scroll.ScrollBar
		local w = MailBox(scroll, scroll, 4, 0.9)
		if w and bar then w:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", -4, -4) end
		scroll:EnableMouse(true)
		scroll:HookScript("OnMouseDown", function() body:SetFocus() end)
	end
	for i = 1, 16 do SlotWell(_G["SendMailAttachment" .. i]) end
	-- on Send Mail the To row sits close under the header, so the title and the X ride a little higher
	local mf = _G.MailFrame
	local send = _G.SendMailFrame
	if mf then
		local up = send and send:IsShown()
		local title = _G.MailFrameTitleText
		if IsFS(title) then
			title:ClearAllPoints()
			title:SetPoint("TOP", mf, "TOP", 0, up and -9 or -17)
			title:SetPoint("LEFT", mf, "LEFT", 60, 0)
			title:SetPoint("RIGHT", mf, "RIGHT", -60, 0)
		end
		local close = _G.MailFrameCloseButton
		if close and not (close:IsProtected() and InCombatLockdown()) then
			close:ClearAllPoints()
			close:SetPoint("TOPRIGHT", mf, "TOPRIGHT", -10, up and -5 or -10)
		end
	end
	-- an open mail: the message in the same darker box, the attachments in their own area
	for _, n in ipairs({ "OpenMailSenderLabel", "OpenMailSubjectLabel", "OpenMailSubject", "OpenMailAttachmentText" }) do
		local fs = _G[n]
		if IsFS(fs) then WS.Lift(fs) end
	end
	local oscroll, of = _G.OpenMailScrollFrame, _G.OpenMailFrame
	if oscroll and of then
		if not of.optixMailLayout then
			of.optixMailLayout = true
			of.optixHead = { MailBox(of, of, 0, 0.35) }
			of.optixBody = { MailBox(oscroll, oscroll, 0, 0.9) }
			local w = Mine(K:Round(of, "BACKGROUND", "Fill8", 1, 1, 1, 0.035, -4))
			local e = Mine(K:Round(of, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.2, -4))
			e:SetAllPoints(w)
			of.optixAttach = { w, e }
		end
		-- three boxes on the same edges: who and what (two lines), the message, the attachments
		local ft, fb = of:GetTop(), of:GetBottom()
		local st, sb = oscroll:GetTop(), oscroll:GetBottom()
		if ft and fb and st and sb then
			local head, body, att = of.optixHead[1], of.optixBody[1], of.optixAttach[1]
			-- the message area moves down to make room for the two header lines (its bottom stays put)
			if not of.optixScrollBottom then
				of.optixScrollBottom = sb - ft
				of.optixScrollLeft = oscroll:GetLeft() - of:GetLeft()
				of.optixScrollW = oscroll:GetWidth()
			end
			-- "Take Attachments" (and the items under it) sit a little higher than the game puts them, so
			-- the icons aren't against the box's bottom edge; the game moves it as rows are added
			local atText = _G.OpenMailAttachmentText
			-- each time the game places one of these, that one spot is raised by 8 (once, from the game's own value)
			local function LiftUp(t)
				if not t or t.optixLift or (t.IsForbidden and t:IsForbidden()) then return end
				t.optixLift = true
				local function again(self, point)
					if self.optixLifting or type(point) ~= "string" then return end
					for k = 1, self:GetNumPoints() do
						local p1, rel, p2, x, y = self:GetPoint(k)
						if p1 == point then
							self.optixLifting = true
							self:SetPoint(p1, rel, p2, x or 0, (y or 0) + 8)
							self.optixLifting = false
							break
						end
					end
				end
				hooksecurefunc(t, "SetPoint", again)
				local pts = {}
				for k = 1, t:GetNumPoints() do pts[k] = { t:GetPoint(k) } end
				for _, pt in ipairs(pts) do again(t, pt[1]) end
			end
			if IsFS(atText) then
				LiftUp(atText)
				-- the items: lifted too, unless they already follow the label (or another item)
				for k = 1, 16 do
					local b = _G["OpenMailAttachmentButton" .. k]
					if b and b.GetNumPoints and b:GetNumPoints() > 0 then
						local _, rel = b:GetPoint(1)
						local follows = rel == atText
						if not follows and type(rel) == "table" and rel.GetName then
							local rn = rel:GetName()
							follows = rn and rn:find("^OpenMailAttachmentButton") ~= nil
						end
						if not follows then LiftUp(b) end
					end
				end
			end
			-- the message ends just above "Take Attachments", measured each time so it can't run over it
			local atTop = IsFS(atText) and atText:GetTop()
			local bottomRel = atTop and (atTop + 18 - ft) or of.optixScrollBottom
			if not InCombatLockdown() then
				oscroll:ClearAllPoints()
				oscroll:SetPoint("TOPLEFT", of, "TOPLEFT", of.optixScrollLeft, -104)
				oscroll:SetSize(of.optixScrollW, math.max(60, -104 - bottomRel))
			end
			if head then
				head:ClearAllPoints()
				head:SetPoint("TOPLEFT", of, "TOPLEFT", 10, -44)
				head:SetPoint("BOTTOMRIGHT", of, "TOPRIGHT", -10, -92)
			end
			if body then
				body:ClearAllPoints()
				body:SetPoint("TOPLEFT", of, "TOPLEFT", 10, -98)
				body:SetPoint("BOTTOMRIGHT", of, "TOPRIGHT", -10, bottomRel - 4)
			end
			-- From and Subject on their own lines: labels in gray, values lined up in one column
			local fromL, subjL = _G.OpenMailSenderLabel, _G.OpenMailSubjectLabel
			local fromV, subjV = _G.OpenMailSender, _G.OpenMailSubject
			local lines = { { fromL, fromV, -58 }, { subjL, subjV, -78 } }
			for _, ln in ipairs(lines) do
				local l, v, y = ln[1], ln[2], ln[3]
				if IsFS(l) then
					l:ClearAllPoints()
					l:SetPoint("LEFT", of, "TOPLEFT", 22, y)
					l:SetJustifyH("LEFT")
					SetF(l, "med", 12)
					l:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
					l.optixLiftFn = function(fs) fs:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end
				end
				if v and not (v.IsForbidden and v:IsForbidden()) then
					v:ClearAllPoints()
					v:SetPoint("LEFT", of, "TOPLEFT", 86, y)
					-- the sender's name is a text inside a small frame: placed itself, so it can't drift away
					local nm = (not IsFS(v)) and v.Name
					if IsFS(nm) then
						nm:ClearAllPoints()
						nm:SetPoint("LEFT", of, "TOPLEFT", 86, y)
						nm:SetPoint("RIGHT", of, "TOPRIGHT", -20, y)
						nm:SetJustifyH("LEFT")
						SetF(nm, "body", 12)
						WS.Lift(nm)
					end
					if IsFS(v) then
						v:SetPoint("RIGHT", of, "TOPRIGHT", -20, y)
						v:SetJustifyH("LEFT")
						if v.SetWordWrap then v:SetWordWrap(false) end
					end
				end
			end
			-- the message text: even padding inside its box
			local item = _G.OpenMailInvoiceItemLabel
			local inv = _G.OpenMailInvoiceFrame
			if IsFS(item) and inv then
				item:ClearAllPoints()
				item:SetPoint("TOPLEFT", inv, "TOPLEFT", 6, -12)
				item:SetJustifyH("LEFT")
				local who = _G.OpenMailInvoicePurchaser
				if IsFS(who) then
					who:ClearAllPoints()
					who:SetPoint("TOPLEFT", item, "BOTTOMLEFT", 0, -6)
					who:SetJustifyH("LEFT")
				end
			end
			-- the attachments: from their label down to just above the buttons
			local at, reply = _G.OpenMailAttachmentText, _G.OpenMailReplyButton
			if att and IsFS(at) and at:GetTop() then
				local bottomY = reply and reply:GetTop() and (reply:GetTop() - fb) + 6 or 40
				att:ClearAllPoints()
				att:SetPoint("TOPLEFT", of, "TOPLEFT", 10, (at:GetTop() - ft) + 8)
				att:SetPoint("BOTTOMRIGHT", of, "BOTTOMRIGHT", -10, bottomY)
			end
		end
	end
	for i = 1, 16 do SlotWell(_G["OpenMailAttachmentButton" .. i]) end
end

-- the group finder: its own titles in the Optix title font, no eye portrait, the role buttons as
-- Optix rings around the flat role icons, and the group list as Optix rows under an Optix header
local ROLE_FLAT = { Tank = "groupfinder-icon-role-large-tank", Healer = "groupfinder-icon-role-large-heal", DPS = "groupfinder-icon-role-large-dps" }
local function LFGRow(row)
	if not row or row.optixLFG or not row.ResultBG then return end
	row.optixLFG = true
	-- this row is styled here: anything the general row styling added is cleared, and it's left alone after
	for _, r in ipairs({ row:GetRegions() }) do if IsTex(r) and r.optix then r:Hide() end end
	row.optix, row.optixRow = true, true
	local header = row.CategoryLabel ~= nil
	for _, k in ipairs({ "ResultBG", "Highlight", "Selected" }) do Gone(row[k]) end
	if header then
		local bg = Mine(K:Round(row, "BACKGROUND", "Fill8", A[1], A[2], A[3], 0.12, -6))
		bg:SetPoint("TOPLEFT", 3, -3)
		bg:SetPoint("BOTTOMRIGHT", -3, 3)
		local e = Mine(K:Round(row, "BORDER", "Edge8", A[1], A[2], A[3], 0.3, -6))
		e:SetAllPoints(bg)
		for _, k in ipairs({ "ExpandIcon", "CollapseIcon" }) do if IsTex(row[k]) then WS.Mark(row[k]) end end
		if IsFS(row.CategoryLabel) then SetF(row.CategoryLabel, "semi", 13); WS.Lift(row.CategoryLabel) end
		return
	end
	local bg = Mine(K:Round(row, "BACKGROUND", "Fill8", 1, 1, 1, 0.035, -6))
	bg:SetPoint("TOPLEFT", 3, -2)
	bg:SetPoint("BOTTOMRIGHT", -3, 2)
	local e = Mine(K:Round(row, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.16, -6))
	e:SetAllPoints(bg)
	local function paint()
		local sel = row.Selected and row.Selected:IsShown()
		local hot = row:IsMouseOver()
		if sel then
			bg:SetVertexColor(A[1], A[2], A[3], 0.18); e:SetVertexColor(A[1], A[2], A[3], 0.7)
		elseif hot then
			bg:SetVertexColor(A[1], A[2], A[3], 0.10); e:SetVertexColor(A[1], A[2], A[3], 0.5)
		else
			bg:SetVertexColor(1, 1, 1, 0.035); e:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.16)
		end
	end
	if row.Selected then
		for _, fn in ipairs({ "Show", "Hide", "SetShown" }) do hooksecurefunc(row.Selected, fn, function() C_Timer.After(0, paint) end) end
	end
	row:HookScript("OnEnter", paint)
	row:HookScript("OnLeave", paint)
	paint()
	for _, k in ipairs({ "Name", "ActivityName", "PlaystyleLabel" }) do if IsFS(row[k]) then WS.Lift(row[k]) end end
end
-- a who list row: an Optix card that lights on hover, and its small buttons (invite) in the Optix gray
local function WhoRow(row)
	if not row or row.optixWho then return end
	row.optixWho = true
	for _, r in ipairs({ row:GetRegions() }) do
		if IsTex(r) then
			local at = Atlas(r)
			local w = Size(r)
			if r.optix then r:Hide()
			elseif (at and at:find("^common%-button%-list")) or (r:GetDrawLayer() == "BACKGROUND" and w > 150) then Gone(r) end
		end
	end
	row.optix, row.optixRow = true, true
	local bg = Mine(K:Round(row, "BACKGROUND", "Fill8", 1, 1, 1, 0.035, -6))
	bg:SetPoint("TOPLEFT", 3, -2)
	bg:SetPoint("BOTTOMRIGHT", -3, 2)
	local e = Mine(K:Round(row, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.16, -6))
	e:SetAllPoints(bg)
	row:HookScript("OnEnter", function() bg:SetVertexColor(A[1], A[2], A[3], 0.10); e:SetVertexColor(A[1], A[2], A[3], 0.5) end)
	row:HookScript("OnLeave", function() bg:SetVertexColor(1, 1, 1, 0.035); e:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.16) end)
	for _, c in ipairs({ row:GetChildren() }) do
		local cw = c.GetWidth and c:GetWidth()
		if cw and cw <= 40 and c.GetRegions and not (c.IsForbidden and c:IsForbidden()) then
			for _, r in ipairs({ c:GetRegions() }) do
				if IsTex(r) and not r.optix and r:GetDrawLayer() ~= "HIGHLIGHT" then
					if r.SetDesaturated then r:SetDesaturated(true) end
					r:SetVertexColor(0.62, 0.74, 0.92)
				end
			end
		end
	end
end
function WS.LFG()
	local f = _G.LFGParentFrame
	if not f then return end
	-- the titles belong to the inner pages: the Optix title, where every window has it
	for _, n in ipairs({ "LFGListingFrameTitleText", "LFGBrowseFrameTitleText", "LFGWhoListFrameTitleText" }) do
		local t = _G[n]
		if IsFS(t) then
			SetF(t, "head", 15)
			t:SetTextColor(C.text[1], C.text[2], C.text[3])
			t:ClearAllPoints()
			t:SetPoint("TOP", f, "TOP", 0, -17)
		end
	end
	if _G.LFGParentFramePortrait then Gone(_G.LFGParentFramePortrait) end
	for _, n in ipairs({ "LFGListingFrame", "LFGBrowseFrame", "LFGWhoListFrame" }) do
		local pg = _G[n]
		if pg and type(pg.PortraitContainer) == "table" then Gone(pg.PortraitContainer) end
	end
	-- the role buttons
	for _, role in ipairs({ "Tank", "Healer", "DPS" }) do
		local b = _G["LFGListingFrameSoloRoleButtonsRoleButton" .. role]
		if b and not b.optixRole then
			b.optixRole = true
			Gone(_G["LFGListingFrameSoloRoleButtonsRoleButton" .. role .. "Background"])
			for _, r in ipairs({ b:GetRegions() }) do
				local at = IsTex(r) and Atlas(r)
				if at and at:find("^UI%-LFG%-RoleIcon") then
					r:SetAtlas(ROLE_FLAT[role])
					r:ClearAllPoints()
					r:SetPoint("CENTER", b, "CENTER", 0, 0)
					r:SetSize(34, 34)
				end
			end
			local well = Mine(b:CreateTexture(nil, "BACKGROUND", nil, -7))
			well:SetTexture("Interface\\AddOns\\Optix\\Kit\\Circle.tga")
			well:SetVertexColor(C.well[1], C.well[2], C.well[3], 0.9)
			well:SetSize(54, 54)
			well:SetPoint("CENTER")
			local ring = Mine(b:CreateTexture(nil, "BORDER", nil, 7))
			ring:SetTexture("Interface\\AddOns\\Optix\\Kit\\Ring.tga")
			ring:SetSize(56, 56)
			ring:SetPoint("CENTER")
			local cb = b.CheckButton
			local function paint()
				local on = cb and cb.GetChecked and cb:GetChecked()
				if on then ring:SetVertexColor(A[1], A[2], A[3], 0.95) else ring:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.45) end
			end
			if cb then
				hooksecurefunc(cb, "SetChecked", paint)
				cb:HookScript("OnClick", paint)
			end
			b:HookScript("OnClick", function() C_Timer.After(0, paint) end)
			paint()
		end
	end
	-- the refresh button's icon in the Optix gray
	local rb = _G.LFGBrowseFrameRefreshButton
	if rb and rb.Icon and not rb.optixQuietIcon then
		rb.optixQuietIcon = true
		if rb.Icon.SetDesaturated then rb.Icon:SetDesaturated(true) end
		rb.Icon:SetVertexColor(0.62, 0.74, 0.92)
	end
	-- the filter options button (a small gear): beside the refresh button in the Optix gray, not
	-- tucked under the close button
	local ob = _G.LFGBrowseFrameOptionsButton
	if ob and rb and not ob.optixPlaced then
		ob.optixPlaced = true
		if ob.Icon then
			if ob.Icon.SetDesaturated then ob.Icon:SetDesaturated(true) end
			ob.Icon:SetVertexColor(0.62, 0.74, 0.92)
			ob.Icon:SetAlpha(1)
		end
		local function place(b)
			if b.optixMoving or InCombatLockdown() then return end
			b.optixMoving = true
			b:ClearAllPoints()
			b:SetPoint("LEFT", rb, "RIGHT", 4, 0)
			b.optixMoving = false
		end
		hooksecurefunc(ob, "SetPoint", place)
		place(ob)
	end
	-- the activity list (the dungeons to list for): each row's check box made fresh, as rows are made
	local act = _G.LFGListingFrameActivityViewScrollBox
	local function ActRow(row)
		if not row or row.optixActRow or (row.IsForbidden and row:IsForbidden()) then return end
		row.optixActRow = true
		local function fix(o, d)
			if not o or d > 3 or (o.IsForbidden and o:IsForbidden()) then return end
			if o.GetObjectType and o:GetObjectType() == "CheckButton" then
				if o.optixSquare then return end
				o.optixSquare = true
				for _, r in ipairs({ o:GetRegions() }) do if IsTex(r) and r.optix then r:Hide(); r.optixDead = true end end
				o.optixCheck, o.optixIcon, o.optixSlot = nil, nil, nil
				local ct = o.GetCheckedTexture and o:GetCheckedTexture()
				if ct then ct.optixCheckMark = nil end
				SkinCheck(o, true)
				return
			end
			if o.GetChildren then for _, c in ipairs({ o:GetChildren() }) do fix(c, d + 1) end end
		end
		fix(row, 0)
		for _, r in ipairs({ row:GetRegions() }) do if IsFS(r) then WS.Lift(r) end end
	end
	if act and not act.optixActHook and ScrollUtil and ScrollUtil.AddAcquiredFrameCallback then
		act.optixActHook = true
		ScrollUtil.AddAcquiredFrameCallback(act, function(_, row) C_Timer.After(0.05, function() pcall(ActRow, row) end) end, act, true)
	end
	if act and act.ForEachFrame then pcall(act.ForEachFrame, act, function(row) pcall(ActRow, row) end) end
	-- the who list: its search icon in the Optix gray, and its results as Optix rows
	local who = _G.LFGWhoListFrame
	if who then
		local ws = who.WhoSearch
		if ws and ws.Icon and not ws.optixQuietIcon then
			ws.optixQuietIcon = true
			if ws.Icon.SetDesaturated then ws.Icon:SetDesaturated(true) end
			ws.Icon:SetVertexColor(0.62, 0.74, 0.92)
		end
		local wbox = who.ScrollBox
		if wbox and not wbox.optixWhoHook then
			wbox.optixWhoHook = true
			if ScrollUtil and ScrollUtil.AddAcquiredFrameCallback then
				ScrollUtil.AddAcquiredFrameCallback(wbox, function(_, row) C_Timer.After(0, function() pcall(WhoRow, row) end) end, wbox, true)
			end
		end
		if wbox and wbox.ForEachFrame then pcall(wbox.ForEachFrame, wbox, function(row) pcall(WhoRow, row) end) end
	end
	-- the group list in its own box, ending above the Send Message and Group Invite buttons
	local list, bar, btn, page = _G.LFGBrowseFrameScrollBox, _G.LFGBrowseFrameScrollBar, _G.LFGBrowseFrameSendMessageButton, _G.LFGBrowseFrame
	if list and bar and btn and page and page:IsShown() and not InCombatLockdown() then
		local lt, ll, pt, pl = list:GetTop(), list:GetLeft(), page:GetTop(), page:GetLeft()
		local bt, bl = bar:GetTop(), bar:GetLeft()
		local top = btn:GetTop()
		if lt and ll and pt and pl and bt and bl and top then
			if not list.optixPlace then
				list.optixPlace = { ll - pl, lt - pt, list:GetWidth() }
				bar.optixPlace = { bl - pl, bt - pt, bar:GetWidth() }
			end
			local bottom = top + 10
			list:ClearAllPoints()
			list:SetPoint("TOPLEFT", page, "TOPLEFT", list.optixPlace[1], list.optixPlace[2])
			list:SetSize(list.optixPlace[3], math.max(60, (pt + list.optixPlace[2]) - bottom))
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", page, "TOPLEFT", bar.optixPlace[1], bar.optixPlace[2])
			bar:SetSize(bar.optixPlace[3], math.max(60, (pt + bar.optixPlace[2]) - bottom))
			if not page.optixListBox then
				page.optixListBox = true
				local w = Mine(K:Round(page, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.55, -4))
				w:SetPoint("TOPLEFT", list, "TOPLEFT", -4, 4)
				w:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 6, -6)
				local e = Mine(K:Round(page, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.22, -4))
				e:SetAllPoints(w)
			end
		end
	end
	-- the group list: rows as they're made
	local box = _G.LFGBrowseFrameScrollBox
	if box and not box.optixLFGHook then
		box.optixLFGHook = true
		if ScrollUtil and ScrollUtil.AddAcquiredFrameCallback then
			ScrollUtil.AddAcquiredFrameCallback(box, function(_, row) C_Timer.After(0, function() pcall(LFGRow, row) end) end, box, true)
		end
	end
	if box and box.ForEachFrame then pcall(box.ForEachFrame, box, function(row) pcall(LFGRow, row) end) end
end

-- WoW Forever's Legacy window (reward track, challenges, tree): its painted pages and bronze frames
-- off; the approved looks on top: cards, gear-slot wells, header bars, the smooth blue bar, and the
-- tree's rings in the Optix colors
local function LegCard(p, alpha, inset)
	if not p or p.optixLegCard or (p.IsForbidden and p:IsForbidden()) then return end
	-- anything the general row styling put on it first is cleared
	for _, r in ipairs({ p:GetRegions() }) do if IsTex(r) and r.optix then r:Hide() end end
	inset = inset or 2
	local bg = Mine(K:Round(p, "BACKGROUND", "Fill8", 1, 1, 1, alpha or 0.035, -6))
	bg:SetPoint("TOPLEFT", inset, -inset)
	bg:SetPoint("BOTTOMRIGHT", -inset, inset)
	local e = Mine(K:Round(p, "BORDER", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.16, -6))
	e:SetAllPoints(bg)
	p.optixLegCard = { bg, e, alpha or 0.035 }
	return bg, e
end
local function LegPaint(p, on)
	local c = p and p.optixLegCard
	if not c then return end
	if on then
		c[1]:SetVertexColor(A[1], A[2], A[3], 0.18); c[2]:SetVertexColor(A[1], A[2], A[3], 0.7)
	else
		c[1]:SetVertexColor(1, 1, 1, c[3]); c[2]:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.16)
	end
end
local function LegHeader(p)
	if not p or p.optixLegHead then return end
	p.optixLegHead = true
	for _, r in ipairs({ p:GetRegions() }) do if IsTex(r) and r.optix then r:Hide() end end
	local bg = Mine(K:Round(p, "BACKGROUND", "Fill8", A[1], A[2], A[3], 0.12, -6))
	bg:SetPoint("TOPLEFT", 1, -1)
	bg:SetPoint("BOTTOMRIGHT", -1, 1)
	local e = Mine(K:Round(p, "BORDER", "Edge8", A[1], A[2], A[3], 0.3, -6))
	e:SetAllPoints(bg)
end
local function LegWell(holder, icon)
	if not holder or holder.optixLegWell or not IsTex(icon) then return end
	holder.optixLegWell = true
	local w = Mine(K:Round(holder, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.85, -7))
	w:SetPoint("TOPLEFT", icon, "TOPLEFT", -3, 3)
	w:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 3, -3)
	local e = Mine(K:Round(holder, "OVERLAY", "Edge8", C.edge[1], C.edge[2], C.edge[3], 0.22, 6))
	e:SetAllPoints(w)
end
local function Tint(r, c, a)
	if r.SetDesaturated then r:SetDesaturated(true) end
	r:SetVertexColor(c[1], c[2], c[3], a or 1)
	r.optix = true
end
local NAVY = { 0.62, 0.74, 0.92 }
local GREEN = { 0.35, 0.9, 0.5 }
local function StateBorder(r)
	local function paint()
		local at = (Atlas(r) or ""):lower()
		if at:find("green") then Tint(r, GREEN, 1)
		elseif at:find("disable") then Tint(r, C.edge, 0.6)
		else Tint(r, A, 1) end
	end
	if not r.optixState then
		r.optixState = true
		hooksecurefunc(r, "SetAtlas", function() C_Timer.After(0, paint) end)
	end
	paint()
end
local function LegBar(b)
	if not b or b.optixLegBar or not b.SetStatusBarTexture then return end
	b.optixLegBar = true
	for _, r in ipairs({ b:GetRegions() }) do
		local at = IsTex(r) and (Atlas(r) or "")
		if at and at:find("^Legacy%-Progressbar") then Gone(r) end
	end
	b:SetStatusBarTexture(WS.SMOOTH)
	b:SetStatusBarColor(WS.BAR[1], WS.BAR[2], WS.BAR[3])
	local bt = b:GetStatusBarTexture()
	if bt then bt.optix = true; bt.optixKeep = true end
	local track = b:CreateTexture(nil, "BACKGROUND", nil, -8)
	track:SetColorTexture(0, 0, 0, 0.55)
	track:SetPoint("TOPLEFT", -1, 1)
	track:SetPoint("BOTTOMRIGHT", 1, -1)
	track.optix = true
	if IsFS(b.Text) then SetF(b.Text, "med", 12); WS.Lift(b.Text) end
end
local function LegWalk(o, depth)
	if not o or depth > 12 or (o.IsForbidden and o:IsForbidden()) then return end
	local t = o.GetObjectType and o:GetObjectType()
	if t == "StatusBar" then LegBar(o) end
	if o.GetRegions then
		for _, r in ipairs({ o:GetRegions() }) do
			if IsTex(r) and not r.optix then
				local at = Atlas(r)
				local al = at and at:lower() or ""
				if al:find("^legacy%-challenge%-bg") or al:find("^legacy%-rewards%-tracker%-background") or al:find("^legacy%-tree%-frame%-background")
					or al:find("toptilestreaks") or al:find("legacy%-tree%-frame%-divider") or al:find("^legacy%-progressbar") then
					Gone(r)
				elseif al:find("^legacy%-challenge%-left%-sub%-tab") then
					if r:GetDrawLayer() == "HIGHLIGHT" then
						Gone(r)
					else
						Gone(r)
						LegCard(o, 0.035, 1)
						local function sel() LegPaint(o, ((Atlas(r) or ""):lower()):find("selected") ~= nil) end
						if not r.optixSel then r.optixSel = true; hooksecurefunc(r, "SetAtlas", function() C_Timer.After(0, sel) end) end
						sel()
					end
				elseif al:find("common%-button%-list%-collapseexpand") then
					Gone(r)
					LegHeader(o)
				elseif al:find("^common%-button%-list%-minus") or al:find("^common%-button%-list%-plus") then
					WS.Mark(r)
				elseif al:find("^legacy%-challenge%-cards%-ribbon") or al:find("legacy%-challenge%-cards%-date%-bg") or al:find("rewards%-tracker%-diamond") then
					Gone(r)
				elseif al == "legacy-challenge-cards" or al:find("^legacy%-rewards%-tracker%-cards") or al == "legacy-tree-frame-card" then
					Gone(r)
					LegCard(o, 0.04, 3)
				elseif al == "legacy-tree-frame-icon-frame" then
					Gone(r)
					LegWell(o, o.texture or o.Icon)
				elseif al:find("rewards%-tracker%-icons%-frame") then
					Gone(r)
					LegWell(o, o.Icon)
				elseif al:find("^legacy%-tree%-frame%-icon%-frame%-") then
					StateBorder(r)
				elseif al:find("legacy%-tree%-frame%-card%-ring") or al:find("legacy%-tree%-frame%-ring%-big") then
					Tint(r, NAVY, 0.9)
				elseif al:find("charactercreate%-ring%-select") or al:find("legacy%-tree%-frame%-card%-glow") then
					Tint(r, A, r:GetAlpha() > 0 and 1 or nil)
				elseif al:find("legacy%-tree%-frame%-points%-bar") then
					Gone(r)
					LegCard(o, 0.035, 0)
				end
			elseif IsFS(r) and not r.optixLegFont then
				r.optixLegFont = true
				WS.Lift(r)
			end
		end
	end
	-- the challenge cards' names a little bigger, like a card's title
	if IsFS(o.Label) and IsFS(o.Description) and not o.optixLegTitle then
		o.optixLegTitle = true
		SetF(o.Label, "semi", 14)
	end
	if o.GetChildren then
		for _, c in ipairs({ o:GetChildren() }) do pcall(LegWalk, c, depth + 1) end
	end
end
-- the dressing room's side panels (the item list and the saved sets): they sit outside the window, so
-- the window pass doesn't reach them. The gold side frame becomes an Optix panel; item names keep their
-- quality colors, the rest of the text goes Optix white.
function WS.DressUp()
	local f = _G.DressUpFrame
	if not f then return end
	for _, k in ipairs({ "CustomSetDetailsPanel", "SetSelectionPanel" }) do
		local p = f[k]
		if type(p) == "table" and p.GetRegions and not (p.IsForbidden and p:IsForbidden()) then
			if not p.optixSide then
				p.optixSide = true
				for _, r in ipairs({ p:GetRegions() }) do
					if IsTex(r) and not r.optix then Gone(r) end
				end
				local before = {}
				for _, r in ipairs({ p:GetRegions() }) do before[r] = true end
				K:SkinPanel(p, { accent = A, radius = 12, glow = false })
				-- the panel's own art is Optix's: kept when the window is styled again
				for _, r in ipairs({ p:GetRegions() }) do
					if not before[r] then r.optix = true; r.optixKeep = true end
				end
				if p.optixGone then p.optixKeep = true end
				p:SetAlpha(1)
			end
			local function walk(o, d)
				if not o or d > 4 then return end
				for _, r in ipairs({ o:GetRegions() }) do
					if IsFS(r) then WS.Lift(r) end
				end
				if o.GetChildren then for _, c in ipairs({ o:GetChildren() }) do walk(c, d + 1) end end
			end
			walk(p, 0)
		end
	end
end

-- The macro window: its title ("Create Macros") is a plain text line of its own rather than the
-- window template's title, so it gets the Optix title font here. The tabs sit right under the top
-- edge, so the close button moves up onto the title line, clear of them.
function WS.Macro()
	local f = _G.MacroFrame
	if not f then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if IsFS(r) and not r.optix then
			local t = r:GetText()
			if t and not (issecretvalue and issecretvalue(t)) and t == (CREATE_MACROS or "Create Macros") then
				SetF(r, "head", 15)
				r:SetTextColor(C.text[1], C.text[2], C.text[3])
				r:ClearAllPoints()
				r:SetPoint("TOP", f, "TOP", 0, -8)
			end
		end
	end
	local cb = f.CloseButton or _G.MacroFrameCloseButton
	if cb and not (cb:IsProtected() and InCombatLockdown()) then
		cb:SetSize(22, 22)
		cb:ClearAllPoints()
		cb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -4)
	end
end

function WS.Legacy()
	local f = _G.LegacySystemFrame
	if not f then return end
	if type(f.PortraitContainer) == "table" then Gone(f.PortraitContainer) end
	-- the side tabs sit outside the window, so the walk doesn't reach them
	for _, k in ipairs({ "LegacyRewardTrackTab", "LegacyChallengeTab", "LegacyTreeTab" }) do
		if type(f[k]) == "table" then pcall(WS.SideTab, f[k]) end
	end
	LegWalk(f, 0)
	-- the search box sits clear of the close button: moved left by however much they'd overlap
	local cb = _G.LegacySystemFrameCloseButton
	local function clear(box)
		if not (box and cb) or box.optixMoving or InCombatLockdown() then return end
		local r, l = box:GetRight(), cb:GetLeft()
		if not (r and l) then return end
		local over = r - (l - 10)
		if over <= 0.5 then return end
		local p, rel, rp, x, y = box:GetPoint(1)
		if not p then return end
		box.optixMoving = true
		box:SetPoint(p, rel, rp, (x or 0) - over, y or 0)
		box.optixMoving = false
	end
	local function findBox(o, depth)
		if not o or depth > 5 or (o.IsForbidden and o:IsForbidden()) then return end
		if type(o.SearchBox) == "table" and o.SearchBox.GetRight then
			local box = o.SearchBox
			if not box.optixClear then
				box.optixClear = true
				hooksecurefunc(box, "SetPoint", function(b) C_Timer.After(0, function() clear(b) end) end)
				box:HookScript("OnShow", function(b) C_Timer.After(0, function() clear(b) end) end)
			end
			clear(box)
		end
		if o.GetChildren then for _, c in ipairs({ o:GetChildren() }) do findBox(c, depth + 1) end end
	end
	findBox(f, 0)
	-- the lists make their rows as you scroll: each styled as it's made
	local function hookBox(box)
		if not box or box.optixLegHook or not (ScrollUtil and ScrollUtil.AddAcquiredFrameCallback) then return end
		box.optixLegHook = true
		ScrollUtil.AddAcquiredFrameCallback(box, function(_, row) C_Timer.After(0, function() pcall(LegWalk, row, 0) end) end, box, true)
	end
	local function find(o, depth)
		if not o or depth > 6 or (o.IsForbidden and o:IsForbidden()) then return end
		if type(o.ScrollTarget) == "table" then hookBox(o) end
		if o.GetChildren then for _, c in ipairs({ o:GetChildren() }) do find(c, depth + 1) end end
	end
	find(f, 0)
end

-- the menu's own background art, repainted in place (the game won't let addons add art to its menus,
-- and anything layered separately ends up over the choices): its gold turned Optix blue, its fill navy
local function MenuBg(t)
	if t.optixPainting then return end
	t.optixPainting = true
	t.optixKeep = true
	t:SetAlpha(1)
	if t.SetDesaturated then t:SetDesaturated(false) end
	-- the Optix panel fill (dark navy, rounded), drawn in the menu's own background texture
	if t.SetTextureSliceMargins then
		t:SetTexture(K.media .. "Fill8")
		t:SetTextureSliceMargins(8, 8, 8, 8)
		if t.SetTextureSliceMode then t:SetTextureSliceMode(0) end
	else
		t:SetColorTexture(1, 1, 1, 1)
	end
	t:SetVertexColor(0.05, 0.08, 0.17, 1)
	t.optixPainting = false
end
-- the game's dropdown menus (every dropdown opens one through the same menu system): the gold-edged
-- frame becomes an Optix panel, radio buttons and check boxes turn Optix gray with blue marks, and the
-- text is Optix white. Styled each time one opens, since their rows are made fresh.
-- The menu system reuses its rows, textures and text between openings (and moves them from row to
-- row), so nothing is cached on a piece: every pass reads each row as it is now and sets it outright.
local function RowTick(row)
	if not (row and row.GetRegions) then return nil end
	local best, bx
	for _, r in ipairs({ row:GetRegions() }) do
		if IsTex(r) and r.optixTick and r:IsShown() then
			local x = r:GetLeft() or 0
			if not best or x < bx then best, bx = r, x end
		end
	end
	return best
end
local function PlaceText(fs)
	if fs.optixMoving then return end
	local tick = RowTick(fs:GetParent())
	if not tick then return end
	fs.optixMoving = true
	fs:ClearAllPoints()
	fs:SetPoint("LEFT", tick, "RIGHT", 6, 0)
	fs.optixMoving = false
end
local function PlaceGlow(hl)
	if hl.optixMoving then return end
	local row = hl:GetParent()
	-- the menu this row is in (a submenu has its own panel)
	local m = row
	while m and not m.optixMenuBgTex do m = m.GetParent and m:GetParent() end
	m = m or WS.openMenu
	local bg = m and m.optixMenuBgTex
	if not (bg and row) then return end
	local tick = RowTick(row)
	local text
	for _, r in ipairs({ row:GetRegions() }) do if IsFS(r) and r:IsShown() then text = r break end end
	local bl, br, rl, rr = bg:GetLeft(), bg:GetRight(), row:GetLeft(), row:GetRight()
	if not (bl and br and rl and rr) then return end
	-- starts at the text (the circle or box stays out of it); rows without a box start at the panel edge
	local left = bl + 5
	if tick and tick:GetRight() then left = tick:GetRight() + 2 end
	hl.optixMoving = true
	hl:ClearAllPoints()
	hl:SetPoint("TOPLEFT", row, "TOPLEFT", left - rl, 0)
	hl:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", (br - 5) - rr, 0)
	hl.optixMoving = false
end
-- the box art: the game swaps one texture between the empty box and the picked mark, so the picked
-- state is read from which art the game asks for
local function PaintTick(t, atlas)
	if t.optixPainting then return end
	t.optixPainting = true
	local a = (atlas or ""):lower()
	-- the menu system hands its textures from row to row: one that's now something else (a raid
	-- marker's icon, say) goes back to the game's own colors
	if a ~= "" and not (a:find("dropdown") and (a:find("tick") or a:find("check"))) then
		if t.SetDesaturated then t:SetDesaturated(false) end
		t:SetVertexColor(1, 1, 1, 1)
		t:SetTexCoord(0, 1, 0, 1)
		t.optixPainting = false
		return
	end
	if a ~= "" then
		t.optixOn = not a:find("tickradial") and not a:find("ticksquare")
		-- the same texture is reused between radio and check menus, so its shape is read each time too
		if a:find("radial") then t.optixRound = true
		elseif a:find("square") or a:find("checkmark") or a:find("check") then t.optixRound = false end
	end
	local on = t.optixOn
	-- check menus: the game draws an empty box and lays a separate check mark over it when picked.
	-- Both keep the game's own shape and size (so every row matches); the box turns Optix gray and
	-- the check Optix blue.
	if not t.optixRound then
		t:SetTexCoord(0, 1, 0, 1)
		if t.SetDesaturated then t:SetDesaturated(true) end
		if a:find("checkmark") or a:find("check") and not a:find("ticksquare") then
			t:SetVertexColor(A[1] + 0.25, A[2] + 0.25, A[3] + 0.05, 1)
		else
			t:SetVertexColor(0.62, 0.74, 0.92, 0.85)
		end
		t.optixPainting = false
		return
	end
	-- The box keeps the size and place the game gives it (the game lines the text up against it, and
	-- moving either one comes undone when the menu is reused). The Optix art is drawn smaller inside
	-- that space instead, which also leaves a gap before the text.
	local file = t.optixRound and (on and "Circle.tga" or "Ring.tga") or "Fill8"
	t:SetTexture("Interface\\AddOns\\Optix\\Kit\\" .. file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE", "TRILINEAR")
	if t.SetTextureSliceMargins then pcall(t.ClearTextureSlice, t) end
	local pad = 0.17
	t:SetTexCoord(-pad, 1 + pad, -pad, 1 + pad)
	if on then
		t:SetVertexColor(A[1], A[2], A[3], 1)
	elseif t.optixRound then
		t:SetVertexColor(C.edge[1] + 0.25, C.edge[2] + 0.25, C.edge[3] + 0.3, 0.9)
	else
		t:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 0.8)
	end
	t.optixPainting = false
end
local function MenuWalk(o, depth, menu)
	if not o or depth > 8 or (o.IsForbidden and o:IsForbidden()) then return end
	local hasTick = false
	if o.GetRegions then
		for _, r in ipairs({ o:GetRegions() }) do
			if IsTex(r) and not r.optix then
				local al = (Atlas(r) or ""):lower()
				if al:find("dropdown%-bg") then
					MenuBg(r)
				elseif r.optixTick or ((al:find("ticksquare") or al:find("tickradial") or al:find("radialtick") or al:find("checkmark")) and al:find("dropdown")) then
					-- the game's round or square box becomes an Optix one (repainted in place: the game
					-- won't let addons add art to its menus)
					if not r.optixTick then
						r.optixTick = true
						r.optixRound = al:find("radial") ~= nil
						hooksecurefunc(r, "SetAtlas", function(t, atlas) PaintTick(t, atlas) end)
						PaintTick(r, al)
					end
					if r:IsShown() then hasTick = true end
				elseif r.optixHL or TexFile(r) == 136810 then
					-- the gold row glow on hover: a soft Optix blue, spanning the panel's inside edge to edge
					if not r.optixHL then
						r.optixHL = true
						r:SetColorTexture(A[1], A[2], A[3], 0.22)
						hooksecurefunc(r, "SetPoint", PlaceGlow)
						hooksecurefunc(r, "SetAllPoints", PlaceGlow)
					end
					PlaceGlow(r)
				end
			end
		end
		-- (the row's text is left as the game draws it: the game doesn't let addons change fonts in
		-- its menus, and trying taints them)
	end
	if o.GetChildren then for _, c in ipairs({ o:GetChildren() }) do MenuWalk(c, depth + 1, menu) end end
end
-- submenus (like Target Marker Icon) are menus of their own beside the first one, under the same
-- parent: any newly shown one gets the same styling
local function Submenus(root)
	local par = root.GetParent and root:GetParent()
	if not par then return end
	for _, c in ipairs({ par:GetChildren() }) do
		if c ~= root and c:IsShown() and not (c.IsForbidden and c:IsForbidden()) and c.GetRegions then
			if c.optixMenuBgTex then
				MenuWalk(c, 0, c)
			elseif c:GetFrameStrata() == root:GetFrameStrata() then
				for _, r in ipairs({ c:GetRegions() }) do
					if IsTex(r) and ((Atlas(r) or ""):lower()):find("dropdown%-bg") then WS.StyleMenu(c, true) break end
				end
			end
		end
	end
end
function WS.StyleMenu(m, sub)
	if not m or (m.IsForbidden and m:IsForbidden()) then return end
	for _, r in ipairs({ m:GetRegions() }) do
		if IsTex(r) and ((Atlas(r) or ""):lower()):find("dropdown%-bg") then
			if not r.optixMenuBg then
				r.optixMenuBg = true
				hooksecurefunc(r, "SetAtlas", MenuBg)
				hooksecurefunc(r, "SetVertexColor", function(t) if not t.optixPainting then MenuBg(t) end end)
			end
			MenuBg(r)
			m.optixMenuBgTex = r
			-- The blue edge lives on a frame of Optix's own over the menu, not inside it: a frame added
			-- inside a menu gets counted in the menu's layout, and submenus (like Target Marker Icon)
			-- then open squashed to nothing.
			WS.menuEdges = WS.menuEdges or setmetatable({}, { __mode = "k" })
			local e = WS.menuEdges[m]
			if not e then
				e = CreateFrame("Frame", nil, UIParent)
				e:EnableMouse(false)
				local t = K:Round(e, "OVERLAY", "Edge8", A[1], A[2], A[3], 0.55, 7)
				t:SetAllPoints(e); t.optix = true
				WS.menuEdges[m] = e
			end
			e:ClearAllPoints()
			e:SetAllPoints(r)
			e:SetFrameStrata(m:GetFrameStrata())
			e:SetFrameLevel(m:GetFrameLevel() + 20)
			e:Show()
		end
	end
	MenuWalk(m, 0, m)
	if sub then return end
	WS.openMenu = m
	-- rows can arrive or be rebuilt after the menu opens (long lists, scrolling): look again a few
	-- times a second while it's open
	if WS.menuTicker then WS.menuTicker:Cancel() end
	local n = 0
	WS.menuTicker = C_Timer.NewTicker(0.1, function(tk)
		n = n + 1
		-- menus that have closed lose their edge (submenus included)
		for menu, e in pairs(WS.menuEdges or {}) do if not menu:IsShown() then e:Hide() end end
		if not m:IsShown() or n > 600 then tk:Cancel(); if WS.menuTicker == tk then WS.menuTicker = nil end return end
		WS.openMenu = m
		local ok, err = pcall(MenuWalk, m, 0, m)
		if not ok and WS.MenuNote then WS.MenuNote("walk error", err) end
		ok, err = pcall(Submenus, m)
		if not ok and WS.MenuNote then WS.MenuNote("submenu error", err) end
	end)
end
-- finds whichever menu is open (from the dropdown that opened it, or the menu system) and styles it;
-- what it found goes to /optix debug's notes so a miss can be traced
local function MenuNote(k, v)
	_G.OptixDevDump = _G.OptixDevDump or {}
	local d = _G.OptixDevDump["menus"]
	if type(d) ~= "table" then d = {}; _G.OptixDevDump["menus"] = d end
	d[k] = tostring(v)
end
WS.MenuNote = MenuNote
local function StyleOpen(from)
	local mgr = Menu and Menu.GetManager and select(2, pcall(Menu.GetManager))
	local m = from and from.menu
	if not m and type(mgr) == "table" and mgr.GetOpenMenu then m = select(2, pcall(mgr.GetOpenMenu, mgr)) end
	MenuNote("last", (from and "dropdown" or "menu system") .. ": " .. (m and "menu found" or "no menu"))
	if type(m) == "table" and m.GetRegions then
		local ok, err = pcall(WS.StyleMenu, m)
		if not ok then
			MenuNote("error", err)
			if K.NoteError then K:NoteError("Optix", "Menu styling: " .. tostring(err), debugstack and debugstack() or nil, "error") end
		end
	end
end
function WS.HookDropdown(f)
	if f.optixMenuHook or (f.IsForbidden and f:IsForbidden()) then return end
	f.optixMenuHook = true
	local function later() C_Timer.After(0, function() StyleOpen(f) end); C_Timer.After(0.05, function() StyleOpen(f) end) end
	if type(f.OnMenuOpened) == "function" then hooksecurefunc(f, "OnMenuOpened", later) end
	f:HookScript("OnMouseDown", later)
end
function WS.Menus()
	if WS.menusHooked or not (Menu and Menu.GetManager) then MenuNote("manager", Menu and "no GetManager" or "no Menu"); return end
	local ok, mgr = pcall(Menu.GetManager)
	if not ok or type(mgr) ~= "table" then MenuNote("manager", "GetManager failed"); return end
	WS.menusHooked = true
	local function after()
		C_Timer.After(0, function() StyleOpen(nil) end)
	end
	local hooked = {}
	for _, fn in ipairs({ "OpenMenu", "OpenContextMenu", "OpenSubmenu" }) do
		if type(mgr[fn]) == "function" then hooksecurefunc(mgr, fn, after); hooked[#hooked + 1] = fn end
	end
	MenuNote("manager", "hooked " .. table.concat(hooked, ", "))
end

-- the flight master's map: its picture is a plain texture the game swaps per continent, so it's kept
-- (never stripped) and lifted above the Optix panel
function WS.TaxiMap()
	local f = _G.TaxiFrame
	if not f then return end
	for _, m in ipairs({ f.InsetBg, _G.TaxiMap, f.TaxiMap, f.Map }) do
		if IsTex(m) then
			m.optix = true
			m.optixKeep = true
			m:SetAlpha(1)
			m:SetDrawLayer("ARTWORK", -8)
			m:Show()
		end
	end
	local r = _G.TaxiRouteMap
	if r and r.SetFrameLevel then r:SetFrameLevel(f:GetFrameLevel() + 2) end
	-- room for the header: the map moves down (and the window grows) so the title and the X sit
	-- above it, at the same height as on every other Optix window
	local map = f.InsetBg
	if not f.optixRoom and IsTex(map) and not InCombatLockdown() and f:GetTop() and map:GetTop() then
		local need = math.floor(46 - (f:GetTop() - map:GetTop()) + 0.5)
		f.optixRoom = true
		if need > 0 then
			local function down(o)
				if not (o and o.GetNumPoints) then return end
				local pts = {}
				for i = 1, o:GetNumPoints() do pts[i] = { o:GetPoint(i) } end
				o:ClearAllPoints()
				for _, p in ipairs(pts) do
					local rel = p[2]
					local moves = rel == f or rel == nil
					o:SetPoint(p[1], rel, p[3], p[4] or 0, (p[5] or 0) - (moves and need or 0))
				end
			end
			down(map)
			down(r)
			f:SetHeight(f:GetHeight() + need)
		end
	end
	-- the lines showing a flight's route
	for i = 1, 64 do
		local t = _G["TaxiRoute" .. i]
		if not t then break end
		t.optix, t.optixKeep = true, true
		t:SetAlpha(1)
	end
end
function WS.RaidManager()
	local f = _G.CompactRaidFrameManager
	if not f then return end
	if not f.optixPanel then
		f.optixPanel = true
		Gone(f.Background)
		local before = {}
		for _, r in ipairs({ f:GetRegions() }) do before[r] = true end
		K:SkinPanel(f, { accent = A, radius = 12, glow = false })
		for _, r in ipairs({ f:GetRegions() }) do if not before[r] then r.optix = true end end
	end
	RaidWalk(f, 0)
end

local EDGES = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge",
	"BottomEdge", "LeftEdge", "RightEdge", "Center" }
-- the game's "World refresh in 7 Minutes" banner: the Optix panel and fonts, its glow in Optix blue
function WS.Shard()
	local f = _G.ShardTransferImminentFrame
	if f and not f.optixShard then
		f.optixShard = true
		for _, k in ipairs(EDGES) do Gone(f[k]) end
		local before = {}
		for _, r in ipairs({ f:GetRegions() }) do before[r] = true end
		K:SkinPanel(f, { accent = A, radius = 8, glow = false, stars = false })
		for _, r in ipairs({ f:GetRegions() }) do if not before[r] then r.optix = true end end
		local txt = _G.ShardTransferImminentFrameText
		if IsFS(txt) then SetF(txt, "med", 12); txt:SetTextColor(C.text[1], C.text[2], C.text[3]) end
		local glow = _G.ShardTransferImminentFrameGlowFrame
		if IsTex(glow) then
			if glow.SetDesaturated then glow:SetDesaturated(true) end
			glow:SetVertexColor(A[1], A[2], A[3], 1)
		end
	end
	-- its small arrow button (it shows the banner again): an Optix arrow button
	local mb = _G.ShardTransferImminentMinimizeButton
	if mb and not mb.optixGlyph then
		for _, k in ipairs(EDGES) do Gone(mb[k]) end
		Glyph(mb, "next")
		local mg = _G.ShardTransferImminentMinimizeButtonGlowFrame
		if IsTex(mg) then
			if mg.SetDesaturated then mg:SetDesaturated(true) end
			mg:SetVertexColor(A[1], A[2], A[3], 1)
			mg.optix = true
		end
	end
end
function WS.HookAll()
	pcall(WS.Tips)
	pcall(WS.Shard)
	pcall(WS.RaidManager)
	pcall(WS.LootAll)
	pcall(WS.Menus)
	-- the refresh banner's pieces are made only when a refresh is coming: look for them now and then
	-- (and the party and raid tools change as the group does)
	if not WS.lateTicker and C_Timer and C_Timer.NewTicker then
		WS.lateTicker = C_Timer.NewTicker(2, function()
			local rm = _G.CompactRaidFrameManager
			if rm and rm:IsShown() then pcall(WS.RaidManager) end
			pcall(WS.Shard)
			pcall(WS.Tips)
			local f, mb = _G.ShardTransferImminentFrame, _G.ShardTransferImminentMinimizeButton
			if f and not f.optixShardHook then
				f.optixShardHook = true
				f:HookScript("OnShow", function() pcall(WS.Shard) end)
			end
			if mb and not mb.optixShardHook then
				mb.optixShardHook = true
				mb:HookScript("OnShow", function() pcall(WS.Shard) end)
			end
		end)
	end
	if _G.ShardTransferImminentFrame and not WS.shardHook then
		WS.shardHook = true
		_G.ShardTransferImminentFrame:HookScript("OnShow", function() pcall(WS.Shard) end)
		if _G.ShardTransferImminentMinimizeButton then
			_G.ShardTransferImminentMinimizeButton:HookScript("OnShow", function() pcall(WS.Shard) end)
		end
	end
	if StaticPopup_Show and not WS.popHook then
		WS.popHook = true
		hooksecurefunc("StaticPopup_Show", function() WS.Popups(); C_Timer.After(0, WS.Popups) end)
	end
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
ev:RegisterEvent("GLOBAL_MOUSE_UP")
ev:SetScript("OnEvent", function(_, event, arg)
	if event == "GLOBAL_MOUSE_UP" then
		for f, go in pairs(WS.quick or {}) do if f:IsShown() then go() end end
	elseif event == "PLAYER_LOGIN" then C_Timer.After(0.4, Init)
	elseif WS.on then C_Timer.After(0, WS.HookAll) end     -- a window that loads when it's first opened
end)
