local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Seite und Reiter Taschendiebstahl im Berufsfenster (ProfessionsFrame) samt Schlossknacken-Leiste.
local PickPocket = Imbue:GetModule("PickPocket")
local db = PickPocket.db
local UI = PickPocket.UI
local TEMPLATE, Pane, Font, HasTemplate = UI.TEMPLATE, UI.Pane, UI.Font, UI.HasTemplate

-- Bausteine der Taschendiebstahl-Seite im Berufsfenster ---------------------------------
-- Das eigene Imbue-Fenster ist entfernt (Sven 2026-12-08); Minimap-Klick öffnet die Seite im
-- Berufsfenster. Reiter: LargeSideTabButtonTemplate wie Blizzards Berufsreiter.

-- Hintergrundbild (Svens Bild „Diebesversteck“) wie Blizzards Rezeptseite im Berufsfenster:
-- gestreckt auf eine Fläche (IgnoreAtlasSize). Die Datei ist auf Seitenverhältnis 1,4
-- zugeschnitten und als 1024×512-TGA abgelegt; gestreckt passt es wieder.
local ART = "Interface\\AddOns\\Imbue\\Media\\PickPocketBackground"
-- Nur Schlossknacken im Filter: Svens zweites Bild (Truhe, Dietriche), in Helligkeit, Farbton und
-- Ausschnitt an das erste angeglichen.
local ART_LOCK = "Interface\\AddOns\\Imbue\\Media\\LockpickBackground"

-- Sven 2026-12-08: rund 80 % der Fläche, unten rechts. Die Datei blendet an den Rändern links
-- und oben schmal aus (Alphakanal), damit keine harte Kante zum Fenstergrund entsteht.
local ART_SCALE = 0.8

local function PlaceArt(art, area, pad)
	pad = pad or 0
	local function Fit()
		local w, h = area:GetWidth() + 2 * pad, area:GetHeight() + 2 * pad
		art:ClearAllPoints()
		art:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", pad, -pad)
		art:SetSize(math.max(1, w * ART_SCALE), math.max(1, h * ART_SCALE))
	end
	area:HookScript("OnSizeChanged", Fit)
	Fit()
end

local function AddArt(frame, area, pad)
	local art = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
	art:SetTexture(ART)
	PlaceArt(art, area or frame, pad)
	return art
end

-- Seitlicher Reiter rechts am Fenster (Module von Imbue).
local function CreateSideTab(f, icon, tooltip, onClick)
	local tab
	if HasTemplate("LargeSideTabButtonTemplate") then
		tab = CreateFrame("Frame", nil, f, "LargeSideTabButtonTemplate")
		tab.tooltipText = tooltip
		tab:EnableMouse(true)
		tab.Icon:SetTexture(icon)
		if tab.SetFillToInterior then tab:SetFillToInterior(true) end
		tab:SetCustomOnMouseUpHandler(function(_, button, upInside)
			if button == "LeftButton" and upInside ~= false then onClick() end
		end)
	else
		-- Ersatz ohne Vorlage: Symbol im Blizzard-Reiterrahmen des Zauberbuchs.
		tab = CreateFrame("Button", nil, f)
		tab:SetSize(32, 32)
		local bg = tab:CreateTexture(nil, "BACKGROUND")
		bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
		bg:SetSize(64, 64)
		bg:SetPoint("TOPLEFT", -3, 11)
		tab.Icon = tab:CreateTexture(nil, "ARTWORK")
		tab.Icon:SetAllPoints()
		tab.Icon:SetTexture(icon)
		tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		tab.SelectedTexture = tab:CreateTexture(nil, "OVERLAY")
		tab.SelectedTexture:SetTexture("Interface\\Buttons\\CheckButtonHilight")
		tab.SelectedTexture:SetBlendMode("ADD")
		tab.SelectedTexture:SetAllPoints()
		function tab:SetChecked(checked) self.SelectedTexture:SetShown(checked) end
		tab:SetScript("OnClick", onClick)
		tab:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT", -4, -4)
			GameTooltip:SetText(tooltip)
			GameTooltip:Show()
		end)
		tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
		tab.small = true
	end
	return tab
end

