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
	portraitClick = false, -- Linksklick aufs Spielerporträt schaltet Schleichen (Sven 2026-12-29)
	portraitIcon = false,  -- Porträt zeigt im Schleichen Rauch und/oder das Symbol von Verschwinden
	portraitStyle = "smoke", -- "smoke" Rauch über dem Porträt, "icon" Verschwinden-Symbol, "both"
	portraitGray = true,     -- Porträt im Schleichen entfärbt (Sven 2026-12-29)
	portraitCooldown = true, -- Abklingzeit von Schleichen als Uhr mit Zeit im Porträt (Sven 2026-12-30)
	smokeTexture = 8,        -- Rauch aus den Spieldateien, 1..n; Standard 8 (Sven 2026-12-29)
	smokeSizes = {},         -- Rauchgröße je Textur (Index 0..n) relativ zum Porträt
	smokeAlphas = {},        -- Rauchstärke je Textur (Index 0..n)
	vignette = false,        -- Vignette am Bildschirmrand im Schleichen (Sven 2026-12-29), ohne Puls
	vignetteAlpha = 0.3,     -- Intensität (Svens Werte 2026-12-29: weiß, 30 %, 150 px)
	vignetteColor = { r = 1, g = 1, b = 1 },
	vignetteWidth = 150,     -- Breite des Rands in Pixeln
	keyEnabled = false,    -- eigene Taste zum Schleichen
	key = "SHIFT-BUTTON3", -- Svens Beispiel: Shift + mittlere Maustaste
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
-- Sichere Teile warten auf das Kampfende; Porträt zeigt gerade das Schleichen-Symbol.
local securePending, portraitSwapped, portraitGray = false, false, false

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
	self:UpdatePortrait()
	self:UpdateVignette()
	self:UpdateCooldown()
end

function Stealth:OnEnable()
	-- UPDATE_STEALTH fehlt manchen Classic-Builds; Schleichen ist beim Schurken auch eine Gestalt.
	pcall(self.RegisterEvent, self, "UPDATE_STEALTH", "Apply")
	pcall(self.RegisterEvent, self, "UPDATE_SHAPESHIFT_FORM", "Apply")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		if pending then self:Apply() end
		if securePending then self:UpdateSecure() end
	end)
	-- Blizzard zeichnet das Porträt bei diesen Ereignissen neu; danach das Symbol wieder setzen.
	pcall(self.RegisterEvent, self, "UNIT_PORTRAIT_UPDATE", function(_, unit)
		if unit == "player" then self:UpdatePortrait() end
	end)
	pcall(self.RegisterEvent, self, "UNIT_MODEL_CHANGED", function(_, unit)
		if unit == "player" then self:UpdatePortrait() end
	end)
	if UnitFramePortrait_Update then
		hooksecurefunc("UnitFramePortrait_Update", function(frame)
			if frame and frame.unit == "player" and portraitSwapped then self:UpdatePortrait() end
		end)
	end
	-- Lage des Porträts steht erst nach dem Aufbau des Spielerfensters fest: kurz danach neu messen.
	self:RegisterEvent("PLAYER_ENTERING_WORLD", function()
		self:Apply()
		if C_Timer and C_Timer.After then C_Timer.After(1, function() self:UpdateSecure() end) end
	end)
	-- Zauber gelernt (Stufe 1) bzw. Name erst nach dem Laden bekannt.
	pcall(self.RegisterEvent, self, "SPELLS_CHANGED", "UpdateSecure")
	pcall(self.RegisterEvent, self, "SPELL_UPDATE_COOLDOWN", "UpdateCooldown")
	self:UpdateSecure()
	local function Refresh()
		self:Apply()
		self:UpdateSecure()
	end
	Imbue.db.RegisterCallback(self, "OnProfileChanged", Refresh)
	Imbue.db.RegisterCallback(self, "OnProfileCopied", Refresh)
	Imbue.db.RegisterCallback(self, "OnProfileReset", Refresh)
	-- Nach Absturz oder Ausloggen im Schleichen stellt der erste Aufruf die alten Werte wieder her.
	self:Apply()
end

-- Spielerporträt und Taste ------------------------------------------------------

-- Svens Wunsch (2026-12-29): Linksklick aufs Spielerporträt schaltet Schleichen, das Porträt zeigt
-- im Schleichen das Schleichen-Symbol, und eine frei wählbare Taste schaltet Schleichen.
-- Zaubern geht nur über sichere Knöpfe (SecureActionButtonTemplate); keine Library nötig.
-- Blizzards PlayerFrame wird nicht verändert: ein eigener sicherer Knopf liegt über dem Porträt
-- und reicht alle anderen Klicks (rechts = Menü, mit Modifikator links = Ziel) per „click“ an das
-- PlayerFrame weiter. Attribute, Sichtbarkeit und Tastenbelegung gehen nur außerhalb des Kampfs.
-- Schleichen ist im Classic-Client ein Umschalter: erneutes Wirken beendet es.
local STEALTH_SPELL = 1784
-- Porträt-Symbol = Verschwinden (Sven 2026-12-29), nicht das Schleichen-Symbol.
local ICON_SPELL = 1856
local ICON_FALLBACK = "Interface\\Icons\\Ability_Vanish"

local clickButton, keyButton, bindOwner
local KeyConflictCheck -- unten bei den Optionen gesetzt

local function StealthName()
	return Imbue.SpellName(STEALTH_SPELL)
end

local function PortraitClickWanted()
	return db().enabled and db().portraitClick and _G.PlayerFrame and Imbue:GetPlayerFramePortrait() and true or false
end

