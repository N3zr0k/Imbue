local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Restdauer von Kontrolleffekten (Betäubung, Furcht, Wurzeln …) als transparenter Balken
-- über dem Lebensbalken der Namensschilder und dem Energie-/Manabalken des Zielfensters, Symbol des Effekts in der Mitte.
-- Erkennung übernommen aus Svens Addon Dotty (MIT, Modules/Control.lua): lesbare Auren, und im Kampf,
-- wenn der Client Auren verbirgt, die eigenen Zauber mit der Dauer aus der Zauberbeschreibung.
-- Zuordnung Zauber → Art zusätzlich über DRList-1.0.
local CrowdControl = Imbue:NewModule("CrowdControl")
local DRList = LibStub("DRList-1.0", true)
-- Overlay je Namensschild-Frame; Namensschilder werden recycelt, Overlays mit ihnen.
CrowdControl.overlays = {}

-- DRList-Kategorien → unsere Anzeigegruppen. Reihenfolge der GROUPS = Priorität,
-- wenn mehrere Effekte gleichzeitig wirken.
local GROUP_OF = {
	stun = "stun", random_stun = "stun", opener_stun = "stun", kidney_shot = "stun", deep_freeze_rof = "stun",
	incapacitate = "incapacitate", disorient = "incapacitate", scatter = "incapacitate",
	mind_control = "incapacitate", cyclone = "incapacitate",
	fear = "fear", horror = "fear", death_coil = "fear",
	silence = "silence", unstable_affliction = "silence",
	root = "root", random_root = "root", charge = "root",
	frost_shock = "slow",
}

local GROUPS = { "stun", "incapacitate", "fear", "silence", "root", "slow", "other" }
local PRIORITY = {}
for i, group in ipairs(GROUPS) do PRIORITY[group] = i end

local ICON_SIZE = 18
local MAX_AURAS = 40

Imbue.defaults.profile.crowdControl = {
	enabled = true,
	targetOnly = false,
	targetFrame = true,
	portrait = true,
	actionBarFlash = true, -- Aktionsleiste leuchtet, wenn der Zauber wieder bereit ist
	portraitFlash = true,  -- Porträt-Ring blitzt, wenn er schon während des Effekts bereit ist
	-- Aufleuchten je Schurken-Kontrollzauber (Schlüssel = niedrigster Rang), alle an.
	flashSpells = { [1833] = true, [408] = true, [1776] = true, [6770] = true, [2094] = true },   -- Zielfenster-Porträt durch Effektsymbol mit Restzeit ersetzen (Svens Vorgabe)
	showTime = false,  -- Zahl wäre größer als das balkenhohe Symbol
	healthTint = true, -- Lebensbalken am Namensschild während eines Effekts in der Farbe des Kontrollbalkens
	groups = {
		-- Farben nach Svens Vorgabe; Betäubung und Handlungsunfähig beide blau.
		stun         = { enabled = true, color = { 0.25, 0.55, 1, 1 } },  -- blau
		incapacitate = { enabled = true, color = { 0.25, 0.55, 1, 1 } },  -- blau
		fear         = { enabled = true, color = { 0.65, 0.3, 1, 1 } },   -- lila
		silence      = { enabled = true, color = { 1, 0.5, 0, 1 } },      -- orange
		root         = { enabled = true, color = { 1, 0.85, 0, 1 } },     -- gelb
		slow         = { enabled = true, color = { 1, 0.85, 0, 1 } },     -- gelb
		-- Effekte anderer Spieler, und solche, deren Art der Client verbirgt.
		other        = { enabled = true, color = { 0.6, 0.6, 0.6, 1 } },     -- grau
	},
}

local function db()
	return Imbue.db.profile.crowdControl
end

-- Zauberlisten aus Dotty (Classic-Ränge, Cast-IDs = Debuff-IDs). "frozen" heißt bei uns "root".
local CAST_LISTS = {
	root = {
		122, 865, 6131, 10230, -- Frostnova
		12494,                 -- Erfrierung
		339, 1062, 5195, 5196, 9852, 9853, -- Wucherwurzeln
		19675,                 -- Wilde Attacke (Effekt)
		23694,                 -- Verbesserte Kniesehne
		19229,                 -- Verbessertes Zurechtstutzen
		19185,                 -- Einfangen
		19306, 20909, 20910,   -- Gegenangriff
	},
	stun = {
		408, 8643,              -- Nierenhieb
		1833,                   -- Fieser Trick
		853, 5588, 5589, 10308, -- Hammer der Gerechtigkeit
		5211, 6798, 8983,       -- Hieb
		9005, 9823, 9827,       -- Anspringen
		7922,                   -- Sturmangriffsbetäubung
		20253, 20614, 20615,    -- Abfangen (Betäubung)
		12809,                  -- Erschütternder Schlag
		12798,                  -- Rache (Betäubung)
		5530,                   -- Streitkolbenbetäubung
		12355,                  -- Einschlag
		15269,                  -- Blackout
		16922,                  -- Sternenfeuer (Betäubung)
		19410,                  -- Verbesserter Erschütternder Schuss
		24394,                  -- Einschüchterung
		20170,                  -- Siegel der Gerechtigkeit
		20549,                  -- Kriegsdonner
		22703,                  -- Infernoeffekt
	},
	fear = {
		5782, 6213, 6215,           -- Furcht
		5484, 17928,                -- Schreckensgeheul
		6789, 17925, 17926,         -- Todesmantel
		8122, 8124, 10888, 10890,   -- Psychischer Schrei
		5246, 20511,                -- Drohruf
		1513, 14326, 14327,         -- Wildtier ängstigen
		2878, 5627, 10326,          -- Untote vertreiben
	},
	incapacitate = {
		118, 12824, 12825, 12826, 28270, 28271, 28272, -- Verwandlung
		2070, 6770, 11297,                             -- Kopfnuss
		1776, 1777, 8629, 11285, 11286,                -- Solarplexus
		2094,                                          -- Blenden
		2637, 18657, 18658,                            -- Winterschlaf
		3355, 14308, 14309,                            -- Eiskältefalle
		19503,                                         -- Streuschuss
		19386, 24132, 24133,                           -- Wyverngift
		6358,                                          -- Verführung
		20066,                                         -- Buße
		9484, 9485, 10955,                             -- Untote fesseln
		710, 18647,                                    -- Verbannen
	},
	silence = {
		15487, -- Stille
		18469, -- Gegenzauber – zum Schweigen gebracht
		18425, -- Tritt – zum Schweigen gebracht
		24259, -- Zaubersperre
	},
	-- Verlangsamungen: eigene Ergänzung (Debuff-IDs, Classic Era).
	slow = {
		3409, 11201,                                   -- Verkrüppelndes Gift
		1715, 7372, 7373,                              -- Kniesehne
		2974, 14267, 14268,                            -- Zurechtstutzen
		5116,                                          -- Erschütternder Schuss
		116, 205, 837, 7322, 8406, 8407, 8408, 10179, 10180, 10181, 25304, -- Frostblitz
		120, 8492, 10159, 10160, 10161,                -- Kältekegel
		6136, 7321, 12484, 12485, 12486,               -- Unterkühlt
		11113, 13018, 13019, 13020, 13021,             -- Druckwelle
		15407, 17311, 17312, 17313, 17314, 18807,      -- Gedankenschinden
		8056, 8058, 10472, 10473,                      -- Frostschock
		12323,                                         -- Durchdringendes Heulen
		18223,                                         -- Fluch der Erschöpfung
		3600,                                          -- Erdbindung
		1604,                                          -- Benommen
	},
}
local KIND_OF = {}
for kind, ids in pairs(CAST_LISTS) do
	for _, id in ipairs(ids) do KIND_OF[id] = kind end
end

-- Trifft mehrere Gegner: ein Cast verrät nicht, welche. Nur aus lesbaren Auren (aus Dotty, ergänzt um Flächen-Slows).
local AREA = {}
for _, id in ipairs({ 122, 865, 6131, 10230, 5484, 17928, 8122, 8124, 10888, 10890, 5246, 20549, 19675,
	120, 8492, 10159, 10160, 10161, 11113, 13018, 13019, 13020, 13021, 12323, 3600, 3409, 11201, 1604,
	6136, 7321, 12484, 12485, 12486 }) do
	AREA[id] = true
end

-- Endet beim ersten Treffer (aus Dotty). Verbannen nicht: das Ziel ist immun.
local BREAKS_ON_DAMAGE = { incapacitate = true }
-- Kontrollzauber, die selbst Schaden machen (Solarplexus, alle Classic-Ränge): ihr eigener Treffer
-- bricht den Effekt nicht.
local DEALS_OWN_DAMAGE = { [1776] = true, [1777] = true, [8629] = true, [11285] = true, [11286] = true }
local UNBREAKABLE = { [710] = true, [18647] = true }

-- Auren lesen ---------------------------------------------------------------

-- Retail und Forever reichen manche Werte als "secret" durch: jede Rechnung damit wirft oder taintet.
-- Alles, was wir aus dem Spiel lesen, läuft durch Safe(); ein Secret-Wert zählt als fehlend.
local function Safe(value)
	if value == nil then return nil end
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

-- Einheitenabfragen können ebenfalls "secret" sein; dann zählen sie als nein.
local function Hostile(unit)
	local ok, value = pcall(UnitCanAttack, "player", unit)
	if not (ok and Safe(value)) then return false end
	-- Tote Gegner zeigen keine Kontrolleffekte mehr.
	local okDead, dead = pcall(UnitIsDead, unit)
	return not (okDead and Safe(dead))
end

local function IsTarget(unit)
	if unit == "target" then return true end
	local ok, value = pcall(UnitIsUnit, unit, "target")
	return ok and Safe(value) and true or false
end

local function GroupOf(spellId)
	spellId = Safe(spellId)
	if not spellId then return nil end
	local category = DRList and DRList:GetCategoryBySpellID(spellId)
	return (category and GROUP_OF[category]) or KIND_OF[spellId]
end

local function Better(candidate, best)
	if not best then return true end
	-- Eigene Effekte gehen vor: sie sind es, deren Ablauf der Schurke planen muss.
	if candidate.own ~= best.own then return candidate.own end
	if PRIORITY[candidate.group] ~= PRIORITY[best.group] then
		return PRIORITY[candidate.group] < PRIORITY[best.group]
	end
	return (candidate.expiration or 0) > (best.expiration or 0)
end

local function Log(enabled, ...)
	if enabled then Imbue:Debug("CC", ...) end
end

