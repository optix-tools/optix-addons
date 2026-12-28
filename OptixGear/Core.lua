-- Optix Gear Inspector
-- Looks through your bags as you level and works out the best gear you're
-- carrying for your talent spec and the way you play it: a warlock draining
-- mobs solo wants different stats from one tanking with the voidwalker, a
-- feral druid in cat form from one tanking in bear. It scores every piece
-- you can wear, shows what would change, and equips it in one click.
local ADDON, ns = ...
local G = {}
ns.G = G
_G.OptixGear = G
G.version = "1.1.1"

G.ACCENT = { 0.612, 0.816, 1.0 }

function G:Print(fmt, ...)
	local msg = select("#", ...) > 0 and string.format(fmt, ...) or fmt
	print("|cff5cabffOptix Gear|r: " .. msg)
end

function G.IsSecret(v)
	return issecretvalue and issecretvalue(v) or false
end

local DEFAULTS = {
	point = { "CENTER", "CENTER", 0, 60 },
	toast = true,          -- a note when you pick up an upgrade
	tooltip = true,        -- a line on item tooltips: how much better or worse for you
	showAll = false,       -- every slot in the window, not just upgrades
	tab = "bags",          -- which view the window opens on: "bags" or "bis"
}
local CHAR_DEFAULTS = {
	style = nil,           -- your chosen play style; nil = follow your talents
}

local function Merge(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			dst[k] = type(v) == "table" and CopyTable(v) or v
		end
	end
	return dst
end

local ev = CreateFrame("Frame")
G.events = ev
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
pcall(ev.RegisterEvent, ev, "CHARACTER_POINTS_CHANGED")
pcall(ev.RegisterEvent, ev, "PLAYER_TALENT_UPDATE")
pcall(ev.RegisterEvent, ev, "TRAIT_CONFIG_UPDATED")

local pending
local function Soon()
	if pending then return end
	pending = true
	C_Timer.After(0.4, function()
		pending = nil
		G:Refresh()
	end)
end
G.Soon = Soon

ev:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" then
		if arg ~= ADDON then return end
		OptixGearDB = Merge(OptixGearDB or {}, DEFAULTS)
		OptixGearCharDB = Merge(OptixGearCharDB or {}, CHAR_DEFAULTS)
		G.db, G.cdb = OptixGearDB, OptixGearCharDB
	elseif event == "PLAYER_LOGIN" then
		G.ready = true
		if G.UI then G.UI:Create() end
		C_Timer.After(3, function()
			G:Refresh(true)   -- (quiet: no "upgrade found" for what you were already carrying)
		end)
	elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
		if G.UI then G.UI:Render() end
		if event == "PLAYER_REGEN_ENABLED" then Soon() end
	else
		if G.Items then G.Items:ClearUsable() end
		Soon()
	end
end)

-- work out the best gear again, redraw the window, and say if there's something new to wear
function G:Refresh(quiet)
	if not self.ready or not self.Advisor then return end
	local ok, err = pcall(self.Advisor.Run, self.Advisor)
	if not ok then
		self.lastError = err
		return
	end
	if self.Planner and self.db.tab == "bis" and self.UI and self.UI.f and self.UI.f:IsShown() then
		pcall(self.Planner.Run, self.Planner)
	end
	if self.UI then self.UI:Render() end
	if self.UI and not quiet then self.UI:MaybeToast() end
	if quiet and self.UI then self.UI:MarkSeen() end
end

-- an item the game hadn't sent yet has arrived: score everything again
local arrive = CreateFrame("Frame")
pcall(arrive.RegisterEvent, arrive, "GET_ITEM_INFO_RECEIVED")
arrive:SetScript("OnEvent", function()
	if G.Items and G.Items.waiting and G.ready and G.Soon then
		G.Items.waiting = false
		G.Soon()
	end
end)

SLASH_OPTIXGEAR1 = "/optixgear"
SLASH_OPTIXGEAR2 = "/ogear"
SlashCmdList.OPTIXGEAR = function(msg)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if msg == "" or msg == "show" then
		G:Refresh(true)
		G.UI:Toggle()
	elseif msg == "equip" then
		G.UI:EquipAll()
	elseif msg == "toast" then
		G.db.toast = not G.db.toast
		G:Print("upgrade notes %s.", G.db.toast and "on" or "off")
	elseif msg == "tooltip" then
		G.db.tooltip = not G.db.tooltip
		G:Print("tooltip lines %s.", G.db.tooltip and "on" or "off")
	elseif msg == "spec" then
		local s = G.Weights:Current()
		G:Print("%s, scoring for %s%s.", s.className or "?", s.title, G.cdb.style and " (your choice)" or " (from your talents)")
	elseif msg == "why" then
		-- what Gear Inspector reads from your rings and trinkets, worn and carried, saved for a closer look
		local w = G.Weights:Current().w
		local out = {}
		local function note(where, link, data)
			if not link then return end
			local lines = {}
			for _, l in ipairs(data and data.lines or {}) do
				local t = l.leftText
				if type(t) == "string" and not G.IsSecret(t) then lines[#lines + 1] = t end
			end
			local it = G.Items:Read(link, data)
			local st = {}
			for k, v in pairs(it and it.stats or {}) do st[#st + 1] = k .. "=" .. v end
			out[#out + 1] = { where = where, link = link, lines = lines, stats = table.concat(st, " "),
				score = it and G.Items.Score(it, w) or 0, onuse = it and it.onuse or false }
		end
		for _, slot in ipairs({ 11, 12, 13, 14 }) do
			local ok, d = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
			note("worn " .. slot, GetInventoryItemLink("player", slot), ok and d or nil)
		end
		local C = C_Container
		for bag = 0, NUM_BAG_SLOTS or 4 do
			for i = 1, (C.GetContainerNumSlots(bag) or 0) do
				local link = C.GetContainerItemLink(bag, i)
				local loc = link and select(4, C_Item.GetItemInfoInstant(link))
				if loc == "INVTYPE_TRINKET" or loc == "INVTYPE_FINGER" then
					local ok, d = pcall(C_TooltipInfo.GetBagItem, bag, i)
					note("bag " .. bag .. ":" .. i, link, ok and d or nil)
				end
			end
		end
		G.db.why = out
		G:Print("noted %d rings and trinkets. Type /reload to save them for a closer look.", #out)
	elseif msg == "debug" then
		G:Print("last error: %s", tostring(G.lastError or "none"))
		local n = 0
		for _ in pairs(G.Items.cache) do n = n + 1 end
		G:Print("items read: %d", n)
	else
		G:Print("/optixgear  open the window  |  equip  put on every upgrade  |  spec  what it scores for  |  toast  upgrade notes on/off  |  tooltip  tooltip lines on/off")
	end
end
