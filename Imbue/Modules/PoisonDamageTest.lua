local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue = ns.Imbue

-- Machbarkeitstest Giftschaden-Zahlen (nur mit /imbue debug aktiv, kein Modul, keine Optionen).
-- Das Kampflog ist in Forever gesperrt; übrig bleibt UNIT_COMBAT (Ziel, Art, Menge, Schadensschule,
-- aber ohne Verursacher). Der Test prüft im Spiel:
--   1. Kommen Naturschaden-Treffer (Schule 8) am Ziel/Namensschild an, und sind Menge/Schule lesbar
--      oder „secret“?
--   2. Lässt sich Gift zuordnen: Tödliches Gift = eigene Gift-Aura auf dem Gegner,
--      Sofortgift = Naturtreffer kurz nach einem eigenen körperlichen Treffer.
-- Jeder Naturtreffer erscheint als grüne Zahl mit Giftsymbol über dem Namensschild und als Chatzeile.

local NATURE = 8
local PHYSICAL = 1
local POISON_ICON = 132290 -- Spielsymbol Tödliches Gift (Ability_Rogue_DualWeild), nur zur Laufzeit
local FLOAT_TIME, FLOAT_RISE = 1.2, 45

local lastPhysical = {} -- [unit] = GetTime() des letzten körperlichen Treffers

local function IsSecret(v) return issecretvalue and issecretvalue(v) or false end

local function PlateFor(unit)
	if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) or unit:find("target", 2, true) then return nil end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	return ok and plate or nil
end

-- Eigene Gift-Aura auf dem Gegner (eigene Auren sind auch im Kampf lesbar). Erkennung über den Namen,
-- da es viele Ränge gibt; für den Test genügt das.
local function MyPoisonAura(unit)
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return "?" end
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL|PLAYER")
		if not ok then return "err" end
		if not aura then break end
		local name = Imbue.Safe(aura.name)
		if type(name) == "string" and (name:find("Gift") or name:find("Poison")) then
			local stacks = Imbue.Safe(aura.applications)
			return name .. (stacks and stacks > 1 and (" x" .. stacks) or "")
		end
	end
	return "-"
end

-- Schwebende Zahlen ----------------------------------------------------------

local pool = {}

local function Acquire()
	for _, f in ipairs(pool) do if not f:IsShown() then return f end end
	local f = CreateFrame("Frame", nil, UIParent)
	f:SetSize(120, 24)
	f:SetFrameStrata("HIGH")
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(18, 18)
	f.icon:SetTexture(POISON_ICON)
	f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.text = f:CreateFontString(nil, "OVERLAY")
	f.text:SetFont(STANDARD_TEXT_FONT, 20, "OUTLINE")
	f.text:SetPoint("LEFT", f.icon, "RIGHT", 3, 0)
	f.icon:SetPoint("LEFT", f, "LEFT", 0, 0)
	f:SetScript("OnUpdate", function(self)
		local t = (GetTime() - self.start) / FLOAT_TIME
		if t >= 1 then self:Hide() return end
		self:ClearAllPoints()
		self:SetPoint("BOTTOM", self.anchor, "TOP", self.dx, 8 + t * FLOAT_RISE)
		self:SetAlpha(t < 0.7 and 1 or (1 - t) / 0.3)
	end)
	pool[#pool + 1] = f
	return f
end

local function ShowNumber(unit, amount, crit, attributed)
	local plate = PlateFor(unit)
	local anchor = plate or (unit == "target" and _G.TargetFrame) or nil
	if not anchor then return end
	local f = Acquire()
	f.anchor, f.start, f.dx = anchor, GetTime(), math.random(-20, 20)
	-- Grün = eindeutig eigenes Gift, gelbgrün = Naturschaden ohne Zuordnung.
	if attributed then f.text:SetTextColor(0.37, 1, 0.31) else f.text:SetTextColor(0.75, 0.85, 0.3) end
	f.text:SetFont(STANDARD_TEXT_FONT, crit and 26 or 20, "OUTLINE")
	-- Secret-Mengen darf SetText anzeigen, rechnen/vergleichen geht damit nicht.
	if not pcall(f.text.SetText, f.text, amount) then f.text:SetText("?") end
	f:Show()
end

-- Auswertung --------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("UNIT_COMBAT")
frame:SetScript("OnEvent", function(_, _, unit, action, flag, amount, school)
	if not Imbue:IsDebug() or type(unit) ~= "string" then return end
	if unit ~= "target" and not unit:match("^nameplate%d+$") then return end
	local now = GetTime()
	if IsSecret(school) or IsSecret(action) then
		Imbue:Print(("|cff5fff4f[Gift-Test]|r %s: Art/Schule secret (Menge secret: %s)"):format(unit, tostring(IsSecret(amount))))
		return
	end
	if school == PHYSICAL and action == "WOUND" then lastPhysical[unit] = now return end
	if school ~= NATURE then return end
	local aura = MyPoisonAura(unit)
	local swing = lastPhysical[unit] and (now - lastPhysical[unit]) or nil
	local instant = swing and swing <= 0.3
	local attributed = instant or aura ~= "-"
	local amountText = IsSecret(amount) and "secret" or tostring(amount)
	Imbue:Print(("|cff5fff4f[Gift-Test]|r %s %s %s Menge=%s Schule=%d | eigene Aura: %s | seit Schlag: %s"):format(
		unit, tostring(action), tostring(flag or ""), amountText, school, aura,
		swing and ("%.2f s"):format(swing) or "-"))
	if action == "WOUND" then ShowNumber(unit, amount, flag == "CRITICAL", attributed) end
end)
