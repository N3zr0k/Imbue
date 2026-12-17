local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Statistikfenster im Spiel (ausführlich/kompakt) und seine Tooltip-Zeilen.
local PickPocket = Imbue:GetModule("PickPocket")
local db, FormatMoney = PickPocket.db, PickPocket.FormatMoney
local UI = PickPocket.UI
local BACKDROP, BACKDROP_PLAIN, TEMPLATE, COLOR, Hex, Pane = UI.BACKDROP, UI.BACKDROP_PLAIN, UI.TEMPLATE, UI.COLOR, UI.Hex, UI.Pane
local Font, PerHourText = UI.Font, UI.PerHourText

-- Statistikfenster im Spiel (ausführlich oder kompakt) ---------------------------------

local WINDOW_ROWS = 6

-- Fensterlagen liegen im Profil unter positions[key]; "window" = Statistikfenster.
local function Positions()
	local opts = db()
	opts.positions = opts.positions or {}
	-- Ältere Lage des Statistikfensters (0.1.76/0.1.77) übernehmen.
	if opts.point then
		opts.positions.window = opts.positions.window or opts.point
		opts.point = nil
	end
	return opts.positions
end

local function SavePosition(frame, key)
	local point, _, relPoint, x, y = frame:GetPoint(1)
	Positions()[key] = { point, relPoint, x, y }
end

local function RestorePosition(frame, key, fallbackPoint, fallbackX, fallbackY)
	frame:ClearAllPoints()
	local p = Positions()[key]
	if p then
		frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		frame:SetPoint(fallbackPoint, UIParent, fallbackPoint, fallbackX, fallbackY)
	end
end
PickPocket.RestorePositions = function(self)
	if self.window then RestorePosition(self.window, "window", "TOPLEFT", 40, -200) end
end

-- Zeilen des ausführlichen Statistikfensters; auch für Tooltips, wenn das Fenster aus oder kompakt ist.
local function WindowRows(s)
	local rate = PickPocket.Rate(s)
	return {
		{ L["Successes"], ("%d / %d (%d %%)"):format(s.success, s.attempts, math.floor(rate + 0.5)), COLOR.green },
		{ L["Empty / detected"], ("%d / %d"):format(s.empty, s.detected), COLOR.grey },
		{ L["Gold"], FormatMoney(s.money), COLOR.white },
		{ L["Items"], ("%d (%s)"):format(s.items, FormatMoney(s.itemValue, true)), COLOR.white },
		{ L["Junkboxes"], tostring(s.boxes), COLOR.box },
		{ L["Gold per hour"], PerHourText(s), COLOR.white },
	}
end

-- Volle Sitzungswerte als Tooltip-Zeilen (Svens Wunsch: Fenster aus oder kompakt → Tooltip zeigt alles).
local function AddStatsLines(tooltip)
	local s = PickPocket:GetStats("session")
	tooltip:AddDoubleLine(L["Pick pocket"], PickPocket.FormatDuration(s.stealth), 1, 0.82, 0, 0.6, 0.64, 0.68)
	for _, row in ipairs(WindowRows(s)) do
		local r, g, b = Hex(row[3])
		tooltip:AddDoubleLine(row[1], row[2], 0.81, 0.81, 0.81, r, g, b)
	end
end

-- Inhalt des Statistikfensters; dieselben Teile zeichnet die Vorschau in den Optionen.
local function BuildFace(f)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	Imbue:SetIcon(f.icon)
	f.icon:SetSize(14, 14)
	f.title = Font(f, "GameFontNormal", COLOR.gold)
	f.title:SetText(L["Pick pocket"])
	f.time = Font(f, "GameFontHighlightSmall", COLOR.muted, "RIGHT")
	f.lines = {}
	for i = 1, WINDOW_ROWS do
		local key = Font(f, "GameFontHighlightSmall", COLOR.grey)
		local value = Font(f, "GameFontHighlightSmall", nil, "RIGHT")
		key:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -10 - 16 - 15 * (i - 1))
		value:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10 - 16 - 15 * (i - 1))
		f.lines[i] = { key = key, value = value }
	end
	f.compact = Font(f, "GameFontHighlightSmall")
end

