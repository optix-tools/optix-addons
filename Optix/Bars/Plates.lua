-- Optix: DoT marks on enemy nameplates
-- WoW Forever won't let addons target a mob through its nameplate, so the
-- Enemies panel can't be clicked to switch targets. Instead, every mob you're
-- DoTing gets a mark on its own nameplate when one of your DoTs (from your
-- bars) is missing or about to run out: a glow around its health bar and the
-- icons of the DoTs it needs. Click the nameplate itself to target it.
--
-- Marks are parented to Blizzard's nameplate frames (which the game recycles
-- between mobs), so they move, scale, and hide with the plate. Forbidden
-- plates (friendly plates in instances) are left alone.
local ADDON, root = ...
local ns = root.Bars
local IsSecret, Bool = ns.IsSecret, ns.Bool

local MAX_ICONS = 4
local INTERVAL = 0.2
local plates = {}   -- [unit] = plate frame
local marks = {}    -- [plate frame] = widgets

local function Forbidden(f)
	local ok, r = pcall(function() return f.IsForbidden and f:IsForbidden() end)
	return not ok or r
end

local function HealthBar(plate)
	local uf = plate.UnitFrame
	if not uf then return nil end
	return uf.healthBar or (uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar) or uf.HealthBar
end

-- the game's own debuff icons on a nameplate sit where Optix's go: fade them while Optix shows its own
local function BlizzAuras(plate)
	local uf = plate.UnitFrame
	if not uf then return nil end
	return uf.AurasFrame or uf.BuffFrame or uf.DebuffFrame
end
local faded = {}   -- [plate] = the aura frame Optix faded
local function FadeBlizz(plate, on)
	local f = on and BlizzAuras(plate) or faded[plate]
	if not f then return end
	if on then
		if faded[plate] ~= f then
			pcall(f.SetAlpha, f, 0)
			faded[plate] = f
		end
	else
		pcall(f.SetAlpha, f, 1)
		faded[plate] = nil
	end
end

local function Icon(name)
	local fn = C_Spell and C_Spell.GetSpellTexture
	local ok, tex = pcall(fn or GetSpellTexture, name)
	if ok and tex and not IsSecret(tex) then return tex end
	return 136197
end

local function Make(plate)
	local hb = HealthBar(plate) or plate
	local w = CreateFrame("Frame", nil, plate)
	w:SetAllPoints(hb)
	local ok, lvl = pcall(hb.GetFrameLevel, hb)
	w:SetFrameLevel(((ok and type(lvl) == "number" and not IsSecret(lvl)) and lvl or 10) + 5)
	-- glow: an edge and two soft rings outside the health bar
	w.rings = {}
	for r = 1, 3 do
		local ring = {}
		local pad = r == 1 and 1 or (r == 2 and 3 or 5)
		local a = r == 1 and 1 or (r == 2 and 0.45 or 0.2)
		local th = r == 1 and 2 or 2
		for j = 1, 4 do
			local t = w:CreateTexture(nil, "OVERLAY", nil, 4 - r)
			if j == 1 then t:SetPoint("BOTTOMLEFT", w, "TOPLEFT", -pad, pad - th); t:SetPoint("BOTTOMRIGHT", w, "TOPRIGHT", pad, pad - th); t:SetHeight(th)
			elseif j == 2 then t:SetPoint("TOPLEFT", w, "BOTTOMLEFT", -pad, -pad + th); t:SetPoint("TOPRIGHT", w, "BOTTOMRIGHT", pad, -pad + th); t:SetHeight(th)
			elseif j == 3 then t:SetPoint("TOPRIGHT", w, "TOPLEFT", -pad + th, pad); t:SetPoint("BOTTOMRIGHT", w, "BOTTOMLEFT", -pad + th, -pad); t:SetWidth(th)
			else t:SetPoint("TOPLEFT", w, "TOPRIGHT", pad - th, pad); t:SetPoint("BOTTOMLEFT", w, "BOTTOMRIGHT", pad - th, -pad); t:SetWidth(th) end
			ring[j] = t
		end
		ring.alpha = a
		w.rings[r] = ring
	end
	-- icons of the DoTs it needs, above the health bar
	w.icons = {}
	for i = 1, MAX_ICONS do
		local f = CreateFrame("Frame", nil, w)
		f:SetSize(18, 18)
		if i == 1 then f:SetPoint("BOTTOMLEFT", w, "TOPLEFT", 0, 4) else f:SetPoint("LEFT", w.icons[i - 1], "RIGHT", 2, 0) end
		f.bg = f:CreateTexture(nil, "BACKGROUND")
		f.bg:SetAllPoints()
		f.tex = f:CreateTexture(nil, "ARTWORK")
		f.tex:SetPoint("TOPLEFT", 1, -1)
		f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
		f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		f.time = f:CreateFontString(nil, "OVERLAY")
		f.time:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
		f.time:SetPoint("BOTTOM", f, "BOTTOM", 0, 1)
		f:Hide()
		w.icons[i] = f
	end
	w:Hide()
	return w
