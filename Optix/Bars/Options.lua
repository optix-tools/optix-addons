-- Optix Bars: options window (/optix bars); shares the Optix settings kit
local ADDON, root = ...
root.Bars = root.Bars or {}
local ns = root.Bars
local O = { pages = {}, nav = {} }
local KEY = "bars"
ns.Options = O

local K = OptixKit
local floor = math.floor
root:KitShim(O, ns, KEY)

local function L(...)
	local t, a = {}, { ... }
	for i = 1, #a, 2 do t[#t + 1] = { value = a[i], text = a[i + 1] } end
	return t
end

---------------------------------------------------------------------------
-- Option lists
---------------------------------------------------------------------------
local PCT = function(v) return floor(v * 100 + 0.5) .. "%" end
local AUTO = function(v) return v == 0 and "Auto" or tostring(floor(v + 0.5)) end
local OUTLINE = L("NONE", "None (soft shadow)", "OUTLINE", "Outline", "THICKOUTLINE", "Thick outline")
local VISIBILITY = L("ALWAYS", "Always", "COMBAT", "Only in combat", "NOCOMBAT", "Only out of combat", "HIDDEN", "Hidden")
local RANGE = L("BOTH", "Tint icon and keybind", "ICON", "Tint the icon", "HOTKEY", "Color the keybind text", "NONE", "Off")
local TEXTMODE = L("MOUSEOVER", "On mouseover", "ALWAYS", "Always", "NEVER", "Never")
local TVIS = L("ALWAYS", "Always", "NOCOMBAT", "Only out of combat", "HIDDEN", "Hidden")
local XPFMT = L("cur_max_pct", "1,234 / 5,600  (22%)", "cur_max", "1,234 / 5,600", "pct", "22%", "remaining", "4,366 to level")
local REPFMT = L("full", "Name: Standing  1,200 / 6,000", "name", "Name: Standing", "pct", "Name: 20%")

