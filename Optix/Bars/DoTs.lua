-- Optix Bars: DoT tracking on action buttons
-- Each button holding one of your damage-over-time spells shows how long it
-- has left on your current target, and lights up when the DoT is missing or
-- about to fall off, so you know what to refresh next.
--
-- How it knows (most reliable first):
--  1. Reading your debuff on the target directly. Always works out of combat;
--     in combat it works only if the game leaves that aura readable.
--  2. Its own record of your casts: when you finish casting a DoT on a
--     target, Optix notes when it will run out. This keeps working in combat
--     when the game hides aura details from addons.
local ADDON, root = ...
root.Bars = root.Bars or {}
local ns = root.Bars
local IsSecret, Bool = ns.IsSecret, ns.Bool
local floor, max, min = math.floor, math.max, math.min
local format = string.format
local wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end return t end

-- Default DoTs: name = duration in seconds (used only until Optix has seen
-- the real duration on a target; real durations are learned and saved).
ns.DOT_DEFAULTS = {
	-- Warlock
	["Corruption"] = 18, ["Curse of Agony"] = 24, ["Bane of Agony"] = 24, ["Immolate"] = 15,
	["Siphon Life"] = 30, ["Curse of Doom"] = 60, ["Bane of Doom"] = 60, ["Unstable Affliction"] = 18,
	-- Priest, Druid, Hunter, Warrior, Shaman
	["Shadow Word: Pain"] = 18, ["Devouring Plague"] = 24, ["Moonfire"] = 12, ["Insect Swarm"] = 12,
	["Serpent Sting"] = 15, ["Rend"] = 21, ["Flame Shock"] = 12,
}

ns.dotTimes = {}   -- [targetKey] = { [name] = expiresAt }
ns.dotNow = {}     -- [name] = { remain = seconds or nil, present = bool }

local function SpellName(id) return ns.SpellName(id) end

-- other addons (Optix DPS) can ask Optix to follow more of your debuffs on
-- each mob, such as your curse: Optix.Bars:TrackExtra("Curse of the Elements", 300)
ns.extraTracked = {}
function ns:TrackExtra(name, seconds)
	if type(name) ~= "string" or name == "" then return end
	self.extraTracked[name] = seconds or 30
	if self.dotsReady then self:RefreshDotButtons() end
end

function ns:TrackedDots()
	local g = self.db.global
	local set = {}
	if g.dotTrack then
		for name in pairs(ns.DOT_DEFAULTS) do set[name] = true end
		for name in pairs(ns.extraTracked) do set[name] = true end
		for name in string.gmatch(g.dotExtra or "", "[^,]+") do
			name = name:gsub("^%s+", ""):gsub("%s+$", "")
			if name ~= "" then set[name] = true end
		end
	end
	return set
end

function ns:DotDuration(name)
	local learned = self.db.global.dotLearned
	return (learned and learned[name]) or ns.DOT_DEFAULTS[name] or ns.extraTracked[name] or 15
end

-- Which tracked DoT (if any) a button casts
function ns:DotNameFor(b)
	if not b.hasAction or not b.action then return nil end
	local sid = self:ActionSpellID(b.action)
	local name = sid and SpellName(sid)
	if name and self.dotSet and self.dotSet[name] then return name end
	return nil
end

---------------------------------------------------------------------------
-- Target
---------------------------------------------------------------------------
ns.targetSerial = 0

-- Which mob is which. The GUID is readable out of combat and usually hidden
-- in it. When it's hidden, Optix recognizes a mob by its nameplate: each
-- nameplate stays with the same mob while it's on screen, so switching away
-- and back finds the same record. Failing both, each targeting is its own mob.
-- Records noted under one name are moved when a better one turns up.
ns.plateKey = {}   -- [nameplate unit] = key of the mob on that plate
local keyFor = { serial = -1 }

local function Rekey(from, to)
	if not from or not to or from == to then return end
	local t = ns.dotTimes and ns.dotTimes[from]
	if t then
		local into = ns.dotTimes[to] or {}
		for name, exp in pairs(t) do
			if not into[name] or into[name] < exp then into[name] = exp end
		end
		ns.dotTimes[to], ns.dotTimes[from] = into, nil
	end
	for _, p in ipairs(ns.dotPending or {}) do if p.key == from then p.key = to end end
	if ns.coeOn and ns.coeOn[from] then
		ns.coeOn[to] = math.max(ns.coeOn[to] or 0, ns.coeOn[from]); ns.coeOn[from] = nil
	end
	for u, k in pairs(ns.plateKey) do if k == from then ns.plateKey[u] = to end end
	if ns.OnRekey then pcall(ns.OnRekey, from, to) end
end
ns.Rekey = Rekey

-- the nameplate unit showing your target, if the game says which
local function TargetPlate()
	local units = ns.plateUnits
	if not units or not next(units) then return nil end
	if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
		local ok, tp = pcall(C_NamePlate.GetNamePlateForUnit, "target")
		if ok and tp and not IsSecret(tp) then
			for u, p in pairs(units) do if p == tp then return u end end
		end
	end
	for u in pairs(units) do
		if Bool(UnitIsUnit, u, "target") then return u end
	end
	return nil
end
ns.TargetPlate = TargetPlate

local function TargetKey()
	local serial = ns.targetSerial
	if keyFor.serial ~= serial then keyFor.serial, keyFor.key = serial, nil end
	local plate = TargetPlate()
	local key = Bool(UnitGUID, "target")
	if not key and plate then key = ns.plateKey[plate] end
	if not key then key = keyFor.key end
	if not key then key = "t" .. serial end
	-- anything noted under another name for this same mob moves over
	if keyFor.key and keyFor.key ~= key then Rekey(keyFor.key, key) end
	if plate and ns.plateKey[plate] and ns.plateKey[plate] ~= key then Rekey(ns.plateKey[plate], key) end
	Rekey("t" .. serial, key)
	keyFor.key = key
	if plate then ns.plateKey[plate] = key end
	return key
