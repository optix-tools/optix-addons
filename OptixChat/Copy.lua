-- Optix Chat: copying. A window with a chat window's lines as plain text, and a
-- small box with a web link selected, ready for Ctrl+C.
local ADDON, ns = ...
local CH = ns.CH
local K = OptixKit
local C = K.C
local P = {}
CH.Copy = P

-- a chat line as plain text: links keep their words, colours and icons go
function P.Plain(s)
	s = s:gsub("|H.-|h(.-)|h", "%1")
	s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
	s = s:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "?")
	return s
end

local win
local function Build()
	local f = CreateFrame("Frame", "OptixChatCopyFrame", UIParent)
	f:SetSize(640, 440)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("DIALOG")
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	local head = K:SkinWindow(f, { accent = CH.ACCENT, title = "Copy chat", head = 50 })
	K:EscapeClose(f)
	local hint = K:Text(f, "body", 12, C.dim)
	hint:SetPoint("BOTTOMLEFT", 18, 14)
	hint:SetText("Select what you want and press Ctrl+C. Ctrl+A selects everything.")
	local sf = CreateFrame("ScrollFrame", "OptixChatCopyScroll", f, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 18, -62)
	sf:SetPoint("BOTTOMRIGHT", -30, 38)
	K:SlimScroll(sf, CH.ACCENT)
	local well = K:Round(f, "BACKGROUND", "Fill8", C.well[1], C.well[2], C.well[3], 0.7, 1)
	well:SetPoint("TOPLEFT", sf, -8, 6)
	well:SetPoint("BOTTOMRIGHT", sf, 8, -6)
	local eb = CreateFrame("EditBox", nil, sf)
	eb:SetMultiLine(true)
	eb:SetAutoFocus(false)
	eb:SetWidth(580)
	eb:SetFont(K.FONT.body, 13, "")
	eb:SetTextColor(C.body[1], C.body[2], C.body[3])
	eb:SetScript("OnEscapePressed", function() f:Hide() end)
	sf:SetScrollChild(eb)
	sf:HookScript("OnSizeChanged", function(_, w) if w and w > 0 then eb:SetWidth(w) end end)
	f.edit, f.scroll, f.title = eb, sf, head.title
	f:Hide()
	return f
end

function P.Show(frame, label)
	frame = frame or CH.Current()
	if not (frame and frame.GetNumMessages) then return end
	win = win or Build()
	local lines, hidden = {}, 0
	for i = 1, frame:GetNumMessages() do
		local text = frame:GetMessageInfo(i)
		if type(text) == "string" and not CH.Secret(text) then
			lines[#lines + 1] = P.Plain(text)
		elseif text ~= nil then
			hidden = hidden + 1
		end
	end
	if hidden > 0 then lines[#lines + 1] = string.format("(%d line%s the game keeps hidden from addons)", hidden, hidden == 1 and "" or "s") end
	local fname = frame.GetName and frame:GetName()
	local tab = fname and _G[fname .. "Tab"]
	local name = label or (tab and tab.GetText and tab:GetText())
	win.title:SetText(name and name ~= "" and ("Copy chat: " .. name) or "Copy chat")
	win.edit:SetText(table.concat(lines, "\n"))
	win:Show()
	win.edit:SetFocus()
	win.edit:HighlightText()
	C_Timer.After(0, function() win.scroll:SetVerticalScroll(win.scroll:GetVerticalScrollRange()) end)
end

local box
local function BuildURL()
	local f = CreateFrame("Frame", "OptixChatLinkFrame", UIParent)
	f:SetSize(480, 124)
	f:SetPoint("CENTER", 0, 160)
	f:SetFrameStrata("DIALOG")
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	K:SkinWindow(f, { accent = CH.ACCENT, title = "Web link", head = 44 })
	K:EscapeClose(f)
	local eb = K:Input(f, 444, nil)
	eb:SetPoint("TOPLEFT", 18, -54)
	eb:SetScript("OnEscapePressed", function() f:Hide() end)
	eb:SetScript("OnEnterPressed", function() f:Hide() end)
	eb:HookScript("OnTextChanged", function(s, user) if user and f.url then s:SetText(f.url); s:HighlightText() end end)
	eb:HookScript("OnKeyUp", function(_, key)
		if key == "C" and IsControlKeyDown() then C_Timer.After(0.05, function() f:Hide() end) end
	end)
	local hint = K:Text(f, "body", 12, C.dim)
	hint:SetPoint("TOPLEFT", eb, "BOTTOMLEFT", 2, -8)
	hint:SetText("Press Ctrl+C to copy it, then paste it into your browser.")
	f.edit = eb
	f:Hide()
	return f
end

function P.ShowURL(url)
	box = box or BuildURL()
	box.url = url
	box.edit:SetText(url)
	box:Show()
	box.edit:SetFocus()
	box.edit:HighlightText()
end
