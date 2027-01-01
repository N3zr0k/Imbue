local ADDON_NAME, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

local AceConfig = LibStub("AceConfig-3.0")
local AceConfigDialog = LibStub("AceConfigDialog-3.0")

-- Aufbau nach Svens Mockup „Imbue Optionen im Spiel“: Übersicht, eine Seite je Modul und Profile.
-- Im Blizzard-Optionsfenster stehen die Seiten wie bei Svens anderen Addons als Unterpunkte unter
-- „Imbue“ in der linken Liste; das eigene Ace-Fenster (im Kampf) zeigt sie als Baum.
-- Module tragen ihre Seite in Imbue.optionPages ein.

-- Übersicht nach Svens Mockup „Übersicht neu“: Kopf mit Logo, Module als Karten mit Schalter und
-- Knopf, darunter Allgemein und Chatbefehle. Gezeichnet vom Widget ImbueOverview (Overview.lua).
local function Part(name, order, relWidth, hidden)
	return {
		type = "description",
		dialogControl = "ImbueOverview",
		name = name,
		width = relWidth and "relative" or "full",
		relWidth = relWidth,
		order = order,
		hidden = hidden,
	}
end

local function Section(text, order)
	return {
		type = "description",
		name = function() return ("\n|cffffd100%s|r"):format(text()) end,
		fontSize = "medium",
		width = "full",
		order = order,
	}
end

local function BuildOverview()
	local args = {
		header = Part("header", 1),
		modulesLabel = Section(function() return L["Modules"] end, 10),
		general = Part("general", 100, 0.5),
		commands = Part("commands", 101, 0.5),
	}
	-- Karten nebeneinander: Breite nach Zahl der sichtbaren Module.
	local visible = 0
	for _, page in pairs(Imbue.optionPages) do
		local hidden = page.hidden
		if type(hidden) == "function" then hidden = hidden() end
		if not hidden then visible = visible + 1 end
	end
	local rel = 1 / math.max(1, math.min(3, visible))
	local i = 0
	for key, page in pairs(Imbue.optionPages) do
		i = i + 1
		args["module_" .. key] = Part("module:" .. key, 20 + (page.order or i), rel, page.hidden)
	end
	args.spacer = { type = "description", name = " ", width = "full", order = 99 }
	return args
end

local function BuildOptions()
	local args = {
		overview = {
			type = "group",
			name = L["Overview"],
			order = 1,
			args = BuildOverview(),
		},
		profiles = (function()
			local group = LibStub("AceDBOptions-3.0"):GetOptionsTable(Imbue.db)
			group.name = L["Profiles"]
			group.order = 1000
			return group
		end)(),
	}
	for key, page in pairs(Imbue.optionPages) do
		page.type = "group"
		page.inline = false
		args[key] = page
	end
	return {
		type = "group",
		-- Seitentitel „IMBUE - Seite“: IMBUE weiß mit grünem U (Svens Vorgabe), Rest Blizzard-Gold.
		name = function() return Imbue:ColoredName() end,
		childGroups = "tree",
		args = args,
	}
end

local function PageName(page)
	return type(page.name) == "function" and page.name() or page.name
end

-- Addon-Symbol und Name in Imbue-Farben (Svens Logo: IMBUE hell, nur das U giftgrün).
-- Blizzards Listen zeigen keine TOC-Symbole, deshalb als eingebettete Grafik im Namen.
-- Svens Vorgabe: Blizzards Giftsymbol (Atlas), kein eigenes Bild.
Imbue.ICON_ATLAS = "icons_64x64_poison"
Imbue.ICON_FALLBACK = "Interface\\Icons\\Ability_Poisons"
Imbue.COLORS = { primary = "5fff4f", secondary = "ffb454", text = "e6e6e6", muted = "9aa3ad" }

-- Setzt das Addon-Symbol auf eine Textur (Atlas, sonst Rückfall).
function Imbue:SetIcon(tex)
	local ok, result = false, nil
	if tex.SetAtlas then ok, result = pcall(tex.SetAtlas, tex, self.ICON_ATLAS) end
	if not ok or result == false then tex:SetTexture(self.ICON_FALLBACK) end
end

function Imbue:IconMarkup(size)
	size = size or 16
	local hasAtlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(self.ICON_ATLAS)
	if hasAtlas then return ("|A:%s:%d:%d|a"):format(self.ICON_ATLAS, size, size) end
	return ("|T%s:%d:%d|t"):format(self.ICON_FALLBACK, size, size)
end

function Imbue:ColoredName()
	local c = self.COLORS
	return ("|cff%sIMB|r|cff%sU|r|cff%sE|r"):format(c.text, c.primary, c.text)
end

