-- Optix Bars: the quest and gossip windows (talking to an NPC, taking and turning in quests) in
-- Optix's style. Same windows, same buttons, same behavior: the parchment, stone frame, and
-- portrait ring give way to a dark panel with a thin border and soft shadow, a title bar with the
-- Optix accent, light text, and flat buttons. Off under General in /optixbars (then /reload).
local ADDON, root = ...
local ns = root.Bars
local D = {}
ns.Dialogs = D

local A = { 0.36, 0.67, 1.0 }
local TEXT = { 0.88, 0.89, 0.92 }
local HEAD = { 1.0, 0.82, 0.30 }
local GOLD = { 1.0, 0.78, 0.25 }          -- these are quest windows: a warm gold theme, not the Optix blue
local CHAT = { 0.62, 0.80, 1.0 }          -- plain conversation options

local function Cfg() return ns.db.global end

-- hide the textures drawn on a frame itself (not its children)
local function Strip(f)
	if not f or not f.GetRegions then return end
	for _, r in ipairs({ f:GetRegions() }) do
		if r.IsObjectType and r:IsObjectType("Texture") and not r.optix then
			r:SetAlpha(0)
		end
	end
end

local function Mine(t) t.optix = true return t end

-- the Optix night sky (Kit\OptixKit.lua), marked so Strip leaves it alone
local function Panel(f, alpha)
	local before = {}
	for _, r in ipairs({ f:GetRegions() }) do before[r] = true end
	local bg = OptixKit:SkinPanel(f, { accent = GOLD, radius = 12, alpha = alpha or 0.97 })
	for _, r in ipairs({ f:GetRegions() }) do if not before[r] then r.optix = true end end
	return bg
end

---------------------------------------------------------------------------
-- Buttons: flat dark squares with a light label and an accent on hover
---------------------------------------------------------------------------
-- primary: the way forward (Accept, Continue, Complete), filled with the Optix blue.
-- secondary: the way out (Decline, Cancel, Goodbye), a lighter grey with a visible edge.
local LOOK = {
	primary = { bg = { 0.16, 0.38, 0.68 }, hover = { 0.24, 0.50, 0.86 }, edge = { 0.45, 0.72, 1.0 } },
	secondary = { bg = { 0.20, 0.21, 0.245 }, hover = { 0.28, 0.295, 0.34 }, edge = { 0.40, 0.42, 0.48 } },
}

local function SkinButton(b, primary)
	if not b or b.optixSkinned then return end
	b.optixSkinned = true
	local look = primary and LOOK.primary or LOOK.secondary
	for _, r in ipairs({ b:GetRegions() }) do
		if r.IsObjectType and r:IsObjectType("Texture") then r:SetAlpha(0) end
	end
	for _, k in ipairs({ "Left", "Middle", "Right", "LeftSeparator", "RightSeparator" }) do
		if b[k] and b[k].SetAlpha then b[k]:SetAlpha(0) end
	end
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then t:SetAlpha(0) end
	end
	local bg = Mine(b:CreateTexture(nil, "BACKGROUND", nil, -7))
	bg:SetAllPoints()
	-- a soft light along the top so it reads as a raised button
	local shine = Mine(b:CreateTexture(nil, "BACKGROUND", nil, -6))
	shine:SetPoint("TOPLEFT", 1, -1)
	shine:SetPoint("TOPRIGHT", -1, -1)
	shine:SetHeight(1)
	shine:SetColorTexture(1, 1, 1, primary and 0.25 or 0.12)
	local edge = ns:CreateBorder(b, "OVERLAY")
	local fs = b.GetFontString and b:GetFontString()
	local hover = false
	local function Paint()
		local on = b:IsEnabled()
		local c = hover and on and look.hover or look.bg
		local k = on and 1 or 0.45
		bg:SetColorTexture(c[1] * k, c[2] * k, c[3] * k, 1)
		local e = look.edge
		ns:ColorBorder(edge, e[1] * k, e[2] * k, e[3] * k, 1)
		if fs then
			if on then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(0.5, 0.52, 0.56) end
		end
	end
	b:HookScript("OnEnter", function() hover = true Paint() end)
	b:HookScript("OnLeave", function() hover = false Paint() end)
	b:HookScript("OnEnable", Paint)
	b:HookScript("OnDisable", Paint)
	b:HookScript("OnShow", Paint)
	if fs then
		local font, size = fs:GetFont()
		if font then fs:SetFont(font, math.max(size or 12, 12), "") end
		fs:SetShadowOffset(1, -1)
		fs:SetShadowColor(0, 0, 0, 0.8)
	end
	Paint()
