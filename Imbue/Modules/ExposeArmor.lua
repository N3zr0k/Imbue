local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L
local Safe = Imbue.Safe

-- Rüstung schwächen am Lebensbalken von Namensschild und Zielfenster, solange der eigene Debuff
-- wirkt (Sven 2027-01-01). Drei Darstellungen zur Wahl: silberner Auswahlrahmen,
-- Schraffur, silberner Lebensbalken. Erkennung wie bei den Kontrolleffekten: lesbare Aura, sonst der
-- eigene Zauber (im Kampf verbirgt der Client Auren teilweise).
local ExposeArmor = Imbue:NewModule("ExposeArmor")
ExposeArmor.overlays = {} -- [Namensschild] = Overlay; Schilder werden recycelt, Overlays mit ihnen

local RANKS = { [8647] = true, [8649] = true, [8650] = true, [11197] = true, [11198] = true }
local DURATION = 30       -- Classic: alle Ränge 30 s
local MAX_POINTS = 5
local END_WARNING = 5     -- letzte Sekunden: schneller Puls
local AURA_GRACE = 1.0    -- so lange darf die Aura nach dem Zauber noch fehlen (Latenz)
local MAX_AURAS = 40
local HATCH = "Interface\\AddOns\\Imbue\\Media\\ExposeArmorHatch"
local HATCH_TILE = 16     -- Kantenlänge der Streifen-Textur in px

local STYLES = { "border", "hatch", "tint" }

Imbue.defaults.profile.exposeArmor = {
	enabled = true,
	style = "border",
	nameplates = true,
	targetOnly = false,
	targetFrame = true,
	pulseEnd = true,      -- letzte 5 s pulsieren
	color = { 0.75, 0.88, 0.95, 1 }, -- Stahlblau: hebt sich von Quest-Orange und den Kontrollfarben ab
	tintColor = { 0.78, 0.80, 0.84, 1 }, -- Silber für die Balkenfärbung (Sven 2027-01-01)
}

local function db()
	local profile = Imbue.db.profile.exposeArmor
	-- 0.5.21 hatte statt der Balkenfärbung einen Stahlrahmen (Sven: falsche Form).
	if profile.style == "frame" then profile.style = "tint" end
	-- Symbol mit Uhr und Stahlkante entfernt (Sven 2027-01-01) → silberner Auswahlrahmen.
	if profile.style == "icon" or profile.style == "edge" then profile.style = "border" end
	return profile
end

-- Silberner Lebensbalken über Blizzards eigene Farbe, als Schicht unter der Kontrollfarbe (PlateColor.lua).
local PlateColor = Imbue.PlateColor
local function ClearTint(overlay)
	if overlay.tintBar then PlateColor.Set(overlay.tintBar, "expose", nil) end
	overlay.tintBar = nil
end

-- Einheiten -------------------------------------------------------------------

local function PlateFor(unit)
	if type(unit) ~= "string" or not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
	if unit:find("target", 2, true) then return nil end -- GetNamePlateForUnit wirft bei targettarget & Co.
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	return ok and plate or nil
end

local function PlateToken(plate)
	if not plate then return nil end
	local token = Safe(plate.namePlateUnitToken)
	if type(token) ~= "string" and plate.UnitFrame then token = Safe(plate.UnitFrame.unit) end
	return type(token) == "string" and token or nil
end

local function KeyFor(unit)
	local ok, guid = pcall(UnitGUID, unit)
	guid = ok and Safe(guid) or nil
	return guid
end

local function IsTarget(unit)
	if unit == "target" then return true end
	local ok, value = pcall(UnitIsUnit, unit, "target")
	return ok and Safe(value) and true or false
end

local function Alive(unit)
	local ok, dead = pcall(UnitIsDead, unit)
	return not (ok and Safe(dead))
end

local function ComboPointsNow()
	local ok, cp
	if GetComboPoints then ok, cp = pcall(GetComboPoints, "player", "target") end
	if not ok and UnitPower then
		local powerType = Enum and Enum.PowerType and Enum.PowerType.ComboPoints or 14
		ok, cp = pcall(UnitPower, "player", powerType)
	end
	cp = ok and Safe(cp)
	return type(cp) == "number" and cp or 0
end

-- Erkennung -------------------------------------------------------------------

