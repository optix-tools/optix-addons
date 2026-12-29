-- Optix Bags: its page in the Optix settings window (/optix bags)
local ADDON, root = ...
local K = OptixKit
local B = root.Bags
local KEY = "bags"

local function DB(k)
	return function() return B.db and B.db[k] end, function(v) B.db[k] = v; B.Apply() end
end

local function Build()
	local p = K:NewPage("Bags", "Every bag in one Optix window, the bank beside it, grouped by type.")
	local F = p.frame
	p:Header("Bags")
	p:Add(K:Switch(F, "Use Optix Bags (after /reload)", DB("enabled")))
	local g, s = DB("columns")
	p:Add(K:Slider(F, "Columns", g, s, 6, 20, 1))
	g, s = DB("slot")
	p:Add(K:Slider(F, "Slot size", g, s, 28, 48, 1))
	p:Add(K:Switch(F, "Show every empty slot", DB("allEmpty")))
	p:Note("Your items are grouped by type: Equipment, Consumables, Trade goods, Quest, Other, and Junk. "
		.. "Empty slots show as one slot with how many are free (drop an item on it), unless you show every empty slot. "
		.. "Point at a bag in the row at the foot to light up what's in it, and click a bag to leave its items out. "
		.. "Clean up sorts your bags with the game's own sort.")
	p:Header("Bank and other characters")
	p:Note("At a banker, your bank opens in its own window beside your bags. Away from one, the Bank chip shows what it held when you were last there. "
		.. "Click your name at the top to look through any of your characters' bags and bank. Each character is remembered once you've logged in with it.")
	p:Finish()
	return p
end

-- /optix bags opens your bags (the settings are /optix bags options)
local function Slash(rest)
	local word = (rest or ""):match("^(%S*)")
	if word == "options" or word == "config" or word == "settings" then K:Open(KEY)
	elseif word == "debug" then B.Debug()
	else B.Toggle() end
end
K:Command("bags", Slash)

K:Register(KEY, {
	title = "Bags", order = 18, slashWord = "bags", accent = K.C.blue, version = root.version,
	canOpen = function() return B.db ~= nil end,
	pages = { { key = "general", label = "Bags", build = Build } },
	actions = {
		{ text = "Open or close your bags", onClick = function() B.Toggle() end },
	},
	titan = {
		{ text = "Open or close your bags", onClick = function() B.Toggle() end },
	},
	-- /optix bags: open or close them; /optix bags options: this page
	slash = Slash,
})
