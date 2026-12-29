local ADDON_NAME, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Übersichtsseite nach Svens Mockup „Übersicht neu“ (Canvas, Marke IMBUE mit grünem U).
-- Ein AceGUI-Widget „ImbueOverview“ für alle Teile; welcher Teil gezeichnet wird, steht im
-- Namen der Beschreibung: "header", "module:<Seitenschlüssel>", "general", "commands".

local AceGUI = LibStub("AceGUI-3.0", true)
if not AceGUI then return end

local Type, Version = "ImbueOverview", 1
local WHITE = "Interface\\Buttons\\WHITE8X8"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local Hex = Imbue.Hex

-- Markenfarben (siehe Imbue.COLORS in Options.lua).
local C = {
	bg = "1b1f24", edge = "2c3338", edgeOn = "2f4a33", inner = "14171b",
	text = "e6e6e6", muted = "9aa3ad", primary = "5fff4f", secondary = "ffb454",
	onBg = "1f4d22", soonBg = "4a3315",
}

-- Rahmen und Hintergrund im Stil der Blizzard-Menüblöcke (Svens Vorgabe), wie die Vorschau.
local PANE_BACKDROP = {
	bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 16,
	insets = { left = 3, right = 3, top = 5, bottom = 3 },
}

local function Panel(frame)
	if not frame.SetBackdrop then return end
	frame:SetBackdrop(PANE_BACKDROP)
	frame:SetBackdropColor(0.1, 0.1, 0.1, 0.5)
	frame:SetBackdropBorderColor(0.4, 0.4, 0.4)
end

local function TextWidth(fs)
	local ok, w = pcall(fs.GetStringWidth, fs)
	return ok and type(w) == "number" and w or 40
end

local function Font(parent, template, color)
	local fs = parent:CreateFontString(nil, "OVERLAY", template)
	if color then fs:SetTextColor(Hex(color)) end
	fs:SetJustifyH("LEFT")
	return fs
end

-- An/Aus als Blizzard-Häkchen (Svens Vorgabe statt Schiebeschalter).
local function CreateSwitch(parent)
	local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	b:SetSize(26, 26)
	function b:SetOn(on)
		self.on = on and true or false
		self:SetChecked(self.on)
	end
	b:SetOn(false)
	return b
end

local function CreateOpenButton(parent)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetHeight(24)
	b.text = {
		SetText = function(_, text) b:SetText(text) end,
	}
	return b
end

