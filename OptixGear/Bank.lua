-- Optix Gear Inspector: what's in your bank
-- The game only lets addons look in your bank while it's open, so each time
-- you visit a banker the wearable gear in it is noted down (per character, in
-- OptixGearCharDB.bank). "In your bags" then also weighs that gear, marked
-- "in your bank": it can be put on straight from the window while the bank is
-- open, and otherwise tells you to fetch it.
local ADDON, ns = ...
local G = ns.G
local I = G.Items
local B = {}
G.Bank = B
B.open = false

local function C() return C_Container end
local function NumSlots(bag)
	local f = C() and C().GetContainerNumSlots or GetContainerNumSlots
	local ok, n = pcall(f, bag)
	return ok and n or 0
end
local function Link(bag, slot)
	local f = C() and C().GetContainerItemLink or GetContainerItemLink
	local ok, l = pcall(f, bag, slot)
	return ok and l or nil
end

-- the bank's containers: the main bank, then the bank bags
function B.Bags()
	local main = (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or BANK_CONTAINER or -1
	local list = { main }
	local first = (NUM_BAG_SLOTS or 4) + 1
	for bag = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do list[#list + 1] = bag end
	return list
end

-- note down the wearable gear in the bank (only while it's open)
function B:Snapshot()
	if not (self.open and G.cdb) then return end
	local items = {}
	for _, bag in ipairs(B.Bags()) do
		for slot = 1, NumSlots(bag) do
			local link = Link(bag, slot)
			if link then
				local it = I:Read(link)
				if it then
					items[#items + 1] = { link = link, usable = I:Usable(bag, slot, link) and true or false }
				end
			end
		end
	end
	G.cdb.bank = { time = time and time() or 0, items = items }
end

-- the bank's gear for the advisor: live (with a bag and slot) while the bank is
-- open, otherwise from the last visit (where = { "bank", n }: can't be put on from here)
function B:Items()
	local out = {}
	if G.db and G.db.bank == false then return out end
	if self.open then
		for _, bag in ipairs(B.Bags()) do
			for slot = 1, NumSlots(bag) do
				local link = Link(bag, slot)
				if link then
					local it = I:Read(link)
					if it and I:Usable(bag, slot, link) then
						out[#out + 1] = setmetatable({ where = { bag, slot }, inBank = true }, { __index = it })
					end
				end
			end
		end
		return out
	end
	local saved = G.cdb and G.cdb.bank
	for n, e in ipairs(saved and saved.items or {}) do
		if e.usable then
			local it = I:Read(e.link)
			if it then out[#out + 1] = setmetatable({ where = { "bank", n }, inBank = true, cached = true }, { __index = it }) end
		end
	end
	return out
end

-- when the bank was last looked at, as "today", "3 days ago"...
function B:Age()
	local saved = G.cdb and G.cdb.bank
	if not (saved and saved.time and saved.time > 0 and time) then return nil end
	local d = math.floor((time() - saved.time) / 86400)
	return d <= 0 and "today" or d == 1 and "yesterday" or (d .. " days ago")
end
function B:Known() return G.cdb and G.cdb.bank ~= nil end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED", "BAG_UPDATE_DELAYED" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
	if event == "BANKFRAME_OPENED" then
		B.open = true
		I:ClearUsable()
		C_Timer.After(0.3, function() B:Snapshot(); if G.Soon then G.Soon() end end)
	elseif event == "BANKFRAME_CLOSED" then
		if B.open then B:Snapshot() end
		B.open = false
		I:ClearUsable()
		if G.Soon then G.Soon() end
	elseif B.open then
		B:Snapshot()
	end
end)
