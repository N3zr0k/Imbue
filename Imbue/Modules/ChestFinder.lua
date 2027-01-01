local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Truhensuche (Sven 2027-01-01): Nach dem Öffnen der ersten Schlossknacken-Truhe zeigt ein Pfeil zur
-- nächsten Truhe im Gebiet. Angekommen (ob dort eine steht oder nicht) oder geöffnet = besucht, dann
-- zur nächsten. Truhen über dem eigenen Schlossknacken-Wert werden übersprungen (Svens Vorgabe).
-- Dazu ein kleines Fenster mit Gebiet, den nächsten fünf Truhen und Start/Stopp, Einstellungen wie
-- beim Taschendiebstahl-Fenster.
-- Library-Prüfung: TomTom hat einen solchen Pfeil, ist aber ein eigenes Addon und keine Library.
-- Die Rechnung (Weltkoordinaten, Richtung, Abstand) liefert HereBeDragons-2.0, das Imbue schon lädt;
-- der Pfeil ist die Questpfeil-Grafik des Spiels, gedreht mit SetRotation.
local PickPocket = Imbue:GetModule("PickPocket")
local UI = PickPocket.UI
local BACKDROP, BACKDROP_PLAIN, TEMPLATE, COLOR, Hex, Font = UI.BACKDROP, UI.BACKDROP_PLAIN, UI.TEMPLATE, UI.COLOR, UI.Hex, UI.Font

local HBD = LibStub("HereBeDragons-2.0", true)

-- Angekommen: so nah (Meter) am Ort gilt die Truhe als besucht. Wowhead-Orte sind auf 0,1 % gerundet.
local ARRIVE_YARDS = 10
-- Eine geöffnete Truhe macht alle Orte in diesem Umkreis zu „besucht“.
local OPENED_YARDS = 5
-- Besuchte Orte kommen danach wieder in die Suche (Truhen erscheinen neu).
local RESPAWN_SECONDS = 15 * 60
local ROWS = 5
local ARROW_TEXTURE = "Interface\\Minimap\\MiniMap-QuestArrow"
-- Symbol wie die Kartenpunkte (Spiel-Atlas).
local CHEST_ATLAS = "friends-RAF-chest-default"

Imbue.defaults.profile.pickPocket.finder = {
	autoStart = true,   -- erste geöffnete Truhe startet die Suche
	skillOnly = true,   -- nur Truhen bis zum eigenen Schlossknacken-Wert
	window = true,
	stealthOnly = false,
	compact = false,
	border = true,
	scale = 1,
	bgAlpha = 0.75,
	arrowScale = 1,
	-- Fenster offen (Aktionsleisten-Symbol schaltet um, geöffnete Truhe öffnet; bleibt über /reload).
	open = false,
}

-- Aktionsleisten-Symbol (Sven 2027-01-01): Addons können keine eigenen Aktionen auf die Leiste legen,
-- darum ein Account-Makro mit /click auf einen unsichtbaren Knopf (kein zusätzlicher Slash-Befehl).
-- Makronamen dürfen höchstens 16 Zeichen haben.
local MACRO_NAME = L["FINDER_TITLE"]
-- Symbol (Sven 2027-01-01): verschlossene Truhe mit Schloss aus dem Spiel = Symbol der Verzierten
-- Bronzeschließkassette (Item 4632), zur Laufzeit geholt; Ersatz, falls der Client es nicht liefert.
local MACRO_ICON_ITEM = 4632
local MACRO_ICON_FALLBACK = "INV_Box_01"
local TOGGLE_BUTTON = "ImbueChestFinderToggle"

local function opts()
	return PickPocket.db().finder
end

-- Laufzeit: active = Pfeil läuft, stopped = zuletzt von Hand gestoppt.
local state = { active = false, stopped = false, visited = {}, target = nil, rows = {} }
PickPocket.finderState = state

local function SpotKey(mapID, spot)
	return ("%d:%.4f:%.4f"):format(mapID, spot.x, spot.y)
end

local function IsVisited(key)
	local at = state.visited[key]
	if at and GetTime() - at < RESPAWN_SECONDS then return true end
	state.visited[key] = nil
	return false
end

local function MapName(mapID)
	local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
	return info and info.name
end