end

-- key of the mob on any unit (target, focus, or a nameplate)
local function UnitKey(unit)
	if Bool(UnitIsUnit, unit, "target") then return TargetKey() end
	return Bool(UnitGUID, unit) or ns.plateKey[unit]
end
ns.UnitDotKey = UnitKey

local function HostileTarget()
	if not Bool(UnitExists, "target") then return false end
	if Bool(UnitIsDead, "target") then return false end
	local attack = Bool(UnitCanAttack, "player", "target")
	return attack and true or false
end

---------------------------------------------------------------------------
-- Casts: remember when each DoT we put on a target runs out
---------------------------------------------------------------------------
-- Runs just after your click or key press. A /castsequence macro shows a
-- different spell after each cast, so the spell is read now, not when the
-- bars were last set up (the sequence moves on only once the cast succeeds).
function ns:NoteDotPress(b)
	local ok, name = pcall(ns.DotNameFor, ns, b)
	name = (ok and name) or b.dotName
	if name then self.lastDotPress = { name = name, t = GetTime() } end
	-- any spell, for other addons (Optix DPS needs to know a cooldown started)
	local sid = b.action and ns:ActionSpellID(b.action)
	local any = sid and SpellName(sid)
	self.lastPress = any and { name = any, t = GetTime() } or nil
	ns:Trace("press: %s", tostring(name or any))
end

-- Other addons can follow your casts, even when WoW Forever hides the spell:
--   Optix.Bars:OnCast(function(spellName) end)
--   Optix.Bars:OnCastFailed(function(spellName, reason) end)   -- reason "cooldown"
ns.castListeners, ns.failListeners = {}, {}
function ns:OnCast(fn) table.insert(self.castListeners, fn) end
function ns:OnCastFailed(fn) table.insert(self.failListeners, fn) end

local NOT_READY = {}
for _, k in ipairs({ "SPELL_FAILED_NOT_READY", "ERR_SPELL_COOLDOWN", "ERR_ABILITY_COOLDOWN", "ERR_ITEM_COOLDOWN" }) do
	local v = rawget(_G, k)
	if type(v) == "string" then NOT_READY[v] = true end
end
function ns:OnUIError(message)
	if type(message) ~= "string" or IsSecret(message) or not NOT_READY[message] then return end
	local p = self.lastPress
	if not p or GetTime() - p.t > 1 then return end
	ns:Trace("not ready: %s", p.name)
	for _, fn in ipairs(self.failListeners) do pcall(fn, p.name, "cooldown") end
end

-- /optix debug casts: a running log of what Optix sees for your casts
-- Every line is also kept in a short running record (the last 800 lines, saved with Optix's
-- settings when you /reload or log out) so a fight can be looked at afterwards: /optix debug dots
-- shows the switch. It records only in combat, and only what Optix already sees.
local LOG_MAX = 800
function ns:Record(line, always)
	if not always and not (InCombatLockdown() or Bool(UnitAffectingCombat, "player")) and not self.traceUntil then return end
	_G.OptixDevDump = _G.OptixDevDump or {}
	local log = _G.OptixDevDump["dot log"]
	if type(log) ~= "table" then log = {}; _G.OptixDevDump["dot log"] = log end
	log[#log + 1] = format("%.2f %s", GetTime(), line)
	if #log > LOG_MAX then table.remove(log, 1) end
end
function ns:Trace(fmt, ...)
	local ok, line = pcall(format, fmt, ...)
	if not ok then return end
	self:Record(line)
	if not self.traceUntil or GetTime() > self.traceUntil then return end
	print("|cff5cabffOptix|r |cff8a93a6" .. format("%.1f", GetTime() % 1000) .. "|r " .. line)
end

local function Show(v)
	if v == nil then return "nil" end
	if IsSecret(v) then return "|cffff6060secret|r" end
	return tostring(v)
end
ns.TraceValue = Show

-- A finished cast doesn't mean the DoT landed: it can be resisted, miss, or
-- hit an immune target. Each cast waits briefly for proof before its timer
-- starts.
ns.dotPending = {}

local function MyAuraIDs()
	if not (C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs) then return nil end
	local ok, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, "target", "HARMFUL|PLAYER")
	if not ok or type(ids) ~= "table" or IsSecret(ids) then return nil end
	local set = {}
	for _, id in ipairs(ids) do
		if IsSecret(id) then return nil end
		set[id] = true
	end
	return set
end

-- trust the combat log only once readable events have actually arrived
function ns.CombatLogOK()
	if not ns.cleuRegistered or not ns.cleuSeen or GetTime() - ns.cleuSeen > 120 then return false end
	if C_CombatLog and C_CombatLog.IsCombatLogRestricted then
		local ok, r = pcall(C_CombatLog.IsCombatLogRestricted)
		if ok and r == true then return false end
	end
	return true
end

ns.sentSpells = {}
function ns:OnCastSent(castGUID, spellID)
	ns:Trace("sent: spell %s, guid %s", Show(spellID), Show(castGUID))
	if castGUID and not IsSecret(castGUID) and spellID and not IsSecret(spellID) then
		self.sentSpells[castGUID] = spellID
	end
end