local function CreateClickButton()
	local portrait = Imbue:GetPlayerFramePortrait()
	if clickButton or not (portrait and _G.PlayerFrame) then return clickButton end
	local b = CreateFrame("Button", "ImbueStealthPortraitButton", _G.PlayerFrame, "SecureActionButtonTemplate")
	-- Über allen Kind-Frames des Spielerfensters (Forever: PlayerFrameContainer/-Content liegen höher
	-- als PlayerFrame + 20, 0.3.4 kam der Klick darum nie an).
	b:SetFrameStrata(_G.PlayerFrame:GetFrameStrata())
	b:SetFrameLevel(_G.PlayerFrame:GetFrameLevel() + 100)
	-- Wie bei den Waffenknöpfen: neuere Clients lösen je nach ActionButtonUseKeyDown beim Drücken
	-- oder Loslassen aus und filtern selbst. Nur „AnyUp“ kam bei eingeschaltetem KeyDown nie an.
	if SecureActionButtonMixin then b:RegisterForClicks("AnyUp", "AnyDown") else b:RegisterForClicks("AnyUp") end
	b:HookScript("OnClick", function(_, button, down)
		Imbue:Debug("stealth portrait click", tostring(button), tostring(down), tostring(b:GetAttribute("spell1")))
	end)
	-- Nur Linksklick ohne Modifikator schleicht; alles andere bekommt das PlayerFrame.
	b:SetAttribute("type1", "spell")
	for _, n in ipairs({ "1", "2", "3", "4", "5" }) do
		b:SetAttribute("*type" .. n, "click")
		b:SetAttribute("*clickbutton" .. n, _G.PlayerFrame)
	end
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(StealthName() or L["Stealth"])
		GameTooltip:AddLine(L["STEALTH_PORTRAIT_TOOLTIP"], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:Hide()
	clickButton = b
	return b
end

local function CreateKeyButton()
	if keyButton then return keyButton end
	local b = CreateFrame("Button", "ImbueStealthKeyButton", UIParent, "SecureActionButtonTemplate")
	b:Hide()
	-- Wie bei den Waffenknöpfen: neuere Clients filtern Drücken/Loslassen selbst (ActionButtonUseKeyDown).
	if SecureActionButtonMixin then b:RegisterForClicks("AnyUp", "AnyDown") else b:RegisterForClicks("AnyUp") end
	b:SetAttribute("type", "macro")
	keyButton = b
	bindOwner = CreateFrame("Frame")
	return b
end

-- Ein geschützter Knopf darf nicht an einer Textur hängen („Cannot anchor protected frames to
-- regions“, 0.3.1-beta.1). Darum am PlayerFrame mit dem gemessenen Versatz des Porträts;
-- ohne Messwerte die Classic-Lage (64 px, 42/−12 ab oben links).
local function PlaceClickButton(b)
	local frame, portrait = _G.PlayerFrame, Imbue:GetPlayerFramePortrait()
	local x, y, w, h = 42, -12, 64, 64
	local ok, pl, pt, pw, ph, fl, ft, ps, fs = pcall(function()
		return portrait:GetLeft(), portrait:GetTop(), portrait:GetWidth(), portrait:GetHeight(),
			frame:GetLeft(), frame:GetTop(), portrait:GetEffectiveScale(), frame:GetEffectiveScale()
	end)
	pl, pt, pw, ph, fl, ft, ps, fs = Imbue.Safe(pl), Imbue.Safe(pt), Imbue.Safe(pw), Imbue.Safe(ph),
		Imbue.Safe(fl), Imbue.Safe(ft), Imbue.Safe(ps), Imbue.Safe(fs)
	if ok and pl and pt and pw and ph and fl and ft and ps and fs and fs > 0 and pw > 0 then
		local r = ps / fs
		x, y, w, h = pl * r - fl, pt * r - ft, pw * r, ph * r
	end
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
	b:SetSize(w, h)
end

-- Sichere Teile auf den Stand der Optionen bringen; im Kampf nach PLAYER_REGEN_ENABLED.
function Stealth:UpdateSecure()
	if not Imbue.db then return end
	if InCombatLockdown() then securePending = true return end
	securePending = false
	local name = StealthName()

	local wantClick = PortraitClickWanted() and name ~= nil
	local b = wantClick and CreateClickButton() or clickButton
	if b then
		b:SetAttribute("spell1", name)
		if wantClick then PlaceClickButton(b) end
		b:SetShown(wantClick)
	end

	local key = db().key
	local wantKey = db().enabled and db().keyEnabled and type(key) == "string" and key ~= "" and name ~= nil
	-- Sven: Konflikte nur melden, Blizzards Belegung nicht überspielen.
	if wantKey and KeyConflictCheck(key) then wantKey = false end
	if wantKey or keyButton then CreateKeyButton() end
	if bindOwner then ClearOverrideBindings(bindOwner) end
	if wantKey then
		-- [nocombat]: Schleichen geht im Kampf ohnehin nicht; so kommt keine Fehlermeldung.
		keyButton:SetAttribute("macrotext", "/cast [nocombat] " .. name)
		SetOverrideBindingClick(bindOwner, false, key, "ImbueStealthKeyButton", "LeftButton")
	end
	Imbue:Debug("stealth secure", "click", tostring(wantClick), "key", wantKey and key or "-")
end

-- Porträt-Symbol wie bei den Kontrolleffekten: Blizzards eigene Porträt-Textur bekommt das Symbol
-- (rund über SetPortraitToTexture) und danach wieder das Bild des Spielers. Nur die Textur ändert
-- sich, kein Frame. Später soll hier eine animierte Variante hin (Sven 2026-12-29).

-- Forever kennt kein SetPortraitToTexture; dann wird das eckige Symbol über eine runde Maske
-- gelegt, die beim Zurückschalten wieder abgenommen wird.
local portraitMask

local function SetMask(portrait, on)
	if not portrait.AddMaskTexture then return end
	if on and not portraitMask then
		local parent = portrait:GetParent()
		local ok, mask = pcall(parent.CreateMaskTexture, parent)
		if not ok or not mask then return end
		pcall(mask.SetTexture, mask, "Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(portrait)
		portraitMask = mask
	end
	if not portraitMask then return end
	if on then
		if not portraitMask.imbueAdded then pcall(portrait.AddMaskTexture, portrait, portraitMask) end
		portraitMask.imbueAdded = true
	elseif portraitMask.imbueAdded then
		pcall(portrait.RemoveMaskTexture, portrait, portraitMask)
		portraitMask.imbueAdded = nil
	end
end

local function SetPortraitIcon(portrait, icon)
	if SetPortraitToTexture and pcall(SetPortraitToTexture, portrait, icon) then return true end
	SetMask(portrait, true)
	return pcall(portrait.SetTexture, portrait, icon)
end

-- Rauch im Porträt: eigene Textur in derselben Zeichenebene wie Blizzards Porträt,
-- eine Unterebene darüber: so liegt sie über dem Porträt, aber unter dem Rahmen (der in einer
-- höheren Ebene bzw. einem Kind-Frame liegt). Rund maskiert wie das Porträt.

-- Rauch aus den Spieldateien (Ordner Spells, laut Dateiliste Classic-Bestand), smokeTexture 1..n.
-- Den eigenen Rauch aus Svens GIF hat Sven 2026-12-29 entfernt. Einzelbilder drehen sich langsam,
-- eine zweite Lage gegenläufig, das wirkt wie wabernder Rauch.
-- Datei-IDs statt Pfaden (0.3.6: Pfade unter Spells\\ lud Forever nicht, Sven). IDs aus der
-- Community-Dateiliste (wowdev/wow-listfile); name nur zur Anzeige.
-- Svens Auswahl mit festen Werten (2026-12-29); additive = schwarzer Grund wird durchsichtig.
local SMOKE_CANDIDATES = {
	{ id = 166903, name = "Smoke02A_Flip", additive = true },
	{ id = 167087, name = "T_VFX_Swirl_Smoke" },
	{ id = 167084, name = "T_VFX_Smoke_Creepy" },
	{ id = 167078, name = "T_VFX_Smoke" },
	{ id = 167080, name = "T_VFX_Smoke_B" },
	{ id = 167081, name = "T_VFX_Smoke_C" },
	{ id = 166904, name = "Smoke02C" },
	{ id = 167079, name = "T_VFX_Smoke64" },
}
Stealth.SMOKE_CANDIDATES = SMOKE_CANDIDATES

-- Weiche Überblendung zweier Texturen a/b für die Zeit t (Sekunden seit Start).
local function UseFile(tex, file, additive)
	if tex.imbueFile ~= file then
		-- SetTexture meldet false, wenn der Client die Datei nicht kennt; im Debug sichtbar machen.
		local ok, loaded = pcall(tex.SetTexture, tex, file)
		if not (ok and loaded ~= false) then Imbue:Debug("smoke texture not loaded", tostring(file)) end
		tex.imbueFile = file
	end
	local mode = additive and "ADD" or "BLEND"
	if tex.imbueMode ~= mode then
		tex:SetBlendMode(mode)
		tex.imbueMode = mode
	end
end

-- Größe: Textur mittig über dem Porträt, Kantenlänge = Porträt × smokeSize. Die Maske hängt am
-- Porträt, darum schneidet sie größeren Rauch genau am Porträtrand ab.
local function SizeSmoke(tex, base)
	base = base or tex.imbuePortrait
	if not base then return end
	local ok, w, h = pcall(function() return base:GetWidth(), base:GetHeight() end)
	w, h = ok and Imbue.Safe(w), ok and Imbue.Safe(h)
	if not (w and h and w > 0) then return end
	local k = Stealth.SmokeSize()
	if tex.imbueSize ~= w * k then
		tex:SetSize(w * k, h * k)
		tex.imbueSize = w * k
	end
end
Stealth.SizeSmoke = SizeSmoke

-- Größe der gewählten Textur: je Textur einstellbar (Sven 2026-12-29), Standard aus SMOKE_SIZES
-- (Svens im Debug gefundene Werte).
-- Svens Werte (2026-12-29).
local SMOKE_SIZES = { [1] = 1.2, [2] = 1, [3] = 1.35, [4] = 1.75, [5] = 1.45, [6] = 1.4, [7] = 1.2, [8] = 1.45 }
-- Gewählter Rauch; unbekannte Nummern (alte Listen, früher 0 = eigener Rauch) = Standard 8.
local function SmokeIndex()
	local index = db().smokeTexture
	return SMOKE_CANDIDATES[index] and index or 8
end
Stealth.SmokeIndex = SmokeIndex

function Stealth.SmokeSize()
	local index = SmokeIndex()
	local own = db().smokeSizes and db().smokeSizes[index]
	return own or SMOKE_SIZES[index] or 1
end

-- Stärke (Deckkraft) der gewählten Textur, ebenso je Textur einstellbar (Sven 2026-12-29).
local SMOKE_ALPHAS = { [1] = 0.75, [2] = 0.55, [3] = 1, [4] = 0.8, [5] = 0.8, [6] = 0.8, [7] = 1, [8] = 0.7 }
function Stealth.SmokeAlpha()
	local index = SmokeIndex()
	local own = db().smokeAlphas and db().smokeAlphas[index]
	return own or SMOKE_ALPHAS[index] or 0.75
end

function Stealth.SmokeBlend(a, b, t, base)
	local alpha = Stealth.SmokeAlpha()
	SizeSmoke(a, base)
	SizeSmoke(b, base)
	local entry = SMOKE_CANDIDATES[SmokeIndex()]
	UseFile(a, entry.id, entry.additive)
	UseFile(b, entry.id, entry.additive)
	if a.SetRotation then a:SetRotation(t * 0.35) end
	if b.SetRotation then b:SetRotation(-t * 0.25 + 1.3) end
	local pulse = 0.5 + 0.5 * math.sin(t * 1.3)
	a:SetAlpha(alpha * (0.55 + 0.25 * pulse))
	b:SetAlpha(alpha * (0.55 + 0.25 * (1 - pulse)))
end

local smoke, smoke2, smokeTicker

local function CreateSmoke(portrait)
	local parent = portrait:GetParent()
	local layer, sub = portrait:GetDrawLayer()
	local tex = parent:CreateTexture(nil, layer or "BACKGROUND", nil, math.min((sub or 0) + 1, 7))
	tex:SetPoint("CENTER", portrait, "CENTER")
	tex.imbuePortrait = portrait
	if tex.AddMaskTexture then
		local ok, mask = pcall(parent.CreateMaskTexture, parent)
		if ok and mask then
			pcall(mask.SetTexture, mask, "Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			mask:SetAllPoints(portrait)
			pcall(tex.AddMaskTexture, tex, mask)
		end
	end
	tex:Hide()
	return tex
end

local function ShowSmoke(portrait, on)
	if on and not smoke then smoke, smoke2 = CreateSmoke(portrait), CreateSmoke(portrait) end
	if not smoke then return end
	if on then
		if not smoke:IsShown() then
			local start = GetTime()
			Stealth.SmokeBlend(smoke, smoke2, 0)
			smokeTicker = smokeTicker or CreateFrame("Frame")
			smokeTicker:SetScript("OnUpdate", function()
				Stealth.SmokeBlend(smoke, smoke2, GetTime() - start)
			end)
		end
		smoke:Show()
		smoke2:Show()
	else
		smoke:Hide()
		smoke2:Hide()
		if smokeTicker then smokeTicker:SetScript("OnUpdate", nil) end
	end
end

-- Vignette (Sven 2026-12-29): nur der Rand, die Mitte bleibt frei, kein Puls; Farbe, Intensität
-- und Breite einstellbar. Blizzards LowHealth-Grafik färbte in Forever den ganzen Bildschirm
-- (0.3.10), darum vier eigene Verläufe (je Seite außen deckend, nach innen durchsichtig).
-- Auf UIParent in der untersten Ebene: die Oberfläche liegt darüber, Alt+Z blendet ihn mit aus.
local vignette
local VignetteFade

-- Die Farbe steckt im Verlauf selbst: SetVertexColor würde den Verlauf überschreiben.
-- Der Verlauf läuft immer von voll deckend nach durchsichtig; die Intensität ist die Deckkraft
-- des ganzen Rahmens. So bleibt die Farbe gleich, wenn man die Intensität verstellt (Sven 2026-12-29:
-- vorher verschob sich die Farbe, weil der Client die Verlaufs-Deckkraft in die Farbe einrechnet).
local function Gradient(tex, orientation, inward, c, a)
	-- inward: true = Verlauf von min (deckend) nach max (durchsichtig), sonst umgekehrt.
	local a0, a1 = inward and a or 0, inward and 0 or a
	if CreateColor and tex.SetGradient and pcall(tex.SetGradient, tex, orientation, CreateColor(c.r, c.g, c.b, a0), CreateColor(c.r, c.g, c.b, a1)) then return end
	if tex.SetGradientAlpha then pcall(tex.SetGradientAlpha, tex, orientation, c.r, c.g, c.b, a0, c.r, c.g, c.b, a1) end
end


-- Ein-/Ausblenden: volle Intensität in VIGNETTE_FADE Sekunden.
local VIGNETTE_FADE = 0.8
VignetteFade = function(frame, elapsed)
	local to = frame.fadeTo or 0
	local now = frame:GetAlpha()
	local step = elapsed * math.max(frame.target or 0.3, 0.05) / VIGNETTE_FADE
	if math.abs(to - now) <= step then
		frame:SetAlpha(to)
		frame:SetScript("OnUpdate", nil)
		if to <= 0 then frame:Hide() end
	else
		frame:SetAlpha(now + (to > now and step or -step))
	end
end

local function LayoutVignette(frame, width)
	if frame.width == width then return end
	frame.width = width
	local e = frame.edges
	e.left:SetWidth(width)
	e.right:SetWidth(width)
	e.top:SetHeight(width)
	e.bottom:SetHeight(width)
end

local function ColorVignette(frame)
	local o = db()
	local c = o.vignetteColor or { r = 1, g = 1, b = 1 }
	c = { r = c.r or 1, g = c.g or 1, b = c.b or 1 }
	frame.target = o.vignetteAlpha or 0.3
	local a = 1
	local e = frame.edges
	Gradient(e.left, "HORIZONTAL", true, c, a)
	Gradient(e.right, "HORIZONTAL", false, c, a)
	Gradient(e.top, "VERTICAL", false, c, a)
	Gradient(e.bottom, "VERTICAL", true, c, a)
	LayoutVignette(frame, o.vignetteWidth or 150)
end

function Stealth:UpdateVignette()
	if not Imbue.db then return end
	local opts = db()
	local on = opts.enabled and opts.vignette and IsStealthedNow()
	if not on then
		-- Sanft ausblenden (Sven 2026-12-29), danach verstecken.
		if vignette and vignette:IsShown() then
			vignette.fadeTo = 0
			vignette:SetScript("OnUpdate", VignetteFade)
		end
		return
	end
	if not vignette then
		vignette = CreateFrame("Frame", nil, UIParent)
		vignette:SetAlpha(0)
		vignette:SetAllPoints(UIParent)
		vignette:SetFrameStrata("BACKGROUND")
		vignette:EnableMouse(false)
		local function Edge()
			local tex = vignette:CreateTexture(nil, "BACKGROUND")
			tex:SetColorTexture(1, 1, 1, 1)
			tex:SetBlendMode("BLEND")
			return tex
		end
		local e = { left = Edge(), right = Edge(), top = Edge(), bottom = Edge() }
		e.left:SetPoint("TOPLEFT") e.left:SetPoint("BOTTOMLEFT")
		e.right:SetPoint("TOPRIGHT") e.right:SetPoint("BOTTOMRIGHT")
		e.top:SetPoint("TOPLEFT") e.top:SetPoint("TOPRIGHT")
		e.bottom:SetPoint("BOTTOMLEFT") e.bottom:SetPoint("BOTTOMRIGHT")
		vignette.edges = e
	end
	ColorVignette(vignette)
	if not vignette:IsShown() then vignette:SetAlpha(0) end
	vignette:Show()
	-- Sanft einblenden bis zur eingestellten Intensität (Sven 2026-12-29).
	vignette.fadeTo = vignette.target
	vignette:SetScript("OnUpdate", VignetteFade)
end

function Stealth:UpdatePortrait()
	if not Imbue.db then return end
	local portrait = Imbue:GetPlayerFramePortrait()
	if not portrait then return end
	local active = db().enabled and db().portraitIcon and IsStealthedNow()
	local style = db().portraitStyle or "smoke"
	ShowSmoke(portrait, active and style ~= "icon")
	-- Entfärben nur, solange Imbue es gesetzt hat; eine fremde Entfärbung bleibt sonst unberührt.
	local gray = db().enabled and db().portraitGray and IsStealthedNow() and true or false
	if gray or portraitGray then
		pcall(portrait.SetDesaturated, portrait, gray)
		portraitGray = gray
	end
	local want = active and style ~= "smoke"
	if want then
		local get = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
		local ok, icon = pcall(get, ICON_SPELL)
		icon = ok and Imbue.Safe(icon) or ICON_FALLBACK
		-- Erst nach Blizzards eigenem Porträt-Update setzen, sonst übermalt es das Symbol gleich wieder.
		portraitSwapped = true
		local function set()
			if portraitSwapped then SetPortraitIcon(portrait, icon) end
		end
		set()
		if C_Timer and C_Timer.After then C_Timer.After(0, set) end
	elseif portraitSwapped then
		portraitSwapped = false
		SetMask(portrait, false)
		if SetPortraitTexture then pcall(SetPortraitTexture, portrait, "player") end
	end
end

-- Abklingzeit im Porträt (Sven 2026-12-30): nach dem Schleichen läuft über dem Spielerporträt eine
-- Uhr wie auf Aktionsknöpfen ab, die Restzeit steht in der Mitte. Eigener Frame über dem Porträt,
-- Blizzards PlayerFrame bleibt unverändert. Die Zahl zeichnet Imbue selbst, weil die Countdown-
-- Zahlen des Spiels oft ausgeschaltet sind.
local PORTRAIT_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local cdFrame

-- Restzeit wie auf Aktionsknöpfen: Sekunden, ab einer Minute „1m“.
function Stealth.FormatCooldown(left)
	if left >= 60 then return ("%dm"):format(math.ceil(left / 60)) end
	return ("%d"):format(math.ceil(left))
end

-- Uhr-Wischer + Zahl auf einem Frame genau über einem Porträt (Spiel und Vorschau gleich).
function Stealth.CreateCooldownClock(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:Hide()
	local cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
	cd:SetAllPoints()
	pcall(cd.SetSwipeTexture, cd, PORTRAIT_MASK)
	pcall(cd.SetSwipeColor, cd, 0, 0, 0, 0.8) -- Abdunklung wie Blizzards Aktionsknöpfe
	pcall(cd.SetDrawEdge, cd, false)
	pcall(cd.SetDrawBling, cd, false)
	pcall(cd.SetHideCountdownNumbers, cd, true)
	f.cooldown = cd
	-- Kopie des Fensterrahmens, nur im Porträtkreis, damit die Uhr hinter dem Rahmen liegt, wenn
	-- Porträt und Rahmen im selben Frame stecken (siehe UpdateCooldown).
	local cover = CreateFrame("Frame", nil, f)
	cover:SetAllPoints()
	cover:SetFrameLevel(cd:GetFrameLevel() + 1)
	cover:Hide()
	f.cover = cover
	local top = CreateFrame("Frame", nil, f)
	top:SetAllPoints()
	top:SetFrameLevel(cd:GetFrameLevel() + 2)
	f.top = top
	-- Ebenen: Uhr, Rahmenkopie darüber, Zahl ganz oben (Kindframes ziehen nicht automatisch mit).
	f.SetLevels = function(self, clockLevel, topLevel)
		self:SetFrameLevel(clockLevel)
		self.cooldown:SetFrameLevel(clockLevel)
		self.cover:SetFrameLevel(clockLevel + 1)
		self.top:SetFrameLevel(math.max(topLevel or 0, clockLevel + 2))
	end
	local time = top:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	time:SetPoint("CENTER")
	time:SetTextColor(1, 1, 1)
	f.font = time:GetFont()
	f.time = time
	-- Schrift wie bei den Kontrolleffekten: 42 % der Porträtgröße, mindestens 14.
	f.SetSize2 = function(self, size)
		if type(self.font) == "string" then
			pcall(self.time.SetFont, self.time, self.font, math.max(14, math.floor((size or 64) * 0.42)), "THICKOUTLINE")
		end
	end
	-- Startet die Uhr; ohne ablesbare Endzeit nur der Wischer.
	f.Start = function(self, start, duration)
		if not pcall(self.cooldown.SetCooldown, self.cooldown, start, duration) then return false end
		local s, d = Imbue.Safe(start), Imbue.Safe(duration)
		self.ends = (type(s) == "number" and type(d) == "number") and (s + d) or nil
		self.time:SetText("")
		self:Show()
		return true
	end
	f:SetScript("OnUpdate", function(self)
		if not self.ends then return end
		local left = self.ends - GetTime()
		if left <= 0 then
			self:Hide()
			return
		end
		self.time:SetText(Stealth.FormatCooldown(left))
	end)
	cd:SetScript("OnCooldownDone", function() f:Hide() end)
	return f
end

-- Start und Dauer der Abklingzeit von Schleichen; nil ohne Abklingzeit (globale zählt nicht).
local function StealthCooldown()
	local start, duration
	if C_Spell and C_Spell.GetSpellCooldown then
		local ok, info = pcall(C_Spell.GetSpellCooldown, STEALTH_SPELL)
		if ok and type(info) == "table" then start, duration = info.startTime, info.duration end
	elseif GetSpellCooldown then
		local ok, s, d = pcall(GetSpellCooldown, STEALTH_SPELL)
		if ok then start, duration = s, d end
	end
	local d = Imbue.Safe(duration)
	if start == nil or type(d) ~= "number" or d <= 1.5 then return nil end
	return start, duration
end

-- Rahmen des Spielerfensters (Textur): Classic global, neuere Clients im Container.
local function PlayerFrameBorder()
	if _G.PlayerFrameTexture then return _G.PlayerFrameTexture end
	local container = _G.PlayerFrame and _G.PlayerFrame.PlayerFrameContainer
	return container and container.FrameTexture or nil
end

local function Level(frame)
	local ok, level = pcall(frame.GetFrameLevel, frame)
	level = ok and Imbue.Safe(level)
	return type(level) == "number" and level or nil
end

-- Rahmenkopie: gleiche Grafik, Lage und Farbe wie der echte Rahmen, rund auf das Porträt
-- beschnitten. Nur lesend am echten Rahmen.
local function CopyBorder(clock, border, portrait)
	local tex = clock.coverTex
	if not tex then
		tex = clock.cover:CreateTexture(nil, "ARTWORK")
		if tex.AddMaskTexture then
			local ok, mask = pcall(clock.cover.CreateMaskTexture, clock.cover)
			if ok and mask then
				pcall(mask.SetTexture, mask, PORTRAIT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				clock.coverMask = mask
				pcall(tex.AddMaskTexture, tex, mask)
			end
		end
		clock.coverTex = tex
	end
	local okFile, file = pcall(border.GetTexture, border)
	file = okFile and Imbue.Safe(file)
	if not file then return false end
	tex:SetTexture(file)
	local coords = { pcall(border.GetTexCoord, border) }
	if coords[1] and #coords == 9 then
		for i = 2, 9 do if Imbue.Safe(coords[i]) == nil then return false end end
		tex:SetTexCoord(unpack(coords, 2, 9))
	end
	local okColor, r, g, b, a = pcall(border.GetVertexColor, border)
	if okColor and Imbue.Safe(r) then tex:SetVertexColor(r, g, b, a or 1) end
	tex:ClearAllPoints()
	tex:SetAllPoints(border)
	if clock.coverMask then
		clock.coverMask:ClearAllPoints()
		clock.coverMask:SetAllPoints(portrait)
	end
	return true
end

function Stealth:UpdateCooldown()
	if not Imbue.db then return end
	local portrait = Imbue:GetPlayerFramePortrait()
	local start, duration
	if portrait and db().enabled and db().portraitCooldown and not IsStealthedNow() then
		start, duration = StealthCooldown()
	end
	if not start then
		if cdFrame then cdFrame:Hide() end
		return
	end
	cdFrame = cdFrame or Stealth.CreateCooldownClock(UIParent)
	cdFrame:SetParent(portrait:GetParent() or UIParent)
	cdFrame:ClearAllPoints()
	cdFrame:SetAllPoints(portrait)
	-- Sven 2026-12-30: Uhr über dem Porträtbild, aber hinter dem Rahmen; Zahl obenauf.
	-- Liegt der Rahmen in einem höheren Frame, kommt die Uhr dazwischen. Sonst (Porträt und Rahmen im
	-- selben Frame) deckt eine auf das Porträt beschnittene Kopie des Rahmens die Uhr ab.
	local portraitLevel = Level(cdFrame:GetParent()) or 0
	local border = PlayerFrameBorder()
	local borderFrame = border and border.GetParent and border:GetParent()
	local borderLevel = borderFrame and Level(borderFrame)
	if borderLevel and borderLevel - portraitLevel >= 2 then
		cdFrame.cover:Hide()
		cdFrame:SetLevels(portraitLevel + 1, borderLevel + 1)
	else
		cdFrame:SetLevels((borderLevel or portraitLevel) + 1, (borderLevel or portraitLevel) + 3)
		cdFrame.cover:SetShown(border and CopyBorder(cdFrame, border, portrait) or false)
	end
	local okSize, size = pcall(portrait.GetHeight, portrait)
	size = okSize and Imbue.Safe(size)
	cdFrame:SetSize2(type(size) == "number" and size > 0 and size or 64)
	cdFrame:Start(start, duration)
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
			Stealth:UpdateSecure()
		end,
	}
end

-- Anzeige der gewählten Taste (Sven 2026-12-29): Maustaste n, Controller-Taste oder Tastaturtaste
-- mit Zusatztasten in Klartext statt „SHIFT-BUTTON3“.
local MODIFIER_TEXT = { ALT = "Alt", CTRL = "Ctrl", SHIFT = "Shift" }

-- "ALT-SHIFT-BUTTON3" → { "ALT", "SHIFT" }, "BUTTON3". Eine Taste „-“ selbst bleibt erhalten.
local function SplitKey(key)
	local mods, rest = {}, key or ""
	while true do
		local m, r = rest:match("^(%u+)%-(.+)$")
		if not (m and MODIFIER_TEXT[m]) then break end
		mods[#mods + 1] = m
		rest = r
	end
	return mods, rest
end

local function KeyText(key)
	local mods, base = SplitKey(key)
	local parts = {}
	for _, m in ipairs(mods) do parts[#parts + 1] = L[MODIFIER_TEXT[m]] end
	local n = base:match("^BUTTON(%d+)$")
	local name
	if n then
		name = L["Mouse button %d"]:format(tonumber(n))
	elseif base == "MOUSEWHEELUP" or base == "MOUSEWHEELDOWN" then
		name = L[base == "MOUSEWHEELUP" and "Mouse wheel up" or "Mouse wheel down"]
	else
		local text = GetBindingText and GetBindingText(base) or base
		if base:match("^PAD") then
			name = L["Controller button %s"]:format(text)
		else
			name = L["Keyboard key %s"]:format(text)
		end
	end
	parts[#parts + 1] = name
	return table.concat(parts, " + ")
end

-- Was Blizzards Tastenbelegung (ohne Overrides) auf diese Taste gelegt hat, sonst nil.
local function KeyConflict(key)
	if not (key and key ~= "" and GetBindingAction) then return nil end
	local ok, action = pcall(GetBindingAction, key)
	action = ok and Imbue.Safe(action) or nil
	if not action or action == "" then return nil end
	return _G["BINDING_NAME_" .. action] or action
end
Stealth.KeyConflict = KeyConflict
KeyConflictCheck = KeyConflict

local function KeyOff() return Off() or not db().keyEnabled end

local function VignetteHidden() return not db().vignette end

local function VignetteRange(key, name, min, max, step, percent, order)
	return {
		type = "range",
		dialogControl = "ImbueSlider",
		name = name,
		min = min, max = max, step = step, isPercent = percent,
		order = order,
		hidden = VignetteHidden,
		disabled = Off,
		get = function() return db()[key] end,
		set = function(_, value)
			db()[key] = value
			Stealth:UpdateVignette()
		end,
	}
end

local function SmokeHidden() return not db().portraitIcon or (db().portraitStyle or "smoke") == "icon" end

local function Help(key, order, extraHidden)
	return Imbue:HelpText(function() return L[key] end, order, extraHidden)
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
			Stealth:UpdateSecure()
		end,
		summary = function() return L["STEALTH_CARD"] end,
		icon = "Interface\\Icons\\Ability_Stealth",
	},
	args = {
		intro = { type = "description", name = L["STEALTH_INTRO"], fontSize = "medium", order = 0 },
		enabled = Toggle("enabled", L["Module enabled"], L["STEALTH_ENABLED_DESC"], 1),
		enabledHelp = Help("STEALTH_ENABLED_DESC", 1.1),
		highlightHeader = { type = "header", name = function() return G("SELF_HIGHLIGHT_OPTION", L["Self highlight"]) end, order = 2 },
		highlight = Toggle("highlight", L["Self highlight while stealthed"], L["STEALTH_HIGHLIGHT_DESC"], 2.1, Off),
		highlightHelp = Help("STEALTH_HIGHLIGHT_DESC", 2.15),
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
		highlightModeHelp = Help("STEALTH_MODE_HELP", 2.25),
		ownHighlight = {
			type = "description",
			name = function() return "|cff9aa3ad" .. L["STEALTH_OWN_HIGHLIGHT"] .. "|r" end,
			order = 2.3,
			hidden = function() return not Stealth.OwnHighlight() end,
		},
		silhouetteHeader = { type = "header", name = function() return G("SHOW_SILHOUETTE_OPTION", L["Silhouette when obscured"]) end, order = 3 },
		silhouette = Toggle("silhouette", L["Silhouette while stealthed"], L["STEALTH_SILHOUETTE_DESC"], 3.1, Off),
		silhouetteHelp = Help("STEALTH_SILHOUETTE_DESC", 3.15),

		-- Spielerporträt (Sven 2026-12-29): Vorschau, darunter der Hinweis auf Blizzards Spielerfenster.
		portraitHeader = { type = "header", name = L["Player portrait"], order = 4 },
		portraitPreview = { type = "description", dialogControl = "ImbuePreview", name = "stealth", order = 4.01 },
		portraitOptimized = Help("STEALTH_PORTRAIT_OPTIMIZED", 4.02),
		portraitClick = Toggle("portraitClick", L["Click portrait to toggle stealth"], L["STEALTH_PORTRAIT_CLICK_DESC"], 4.1, Off),
		portraitClickHelp = Help("STEALTH_PORTRAIT_CLICK_HELP", 4.15),
		portraitIcon = Toggle("portraitIcon", L["Show stealth in portrait"], L["STEALTH_PORTRAIT_ICON_DESC"], 4.2, Off),
		portraitIconHelp = Help("STEALTH_PORTRAIT_ICON_HELP", 4.25),
		portraitStyle = {
			type = "select",
			name = L["Portrait while stealthed"],
			desc = L["STEALTH_PORTRAIT_STYLE_DESC"],
			order = 4.3,
			values = function()
				return { smoke = L["Smoke"], icon = L["Vanish icon"], both = L["Smoke and Vanish icon"] }
			end,
			sorting = { "smoke", "icon", "both" },
			disabled = function() return Off() or not db().portraitIcon end,
			get = function() return db().portraitStyle or "smoke" end,
			set = function(_, value)
				db().portraitStyle = value
				Stealth:UpdatePortrait()
			end,
		},
		portraitStyleHelp = Help("STEALTH_PORTRAIT_STYLE_HELP", 4.35),
		-- Rauch-Auswahl unter der Porträt-Option, nur wenn sie an ist und Rauch zeigt (Sven 2026-12-29).
		smokeTexture = {
			type = "select",
			name = L["Smoke texture"],
			desc = L["SMOKE_TEXTURE_DESC"],
			order = 4.36,
			values = function()
				local values = {}
				for i in ipairs(SMOKE_CANDIDATES) do values[i] = ("%s %d"):format(L["Blizzard smoke"], i) end
				return values
			end,
			hidden = SmokeHidden,
			disabled = Off,
			get = function()
				return SmokeIndex()
			end,
			set = function(_, value) db().smokeTexture = value end,
		},
		smokeSize = {
			type = "range",
			dialogControl = "ImbueSlider",
			name = L["Smoke size"],
			desc = L["SMOKE_SIZE_DESC"],
			min = 0.5, max = 3, step = 0.05, isPercent = true,
			order = 4.37,
			hidden = SmokeHidden,
			disabled = Off,
			get = function() return Stealth.SmokeSize() end,
			set = function(_, value)
				db().smokeSizes = db().smokeSizes or {}
				db().smokeSizes[SmokeIndex()] = value
			end,
		},
		smokeAlpha = {
			type = "range",
			dialogControl = "ImbueSlider",
			name = L["Smoke strength"],
			desc = L["SMOKE_ALPHA_DESC"],
			min = 0.05, max = 1, step = 0.05, isPercent = true,
			order = 4.375,
			hidden = SmokeHidden,
			disabled = Off,
			get = function() return Stealth.SmokeAlpha() end,
			set = function(_, value)
				db().smokeAlphas = db().smokeAlphas or {}
				db().smokeAlphas[SmokeIndex()] = value
			end,
		},
		portraitGray = Toggle("portraitGray", L["Desaturate portrait while stealthed"], L["STEALTH_PORTRAIT_GRAY_DESC"], 4.4, Off),
		portraitGrayHelp = Help("STEALTH_PORTRAIT_GRAY_HELP", 4.45),
		portraitCooldown = Toggle("portraitCooldown", L["Stealth cooldown in portrait"], L["STEALTH_PORTRAIT_COOLDOWN_DESC"], 4.5, Off),
		portraitCooldownHelp = Help("STEALTH_PORTRAIT_COOLDOWN_HELP", 4.55),

		-- Bildschirmrand (Sven 2026-12-29): statische Vignette, Farbe/Intensität/Breite immer einstellbar.
		vignette = Toggle("vignette", L["Vignette while stealthed"], L["STEALTH_VIGNETTE_DESC"], 4.6, Off),
		vignetteHelp = Help("STEALTH_VIGNETTE_HELP", 4.65),
		vignetteColor = {
			type = "color",
			name = L["Color"],
			order = 4.66,
			hidden = VignetteHidden,
			disabled = Off,
			get = function()
				local c = db().vignetteColor or {}
				return c.r or 1, c.g or 1, c.b or 1
			end,
			set = function(_, r, g, b)
				-- In der vorhandenen Tabelle ändern, damit die gespeicherte Farbe sicher erhalten bleibt.
				local c = db().vignetteColor
				if type(c) ~= "table" then c = {} db().vignetteColor = c end
				c.r, c.g, c.b = r, g, b
				Stealth:UpdateVignette()
			end,
		},
		vignetteAlpha = VignetteRange("vignetteAlpha", L["Intensity"], 0.05, 1, 0.05, true, 4.67),
		vignetteWidth = VignetteRange("vignetteWidth", L["Edge width"], 20, 500, 10, false, 4.68),

		-- Eigene Taste (Sven 2026-12-29, z. B. Shift + mittlere Maustaste).
		keyHeader = { type = "header", name = L["Stealth key"], order = 5 },
		keyEnabled = Toggle("keyEnabled", L["Key to stealth"], L["STEALTH_KEY_DESC"], 5.1, Off),
		keyEnabledHelp = Help("STEALTH_KEY_HELP", 5.15),
		key = {
			type = "keybinding",
			name = L["Key"],
			desc = L["STEALTH_KEY_BIND_DESC"],
			order = 5.2,
			disabled = KeyOff,
			get = function() return db().key or "" end,
			set = function(_, value)
				db().key = value or ""
				Stealth:UpdateSecure()
			end,
		},
		keyCurrent = {
			type = "description",
			name = function()
				local key = db().key or ""
				if key == "" then return ("%s: |cff9aa3ad%s|r"):format(L["Selected"], L["none"]) end
				local text = ("%s: |cffffffff%s|r"):format(L["Selected"], KeyText(key))
				local conflict = KeyConflict(key)
				if conflict then
					text = text .. "\n|cffff8040" .. L["STEALTH_KEY_CONFLICT"]:format(conflict) .. "|r"
				end
				return text
			end,
			fontSize = "medium",
			width = "full",
			order = 5.21,
			hidden = KeyOff,
		},
		keyHelp = Help("STEALTH_KEY_BIND_HELP", 5.25),

		note = Help("STEALTH_NOTE", 10),
	},
}