-- Truhen der aktuellen Karte nach Abstand; ohne besuchte und (Option) ohne zu schwere.
local function Candidates()
	local pos = PickPocket.PlayerPos()
	if not (pos and HBD and PickPocket.ChestSpots) then return nil, pos end
	local skill = opts().skillOnly and PickPocket.OwnLockSkill and PickPocket.OwnLockSkill()
	local list, total = {}, 0
	for _, spot in ipairs(PickPocket.ChestSpots(pos.map)) do
		local need = PickPocket.ChestNeed and PickPocket.ChestNeed(spot)
		if not (skill and need and need > skill) then
			total = total + 1
			local key = SpotKey(pos.map, spot)
			if not IsVisited(key) then
				local dist = HBD:GetZoneDistance(pos.map, pos.x, pos.y, pos.map, spot.x, spot.y)
				if dist then list[#list + 1] = { spot = spot, key = key, map = pos.map, dist = dist, need = need } end
			end
		end
	end
	table.sort(list, function(a, b) return a.dist < b.dist end)
	return list, pos, total
end

-- Keine Truhe im Gebiet (Sven 2027-01-01): nächstes Gebiet mit Truhen, die noch Punkte geben
-- (Stufe bekannt, höchstens dein Wert und weniger als 100 darunter). Gemessen wird in Weltkoordinaten
-- zur nächsten solchen Truhe; nur auf demselben Kontinent.
local POINTS_RANGE = 100
-- Knopf „Gebiet »“ (Sven 2027-01-01): nur gelbe oder orange Truhen, also bis 49 unter deinem Wert.
local GOOD_RANGE = 50

-- maxDiff: Abstand Wert − Stufe (Standard POINTS_RANGE); only: nur diese Karte; skip: Karten auslassen.
local function NearestZone(maxDiff, only, skip)
	maxDiff = maxDiff or POINTS_RANGE
	-- Eigener Wert unbekannt (Sven 2027-01-01): Stufen egal, einfach das nächste Gebiet mit Truhen.
	local skill = PickPocket.OwnLockSkill and PickPocket.OwnLockSkill()
	if not (HBD and PickPocket.ChestMaps) then return end
	local px, py, pInstance = HBD:GetPlayerWorldPosition()
	local here = PickPocket.PlayerPos()
	if not px then return end
	local best
	for mapID in pairs(PickPocket.ChestMaps()) do
		if not (here and mapID == here.map) and (not only or mapID == only) and not (skip and skip[mapID]) then
			for _, spot in ipairs(PickPocket.ChestSpots(mapID)) do
				local need = PickPocket.ChestNeed(spot)
				if not skill or (need and need <= skill and skill - need < maxDiff) then
					local key = SpotKey(mapID, spot)
					local wx, wy, inst = HBD:GetWorldCoordinatesFromZone(spot.x, spot.y, mapID)
					if wx and inst == pInstance and not IsVisited(key) then
						local _, dist = HBD:GetWorldVector(pInstance, px, py, wx, wy)
						if dist and (not best or dist < best.dist) then
							best = { spot = spot, key = key, map = mapID, dist = dist, need = need, zone = MapName(mapID) }
						end
					end
				end
			end
		end
	end
	return best
end

-- Pfeil -----------------------------------------------------------------------------

local arrow

local function SavePosition(frame, key)
	local db = PickPocket.db()
	db.positions = db.positions or {}
	local point, _, relPoint, x, y = frame:GetPoint(1)
	db.positions[key] = { point, relPoint, x, y }
end

local function RestorePosition(frame, key, point, x, y)
	local db = PickPocket.db()
	local p = db.positions and db.positions[key]
	frame:ClearAllPoints()
	if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint(point, UIParent, point, x, y) end
end

local function UpdateArrow()
	local t = state.target
	if not (arrow and t and HBD) then return end
	local px, py, pInstance = HBD:GetPlayerWorldPosition()
	local tx, ty, tInstance = HBD:GetWorldCoordinatesFromZone(t.spot.x, t.spot.y, t.map)
	local facing = GetPlayerFacing and GetPlayerFacing()
	if not (px and tx and facing) or pInstance ~= tInstance then
		arrow.icon:Hide()
		arrow.dist:SetText("—")
		return
	end
	local angle, dist = HBD:GetWorldVector(pInstance, px, py, tx, ty)
	if not angle then return end
	-- Beide Winkel zählen gegen den Uhrzeigersinn ab Norden; SetRotation dreht ebenso.
	arrow.icon:Show()
	arrow.icon:SetRotation(angle - facing)
	arrow.dist:SetText(L["FINDER_YARDS"]:format(dist))
	if dist <= ARRIVE_YARDS then
		state.visited[t.key] = GetTime()
		PickPocket:UpdateFinder()
	end
end

local function CreateArrow()
	local f = CreateFrame("Button", "ImbueChestArrow", UIParent)
	f:SetSize(56, 56)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:RegisterForClicks("RightButtonUp")
	f:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:StartMoving() end end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if self.SetUserPlaced then self:SetUserPlaced(false) end
		SavePosition(self, "finderArrow")
	end)
	f:SetScript("OnClick", function() PickPocket:StopFinder() end)
	f:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		local t = state.target
		GameTooltip:AddLine(t and (t.spot.name or L["Chest"]) or L["FINDER_TITLE"], 1, 1, 1)
		GameTooltip:AddLine(L["FINDER_ARROW_HINT"], 0.2, 1, 0.2, true)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetTexture(ARROW_TEXTURE)
	f.icon:SetSize(44, 44)
	f.icon:SetPoint("CENTER")
	f.dist = Font(f, "GameFontNormalLarge", COLOR.white, "CENTER")
	f.dist:SetPoint("TOP", f, "BOTTOM", 0, 2)
	-- Zielgebiet (nur außerhalb des Gebiets) und Truhe als eigene Zeilen: ohne Umbruch ginge „\n“ verloren.
	f.zone = Font(f, "GameFontNormalSmall", COLOR.gold, "CENTER")
	f.zone:SetPoint("TOP", f.dist, "BOTTOM", 0, -2)
	f.name = Font(f, "GameFontHighlightSmall", COLOR.grey, "CENTER")
	local elapsed = 0
	f:SetScript("OnUpdate", function(_, e)
		elapsed = elapsed + e
		if elapsed < 0.03 then return end
		elapsed = 0
		UpdateArrow()
	end)
	RestorePosition(f, "finderArrow", "TOP", 0, -140)
	f:Hide()
	return f