function ns:OnPlayerCast(spellID, castGUID)
	local name
	if (not spellID or IsSecret(spellID)) and castGUID and not IsSecret(castGUID) then
		spellID = self.sentSpells[castGUID] or spellID
	end
	if castGUID and not IsSecret(castGUID) then self.sentSpells[castGUID] = nil end
	if spellID and not IsSecret(spellID) then name = SpellName(spellID) end
	if not name then
		-- spell hidden from addons: fall back to the last button pressed
		local p = self.lastDotPress
		if p and GetTime() - p.t < 4 then name = p.name end
		if not name then
			p = self.lastPress
			if p and GetTime() - p.t < 4 then name = p.name end
		end
	end
	self.lastDotPress = nil
	self.lastPress = nil
	if name then for _, fn in ipairs(self.castListeners) do pcall(fn, name) end end
	ns:Trace("cast: spell %s -> %s", Show(spellID), tostring(name))
	if name and HostileTarget() then self:NoteCurse(name) end
	if name and ns.Learn then pcall(ns.Learn.OnCast, ns.Learn, name, spellID) end
	if not name or not self.dotSet or not self.dotSet[name] then return end
	if not HostileTarget() then return end
	local key = TargetKey()
	local times = self.dotTimes[key] or {}
	self.dotTimes[key] = times
	local pend = {
		name = name, key = key, t = GetTime(), exp = GetTime() + self:DotDuration(name),
		ids = MyAuraIDs(), refresh = times[name] ~= nil and times[name] > GetTime(),
	}
	pend.prevExp = times[name]
	table.insert(self.dotPending, pend)
	-- Count it right away, like DoesItDie: WoW Forever rarely lets addons see
	-- a DoT land, so waiting for proof made the forecast lag a cast or two.
	-- It's taken back if proof of a miss shows up (see Reject).
	pend.counted = true
	times[name] = pend.exp
	if ns.Learn then pcall(ns.Learn.OnDotLanded, ns.Learn, pend) end
	self:UpdateDots()
	self:CheckPending()
	-- the miss can arrive a moment before the cast event
	local a = self.lastAvoid
	if a and a.key == key and GetTime() - a.at <= 0.3 and ns.OwnsAvoid(pend, a.action, a.school) then
		self.lastAvoid = nil
		ns.RejectDot(pend)
		return
	end
	C_Timer.After(1.5, function() ns:ExpirePending(pend) end)
end

-- the game reported your cast missed, was resisted, or the mob is immune
-- A cast's own result reaches Optix almost at once, so the first miss on the
-- mob just after (or a moment before) your cast is your spell's. Spells can't
-- be dodged, parried or deflected: those are your pet's swings. A miss in a
-- different, readable school is someone else's (your Imp's resisted Firebolt).
-- WoW Forever often hides the school in combat; then the miss is taken as yours.
local OUTCOME_WINDOW = 0.6
local MELEE_ONLY = { DODGE = true, PARRY = true, DEFLECT = true }
ns.lastAvoid = nil

function ns.OwnsAvoid(p, action, school)
	if MELEE_ONLY[action] then return false end
	if p.landedAt and action ~= "IMMUNE" then return false end   -- its upfront hit landed (Immolate)
	local want = ns.DotSchoolMask and ns.DotSchoolMask(p.name)
	if want and type(school) == "number" and not IsSecret(school) and school ~= want then return false end
	return true
end