-- Befehle als Liste { befehl, text } aus der vorhandenen Befehlsliste.
local function CommandRows()
	local rows = {}
	for line in (Imbue:GetCommandList() or ""):gmatch("[^\n]+") do
		local cmd, text = line:match("^|c%x%x%x%x%x%x%x%x(.-)|r%s*(.*)$")
		if cmd then rows[#rows + 1] = { cmd, text } end
	end
	return rows
end
Imbue.OverviewCommandRows = CommandRows

local function BottomHeight()
	-- Allgemein hat zwei Schalter mit Beschreibung (Debug, Hilfetexte).
	return math.max(150, 40 + #CommandRows() * 18)
end

-- Teile ---------------------------------------------------------------------------

local function DrawHeader(w)
	local p = w.parts.header
	w.frame:SetHeight(76)
	p.title:SetText(Imbue:ColoredName())
	p.titleBold:SetText(Imbue:ColoredName())
	p.tagline:SetText(L["ADDON_DESC"])
	p.version:SetText(("|cffffd100%s:|r %s"):format(L["Version"], Imbue.version or ""))
	p.author:SetText(("|cffffd100%s:|r %s"):format(L["Author"], Imbue.author or ""))
end

local function DrawModule(w, key)
	local p = w.parts.module
	local page = Imbue.optionPages[key]
	w.frame:SetHeight(156)
	if not page then return end
	local info = type(page.arg) == "table" and page.arg or {}
	local soon = info.soon
	local on = not soon and info.status and info.status() and true or false
	local color = soon and C.secondary or (on and (info.color or C.primary) or C.muted)

	Panel(w.card)
	if p.iconBox.SetBackdropBorderColor then p.iconBox:SetBackdropBorderColor(Hex(color)) end
	if info.icon then p.icon:SetTexture(info.icon) else Imbue:SetIcon(p.icon) end
	p.icon:SetDesaturated(not on and not soon)
	p.title:SetText(type(page.name) == "function" and page.name() or page.name)
	p.status:SetText(L["Coming soon"])
	p.status:SetShown(soon and true or false)
	p.switchLabel:SetText(L["Enabled"])
	p.desc:SetText(info.summary and info.summary() or "")

	local canToggle = not soon and info.setStatus ~= nil
	p.switch:SetShown(canToggle)
	-- Ohne Beschriftung (Sven 2026-12-07); der Tooltip sagt, wofür das Häkchen ist.
	p.switchLabel:SetShown(false)
	p.switch:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Enabled"])
		GameTooltip:Show()
	end)
	p.switch:SetScript("OnLeave", function() GameTooltip:Hide() end)
	p.switch:SetOn(on)
	p.switch:SetScript("OnClick", function()
		if info.setStatus then info.setStatus(not on) end
		Imbue:RefreshOptions()
	end)
	p.open.text:SetText(L["Settings"] .. " ›")
	p.open:SetScript("OnClick", function() Imbue:OpenOptions(key) end)

	-- Ausgeschaltetes Modul: ganze Karte grau (Svens Vorgabe), Schrift, Rahmen, Symbol und Knopf.
	-- Häkchen und Knopf bleiben bedienbar, damit man das Modul wieder einschalten kann.
	local off = not on and not soon
	local grey = 0.5
	if off then
		p.title:SetTextColor(grey, grey, grey)
		p.desc:SetTextColor(grey * 0.9, grey * 0.9, grey * 0.9)
		p.switchLabel:SetTextColor(grey, grey, grey)
	else
		p.title:SetTextColor(1, 0.82, 0)
		p.desc:SetTextColor(1, 1, 1)
		p.switchLabel:SetTextColor(1, 1, 1)
	end
	local label = p.open.GetFontString and p.open:GetFontString()
	if label then
		if off then label:SetTextColor(grey, grey, grey) else label:SetTextColor(1, 0.82, 0) end
	end
	if p.open.SetAlpha then p.open:SetAlpha(off and 0.6 or 1) end
	p.icon:SetAlpha(off and 0.6 or 1)
	if w.card.SetBackdropColor then
		if off then
			w.card:SetBackdropColor(0.05, 0.05, 0.05, 0.5)
			w.card:SetBackdropBorderColor(0.25, 0.25, 0.25)
		else
			w.card:SetBackdropColor(0.1, 0.1, 0.1, 0.5)
			w.card:SetBackdropBorderColor(0.4, 0.4, 0.4)
		end
	end
end

local function DrawGeneral(w)
	local p = w.parts.general
	w.frame:SetHeight(BottomHeight())
	Panel(w.card)
	p.heading:SetText(L["General"])
	p.label:SetText(L["Debug mode"])
	p.desc:SetText(L["DEBUG_DESC"])
	p.switch:SetOn(Imbue:IsDebug())
	p.switch:SetScript("OnClick", function()
		Imbue:SetDebug(not Imbue:IsDebug())
		Imbue:RefreshOptions()
	end)
	p.helpLabel:SetText(L["Help texts"])
	p.helpDesc:SetText(L["HELP_DESC"])
	p.helpSwitch:SetOn(Imbue:ShowHelp())
	p.helpSwitch:SetScript("OnClick", function()
		Imbue:SetShowHelp(not Imbue:ShowHelp())
	end)
end

local function DrawCommands(w)
	local p = w.parts.commands
	w.frame:SetHeight(BottomHeight())
	Panel(w.card)
	p.heading:SetText(L["Chat commands"])
	local rows = CommandRows()
	for i, row in ipairs(rows) do
		local line = p.lines[i]
		if not line then
			line = { cmd = Font(p.root, "GameFontHighlight", C.primary), text = Font(p.root, "GameFontHighlight") }
			line.cmd:SetPoint("TOPLEFT", p.root, "TOPLEFT", 16, -18 - 18 * i)
			line.text:SetPoint("LEFT", line.cmd, "LEFT", 112, 0)
			line.text:SetPoint("RIGHT", p.root, "RIGHT", -12, 0)
			-- Einzeilig, sonst überlappen lange Hilfetexte die nächste Zeile.
			if line.text.SetWordWrap then line.text:SetWordWrap(false) end
			if line.text.SetMaxLines then line.text:SetMaxLines(1) end
			line.text:SetHeight(16)
			line.cmd:SetHeight(16)
			p.lines[i] = line
		end
		line.cmd:SetText(row[1])
		line.text:SetText(row[2])
		line.cmd:Show()
		line.text:Show()
	end
	for i = #rows + 1, #p.lines do
		p.lines[i].cmd:Hide()
		p.lines[i].text:Hide()
	end
end

-- Aufbau der Teile (einmal je Widget; AceGUI verwendet Widgets wieder) -----------------

local function BuildHeader(frame)
	local root = CreateFrame("Frame", nil, frame)
	root:SetAllPoints()
	local p = { root = root }
	local logo = root:CreateTexture(nil, "ARTWORK")
	Imbue:SetIcon(logo)
	logo:SetSize(64, 64)
	logo:SetPoint("LEFT", root, "LEFT", 4, 0)
	p.title = Font(root, "GameFontNormalHuge")
	pcall(function()
		-- Svens Vorgabe: schlichte Schrift wie Arial (im Spiel Fonts\\ARIALN.TTF).
		local fallback = p.title:GetFont()
		p.title:SetFont("Fonts\\ARIALN.TTF", 26, "OUTLINE")
		if not p.title:GetFont() then p.title:SetFont(fallback, 30, "OUTLINE") end
	end)
	p.title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 16, -10)
	-- Fett (Svens Vorgabe): ARIALN hat keinen fetten Schnitt, darum ein zweiter Abzug 1 px versetzt.
	p.titleBold = Font(root, "GameFontNormalHuge")
	p.titleBold:SetFont(p.title:GetFont())
	p.titleBold:SetPoint("TOPLEFT", p.title, "TOPLEFT", 1, 0)
	p.tagline = Font(root, "GameFontHighlight", "c8c8c8")
	p.tagline:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 1, -6)
	p.tagline:SetPoint("RIGHT", root, "RIGHT", -170, 0)
	-- Wie Blizzards Optionsseiten: goldene Beschriftung, weiße Werte.
	p.version = Font(root, "GameFontHighlightSmall")
	p.version:SetJustifyH("RIGHT")
	p.version:SetPoint("TOPRIGHT", root, "TOPRIGHT", -16, -22)
	p.author = Font(root, "GameFontHighlightSmall")
	p.author:SetJustifyH("RIGHT")
	p.author:SetPoint("TOPRIGHT", p.version, "BOTTOMRIGHT", 0, -6)
	return p
