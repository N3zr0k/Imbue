local ADDON_NAME, ns = ...

-- Imbue ist ein reines Schurken-Addon (Sven 2026-12-13). Bei jeder anderen Klasse bricht jede
-- Datei sofort ab: kein Addon-Objekt, keine Optionen, kein Befehl, kein Minimap-/Sammelknopf-
-- Eintrag, keine Events. ImbueDB wird nicht angefasst, die Daten (auch kontoweite
-- Taschendiebstahl-Statistik) bleiben darum unverändert gespeichert. Die Klasse ist beim Laden
-- der Dateien schon bekannt; liefert der Client ausnahmsweise keine, lädt Imbue normal.
local _, playerClass = UnitClass("player")
ns.inactive = playerClass ~= nil and playerClass ~= "ROGUE"
if ns.inactive then return end

local Imbue = LibStub("AceAddon-3.0"):NewAddon(ADDON_NAME, "AceConsole-3.0", "AceEvent-3.0")
local L = LibStub("AceLocale-3.0"):GetLocale(ADDON_NAME)

ns.Imbue = Imbue
ns.L = L
-- Global, damit externe Erweiterungs-Addons sich als Modul anhängen können (Prinzip Scrap/DBM).
_G.Imbue = Imbue

-- Classic-Clients haben je nach Build nur eine der beiden Varianten.
local GetAddOnMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata

-- Version und Autor kommen ausschließlich aus der TOC.
Imbue.version = GetAddOnMetadata(ADDON_NAME, "Version") or "?"
Imbue.author = GetAddOnMetadata(ADDON_NAME, "Author") or "?"

local defaults = {
	global = {
		-- Debug ist ein Entwicklerschalter und soll nicht mit dem Profil wechseln.
		debug = false,
		-- Graue Hilfetexte unter den Optionen (Allgemein › Hilfetexte); gilt für alle Profile.
		showHelp = true,
	},
	profile = {},
}

-- Module tragen hier ihre Profil-Defaults ein, bevor OnInitialize die DB anlegt.
Imbue.defaults = defaults
-- Jedes Modul trägt hier seine eigene Seite der Optionen-Seitenleiste ein (Options.lua liest es bei jedem Aufbau).
Imbue.optionPages = {}
-- Alter Name, damit Erweiterungs-Addons, die noch generalOptions nutzen, weiter erscheinen.
Imbue.generalOptions = Imbue.optionPages

function Imbue:OnInitialize()
	self.db = LibStub("AceDB-3.0"):New("ImbueDB", defaults, true)
	self:SetupOptions()
	self:SetupCommands()
end

function Imbue:OnEnable()
	self:Debug("enabled", self.version)
end

-- Helfer -------------------------------------------------------------------

function Imbue:IsDebug()
	return self.db and self.db.global.debug
end

function Imbue:SetDebug(enabled)
	self.db.global.debug = enabled and true or false
	self:Print(enabled and L["Debug mode enabled."] or L["Debug mode disabled."])
end

function Imbue:Debug(...)
	if not self:IsDebug() then return end
	self:Print("|cff888888[debug]|r", ...)
end

-- Löst einen Pfad wie "C_TooltipInfo.GetBagItem" gegen _G auf. Der Forever-Client
-- mischt Classic- und Retail-APIs, darum wird vor jeder Nutzung geprüft statt
-- nach Client-Version verzweigt.
function Imbue:GetAPI(path)
	local value = _G
	for part in path:gmatch("[^%.]+") do
		if type(value) ~= "table" then return nil end
		value = value[part]
	end
	return value
end

function Imbue:HasAPI(path)
	return self:GetAPI(path) ~= nil
end

-- Prüft, ob ein Objekt eine Methode besitzt (z. B. Frame:HookScript).
function Imbue:HasMethod(object, method)
	return type(object) == "table" and type(object[method]) == "function"
end

-- Lebensbalken eines Namensschilds. Classic Era und Retail führen ihn seit dem
-- Nameplate-Umbau unter UnitFrame.HealthBarsContainer.healthBar; ältere Varianten direkt am UnitFrame.
function Imbue:GetNameplateHealthBar(plate)
	local unitFrame = type(plate) == "table" and plate.UnitFrame
	if type(unitFrame) ~= "table" then return nil end
	local container = unitFrame.HealthBarsContainer
	if type(container) == "table" and (container.healthBar or container.HealthBar) then
		return container.healthBar or container.HealthBar
	end
	return unitFrame.healthBar or unitFrame.HealthBar
end