function ns:OnCastAvoided(key, school, action)
	local now = GetTime()
	self.lastAvoid = { key = key, school = school, action = action, at = now }
	for i = #self.dotPending, 1, -1 do
		local p = self.dotPending[i]
		if p.key == key and now - p.t <= OUTCOME_WINDOW and ns.OwnsAvoid(p, action, school) then
			ns:Trace("|cffff9030%s taken back|r (%s)", p.name, tostring(action))
			ns.RejectDot(p)
			return true
		end
	end
	ns:Trace("%s on target, not matched to a cast (%d waiting)", tostring(action), #self.dotPending)
end

-- a hit in the DoT's school right after the cast: its upfront part landed
function ns:OnCastHit(key, school)
	if IsSecret(school) or type(school) ~= "number" then return end
	local now = GetTime()
	for _, p in ipairs(self.dotPending) do
		if p.key == key and not p.landedAt and now - p.t <= OUTCOME_WINDOW and ns.DotSchoolMask and ns.DotSchoolMask(p.name) == school then
			p.landedAt = now
		end
	end
end

local function Confirm(p)
	for i, q in ipairs(ns.dotPending) do if q == p then table.remove(ns.dotPending, i) break end end
	if p.counted then return end   -- already counted when it was cast
	local times = ns.dotTimes[p.key] or {}
	ns.dotTimes[p.key] = times
	times[p.name] = p.exp
	if ns.Learn then pcall(ns.Learn.OnDotLanded, ns.Learn, p) end
	ns:UpdateDots()
end

-- it didn't land: take it back (a refresh leaves the old DoT running)
local function Reject(p)
	for i, q in ipairs(ns.dotPending) do if q == p then table.remove(ns.dotPending, i) break end end
	if p.counted then
		local times = ns.dotTimes[p.key]
		-- unless a later cast of the same DoT has replaced it
		if times and not (times[p.name] and times[p.name] > p.exp) then times[p.name] = p.prevExp end
		if ns.Learn then pcall(ns.Learn.Forget, ns.Learn, p) end
	end
	ns:UpdateDots()
end
ns.ConfirmDot, ns.RejectDot = Confirm, Reject

-- Look for proof that pending casts landed
function ns:CheckPending(updateInfo)
	if #self.dotPending == 0 then return end
	local key = TargetKey()
	for _, p in ipairs({ unpack(self.dotPending) }) do
		if p.key == key then
			local proven = false
			-- 1. the debuff is readable and freshly (re)applied
			local state, remain = ns.ReadAura(p.name)
			if state == "yes" and remain and remain > self:DotDuration(p.name) - 1.5 then proven = true end
			-- 2. a new debuff of yours appeared on the target
			if not proven and p.ids and not p.refresh then
				local now = MyAuraIDs()
				if now then
					for id in pairs(now) do if not p.ids[id] then proven = true break end end
				end
			end
			-- 3. one of your debuffs on the target was just refreshed
			if not proven and p.refresh and type(updateInfo) == "table" and not IsSecret(updateInfo) then
				local upd = updateInfo.updatedAuraInstanceIDs
				local mine = MyAuraIDs()
				if type(upd) == "table" and not IsSecret(upd) and mine then
					for _, id in ipairs(upd) do
						if not IsSecret(id) and mine[id] then proven = true break end
					end
				end
			end
			if proven then Confirm(p) end
		end
	end
end

-- No proof arrived in time
function ns:ExpirePending(p)
	local still = false
	for _, q in ipairs(self.dotPending) do if q == p then still = true break end end
	if not still then return end
	-- Take it back only when Optix could see your debuffs both before and
	-- after the cast and no new one appeared. If the game hid them at any
	-- point, there's no proof either way, so it stays counted.
	local couldTell = ns.CombatLogOK() or (p.ids ~= nil and not p.refresh and MyAuraIDs() ~= nil)
	if couldTell then Reject(p) else Confirm(p) end
end

-- Combat log, when the game allows addons to read it: exact answers
function ns:OnCombatLog()
	if not (C_CombatLog and C_CombatLog.GetCurrentEventInfo) then return end
	local ok, _, sub, _, srcGUID, _, _, _, dstGUID, _, _, _, _, spellName = pcall(C_CombatLog.GetCurrentEventInfo)
	if not ok or IsSecret(sub) or IsSecret(srcGUID) or IsSecret(spellName) then return end
	self.cleuSeen = GetTime()
	local me = Bool(UnitGUID, "player")
	if not me or srcGUID ~= me or not (self.dotSet and self.dotSet[spellName]) then return end
	if sub == "SPELL_AURA_APPLIED" or sub == "SPELL_AURA_REFRESH" then
		for _, p in ipairs({ unpack(self.dotPending) }) do
			if p.name == spellName then Confirm(p) break end
		end
	elseif sub == "SPELL_MISSED" then
		for _, p in ipairs({ unpack(self.dotPending) }) do
			if p.name == spellName then Reject(p) break end
		end
	elseif sub == "SPELL_AURA_REMOVED" and not IsSecret(dstGUID) then
		-- dispelled, or the mob died
		local times = self.dotTimes[dstGUID]
		if times then times[spellName] = nil; self:UpdateDots() end
	end
end

---------------------------------------------------------------------------
-- Reading the debuff directly when the game allows it
---------------------------------------------------------------------------
-- returns: "yes" + remaining seconds, "no", or "unknown"
local function ReadAura(name)
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return "unknown" end
	local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "target", name, "HARMFUL|PLAYER")
	if not ok then return "unknown" end
	if aura then
		local exp, dur = aura.expirationTime, aura.duration
		if type(exp) == "number" and not IsSecret(exp) and exp > 0 then
			if type(dur) == "number" and not IsSecret(dur) and dur > 0 then
				local learned = ns.db.global.dotLearned
				learned[name] = floor(dur + 0.5)
			end
			return "yes", max(0, exp - GetTime())
		end
		return "yes", nil
	end
	-- nothing returned: in combat that can mean "hidden", not "absent"
	if InCombatLockdown() or Bool(UnitAffectingCombat, "player") then return "unknown" end
	return "no"
end

ns.ReadAura = ReadAura

-- the debuff shows up a moment after the cast finishes: until then, "not on
-- the target" doesn't cancel a cast that was just counted (the opener)
function ns.JustCast(key, name)
	for _, p in ipairs(ns.dotPending) do
		if p.key == key and p.name == name and GetTime() - p.t < 1.5 then return true end
	end
	return false
end

function ns:UpdateDots()
	local now = ns.dotNow
	wipe(now)
	if not self.dotSet or not next(self.dotSet) or not HostileTarget() then
		self:ForEachAction(function(b) ns:ShowDot(b) end)
		return
	end
	local key = TargetKey()
	local times = self.dotTimes[key] or {}
	for name in pairs(self.dotOnBars or {}) do
		local state, remain = ReadAura(name)
		if state == "yes" then
			if remain then times[name] = GetTime() + remain end
			now[name] = { present = true, remain = remain or (times[name] and max(0, times[name] - GetTime())) }
		elseif state == "no" and not ns.JustCast(key, name) then
			times[name] = nil
			now[name] = { present = false }
		else
			local exp = times[name]
			if exp and exp > GetTime() then
				now[name] = { present = true, remain = exp - GetTime(), estimated = true }
			else
				now[name] = { present = false }
			end
		end
	end
	self.dotTimes[key] = times
	-- note each change in what the bars show (not every tick)
	ns.dotShown = ns.dotShown or {}
	for name, st in pairs(now) do
		local sig = st.present and (st.estimated and "on (from cast)" or "on (game)") or "missing"
		local prev = ns.dotShown[name]
		if not prev or prev.sig ~= sig or prev.key ~= key then
			ns.dotShown[name] = { sig = sig, key = key }
			ns:Trace("bars: %s %s%s, target %s", name, sig, st.remain and format(" %.1fs", st.remain) or "", tostring(key))
		end
	end
	self:ForEachAction(function(b) ns:ShowDot(b) end)
end

