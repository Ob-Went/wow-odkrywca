--[[
  Groundtruth - interfejs: okno (Statystyki / Ustawienia), przycisk przy minimapie,
  wpis w menu addonow (Addon Compartment) i w Esc > Opcje > Addony.
]]
local _, ns = ...
local T = ns.T

local win
local texts = {}        -- napisy do odswiezenia po zmianie jezyka: { obj, key }
local checks = {}       -- checkboxy ustawien
local refreshers = {}   -- inne elementy do odswiezenia

local function Label(obj, key)
	texts[#texts + 1] = { obj = obj, key = key }
	obj:SetText(T(key))
	return obj
end

local function Backdrop(f)
	f:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
		tile = true, tileSize = 32, edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
end

------------------------------------------------------------------------
-- Zakladka: Statystyki
------------------------------------------------------------------------

local stats = {}           -- elementy zakladki
local expanded = {}        -- rozwiniete surowce
local rowPool = {}
local ROW_H, SUB_H = 22, 17
local COL_X = { nodes = -150, gathers = -82, loot = -14 }  -- od prawej krawedzi

local function Colorize(gtype, text)
	local c = (ns.TYPES[gtype] or ns.TYPES.treasure).color
	return string.format("|cff%02x%02x%02x%s|r", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255), text)
end

local function GetRow(i)
	local row = rowPool[i]
	if row then return row end
	row = CreateFrame("Button", nil, stats.child)
	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)
	row.Nodes = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.Gathers = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.Loot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	for _, k in ipairs({ "Nodes", "Gathers", "Loot" }) do row[k]:SetJustifyH("RIGHT") row[k]:SetWidth(60) end
	row.Highlight = row:CreateTexture(nil, "HIGHLIGHT")
	row.Highlight:SetAllPoints()
	row.Highlight:SetColorTexture(1, 1, 1, 0.07)
	row:SetScript("OnClick", function(self)
		if self.key then
			expanded[self.key] = not expanded[self.key]
			ns.RefreshStats()
		end
	end)
	rowPool[i] = row
	return row
end

local function SetCols(row, a, b, c, font)
	row.Nodes:SetFontObject(font)
	row.Gathers:SetFontObject(font)
	row.Loot:SetFontObject(font)
	row.Nodes:ClearAllPoints()
	row.Nodes:SetPoint("RIGHT", row, "RIGHT", COL_X.nodes, 0)
	row.Gathers:ClearAllPoints()
	row.Gathers:SetPoint("RIGHT", row, "RIGHT", COL_X.gathers, 0)
	row.Loot:ClearAllPoints()
	row.Loot:SetPoint("RIGHT", row, "RIGHT", COL_X.loot, 0)
	row.Nodes:SetText(a or "")
	row.Gathers:SetText(b or "")
	row.Loot:SetText(c or "")
end

