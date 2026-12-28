-- Optix DPS: the rhythm lane
-- Guitar Hero for your rotation. A lane under the next-spell box where your
-- next spells scroll in from the right, each one timed to the moment you
-- should press it, toward the hit zone on the left:
--
--   a spell sliding in      not yet: you're still casting or on the global cooldown
--   a spell in the hit zone press it now (the zone lights up and the icon
--                           pulses): the game holds a press made here and
--                           fires it the instant you're free
--   a spell parked at the   you're free and haven't pressed: the zone turns
--   line, zone amber        amber the longer you wait
--
-- Each press is graded by how long you left the game idle: Perfect (none),
-- Great, Good, or Late, with a streak for presses in a row that wasted no
-- time. A channel's hit zone sits at its very end, since pressing during it
-- cuts it short. With the sound on, a soft click plays as each spell reaches
-- the zone.
local ADDON, ns = ...
local DPS = ns.DPS
local State = DPS.State
local Display = DPS.Display
local IsSecret = DPS.IsSecret

local Rhythm = {}
DPS.Rhythm = Rhythm

local W, LH = 250, 34    -- lane size
local HITX = 26          -- where the hit line sits, from the lane's left
local SPAN = 3           -- seconds of the future the lane shows
local NOTE = 26          -- spell icon size in the lane
local GAP = 6            -- between the box's icons and the lane
local LATE = 0.35        -- seconds free before the zone turns amber
local COL = {
	wait  = { 0.30, 0.95, 0.75 },
	now   = { 0.30, 0.95, 0.75 },
	free  = { 0.36, 0.86, 0.42 },
	late  = { 1.00, 0.62, 0.18 },
}
local GRADES = {   -- { most seconds left idle, word, r, g, b }
	{ 0.06, "Perfect", 0.30, 0.95, 0.75 },
	{ 0.25, "Great",   0.36, 0.86, 0.42 },
	{ 0.60, "Good",    0.95, 0.85, 0.35 },
	{ 999,  "Late",    1.00, 0.45, 0.25 },
}
-- channels: how long they run (the game's spell info says 0 for them)
local CHANNEL = {
	["Drain Life"] = 5, ["Drain Soul"] = 15, ["Drain Mana"] = 5, ["Health Funnel"] = 10, ["Hellfire"] = 15,
	["Rain of Fire"] = 8, ["Arcane Missiles"] = 5, ["Mind Flay"] = 3, ["Blizzard"] = 8, ["Evocation"] = 8,
	["Hurricane"] = 10, ["Tranquility"] = 10, ["Volley"] = 6,
}

local function Num(v) return type(v) == "number" and not IsSecret(v) and v or nil end

-- how long the game holds an early press (Options > Combat > Spell queue window)
local function QueueWindow()
	local v = tonumber(GetCVar and GetCVar("SpellQueueWindow") or nil)
	return math.max(0, math.min(0.4, (v or 400) / 1000))
end

---------------------------------------------------------------------------
-- When you're free next
---------------------------------------------------------------------------
-- From the game when it says; from your own casts when it hides them.
local track = { castEnd = 0, chanEnd = 0, gcdEnd = 0 }

-- the end of the cast or channel in progress, in GetTime() seconds; nil if none
local function CastEnd(channel)
	local get = channel and UnitChannelInfo or UnitCastingInfo
	local ok, name, _, _, _, endMS = pcall(get, "player")
	if not ok or (name == nil) then return nil end
	endMS = Num(endMS)
	if endMS then return endMS / 1000 end
	-- the game hides the times: ask its duration object, or fall back on what we saw start
	local dget = channel and UnitChannelDuration or UnitCastingDuration
	if dget then
		local okD, dur = pcall(dget, "player")
		if okD and dur and dur.GetRemainingDuration then
			local okR, rem = pcall(dur.GetRemainingDuration, dur)
			rem = okR and Num(rem)
			if rem then return GetTime() + rem end
		end
	end
	local t = channel and track.chanEnd or track.castEnd
	return t > GetTime() and t or GetTime() + 0.5
end

local ev = CreateFrame("Frame")
ev:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
ev:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
ev:RegisterUnitEvent("UNIT_SPELLCAST_STOP", "player")
ev:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
ev:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
ev:SetScript("OnEvent", function(_, event, _, _, spellID)
	local now = GetTime()
	local name = Num(spellID) and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
	if name and IsSecret(name) then name = nil end
	if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_SUCCEEDED" then
		track.lastName = name
	end
	if event == "UNIT_SPELLCAST_START" then
		local ct = name and not IsSecret(name) and State.CastTime(name)
		track.castEnd = now + (Num(ct) or 2)
		track.gcdEnd = math.max(track.gcdEnd, now + 1.5)
	elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
		track.chanEnd = now + (name and CHANNEL[name] or 5)
		track.gcdEnd = math.max(track.gcdEnd, now + 1.5)
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		-- an instant: assume a global cooldown unless the game says otherwise (below)
		if track.castEnd < now - 0.1 and track.chanEnd < now then
			track.gcdEnd = math.max(track.gcdEnd, now + 1.5)
		end
	elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_INTERRUPTED" then
		track.castEnd = 0
	elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		track.chanEnd = 0
	end
end)

-- returns: when you're free (GetTime() seconds), and whether it's a channel holding you
local function FreeAt(now)
	local chan = CastEnd(true)
	local cast = CastEnd(false)
	local gs, gd
	if C_Spell and C_Spell.GetSpellCooldown then
		local ok, cd = pcall(C_Spell.GetSpellCooldown, 61304)
		if ok and type(cd) == "table" and not IsSecret(cd) then gs, gd = Num(cd.startTime), Num(cd.duration) end
	end
	local gcd
	if gs and gd then
		gcd = gd > 0 and (gs + gd) or now
	else
		gcd = track.gcdEnd   -- the game won't say: our own guess from your casts
	end
	local t = math.max(now, gcd or now, cast or now, chan or now)
	return t, chan ~= nil and chan >= t - 0.01
end

---------------------------------------------------------------------------
-- The lane
---------------------------------------------------------------------------
local function Text(parent, size)
	local t = parent:CreateFontString(nil, "OVERLAY")
	t:SetFont("Fonts\\ARIALN.TTF", size, "OUTLINE")
	t:SetTextColor(1, 1, 1)
	return t
end

local function Note(lane)
	local n = CreateFrame("Frame", nil, lane)
	n:SetSize(NOTE, NOTE)
	n.bg = n:CreateTexture(nil, "BACKGROUND")
	n.bg:SetAllPoints()
	n.bg:SetColorTexture(0, 0, 0, 0.9)
	n.tex = n:CreateTexture(nil, "ARTWORK")
	n.tex:SetPoint("TOPLEFT", 1, -1)
	n.tex:SetPoint("BOTTOMRIGHT", -1, 1)
	n.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	n.key = Text(n, 10)
	n.key:SetPoint("TOPRIGHT", -1, -1)
	n.edge = {}
	for i = 1, 4 do
		n.edge[i] = n:CreateTexture(nil, "OVERLAY", nil, 7)
		n.edge[i]:SetColorTexture(1, 1, 1, 0.5)
	end
	n.edge[1]:SetPoint("TOPLEFT"); n.edge[1]:SetPoint("TOPRIGHT"); n.edge[1]:SetHeight(1)
	n.edge[2]:SetPoint("BOTTOMLEFT"); n.edge[2]:SetPoint("BOTTOMRIGHT"); n.edge[2]:SetHeight(1)
	n.edge[3]:SetPoint("TOPLEFT"); n.edge[3]:SetPoint("BOTTOMLEFT"); n.edge[3]:SetWidth(1)
	n.edge[4]:SetPoint("TOPRIGHT"); n.edge[4]:SetPoint("BOTTOMRIGHT"); n.edge[4]:SetWidth(1)
	n:Hide()
	return n
end

local function Attach(f)
	if f.lane then return end
	local L = CreateFrame("Frame", nil, f)
	L:SetSize(W, LH)
	L:SetClipsChildren(true)
	L.bg = L:CreateTexture(nil, "BACKGROUND", nil, -8)
	L.bg:SetAllPoints()
	L.bg:SetColorTexture(0.05, 0.055, 0.065, 0.9)
	-- the track: a line down the middle, and beat ticks every half second scrolling with time
	L.track = L:CreateTexture(nil, "BACKGROUND", nil, -6)
	L.track:SetColorTexture(1, 1, 1, 0.08)
	L.track:SetHeight(2)
	L.track:SetPoint("LEFT", HITX, 0)
	L.track:SetPoint("RIGHT")
	L.ticks = {}
	for i = 1, 8 do
		local t = L:CreateTexture(nil, "BACKGROUND", nil, -5)
		t:SetColorTexture(1, 1, 1, 0.07)
		t:SetSize(1, LH - 10)
		L.ticks[i] = t
	end
	-- the hit zone: the stretch of time where a press goes through, and the line at its end
	L.zone = L:CreateTexture(nil, "BACKGROUND", nil, -4)
	L.zone:SetColorTexture(1, 1, 1, 1)
	L.zone:SetPoint("TOP", 0, 0)
	L.zone:SetPoint("BOTTOM", 0, 0)
	L.line = L:CreateTexture(nil, "ARTWORK", nil, 2)
	L.line:SetColorTexture(1, 1, 1, 1)
	L.line:SetSize(2, LH)
	L.line:SetPoint("LEFT", HITX - 1, 0)
	-- edges
	L.top = L:CreateTexture(nil, "BORDER")
	L.top:SetColorTexture(COL.now[1], COL.now[2], COL.now[3], 0.5)
	L.top:SetPoint("TOPLEFT"); L.top:SetPoint("TOPRIGHT"); L.top:SetHeight(1)
	L.notes = { Note(L), Note(L), Note(L) }
	-- the grade for your last press, and your streak
	local over = CreateFrame("Frame", nil, f)
	over:SetAllPoints(L)
	over:SetFrameLevel(L:GetFrameLevel() + 10)
	L.grade = Text(over, 15)
	L.grade:SetPoint("BOTTOM", over, "TOP", 0, 2)
	L.grade:SetAlpha(0)
	L.streak = Text(over, 11)
	L.streak:SetPoint("BOTTOMRIGHT", over, "TOPRIGHT", -2, 3)
	L.streak:SetTextColor(0.8, 0.85, 0.92)
	L.waitT = Text(over, 11)
	L.waitT:SetPoint("LEFT", over, "LEFT", HITX + NOTE / 2 + 6, 0)
	-- a burst on the hit line when a spell goes off
	L.burst = over:CreateTexture(nil, "OVERLAY")
	L.burst:SetTexture("Interface\\Cooldown\\star4")
	L.burst:SetBlendMode("ADD")
	L.burst:SetSize(LH * 1.8, LH * 1.8)
	L.burst:SetPoint("CENTER", L, "LEFT", HITX, 0)
	L.burst:SetAlpha(0)
	L:Hide()
	f.lane = L
	Rhythm.lane = L
	L:SetScript("OnUpdate", function(_, el) Rhythm:Update(el) end)
end

-- how long a spell holds you once it starts: its cast, its channel, or the global cooldown
local function Holds(spell)
	if CHANNEL[spell] then return CHANNEL[spell], true end
	local ct = Num(State.CastTime(spell)) or 0
	return math.max(1.5, ct), false
end

local start, lastEnd, beatPlayed, pulseT, freedAt = 0, 0, false, 0, 0
local gradeT, burstT, streak, best = 0, 0, 0, 0
local planned   -- the spell you were told to press, as the last lockout ended
local xs = {}   -- each note's drawn position, eased toward where it should be

local function Grade(idle, cast)
	local L = Rhythm.lane
	local g
	for _, row in ipairs(GRADES) do
		if idle <= row[1] then g = row break end
	end
	local word = g[2]
	if g[2] == "Late" then word = string.format("Late  +%.1fs", idle) end
	if planned and cast and cast ~= planned then word = word .. "  |cff8a93a6(not " .. planned .. ")|r" end
	L.grade:SetText(word)
	L.grade:SetTextColor(g[3], g[4], g[5])
	gradeT = 1.1
	burstT = 0.3
	L.burst:SetVertexColor(g[3], g[4], g[5])
	if idle <= GRADES[2][1] then
		streak = streak + 1
		best = math.max(best, streak)
	else
		streak = 0
	end
	L.streak:SetText(streak >= 3 and string.format("streak %d", streak) or "")
end

function Rhythm:Update(el)
	local L = self.lane
	if not L then return end
	local now = GetTime()
	local free, channel = FreeAt(now)
	local fight = Rhythm.InFight()
	-- a new lockout: you pressed something. Grade how long the game sat idle first.
	if free > now + 0.05 and lastEnd <= now + 0.02 then
		if fight and start > 0 then
			local idle = math.max(0, now - freedAt)
			if idle < 6 then Grade(idle, track.lastName) end
		end
		start = now
		beatPlayed = false
	end
	lastEnd = free
	if free > now then freedAt = free end
	if free <= now and not planned then
		local q1 = Display.queue and Display.queue[1]
		planned = q1 and q1.spell
	elseif free > now then
		planned = nil
	end

	local left = free - now
	local q = channel and 0 or QueueWindow()
	local pps = (W - HITX - NOTE / 2) / SPAN   -- pixels per second

	local state
	if left > q then state = "wait"
	elseif left > 0 then state = "now"
	elseif now - freedAt > LATE and fight then state = "late"
	else state = "free" end
	local c = COL[state]

	-- hit zone: the queue window ending at the hit line
	local zw = math.max(3, q * pps)
	L.zone:ClearAllPoints()
	L.zone:SetPoint("TOPLEFT", L, "TOPLEFT", HITX - zw / 2, 0)
	L.zone:SetPoint("BOTTOMRIGHT", L, "BOTTOMLEFT", HITX + zw / 2, 0)
	pulseT = pulseT + el
	local za = state == "wait" and 0.10 or state == "now" and (0.35 + 0.25 * math.abs(math.sin(pulseT * 10)))
		or state == "free" and 0.35 or (0.25 + 0.2 * math.abs(math.sin(pulseT * 5)))
	L.zone:SetVertexColor(c[1], c[2], c[3], za)
	L.line:SetVertexColor(c[1], c[2], c[3], state == "wait" and 0.6 or 1)
	L.top:SetColorTexture(c[1], c[2], c[3], state == "late" and 0.9 or 0.5)

	-- beat ticks, every half second, scrolling with time
	for i, t in ipairs(L.ticks) do
		local secs = (i - 1) * 0.5 - (now % 0.5)
		local x = HITX + secs * pps
		t:ClearAllPoints()
		t:SetPoint("CENTER", L, "LEFT", x, 0)
		t:SetShown(x > HITX + 2 and x < W)
	end

	-- the notes: your next spells, each placed at the moment to press it (the middle of its
	-- hit zone), the first when you're free, the rest one cast or global cooldown after
	local queue = Display.queue or {}
	local B = DPS.Bars()
	local at = math.max(0, left - q / 2)
	for i, n in ipairs(L.notes) do
		local e = queue[i]
		if e then
			local i0 = State.SpellInfo and State.SpellInfo(e.spell)
			n.tex:SetTexture(i0 and i0.icon or 134400)
			n.key:SetText(DPS.db.showKeys and B and B.KeyForSpell and B:KeyForSpell(e.spell) or "")
			local target = HITX + at * pps
			if i == 1 and left <= 0 then target = HITX end   -- parked on the line, waiting for you
			xs[i] = xs[i] and (xs[i] + (target - xs[i]) * math.min(1, el * 14)) or target
			if math.abs(xs[i] - target) > 120 then xs[i] = target end
			n:ClearAllPoints()
			n:SetPoint("CENTER", L, "LEFT", xs[i], 0)
			local first = i == 1
			n:SetAlpha(first and 1 or 0.75)
			for _, t in ipairs(n.edge) do
				if first and state ~= "wait" then t:SetColorTexture(c[1], c[2], c[3], 1) else t:SetColorTexture(1, 1, 1, first and 0.6 or 0.3) end
			end
			local scale = (first and state == "now") and (1 + 0.08 * math.abs(math.sin(pulseT * 10))) or 1
			n:SetSize(NOTE * scale, NOTE * scale)
			n:Show()
			local hold = Holds(e.spell)
			at = at + hold
		else
			n:Hide()
			xs[i] = nil
		end
	end

	-- how long you've left it idle, by the parked spell
	if state == "late" then
		L.waitT:SetText(string.format("%.1fs", now - freedAt))
		L.waitT:SetTextColor(COL.late[1], COL.late[2], COL.late[3])
	else
		L.waitT:SetText("")
	end

	-- the beat sound, as the first spell reaches the zone
	if (state == "now" or state == "free") and not beatPlayed and now - start > 0.1 then
		beatPlayed = true
		if DPS.db.beatSound and fight then
			PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115, "SFX")
		end
	end

	if gradeT > 0 then
		gradeT = gradeT - el
		L.grade:SetAlpha(math.min(1, gradeT / 0.4))
	else
		L.grade:SetAlpha(0)
	end
	if burstT > 0 then
		burstT = burstT - el
		L.burst:SetAlpha(burstT / 0.3)
		local s = LH * (1.8 - burstT * 2)
		L.burst:SetSize(s, s)
	else
		L.burst:SetAlpha(0)
	end
end

function Rhythm.InFight()
	return UnitAffectingCombat and UnitAffectingCombat("player") and true or false
end

-- placed by the box each time it draws: under the icons, while there's something to press
-- and the lane is on
function Rhythm:Place(f, first, last, show)
	local L = f.lane
	if not L then return 0 end
	show = show and DPS.db.beat ~= false and first and true or false
	L:SetShown(show)
	if not show then return 0 end
	L:ClearAllPoints()
	L:SetPoint("TOPLEFT", first, "BOTTOMLEFT", 0, -GAP)
	return 0
end

-- the space the lane takes under the box, for the reason line below it
function Rhythm:Below(f)
	local L = f.lane
	return (L and L:IsShown()) and (GAP + LH) or 0
end

-- hang the lane on the box when it's made
local create = Display.Create
function Display:Create()
	local f = create(self)
	if f then Attach(f) end
	return f
end
