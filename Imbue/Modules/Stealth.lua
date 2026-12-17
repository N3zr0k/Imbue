local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Schleichen: schaltet Blizzards Charakterhervorhebung (Kreis/Umriss/Symbol) und die Silhouette
-- bei Verdeckung nur, solange man schleicht. Beides sind reine CVars (Forever 1.60.1 nutzt die
-- Mainline-Einstellungen: findYourselfModeCircle/-Outline/-Icon, findYourselfAnywhere,
-- occludedSilhouettePlayer). Keine Library nötig, nur SetCVar.
-- Die Werte von vor dem Schleichen werden im Charakter-Speicher gemerkt und danach zurückgesetzt,
-- damit eine eigene Blizzard-Einstellung erhalten bleibt; ohne eigene Einstellung heißt das „aus“.
local Stealth = Imbue:NewModule("Stealth", "AceEvent-3.0")

-- Bitwerte wie in Blizzards Auswahlliste: Kreis 1, Umriss 2, Symbol 4.
local MODE_CVARS = {
	{ bit = 1, cvar = "findYourselfModeCircle" },
	{ bit = 2, cvar = "findYourselfModeOutline" },
	{ bit = 4, cvar = "findYourselfModeIcon" },
}
local SILHOUETTE_CVAR = "occludedSilhouettePlayer"
local ANYWHERE_CVAR = "findYourselfAnywhere"

Imbue.defaults.profile.stealth = {
	enabled = false,       -- Sven: als Option schaltbar, Standard aus
	highlight = true,
	highlightMode = 2,     -- Umriss
	silhouette = false,
}
-- Werte vor dem Schleichen stehen in Imbue.db.char.stealthSaved; nil = gerade nichts umgestellt.

local function db()
	return Imbue.db.profile.stealth
end

local GetCVarRaw = (C_CVar and C_CVar.GetCVar) or GetCVar
local SetCVarRaw = (C_CVar and C_CVar.SetCVar) or SetCVar

local function Exists(cvar)
	local ok, value = pcall(GetCVarRaw, cvar)
	return ok and value ~= nil
end

local function Read(cvar)
	local ok, value = pcall(GetCVarRaw, cvar)
	return ok and Imbue.Safe(value) or nil
end

-- Gesicherte CVars lassen sich im Kampf nicht setzen; SetCVar gibt dann nichts zurück statt
-- ADDON_ACTION_BLOCKED. Darum vorher prüfen und nach dem Kampf nachholen.
local function IsSecure(cvar)
	local info = C_CVar and C_CVar.GetCVarInfo
	if not info then return false end
	local ok, _, _, _, _, _, secure = pcall(info, cvar)
	return ok and Imbue.Safe(secure) and true or false
end

local pending = false

local function Write(cvar, value)
	if not Exists(cvar) then return true end
	value = tostring(value)
	if Read(cvar) == value then return true end
	if InCombatLockdown() and IsSecure(cvar) then return false end
	local ok, result = pcall(SetCVarRaw, cvar, value)
	-- Altes SetCVar gibt nichts zurück; dann zählt, ob der Wert jetzt stimmt.
	if not ok then return false end
	if result == nil then return Read(cvar) == value end
	return result and true or false
end

