-- Optix DPS: report the damage meter to chat
-- Reads the game's own meter (the numbers every damage meter on WoW Forever shows: the game
-- keeps them, Details and the built-in meter just draw them) and sends a short, tidy list to
-- party, raid, guild, and so on:
--   Optix · Damage done · Current fight (1:23)
--   1. Randy Rootkit  365.2K  (4.4K/s, 64%)
-- While a fight is on the game keeps the numbers hidden from addons, so a report waits for
-- the fight to end. /optix report, or /odps report [damage|dps|healing|...] [party|raid|...]
local ADDON, ns = ...
local DPS = ns.DPS
local K = OptixKit
local C = K.C
local M = {}
DPS.Meter = M

local ACCENT = { 1, 0.71, 0.36 }
local function secret(v) return issecretvalue and issecretvalue(v) end

-- what can be reported: the game's meter types, by the names it gives them
local KINDS = {
	{ key = "damage", label = "Damage", enum = "DamageDone", title = "Damage done" },
	{ key = "dps", label = "DPS", enum = "DamageDone", title = "Damage per second", rate = true },
	{ key = "healing", label = "Healing", enum = "HealingDone", title = "Healing done" },
	{ key = "hps", label = "HPS", enum = "HealingDone", title = "Healing per second", rate = true },
	{ key = "absorbs", label = "Absorbs", enum = "Absorbs", title = "Damage absorbed" },
	{ key = "taken", label = "Damage taken", enum = "DamageTaken", title = "Damage taken" },
	{ key = "interrupts", label = "Interrupts", enum = "Interrupts", title = "Interrupts", count = true },
	{ key = "dispels", label = "Dispels", enum = "Dispels", title = "Dispels", count = true },
}
local FIGHTS = {
	{ key = "current", label = "This fight", enum = "Current", title = "Current fight" },
	{ key = "overall", label = "Overall", enum = "Overall", title = "Overall" },
}
local CHANNELS = {
	{ key = "PARTY", label = "Party" }, { key = "RAID", label = "Raid" }, { key = "INSTANCE_CHAT", label = "Instance" },
	{ key = "GUILD", label = "Guild" }, { key = "OFFICER", label = "Officer" }, { key = "SAY", label = "Say" },
	{ key = "WHISPER", label = "Whisper" },
}
local function Find(list, key)
	for _, x in ipairs(list) do if x.key == key then return x end end
end

function M.Available()
	return C_DamageMeter and C_DamageMeter.GetCombatSessionFromType and Enum and Enum.DamageMeterType and true or false
end
local function KindOK(k) return Enum and Enum.DamageMeterType and Enum.DamageMeterType[k.enum] ~= nil end

local function Short(n)
	if n >= 1e6 then return string.format("%.2fM", n / 1e6) end
	if n >= 1e4 then return string.format("%.1fK", n / 1e3) end
	if n >= 1e3 then return string.format("%.2fK", n / 1e3) end
	return string.format("%d", math.floor(n + 0.5))
