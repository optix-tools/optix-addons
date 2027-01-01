-- Optix Marketplace: crafting services. Pick things you can make from your professions (Optix
-- Marketplace learns your recipes each time you open a profession window), and offer each one
-- made with your materials, with the buyer's materials, or both, at its own price. Buyers see the
-- item, hover it for what it takes, and book either way; a booking with the buyer's materials
-- lists exactly what to bring.
local ADDON, ns = ...
local K = OptixKit
local C = K.C
local CR = {}
ns.Crafts = CR

local MAX = 12          -- crafts on offer at once

---------------------------------------------------------------------------
-- learning your recipes from the profession window
-- db.recipes[itemID] = { name, prof, reagents = { { id, count, name }, ... } }
---------------------------------------------------------------------------
local function ItemID(link) return link and tonumber(link:match("item:(%d+)")) end

local function LearnClassic()
	if not (GetNumTradeSkills and GetTradeSkillInfo) then return 0 end
	local prof = GetTradeSkillLine and GetTradeSkillLine() or "?"
	local n = 0
	for i = 1, GetNumTradeSkills() do
		local name, kind = GetTradeSkillInfo(i)
		if name and kind ~= "header" and kind ~= "subheader" then
			local id = ItemID(GetTradeSkillItemLink and GetTradeSkillItemLink(i))
			if id then
				local reagents = {}
				for r = 1, (GetTradeSkillNumReagents and GetTradeSkillNumReagents(i) or 0) do
					local rname, _, count = GetTradeSkillReagentInfo(i, r)
					local rid = ItemID(GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(i, r))
					reagents[#reagents + 1] = { id = rid, count = count or 1, name = rname }
				end
				-- the pattern itself, as a link ("enchant:<spell>" shows what it takes)
				local rl = GetTradeSkillRecipeLink and GetTradeSkillRecipeLink(i)
				local spell = rl and tonumber(rl:match("enchant:(%d+)"))
				ns.db.recipes[id] = { name = name, prof = prof, reagents = reagents, spell = spell }
				n = n + 1
			end
		end
	end
	return n
end

local function LearnModern()
	local T = C_TradeSkillUI
	if not (T and T.GetAllRecipeIDs and T.GetRecipeSchematic) then return 0 end
	local ok, ids = pcall(T.GetAllRecipeIDs)
	if not ok or type(ids) ~= "table" then return 0 end
	local prof = "?"
	if T.GetBaseProfessionInfo then
		local okp, pi = pcall(T.GetBaseProfessionInfo)
		if okp and pi and pi.professionName then prof = pi.professionName end
	end
	local n = 0
	for _, rid in ipairs(ids) do
		local okI, info = pcall(T.GetRecipeInfo, rid)
		if okI and info and info.learned then
			local okS, sch = pcall(T.GetRecipeSchematic, rid, false)
			local out = okS and sch and sch.outputItemID
			if out then
				local reagents = {}
				for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
					local r = slot.reagents and slot.reagents[1]
					if r and r.itemID and (slot.required == nil or slot.required) then
						reagents[#reagents + 1] = { id = r.itemID, count = slot.quantityRequired or 1 }
					end
				end
				ns.db.recipes[out] = { name = info.name, prof = prof, reagents = reagents, spell = rid }
				n = n + 1
			end
		end
	end
	return n
end

function CR:Learn()
	if not ns.db then return end
	local n = LearnModern()
	if n == 0 then n = LearnClassic() end
	if n > 0 and ns.Shop then ns.Shop:Redraw() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_UPDATE" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function()
	if CR.pending then return end
	CR.pending = true
	C_Timer.After(0.5, function() CR.pending = nil; pcall(CR.Learn, CR) end)
end)

---------------------------------------------------------------------------
-- names, links and reagent text
---------------------------------------------------------------------------
function CR:ItemName(id)
	local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local name, link, q = nil, nil, nil
	if f then
		local ok, a, b, c = pcall(f, id)
		if ok then name, link, q = a, b, c end
	end
	local r = ns.db and ns.db.recipes[id]
	return name or (r and r.name) or ("item " .. id), link, q
end
function CR:Colored(id)
	local name, _, q = self:ItemName(id)
	local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c and c.hex then return c.hex .. name .. "|r" end
	return name
end
-- "3 Runecloth, 1 Rugged Leather"
function CR:ReagentText(list)
	local out = {}
	for _, r in ipairs(list or {}) do
		local name = r.name or (r.id and self:ItemName(r.id)) or "?"
		out[#out + 1] = (r.count or 1) .. " " .. name
	end
	return table.concat(out, ", ")
end

---------------------------------------------------------------------------
-- codes: K:<itemID>:m (made with the seller's materials) or K:<itemID>:y (the buyer's)
---------------------------------------------------------------------------
function CR:Info(code)
	local id, who = code:match("^K:(%d+):(%a)$")
	id = tonumber(id)
	if not id then return nil end
	local name = self:ItemName(id)
	return { name = name .. (who == "y" and " (your materials)" or ""), tab = "craft", unit = "each", trade = true,
		craft = id, yours = who == "y" }
end

-- your offer for a code, if it's on
function CR:Offered(code)
	local id, who = code:match("^K:(%d+):(%a)$")
	id = tonumber(id)
	for _, c in ipairs(ns.db.shop.crafts or {}) do
		if c.id == id then
			local price = who == "y" and c.yours or c.mine
			if price and price > 0 then return { price = price, pay = c.pay or "trade", on = true } end
		end
	end
end

---------------------------------------------------------------------------
-- talking: crafts go out in their own messages after a shop's announcement
--   CR|v|part|id=mine.yours.pay;...      (prices in copper, 0 = not offered that way)
--   RQ for reagents: RG|id  ->  RR|id|rid:count,rid:count
---------------------------------------------------------------------------
function CR:Announce()
	local list = ns.db.shop.crafts or {}
	local parts = {}
	for _, c in ipairs(list) do
		if (c.mine or 0) > 0 or (c.yours or 0) > 0 then
			local rec = ns.db.recipes[c.id]
			parts[#parts + 1] = c.id .. "=" .. (c.mine or 0) .. "." .. (c.yours or 0) .. "." .. (ns.Catalog.PAY_CODE[c.pay or "trade"] or 2)
				.. "." .. (rec and rec.spell or 0)
		end
	end
	if #parts == 0 then ns.Comm.Broadcast("CR", 1, 0, "") return end
	-- about 7 crafts fit in one message
	local chunk, part = {}, 0
	for i, p in ipairs(parts) do
		chunk[#chunk + 1] = p
		if #chunk == 7 or i == #parts then
			part = part + 1
			ns.Comm.Broadcast("CR", 1, part, table.concat(chunk, ";"))
			chunk = {}
		end
	end
end

function CR:Heard(sender, f)
	local l = ns.Comm.listings[sender]
	if not l then return end
	local part = tonumber(f[3]) or 1
	if part <= 1 then l.crafts = {} end
	l.crafts = l.crafts or {}
	for p in (f[4] or ""):gmatch("[^;]+") do
		local id, mine, yours, pay, spell = p:match("^(%d+)=(%d+)%.(%d+)%.(%d)%.?(%d*)$")
		if id then
			spell = tonumber(spell)
			l.crafts[#l.crafts + 1] = { id = tonumber(id), mine = tonumber(mine), yours = tonumber(yours), pay = ns.Catalog.PAY_FROM[pay] or "trade",
				spell = (spell and spell > 0) and spell or nil }
		end
	end
end

-- what a craft takes: ours from the recipe, anyone else's asked for once and remembered
CR.reagents = {}
function CR:Reagents(seller, id)
	local r = ns.db.recipes[id]
	if r then return r.reagents end
	local key = id
	if CR.reagents[key] then return CR.reagents[key] end
	if seller and not CR.asked then
		CR.asked = true
		C_Timer.After(1, function() CR.asked = nil end)
		ns.Comm.Whisper(seller, "RG", id)
	end
end
function CR:AskedFor(sender, id)
	id = tonumber(id)
	local r = id and ns.db.recipes[id]
	if not r then return end
	local t = {}
	for _, x in ipairs(r.reagents) do if x.id then t[#t + 1] = x.id .. ":" .. (x.count or 1) end end
	ns.Comm.Whisper(sender, "RR", id, table.concat(t, ","))
end
function CR:Answered(id, list)
	id = tonumber(id)
	if not id then return end
	local out = {}
	for rid, n in (list or ""):gmatch("(%d+):(%d+)") do out[#out + 1] = { id = tonumber(rid), count = tonumber(n) } end
	CR.reagents[id] = out
	if ns.Board then ns.Board:Dirty() end
end

-- the pattern as a link: its tooltip shows the recipe and everything it takes
function CR:PatternLink(c)
	local spell = c.spell or (ns.db.recipes[c.id] and ns.db.recipes[c.id].spell)
	if not spell then return nil end
	return "|cffffd000|Henchant:" .. spell .. "|h[" .. (self:ItemName(c.id)) .. " pattern]|h|r", "enchant:" .. spell
end
function CR:PatternTip(owner, seller, c)
	local link, ref = self:PatternLink(c)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if ref and pcall(GameTooltip.SetHyperlink, GameTooltip, ref) then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Shift-click to link the pattern in chat.", C.dim[1], C.dim[2], C.dim[3])
		GameTooltip:Show()
	else
		self:Tip(owner, seller, c)
	end
end
function CR:LinkInChat(c)
	local link = self:PatternLink(c)
	if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
end

-- the board's tooltip for a craft
function CR:Tip(owner, seller, c)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	local _, link = self:ItemName(c.id)
	if link then pcall(GameTooltip.SetHyperlink, GameTooltip, link) else GameTooltip:SetText(self:ItemName(c.id), 1, 1, 1) end
	GameTooltip:AddLine(" ")
	if (c.mine or 0) > 0 then GameTooltip:AddDoubleLine("My mats", ns.Money(c.mine), 1, 1, 1, 1, 1, 1) end
	if (c.yours or 0) > 0 then GameTooltip:AddDoubleLine("Your mats", ns.Money(c.yours), 1, 1, 1, 1, 1, 1) end
	local rg = self:Reagents(seller, c.id)
	if rg and #rg > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Your mats means bringing", C.muted[1], C.muted[2], C.muted[3])
		for _, r in ipairs(rg) do
			local have = r.id and ((C_Item and C_Item.GetItemCount and C_Item.GetItemCount(r.id)) or (GetItemCount and GetItemCount(r.id))) or 0
			local name = r.name or (r.id and self:ItemName(r.id)) or "?"
			GameTooltip:AddDoubleLine((r.count or 1) .. " × " .. name, have > 0 and ("you have " .. have) or "",
				1, 1, 1, have >= (r.count or 1) and 0.56 or 0.7, have >= (r.count or 1) and 0.82 or 0.7, have >= (r.count or 1) and 0.56 or 0.7)
		end
	elseif rg == nil then
		GameTooltip:AddLine("Asking the crafter what it takes...", C.dim[1], C.dim[2], C.dim[3])
	end
	GameTooltip:Show()
end

---------------------------------------------------------------------------
-- the seller's crafting page: add crafts from your recipes, price each both ways
---------------------------------------------------------------------------
local page, rows, picker
local function Track(e)
	e:HookScript("OnEditFocusGained", function(s) s.optixFocus = true end)
	e:HookScript("OnEditFocusLost", function(s) s.optixFocus = nil end)
	return e
end
local function Price(parent, ph, get, set)
	local e = Track(K:Input(parent, 84, ph))
	e:SetHeight(24)
	local function save() set(ns.ParseMoney(e:GetText()) or 0); ns.Comm:Announce() end
	e:SetScript("OnEnterPressed", function(s) save(); s:ClearFocus() end)
	e:HookScript("OnEditFocusLost", save)
	function e.Fill() if e.optixFocus then return end local v = get(); e:SetText((v and v > 0) and ns.MoneyPlain(v) or "") end
	return e
end

local function Row(i)
	rows = rows or {}
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, page.list)
	r:SetHeight(32)
	r.bg = K:Round(r, "BACKGROUND", "Fill8", 1, 1, 1, 0.03)
	r.bg:SetAllPoints()
	r.name = K:Text(r, "med", 12, C.text)
	r.name:SetPoint("LEFT", 10, 0)
	r.name:SetWidth(190)
	r.name:SetWordWrap(false)
	r.mine = Price(r, "price", function() return r.c.mine end, function(v) r.c.mine = v end)
	r.mine:SetPoint("LEFT", 206, 0)
	r.yours = Price(r, "price", function() return r.c.yours end, function(v) r.c.yours = v end)
	r.yours:SetPoint("LEFT", r.mine, "RIGHT", 8, 0)
	r.pay = K:Chip(r, "Pay in trade", nil, ns.ACCENT, 96, 24)
	r.pay:SetPoint("LEFT", r.yours, "RIGHT", 8, 0)
	r.pay:SetScript("OnClick", function()
		local order = { trade = "first", first = "after", after = "trade" }
		r.c.pay = order[r.c.pay or "trade"] or "trade"
		r.pay.text:SetText(ns.Catalog.PAY_LABEL[r.c.pay]); ns.Comm:Announce()
	end)
	r.pay:SetScript("OnLeave", function() r.pay:SetOn(false) end)
	r.del = K:Button(r, "×", nil, 28)
	r.del:SetHeight(24)
	r.del:SetPoint("RIGHT", -4, 0)
	r.name:EnableMouse(true)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(s)
		GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
		local _, ref = CR:PatternLink(s.c)
		local _, link = CR:ItemName(s.c.id)
		if not (ref and pcall(GameTooltip.SetHyperlink, GameTooltip, ref)) and link then pcall(GameTooltip.SetHyperlink, GameTooltip, link) end
		local rec = ns.db.recipes[s.c.id]
		if rec then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Takes " .. CR:ReagentText(rec.reagents), C.muted[1], C.muted[2], C.muted[3], true)
		end
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	rows[i] = r
	return r
end

-- pick a recipe: type part of its name
local function Picker()
	if picker then return picker end
	local f = CreateFrame("Frame", nil, page)
	f:SetPoint("TOPLEFT", page.add, "BOTTOMLEFT", 0, -6)
	f:SetSize(420, 250)
	f:SetFrameLevel(page:GetFrameLevel() + 30)
	K:SkinPanel(f, { accent = ns.ACCENT, radius = 12, glow = false })
	f:EnableMouse(true)
	f.search = Track(K:Input(f, 396, "Type part of an item's name"))
	f.search:SetHeight(26)
	f.search:SetPoint("TOP", 0, -10)
	f.rows = {}
	for i = 1, 8 do
		local b = CreateFrame("Button", nil, f)
		b:SetSize(396, 24)
		b:SetPoint("TOP", 0, -42 - (i - 1) * 25)
		b.bg = K:Round(b, "BACKGROUND", "Fill8", 1, 1, 1, 0)
		b.bg:SetAllPoints()
		b.text = K:Text(b, "med", 12, C.text)
		b.text:SetPoint("LEFT", 8, 0)
		b.prof = K:Text(b, "body", 11, C.dim)
		b.prof:SetPoint("RIGHT", -8, 0)
		b:SetScript("OnEnter", function(s) s.bg:SetVertexColor(1, 1, 1, 0.08) end)
		b:SetScript("OnLeave", function(s) s.bg:SetVertexColor(1, 1, 1, 0) end)
		b:SetScript("OnClick", function(s)
			local list = ns.db.shop.crafts
			for _, c in ipairs(list) do if c.id == s.id then f:Hide() return end end
			if #list >= MAX then ns.Print("You can offer up to " .. MAX .. " crafts at once.") f:Hide() return end
			list[#list + 1] = { id = s.id, mine = 0, yours = 0, pay = "trade" }
			f:Hide()
			ns.Shop:Redraw()
		end)
		f.rows[i] = b
	end
	f.none = K:Text(f, "body", 12, C.dim)
	f.none:SetPoint("TOP", 0, -50)
	f.none:SetWidth(380)
	function f.Fill()
		local q = (f.search:GetText() or ""):lower()
		local found = {}
		for id, r in pairs(ns.db.recipes) do
			local name = (r.name or ""):lower()
			if q == "" or name:find(q, 1, true) then found[#found + 1] = { id = id, r = r } end
		end
		table.sort(found, function(a, b) return (a.r.name or "") < (b.r.name or "") end)
		for i, b in ipairs(f.rows) do
			local e = found[i]
			if e then
				b.id = e.id
				b.text:SetText(CR:Colored(e.id))
				b.prof:SetText(e.r.prof or "")
				b:Show()
			else
				b:Hide()
			end
		end
		local any = next(ns.db.recipes) ~= nil
		f.none:SetShown(#found == 0)
		f:SetHeight(#found == 0 and 96 or 48 + math.min(#found, 8) * 25)
		f.none:SetText(any and "Nothing matches." or "Open your profession window once so Optix Marketplace can learn your recipes.")
	end
	f.search:HookScript("OnTextChanged", f.Fill)
	f.search:SetScript("OnEscapePressed", function() f:Hide() end)
	f:Hide()
	picker = f
	return f
end

function CR:Draw(p)
	if not page then
		page = p
		p.add = K:Button(p, "Add a craft", function()
			local f = Picker()
			if f:IsShown() then f:Hide() return end
			f.search:SetText("")
			f:Show()
			f.Fill()
			f.search:SetFocus()
		end, 130, true)
		p.add:SetPoint("TOPLEFT", 0, 0)
		p.help = K:Text(p, "body", 11, C.muted)
		p.help:SetPoint("LEFT", p.add, "RIGHT", 12, 0)
		p.help:SetPoint("RIGHT", 0, 0)
		p.help:SetJustifyH("LEFT")
		p.help:SetText("Leave a price empty to not offer it that way. Buyers see your pattern, so they know what Your mats means.")
		p.h1 = K:Text(p, "semi", 10, C.dim); p.h1:SetPoint("TOPLEFT", 10, -48); p.h1:SetText("CRAFT")
		p.h2 = K:Text(p, "semi", 10, C.dim); p.h2:SetPoint("TOPLEFT", 206, -48); p.h2:SetText("MY MATS")
		p.h3 = K:Text(p, "semi", 10, C.dim); p.h3:SetPoint("TOPLEFT", 298, -48); p.h3:SetText("YOUR MATS")
		p.h4 = K:Text(p, "semi", 10, C.dim); p.h4:SetPoint("TOPLEFT", 390, -48); p.h4:SetText("PAYMENT")
		p.list = CreateFrame("Frame", nil, p)
		p.list:SetPoint("TOPLEFT", 0, -66)
		p.list:SetPoint("TOPRIGHT", 0, -66)
		p.list:SetHeight(10)
		p.empty = K:Text(p, "body", 12, C.dim)
		p.empty:SetPoint("TOPLEFT", 10, -72)
		p.empty:SetWidth(520)
		p.empty:SetJustifyH("LEFT")
	end
	local list = ns.db.shop.crafts
	for i, c in ipairs(list) do
		local r = Row(i)
		r.c = c
		r.name:SetText(CR:Colored(c.id))
		r.mine.Fill(); r.yours.Fill()
		r.pay.text:SetText(ns.Catalog.PAY_LABEL[c.pay or "trade"]); r.pay:SetOn(false)
		r.del:SetScript("OnClick", function() table.remove(list, i); ns.Shop:Redraw(); ns.Comm:Announce() end)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -(i - 1) * 35)
		r:SetPoint("TOPRIGHT", 0, -(i - 1) * 35)
		r:Show()
	end
	for i = #list + 1, #(rows or {}) do rows[i]:Hide() end
	p.empty:SetShown(#list == 0)
	for _, h in ipairs({ p.h1, p.h2, p.h3, p.h4 }) do h:SetShown(#list > 0) end
	p.empty:SetText(next(ns.db.recipes) and "No crafts on offer yet. Add one from your recipes."
		or "Open your profession windows once (and each time you learn new recipes) so Optix Marketplace can list what you can make.")
end
