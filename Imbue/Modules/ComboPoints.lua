local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Kombopunkte des Schurken am Namensschild des aktuellen Ziels.
-- Keine Library: Client-API reicht (GetComboPoints/UnitPower, C_NamePlate).
local ComboPoints = Imbue:NewModule("ComboPoints")

local MAX_FALLBACK = 5
local PULSE_SECONDS = 0.6    -- halbe Periode des Pulsierens
local FILL_SECONDS = 0.27    -- Einblenden eines neuen Punkts
local MAX_COLOR = { r = 1, g = 0.94, b = 0.66 } -- weißgelb, Svens Standard für volle Punktzahl

-- Zwei Blizzard-Stile, beide aus dem Client geladen (Svens Wunsch, Ausnahme von der Grafik-Regel):
-- "retail": Atlas-Grafiken der Retail-Schurkenleiste (RogueComboPointTemplate, Mainline).
--           Werden genutzt, wenn der Client die Atlanten kennt.
-- "classic": Atlas-Datei des Classic-Zielfensters (ComboPointTemplate) als Rückfall.
local STYLES = {}

STYLES.retail = {
	size = 20, step = 24,  -- Template 20x20, Leisten-Spacing 4
	Create = function(pip, glowLayer)
		local function atlas(owner, layer, sub, name, x, y)
			local tex = owner:CreateTexture(nil, layer, nil, sub)
			tex:SetAtlas(name, true)
			tex:SetPoint("CENTER", pip, "CENTER", x or 0, y or 0)
			return tex
		end
		pip.shadow = atlas(pip, "BACKGROUND", 0, "uf-roguecp-bg-shadow", 0, -4)
		pip.bgEmpty = atlas(pip, "BACKGROUND", 1, "uf-roguecp-bg-dis")
		pip.bgFull = atlas(pip, "BACKGROUND", 1, "uf-roguecp-bg")
		pip.icon = atlas(pip, "ARTWORK", 1, "uf-roguecp-icon-red")
		pip.glowTex = atlas(glowLayer, "OVERLAY", 0, "uf-roguecp-frame-glow")
	end,
	SetFull = function(pip, full)
		pip.bgEmpty:SetShown(not full)
		pip.bgFull:SetShown(full)
		pip.icon:SetShown(full)
	end,
}

STYLES.classic = {
	size = 12, step = 12,  -- Template 12x16, Blizzard ordnet im Bogen, wir nebeneinander
	Create = function(pip, glowLayer)
		local FILE = [[Interface\ComboFrame\ComboPoint]]
		local function part(owner, layer, w, h, x, y, l, r)
			local tex = owner:CreateTexture(nil, layer)
			tex:SetTexture(FILE)
			tex:SetTexCoord(l, r, 0, 1)
			tex:SetSize(w, h)
			tex:SetPoint("TOPLEFT", pip, "TOPLEFT", x, y)
			return tex
		end
		pip.socket = part(pip, "BACKGROUND", 12, 16, 0, 0, 0, 0.375)
		pip.icon = part(pip, "ARTWORK", 8, 16, 2, 0, 0.375, 0.5625)
		pip.glowTex = part(glowLayer, "OVERLAY", 14, 16, 0, 4, 0.5625, 1)
		pip.glowTex:SetBlendMode("ADD")
	end,
	SetFull = function(pip, full)
		pip.icon:SetShown(full)
	end,
}

local function PickStyle()
	local hasAtlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("uf-roguecp-icon-red")
	return hasAtlas and STYLES.retail or STYLES.classic
end

Imbue.defaults.profile.comboPoints = {
	enabled = true,
	scale = 0.75,  -- Svens Vorgabe (0.1.63): Standard 75 %
	offsetY = -8,  -- Svens Vorgabe (0.1.63): Pixel von der Mitte des Lebensbalkens bis zur Mitte der Punkte
	-- Svens Vorgabe: eigene Option neben dem Namensschild. "target" = Blizzards Kombopunkte am
	-- Zielfenster bleiben, "player" = Retail-Leiste unter dem eigenen Spielerfenster (Blizzards
	-- Punkte am Zielfenster ausgeblendet). Das Namensschild hat seinen eigenen Schalter (enabled).
	position = "target",
	playerAlways = true, -- Spielerfenster: alle Sockel immer (Retail) oder nur erhaltene Punkte
	playerScale = 1,     -- Spielerfenster: Größe der Leiste, 100 % = Retail-Originalgröße
	playerOffsetY = 0,   -- Spielerfenster: zusätzlicher Abstand nach unten, 0 = Retail-Lage
	maxColor = { r = 1, g = 0.94, b = 0.66 }, -- Farbe bei voller Punktzahl (siehe MAX_COLOR)
}