end

local function SkinClose(b)
	if not b or b.optixSkinned then return end
	b.optixSkinned = true
	for _, r in ipairs({ b:GetRegions() }) do
		if r.IsObjectType and r:IsObjectType("Texture") then r:SetAlpha(0) end
	end
	for _, fn in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
		local t = b[fn] and b[fn](b)
		if t then t:SetAlpha(0) end
	end
	local x = b:CreateFontString(nil, "OVERLAY")
	x:SetFont("Fonts\\ARIALN.TTF", 16, "")
	x:SetPoint("CENTER", 0, 1)
	x:SetText("×")
	x:SetTextColor(0.75, 0.77, 0.82)
	b:HookScript("OnEnter", function() x:SetTextColor(1, 0.35, 0.35) end)
	b:HookScript("OnLeave", function() x:SetTextColor(0.75, 0.77, 0.82) end)
	b:SetSize(22, 22)
end

---------------------------------------------------------------------------
-- A window: the stone frame, portrait, and parchment off; a dark panel and title bar on
---------------------------------------------------------------------------
local function SkinWindow(f)
	if not f or f.optixSkinned then return end
	f.optixSkinned = true
	Strip(f)
	for _, k in ipairs({ "NineSlice", "Inset", "TitleContainer", "TopTileStreaks", "Bg", "Background", "BG" }) do
		local c = f[k]
		if c then
			if c.GetRegions then
				Strip(c)
				if c.NineSlice then Strip(c.NineSlice) end
				if c.Bg and c.Bg.SetAlpha then c.Bg:SetAlpha(0) end
			elseif c.SetAlpha then
				c:SetAlpha(0)
			end
		end
	end
	local name = f:GetName()
	for _, p in ipairs({ f.PortraitContainer or false, f.portrait or false, name and _G[name .. "Portrait"] or false,
		name and _G[name .. "PortraitFrame"] or false }) do
		if p then p:SetAlpha(0) end
	end
	Panel(f)
	-- a line under the title band
	local line = Mine(f:CreateTexture(nil, "BORDER", nil, 6))
	line:SetPoint("TOPLEFT", 1, -25)
	line:SetPoint("TOPRIGHT", -1, -25)
	line:SetHeight(1)
	line:SetColorTexture(0.612, 0.816, 1, 0.14)
	-- the quest "!" next to the name
	local title = (f.TitleContainer and f.TitleContainer.TitleText) or f.TitleText or (name and _G[name .. "TitleText"])
	if title then
		OptixKit.SetFont(title, "head", 14)
		title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
		title:ClearAllPoints()
		title:SetPoint("TOP", f, "TOP", 8, -6)
		local mark = Mine(f:CreateTexture(nil, "ARTWORK"))
		mark:SetSize(16, 16)
		mark:SetPoint("RIGHT", title, "LEFT", -4, 0)
		if not (mark.SetAtlas and pcall(mark.SetAtlas, mark, "QuestNormal")) then
			mark:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
		end
	end
	SkinClose(f.CloseButton or (name and _G[name .. "CloseButton"]))
end

---------------------------------------------------------------------------
-- Text: light on dark instead of brown on parchment
---------------------------------------------------------------------------
local function Color(fs, c)
	if fs and fs.SetTextColor then fs:SetTextColor(c[1], c[2], c[3]) end
end

local function FixCodes(fs)
	if not (fs and fs.GetText) then return end
	local t = fs:GetText()
	if not t or (issecretvalue and issecretvalue(t)) then return end
	-- the dark blue and black the game uses on parchment
	local n = t:gsub("|[cC][fF][fF]0008[eE]8", "|cff5cabff"):gsub("|[cC][fF][fF]000000", "|cffe0e2e8")
	if n ~= t then fs:SetText(n) end
