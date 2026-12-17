local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Gemeinsame Bausteine der Taschendiebstahl-Anzeigen: Farben, Schrift, Kacheln, Tabellen,
-- Diagramm und die Ansicht (Kacheln + Diagramm + Verlauf + Zeitraum-Reiter). Die übrigen Dateien
-- holen sich diese Bausteine über PickPocket.UI.
local PickPocket = Imbue:GetModule("PickPocket")
local FormatMoney, FormatNumber = PickPocket.FormatMoney, PickPocket.FormatNumber
local UI = {}
PickPocket.UI = UI

local BACKDROP = {
	bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
-- Statistikfenster ohne Rahmen (Svens Option): gleicher Grund, kein Rand.
local BACKDROP_PLAIN = {
	bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
	tile = true, tileSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
local TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil

local COLOR = { gold = "ffd100", green = "5fff4f", red = "ff6b5a", white = "ffffff", grey = "cfcfcf", muted = "9aa3ad", box = "1eff00", lock = "4fc3ff", lockValue = "2f7fa8" }

local Hex = Imbue.Hex

-- Farben und Namen je Quelle (Filter Taschendiebstahl/Schlossknacken, Sven 2026-12-08).
local SOURCE_COLOR = {
	pickpocket = { money = COLOR.gold, value = COLOR.muted },
	lockpick = { money = COLOR.lock, value = COLOR.lockValue },
}
local SOURCE_NAME = { pickpocket = "Pick pocket", lockpick = "Lockpicking" }

-- Kleines Quellensymbol als Textmarke (Beutel bzw. Diebeswerkzeug).
local function SourceTag(src)
	return ("|T%s:14:14:0:0:64:64:5:59:5:59|t"):format(tostring(PickPocket.SourceIcon(src)))
end

local function Pane(frame, alpha)
	if not frame.SetBackdrop then return end
	frame:SetBackdrop(BACKDROP)
	frame:SetBackdropColor(0.05, 0.05, 0.05, alpha or 0.8)
	frame:SetBackdropBorderColor(0.45, 0.4, 0.3)
end

local function Font(parent, template, color, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
	if color then fs:SetTextColor(Hex(color)) end
	fs:SetJustifyH(justify or "LEFT")
	if fs.SetWordWrap then fs:SetWordWrap(false) end
	return fs
end

local function QualityColor(quality)
	local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
	if c and c.hex then return (c.hex:gsub("^|c", "")) end
	return "ffffffff"
end

local function PerHourText(stats)
	local value = PickPocket.PerHour(stats)
	return value and FormatMoney(value, true) or "—"
end

local SCOPE_LABEL = { session = "Session", char = "Character", account = "Account" }

-- Kacheln (Wert groß, Beschriftung darüber, Zusatz darunter) ---------------------------

local function CreateTiles(parent, columns, count, tileHeight)
	local tiles = { frames = {}, columns = columns, height = tileHeight }
	for i = 1, count do
		local tile = CreateFrame("Frame", nil, parent, TEMPLATE)
		Pane(tile, 0.6)
		tile:SetHeight(tileHeight)
		tile.label = Font(tile, "GameFontNormalSmall", COLOR.muted)
		tile.label:SetPoint("TOPLEFT", 9, -7)
		tile.value = Font(tile, "GameFontHighlightLarge")
		tile.value:SetPoint("TOPLEFT", tile.label, "BOTTOMLEFT", 0, -3)
		tile.sub = Font(tile, "GameFontHighlightSmall", COLOR.muted)
		tile.sub:SetPoint("TOPLEFT", tile.value, "BOTTOMLEFT", 0, -2)
		tile.sub:SetPoint("RIGHT", tile, "RIGHT", -6, 0)
		-- Optionaler Tooltip (tile.tip = { {links, rechts}, ... }), z. B. Aufteilung nach Quelle.
		tile:EnableMouse(true)
		tile:SetScript("OnEnter", function(self)
			if not self.tip then return end
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:AddLine(self.label:GetText(), 1, 0.82, 0)
			for _, line in ipairs(self.tip) do GameTooltip:AddDoubleLine(line[1], line[2], 1, 1, 1, 1, 1, 1) end
			GameTooltip:Show()
		end)
		tile:SetScript("OnLeave", function() GameTooltip:Hide() end)
		tiles.frames[i] = tile
	end
	-- Breite folgt dem Elternrahmen (Optionsseite ist unterschiedlich breit).
	function tiles:Layout(width, top)
		local gap = 6
		local w = (width - gap * (self.columns - 1)) / self.columns
		-- Alle Kacheln so hoch wie die höchste (Sven 2026-12-08: Zusatzzeile ragte unten heraus).
		local height = tileHeight
		for _, tile in ipairs(self.frames) do
			local sub = tile.sub:GetText() ~= nil and tile.sub:GetText() ~= "" and (tile.sub:GetStringHeight() + 2) or 0
			local need = 7 + tile.label:GetStringHeight() + 3 + tile.value:GetStringHeight() + sub + 8
			height = math.max(height, math.ceil(need))
		end
		self.height = height
		for i, tile in ipairs(self.frames) do
			tile:SetHeight(height)
			local col, row = (i - 1) % self.columns, math.floor((i - 1) / self.columns)
			tile:ClearAllPoints()
			tile:SetPoint("TOPLEFT", parent, "TOPLEFT", col * (w + gap), top - row * (self.height + gap))
			tile:SetWidth(w)
		end
		return math.ceil(#self.frames / self.columns) * (self.height + gap)
	end
	function tiles:Set(i, label, value, color, sub)
		local tile = self.frames[i]
		tile.label:SetText(label)
		tile.value:SetText(value)
		tile.value:SetTextColor(Hex(color or COLOR.white))
		tile.sub:SetText(sub or "")
		tile.tip = nil
	end
	return tiles
end

-- Aufteilung nach Quelle als Zusatzzeile: „[Beutel] 3g  [Werkzeug] 1g“.
local function SplitText(split, format)
	local parts = {}
	for _, part in ipairs(split) do parts[#parts + 1] = SourceTag(part.src) .. " " .. format(part.stats) end
	return table.concat(parts, "   ")
end

local function FillTiles(tiles, stats, scope, full, split)
	local rate = PickPocket.Rate(stats)
	if full then
		local since = scope == "session" and PickPocket.FormatDuration(stats.stealth) .. " " .. L["stealthed"]
			or scope == "char" and L["since %s"]:format(date("%d.%m.%Y", stats.since))
			or L["%d characters"]:format(#PickPocket:GetCharacters())
		tiles:Set(1, L["Attempts"], FormatNumber(stats.attempts), COLOR.white, since)
		tiles:Set(2, L["Successes"], FormatNumber(stats.success), COLOR.green, ("%d %%"):format(math.floor(rate + 0.5)))
		tiles:Set(3, L["Empty"], FormatNumber(stats.empty), COLOR.grey, L["PP_EMPTY_SUB"])
		tiles:Set(4, L["Detected"], FormatNumber(stats.detected), COLOR.red, L["PP_DETECTED_SUB"])
		tiles:Set(5, L["Gold"], FormatMoney(stats.money), COLOR.white, L["Cash"])
		tiles:Set(6, L["Items"], FormatNumber(stats.items), COLOR.white, L["PP_BOXES_SUB"]:format(stats.boxes))
		tiles:Set(7, L["Loot value"], FormatMoney(stats.itemValue), COLOR.white, L["PP_VALUE_SUB"])
		tiles:Set(8, L["Gold per hour"], PerHourText(stats), COLOR.white, L["PP_PERHOUR_SUB"])
	else
		tiles:Set(1, L["Successes / attempts"], ("%s / %s"):format(FormatNumber(stats.success), FormatNumber(stats.attempts)), COLOR.green, ("%d %%"):format(math.floor(rate + 0.5)))
		-- Beide Quellen gewählt: Ertrag und Gegenstände zeigen, woher sie kommen.
		local moneySub = split and SplitText(split, function(s) return FormatMoney(s.money, true) end)
		local itemsSub = split and SplitText(split, function(s) return FormatNumber(s.items) end) or L["PP_BOXES_SUB"]:format(stats.boxes)
		tiles:Set(2, L["Gold"], FormatMoney(stats.money), COLOR.white, moneySub)
		tiles:Set(3, L["Items"], FormatNumber(stats.items), COLOR.white, itemsSub)
		tiles:Set(4, L["Gold per hour"], PerHourText(stats), COLOR.white)
		-- Maus über „Erfolge / Versuche“: je Quelle aufgeteilt (Sven 2026-12-09).
		if split then
			local tip = {}
			for _, part in ipairs(split) do
				local s = part.stats
				tip[#tip + 1] = { SourceTag(part.src) .. " " .. L[SOURCE_NAME[part.src]],
					("%s / %s  (%d %%)"):format(FormatNumber(s.success), FormatNumber(s.attempts), math.floor(PickPocket.Rate(s) + 0.5)) }
			end
			tiles.frames[1].tip = tip
		end
	end
end

-- Prüft, ob der Client eine Blizzard-Vorlage kennt (nicht jeder Client hat jede Vorlage).
local function HasTemplate(name)
	if C_XMLUtil and C_XMLUtil.GetTemplateInfo then
		return C_XMLUtil.GetTemplateInfo(name) ~= nil
	end
	return false
end

-- Tabelle mit festen Spalten: cols = { {title, width|nil (Rest), justify} } -----------------
-- Zeilen in Blizzards scrollbarer Liste (WowScrollBoxList + MinimalScrollBar wie die Rezeptliste),
-- damit lange Verläufe nicht aus dem Rahmen ragen (Sven 2026-12-08). Ohne die Vorlagen: einfacher
-- ScrollFrame mit Mausrad.

local ROW_H = 16

-- Spaltenlage: feste Spalten rechts, die erste nimmt den Rest.
local function ColumnLayout(cols, width)
	local fixed = 0
	for _, col in ipairs(cols) do fixed = fixed + (col[2] or 0) end
	local out, x = {}, 0
	for i, col in ipairs(cols) do
		local w = col[2] or math.max(40, width - fixed - 6 * (#cols - 1))
		out[i] = { x = x, w = w }
		x = x + w + 6
	end
	return out
end

-- Hervorhebung wie die gewählte Zeile in Blizzards Rezeptliste (Atlas Professions_Recipe_Active),
-- entsättigt und in der Farbe des Diagramms eingefärbt.
local function CreateMark(row)
	local mark = row:CreateTexture(nil, "BACKGROUND")
	if not (mark.SetAtlas and pcall(mark.SetAtlas, mark, "Professions_Recipe_Active")) then
		mark:SetTexture("Interface\\Buttons\\WHITE8X8")
		mark.plain = true
	end
	mark:SetPoint("TOPLEFT", -5, 1)
	mark:SetPoint("BOTTOMRIGHT", 5, -1)
	mark:Hide()
	return mark
end

local function ShowMark(mark, on, hex)
	if on then
		local r, g, b = Hex(hex or COLOR.gold)
		if mark.plain then
			mark:SetVertexColor(r, g, b, 0.25)
		else
			if mark.SetDesaturated then mark:SetDesaturated(true) end
			mark:SetVertexColor(r, g, b, 1)
		end
	end
	mark:SetShown(on and true or false)
end

local function CreateTable(parent, title, cols)
	local t = CreateFrame("Frame", nil, parent, TEMPLATE)
	Pane(t, 0.6)
	t.title = Font(t, "GameFontNormal", COLOR.gold)
	t.title:SetPoint("TOPLEFT", 9, -8)
	t.title:SetText(title)
	t.cols, t.data = cols, {}
	t.head = {}
	for i, col in ipairs(cols) do
		t.head[i] = Font(t, "GameFontHighlightSmall", COLOR.muted, col[3] or "LEFT")
		t.head[i]:SetHeight(14)
		t.head[i]:SetText(col[1])
	end
	t.empty = Font(t, "GameFontHighlightSmall", COLOR.muted)
	t.empty:SetPoint("TOPLEFT", 9, -44)
	t.empty:SetText(L["No entries yet"])

	-- Zeile füllen (für ScrollBox-Zeilen und Ersatz gleich).
	local function SetupRow(row, data)
		if not row.cells then
			row.cells = {}
			for i, col in ipairs(cols) do row.cells[i] = Font(row, "GameFontHighlightSmall", nil, col[3] or "LEFT") end
			row.mark = CreateMark(row)
		end
		local layout = ColumnLayout(cols, row:GetWidth() > 0 and row:GetWidth() or (t:GetWidth() - 30))
		for i, cell in ipairs(row.cells) do
			cell:ClearAllPoints()
			cell:SetPoint("LEFT", row, "LEFT", layout[i].x, 0)
			cell:SetWidth(layout[i].w)
			cell:SetText(data[i] or "")
			cell:SetTextColor(Hex(data.colors and data.colors[i] or COLOR.white))
		end
		row.data = data
		ShowMark(row.mark, t.match and data.entry and t.match(data.entry), t.hex)
	end

	local box, bar
	if HasTemplate("WowScrollBoxList") and HasTemplate("MinimalScrollBar") and ScrollUtil and CreateScrollBoxListLinearView then
		box = CreateFrame("Frame", nil, t, "WowScrollBoxList")
		bar = CreateFrame("EventFrame", nil, t, "MinimalScrollBar")
		box:SetPoint("TOPLEFT", t, "TOPLEFT", 9, -42)
		box:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -20, 8)
		bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 4, 0)
		bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 4, 0)
		local view = CreateScrollBoxListLinearView()
		view:SetElementExtent(ROW_H)
		view:SetElementInitializer("Frame", function(row, data) SetupRow(row, data) end)
		ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
		-- Leiste nur bei Bedarf (wie Blizzard).
		if ScrollUtil.AddManagedScrollBarVisibilityBehavior then
			pcall(ScrollUtil.AddManagedScrollBarVisibilityBehavior, box, bar)
		end
		t.box = box
	else
		-- Ersatz: ScrollFrame mit allen Zeilen, Mausrad scrollt.
		local scroll = CreateFrame("ScrollFrame", nil, t)
		scroll:SetPoint("TOPLEFT", t, "TOPLEFT", 9, -42)
		scroll:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -9, 8)
		local content = CreateFrame("Frame", nil, scroll)
		content:SetSize(1, 1)
		scroll:SetScrollChild(content)
		scroll:EnableMouseWheel(true)
		scroll:SetScript("OnMouseWheel", function(self, delta)
			local max = math.max(0, content:GetHeight() - self:GetHeight())
			self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - delta * ROW_H * 3)))
		end)
		t.scroll, t.content, t.plainRows = scroll, content, {}
	end

	local function Layout(self)
		local layout = ColumnLayout(self.cols, self:GetWidth() - 18 - (self.box and 11 or 0))
		for i, cell in ipairs(self.head) do
			cell:ClearAllPoints()
			cell:SetPoint("TOPLEFT", self, "TOPLEFT", 9 + layout[i].x, -26)
			cell:SetWidth(layout[i].w)
		end
	end
	t:SetScript("OnSizeChanged", function(self)
		Layout(self)
		if self.box then
			self.box:ForEachFrame(function(row) SetupRow(row, row.data) end)
		elseif self.content then
			self:Fill(self.data)
		end
	end)

	-- match(entry) -> true: Zeile hervorheben; nil = alle aus.
	function t:Highlight(match, hex)
		self.match, self.hex = match, hex
		local function Apply(row)
			if row.mark and row.data then ShowMark(row.mark, match and row.data.entry and match(row.data.entry), hex) end
		end
		-- Erste passende Zeile in Sicht holen, falls sie gerade nicht zu sehen ist.
		if match and self.box and self.box.ScrollToElementDataIndex then
			for i, data in ipairs(self.data) do
				if data.entry and match(data.entry) then
					local align = ScrollBoxConstants and ScrollBoxConstants.AlignNearest
					pcall(self.box.ScrollToElementDataIndex, self.box, i, align)
					break
				end
			end
		end
		if self.box then self.box:ForEachFrame(Apply) else for _, row in ipairs(self.plainRows or {}) do Apply(row) end end
	end

	function t:Fill(rows)
		self.data = rows
		self.match = nil
		self.empty:SetShown(#rows == 0)
		if self.box then
			local provider = CreateDataProvider(rows)
			local retain = ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition
			self.box:SetDataProvider(provider, retain)
			return
		end
		local width = self.scroll:GetWidth()
		self.content:SetSize(math.max(width, 1), math.max(#rows * ROW_H, 1))
		for i, data in ipairs(rows) do
			local row = self.plainRows[i]
			if not row then
				row = CreateFrame("Frame", nil, self.content)
				row:SetHeight(ROW_H)
				self.plainRows[i] = row
			end
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -(i - 1) * ROW_H)
			row:SetWidth(width)
			row:Show()
			SetupRow(row, data)
		end
		for i = #rows + 1, #self.plainRows do self.plainRows[i]:Hide() end
	end
	Layout(t)
	return t
end

-- Obergrenze der Listenzeilen (die Liste scrollt; Verlauf kann tausende Einträge haben).
local LIST_ROWS = 500
local CHART_H = 210
local DAYS = 14
-- Längere Lücke zwischen zwei Diebstählen gilt im Sitzungsdiagramm als Pause (Sekunden).
local PAUSE = 300

local RESULT_TEXT = { empty = "PP_LOG_EMPTY", detected = "PP_DETECTED", failed = "PP_LOCK_FAILED", opened = "PP_NOTHING" }

-- Diagramm (Svens Mockup TD-Graph) --------------------------------------------------
-- Sitzung: Gold kumuliert als Linie, entdeckte Versuche als rote Punkte, Pausen schattiert.
-- Charakter/Konto: Balken der letzten 14 Tage, Gold + Händlerwert gestapelt, Tooltip je Tag.

local function Take(pool, make)
	pool.n = pool.n + 1
	local obj = pool[pool.n]
	if not obj then
		obj = make()
		pool[pool.n] = obj
	end
	obj:Show()
	return obj
end

local function Release(pool)
	for i = 1, #pool do pool[i]:Hide() end
	pool.n = 0
end

local function SetColor(texture, hex, alpha)
	local r, g, b = Hex(hex)
	texture:SetColorTexture(r, g, b, alpha or 1)
end

-- Farbfeld für die Legende; die Spielschrift kennt kein „■“ (zeigte leere Kästchen).
local function Swatch(hex)
	return ("|TInterface\\Buttons\\WHITE8X8:9:9:0:0:8:8:0:8:0:8:%d:%d:%d|t"):format(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
end

local function CreateChart(parent)
	local c = CreateFrame("Frame", nil, parent, TEMPLATE)
	Pane(c, 0.6)
	c:SetHeight(CHART_H)
	c.title = Font(c, "GameFontNormal", COLOR.gold)
	c.title:SetPoint("TOPLEFT", 9, -8)
	c.legend = Font(c, "GameFontHighlightSmall", COLOR.muted, "RIGHT")
	c.legend:SetPoint("TOPRIGHT", -10, -10)
	local plot = CreateFrame("Frame", nil, c)
	plot:SetPoint("TOPLEFT", 70, -34)
	plot:SetPoint("BOTTOMRIGHT", -14, 24)
	c.plot = plot
	c.grid = {}
	for i = 1, 3 do
		local line = plot:CreateTexture(nil, "BACKGROUND")
		line:SetColorTexture(1, 1, 1, i == 1 and 0.25 or 0.08)
		line:SetHeight(1)
		c.grid[i] = line
	end
	c.yTop = Font(c, "GameFontHighlightSmall", COLOR.muted, "RIGHT")
	c.yTop:SetPoint("RIGHT", plot, "TOPLEFT", -6, 0)
	c.yMid = Font(c, "GameFontHighlightSmall", COLOR.muted, "RIGHT")
	c.yMid:SetPoint("RIGHT", plot, "LEFT", -6, 0)
	c.empty = Font(c, "GameFontHighlight", COLOR.muted, "CENTER")
	c.empty:SetPoint("CENTER", plot, "CENTER")
	c.empty:SetText(L["PP_CHART_EMPTY"])
	c.lines, c.dots, c.shades, c.bars, c.labels, c.fills, c.hits = { n = 0 }, { n = 0 }, { n = 0 }, { n = 0 }, { n = 0 }, { n = 0 }, { n = 0 }
	return c
end

local function ChartReset(c)
	for _, pool in ipairs({ c.lines, c.dots, c.shades, c.bars, c.labels, c.fills, c.hits }) do Release(pool) end
	local h = c.plot:GetHeight()
	for i, line in ipairs(c.grid) do
		line:ClearAllPoints()
		line:SetPoint("BOTTOMLEFT", c.plot, "BOTTOMLEFT", 0, (i - 1) * h / 2)
		line:SetPoint("BOTTOMRIGHT", c.plot, "BOTTOMRIGHT", 0, (i - 1) * h / 2)
	end
end

-- point: "TOP" (mittig unter x), "TOPLEFT" (beginnt bei x) oder "TOPRIGHT" (endet bei x), damit
-- die erste und letzte Uhrzeit im Rahmen bleiben (Svens Screenshot 0.1.87).
local function AxisLabel(c, text, x, point)
	local label = Take(c.labels, function() return Font(c, "GameFontHighlightSmall", COLOR.muted, "CENTER") end)
	label:ClearAllPoints()
	label:SetPoint(point or "TOP", c.plot, "BOTTOMLEFT", x, -5)
	label:SetText(text)
end

local function YAxis(c, max)
	c.yTop:SetText(FormatMoney(max, true))
	c.yMid:SetText(FormatMoney(math.floor(max / 2), true))
end

-- Runde Punkte (Sven 2026-12-08): weiße Kreisfläche aus dem Client, eingefärbt.
local DOT_TEXTURE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

local function Dot(c, x, y, hex, size)
	local dot = Take(c.dots, function() return c.plot:CreateTexture(nil, "OVERLAY") end)
	dot:SetTexture(DOT_TEXTURE)
	dot:SetVertexColor(Hex(hex))
	dot:SetSize(size, size)
	dot:ClearAllPoints()
	dot:SetPoint("CENTER", c.plot, "BOTTOMLEFT", x, y)
end

-- Maus über einem Punkt (Sven 2026-12-08): Werte im Tooltip, die Einträge dieses Punktes in der
-- Liste darunter hervorheben. Liegen Punkte enger als HIT_SIZE, gehören sie zusammen.
local HIT_SIZE = 8
local MAX_TIP = 8

local function HitEnter(hit)
	local c = hit.chart
	GameTooltip:SetOwner(hit, "ANCHOR_RIGHT")
	GameTooltip:AddLine(date("%d.%m. %H:%M", hit.entries[1].ts), 1, 0.82, 0)
	if hit.multi then GameTooltip:AddLine(SourceTag(hit.src) .. " " .. L[SOURCE_NAME[hit.src]], 1, 1, 1) end
	for i, e in ipairs(hit.entries) do
		if i > MAX_TIP then
			GameTooltip:AddLine(("+%d"):format(#hit.entries - MAX_TIP), 0.6, 0.6, 0.6)
			break
		end
		local bad = e.result == "detected" or e.result == "failed"
		local loot = e.loot or L[RESULT_TEXT[e.result] or "PP_LOG_EMPTY"]
		local lr, lg, lb = Hex(bad and COLOR.red or COLOR.muted)
		GameTooltip:AddDoubleLine(("%s %s"):format(date("%H:%M", e.ts), e.mob or "?"), (e.money or 0) > 0 and FormatMoney(e.money, true) or "—", 1, 1, 1, 1, 1, 1)
		GameTooltip:AddLine("   " .. loot, lr, lg, lb)
	end
	GameTooltip:AddDoubleLine(L["PP_CHART_TOTAL"], FormatMoney(hit.sum, true), 1, 0.82, 0, 1, 1, 1)
	GameTooltip:Show()
	if c.onHover then
		local set = {}
		for _, e in ipairs(hit.entries) do set[e] = true end
		c.onHover(function(e) return set[e] end, hit.color)
	end
end

local function HitLeave()
	GameTooltip:Hide()
end

local function Hit(c, x, y, info)
	local hit = Take(c.hits, function()
		local f = CreateFrame("Frame", nil, c.plot)
		f:SetSize(HIT_SIZE + 4, HIT_SIZE + 4)
		f:EnableMouse(true)
		f:SetScript("OnEnter", HitEnter)
		f:SetScript("OnLeave", function(self)
			HitLeave()
			if self.chart.onHover then self.chart.onHover(nil) end
		end)
		return f
	end)
	hit.chart = c
	for k, v in pairs(info) do hit[k] = v end
	hit:SetFrameLevel(c.plot:GetFrameLevel() + 5)
	hit:ClearAllPoints()
	hit:SetPoint("CENTER", c.plot, "BOTTOMLEFT", x, y)
end

-- Fläche unter der Linie mit Verlauf nach unten (Sven 2026-12-08): schmale senkrechte Streifen,
-- oben halb deckend in der Linienfarbe, unten durchsichtig.
local FILL_STEP = 2
local FILL_ALPHA = 0.3

local function FillColumn(c, x, height, hex, alpha)
	local tex = Take(c.fills, function() return c.plot:CreateTexture(nil, "BORDER", nil, 1) end)
	local r, g, b = Hex(hex)
	tex:SetColorTexture(1, 1, 1, 1)
	local ok = CreateColor and tex.SetGradient and pcall(tex.SetGradient, tex, "VERTICAL", CreateColor(r, g, b, 0), CreateColor(r, g, b, alpha))
	if not ok then
		if tex.SetGradientAlpha then
			tex:SetGradientAlpha("VERTICAL", r, g, b, 0, r, g, b, alpha)
		else
			tex:SetColorTexture(r, g, b, alpha / 2)
		end
	end
	tex:ClearAllPoints()
	tex:SetPoint("BOTTOMLEFT", c.plot, "BOTTOMLEFT", x, 0)
	tex:SetSize(FILL_STEP, math.max(height, 0.01))
	tex:SetShown(height > 0.5)
end

-- coords = { {x, y}, ... } zeitlich sortiert; Höhe je Streifen linear dazwischen.
local function FillArea(c, coords, hex, alpha)
	if #coords < 2 then return end
	local k = 1
	for x = coords[1][1], coords[#coords][1] - FILL_STEP / 2, FILL_STEP do
		while k < #coords - 1 and coords[k + 1][1] <= x do k = k + 1 end
		local a, b = coords[k], coords[k + 1]
		local span = b[1] - a[1]
		local y = span > 0 and (a[2] + (b[2] - a[2]) * (x + FILL_STEP / 2 - a[1]) / span) or b[2]
		FillColumn(c, x, math.max(math.min(y, math.max(a[2], b[2])), 0), hex, alpha)
	end
end

-- series = { { src, log } }: je Quelle eine Linie (Gold kumuliert) in gemeinsamer Zeitachse.
local function DrawSession(c, series, since)
	c.title:SetText(L["PP_CHART_SESSION"])
	local legend = {}
	for _, serie in ipairs(series) do
		local name = #series > 1 and L[SOURCE_NAME[serie.src]] or L["Gold"]
		legend[#legend + 1] = ("%s %s"):format(Swatch(SOURCE_COLOR[serie.src].money), name)
	end
	-- Rote Punkte: entdeckt (Taschendiebstahl) bzw. abgebrochen (Schlossknacken).
	local marks = {}
	for _, serie in ipairs(series) do
		marks[#marks + 1] = L[serie.src == "lockpick" and "PP_LOCK_FAILED" or "PP_CHART_DETECTED"]
	end
	legend[#legend + 1] = ("%s %s"):format(Swatch(COLOR.red), table.concat(marks, "/"))
	legend[#legend + 1] = ("%s %s"):format(Swatch("555555"), L["PP_CHART_PAUSE"])
	c.legend:SetText(table.concat(legend, "   "))
	-- Der Verlauf steht neueste zuerst; für die Linien in zeitliche Reihenfolge bringen.
	local t0, t1, max, all = nil, nil, 1, {}
	for _, serie in ipairs(series) do
		local points, total = {}, 0
		for _, e in ipairs(serie.log) do
			if not e.ts or e.ts < since then break end
			table.insert(points, 1, e)
			total = total + (e.money or 0)
			all[#all + 1] = e.ts
		end
		serie.points = points
		max = math.max(max, total)
		if #points > 0 then
			t0 = math.min(t0 or points[1].ts, points[1].ts)
			t1 = math.max(t1 or points[#points].ts, points[#points].ts)
		end
	end
	c.empty:SetShown(t0 == nil)
	if not t0 then
		c.yTop:SetText("")
		c.yMid:SetText("")
		return
	end
	t1 = math.max(t1, t0 + 60)
	if max > 1 then YAxis(c, max) else c.yTop:SetText(""); c.yMid:SetText("") end
	local w, h = c.plot:GetWidth(), c.plot:GetHeight()
	local function X(t) return (t - t0) / (t1 - t0) * w end
	-- Pausen über alle Quellen gemeinsam schattieren.
	table.sort(all)
	for i = 2, #all do
		if all[i] - all[i - 1] > PAUSE then
			local shade = Take(c.shades, function() return c.plot:CreateTexture(nil, "BORDER") end)
			shade:SetColorTexture(1, 1, 1, 0.06)
			shade:ClearAllPoints()
			shade:SetPoint("TOPLEFT", c.plot, "TOPLEFT", X(all[i - 1]), 0)
			shade:SetPoint("BOTTOMRIGHT", c.plot, "BOTTOMLEFT", X(all[i]), 0)
		end
	end
	for _, serie in ipairs(series) do
		local color = SOURCE_COLOR[serie.src].money
		local sum, px, py, coords = 0, nil, nil, {}
		local group, groups = nil, {}
		-- Linien auf ganze Bildschirmpixel legen und genau 1 Pixel dick (Sven 2026-12-09: waagerechte
		-- Stücke, z. B. bei Schlossknacken, wirkten auf halben Pixeln doppelt so dick). 1 px über
		-- dem Boden, damit sie nicht mit der unteren Gitterlinie verschmelzen.
		local scale = c.plot:GetEffectiveScale()
		local function Snap(v)
			if PixelUtil and PixelUtil.GetNearestPixelSize then return PixelUtil.GetNearestPixelSize(v, scale) end
			return math.floor(v + 0.5)
		end
		local thickness = PixelUtil and PixelUtil.GetNearestPixelSize and PixelUtil.GetNearestPixelSize(1, scale, 1) or 1
		local lift = Snap(1)
		for _, e in ipairs(serie.points) do
			sum = sum + (e.money or 0)
			local x, y = Snap(X(e.ts)), Snap(sum / max * (h - lift)) + lift
			coords[#coords + 1] = { x, y }
			if px and c.plot.CreateLine then
				local line = Take(c.lines, function() return c.plot:CreateLine(nil, "ARTWORK") end)
				SetColor(line, color)
				line:SetThickness(thickness)
				line:SetStartPoint("BOTTOMLEFT", c.plot, px, py)
				line:SetEndPoint("BOTTOMLEFT", c.plot, x, y)
			end
			-- Jeder Versuch als Punkt; entdeckt/abgebrochen rot.
			local bad = e.result == "detected" or e.result == "failed"
			Dot(c, x, y, bad and COLOR.red or color, bad and 6 or 4)
			-- Mausfläche: nahe beieinander liegende Punkte teilen sich eine.
			local last = group
			if last and math.abs(x - last.x) < HIT_SIZE and math.abs(y - last.y) < HIT_SIZE then
				last.entries[#last.entries + 1] = e
				last.sum, last.lx, last.ly = sum, x, y
			else
				group = { x = x, y = y, lx = x, ly = y, entries = { e }, sum = sum }
				groups[#groups + 1] = group
			end
			px, py = x, y
		end
		for _, g in ipairs(groups) do
			-- Tooltip neueste zuerst wie die Liste.
			local list = {}
			for i = #g.entries, 1, -1 do list[#list + 1] = g.entries[i] end
			Hit(c, g.lx, g.ly, { entries = list, sum = g.sum, color = color, src = serie.src, multi = #series > 1 })
		end
		-- Bei zwei Quellen die Flächen schwächer, damit beide sichtbar bleiben.
		-- Linie und Verlauf für jede Quelle gleich (Sven 2026-12-09), auch ohne Ertrag.
		FillArea(c, coords, color, #series > 1 and FILL_ALPHA * 0.6 or FILL_ALPHA)
	end
	AxisLabel(c, date("%H:%M", t0), 0, "TOPLEFT")
	AxisLabel(c, date("%H:%M", t1), w, "TOPRIGHT")
end

local function DayStart(offset)
	local d = date("*t")
	return time({ year = d.year, month = d.month, day = d.day - offset, hour = 0 })
end

local function BarEnter(bar)
	local day = bar.day
	GameTooltip:SetOwner(bar, "ANCHOR_RIGHT")
	GameTooltip:AddLine(date("%d.%m.%Y", day.start), 1, 0.82, 0)
	if bar.multi then GameTooltip:AddLine(SourceTag(bar.src) .. " " .. L[SOURCE_NAME[bar.src]], 1, 1, 1) end
	GameTooltip:AddDoubleLine(L["Gold"], FormatMoney(day.money, true), 1, 1, 1, 1, 1, 1)
	GameTooltip:AddDoubleLine(L["PP_VALUE_LONG"], FormatMoney(day.value, true), 1, 1, 1, 1, 1, 1)
	GameTooltip:AddDoubleLine(L["Attempts"], FormatNumber(day.attempts), 1, 1, 1, 1, 1, 1)
	if bar.src == "lockpick" then
		GameTooltip:AddDoubleLine(L["PP_LOCK_FAILED"], FormatNumber(day.detected), 1, 1, 1, 1, 1, 1)
	else
		GameTooltip:AddDoubleLine(L["PP_CHART_DETECTED"], FormatNumber(day.detected), 1, 1, 1, 1, 1, 1)
	end
	GameTooltip:Show()
end

local function CountDays(logs)
	local days = {}
	for i = 1, DAYS do
		days[i] = { start = DayStart(DAYS - i), money = 0, value = 0, attempts = 0, detected = 0 }
	end
	local first = days[1].start
	for _, log in ipairs(logs) do
		for _, e in ipairs(log) do
			if not e.ts or e.ts < first then break end
			-- Tag suchen (von hinten, die meisten Einträge sind jung).
			for i = DAYS, 1, -1 do
				local day = days[i]
				if e.ts >= day.start then
					day.money = day.money + (e.money or 0)
					day.value = day.value + (e.value or 0)
					-- Geöffnete Kassetten ohne eigenen Versuch zählen nur als Ertrag.
					if e.result ~= "opened" then day.attempts = day.attempts + 1 end
					if e.result == "detected" or e.result == "failed" then day.detected = day.detected + 1 end
					break
				end
			end
		end
	end
	return days
end

-- series = { { src, logs } }: je Tag ein Balken je Quelle, bei zwei Quellen schmaler nebeneinander.
local function DrawDays(c, series, scope)
	c.title:SetText(L[scope == "account" and "PP_CHART_DAYS_ACCOUNT" or "PP_CHART_DAYS"])
	local legend = {}
	for _, serie in ipairs(series) do
		local colors = SOURCE_COLOR[serie.src]
		if #series > 1 then
			legend[#legend + 1] = ("%s%s %s"):format(Swatch(colors.money), Swatch(colors.value), L[SOURCE_NAME[serie.src]])
		else
			legend[#legend + 1] = ("%s %s   %s %s"):format(Swatch(colors.money), L["Gold"], Swatch(colors.value), L["PP_VALUE_LONG"])
		end
	end
	c.legend:SetText(table.concat(legend, "   "))
	local max, any = 1, false
	for _, serie in ipairs(series) do
		serie.days = CountDays(serie.logs)
		for _, day in ipairs(serie.days) do
			max = math.max(max, day.money + day.value)
			if day.attempts > 0 or day.money + day.value > 0 then any = true end
		end
	end
	c.empty:SetShown(not any)
	YAxis(c, max)
	local w, h = c.plot:GetWidth(), c.plot:GetHeight()
	local slot = w / DAYS
	local n = #series
	-- Gesamtbreite je Tag wie bisher (60 % des Platzes), bei zwei Quellen geteilt.
	local group = math.max(4 * n, slot * 0.6)
	local width = group / n
	for i = 1, DAYS do
		for k, serie in ipairs(series) do
			local day = serie.days[i]
			local colors = SOURCE_COLOR[serie.src]
			local bar = Take(c.bars, function()
				local b = CreateFrame("Frame", nil, c.plot)
				b.gold = b:CreateTexture(nil, "ARTWORK")
				b.value = b:CreateTexture(nil, "ARTWORK")
				b.hover = b:CreateTexture(nil, "BACKGROUND")
				b.hover:SetAllPoints()
				b.hover:SetColorTexture(1, 1, 1, 0.06)
				b.hover:Hide()
				b:EnableMouse(true)
				b:SetScript("OnEnter", function(self)
					self.hover:Show()
					BarEnter(self)
					-- Einträge dieses Tages (und dieser Quelle) in der Liste hervorheben.
					local chart, day, src = c, self.day, self.src
					if chart.onHover then
						chart.onHover(function(e)
							return e.ts and e.ts >= day.start and e.ts < day.start + 86400 and (e.src or "pickpocket") == src
						end, SOURCE_COLOR[src].money)
					end
				end)
				b:SetScript("OnLeave", function(self)
					self.hover:Hide()
					GameTooltip:Hide()
					if c.onHover then c.onHover(nil) end
				end)
				return b
			end)
			bar.day, bar.src, bar.multi = day, serie.src, n > 1
			-- Mausfläche: bei einer Quelle der ganze Tag, sonst der eigene Streifen.
			local bx = (i - 0.5) * slot - group / 2 + (k - 1) * width
			bar:ClearAllPoints()
			if n == 1 then
				bar:SetPoint("BOTTOMLEFT", c.plot, "BOTTOMLEFT", (i - 1) * slot, 0)
				bar:SetSize(slot, h)
			else
				bar:SetPoint("BOTTOMLEFT", c.plot, "BOTTOMLEFT", bx, 0)
				bar:SetSize(width, h)
			end
			local bw = n == 1 and width or math.max(2, width - 1)
			local gh = math.max(day.money > 0 and 1 or 0, day.money / max * h)
			-- Versuche ohne Ertrag: nur ein kurzer Strich am Boden, damit der Tag sichtbar bleibt.
			if day.attempts > 0 and day.money + day.value == 0 then gh = 2 end
			local vh = math.max(day.value > 0 and 1 or 0, day.value / max * h)
			SetColor(bar.gold, colors.money)
			bar.gold:ClearAllPoints()
			bar.gold:SetPoint("BOTTOM", bar, "BOTTOM", 0, 0)
			bar.gold:SetSize(bw, math.max(gh, 0.01))
			bar.gold:SetShown(gh > 0)
			SetColor(bar.value, colors.value)
			bar.value:ClearAllPoints()
			bar.value:SetPoint("BOTTOM", bar, "BOTTOM", 0, gh)
			bar.value:SetSize(bw, math.max(vh, 0.01))
			bar.value:SetShown(vh > 0)
		end
		AxisLabel(c, date("%d.%m.", series[1].days[i].start), (i - 0.5) * slot)
	end
end

-- Zeitraum-Reiter unten am Fenster wie Blizzards Fensterreiter.
local function CreateScopeTab(f, prefix, index, text, onClick)
	local tab
	if HasTemplate("PanelTabButtonTemplate") then
		tab = CreateFrame("Button", prefix .. index, f, "PanelTabButtonTemplate")
		tab:SetText(text)
		if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 0) end
		tab.panelTab = true
	else
		tab = CreateFrame("Button", prefix .. index, f, "UIPanelButtonTemplate")
		tab:SetSize(110, 24)
		tab:SetText(text)
	end
	tab:SetID(index)
	tab:SetScript("OnClick", onClick)
	return tab
end

-- Hat der Charakter einen Eintrag, auf den match passt? Verläufe stehen neueste zuerst; das
-- Tagesdiagramm reicht 14 Tage zurück, ältere Einträge brauchen nicht geprüft zu werden.
local function CharMatches(data, match)
	if not data then return false end
	local oldest = time() - (DAYS + 1) * 86400
	for _, log in ipairs({ data.log or {}, data.lock and data.lock.log or {} }) do
		for _, e in ipairs(log) do
			if e.ts and e.ts < oldest then break end
			if match(e) then return true end
		end
	end
	return false
end

-- Inhalt (Kacheln, Diagramm, Verlauf, Zeitraum-Reiter unten) für die
-- Taschendiebstahl-Seite im Berufsfenster. owner trägt die Reiter unten, body den Inhalt.
function PickPocket:CreateStatsView(owner, body, tabPrefix, anchor, chartHeight)
	anchor = anchor or owner
	local v = { owner = owner, body = body }
	v.tiles = CreateTiles(body, 4, 4, 46)
	v.chart = CreateChart(body)
	-- Maus über Diagrammpunkt/-balken hebt die passenden Zeilen im Verlauf hervor.
	-- Account-Ansicht: Charaktere hervorheben, die passende Einträge haben (Sven 2026-12-08).
	v.chart.onHover = function(match, hex)
		if v.log:IsShown() then
			v.log:Highlight(match, hex)
		elseif v.chars:IsShown() then
			v.chars:Highlight(match and function(row) return CharMatches(row.char, match) end, hex)
		end
	end
	if chartHeight then v.chart:SetHeight(chartHeight) end
	-- Flächen durchscheinender, damit das Hintergrundbild sichtbar bleibt.
	for _, frame in ipairs({ v.chart, v.log, v.chars, unpack(v.tiles.frames) }) do
		if frame.SetBackdropColor then frame:SetBackdropColor(0.05, 0.05, 0.05, 0.35) end
	end
	v.log = CreateTable(body, L["History"], { { L["Time"], 78 }, { L["Target"], 120 }, { L["Loot"] }, { L["Gold"], 80, "RIGHT" } }, LIST_ROWS)
	v.chars = CreateTable(body, L["Per character"], { { L["Character"] }, { L["Attempts"], 60, "RIGHT" }, { L["Rate"], 50, "RIGHT" }, { L["Yield"], 90, "RIGHT" }, { L["per hour"], 70, "RIGHT" } }, LIST_ROWS)
	v.scopeButtons = {}
	local prev
	for i, scope in ipairs({ "session", "char", "account" }) do
		local b = CreateScopeTab(owner, tabPrefix, i, L[SCOPE_LABEL[scope]], function()
			PickPocket.windowScope = scope
			PickPocket:UpdateStatsViews()
		end)
		if prev then
			b:SetPoint("LEFT", prev, "RIGHT", b.panelTab and 3 or 4, 0)
		elseif b.panelTab then
			b:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 11, 2)
		else
			b:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 0, -36)
		end
		b.scope = scope
		v.scopeButtons[#v.scopeButtons + 1] = b
		prev = b
	end
	self.views = self.views or {}
	self.views[#self.views + 1] = v
	return v
end

PickPocket.windowScope = "session"

local function SelectScopeTab(b, selected)
	if b.panelTab and PanelTemplates_SelectTab then
		if selected then pcall(PanelTemplates_SelectTab, b) else pcall(PanelTemplates_DeselectTab, b) end
		return
	end
	local text = L[SCOPE_LABEL[b.scope]]
	b:SetText(selected and ("|cffffffff%s|r"):format(text) or text)
	if b.LockHighlight then
		if selected then b:LockHighlight() else b:UnlockHighlight() end
	end
end

-- Alle sichtbaren Ansichten (Seite im Berufsfenster) neu zeichnen.
function PickPocket:UpdateStatsViews()
	for _, v in ipairs(self.views or {}) do
		if v.body:IsVisible() then self:UpdateStatsView(v) end
	end
end

-- Jüngste Einträge mehrerer Verläufe (je neueste zuerst) zusammenführen.
local function MergeLogs(series, limit, since)
	local entries = {}
	for _, serie in ipairs(series) do
		for i, e in ipairs(serie.log) do
			if i > limit or (e.ts and e.ts < since) then break end
			entries[#entries + 1] = { e = e, src = serie.src }
		end
	end
	table.sort(entries, function(a, b) return (a.e.ts or 0) > (b.e.ts or 0) end)
	for i = #entries, limit + 1, -1 do entries[i] = nil end
	return entries
end

function PickPocket:UpdateStatsView(f)
	local scope = self.windowScope
	local sources = self:ActiveSources()
	local stats = self:GetStats(scope, sources)
	local split
	if #sources > 1 then
		split = {}
		for _, src in ipairs(sources) do split[#split + 1] = { src = src, stats = self:GetStats(scope, src) } end
	end
	local width = f.body:GetWidth()
	-- Erst füllen, dann legen: die Höhe richtet sich nach dem Inhalt.
	FillTiles(f.tiles, stats, scope, false, split)
	local top = -f.tiles:Layout(width, 0)
	for _, b in ipairs(f.scopeButtons) do SelectScopeTab(b, b.scope == scope) end

	f.chart:ClearAllPoints()
	f.chart:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, top - 2)
	f.chart:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, top - 2)
	ChartReset(f.chart)
	local series = {}
	for _, src in ipairs(sources) do
		series[#series + 1] = { src = src, log = self:GetLog(src), logs = self:GetLogs(scope, src) }
	end
	if scope == "session" then
		DrawSession(f.chart, series, stats.since or 0)
	else
		DrawDays(f.chart, series, scope)
	end
	top = top - 2 - f.chart:GetHeight() - 8

	local list = scope == "account" and f.chars or f.log
	local other = scope == "account" and f.log or f.chars
	other:Hide()
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, top)
	list:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, 0)
	list:Show()
	local rows = {}
	if scope == "account" then
		for _, c in ipairs(self:GetCharacters(sources)) do
			if #rows >= LIST_ROWS then break end
			local s = c.stats
			local classColor = RAID_CLASS_COLORS and c.class and RAID_CLASS_COLORS[c.class]
			local nameColor = classColor and classColor.colorStr and classColor.colorStr:sub(3) or COLOR.white
			rows[#rows + 1] = {
				("%s (%s)"):format(c.name, tostring(c.level or "?")), FormatNumber(s.attempts), ("%d %%"):format(math.floor(PickPocket.Rate(s) + 0.5)),
				FormatMoney(s.money + s.itemValue, true), PerHourText(s),
				colors = { nameColor, COLOR.white, COLOR.white, COLOR.white, COLOR.white },
				entry = { char = c.data },
			}
		end
	else
		-- Sitzung: nur Einträge seit Sitzungsbeginn; Charakter: der ganze, dauerhafte Verlauf.
		-- Bei beiden Quellen steht das Quellensymbol vor dem Ziel.
		local since = scope == "session" and stats.since or 0
		for _, item in ipairs(MergeLogs(series, LIST_ROWS, since)) do
			local e = item.e
			local bad = e.result == "detected" or e.result == "failed"
			local plain = e.result == "empty" or (e.src == "lockpick" and not e.looted and e.result == "success")
			local lootColor = bad and COLOR.red or (plain and COLOR.muted or QualityColor(e.quality):sub(3))
			local loot = e.loot or L[RESULT_TEXT[e.result] or "PP_LOG_EMPTY"]
			local target = split and (SourceTag(item.src) .. " " .. (e.mob or "?")) or e.mob
			rows[#rows + 1] = {
				entry = e,
				e.ts and date("%d.%m. %H:%M", e.ts) or e.t or "", target, loot, (e.money or 0) > 0 and FormatMoney(e.money, true) or "—",
				colors = { COLOR.muted, COLOR.white, lootColor, COLOR.white },
			}
		end
	end
	list:Fill(rows)
end

-- Alle Anzeigen auf einmal; vom Modul nach jeder Buchung aufgerufen.
function PickPocket:OnChanged()
	self:UpdateStatsWindow()
	self:UpdateStatsViews()
	self:UpdatePreviews()
	self:RefreshProfessionsTab()
end

-- Für die übrigen Taschendiebstahl-Dateien.
UI.BACKDROP = BACKDROP
UI.BACKDROP_PLAIN = BACKDROP_PLAIN
UI.COLOR = COLOR
UI.Font = Font
UI.HasTemplate = HasTemplate
UI.Hex = Hex
UI.Pane = Pane
UI.PerHourText = PerHourText
UI.QualityColor = QualityColor
UI.TEMPLATE = TEMPLATE