-- Eine Aura per Index; jeder Aufruf geschützt, denn ein gesperrter Aufruf soll nur diese Aura kosten.
local function GetAura(unit, index)
	if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, "HARMFUL")
		return ok and aura or nil
	end
	if UnitAura then
		local ok, name, icon, _, _, duration, expirationTime, source, _, _, spellId = pcall(UnitAura, unit, index, "HARMFUL")
		if ok and name then
			return { icon = icon, duration = duration, expirationTime = expirationTime, spellId = spellId, sourceUnit = source }
		end
	end
end

-- Quelle 1: lesbare Debuffs.
local function FromAuras(unit, log)
	local groups = db().groups
	local best
	for i = 1, MAX_AURAS do
		local aura = GetAura(unit, i)
		if not aura then break end
		local duration, expiration = Safe(aura.duration), Safe(aura.expirationTime)
		local group = GroupOf(aura.spellId)
		local source = Safe(aura.sourceUnit)
		local own = source == "player" or source == "pet"
		Log(log, "aura", Safe(aura.spellId) or "secret", duration or "-", group or "-", own and "own" or "foreign")
		if group and groups[own and group or "other"].enabled and duration and duration > 0 and expiration then
			local candidate = { group = group, own = own, icon = aura.icon, duration = duration, expiration = expiration,
				spellId = Safe(aura.spellId) }
			if Better(candidate, best) then best = candidate end
		end
	end
	return best
end

-- Quelle 2: eigene Zauber (Kampf) --------------------------------------------

local castByKey = {}  -- [key] = { group, spellId, icon, expiration, duration, castAt }
local durations = {}  -- [spellId] = Sekunden oder false

-- Tritt: Die Zaubersperre nach einer Unterbrechung ist keine lesbare Aura (Svens Vorgabe 0.1.75).
-- Gelingt die Unterbrechung, zeigen wir die Sperre als Effekt „Stille“ mit fester Dauer. Erfolg =
-- das Ziel meldet UNIT_SPELLCAST_INTERRUPTED kurz vor oder nach unserem Tritt (Reihenfolge je nach Latenz).
-- Kanalisierte Zauber melden beim Unterbrechen nur UNIT_SPELLCAST_CHANNEL_STOP; ob der Kanal vorzeitig
-- endete, zeigt die beim Absenden des Tritts gemerkte Kanal-Endzeit.
local KICK_RANKS = { [1766] = true, [1767] = true, [1768] = true, [1769] = true, [38768] = true }
local KICK_LOCKOUT = 5
local KICK_WINDOW = 1.0   -- 0,6 s war bei höherer Latenz zu knapp (Sven 2026-12-31: Sperre fehlte manchmal)
local CHANNEL_EARLY = 0.25 -- so viel früher als geplant muss ein Kanal enden, damit er als unterbrochen gilt
local kickByKey = {}      -- [key] = { at, spellId }: eigener Tritt
local interruptByKey = {} -- [key] = Zeit, zu der das Ziel unterbrochen wurde
local channelEndByKey = {} -- [key] = geplantes Kanalende (GetTime-Sekunden) beim Absenden des Tritts
local lastKickSpell = 1766
local lastKickSentAt = 0    -- Betäubungen unterbrechen auch; interruptedBy allein beweist keinen Tritt

-- Namensschild einer Einheit. C_NamePlate.GetNamePlateForUnit wirft bei Tokens wie „targettarget“
-- (Svens Fehler 0.1.62: 550 Meldungen aus UNIT_COMBAT); darum geschützt und nur mit Einzeltokens.
local function PlateFor(unit)
	if type(unit) ~= "string" or not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
	if unit:find("target", 2, true) then return nil end -- z. B. targettarget, focustarget, nameplate1target
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	return ok and plate or nil
end

-- Eindeutiger Schlüssel einer Einheit, wie in Dotty: GUID, sonst Namensschild-Token.
local function KeyFor(unit)
	local ok, guid = pcall(UnitGUID, unit)
	guid = ok and Safe(guid) or nil
	if guid then return guid end
	local plate = PlateFor(unit)
	local token = plate and Safe(plate.namePlateUnitToken)
	if type(token) == "string" then return "plate:" .. token end
	if unit == "target" then return "target" end
end

-- Erste Dauer in der Beschreibung: "for 8 sec", "8 Sek. lang", "für 8 Sek.", "pendant 8 s" (aus Dotty).
function CrowdControl.ParseDuration(desc)
	if type(desc) ~= "string" then return nil end
	local text = desc:gsub("\194\160", " "):gsub("\226\128\175", " ")
	local secs = text:match("(%d+%.?%d*) sec") or text:match("(%d+%.?%d*) Sek") or text:match("(%d+%.?%d*) s[%s%.,]")
		or text:match("(%d+%.?%d*) s$")
	secs = tonumber(secs)
	if secs and secs > 0 and secs <= 60 then return secs end
end

-- Alle Dauern der Beschreibung in Reihenfolge. Finisher wie Nierenhieb listen eine Dauer je
-- Kombopunkt ("1 Punkt: 1 Sek. ... 5 Punkte: 5 Sek."); bisher galt nur die erste (1 Sek.).
function CrowdControl.ParseDurationList(desc)
	if type(desc) ~= "string" then return {} end
	local text = desc:gsub("\194\160", " "):gsub("\226\128\175", " ")
	local list = {}
	for num, unit in text:gmatch("(%d+%.?%d*) (%a+)") do
		local secs = tonumber(num)
		local u = unit:lower()
		if secs and secs > 0 and secs <= 60 and (u:sub(1, 3) == "sec" or u:sub(1, 3) == "sek" or u == "s") then
			list[#list + 1] = secs
		end
	end
	return list
end

local ShowSpellCooldown, SpellAffordable -- unten definiert (Porträt)
-- Schurken-Kontrollzauber mit allen Classic-Rängen; Schlüssel ist der erste Rang (Option je Zauber).
local ROGUE_CC = {
	{ base = 1833, ranks = { 1833 } },                             -- Fieser Trick
	{ base = 408, ranks = { 408, 8643 } },                         -- Nierenhieb
	{ base = 1776, ranks = { 1776, 1777, 8629, 11285, 11286 } },   -- Solarplexus
	{ base = 6770, ranks = { 6770, 2070, 11297 } },                -- Kopfnuss
	{ base = 2094, ranks = { 2094 } },                             -- Blenden
}
local BASE_OF = {}
for _, entry in ipairs(ROGUE_CC) do
	for _, id in ipairs(entry.ranks) do BASE_OF[id] = entry.base end
end

-- Darf dieser Zauber aufleuchten? Nicht-Schurken-Zauber folgen nur den Hauptschaltern.
local function FlashAllowed(spellId)
	local base = BASE_OF[spellId]
	if not base then return true end
	return db().flashSpells[base] ~= false
end

local listCache = {}  -- [spellId] = Liste der Dauern
local comboAtSend = 0 -- Kombopunkte beim Absenden; bei SUCCEEDED sind sie schon verbraucht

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

local function SpellDuration(spellId, comboPoints)
	if comboPoints and comboPoints > 0 then
		local list = listCache[spellId]
		if not list then
			local getDescription = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
			local ok, text = false, nil
			if getDescription then ok, text = pcall(getDescription, spellId) end
			list = CrowdControl.ParseDurationList(ok and Safe(text) or nil)
			if #list > 0 then listCache[spellId] = list end
		end
		if #list >= 5 then return list[math.min(comboPoints, #list)] end
	end
	local cached = durations[spellId]
	if cached ~= nil then return cached or nil end
	local getDescription = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
	local desc
	if getDescription then
		local ok, text = pcall(getDescription, spellId)
		desc = ok and Safe(text) or nil
	end
	local secs = CrowdControl.ParseDuration(desc)
	if secs or (desc and desc ~= "") then durations[spellId] = secs or false end
	return secs
end

local function SpellIcon(spellId)
	local getTexture = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
	if getTexture then
		local ok, icon = pcall(getTexture, spellId)
		return ok and icon or nil
	end
end

local function FromCasts(unit)
	local key = KeyFor(unit)
	local cast = key and castByKey[key]
	if not cast then return nil end
	if cast.expiration > GetTime() and db().groups[cast.group].enabled then return cast end
	if cast.expiration <= GetTime() then castByKey[key] = nil end
end

function CrowdControl:OnSpellCast(unit, spellId)
	spellId = Safe(spellId)
	if unit == "player" and spellId then self:OnOwnCast(spellId) end
	if unit == "player" and spellId and KICK_RANKS[spellId] then
		self:OnKick(spellId)
		return
	end
	local group = unit == "player" and spellId and KIND_OF[spellId]
	if not group or AREA[spellId] then return end
	if not (UnitExists("target") and Hostile("target")) then return end
	local key = KeyFor("target")
	local secs = key and SpellDuration(spellId, comboAtSend)
	comboAtSend = 0
	if not secs then return end
	local now = GetTime()
	castByKey[key] = { group = group, own = true, spellId = spellId, icon = SpellIcon(spellId),
		expiration = now + secs, duration = secs, castAt = now }
	Imbue:Debug("CC cast", group, spellId, secs)
	self:UpdateForUnit("target")
	-- Daneben gegangen? Wenn der Client die Kontrolleffekte des Ziels auflisten kann und dort
	-- kurz danach keiner steht, war es ein Fehlschlag.
	if C_Timer and C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs then
		local entry = castByKey[key]
		C_Timer.After(0.5, function()
			if castByKey[key] ~= entry or KeyFor("target") ~= key then return end
			local ok, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, "target", "HARMFUL|CROWD_CONTROL")
			if ok and type(ids) == "table" and #ids == 0 then
				Imbue:Debug("CC cast not landed", spellId)
				castByKey[key] = nil
				self:UpdateForUnit("target")
			end
		end)
	end
end

-- Sperre nach erfolgreichem Tritt als eigener Effekt „Stille“ eintragen.
function CrowdControl:StartLockout(key, spellId)
	local now = GetTime()
	kickByKey[key], interruptByKey[key] = nil, nil
	castByKey[key] = { group = "silence", own = true, spellId = spellId, icon = SpellIcon(spellId),
		expiration = now + KICK_LOCKOUT, duration = KICK_LOCKOUT, castAt = now, lockout = true }
	Imbue:Debug("CC kick interrupt", spellId, KICK_LOCKOUT)
	self:UpdateForUnit("target")
end

function CrowdControl:OnKick(spellId)
	lastKickSpell = spellId
	if not (UnitExists("target") and Hostile("target")) then return end
	local key = KeyFor("target")
	if not key then return end
	local now = GetTime()
	local interrupted = interruptByKey[key]
	if interrupted and now - interrupted <= KICK_WINDOW then
		self:StartLockout(key, spellId)
	else
		kickByKey[key] = { at = now, spellId = spellId }
	end