-- Taschendiebstahl-Reiter im Berufsfenster (Svens Wunsch 2026-12-08) -------------------
-- Das Berufsfenster des Forever-Clients (Blizzard_Professions, Camelot) hat rechts eine Spalte
-- LargeSideTabButtonTemplate-Reiter. Andere Addons (z. B. ATT) hängen eigene Reiter an. Imbue
-- setzt sich hinter den letzten Blizzard-Reiter, bei geladenem ATT einen Platz weiter.
-- Der Inhalt liegt als eigene Ebene über der Rezeptseite; Blizzards Seiten werden nicht verändert.

local TAB_GAP = 2

-- ATT (AllTheThings) legt im Forever-Client seinen Berufsreiter auf den ersten freien Platz der
-- Blizzard-Reihe, aber nur bei eingeschalteter ATT-Option „Show:ProfessionTab“ (ATT-Quelltext,
-- src/UI/Windows/Retail/Tradeskills.lua). Sven 2026-12-08: danach entscheiden, ob Imbue einen
-- Platz weiter rückt oder direkt anhängt.
local function ATTTab()
	local att = _G.AllTheThings
	local tab = type(att) == "table" and att.TradeskillTab
	if tab and tab.IsShown and tab:IsShown() then return tab end
end

local function ATTWantsTab()
	local att = _G.AllTheThings
	local settings = type(att) == "table" and att.Settings
	if not (settings and settings.GetTooltipSetting) then return false end
	local ok, on = pcall(settings.GetTooltipSetting, settings, "Show:ProfessionTab")
	return ok and on and true or false
end

-- Hinter den letzten sichtbaren Blizzard-Reiter (Übersicht + Berufe); zeigt ATT seinen Reiter,
-- direkt unter diesen. Ohne die ATT-Option hängt Imbue direkt an Blizzards Reihe.
function PickPocket:PlaceProfessionsTab()
	local pf, tab = ProfessionsFrame, self.professionsTab
	if not (pf and tab) then return end
	local x = tab.small and 2 or 0
	tab:ClearAllPoints()
	local att = ATTTab()
	if att then
		tab:SetPoint("TOPLEFT", att, "BOTTOMLEFT", 0, -TAB_GAP)
		return
	end
	local last
	if pf.ProfessionsOverviewTab and pf.ProfessionsOverviewTab:IsShown() then last = pf.ProfessionsOverviewTab end
	for _, t in ipairs(pf.rightProfessionTabs or {}) do
		if t:IsShown() then last = t end
	end
	if not last then
		tab:SetPoint("TOPLEFT", pf, "TOPRIGHT", x, -60)
		return
	end
	local y = -TAB_GAP
	-- ATT-Reiter ist eingeschaltet, aber noch nicht angelegt: seinen Platz frei lassen.
	if ATTWantsTab() then y = y - last:GetHeight() - TAB_GAP end
	tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, y)
end

-- Eigene Seite wie Blizzards Seiten (pf.Pages: CraftingPage, BookPage). Blizzard wechselt so:
-- Seite zeigen, die anderen ausblenden, Titel und Porträt setzen (SelectBookPage im Forever-Code;
-- bei TRADE_SKILL_SHOW zeigt Blizzard die Rezeptseite wieder). Taschendiebstahl macht dasselbe.
local PAGE_ICON = "Interface\\Icons\\INV_Misc_Bag_11"

local function PortraitOf(pf)
	return pf.GetPortrait and pf:GetPortrait() or (pf.PortraitContainer and pf.PortraitContainer.portrait)
end

local function TitleOf(pf)
	local text = pf.GetTitleText and pf:GetTitleText() or (pf.TitleContainer and pf.TitleContainer.TitleText)
	return text
end

local function SetPageTitle(pf, title)
	-- ProfessionsMixin:SetTitle formatiert Berufsnamen; der Grundtitel kommt aus PortraitFrameMixin.
	if PortraitFrameMixin and PortraitFrameMixin.SetTitle then
		PortraitFrameMixin.SetTitle(pf, title)
	elseif TitleOf(pf) then
		TitleOf(pf):SetText(title)
	end
end

local function LockOnly()
	local sources = PickPocket:ActiveSources()
	return #sources == 1 and sources[1] == "lockpick"
end

