--[[
  Groundtruth (dawniej Odkrywca) - WoW: Forever

  Zapisuje TYLKO te zasoby (ziola, zyly rud, skrzynie), ktore sam zebrales,
  i pokazuje je na mapie swiata. Zadnej gotowej bazy danych.

    UNIT_SPELLCAST_SENT      -> czar zbierania + nazwa obiektu
    UNIT_SPELLCAST_SUCCEEDED -> zapis pozycji
    LOOT_READY               -> co wypadlo, ikona, rozpoznanie typu po lupie
]]
local _, ns = ...
local C, T = ns.CONFIG, ns.T

local PIN_TEMPLATE = "GroundtruthPinTemplate"
local MERGE_YARDS = 25
local LOOT_WINDOW = 5

ns.TYPES = {
	herb     = { icon = "Interface\\Icons\\INV_Misc_Herb_07",  color = { 0.30, 0.90, 0.35 } },
	ore      = { icon = "Interface\\Icons\\INV_Ore_Copper_01", color = { 1.00, 0.55, 0.15 } },
	treasure = { icon = "Interface\\Icons\\INV_Box_01",        color = { 1.00, 0.82, 0.10 } },
}
ns.TYPE_ORDER = { "herb", "ore", "treasure" }

-- symbole w stylu mapy: najpierw atlasy gry, gdy brak - ikona umiejetnosci wyszukiwania
ns.TYPES.herb.symbol     = { atlas = { "worldquest-icon-herbalism", "Mobile-Herbalism" }, texture = "Interface\\Icons\\INV_Misc_Flower_02" }
ns.TYPES.ore.symbol      = { atlas = { "worldquest-icon-mining", "Mobile-Mining" },       texture = "Interface\\Icons\\Spell_Nature_Earthquake" }
ns.TYPES.treasure.symbol = { atlas = { "VignetteLoot", "Banker" },                        texture = "Interface\\Icons\\Racial_Dwarf_FindTreasure" }

function ns.PinStyle(t)
	local st = ns.db and ns.db.settings.style
	return st and st[t] or "item"
end

-- Klasa przedmiotu "Tradeskill" (7): podklasa 9 = Herb, 7 = Metal & Stone
local ITEM_CLASS_TRADESKILL, SUB_HERB, SUB_METAL = 7, 9, 7
local ITEM_CLASS_QUEST = 12

local SPELLS = {
	herb = { 2366, 2368, 3570, 11993, 28695, 50300, 74519, 110413, 158745, 195114, 265819, 309780, 366252 },
	ore  = { 2575, 2576, 3564, 10248, 29354, 50310, 74517, 102161, 158754, 195122, 265837, 309835, 366260 },
	treasure = { 3365, 6247, 6477, 6478, 21651, 22810 },
}
local FALLBACK_NAMES = {
	herb = { "Herb Gathering", "Herbalism", "Kräutersammeln", "Kräuterkunde", "Cueillette", "Herboristería" },
	ore  = { "Mining", "Bergbau", "Minage", "Minería" },
	treasure = { "Opening", "Öffnen", "Ouverture", "Abriendo" },
}

local spellIDType, spellNameType = {}, {}
local currentCast, pendingLoot

------------------------------------------------------------------------
-- Pomocnicze
------------------------------------------------------------------------

local function SpellName(id)
	if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
	if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function BuildSpellTables()
	for gtype, ids in pairs(SPELLS) do
		for _, id in ipairs(ids) do
			spellIDType[id] = gtype
			local name = SpellName(id)
			if ns.Usable(name) and name then spellNameType[name] = gtype end
		end
	end
	for gtype, names in pairs(FALLBACK_NAMES) do
		for _, name in ipairs(names) do spellNameType[name] = spellNameType[name] or gtype end
	end
end

local function GatherTypeForSpell(spellID)
	if not ns.Usable(spellID) or not spellID then return nil end
	if spellIDType[spellID] then return spellIDType[spellID] end
	local name = SpellName(spellID)
	if ns.Usable(name) and name then return spellNameType[name] end