end

local HEADS = { "QuestInfoTitleHeader", "QuestInfoDescriptionHeader", "QuestInfoObjectivesHeader", "QuestProgressTitleText",
	"QuestProgressRequiredItemsText", "CurrentQuestsText", "AvailableQuestsText" }
local BODY = { "QuestInfoDescriptionText", "QuestInfoObjectivesText", "QuestInfoGroupSize", "QuestInfoRewardText",
	"QuestProgressText", "QuestProgressRequiredMoneyText", "GreetingText", "QuestInfoQuestType", "QuestInfoTimerText",
	"QuestInfoSpellObjectiveLearnLabel" }

-- a tinted bar behind each row (gold for quests, none for talk) and a highlight under the pointer
local ROW = { quest = { 1.0, 0.78, 0.25, 0.10 }, done = { 1.0, 0.82, 0.2, 0.22 }, active = { 0.6, 0.6, 0.62, 0.08 } }
local function StyleRow(f, kind)
	if not f.optixRow then
		local r = Mine(f:CreateTexture(nil, "BACKGROUND", nil, -8))
		r:SetPoint("TOPLEFT", -4, 1)
		r:SetPoint("BOTTOMRIGHT", 4, -1)
		f.optixRow = r
		local hl = f.GetHighlightTexture and f:GetHighlightTexture()
		if hl then hl:SetColorTexture(1, 0.85, 0.4, 0.14) hl:ClearAllPoints() hl:SetAllPoints(r) end
	end
	local c = ROW[kind]
	if c then f.optixRow:SetColorTexture(c[1], c[2], c[3], c[4]) f.optixRow:Show() else f.optixRow:Hide() end
end

function D.RecolorQuest()
	for _, n in ipairs(HEADS) do Color(_G[n], HEAD) end
	for _, n in ipairs(BODY) do Color(_G[n], TEXT) end
	local r = QuestInfoRewardsFrame
	if r then
		Color(r.Header, HEAD)
		for _, k in ipairs({ "ItemChooseText", "ItemReceiveText", "PlayerTitleText", "QuestSessionBonusReward" }) do Color(r[k], TEXT) end
		if r.XPFrame then Color(r.XPFrame.ReceiveText, TEXT) end
		for _, b in ipairs(r.RewardButtons or {}) do
			if b.NameFrame then b.NameFrame:SetAlpha(0) end
			Color(b.Name, TEXT)
		end
	end
	for i = 1, 20 do
		local o = _G["QuestInfoObjective" .. i]
		if not o then break end
		local _, g = o:GetTextColor()
		-- finished objectives stay dim, the rest light
		if g and g < 0.3 then Color(o, TEXT) end
	end
	for i = 1, 10 do
		local b = _G["QuestProgressItem" .. i]
		if not b then break end
		if b.NameFrame then b.NameFrame:SetAlpha(0) end
		Color(b.Name or _G["QuestProgressItem" .. i .. "Name"], TEXT)
	end
	-- the quest picker when an NPC offers several
	local pool = QuestFrameGreetingPanel and QuestFrameGreetingPanel.titleButtonPool
	if pool and pool.EnumerateActive then
		for b in pool:EnumerateActive() do
			local fs = b.GetFontString and b:GetFontString()
			local done = b.isActive and b.questID and C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(b.questID)
			StyleRow(b, done and "done" or (b.isActive and "active" or "quest"))
			Color(fs, b.isActive and not done and { 0.78, 0.74, 0.62 } or GOLD)
			FixCodes(fs)
		end
	end
end

-- what a row in the NPC's list is: an available quest, one to turn in, one still in progress, or talk
local function RowKind(f)
	local data = f.GetElementData and select(2, pcall(f.GetElementData, f))
	local info = type(data) == "table" and (data.info or data) or nil
	if type(info) ~= "table" then return "talk" end
	if info.questID or info.questLevel or info.isComplete ~= nil or info.frequency then
		if info.isComplete then return "done" end
		local bt = type(data) == "table" and data.buttonType
		if bt and GOSSIP_BUTTON_TYPE_ACTIVE_QUEST and bt == GOSSIP_BUTTON_TYPE_ACTIVE_QUEST then return "active" end
		return "quest"
	end
	return "talk"