end

-- Das Ziel wurde beim Zaubern unterbrochen (fremd oder durch uns). Neuere Clients nennen den
-- Unterbrecher als GUID (interruptedBy); ist das der Spieler, braucht es keinen Zeitabgleich.
function CrowdControl:OnInterrupted(unit, interruptedBy)
	if type(unit) ~= "string" or not (unit == "target" or unit:match("^nameplate%d+$")) then return end
	local key = KeyFor(unit)
	if not key then return end
	local now = GetTime()
	interruptedBy = Safe(interruptedBy)
	if type(interruptedBy) == "string" and interruptedBy == Safe(UnitGUID("player"))
		and now - lastKickSentAt <= KICK_WINDOW + 0.5 then
		local kick = kickByKey[key]
		self:StartLockout(key, kick and kick.spellId or lastKickSpell)
		return
	end
	local kick = kickByKey[key]
	if kick and now - kick.at <= KICK_WINDOW then
		self:StartLockout(key, kick.spellId)
	else
		interruptByKey[key] = now
	end
end

-- Kanal endete: nur als Unterbrechung werten, wenn wir beim Tritt einen laufenden Kanal gesehen
-- haben und er deutlich vor dem geplanten Ende abbricht.
function CrowdControl:OnChannelStop(unit, interruptedBy)
	if type(unit) ~= "string" or not (unit == "target" or unit:match("^nameplate%d+$")) then return end
	local key = KeyFor(unit)
	local planned = key and channelEndByKey[key]
	if not planned then return end
	channelEndByKey[key] = nil
	if planned - GetTime() > CHANNEL_EARLY then
		Imbue:Debug("CC channel stopped early")
		self:OnInterrupted(unit, interruptedBy)
	end
end

-- Kanal-Endzeit des Ziels beim Absenden des Tritts merken (danach ist UnitChannelInfo schon leer).
local function RememberChannel()
	if not (UnitExists("target") and UnitChannelInfo) then return end
	local key = KeyFor("target")
	if not key then return end
	local ok, name, _, _, _, endMs = pcall(UnitChannelInfo, "target")
	endMs = ok and Safe(name) and Safe(endMs)
	channelEndByKey[key] = type(endMs) == "number" and endMs / 1000 or nil
end

-- Zaubert das Ziel wieder (andere Schule), ist die Sperre für uns erledigt: Anzeige abbrechen (Svens Vorgabe).
-- Nur echte Zauber mit Zauber-/Kanalzeit zählen: Sofortfähigkeiten (z. B. körperliche Angriffe) meldet
-- der Client ebenfalls als SUCCEEDED, sie unterliegen der Sperre nicht und brachen die Anzeige grundlos ab.
function CrowdControl:OnEnemyCast(unit)
	if type(unit) ~= "string" or not (unit == "target" or unit:match("^nameplate%d+$")) then return end
	local key = KeyFor(unit)
	local entry = key and castByKey[key]
	if not (entry and entry.lockout) then return end
	-- Der unterbrochene Zauber selbst meldet sich direkt danach nicht neu an; kurze Schonfrist gegen Nachzügler.
	if GetTime() - entry.castAt < 0.3 then return end
	Imbue:Debug("CC kick lockout ended by cast")
	castByKey[key] = nil
	self:UpdateForUnit(unit)
end

function CrowdControl:OnSpellSent(unit, spellId)
	if unit ~= "player" then return end
	comboAtSend = ComboPointsNow()
	spellId = Safe(spellId)
	if spellId and KICK_RANKS[spellId] then
		lastKickSentAt = GetTime()
		RememberChannel()
	end
end

-- Ausweichen direkt nach dem Cast = widerstanden; ein Treffer beendet Effekte, die bei Schaden brechen (aus Dotty).
function CrowdControl:OnCombat(unit, action)
	action = Safe(action)
	local key = action and KeyFor(unit)
	local entry = key and castByKey[key]
	if not entry then return end
	local now = GetTime()
	-- MISS zählte früher auch: ein verfehlter Auto-Angriff direkt nach dem Stun löschte ihn.
	-- Fehlschläge prüft jetzt OnSpellCast über die Aurenliste; ohne die bleibt MISS als Rückfall.
	local canVerify = C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs
	local avoided = action == "RESIST" or action == "IMMUNE" or action == "EVADE" or (action == "MISS" and not canVerify)
	local hit = (action == "WOUND" or action == "ABSORB") and BREAKS_ON_DAMAGE[entry.group]
		and not UNBREAKABLE[entry.spellId]
	-- Treffer direkt nach dem Zauber gehören zum Zauber selbst (Schaden von Solarplexus, dazu
	-- Gift-Procs desselben Schlags) und kommen je nach Latenz verzögert. Sie brechen nichts:
	-- bei Zaubern mit eigenem Schaden 1 s lang, sonst 0,2 s wie bisher.
	local grace = DEALS_OWN_DAMAGE[entry.spellId] and 1.0 or 0.2
	if hit and now - entry.castAt <= grace then
		Imbue:Debug("CC hit ignored", action, now - entry.castAt)
		return
	end
	if (avoided and now - entry.castAt <= 1) or hit then
		Imbue:Debug("CC ended by combat", action, now - entry.castAt)
		castByKey[key] = nil
		self:UpdateForUnit(unit)
	end
end

-- Quelle 3: verborgene Auren anderer Spieler ----------------------------------

-- Der Client filtert Kontrolleffekte selbst (CROWD_CONTROL) und gibt die Dauer als DurationObject heraus,
-- das ein StatusBar abspielen kann, ohne dass wir die Zahl lesen. Die Art bleibt unbekannt ("Sonstige").
local CC_FILTER = "HARMFUL|CROWD_CONTROL"

local function FromHiddenAuras(unit, log)
	local api = C_UnitAuras
	if not (api and api.GetUnitAuraInstanceIDs and api.GetAuraDuration) or not db().groups.other.enabled then return nil end
	local ok, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, unit, CC_FILTER)
	if not ok or type(ids) ~= "table" then return nil end
	for _, id in ipairs(ids) do
		local okDur, durationObject = pcall(C_UnitAuras.GetAuraDuration, unit, id)
		local okAura, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, id)
		Log(log, "hidden aura", id, okDur and "duration" or "-", okAura and "data" or "-")
		if okDur and durationObject then
			-- Herkunft nicht lesbar: eigene Zauber kennt Quelle 2 schon, also hier als fremd behandeln.
			return { group = "other", own = false, icon = okAura and aura and aura.icon or nil, durationObject = durationObject }
		end
	end
end

local function FindControl(unit, log)
	-- Live-Vorschau aus den Optionen: erfundener Effekt am aktuellen Ziel.
	local live = CrowdControl.liveControl
	if live and IsTarget(unit) then return live end
	log = log and Imbue:IsDebug()
	local aura = FromAuras(unit, log)
	if aura and aura.own then return aura end
	return FromCasts(unit) or aura or FromHiddenAuras(unit, log)
end

-- Anzeige -------------------------------------------------------------------

local function OnUpdate(overlay)
	-- Ohne lesbare Ablaufzeit steuert der Client den Balken (SetTimerDuration); UNIT_AURA blendet aus.
	if not overlay.expiration then return end
	local remaining = overlay.expiration - GetTime()
	if remaining <= 0 then
		overlay:Hide()
		return
	end
	if not overlay.timerDriven then
		local elapsed = overlay.duration - remaining
		for _, bar in ipairs(overlay.bars) do bar:SetValue(elapsed) end
	end
	if overlay.time:IsShown() then
		overlay.time:SetFormattedText(remaining < 10 and "%.1f" or "%d", remaining)
	end
end

-- Grafik der Blizzard-Ressourcenleisten (Mana/Energie): PersonalResourceStatusBar
-- (Blizzard_PersonalResourceDisplay.xml) und Nameplate-Lebensbalken nutzen dieselben Atlanten,
-- eingefärbt per SetStatusBarColor. Hintergrund mit Blizzards Ankern (-2,3 / 6,-7).
local BAR_ATLAS, BAR_BG_ATLAS = "UI-HUD-CoolDownManager-Bar", "UI-HUD-CoolDownManager-Bar-BG"

local function HasAtlas(name)
	local api = C_Texture and C_Texture.GetAtlasInfo
	if not api then return false end
	local ok, info = pcall(api, name)
	return ok and info ~= nil
end

local BAR_GAP = 1 -- Abstand zwischen Lebensbalken und Kontrollbalken (Namensschild)

-- Auren-Listen des Namensschilds (Blizzard_NamePlates.xml, AurasFrame).
local AURA_LISTS = { "DebuffListFrame", "BuffListFrame", "CrowdControlListFrame" }

-- Svens Vorgabe: solange der Balken zu sehen ist, rutschen Buffs/Debuffs unterhalb des
-- Lebensbalkens um die Balkenhöhe nach unten. Nur Listen, die wirklich darunter liegen.
local shiftState = setmetatable({}, { __mode = "k" }) -- [overlay] = { healthBar, dy, shifted }

local function ShiftAuras(overlay)
	local state = shiftState[overlay]
	if not state then return end
	local plate, healthBar, dy = overlay.plate, state.healthBar, state.dy
	local auras = plate and plate.UnitFrame and plate.UnitFrame.AurasFrame
	if not (auras and healthBar and dy) then return end
	local okBottom, bottom = pcall(healthBar.GetBottom, healthBar)
	bottom = okBottom and Safe(bottom)
	if type(bottom) ~= "number" then return end
	state.shifted = state.shifted or {}
	for _, key in ipairs(AURA_LISTS) do
		local list = auras[key]
		local okTop, top = pcall(function() return list:GetTop() end)
		top = okTop and Safe(top)
		if list and not state.shifted[list] and type(top) == "number" and top <= bottom + 2 then
			local points = {}
			for i = 1, list:GetNumPoints() do points[i] = { list:GetPoint(i) } end
			if pcall(function()
				list:ClearAllPoints()
				for _, pt in ipairs(points) do list:SetPoint(pt[1], pt[2], pt[3], pt[4] or 0, (pt[5] or 0) - dy) end
			end) then
				state.shifted[list] = points
			end
		end
	end
end

local function RestoreAuras(overlay)
	local state = shiftState[overlay]
	if not (state and state.shifted) then return end
	for list, points in pairs(state.shifted) do
		pcall(function()
			list:ClearAllPoints()
			for _, pt in ipairs(points) do list:SetPoint(pt[1], pt[2], pt[3], pt[4] or 0, pt[5] or 0) end
		end)
	end
	state.shifted = nil
end

