-- Optix Unit Frames: in-game options window (/optix)
local ADDON, root = ...
root.UF = root.UF or {}
local ns = root.UF
local O = { pages = {}, nav = {} }
local KEY = "uf"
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
local HEALTH_FMT = L("none", "None", "cur", "Current", "pct", "Percent", "cur_pct", "Current + Percent",
	"cur_max", "Current / Max", "deficit", "Deficit")
local POWER_FMT = L("none", "None", "cur", "Current", "pct", "Percent", "cur_pct", "Current + Percent", "cur_max", "Current / Max")
local PORTRAIT = L("NONE", "None", "3D", "3D Model", "2D", "2D Portrait", "CLASS", "Class Icon")
local SIDES = L("LEFT", "Left", "RIGHT", "Right")
local POS = L("TOP", "Above", "BOTTOM", "Below", "LEFT", "Left", "RIGHT", "Right", "INSIDE", "Inside (corner)")
local GROW = L("RIGHT", "Right", "LEFT", "Left")
local GROUPGROW = L("DOWN", "Down", "UP", "Up", "RIGHT", "Right", "LEFT", "Left")
local TIPS = L("ALWAYS", "Always", "OOC", "Out of combat", "NEVER", "Never")
local COLORMODE = L("class", "Class / Reaction", "dark", "Dark (class-colored loss)", "gradient", "Health gradient", "custom", "Custom color")
local OUTLINE = L("NONE", "None (soft shadow)", "OUTLINE", "Outline", "THICKOUTLINE", "Thick outline")
local PCT = function(v) return floor(v * 100 + 0.5) .. "%" end
local AUTO = function(v) return v == 0 and "Auto" or tostring(floor(v + 0.5)) end
local TIMERPOS = L("CENTER", "Center", "TOP", "Top (inside)", "BOTTOM", "Bottom (inside)", "BELOW", "Below icon")
local TEXTOUTLINE = L("NONE", "None (soft shadow)", "OUTLINE", "Outline", "THICKOUTLINE", "Thick outline")

---------------------------------------------------------------------------
-- Page builders
---------------------------------------------------------------------------
function O:BuildGeneral()
	local p = self:NewPage("General", "Global look and behavior. Changes apply instantly; frame changes made in combat apply when combat ends.")
	local F = p.frame
	local apply = function() ns:Refresh() end

	p:Header("Appearance")
	p:Add(self:Dropdown(F, "Bar texture", "global.texture", function() return ns:MediaList("texture") end, apply, "texture"))
	p:Add(self:Dropdown(F, "Font", "global.font", function() return ns:MediaList("font") end, apply, "font"))
	p:Add(self:Dropdown(F, "Font outline", "global.fontOutline", OUTLINE, apply))
	p:Add(self:Check(F, "Font shadow", "global.fontShadow", apply))
	p:Add(self:Dropdown(F, "Health color", "global.healthColor", COLORMODE, apply))
	p:Add(self:Color(F, "Custom health color", "global.customColor", apply))
	p:Add(self:Slider(F, "Background brightness", "global.bgDarkness", 0, 1, 0.01, apply, PCT))
	p:Add(self:Slider(F, "Background opacity", "global.bgAlpha", 0, 1, 0.01, apply, PCT))
	p:Add(self:Color(F, "Border color", "global.borderColor", apply))
	p:Add(self:Check(F, "Drop shadows", "global.shadow", apply))
	p:Add(self:Check(F, "Color debuff borders by type", "global.dispelColors", function() O.reloadNeeded = true; O:UpdateFooter() end,
		"Magic blue, curse purple, poison green, and so on. Experimental on WoW Forever; takes effect after /reload."))

	p:Header("Behavior")
	p:Add(self:Check(F, "Shift + click sets focus", "global.shiftFocus", apply))
	p:Add(self:Check(F, "Fade out-of-range party", "global.rangeFade", apply))
	p:Add(self:Slider(F, "Out-of-range opacity", "global.oorAlpha", 0.1, 1, 0.05, apply, PCT))
	p:Add(self:Slider(F, "Global scale", "global.scale", 0.5, 2, 0.05, apply, PCT))

	p:Header("Layer")
	p:Add(self:Check(F, "Keep unit frames above other windows", "global.frameAbove", apply,
		"Puts Optix's unit frames above the world map and most other windows, so clicks always reach them. Some map addons leave an invisible map layer across the screen that otherwise catches your clicks. Turn off to keep them at the normal layer."))

	p:Header("DoT forecast (does it die?)")
	p:Add(self:Check(F, "Show the damage your DoTs still have to do", "global.dotForecast", apply,
		"Striped section at the end of the target and Enemies health bars. If it reaches the left edge, your DoTs will finish the mob. Uses the DoTs tracked under Bars > DoT tracking."))
	p:Add(self:Check(F, "Show a skull when your DoTs will kill it", "global.dotForecastSkull", apply,
		"Shown when the game lets Optix read the mob's health. In combat it sometimes doesn't; the stripes still show."))
	p:Add(self:Color(F, "Forecast color", "global.dotForecastColor", apply))
	p:Add(self:Color(F, "Color when it will die", "global.dotForecastKill", apply))

	p:Header("Class resources")
	p:Add(self:Check(F, "Show class power above player", "global.classPower.enabled", apply,
		"Combo points, holy power, chi, soul shards, arcane charges, essence, and runes."))
	p:Add(self:Slider(F, "Height", "global.classPower.height", 3, 20, 1, apply))

	p:Header("Hide Blizzard frames")
	local reload = function() O.reloadNeeded = true; O:UpdateFooter() end
	for _, k in ipairs({ "player", "target", "focus", "pet", "party", "raid", "boss", "castbar" }) do
		local label = k == "castbar" and "Player cast bar" or ns.unitLabels[k]
		p:Add(self:Check(F, label, "global.hideBlizzard." .. k, reload))
	end
	p:Note("Hiding or restoring Blizzard frames takes effect after a /reload.")

	p:Header("Positioning")
	p:Add(self:Button(F, "Unlock frames", function() if ns.unlocked then ns:Lock() else ns:Unlock() end end, nil, true))
	p:Add(self:Button(F, "Reset all positions", function() ns:ResetPositions() end))
	p:Finish()
	return p
