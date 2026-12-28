-- Optix on Titan Panel: one button with the Optix icon. Left-click it for a menu of every Optix
-- setting page and tool (and the other Optix addons you have); right-click for Titan's own
-- options for the button. Only made when Titan Panel is loaded.
local ADDON, root = ...

local TITAN = (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded)
if not (TITAN and TITAN("Titan")) then return end

local ID = "Optix"
local ICON = "Interface\\Icons\\Spell_Holy_MagicalSentry"
local BLUE = "|cff5cabff"

local function Loaded(name)
	local fn = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	return fn and fn(name)
end

local function Slash(key, msg)
	local fn = SlashCmdList and SlashCmdList[key]
	if fn then pcall(fn, msg or "") end
end

local K = OptixKit

local function Hex(c)
	return string.format("|cff%02x%02x%02x", math.floor((c[1] or 1) * 255), math.floor((c[2] or 1) * 255), math.floor((c[3] or 1) * 255))
end

local function Both(method)
	for _, key in ipairs({ "UF", "Bars" }) do
		local m = root[key]
		if m and m[method] then pcall(m[method], m) end
	end
end

-- the menu, for left-click (and at the top of Titan's right-click menu). It's built
-- from every Optix addon that has registered with the settings window, so a new
-- addon shows up here by itself: its sections, then its own buttons (open the map,
-- swap fishing gear, and so on).
local function Fill(menu)
	local function Head(text) menu:CreateTitle(text) end
	Head(BLUE .. "Optix|r")
	menu:CreateButton("All Optix settings", function() K:Open(K.active or "uf") end)
	menu:CreateDivider()
	for _, m in ipairs(K:Sorted()) do
		local a = m.accent
		local label = string.format("|T%sCircle.tga:10:10:0:0:64:64:0:64:0:64:%d:%d:%d|t  %s", K.media, math.floor(a[1] * 255), math.floor(a[2] * 255), math.floor(a[3] * 255), m.title)
		local sub = menu:CreateButton(label, function() K:Open(m.key) end)
		local nested = sub and sub.CreateButton
		local function Add(text, fn)
			if nested then sub:CreateButton(text, fn) end
		end
		if nested then
			if sub.CreateTitle then sub:CreateTitle(Hex(m.accent) .. m.title .. "|r") end
			for _, pg in ipairs(m.pages) do
				Add(pg.label, function() K:Open(m.key, pg.key) end)
			end
			if m.actions and #m.actions > 0 then
				if sub.CreateDivider then sub:CreateDivider() end
				for _, act in ipairs(m.actions) do
					local text = type(act.text) == "function" and act.text() or act.text
					Add(text, function() act.onClick() end)
				end
			end
			if m.titan and #m.titan > 0 and not (m.actions and #m.actions > 0) and sub.CreateDivider then sub:CreateDivider() end
			for _, t in ipairs(m.titan or {}) do
				local text = type(t.text) == "function" and t.text() or t.text
				Add(text, t.onClick)
			end
		end
	end
	menu:CreateDivider()
	local unlocked = root.UF and root.UF.unlocked
	menu:CreateButton(unlocked and "Lock frames and bars" or "Unlock frames and bars (move things)", function() Both(unlocked and "Lock" or "Unlock") end)
	menu:CreateButton((root.UF and root.UF.testMode) and "Stop test mode" or "Test mode (preview frames)", function()
		if root.UF and root.UF.ToggleTest then root.UF:ToggleTest() end
	end)
	menu:CreateButton((root.Bars and root.Bars.bindMode) and "Stop keybind mode" or "Keybind mode", function()
		if root.Bars and root.Bars.SetBindMode then root.Bars:SetBindMode(not root.Bars.bindMode) end
	end)
	menu:CreateDivider()
	menu:CreateButton("Memory use (10 seconds)", function() Slash("OPTIX", "mem") end)
	menu:CreateButton("Report a bug", function() K:BugReport() end)
end

local function ShowMenu(owner)
	if MenuUtil and MenuUtil.CreateContextMenu then
		MenuUtil.CreateContextMenu(owner, function(_, rootDescription) Fill(rootDescription) end)
	else
		root:Toggle()
	end
end

-- Titan's right-click menu: the same list (Titan adds its own show/hide options under it)
local function TitanMenu(owner, rootDescription)
	Fill(rootDescription)
end

local function ButtonText()
	return "", BLUE .. "Optix|r"
end

local function Tooltip()
	return "Left-click: Optix settings and tools\nRight-click: Titan options for this button"
end

local f = CreateFrame("Frame", nil, UIParent)
local ok, b = pcall(CreateFrame, "Button", "TitanPanel" .. ID .. "Button", f, "TitanPanelComboTemplate")
if not ok or not b then return end
b:SetFrameStrata("FULLSCREEN")
b.registry = {
	id = ID,
	category = "Interface",
	version = root.version,
	menuText = "Optix",
	menuContextFunction = TitanMenu,
	buttonTextFunction = ButtonText,
	tooltipTitle = "Optix",
	tooltipTextFunction = Tooltip,
	icon = ICON,
	iconWidth = 16,
	notes = "Quick access to every Optix addon's settings and tools, plus unlocking, test and keybind modes.",
	controlVariables = { ShowIcon = true, ShowLabelText = true, ShowColoredText = false, DisplayOnRightSide = true },
	savedVariables = { ShowIcon = true, ShowLabelText = true, DisplayOnRightSide = false },
}
b:SetScript("OnShow", function(self)
	if Titan_G and Titan_G.plugins and Titan_G.plugins.OnShow then Titan_G.plugins.OnShow(self) end
end)
b:SetScript("OnClick", function(self, button)
	if button == "LeftButton" then
		ShowMenu(self)
	elseif Titan_G and Titan_G.plugins and Titan_G.plugins.OnClick then
		Titan_G.plugins.OnClick(self, button)
	end
end)