---------------------------------------------------------------------------
-- Page builders
---------------------------------------------------------------------------
function O:BuildGeneral()
	local p = self:NewPage("General", "Global look and behavior. Bar changes made in combat apply when combat ends.")
	local F = p.frame
	local apply = function() ns:Refresh() end

	p:Header("Appearance")
	p:Add(self:Dropdown(F, "Font", "global.font", function() return ns:MediaList("font") end, apply, "font"))
	p:Add(self:Dropdown(F, "Bar texture (XP / reputation)", "global.texture", function() return ns:MediaList("texture") end, apply, "texture"))
	p:Add(self:Dropdown(F, "Font outline", "global.fontOutline", OUTLINE, apply))
	p:Add(self:Color(F, "Border color", "global.borderColor", apply))
	p:Add(self:Check(F, "Drop shadows", "global.shadow", apply))
	p:Add(self:Slider(F, "Global scale", "global.scale", 0.5, 2, 0.05, apply, PCT))
	p:Add(self:Check(F, "Glow on procs (e.g. Nightfall makes Shadow Bolt glow)", "global.procGlow", apply))
	p:Add(self:Color(F, "Proc glow color", "global.procColor", function()
		ns:ForEachButton(function(b) if b.Glow then ns:ColorGlow(b.Glow) end end)
	end))
	p:Add(self:Check(F, "Play a sound when a proc lights up", "global.procSound", apply))

	p:Header("DoT tracking")
	p:Add(self:Check(F, "Light up DoTs that are missing or about to expire", "global.dotGlow", apply))
	p:Add(self:Check(F, "Show time left on DoT buttons", "global.dotTimer", apply))
	p:Add(self:Check(F, "Mark nameplates of mobs that need a DoT", "global.plateMarks", apply,
		"On every mob you're DoTing, a glow and the icons of any DoT from your bars that's missing or about to run out. Click the nameplate to target it."))
	p:Add(self:Slider(F, "Warn when a DoT has this many seconds left", "global.dotWarn", 0, 8, 0.5, apply))
	p:Add(self:Color(F, "DoT glow color", "global.dotColor", apply))
	p:Add(self:Check(F, "Track DoTs", "global.dotTrack", apply))
	p:Add(self:TextField(F, "Also track these spells (names, comma separated)", "global.dotExtra", function() ns:Refresh() end))
	p:NewRow()
	p:Note("Corruption, Curse of Agony, Immolate, Siphon Life, Shadow Word: Pain, Moonfire, Serpent Sting, and other common DoTs are tracked automatically. "
		.. "Add any others above, for example Drain Life.")

	p:Header("Range and resources")
	p:Add(self:Dropdown(F, "Out-of-range indicator", "global.rangeIndicator", RANGE, apply))
	p:Add(self:Color(F, "Out of range: icon tint", "global.rangeColor", apply))
	p:Add(self:Color(F, "Out of range: keybind text", "global.rangeHotkeyColor", apply))
	p:Add(self:Color(F, "Keybind text (normal)", "global.hotkeyColor", apply))
	p:Add(self:Color(F, "Not enough mana", "global.manaColor", apply))
	p:Add(self:Color(F, "Unusable", "global.unusableColor", apply))

	p:Header("Behavior")
	p:Add(self:Check(F, "Lock buttons (hold the move key and drag to move spells)", "global.lockButtons", apply))
	p:Add(self:Check(F, "Style the quest and gossip windows", "global.dialogs", function() O.reloadNeeded = true O:UpdateFooter() end,
		"Talking to NPCs, taking and turning in quests: a dark panel with light text instead of parchment. Changing it needs a /reload."))
	p:Add(self:Check(F, "Style the character window", "global.characterSkin", function() O.reloadNeeded = true O:UpdateFooter() end,
		"The character window (C) in the Optix night-sky look: same tabs and buttons, and other addons' buttons on it keep working. Changing it needs a /reload."))
	p:Add(self:Check(F, "Style the game's other windows", "global.windowSkin", function() O.reloadNeeded = true O:UpdateFooter() end,
		"Professions, the spellbook, talents, friends and guild, vendors, mail, trainers, crafting, achievements, collections, and the rest, in the Optix night-sky look. Changing it needs a /reload."))
	p:Add(self:Check(F, "Swap gear when I mount and get off", "global.mountGear", function() if ns.MountGear then ns.MountGear.Check() end end,
		"Puts on one equipment set when you're mounted and another when you're back on foot, however you get off. In combat it waits until combat ends."))
	p:NewRow()
	for _, it in ipairs({ { "Gear set while mounted", "mountSet" }, { "Gear set on foot", "groundSet" } }) do
		local key = it[2]
		p:Add(self:TextField(F, it[1], { get = function() return ns.db.global[key] or "" end,
			set = function(v) ns.db.global[key] = strtrim(v or "") end }))
	end
	p:Note("Use the names of sets from the game's equipment manager (in the character window), exactly as written.")
	p:Add(self:Dropdown(F, "Move key", "global.moveKey",
		L("CTRL", "Ctrl", "ALT", "Alt", "SHIFT", "Shift", "BLIZZARD", "The game's pick-up key (Interface settings)"), apply))
	p:NewRow()
	p:Note("Hold the move key and drag a button to move its spell to another slot. While the key is held, clicking a "
		.. "button does nothing, so it never casts by accident. If you self-cast with that key, pick another one.")
	p:Add(self:Check(F, "Bar 1 follows stance / form / stealth", "global.stancePaging", apply,
		"Warriors, Druids, and Rogues: bar 1 swaps to the stance, form, or stealth page like the default UI."))

	p:Header("Keybinds")
	p:Add(self:Button(F, "Keybind mode", function() ns:SetBindMode(not ns.bindMode) end, nil, true))
	p:NewRow()
	p:Note("Hover any button and press a key (with Shift, Ctrl, or Alt if you like). Esc clears that button. Bindings you already had on the default bars carry over automatically.")

	p:Header("Hide Blizzard bars")
	local reload = function() O.reloadNeeded = true; O:UpdateFooter() end
	p:Add(self:Check(F, "Action bars", "global.hideBlizzard.actionbars", reload))
	p:Add(self:Check(F, "Stance bar", "global.hideBlizzard.stance", reload))
	p:Add(self:Check(F, "Pet bar", "global.hideBlizzard.pet", reload))
	p:Add(self:Check(F, "XP and reputation bars", "global.hideBlizzard.tracking", reload))
	p:Add(self:Check(F, "Micro menu", "global.hideBlizzard.micro", reload))
	p:Add(self:Check(F, "Bags bar", "global.hideBlizzard.bags", reload))
	p:Note("Takes effect after a /reload. The vehicle bar is always left alone.")

	p:Header("Positioning")
	p:Add(self:Button(F, "Unlock bars", function() if ns.unlocked then ns:Lock() else ns:Unlock() end end, nil, true))
	p:Add(self:Button(F, "Reset all positions", function() ns:ResetPositions() end))
	p:Finish()
	return p