end

function O:BuildUnit(key)
	local cfg = ns.db.units[key]
	local label = ns.unitLabels[key]
	local p = self:NewPage(label, "Right-click a frame's mover while unlocked to jump here.")
	local F = p.frame
	local b = "units." .. key .. "."
	local apply = function() ns:Refresh(key) end
	local group = ns.groupCount[key]

	p:Header("Frame")
	p:Add(self:Check(F, "Enabled", b .. "enabled", apply))
	p:Add(self:Dropdown(F, "Tooltip", b .. "tooltip", TIPS, apply))
	p:Add(self:Slider(F, "Width", b .. "width", 60, 500, 1, apply))
	p:Add(self:Slider(F, "Height", b .. "height", 14, 120, 1, apply))
	p:Add(self:Slider(F, "Scale", b .. "scale", 0.5, 2, 0.05, apply, PCT))
	if key ~= "player" and not group then
		p:Add(self:Button(F, "Match Player size and style", function()
			ns:MatchPlayer(key)
			p:Refresh()
		end, nil, true))
		p:NewRow()
		p:Note("Copies the Player frame's size, scale, power bar, portrait, and text sizes, and moves this frame directly below the Player frame.")
	end
	if group then
		p:Add(self:Slider(F, "Spacing", b .. "spacing", 0, 80, 1, apply))
		p:Add(self:Dropdown(F, "Growth direction", b .. "growth", GROUPGROW, apply))
		if key == "party" then p:Add(self:Check(F, "Show while in a raid", b .. "showInRaid", apply)) end
		if key == "raid" then
			p:Add(self:Slider(F, "Space between groups", b .. "groupSpacing", 0, 60, 1))
			p:Add(self:Button(F, "Line up the groups", function() ns:LineUpRaidGroups() end, nil, true))
			p:Add(self:Check(F, "Show group numbers", b .. "groupLabels", apply))
			p:NewRow()
			p:Note("Each raid group moves on its own: Unlock frames and drag any group. \"Line up the groups\" puts them back "
				.. "side by side from group 1, using the space between groups. Shows only in a raid; turn on \"Show while in a raid\" "
				.. "under Party to keep your party frames too.")
		end
	end
	if key == "enemies" then
		p:Add(self:Slider(F, "Most mobs shown", b .. "maxShown", 1, 15, 1, apply))
		p:Add(self:Check(F, "Outline your current target", b .. "highlightTarget", function()
			for _, f in ipairs(ns.frames.enemies) do ns:UpdateEnemyTarget(f) end
		end))
		p:Add(self:Button(F, "Turn on enemy nameplates", function() ns:TurnOnEnemyNameplates() end, nil, true))
		p:NewRow()
		p:Note("One bar per living hostile mob near you, with your own debuffs and their timers. Click a bar to target that mob. "
			.. "Mobs come from enemy nameplates, so nameplates must be on (V) and a mob shows only while it is within nameplate range.")
	end

	p:Header("Health")
	p:Add(self:Dropdown(F, "Health text", b .. "health.text", HEALTH_FMT, apply))
	p:Add(self:Slider(F, "Text size", b .. "health.textSize", 7, 28, 1, apply))

	p:Header("Power")
	p:Add(self:Check(F, "Show power bar", b .. "power.enabled", apply))
	p:Add(self:Slider(F, "Bar height", b .. "power.height", 2, 30, 1, apply))
	p:Add(self:Dropdown(F, "Power text", b .. "power.text", POWER_FMT, apply))
	p:Add(self:Slider(F, "Text size", b .. "power.textSize", 7, 24, 1, apply))

	p:Header("Name")
	p:Add(self:Check(F, "Show name", b .. "name.enabled", apply))
	p:Add(self:Check(F, "Show level", b .. "name.level", apply))
	p:Add(self:Check(F, "Class / reaction colored", b .. "name.classColor", apply))
	p:Add(self:Slider(F, "Text size", b .. "name.size", 7, 28, 1, apply))

	p:Header("Portrait")
	p:Add(self:Dropdown(F, "Style", b .. "portrait.style", PORTRAIT, apply))
	p:Add(self:Dropdown(F, "Side", b .. "portrait.side", SIDES, apply))

	p:Header("Cast bar")
	p:Add(self:Check(F, "Show cast bar", b .. "castbar.enabled", apply))
	p:Add(self:Slider(F, "Height", b .. "castbar.height", 8, 40, 1, apply))
	p:Add(self:Check(F, "Spell icon", b .. "castbar.icon", apply))
	p:Add(self:Check(F, "Cast time", b .. "castbar.time", apply))
	p:Add(self:Check(F, "Channel ticks", b .. "castbar.ticks", apply))
	p:Add(self:Slider(F, "Text size (0 = auto)", b .. "castbar.textSize", 0, 24, 1, apply, AUTO))
	if ns.detachable[key] then
		p:Add(self:Check(F, "Detach (move independently)", b .. "castbar.detached", apply))
		p:Add(self:Slider(F, "Detached width", b .. "castbar.width", 80, 600, 1, apply))
	end

	for _, which in ipairs({ "buffs", "debuffs" }) do
		local a = b .. which .. "."
		p:Header(which == "buffs" and "Buffs" or "Debuffs")
		p:Add(self:Check(F, "Show " .. which, a .. "enabled", apply))
		p:Add(self:Check(F, "Only mine", a .. "onlyMine", apply))
		if which == "debuffs" then
			p:Add(self:Check(F, "Only dispellable by me", a .. "dispellable", apply))
		end
		p:Add(self:Dropdown(F, "Position", a .. "position", POS, apply))
		p:Add(self:Dropdown(F, "Grow", a .. "growth", GROW, apply))
		p:Add(self:Check(F, "Fit row to frame width", a .. "fit", apply,
			"Above/below the frame: sizes icons so 'Per row' icons span the frame exactly. Icon size is ignored while this is on."))
		p:Add(self:Slider(F, "Icon size", a .. "size", 10, 60, 1, apply))
		p:Add(self:Slider(F, "Per row", a .. "perRow", 1, 20, 1, apply))
		p:Add(self:Slider(F, "Max shown", a .. "max", 1, 40, 1, apply))
		p:Add(self:Slider(F, "Spacing", a .. "spacing", 0, 12, 1, apply))
		p:Add(self:Slider(F, "Distance from frame", a .. "nudge", -20, 40, 1, apply,
			function(v) v = math.floor(v + 0.5); return v == 0 and "Default" or ((v > 0 and "+" or "") .. v .. " px") end))
		p:Add(self:Check(F, "Show timer text", a .. "showTimer", apply))
		p:Add(self:Dropdown(F, "Timer position", a .. "timerPos", TIMERPOS, apply))
		p:Add(self:Slider(F, "Timer text size (0 = auto)", a .. "timerSize", 0, 24, 1, apply, AUTO))
		p:Add(self:Slider(F, "Stack count size (0 = auto)", a .. "countSize", 0, 24, 1, apply, AUTO))
		p:Add(self:Dropdown(F, "Timer and stack outline", a .. "timerOutline", TEXTOUTLINE, apply))
	end

	if key == "player" then
		p:Header("Combat border")
		p:Add(self:Check(F, "Show a colored border while in combat", b .. "combatBorder.enabled", apply))
		p:Add(self:Color(F, "Border color", b .. "combatBorder.color", apply))
		p:Add(self:Slider(F, "Border thickness", b .. "combatBorder.size", 1, 6, 1, apply))
		p:Add(self:Check(F, "Soft glow around the frame", b .. "combatBorder.glow", apply))
		p:Add(self:Check(F, "Pulse", b .. "combatBorder.pulse", apply))
	end

	p:Header("Indicators")
	p:Add(self:Check(F, "Raid target icon", b .. "indicators.raidIcon", apply))
	p:Add(self:Check(F, "Group leader", b .. "indicators.leader", apply))
	if key == "player" then
		p:Add(self:Check(F, "Combat", b .. "indicators.combat", apply))
		p:Add(self:Check(F, "Resting", b .. "indicators.resting", apply))
	end
	if key == "party" or key == "player" or key == "raid" then
		p:Add(self:Check(F, "Group role", b .. "indicators.role", apply))
	end
	p:Finish()
	return p
