-- Optix Bars: the Request Stop / Leave Vehicle button.
-- The game's own button for this sits on its main action bar, which Optix
-- hides, so it went with it. This one shows only while you're on a flight
-- path (Request Stop: land at the next flight master) or in a vehicle you can
-- leave, beside your stance bar if it's showing, else above Bar 1.
local ADDON, root = ...
local ns = root.Bars
local L = {}
ns.Leave = L

local SIZE = 30
local btn

local function OnTaxi()
	local ok, v = pcall(UnitOnTaxi, "player")
	return ok and v == true
end

local function CanLeave()
	if not CanExitVehicle then return false end
	local ok, v = pcall(CanExitVehicle)
	return ok and v == true
end

local function Place()
	if not btn then return end
	btn:ClearAllPoints()
	local stance = ns.bars and ns.bars.stance
	local bar1 = ns.bars and ns.bars.bar1
	local first = stance and stance:IsShown() and stance.buttons and stance.buttons[1]
	if first and first:IsShown() then
		btn:SetPoint("RIGHT", first, "LEFT", -6, 0)
	elseif bar1 and bar1:IsShown() then
		btn:SetPoint("BOTTOMLEFT", bar1, "TOPLEFT", 0, 6)
	else
		btn:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 160)
	end
end

local function Update()
	if not btn then return end
	local taxi, vehicle = OnTaxi(), CanLeave()
	if taxi or vehicle then
		btn.mode = taxi and "taxi" or "vehicle"
		if btn.mode == "taxi" and not btn.asked then btn:Enable() end
		Place()
		btn:Show()
	else
		btn.asked = nil
		btn:Enable()
		btn:Hide()
	end
end

local function Create()
	if btn then return end
	btn = CreateFrame("Button", "OptixLeaveButton", UIParent)
	btn:SetSize(SIZE, SIZE)
	btn:SetFrameStrata("MEDIUM")
	btn:SetNormalTexture("Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up")
	btn:SetPushedTexture("Interface\\Vehicles\\UI-Vehicles-Button-Exit-Down")
	btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	local dis = btn:CreateTexture(nil, "ARTWORK")
	dis:SetAllPoints()
	dis:SetTexture("Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up")
	dis:SetDesaturated(true)
	dis:SetVertexColor(0.6, 0.6, 0.6)
	btn:SetDisabledTexture(dis)
	btn:RegisterForClicks("AnyUp")
	btn:SetScript("OnClick", function(self)
		if self.mode == "taxi" then
			if TaxiRequestEarlyLanding then pcall(TaxiRequestEarlyLanding) end
			-- (the game takes you down at the next flight master: nothing more to press)
			self.asked = true
			self:Disable()
		elseif VehicleExit then
			pcall(VehicleExit)
		end
	end)
	btn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.mode == "taxi" then
			GameTooltip:SetText(self.asked and "Stop requested" or "Request Stop", 1, 1, 1)
			GameTooltip:AddLine(self.asked and "You'll land at the next flight master."
				or "Land at the next available flight master.", 1, 0.82, 0, true)
		else
			GameTooltip:SetText("Leave Vehicle", 1, 1, 1)
		end
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	btn:Hide()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
	"UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "VEHICLE_UPDATE", "UPDATE_SHAPESHIFT_FORMS" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then Create() end
	Update()
	-- (the game says you're on the taxi a moment after you lose control)
	C_Timer.After(0.5, Update)
end)