end

-- Fenster ---------------------------------------------------------------------------

-- Inhalt des Fensters; dieselben Teile zeichnet die Vorschau in den Optionen.
local function BuildFace(f)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetAtlas(CHEST_ATLAS)
	f.icon:SetSize(14, 14)
	f.title = Font(f, "GameFontNormal", COLOR.gold)
	f.title:SetText(L["FINDER_TITLE"])
	f.zone = Font(f, "GameFontHighlightSmall", COLOR.muted)
	f.lines = {}
	for i = 1, ROWS do
		local key = Font(f, "GameFontHighlightSmall", COLOR.grey)
		local value = Font(f, "GameFontHighlightSmall", COLOR.white, "RIGHT")
		key:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -44 - 15 * (i - 1))
		key:SetPoint("RIGHT", f, "RIGHT", -60, 0)
		value:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -44 - 15 * (i - 1))
		f.lines[i] = { key = key, value = value }
	end
	f.compactText = Font(f, "GameFontHighlightSmall")
	f.button = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.button:SetSize(62, 20)
	f.button:SetScript("OnClick", function() PickPocket:ToggleFinder() end)
	f.zoneButton = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.zoneButton:SetSize(84, 20)
	f.zoneButton:SetText(L["FINDER_ZONE_BUTTON"])
	f.zoneButton:SetScript("OnClick", function() PickPocket:NextFinderZone() end)
	f.zoneButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(L["FINDER_ZONE_BUTTON"], 1, 1, 1)
		GameTooltip:AddLine(L["FINDER_ZONE_BUTTON_DESC"], 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	f.zoneButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function RowText(row)
	local need = row.need
	local color = (need and PickPocket.SkillColor) and PickPocket.SkillColor(need) or "|cffffffff"
	local name = row.spot.name or L["Chest"]
	if need then name = ("%s (%d)"):format(name, need) end
	return color .. name .. "|r"
end

-- Zeichnet das Fenster nach den Einstellungen; rows/zone aus Candidates (Vorschau: Beispielwerte).
local function DrawFace(f, o, rows, zone, total, active, nextZone)
	f:SetScale(o.scale or 1)
	if f.SetBackdrop then
		f:SetBackdrop(o.border and BACKDROP or BACKDROP_PLAIN)
		f:SetBackdropColor(0.05, 0.05, 0.05, o.bgAlpha or 0.75)
		if o.border then f:SetBackdropBorderColor(0.45, 0.4, 0.3) end
	end
	f.button:SetText(active and L["FINDER_STOP"] or L["FINDER_START"])
	f.button:ClearAllPoints()
	f.zoneButton:ClearAllPoints()
	f.zoneButton:SetShown(not o.compact)
	local compact = o.compact
	f.title:SetShown(not compact)
	f.zone:SetShown(not compact)
	f.compactText:SetShown(compact)
	for _, line in ipairs(f.lines) do
		line.key:SetShown(not compact)
		line.value:SetShown(not compact)
	end
	f.icon:ClearAllPoints()
	if compact then
		f.icon:SetPoint("LEFT", f, "LEFT", 8, 0)
		local first = rows[1]
		f.compactText:ClearAllPoints()
		f.compactText:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)
		local text
		if first then
			text = RowText(first) .. "   |cff" .. COLOR.white .. L["FINDER_YARDS"]:format(first.dist) .. "|r"
		elseif nextZone then
			text = "|cff" .. COLOR.gold .. L["FINDER_NEXT_ZONE"]:format(nextZone.zone or "?") .. "|r   |cff" .. COLOR.white .. L["FINDER_YARDS"]:format(nextZone.dist) .. "|r"
		else
			text = "|cff" .. COLOR.muted .. (zone and L["FINDER_NONE"] or L["FINDER_NO_ZONE"]) .. "|r"
		end
		f.compactText:SetText(text)
		f.button:SetPoint("LEFT", f.compactText, "RIGHT", 8, 0)
		-- Platz für das Schließen-Kreuz (nur im echten Fenster, nicht in der Vorschau).
		f:SetSize(f.compactText:GetStringWidth() + 36 + 70 + (f.close and 20 or 0), 28)
		return
	end
	f:SetSize(250, 44 + 15 * ROWS + 30)
	f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 9, -9)
	f.title:ClearAllPoints()
	f.title:SetPoint("LEFT", f.icon, "RIGHT", 5, 0)
	f.zone:ClearAllPoints()
	f.zone:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -27)
	f.zone:SetPoint("RIGHT", f, "RIGHT", -10, 0)
	if zone then
		f.zone:SetText(L["FINDER_ZONE"]:format(zone, total or 0))
	else
		f.zone:SetText(L["FINDER_NO_ZONE"])
	end
	for i, line in ipairs(f.lines) do
		local row = rows[i]
		if row then
			line.key:SetText((i == 1 and active and "|cff" .. COLOR.gold .. "» |r" or "") .. RowText(row))
			line.value:SetText(L["FINDER_YARDS"]:format(row.dist))
		elseif #rows == 0 and nextZone and i <= 3 then
			-- Leeres Gebiet: Hinweis, nächstes Gebiet und dessen nächste Truhe.
			if i == 1 then
				line.key:SetText("|cff" .. COLOR.muted .. L["FINDER_NONE"] .. "|r")
				line.value:SetText("")
			elseif i == 2 then
				line.key:SetText("|cff" .. COLOR.gold .. (active and "» " or "") .. L["FINDER_NEXT_ZONE"]:format(nextZone.zone or "?") .. "|r")
				line.value:SetText(L["FINDER_YARDS"]:format(nextZone.dist))
			else
				line.key:SetText(RowText(nextZone))
				line.value:SetText("")
			end
		else
			line.key:SetText(i == 1 and zone and ("|cff" .. COLOR.muted .. L["FINDER_NONE"] .. "|r") or "")
			line.value:SetText("")
		end
	end
	f.button:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
	f.zoneButton:SetPoint("RIGHT", f.button, "LEFT", -4, 0)