end

function D.RecolorGossip()
	local gp = GossipFrame and GossipFrame.GreetingPanel
	local box = gp and gp.ScrollBox
	if not (box and box.ForEachFrame) then return end
	box:ForEachFrame(function(f)
		if f.GreetingText then Color(f.GreetingText, TEXT) return end
		local fs = f.GetFontString and f:GetFontString()
		if not fs then return end
		local kind = RowKind(f)
		StyleRow(f, kind)
		if kind == "talk" then Color(fs, CHAT)
		elseif kind == "active" then Color(fs, { 0.78, 0.74, 0.62 })
		else Color(fs, GOLD) end
		FixCodes(fs)
	end)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
local function Init()
	if D.done or not ns.db or not (GossipFrame or QuestFrame) then return end
	D.done = true
	-- (they're left where the game puts them: moving them made them stutter as they opened)
	Cfg().dialogPos = nil
	if Cfg().dialogs == false or (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded)("ElvUI") then return end
	local ok, err = pcall(function()
		-- the game's quest fonts are dark brown for parchment
		for _, f in ipairs({ QuestFont or false, QuestFontLeft or false, QuestFontNormalSmall or false, QuestFontHighlight or false }) do
			if f then f:SetTextColor(TEXT[1], TEXT[2], TEXT[3]) end
		end
		for _, f in ipairs({ QuestTitleFont or false, QuestTitleFontBlackShadow or false }) do
			if f then f:SetTextColor(HEAD[1], HEAD[2], HEAD[3]) end
		end

		if GossipFrame then
			SkinWindow(GossipFrame)
			local gp = GossipFrame.GreetingPanel
			if gp then
				Strip(gp)
				SkinButton(gp.GoodbyeButton)
			end
			if GossipFrame.Update then hooksecurefunc(GossipFrame, "Update", D.RecolorGossip) end
			GossipFrame:HookScript("OnShow", function() C_Timer.After(0, D.RecolorGossip) end)
		end
		if QuestFrame then
			SkinWindow(QuestFrame)
			for _, n in ipairs({ "QuestFrameDetailPanel", "QuestFrameProgressPanel", "QuestFrameRewardPanel", "QuestFrameGreetingPanel" }) do
				local p = _G[n]
				if p then
					Strip(p)
					for _, k in ipairs({ "Bg", "SealMaterialBG", "MaterialTopLeft", "MaterialTopRight", "MaterialBotLeft", "MaterialBotRight" }) do
						if p[k] and p[k].SetAlpha then p[k]:SetAlpha(0) end
					end
				end
			end
			for _, n in ipairs({ "QuestFrameAcceptButton", "QuestFrameCompleteButton", "QuestFrameCompleteQuestButton" }) do
				SkinButton(_G[n], true)
			end
			for _, n in ipairs({ "QuestFrameDeclineButton", "QuestFrameGoodbyeButton", "QuestFrameGreetingGoodbyeButton", "QuestFrameCancelButton" }) do
				SkinButton(_G[n], false)
			end
			if QuestInfoSealFrame then QuestInfoSealFrame:SetAlpha(0) end
			if QuestInfo_Display then hooksecurefunc("QuestInfo_Display", D.RecolorQuest) end
			for _, fn in ipairs({ "QuestFrameProgressItems_Update", "QuestFrameGreetingPanel_OnShow", "QuestFrame_SetMaterial" }) do
				if _G[fn] then hooksecurefunc(fn, function() C_Timer.After(0, D.RecolorQuest) end) end
			end
			QuestFrame:HookScript("OnShow", function() C_Timer.After(0, D.RecolorQuest) end)
		end
	end)
	if not ok then ns.Print("|cffff6060Quest window styling stopped after an error|r (please report): " .. tostring(err)) end
end

D.Init = Init

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() C_Timer.After(0.2, Init) end)
