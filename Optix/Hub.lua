-- Optix: shared hub for the Unit Frames and Bars modules.
-- /optix opens one settings window with a tab per module.
local ADDON, root = ...
_G.Optix = root

local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
root.version = (GetMeta and GetMeta(ADDON, "Version")) or "1.0.0"

local function Print(...) print("|cff5cabffOptix|r:", ...) end
root.Print = Print

local A = { 0.36, 0.67, 1.0 }
local FONT = "Fonts\\ARIALN.TTF"

---------------------------------------------------------------------------
-- One-time handoff from the old name. This addon used to be called Lumen.
-- If that version is still installed, its saved settings were loaded this
-- session; copy them over, disable it, skip spawning this session, and on
-- /reload Optix runs with your settings. (Only our own Lumen is touched: it
-- is recognized by its saved settings, not just its name.)
---------------------------------------------------------------------------
local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
local Disable = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn

function root:Conflict()
	if self.conflictChecked ~= nil then return self.conflictChecked end
	local ok, loaded = pcall(IsLoaded, "Lumen")
	local ours = ok and loaded and (type(_G.LumenUFDB) == "table" or type(_G.LumenBarsDB) == "table")
	self.conflictChecked = ours and true or false
	if ours then
		if OptixUFDB == nil and type(_G.LumenUFDB) == "table" then OptixUFDB = _G.LumenUFDB end
		if OptixBarsDB == nil and type(_G.LumenBarsDB) == "table" then OptixBarsDB = _G.LumenBarsDB end
		pcall(Disable, "Lumen")
		C_Timer.After(2, function()
			Print("|cffffd060Lumen is now called Optix.|r Your settings have been copied over and the old Lumen addon is disabled.")
			Print("Type |cff5cabff/reload|r now, then you can delete the old Lumen folder.")
		end)
	end
	return self.conflictChecked
end

---------------------------------------------------------------------------
-- Settings: every Optix addon shares one window (Kit\OptixKit.lua)
---------------------------------------------------------------------------
local K = OptixKit
local MODKEY = { UF = "uf", Bars = "bars" }

