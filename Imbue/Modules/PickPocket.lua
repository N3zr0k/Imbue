local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Taschendiebstahl-Statistik nach Svens Mockup (Canvas, Artboards TD-*): zählt Versuche, Erfolge,
-- leere Taschen und Entdeckungen, Gold und Beute je Gegnerart und Zone. Zeiträume Sitzung,
-- Charakter und Konto. Anzeige: Optionsseite, Statistikfenster, Chatzeilen, Seite im Berufsfenster
-- über das Minimap-Symbol (PickPocketUI.lua).
local PickPocket = Imbue:NewModule("PickPocket")

local PICK_POCKET = 921
-- Schlossknacken (Sven 2026-12-08): eigene Statistik, im Berufsfenster per Filter wählbar.
local PICK_LOCK = 1804
local THIEVES_TOOLS = 5060
-- Truhen in der Welt: Beute zählt zum Schlossknacken, wenn sie so kurz nach dem Knacken geöffnet wird.
local LOCK_WINDOW = 120
-- Classic-Schließkassetten: Wert entsteht erst beim Öffnen, darum eigener Posten statt Händlerwert.
local JUNKBOXES = { [16882] = true, [16883] = true, [16884] = true, [16885] = true }
-- Verschlossene Kassetten und Kisten aus Classic; ihre Beute zählt beim Öffnen zum Schlossknacken,
-- auch wenn ein anderer sie geknackt hat. Eigene geknackte Gegenstände erkennt Imbue zusätzlich am Namen.
local LOCKBOXES = {
	[4632] = true, [4633] = true, [4634] = true, [4636] = true, [4637] = true, [4638] = true,
	[5758] = true, [5759] = true, [5760] = true, [6354] = true, [6355] = true,
	[13875] = true, [13918] = true,
	[16882] = true, [16883] = true, [16884] = true, [16885] = true,
}
-- Ohne Beutefenster in dieser Zeit gilt ein Versuch als leer.
local PENDING_TIMEOUT = 3

Imbue.defaults.profile.pickPocket = {
	enabled = true,
	window = true,
	stealthOnly = false,
	compact = false,
	scale = 1,
	bgAlpha = 0.75,  -- Deckkraft des Hintergrunds, Schrift bleibt voll lesbar
	border = true,
	chat = true,
	chatFail = true,
	summaryEvery = 25,
	-- Filter oben rechts auf der Seite im Berufsfenster (Mehrfachauswahl).
	sources = { pickpocket = true, lockpick = true },
	minimap = { hide = false, angle = 200 },
	-- Truhen in der Welt als Punkte auf Minimap und Weltkarte (Sven 2026-12-19), je abschaltbar.
	boxMap = true,
	boxWorldMap = true,
}
-- Konto-Werte liegen global, damit die Summe über alle Charaktere ohne Login je Charakter klappt.
-- boxSpots: Truhen in der Welt je Karte; npcBoxes: gestohlene Kassetten je NPC-ID. Beides kontoweit.
Imbue.defaults.global.pickPocket = { chars = {}, robbed = {}, boxSpots = {}, npcBoxes = {} }

local function db()
	return Imbue.db.profile.pickPocket
end
PickPocket.db = db

local IsRogue, Safe = Imbue.IsRogue, Imbue.Safe
PickPocket.IsRogue = IsRogue
PickPocket.JUNKBOXES = JUNKBOXES

-- Zahlen und Geld --------------------------------------------------------------