function ns.RefreshStats()
	if not win or not stats.child then return end
	local list, t = ns.ComputeStats()
	stats.sum1:SetText(T("sum_line1", t.nodes, t.gathers, t.loot))
	stats.sum2:SetText(T("sum_line2", t.herb, t.ore, t.treasure, t.maps))
	stats.empty:SetShown(#list == 0)
	stats.empty:SetText(T("stats_empty"))

	-- linie: naglowek typu, surowiec, (strefy po rozwinieciu)
	local lines = {}
	local kinds, nodesByType = {}, {}
	for _, r in ipairs(list) do
		kinds[r.type] = (kinds[r.type] or 0) + 1
		nodesByType[r.type] = (nodesByType[r.type] or 0) + r.nodes
	end
	local lastType
	for _, r in ipairs(list) do
		if r.type ~= lastType then
			lines[#lines + 1] = { kind = "type", type = r.type }
			lastType = r.type
		end
		lines[#lines + 1] = { kind = "res", r = r }
		local key = r.type .. ":" .. r.name
		if expanded[key] then
			local zones = {}
			for zone, z in pairs(r.zones) do zones[#zones + 1] = { zone = zone, z = z } end
			table.sort(zones, function(a, b) return a.z.gathers > b.z.gathers end)
			for _, zz in ipairs(zones) do lines[#lines + 1] = { kind = "zone", zone = zz.zone, z = zz.z } end
		end
	end

	local width = stats.scroll:GetWidth()
	if not width or width < 100 then width = 430 end -- przy pierwszym otwarciu okno moze nie miec jeszcze rozmiaru
	stats.child:SetWidth(width)
	local y = 0
	for i, line in ipairs(lines) do
		local row = GetRow(i)
		row:ClearAllPoints()
		row.key = nil
		if line.kind == "type" then
			row:SetHeight(ROW_H)
			row.Icon:Hide()
			row.Name:ClearAllPoints()
			row.Name:SetPoint("LEFT", row, "LEFT", 2, -2)
			row.Name:SetPoint("RIGHT", row, "RIGHT", -2, -2)
			row.Name:SetFontObject("GameFontNormal")
			row.Name:SetText(Colorize(line.type, T("type_header", T(line.type), kinds[line.type], nodesByType[line.type])))
			SetCols(row, "", "", "", "GameFontHighlight")
			row:EnableMouse(false)
		elseif line.kind == "res" then
			local r = line.r
			row:SetHeight(ROW_H)
			row.Icon:Show()
			row.Icon:SetTexture(r.icon or (ns.TYPES[r.type] or ns.TYPES.treasure).icon)
			row.Icon:SetSize(ROW_H - 4, ROW_H - 4)
			row.Icon:ClearAllPoints()
			row.Icon:SetPoint("LEFT", row, "LEFT", 6, 0)
			row.Name:ClearAllPoints()
			row.Name:SetPoint("LEFT", row.Icon, "RIGHT", 6, 0)
			row.Name:SetPoint("RIGHT", row, "RIGHT", COL_X.nodes - 64, 0)
			row.Name:SetFontObject("GameFontHighlight")
			local key = r.type .. ":" .. r.name
			row.Name:SetText((expanded[key] and "- " or "+ ") .. r.name)
			SetCols(row, r.nodes, r.gathers, r.loot, "GameFontHighlight")
			row.key = key
			row:EnableMouse(true)
		else
			local z = line.z
			row:SetHeight(SUB_H)
			row.Icon:Hide()
			row.Name:ClearAllPoints()
			row.Name:SetPoint("LEFT", row, "LEFT", 34, 0)
			row.Name:SetPoint("RIGHT", row, "RIGHT", COL_X.nodes - 64, 0)
			row.Name:SetFontObject("GameFontHighlightSmall")
			row.Name:SetText("|cffb0b0b0" .. line.zone .. "|r")
			SetCols(row, z.nodes, z.gathers, z.loot, "GameFontHighlightSmall")
			row:EnableMouse(false)
		end
		row:SetPoint("TOPLEFT", stats.child, "TOPLEFT", 0, -y)
		row:SetPoint("RIGHT", stats.child, "RIGHT", 0, 0)
		row:Show()
		y = y + row:GetHeight()
	end
	for i = #lines + 1, #rowPool do rowPool[i]:Hide() end
	stats.child:SetHeight(math.max(y, 1))
end

local function BuildStats(panel)
	stats.sum1 = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	stats.sum1:SetPoint("TOPLEFT", 4, 0)
	stats.sum1:SetPoint("RIGHT", panel, "RIGHT", -4, 0)
	stats.sum1:SetJustifyH("LEFT")
	stats.sum2 = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	stats.sum2:SetPoint("TOPLEFT", stats.sum1, "BOTTOMLEFT", 0, -4)
	stats.sum2:SetJustifyH("LEFT")

	local header = CreateFrame("Frame", nil, panel)
	header:SetPoint("TOPLEFT", 0, -40)
	header:SetPoint("RIGHT", panel, "RIGHT", -26, 0)
	header:SetHeight(18)
	local function Head(key, x, justify)
		local fs = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		if justify == "LEFT" then
			fs:SetPoint("LEFT", header, "LEFT", x, 0)
		else
			fs:SetPoint("RIGHT", header, "RIGHT", x, 0)
			fs:SetWidth(70)
			fs:SetJustifyH("RIGHT")
		end
		Label(fs, key)
	end
	Head("col_name", 6, "LEFT")
	Head("col_nodes", COL_X.nodes)
	Head("col_gathers", COL_X.gathers)
	Head("col_loot", COL_X.loot)
	local line = header:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.35)
	line:SetHeight(1)
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")

	local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, -62)
	scroll:SetPoint("BOTTOMRIGHT", -26, 22)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(400, 10)
	scroll:SetScrollChild(child)
	stats.scroll, stats.child = scroll, child

	stats.empty = panel:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	stats.empty:SetPoint("CENTER", 0, 10)

	local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("BOTTOMLEFT", 4, 2)
	Label(hint, "stats_hint")
end

------------------------------------------------------------------------
-- Zakladka: Ustawienia
------------------------------------------------------------------------

local function Check(parent, x, y, key, get, set)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(26, 26)
	cb:SetPoint("TOPLEFT", x, y)
	-- szablon ma wlasny napis (rozne nazwy w roznych wersjach gry) - czyscimy go
	for _, k in ipairs({ "text", "Text" }) do
		if type(cb[k]) == "table" and cb[k].SetText then cb[k]:SetText("") end
	end
	local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("LEFT", cb, "RIGHT", 2, 1)
	Label(fs, key)
	cb:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		ns.RefreshMap()
		ns.OnDataChanged()
	end)
	cb.Get = get
	checks[#checks + 1] = cb
	return cb
end

local function Button(parent, key, w)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w or 180, 22)
	if key then Label(b, key) end
	return b
end

-- przycisk "niebezpieczny": pierwszy klik uzbraja, drugi wykonuje
local function DangerButton(parent, key, action)
	local b = Button(parent, key, 200)
	b:SetScript("OnClick", function(self)
		if self.armed then
			self.armed = false
			self:SetText(T(key))
			action()
		else
			self.armed = true
			self:SetText(T("confirm"))
			C_Timer.After(4, function()
				if self.armed then self.armed = false self:SetText(T(key)) end
			end)
		end
	end)
	return b
end

-- miniatura pinezki do podgladu stylu (te same warstwy co szablon na mapie)
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local function CreatePreview(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(18, 18)
	f.Shadow = f:CreateTexture(nil, "BACKGROUND")
	f.Shadow:SetTexture(MASK)
	f.Shadow:SetPoint("TOPLEFT", -1, 1)
	f.Shadow:SetPoint("BOTTOMRIGHT", 1, -1)
	f.Shadow:SetVertexColor(0, 0, 0, 0.75)
	f.Ring = f:CreateTexture(nil, "BORDER")
	f.Ring:SetTexture(MASK)
	f.Ring:SetAllPoints()
	f.Icon = f:CreateTexture(nil, "ARTWORK")
	local mask = f.CreateMaskTexture and f:CreateMaskTexture()
	if type(mask) == "table" then
		f.IconMask = mask
		f.IconMask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		f.IconMask:SetAllPoints(f.Icon)
		f.Icon:AddMaskTexture(f.IconMask)
		f.masked = true
	end
	return f
end

local function BuildSettings(panel)
	local s = function() return ns.db.settings end
	local y, step = 0, -28
	Check(panel, 0, y, "set_pins", function() return not s().hidden end, function(v) s().hidden = not v end)
	y = y + step
	for _, t in ipairs(ns.TYPE_ORDER) do
		Check(panel, 22, y, "set_" .. t, function() return s().show[t] ~= false end, function(v) s().show[t] = v end)
		y = y + step
	end
	Check(panel, 0, y, "set_mine", function() return s().onlyMine end, function(v) s().onlyMine = v end)
	y = y + step
	Check(panel, 0, y, "set_announce", function() return s().announce end, function(v) s().announce = v end)
	y = y + step
	Check(panel, 0, y, "set_minimap", function() return s().minimap end, function(v)
		s().minimap = v
		ns.UpdateMinimapButton()
	end)
	y = y + step
	Check(panel, 0, y, "set_accents", function() return s().accents end, function(v)
		s().accents = v
		ns.UpdateTexts()
	end)
	y = y + step
	Check(panel, 0, y, "set_debug", function() return s().debug end, function(v) s().debug = v end)

	-- prawa kolumna
	local RX = 236
	local lang = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	lang:SetPoint("TOPLEFT", RX, -4)
	Label(lang, "set_lang")
	local pl = Button(panel, nil, 90)
	pl:SetText("Polski")
	pl:SetPoint("TOPLEFT", RX, -24)
	local en = Button(panel, nil, 90)
	en:SetText("English")
	en:SetPoint("LEFT", pl, "RIGHT", 6, 0)
	local function SetLang(l)
		ns.db.settings.lang = l
		ns.UpdateTexts()
		ns.RefreshMap()
	end
	pl:SetScript("OnClick", function() SetLang("pl") end)
	en:SetScript("OnClick", function() SetLang("en") end)
	refreshers[#refreshers + 1] = function()
		local l = ns.db.settings.lang
		pl:SetEnabled(l ~= "pl")
		en:SetEnabled(l ~= "en")
	end

	local size = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	size:SetPoint("TOPLEFT", RX, -66)
	local minus = Button(panel, nil, 30)
	minus:SetText("-")
	minus:SetPoint("TOPLEFT", RX, -86)
	local plus = Button(panel, nil, 30)
	plus:SetText("+")
	plus:SetPoint("LEFT", minus, "RIGHT", 6, 0)
	local function Resize(d)
		local v = math.max(8, math.min(40, ns.db.settings.size + d))
		ns.db.settings.size = v
		size:SetText(T("set_size", v))
		ns.RefreshMap()
	end
	minus:SetScript("OnClick", function() Resize(-2) end)
	plus:SetScript("OnClick", function() Resize(2) end)
	refreshers[#refreshers + 1] = function() size:SetText(T("set_size", ns.db.settings.size)) end

	-- wyglad ikon: styl dla kazdego typu + podglad
	local icons = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	icons:SetPoint("TOPLEFT", RX, -200)
	Label(icons, "set_icons")
	local iy = -222
	for _, t in ipairs(ns.TYPE_ORDER) do
		local prev = CreatePreview(panel)
		prev:SetPoint("CENTER", panel, "TOPLEFT", RX + 10, iy - 11)
		local name = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		name:SetPoint("LEFT", panel, "TOPLEFT", RX + 26, iy - 11)
		Label(name, "set_" .. t)
		local b = Button(panel, nil, 118)
		b:SetPoint("TOPLEFT", RX + 104, iy)
		b:SetScript("OnClick", function()
			local st = ns.db.settings.style
			local cur, nextStyle = ns.PinStyle(t), ns.PIN_STYLES[1]
			for i, v in ipairs(ns.PIN_STYLES) do
				if v == cur then nextStyle = ns.PIN_STYLES[i % #ns.PIN_STYLES + 1] end
			end
			st[t] = nextStyle
			ns.RefreshMap()
			ns.RefreshSettings()
		end)
		refreshers[#refreshers + 1] = function()
			local style = ns.PinStyle(t)
			b:SetText(T("style_" .. style))
			local def = ns.TYPES[t]
			ns.StylePin(prev, style, def.icon, def.color, 18, def.symbol)
		end
		iy = iy - 26
	end

	local alpha = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	alpha:SetPoint("TOPLEFT", RX, iy - 8)
	local aminus = Button(panel, nil, 30)
	aminus:SetText("-")
	aminus:SetPoint("TOPLEFT", RX, iy - 26)
	local aplus = Button(panel, nil, 30)
	aplus:SetText("+")
	aplus:SetPoint("LEFT", aminus, "RIGHT", 6, 0)
	local function Fade(d)
		local v = math.floor((ns.db.settings.alpha or 1) * 100 + 0.5) + d
		ns.db.settings.alpha = math.max(20, math.min(100, v)) / 100
		ns.RefreshMap()
		ns.RefreshSettings()
	end
	aminus:SetScript("OnClick", function() Fade(-10) end)
	aplus:SetScript("OnClick", function() Fade(10) end)
	refreshers[#refreshers + 1] = function()
		alpha:SetText(T("set_alpha", math.floor((ns.db.settings.alpha or 1) * 100 + 0.5)))
	end

	local clear = DangerButton(panel, "set_clear_zone", ns.ClearZone)
	clear:SetPoint("TOPLEFT", RX, -136)
	local reset = DangerButton(panel, "set_reset", ns.ResetAll)
	reset:SetPoint("TOPLEFT", RX, -164)
end

function ns.RefreshSettings()
	for _, cb in ipairs(checks) do cb:SetChecked(cb.Get() and true or false) end
	for _, fn in ipairs(refreshers) do fn() end
end

------------------------------------------------------------------------
-- Okno
------------------------------------------------------------------------

local tabs, panels = {}, {}

local function SelectTab(name)
	for k, p in pairs(panels) do p:SetShown(k == name) end
	for k, b in pairs(tabs) do b:SetEnabled(k ~= name) end
	win.current = name
	if name == "stats" then ns.RefreshStats() else ns.RefreshSettings() end
end

local function CreateWindow()
	win = CreateFrame("Frame", "GroundtruthFrame", UIParent, "BackdropTemplate")
	win:SetSize(500, 470)
	win:SetPoint("CENTER")
	win:SetFrameStrata("DIALOG")
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:EnableMouse(true)
	win:SetMovable(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", win.StopMovingOrSizing)
	Backdrop(win)
	tinsert(UISpecialFrames, "GroundtruthFrame")

	local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -20)
	title:SetText("Groundtruth")
	local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -6, -6)

	tabs.stats = Button(win, "tab_stats", 130)
	tabs.stats:SetPoint("TOPLEFT", 22, -46)
	tabs.settings = Button(win, "tab_settings", 130)
	tabs.settings:SetPoint("LEFT", tabs.stats, "RIGHT", 6, 0)
	tabs.stats:SetScript("OnClick", function() SelectTab("stats") end)
	tabs.settings:SetScript("OnClick", function() SelectTab("settings") end)

	for _, k in ipairs({ "stats", "settings" }) do
		local p = CreateFrame("Frame", nil, win)
		p:SetPoint("TOPLEFT", 22, -80)
		p:SetPoint("BOTTOMRIGHT", -20, 18)
		panels[k] = p
	end
	BuildStats(panels.stats)
	BuildSettings(panels.settings)
	win:Hide()
end

function ns.ToggleWindow(forceShow)
	if not win then CreateWindow() end
	if win:IsShown() and not forceShow then
		win:Hide()
	else
		win:Show()
		SelectTab(win.current or "stats")
	end
end

function ns.UpdateTexts()
	for _, t in ipairs(texts) do t.obj:SetText(T(t.key)) end
	if win and win:IsShown() then
		if win.current == "stats" then ns.RefreshStats() else ns.RefreshSettings() end
	end
end

-- wywolywane przez Main.lua po kazdej zmianie danych lub ustawien
function ns.OnDataChanged()
	if win and win:IsShown() then
		if win.current == "stats" then ns.RefreshStats() else ns.RefreshSettings() end
	end
end

------------------------------------------------------------------------
-- Przycisk przy minimapie
------------------------------------------------------------------------

local mmButton

local function PlaceMinimapButton()
	local angle = math.rad(ns.db.settings.minimapAngle or 215)
	local r = (Minimap:GetWidth() / 2) + 6
	mmButton:ClearAllPoints()
	mmButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function TogglePins()
	ns.db.settings.hidden = not ns.db.settings.hidden
	ns.Print(T("pins", ns.OnOff(not ns.db.settings.hidden)))
	ns.RefreshMap()
	ns.OnDataChanged()
end

local function CreateMinimapButton()
	if not Minimap then return end
	local b = CreateFrame("Button", "GroundtruthMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(Minimap:GetFrameLevel() + 8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")

	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetSize(20, 20)
	bg:SetPoint("CENTER")
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
	icon:SetSize(18, 18)
	icon:SetPoint("CENTER")
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	b:SetScript("OnClick", function(_, button)
		if button == "RightButton" then TogglePins() else ns.ToggleWindow() end
	end)
	b:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local px, py = GetCursorPosition()
			local scale = Minimap:GetEffectiveScale()
			local a = (math.atan2 or atan2)(py / scale - my, px / scale - mx)
			ns.db.settings.minimapAngle = math.deg(a)
			PlaceMinimapButton()
		end)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Groundtruth", 0.5, 0.82, 1)
		GameTooltip:AddLine(T("mm_left"), 1, 1, 1)
		GameTooltip:AddLine(T("mm_right"), 1, 1, 1)
		GameTooltip:AddLine(T("mm_drag"), 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	mmButton = b
end

function ns.UpdateMinimapButton()
	if not mmButton then return end
	if ns.db.settings.minimap then
		PlaceMinimapButton()
		mmButton:Show()
	else
		mmButton:Hide()
	end
end

------------------------------------------------------------------------
-- Esc > Opcje > Addony  oraz  menu addonow (Addon Compartment)
------------------------------------------------------------------------

local function RegisterOptionsPanel()
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local p = CreateFrame("Frame")
	local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("Groundtruth")
	local desc = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
	desc:SetWidth(520)
	desc:SetJustifyH("LEFT")
	Label(desc, "panel_desc")
	local open = Button(p, "open", 200)
	open:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -16)
	open:SetScript("OnClick", function()
		if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then HideUIPanel(SettingsPanel) end
		ns.ToggleWindow(true)
	end)
	pcall(function()
		local category = Settings.RegisterCanvasLayoutCategory(p, "Groundtruth")
		Settings.RegisterAddOnCategory(category)
	end)
end

function Groundtruth_OnAddonCompartmentClick(_, button)
	if not ns.db then return end
	if button == "RightButton" then TogglePins() else ns.ToggleWindow() end
end

ns.On("LOGIN", function()
	CreateMinimapButton()
	ns.UpdateMinimapButton()
	RegisterOptionsPanel()
end)

-- jezyk zmieniony komenda /gt jezyk -> odswiez napisy w oknie
hooksecurefunc(SlashCmdList, "GROUNDTRUTH", function() ns.UpdateTexts() end)
