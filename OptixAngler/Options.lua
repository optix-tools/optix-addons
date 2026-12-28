-- Optix Angler: settings, in the shared Optix window (/optix angler or /angler)
local ADDON, ns = ...
local K = OptixKit
local O = {}
ns.Options = O
local KEY = "angler"

function ns:Refresh()
	if ns.Angler.panel then ns.Angler:LayoutPanel() end
end

local function Get(key) return ns.db.angler[key] end
local function Set(key, v) ns.db.angler[key] = v; ns:Refresh() end
local function GS(key) return function() return Get(key) end, function(v) Set(key, v) end end
local function Switch(F, label, key, desc, tip)
	local g, s = GS(key)
	return K:Switch(F, label, g, s, nil, desc, tip)
end
local PCT = function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end

local function BuildPanel()
	local p = K:NewPage("Angler panel", "Every cast and reel-in is still your own key press or click.")
	local F = p.frame
	p:Header("Panel")
	p:Add(Switch(F, "Enable Angler", "enabled"))
	p:Add(Switch(F, "Lock the panel in place", "locked"))
	local g, s = GS("panel")
	p:Add(K:Dropdown(F, "Show the panel", g, s, {
		{ value = "AUTO", text = "When a pole is equipped" }, { value = "ALWAYS", text = "Always" }, { value = "HIDDEN", text = "Hidden" } }))
	p:NewRow()
	g, s = GS("width")
	p:Add(K:Slider(F, "Panel width", g, s, 200, 420, 2))
	g, s = GS("scale")
	p:Add(K:Slider(F, "Panel scale", g, s, 0.5, 2, 0.05, nil, PCT))
	p:Note("Drag the panel to move it. It shows while these settings are open so you can place it.")
	p:Finish()
	return p
end

local function BuildKey()
	local AN = ns.Angler
	local p = K:NewPage("One-key fishing", "One key casts, and the same key reels in when you hear the splash.")
	local F = p.frame
	p:Header("Angler key")
	local keyBtn
	keyBtn = K:Button(F, "Set Angler key", function(b)
		if b.capturing then return end
		b.capturing = true
		b.text:SetText("Press a key (Esc cancels)")
		b:EnableKeyboard(true)
		if b.SetPropagateKeyboardInput then b:SetPropagateKeyboardInput(false) end
	end, nil, true)
	keyBtn:SetScript("OnKeyDown", function(b, key)
		if not b.capturing then return end
		if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then return end
		b.capturing = nil
		b:EnableKeyboard(false)
		if key ~= "ESCAPE" then
			local mod = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
			AN:SetBoundKey(mod .. key)
		end
		b.Refresh()
	end)
	local paint = keyBtn.Refresh
	keyBtn.Refresh = function()
		paint()
		local k = AN:BoundKeyText()
		keyBtn.text:SetText(k and ("Angler key: " .. k .. "  (click to change)") or "Set Angler key")
	end
	p:Add(keyBtn)
	p:Add(K:Button(F, "Clear Angler key", function() AN:SetBoundKey(nil); keyBtn.Refresh() end))
	p:Add(Switch(F, "Same key reels in while the bobber is out", "interactKey"))
	p:Add(Switch(F, "Double right-click to cast", "doubleClick", "With a pole equipped"))
	p:Note("Press your Angler key to cast. While the bobber is out, the same key becomes the game's \"Interact with target\" key, so pressing it when you hear the splash clicks the bobber. The key is also under Key Bindings > AddOns > Optix Angler.")
	p:Finish()
	return p
end

local function BuildSound()
	local p = K:NewPage("Hear the splash", "Sound and looting while you fish. Your own settings come back when you stop.")
	local F = p.frame
	p:Header("Sound")
	p:Add(Switch(F, "Louder splash while fishing", "louder"))
	local g, s = GS("sfxVolume")
	p:Add(K:Slider(F, "Sound effects volume while fishing", g, s, 0.3, 1, 0.05, nil, PCT))
	p:Add(Switch(F, "Mute music while fishing", "muteMusic"))
	p:Add(Switch(F, "Mute ambient sound while fishing", "muteAmbience"))
	p:Header("Session")
	p:Add(Switch(F, "Auto-loot while fishing", "autoLoot"))
	g, s = GS("sessionTimeout")
	p:Add(K:Slider(F, "End the session after this long idle", g, s, 15, 180, 5, nil, function(v) return math.floor(v + 0.5) .. " s" end))
	p:Note("Your own sound, auto-loot, and interact settings are saved when you start fishing and put back when you stop, enter combat, or take off your pole.")
	p:Finish()
	return p
end

local function BuildGear()
	local AN = ns.Angler
	local p = K:NewPage("Lures and gear", "Reminders, your fishing outfit, and the catch log.")
	local F = p.frame
	p:Header("Reminders")
	p:Add(Switch(F, "Lure reminder", "lureReminder"))
	p:Add(Switch(F, "Sound with Angler alerts", "alertSound"))
	p:Header("Fishing outfit")
	p:Add(K:Button(F, "Save current gear as fishing outfit", function() AN:SaveOutfit() end, nil, true))
	p:Add(K:Button(F, "Swap to / from the outfit", function() AN:SwapGear() end))
	p:Note("Equip your pole and any fishing hat, gloves, or boots, then save. The gear button on the panel (or /angler gear) swaps between that outfit and what you were wearing. With Optix installed, lures also glow on your action bars when your pole has none.")
	p:Header("Catch log")
	local clear
	clear = K:Button(F, "Clear catch log", function()
		if clear.armed then
			clear.armed = nil
			clear.text:SetText("Clear catch log")
			AN:ClearLog()
		else
			clear.armed = true
			clear.text:SetText("|cffff7070Click again to clear|r")
			C_Timer.After(3, function() if clear.armed then clear.armed = nil; clear.text:SetText("Clear catch log") end end)
		end
	end)
	p:Add(clear)
	p:Finish()
	return p
end

K:Register(KEY, {
	title = "Angler", order = 60, slashWord = "angler", accent = { 0.31, 0.765, 0.851 },
	version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version"),
	canOpen = function() return ns.db ~= nil end,
	pages = {
		{ key = "panel", label = "Angler panel", build = BuildPanel },
		{ key = "key", label = "One-key fishing", build = BuildKey },
		{ key = "sound", label = "Hear the splash", build = BuildSound },
		{ key = "gear", label = "Lures and gear", build = BuildGear },
	},
	onOpen = function() ns.unlocked = true; ns.Angler:UpdatePanel() end,
	onHide = function() ns.unlocked = false; ns.Angler:UpdatePanel() end,
	titan = {
		{ text = "Swap fishing gear", onClick = function() ns.Angler:SwapGear() end },
	},
	slash = function(rest) SlashCmdList.OPTIXANGLER(rest) end,
})
K:Alias("fishing", KEY)

function O:Toggle() K:Toggle(KEY) end