---------------------------------------------------------------------------
-- Button visuals: a colored glow and a countdown
---------------------------------------------------------------------------
local function Ring(parent, inner, outer, alpha)
	local t = {}
	for j = 1, 4 do t[j] = parent:CreateTexture(nil, "BACKGROUND") end
	local w = outer - inner
	t[1]:SetPoint("BOTTOMLEFT", parent, "TOPLEFT", -outer, inner); t[1]:SetPoint("BOTTOMRIGHT", parent, "TOPRIGHT", outer, inner); t[1]:SetHeight(w)
	t[2]:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", -outer, -inner); t[2]:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", outer, -inner); t[2]:SetHeight(w)
	t[3]:SetPoint("TOPRIGHT", parent, "TOPLEFT", -inner, inner); t[3]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", -inner, -inner); t[3]:SetWidth(w)
	t[4]:SetPoint("TOPLEFT", parent, "TOPRIGHT", inner, inner); t[4]:SetPoint("BOTTOMLEFT", parent, "BOTTOMRIGHT", inner, -inner); t[4]:SetWidth(w)
	t.alpha = alpha
	return t
end

function ns:DotWidgets(b)
	if rawget(b, "DotGlow") then return b.DotGlow end
	local g = CreateFrame("Frame", nil, b)
	g:SetPoint("TOPLEFT", -2, 2)
	g:SetPoint("BOTTOMRIGHT", 2, -2)
	g:SetFrameLevel(b:GetFrameLevel() + 12)
	g.edge = self:CreateBorder(g, "OVERLAY", 7)
	g.edge[1]:SetHeight(2); g.edge[2]:SetHeight(2); g.edge[3]:SetWidth(2); g.edge[4]:SetWidth(2)
	g.halo = { Ring(g, 0, 3, 0.45), Ring(g, 3, 7, 0.18) }
	local ag = g:CreateAnimationGroup()
	ag:SetLooping("BOUNCE")
	local a = ag:CreateAnimation("Alpha")
	a:SetFromAlpha(1); a:SetToAlpha(0.35); a:SetDuration(0.45); a:SetSmoothing("IN_OUT")
	g.pulse = ag
	g:Hide()
	b.DotGlow = g
	-- countdown, centered low on the icon
	local tf = CreateFrame("Frame", nil, b)
	tf:SetAllPoints()
	tf:SetFrameLevel(b:GetFrameLevel() + 13)
	b.DotTime = self:NewText(tf, 13, "CENTER")
	b.DotTime:SetPoint("CENTER", 0, 0)
	b.DotTimeFrame = tf
	self:ColorDotGlow(g)
	return g
end

function ns:ColorDotGlow(g)
	local c = self.db.global.dotColor
	self:ColorBorder(g.edge, c.r, c.g, c.b, 1)
	for _, ring in ipairs(g.halo) do
		for j = 1, 4 do ring[j]:SetColorTexture(c.r, c.g, c.b, ring.alpha) end
	end
end

function ns:ShowDot(b)
	local name = b.dotName
	local glow = rawget(b, "DotGlow")
	if not name then
		if glow then glow:Hide(); glow.pulse:Stop(); b.DotTime:SetText("") end
		return
	end
	glow = self:DotWidgets(b)
	local g = self.db.global
	local s = ns.dotNow[name]
	local light, text, urgent = false, "", false
	if s then
		if not s.present then
			light = true
		elseif s.remain then
			if s.remain <= (g.dotWarn or 3) then light, urgent = true, true end
			if g.dotTimer then
				local r = s.remain
				text = r >= 60 and format("%dm", floor(r / 60 + 0.5)) or format("%d", floor(r + 0.5))
			end
		end
	end
	if light and g.dotGlow then
		if not glow:IsShown() then glow:Show() end
		if urgent then
			if not glow.pulse:IsPlaying() then glow.pulse:Play() end
		else
			glow.pulse:Stop(); glow:SetAlpha(1)
		end
	else
		glow.pulse:Stop(); glow:Hide()
	end
	b.DotTime:SetText(text)
	if urgent then b.DotTime:SetTextColor(1, 0.45, 0.3) else b.DotTime:SetTextColor(1, 1, 1) end
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
function ns:RefreshDotButtons()
	self.dotSet = self:TrackedDots()
	local onBars = {}
	self:ForEachAction(function(b)
		b.dotName = ns:DotNameFor(b)
		if b.dotName then onBars[b.dotName] = true end
		-- every button, not just DoT ones: a /castsequence macro may show a
		-- non-DoT spell right now and a DoT on the next press
		if not rawget(b, "dotHooked") then
			b.dotHooked = true
			-- PostClick, never PreClick: addon code running before a secure
			-- button's action would taint it and block the cast
			b:HookScript("PostClick", function(s) ns:NoteDotPress(s) end)
		end
		local glow = rawget(b, "DotGlow")
		if glow then ns:ColorDotGlow(glow) end
	end)
	self.dotOnBars = onBars
	self:UpdateDots()
end