end
local function Clock(s)
	s = math.floor((s or 0) + 0.5)
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- the report's lines, or nil and why not
function M:Lines(kindKey, fightKey, count)
	if not M.Available() then return nil, "this game version has no damage meter for addons to read." end
	local kind, fight = Find(KINDS, kindKey) or KINDS[1], Find(FIGHTS, fightKey) or FIGHTS[1]
	if not KindOK(kind) then return nil, kind.label .. " isn't kept by the game's meter." end
	local st = Enum.DamageMeterSessionType and Enum.DamageMeterSessionType[fight.enum]
	if st == nil then st = (fight.key == "overall") and 0 or 1 end
	local ok, session = pcall(C_DamageMeter.GetCombatSessionFromType, st, Enum.DamageMeterType[kind.enum])
	if not ok or type(session) ~= "table" or type(session.combatSources) ~= "table" then
		return nil, "there's nothing on the meter yet."
	end
	local rows, total = {}, 0
	for _, src in ipairs(session.combatSources) do
		local name, amount, rate = src.name, src.totalAmount, src.amountPerSecond
		if secret(name) or secret(amount) or secret(rate) then
			return nil, "the game keeps the meter hidden during a fight. Try again when it's over."
		end
		if name and amount and amount > 0 then
			rows[#rows + 1] = { name = Ambiguate and Ambiguate(name, "short") or name, amount = amount, rate = rate or 0 }
			total = total + amount
		end
	end
	if #rows == 0 then return nil, "there's nothing on the meter for " .. fight.title:lower() .. " yet." end
	table.sort(rows, function(a, b)
		if kind.rate then return a.rate > b.rate end
		return a.amount > b.amount
	end)
	local dur = session.durationSeconds
	if (dur == nil or secret(dur)) and C_DamageMeter.GetSessionDurationSeconds then
		local ok2, d = pcall(C_DamageMeter.GetSessionDurationSeconds, st)
		dur = ok2 and not secret(d) and d or nil
	end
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

function M:Report(kindKey, fightKey, channel, count, target)
	local lines, why = self:Lines(kindKey, fightKey, count)
	if not lines then DPS:Print("can't report yet: %s", why) return false end
	channel = channel or "PARTY"
	if channel == "WHISPER" and (not target or target == "") then DPS:Print("who should the report be whispered to?") return false end
	if (channel == "PARTY" and not IsInGroup()) or (channel == "RAID" and not IsInRaid())
		or (channel == "INSTANCE_CHAT" and not IsInGroup(LE_PARTY_CATEGORY_INSTANCE))
		or ((channel == "GUILD" or channel == "OFFICER") and not IsInGuild()) then
		DPS:Print("you're not in a %s right now.", (Find(CHANNELS, channel) or {}).label or channel:lower())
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
			c:SetScript("OnClick", function() set(it.key); M:Paint() end)
			c.key = it.key
			row[#row + 1] = c
		end
	end
	row.get = get
	return row, yy - 34
end

function M:Window()
	if self.win then return self.win end
	local db = DPS.db
	db.report = db.report or { kind = "damage", fight = "current", channel = "PARTY", count = 5 }
	local R = db.report
	local f = CreateFrame("Frame", "OptixMeterReport", UIParent)
	f:SetSize(420, 600)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	K:SkinWindow(f, { accent = ACCENT, title = "Report the meter", eyebrow = "OPTIX  ·  DPS" })
	if K.EscapeClose then K:EscapeClose(f) end
	self.win = f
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
		if M:Report(R.kind, R.fight, R.channel, R.count, R.whisper) then f:Hide() end
	end, 180, true)
	send:SetPoint("BOTTOMRIGHT", -20, 18)
	local refresh = K:Button(f, "Refresh", function() M:Paint() end, 120)
	refresh:SetPoint("RIGHT", send, "LEFT", -10, 0)
	f:SetScript("OnShow", function() M:Paint() end)
	f:Hide()
	return f
end

function M:Paint()
	local f = self.win
	if not f then return end
	local R = DPS.db.report
	for _, row in ipairs({ f.kinds, f.fights, f.counts, f.chans }) do
		local v = row.get()
		for _, c in ipairs(row) do c:SetOn(c.key == v) end
	end
	f.who:SetShown(R.channel == "WHISPER")
	local lines, why = self:Lines(R.kind, R.fight, R.count)
	f.preview:SetText(lines and table.concat(lines, "\n") or ("|cff7f93b4Nothing to send: " .. why .. "|r"))
end

function M:Toggle()
	local f = self:Window()
	f:SetShown(not f:IsShown())
end

-- /odps report [kind] [channel] [whisper target]: straight to chat; no words opens the window
function M.Slash(rest)
	local a, b, c = strsplit(" ", strtrim(rest or ""))
	if not a or a == "" then M:Toggle() return end
	local R = DPS.db.report or { kind = "damage", fight = "current", channel = "PARTY", count = 5 }
	local kind = Find(KINDS, a) and a or R.kind
	local chan = b and (b == "instance" and "INSTANCE_CHAT" or b:upper()) or R.channel
	if not Find(CHANNELS, chan) then DPS:Print("send to: party, raid, instance, guild, officer, say, or whisper <name>") return end
	M:Report(kind, R.fight, chan, R.count, c)
end