-- Svens Vorgabe (2026-12-10): solange ein Effekt angezeigt wird, färbt sich Blizzards Lebensbalken
-- des Namensschilds in der Farbe des Kontrollbalkens; danach wieder die vorige Farbe (PlateColor.lua).
local PlateColor = Imbue.PlateColor
local function ClearHealthTint(bar)
	PlateColor.Set(bar, "cc", nil)
end

local function UpdateHealthTint(overlay, healthBar, control, color)
	if overlay.tintBar and overlay.tintBar ~= healthBar then ClearHealthTint(overlay.tintBar) end
	if db().healthTint and control then
		overlay.tintBar = healthBar
		PlateColor.Set(healthBar, "cc", color)
	else
		ClearHealthTint(healthBar)
		overlay.tintBar = nil
	end
end

local function CreateOverlay(parent, plate)
	local overlay = CreateFrame("Frame", nil, parent)
	overlay:Hide()
	overlay.plate = plate

	-- Bereich des Balkens; Apply verankert ihn (Namensschild: unter dem Lebensbalken wie eine
	-- Ressourcenleiste, Zielfenster: auf dem Manabalken).
	local area = CreateFrame("Frame", nil, overlay)
	overlay.area = area
	local useAtlas = plate ~= nil and HasAtlas(BAR_ATLAS)
	if useAtlas and HasAtlas(BAR_BG_ATLAS) then
		local bg = area:CreateTexture(nil, "BACKGROUND")
		bg:SetAtlas(BAR_BG_ATLAS)
		bg:SetPoint("TOPLEFT", -2, 3)
		bg:SetPoint("BOTTOMRIGHT", 6, -7)
		overlay.bg = bg
	end

	-- Darstellung wie in Dotty: zwei Hälften wachsen von links und rechts zur Mitte und treffen sich,
	-- wenn der Effekt endet.
	local function Half(reverse)
		local bar = CreateFrame("StatusBar", nil, area)
		if useAtlas then
			bar:SetStatusBarTexture(BAR_ATLAS)
			local tex = bar:GetStatusBarTexture()
			if tex and tex.SetAtlas then tex:SetAtlas(BAR_ATLAS) end
		else
			local fill = bar:CreateTexture(nil, "ARTWORK")
			fill:SetColorTexture(1, 1, 1, 1)
			bar:SetStatusBarTexture(fill)
		end
		bar:SetReverseFill(reverse)
		return bar
	end
	local left, right = Half(false), Half(true)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMRIGHT", area, "BOTTOM")
	right:SetPoint("TOPLEFT", area, "TOP")
	right:SetPoint("BOTTOMRIGHT")
	overlay.bars = { left, right }
	local bar = left

	local iconFrame = CreateFrame("Frame", nil, overlay)
	overlay.iconFrame = iconFrame
	iconFrame:SetPoint("CENTER", area, "CENTER")
	iconFrame:SetFrameLevel(bar:GetFrameLevel() + 2)
	local border = iconFrame:CreateTexture(nil, "BACKGROUND")
	border:SetPoint("TOPLEFT", -1, 1)
	border:SetPoint("BOTTOMRIGHT", 1, -1)
	border:SetColorTexture(0, 0, 0, 1)
	overlay.border = border
	local icon = iconFrame:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- Standard-Rand der Zaubersymbole abschneiden
	overlay.icon = icon

	local time = iconFrame:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	time:SetPoint("CENTER", iconFrame, "CENTER", 0, 0)
	overlay.time = time

	overlay:SetScript("OnUpdate", OnUpdate)
	if plate then
		overlay:SetScript("OnShow", ShiftAuras)
		overlay:SetScript("OnHide", function(self)
			RestoreAuras(self)
			ClearHealthTint(self.tintBar)
			self.tintBar = nil
		end)
	end
	return overlay
end

-- Zeigt den Effekt am gegebenen Balken (oder versteckt ihn).
-- full: Balken füllt den Balken ganz (Zielfenster-Manabalken), sonst eigene Leiste mit halber
-- Lebensbalkenhöhe direkt unter dem Lebensbalken (Namensschild, wie Blizzards Ressourcenleiste).
local function Apply(overlay, healthBar, control, full)
	if not control then
		overlay:Hide()
		return
	end
	overlay:ClearAllPoints()
	overlay:SetAllPoints(healthBar)
	overlay:SetFrameLevel(healthBar:GetFrameLevel() + 3)
	local okHeight, height = pcall(healthBar.GetHeight, healthBar)
	height = okHeight and Safe(height) or ICON_SIZE
	local area = overlay.area
	area:ClearAllPoints()
	if full then
		area:SetAllPoints(overlay)
	else
		local barHeight = math.max(2, height / 2)
		area:SetPoint("TOPLEFT", healthBar, "BOTTOMLEFT", 0, -BAR_GAP)
		area:SetPoint("TOPRIGHT", healthBar, "BOTTOMRIGHT", 0, -BAR_GAP)
		area:SetHeight(barHeight)
		-- Verschiebung der Auren: Balken, Abstand und der Schatten des Hintergrunds.
		local newShift = barHeight + BAR_GAP + (overlay.bg and 7 or 0)
		local state = shiftState[overlay] or {}
		shiftState[overlay] = state
		if overlay:IsShown() and state.dy ~= newShift then RestoreAuras(overlay) end
		state.healthBar, state.dy = healthBar, newShift
		if overlay:IsShown() then ShiftAuras(overlay) end
	end
	-- Symbol so hoch wie der Lebensbalken (Svens Vorgabe); 1 px Rand bleibt innerhalb.
	local size = math.max(4, math.min(ICON_SIZE, height) - 2)
	overlay.iconFrame:SetSize(size, size)

	overlay.expiration = control.expiration or false
	overlay.duration = control.duration or false
	overlay.timerDriven = false
	if control.durationObject and overlay.bars[1].SetTimerDuration then
		-- ElapsedTime: die Hälften wachsen mit der vergangenen Zeit zur Mitte.
		local direction = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.ElapsedTime or 0
		local interpolation = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate or 0
		overlay.timerDriven = true
		for _, bar in ipairs(overlay.bars) do
			overlay.timerDriven = pcall(bar.SetTimerDuration, bar, control.durationObject, interpolation, direction)
				and overlay.timerDriven
		end
	end
	if not overlay.timerDriven then
		if not control.duration then overlay:Hide() return end
		for _, bar in ipairs(overlay.bars) do bar:SetMinMaxValues(0, control.duration) end
	end
	-- Nur eigene Effekte in der Farbe ihrer Art, fremde in der Farbe "Fremde Effekte" (Svens Vorgabe).
	local color = db().groups[control.own and control.group or "other"].color
	for _, bar in ipairs(overlay.bars) do bar:SetStatusBarColor(unpack(color)) end
	if overlay.plate then UpdateHealthTint(overlay, healthBar, control, color) end
	-- Das Symbol darf auch "secret" sein: SetTexture nimmt es an, ohne dass wir es lesen.
	pcall(overlay.icon.SetTexture, overlay.icon, control.icon)
	overlay.iconFrame:SetShown(control.icon ~= nil)
	overlay.time:SetShown(db().showTime and control.expiration ~= nil)
	OnUpdate(overlay)
	if not overlay.expiration or overlay.expiration > GetTime() then overlay:Show() end
end

function CrowdControl:UpdateUnit(unit)
	local plate = PlateFor(unit)
	if not plate then return end
	local overlay = self.overlays[plate]

	local control
	if not (db().targetOnly and not IsTarget(unit)) and (Hostile(unit) or (self.liveControl and IsTarget(unit))) then
		control = FindControl(unit)
	end
	local healthBar = Imbue:GetNameplateHealthBar(plate)
	if not healthBar then
		Imbue:Debug("CrowdControl: no health bar on nameplate", unit)
		if overlay then overlay:Hide() end
		return
	end
	if control and not overlay then
		overlay = CreateOverlay(plate, plate)
		self.overlays[plate] = overlay
	end
	if overlay then Apply(overlay, healthBar, control) end
end

-- Ebene von TargetFrame selbst (= Ebene seiner Balken und des Porträts), oder nil.
local function TargetFrameLevel()
	local frame = _G.TargetFrame
	local ok, level = pcall(function() return frame:GetFrameLevel() end)
	return ok and type(level) == "number" and level or nil
end

-- Porträt-Anzeige ----------------------------------------------------------
-- Svens Vorgabe: im Zielfenster ersetzt das Effektsymbol das NPC-Bild, darauf die Restzeit.

-- Ersatzsymbol, wenn der Client das Symbol eines fremden Effekts verbirgt (Spielsymbol „Betäubt“).
local FALLBACK_ICON = "Interface\\Icons\\Spell_Frost_Stun"

local function OnPortraitUpdate(frame)
	local obj = frame.durationObject
	if not frame.expiration and obj then
		-- Verborgene Dauer: Restzeit aus dem DurationObject. Ist sie "secret", nimmt
		-- SetFormattedText sie trotzdem an, ohne dass wir die Zahl lesen.
		local okExp, expired = pcall(obj.HasExpired, obj)
		if okExp and Safe(expired) == true then
			frame:Hide()
			return
		end
		local ok, remaining = pcall(obj.GetRemainingDuration, obj)
		if not ok then return end
		local plain = Safe(remaining)
		if type(plain) == "number" then
			frame.time:SetFormattedText(plain < 10 and "%.1f" or "%d", plain)
		else
			pcall(frame.time.SetFormattedText, frame.time, "%.0f", remaining)
		end
		return
	end
	if not frame.expiration then return end
	local remaining = frame.expiration - GetTime()
	if remaining <= 0 then
		frame:Hide()
		return
	end
	frame.time:SetFormattedText(remaining < 10 and "%.1f" or "%d", remaining)
end

-- Svens Vorgabe: das Porträt wird ausgetauscht. Eigene Texturen darüber lagen je nach Client unter
-- dem Porträt (Ebenen von TargetFrame bzw. TargetFrameContainer). Darum bekommt Blizzards eigene
-- Porträt-Textur das Symbol (SetPortraitToTexture, rund) und danach wieder das Bild des Ziels.
-- Nur die Textur ändert sich, kein Frame; Blizzard selbst setzt sie bei jedem Porträt-Update neu.
local function SetPortraitIcon(portrait, icon)
	if SetPortraitToTexture and pcall(SetPortraitToTexture, portrait, icon) then return true end
	return pcall(portrait.SetTexture, portrait, icon)
end

local function RestorePortrait(portrait)
	if not portrait then return end
	if UnitExists("target") and SetPortraitTexture then pcall(SetPortraitTexture, portrait, "target") end
end

