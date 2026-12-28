-- Optix Map: your party (or raid) on the map, a dot in each one's class colour with their name.
-- Positions come from the game the same way yours does: each member's zone and spot on it.
local _, ns = ...
local G = ns.Geo
local view = ns.view

local layer = CreateFrame("Frame", nil, ns.canvas)
layer:SetAllPoints()
layer:SetFrameLevel(ns.canvas:GetFrameLevel() + 35)   -- above the pins, below your own arrow

local dots, cache = {}, {}
local DOT = "Interface\\AddOns\\OptixMap\\Media\\Dot"

local function Dot(i)
	local d = dots[i]
	if d then return d end
	d = CreateFrame("Frame", nil, layer)
	d:SetSize(16, 16)
	d.tex = d:CreateTexture(nil, "ARTWORK")
	d.tex:SetAllPoints()
	d.tex:SetTexture(DOT)
	d.name = OptixKit:Text(d, "body", 11, OptixKit.C.body, "OVERLAY")
	d.name:SetPoint("TOP", d, "BOTTOM", 0, 0)
	d.name:SetShadowOffset(1, -1)
	d:EnableMouse(true)
	d:SetScript("OnEnter", function(self)
		local u = self.unit
		if not u or not UnitExists(u) then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local c = self.color
		GameTooltip:SetText(UnitName(u) or "?", c.r, c.g, c.b)
		local lvl = UnitLevel(u)
		GameTooltip:AddLine(string.format("Level %s %s", (lvl and lvl > 0) and lvl or "??", UnitClass(u) or ""), 1, 1, 1)
		if not UnitIsConnected(u) then GameTooltip:AddLine("Offline", 0.6, 0.6, 0.6)
		elseif UnitIsDeadOrGhost(u) then GameTooltip:AddLine("Dead", 1, 0.3, 0.3) end
		local zone = self.zone
		if zone then GameTooltip:AddLine(zone, 0.8, 0.8, 0.8) end
		GameTooltip:Show()
	end)
	d:SetScript("OnLeave", function() GameTooltip:Hide() end)
	dots[i] = d
	return d
end

-- where everyone is (every tenth of a second; placing them follows the map every frame)
local function Units()
	local list = {}
	if IsInRaid and IsInRaid() then
		for i = 1, 40 do list[#list + 1] = "raid" .. i end
	elseif IsInGroup and IsInGroup() then
		for i = 1, 4 do list[#list + 1] = "party" .. i end
	end
	return list
end

local function Read()
	wipe(cache)
	if ns.db.show.group == false or view.dungeon then return end
	for _, u in ipairs(Units()) do
		if UnitExists(u) and not UnitIsUnit(u, "player") then
			local ok, map = pcall(C_Map.GetBestMapForUnit, u)
			if ok and map and G.Clean(map) then
				local ok2, pos = pcall(C_Map.GetPlayerMapPosition, map, u)
				if ok2 and pos then
					local x, y = pos:GetXY()
					if x and G.Clean(x, y) and (x ~= 0 or y ~= 0) then
						local r = G.Rect(map)
						if r and r.inst == view.inst then
							local n, w = G.FromMap(r, x, y)
							local _, cls = UnitClass(u)
							local col = (cls and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[cls]) or { r = 0.6, g = 0.6, b = 0.6 }
							local info = C_Map.GetMapInfo(map)
							cache[#cache + 1] = { u = u, n = n, w = w, col = col, name = UnitName(u), zone = info and info.name,
								dead = UnitIsDeadOrGhost(u), off = not UnitIsConnected(u) }
						end
					end
				end
			end
		end
	end
end

local acc = 0
layer:SetScript("OnUpdate", function(_, el)
	acc = acc + el
	if acc >= 0.1 then acc = 0 Read() end
	local small = #cache > 5
	for i, c in ipairs(cache) do
		local d = Dot(i)
		d.unit, d.color, d.zone = c.u, c.col, c.zone
		local fade = (c.dead or c.off) and 0.45 or 1
		d.tex:SetVertexColor(c.col.r, c.col.g, c.col.b, fade)
		d:SetSize(small and 12 or 16, small and 12 or 16)
		d.name:SetText(not small and c.name or "")
		d.name:SetTextColor(c.col.r, c.col.g, c.col.b, fade)
		d:ClearAllPoints()
		d:SetPoint("CENTER", ns.canvas, "CENTER", (view.w - c.w) * view.ppy, (c.n - view.n) * view.ppy)
		d:Show()
	end
	for i = #cache + 1, #dots do dots[i]:Hide() end
end)