end

local SUBTITLES = {
	bar1 = "Your main bar. Uses the default UI's main action bar slots and keybinds, and pages with stance or form.",
	bar2 = "Uses the default UI's Bottom Left bar slots and keybinds.",
	bar3 = "Uses the default UI's Bottom Right bar slots and keybinds.",
	bar4 = "Uses the default UI's Right bar slots and keybinds.",
	bar5 = "Uses the default UI's Right Bar 2 slots and keybinds.",
	bar6 = "Uses action page 2 (the page Shift+mouse wheel switches the default main bar to).",
	pet = "Your pet's abilities. Right-click a button to toggle autocast (gold edge = autocast on).",
	stance = "Stances, forms, auras, and stealth for classes that have them.",
	micro = "Character, spellbook, quests, and the rest. Clicks go straight to Blizzard's own buttons, so every window opens normally.",
	bags = "Backpack and bag slots. Click to open, drag a bag onto a slot to equip it. The number on the backpack is free space.",
}
local ICONSTYLE = L("OPTIX", "Optix (flat icons)", "BLIZZARD", "Blizzard art")

function O:BuildBar(key)
	local def = ns.barDefs[1]
	for _, d in ipairs(ns.barDefs) do if d.key == key then def = d end end
	local p = self:NewPage(def.label, SUBTITLES[key])
	local F = p.frame
	local b = "bars." .. key .. "."
	local apply = function() ns:Refresh(key) end
	local maxButtons = def.count or 12

	p:Header("Bar")
	p:Add(self:Check(F, "Enabled", b .. "enabled", apply))
	p:Add(self:Dropdown(F, "Show", b .. "visibility", VISIBILITY, apply))
	local forward = def.kind == "micro" or def.kind == "bags"
	if not forward then p:Add(self:Slider(F, "Buttons", b .. "buttons", 1, maxButtons, 1, apply)) end
	p:Add(self:Slider(F, "Buttons per row", b .. "perRow", 1, forward and 14 or maxButtons, 1, apply))
	p:Add(self:Slider(F, "Button size", b .. "size", 16, 64, 1, apply))
	p:Add(self:Slider(F, "Spacing", b .. "spacing", 0, 20, 1, apply))
	p:Add(self:Slider(F, "Scale", b .. "scale", 0.5, 2, 0.05, apply, PCT))
	p:Add(self:Slider(F, "Opacity", b .. "alpha", 0, 1, 0.05, apply, PCT))
	if not def.kind or def.kind == "pet" then
		p:Add(self:Check(F, "Show empty buttons", b .. "showEmpty", apply))
	end
	if def.kind == "micro" then
		p:Add(self:Dropdown(F, "Icon style", b .. "iconStyle", ICONSTYLE, apply))
	elseif def.kind == "bags" then
		p:Add(self:Check(F, "Show bag slots (not just backpack)", b .. "bagSlots", apply))
		p:Add(self:Check(F, "Show keyring", b .. "keyring", apply))
		p:Add(self:Check(F, "Free space on backpack", b .. "freeSlots", apply))
	end

	p:Header("Mouseover fade")
	p:Add(self:Check(F, "Fade out until moused over", b .. "fade", apply))
	p:Add(self:Slider(F, "Faded opacity", b .. "fadeAlpha", 0, 1, 0.05, apply, PCT))

	if forward then
		if def.kind == "bags" then
			p:Header("Text")
			p:Add(self:Slider(F, "Free space text size (0 = auto)", b .. "countSize", 0, 24, 1, apply, AUTO))
		end
		p:Finish()
		return p
	end
	p:Header("Text")
	p:Add(self:Check(F, "Show keybinds", b .. "hotkeys", apply))
	p:Add(self:Slider(F, "Keybind size (0 = auto)", b .. "hotkeySize", 0, 24, 1, apply, AUTO))
	if not def.kind then
		p:Add(self:Check(F, "Show macro names", b .. "macroNames", apply))
		p:Add(self:Slider(F, "Macro name size (0 = auto)", b .. "macroSize", 0, 24, 1, apply, AUTO))
		p:Add(self:Slider(F, "Stack / charge size (0 = auto)", b .. "countSize", 0, 24, 1, apply, AUTO))
		p:NewRow()
	end
	p:Add(self:Check(F, "Show cooldown numbers", b .. "cooldownText", apply))
	p:Add(self:Slider(F, "Cooldown number size (0 = auto)", b .. "cooldownSize", 0, 30, 1, apply, AUTO))
	p:Finish()
	return p