-- Alle CVars, die das Modul beim Schleichen anfassen kann.
local function Managed()
	local list = { ANYWHERE_CVAR, SILHOUETTE_CVAR }
	for _, entry in ipairs(MODE_CVARS) do list[#list + 1] = entry.cvar end
	return list
end

-- Blizzards Hervorhebung als Bitwert (0 = aus), so wie sie gerade eingestellt ist.
local function BlizzardMode()
	local mode = 0
	for _, entry in ipairs(MODE_CVARS) do
		if Read(entry.cvar) == "1" then mode = mode + entry.bit end
	end
	return mode
end

-- Hat der Spieler die Hervorhebung schon selbst eingeschaltet (nicht Imbue), bleibt sie unberührt
-- und ihre Art gilt (Sven 2026-12-11). Solange Imbue umgestellt hat, stehen die Ausgangswerte in
-- saved; dann zählt deren Stand, nicht der eigene Sollwert.
local function OwnHighlight(saved)
	if saved and saved[MODE_CVARS[1].cvar] ~= nil then
		for _, entry in ipairs(MODE_CVARS) do
			if saved[entry.cvar] == "1" then return true end
		end
		return false
	end
	return BlizzardMode() > 0
end
Stealth.OwnHighlight = function() return Imbue.db and OwnHighlight(Imbue.db.char.stealthSaved) or false end

-- Sollwerte im Schleichen; nur was eingeschaltet ist, wird überschrieben.
local function Wanted(saved)
	local opts, wanted = db(), {}
	if opts.highlight and not OwnHighlight(saved) then
		local mode = opts.highlightMode or 2
		for _, entry in ipairs(MODE_CVARS) do
			wanted[entry.cvar] = bit.band(mode, entry.bit) ~= 0 and "1" or "0"
		end
		wanted[ANYWHERE_CVAR] = mode > 0 and "1" or "0"
	end
	if opts.silhouette then wanted[SILHOUETTE_CVAR] = "1" end
	return wanted
end

local function IsStealthedNow()
	return IsStealthed and Imbue.Safe(IsStealthed()) and true or false
end

function Stealth:Apply()
	if not Imbue.db then return end
	local char = Imbue.db.char
	local active = db().enabled and IsStealthedNow()
	local failed = false
	if active then
		local wanted = Wanted(char.stealthSaved)
		-- Ausgangswerte nur beim ersten Umstellen merken, sonst würde der eigene Sollwert gespeichert.
		char.stealthSaved = char.stealthSaved or {}
		for _, cvar in ipairs(Managed()) do
			if wanted[cvar] then
				if char.stealthSaved[cvar] == nil then char.stealthSaved[cvar] = Read(cvar) end
				if not Write(cvar, wanted[cvar]) then failed = true end
			elseif char.stealthSaved[cvar] ~= nil then
				-- Option während des Schleichens ausgeschaltet: diesen Teil gleich zurückgeben.
				if Write(cvar, char.stealthSaved[cvar]) then char.stealthSaved[cvar] = nil else failed = true end
			end
		end
	elseif char.stealthSaved then
		for cvar, value in pairs(char.stealthSaved) do
			if Write(cvar, value) then char.stealthSaved[cvar] = nil else failed = true end
		end
		if not next(char.stealthSaved) then char.stealthSaved = nil end
	end
	pending = failed
	Imbue:Debug("stealth", active and "on" or "off", failed and "(nach dem Kampf nachholen)" or "")
end

function Stealth:OnEnable()
	-- UPDATE_STEALTH fehlt manchen Classic-Builds; Schleichen ist beim Schurken auch eine Gestalt.
	pcall(self.RegisterEvent, self, "UPDATE_STEALTH", "Apply")
	pcall(self.RegisterEvent, self, "UPDATE_SHAPESHIFT_FORM", "Apply")
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "Apply")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		if pending then self:Apply() end
	end)
	Imbue.db.RegisterCallback(self, "OnProfileChanged", "Apply")
	Imbue.db.RegisterCallback(self, "OnProfileCopied", "Apply")
	Imbue.db.RegisterCallback(self, "OnProfileReset", "Apply")
	-- Nach Absturz oder Ausloggen im Schleichen stellt der erste Aufruf die alten Werte wieder her.
	self:Apply()
end

-- Optionen ---------------------------------------------------------------------

-- Texte der Auswahl aus Blizzards eigenen Strings, damit sie genau wie im Spielmenü heißen.
local function G(name, fallback)
	local value = _G[name]
	return type(value) == "string" and value or fallback
end