-- gives a module's options table the old control API, drawn by the kit
function root:KitShim(O, ns, key)
	local function Accessor(path)
		if type(path) == "table" then return path.get, path.set end
		local keys = { strsplit(".", path) }
		local function resolve()
			local t = ns.db
			for i = 1, #keys - 1 do t = t[keys[i]] end
			return t, keys[#keys]
		end
		return function() local t, k = resolve(); return t[k] end,
			function(v) local t, k = resolve(); t[k] = v end
	end
	O.Accessor = Accessor
	function O:Check(parent, label, path, apply, tip)
		local g, s = Accessor(path)
		return K:Switch(parent, label, g, s, apply, tip)
	end
	function O:Slider(parent, label, path, lo, hi, step, apply, fmt)
		local g, s = Accessor(path)
		return K:Slider(parent, label, g, s, lo, hi, step, apply, fmt)
	end
	function O:Dropdown(parent, label, path, items, apply, kind)
		local g, s = Accessor(path)
		return K:Dropdown(parent, label, g, s, items, apply, kind)
	end
	function O:Color(parent, label, path, apply) return K:Color(parent, label, (Accessor(path)), apply) end
	function O:Button(parent, text, onClick, width, accent) return K:Button(parent, text, onClick, width, accent) end
	function O:Input(parent, width) return K:Input(parent, width) end
	function O:TextField(parent, label, path, apply, tip)
		local g, s = Accessor(path)
		return K:TextField(parent, label, g, s, apply, tip)
	end
	function O:NewPage(title, subtitle) return K:NewPage(title, subtitle) end
	function O:OpenPopup(...) return K:OpenPopup(...) end
	function O:Show(page) return K:Open(key, page) end
	function O:Toggle() K:Toggle(key) end
	function O:RefreshAll() K:Refresh(key) end
	function O:UpdateFooter()
		if K:IsShown(key) and K.current then K:LayoutActions(K.current.module, K.current) end
	end
	function O:IsShowing(page)
		local c = K.current
		return K:IsShown(key) and c and ((c.variant and c.variant.key) or c.def.key) == page or false
	end
end

function root:OpenModule(key, page)
	K:Open(MODKEY[key] or key, page)
end

function root:Toggle()
	K:Toggle()
end

K:Alias("frames", "uf")
K:Alias("unitframes", "uf")
K:Alias("bar", "bars")

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------
local function ForBoth(method, ...)
	for _, key in ipairs({ "UF", "Bars", "Meter" }) do
		local mod = root[key]
		if mod and mod[method] then mod[method](mod, ...) end
	end
end

---------------------------------------------------------------------------
-- /optix mem: which addons use the most memory, and which grow fastest
---------------------------------------------------------------------------
local function AddOnList()
	local num = (C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns)()
	local out = {}
	for i = 1, num do
		local name = (C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo)(i)
		local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded)(i)
		if name and loaded then out[#out + 1] = { i = i, name = name } end
	end
	return out
end

local function Sample(list)
	UpdateAddOnMemoryUsage()
	local m = {}
	for _, a in ipairs(list) do m[a.name] = GetAddOnMemoryUsage(a.i) or 0 end
	return m
end

local function Mem(secs)
	if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then
		Print("this client doesn't report addon memory"); return
	end
	local list = AddOnList()
	local first = Sample(list)
	Print(string.format("measuring addon memory for %d seconds... keep playing normally.", secs))
	C_Timer.After(secs, function()
		local second = Sample(list)
		local rows = {}
		for name, kb in pairs(second) do
			rows[#rows + 1] = { name = name, kb = kb, grow = (kb - (first[name] or kb)) / secs }
		end
		table.sort(rows, function(a, b) return a.grow > b.grow end)
		Print("fastest growing (KB per second, then total MB):")
		for i = 1, math.min(8, #rows) do
			local r = rows[i]
			print(string.format("   %d. %s  |cffffd200%.1f KB/s|r  (%.1f MB)", i, r.name, r.grow, r.kb / 1024))
		end
		table.sort(rows, function(a, b) return a.kb > b.kb end)
		Print("largest:")
		for i = 1, math.min(5, #rows) do
			print(string.format("   %d. %s  %.1f MB", i, rows[i].name, rows[i].kb / 1024))
		end
		print("   |cff8a93a6Growth that drops back after a garbage collection is normal churn; growth that never drops back is a leak.|r")
	end)
end

SLASH_OPTIX1 = "/optix"
SlashCmdList.OPTIX = function(msg)
	msg = strtrim((msg or ""):lower())
	if msg == "unlock" or msg == "move" then
		ForBoth("Unlock")
	elseif msg == "lock" then
		ForBoth("Lock")
	elseif msg == "reset" then
		ForBoth("ResetPositions")
		Print("All positions reset.")
	elseif msg == "kb" or msg == "bind" or msg == "keybind" then
		root.Bars:SetBindMode(not root.Bars.bindMode)
	elseif msg == "test" then
		root.UF:ToggleTest()
	elseif msg == "debug dots" then
		root.Bars:DebugDots()
		root.Bars:DebugForecast()
	elseif msg == "debug click" then
		root.UF.clickTraceUntil = GetTime() + 90
		print("|cff5cabffOptix|r: for 90 seconds, every click on an Optix unit frame is reported in chat. Click a few Enemies bars, then send a screenshot of chat. If clicking a bar prints nothing, something else is catching the click.")
	elseif msg == "debug casts" then
		root.Bars.traceUntil = GetTime() + 90
		print("|cff5cabffOptix|r: logging your casts and hits on your target for 90 seconds. Cast your DoTs (and get a miss or two), then send a screenshot of chat.")
	elseif msg == "debug forecast" then
		root.Bars:DebugForecast()
	elseif msg == "learn" or msg == "learn reset" then
		root.Learn:Print(msg:match("reset"))
	elseif msg == "debug enemies" then
		root.UF:DebugEnemies()
	elseif msg == "debug bags" then
		root.Bars:DebugBags()
	elseif msg == "mem" or msg == "memory" then
		Mem(10)
	elseif msg == "debug" then
		-- the bug report window (Optix Debug's old home)
		K:BugReport()
	elseif msg == "debug auras" then
		root.UF:DebugAuras()
	elseif msg:match("^dump") then
		-- a map of a window's frames and textures, saved for working on its look (/reload writes it out)
		local name = msg:match("^dump%s+(%S+)") or "CharacterFrame"
		local f
		if name == "mouse" then
			-- the window under the pointer: from what's hovered, up to its top frame
			local foci = GetMouseFoci and GetMouseFoci() or { GetMouseFocus and GetMouseFocus() }
			f = foci and foci[1]
			while f and f.GetParent and f:GetParent() and f:GetParent() ~= UIParent and f:GetParent() ~= WorldFrame do f = f:GetParent() end
			name = (f and f.GetName and f:GetName()) or "mouse"
		else
			for k, v in pairs(_G) do
				if type(k) == "string" and k:lower() == name:lower() and type(v) == "table" and v.GetObjectType then f = v break end
			end
		end
		if not f then Print("no frame called " .. name) return end
		local out = root.DumpFrame(f)
		OptixDevDump = OptixDevDump or {}
		OptixDevDump[f:GetName() or name] = out
		Print(#out .. " lines noted for " .. (f:GetName() or name) .. ". Type /reload to write them out.")
	elseif msg == "help" then
		K:Help()
		Print("/optix  settings | unlock / lock (move frames) | kb (keybinds) | test (frame preview) | reset (positions) | bags (open your bags) | meter (meter settings) | meter report (send the meter to chat) | debug or bug (bug report window) | dump <window> or dump mouse (note a window's layout) | mem (addon memory) | learn (spell timings)")
	elseif not K:Route(msg) then
		Print("unknown command. |cff5cabff/optix help|r lists them.")
	end
end

-- a map of a frame's pieces: type, name or key, size, shown, alpha, layer, art and text
function root.DumpFrame(f, limit)
	local out, n = {}, 0
	limit = limit or 4000
	local function keyOf(parent, obj)
		if not parent then return nil end
		for k, v in pairs(parent) do
			if type(k) == "string" and not (issecretvalue and (issecretvalue(k) or issecretvalue(v))) and v == obj then return k end
		end
	end
	local walk
	local function walk1(o, parent, depth)
		if n > limit or depth > 9 then return end
		-- a protected piece (the game's own secure frames) can't be looked into: noted and skipped
		if o.IsForbidden and o:IsForbidden() then
			n = n + 1
			out[#out + 1] = string.rep("  ", depth) .. "(protected piece)"
			return
		end
		n = n + 1
		local ok, w, h = pcall(function() return o:GetWidth(), o:GetHeight() end)
		if ok and issecretvalue and (issecretvalue(w) or issecretvalue(h)) then ok = false end
		local line = string.rep("  ", depth) .. (o:GetObjectType() or "?") .. " " .. (o:GetName() or ("." .. (keyOf(parent, o) or "?")))
			.. string.format(" %dx%d", ok and math.floor((w or 0) + 0.5) or -1, ok and math.floor((h or 0) + 0.5) or -1)
			.. (o:IsShown() and "" or " hidden")
		local okA, al = pcall(o.GetAlpha, o)
		if okA and al and not (issecretvalue and issecretvalue(al)) and al < 0.99 then line = line .. string.format(" a=%.2f", al) end
		if o.optix then line = line .. " (optix)" end
		if o.GetFrameStrata then
			local okS, st, lv = pcall(function() return o:GetFrameStrata(), o:GetFrameLevel() end)
			if okS then line = line .. " {" .. tostring(st) .. " " .. tostring(lv) .. "}" end
		end
		if o.GetDrawLayer then line = line .. " [" .. tostring((o:GetDrawLayer())) .. "]" end
		if o.GetAtlas and o:GetAtlas() then line = line .. " atlas=" .. tostring(o:GetAtlas())
		elseif o.GetTexture and o:GetObjectType() == "Texture" then line = line .. " tex=" .. tostring(o:GetTexture()) end
		if o.GetText and o:GetObjectType() == "FontString" then
			local t = o:GetText()
			if t and not (issecretvalue and issecretvalue(t)) then line = line .. ' "' .. t:sub(1, 40) .. '"' end
		end
		if o.GetObjectType and o:GetObjectType() == "StatusBar" then
			local okV, v = pcall(o.GetValue, o)
			local okM, lo, hi = pcall(o.GetMinMaxValues, o)
			if okV and okM then line = line .. string.format(" value=%s/%s", tostring(v), tostring(hi)) end
		end
		out[#out + 1] = line
		if o.GetRegions then for _, r in ipairs({ o:GetRegions() }) do walk(r, o, depth + 1) end end
		if o.GetChildren then for _, c in ipairs({ o:GetChildren() }) do walk(c, o, depth + 1) end end
	end
	function walk(o, parent, depth)
		local ok, err = pcall(walk1, o, parent, depth)
		if not ok then out[#out + 1] = string.rep("  ", depth) .. "(couldn't read: " .. tostring(err):sub(1, 80) .. ")" end
	end
	walk(f, nil, 0)
	return out
end

function Optix_OnCompartmentClick()
	root:Toggle()
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
	if root:Conflict() then return end
	Print("v" .. root.version .. " loaded. |cff5cabff/optix|r for settings, |cff5cabff/optix unlock|r to move things, |cff5cabff/optix kb|r for keybinds.")
end)