function ns:InitDots()
	if self.dotsReady then return end
	self.dotsReady = true
	local E = CreateFrame("Frame")
	for _, ev in ipairs({ "PLAYER_TARGET_CHANGED", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_SENT", "UI_ERROR_MESSAGE", "UNIT_AURA", "PLAYER_REGEN_ENABLED",
		"PLAYER_REGEN_DISABLED", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
		"PLAYER_ENTERING_WORLD", "UNIT_FLAGS" }) do
		pcall(E.RegisterEvent, E, ev)
	end
	-- Note: Optix does not register for the combat log. On WoW Forever that
	-- event is reserved for Blizzard's UI, and registering it triggers the
	-- "blocked from an action only available to the Blizzard UI" warning.
	E:SetScript("OnEvent", function(_, event, unit, arg2, spellID, ...)
		if event == "PLAYER_TARGET_CHANGED" then
			ns.targetSerial = ns.targetSerial + 1
			ns:UpdateDots()
		elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
			if unit == "player" then ns:OnPlayerCast(spellID, arg2) end
		elseif event == "UI_ERROR_MESSAGE" then
			ns:OnUIError(arg2)
		elseif event == "UNIT_SPELLCAST_SENT" then
			-- unit, target name, castGUID, spellID
			if unit == "player" then ns:OnCastSent(spellID, select(1, ...)) end
		elseif event == "UNIT_AURA" then
			if unit == "target" then
				ns:CheckPending(arg2)
				ns:UpdateDots()
			end
		elseif event == "UNIT_FLAGS" then
			if unit == "target" then ns:UpdateDots() end
		elseif event == "PLAYER_REGEN_ENABLED" then
			-- forget targets from finished fights
			local keep = {}
			local key = TargetKey()
			if ns.dotTimes[key] then keep[key] = ns.dotTimes[key] end
			ns.dotTimes = keep
			ns:UpdateDots()
		elseif event == "PLAYER_REGEN_DISABLED" then
			ns:UpdateDots()
		else
			C_Timer.After(0.2, function() ns:RefreshDotButtons() end)
		end
	end)
	-- countdowns tick
	C_Timer.NewTicker(0.25, function()
		if ns.dotOnBars and next(ns.dotOnBars) then ns:UpdateDots() end
	end)
	self:RefreshDotButtons()
end

-- /optix debug dots: what Optix knows about each DoT on your bars
function ns:DebugDots()
	local P = ns.Print
	self:RefreshDotButtons()
	P(("DoT tracking: target %s, in combat %s"):format(HostileTarget() and "hostile" or "none/friendly/dead",
		tostring(InCombatLockdown() and true or false)))
	local ids = MyAuraIDs()
	P(("Resist detection: combat log %s, your debuff list on target %s"):format(
		ns.CombatLogOK() and "readable" or "not readable", ids and "readable" or "not readable"))
	local any = false
	for name in pairs(self.dotOnBars or {}) do
		any = true
		local state, remain = ReadAura(name)
		local s = ns.dotNow[name]
		P(("  %s: game says %s%s; Optix shows %s"):format(name, state,
			remain and format(" (%.1fs)", remain) or "",
			s and (s.present and (s.remain and format("%.1fs left%s", s.remain, s.estimated and " (from your cast)" or "") or "on target") or "missing") or "-"))
	end
	if not any then P("  No tracked DoTs on your action bars.") end
end

---------------------------------------------------------------------------
-- DoT damage forecast ("does it die?")
-- How much damage your DoTs still have to do on a unit. The unit frames draw
-- it as a striped section at the end of the health bar.
---------------------------------------------------------------------------
-- spell school (for your spell damage bonus) and how much of that bonus the
-- whole DoT gets; estimates from Classic data
local SCHOOL = {
	["Corruption"] = 6, ["Curse of Agony"] = 6, ["Bane of Agony"] = 6, ["Siphon Life"] = 6,
	["Curse of Doom"] = 6, ["Bane of Doom"] = 6, ["Unstable Affliction"] = 6, ["Immolate"] = 3,
	["Shadow Word: Pain"] = 6, ["Devouring Plague"] = 6, ["Moonfire"] = 7, ["Insect Swarm"] = 4,
	["Flame Shock"] = 3,
}
local COEF = {
	["Corruption"] = 0.936, ["Curse of Agony"] = 1.2, ["Bane of Agony"] = 1.2, ["Siphon Life"] = 1.0,
	["Curse of Doom"] = 2.0, ["Bane of Doom"] = 2.0, ["Unstable Affliction"] = 1.2, ["Immolate"] = 0.65,
	["Shadow Word: Pain"] = 1.1, ["Devouring Plague"] = 0.8, ["Moonfire"] = 0.52, ["Insect Swarm"] = 0.76,
	["Flame Shock"] = 0.52,
}

local function SpellIDByName(name)
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, name)
		if ok and type(info) == "table" and info.spellID and not IsSecret(info.spellID) then return info.spellID end
	end
	if GetSpellInfo then
		local ok, _, _, _, _, _, _, id = pcall(GetSpellInfo, name)
		if ok and id and not IsSecret(id) then return id end
	end
end

local function Description(id)
	local fn = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
	if not fn then return nil end
	local ok, d = pcall(fn, id)
	if ok and type(d) == "string" and not IsSecret(d) and d ~= "" then return d end
end

-- total periodic damage and duration from a spell's description
function ns.ParseDotText(d)
	if not d then return nil end
	d = d:gsub(",", "")
	-- "causing 222 Shadow damage over 18 sec." / "an additional 220 Fire damage over 15 sec."
	local amt, dur = d:match("(%d+)%s+[%a%s]-damage over ([%d%.]+) sec")
	if amt then return tonumber(amt), tonumber(dur) end
	-- "causing 30 Shadow damage every 3 sec for 30 sec"
	local per, every, total = d:match("(%d+)%s+[%a%s]-damage every ([%d%.]+) sec.-for ([%d%.]+) sec")
	if per then return tonumber(per) * floor(tonumber(total) / tonumber(every) + 0.5), tonumber(total) end
	-- "Transfers 15 health every 3 sec from the target to the caster for 30 sec."
	per, every, total = d:match("(%d+)%s+health every ([%d%.]+) sec.-for ([%d%.]+) sec")
	if per then return tonumber(per) * floor(tonumber(total) / tonumber(every) + 0.5), tonumber(total) end
	-- WoW Forever: "Transfers 41 health from the target to the caster every 3 sec. Lasts 30 sec."
	per, every, total = d:match("(%d+)%s+health.-every ([%d%.]+) sec.-[Ll]asts ([%d%.]+) sec")
	if per then return tonumber(per) * floor(tonumber(total) / tonumber(every) + 0.5), tonumber(total) end
	-- "... 60 Shadow damage every 3 sec. Lasts 18 sec."
	per, every, total = d:match("(%d+)%s+[%a%s]-damage every ([%d%.]+) sec.-[Ll]asts ([%d%.]+) sec")
	if per then return tonumber(per) * floor(tonumber(total) / tonumber(every) + 0.5), tonumber(total) end
	-- WoW Forever: "causing 1742 Shadow damage after 1 min" (Bane of Doom)
	local big, after, unit = d:match("(%d+)%s+[%a%s]-damage after ([%d%.]+) (%a+)")
	if big then return tonumber(big), tonumber(after) * (unit:find("^min") and 60 or 1) end
	-- "after 60 sec, causing 3200 Shadow damage" (Classic Curse of Doom)
	local after
	after, big = d:match("[Aa]fter ([%d%.]+) sec.-(%d+)%s+[%a%s]-damage")
	if after then return tonumber(big), tonumber(after) end
