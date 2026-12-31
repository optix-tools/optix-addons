-- Optix DPS: settings, in the shared Optix window (/optix dps or /optixdps).
-- Pages: Suggestions, Rhythm lane, Rotation (your spec's priority list: what
-- each rule does, turn any off), Talents (your build, what's next).
local ADDON, ns = ...
local DPS = ns.DPS
local K = OptixKit

local O = {}
DPS.Options = O
local KEY = "dps"
local ACCENT = { 1.0, 0.706, 0.361 }

local function Apply() if DPS.Display then DPS.Display:ApplySettings() end end
-- a {get, set} pair (a table, so it can sit mid-argument-list)
local function DB(k, apply)
	return { get = function() return DPS.db[k] end, set = function(v) DPS.db[k] = v; if apply then Apply() end end }
end
-- {value, label} pairs → kit items
local function Items(list)
	local t = {}
	for _, c in ipairs(list) do t[#t + 1] = { value = c[1], text = c[2] } end
	return t
end
local function Rebuild(page) K:Rebuild(KEY, page) end

---------------------------------------------------------------------------
-- Suggestions
---------------------------------------------------------------------------
local function BuildSuggestions()
	local p = K:NewPage("Suggestions", "The next-spell box and the highlight on your bars.")
	local F = p.frame
	p:Header("Suggestions")
	p:Add(K:Switch(F, "Suggestions on", DB("enabled"), function() if DPS.Engine then DPS.Engine:Tick() end end))
	p:Add(K:Switch(F, "Highlight the next spell on my Optix bars", DB("barGlow", true)))
	p:Add(K:Dropdown(F, "Area spells", DB("aoe"), Items({ { "auto", "When 3+ enemies are fighting you" }, { "off", "Never" } })))
	p:Add(K:Switch(F, "Don't start DoTs on a mob my DoTs will kill", DB("skipDying"), nil,
		"Uses the Optix DoT forecast. Only works when the game lets addons read the mob's health."))
	p:Add(K:Switch(F, "Pre-fight checks out of combat", DB("checklist"), nil, "Buffs, pet, stones"))
	p:Add(K:Switch(F, "Remind me where my next talent point goes", DB("talentReminder")))

	p:Header("Next-spell box")
	p:Add(K:Switch(F, "Show the next-spell box", DB("showBox", true)))
	p:Add(K:Switch(F, "Only in combat", DB("onlyInCombat", true)))
	p:Add(K:Switch(F, "Frame around the box", DB("boxFrame", true)))
	p:Add(K:Switch(F, "Show keybinds on the box", DB("showKeys", true)))
	p:Add(K:Switch(F, "Explain each suggestion under the box", DB("showReason", true)))
	p:Add(K:Choice(F, "Spells in the box", DB("boxQueue", true), Items({ { 1, "1" }, { 2, "2" }, { 3, "3" } })))
	p:Add(K:Choice(F, "Box size", DB("boxScale", true), Items({ { 0.8, "Small" }, { 1, "Normal" }, { 1.25, "Large" }, { 1.5, "Huge" } })))
	p:Add(K:Choice(F, "Box", DB("boxLocked", true), Items({ { false, "Unlocked" }, { true, "Locked" } })))
	p:Note("Unlocked, drag the box where you want it. /optixdps reset puts it back.")
	p:Finish()
	return p
end

---------------------------------------------------------------------------
-- Rhythm lane
---------------------------------------------------------------------------
local function BuildRhythm()
	local p = K:NewPage("Rhythm lane", "Guitar Hero for your rotation: your next spells scroll toward a hit zone, timed to when you should press them, and each press is graded.")
	local F = p.frame
	p:Header("Lane")
	p:Add(K:Switch(F, "Show the rhythm lane", DB("beat"), function() if DPS.Engine then DPS.Engine:Tick() end end, nil,
		"Your next spells scroll in from the right, each timed to the moment you should press it. Press as a spell enters the lit hit zone: the game holds the press and fires it the instant you're free. Each press is graded (Perfect, Great, Good, Late) by how long you left the game idle, with a streak for presses in a row that wasted no time. During a channel the zone sits at its end, since pressing early cuts it short."))
	p:Add(K:Switch(F, "Click as each spell reaches the zone", DB("beatSound"), nil, "In combat only",
		"A soft click, so you can keep time by ear without watching the lane."))
	p:Note("Off unless you want it. /optixdps rhythm turns it on or off. The hit zone is as wide as the game's spell queue window (Options > Combat).")
	p:Finish()
	return p
end

---------------------------------------------------------------------------
-- Rotation
---------------------------------------------------------------------------
local function SpecItems(m)
	local auto = m.specs[(m.DetectSpec and m:DetectSpec()) or m.specOrder[1]] or {}
	local list = { { value = "auto", text = "Auto (" .. (auto.title or "?") .. ")" } }
	for _, k in ipairs(m.specOrder) do list[#list + 1] = { value = k, text = m.specs[k].title } end
	return list
end

local function BuildRotation()
	local m = DPS:Module()
	local p = K:NewPage("Rotation", "Your spec's priority list. Optix DPS suggests the first rule that applies; turn off any you don't want suggested.")
	local F = p.frame
	if not m then
		p:Header("No class module")
		local add = DPS.MODULE_ADDON[DPS.class or ""]
		p:Note("No rotation module for your class is loaded." .. (add and (" Install " .. add:gsub("_", " - ") .. ".") or " Your class isn't supported yet."))
		p:Finish()
		return p
	end
	local spec, key = DPS:Spec()
	p:Header("Spec")
	p:Add(K:Dropdown(F, "Spec", function() return DPS.char.spec end,
		function(v) DPS.char.spec = v end, SpecItems(m), function() Rebuild(); if DPS.Engine then DPS.Engine:Tick() end end))
	p:NewRow()
	local about = "|cffeef4ff" .. (spec.title or "") .. "|r"
	if spec.summary then about = about .. "\n" .. spec.summary end
	if spec.source then about = about .. "\n|cff7f93b4Based on: " .. spec.source .. "|r" end
	p:Note(about)

	p:Header("Priority, top first")
	DPS.char.disabled[key] = DPS.char.disabled[key] or {}
	local dis = DPS.char.disabled[key]
	for i, r in ipairs(spec.rules) do
		local tag = r.aoe and "  |cffffb45c(3+ enemies)|r" or (r.single and "  |cff7f93b4(single target)|r" or "")
		local why = type(r.why) == "string" and r.why or nil
		p:Add(K:Switch(F, string.format("%d.  %s%s", i, r.label or r.spell, tag),
			function() return not dis[r.id] end, function(on) dis[r.id] = (not on) or nil end,
			nil, why, why or r.tip, K.FULL_W))
	end

	if m.options then
		p:Header(m.title or "Class choices")
		for _, opt in ipairs(m.options) do
			local get = function()
				local v = DPS.char.options[opt.key]
				if v == nil then v = m.optionDefaults[opt.key] end
				return v
			end
			local set = function(v) DPS.char.options[opt.key] = v end
			if opt.choices then
				local c = K:Dropdown(F, opt.label, get, set, Items(opt.choices), nil, nil, opt.tip)
				p:Add(c)
			else
				p:Add(K:Switch(F, opt.label, get, set, nil, nil, opt.tip))
			end
		end
	end

	if spec.notes then
		p:Header("Tips")
		local t = {}
		for _, n in ipairs(spec.notes) do t[#t + 1] = "•  " .. n end
		p:Note(table.concat(t, "\n"))
	end
	p:Finish()
	return p
end

---------------------------------------------------------------------------
-- Talents
---------------------------------------------------------------------------
local function BuildTalents()
	local m = DPS:Module()
	local T = DPS.Talents
	local p = K:NewPage("Talents", "The build for your spec, where your next point goes, and anything that differs.")
	local F = p.frame
	if not m then
		p:Header("No class module")
		p:Note("No class module is loaded.")
		p:Finish()
		return p
	end
	T:Refresh()
	local key = DPS:SpecKey()
	local builds = T:Builds(key)
	if #builds == 0 then
		p:Header("No builds")
		p:Note("No builds for this spec yet.")
		p:Finish()
		return p
	end
	local items = {}
	for _, b in ipairs(builds) do items[#items + 1] = { value = b.key, text = b.title } end
	p:Header("Build")
	p:Add(K:Dropdown(F, "Build for " .. m.specs[key].title, function() return (T:Build(key) or {}).key end,
		function(v) DPS.char.build[key] = v end, items, function() Rebuild() end))
	p:NewRow()
	local b = T:Build(key)
	local about = {}
	if b.summary then about[#about + 1] = b.summary end
	if b.source then about[#about + 1] = "|cff7f93b4Source: " .. b.source .. "|r" end
	if #about > 0 then p:Note(table.concat(about, "\n")) end

	local prog = T:Progress(b)
	local nextTxt = T:NextText()
	local readable = next(T.byName) ~= nil
	p:Header("Next point")
	if not readable then
		p:Note("|cffff7070Optix DPS couldn't read your talents.|r Type /optixdps debug talents and send a screenshot of the chat.")
	elseif nextTxt then
		p:Note("|cffffb45c" .. nextTxt .. "|r" .. ((T.unspent or 0) > 0 and string.format("   (%d unspent)", T.unspent) or ""))
	else
		p:Note("|cff7fd6b0Your talents match this build.|r")
	end
	if #prog.extra > 0 then
		local parts = {}
		for _, e in ipairs(prog.extra) do parts[#parts + 1] = string.format("%s +%d", e.name, e.points) end
		p:Note("|cffffb45cNot in this build:|r " .. table.concat(parts, ", ") .. ". Talents can be reset at your class trainer.")
	end

	p:Header("Level by level")
	local lines = {}
	for _, st in ipairs(prog.steps) do
		local col = st.state == "done" and "|cff7fd6b0" or (prog.next and st.level == prog.next.level and "|cffffb45c" or (st.state == "unknown" and "|cffff7070" or "|cffa9bcd8"))
		lines[#lines + 1] = string.format("%s%2d    %s %d/%s%s|r%s", col, st.level, st.name, st.rank, tostring(st.max or "?"),
			st.tree and ("   |cff7f93b4" .. st.tree) or "", st.state == "unknown" and "   (not found in your talent trees)" or "")
	end
	p:Note(table.concat(lines, "\n"))
	p:Finish()
	return p
end

---------------------------------------------------------------------------
-- Raid buffs
---------------------------------------------------------------------------
local function RB() if DPS.RaidBuffs then DPS.RaidBuffs:Refresh() end end
local function BuildRaidBuffs()
	local p = K:NewPage("Raid buffs", "Out of combat in a raid, a small panel lists what you're missing: buffs from the classes in your raid, your flask, elixirs, food, and a weapon oil or stone.")
	local F = p.frame
	local function D(k) return { get = function() return DPS.db[k] end, set = function(v) DPS.db[k] = v; RB() end } end
	p:Header("Raid buffs")
	p:Add(K:Dropdown(F, "Check my buffs in", D("raidCheck"), Items({ { "raid", "Raids" }, { "group", "Raids and dungeons" }, { "off", "Never" } })))
	p:Add(K:Dropdown(F, "My role", D("raidRole"), Items({ { "auto", "Work it out (role, talents, spec)" }, { "caster", "Caster" }, { "healer", "Healer" },
		{ "melee", "Melee" }, { "ranged", "Ranged" }, { "tank", "Tank" } })))
	p:Add(K:Switch(F, "Include a food buff", D("raidFood")))
	p:Add(K:Switch(F, "Include a weapon oil or stone", D("raidWeapon")))
	p:Add(K:Choice(F, "Panel", D("raidLocked"), Items({ { false, "Unlocked" }, { true, "Locked" } })))
	p:Note("Class buffs are only asked for when that class is in your raid. Divine Spirit, Blessing of Kings, and Blessing of Salvation are only asked for once someone in the raid has them. Elixirs stack, so each kind is its own line, and each line says how many you're carrying. The panel folds away in combat, comes back after, and reopens on a ready check if you closed it. /optixdps buffs shows it anywhere.")
	p:Finish()
	return p
end

---------------------------------------------------------------------------
-- Registration and the old entry points
---------------------------------------------------------------------------
K:Register(KEY, {
	title = "DPS", order = 20, slashWord = "dps", accent = ACCENT,
	version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version"),
	canOpen = function() return DPS.db ~= nil end,
	onOpen = function()   -- spec and talents may have changed since last time
		local m = K.modules[KEY]
		for _, id in ipairs({ "rotation", "talents" }) do
			local pg = m.built[id]
			if pg then
				pg.frame:Hide()
				m.built[id] = nil
				if K.current == pg then K.current = nil end
			end
		end
		K.allBuilt = nil
	end,
	pages = {
		{ key = "suggestions", label = "Suggestions", build = BuildSuggestions },
		{ key = "rotation", label = "Rotation", build = BuildRotation },
		{ key = "talents", label = "Talents", build = BuildTalents },
		{ key = "rhythm", label = "Rhythm lane", build = BuildRhythm },
		{ key = "raidbuffs", label = "Raid buffs", build = BuildRaidBuffs },
	},
	actions = {
		{ text = function() return DPS.db and DPS.db.boxLocked and "Unlock box" or "Lock box" end,
			onClick = function() DPS.db.boxLocked = not DPS.db.boxLocked; Apply() end },
	},
	titan = {
		{ text = function() return DPS.db and DPS.db.enabled and "Turn suggestions off" or "Turn suggestions on" end,
			onClick = function() SlashCmdList.OPTIXDPS("toggle") end },
		{ text = function() return DPS.db and DPS.db.beat and "Hide the rhythm lane" or "Show the rhythm lane" end,
			onClick = function() SlashCmdList.OPTIXDPS("rhythm") end },
	},
	slash = function(rest) SlashCmdList.OPTIXDPS(rest) end,
})
K:Alias("rotation", KEY)

local MAP = { rotation = "rotation", talents = "talents", settings = "suggestions" }
function O:Show(tab) K:Open(KEY, MAP[tab or ""] or tab) end
function O:Toggle() K:Toggle(KEY) end
function O:Render() if K:IsShown(KEY) then K:Rebuild(KEY) end end
