-- Optix Meter: report the meter to chat
-- A short, tidy list for party, raid, guild, and so on:
--   Optix · Damage done · Current fight (1:23)
--   1. Randy Rootkit  365.2K  (4.40K/s, 69%)
-- The game seals the numbers during a fight, so a report waits for the fight to end.
-- /optix meter report, the Report chip on the meter, or /optix meter report damage party
local ADDON, root = ...
local K = OptixKit
local C = K.C
local MT = root.Meter
local Print = function(fmt, ...) root.Print(string.format(fmt, ...)) end

local ACCENT = { 1, 0.71, 0.36 }
local KINDS, FIGHTS, Find, Short, Clock = MT.KINDS, MT.FIGHTS, MT.Find, MT.Short, MT.Clock
local KindOK = MT.KindOK
local CHANNELS = {
	{ key = "PARTY", label = "Party" }, { key = "RAID", label = "Raid" }, { key = "INSTANCE_CHAT", label = "Instance" },
	{ key = "GUILD", label = "Guild" }, { key = "OFFICER", label = "Officer" }, { key = "SAY", label = "Say" },
	{ key = "WHISPER", label = "Whisper" },
}

function MT:Lines(kindKey, fightKey, count)
	if not MT.Available() then return nil, "this game version has no damage meter for addons to read." end
	local rows, s, kind, fight, st, total, dur = self:Rows(kindKey, fightKey)
	kind = kind or Find(KINDS, kindKey) or KINDS[1]
	fight = fight or Find(FIGHTS, fightKey) or FIGHTS[1]
	if not rows then
		if s then return nil, "the game keeps the meter sealed during a fight. Try again when it's over." end
		return nil, "there's nothing on the meter yet."
	end
	if #rows == 0 then return nil, "there's nothing on the meter for " .. fight.title:lower() .. " yet." end
	local out = { string.format("Optix · %s · %s%s", kind.title, fight.title, dur and dur > 0 and (" (" .. Clock(dur) .. ")") or "") }
	for i = 1, math.min(count or 5, #rows) do
		local r = rows[i]
		local pct = total > 0 and (r.amount / total * 100) or 0
		local line
		if kind.count then
			line = string.format("%d. %s  %d (%.0f%%)", i, r.name, r.amount, pct)
		elseif kind.rate then
			line = string.format("%d. %s  %s/s  (%s, %.0f%%)", i, r.name, Short(r.rate), Short(r.amount), pct)
		else
			line = string.format("%d. %s  %s  (%s/s, %.0f%%)", i, r.name, Short(r.amount), Short(r.rate), pct)
		end
		out[#out + 1] = line
	end
	return out
end

local function Send(text, channel, target)
	local f = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
	return pcall(f, text, channel, nil, target)
end

function MT:SendReport(kindKey, fightKey, channel, count, target)
	local lines, why = MT:Lines(kindKey, fightKey, count)
	if not lines then Print("can't report yet: %s", why) return false end
	channel = channel or "PARTY"
	if channel == "WHISPER" and (not target or target == "") then Print("who should the report be whispered to?") return false end
	if (channel == "PARTY" and not IsInGroup()) or (channel == "RAID" and not IsInRaid())
		or (channel == "INSTANCE_CHAT" and not IsInGroup(LE_PARTY_CATEGORY_INSTANCE))
		or ((channel == "GUILD" or channel == "OFFICER") and not IsInGuild()) then
		Print("you're not in a %s right now.", (Find(CHANNELS, channel) or {}).label or channel:lower())
		return false
	end
	for i, line in ipairs(lines) do
		-- a little spacing so a long report doesn't trip the chat throttle
		C_Timer.After((i - 1) * 0.15, function() Send(line, channel, target) end)
	end
	return true
end

---------------------------------------------------------------------------
-- The window: what, which fight, how many, where; a preview; Send
---------------------------------------------------------------------------
local function Chips(parent, list, get, set, y, label)
	local t = K:Text(parent, "semi", 12, C.muted)
	t:SetPoint("TOPLEFT", 20, y)
	t:SetText(label)
	local row, x, yy = {}, 20, y - 22
	for _, it in ipairs(list) do
		if not it.enum or KindOK(it) or it.enum == "Current" or it.enum == "Overall" then
			local c = K:Chip(parent, it.label, nil, ACCENT, nil, 26)
			if x + c:GetWidth() > 400 then x, yy = 20, yy - 32 end
			c:SetPoint("TOPLEFT", x, yy)
			x = x + c:GetWidth() + 6
			c:SetScript("OnClick", function() set(it.key); MT:Report_Paint() end)
			c.key = it.key
			row[#row + 1] = c
		end
	end
	row.get = get
	return row, yy - 34
end

function MT:Report_Window()
	if self.reportWin then return self.reportWin end
	local R = MT.db.report
	local f = CreateFrame("Frame", "OptixMeterReport", UIParent)
	f:SetSize(420, 600)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	K:SkinWindow(f, { accent = ACCENT, title = "Report the meter", eyebrow = "OPTIX  ·  METER" })
	if K.EscapeClose then K:EscapeClose(f) end
	self.reportWin = f
	local y = -72
	f.kinds, y = Chips(f, KINDS, function() return R.kind end, function(v) R.kind = v end, y, "What")
	f.fights, y = Chips(f, FIGHTS, function() return R.fight end, function(v) R.fight = v end, y, "Which fight")
	f.counts, y = Chips(f, { { key = 3, label = "Top 3" }, { key = 5, label = "Top 5" }, { key = 10, label = "Top 10" } },
		function() return R.count end, function(v) R.count = v end, y, "How many")
	f.chans, y = Chips(f, CHANNELS, function() return R.channel end, function(v) R.channel = v end, y, "Send to")
	local who = K:Input(f, 200, "Whisper to (name)")
	who:SetPoint("TOPLEFT", 20, y + 4)
	who:SetText(R.whisper or "")
	who:SetScript("OnTextChanged", function(s) R.whisper = strtrim(s:GetText() or "") end)
	f.who = who
	y = y - 40
	local pv = K:Text(f, "semi", 12, C.muted)
	pv:SetPoint("TOPLEFT", 20, y)
	pv:SetText("Preview")
	local box = CreateFrame("Frame", nil, f)
	box:SetPoint("TOPLEFT", 20, y - 20)
	box:SetPoint("BOTTOMRIGHT", -20, 66)
	local bg = K:Round(box, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.8)
	bg:SetAllPoints()
	local text = K:Text(box, "body", 12, C.body)
	text:SetPoint("TOPLEFT", 12, -10)
	text:SetWidth(356)
	text:SetJustifyH("LEFT")
	text:SetSpacing(3)
	f.preview = text
	local send = K:Button(f, "Send", function()
		if MT:SendReport(R.kind, R.fight, R.channel, R.count, R.whisper) then f:Hide() end
	end, 180, true)
	send:SetPoint("BOTTOMRIGHT", -20, 18)
	local refresh = K:Button(f, "Refresh", function() MT:Report_Paint() end, 120)
	refresh:SetPoint("RIGHT", send, "LEFT", -10, 0)
	f:SetScript("OnShow", function() MT:Report_Paint() end)
	f:Hide()
	return f
end

function MT:Report_Paint()
	local f = self.reportWin
	if not f then return end
	local R = MT.db.report
	for _, row in ipairs({ f.kinds, f.fights, f.counts, f.chans }) do
		local v = row.get()
		for _, c in ipairs(row) do c:SetOn(c.key == v) end
	end
	f.who:SetShown(R.channel == "WHISPER")
	local lines, why = MT:Lines(R.kind, R.fight, R.count)
	f.preview:SetText(lines and table.concat(lines, "\n") or ("|cff7f93b4Nothing to send: " .. why .. "|r"))
end

function MT:ToggleReport()
	local f = self:Report_Window()
	if not f:IsShown() and self.db then
		-- start from what the meter is showing
		self.db.report.kind, self.db.report.fight = self.db.kind, self.db.fight
	end
	f:SetShown(not f:IsShown())
end

-- /optix meter report [kind] [channel] [whisper target]: straight to chat; no words opens the window
function MT.ReportSlash(rest)
	local a, b, c = strsplit(" ", strtrim(rest or ""))
	if not a or a == "" then MT:ToggleReport() return end
	local R = MT.db.report or { kind = "damage", fight = "current", channel = "PARTY", count = 5 }
	local kind = Find(KINDS, a) and a or R.kind
	local chan = b and (b == "instance" and "INSTANCE_CHAT" or b:upper()) or R.channel
	if not Find(CHANNELS, chan) then Print("send to: party, raid, instance, guild, officer, say, or whisper <name>") return end
	MT:SendReport(kind, R.fight, chan, R.count, c)
end
