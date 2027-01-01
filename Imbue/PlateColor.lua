local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue = ns.Imbue
local Safe = Imbue.Safe

-- Farbe von Blizzards Lebensbalken (Namensschild, Zielfenster), in Schichten: Kontrolleffekt vor
-- Rüstung schwächen vor Quest-Gegner vor Blizzards eigener Farbe. Gegen Taint (siehe 0.1.45): keine Felder an Blizzards Tabellen, keine
-- Blizzard-Funktionen aufrufen, Farbwerte nie lesen oder vergleichen (können Secret sein), nur
-- durchreichen. Blizzard färbt den Balken selbst um (Bedrohung, Zielwechsel); hooksecurefunc merkt sich
-- diese Farbe und legt unsere wieder darüber.
local PlateColor = {}
Imbue.PlateColor = PlateColor

local LAYERS = { "cc", "expose", "quest" } -- Vorrang von vorn nach hinten
local layersOf = setmetatable({}, { __mode = "k" })   -- [healthBar] = { [layer] = Farbe }
local originalOf = setmetatable({}, { __mode = "k" })  -- [healthBar] = { r, g, b, a } zuletzt von Blizzard
local tinted = setmetatable({}, { __mode = "k" })      -- [healthBar] = true, solange eine eigene Farbe liegt
local hookedBars = setmetatable({}, { __mode = "k" })
local ownColorCall = false

local function SetBarColor(bar, r, g, b, a)
	ownColorCall = true
	pcall(bar.SetStatusBarColor, bar, r, g, b, a)
	ownColorCall = false
end

local function TopColor(bar)
	local layers = layersOf[bar]
	if not layers then return nil end
	for _, layer in ipairs(LAYERS) do
		if layers[layer] then return layers[layer] end
	end
end

local function Repaint(bar)
	local color = TopColor(bar)
	if color then
		tinted[bar] = true
		SetBarColor(bar, color[1], color[2], color[3], 1)
	elseif tinted[bar] then
		tinted[bar] = nil
		local original = originalOf[bar]
		if original then SetBarColor(bar, original[1], original[2], original[3], original[4]) end
	end
end

local function OnBlizzardColor(bar, r, g, b, a)
	if ownColorCall then return end
	originalOf[bar] = { r, g, b, a }
	local color = TopColor(bar)
	if color then SetBarColor(bar, color[1], color[2], color[3], 1) end
end

-- color = { r, g, b } oder nil (Schicht entfernen).
function PlateColor.Set(bar, layer, color)
	if not bar then return end
	local layers = layersOf[bar]
	if not color then
		if not (layers and layers[layer]) then return end
		layers[layer] = nil
		Repaint(bar)
		return
	end
	if not hookedBars[bar] then
		if not pcall(hooksecurefunc, bar, "SetStatusBarColor", OnBlizzardColor) then return end
		hookedBars[bar] = true
	end
	if not tinted[bar] then
		-- Farbe vor dem ersten Einfärben, falls Blizzard seit dem Haken noch nicht gefärbt hat.
		local ok, r, g, b, a = pcall(bar.GetStatusBarColor, bar)
		if ok then originalOf[bar] = { r, g, b, a } end
	end
	layers = layers or {}
	layersOf[bar] = layers
	layers[layer] = color
	Repaint(bar)
end

-- Quest-Gegner (Svens Wunsch 2026-12-10): Lebensbalken orange, solange der Gegner zu einer aktiven
-- Quest gehört. Forever hat dafür C_QuestLog.UnitIsRelatedToActiveQuest (seit 1.60.1); Rückfall
-- über die Questziel-Zeilen des Tooltips.
Imbue.defaults.profile.questPlates = {
	enabled = true,
	color = { 1, 0.55, 0.1, 1 }, -- orange
}

local function settings()
	return Imbue.db and Imbue.db.profile.questPlates
end

local function IsQuestEnemy(unit)
	local okAttack, attack = pcall(UnitCanAttack, "player", unit)
	if not (okAttack and Safe(attack)) then return false end
	local okDead, dead = pcall(UnitIsDead, unit)
	if okDead and Safe(dead) then return false end
	-- Sven 2026-12-10: nicht, wenn ein Fremder ihn getaggt hat (keine Beute, keine Questwertung). Frei
	-- oder von mir/meiner Gruppe angegriffen ist UnitIsTapDenied falsch.
	local okTap, tapDenied = pcall(UnitIsTapDenied, unit)
	if okTap and Safe(tapDenied) then return false end
	local api = C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest
	if api then
		local ok, related = pcall(api, unit)
		if ok then return Safe(related) == true end
	end
	local objective = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective
	if objective and C_TooltipInfo and C_TooltipInfo.GetUnit then
		local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
		if ok and type(data) == "table" and type(data.lines) == "table" then
			for _, line in ipairs(data.lines) do
				if Safe(line.type) == objective then return true end
			end
		end
	end
	return false
end

local function UpdatePlate(unit)
	if type(unit) ~= "string" or not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
	local okPlate, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	local bar = okPlate and plate and Imbue:GetNameplateHealthBar(plate)
	if not bar then return end
	local db = settings()
	PlateColor.Set(bar, "quest", db and db.enabled and IsQuestEnemy(unit) and db.color or nil)
end

function PlateColor.UpdateQuestPlates()
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local unit = Safe(plate.namePlateUnitToken) or (plate.UnitFrame and Safe(plate.UnitFrame.unit))
		if unit then UpdatePlate(unit) end
	end
end

-- Questlog-Ereignisse kommen gehäuft; einmal kurz danach reicht.
local pending = false
local function UpdateSoon()
	if pending then return end
	pending = true
	C_Timer.After(0.2, function()
		pending = false
		PlateColor.UpdateQuestPlates()
	end)
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "QUEST_LOG_UPDATE",
	"UNIT_QUEST_LOG_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "UNIT_HEALTH", "UNIT_FLAGS",
	"UNIT_FACTION" }) do
	pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, unit)
	if event == "NAME_PLATE_UNIT_ADDED" then
		UpdatePlate(unit)
	elseif event == "UNIT_HEALTH" or event == "UNIT_FLAGS" or event == "UNIT_FACTION" then
		-- Getaggt wird mit dem ersten Treffer; danach kann die Farbe wegfallen.
		if type(unit) == "string" and unit:match("^nameplate%d+$") then UpdatePlate(unit) end
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		-- Namensschilder werden recycelt: Quest-Farbe sofort weg.
		local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
		local bar = ok and plate and Imbue:GetNameplateHealthBar(plate)
		if bar then PlateColor.Set(bar, "quest", nil) end
	else
		UpdateSoon()
	end
end)