local PLATE_DEFAULTS = { scale = 0.75, offsetY = -8 }
local PLAYER_DEFAULTS = { playerScale = 1, playerOffsetY = 0 }

local function db()
	return Imbue.db.profile.comboPoints
end

local IsRogue = Imbue.IsRogue

local function GetPoints()
	if GetComboPoints then
		return GetComboPoints("player", "target") or 0
	end
	-- Neuere Clients führen Kombopunkte als Ressource des Spielers.
	local powerType = Enum and Enum.PowerType and Enum.PowerType.ComboPoints or 4
	return UnitPower("player", powerType) or 0
end

local function GetMaxPoints()
	if UnitPowerMax then
		local powerType = Enum and Enum.PowerType and Enum.PowerType.ComboPoints or 4
		local max = UnitPowerMax("player", powerType)
		if max and max > 0 then return max end
	end
	return MAX_FALLBACK
end

-- Anzeige ------------------------------------------------------------------

-- Gemeinsamer Layer für alle Glows, damit sie synchron pulsieren.
local function CreateGlowLayer(parent)
	local layer = CreateFrame("Frame", nil, parent)
	layer:SetAllPoints()
	layer:SetFrameLevel(parent:GetFrameLevel() + 5)
	layer:Hide()
	local pulse = layer:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local fade = pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(0.2)
	fade:SetToAlpha(1)
	fade:SetDuration(PULSE_SECONDS)
	fade:SetSmoothing("IN_OUT")
	layer.pulse = pulse
	return layer
end

local function CreatePip(parent, style)
	local pip = CreateFrame("Frame", nil, parent)
	pip:SetSize(style.size, style.size)
	style.Create(pip, parent.glow)
	-- Neuer Punkt blendet weich ein statt hart umzuschalten.
	local fill = pip.icon:CreateAnimationGroup()
	local fade = fill:CreateAnimation("Alpha")
	fade:SetFromAlpha(0)
	fade:SetToAlpha(1)
	fade:SetDuration(FILL_SECONDS)
	pip.fillAnim = fill
	return pip
end