local castByKey = {}   -- [GUID] = { expiration, duration, points, castAt }
local comboAtSend = 0  -- bei SUCCEEDED sind die Punkte schon verbraucht
local testUntil        -- Probelauf aus den Optionen: Ablaufzeit am aktuellen Ziel

local function GetAura(unit, index)
	if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, "HARMFUL")
		if not ok then return nil, true end
		return aura
	end
	if UnitAura then
		local ok, name, icon, _, _, duration, expirationTime, source, _, _, spellId = pcall(UnitAura, unit, index, "HARMFUL")
		if not ok then return nil, true end
		if name then
			return { icon = icon, duration = duration, expirationTime = expirationTime, spellId = spellId, sourceUnit = source }
		end
	end
end

-- Gefunden → Tabelle; sicher nicht da → false; nicht feststellbar (gesperrt/secret) → nil.
local function FromAuras(unit)
	local certain = true
	for i = 1, MAX_AURAS do
		local aura, blocked = GetAura(unit, i)
		if blocked then return nil end
		if not aura then break end
		local spellId = Safe(aura.spellId)
		if not spellId then
			certain = false
		elseif RANKS[spellId] then
			local source = Safe(aura.sourceUnit)
			local duration, expiration = Safe(aura.duration), Safe(aura.expirationTime)
			-- Fremde Quelle (z. B. anderer Schurke) zählt nicht: es geht um die eigene Planung.
			if source == "player" and duration and duration > 0 and expiration then
				return { expiration = expiration, duration = duration, icon = aura.icon }
			elseif source == nil then
				certain = false
			end
		end
	end
	return certain and false or nil
end

local function FindState(unit)
	if testUntil and IsTarget(unit) then
		if testUntil > GetTime() then
			return { expiration = testUntil, duration = DURATION, points = 4 }
		end
		testUntil = nil
	end
	local key = KeyFor(unit)
	local cast = key and castByKey[key]
	if cast and cast.expiration <= GetTime() then
		castByKey[key] = nil
		cast = nil
	end
	local aura = FromAuras(unit)
	if aura then
		-- Aura ist maßgeblich für die Zeit; Stärke kennt nur der gemerkte Zauber.
		aura.points = cast and cast.points or nil
		return aura
	end
	if aura == false and cast and GetTime() - cast.castAt > AURA_GRACE then
		-- Lesbar und nicht da: verfehlt, ausgewichen oder schon entfernt.
		castByKey[key] = nil
		return nil
	end
	return cast
end

-- Darstellung -----------------------------------------------------------------

local function Pulse(remaining)
	if not db().pulseEnd then return 1 end
	local t = GetTime()
	if remaining <= END_WARNING then return 0.45 + 0.55 * math.abs(math.cos(t * math.pi * 1.6)) end
	return 1
end

-- Der Auswahlrahmen pulsiert immer (Svens Wunsch), kurz vor Ablauf schneller.
local function BorderPulse(remaining)
	local t = GetTime()
	if db().pulseEnd and remaining <= END_WARNING then return 0.45 + 0.55 * math.abs(math.cos(t * math.pi * 1.6)) end
	return 0.6 + 0.4 * math.abs(math.cos(t * math.pi / 1.6))
end

local function Height(frame)
	local ok, h = pcall(frame.GetHeight, frame)
	h = ok and Safe(h)
	return type(h) == "number" and h or 0
end

local function LayoutHatch(overlay, fraction, alpha)
	local okW, w = pcall(overlay.GetWidth, overlay)
	local width = (okW and Safe(w) or 0) * fraction
	local height = Height(overlay)
	local tex = overlay.hatch
	if width < 0.5 then tex:Hide() return end
	tex:SetWidth(width)
	tex:SetTexCoord(0, width / HATCH_TILE, 0, math.max(height, 1) / HATCH_TILE)
	local r, g, b = unpack(db().color)
	tex:SetVertexColor(r, g, b, 0.6 * alpha)
	tex:Show()
end