end

-- your spell damage is hidden in combat on WoW Forever: use the last value seen
local bonusSeen = {}
local function SpellBonus(school)
	if not (school and GetSpellBonusDamage) then return 0 end
	local ok, v = pcall(GetSpellBonusDamage, school)
	if ok and type(v) == "number" and not IsSecret(v) then
		bonusSeen[school] = v
		return v
	end
	return bonusSeen[school] or 0
end

-- Some clients already add your spell damage to the tooltip number. Spot it:
-- if the number moves when your spell damage changes, don't add it again.
local seen = {}
ns.tooltipHasBonus = false

function ns:DotTotal(name)
	local id = SpellIDByName(name)
	if not id then return nil end
	local amt, dur = ns.ParseDotText(Description(id))
	if not amt then return nil end
	local school = SCHOOL[name]
	local bonus = SpellBonus(school)
	local s = seen[id]
	if s and s.bonus ~= bonus and s.amt ~= amt then ns.tooltipHasBonus = true end
	seen[id] = { bonus = bonus, amt = amt }
	local total = amt
	if not ns.tooltipHasBonus and school then total = total + bonus * (COEF[name] or min(1, (dur or 15) / 15)) end
	return total, dur or self:DotDuration(name)
end

-- share of a DoT's damage still to come with `remain` seconds left
local function Share(name, remain, dur)
	if not dur or dur <= 0 then return 0 end
	if name:find("Agony") then
		-- Agony ramps up: first third at half damage, last third at 1.5x
		local ticks = 12
		local k = math.min(ticks, math.max(0, math.ceil(remain / (dur / ticks) - 0.01)))
		local sum = 0
		for i = ticks - k + 1, ticks do sum = sum + (i <= 4 and 0.5 or i <= 8 and 1 or 1.5) end
		return sum / ticks
	end
	return math.min(1, math.max(0, remain / dur))
end

-- seconds between ticks, used with the real tick damage the game reports
local INTERVAL = {
	["Corruption"] = 3, ["Curse of Agony"] = 2, ["Bane of Agony"] = 2, ["Siphon Life"] = 3,
	["Immolate"] = 3, ["Unstable Affliction"] = 3, ["Shadow Word: Pain"] = 3, ["Devouring Plague"] = 3,
	["Moonfire"] = 3, ["Insect Swarm"] = 2, ["Flame Shock"] = 3,
}

-- The debuff itself carries its real damage per tick (with your spell
-- damage and talents) when the game lets addons read it. Remember the last
-- value seen for each DoT, so the forecast stays right in combat too.
local function LearnTick(name, aura)
	if not INTERVAL[name] then return end
	local pts = aura.points
	if type(pts) ~= "table" or IsSecret(pts) then return end
	for _, v in ipairs(pts) do
		if type(v) == "number" and not IsSecret(v) and v > 0 then
			local g = ns.db.global
			g.dotTick = g.dotTick or {}
			g.dotTick[name] = v
			return
		end
	end
end

local function ReadAuraOn(unit, name)
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return "unknown" end
	local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, name, "HARMFUL|PLAYER")
	if not ok then return "unknown" end
	if aura and not IsSecret(aura) then pcall(LearnTick, name, aura) end
	if aura then
		local exp = aura.expirationTime
		if type(exp) == "number" and not IsSecret(exp) and exp > 0 then return "yes", max(0, exp - GetTime()) end
		return "unknown"
	end
	if InCombatLockdown() or Bool(UnitAffectingCombat, "player") then return "unknown" end
	return "no"
end