end

local function Color(w, c, pulse)
	local a = pulse and (0.55 + 0.45 * math.abs(math.sin(GetTime() * 5))) or 1
	for _, ring in ipairs(w.rings) do
		for j = 1, 4 do ring[j]:SetColorTexture(c.r, c.g, c.b, ring.alpha * a) end
	end
	for _, f in ipairs(w.icons) do f.bg:SetColorTexture(c.r, c.g, c.b, 0.9) end
end

-- the DoTs this mob needs: on your bars, and missing or about to run out
function ns:PlateNeeds(unit)
	if not (self.dotOnBars and next(self.dotOnBars)) then return nil end
	local ok, rem = pcall(self.DotRemains, self, unit)
	if not ok or not rem then return nil end   -- none of your DoTs on it: not your fight
	local warn = self.db.global.dotWarn or 3
	local need
	local names = {}
	for name in pairs(self.dotOnBars) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do
		local r = rem[name]
		if not r or r <= warn then
			need = need or {}
			need[#need + 1] = { name = name, remain = r }
		end
	end
	return need
end

local function Update(unit, plate)
	local w = marks[plate]
	local g = ns.db.global
	local need
	if g.plateMarks and g.dotTrack and Bool(UnitCanAttack, "player", unit) and not Bool(UnitIsDead, unit) then
		need = ns:PlateNeeds(unit)
	end
	if not need then
		if w then w:Hide() end
		FadeBlizz(plate, false)
		return
	end
	if not w then
		w = Make(plate)
		marks[plate] = w
	end
	local expiring = false
	for i, f in ipairs(w.icons) do
		local n = need[i]
		if n then
			f.tex:SetTexture(Icon(n.name))
			f.time:SetText(n.remain and string.format("%d", math.ceil(n.remain)) or "")
			if n.remain then expiring = true end
			f:Show()
		else
			f:Hide()
		end
	end
	Color(w, g.dotColor, expiring)
	w:Show()
	FadeBlizz(plate, g.plateHideBlizz ~= false)
end

function ns:UpdatePlates()
	for unit, plate in pairs(plates) do
		local ok = pcall(Update, unit, plate)
		if not ok and marks[plate] then marks[plate]:Hide() FadeBlizz(plate, false) end
	end
end

local function Added(unit)
	if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	if not ok or not plate or IsSecret(plate) or Forbidden(plate) then return end
	plates[unit] = plate
	ns.plateKey[unit] = nil   -- a new mob on this plate
end

local function Removed(unit)
	local plate = plates[unit]
	plates[unit] = nil
	ns.plateKey[unit] = nil
	if plate and marks[plate] then marks[plate]:Hide() end
	if plate then FadeBlizz(plate, false) end   -- (the game reuses the plate for another mob)
end

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "NAME_PLATE_UNIT_ADDED")
pcall(ev.RegisterEvent, ev, "NAME_PLATE_UNIT_REMOVED")
ev:SetScript("OnEvent", function(_, event, unit)
	if type(unit) ~= "string" then return end
	if event == "NAME_PLATE_UNIT_ADDED" then Added(unit) else Removed(unit) end
	ns:UpdatePlates()
end)
local acc = 0
ev:SetScript("OnUpdate", function(_, el)
	acc = acc + el
	if acc < INTERVAL then return end
	acc = 0
	if next(plates) then ns:UpdatePlates() end
end)
ns.plateUnits = plates
ns.plateMarks = marks