-- Kleine Symbole vor den Unterpunkten der Optionsliste (Mockup „Imbue in den Addon-Listen“).
local PAGE_ICONS = {
	comboPoints = "Interface\\Icons\\Ability_Rogue_Eviscerate",
	crowdControl = "Interface\\Icons\\Ability_CheapShot",
	exposeArmor = "Interface\\Icons\\Ability_Warrior_Riposte", -- Rüstung schwächen
	weapons = "Interface\\Icons\\INV_Sword_04",
	pickPocket = "Interface\\Icons\\INV_Misc_Bag_11",
	stealth = "Interface\\Icons\\Ability_Stealth",
	profiles = "Interface\\Icons\\INV_Misc_Gear_01",
}

local function PageLabel(key, text)
	local icon = PAGE_ICONS[key]
	return icon and ("|T%s:14:14|t %s"):format(icon, text) or text
end

function Imbue:SetupOptions()
	AceConfig:RegisterOptionsTable(ADDON_NAME, BuildOptions)
	local categoryName = self:IconMarkup(16) .. " " .. self:ColoredName()
	self.optionsCategoryName = categoryName
	-- Ab Ace3 r1390 muss die Kategorie-ID gemerkt und an Settings.OpenToCategory gereicht werden.
	-- „Imbue“ selbst zeigt die Übersicht, darunter je Seite ein Unterpunkt.
	self.optionsFrame, self.optionsCategoryID = AceConfigDialog:AddToBlizOptions(ADDON_NAME, categoryName, nil, "overview")
	self.pageFrames, self.pageCategoryIDs = {}, {}
	local sorted = {}
	for key, page in pairs(self.optionPages) do
		-- Seiten, die für diese Klasse ausgeblendet sind (z. B. Kombopunkte), gar nicht eintragen.
		local hidden = page.hidden
		if type(hidden) == "function" then hidden = hidden() end
		if not hidden then sorted[#sorted + 1] = { key = key, page = page } end
	end
	table.sort(sorted, function(a, b) return (a.page.order or 100) < (b.page.order or 100) end)
	sorted[#sorted + 1] = { key = "profiles", name = L["Profiles"] }
	for _, entry in ipairs(sorted) do
		local ok, frame, id = pcall(AceConfigDialog.AddToBlizOptions, AceConfigDialog, ADDON_NAME,
			PageLabel(entry.key, entry.name or PageName(entry.page)), categoryName, entry.key)
		if ok then
			self.pageFrames[entry.key], self.pageCategoryIDs[entry.key] = frame, id
		end
	end
	-- Das eigene Fenster hat Platz für Seitenleiste und Vorschau.
	AceConfigDialog:SetDefaultSize(ADDON_NAME, 900, 720)
end

-- Hilfetexte (Allgemein › Hilfetexte): graue kleine Zeile unter einer Option, nur sichtbar, wenn
-- eingeschaltet. Die Tooltips (desc) bleiben davon unberührt.
function Imbue:ShowHelp()
	return not self.db or self.db.global.showHelp ~= false
end

function Imbue:SetShowHelp(enabled)
	self.db.global.showHelp = enabled and true or false
	self:RefreshOptions()
end

-- text: Locale-Schlüssel-Ergebnis oder Funktion; extraHidden: weitere Bedingung zum Ausblenden.
function Imbue:HelpText(text, order, extraHidden)
	return {
		type = "description",
		name = function()
			local value = type(text) == "function" and text() or text
			return ("|cff%s%s|r"):format(self.COLORS.muted, value or "")
		end,
		fontSize = "small",
		width = "full",
		order = order,
		hidden = function()
			if not self:ShowHelp() then return true end
			return extraHidden and extraHidden() or false
		end,
	}
end

-- Neu zeichnen, z. B. nach einem Klick auf ein Zaubersymbol.
function Imbue:RefreshOptions()
	local registry = LibStub("AceConfigRegistry-3.0", true)
	if registry then pcall(registry.NotifyChange, registry, ADDON_NAME) end
end

-- page: optional Schlüssel einer Seite (z. B. "crowdControl"); ohne öffnet die Übersicht.
function Imbue:OpenOptions(page)
	local categoryID = page and self.pageCategoryIDs and self.pageCategoryIDs[page] or self.optionsCategoryID
	local frame = page and self.pageFrames and self.pageFrames[page] or self.optionsFrame
	-- Das Blizzard-Optionsfenster im Kampf zu öffnen kann tainten; dann das eigenständige Ace-Fenster nehmen.
	if not InCombatLockdown() and Settings and Settings.OpenToCategory and categoryID then
		Settings.OpenToCategory(categoryID)
	elseif not InCombatLockdown() and InterfaceOptionsFrame_OpenToCategory and frame then
		-- Zweimal aufrufen: bekannter Blizzard-Fehler, beim ersten Mal wird nur die Liste geöffnet.
		InterfaceOptionsFrame_OpenToCategory(frame)
		InterfaceOptionsFrame_OpenToCategory(frame)
	else
		AceConfigDialog:Open(ADDON_NAME)
		if page then AceConfigDialog:SelectGroup(ADDON_NAME, page) end
	end
end