-- Zeichnet das Fenster nach den Einstellungen (Größe, Rahmen, Deckkraft, kompakt).
local function DrawFace(f, opts, s)
	f:SetScale(opts.scale or 1)
	if f.SetBackdrop then
		f:SetBackdrop(opts.border and BACKDROP or BACKDROP_PLAIN)
		f:SetBackdropColor(0.05, 0.05, 0.05, opts.bgAlpha or 0.75)
		if opts.border then f:SetBackdropBorderColor(0.45, 0.4, 0.3) end
	end
	local compact = opts.compact
	f.icon:ClearAllPoints()
	f.title:SetShown(not compact)
	f.time:SetShown(not compact)
	f.compact:SetShown(compact)
	for _, line in ipairs(f.lines) do
		line.key:SetShown(not compact)
		line.value:SetShown(not compact)
	end
	if compact then
		f.icon:SetPoint("LEFT", f, "LEFT", 8, 0)
		f.compact:ClearAllPoints()
		f.compact:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)
		f.compact:SetText(("|cff%s%d/%d|r   |cff%s%s|r   |cff%s%s/h|r"):format(COLOR.green, s.success, s.attempts,
			COLOR.white, FormatMoney(s.money), COLOR.grey, PerHourText(s)))
		f:SetSize(f.compact:GetStringWidth() + 36, 26)
		return
	end
	f:SetSize(230, 32 + 15 * WINDOW_ROWS)
	f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 9, -9)
	f.title:ClearAllPoints()
	f.title:SetPoint("LEFT", f.icon, "RIGHT", 5, 0)
	f.time:ClearAllPoints()
	f.time:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)
	f.time:SetText(PickPocket.FormatDuration(s.stealth))
	local rows = WindowRows(s)
	for i, line in ipairs(f.lines) do
		line.key:SetText(rows[i][1])
		line.value:SetText(rows[i][2])
		line.value:SetTextColor(Hex(rows[i][3]))
	end
end

function PickPocket:CreateStatsWindow()
	local f = CreateFrame("Button", "ImbuePickPocketWindow", UIParent, TEMPLATE)
	Pane(f, 0.75)
	f:SetSize(230, 32 + 15 * WINDOW_ROWS)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	-- Verschieben nur mit Shift, damit ein Klick nicht aus Versehen das Fenster wegzieht.
	f:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:StartMoving() end end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if self.SetUserPlaced then self:SetUserPlaced(false) end
		SavePosition(self, "window")
	end)
	f:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			db().compact = not db().compact
			PickPocket:UpdateStatsWindow()
			Imbue:RefreshOptions()
		else
			PickPocket:ToggleMainWindow()
		end
	end)
	f:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
		if db().compact then
			AddStatsLines(GameTooltip)
			GameTooltip:AddLine(" ")
		else
			GameTooltip:AddLine(L["Pick pocket"], Hex(COLOR.gold))
		end
		GameTooltip:AddLine(L["PP_WINDOW_HINT"], 0.2, 1, 0.2, true)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)

	BuildFace(f)
	self.window = f
	RestorePosition(f, "window", "TOPLEFT", 40, -200)
	return f
end

function PickPocket:WindowWanted()
	local opts = db()
	if not (opts.enabled and opts.window and PickPocket.IsRogue()) then return false end
	if opts.stealthOnly and not (IsStealthed and IsStealthed()) then return false end
	return true
end

function PickPocket:UpdateStatsWindow()
	if not Imbue.db or not self:WindowWanted() then
		if self.window then self.window:Hide() end
		return
	end
	local f = self.window or self:CreateStatsWindow()
	DrawFace(f, db(), self:GetStats("session"))
	f:Show()
end

-- Schleichen ein/aus blendet das Fenster bei „nur im Schleichen“ um; nach dem Login erstmals zeigen.
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
pcall(watcher.RegisterEvent, watcher, "UPDATE_STEALTH")
watcher:SetScript("OnEvent", function() PickPocket:UpdateStatsWindow() end)

-- Für die übrigen Taschendiebstahl-Dateien.
UI.AddStatsLines = AddStatsLines
UI.BuildFace = BuildFace
UI.DrawFace = DrawFace