end

local TRACK_SUB = {
	xp = "Hidden automatically at max level. Blue fill means you have rested XP; the lighter extension shows how far it reaches.",
	rep = "Shows the faction you are watching. Pick one in the Reputation panel (\"Show as experience bar\"). Click the bar to open reputation.",
	petxp = "Hunter pet experience. Hidden when your pet has no experience to earn.",
}

function O:BuildTracking(key)
	local label = ({ xp = "XP Bar", rep = "Reputation Bar", petxp = "Pet XP Bar" })[key]
	local p = self:NewPage(label, TRACK_SUB[key])
	local F = p.frame
	local b = "tracking." .. key .. "."
	local apply = function() ns:LayoutTracking() end

	p:Header("Bar")
	p:Add(self:Check(F, "Enabled", b .. "enabled", apply))
	p:Add(self:Dropdown(F, "Show", b .. "visibility", TVIS, apply))
	p:Add(self:Slider(F, "Width", b .. "width", 60, 1600, 1, apply))
	p:Add(self:Slider(F, "Height", b .. "height", 2, 40, 1, apply))
	p:Add(self:Slider(F, "Scale", b .. "scale", 0.5, 2, 0.05, apply, PCT))
	p:Add(self:Slider(F, "Opacity", b .. "alpha", 0, 1, 0.05, apply, PCT))
	p:Add(self:Check(F, "Tick marks (every 5%)", b .. "ticks", apply))
	p:NewRow()

	p:Header("Mouseover fade")
	p:Add(self:Check(F, "Fade out until moused over", b .. "fade", apply))
	p:Add(self:Slider(F, "Faded opacity", b .. "fadeAlpha", 0, 1, 0.05, apply, PCT))

	p:Header("Text")
	p:Add(self:Dropdown(F, "Show text", b .. "text", TEXTMODE, apply))
	p:Add(self:Dropdown(F, "Format", b .. "format", key == "rep" and REPFMT or XPFMT, apply))
	p:Add(self:Slider(F, "Text size", b .. "textSize", 7, 24, 1, apply))
	if key == "xp" then p:Add(self:Check(F, "Include rested XP", b .. "rested", apply)) end
	p:Finish()
	return p
end

function O:BuildMinimap()
	local p = self:NewPage("Minimap", "A square minimap in Optix's style, with the zone, coordinates, and clock in a bar under it.")
	local F = p.frame
	local b = "global.minimap."
	local reload = function() O.reloadNeeded = true O:UpdateFooter() end
	local apply = function() if ns.Minimap then ns.Minimap.Apply() end end
	p:Header("Minimap")
	p:Add(self:Check(F, "Style the minimap", b .. "enabled", reload,
		"Square, with a thin border, a zone bar under it, and the addon buttons in a row. Turning it off needs a /reload."))
	p:Add(self:Slider(F, "Size", b .. "scale", 0.5, 2, 0.05, apply, PCT))
	p:Add(self:Check(F, "Show coordinates", b .. "coords", apply))
	p:Add(self:Check(F, "Show the clock", b .. "clock", apply))
	p:Add(self:Dropdown(F, "Addon buttons", b .. "buttons", L("ALWAYS", "Always shown", "HOVER", "Only when you point at the minimap", "NONE", "Never shown"), apply))
	p:NewRow()
	p:Note("Mouse wheel over the map zooms it. Click the zone bar for the world map, right-click it for the calendar. "
		.. "Move it with Unlock bars, like a bar. Size scales the map, its bar, and the buttons together.")
	p:Finish()
	return p