end

function O:BuildLead()
	local p = self:NewPage("Raid Lead", "A panel for leading: loot, ready check, pull timer, marks, and raid warnings.")
	local F = p.frame
	local b = "global.lead."
	local apply = function() if ns.Lead then ns.Lead.Refresh() end end
	p:Header("Panel")
	p:Add(self:Check(F, "Show the Raid Lead panel", b .. "enabled", apply,
		"Shows while you lead the group, or are an assistant in a raid. Move it with Unlock frames."))
	p:Add(self:Check(F, "Also while leading a party", b .. "inParty", apply))
	p:Add(self:Dropdown(F, "Send warnings to", b .. "channel",
		L("RAID_WARNING", "Raid warning (center of screen)", "RAID", "Raid chat"), apply))
	p:Add(self:Slider(F, "Pull countdown (seconds)", b .. "pull", 3, 30, 1, apply))
	p:Header("Saved raid warnings")
	for i = 1, 6 do
		local e = self:Input(F)
		e.Refresh = function() e:SetText(ns.db.global.lead.messages[i] or "") end
		e:SetScript("OnTextChanged", function(self, user)
			if user then ns.db.global.lead.messages[i] = self:GetText() apply() end
		end)
		e:SetScript("OnEnterPressed", e.ClearFocus)
		p:Add(e)
	end
	p:NewRow()
	p:Note("Click one on the panel to send it, or right-click to edit it there before sending. A raid warning needs you to "
		.. "lead or assist in a raid; otherwise it goes to raid or party chat.")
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
			for name in pairs(OptixUFDB.profiles) do t[#t + 1] = { value = name, text = name } end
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
local function Unit(key, label) return { key = key, label = label, build = function() return O:BuildUnit(key) end } end

K:Register(KEY, {
	title = "Unit Frames", order = 10, version = root.version, slashWord = "uf",
	accent = { 0.36, 0.67, 1.0 },
	canOpen = function() return ns.db ~= nil end,
	pages = {
		{ key = "general", label = "General", build = function() return O:BuildGeneral() end },
		Unit("player", "Player"), Unit("target", "Target"), Unit("targettarget", "Target of Target"),
		Unit("focus", "Focus"), Unit("pet", "Pet"), Unit("party", "Party"), Unit("raid", "Raid"),
		{ key = "lead", label = "Raid Lead", build = function() return O:BuildLead() end },
		Unit("boss", "Boss"), Unit("enemies", "Enemies"),
		{ key = "profiles", label = "Profiles", build = function() return O:BuildProfiles() end },
	},
	actions = {
		{ text = function() return ns.unlocked and "Lock frames" or "Unlock frames" end,
			onClick = function() if ns.unlocked then ns:Lock() else ns:Unlock() end end },
		{ text = function() return ns.testMode and "Test mode: on" or "Test mode" end,
			onClick = function() ns:ToggleTest() end, tip = "Shows every frame filled with sample units so you can see your changes." },
		{ text = function() return O.reloadNeeded and "|cffffd060Reload UI (needed)|r" or "Reload UI" end,
			onClick = function() ReloadUI() end },
	},
	onPage = function() ns:RefreshCombatBorder() end,
	onHide = function() ns:RefreshCombatBorder() end,
})