end

local window

local function CreateWindow()
	local f = CreateFrame("Frame", "ImbueChestFinderWindow", UIParent, TEMPLATE)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	-- Verschieben nur mit Shift, wie beim Taschendiebstahl-Fenster.
	f:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:StartMoving() end end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if self.SetUserPlaced then self:SetUserPlaced(false) end
		SavePosition(self, "finder")
	end)
	f:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then
			opts().compact = not opts().compact
			PickPocket:UpdateFinder()
			if Imbue.RefreshOptions then Imbue:RefreshOptions() end
		end
	end)
	-- Schließen-Kreuz wie bei Blizzard-Fenstern: schließt nur das Fenster, der Pfeil läuft weiter.
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetSize(20, 20)
	close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() PickPocket:ToggleFinderWindow() end)
	f.close = close
	f:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
		GameTooltip:AddLine(L["FINDER_TITLE"], Hex(COLOR.gold))
		GameTooltip:AddLine(L["FINDER_WINDOW_HINT"], 0.2, 1, 0.2, true)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	BuildFace(f)
	RestorePosition(f, "finder", "TOPLEFT", 40, -360)
	return f
end

local function WindowWanted()
	local o = opts()
	if not (PickPocket:IsEnabled() and o.window and o.open and PickPocket.IsRogue()) then return false end
	if o.stealthOnly and not (IsStealthed and IsStealthed()) and not state.active then return false end
	return true