local function NewDisplay(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame.pips = {}
	frame.glow = CreateGlowLayer(frame)
	frame.style = PickStyle()
	return frame
end

local function LayoutDisplay(frame, scale)
	local style, count = frame.style, GetMaxPoints()
	for i = 1, math.max(count, #frame.pips) do
		local pip = frame.pips[i] or CreatePip(frame, style)
		frame.pips[i] = pip
		pip:ClearAllPoints()
		pip:SetPoint("TOPLEFT", frame, "TOPLEFT", (i - 1) * style.step, 0)
		pip:SetShown(i <= count)
		pip.glowTex:SetShown(i <= count)
	end
	frame:SetSize((count - 1) * style.step + style.size, style.size)
	frame:SetScale(scale or db().scale)
end

local function ShowPointsOn(frame, points, animate)
	local style = frame.style
	for i, pip in ipairs(frame.pips) do
		local full = i <= points
		if full ~= pip.full then
			style.SetFull(pip, full)
			if full and animate then pip.fillAnim:Play() end
			pip.full = full
		end
	end
end

-- Nur erhaltene Punkte zeigen (Svens Option fürs Spielerfenster): leere Sockel ausblenden.
local function ShowOnlyEarned(frame, onlyEarned, points)
	local count = GetMaxPoints()
	for i, pip in ipairs(frame.pips) do
		local shown = i <= count and (not onlyEarned or i <= points)
		pip:SetShown(shown)
		pip.glowTex:SetShown(shown)
	end
end

-- Volle Punktzahl in eigener Farbe statt rot (Sven 2026-12-30, Std. weißgelb). Das Symbol wird
-- entsättigt und eingefärbt; entsättigt allein wirkt das Rot nur dunkel, deshalb liegt eine additive,
-- eingefärbte Kopie im Glow-Layer darüber: hellt auf und pulsiert mit dem Glow.
local function MaxedColor()
	local c = Imbue.db.profile.comboPoints.maxColor
	if type(c) ~= "table" then c = MAX_COLOR end
	return c.r or MAX_COLOR.r, c.g or MAX_COLOR.g, c.b or MAX_COLOR.b
end

local function SetMaxedOn(frame, on)
	local r, g, b = MaxedColor()
	for _, pip in ipairs(frame.pips) do
		if on and not pip.iconLight then
			local light = frame.glow:CreateTexture(nil, "OVERLAY", nil, 1)
			light:SetAllPoints(pip.icon)
			local atlas = pip.icon.GetAtlas and pip.icon:GetAtlas()
			if atlas then
				light:SetAtlas(atlas)
			else
				light:SetTexture(pip.icon:GetTexture())
				light:SetTexCoord(pip.icon:GetTexCoord())
			end
			light:SetDesaturated(true)
			light:SetBlendMode("ADD")
			pip.iconLight = light
		end
		pip.icon:SetDesaturated(on)
		if on then
			pip.icon:SetVertexColor(r, g, b)
			pip.iconLight:SetVertexColor(r, g, b)
		else
			pip.icon:SetVertexColor(1, 1, 1)
		end
		-- Sichtbarkeit wie der Punkt selbst (ShowOnlyEarned blendet ganze Punkte aus).
		if pip.iconLight then pip.iconLight:SetShown(on and pip:IsShown()) end
	end
end

local function SetPulsingOn(frame, on)
	local glow = frame and frame.glow
	if not glow then return end
	SetMaxedOn(frame, on)
	if on then
		if not glow:IsShown() then
			glow:Show()
			glow.pulse:Play()
		end
	elseif glow:IsShown() then
		glow.pulse:Stop()
		glow:Hide()
	end
end

function ComboPoints:CreateDisplay()
	-- Kind von UIParent statt des Namensschilds: Namensschilder skalieren mit der
	-- Entfernung, das würde die Grafik verzerren. So gilt dieselbe Skalierung wie beim Zielfenster.
	local frame = NewDisplay(UIParent)
	frame:SetFrameStrata("LOW")
	frame:Hide()
	self.frame = frame
	-- Zweite Anzeige für das Spielerfenster; hängt später am gefundenen Spielerfenster.
	local playerDisplay = NewDisplay(UIParent)
	playerDisplay:Hide()
	self.playerDisplay = playerDisplay
	self:Layout()
end

function ComboPoints:GetPlayerScale()
	local scale = tonumber(db().playerScale) or 1
	return scale > 0 and scale or 1
end

-- Lage am Spielerfenster mit Svens Einstellungen: Größe und zusätzlicher Abstand nach unten.
-- x/y in Einheiten des Spielerfensters; Rückgabe in Einheiten der Anzeige (geteilt durch ihre Größe).
function ComboPoints:PlayerOffsets(x, y)
	local scale = self:GetPlayerScale()
	return x / scale, (y - (tonumber(db().playerOffsetY) or 0)) / scale
end

function ComboPoints:IsOnPlayerFrame()
	return db().position == "player"
end

-- Modul läuft, wenn mindestens eine Anzeige gewünscht ist.
local function Wanted()
	return db().enabled or db().position == "player"
end

function ComboPoints:Layout()
	if self.frame then LayoutDisplay(self.frame) end
	-- Am Spielerfenster in Originalgröße wie die Retail-Leiste (einstellbar); das Spielerfenster skaliert sie mit.
	if self.playerDisplay then LayoutDisplay(self.playerDisplay, self:GetPlayerScale()) end
end

-- Lage wie im Retail-Spielerfenster (Blizzard_UnitFrame/Mainline): PlayerBottomManagedFrameContainer
-- hängt mit TOP an PlayerFrame BOTTOM (x 30, y 25), die Kombopunktleiste darin mit topPadding 10,
-- also Oberkante 15 px über der Unterkante des Spielerfensters; x 30 = Mitte der Balken.
-- Classic-Spielerfenster: x = Mitte des Lebensbalkens. Spielerfenster anderer Addons: mittig darunter.
-- Rückgabe in Einheiten des Spielerfensters.
function ComboPoints:GetPlayerFrameAnchor(root)
	if root ~= _G.PlayerFrame then return "TOP", "BOTTOM", 0, -2 end
	local x = 30
	local bar = _G.PlayerFrameHealthBar
	if bar and not root.PlayerFrameContent then
		pcall(function()
			local bx, rx = bar:GetCenter(), root:GetCenter()
			local bs, rs = bar:GetEffectiveScale(), root:GetEffectiveScale()
			if bx and rx and not (issecretvalue and (issecretvalue(bx) or issecretvalue(rx))) then
				x = (bx * bs - rx * rs) / rs
			end
		end)
	end
	return "TOP", "BOTTOM", x, 15
end

-- Blizzards Classic-Kombopunkte am Zielfenster (ComboFrame) ausblenden, solange die Punkte am
-- Spielerfenster stehen (Svens Vorgabe). Nur Deckkraft reichte nicht (0.1.49–0.1.54): Blizzards
-- ComboFrame_Update blendet das Frame mit UIFrameFadeIn wieder auf Deckkraft 1. Darum wird es beim
-- Zeigen sofort wieder versteckt; ohne die Option zeigt ComboFrame_Update es wie gewohnt.
function ComboPoints:SetBlizzardComboHidden(hidden)
	local blizzard = _G.ComboFrame
	if not blizzard then return end
	local was = self.blizzardHidden
	self.blizzardHidden = hidden
	if hidden and not self.blizzardHooked then
		self.blizzardHooked = true
		blizzard:HookScript("OnShow", function(f)
			if ComboPoints.blizzardHidden then f:Hide() end
		end)
	end
	if hidden then
		blizzard:Hide()
	elseif was then
		blizzard:SetAlpha(1)
		if _G.ComboFrame_Update then pcall(_G.ComboFrame_Update, blizzard) end
	end
end

-- Vorschau in den Optionen: dieselben Punkte, an einem nachgebauten Lebensbalken verankert.
function ComboPoints:CreatePreview(parent)
	local frame = NewDisplay(parent)
	LayoutDisplay(frame)
	return frame
end

function ComboPoints:ShowPreview(frame, anchor, points)
	LayoutDisplay(frame)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", anchor, "CENTER", 0, db().offsetY / db().scale)
	ShowPointsOn(frame, points, true)
	SetPulsingOn(frame, points >= GetMaxPoints())
	frame:SetShown(db().enabled)
end

-- Vorschau am kopierten Spielerfenster: Lage wie GetPlayerFrameAnchor, k = Vorschau-Pixel je
-- Pixel des echten Spielerfensters.
function ComboPoints:ShowPreviewOnPlayer(frame, host, point, relativePoint, x, y, k, points)
	LayoutDisplay(frame, k * self:GetPlayerScale())
	frame:ClearAllPoints()
	-- Offsets gelten in der Skala des Frames: x/y sind Pixel des Spielerfensters, k kürzt sich weg.
	frame:SetPoint(point, host, relativePoint, self:PlayerOffsets(x, y))
	ShowPointsOn(frame, points, true)
	ShowOnlyEarned(frame, not db().playerAlways, points)
	SetPulsingOn(frame, points >= GetMaxPoints())
	frame:SetShown(db().position == "player")
end

-- Bezugspunkt ist die Mitte des Lebensbalkens (Svens Vorgabe), falls das Namensschild ihn
-- wie das Blizzard-Template als UnitFrame.healthBar führt; sonst die Mitte des Namensschilds.
-- Tote Ziele behalten im Client ihre Kombopunkte (bis zum Zielwechsel); dann nichts zeigen.
local function TargetDead()
	local ok, dead = pcall(UnitIsDead, "target")
	if not ok then return false end
	if issecretvalue and issecretvalue(dead) then return false end
	return dead and true or false
end

local function GetAnchor(plate)
	return Imbue:GetNameplateHealthBar(plate) or plate
end

function ComboPoints:FindPlayerFrame(force)
	local root = self.playerRoot
	if not force and root and root:IsVisible() then return root end
	local now = GetTime and GetTime() or 0
	if not force and self.nextFind and now < self.nextFind then return root end
	self.nextFind = now + 2
	root = Imbue:FindUnitFrame("player")
	self.playerRoot = root
	if root then
		local ok, name, left, bottom = pcall(function() return root:GetName(), root:GetLeft(), root:GetBottom() end)
		Imbue:Debug("ComboPoints: player frame", ok and tostring(name) or "?", ok and tostring(left) or "", ok and tostring(bottom) or "")
	else
		Imbue:Debug("ComboPoints: no player frame found")
	end
	return root
end

-- Wie die Retail-Leiste: immer sichtbar (leere Sockel bei 0), Punkte zum aktuellen Ziel.
function ComboPoints:UpdatePlayerFrame()
	local frame = self.playerDisplay
	if not frame then return end
	local root = self:IsOnPlayerFrame() and self:FindPlayerFrame()
	if not root then
		SetPulsingOn(frame, false)
		frame:Hide()
		return
	end
	if frame:GetParent() ~= root then
		frame:SetParent(root)
		frame:SetFrameStrata(root:GetFrameStrata())
	end
	frame:SetFrameLevel(root:GetFrameLevel() + 5)
	local point, relativePoint, x, y = self:GetPlayerFrameAnchor(root)
	frame:ClearAllPoints()
	frame:SetPoint(point, root, relativePoint, self:PlayerOffsets(x, y))
	local points = self.livePoints or (TargetDead() and 0 or GetPoints())
	local onlyEarned = not db().playerAlways
	ShowPointsOn(frame, points, frame:IsShown())
	ShowOnlyEarned(frame, onlyEarned, points)
	SetPulsingOn(frame, points >= GetMaxPoints())
	frame:SetShown(not (onlyEarned and points <= 0))
end

function ComboPoints:Update()
	self:UpdatePlayerFrame()
	self:UpdateNameplate()
end

function ComboPoints:UpdateNameplate()
	local frame = self.frame
	if not frame then return end
	if not db().enabled then
		self:SetPulsing(false)
		frame:Hide()
		return
	end

	local points = self.livePoints or GetPoints()
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
	if points <= 0 or not plate or (TargetDead() and not self.livePoints) then
		self:SetPulsing(false)
		self:ShowPoints(0, false)
		frame:Hide()
		return
	end

	-- Nur verankert, nicht umgehängt: wandert mit dem NPC, behält aber die eigene Skalierung.
	frame:ClearAllPoints()
	-- Offsets gelten in der Skala des Frames; durch die Skalierung teilen, damit es echte Pixel sind.
	frame:SetPoint("CENTER", GetAnchor(plate), "CENTER", 0, db().offsetY / db().scale)

	-- Animation nur, wenn die Anzeige schon sichtbar war (kein Aufblitzen beim Zielwechsel).
	self:ShowPoints(points, frame:IsShown())
	self:SetPulsing(points >= GetMaxPoints())
	frame:Show()
end

-- Live-Vorschau (Svens Wunsch): Solange die Seite „Kombopunkte“ offen ist, zeigen die echten
-- Punkte im Spiel (Spielerfenster bzw. Namensschild des Ziels) dieselben Punkte wie die Vorschau.
function ComboPoints:SetLivePoints(points)
	self.livePoints = points
	if self:IsEnabled() then self:Update() end
end

function ComboPoints:ShowPoints(points, animate)
	ShowPointsOn(self.frame, points, animate)
end

function ComboPoints:SetPulsing(on)
	SetPulsingOn(self.frame, on)
end

-- Events -------------------------------------------------------------------

-- Eigener Event-Frame statt AceEvent: Unbekannte Events werfen beim Registrieren,
-- und welche der Forever-Client kennt, ist noch unbestätigt.
local EVENTS = {
	"PLAYER_TARGET_CHANGED",
	"COMBO_TARGET_CHANGED",
	"PLAYER_COMBO_POINTS",
	"UNIT_POWER_FREQUENT",
	"NAME_PLATE_UNIT_ADDED",
	"NAME_PLATE_UNIT_REMOVED",
	"UNIT_MAXPOWER",
	"UNIT_HEALTH",       -- Ziel stirbt: Punkte ausblenden
	"UNIT_FLAGS",
	"PLAYER_ENTERING_WORLD", -- Spielerfenster (auch von Addons) neu suchen
}

function ComboPoints:OnEvent(event, unit, powerType)
	if event == "PLAYER_ENTERING_WORLD" then
		self:FindPlayerFrame(true)
		-- Unit-Frame-Addons bauen ihre Frames teils erst danach.
		if C_Timer then C_Timer.After(2, function() self:FindPlayerFrame(true) self:Update() end) end
		self:Update()
		return
	end
	if event == "UNIT_POWER_FREQUENT" and (unit ~= "player" or powerType ~= "COMBO_POINTS") then return end
	if (event == "UNIT_HEALTH" or event == "UNIT_FLAGS") then
		if unit == "target" then self:Update() end
		return
	end
	if event == "UNIT_MAXPOWER" then
		if unit ~= "player" then return end
		self:Layout()
	end
	-- UnitIsUnit kann im Kampf "secret" liefern; geschützt abfragen, im Zweifel aktualisieren.
	local okUnit, isTarget = pcall(UnitIsUnit, unit, "target")
	if issecretvalue and okUnit and issecretvalue(isTarget) then isTarget = true end
	if (event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED") and okUnit and not isTarget then
		return
	end
	if event == "NAME_PLATE_UNIT_REMOVED" and self.frame then
		-- Namensschild wird gleich recycelt: vorher lösen, sonst hängen die Punkte am falschen NPC.
		self:SetPulsing(false)
		self.frame:Hide()
		self.frame:ClearAllPoints()
		self:UpdatePlayerFrame()
		return
	end
	self:Update()
end

function ComboPoints:OnInitialize()
	-- Ältere Profile: "nameplate" hieß früher die Lage am Namensschild.
	if db().position ~= "player" then db().position = "target" end
	self:SetEnabledState(IsRogue() and Wanted())
	-- Profilwechsel kann Schalter und Größe ändern.
	Imbue.db.RegisterCallback(self, "OnProfileChanged", "Refresh")
	Imbue.db.RegisterCallback(self, "OnProfileCopied", "Refresh")
	Imbue.db.RegisterCallback(self, "OnProfileReset", "Refresh")
end

function ComboPoints:OnEnable()
	if not self.frame then self:CreateDisplay() end
	if not self.eventFrame then
		self.eventFrame = CreateFrame("Frame")
		self.eventFrame:SetScript("OnEvent", function(_, ...) self:OnEvent(...) end)
	end
	for _, event in ipairs(EVENTS) do
		if not pcall(self.eventFrame.RegisterEvent, self.eventFrame, event) then
			Imbue:Debug("ComboPoints: event unavailable", event)
		end
	end
	self:SetBlizzardComboHidden(self:IsOnPlayerFrame())
	self:Update()
end

function ComboPoints:OnDisable()
	if self.eventFrame then self.eventFrame:UnregisterAllEvents() end
	if self.frame then
		self:SetPulsing(false)
		self.frame:Hide()
	end
	if self.playerDisplay then
		SetPulsingOn(self.playerDisplay, false)
		self.playerDisplay:Hide()
	end
	if self.blizzardHidden then self:SetBlizzardComboHidden(false) end
end

function ComboPoints:Refresh()
	if db().position ~= "player" then db().position = "target" end
	if IsRogue() and Wanted() then
		self:Enable()
		self:SetBlizzardComboHidden(self:IsOnPlayerFrame())
		self:Layout()
		self:Update()
	else
		self:Disable()
	end
end

-- Optionen -----------------------------------------------------------------

-- Gemeinsamer Takt der beiden Vorschauen (Spielerfenster und Namensschild) und der Live-Punkte.
-- hold = feste Punktzahl (Knöpfe 0–5 oder Anhalten), nil = Animation läuft.
ComboPoints.previewState = { points = 0, hold = nil }

local function Refresh()
	ComboPoints:Refresh()
end

local function RefreshPage()
	ComboPoints:Refresh()
	Imbue:RefreshOptions()
end

local function PlateOff() return not db().enabled end
local function PlayerOff() return not ComboPoints:IsOnPlayerFrame() end

local function PointButton(n)
	return {
		type = "execute",
		name = function()
			local state = ComboPoints.previewState
			return state.hold == n and ("|cffffd100" .. n .. "|r") or tostring(n)
		end,
		desc = L["PREVIEW_POINTS_DESC"],
		width = 0.3,
		order = 3 + n / 10,
		func = function() ComboPoints.previewState.hold = n; Imbue:RefreshOptions() end,
	}
end

-- Knopf, der einen Wert setzt (Rasterpunkte, Standard).
local function SetButton(name, desc, order, values, relWidth)
	return {
		type = "execute",
		name = name,
		desc = desc,
		width = "relative",
		relWidth = relWidth,
		order = order,
		hidden = values.playerKeys and PlayerOff or PlateOff,
		func = function()
			for key, value in pairs(values) do
				if key ~= "playerKeys" then db()[key] = value end
			end
			RefreshPage()
		end,
	}
end

-- Seite nach Svens Mockup: oben Live-Hinweis und Punkte-Knöpfe, darunter zwei Spalten,
-- links Spielerfenster (Vorschau über seinen Optionen), rechts Namensschild.
-- Die Spalten entstehen über das Widget ImbueColumn, siehe Preview.lua.
Imbue.optionPages.comboPoints = {
	type = "group",
	name = L["Combo points"],
	order = 10,
	hidden = function() return not IsRogue() end,
	-- Für die Übersicht: an/aus und Kurzbeschreibung (arg, weil AceConfig keine eigenen Schlüssel erlaubt).
	arg = {
		status = function() return Wanted() end,
		summary = function() return L["COMBO_SUMMARY"] end,
		icon = "Interface\\Icons\\Ability_Rogue_Eviscerate", color = "e6e6e6",
		-- Schalter der Übersicht: aus = Namensschild und Spielerfenster aus; an = Namensschild an,
		-- das Spielerfenster kommt zurück, wenn es vorher an war.
		setStatus = function(value)
			if value then
				db().enabled = true
				if db().positionBeforeOff == "player" then db().position = "player" end
				db().positionBeforeOff = nil
			else
				db().positionBeforeOff = db().position
				db().enabled = false
				db().position = "target"
			end
			ComboPoints:Refresh()
		end,
	},
	args = {
		live = {
			type = "description",
			name = "|cff40d040" .. L["COMBO_LIVE_BADGE"] .. "|r",
			fontSize = "medium",
			width = "relative",
			relWidth = 0.75,
			order = 0,
		},
		infoToggle = {
			type = "execute",
			name = function() return ComboPoints.showInfo and L["Hide explanation"] or L["Explanation"] end,
			width = "relative",
			relWidth = 0.25,
			order = 1,
			func = function() ComboPoints.showInfo = not ComboPoints.showInfo; Imbue:RefreshOptions() end,
		},
		info = {
			type = "description",
			name = L["COMBO_INFO"],
			fontSize = "medium",
			width = "full",
			order = 2,
			hidden = function() return not ComboPoints.showInfo end,
		},
		-- Eine gemeinsame Vorschau (Svens Vorgabe): links Spielerfenster, rechts Namensschild,
		-- jeweils über der Spalte mit seinen Optionen.
		preview = {
			type = "description",
			dialogControl = "ImbuePreview",
			name = "combo",
			width = "full",
			order = 2.2,
		},
		pointsLabel = {
			type = "description",
			name = L["Preview points"],
			fontSize = "medium",
			width = 1,
			order = 2.5,
		},
		p0 = PointButton(0), p1 = PointButton(1), p2 = PointButton(2),
		p3 = PointButton(3), p4 = PointButton(4), p5 = PointButton(5),
		play = {
			type = "execute",
			name = function() return ComboPoints.previewState.hold and L["Play"] or L["Pause"] end,
			width = 0.6,
			order = 4,
			func = function()
				local state = ComboPoints.previewState
				if state.hold then state.hold = nil else state.hold = state.points end
				Imbue:RefreshOptions()
			end,
		},
		player = {
			type = "group",
			inline = true,
			name = L["Player frame"],
			order = 10,
			args = {
				column = { type = "description", dialogControl = "ImbueColumn", name = "", order = 0 },
				onPlayer = {
					type = "toggle",
					name = L["Show on player frame"],
					desc = L["COMBO_POSITION_DESC"],
					width = "full",
					order = 1,
					get = function() return ComboPoints:IsOnPlayerFrame() end,
					set = function(_, value) db().position = value and "player" or "target"; RefreshPage() end,
				},
				hint = {
					type = "description",
					name = "|cffffb040" .. L["COMBO_PLAYER_HIDES_TARGET"] .. "|r",
					width = "full",
					order = 2,
					hidden = PlayerOff,
				},
				off = {
					type = "description",
					name = L["COMBO_PLAYER_OFF"],
					width = "full",
					order = 2.5,
					hidden = function() return not PlayerOff() end,
				},
				playerAlways = {
					type = "select",
					style = "radio",
					name = L["On the player frame show"],
					desc = L["COMBO_PLAYER_ALWAYS_DESC"],
					values = { always = L["All sockets always"], earned = L["Only earned points"] },
					sorting = { "always", "earned" },
					width = "full",
					order = 3,
					hidden = PlayerOff,
					get = function() return db().playerAlways and "always" or "earned" end,
					set = function(_, value) db().playerAlways = value == "always"; Refresh() end,
				},
				playerScale = {
					type = "range",
					dialogControl = "ImbueSlider", -- Blizzards Regler aus dem Optionsmenü
					name = L["Size"],
					desc = L["PLAYER_SCALE_DESC"],
					min = 0.5, max = 1.5, step = 0.05, isPercent = true,
					width = "full",
					order = 4,
					hidden = PlayerOff,
					get = function() return db().playerScale end,
					set = function(_, value) db().playerScale = value; Refresh() end,
				},
				playerOffsetY = {
					type = "range",
					dialogControl = "ImbueSlider", -- Blizzards Regler aus dem Optionsmenü
					name = L["Distance to frame"],
					desc = L["PLAYER_OFFSET_DESC"],
					min = -30, max = 30, step = 1,
					width = "full",
					order = 5,
					hidden = PlayerOff,
					get = function() return db().playerOffsetY end,
					set = function(_, value) db().playerOffsetY = value; Refresh() end,
				},
				playerReset = SetButton(L["Default"], L["PLAYER_RESET_DESC"], 6,
					{ playerKeys = true, playerScale = PLAYER_DEFAULTS.playerScale, playerOffsetY = PLAYER_DEFAULTS.playerOffsetY }, 0.6),
			},
		},
		plate = {
			type = "group",
			inline = true,
			name = L["Nameplate"],
			order = 20,
			args = {
				column = { type = "description", dialogControl = "ImbueColumn", name = "", order = 0 },
				gameSettings = {
					type = "description",
					name = function() return Imbue:DescribeNameplateSettings() end,
					fontSize = "small",
					width = "full",
					order = 0.5,
				},
				enabled = {
					type = "toggle",
					name = L["Show on nameplate"],
					desc = L["COMBO_DESC"],
					width = "full",
					order = 1,
					get = function() return db().enabled end,
					set = function(_, value) db().enabled = value; RefreshPage() end,
				},
				off = {
					type = "description",
					name = L["COMBO_PLATE_OFF"],
					width = "full",
					order = 1.5,
					hidden = function() return not PlateOff() end,
				},
				scale = {
					type = "range",
					dialogControl = "ImbueSlider", -- Blizzards Regler aus dem Optionsmenü
					name = L["Scale"],
					desc = L["SCALE_DESC"],
					min = 0.25, max = 1.5, step = 0.05, isPercent = true,
					width = "full",
					order = 2,
					hidden = PlateOff,
					get = function() return db().scale end,
					set = function(_, value) db().scale = value; Refresh() end,
				},
				scaleDefault = SetButton(L["75 % default"], L["PLATE_SCALE_DEFAULT_DESC"], 2.1, { scale = PLATE_DEFAULTS.scale }, 0.5),
				scaleFull = SetButton(L["100 %"], L["SCALE_DESC"], 2.2, { scale = 1 }, 0.5),
				offsetY = {
					type = "range",
					name = L["Vertical offset"],
					desc = L["OFFSET_DESC"],
					min = -100, max = 100, step = 1,
					-- Rasterpunkte (Svens Wunsch): der Regler rastet dort ein, ohne Markierungen.
					dialogControl = "ImbueSnapSlider",
					arg = { snap = { -15, 30 } },
					width = "full",
					order = 3,
					hidden = PlateOff,
					get = function() return db().offsetY end,
					set = function(_, value) db().offsetY = value; Refresh() end,
				},
				snapBar = SetButton(L["Below bar"], L["SNAP_BAR_DESC"], 3.1, { offsetY = -15 }, 0.33),
				snapName = SetButton(L["Above name"], L["SNAP_NAME_DESC"], 3.2, { offsetY = 30 }, 0.33),
				offsetDefault = SetButton(L["Default"], L["OFFSET_DEFAULT_DESC"], 3.3, { offsetY = PLATE_DEFAULTS.offsetY }, 0.33),
			},
		},
		full = {
			type = "group",
			inline = true,
			name = L["Full combo points"],
			order = 30,
			args = {
				maxColor = {
					type = "color",
					name = L["Color"],
					desc = L["COMBO_MAX_COLOR_DESC"],
					order = 1,
					get = function() return MaxedColor() end,
					set = function(_, r, g, b)
						local c = db().maxColor
						if type(c) ~= "table" then c = {} db().maxColor = c end
						c.r, c.g, c.b = r, g, b
						Refresh()
					end,
				},
				maxColorDefault = {
					type = "execute",
					name = L["Default"],
					desc = L["COMBO_MAX_COLOR_DEFAULT_DESC"],
					width = 0.6,
					order = 2,
					func = function()
						db().maxColor = { r = MAX_COLOR.r, g = MAX_COLOR.g, b = MAX_COLOR.b }
						RefreshPage()
					end,
				},
			},
		},
	},
}

-- Vorschau: Punkte am Namensschild per Ziehen verschieben (Svens Mockup). Wert in Pixeln, mit
-- denselben Rasterpunkten wie der Regler.
function ComboPoints:SetOffsetFromDrag(value, finished)
	value = math.floor(value + 0.5)
	for _, snap in ipairs({ -15, 30 }) do
		if math.abs(value - snap) <= 4 then value = snap end
	end
	value = math.max(-100, math.min(100, value))
	db().offsetY = value
	if finished then RefreshPage() elseif self:IsEnabled() then self:Update() end
	return value
end
