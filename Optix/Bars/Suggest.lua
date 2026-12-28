-- Optix: "cast this next" highlight on your action bars
-- Used by Optix DPS (a separate addon). Other addons can call it too:
--   Optix.Bars:SetSuggestion("Corruption")   -- or nil to clear
--   Optix.Bars:KeyForSpell("Corruption")     -- the key bound to it, if any
-- Buttons are matched by spell name, so every rank (and a macro that
-- currently shows the spell) lights up. The highlight is a bright
-- marching-corner frame, distinct from the gold proc glow and purple DoT glow.
local ADDON, root = ...
local ns = root.Bars
local IsSecret = ns.IsSecret

ns.suggestName = nil

local function Widgets(b)
	if rawget(b, "Suggest") then return b.Suggest end
	local g = CreateFrame("Frame", nil, b)
	g:SetPoint("TOPLEFT", -3, 3)
	g:SetPoint("BOTTOMRIGHT", 3, -3)
	g:SetFrameLevel(b:GetFrameLevel() + 14)
	g.edge = ns:CreateBorder(g, "OVERLAY", 7)
	g.edge[1]:SetHeight(3); g.edge[2]:SetHeight(3); g.edge[3]:SetWidth(3); g.edge[4]:SetWidth(3)
	local ag = g:CreateAnimationGroup()
	ag:SetLooping("BOUNCE")
	local a = ag:CreateAnimation("Alpha")
	a:SetFromAlpha(1); a:SetToAlpha(0.45); a:SetDuration(0.5); a:SetSmoothing("IN_OUT")
	g.pulse = ag
	g:Hide()
	b.Suggest = g
	return g
end

local function ButtonSpellName(b)
	if not b.hasAction or not b.action then return nil end
	local id = ns:ActionSpellID(b.action)
	return id and ns.SpellName(id)
end

local function Color(g)
	local c = (ns.db and ns.db.global.suggestColor) or { r = 0.30, g = 0.95, b = 0.75 }
	ns:ColorBorder(g.edge, c.r, c.g, c.b, 1)
end

function ns:SetSuggestion(name)
	if name ~= nil and type(name) ~= "string" then name = nil end
	local changed = name ~= self.suggestName
	self.suggestName = name
	if not changed and not self.suggestDirty then return end
	self.suggestDirty = false
	self:ForEachAction(function(b)
		local on = name and ButtonSpellName(b) == name
		if on then
			local g = Widgets(b)
			Color(g)
			if not g:IsShown() then g:Show(); g.pulse:Play() end
		elseif rawget(b, "Suggest") and b.Suggest:IsShown() then
			b.Suggest.pulse:Stop()
			b.Suggest:Hide()
		end
	end)
end

-- the key text shown on the first button that casts this spell
function ns:KeyForSpell(name)
	local key
	self:ForEachAction(function(b)
		if key or ButtonSpellName(b) ~= name then return end
		local t = b.HotKey and b.HotKey:GetText()
		if t and t ~= "" and not IsSecret(t) and t ~= RANGE_INDICATOR then key = t end
	end)
	return key
end

-- whether any button casts this spell (so the rotation can say "not on your bars")
function ns:OnBars(name)
	local found = false
	self:ForEachAction(function(b) if not found and ButtonSpellName(b) == name then found = true end end)
	return found
end

-- bars changed (new spell dragged in, page swap): redraw on the next call
local ev = CreateFrame("Frame")
for _, e in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "SPELLS_CHANGED" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function()
	ns.suggestDirty = true
	if ns.suggestName then
		local n = ns.suggestName
		ns.suggestName = nil
		ns:SetSuggestion(n)
	end
end)