end

-- Steuerung -------------------------------------------------------------------------

-- Ziel neu wählen, Pfeil und Fenster zeichnen; jede Sekunde und nach jeder Änderung.
function PickPocket:UpdateFinder()
	if not Imbue.db then return end
	local list, pos, total = Candidates()
	list = list or {}
	state.rows = list
	if not self:IsEnabled() then state.active = false end
	-- Gewähltes Gebiet (Knopf „Gebiet »“) erreicht: ab hier normale Suche im Gebiet.
	if state.zoneMap and pos and pos.map == state.zoneMap then state.zoneMap, state.zoneSkip = nil, nil end
	if state.zoneMap then
		-- Unterwegs ins gewählte Gebiet: Truhen hier ausblenden, Ziel ist dessen nächste gelbe/orange Truhe.
		list = {}
		state.rows = list
		state.nextZone = NearestZone(GOOD_RANGE, state.zoneMap)
		if not state.nextZone then state.zoneMap, state.zoneSkip = nil, nil end
	end
	-- Im Gebiet nichts mehr offen: Pfeil und Fenster zeigen das nächste Gebiet mit Punkte-Truhen.
	if not state.zoneMap then state.nextZone = (#list == 0) and NearestZone() or nil end
	state.target = state.active and (list[1] or state.nextZone) or nil

	if state.target then
		arrow = arrow or CreateArrow()
		arrow:SetScale(opts().arrowScale or 1)
		local t = state.target
		arrow.zone:SetText(t.zone and L["FINDER_NEXT_ZONE_ARROW"]:format(t.zone) or "")
		arrow.name:ClearAllPoints()
		arrow.name:SetPoint("TOP", t.zone and arrow.zone or arrow.dist, "BOTTOM", 0, -2)
		arrow.name:SetText(RowText(t))
		arrow:Show()
	elseif arrow then
		arrow:Hide()
	end

	if WindowWanted() then
		window = window or CreateWindow()
		DrawFace(window, opts(), list, pos and MapName(pos.map), total, state.active, state.nextZone)
		window:Show()
	elseif window then
		window:Hide()
	end
	if self.UpdateFinderPreviews then self:UpdateFinderPreviews() end
end

function PickPocket:StartFinder()
	state.active, state.stopped = true, false
	self:UpdateFinder()
end

function PickPocket:StopFinder()
	state.active, state.stopped = false, true
	state.zoneMap, state.zoneSkip = nil, nil
	self:UpdateFinder()
end

-- Knopf „Gebiet »“: nächstes Gebiet mit gelben/orangen Truhen wählen und hinführen; jeder weitere Klick
-- nimmt das nächstfernere, nach dem letzten wieder das nächste.
function PickPocket:NextFinderZone()
	state.zoneSkip = state.zoneSkip or {}
	if state.zoneMap then state.zoneSkip[state.zoneMap] = true end
	local best = NearestZone(GOOD_RANGE, nil, state.zoneSkip)
	if not best and next(state.zoneSkip) then
		state.zoneSkip = {}
		best = NearestZone(GOOD_RANGE)
	end
	if not best then
		state.zoneMap, state.zoneSkip = nil, nil
		if UIErrorsFrame then UIErrorsFrame:AddMessage(L["FINDER_NO_GOOD_ZONE"], 1, 0.82, 0) end
	else
		state.zoneMap = best.map
		state.active, state.stopped = true, false
	end
	self:UpdateFinder()
end

function PickPocket:ToggleFinder()
	if state.active then self:StopFinder() else self:StartFinder() end
end

-- Aus JunkboxMap.lua, sobald eine Schlossknacken-Truhe in der Welt geöffnet wird.
function PickPocket:OnChestOpened(pos)
	if pos and HBD and self.ChestSpots then
		for _, spot in ipairs(self.ChestSpots(pos.map)) do
			local dist = HBD:GetZoneDistance(pos.map, pos.x, pos.y, pos.map, spot.x, spot.y)
			if dist and dist <= OPENED_YARDS then state.visited[SpotKey(pos.map, spot)] = GetTime() end
		end
	end
	-- Jede Truhe in der Welt startet die Suche wieder, auch nach „Stopp“ (Sven 2027-01-01); Kassetten im
	-- Inventar lösen das nicht aus (nur GameObject-Beute kommt hier an).
	if not state.active and opts().autoStart then state.active = true end
	-- Fenster geht mit auf (Sven 2027-01-01), auch wenn es vorher zu war.
	opts().open = true
	self:UpdateFinder()
end

function PickPocket.FinderMacroIcon()
	local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	return (getIcon and getIcon(MACRO_ICON_ITEM)) or MACRO_ICON_FALLBACK
end

-- Fenster auf/zu (Aktionsleisten-Symbol); der Pfeil läuft unabhängig davon weiter.
function PickPocket:ToggleFinderWindow()
	opts().open = not opts().open
	self:UpdateFinder()
end

local toggle = CreateFrame("Button", TOGGLE_BUTTON, UIParent)
toggle:Hide()
toggle:SetScript("OnClick", function() PickPocket:ToggleFinderWindow() end)

-- Makro anlegen bzw. auffrischen und auf den Mauszeiger legen, damit es auf eine Aktionsleiste kann.
function PickPocket:PickupFinderMacro()
	if InCombatLockdown() then
		if UIErrorsFrame then UIErrorsFrame:AddMessage(L["FINDER_MACRO_COMBAT"], 1, 0.1, 0.1) end
		return
	end
	local body = "/click " .. TOGGLE_BUTTON
	local MACRO_ICON = PickPocket.FinderMacroIcon()
	local index = GetMacroIndexByName(MACRO_NAME)
	if index and index > 0 then
		EditMacro(index, MACRO_NAME, MACRO_ICON, body)
	else
		local ok, created = pcall(CreateMacro, MACRO_NAME, MACRO_ICON, body, false)
		if not ok or not created or created == 0 then
			if UIErrorsFrame then UIErrorsFrame:AddMessage(L["FINDER_MACRO_FULL"], 1, 0.1, 0.1) end
			return
		end
	end
	PickupMacro(MACRO_NAME)
end

-- Vorschau im Block Truhensuche der Optionen: echte Liste, sonst Beispielzeilen.
PickPocket.finderPreviews = {}

function PickPocket:UpdateFinderPreviews()
	for widget in pairs(self.finderPreviews) do widget:Draw() end
end

local SAMPLE = {
	{ spot = {}, need = 70, dist = 38 },
	{ spot = {}, need = 70, dist = 74 },
	{ spot = {}, need = 1, dist = 112 },
	{ spot = {}, need = 110, dist = 190 },
	{ spot = {}, need = 70, dist = 245 },
}

local AceGUI = LibStub("AceGUI-3.0", true)
if AceGUI then
	local Type, Version = "ImbueChestFinderPreview", 1
	local HEIGHT = 180

	local methods = {
		OnAcquire = function(self)
			self:SetFullWidth(true)
			self.frame:SetHeight(HEIGHT)
			PickPocket.finderPreviews[self] = true
		end,
		OnRelease = function(self) PickPocket.finderPreviews[self] = nil end,
		Draw = function(self)
			local o = opts()
			self.face:SetShown(o.window)
			self.off:SetShown(not o.window)
			if not o.window then return end
			local rows, zone = state.rows, nil
			local pos = PickPocket.PlayerPos()
			if pos then zone = MapName(pos.map) end
			if #rows == 0 then rows, zone = SAMPLE, zone or L["FINDER_SAMPLE_ZONE"] end
			DrawFace(self.face, o, rows, zone, #rows, state.active)
			-- Passt das Fenster nicht in die Spalte, wird es verkleinert gezeigt.
			local scale = o.scale or 1
			local w, h = self.stage:GetWidth() - 8, self.stage:GetHeight() - 8
			local fw, fh = self.face:GetWidth() * scale, self.face:GetHeight() * scale
			if w > 0 and h > 0 and fw > 0 and fh > 0 then
				self.face:SetScale(scale * math.min(1, w / fw, h / fh))
			end
			self.face:ClearAllPoints()
			self.face:SetPoint("CENTER", self.stage, "CENTER", 0, 0)
		end,
		SetText = function(self) self:Draw() end,
		OnWidthSet = function(self) self:Draw() end,
		SetFontObject = function() end,
		SetImage = function() end,
		SetImageSize = function() end,
		SetDisabled = function() end,
	}

	local function Constructor()
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:Hide()
		local caption = Font(frame, "GameFontHighlightSmall", COLOR.muted)
		caption:SetPoint("TOPLEFT", 2, -2)
		caption:SetText(L["Preview"])
		local stage = CreateFrame("Frame", nil, frame)
		stage:SetPoint("TOPLEFT", 0, -16)
		stage:SetPoint("BOTTOMRIGHT", 0, 0)
		if stage.SetClipsChildren then stage:SetClipsChildren(true) end
		local bg = stage:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.18, 0.22, 0.14, 1)
		local face = CreateFrame("Frame", nil, stage, TEMPLATE)
		BuildFace(face)
		-- Nur Anschauung: der Knopf der Vorschau startet nichts.
		face.button:Disable()
		face.zoneButton:Disable()
		local off = Font(stage, "GameFontHighlight", COLOR.muted, "CENTER")
		off:SetPoint("CENTER")
		off:SetText(L["FINDER_PREVIEW_OFF"])
		local widget = { frame = frame, type = Type, stage = stage, face = face, off = off }
		for name, fn in pairs(methods) do widget[name] = fn end
		return AceGUI:RegisterAsWidget(widget)
	end

	AceGUI:RegisterWidgetType(Type, Constructor, Version)
end

-- Das Symbol selbst in den Optionen (Sven 2027-01-01: Symbol statt Knopf): ziehen oder anklicken legt
-- das Makro auf den Mauszeiger, Klick im Spiel schaltet dann das Fenster.
if AceGUI then
	local Type, Version = "ImbueFinderMacroIcon", 1

	local function Constructor()
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:SetHeight(44)
		frame:Hide()
		local button = CreateFrame("Button", nil, frame)
		button:SetSize(36, 36)
		button:SetPoint("LEFT", 4, 0)
		button:RegisterForDrag("LeftButton")
		button:RegisterForClicks("LeftButtonUp")
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		local border = button:CreateTexture(nil, "OVERLAY")
		border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
		border:SetSize(62, 62)
		border:SetPoint("CENTER")
		button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
		local function Pickup() PickPocket:PickupFinderMacro() end
		button:SetScript("OnDragStart", Pickup)
		button:SetScript("OnClick", Pickup)
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(L["FINDER_TITLE"], 1, 1, 1)
			GameTooltip:AddLine(L["FINDER_MACRO_DESC"], 0.8, 0.8, 0.8, true)
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		local label = Font(frame, "GameFontHighlight", COLOR.white)
		label:SetPoint("LEFT", button, "RIGHT", 10, 0)
		label:SetPoint("RIGHT", frame, "RIGHT", -4, 0)
		if label.SetWordWrap then label:SetWordWrap(true) end
		label:SetText(L["FINDER_MACRO_DRAG"])

		local widget = { frame = frame, type = Type }
		widget.OnAcquire = function(self)
			self:SetFullWidth(true)
			icon:SetTexture(PickPocket.FinderMacroIcon())
			self.frame:Show()
		end
		widget.OnRelease = function(self) self.frame:Hide() end
		for _, name in ipairs({ "SetText", "SetFontObject", "SetImage", "SetImageSize", "SetJustifyH", "SetJustifyV", "SetDisabled" }) do
			widget[name] = function() end
		end
		return AceGUI:RegisterAsWidget(widget)
	end

	AceGUI:RegisterWidgetType(Type, Constructor, Version)
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
pcall(watcher.RegisterEvent, watcher, "ZONE_CHANGED_NEW_AREA")
pcall(watcher.RegisterEvent, watcher, "UPDATE_STEALTH")
watcher:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		-- Abstände und Liste jede Sekunde; der Pfeil dreht sich in seinem eigenen OnUpdate.
		C_Timer.NewTicker(1, function()
			if state.active or (window and window:IsShown()) then PickPocket:UpdateFinder() end
		end)
	end
	PickPocket:UpdateFinder()
end)