end

local function BuildModule(frame)
	local root = CreateFrame("Frame", nil, frame)
	root:SetAllPoints()
	local p = { root = root }
	p.iconBox = CreateFrame("Frame", nil, root, BackdropTemplateMixin and "BackdropTemplate" or nil)
	p.iconBox:SetSize(40, 40)
	p.iconBox:SetPoint("TOPLEFT", root, "TOPLEFT", 12, -12)
	if p.iconBox.SetBackdrop then
		p.iconBox:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
		p.iconBox:SetBackdropColor(Hex(C.inner))
	end
	p.icon = p.iconBox:CreateTexture(nil, "ARTWORK")
	p.icon:SetPoint("TOPLEFT", 3, -3)
	p.icon:SetPoint("BOTTOMRIGHT", -3, 3)
	p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	p.title = Font(root, "GameFontNormalLarge")
	p.title:SetPoint("TOPLEFT", p.iconBox, "TOPRIGHT", 10, -1)
	p.title:SetPoint("RIGHT", root, "RIGHT", -12, 0)
	if p.title.SetWordWrap then p.title:SetWordWrap(false) end
	-- An/Aus wie auf den anderen Seiten: Häkchen mit Beschriftung.
	p.switch = CreateSwitch(root)
	p.switch:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", -5, 0)
	p.switchLabel = Font(root, "GameFontHighlight")
	p.switchLabel:SetPoint("LEFT", p.switch, "RIGHT", 2, 0)
	p.status = Font(root, "GameFontHighlight", C.secondary)
	p.status:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -6)
	p.desc = Font(root, "GameFontHighlight")
	p.desc:SetPoint("TOPLEFT", p.iconBox, "BOTTOMLEFT", 0, -10)
	p.desc:SetPoint("RIGHT", root, "RIGHT", -12, 0)
	p.desc:SetJustifyV("TOP")
	if p.desc.SetWordWrap then p.desc:SetWordWrap(true) end
	p.open = CreateOpenButton(root)
	p.open:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", 12, 12)
	p.open:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -12, 12)
	p.desc:SetPoint("BOTTOM", p.open, "TOP", 0, 8)
	return p