-- Titel und Porträt der Taschendiebstahl-Seite setzen; merkt sich das Ergebnis, damit beim
-- Abwählen erkennbar ist, ob Blizzard inzwischen selbst etwas gesetzt hat.
function PickPocket:ApplyPageHeader()
	local page, pf = self.professionsPanel, ProfessionsFrame
	local saved = page and page.saved
	if not saved then return end
	local portrait, title = PortraitOf(pf), TitleOf(pf)
	-- Nur Schlossknacken im Filter: Überschrift und Diebeswerkzeug als Symbol (Sven 2026-12-08).
	local lockOnly = LockOnly()
	page.applying = true
	SetPageTitle(pf, L[lockOnly and "Lockpicking" or "Pick pocket"])
	if pf.SetPortraitToAsset then pf:SetPortraitToAsset(lockOnly and PickPocket.SourceIcon("lockpick") or PAGE_ICON) end
	page.applying = nil
	saved.ownTitle = title and title:GetText()
	saved.ownPortrait = portrait and portrait:GetTexture()
end

-- Blizzard setzt Titel und Porträt bei jeder Aktualisierung des Berufs neu (auch während unsere
-- Seite offen ist; Svens Screenshot 0.1.87). Dann Blizzards neuen Stand als „vorher“ merken und
-- unseren wieder setzen.
local function OnBlizzardHeader()
	local page, pf = PickPocket.professionsPanel, ProfessionsFrame
	if not (page and page:IsShown() and page.saved) or page.applying then return end
	local portrait, title = PortraitOf(pf), TitleOf(pf)
	local saved = page.saved
	if title and title:GetText() ~= saved.ownTitle then saved.title = title:GetText() end
	if portrait and portrait:GetTexture() ~= saved.ownPortrait then saved.portrait = portrait:GetTexture() end
	PickPocket:ApplyPageHeader()
end

-- Erfahrungsleiste Schlossknacken oben auf der Seite (Sven 2026-12-08), wie Blizzards Rangleiste
-- der Rezeptseite: dieselbe Vorlage ProfessionsRankBarTemplate, Lage, Größe und Schicht von
-- CraftingPage.RankBar übernommen. Schlossknacken ist kein Beruf (Fertigkeit 633), daher die
-- Werte aus der Fertigkeitenliste (GetSkillLineInfo), gesucht über den Namen.
local LOCKPICKING_SKILL = 633

-- Letzter gefundener Wert je Charakter: Die Fertigkeitenliste enthält Schlossknacken nur, wenn
-- dessen Überschrift aufgeklappt ist (Tooltip zeigte im Spiel keinen Wert, Sven 2026-12-20).
local function Remember(name, rank, maxRank, modifier)
	local data = PickPocket:CharData()
	data.lockSkill = { rank = rank, max = maxRank, mod = modifier, ts = time() }
	return name, rank, maxRank, modifier
end

local function LockpickInfo()
	if C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID then
		local ok, info = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, LOCKPICKING_SKILL)
		if ok and type(info) == "table" and (info.maxSkillLevel or 0) > 0 then
			return Remember(info.professionName or L["Lockpicking"], info.skillLevel or 0, info.maxSkillLevel, info.skillModifier or 0)
		end
	end
	if GetNumSkillLines and GetSkillLineInfo then
		local wanted = L["Lockpicking"]
		for i = 1, GetNumSkillLines() do
			local name, header, _, rank, _, modifier, maxRank = GetSkillLineInfo(i)
			if not header and name == wanted then return Remember(name, rank or 0, maxRank or 0, modifier or 0) end
		end
	end
	local last = PickPocket:CharData().lockSkill
	if last then return L["Lockpicking"], last.rank or 0, last.max or 0, last.mod or 0, true end
end