-- seconds left on each of your DoTs on a unit (from its debuffs when
-- readable, otherwise from Optix's record of your casts)
function ns:DotRemains(unit)
	if not self.dotSet or not next(self.dotSet) then return nil end
	local key = UnitKey(unit)
	local times = key and self.dotTimes[key]
	local out
	for name in pairs(self.dotSet) do
		if SpellIDByName(name) then
			local state, remain = ReadAuraOn(unit, name)
			if state ~= "yes" then
				local exp = times and times[name]
				remain = (state == "unknown" and exp and exp > GetTime()) and (exp - GetTime()) or nil
			end
			if remain and remain > 0 then
				out = out or {}
				out[name] = remain
			end
		end
	end
	return out, key
end

-- damage one DoT still has to do: from its real tick damage when known,
-- otherwise estimated from its tooltip
function ns:DotStillToCome(name, remain)
	local tick = self.db.global.dotTick and self.db.global.dotTick[name]
	local every = INTERVAL[name]
	if tick and every then
		local dur = self:DotDuration(name)
		if name:find("Agony") and dur then
			-- the reported tick is the average; Agony ramps up over its duration
			return tick * (dur / every) * Share(name, remain, dur), "tick", tick
		end
		return tick * math.max(0, math.ceil(remain / every - 0.05)), "tick", tick
	end
	-- learned from your real damage (Optix > Learning)
	local L = ns.Learn
	local scale, fights = L and L:Scale(name)
	if scale then
		local raw, rdur = self:DotRaw(name)
		if raw then
			local total = raw * scale
			return total * Share(name, remain, rdur), "learned", total, fights
		end
	end
	local total, dur = self:DotTotal(name)
	if total then return total * Share(name, remain, dur), "tooltip", total end
	return nil, "unknown"
end

-- a DoT's periodic damage straight from its tooltip (no spell damage added),
-- plus any upfront hit (Immolate)
function ns:DotRaw(name)
	local id = SpellIDByName(name)
	local d = id and Description(id)
	local amt, dur = ns.ParseDotText(d)
	if not amt then return nil end
	return amt, dur or self:DotDuration(name), ns.ParseDirect(d), id
end

-- the upfront hit in a tooltip: "for 134 Fire damage and then", "causing 20 to 30 Shadow damage"
function ns.ParseDirect(d)
	if not d then return nil end
	d = d:gsub(",", "")
	local a, b = d:match("(%d+) to (%d+)%s+[%a%s]-damage")
	if a then return (tonumber(a) + tonumber(b)) / 2 end
	local x = d:match("for (%d+)%s+[%a%s]-damage and then")
	if x then return tonumber(x) end
end

-- shared with Learn.lua
ns.DotSchool, ns.DotInterval, ns.DotShare = SCHOOL, INTERVAL, Share
ns.SpellIDByName, ns.SpellDescription, ns.DotTargetKey = SpellIDByName, Description, TargetKey

-- Curse of the Elements raises the magic damage the mob takes ("increases
-- Magic damage taken by 8%" on WoW Forever). Your other curses replace it.
local COE = "Curse of the Elements"
local OTHER_CURSES = { ["Curse of Weakness"] = true, ["Curse of Recklessness"] = true, ["Curse of Tongues"] = true, ["Curse of Exhaustion"] = true }
ns.coeOn = {}

local function CoeBonus()
	local id = SpellIDByName(COE)
	local d = id and Description(id)
	local pct = d and d:match("[Mm]agic damage taken by (%d+)%%")
	return pct and tonumber(pct) / 100 or 0.04
end

function ns:NoteCurse(name)
	local key = TargetKey()
	if not key then return end
	if name == COE then self.coeOn[key] = GetTime() + 300
	elseif OTHER_CURSES[name] then self.coeOn[key] = nil end
end

function ns:CoeUp(unit, key)
	if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
		local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, COE, "HARMFUL")
		if ok and aura and not IsSecret(aura) then
			local exp = aura.expirationTime
			if key and type(exp) == "number" and not IsSecret(exp) then self.coeOn[key] = exp end
			return true
		end
	end
	local exp = key and self.coeOn[key]
	return exp and exp > GetTime() or false
end

local MAGIC = { [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true }

-- total damage your DoTs on this unit still have to do
function ns:DotDamage(unit)
	local rem, key = self:DotRemains(unit)
	if not rem then return 0 end
	local amp = self:CoeUp(unit, key) and (1 + CoeBonus()) or 1
	local sum = 0
	for name, remain in pairs(rem) do
		local d = self:DotStillToCome(name, remain)
		if d then
			if MAGIC[SCHOOL[name] or 6] then d = d * amp end
			sum = sum + d
		end
	end
	return floor(sum + 0.5), rem, amp
end

-- /optix debug forecast: how the DoT forecast on your target is worked out
function ns:DebugForecast()
	local P = function(...) print("|cff5cabffOptix|r", ...) end
	if not Bool(UnitExists, "target") then P("forecast: no target.") return end
	local sum, rem = self:DotDamage("target")
	if not rem then P("forecast: none of your tracked DoTs are on your target.") return end
	P(format("forecast: spell damage bonus %d shadow / %d fire%s", SpellBonus(6), SpellBonus(3),
		ns.tooltipHasBonus and " (already in tooltips, not added again)" or ""))
	for name, remain in pairs(rem) do
		local d, src, v = self:DotStillToCome(name, remain)
		if src == "learned" then
			P(format("  %s: %.1fs left, full DoT %d (learned from your real damage), still to come %d", name, remain, floor(v + 0.5), floor(d + 0.5)))
		elseif src == "tick" then
			P(format("  %s: %.1fs left, %d per tick (read from the debuff), still to come %d", name, remain, floor(v + 0.5), floor(d + 0.5)))
		elseif src == "tooltip" then
			P(format("  %s: %.1fs left, full DoT %d (estimated from its tooltip), still to come %d", name, remain, floor(v + 0.5), floor(d + 0.5)))
		else
			local id = SpellIDByName(name)
			P(format("  %s: %.1fs left, damage unknown. Tooltip: %s", name, remain, tostring(id and Description(id))))
		end
	end
	local _, _, amp = self:DotDamage("target")
	if amp and amp > 1 then P(format("  Curse of the Elements: +%d%% (included below)", floor((amp - 1) * 100 + 0.5))) end
	local cur, mx = UnitHealth("target"), UnitHealthMax("target")
	if type(cur) == "number" and not IsSecret(cur) then
		P(format("  total %d vs target health %d / %d: %s", sum, cur, mx, sum >= cur and "dies" or "survives"))
	else
		P(format("  total %d (target health hidden right now)", sum))
	end
end