end

local function BuildGeneral(frame)
	local root = CreateFrame("Frame", nil, frame)
	root:SetAllPoints()
	local p = { root = root }
	p.heading = Font(root, "GameFontNormal")
	p.heading:SetPoint("TOPLEFT", 16, -14)
	p.switch = CreateSwitch(root)
	p.switch:SetPoint("TOPLEFT", p.heading, "BOTTOMLEFT", -4, -8)
	p.label = Font(root, "GameFontHighlight")
	p.label:SetPoint("LEFT", p.switch, "RIGHT", 2, 0)
	p.desc = Font(root, "GameFontHighlightSmall", "ffb040")
	p.desc:SetPoint("TOPLEFT", p.switch, "BOTTOMLEFT", 4, -2)
	p.desc:SetPoint("RIGHT", root, "RIGHT", -14, 0)
	if p.desc.SetWordWrap then p.desc:SetWordWrap(true) end
	p.helpSwitch = CreateSwitch(root)
	p.helpSwitch:SetPoint("TOPLEFT", p.desc, "BOTTOMLEFT", -4, -8)
	p.helpLabel = Font(root, "GameFontHighlight")
	p.helpLabel:SetPoint("LEFT", p.helpSwitch, "RIGHT", 2, 0)
	p.helpDesc = Font(root, "GameFontHighlightSmall", C.muted)
	p.helpDesc:SetPoint("TOPLEFT", p.helpSwitch, "BOTTOMLEFT", 4, -2)
	p.helpDesc:SetPoint("RIGHT", root, "RIGHT", -14, 0)
	if p.helpDesc.SetWordWrap then p.helpDesc:SetWordWrap(true) end
	return p
end

local function BuildCommands(frame)
	local root = CreateFrame("Frame", nil, frame)
	root:SetAllPoints()
	local p = { root = root, lines = {} }
	p.heading = Font(root, "GameFontNormal")
	p.heading:SetPoint("TOPLEFT", 16, -14)
	return p
end

local BUILDERS = { header = BuildHeader, module = BuildModule, general = BuildGeneral, commands = BuildCommands }
local DRAW = { header = DrawHeader, general = DrawGeneral, commands = DrawCommands }

local methods = {
	OnAcquire = function(self)
		self.frame:SetHeight(40)
	end,
	OnRelease = function(self)
		for _, p in pairs(self.parts) do p.root:Hide() end
		self.kind = nil
	end,
	SetText = function(self, text)
		text = text or ""
		local kind, key = text:match("^(%a+):?(.*)$")
		if not BUILDERS[kind] then kind = "header" end
		self.kind = kind
		-- Karten und Felder mit kleinem Abstand zueinander; der Kopf geht über die volle Breite.
		local gap = kind == "header" and 0 or 5
		self.card:ClearAllPoints()
		self.card:SetPoint("TOPLEFT", self.frame, "TOPLEFT", gap, 0)
		self.card:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -gap, 0)
		if not self.parts[kind] then self.parts[kind] = BUILDERS[kind](self.card) end
		for name, p in pairs(self.parts) do p.root:SetShown(name == kind) end
		-- Kopf ohne Rahmen, wie bei Svens Vorbild (Symbol, Titel, Beschreibung darunter).
		if kind == "header" then
			if self.frame.SetBackdrop then self.frame:SetBackdrop(nil) end
			if self.card.SetBackdrop then self.card:SetBackdrop(nil) end
		end
		if kind == "module" then DrawModule(self, key) else DRAW[kind](self) end
	end,
	SetFontObject = function() end,
	SetImage = function() end,
	SetImageSize = function() end,
	SetDisabled = function() end,
}

local function Constructor()
	local frame = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame:Hide()
	local card = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
	card:SetAllPoints()
	local widget = { frame = frame, card = card, type = Type, parts = {} }
	for name, fn in pairs(methods) do widget[name] = fn end
	return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
