-- Optix Map: your notes, and the right-click menu.
-- Right-click the map (without dragging) for a menu: point the arrow at that spot
-- (Optix Questline's arrow, or a marked spot without it), add a note there, or
-- zoom out. Notes are colored dots with their title, kept for every character;
-- point at one to read it, click it for the arrow, right-click to edit or delete.
local _, ns = ...
local G = ns.Geo
local view = ns.view
local K = OptixKit
local C = K.C
local N = {}
ns.Notes = N

local ACCENT = { 0.498, 0.839, 0.690 }
local COLORS = {
	gold = { 0.95, 0.75, 0.30 }, blue = { 0.36, 0.67, 1.00 }, green = { 0.45, 0.88, 0.55 },
	red = { 1.00, 0.45, 0.40 }, purple = { 0.73, 0.61, 1.00 },
}
local ORDER = { "gold", "blue", "green", "red", "purple" }

function N.List()
	ns.db.notes = ns.db.notes or {}
	return ns.db.notes
end

local function MapName(map)
	local info = map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
	return info and info.name or "?"
end
local function Where(map, x, y) return string.format("%s %.1f, %.1f", MapName(map), x * 100, y * 100) end

-- the arrow at a spot (Optix Questline's), or a marked spot without it
function N.Waypoint(map, x, y, title)
	local ar = rawget(_G, "OptixArrow")
	if ar and ar.Set then ar.Set(map, x, y, title or Where(map, x, y), "map") return end
	if OptixMap and OptixMap.Mark then OptixMap.Mark(map, x, y, title or Where(map, x, y), false) end
end

---------------------------------------------------------------------------
-- The note editor
---------------------------------------------------------------------------
local ed
local function Editor()
	if ed then return ed end
	ed = CreateFrame("Frame", "OptixMapNoteEditor", UIParent)
	ed:SetSize(380, 232)
	ed:SetPoint("CENTER", 0, 80)
	ed:SetFrameStrata("DIALOG")
	ed:SetToplevel(true)
	ed:SetMovable(true)
	ed:EnableMouse(true)
	ed:SetClampedToScreen(true)
	local head = K:SkinWindow(ed, { accent = ACCENT, title = "Map note", head = 44 })
	ed.head = head
	K:EscapeClose(ed)
	ed.where = K:Text(ed, "body", 11, C.dim)
	ed.where:SetPoint("TOPLEFT", 18, -54)
	ed.title = K:Input(ed, 344, "Title")
	ed.title:SetPoint("TOPLEFT", 18, -72)
	ed.text = K:Input(ed, 344, "Note (optional)")
	ed.text:SetPoint("TOPLEFT", ed.title, "BOTTOMLEFT", 0, -8)
	ed.title:SetScript("OnTabPressed", function() ed.text:SetFocus() end)
	ed.text:SetScript("OnTabPressed", function() ed.title:SetFocus() end)
	ed.title:SetScript("OnEnterPressed", function() N.Save() end)
	ed.text:SetScript("OnEnterPressed", function() N.Save() end)
	ed.title:SetScript("OnEscapePressed", function() ed:Hide() end)
	ed.text:SetScript("OnEscapePressed", function() ed:Hide() end)
	-- color dots
	local lab = K:Text(ed, "body", 12, C.muted)
	lab:SetPoint("TOPLEFT", ed.text, "BOTTOMLEFT", 2, -16)
	lab:SetText("Color")
	ed.dots = {}
	for i, key in ipairs(ORDER) do
		local b = CreateFrame("Button", nil, ed)
		b:SetSize(20, 20)
		b:SetPoint("LEFT", lab, "RIGHT", 12 + (i - 1) * 26, 0)
		local c = COLORS[key]
		b.dot = K:Icon(b, "Circle.tga", 14, c)
		b.dot:SetPoint("CENTER")
		b.ring = K:Icon(b, "Ring.tga", 20, C.text)
		b.ring:SetPoint("CENTER")
		b.key = key
		b:SetScript("OnClick", function() ed.color = key; N.PaintDots() end)
		ed.dots[i] = b
	end
	ed.save = K:Button(ed, "Save", function() N.Save() end, 96, true)
	ed.save:SetPoint("BOTTOMRIGHT", -18, 16)
	ed.cancel = K:Button(ed, "Cancel", function() ed:Hide() end, 90)
	ed.cancel:SetPoint("RIGHT", ed.save, "LEFT", -8, 0)
	ed.delete = K:Button(ed, "Delete", function()
		if ed.note then N.Delete(ed.note) end
		ed:Hide()
	end, 90)
	ed.delete:SetPoint("BOTTOMLEFT", 18, 16)
	ed:Hide()
	return ed
end

function N.PaintDots()
	for _, b in ipairs(ed.dots) do b.ring:SetShown(b.key == ed.color) end
end

-- open the editor for a note, or for a new one at a spot
function N.Edit(note, map, x, y)
	local e = Editor()
	e.note = note
	e.map, e.x, e.y = note and note.map or map, note and note.x or x, note and note.y or y
	e.color = note and note.color or "gold"
	e.head.title:SetText(note and "Edit note" or "New note")
	e.where:SetText(Where(e.map, e.x, e.y))
	e.title:SetText(note and note.title or "")
	e.text:SetText(note and note.text or "")
	e.delete:SetShown(note ~= nil)
	N.PaintDots()
	e:Show()
	e.title:SetFocus()
	e.title:HighlightText()
end

function N.Save()
	local e = ed
	if not e then return end
	local title = (e.title:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local text = (e.text:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if title == "" then title = text ~= "" and text:sub(1, 40) or "Note" end
	local note = e.note
	if not note then
		note = { map = e.map, x = e.x, y = e.y }
		table.insert(N.List(), note)
	end
	note.title, note.text, note.color = title, text ~= "" and text or nil, e.color
	e:Hide()
	if ns.Pins then ns.Pins.Refresh() end
end

function N.Delete(note)
	local list = N.List()
	for i = #list, 1, -1 do if list[i] == note then table.remove(list, i) end end
	if ns.Pins then ns.Pins.Refresh() end
end

---------------------------------------------------------------------------
-- Notes on the map
---------------------------------------------------------------------------
local function NoteTip(pin)
	local nt = pin.data and pin.data.note
	if not nt then return end
	local c = COLORS[nt.color] or COLORS.gold
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:SetText(nt.title or "Note", c[1], c[2], c[3])
	if nt.text then GameTooltip:AddLine(nt.text, 1, 1, 1, true) end
	GameTooltip:AddLine(Where(nt.map, nt.x, nt.y), 0.6, 0.65, 0.75)
	GameTooltip:AddLine("Click: point the arrow here.  Right-click: edit or delete.", 0.6, 0.65, 0.75, true)
	GameTooltip:Show()
end

local anchor = CreateFrame("Frame", nil, UIParent)
anchor:SetSize(1, 1)
local function AtCursor()
	local x, y = GetCursorPosition()
	local s = UIParent:GetEffectiveScale()
	anchor:ClearAllPoints()
	anchor:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
	return anchor
end

local function NoteMenu(nt)
	K:OpenPopup(AtCursor(), {
		{ value = "arrow", text = "Point the arrow here" },
		{ value = "edit", text = "Edit" },
		{ value = "delete", text = "|cffff7a6eDelete|r" },
	}, nil, function(v)
		if v == "arrow" then N.Waypoint(nt.map, nt.x, nt.y, nt.title)
		elseif v == "edit" then N.Edit(nt)
		elseif v == "delete" then N.Delete(nt) end
	end)
end

ns.Pins.AddLayer({ key = "notes", label = "Your notes",
	Enabled = function() return ns.db.show.notes ~= false and not view.dungeon end,
	Collect = function(add, box)
		for _, nt in ipairs(N.List()) do
			local n, w = ns.Pins.MapPoint(box, nt.map, nt.x, nt.y)
			if n then
				local c = COLORS[nt.color] or COLORS.gold
				add(n, w, K.media .. "Circle.tga", 14, c[1], c[2], c[3], NoteTip, {
					note = nt, label = nt.title,
					click = function() N.Waypoint(nt.map, nt.x, nt.y, nt.title) end,
					rclick = function() NoteMenu(nt) end,
				})
			end
		end
	end })

---------------------------------------------------------------------------
-- Right-clicking the map
---------------------------------------------------------------------------
function N.MapMenu(zoomOut)
	local map, x, y
	if ns.CursorSpot then map, x, y = ns.CursorSpot() end
	local items = {}
	if map and x and y then
		local arrow = rawget(_G, "OptixArrow") and "Point the arrow here" or "Mark this spot"
		items[#items + 1] = { value = "way", text = string.format("%s  |cff7f93b4%.1f, %.1f|r", arrow, x * 100, y * 100) }
		items[#items + 1] = { value = "note", text = "Add a note here..." }
	end
	if ns.db.mark then items[#items + 1] = { value = "unmark", text = "Clear the marked spot" } end
	items[#items + 1] = { value = "out", text = "Zoom out" }
	K:OpenPopup(AtCursor(), items, nil, function(v)
		if v == "way" then N.Waypoint(map, x, y)
		elseif v == "note" then N.Edit(nil, map, x, y)
		elseif v == "unmark" then if ns.Pins.Unmark then ns.Pins.Unmark() end
		elseif v == "out" then zoomOut() end
	end)
end