local function FormatNumber(n)
	local s = tostring(math.floor(n or 0))
	local sep = L["THOUSANDS_SEP"]
	local out = s:reverse():gsub("(%d%d%d)", "%1" .. sep):reverse()
	if out:sub(1, #sep) == sep then out = out:sub(#sep + 1) end
	return out
end
PickPocket.FormatNumber = FormatNumber

-- Münzsymbole wie in Blizzards Geldanzeige (Svens Wunsch statt g/s/k). Zahl ohne führende Nullen
-- bei der größten Münze, darunter zweistellig wie im Spiel.
local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
local GOLD, SILVER, COPPER = COIN:format("Gold"), COIN:format("Silver"), COIN:format("Copper")

local function FormatMoney(copper, short)
	copper = math.floor(copper or 0)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. GOLD end
	if g > 0 or s > 0 then parts[#parts + 1] = (g > 0 and ("%02d"):format(s) or s) .. SILVER end
	-- Kurzform (Tabellen, Gold je Stunde): ab einem Gold keine Kupfer mehr.
	if not (short and g > 0) then parts[#parts + 1] = ((g > 0 or s > 0) and ("%02d"):format(c) or c) .. COPPER end
	return table.concat(parts, " ")
end
PickPocket.FormatMoney = FormatMoney

local function FormatDuration(seconds)
	seconds = math.floor(seconds or 0)
	return ("%d:%02d h"):format(math.floor(seconds / 3600), math.floor(seconds / 60) % 60)
end
PickPocket.FormatDuration = FormatDuration

-- Statistik-Tabellen -----------------------------------------------------------

local function NewStats()
	return {
		attempts = 0, success = 0, empty = 0, detected = 0, failed = 0,
		money = 0, items = 0, itemValue = 0, boxes = 0, stealth = 0,
		since = time(),
		day = date("%Y-%m-%d"),
		loot = {}, mobs = {}, zones = {},
	}
end
PickPocket.NewStats = NewStats

local function Bump(map, key, n, value)
	if not key or key == "" then return end
	local row = map[key]
	if not row then
		row = { n = 0, v = 0 }
		map[key] = row
	end
	row.n = row.n + (n or 0)
	row.v = row.v + (value or 0)
	return row
end

-- Ertrag (Geld, Gegenstände) ohne Zählung des Versuchs; beim Schlossknacken kommt die Beute erst
-- beim Öffnen, also nach dem gezählten Versuch.
local function AddYield(stats, theft, count)
	local worth = theft.money or 0
	stats.money = stats.money + worth
	for _, item in ipairs(theft.items or {}) do
		stats.items = stats.items + item.count
		if JUNKBOXES[item.id] then
			stats.boxes = stats.boxes + item.count
		else
			stats.itemValue = stats.itemValue + item.value * item.count
			worth = worth + item.value * item.count
		end
		local row = Bump(stats.loot, item.id, item.count, item.value * item.count)
		row.name, row.quality, row.box = item.name, item.quality, JUNKBOXES[item.id] or nil
	end
	Bump(stats.mobs, theft.mob, count, worth)
	Bump(stats.zones, theft.zone, count, worth)
end

-- theft = { result = "success"|"empty"|"detected"|"failed", mob, zone, money, items = { {id,name,quality,count,value} } }
local function AddTheft(stats, theft)
	stats.attempts = stats.attempts + 1
	if theft.result == "empty" then
		stats.empty = stats.empty + 1
		return
	elseif theft.result == "detected" then
		stats.detected = stats.detected + 1
		return
	elseif theft.result == "failed" then
		stats.failed = stats.failed + 1
		return
	end
	stats.success = stats.success + 1
	AddYield(stats, theft, 1)
end

local NUMBERS = { "attempts", "success", "empty", "detected", "failed", "money", "items", "itemValue", "boxes", "stealth" }

local function Merge(into, from)
	for _, key in ipairs(NUMBERS) do into[key] = into[key] + (from[key] or 0) end
	if from.since and from.since < into.since then into.since = from.since end
	for _, map in ipairs({ "loot", "mobs", "zones" }) do
		for key, row in pairs(from[map] or {}) do
			local target = Bump(into[map], key, row.n, row.v)
			target.name, target.quality, target.box = target.name or row.name, target.quality or row.quality, target.box or row.box
		end
	end
	return into
end

-- Fehlende Felder nach Updates ergänzen, ohne gezählte Werte anzufassen.
local function Repair(stats)
	local fresh = NewStats()
	for key, value in pairs(fresh) do
		-- „day“ bleibt leer: alte Sitzungen bekommen ihren Tag aus dem Beginn (CharData).
		if stats[key] == nil and key ~= "day" then stats[key] = value end
	end
	return stats
end

local function CharKey()
	return ("%s-%s"):format(UnitName("player") or "?", GetRealmName() or "?")
end

function PickPocket:CharData()
	local chars = Imbue.db.global.pickPocket.chars
	local key = CharKey()
	local data = chars[key]
	if not data then
		data = { total = NewStats(), session = NewStats(), log = {} }
		chars[key] = data
	end
	data.total, data.session = Repair(data.total or NewStats()), Repair(data.session or NewStats())
	-- „Heute“ statt Sitzung (Sven 2026-12-09): gilt über /reload und Ausloggen, neu ab Mitternacht.
	local today = date("%Y-%m-%d")
	data.log = data.log or {}
	-- Schlossknacken liegt daneben in derselben Form (total, session, log).
	local lock = data.lock or {}
	lock.total, lock.session = Repair(lock.total or NewStats()), Repair(lock.session or NewStats())
	lock.log = lock.log or {}
	data.lock = lock
	for _, d in ipairs({ data, lock }) do
		-- Alte Sitzungen ohne Tag: Tag aus dem Beginn ableiten.
		if d.session.day == nil then d.session.day = date("%Y-%m-%d", d.session.since or time()) end
		if d.session.day ~= today then
			d.session = NewStats()
			-- Der Tag beginnt um Mitternacht (Diagramm „Gold heute“ und Liste ab da).
			local t = date("*t")
			d.session.since = time({ year = t.year, month = t.month, day = t.day, hour = 0 })
		end
	end
	data.name = UnitName("player")
	data.level = UnitLevel("player")
	local _, class = UnitClass("player")
	data.class = class
	return data
end

-- Quellen: "pickpocket" (Taschendiebstahl) und "lockpick" (Schlossknacken). Ohne Angabe gilt
-- Taschendiebstahl; Statistikfenster, Optionen und Minimap zeigen weiter nur diesen.
local SOURCES = { "pickpocket", "lockpick" }
PickPocket.SOURCES = SOURCES

local function SourceData(data, src)
	if src == "lockpick" then return data.lock end
	return data
end

local function SourceList(sources)
	if type(sources) == "table" then return sources end
	return { sources or "pickpocket" }
end

-- Im Filter gewählte Quellen (mindestens eine).
function PickPocket:ActiveSources()
	local chosen = db().sources or {}
	local list = {}
	for _, src in ipairs(SOURCES) do
		if chosen[src] then list[#list + 1] = src end
	end
	if #list == 0 then list[1] = "pickpocket" end
	return list
end

function PickPocket:SetSource(src, on)
	local chosen = db().sources
	chosen[src] = on and true or false
	-- Der letzte Haken bleibt stehen, sonst wäre die Seite leer.
	if #self:ActiveSources() == 1 and not chosen[self:ActiveSources()[1]] then chosen[src] = true end
	self:Changed()
end

-- Symbol je Quelle; Schlossknacken = Diebeswerkzeug (Sven 2026-12-08).
local SOURCE_ICON = { pickpocket = "Interface\\Icons\\INV_Misc_Bag_11" }
function PickPocket.SourceIcon(src)
	if src ~= "lockpick" then return SOURCE_ICON.pickpocket end
	local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(THIEVES_TOOLS)
	if not icon and GetItemIcon then icon = GetItemIcon(THIEVES_TOOLS) end
	return icon or "Interface\\Icons\\INV_Misc_Key_03"
end

local function CharStats(data, scope, src)
	local d = SourceData(data, src)
	if not d then return end
	return scope == "session" and d.session or d.total
end

-- scope: "session", "char", "account"; sources: Quelle oder Liste von Quellen.
function PickPocket:GetStats(scope, sources)
	local list = SourceList(sources)
	if scope ~= "account" and #list == 1 then return CharStats(self:CharData(), scope, list[1]) end
	local sum = NewStats()
	sum.since = time()
	if scope == "account" then
		for _, data in pairs(Imbue.db.global.pickPocket.chars) do
			for _, src in ipairs(list) do
				local stats = CharStats(data, scope, src)
				if stats then Merge(sum, stats) end
			end
		end
		return sum
	end
	local data = self:CharData()
	for _, src in ipairs(list) do Merge(sum, CharStats(data, scope, src)) end
	return sum
end

-- Charaktere mit Werten für die Konto-Ansicht, meiste Versuche zuerst.
function PickPocket:GetCharacters(sources)
	local list = {}
	for key, data in pairs(Imbue.db.global.pickPocket.chars) do
		local stats
		for _, src in ipairs(SourceList(sources)) do
			local s = CharStats(data, "account", src)
			if s then stats = Merge(stats or NewStats(), s) end
		end
		if stats and stats.attempts > 0 then
			list[#list + 1] = { key = key, name = data.name or key, level = data.level, class = data.class, stats = stats, data = data }
		end
	end
	table.sort(list, function(a, b) return a.stats.attempts > b.stats.attempts end)
	return list
end

function PickPocket:GetLog(src)
	return SourceData(self:CharData(), src).log
end

-- Verläufe für die Diagramme: eigener Charakter oder alle Charaktere des Kontos.
function PickPocket:GetLogs(scope, src)
	if scope ~= "account" then return { self:GetLog(src) } end
	local logs = {}
	for _, data in pairs(Imbue.db.global.pickPocket.chars) do
		local d = SourceData(data, src)
		if d and d.log then logs[#logs + 1] = d.log end
	end
	return logs
end

-- Gold plus Händlerwert je Stunde Schleichen; unter einer Minute Schleichen ist der Wert Rauschen.
function PickPocket.PerHour(stats)
	if (stats.stealth or 0) < 60 then return nil end
	return (stats.money + stats.itemValue) / stats.stealth * 3600
end

function PickPocket.Rate(stats)
	if stats.attempts == 0 then return 0 end
	return stats.success / stats.attempts * 100
end

-- Sortierte Zeilen einer Teiltabelle (loot, mobs, zones) nach Ertrag bzw. Anzahl.
function PickPocket.SortedRows(stats, map, limit)
	local rows = {}
	for key, row in pairs(stats[map] or {}) do
		rows[#rows + 1] = { key = key, name = row.name or key, quality = row.quality, box = row.box, n = row.n, v = row.v }
	end
	table.sort(rows, function(a, b)
		if a.v ~= b.v then return a.v > b.v end
		return a.n > b.n
	end)
	if limit then
		for i = #rows, limit + 1, -1 do rows[i] = nil end
	end
	return rows
end

function PickPocket:Reset(scope)
	local data = self:CharData()
	if scope == "session" then
		-- Der Verlauf ist dauerhaft (Sven); die Sitzung beginnt nur neu.
		data.session, data.lock.session = NewStats(), NewStats()
	elseif scope == "char" then
		data.session, data.total, data.log = NewStats(), NewStats(), {}
		data.lock = { total = NewStats(), session = NewStats(), log = {} }
	elseif scope == "all" then
		wipe(Imbue.db.global.pickPocket.chars)
		self:CharData()
	end
	self:Changed()
end

-- Erkennung --------------------------------------------------------------------

local function IsPickPocket(spellID, spellName)
	if spellID == PICK_POCKET then return true end
	if not spellName then return false end
	return Imbue.SpellName(PICK_POCKET) == spellName
end

local function IsPickLock(spellID)
	return spellID == PICK_LOCK
end

local function ItemData(link)
	if not link then return end
	local id = tonumber(link:match("item:(%d+)"))
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local ok, name, _, quality, _, _, _, _, _, _, _, sellPrice = pcall(get, link)
	if not ok then name, quality, sellPrice = nil, nil, nil end
	return id, name or link:match("%[(.-)%]"), quality or 1, sellPrice or 0
end

local function TargetInfo()
	return Safe(UnitName("target")), Safe(UnitGUID("target"))
end

-- Schon bestohlene Gegner (je Spawn eindeutige GUID) zählen nicht erneut (Sven 2026-12-08).
-- Gespeichert, damit es auch nach /reload gilt; nach ROBBED_KEEP Sekunden vergessen.
local ROBBED_KEEP = 900

local function Robbed()
	local store = Imbue.db.global.pickPocket
	store.robbed = store.robbed or {}
	return store.robbed
end

local function MarkRobbed(guid)
	if type(guid) == "string" then Robbed()[guid] = time() end
end

local function IsRobbed(guid)
	if type(guid) ~= "string" then return false end
	local at = Robbed()[guid]
	return at ~= nil and time() - at <= ROBBED_KEEP
end

local function PruneRobbed()
	local store, now = Robbed(), time()
	for guid, at in pairs(store) do
		if now - at > ROBBED_KEEP then store[guid] = nil end
	end
end

-- Ziel des Zaubers: SENT nennt nur den Namen. Passt er zu Ziel, Maus oder Fokus, kommt die
-- Kennung von dort (Makros mit @mouseover/@focus, Sven 2026-12-08).
local function CastTarget(sentName)
	for _, unit in ipairs({ "target", "mouseover", "focus" }) do
		local name = Safe(UnitName(unit))
		if name and (not sentName or name == sentName) then return name, Safe(UnitGUID(unit)) end
	end
	return sentName, nil
end

-- Greift genau dieser Gegner dich an? Sucht ihn unter Ziel, Maus, Fokus und Namensschildern.
-- nil = Gegner nicht auffindbar (dann entscheidet der Kampfbeginn allein, wie bisher).
local function AttackedBy(guid)
	if type(guid) ~= "string" then return nil end
	local units = { "target", "mouseover", "focus" }
	for i = 1, 40 do units[#units + 1] = "nameplate" .. i end
	for _, unit in ipairs(units) do
		if Safe(UnitGUID(unit)) == guid then
			if not Safe(UnitAffectingCombat(unit)) then return false end
			if Safe(UnitIsUnit(unit .. "target", "player")) then return true end
			local threat = UnitThreatSituation and Safe(UnitThreatSituation("player", unit))
			return threat ~= nil
		end
	end
	return nil
end

-- Entdeckt? Nur, wenn der bestohlene Gegner dich angreift (Sven 2026-12-08); vorher zählte jeder
-- Kampfbeginn in den 3 s. Danach bis DETECT_LATE Sekunden: „leer“ nachträglich zu „entdeckt“.
local DETECT_LATE = 10

function PickPocket:CheckDetected(combatStart)
	local p = self.pending
	if p and not p.looting and GetTime() - p.at <= PENDING_TIMEOUT then
		local attacked = AttackedBy(p.guid)
		if attacked or (attacked == nil and combatStart) then self:Fail("detected", L["PP_DETECTED"]) end
		return
	end
	local late = self.lateDetect
	if not late or GetTime() - late.at > DETECT_LATE then
		self.lateDetect = nil
		return
	end
	if AttackedBy(late.guid) then
		self.lateDetect = nil
		local data = self:CharData()
		for _, stats in ipairs({ data.session, data.total }) do
			stats.empty = math.max(0, stats.empty - 1)
			stats.detected = stats.detected + 1
		end
		if late.entry then
			late.entry.result, late.entry.loot = "detected", L["PP_DETECTED"]
		end
		self:Changed()
	end
end

-- Versuch verwerfen, ohne ihn zu zählen.
function PickPocket:Discard()
	local p = self.pending
	if p then MarkRobbed(p.guid) end
	self.pending = nil
	if self.pendingTimer then self.pendingTimer:Cancel() end
end

function PickPocket:StartAttempt(mob, guid)
	self.pending = { mob = mob, guid = guid, zone = GetRealZoneText and GetRealZoneText() or "", at = GetTime(), money = 0, items = {} }
	-- Position beim Zauber: Taschendiebstahl reicht nur wenige Meter, also praktisch der Ort des NPCs.
	if self.PlayerPos then self.pending.pos = self.PlayerPos() end
	if self.pendingTimer then self.pendingTimer:Cancel() end
	self.pendingTimer = C_Timer.NewTimer(PENDING_TIMEOUT, function()
		local p = self.pending
		if p and not p.looting then
			self.pending = nil
			local entry = self:Record(p, "empty", L["PP_NOTHING"])
			-- Späte Entdeckung: greift der Gegner kurz danach doch an, wird „leer“ zu „entdeckt“.
			self.lateDetect = { entry = entry, guid = p.guid, at = GetTime() }
		end
	end)
end

-- Beute einsammeln: Taschendiebstahl (laufender Versuch) oder Schlossknacken (geknackte Kassette
-- bzw. Truhe). self.looting ist das Ziel, bis die Buchung nach dem Schließen erledigt ist.
local function CollectSlots(p)
	p.looting = true
	p.lastMoney = GetMoney()
	p.slots = {}
	local count = GetNumLootItems and GetNumLootItems() or 0
	for slot = 1, count do
		local link = GetLootSlotLink and GetLootSlotLink(slot)
		if link then
			local _, _, quantity = GetLootSlotInfo(slot)
			p.slots[slot] = { link = link, count = Safe(quantity) or 1 }
		end
	end
end

function PickPocket:OnLootOpened()
	local p = self.pending
	if p and not p.looting and GetTime() - p.at <= PENDING_TIMEOUT then
		CollectSlots(p)
		self.looting = p
		return
	end
	p = self:LockLootSource()
	if p then
		CollectSlots(p)
		self.looting = p
	end
end

function PickPocket:OnLootSlotCleared(slot)
	local p = self.looting
	local entry = p and not p.done and p.slots and p.slots[slot]
	if not entry then return end
	p.slots[slot] = nil
	local id, name, quality, value = ItemData(entry.link)
	if id then
		p.items[#p.items + 1] = { id = id, name = name, quality = quality, count = entry.count, value = value, link = entry.link }
	end
end

function PickPocket:OnMoney()
	local p = self.looting
	if not p or p.done then return end
	local now = GetMoney()
	if now > (p.lastMoney or now) then p.money = p.money + (now - p.lastMoney) end
	p.lastMoney = now
end

function PickPocket:OnLootClosed()
	local p = self.looting
	if not p or p.closed then return end
	p.closed = true
	-- Das Geld-Ereignis kann nach dem Schließen kommen; kurz warten, dann buchen.
	C_Timer.After(0.5, function()
		if self.looting == p then self.looting = nil end
		p.done = true
		if p.src == "lockpick" then
			self:RecordLockYield(p)
			return
		end
		if self.pending ~= p then return end
		self.pending = nil
		if self.pendingTimer then self.pendingTimer:Cancel() end
		if p.money == 0 and #p.items == 0 then
			self:Record(p, "empty", L["PP_NOTHING"])
		else
			self:Record(p, "success")
		end
	end)
end

-- Ohne laufenden Versuch (Fehler vor dem Zauber) wird der Versuch hier eröffnet.
function PickPocket:Fail(result, text)
	local p = self.pending
	if not p then
		local mob, guid = TargetInfo()
		-- Gleicher Gegner ohne Taschen noch einmal versucht: nicht erneut zählen.
		if IsRobbed(guid) then return end
		self:StartAttempt(mob, guid)
		p = self.pending
	end
	self.pending = nil
	if self.pendingTimer then self.pendingTimer:Cancel() end
	self:Record(p, result, text)
end

-- Beutetext für den Verlauf: Gegenstände mit Anzahl, sonst „nur Gold“.
local function LootText(items, money)
	local names = {}
	for _, item in ipairs(items) do
		names[#names + 1] = item.count > 1 and ("%s x%d"):format(item.name, item.count) or item.name
	end
	if #names > 0 then return table.concat(names, ", ") end
	return (money or 0) > 0 and L["PP_ONLY_GOLD"] or L["PP_NOTHING"]
end

-- Händlerwert je Eintrag für die Tagesbalken des Diagramms (Schließkassetten ohne Wert).
local function ItemsValue(items)
	local value = 0
	for _, item in ipairs(items) do
		if not JUNKBOXES[item.id] then value = value + item.value * item.count end
	end
	return value
end

function PickPocket:Record(p, result, text)
	-- Erfolg, leer oder entdeckt: dieser Gegner ist danach erledigt.
	MarkRobbed(p.guid)
	local theft = { result = result, mob = p.mob, zone = p.zone, money = p.money or 0, items = p.items or {} }
	local data = self:CharData()
	AddTheft(data.session, theft)
	AddTheft(data.total, theft)
	local loot = result == "success" and LootText(theft.items, theft.money) or nil
	-- Jeder Diebstahl bleibt dauerhaft mit Datum und Uhrzeit gespeichert (Svens Vorgabe), neueste zuerst.
	local entry = {
		ts = time(), mob = theft.mob or "?", zone = theft.zone, result = result, money = theft.money, value = ItemsValue(theft.items),
		loot = loot or text, quality = theft.items[1] and theft.items[1].quality or nil,
	}
	table.insert(data.log, 1, entry)
	if result == "success" and self.RememberBoxes then self:RememberBoxes(p, theft.items) end
	self:Announce(theft, text)
	self:Changed()
	return entry
end

-- Schlossknacken ---------------------------------------------------------------
-- Versuch = Zauber „Schloss knacken“: erfolgreich gewirkt = Erfolg, nach Wirkbeginn abgebrochen =
-- fehlgeschlagen. Ertrag = Beute beim späteren Öffnen der Kassette (Gegenstand im Beutel) oder der
-- Truhe (Spielobjekt bis LOCK_WINDOW Sekunden nach dem Knacken); er wird dem Versuch zugeschrieben.

local function ContainerItem(bag, slot)
	if C_Container and C_Container.GetContainerItemInfo then
		local info = C_Container.GetContainerItemInfo(bag, slot)
		if type(info) == "table" then return info.itemID, info.hyperlink end
	end
	if GetContainerItemInfo then
		local _, _, _, _, _, _, link, _, _, id = GetContainerItemInfo(bag, slot)
		return id, link
	end
end

-- Gegenstand aus dem Beutel benutzt: mit Zielcursor = Ziel des Schlossknackens, sonst evtl. Kassette öffnen.
function PickPocket:OnUseContainerItem(bag, slot)
	if not self:IsEnabled() then return end
	local ok, id, link = pcall(ContainerItem, bag, slot)
	if not ok or not id then return end
	local name = link and link:match("%[(.-)%]")
	if not name then
		local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
		name = get and get(id)
	end
	local used = { id = id, name = name, at = GetTime() }
	if SpellIsTargeting and SpellIsTargeting() then self.lockTarget = used else self.lastUsed = used end
end

function PickPocket:LockLog()
	return self:CharData().lock.log
end

-- Jüngster geknackter Eintrag ohne Beute: Gegenstand über den Namen, Truhe über die Zeit.
function PickPocket:FindLockEntry(name, object)
	local now = time()
	for i, e in ipairs(self:LockLog()) do
		if i > 50 then break end
		if e.result == "success" and not e.looted then
			if object then
				if e.object and e.ts and now - e.ts <= LOCK_WINDOW then return e end
			elseif not e.object and name and e.mob == name then
				return e
			end
		end
	end
end

local function LootSourceGUID()
	if not (GetLootSourceInfo and GetNumLootItems) or GetNumLootItems() == 0 then return end
	local ok, guid = pcall(GetLootSourceInfo, 1)
	return ok and Safe(guid) or nil
end

-- Gehört das gerade geöffnete Beutefenster zum Schlossknacken? Liefert den Sammelbehälter.
function PickPocket:LockLootSource()
	local now = GetTime()
	local zone = GetRealZoneText and GetRealZoneText() or ""
	local used = self.lastUsed
	if used and now - used.at <= PENDING_TIMEOUT then
		local entry = self:FindLockEntry(used.name)
		if entry or LOCKBOXES[used.id] then
			self.lastUsed = nil
			return { src = "lockpick", mob = used.name or "?", zone = zone, at = now, money = 0, items = {}, entry = entry }
		end
	end
	local guid = LootSourceGUID()
	if type(guid) == "string" and guid:match("^GameObject") then
		local entry = self:FindLockEntry(nil, true)
		if entry then
			return { src = "lockpick", mob = entry.mob, zone = zone, at = now, money = 0, items = {}, entry = entry }
		end
	end
end

function PickPocket:RecordLock(cast, result)
	-- Geknackte Truhe in der Welt: JunkboxMap.lua lernt ihre Objekt-ID beim Öffnen.
	if result == "success" and not cast.item and self.OnWorldLockPicked then self:OnWorldLockPicked(cast) end
	local data = self:CharData()
	local theft = { result = result, mob = cast.mob, zone = cast.zone, money = 0, items = {} }
	AddTheft(data.lock.session, theft)
	AddTheft(data.lock.total, theft)
	table.insert(data.lock.log, 1, {
		ts = time(), mob = cast.mob or "?", zone = cast.zone, result = result, money = 0, value = 0, src = "lockpick",
		object = not cast.item or nil,
		loot = L[result == "success" and "PP_LOCK_OPENED" or "PP_LOCK_FAILED"],
	})
	self:Changed()
end

function PickPocket:RecordLockYield(p)
	local data = self:CharData()
	local theft = { mob = p.mob, zone = p.zone, money = p.money or 0, items = p.items or {} }
	AddYield(data.lock.session, theft, 0)
	AddYield(data.lock.total, theft, 0)
	local entry = p.entry
	if not entry or entry.looted then
		-- Fremd geknackte Kassette oder Versuch vor Beginn der Aufzeichnung: eigener Eintrag ohne Versuch.
		entry = { ts = time(), mob = p.mob or "?", zone = p.zone, result = "opened", money = 0, value = 0, src = "lockpick" }
		table.insert(data.lock.log, 1, entry)
	end
	entry.looted = true
	entry.money = (entry.money or 0) + theft.money
	entry.value = (entry.value or 0) + ItemsValue(theft.items)
	entry.loot = LootText(theft.items, theft.money)
	entry.quality = theft.items[1] and theft.items[1].quality or nil
	self:Changed()
end

function PickPocket:OnLockCast(event, castGUID)
	if event == "UNIT_SPELLCAST_START" then
		local cast = self.lockCast
		if cast then cast.started = true end
		return
	end
	local cast = self.lockCast
	if not cast then return end
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		self.lockCast = nil
		self:RecordLock(cast, "success")
	elseif cast.started then
		-- INTERRUPTED und FAILED kommen oft beide; nur einmal zählen.
		self.lockCast = nil
		self:RecordLock(cast, "failed")
	end
end

function PickPocket:Announce(theft, text)
	local opts = db()
	if not opts.chat then return end
	local prefix = "|cff5fff4f[Imbue]|r "
	local mob = "|cffffffff" .. (theft.mob or "?") .. "|r"
	if theft.result == "success" then
		local parts = {}
		if theft.money > 0 then parts[#parts + 1] = FormatMoney(theft.money) end
		for _, item in ipairs(theft.items) do
			local link = item.link or item.name
			parts[#parts + 1] = item.count > 1 and ("%s x%d"):format(link, item.count) or link
		end
		print(prefix .. mob .. ": " .. table.concat(parts, " + "))
		local every = opts.summaryEvery or 0
		local session = self:GetStats("session")
		if every > 0 and session.success % every == 0 then
			print(prefix .. L["PP_SUMMARY"]:format(session.success, FormatMoney(session.money + session.itemValue)))
		end
	elseif opts.chatFail then
		local color = theft.result == "detected" and "|cffff6b5a" or "|cffcfcfcf"
		print(prefix .. mob .. ": " .. color .. (text or "") .. "|r")
	end
end

-- Benachrichtigt Anzeigen (Statistikfenster, Berufsfenster-Seite, Optionen).
function PickPocket:Changed()
	if self.OnChanged then self:OnChanged() end
	Imbue:RefreshOptions()
end

function PickPocket:OnEvent(event, ...)
	if event == "UNIT_SPELLCAST_SENT" then
		local unit, target, _, spellID = ...
		if unit ~= "player" then return end
		spellID = Safe(spellID)
		if IsPickPocket(spellID) then
			self.lastSentTarget = Safe(target)
			self.lastSentAt = GetTime()
		elseif IsPickLock(spellID) then
			-- Ziel ist ein Gegenstand (über den Zielcursor gemerkt) oder eine Truhe/Tür in der Welt.
			local item = self.lockTarget
			if item and GetTime() - item.at > 5 then item = nil end
			self.lockTarget = nil
			self.lockCast = {
				mob = item and item.name or Safe(target), item = item and item.id,
				zone = GetRealZoneText and GetRealZoneText() or "",
			}
		end
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		local unit, _, spellID = ...
		if unit ~= "player" then return end
		spellID = Safe(spellID)
		if IsPickPocket(spellID) then
			local sent = self.lastSentAt and GetTime() - self.lastSentAt < 2 and self.lastSentTarget or nil
			local mob, guid = CastTarget(sent)
			-- Gleicher Gegner noch einmal: nicht zählen.
			if IsRobbed(guid) then return end
			self:StartAttempt(mob, guid)
		elseif IsPickLock(spellID) then
			self:OnLockCast(event)
		end
	elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" then
		local unit, _, spellID = ...
		if unit == "player" and IsPickLock(Safe(spellID)) then self:OnLockCast(event) end
	elseif event == "UI_ERROR_MESSAGE" then
		local _, message = ...
		message = Safe(message)
		if not message then return end
		if message == _G.SPELL_FAILED_TARGET_NO_POCKETS then
			-- Gegner ohne Taschen zählen nicht als Versuch (Sven 2026-12-08).
			self:Discard()
		elseif message == _G.ERR_ALREADY_PICKPOCKETED then
			-- Schon bestohlen: kein neuer Versuch (Sven 2026-12-08).
			self:Discard()
		end
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- Das Kampflog ist im Forever-Client für Addons gesperrt (ADDON_ACTION_FORBIDDEN, 0.1.76).
		-- Ein bemerkter Taschendiebstahl zieht dich sofort in den Kampf: Kampfbeginn kurz nach dem
		-- Zauber ohne Beutefenster gilt als entdeckt, wenn der bestohlene Gegner dich angreift.
		self:CheckDetected(true)
	elseif event == "UNIT_FLAGS" or event == "UNIT_TARGET" then
		-- Gegner geht in den Kampf bzw. nimmt dich ins Ziel (auch wenn du schon kämpfst).
		if self.pending or self.lateDetect then self:CheckDetected(false) end
	elseif event == "LOOT_OPENED" or event == "LOOT_READY" then
		-- LOOT_READY und LOOT_OPENED kommen beide; nur einmal einsammeln.
		if not (self.looting and not self.looting.closed) then self:OnLootOpened() end
	elseif event == "LOOT_SLOT_CLEARED" then
		self:OnLootSlotCleared(...)
	elseif event == "PLAYER_MONEY" then
		self:OnMoney()
	elseif event == "LOOT_CLOSED" then
		self:OnLootClosed()
	elseif event == "PLAYER_ENTERING_WORLD" then
		-- „Heute“ läuft über /reload und Ausloggen weiter; CharData beginnt um Mitternacht neu.
		local isLogin = ...
		if isLogin then
			self:CharData()
			self:Changed()
		end
	end
end

local EVENTS = {
	"UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_FAILED", "UI_ERROR_MESSAGE", "PLAYER_REGEN_DISABLED", "UNIT_FLAGS", "UNIT_TARGET",
	"LOOT_OPENED", "LOOT_READY", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "PLAYER_MONEY",
}

-- Schleichzeit für „Gold je Stunde“, sekundengenau gezählt.
function PickPocket:Tick()
	if not (IsStealthed and IsStealthed()) then return end
	local data = self:CharData()
	data.session.stealth = data.session.stealth + 1
	data.total.stealth = data.total.stealth + 1
end

function PickPocket:OnInitialize()
	self.eventFrame = CreateFrame("Frame")
	self.eventFrame:SetScript("OnEvent", function(_, ...) self:OnEvent(...) end)
	-- Vor OnEnable: PLAYER_ENTERING_WORLD beim Login darf nicht verpasst werden.
	self.eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
	self:SetEnabledState(IsRogue() and db().enabled)
	-- Benutzte Beutelgegenstände merken (Ziel des Schlossknackens, geöffnete Kassetten).
	local function OnUse(bag, slot) PickPocket:OnUseContainerItem(bag, slot) end
	if C_Container and C_Container.UseContainerItem then hooksecurefunc(C_Container, "UseContainerItem", OnUse) end
	if UseContainerItem then hooksecurefunc("UseContainerItem", OnUse) end
	Imbue.db.RegisterCallback(self, "OnProfileChanged", "Refresh")
	Imbue.db.RegisterCallback(self, "OnProfileCopied", "Refresh")
	Imbue.db.RegisterCallback(self, "OnProfileReset", "Refresh")
end

function PickPocket:OnEnable()
	self:CharData()
	PruneRobbed()
	for _, event in ipairs(EVENTS) do
		if not pcall(self.eventFrame.RegisterEvent, self.eventFrame, event) then
			Imbue:Debug("PickPocket: event unavailable", event)
		end
	end
	if not self.ticker then self.ticker = C_Timer.NewTicker(1, function() self:Tick() end) end
	if self.OnChanged then self:OnChanged() end
	if self.UpdateBoxPins then self:UpdateBoxPins() end
end

function PickPocket:OnDisable()
	for _, event in ipairs(EVENTS) do pcall(self.eventFrame.UnregisterEvent, self.eventFrame, event) end
	if self.ticker then self.ticker:Cancel(); self.ticker = nil end
	self.pending, self.looting, self.lockCast = nil, nil, nil
	if self.OnChanged then self:OnChanged() end
	if self.UpdateBoxPins then self:UpdateBoxPins() end
end

function PickPocket:Refresh()
	if IsRogue() and db().enabled then self:Enable() else self:Disable() end
	-- Profilwechsel bringt eigene Fensterlagen mit.
	if self.RestorePositions then self:RestorePositions() end
	if self.OnChanged then self:OnChanged() end
	if self.UpdateMinimap then self:UpdateMinimap() end
	if self.UpdateBoxPins then self:UpdateBoxPins() end
end

-- Optionen ---------------------------------------------------------------------

-- relWidth: Anteil der Zeile, damit Optionen nebeneinander stehen (Svens Mockup „Optionen neu“).
local function Toggle(key, name, desc, order, disabled, relWidth)
	return {
		type = "toggle",
		name = name,
		desc = desc,
		width = "relative",
		relWidth = relWidth or 0.5,
		order = order,
		disabled = disabled,
		get = function() return db()[key] end,
		set = function(_, value)
			db()[key] = value
			PickPocket:Refresh()
		end,
	}
end

local function ResetButton(scope, label, order, confirm)
	return {
		type = "execute",
		name = L[label],
		width = 0.95,
		order = order,
		confirm = confirm and true or nil,
		confirmText = confirm and L["PP_RESET_ALL_CONFIRM"] or nil,
		func = function() PickPocket:Reset(scope) end,
	}
end

local function WindowOff() return not db().window end

-- Truhensuche: Einstellungen unter pickPocket.finder.
local function FinderToggle(key, name, desc, order, disabled)
	return {
		type = "toggle", name = name, desc = desc, width = "relative", relWidth = 1, order = order, disabled = disabled,
		get = function() return db().finder[key] end,
		set = function(_, value)
			db().finder[key] = value
			if PickPocket.UpdateFinder then PickPocket:UpdateFinder() end
		end,
	}
end

local function FinderRange(key, name, desc, min, max, order, disabled)
	return {
		type = "range", dialogControl = "ImbueSlider", name = name, desc = desc,
		min = min, max = max, step = 0.05, isPercent = true, width = "full", order = order, disabled = disabled,
		get = function() return db().finder[key] end,
		set = function(_, value)
			db().finder[key] = value
			if PickPocket.UpdateFinder then PickPocket:UpdateFinder() end
		end,
	}
end

local function FinderWindowOff() return not db().finder.window end

Imbue.optionPages.pickPocket = {
	type = "group",
	name = L["Pick pocket"],
	order = 25,
	arg = {
		status = function() return db().enabled end,
		summary = function() return L["PP_CARD"] end,
		icon = "Interface\\Icons\\INV_Misc_Bag_11", color = "ffd100",
		setStatus = function(value)
			db().enabled = value and true or false
			PickPocket:Refresh()
		end,
	},
	args = {
		intro = { type = "description", name = L["PP_INTRO"], fontSize = "medium", order = 0 },
		notRogue = { type = "description", name = "|cffff8040" .. L["PP_NOT_ROGUE"] .. "|r", fontSize = "medium", order = 0.5, hidden = function() return IsRogue() end },
		-- Oben zwei Spalten: Allgemein und Chat (ImbueColumn setzt die Gruppe auf halbe Breite).
		general = {
			type = "group", inline = true, name = L["General"], order = 1,
			args = {
				column = { type = "description", dialogControl = "ImbueColumn", name = "", order = 0 },
				enabled = Toggle("enabled", L["Module enabled"], L["PP_ENABLED_DESC"], 1, nil, 1),
				minimap = {
					type = "toggle",
					name = L["Minimap icon"],
					desc = L["PP_MINIMAP_DESC"],
					width = "relative", relWidth = 1,
					order = 2,
					get = function() return not db().minimap.hide end,
					set = function(_, value)
						db().minimap.hide = not value
						if PickPocket.UpdateMinimap then PickPocket:UpdateMinimap() end
					end,
				},
				-- Ein Schalter für Minimap und Weltkarte (Sven 2026-12-21), wie der Knopf an der Karte.
				boxMap = {
					type = "toggle",
					name = L["MAPBTN_TITLE"],
					desc = L["PP_BOXMAP_DESC"],
					width = "relative",
					relWidth = 1,
					order = 3,
					get = function() return (db().boxMap or db().boxWorldMap) and true or false end,
					set = function(_, value)
						db().boxMap, db().boxWorldMap = value, value
						PickPocket:Refresh()
					end,
				},
				-- Kassetten per Rechtsklick in den Taschen knacken (Sven 2026-12-29), LockboxClick.lua.
				boxClick = Toggle("boxClick", L["PP_BOXCLICK"], L["PP_BOXCLICK_DESC"], 4, nil, 1),
			},
		},
		chat = {
			type = "group", inline = true, name = L["Chat"], order = 2,
			args = {
				column = { type = "description", dialogControl = "ImbueColumn", name = "", order = 0 },
				chat = Toggle("chat", L["Message after each pick pocket"], L["PP_CHAT_DESC"], 1, nil, 1),
				chatFail = Toggle("chatFail", L["Report failures too"], L["PP_CHATFAIL_DESC"], 2, function() return not db().chat end, 1),
			},
		},
		-- Alles zum Statistikfenster in einem Block: je zwei Optionen nebeneinander (Sven 2026-12-07).
		window = {
			type = "group", inline = true, name = L["Statistics window"], order = 3,
			args = {
				-- Drei Spalten: Häkchen untereinander, Regler untereinander, Vorschau (Sven 2026-12-07).
				checks = {
					type = "group", inline = true, name = "", order = 1,
					args = {
						column = { type = "description", dialogControl = "ImbuePPColumn", name = "0.32", order = 0 },
						window = Toggle("window", L["Show in game"], L["PP_WINDOW_DESC"], 1, nil, 1),
						stealthOnly = Toggle("stealthOnly", L["Window only while stealthed"], L["PP_STEALTH_DESC"], 2, WindowOff, 1),
						compact = Toggle("compact", L["Compact window"], L["PP_COMPACT_DESC"], 3, WindowOff, 1),
						border = Toggle("border", L["Show border"], L["PP_BORDER_DESC"], 4, WindowOff, 1),
					},
				},
				sliders = {
					type = "group", inline = true, name = "", order = 2,
					args = {
						column = { type = "description", dialogControl = "ImbuePPColumn", name = "0.33", order = 0 },
						scale = {
							type = "range",
							dialogControl = "ImbueSlider",
							name = L["Window size"],
							min = 0.6, max = 1.6, step = 0.05, isPercent = true,
							width = "full",
							order = 1,
							disabled = WindowOff,
							get = function() return db().scale end,
							set = function(_, value)
								db().scale = value
								if PickPocket.OnChanged then PickPocket:OnChanged() end
							end,
						},
						bgAlpha = {
							type = "range",
							dialogControl = "ImbueSlider",
							name = L["Background opacity"],
							desc = L["PP_BGALPHA_DESC"],
							min = 0, max = 1, step = 0.05, isPercent = true,
							width = "full",
							order = 2,
							disabled = WindowOff,
							get = function() return db().bgAlpha end,
							set = function(_, value)
								db().bgAlpha = value
								if PickPocket.OnChanged then PickPocket:OnChanged() end
							end,
						},
					},
				},
				preview = {
					type = "group", inline = true, name = "", order = 3,
					args = {
						column = { type = "description", dialogControl = "ImbuePPColumn", name = "0.33", order = 0 },
						preview = { type = "description", dialogControl = "ImbuePickPocketPreview", name = "preview", width = "full", order = 1 },
					},
				},
			},
		},
		-- Truhensuche (Sven 2027-01-01, ChestFinder.lua): Pfeil zur nächsten Truhe + Fenster, Aufbau wie
		-- der Block Statistikfenster (Häkchen | Regler | Vorschau).
		finder = {
			type = "group", inline = true, name = L["FINDER_TITLE"], order = 3.5,
			args = {
				checks = {
					type = "group", inline = true, name = "", order = 1,
					args = {
						column = { type = "description", dialogControl = "ImbuePPColumn", name = "0.32", order = 0 },
						autoStart = FinderToggle("autoStart", L["FINDER_AUTOSTART"], L["FINDER_AUTOSTART_DESC"], 1),
						skillOnly = FinderToggle("skillOnly", L["FINDER_SKILLONLY"], L["FINDER_SKILLONLY_DESC"], 2),
						window = FinderToggle("window", L["Show in game"], L["FINDER_WINDOW_DESC"], 3),
						stealthOnly = FinderToggle("stealthOnly", L["Window only while stealthed"], L["FINDER_STEALTH_DESC"], 4, FinderWindowOff),
						compact = FinderToggle("compact", L["Compact window"], L["FINDER_COMPACT_DESC"], 5, FinderWindowOff),
						border = FinderToggle("border", L["Show border"], L["PP_BORDER_DESC"], 6, FinderWindowOff),
						-- Makro zum Ziehen auf eine Aktionsleiste (Sven 2027-01-01), ChestFinder.lua.
						macro = { type = "description", dialogControl = "ImbueFinderMacroIcon", name = "macro", width = "full", order = 7 },
					},
				},
				sliders = {
					type = "group", inline = true, name = "", order = 2,
					args = {
						column = { type = "description", dialogControl = "ImbuePPColumn", name = "0.33", order = 0 },
						scale = FinderRange("scale", L["Window size"], nil, 0.6, 1.6, 1, FinderWindowOff),
						bgAlpha = FinderRange("bgAlpha", L["Background opacity"], L["PP_BGALPHA_DESC"], 0, 1, 2, FinderWindowOff),
						arrowScale = FinderRange("arrowScale", L["FINDER_ARROW_SIZE"], nil, 0.5, 2, 3),
					},
				},
				preview = {
					type = "group", inline = true, name = "", order = 3,
					args = {
						column = { type = "description", dialogControl = "ImbuePPColumn", name = "0.33", order = 0 },
						preview = { type = "description", dialogControl = "ImbueChestFinderPreview", name = "preview", width = "full", order = 1 },
					},
				},
			},
		},
		-- Die Werte stehen nur noch im Berufsfenster; Zurücksetzen bleibt in den Optionen (Sven 2026-12-13).
		reset = {
			type = "group", inline = true, name = L["Reset statistics"], order = 4,
			args = {
				resetSession = ResetButton("session", "Reset session", 1),
				resetChar = ResetButton("char", "Reset character", 2),
				resetAll = ResetButton("all", "Delete all characters …", 3, true),
				resetBoxes = {
					type = "execute",
					name = L["Delete chest spots …"],
					desc = L["PP_BOXMAP_RESET_DESC"],
					width = 0.95,
					order = 3.5,
					confirm = true,
					confirmText = L["PP_BOXMAP_RESET_CONFIRM"],
					func = function() if PickPocket.ClearBoxSpots then PickPocket:ClearBoxSpots() end end,
				},
				resetNote = { type = "description", name = "|cff9aa3ad" .. L["PP_RESET_NOTE"] .. "|r", order = 4 },
			},
		},
	},
}