-- Abklingzeit eines Zaubers auf einen Cooldown-Frame legen. Neuere Clients liefern ein
-- DurationObject (auch im Kampf ohne Secret-Problem), ältere Start und Dauer.
ShowSpellCooldown = function(cooldown, spellId)
	local api = C_Spell
	if api and api.GetSpellCooldownDuration and cooldown.SetCooldownFromDurationObject then
		local ok, obj = pcall(api.GetSpellCooldownDuration, spellId)
		if ok and obj and pcall(cooldown.SetCooldownFromDurationObject, cooldown, obj) then return true end
	end
	local start, duration
	if api and api.GetSpellCooldown then
		local ok, info = pcall(api.GetSpellCooldown, spellId)
		if ok and type(info) == "table" then start, duration = info.startTime, info.duration end
	elseif GetSpellCooldown then
		local ok, s, d = pcall(GetSpellCooldown, spellId)
		if ok then start, duration = s, d end
	end
	if start == nil or duration == nil then return false end
	local plainDuration = Safe(duration)
	-- Lesbar und 0 (oder nur globale Abklingzeit): kein Wischer.
	if type(plainDuration) == "number" and plainDuration <= 1.5 then return false end
	return pcall(cooldown.SetCooldown, cooldown, start, duration)
end

local RING_DOTS = 36

-- Aktionsleisten-Blitz -------------------------------------------------------
-- Svens Vorgabe: das Symbol des Zaubers in der Aktionsleiste blitzt mit auf. Imbue ändert die
-- Blizzard-Knöpfe nicht, sondern legt einen eigenen grünen Rahmen kurz darüber.
local BUTTON_BARS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
	"MultiBarRightButton", "MultiBarLeftButton" }
local buttonFlashes = {}

local function SpellName(spellId)
	local getName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
	if not getName then return nil end
	local ok, name = pcall(getName, spellId)
	return ok and Safe(name) or nil
end

local function ButtonShowsSpell(button, spellId, name)
	local okAction, action = pcall(function() return button.action end)
	action = okAction and Safe(action)
	if type(action) ~= "number" or not GetActionInfo then return false end
	local ok, kind, id = pcall(GetActionInfo, action)
	if not ok or Safe(kind) ~= "spell" then return false end
	id = Safe(id)
	if id == spellId then return true end
	return name ~= nil and id ~= nil and SpellName(id) == name -- anderer Rang desselben Zaubers
end

-- Retail-Proc-Leuchten nachgebaut (Blizzard_ActionBar/Shared/ActionButtonSpellAlerts.xml und .lua):
-- Atlas UI-HUD-ActionBar-Proc-Start-Flipbook, 6x5 = 30 Bilder in 0,7 s, Rahmen 1,4-fach der
-- Knopfgröße, Startbild 150 px bei 63 px Rahmen. Svens Wunsch: genau diese Spielgrafik.
-- Einmaliges Aufblitzen = nur die Start-Animation, ohne Dauerschleife.
local PROC_ATLAS = "UI-HUD-ActionBar-Proc-Start-Flipbook"

-- Gibt es Blizzards Vorlage im Client, nimmt Imbue sie selbst (gleiche Textur und Animation).
local function CreateBlizzardAlert(button)
	local ok, f = pcall(CreateFrame, "Frame", nil, UIParent, "ActionButtonSpellAlertTemplate")
	if not (ok and f and type(f.ProcStartFlipbook) == "table" and type(f.ProcStartAnim) == "table") then return nil end
	f:SetFrameStrata("HIGH")
	f:Hide()
	-- Nur das einmalige Aufleuchten: nach der Start-Animation ausblenden statt Schleife.
	f.ProcStartAnim:SetScript("OnFinished", function() f:Hide() end)
	f.kind = "template"
	f.Play = function(self)
		local okSize, w, h = pcall(button.GetSize, button)
		w, h = okSize and Safe(w) or 36, okSize and Safe(h) or 36
		if type(w) ~= "number" then w = 36 end
		if type(h) ~= "number" then h = 36 end
		self:SetSize(w * 1.4, h * 1.4)
		if self.ProcLoop then self.ProcLoop:Stop() end
		if self.ProcLoopFlipbook then self.ProcLoopFlipbook:SetAlpha(0) end
		self:Show()
		self.ProcStartAnim:Stop()
		self.ProcStartAnim:Play()
	end
	return f
end

local function CreateProcFlash(button)
	local blizzard = CreateBlizzardAlert(button)
	if blizzard then return blizzard end
	if not (C_Texture and C_Texture.GetAtlasInfo) then return nil end
	local okAtlas, info = pcall(C_Texture.GetAtlasInfo, PROC_ATLAS)
	if not (okAtlas and info) then return nil end
	local f = CreateFrame("Frame", nil, UIParent)
	f:SetFrameStrata("HIGH")
	f:Hide()
	local tex = f:CreateTexture(nil, "OVERLAY")
	tex:SetAtlas(PROC_ATLAS)
	tex:SetPoint("CENTER")
	f.tex = tex
	local anim = f:CreateAnimationGroup()
	local ok = pcall(function()
		local flip = anim:CreateAnimation("FlipBook")
		flip:SetDuration(0.7)
		flip:SetFlipBookRows(6)
		flip:SetFlipBookColumns(5)
		flip:SetFlipBookFrames(30)
		flip:SetFlipBookFrameWidth(0)
		flip:SetFlipBookFrameHeight(0)
	end)
	if not ok then return nil end
	anim:SetScript("OnFinished", function() f:Hide() end)
	f.anim = anim
	f.kind = "atlas"
	f.Play = function(self)
		local okSize, w, h = pcall(button.GetSize, button)
		w, h = okSize and Safe(w) or 36, okSize and Safe(h) or 36
		if type(w) ~= "number" then w = 36 end
		if type(h) ~= "number" then h = 36 end
		self:SetSize(w * 1.4, h * 1.4)
		self.tex:SetSize(w * 1.4 * 150 / 63, h * 1.4 * 150 / 63)
		self:Show()
		self.anim:Stop()
		self.anim:Play()
	end
	return f
end

local function FlashFor(button)
	local f = buttonFlashes[button]
	if not f then
		f = CreateProcFlash(button)
		if f then
			f:ClearAllPoints()
			f:SetPoint("CENTER", button, "CENTER")
			buttonFlashes[button] = f
			return f
		end
	end
	if not f then
		f = CreateFrame("Frame", nil, UIParent)
		f:SetFrameStrata("HIGH")
		f:SetAlpha(0)
		for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 3 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 3 },
			{ "TOPLEFT", "BOTTOMLEFT", 3 }, { "TOPRIGHT", "BOTTOMRIGHT", 3 } }) do
			local edge = f:CreateTexture(nil, "OVERLAY")
			edge:SetColorTexture(0.37, 0.95, 0.45, 1)
			edge:SetPoint(side[1])
			edge:SetPoint(side[2])
			if side[3] then edge:SetWidth(side[3]) else edge:SetHeight(side[4]) end
		end
		local glow = f:CreateTexture(nil, "ARTWORK")
		glow:SetAllPoints()
		glow:SetColorTexture(0.37, 0.95, 0.45, 0.25)
		local anim = f:CreateAnimationGroup()
		local a1 = anim:CreateAnimation("Alpha")
		a1:SetFromAlpha(0) a1:SetToAlpha(1) a1:SetDuration(0.12) a1:SetOrder(1)
		local a2 = anim:CreateAnimation("Alpha")
		a2:SetFromAlpha(1) a2:SetToAlpha(0) a2:SetDuration(0.45) a2:SetOrder(2)
		anim:SetScript("OnFinished", function() f:SetAlpha(0) end)
		f.anim = anim
		-- Rückfall ohne Retail-Atlas: eigener grüner Rahmen.
		f.kind = "frame"
		f.Play = function(self)
			self:SetAlpha(1)
			self.anim:Stop()
			self.anim:Play()
		end
		buttonFlashes[button] = f
	end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
	f:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
	return f
end

-- Gibt die Anzahl der Knöpfe und die genutzte Grafik zurück (für Debug und /imbue flashtest).
local function FlashActionButtons(spellId)
	local name = SpellName(spellId)
	local count, kind = 0, nil
	for _, bar in ipairs(BUTTON_BARS) do
		for i = 1, 12 do
			local button = _G[bar .. i]
			if button and button.IsVisible and button:IsVisible() and ButtonShowsSpell(button, spellId, name) then
				local f = FlashFor(button)
				f:Play()
				count, kind = count + 1, f.kind
			end
		end
	end
	Imbue:Debug("CC flash buttons", spellId, count, kind or "-")
	return count, kind
end

-- Svens Vorgabe: die Aktionsleiste leuchtet immer, wenn ein eigener Kontrollzauber wieder bereit
-- ist (Abklingzeit vorbei und genug Energie), unabhängig vom Effekt. Ein unsichtbarer Cooldown-Frame
-- je Zauber meldet das Ende, auch wenn der Client die Zahlen verbirgt.
local readyWatch = {} -- [spellId] = { cooldown, waiting }

local function WatchReady(spellId)
	local w = readyWatch[spellId]
	if not w then
		local holder = CreateFrame("Frame", nil, UIParent)
		holder:SetSize(1, 1)
		holder:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
		holder:SetAlpha(0)
		local cooldown = CreateFrame("Cooldown", nil, holder, "CooldownFrameTemplate")
		cooldown:SetAllPoints()
		w = { holder = holder, cooldown = cooldown, waiting = false }
		cooldown:SetScript("OnCooldownDone", function()
			Imbue:Debug("CC spell ready", spellId)
			w.waiting = true
			w.holder:Show()
		end)
		holder:SetScript("OnUpdate", function(self)
			if not w.waiting then return end
			if SpellAffordable(spellId) then
				w.waiting = false
				FlashActionButtons(spellId)
			end
		end)
		readyWatch[spellId] = w
	end
	w.waiting = false
	w.holder:Show()
	-- Abklingzeit startet mit dem Zauber; kurz warten, bis der Client sie meldet.
	local function arm()
		if not ShowSpellCooldown(w.cooldown, spellId) then
			Imbue:Debug("CC spell no cooldown", spellId)
		end
	end
	if C_Timer then C_Timer.After(0.1, arm) else arm() end
end

function CrowdControl:OnOwnCast(spellId)
	if KIND_OF[spellId] and db().enabled and db().actionBarFlash and FlashAllowed(spellId) then WatchReady(spellId) end
end

-- /imbue flashtest: lässt alle Knöpfe mit Kontrollzaubern und den Porträt-Ring einmal aufleuchten.