end

local function TooltipObjectName()
	local line = _G.GameTooltipTextLeft1
	if GameTooltip and GameTooltip:IsShown() and line then
		local text = line:GetText()
		if ns.Usable(text) and text and text ~= "" then return text end
	end
end

function ns.NodeName(n)
	if n.unnamed or not n.name then return T(n.type) end
	return n.name
end

function ns.IsVisible(n)
	local s = ns.db.settings
	if s.show[n.type] == false then return false end
	if s.onlyMine and not (n.chars and n.chars[ns.charKey]) then return false end
	return true
end

local function Debug(...)
	if ns.db.settings.debug then ns.Print(T(...)) end
end

------------------------------------------------------------------------
-- Zapisywanie odkryc
------------------------------------------------------------------------

local function FindNearby(mapID, list, x, y, name, gtype, unnamed)
	for _, n in ipairs(list) do
		if (name and n.name == name and not n.unnamed) or (n.type == gtype and (unnamed or n.unnamed)) then
			if ns.Distance(mapID, n.x, n.y, x, y) <= MERGE_YARDS then return n end
		end
	end
end

local Confirm, Discard -- forward

-- Skrzynie zapisujemy tylko po znanej nazwie (jak GatherMate2) - owoce kaktusa i inne
-- obiekty z zadan otwiera sie tym samym czarem "Opening", wiec nie mozna polegac na samym czarze.
local TREASURE_NAMES = {
	["Giant Clam"] = true, ["Battered Chest"] = true, ["Tattered Chest"] = true, ["Solid Chest"] = true,
	["Large Iron Bound Chest"] = true, ["Large Solid Chest"] = true, ["Large Battered Chest"] = true,
	["Buccaneer's Strongbox"] = true, ["Large Mithril Bound Chest"] = true, ["Large Darkwood Chest"] = true,
	["Practice Lockbox"] = true, ["Battered Footlocker"] = true, ["Waterlogged Footlocker"] = true,
	["Dented Footlocker"] = true, ["Mossy Footlocker"] = true, ["Scarlet Footlocker"] = true,
	["Burial Chest"] = true, ["Wicker Chest"] = true, ["Primitive Chest"] = true,
	["Dark Iron Treasure Chest"] = true, ["Bloodpetal Sprout"] = true,
	["Fel Iron Chest"] = true, ["Heavy Fel Iron Chest"] = true, ["Adamantite Bound Chest"] = true,
	["Felsteel Chest"] = true, ["Solid Fel Iron Chest"] = true, ["Bound Fel Iron Chest"] = true,
}
-- Nowe skrzynie z Forever, ktorych nie ma na liscie: rozpoznajemy po slowie w nazwie
local TREASURE_WORDS = {
	"chest", "footlocker", "strongbox", "lockbox", "coffer", "treasure",
	"truhe", "schatz", "coffre", "cofre", "baúl", "forziere", "baú", "сундук",
}

local function IsTreasureName(name)
	if not name or name == "" then return false end
	if TREASURE_NAMES[name] then return true end
	local lower = name:lower()
	for _, w in ipairs(TREASURE_WORDS) do
		if lower:find(w, 1, true) then return true end
	end
	return false
end

