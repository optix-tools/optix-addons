-- Optix Unit Frames: class resource pips above the player frame
-- Each pip is a StatusBar spanning [i-1, i]; feeding every pip the same
-- current-power value lights the right number of pips without any Lua
-- comparisons, so it keeps working even if power is a secret value.
local ADDON, root = ...
root.UF = root.UF or {}
local ns = root.UF
local IsSecret = ns.IsSecret
local MAXP = 10
local PT = Enum and Enum.PowerType or {}

local COLORS = {
	[PT.ComboPoints or 4] = { 1.00, 0.86, 0.10 },
	[PT.HolyPower or 9] = { 0.95, 0.90, 0.60 },
	[PT.Chi or 12] = { 0.00, 1.00, 0.59 },
	[PT.SoulShards or 7] = { 0.58, 0.51, 0.79 },
	[PT.ArcaneCharges or 16] = { 0.10, 0.60, 1.00 },
	[PT.Essence or 19] = { 0.20, 0.85, 0.75 },
	RUNES = { 0.77, 0.12, 0.23 },
}
local FALLBACK_MAX = {
	[PT.ComboPoints or 4] = 5, [PT.HolyPower or 9] = 5, [PT.Chi or 12] = 5,
	[PT.SoulShards or 7] = 5, [PT.ArcaneCharges or 16] = 4, [PT.Essence or 19] = 5,
}

local function SpecID()
	local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization
	local getInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or GetSpecializationInfo
	if not getSpec or not getInfo then return nil end
	local ok, idx = pcall(getSpec)
	if not ok or not idx then return nil end
	local ok2, id = pcall(getInfo, idx)
	if ok2 then return id end
end

function ns:ClassPowerType()
	local class = ns.ClassToken("player")
	local spec = SpecID()
	if class == "ROGUE" then return PT.ComboPoints or 4
	elseif class == "DRUID" then
		if GetShapeshiftFormID and GetShapeshiftFormID() == 1 then return PT.ComboPoints or 4 end
	elseif class == "PALADIN" then return PT.HolyPower or 9
	elseif class == "MONK" then if spec == 269 then return PT.Chi or 12 end
	elseif class == "WARLOCK" then return PT.SoulShards or 7
	elseif class == "MAGE" then if spec == 62 then return PT.ArcaneCharges or 16 end
	elseif class == "EVOKER" then return PT.Essence or 19
	elseif class == "DEATHKNIGHT" and GetRuneCooldown then return "RUNES" end
end

local function RuneOnUpdate(cp, elapsed)
	cp.t = (cp.t or 0) + elapsed
	if cp.t < 0.05 then return end
	cp.t = 0
	local now = GetTime()
	for i = 1, 6 do
		local p = cp.pips[i]
		local ok, start, duration, ready = pcall(GetRuneCooldown, i)
		if ok and not IsSecret(ready) and not IsSecret(start) and not IsSecret(duration) then
			if ready or not start or not duration or duration <= 0 then
				p:SetValue(1)
				p:SetAlpha(1)
			else
				p:SetValue(math.min(1, (now - start) / duration))
				p:SetAlpha(0.55)
			end
		end
	end
end

function ns:CreateClassPower(pf)
	local cp = CreateFrame("Frame", "OptixUF_ClassPower", pf)
	cp.pips = {}
	for i = 1, MAXP do
		local p = CreateFrame("StatusBar", nil, cp)
		self:CreateShadow(p)
		p.bg = p:CreateTexture(nil, "BACKGROUND", nil, -6)
		p.bg:SetAllPoints()
		p.Border = self:CreateBorder(p)
		p:Hide()
		cp.pips[i] = p
	end
	cp:Hide()
	pf.ClassPower = cp
	self.ClassPower = cp
	-- buffs above the player slide up/down as the class bar comes and goes
	cp:HookScript("OnShow", function() ns:ShiftAuras(pf) end)
	cp:HookScript("OnHide", function() ns:ShiftAuras(pf) end)
end

function ns:LayoutClassPower()
	local cp = self.ClassPower
	if not cp then return end
	local g = self.db.global
	local pcfg = self.db.units.player
	local pf = cp:GetParent()
	local ptype = self:ClassPowerType()
	cp.ptype = ptype
	cp:SetScript("OnUpdate", nil)
	if not g.classPower.enabled or not pcfg.enabled or not ptype then
		cp:Hide()
		return
	end

	local n
	if ptype == "RUNES" then
		n = 6
	else
		local ok, m = pcall(UnitPowerMax, "player", ptype)
		if not ok then cp:Hide() return end
		if not IsSecret(m) and (not m or m <= 0) then
			-- this resource doesn't exist for the character on this ruleset
			cp:Hide()
			return
		end
		if IsSecret(m) then m = FALLBACK_MAX[ptype] or 5 end
		n = math.min(m, MAXP)
	end
	cp.n = n

	local h = g.classPower.height
	cp:ClearAllPoints()
	cp:SetPoint("BOTTOMLEFT", pf, "TOPLEFT", 0, 4)
	cp:SetPoint("BOTTOMRIGHT", pf, "TOPRIGHT", 0, 4)
	cp:SetHeight(h)

	local gap = 3
	local pw = (pcfg.width - (n - 1) * gap) / n
	local tex = self:Texture()
	local col = COLORS[ptype] or COLORS[PT.ComboPoints or 4]
	local bc = g.borderColor
	for i = 1, MAXP do
		local p = cp.pips[i]
		if i <= n then
			p:ClearAllPoints()
			p:SetPoint("TOPLEFT", cp, "TOPLEFT", (i - 1) * (pw + gap), 0)
			p:SetSize(pw, h)
			p:SetStatusBarTexture(tex)
			p:SetStatusBarColor(col[1], col[2], col[3])
			p.bg:SetTexture(tex)
			p.bg:SetVertexColor(col[1] * 0.18, col[2] * 0.18, col[3] * 0.18, 0.95)
			self:ColorBorder(p.Border, bc.r, bc.g, bc.b, bc.a)
			p.ShadowOuter:SetShown(g.shadow)
			p.ShadowInner:SetShown(g.shadow)
			if ptype == "RUNES" then
				p:SetMinMaxValues(0, 1)
			elseif ptype == (PT.SoulShards or 7) then
				p:SetMinMaxValues((i - 1) * 10, i * 10)
			else
				p:SetMinMaxValues(i - 1, i)
			end
			p:Show()
		else
			p:Hide()
		end
	end
	cp:Show()
	if ptype == "RUNES" then
		cp:SetScript("OnUpdate", ns.SafeUpdate("Rune display", RuneOnUpdate))
	end
	self:UpdateClassPower()
end

function ns:UpdateClassPower()
	local cp = self.ClassPower
	if not cp or not cp:IsShown() or cp.ptype == "RUNES" or not cp.ptype then return end
	local cur
	if cp.ptype == (PT.SoulShards or 7) then
		cur = UnitPower("player", cp.ptype, true)
	else
		cur = UnitPower("player", cp.ptype)
	end
	for i = 1, cp.n do
		pcall(cp.pips[i].SetValue, cp.pips[i], cur)
	end
end