local function ModeValues()
	return {
		[1] = G("SELF_HIGHLIGHT_MODE_CIRCLE", L["Circle"]),
		[2] = G("SELF_HIGHLIGHT_MODE_OUTLINE", L["Outline"]),
		[4] = G("SELF_HIGHLIGHT_MODE_ICON", L["Icon"]),
		[3] = G("SELF_HIGHLIGHT_MODE_CIRCLE_AND_OUTLINE", L["Circle and outline"]),
		[5] = G("SELF_HIGHLIGHT_MODE_CIRCLE_AND_ICON", L["Circle and icon"]),
		[6] = G("SELF_HIGHLIGHT_MODE_OUTLINE_AND_ICON", L["Outline and icon"]),
		[7] = G("SELF_HIGHLIGHT_MODE_CIRCLE_OUTLINE_AND_ICON", L["Circle, outline and icon"]),
	}
end

local function Off() return not db().enabled end

local function Toggle(key, name, desc, order, disabled)
	return {
		type = "toggle",
		name = name,
		desc = desc,
		width = "full",
		order = order,
		disabled = disabled,
		get = function() return db()[key] end,
		set = function(_, value)
			db()[key] = value
			Stealth:Apply()
		end,
	}
end

Imbue.optionPages.stealth = {
	type = "group",
	name = L["Stealth"],
	order = 40,
	arg = {
		status = function() return db().enabled end,
		setStatus = function(value)
			db().enabled = value and true or false
			Stealth:Apply()
		end,
		summary = function() return L["STEALTH_CARD"] end,
		icon = "Interface\\Icons\\Ability_Stealth",
	},
	args = {
		intro = { type = "description", name = L["STEALTH_INTRO"], fontSize = "medium", order = 0 },
		enabled = Toggle("enabled", L["Module enabled"], L["STEALTH_ENABLED_DESC"], 1),
		highlightHeader = { type = "header", name = function() return G("SELF_HIGHLIGHT_OPTION", L["Self highlight"]) end, order = 2 },
		highlight = Toggle("highlight", L["Self highlight while stealthed"], L["STEALTH_HIGHLIGHT_DESC"], 2.1, Off),
		highlightMode = {
			type = "select",
			name = L["Highlight style"],
			order = 2.2,
			values = ModeValues,
			sorting = { 1, 2, 4, 3, 5, 6, 7 },
			desc = function() return Stealth.OwnHighlight() and L["STEALTH_OWN_HIGHLIGHT"] or nil end,
			disabled = function() return Off() or not db().highlight or Stealth.OwnHighlight() end,
			-- Eigene Blizzard-Einstellung: deren Art anzeigen, weil sie dann gilt.
			get = function()
				if Stealth.OwnHighlight() then
					local saved = Imbue.db.char.stealthSaved
					if saved and saved[MODE_CVARS[1].cvar] ~= nil then
						local mode = 0
						for _, entry in ipairs(MODE_CVARS) do
							if saved[entry.cvar] == "1" then mode = mode + entry.bit end
						end
						return mode
					end
					return BlizzardMode()
				end
				return db().highlightMode
			end,
			set = function(_, value)
				db().highlightMode = value
				Stealth:Apply()
			end,
		},
		ownHighlight = {
			type = "description",
			name = function() return "|cff9aa3ad" .. L["STEALTH_OWN_HIGHLIGHT"] .. "|r" end,
			order = 2.3,
			hidden = function() return not Stealth.OwnHighlight() end,
		},
		silhouetteHeader = { type = "header", name = function() return G("SHOW_SILHOUETTE_OPTION", L["Silhouette when obscured"]) end, order = 3 },
		silhouette = Toggle("silhouette", L["Silhouette while stealthed"], L["STEALTH_SILHOUETTE_DESC"], 3.1, Off),
		note = { type = "description", name = "\n|cff9aa3ad" .. L["STEALTH_NOTE"] .. "|r", order = 10 },
	},
}