local function RecordNode(gtype, name, unnamed)
	local mapID, x, y = ns.PlayerPos()
	if not mapID then return end
	local db = ns.db
	db.nodes[mapID] = db.nodes[mapID] or {}
	local list = db.nodes[mapID]
	local now = time()
	local node = FindNearby(mapID, list, x, y, name, gtype, unnamed)
	local undo
	if node then
		undo = { count = node.count, last = node.last, name = node.name, unnamed = node.unnamed,
			hadChar = node.chars and node.chars[ns.charKey] }
		node.count = (node.count or 1) + 1
		node.last = now
		if node.unnamed and not unnamed then node.name, node.unnamed = name, nil end
	else
		node = { x = x, y = y, name = name, type = gtype, count = 1, first = now, last = now,
			chars = {}, items = {}, unnamed = unnamed or nil }
		list[#list + 1] = node
	end
	node.chars = node.chars or {}
	node.chars[ns.charKey] = true

	-- Zapis jest tymczasowy, dopoki nie zobaczymy lupu: obiekty z questow (owoce kaktusa,
	-- skrzynki z zadan itp.) otwiera sie tym samym czarem "Opening" co skrzynie.
	local p = { node = node, mapID = mapID, list = list, isNew = undo == nil, undo = undo, t = GetTime() }
	pendingLoot = p
	C_Timer.After(LOOT_WINDOW, function()
		if pendingLoot ~= p then return end
		pendingLoot = nil
		-- skrzynia bez okna lupu = obiekt questowy (przedmiot trafil prosto do plecaka)
		if node.type == "treasure" then Discard(p) else Confirm(p) end
	end)
end

-- Cofa tymczasowy zapis
Discard = function(p)
	local node = p.node
	if p.isNew then
		for i = #p.list, 1, -1 do
			if p.list[i] == node then table.remove(p.list, i) break end
		end
		if #p.list == 0 then ns.db.nodes[p.mapID] = nil end
	else
		local u = p.undo
		node.count, node.last, node.name, node.unnamed = u.count, u.last, u.name, u.unnamed
		if not u.hadChar then node.chars[ns.charKey] = nil end
	end
	Debug("debug_quest", ns.NodeName(node))
	ns.RefreshMap()
	if ns.OnDataChanged then ns.OnDataChanged() end
end

-- Zatwierdza zapis: komunikat, Dziennik, odswiezenie mapy
Confirm = function(p)
	local node = p.node
	if p.isNew and ns.db.settings.announce then
		ns.Print(T("discovered", ns.NodeName(node), ns.MapName(p.mapID), node.x * 100, node.y * 100))
	end
	if not node.unnamed and Dziennik_Add then pcall(Dziennik_Add, "gather", node.name, ns.MapName(p.mapID)) end
	ns.RefreshMap()
	if ns.OnDataChanged then ns.OnDataChanged() end
end

ns.On("UNIT_SPELLCAST_SENT", function(unit, target, castGUID, spellID)
	if unit ~= "player" then return end
	local gtype = GatherTypeForSpell(spellID)
	if ns.db.settings.debug and ns.Usable(spellID) and spellID then
		local sname = SpellName(spellID)
		Debug("debug_cast", tostring(ns.Usable(sname) and sname or "?"), tostring(spellID),
			tostring(ns.Usable(target) and target or "?"), tostring(gtype or "-"))
	end
	if not gtype then return end
	local name = ns.Usable(target) and target ~= "" and target or nil
	name = name or TooltipObjectName()
	currentCast = {
		castGUID = ns.Usable(castGUID) and castGUID or nil,
		type = gtype, name = name or T(gtype), unnamed = name == nil,
	}
end)

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, castGUID, spellID)
	if unit ~= "player" or not currentCast then return end
	local match
	if currentCast.castGUID and ns.Usable(castGUID) then
		match = castGUID == currentCast.castGUID
	else
		match = GatherTypeForSpell(spellID) == currentCast.type
	end
	if match then
		local c = currentCast
		currentCast = nil
		RecordNode(c.type, c.name, c.unnamed)
	end
end)

-- Typ przedmiotu z linku: "herb", "ore" albo nil
local function ItemKind(link)
	if not link or not (C_Item and C_Item.GetItemInfoInstant) then return nil end
	local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(link)
	if ns.db.settings.debug then Debug("debug_loot", tostring(link), tostring(classID), tostring(subclassID)) end
	if classID == ITEM_CLASS_QUEST then return "quest" end
	if classID ~= ITEM_CLASS_TRADESKILL then return nil end
	if subclassID == SUB_HERB then return "herb" end
	if subclassID == SUB_METAL then return "ore" end
end