-- Genug Energie/Mana für den Zauber? Unbekannt (API fehlt oder "secret") zählt als ja.
SpellAffordable = function(spellId)
	if not spellId then return false end
	local isUsable = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
	if not isUsable then return true end
	local ok, usable, noPower = pcall(isUsable, spellId)
	if not ok then return true end
	noPower = Safe(noPower)
	usable = Safe(usable)
	if noPower == true then return false end
	return usable ~= false
end

-- Ring-Punkte auf den Rand des Porträts legen (Größe hängt vom Zielfenster ab).
local function LayoutRing(ring, size)
	local radius = size / 2 - 1
	for i, dot in ipairs(ring.dots) do
		local angle = (i - 1) / #ring.dots * 2 * math.pi
		dot:ClearAllPoints()
		dot:SetSize(4, 4)
		dot:SetPoint("CENTER", ring, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
	end
end

local function CreatePortrait()
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:Hide()
	-- Svens Vorgabe (Mockup A): runder Uhr-Wischer über dem Porträt, läuft mit der Restdauer
	-- des Stuns ab und verschwindet mit ihm. Rund über die Porträt-Alphamaske als Wischer-Textur.
	local cooldown = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
	cooldown:SetAllPoints()
	pcall(cooldown.SetSwipeTexture, cooldown, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
	pcall(cooldown.SetSwipeColor, cooldown, 0, 0, 0, 0.6)
	pcall(cooldown.SetDrawEdge, cooldown, false)
	pcall(cooldown.SetDrawBling, cooldown, false)
	pcall(cooldown.SetHideCountdownNumbers, cooldown, true)
	frame.cooldown = cooldown

	-- Svens Vorgabe: ist die Abklingzeit fertig, während der Effekt noch läuft, blitzt der Rahmen
	-- einmal kurz grün auf. Eigener Ring aus kleinen Quadraten (keine Grafikdatei).
	local ring = CreateFrame("Frame", nil, frame)
	ring:SetAllPoints()
	ring:SetAlpha(0)
	ring.dots = {}
	for i = 1, RING_DOTS do
		local dot = ring:CreateTexture(nil, "OVERLAY")
		dot:SetColorTexture(0.37, 0.95, 0.45, 1)
		ring.dots[i] = dot
	end
	local flash = ring:CreateAnimationGroup()
	local fadeIn = flash:CreateAnimation("Alpha")
	fadeIn:SetFromAlpha(0) fadeIn:SetToAlpha(1) fadeIn:SetDuration(0.12) fadeIn:SetOrder(1)
	local fadeOut = flash:CreateAnimation("Alpha")
	fadeOut:SetFromAlpha(1) fadeOut:SetToAlpha(0) fadeOut:SetDuration(0.45) fadeOut:SetOrder(2)
	flash:SetScript("OnFinished", function() ring:SetAlpha(0) end)
	ring.flash = flash
	frame.ring = ring
	-- Und nur, wenn genug Energie für den Zauber da ist (Svens Vorgabe); sonst wartet der Blitz,
	-- bis sie reicht, solange der Effekt noch läuft.
	frame.TryFlash = function(self)
		if not (self.flashPending and self:IsShown()) then return end
		if not (db().portraitFlash and FlashAllowed(self.spellId)) then self.flashPending = false return end
		if not SpellAffordable(self.spellId) then return end
		self.flashPending = false
		ring:SetAlpha(1)
		flash:Stop()
		flash:Play()
	end
	cooldown:SetScript("OnCooldownDone", function()
		Imbue:Debug("CC cooldown done", frame.spellId, frame.cooldownActive and "during effect" or "-")
		frame.flashPending = frame.cooldownActive
		frame.cooldownActive = false
		frame:TryFlash()
	end)
	frame.cooldownActive, frame.flashPending, frame.spellId = false, false, false
	-- Die Restzeit liegt in einem eigenen Frame über dem Wischer.
	local top = CreateFrame("Frame", nil, frame)
	top:SetAllPoints()
	frame.top = top
	local time = top:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	time:SetPoint("CENTER")
	time:SetTextColor(1, 1, 1)
	-- Svens Vorgabe: große Zahl; die Schriftgröße setzt UpdatePortrait passend zum Porträt.
	frame.fontFile = time:GetFont()
	frame.time = time
	frame.reapply, frame.portrait, frame.iconValue = 0, false, false
	frame:SetScript("OnUpdate", function(self, elapsed)
		-- Blizzard setzt das Porträt bei Updates zurück: regelmäßig erneut tauschen.
		self.reapply = (self.reapply or 0) + (elapsed or 0)
		if self.reapply > 0.2 and self.portrait and self.iconValue then
			self.reapply = 0
			SetPortraitIcon(self.portrait, self.iconValue)
		end
		OnPortraitUpdate(self)
		if self.flashPending then self:TryFlash() end
	end)
	frame:SetScript("OnHide", function(self)
		self.cooldownActive, self.flashPending = false, false
		pcall(self.cooldown.Clear, self.cooldown)
		RestorePortrait(self.portrait)
	end)
	return frame
end

-- Test aus den Optionen und /imbue flashtest (Svens Wunsch): alle eingeschalteten Schurken-
-- Kontrollzauber in der Aktionsleiste und der Porträt-Ring leuchten einmal auf.
function CrowdControl:TestFlash()
	local total, kinds = 0, {}
	if db().actionBarFlash then
		for _, entry in ipairs(ROGUE_CC) do
			if db().flashSpells[entry.base] ~= false then
				local count, kind = FlashActionButtons(entry.base) -- Name deckt alle Ränge ab
				total = total + count
				if kind then kinds[kind] = true end
			end
		end
	end
	local used = {}
	for kind in pairs(kinds) do used[#used + 1] = kind end
	Imbue:Print(("flashtest: %d %s (%s)"):format(total, L["buttons"], #used > 0 and table.concat(used, ", ") or "-"))
	self:TestPortraitFlash()
	-- Offene Vorschau in den Optionen leuchtet mit.
	for preview in pairs(self.previews) do
		if preview.Flash then preview:Flash() end
	end
end

-- Ring am Porträt testen: braucht ein Ziel (sonst ist das Zielfenster unsichtbar).
function CrowdControl:TestPortraitFlash()
	if not (db().portraitFlash and db().targetFrame and db().portrait) then return end
	local portrait = Imbue:GetTargetFramePortrait()
	if not portrait or not UnitExists("target") then
		-- Mit offener Vorschau blitzt deren Porträt; dann kein Hinweis nötig.
		if not next(self.previews) then Imbue:Print(L["Select a target to test the portrait flash."]) end
		return
	end
	if not self.portrait then self.portrait = CreatePortrait() end
	local frame = self.portrait
	local ring = frame.ring
	if not frame:IsShown() then
		-- Nur der Ring: Porträt bleibt, wie es ist.
		frame.iconValue, frame.portrait = false, false
		frame.expiration, frame.durationObject = false, nil
		frame.time:Hide()
		frame:SetParent(portrait:GetParent() or UIParent)
		frame:ClearAllPoints()
		frame:SetAllPoints(portrait)
		local okSize, size = pcall(portrait.GetHeight, portrait)
		size = okSize and Safe(size)
		if type(size) ~= "number" or size <= 0 then size = 64 end
		LayoutRing(ring, size)
		frame:Show()
		if C_Timer then C_Timer.After(0.8, function() if not frame.portrait then frame:Hide() end end) end
	end
	ring:SetAlpha(1)
	ring.flash:Stop()
	ring.flash:Play()
end

-- Vorschau in den Optionen (Preview.lua) ---------------------------------------
-- Dieselben Bausteine wie im Spiel: Kontrollbalken mit Blizzards Ressourcenleisten-Grafik,
-- Aufleuchten mit Blizzards Vorlage, Ring aus Punkten.
local PREVIEW_PLATE = {} -- Kein echtes Namensschild: Auren werden nicht verschoben.
CrowdControl.previews = setmetatable({}, { __mode = "k" })

-- onPlate: true = Namensschild-Leiste ohne Auren, Tabelle = echtes (Vorschau-)Namensschild, dessen Auren rutschen.
function CrowdControl:CreatePreviewBar(parent, onPlate)
	if type(onPlate) == "table" then return CreateOverlay(parent, onPlate) end
	return CreateOverlay(parent, onPlate and PREVIEW_PLATE or nil)
end

function CrowdControl:ApplyPreviewBar(overlay, bar, control, full)
	Apply(overlay, bar, control, full)
end

function CrowdControl:FlashPreviewButton(button)
	local f = FlashFor(button)
	if not (f and f.Play) then return end
	-- Über dem Optionsfenster zeichnen, sonst läge das Leuchten darunter.
	f:SetFrameStrata("TOOLTIP")
	f:Play()
end

function CrowdControl.LayoutPreviewRing(ring, size)
	LayoutRing(ring, size)
end

function CrowdControl:GetGroupColor(group)
	return unpack(db().groups[group].color)
end

function CrowdControl:GetSettings()
	return db()
end

function CrowdControl:UpdatePortrait(control)
	local portrait = db().portrait and control and Imbue:GetTargetFramePortrait()
	if portrait and not self.portrait then self.portrait = CreatePortrait() end
	local frame = self.portrait
	if not frame then return end
	if not portrait then
		frame:Hide()
		return
	end
	frame:SetParent(portrait:GetParent() or UIParent)
	frame:ClearAllPoints()
	frame:SetAllPoints(portrait)
	local parent = frame:GetParent()
	local okLevel, level = pcall(function() return parent:GetFrameLevel() end)
	if okLevel and type(level) == "number" then
		frame:SetFrameLevel(level + 5)
		frame.cooldown:SetFrameLevel(level + 6)
		frame.top:SetFrameLevel(level + 7)
		frame.ring:SetFrameLevel(level + 8)
	end
	frame.portrait = portrait
	local okSize, size = pcall(portrait.GetHeight, portrait)
	size = okSize and Safe(size)
	if type(size) ~= "number" or size <= 0 then size = 64 end
	if type(frame.fontFile) == "string" then
		pcall(frame.time.SetFont, frame.time, frame.fontFile, math.max(14, math.floor(size * 0.42)), "THICKOUTLINE")
	end
	-- Fremde Effekte im Kampf: Symbol oft verborgen, dann das Ersatzsymbol (vorher blieb das Porträt).
	frame.iconValue = control.icon or FALLBACK_ICON
	if not SetPortraitIcon(portrait, frame.iconValue) then
		frame.iconValue = FALLBACK_ICON
		SetPortraitIcon(portrait, FALLBACK_ICON)
	end
	frame.expiration = control.expiration or false
	-- Restzeit selbst zeichnen, auch bei verborgener Dauer (die Cooldown-Zahlen des Spiels sind
	-- standardmäßig aus, darum fehlte dort bisher die Zeit).
	frame.durationObject = not control.expiration and control.durationObject or nil
	frame.time:SetText("")
	frame.time:SetShown(control.expiration ~= nil or frame.durationObject ~= nil)
	-- Uhr-Wischer (Svens Vorgabe): Abklingzeit des eigenen Zaubers, nicht die Dauer des Effekts.
	-- Sichtbar nur, solange der Effekt läuft; fremde Effekte haben keinen eigenen Zauber.
	local cooldown = frame.cooldown
	LayoutRing(frame.ring, size)
	if frame.spellId ~= control.spellId then frame.flashPending = false end
	frame.spellId = control.spellId or false
	if control.own and control.spellId and ShowSpellCooldown(cooldown, control.spellId) then
		frame.cooldownActive = true
	else
		frame.cooldownActive = false
		pcall(cooldown.Clear, cooldown)
	end
	OnPortraitUpdate(frame)
	if not frame.expiration or frame.expiration > GetTime() then frame:Show() end
end

-- Zielfenster: Svens Vorgabe ist der Energie-/Manabalken, voll ausgefüllt; Lebensbalken nur als Rückfall.
-- Svens Vorgabe: hat der Gegner Mana/Energie, überblendet der Kontrollbalken den Manabalken.
-- Unser Balken liegt (hinter dem Rahmen) auf derselben Ebene wie der Manabalken und verliert dort
-- gegen dessen Füllung. Darum wird nur die Füllung (Textur) ausgeblendet und danach zurückgesetzt.
local function DimManaFill(overlay, manaBar)
	local okTex, tex = pcall(function() return manaBar:GetStatusBarTexture() end)
	if not (okTex and tex and tex.SetAlpha) then return end
	if overlay.dimmed ~= tex then
		if overlay.dimmed then pcall(overlay.dimmed.SetAlpha, overlay.dimmed, 1) end
		overlay.dimmed = tex
	end
	pcall(tex.SetAlpha, tex, 0)
end

local function RestoreManaFill(overlay)
	if overlay.dimmed then pcall(overlay.dimmed.SetAlpha, overlay.dimmed, 1) end
	overlay.dimmed = false
end

function CrowdControl:UpdateTargetFrame()
	local manaBar = db().targetFrame and Imbue:GetTargetFrameManaBar()
	local healthBar = manaBar or (db().targetFrame and Imbue:GetTargetFrameHealthBar())
	local control = healthBar and UnitExists("target") and (Hostile("target") or self.liveControl) and FindControl("target", true)
	if control and not self.targetOverlay then
		-- Am Zielfenster selbst hängen, nur am Balken verankert: NPCs ohne Energie haben einen
		-- versteckten Manabalken, ein Kind davon wäre mit versteckt.
		self.targetOverlay = CreateOverlay(_G.TargetFrame or UIParent)
		self.targetOverlay.dimmed = false
		self.targetOverlay:SetScript("OnHide", RestoreManaFill)
	end
	if self.targetOverlay then
		if control then
			Apply(self.targetOverlay, healthBar, control, manaBar ~= nil)
			-- Svens Vorgabe: unsere Balken hinter dem Rahmen. Blizzard (TargetFrame.xml): Lebens-/
			-- Manabalken haben useParentLevel, der Rahmen (TextureFrame) liegt eine Ebene darüber.
			-- Nur unsere eigenen Frames werden verschoben, Blizzard-Frames bleiben unberührt.
			local level = TargetFrameLevel()
			if level then
				local o = self.targetOverlay
				o:SetFrameLevel(level)
				for _, bar in ipairs(o.bars) do bar:SetFrameLevel(level) end
				o.iconFrame:SetFrameLevel(level)
			end
			if Imbue:IsDebug() then
				local okShown, shown = pcall(healthBar.IsShown, healthBar)
				local okH, h = pcall(healthBar.GetHeight, healthBar)
				Imbue:Debug("CrowdControl: target bar", manaBar and "mana" or "health",
					"shown", okShown and tostring(Safe(shown)) or "?", "height", okH and tostring(Safe(h)) or "?")
			end
			if manaBar and self.targetOverlay:IsShown() then
				DimManaFill(self.targetOverlay, manaBar)
			else
				RestoreManaFill(self.targetOverlay)
			end
			-- Symbol mittig im Restdauerbalken auch dann, wenn es zusätzlich im Porträt steht
			-- (Sven 2026-12-08: fehlte z. B. bei Kopfnuss).
		else
			self.targetOverlay:Hide()
		end
	end
	self:UpdatePortrait(control or nil)
end

-- Live-Vorschau (Svens Wunsch): Solange die Seite „Kontrolleffekte“ offen ist, zeigen auch die
-- echten Frames im Spiel (Zielfenster, Porträt, Namensschild des Ziels) den erfundenen Effekt der
-- Vorschau. Gilt für jedes aktuelle Ziel, auch freundliche. nil beendet die Vorschau.
function CrowdControl:SetLiveControl(control)
	if self.liveControl == control then return end
	self.liveControl = control or nil
	if self:IsEnabled() then self:UpdateForUnit("target") end
end

-- Einheiten-Token eines Namensschilds. Forever-Schilder haben teils kein namePlateUnitToken, nur
-- UnitFrame.unit; ohne diesen Rückfall wurde das Schild bei Effekten ohne Aura (Tritt-Sperre) nie neu gezeichnet.
local function PlateToken(plate)
	if not plate then return nil end
	local token = Safe(plate.namePlateUnitToken)
	if type(token) ~= "string" and plate.UnitFrame then token = Safe(plate.UnitFrame.unit) end
	return type(token) == "string" and token or nil
end

-- Namensschild-Token des Ziels: direkt, sonst per GUID unter allen sichtbaren Schildern gesucht.
local function TargetPlateToken()
	local token = PlateToken(PlateFor("target"))
	if token then return token end
	local key = KeyFor("target")
	if not (key and C_NamePlate and C_NamePlate.GetNamePlates) then return nil end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local unit = PlateToken(plate)
		if unit and KeyFor(unit) == key then return unit end
	end
end

-- Nach einem eigenen Zauber oder Treffer: Zielfenster und das passende Namensschild neu zeichnen.
function CrowdControl:UpdateForUnit(unit)
	if IsTarget(unit) then
		self:UpdateTargetFrame()
		local token = TargetPlateToken()
		if token and token ~= unit then self:UpdateUnit(token) end
	end
	if type(unit) == "string" and unit:match("^nameplate%d+$") then self:UpdateUnit(unit) end
end

function CrowdControl:UpdateAll()
	if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local unit = PlateToken(plate)
		if unit then self:UpdateUnit(unit) end
	end
end

-- Events --------------------------------------------------------------------

local EVENTS = { "UNIT_AURA", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
	"UNIT_SPELLCAST_SUCCEEDED", "UNIT_COMBAT", "UNIT_SPELLCAST_SENT", "UNIT_HEALTH", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP" }

function CrowdControl:OnEvent(event, unit, ...)
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		local _, spellId = ...
		self:OnSpellCast(unit, spellId)
		return
	elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
		self:OnEnemyCast(unit)
		return
	elseif event == "UNIT_COMBAT" then
		self:OnCombat(unit, (...))
		return
	elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
		local _, _, interruptedBy = ...
		self:OnInterrupted(unit, interruptedBy)
		return
	elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		local _, _, interruptedBy = ...
		self:OnChannelStop(unit, interruptedBy)
		return
	elseif event == "UNIT_SPELLCAST_SENT" then
		local _, _, spellId = ...
		self:OnSpellSent(unit, spellId)
		return
	elseif event == "UNIT_HEALTH" then
		-- Nur für den Tod des Ziels interessant (Anzeige ausblenden).
		if unit == "target" then
			local ok, dead = pcall(UnitIsDead, "target")
			if ok and Safe(dead) then self:UpdateForUnit("target") end
		end
		return
	end
	if event == "PLAYER_TARGET_CHANGED" then
		self:UpdateTargetFrame()
		if db().targetOnly then self:UpdateAll() end
		return
	end
	if unit == "target" then
		self:UpdateTargetFrame()
		return
	end
	if type(unit) ~= "string" or not unit:match("^nameplate%d+$") then return end
	if event == "NAME_PLATE_UNIT_REMOVED" then
		-- Namensschilder werden recycelt: Overlay sofort verstecken.
		local plate = PlateFor(unit)
		local overlay = plate and self.overlays[plate]
		if overlay then overlay:Hide() end
		return
	end
	self:UpdateUnit(unit)
end

function CrowdControl:OnInitialize()
	self:SetEnabledState(db().enabled and DRList ~= nil and C_NamePlate ~= nil)
	Imbue.db.RegisterCallback(self, "OnProfileChanged", "Refresh")
	Imbue.db.RegisterCallback(self, "OnProfileCopied", "Refresh")
	Imbue.db.RegisterCallback(self, "OnProfileReset", "Refresh")
end

function CrowdControl:OnEnable()
	if not self.eventFrame then
		self.eventFrame = CreateFrame("Frame")
		self.eventFrame:SetScript("OnEvent", function(_, ...) self:OnEvent(...) end)
	end
	for _, event in ipairs(EVENTS) do
		if not pcall(self.eventFrame.RegisterEvent, self.eventFrame, event) then
			Imbue:Debug("CrowdControl: event unavailable", event)
		end
	end
	self:UpdateAll()
	self:UpdateTargetFrame()
end

function CrowdControl:OnDisable()
	if self.eventFrame then self.eventFrame:UnregisterAllEvents() end
	for _, overlay in pairs(self.overlays) do overlay:Hide() end
	if self.targetOverlay then self.targetOverlay:Hide() end
end

function CrowdControl:Refresh()
	if db().enabled and DRList then
		self:Enable()
		self:UpdateAll()
		self:UpdateTargetFrame()
	else
		self:Disable()
	end
end

-- Diagnose-Hilfe für /imbue diag.
function CrowdControl:GetDiagnostics()
	return DRList and DRList.gameExpansion or nil
end

-- Optionen ------------------------------------------------------------------

-- Svens Vorgabe: bei den Farben nur Effekte, die ein Schurke selbst auslöst; Namen kommen aus
-- dem Client (lokalisiert). Blenden zählt in Classic laut DRList als Furcht, Tritt bringt mit
-- Talent zum Schweigen, Verkrüppelndes Gift verlangsamt.
local ROGUE_GROUPS = {
	{ group = "stun", spells = { 1833, 408 } },
	{ group = "incapacitate", spells = { 1776, 6770 } },
	{ group = "fear", spells = { 2094 } },
	{ group = "silence", spells = { 1766 } },
	{ group = "slow", spells = { 3409 } },
}
-- Symbol, mit dem die Vorschau eine Art zeigt.
CrowdControl.PREVIEW_SPELL = { stun = 1833, incapacitate = 1776, fear = 2094, silence = 1766, slow = 3409 }
CrowdControl.previewGroup = "stun"

local function GroupLabel(entry)
	local names = {}
	for _, id in ipairs(entry.spells) do names[#names + 1] = SpellName(id) or tostring(id) end
	local list = table.concat(names, ", ")
	if entry.talent then list = list .. " (" .. L["talent"] .. ")" end
	return ("%s  |cffa9a08a%s|r"):format(L["CC_" .. entry.group], list)
end

local function GroupColorOption(entry, order)
	local group = entry.group
	return {
		type = "color",
		name = function() return GroupLabel(entry) end,
		hasAlpha = true,
		width = 1.8,
		order = order,
		disabled = function() return not db().enabled or not db().groups[group].enabled end,
		get = function() return unpack(db().groups[group].color) end,
		set = function(_, r, g, b, a)
			db().groups[group].color = { r, g, b, a }
			CrowdControl.previewGroup = group
			CrowdControl:Refresh()
		end,
	}
end

local function GroupToggleOption(group, order)
	return {
		type = "toggle",
		name = "",
		desc = L["CC_GROUP_TOGGLE"],
		width = 0.2,
		order = order,
		disabled = function() return not db().enabled end,
		get = function() return db().groups[group].enabled end,
		set = function(_, value)
			db().groups[group].enabled = value
			CrowdControl.previewGroup = group
			CrowdControl:Refresh()
		end,
	}
end

local ccArgs = {
	preview = {
		type = "description",
		dialogControl = "ImbuePreview",
		name = "cc",
		order = 0,
	},
	gameSettings = {
		type = "description",
		name = function() return Imbue:DescribeNameplateSettings() end,
		fontSize = "small",
		order = 0.5,
	},
	showHeader = { type = "header", name = L["Show on"], order = 1 },
	enabled = {
		type = "toggle",
		name = L["Show crowd control on nameplates"],
		desc = L["CC_DESC"],
		width = "full",
		order = 1.1,
		get = function() return db().enabled end,
		set = function(_, value) db().enabled = value; CrowdControl:Refresh() end,
	},
	targetOnly = {
		type = "toggle",
		name = L["Current target only"],
		order = 2,
		disabled = function() return not db().enabled end,
		get = function() return db().targetOnly end,
		set = function(_, value) db().targetOnly = value; CrowdControl:Refresh() end,
	},
	showTime = {
		type = "toggle",
		name = L["Show remaining seconds on icon"],
		order = 2.1,
		disabled = function() return not db().enabled end,
		get = function() return db().showTime end,
		set = function(_, value) db().showTime = value; CrowdControl:Refresh() end,
	},
	healthTint = {
		type = "toggle",
		name = L["Health bar in effect colour"],
		desc = L["CC_HEALTH_TINT_DESC"],
		width = "full",
		order = 2.2,
		disabled = function() return not db().enabled end,
		get = function() return db().healthTint end,
		set = function(_, value) db().healthTint = value; CrowdControl:Refresh() end,
	},
	questPlates = {
		type = "toggle",
		name = L["Quest enemies in colour"],
		desc = L["QUEST_PLATES_DESC"],
		order = 2.3,
		get = function() return Imbue.db.profile.questPlates.enabled end,
		set = function(_, value)
			Imbue.db.profile.questPlates.enabled = value
			PlateColor.UpdateQuestPlates()
		end,
	},
	questPlatesColor = {
		type = "color",
		name = L["Colour"],
		order = 2.31,
		disabled = function() return not Imbue.db.profile.questPlates.enabled end,
		get = function() return unpack(Imbue.db.profile.questPlates.color) end,
		set = function(_, r, g, b)
			Imbue.db.profile.questPlates.color = { r, g, b, 1 }
			PlateColor.UpdateQuestPlates()
		end,
	},
	targetFrame = {
		type = "toggle",
		name = L["Also on target frame"],
		desc = L["CC_TARGETFRAME_DESC"],
		order = 2.5,
		disabled = function() return not db().enabled end,
		get = function() return db().targetFrame end,
		set = function(_, value) db().targetFrame = value; CrowdControl:Refresh() end,
	},
	portrait = {
		type = "toggle",
		name = L["Icon in target frame portrait"],
		desc = L["CC_PORTRAIT_DESC"],
		order = 2.6,
		disabled = function() return not (db().enabled and db().targetFrame) end,
		get = function() return db().portrait end,
		set = function(_, value) db().portrait = value; CrowdControl:Refresh() end,
	},
	flashHeader = { type = "header", name = L["Flash when ready"], order = 2.65 },
	actionBarFlash = {
		type = "toggle",
		name = L["Action bar flash when ready"],
		desc = L["CC_ACTIONBAR_FLASH_DESC"],
		width = "full",
		order = 2.7,
		disabled = function() return not db().enabled end,
		get = function() return db().actionBarFlash end,
		set = function(_, value) db().actionBarFlash = value end,
	},
	portraitFlash = {
		type = "toggle",
		name = L["Portrait flash when ready"],
		desc = L["CC_PORTRAIT_FLASH_DESC"],
		width = "full",
		order = 2.8,
		disabled = function() return not (db().enabled and db().targetFrame and db().portrait) end,
		get = function() return db().portraitFlash end,
		set = function(_, value) db().portraitFlash = value end,
	},
	flashSpellsHeader = { type = "description", name = L["Flash for these spells:"], width = "full", order = 2.85 },
	flashLegend = { type = "description", name = L["CC_FLASH_LEGEND"], fontSize = "small", width = "full", order = 2.88 },
	flashTest = {
		type = "execute",
		name = L["Test flash"],
		desc = L["CC_FLASH_TEST_DESC"],
		order = 2.89,
		disabled = function() return not (db().enabled and (db().actionBarFlash or db().portraitFlash)) end,
		func = function() CrowdControl:TestFlash() end,
	},
	colorsHeader = { type = "header", name = L["Colors"], order = 10 },
}
-- Svens Vorgabe: statt Haken die Zaubersymbole. An = normal, aus = graues Symbol mit roter Schrift,
-- nicht gelernt = halb durchsichtiges Symbol mit dunkler Schrift; Klick ohne Wirkung, Tooltip „Noch nicht gelernt“. Eigenes AceGUI-Widget auf Basis von "Icon"; der Zustand reist als
-- Anhang "|on", "|off" oder "|missing" am Bildpfad mit, weil AceConfigDialog nur Bild und Größe weitergibt.
local AceGUI = LibStub("AceGUI-3.0", true)
local SPELL_ICON_WIDGET = "ImbueSpellIcon"
if AceGUI then
	local function ApplyState(widget)
		local image, label, state = widget.image, widget.label, widget.spellState or "on"
		image:SetDesaturated(state ~= "on")
		if state == "missing" then
			-- Nicht gelernt: Symbol halb durchsichtig, Schrift dunkel.
			image:SetVertexColor(0.6, 0.6, 0.6, 0.5)
			label:SetTextColor(0.4, 0.4, 0.4)
		elseif state == "off" then
			-- Ausgeschaltet: graues Symbol, rote Schrift.
			image:SetVertexColor(0.8, 0.8, 0.8, 1)
			label:SetTextColor(1, 0.25, 0.25)
		else
			image:SetVertexColor(1, 1, 1, 1)
			label:SetTextColor(1, 1, 1)
		end
	end
	AceGUI:RegisterWidgetType(SPELL_ICON_WIDGET, function()
		local widget = AceGUI:Create("Icon")
		widget.type = SPELL_ICON_WIDGET
		local baseSetImage, baseSetDisabled = widget.SetImage, widget.SetDisabled
		widget.SetImage = function(self, image, ...)
			local path, state = tostring(image):match("^(.-)|(%a+)$")
			self.spellState = state or "on"
			baseSetImage(self, tonumber(path or image) or path or image, ...)
			ApplyState(self)
		end
		widget.SetDisabled = function(self, disabled)
			baseSetDisabled(self, disabled)
			ApplyState(self)
		end
		return widget
	end, 1)
end

-- Kennt der Spieler irgendeinen Rang dieses Zaubers?
local function KnowsAnyRank(entry)
	local known = IsPlayerSpell or IsSpellKnown
	if not known then return true end
	for _, id in ipairs(entry.ranks) do
		local ok, value = pcall(known, id)
		if ok and Safe(value) then return true end
	end
	return false
end

local function SpellState(entry)
	if not KnowsAnyRank(entry) then return "missing" end
	return db().flashSpells[entry.base] ~= false and "on" or "off"
end

for i, entry in ipairs(ROGUE_CC) do
	local base = entry.base
	ccArgs["flashSpell" .. base] = {
		type = "execute",
		dialogControl = AceGUI and SPELL_ICON_WIDGET or nil,
		name = function() return SpellName(base) or tostring(base) end,
		desc = function()
			local state = SpellState(entry)
			return state == "missing" and L["Not learned yet"] or (state == "on" and L["Click to turn off"] or L["Click to turn on"])
		end,
		image = function() return (tostring(SpellIcon(base) or 134400)) .. "|" .. SpellState(entry) end,
		imageWidth = 32,
		imageHeight = 32,
		width = 0.5,
		order = 2.86 + i * 0.001,
		-- Nicht gelernt bleibt aktiv (sonst kein Tooltip), der Klick tut dann nichts.
		disabled = function() return not (db().enabled and (db().actionBarFlash or db().portraitFlash)) end,
		func = function()
			if SpellState(entry) == "missing" then return end
			db().flashSpells[base] = db().flashSpells[base] == false
			Imbue:RefreshOptions()
		end,
	}
end

for i, entry in ipairs(ROGUE_GROUPS) do
	ccArgs[entry.group .. "Toggle"] = GroupToggleOption(entry.group, 10 + i * 2)
	ccArgs[entry.group .. "Color"] = GroupColorOption(entry, 11 + i * 2)
	ccArgs[entry.group .. "Break"] = { type = "description", name = "", width = "full", order = 11.5 + i * 2 }
end

Imbue.optionPages.crowdControl = {
	type = "group",
	name = L["Crowd control"],
	order = 20,
	-- Für die Übersicht: an/aus und Kurzbeschreibung (arg, weil AceConfig keine eigenen Schlüssel erlaubt).
	arg = {
		status = function() return db().enabled end,
		summary = function() return L["CC_SUMMARY"] end,
		icon = "Interface\\Icons\\Ability_CheapShot", color = "b06cff",
		setStatus = function(value) db().enabled = value; CrowdControl:Refresh() end,
	},
	args = ccArgs,
}