-- Lebensbalken des Blizzard-Zielfensters: Classic hat den globalen Namen, Retail nur den Pfad.
function Imbue:GetTargetFrameHealthBar()
	if _G.TargetFrameHealthBar then return _G.TargetFrameHealthBar end
	local content = _G.TargetFrame and _G.TargetFrame.TargetFrameContent
	local main = content and content.TargetFrameContentMain
	local container = main and main.HealthBarsContainer
	return container and container.HealthBar or nil
end

-- Sichtbares Unit-Frame einer Einheit ("target", "player") im Spiel, egal von welchem Addon:
-- Blizzards Frame (TargetFrame/PlayerFrame) oder jedes Frame mit Attribut bzw. Feld unit = Einheit
-- (so arbeiten oUF/ElvUI und die meisten Unit-Frame-Addons). Das größte sichtbare gewinnt; Teile
-- eines Frames (Balken mit eigenem unit-Feld) sind kleiner und fallen so heraus. Nur lesend.
local BLIZZARD_UNIT_FRAMES = { target = "TargetFrame", player = "PlayerFrame", focus = "FocusFrame" }

local function PlainValue(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

local function UnitOf(frame)
	local ok, unit = pcall(frame.GetAttribute, frame, "unit")
	unit = ok and PlainValue(unit) or nil
	if unit == nil then unit = rawget(frame, "unit") end
	return unit
end

-- Ein Unit-Frame hat einen sichtbaren Lebensbalken (StatusBar). Retail-Spielerfenster: PlayerFrame >
-- PlayerFrameContent > PlayerFrameContentMain > HealthBarsContainer > HealthBar = Ebene 4.
local function HasVisibleBar(frame, depth)
	if depth > 6 then return false end
	for _, child in ipairs({ frame:GetChildren() }) do
		if not (child.IsForbidden and child:IsForbidden()) and PlainValue(child:IsVisible()) then
			if child:IsObjectType("StatusBar") and (PlainValue(child:GetEffectiveAlpha()) or 1) > 0.05 then return true end
			if HasVisibleBar(child, depth + 1) then return true end
		end
	end
	return false
end

-- Fläche auf dem Bildschirm, wenn das Frame wirklich zu sehen ist (sichtbar, nicht durchsichtig,
-- auf dem Bildschirm, mit Lebensbalken), sonst nil. Unsichtbare Klickflächen und versteckte
-- Blizzard-Frames (Alpha 0, wie manche Addons sie verstecken) fallen so heraus.
local function ScreenArea(frame, trusted)
	if (frame.IsForbidden and frame:IsForbidden()) or not PlainValue(frame:IsVisible()) then return nil end
	if (PlainValue(frame:GetEffectiveAlpha()) or 1) < 0.05 then return nil end
	local w, h = PlainValue(frame:GetWidth()), PlainValue(frame:GetHeight())
	if not (w and h) or w < 60 or h < 16 then return nil end
	local scale = PlainValue(frame:GetEffectiveScale()) or 1
	local left, bottom = PlainValue(frame:GetLeft()), PlainValue(frame:GetBottom())
	local screenW, screenH = UIParent:GetWidth() * UIParent:GetEffectiveScale(), UIParent:GetHeight() * UIParent:GetEffectiveScale()
	if not (left and bottom) then return nil end
	left, bottom = left * scale, bottom * scale
	if left + w * scale < 0 or bottom + h * scale < 0 or left > screenW or bottom > screenH then return nil end
	if not trusted and not HasVisibleBar(frame, 1) then return nil end
	return w * h * scale * scale
end

-- Blizzards Frame gewinnt, wenn es zu sehen ist (auch wenn ein Addon es nur umgestaltet);
-- sonst das größte sichtbare Unit-Frame eines Addons.
function Imbue:FindUnitFrame(unit)
	local blizzard = _G[BLIZZARD_UNIT_FRAMES[unit] or ""]
	if blizzard then
		-- Blizzards Frame ist sicher ein Unit-Frame; nur sichtbar und auf dem Bildschirm muss es sein.
		local ok, area = pcall(ScreenArea, blizzard, true)
		if ok and area then return blizzard end
	end
	local best, bestArea
	if EnumerateFrames then
		local frame, count = EnumerateFrames(), 0
		while frame and count < 50000 do
			count = count + 1
			if frame ~= blizzard then
				pcall(function()
					if not (frame.IsForbidden and frame:IsForbidden()) and UnitOf(frame) == unit then
						local area = ScreenArea(frame)
						if area and (not bestArea or area > bestArea) then best, bestArea = frame, area end
					end
				end)
			end
			frame = EnumerateFrames(frame)
		end
	end
	return best
end

-- Porträt des Blizzard-Spielerfensters (Textur): Classic global, Retail nur über den Pfad.
function Imbue:GetPlayerFramePortrait()
	if _G.PlayerPortrait then return _G.PlayerPortrait end
	local container = _G.PlayerFrame and _G.PlayerFrame.PlayerFrameContainer
	return container and container.PlayerPortrait or nil
end

-- Porträt des Blizzard-Zielfensters (Textur): Classic global, Retail nur über den Pfad.
function Imbue:GetTargetFramePortrait()
	if _G.TargetFramePortrait then return _G.TargetFramePortrait end
	local container = _G.TargetFrame and _G.TargetFrame.TargetFrameContainer
	return container and container.Portrait or nil
end

-- Energie-/Manabalken des Blizzard-Zielfensters: Classic global, Retail nur über den Pfad.
function Imbue:GetTargetFrameManaBar()
	if _G.TargetFrameManaBar then return _G.TargetFrameManaBar end
	local content = _G.TargetFrame and _G.TargetFrame.TargetFrameContent
	local main = content and content.TargetFrameContentMain
	return main and main.ManaBar or nil
end

-- Maße des Blizzard-Namensschilds für die Vorschau in den Optionen. Ist gerade ein Namensschild
-- sichtbar, wird es ausgemessen; sonst aus den Spieleinstellungen (Oberfläche › Namen) gerechnet:
-- Blizzard-Grundmaß 110 × 4 px, „Größere Namensplaketten“ setzt NamePlateHorizontalScale 1.4 und
-- NamePlateVerticalScale 2.7, nameplateGlobalScale und nameplateSelectedScale vergrößern alles.
local function CVarNumber(name, fallback)
	local get = (C_CVar and C_CVar.GetCVar) or GetCVar
	local ok, value = pcall(get, name)
	return ok and tonumber(value) or fallback
end

function Imbue:GetNameplateSettings()
	local horizontal = CVarNumber("NamePlateHorizontalScale", 1)
	local vertical = CVarNumber("NamePlateVerticalScale", 1)
	return {
		larger = horizontal > 1.05 or vertical > 1.05,
		horizontal = horizontal,
		vertical = vertical,
		global = CVarNumber("nameplateGlobalScale", 1),
		selected = CVarNumber("nameplateSelectedScale", 1),
	}
end

function Imbue:GetNameplateMetrics()
	local settings = self:GetNameplateSettings()
	local scale = settings.global * settings.selected
	local metrics = {
		width = 110 * settings.horizontal * scale,
		height = 4 * settings.vertical * scale,
		scale = scale,
		texture = "Interface\\TargetingFrame\\UI-TargetingFrame-BarFill",
	}
	-- Am liebsten das Namensschild des Ziels, sonst irgendein sichtbares.
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
	local isTarget = plate ~= nil
	if not plate then
		local plates = C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates()
		plate = type(plates) == "table" and plates[1]
	end
	local bar = plate and self:GetNameplateHealthBar(plate)
	if bar then
		pcall(function()
			local w, h = bar:GetWidth(), bar:GetHeight()
			local ratio = bar:GetEffectiveScale() / UIParent:GetEffectiveScale() * (isTarget and 1 or settings.selected)
			if not (issecretvalue and (issecretvalue(w) or issecretvalue(h))) and w > 0 and h > 0 then
				metrics.width, metrics.height = w * ratio, h * ratio
				-- Vorlage für die Vorschau: Grafik dieses Namensschilds wird übernommen.
				metrics.source, metrics.ratio, metrics.unitFrame = bar, ratio, plate.UnitFrame
				metrics.boost = isTarget and 1 or settings.selected
			end
			local tex = bar:GetStatusBarTexture()
			local atlas = tex and tex.GetAtlas and tex:GetAtlas()
			local file = tex and tex:GetTexture()
			metrics.atlas = type(atlas) == "string" and atlas ~= "" and atlas or nil
			metrics.texture = (type(file) == "string" or type(file) == "number") and file or metrics.texture
		end)
	end
	return metrics, settings
end

-- Zeile für die Optionen: welche Namensschild-Einstellungen die Vorschau gerade nutzt.
function Imbue:DescribeNameplateSettings()
	local L = ns.L
	local settings = self:GetNameplateSettings()
	return ("|cffffd100%s|r  %s: %s  ·  %s: %d %%"):format(L["Preview uses your game settings"],
		L["Larger nameplates"], settings.larger and L["on"] or L["off"],
		L["Nameplate scale"], math.floor(settings.global * 100 + 0.5))
end