-- A: Blizzards gelber Auswahlrahmen am Namensschild des Ziels (Lebensbalken healthBar.selectedBorder,
-- Stufenkästchen PlayerLevelDiffFrame.selectedBorder, Forever-Quellcode „Camelot“) wird silbern.
-- Die Atlanten sind gelb eingefärbt: erst entsättigen, dann in Silber tönen. Blizzard setzt die
-- Tönung beim Zielwechsel zurück, darum jedes Bild neu; die Entsättigung nehmen wir am Ende zurück.
local function SelectionBorders(plate)
	local list = {}
	local bar = Imbue:GetNameplateHealthBar(plate)
	if bar and bar.selectedBorder then list[#list + 1] = bar.selectedBorder end
	local level = plate and plate.UnitFrame and plate.UnitFrame.PlayerLevelDiffFrame
	if level and level.selectedBorder then list[#list + 1] = level.selectedBorder end
	return list
end

local function PaintBorders(overlay, k)
	local r, g, b = unpack(db().tintColor)
	for _, tex in ipairs(overlay.borders) do
		pcall(tex.SetDesaturated, tex, true)
		pcall(tex.SetVertexColor, tex, r * k, g * k, b * k)
	end
end

local function ClearBorders(overlay)
	if not overlay.borders then return end
	-- Ursprung: Ziel weiß (TARGET_BORDER_COLOR), Fokus orange; die Atlasfarbe liefert das Gelb.
	local color = NamePlateConstants and NamePlateConstants.TARGET_BORDER_COLOR
	local r, g, b = 1, 1, 1
	if color and color.GetRGB then r, g, b = color:GetRGB() end
	for _, tex in ipairs(overlay.borders) do
		pcall(tex.SetDesaturated, tex, false)
		pcall(tex.SetVertexColor, tex, r, g, b)
	end
	overlay.borders = nil
end

local function OnHide(overlay)
	ClearTint(overlay)
	ClearBorders(overlay)
end

local function OnUpdate(overlay)
	local remaining = overlay.expiration - GetTime()
	if remaining <= 0 then
		overlay:Hide()
		return
	end
	if overlay.borders then
		PaintBorders(overlay, BorderPulse(remaining))
		return
	end
	local alpha = Pulse(remaining)
	if overlay.style == "hatch" then
		LayoutHatch(overlay, math.min(1, remaining / overlay.duration), alpha)
	elseif overlay.tintBar and (alpha < 1 or overlay.tintAlpha ~= 1) then
		-- Puls als Helligkeit: die Balkenfarbe hat keine eigene Deckkraft.
		overlay.tintAlpha = alpha
		local r, g, b = unpack(db().tintColor)
		local k = 0.55 + 0.45 * alpha
		PlateColor.Set(overlay.tintBar, "expose", { r * k, g * k, b * k })
	end
end

local function CreateOverlay(parent)
	local overlay = CreateFrame("Frame", nil, parent)
	overlay:Hide()

	-- B: Schraffur über der Füllung, weicht mit der Restzeit nach links zurück.
	local hatch = overlay:CreateTexture(nil, "OVERLAY")
	hatch:SetTexture(HATCH, "REPEAT", "REPEAT")
	hatch:SetBlendMode("ADD")
	hatch:SetPoint("TOPLEFT")
	hatch:SetPoint("BOTTOMLEFT")
	overlay.hatch = hatch

	overlay:SetScript("OnUpdate", OnUpdate)
	overlay:SetScript("OnHide", OnHide)
	return overlay
end

-- Zeigt den Zustand am Lebensbalken. plate: Namensschild (nil = Zielfenster).
local function Apply(overlay, healthBar, state, plate)
	if not (state and healthBar) then
		overlay:Hide()
		return
	end
	local style = db().style
	overlay.style = style
	overlay.expiration = state.expiration
	overlay.duration = state.duration or DURATION
	overlay:ClearAllPoints()
	overlay:SetAllPoints(healthBar)

	overlay.hatch:SetShown(style == "hatch")

	-- A: Auswahlrahmen gibt es nur am Namensschild; das Zielfenster hat keinen.
	if style == "border" and not plate then
		overlay:Hide()
		return
	end
	if overlay.borders and (style ~= "border" or overlay.plate ~= plate) then ClearBorders(overlay) end
	if style == "border" then
		overlay.plate = plate
		overlay.borders = SelectionBorders(plate)
	end
	-- D: Lebensbalken silbern, solange der Debuff wirkt; andere Darstellungen lassen ihn unberührt.
	if overlay.tintBar and (style ~= "tint" or overlay.tintBar ~= healthBar) then ClearTint(overlay) end
	if style == "tint" then
		overlay.tintBar = healthBar
		overlay.tintAlpha = 1
		PlateColor.Set(healthBar, "expose", db().tintColor)
	end
	if state.expiration > GetTime() then
		overlay:Show()
		OnUpdate(overlay)
	else
		overlay:Hide()
	end
end

function ExposeArmor:UpdateUnit(unit)
	local plate = PlateFor(unit)
	if not plate then return end
	local overlay = self.overlays[plate]
	local state
	if db().nameplates and not (db().targetOnly and not IsTarget(unit)) and Alive(unit) then
		state = FindState(unit)
	end
	local healthBar = Imbue:GetNameplateHealthBar(plate)
	if state and healthBar and not overlay then
		overlay = CreateOverlay(plate)
		self.overlays[plate] = overlay
	end
	if overlay then
		Apply(overlay, healthBar, state, plate)
		if healthBar then overlay:SetFrameLevel(healthBar:GetFrameLevel() + 4) end
	end
end

local function TargetFrameLevel()
	local frame = _G.TargetFrame
	local ok, level = pcall(function() return frame:GetFrameLevel() end)
	return ok and type(level) == "number" and level or nil
end

function ExposeArmor:UpdateTargetFrame()
	local healthBar = db().targetFrame and Imbue:GetTargetFrameHealthBar()
	local state = healthBar and UnitExists("target") and Alive("target") and FindState("target")
	if state and not self.targetOverlay then
		-- Am Zielfenster selbst, nur am Balken verankert (wie die Kontrolleffekte).
		self.targetOverlay = CreateOverlay(_G.TargetFrame or UIParent)
	end
	local overlay = self.targetOverlay
	if not overlay then return end
	Apply(overlay, healthBar, state or nil, nil)
	local level = TargetFrameLevel()
	-- Schraffur hinter dem Rahmen (Svens Vorgabe für eigene Teile am Zielfenster).
	if level and state then overlay:SetFrameLevel(level) end
end

function ExposeArmor:UpdateForUnit(unit)
	if IsTarget(unit) then
		self:UpdateTargetFrame()
		local key = KeyFor("target")
		if C_NamePlate and C_NamePlate.GetNamePlates then
			for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
				local token = PlateToken(plate)
				if token and KeyFor(token) == key then self:UpdateUnit(token) end
			end
		end
	end
	if type(unit) == "string" and unit:match("^nameplate%d+$") then self:UpdateUnit(unit) end
end

function ExposeArmor:UpdateAll()
	if C_NamePlate and C_NamePlate.GetNamePlates then
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			local token = PlateToken(plate)
			if token then self:UpdateUnit(token) end
		end
	end
	self:UpdateTargetFrame()
end

-- Probelauf aus den Optionen: 30 s mit 4 Punkten am aktuellen Ziel.
function ExposeArmor:Test()
	if not UnitExists("target") then
		Imbue:Print(L["EXPOSE_TEST_NO_TARGET"])
		return
	end
	testUntil = GetTime() + DURATION
	self:UpdateForUnit("target")
end

-- Events ----------------------------------------------------------------------

local EVENTS = { "UNIT_AURA", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
	"UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_HEALTH" }

function ExposeArmor:OnEvent(event, unit, ...)
	if event == "UNIT_SPELLCAST_SENT" then
		local _, _, spellId = ...
		if unit == "player" and RANKS[Safe(spellId) or 0] then comboAtSend = ComboPointsNow() end
		return
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		local _, spellId = ...
		if unit ~= "player" or not RANKS[Safe(spellId) or 0] then return end
		local key = KeyFor("target")
		if key then
			local now = GetTime()
			local points = comboAtSend > 0 and math.min(comboAtSend, MAX_POINTS) or nil
			castByKey[key] = { expiration = now + DURATION, duration = DURATION, points = points, castAt = now }
		end
		comboAtSend = 0
		self:UpdateForUnit("target")
		-- Die Aura kommt etwas später; danach noch einmal prüfen, ob sie wirklich sitzt.
		if C_Timer then C_Timer.After(AURA_GRACE + 0.2, function() self:UpdateForUnit("target") end) end
		return
	elseif event == "UNIT_HEALTH" then
		if unit == "target" and not Alive("target") then self:UpdateForUnit("target") end
		return
	elseif event == "PLAYER_TARGET_CHANGED" then
		self:UpdateTargetFrame()
		if db().targetOnly then self:UpdateAll() end
		return
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		local plate = PlateFor(unit)
		local overlay = plate and self.overlays[plate]
		if overlay then overlay:Hide() end
		return
	end
	if unit == "target" then
		self:UpdateForUnit("target")
	elseif type(unit) == "string" and unit:match("^nameplate%d+$") then
		self:UpdateUnit(unit)
	end
end

function ExposeArmor:OnInitialize()
	self:SetEnabledState(db().enabled)
	Imbue.db.RegisterCallback(self, "OnProfileChanged", "Refresh")
	Imbue.db.RegisterCallback(self, "OnProfileCopied", "Refresh")
	Imbue.db.RegisterCallback(self, "OnProfileReset", "Refresh")
end

function ExposeArmor:OnEnable()
	if not self.eventFrame then
		self.eventFrame = CreateFrame("Frame")
		self.eventFrame:SetScript("OnEvent", function(_, ...) self:OnEvent(...) end)
	end
	for _, event in ipairs(EVENTS) do
		if not pcall(self.eventFrame.RegisterEvent, self.eventFrame, event) then
			Imbue:Debug("ExposeArmor: event unavailable", event)
		end
	end
	self:UpdateAll()
end

function ExposeArmor:OnDisable()
	if self.eventFrame then self.eventFrame:UnregisterAllEvents() end
	for _, overlay in pairs(self.overlays) do overlay:Hide() end
	if self.targetOverlay then self.targetOverlay:Hide() end
end

function ExposeArmor:Refresh()
	if db().enabled then
		self:Enable()
		self:UpdateAll()
	else
		self:Disable()
	end
end

-- Optionen --------------------------------------------------------------------

local function Off() return not db().enabled end

local function Toggle(key, name, desc, order, disabled)
	return {
		type = "toggle",
		name = name,
		desc = desc,
		width = "full",
		order = order,
		disabled = disabled or Off,
		get = function() return db()[key] end,
		set = function(_, value)
			db()[key] = value
			ExposeArmor:Refresh()
		end,
	}
end

Imbue.optionPages.exposeArmor = {
	type = "group",
	name = L["Expose Armor"],
	order = 22,
	arg = {
		status = function() return db().enabled end,
		setStatus = function(value)
			db().enabled = value and true or false
			ExposeArmor:Refresh()
		end,
		summary = function() return L["EXPOSE_SUMMARY"] end,
		icon = "Interface\\Icons\\Ability_Warrior_Riposte",
	},
	args = {
		intro = { type = "description", name = L["EXPOSE_INTRO"], fontSize = "medium", order = 0 },
		enabled = Toggle("enabled", L["Module enabled"], nil, 1, function() return false end),
		styleHeader = { type = "header", name = L["Display"], order = 2 },
		style = {
			type = "select",
			name = L["Display"],
			desc = L["EXPOSE_STYLE_DESC"],
			order = 2.1,
			width = 1.6,
			values = function()
				return {
					border = L["EXPOSE_STYLE_BORDER"], hatch = L["EXPOSE_STYLE_HATCH"],
					tint = L["EXPOSE_STYLE_TINT"],
				}
			end,
			sorting = STYLES,
			disabled = Off,
			get = function() return db().style end,
			set = function(_, value)
				db().style = value
				ExposeArmor:Refresh()
			end,
		},
		color = {
			type = "color",
			name = L["Colour"],
			order = 2.2,
			disabled = Off,
			-- Stahlblau für die Schraffur, Silber für Auswahlrahmen und eingefärbten Balken.
			get = function() return unpack(db().style == "hatch" and db().color or db().tintColor) end,
			set = function(_, r, g, b)
				db()[db().style == "hatch" and "color" or "tintColor"] = { r, g, b, 1 }
				ExposeArmor:Refresh()
			end,
		},
		pulseEnd = Toggle("pulseEnd", L["EXPOSE_PULSE"], L["EXPOSE_PULSE_DESC"], 2.4),
		test = {
			type = "execute",
			name = L["EXPOSE_TEST"],
			desc = L["EXPOSE_TEST_DESC"],
			order = 2.5,
			disabled = Off,
			func = function() ExposeArmor:Test() end,
		},
		showHeader = { type = "header", name = L["Show on"], order = 3 },
		nameplates = Toggle("nameplates", L["Nameplates"], nil, 3.1),
		targetOnly = Toggle("targetOnly", L["Current target only"], nil, 3.2,
			function() return Off() or not db().nameplates end),
		targetFrame = Toggle("targetFrame", L["Also on target frame"], nil, 3.3),
	},
}