end

function O:BuildProfiles()
	local p = self:NewPage("Profiles", "Profiles are shared across characters. Each character remembers which profile it uses.")
	local F = p.frame
	p:Header("Active profile")
	p:Add(self:Dropdown(F, "Profile",
		{ get = function() return ns.profileName end, set = function(v) ns:SetProfile(v) end },
		function()
			local t = {}
			for name in pairs(OptixBarsDB.profiles) do t[#t + 1] = { value = name, text = name } end
			table.sort(t, function(x, y) return x.text < y.text end)
			return t
		end))
	p:NewRow()

	p:Header("New profile (copies current)")
	local input = self:Input(F)
	p:Add(input)
	p:Add(self:Button(F, "Create", function()
		local name = strtrim(input:GetText() or "")
		if name ~= "" then
			ns:NewProfile(name)
			input:SetText("")
			input:ClearFocus()
		end
	end, nil, true))

	p:Header("Manage")
	local function Confirm(text, fn)
		local btn
		btn = self:Button(F, text, function()
			if btn.armed then
				btn.armed = nil
				btn.text:SetText(text)
				fn()
			else
				btn.armed = true
				btn.text:SetText("|cffff6060Click again to confirm|r")
				C_Timer.After(3, function()
					if btn.armed then
						btn.armed = nil
						btn.text:SetText(text)
					end
				end)
			end
		end)
		return btn
	end
	p:Add(Confirm("Reset current profile", function() ns:ResetProfile() end))
	p:Add(Confirm("Delete current profile", function()
		if ns.profileName == "Default" then
			ns.Print("The Default profile can't be deleted.")
		else
			ns:DeleteProfile(ns.profileName)
		end
	end))
	p:Finish()
	return p
end

---------------------------------------------------------------------------
-- Settings window entry (the shared Optix window)
---------------------------------------------------------------------------
local function Bar(key, label, short) return { key = key, label = label, short = short, build = function() return O:BuildBar(key) end } end
local function Track(key, label, short) return { key = key, label = label, short = short, build = function() return O:BuildTracking(key) end } end

K:Register(KEY, {
	title = "Bars", order = 11, version = root.version, slashWord = "bars",
	accent = { 0.36, 0.67, 1.0 },
	canOpen = function() return ns.db ~= nil end,
	pages = {
		{ key = "general", label = "General", build = function() return O:BuildGeneral() end },
		{ key = "bars16", label = "Bars 1 – 6", variants = {
			Bar("bar1", "Bar 1", "1"), Bar("bar2", "Bar 2", "2"), Bar("bar3", "Bar 3", "3"),
			Bar("bar4", "Bar 4", "4"), Bar("bar5", "Bar 5", "5"), Bar("bar6", "Bar 6", "6") } },
		{ key = "petstance", label = "Pet & Stance", variants = { Bar("pet", "Pet Bar", "Pet"), Bar("stance", "Stance Bar", "Stance") } },
		{ key = "microbags", label = "Micro Menu & Bags", variants = { Bar("micro", "Micro Menu", "Micro menu"), Bar("bags", "Bags", "Bags") } },
		{ key = "tracking", label = "XP & Reputation", variants = {
			Track("xp", "XP Bar", "XP"), Track("rep", "Reputation Bar", "Reputation"), Track("petxp", "Pet XP Bar", "Pet XP") } },
		{ key = "minimap", label = "Minimap", build = function() return O:BuildMinimap() end },
		{ key = "profiles", label = "Profiles", build = function() return O:BuildProfiles() end },
	},
	actions = {
		{ text = function() return ns.unlocked and "Lock bars" or "Unlock bars" end,
			onClick = function() if ns.unlocked then ns:Lock() else ns:Unlock() end end },
		{ text = function() return ns.bindMode and "Keybinds: on" or "Keybind mode" end,
			onClick = function() ns:SetBindMode(not ns.bindMode) end,
			tip = "Hover any button and press a key to bind it." },
		{ text = function() return O.reloadNeeded and "|cffffd060Reload UI (needed)|r" or "Reload UI" end,
			onClick = function() ReloadUI() end },
	},
})