-- Für /imbue debug: was die einzelnen Quellen liefern.
function PickPocket.LockpickSources()
	local out = {}
	if C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID then
		local ok, info = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, LOCKPICKING_SKILL)
		out[#out + 1] = ok and type(info) == "table" and ("TradeSkillUI %s/%s"):format(tostring(info.skillLevel), tostring(info.maxSkillLevel)) or "TradeSkillUI -"
	end
	local lines, found = GetNumSkillLines and GetNumSkillLines() or 0, "-"
	for i = 1, lines do
		local name, header, expanded, rank = GetSkillLineInfo(i)
		if header and not expanded then found = found == "-" and ("zu: " .. tostring(name)) or (found .. ", " .. tostring(name)) end
		if not header and name == L["Lockpicking"] then found = "gefunden " .. tostring(rank); break end
	end
	out[#out + 1] = ("Fertigkeiten %d Zeilen, %s"):format(lines, found)
	local last = PickPocket:CharData().lockSkill
	out[#out + 1] = last and ("gemerkt %d"):format(last.rank or 0) or "gemerkt -"
	return table.concat(out, "; ")
end

-- Auch für die Schätzung der Truhen-Stufe (JunkboxMap.lua).
PickPocket.LockpickInfo = LockpickInfo

local LOCK_TINT = { 0.72, 0.82, 0.98 }

-- Nach /reload liefert Forever die Werte erst, wenn das Berufsfenster seine Daten geladen hat
-- (Leiste fehlte bis zum Reiterwechsel, Sven 2026-12-20). Darum kurz nachfassen.
local RETRY_TRIES, RETRY_DELAY = 6, 0.5

local function UpdateLockpickBar(bar, retry)
	if not bar then return end
	local name, rank, maxRank, modifier, remembered = LockpickInfo()
	retry = retry or 0
	if (not name or remembered) and retry < RETRY_TRIES and not bar.retryPending then
		bar.retryPending = true
		C_Timer.After(RETRY_DELAY, function()
			bar.retryPending = nil
			if bar:GetParent() and bar:GetParent():IsShown() then UpdateLockpickBar(bar, retry + 1) end
		end)
	end
	if not (name and maxRank and maxRank > 0) then
		bar:Hide()
		return
	end
	bar:Show()
	-- Füllgrafik vorerst wie Ingenieurskunst (Sven 2026-12-08): Blizzard wählt die Grafik über
	-- professionInfo.profession (Skillbar_Fill_Flipbook_<Beruf>).
	local engineering = Enum and Enum.Profession and Enum.Profession.Engineering
	local info = { professionName = name, skillLevel = rank, maxSkillLevel = maxRank, skillModifier = modifier, profession = engineering }
	local text = ("%s %d/%d"):format(name, rank, maxRank)
	if bar.Update and Professions and Professions.GetAtlasKitSpecifier then
		pcall(bar.Update, bar, info)
		-- Silberbläulich wie das Diebeswerkzeug-Symbol (Sven 2026-12-09): Füllung und Lichtkante
		-- entsättigen und einfärben.
		for _, tex in ipairs({ bar.Fill, bar.Flare }) do
			if tex then
				if tex.SetDesaturated then tex:SetDesaturated(true) end
				tex:SetVertexColor(LOCK_TINT[1], LOCK_TINT[2], LOCK_TINT[3])
			end
		end
		-- Schrift selbst setzen und über den Balken heben (Sven 0.1.89: Text fehlte; die Vorlage
		-- legt die Schrift auf eine feste Ebene, die unter unserer Seite liegen kann).
		if bar.Rank and bar.Rank.Text then
			bar.Rank:SetFrameLevel(bar:GetFrameLevel() + 5)
			bar.Rank.Text:SetText(text)
			bar.Rank:Show()
			return
		end
	end
	-- Ersatz ohne Blizzard-Vorlage: einfacher Balken.
	if bar.SetMinMaxValues then
		bar:SetMinMaxValues(0, maxRank)
		bar:SetValue(rank)
		bar.text:SetText(text)
	end
end

local function CreateLockpickBar(page, pf)
	local blizzard = pf.CraftingPage and pf.CraftingPage.RankBar
	local bar
	if HasTemplate("ProfessionsRankBarTemplate") then
		bar = CreateFrame("Frame", nil, page, "ProfessionsRankBarTemplate")
		-- Die Seite meldet Änderungen selbst (wie Blizzards Berufsbuch, ownerManagesEvents).
		bar.ownerManagesEvents = true
		if bar.ExpansionDropdownButton then bar.ExpansionDropdownButton:Hide() end
		if blizzard and ProfessionsRankBarMixin then
			for _, key in ipairs({ "overrideBorderAtlas", "overrideBackgroundAtlas", "overrideWidth", "overrideFillAnchorLeft", "overrideMaskRightOffset" }) do
				bar[key] = blizzard[key]
			end
			pcall(ProfessionsRankBarMixin.OnLoad, bar)
		end
	else
		bar = CreateFrame("StatusBar", nil, page, TEMPLATE)
		bar:SetSize(450, 18)
		bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
		bar:SetStatusBarColor(0.72, 0.82, 0.98)
		Pane(bar, 0.8)
		bar.text = Font(bar, "GameFontHighlightSmall", nil, "CENTER")
		bar.text:SetPoint("CENTER")
	end
	if blizzard and blizzard:GetNumPoints() > 0 then
		local point, _, relPoint, x, y = blizzard:GetPoint(1)
		bar:SetPoint(point, page, relPoint, x, y)
		bar:SetFrameStrata(blizzard:GetFrameStrata())
	else
		bar:SetPoint("TOPLEFT", page, "TOPLEFT", 280, -40)
	end
	bar:Hide()
	page:RegisterEvent("SKILL_LINES_CHANGED")
	page:RegisterEvent("PLAYER_REGEN_ENABLED")
	-- Berufsdaten kommen nach /reload verzögert; nicht jeder Client kennt alle Ereignisse.
	for _, event in ipairs({ "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_SHOW" }) do
		pcall(page.RegisterEvent, page, event)
	end
	page:SetScript("OnEvent", function(self, event)
		if event == "PLAYER_REGEN_ENABLED" then
			PickPocket:AfterCombat()
		elseif self:IsShown() then
			UpdateLockpickBar(self.rankBar)
		end
	end)
	return bar
end

-- Filter oben rechts (Sven 2026-12-08): Taschendiebstahl und Schlossknacken, Mehrfachauswahl.
-- Blizzards Filterknopf (WowStyle1FilterDropdownTemplate, neues Menüsystem) wie in der Rezeptliste.
local SOURCE_NAME = { pickpocket = "Pick pocket", lockpick = "Lockpicking" }

local function AllSources()
	local chosen = db().sources
	for _, src in ipairs(PickPocket.SOURCES) do
		if not chosen[src] then return false end
	end
	return true
end

local function FilterText()
	if AllSources() then return FILTER or L["Filter"] end
	return L[SOURCE_NAME[PickPocket:ActiveSources()[1]]]
end

local function BuildFilterMenu(_, root)
	for _, src in ipairs(PickPocket.SOURCES) do
		root:CreateCheckbox(L[SOURCE_NAME[src]],
			function() return db().sources[src] and true or false end,
			function() PickPocket:SetSource(src, not db().sources[src]) end)
	end
end

-- Feste Lage nach Svens Vorgabe (2026-12-09, im Spiel ausgemessen): rechts am Fenster auf Höhe
-- der Schlossknacken-Leiste.
local function PlaceFilter(filter, pf)
	filter:ClearAllPoints()
	filter:SetPoint("RIGHT", pf, "TOPRIGHT", -10, -52)
	-- Schrift im Knopf: TOP, 2, 1 (Svens Maß).
	if filter.Text and not filter.fallback then
		filter.Text:ClearAllPoints()
		filter.Text:SetPoint("TOP", filter, "TOP", 2, 1)
	end
end

local function CreateFilter(page, pf)
	local filter
	if HasTemplate("WowStyle1FilterDropdownTemplate") and MenuUtil then
		filter = CreateFrame("DropdownButton", nil, page, "WowStyle1FilterDropdownTemplate")
		filter:SetupMenu(BuildFilterMenu)
		-- Rücksetzknopf am Filter wie bei Blizzard: zurück auf beide Quellen.
		if filter.SetIsDefaultCallback and filter.SetDefaultCallback then
			filter:SetIsDefaultCallback(AllSources)
			filter:SetDefaultCallback(function()
				for _, src in ipairs(PickPocket.SOURCES) do db().sources[src] = true end
				PickPocket:Changed()
			end)
		end
	else
		-- Ersatz ohne Vorlage: Knopf schaltet reihum beide → Taschendiebstahl → Schlossknacken.
		filter = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
		filter:SetSize(135, 22)
		filter:SetScript("OnClick", function()
			local chosen = db().sources
			if MenuUtil and MenuUtil.CreateContextMenu then
				MenuUtil.CreateContextMenu(filter, BuildFilterMenu)
				return
			end
			if AllSources() then
				chosen.pickpocket, chosen.lockpick = true, false
			elseif chosen.pickpocket then
				chosen.pickpocket, chosen.lockpick = false, true
			else
				chosen.pickpocket, chosen.lockpick = true, true
			end
			PickPocket:Changed()
		end)
		filter.fallback = true
	end
	PlaceFilter(filter, pf)
	filter:SetFrameLevel(page:GetFrameLevel() + 20)
	return filter
end

local function UpdateArt(page)
	if page and page.art then page.art:SetTexture(LockOnly() and ART_LOCK or ART) end
end

local function UpdateFilter(filter, bar)
	if not filter then return end
	PlaceFilter(filter, ProfessionsFrame)
	if filter.fallback then
		filter:SetText(FilterText())
	elseif filter.ValidateResetState then
		pcall(filter.ValidateResetState, filter)
	end
end

-- Im Kampf sind Blizzards Rezeptseite und ihre Kinder geschützt: Hide/Show aus Addon-Code löst
-- ADDON_ACTION_BLOCKED aus (Sven 2026-12-10). Dann liegt unsere Seite vorübergehend darüber
-- (eigene Schicht), und das Aus-/Einblenden folgt nach dem Kampf.
local function Locked(frame)
	return InCombatLockdown() and frame.IsProtected and frame:IsProtected() and true or false
end

local COVER_STRATA, COVER_LEVEL = "HIGH", 600

local function Cover(page, on)
	if on then
		page:SetFrameStrata(COVER_STRATA)
		page:SetFrameLevel(COVER_LEVEL)
	else
		page:SetFrameStrata(page.baseStrata)
		page:SetFrameLevel(page.baseLevel)
	end
	page.covering = on or nil
end

-- Blizzards Seite ausblenden, im Kampf nur verdecken.
local function HideBlizzardPage(page, other)
	if Locked(other) then
		Cover(page, true)
		page.pendingHide = true
		return
	end
	other:Hide()
end

local function ShowBlizzardPage(page, other)
	if Locked(other) then
		page.pendingShow = page.pendingShow or {}
		page.pendingShow[#page.pendingShow + 1] = other
		return
	end
	other:Show()
end

-- Nach dem Kampf nachholen, was im Kampf nicht ging.
function PickPocket:AfterCombat()
	local page, pf = self.professionsPanel, ProfessionsFrame
	if not (page and pf) then return end
	if page:IsShown() then
		if page.pendingHide then
			for _, other in ipairs(pf.Pages or {}) do
				if other:IsShown() then other:Hide() end
			end
		end
	elseif page.pendingShow then
		local blizzardShown = false
		for _, other in ipairs(pf.Pages or {}) do
			if other:IsShown() then blizzardShown = true end
		end
		if not blizzardShown then
			for _, other in ipairs(page.pendingShow) do other:Show() end
		end
	end
	page.pendingHide, page.pendingShow = nil, nil
	if page.covering then Cover(page, false) end
end

-- Blizzard hat gerade selbst eine Seite gezeigt, unsere soll aber offen bleiben (direkt nach dem
-- Öffnen über das Minimap-Symbol): Blizzards Stand als „vorher“ übernehmen und wieder verdecken.
function PickPocket:HoldProfessionsPage()
	local page, pf = self.professionsPanel, ProfessionsFrame
	local saved = page and page.saved
	if not saved then return end
	local shown = {}
	for _, other in ipairs(pf.Pages or {}) do
		if other:IsShown() then
			shown[#shown + 1] = other
			HideBlizzardPage(page, other)
		end
	end
	if #shown > 0 then saved.pages = shown end
	local checked = {}
	local tabs = { pf.ProfessionsOverviewTab }
	for _, other in ipairs(pf.rightProfessionTabs or {}) do tabs[#tabs + 1] = other end
	for _, other in ipairs(tabs) do
		if other.SetChecked and other.SelectedTexture then
			checked[other] = other.SelectedTexture:IsShown()
			other:SetChecked(false)
		end
	end
	saved.checked = checked
	self.professionsTab:SetChecked(true)
	OnBlizzardHeader()
end

function PickPocket:ShowProfessionsPanel(show)
	local page, tab = self.professionsPanel, self.professionsTab
	if not page then return end
	if page:IsShown() == show then return end
	local pf = ProfessionsFrame
	local blizzardTabs = { pf.ProfessionsOverviewTab }
	for _, other in ipairs(pf.rightProfessionTabs or {}) do blizzardTabs[#blizzardTabs + 1] = other end
	local portrait, title = PortraitOf(pf), TitleOf(pf)
	if show then
		-- Merken, was Blizzard gerade zeigt, damit es beim Abwählen zurückkommt.
		local saved = { pages = {}, checked = {} }
		for _, other in ipairs(pf.Pages or {}) do
			if other:IsShown() then
				saved.pages[#saved.pages + 1] = other
				HideBlizzardPage(page, other)
			end
		end
		for _, other in ipairs(blizzardTabs) do
			if other.SetChecked and other.SelectedTexture then
				saved.checked[other] = other.SelectedTexture:IsShown()
				other:SetChecked(false)
			end
		end
		saved.title = title and title:GetText()
		saved.portrait = portrait and portrait:GetTexture()
		page.saved = saved
		page:Show()
		self:ApplyPageHeader()
		tab:SetChecked(true)
		self:UpdateStatsView(page.view)
		UpdateLockpickBar(page.rankBar)
		UpdateFilter(page.filter, page.rankBar)
		UpdateArt(page)
		return
	end
	page:Hide()
	if page.covering then Cover(page, false) end
	page.pendingHide = nil
	tab:SetChecked(false)
	local saved = page.saved
	page.saved = nil
	if not saved then return end
	-- Hat Blizzard inzwischen selbst eine Seite gezeigt (anderer Beruf, Übersicht), gilt deren Stand.
	local blizzardShown = false
	for _, other in ipairs(pf.Pages or {}) do
		if other:IsShown() then blizzardShown = true end
	end
	if not blizzardShown then
		for _, other in ipairs(saved.pages) do
			-- Im Kampf nur verdeckt, also noch sichtbar: nichts zu tun.
			if not other:IsShown() then ShowBlizzardPage(page, other) end
		end
		for other, checked in pairs(saved.checked) do
			if checked then other:SetChecked(true) end
		end
	end
	if title and saved.title and title:GetText() == saved.ownTitle then SetPageTitle(pf, saved.title) end
	if portrait and saved.portrait and portrait:GetTexture() == saved.ownPortrait and pf.SetPortraitToAsset then
		pf:SetPortraitToAsset(saved.portrait)
	end
end

function PickPocket:RefreshProfessionsTab()
	local pf, tab = ProfessionsFrame, self.professionsTab
	if not (pf and tab) then return end
	local opts = db()
	local wanted = opts.enabled and PickPocket.IsRogue()
	tab:SetShown(wanted)
	if not wanted then
		self:ShowProfessionsPanel(false)
		return
	end
	self:PlaceProfessionsTab()
	-- Filter geändert: Überschrift/Symbol und Filterknopf nachziehen.
	local page = self.professionsPanel
	if page and page:IsShown() then
		self:ApplyPageHeader()
		UpdateFilter(page.filter, page.rankBar)
		UpdateArt(page)
	end
end

function PickPocket:CreateProfessionsTab()
	local pf = ProfessionsFrame
	if self.professionsTab or not pf then return end
	local tab = CreateSideTab(pf, "Interface\\Icons\\INV_Misc_Bag_11", L["Pick pocket"], function()
		-- Wie Blizzards Reiter: Klick wählt aus, abgewählt wird über einen anderen Reiter.
		PickPocket:ShowProfessionsPanel(true)
	end)
	tab:SetChecked(false)
	self.professionsTab = tab

	-- Seite über die ganze Fläche wie Blizzards Seiten (ohne Anker = ganze Fläche, frameLevel 100).
	local page = CreateFrame("Frame", nil, pf)
	page:SetAllPoints()
	local pageLevel = pf.CraftingPage and pf.CraftingPage:GetFrameLevel() or (pf:GetFrameLevel() + 100)
	page:SetFrameLevel(pageLevel)
	page.baseStrata, page.baseLevel = page:GetFrameStrata(), pageLevel
	-- Innenfläche wie die Rezeptseite: unter Titelleiste und Porträt (dort sitzt sonst der Rangbalken).
	local inset = CreateFrame("Frame", nil, page, TEMPLATE)
	inset:SetPoint("TOPLEFT", pf, "TOPLEFT", 8, -72)
	inset:SetPoint("BOTTOMRIGHT", pf, "BOTTOMRIGHT", -8, 8)
	Pane(inset, 0.85)
	page.art = AddArt(inset)
	local body = CreateFrame("Frame", nil, inset)
	body:SetPoint("TOPLEFT", 8, -8)
	body:SetPoint("BOTTOMRIGHT", -8, 8)
	-- Zeitraum-Reiter gehören zur Seite, hängen aber unten am Berufsfenster.
	page.view = self:CreateStatsView(page, body, "ImbueProfessionsTab", pf, 160)
	page.rankBar = CreateLockpickBar(page, pf)
	page.filter = CreateFilter(page, pf)
	page:Hide()
	self.professionsPanel = page

	pf:HookScript("OnShow", function()
		PickPocket:ShowProfessionsPanel(false)
		PickPocket:RefreshProfessionsTab()
		-- Andere Addons legen ihre Reiter oft erst beim Öffnen an.
		C_Timer.After(0.1, function() PickPocket:RefreshProfessionsTab() end)
		C_Timer.After(0.5, function() PickPocket:RefreshProfessionsTab() end)
	end)
	pf:HookScript("OnHide", function() PickPocket:ShowProfessionsPanel(false) end)
	if pf.RefreshRightTabs then
		hooksecurefunc(pf, "RefreshRightTabs", function() PickPocket:RefreshProfessionsTab() end)
	end
	-- Wechsel auf einen Beruf oder die Übersicht schließt die Taschendiebstahl-Ebene.
	if pf.RightTabSelected then
		hooksecurefunc(pf, "RightTabSelected", function()
			local page = PickPocket.professionsPanel
			if page and page:IsShown() and page.holdUntil and GetTime() < page.holdUntil then
				PickPocket:HoldProfessionsPage()
				return
			end
			PickPocket:ShowProfessionsPanel(false)
		end)
	end
	for _, method in ipairs({ "SetTitle", "SetTitleFormatted", "SetPortraitToAsset", "Refresh" }) do
		if type(pf[method]) == "function" then hooksecurefunc(pf, method, OnBlizzardHeader) end
	end
	if pf:IsShown() then self:RefreshProfessionsTab() end
end

-- Minimap-Symbol, Statistikfenster und Addon-Sammelknopf öffnen die Seite im Berufsfenster.
-- Öffnen wie Blizzards ToggleProfessionsBook (Forever): ShowProfessionsFrame lädt
-- Blizzard_Professions und zeigt das Fenster, SelectBookPage die Übersicht ohne offenen Beruf.
-- Ist die Seite schon offen, schließt ein weiterer Klick das Berufsfenster (umschalten).
function PickPocket:ToggleMainWindow(forceShow)
	local pf = ProfessionsFrame
	local page = self.professionsPanel
	if pf and pf:IsShown() and page and page:IsShown() then
		if not forceShow then HideUIPanel(pf) end
		return
	end
	if not (pf and pf:IsShown()) then
		if not ShowProfessionsFrame then return end
		ShowProfessionsFrame()
		pf = ProfessionsFrame
		if not pf then return end
		if pf.SelectBookPage and not (pf.CraftingPage and pf.CraftingPage:IsShown()) then pf:SelectBookPage() end
	end
	self:CreateProfessionsTab()
	if not (self.professionsTab and self.professionsTab:IsShown()) then return end
	self:ShowProfessionsPanel(true)
	-- Blizzard öffnet beim Anzeigen ggf. den zuletzt gewählten Beruf neu (RecastSelectedProfession);
	-- dessen Auswahl kurz danach soll die Seite nicht gleich wieder schließen.
	if self.professionsPanel then self.professionsPanel.holdUntil = GetTime() + 1.5 end
end

-- Blizzard_Professions lädt erst beim ersten Öffnen eines Berufs.
local professionsWatcher = CreateFrame("Frame")
professionsWatcher:RegisterEvent("ADDON_LOADED")
professionsWatcher:RegisterEvent("PLAYER_LOGIN")
professionsWatcher:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" and name ~= "Blizzard_Professions" then return end
	if ProfessionsFrame then
		PickPocket:CreateProfessionsTab()
		self:UnregisterAllEvents()
	end
end)
