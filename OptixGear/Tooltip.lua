-- Optix Gear Inspector: a line on item tooltips
-- On any item you could wear: its score for your play style, and how much
-- better or worse it is than what you have in that slot (your weaker ring or
-- trinket, for those).
local ADDON, ns = ...
local G = ns.G
local I = G.Items

local function Worn(slot)
	local link = GetInventoryItemLink("player", slot)
	local it = link and I:Read(link)
	return it
end

local function Line(tip, link)
	if not (G.db and G.db.tooltip) then return end
	local it = I:Read(link)
	if not it then return end
	local style = G.Advisor.style or G.Weights:Current()
	local w = style.w
	local s = I.Score(it, w, it.slots[1] == 17)
	-- what it would replace: the weaker of a pair
	local cur, curS
	for _, slot in ipairs(it.slots) do
		local c = Worn(slot)
		local cs = c and I.Score(c, w, slot == 17) or 0
		if not cur or cs < curS then cur, curS = c, cs end
	end
	if it.loc == "INVTYPE_2HWEAPON" then
		local m, o = Worn(16), Worn(17)
		curS = (m and I.Score(m, w) or 0) + (o and I.Score(o, w, true) or 0)
	end
	-- (the item you're hovering is what you wear: say so)
	local same = cur and cur.link == link
	tip:AddLine(" ")
	if same then
		tip:AddDoubleLine("|cff5cabffOptix Gear|r  " .. style.title, string.format("%.1f  (worn)", s), 0.9, 0.9, 0.9, 0.6, 0.64, 0.72)
	else
		local d = s - (curS or 0)
		local pct = (curS or 0) > 0 and string.format(" (%+.0f%%)", d / curS * 100) or ""
		local r, g, b = 0.36, 0.86, 0.42
		if d < -0.05 then r, g, b = 1, 0.42, 0.35 elseif math.abs(d) <= 0.05 then r, g, b = 0.6, 0.64, 0.72 end
		tip:AddDoubleLine("|cff5cabffOptix Gear|r  " .. style.title, string.format("%.1f  %+.1f%s", s, d, pct), 0.9, 0.9, 0.9, r, g, b)
	end
end

local function OnItem(tip, data)
	if tip ~= GameTooltip and tip ~= ItemRefTooltip then return end
	local link
	if tip.GetItem then
		local ok, _, l = pcall(tip.GetItem, tip)
		if ok then link = l end
	end
	if not link or G.IsSecret(link) then return end
	pcall(Line, tip, link)
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
elseif GameTooltip and GameTooltip.HookScript then
	GameTooltip:HookScript("OnTooltipSetItem", function(tip) OnItem(tip) end)
end