ns.On("LOOT_READY", function()
	if not pendingLoot then return end
	local p = pendingLoot
	pendingLoot = nil
	if GetTime() - p.t > LOOT_WINDOW then return Confirm(p) end
	if IsFishingLoot and IsFishingLoot() then return Discard(p) end
	local node = p.node

	-- najpierw tylko sprawdzamy, co jest w oknie lupu
	local slots, kinds, questOnly, any = {}, {}, true, false
	for slot = 1, GetNumLootItems() do
		local isItem = true
		if GetLootSlotType and Enum.LootSlotType then
			local st = GetLootSlotType(slot)
			isItem = ns.Usable(st) and st == Enum.LootSlotType.Item
		end
		if isItem then
			local icon, itemName, qty, _, _, _, isQuestItem, questID = GetLootSlotInfo(slot)
			local link = GetLootSlotLink and GetLootSlotLink(slot)
			local kind = (ns.Usable(link) and link) and ItemKind(link) or nil
			local quest = (ns.Usable(isQuestItem) and isQuestItem == true)
				or (ns.Usable(questID) and type(questID) == "number" and questID > 0)
				or kind == "quest"
			any = true
			if not quest then questOnly = false end
			kinds[quest and "quest" or kind or "other"] = true
			slots[#slots + 1] = { icon = icon, name = itemName, qty = qty }
		end
	end

	-- same przedmioty z questow (albo pusty lup ze "skrzyni") -> to nie jest zloze
	if (any and questOnly) or (not any and node.type == "treasure") then
		return Discard(p)
	end

	-- "Skrzynia", z ktorej wypadly same ziola (np. sklonowane przez Taurena) albo same rudy
	local newType
	if node.type == "treasure" then
		if kinds.herb and not kinds.ore and not kinds.other then newType = "herb" end
		if kinds.ore and not kinds.herb and not kinds.other then newType = "ore" end
		-- reszta "skrzyn" musi miec znana nazwe skrzyni (jak w GatherMate2) - inaczej
		-- to obiekt z zadania (owoce kaktusa itp.), nawet jesli lup nie ma flagi questowej
		if not newType and (node.unnamed or not IsTreasureName(node.name)) then
			return Discard(p)
		end
	end

	node.items = node.items or {}
	for _, it in ipairs(slots) do
		if ns.Usable(it.icon) and it.icon and not node.icon then node.icon = it.icon end
		if ns.Usable(it.name) and it.name and it.name ~= "" then
			local q = (ns.Usable(it.qty) and it.qty) or 1
			node.items[it.name] = (node.items[it.name] or 0) + q
		end
	end
	if newType then
		node.type = newType
		ns.Print(T("reclass", ns.NodeName(node), T(newType)))
	end
	Confirm(p)
end)

-- Jednorazowe sprzatanie: usun zapisane wczesniej "skrzynie", z ktorych wypadly
-- wylacznie przedmioty z questow (albo nic). Przedmioty nieznane klientowi zostawiamy.
local function CleanupQuestNodes()
	if (ns.db.questCleanup or 0) >= 2 then return end
	local hasInfo = C_Item and C_Item.GetItemInfoInstant
	local removed = 0
	for mapID, list in pairs(ns.db.nodes) do
		for i = #list, 1, -1 do
			local n = list[i]
			if n.type == "treasure" then
				local any, questOnly = false, true
				for itemName in pairs(n.items or {}) do
					any = true
					local id, classID
					if hasInfo then id, _, _, _, _, classID = C_Item.GetItemInfoInstant(itemName) end
					if not id or classID ~= ITEM_CLASS_QUEST then questOnly = false end
				end
				if not any or questOnly or n.unnamed or not IsTreasureName(n.name) then
					table.remove(list, i)
					removed = removed + 1
				end
			end
		end
		if #list == 0 then ns.db.nodes[mapID] = nil end
	end
	ns.db.questCleanup = 2
	if removed > 0 then ns.Print(T("quest_cleanup", removed)) end
end

------------------------------------------------------------------------
-- Statystyki
------------------------------------------------------------------------

-- Zwraca liste surowcow: { name, type, icon, nodes, gathers, loot, zones = { [strefa] = {nodes, gathers, loot} } }
-- oraz podsumowanie. Respektuje "tylko ta postac".
function ns.ComputeStats()
	local byName, totals = {}, { nodes = 0, gathers = 0, loot = 0, maps = 0, herb = 0, ore = 0, treasure = 0 }
	local onlyMine = ns.db.settings.onlyMine
	for mapID, list in pairs(ns.db.nodes) do
		local zone = ns.MapName(mapID)
		local counted = false
		for _, n in ipairs(list) do
			if not onlyMine or (n.chars and n.chars[ns.charKey]) then
				local name = ns.NodeName(n)
				local key = n.type .. ":" .. name
				local r = byName[key]
				if not r then
					r = { name = name, type = n.type, icon = n.icon, nodes = 0, gathers = 0, loot = 0, zones = {} }
					byName[key] = r
				end
				local loot = 0
				for _, q in pairs(n.items or {}) do loot = loot + q end
				local gathers = n.count or 1
				r.nodes, r.gathers, r.loot = r.nodes + 1, r.gathers + gathers, r.loot + loot
				r.icon = r.icon or n.icon
				local z = r.zones[zone]
				if not z then
					z = { nodes = 0, gathers = 0, loot = 0 }
					r.zones[zone] = z
				end
				z.nodes, z.gathers, z.loot = z.nodes + 1, z.gathers + gathers, z.loot + loot
				totals.nodes, totals.gathers, totals.loot = totals.nodes + 1, totals.gathers + gathers, totals.loot + loot
				totals[n.type] = (totals[n.type] or 0) + 1
				counted = true
			end
		end
		if counted then totals.maps = totals.maps + 1 end
	end
	local list = {}
	for _, r in pairs(byName) do list[#list + 1] = r end
	local order = { herb = 1, ore = 2, treasure = 3 }
	table.sort(list, function(a, b)
		if a.type ~= b.type then return (order[a.type] or 9) < (order[b.type] or 9) end
		if a.gathers ~= b.gathers then return a.gathers > b.gathers end
		return a.name < b.name
	end)
	return list, totals
end

------------------------------------------------------------------------
-- Mapa
------------------------------------------------------------------------

GroundtruthPinMixin = ns.NewPinMixin({
	style = function(n) return ns.PinStyle(n.type) end,
	icon = function(n)
		local t = ns.TYPES[n.type] or ns.TYPES.treasure
		if ns.PinStyle(n.type) == "generic" then return t.icon end
		return n.icon or t.icon
	end,
	symbol = function(n) return (ns.TYPES[n.type] or ns.TYPES.treasure).symbol end,
	color = function(n) return (ns.TYPES[n.type] or ns.TYPES.treasure).color end,
	name = function(n) return ns.NodeName(n) end,
	tooltip = function(n, srcMapID)
		GameTooltip:AddLine(ns.NodeName(n), 1, 0.82, 0)
		GameTooltip:AddLine(T(ns.TYPES[n.type] and n.type or "treasure") .. " - " .. ns.MapName(srcMapID), 0.7, 0.7, 0.7)
		GameTooltip:AddDoubleLine(T("tt_count"), tostring(n.count or 1), 1, 1, 1, 1, 1, 1)
		if n.first then GameTooltip:AddDoubleLine(T("tt_first"), date("%d.%m.%Y %H:%M", n.first), 1, 1, 1, 1, 1, 1) end
		if n.last and n.last ~= n.first then GameTooltip:AddDoubleLine(T("tt_last"), date("%d.%m.%Y %H:%M", n.last), 1, 1, 1, 1, 1, 1) end
		if n.items and next(n.items) then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(T("tt_loot"), 0.6, 0.85, 1)
			local names = {}
			for item in pairs(n.items) do names[#names + 1] = item end
			table.sort(names, function(a, b) return n.items[a] > n.items[b] end)
			for i = 1, math.min(#names, 8) do
				GameTooltip:AddDoubleLine("  " .. names[i], "x" .. n.items[names[i]], 1, 1, 1, 1, 1, 1)
			end
		end
		if n.chars and next(n.chars) then
			local who = {}
			for c in pairs(n.chars) do who[#who + 1] = (c:match("^[^-]+") or c) end
			table.sort(who)
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(T("tt_by", table.concat(who, ", ")), 0.6, 0.6, 0.6, true)
		end
	end,
})

ns.EnableMap({
	templates = { PIN_TEMPLATE },
	refresh = function(map, uiMapID)
		ns.EachOnMap(ns.db.nodes, uiMapID, function(n, src, x, y, size)
			if ns.IsVisible(n) then map:AcquirePin(PIN_TEMPLATE, n, src, x, y, size) end
		end)
	end,
})

------------------------------------------------------------------------
-- Przeniesienie danych z Odkrywcy (stara nazwa addonu)
------------------------------------------------------------------------

local function MigrateFromOdkrywca()
	local old = _G.OdkrywcaDB
	if type(old) ~= "table" or old.migratedTo or ns.db.migrated then return end
	local count = 0
	for mapID, list in pairs(old.nodes or {}) do
		ns.db.nodes[mapID] = ns.db.nodes[mapID] or {}
		for _, n in ipairs(list) do
			table.insert(ns.db.nodes[mapID], n)
			count = count + 1
		end
	end
	local os_, s = old.settings or {}, ns.db.settings
	for _, k in ipairs({ "lang", "accents", "hidden", "size", "announce", "onlyMine" }) do
		if os_[k] ~= nil then s[k] = os_[k] end
	end
	if type(os_.show) == "table" then
		for k, v in pairs(os_.show) do s.show[k] = v end
	end
	ns.db.migrated = time()
	_G.OdkrywcaDB = { migratedTo = "Groundtruth", t = time() }
	ns.Print(T("migrated", count))
end

ns.On("LOGIN", function()
	BuildSpellTables()
	MigrateFromOdkrywca()
	CleanupQuestNodes()
end)

------------------------------------------------------------------------
-- Komendy
------------------------------------------------------------------------

C.onCommand = function(cmd)
	local s = ns.db.settings
	if cmd == "herb" or cmd == "ore" or cmd == "treasure" then
		s.show[cmd] = not s.show[cmd]
		ns.Print(T("filter", T(cmd), ns.OnOff(s.show[cmd])))
	elseif cmd == "mine" then
		s.onlyMine = not s.onlyMine
		ns.Print(T("only_mine", ns.OnOff(s.onlyMine)))
	elseif cmd == "debug" then
		s.debug = not s.debug
		ns.Print(T("debug", ns.OnOff(s.debug)))
	elseif cmd == "menu" then
		if ns.ToggleWindow then ns.ToggleWindow() end
	else
		return false
	end
	if ns.OnDataChanged then ns.OnDataChanged() end
	return true
end

C.onEmpty = function()
	if ns.ToggleWindow then ns.ToggleWindow() else ns.Help() end
end

C.stats = function()
	local _, t = ns.ComputeStats()
	ns.Print(T("stats_chat", t.nodes, t.herb, t.ore, t.treasure, t.gathers, t.loot, t.maps))
end

function ns.ClearZoneLabel()
	local mapID = ns.PlayerPos()
	return mapID and ns.MapName(mapID) or "?"
end
function ns.ClearZone()
	local mapID = ns.PlayerPos()
	if mapID then ns.db.nodes[mapID] = nil end
	ns.RefreshMap()
	if ns.OnDataChanged then ns.OnDataChanged() end
end
function ns.ResetAll()
	ns.db.nodes = {}
	ns.RefreshMap()
	if ns.OnDataChanged then ns.OnDataChanged() end
end
C.clearLabel = ns.ClearZoneLabel
C.clear = ns.ClearZone
C.reset = ns.ResetAll
