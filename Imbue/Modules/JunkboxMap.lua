local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Truhen in der Welt auf der Karte (Sven 2026-12-19): Truhen, aus denen du eine Kassette aus Svens
-- Liste (Item-IDs) plünderst, merkt Imbue mit Objekt-ID, Karte und Koordinaten und zeigt sie auf
-- Minimap und Weltkarte. Nur per ID, keine Namenserkennung (Svens Wahl). Taschendiebstahl und Leichen
-- kommen nicht auf die Karte.
-- Geknackte Truhen lernen ihre Objekt-ID (global.pickPocket.chestIDs): ab dann zählt jedes Plündern
-- einer Truhe mit dieser ID, auch ohne Kassette darin (Sven 2026-12-19).
-- Library-Prüfung: HereBeDragons-2.0 (+ Pins) ist der übliche Weg für Kartenkoordinaten und
-- Karten-Punkte, kann Forever (WOW_PROJECT_CAMELOT) und rechnet Drehung/Zoom der Minimap selbst.
local PickPocket = Imbue:GetModule("PickPocket")
local db = PickPocket.db

-- Svens Liste (2026-12-19): Schrottkisten (Junkboxes) und Schließkassetten (Lockboxes).
-- Wert = nötiger Schlossknacken-Wert (warcraft.wiki.gg, Itemseiten bzw. Seite Lockpicking, 2026-12-20).
local BOXES = {
	[16882] = 1, [16883] = 70, [16884] = 175, [16885] = 250, [29569] = 300,
	[4632] = 1, [4633] = 25, [4634] = 70, [4636] = 125, [4637] = 175, [4638] = 225,
	[5758] = 225, [5759] = 225, [5760] = 225, [31952] = 325, [43622] = 375, [43624] = 400,
	[68729] = 425, [88567] = 450,
}

local HBD = LibStub("HereBeDragons-2.0", true)
local Pins = LibStub("HereBeDragons-Pins-2.0", true)

-- Gleiche Truhe innerhalb dieses Abstands (Meter) = derselbe Spawnpunkt.
local MERGE_YARDS = 25
-- So lange nach dem Zauber gehört ein Beutefenster noch zu dessen Ziel (Name der Truhe).
local SENT_WINDOW = 8
-- So lange nach dem Knacken gilt das nächste Truhen-Beutefenster als die geknackte Truhe.
local PICK_WINDOW = 30

-- Nötiger Schlossknacken-Wert je Truhen-Objekt-ID für den Tooltip. Zahl = Mindestwert, Text =
-- Svens eigene Angabe. Quelle der Zahlen: warcraft.wiki.gg (Seite Lockpicking und die Objektseiten
-- mit Wowhead-ID), Stand 2026-12-20; nur Paare, bei denen ID und Stufe auf derselben Seite stehen.
local LOCK_SKILL = {
	[178245] = "1–105", -- Übungsschließkassette (Sven)
	[178244] = "1–105", -- Übungsschließkassette (wiki: ab 1; Bereich wie 178245)
	[178246] = "1–105", -- Übungsschließkassette
	[3714] = 1,     -- Alliance Strongbox, Brachland
	[123330] = 1,   -- Buccaneer's Strongbox, Brachland
	[105176] = 1,   -- Venture Co. Strongbox, Brachland
	[103815] = 1,   -- Ambermill Strongbox, Silberwald
	[74447] = 25,   -- Large Iron Bound Chest (Instanzen)
	[123462] = 25,  -- The Jewel of the Southsea, Brachland
	[179486] = 70,  -- Battered Footlocker, Sumpfland
	[179487] = 70,  -- Waterlogged Footlocker, Rotkamm/Eschental
	[105570] = 70,  -- Alliance Strongbox, Alteracgebirge
	[123214] = 70,  -- Duskwood Chest, Westfall
	[129127] = 70,  -- Gallywix's Lockbox, Brachland
	[3239] = 100,   -- Benedict's Chest, Durotar
	[179488] = 110, -- Battered Footlocker, Sumpfland/Hügelland/Steinkrallen
	[179490] = 150, -- Battered Footlocker, Ödland (Angor)
	[179491] = 150, -- Waterlogged Footlocker, Desolace
	[20691] = 160,  -- Cozzle's Footlocker, Schlingendorntal
	[179492] = 175, -- Dented Footlocker, Ödland (Angor)
	[179493] = 175, -- Mossy Footlocker, Sümpfe des Elends
	[131978] = 175, -- Large Mithril Bound Chest, Uldaman
	[179494] = 200, -- Dented Footlocker, Sengende Schlucht
	[179496] = 225, -- Dented Footlocker, Tanaris
	[179497] = 225, -- Mossy Footlocker, Azshara
	[153468] = 250, -- Large Mithril Bound Chest (Instanzen)
	[179498] = 250, -- Scarlet Footlocker, Östliche Pestländer
}

-- Geschätzte Stufe je Objekt-ID: [objectID] = { lo, hi } (hi = nil: nach oben offen).
local function ChestSkill()
	local store = Imbue.db.global.pickPocket
	store.chestSkill = store.chestSkill or {}
	return store.chestSkill
end

-- Gelernte Objekt-IDs von Truhen: [objectID] = Name.
local function ChestIDs()
	local store = Imbue.db.global.pickPocket
	store.chestIDs = store.chestIDs or {}
	return store.chestIDs
end
local PIN_SIZE = 11
-- Kartensymbole (Svens Wahl 2026-12-21): Spiel-Atlanten, keine eigene Grafik.
local ATLAS = {
	default = "friends-RAF-chest-default",
	hover = "friends-RAF-chest-default-hover",
	locked = "friends-RAF-chest-locked",
}

-- Nur Truhen mit Objekt-ID; ältere Punkte (0.2.15 Taschendiebstahl, 0.2.16 Namen/Maus) werden
-- beim ersten Zugriff verworfen.
local function Spots()
	local store = Imbue.db.global.pickPocket
	store.boxSpots = store.boxSpots or {}
	if not store.boxSpotsByID then
		for mapID, list in pairs(store.boxSpots) do
			for i = #list, 1, -1 do
				if not list[i].objectID then table.remove(list, i) end
			end
			if #list == 0 then store.boxSpots[mapID] = nil end
		end
		store.boxSpotsByID, store.boxSpotsChestOnly = true, nil
	end
	return store.boxSpots
end

-- Karte und Koordinaten (0–1) des Spielers; nil in Instanzen ohne Kartenkoordinaten.
function PickPocket.PlayerPos()
	if not HBD then return end
	local x, y, mapID = HBD:GetPlayerZonePosition()
	if not (x and y and mapID) then return end
	return { map = mapID, x = x, y = y }
end

-- Plündern geht nur aus wenigen Metern: Spielerposition = Ort der Truhe. Gleiche Objekt-ID im
-- Umkreis = derselbe Spawnpunkt.
-- Ein Aufruf je Plündern (n + 1); weitere Kassetten aus demselben Beutefenster über AddBox.
local function AddChest(pos, objectID, name, zone)
	if not (pos and HBD and objectID) then return end
	local list = Spots()[pos.map]
	if not list then
		list = {}
		Spots()[pos.map] = list
	end
	local spot
	for _, s in ipairs(list) do
		if s.objectID == objectID then
			local dist = HBD:GetZoneDistance(pos.map, s.x, s.y, pos.map, pos.x, pos.y)
			if dist and dist <= MERGE_YARDS then spot = s; break end
		end
	end
	if not spot then
		spot = { kind = "chest", objectID = objectID, x = pos.x, y = pos.y, zone = zone, n = 0, boxes = {} }
		list[#list + 1] = spot
	end
	local known = ChestIDs()[objectID]
	spot.name = name or spot.name or (type(known) == "string" and known or nil)
	spot.n = spot.n + 1
	spot.ts = time()
	if not known or (name and known == true) then ChestIDs()[objectID] = name or true end
	PickPocket:UpdateBoxPins()
	return spot
end

local function AddBox(spot, item)
	if not spot then return end
	spot.boxes[item.id] = (spot.boxes[item.id] or 0) + (item.count or 1)
end

-- Beutequelle: GameObject-GUID „GameObject-0-Server-Instanz-Zone-ObjektID-Spawn“. Leichen
-- (Creature) und Gegenstände zählen nicht.
local function LootObjectID()
	if not GetLootSourceInfo then return end
	local ok, guid = pcall(GetLootSourceInfo, 1)
	guid = ok and Imbue.Safe(guid) or nil
	if type(guid) ~= "string" then return end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind == "GameObject" then return tonumber(id) end
end

local lootSlots, lastSent, lastPick, lastHover

-- Stufe schätzen (Sven 2026-12-20): Der Tooltip zeigt nur „Verschlossen“, eingefärbt nach deinem
-- Schlossknacken-Wert S. Annahme wie bei Sammelberufen: rot = Stufe über S, orange bis 25 darunter,
-- gelb 25–49, grün 50–99, grau ab 100 darunter. Jede Beobachtung grenzt die Stufe weiter ein.
local function ColorBand(r, g, b)
	if r > 0.9 and g < 0.3 then return "red" end
	if r > 0.9 and g < 0.65 then return "orange" end
	if r > 0.9 and g >= 0.65 and b < 0.3 then return "yellow" end
	if g > 0.6 and r < 0.5 then return "green" end
	if math.abs(r - g) < 0.1 and math.abs(g - b) < 0.1 and r < 0.8 then return "grey" end
end

local function SkillRange(band)
	local info = PickPocket.LockpickInfo and { PickPocket.LockpickInfo() }
	if not (info and info[2]) then return end
	local s = (info[2] or 0) + (info[4] or 0)
	if band == "red" then return s + 1, nil
	elseif band == "orange" then return math.max(1, s - 24), s
	elseif band == "yellow" then return math.max(1, s - 49), math.max(1, s - 25)
	elseif band == "green" then return math.max(1, s - 99), math.max(1, s - 50)
	elseif band == "grey" then return 1, math.max(1, s - 100) end
end

-- Schnittmenge mit dem bisherigen Wissen; widerspricht sie (Annahme falsch, Wert geändert), gilt
-- die neue Beobachtung.
local function MergeSkill(objectID, lo, hi)
	if not (objectID and lo) then return end
	local cur = ChestSkill()[objectID]
	if cur then
		local nlo = math.max(cur[1], lo)
		local nhi = (cur[2] and hi) and math.min(cur[2], hi) or (cur[2] or hi)
		if not nhi or nlo <= nhi then lo, hi = nlo, nhi end
	end
	ChestSkill()[objectID] = { lo, hi }
end

-- Farbe einer Stufe nach eigenem Schlossknacken-Wert (Sven 2026-12-20): rot = Wert noch zu
-- niedrig, sonst Farbe wie im Spiel (orange/gelb/grün = noch Punkte möglich, grau = keine mehr).
-- Bänder wie in SkillRange. Ohne bekannten eigenen Wert bleibt die Schrift weiß.
local function SkillColor(need)
	local info = PickPocket.LockpickInfo and { PickPocket.LockpickInfo() }
	if not (need and info and info[2]) then return "|cffffffff" end
	local diff = (info[2] or 0) + (info[4] or 0) - need
	if diff < 0 then return "|cffff2020" end
	if diff < 25 then return "|cffff8040" end
	if diff < 50 then return "|cffffff00" end
	if diff < 100 then return "|cff40c040" end
	return "|cff808080"
end

-- Dieselben Bänder als Farbe für die Kartensymbole (Sven 2027-01-01): grau/grün/gelb/orange = Punkte
-- möglich bzw. nicht mehr, rot = noch nicht zu öffnen. nil = Stufe oder eigener Wert unbekannt.
local function SkillRGB(need)
	local info = PickPocket.LockpickInfo and { PickPocket.LockpickInfo() }
	if not (need and info and info[2]) then return end
	local diff = (info[2] or 0) + (info[4] or 0) - need
	if diff < 0 then return 1, 0.13, 0.13 end
	if diff < 25 then return 1, 0.5, 0.25 end
	if diff < 50 then return 1, 1, 0 end
	if diff < 100 then return 0.25, 0.75, 0.25 end
	return 0.55, 0.55, 0.55
end

local function Colored(need, text)
	return SkillColor(need) .. text .. "|r"
end

-- Eigener Schlossknacken-Wert unter jeder Stufenangabe (Sven 2026-12-29), damit der Vergleich
-- ohne Blick ins Berufsfenster geht. Nur gemerkt (Fertigkeitenliste zugeklappt) = Hinweis in Grau.
local function AddOwnSkill(tip)
	-- Nicht „A and A()“: das kürzt auf einen Rückgabewert, dann blieb die Zeile immer leer.
	if not PickPocket.LockpickInfo then return end
	local _, rank, maxRank, modifier, remembered = PickPocket.LockpickInfo()
	if not rank or (maxRank or 0) <= 0 then return end
	local text = ("%d / %d"):format(rank, maxRank)
	if (modifier or 0) > 0 then text = text .. (" |cff40c040(+%d)|r"):format(modifier) end
	if remembered then text = text .. " |cff808080(" .. L["LOCK_REMEMBERED"] .. ")|r" end
	tip:AddDoubleLine(L["LOCK_OWN"], text, 1, 0.82, 0, 1, 1, 1)
end

local function SkillText(objectID)
	local fixed = LOCK_SKILL[objectID]
	if type(fixed) == "number" then return Colored(fixed, L["LOCK_MIN"]:format(fixed)) end
	if fixed then return Colored(tonumber(tostring(fixed):match("%d+")), fixed) end
	local r = ChestSkill()[objectID]
	if not r then return end
	if not r[2] then return Colored(r[1], L["LOCK_FROM"]:format(r[1])) end
	if r[1] == r[2] then return Colored(r[1], L["LOCK_ABOUT"]:format(tostring(r[1]))) end
	return Colored(r[2], L["LOCK_ABOUT"]:format(("%d–%d"):format(r[1], r[2])))
end

-- GatherMate2 (Sven 2026-12-21, falls installiert): dessen Schatz-Knoten der Schlossknacken-Truhen
-- (Knoten-ID der Art, keine Objekt-ID). Stufen je Art von warcraft.wiki.gg; gleiche Namen gibt es
-- in mehreren Stufen, darum Spannen. id = feste Objekt-ID, wenn die Art nur eine hat.
local GM_NODES = {
	[514] = { 1, 105, id = 178245 }, -- Practice Lockbox / Übungsschließkassette
	[515] = { 70, 150 },  -- Battered Footlocker
	[516] = { 70, 150 },  -- Waterlogged Footlocker
	[517] = { 175, 325 }, -- Dented Footlocker
	[518] = { 175, 225 }, -- Mossy Footlocker
	[519] = { 250, 250, id = 179498 }, -- Scarlet Footlocker
}

local function SpotSkillText(spot)
	local text = SkillText(spot.objectID)
	if text or not spot.gm then return text end
	local r = GM_NODES[spot.gm]
	if r[1] == r[2] then return Colored(r[1], L["LOCK_MIN"]:format(r[1])) end
	return Colored(r[2], L["LOCK_ABOUT"]:format(("%d–%d"):format(r[1], r[2])))
end

-- Tooltip eines Weltobjekts mit Zeile „Verschlossen“: Farbe merken. Gehört der Name zu einem
-- bekannten Punkt in der Nähe, wird dessen Stufe gleich eingegrenzt; sonst nimmt das nächste
-- Knacken + Öffnen dieser Truhe die Beobachtung mit.
local function OnTooltipShow(tip)
	if not PickPocket:IsEnabled() then return end
	local focus = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
	if focus and focus ~= WorldFrame then return end
	if tip:GetUnit() or (tip.GetItem and tip:GetItem()) then return end
	local base = tip:GetName()
	local first = _G[base .. "TextLeft1"]
	local name = first and Imbue.Safe(first:GetText())
	if not name or name == "" then return end
	local locked = (_G.LOCKED or "Locked"):lower()
	for i = 2, math.min(tip:NumLines(), 6) do
		local line = _G[base .. "TextLeft" .. i]
		local text = line and Imbue.Safe(line:GetText())
		if text and text:lower() == locked then
			local band = ColorBand(line:GetTextColor())
			local lo, hi = SkillRange(band)
			if not lo then return end
			lastHover = { name = name, lo = lo, hi = hi, at = GetTime() }
			local pos = PickPocket.PlayerPos()
			local list = pos and HBD and Spots()[pos.map]
			for _, s in ipairs(list or {}) do
				local dist = s.name == name and HBD:GetZoneDistance(pos.map, s.x, s.y, pos.map, pos.x, pos.y)
				if dist and dist <= 40 then MergeSkill(s.objectID, lo, hi) end
			end
			return
		end
	end
end

-- Aus PickPocket:RecordLock: Schloss einer Truhe in der Welt geknackt (nicht Kassette im Beutel).
-- Das nächste Beutefenster dieser Truhe lernt ihre Objekt-ID.
function PickPocket:OnWorldLockPicked(cast)
	-- Kassetten im Handelsfenster (Feld „Wird nicht gehandelt“) sind keine Truhen (Sven 2026-12-19).
	if TradeFrame and TradeFrame:IsShown() then return end
	local hover = lastHover and lastHover.name == cast.mob and GetTime() - lastHover.at <= 60 and lastHover or nil
	lastPick = { at = GetTime(), name = cast.mob, hover = hover }
end

local function OnLootOpened()
	lootSlots = nil
	local objectID = LootObjectID()
	if not objectID then return end
	local now = GetTime()
	local sent = lastSent and now - lastSent.at <= SENT_WINDOW and lastSent.name or nil
	local picked = lastPick and now - lastPick.at <= PICK_WINDOW and lastPick or nil
	-- „Öffnen“ nennt die Truhe beim Namen: anderer Name (Erz, Kraut) = nicht die geknackte Truhe.
	if picked and sent and picked.name and sent ~= picked.name then picked = nil end
	lootSlots = { objectID = objectID, name = sent or (picked and picked.name), zone = GetRealZoneText and GetRealZoneText() or "", pos = PickPocket.PlayerPos() }
	-- Gerade geknackt, schon gelernt oder in der festen Liste: sofort buchen, auch ohne Kassette.
	if picked or ChestIDs()[objectID] or LOCK_SKILL[objectID] or (ns.KnownChestNames and ns.KnownChestNames[objectID]) then
		if picked then lastPick = nil end
		lootSlots.spot = AddChest(lootSlots.pos, objectID, lootSlots.name, lootSlots.zone)
		-- Truhensuche (ChestFinder.lua): erste geöffnete Truhe startet den Pfeil, jede weitere schaltet weiter.
		if PickPocket.OnChestOpened then PickPocket:OnChestOpened(lootSlots.pos) end
		if picked then
			if picked.hover then MergeSkill(objectID, picked.hover.lo, picked.hover.hi) end
			-- Geknackt heißt: Stufe höchstens dein Wert.
			local info = PickPocket.LockpickInfo and { PickPocket.LockpickInfo() }
			if info and info[2] then MergeSkill(objectID, 1, (info[2] or 0) + (info[4] or 0)) end
		end
	end
	local count = GetNumLootItems and GetNumLootItems() or 0
	for slot = 1, count do
		local link = GetLootSlotLink and GetLootSlotLink(slot)
		local id = link and tonumber(link:match("item:(%d+)"))
		if id and BOXES[id] then
			local _, name, quantity, _, quality = GetLootSlotInfo(slot)
			lootSlots[slot] = { id = id, name = Imbue.Safe(name) or link:match("%[(.-)%]"), quality = Imbue.Safe(quality) or 1, count = Imbue.Safe(quantity) or 1 }
		end
	end
end

-- Kassetten erst beim Aufnehmen buchen: liegengelassene sind kein Fund. Unbekannte Truhe mit
-- Kassette wird dabei als Truhe gelernt.
local function OnSlotCleared(slot)
	local item = lootSlots and lootSlots[slot]
	if not item then return end
	lootSlots[slot] = nil
	if not lootSlots.spot then
		lootSlots.spot = AddChest(lootSlots.pos, lootSlots.objectID, lootSlots.name, lootSlots.zone)
	end
	AddBox(lootSlots.spot, item)
end

local lootFrame = CreateFrame("Frame")
lootFrame:SetScript("OnEvent", function(_, event, a1, a2)
	-- Auch bei ausgeschalteter Anzeige merken: wer sie später einschaltet, sieht die Funde.
	if not PickPocket:IsEnabled() then return end
	if event == "UNIT_SPELLCAST_SENT" then
		if a1 == "player" then
			local name = Imbue.Safe(a2)
			if name and name ~= "" then lastSent = { name = name, at = GetTime() } end
		end
	elseif event == "LOOT_OPENED" or event == "LOOT_READY" then
		if not lootSlots then OnLootOpened() end
	elseif event == "LOOT_SLOT_CLEARED" then
		OnSlotCleared(a1)
	elseif event == "LOOT_CLOSED" then
		lootSlots = nil
	end
end)
for _, event in ipairs({ "UNIT_SPELLCAST_SENT", "LOOT_OPENED", "LOOT_READY", "LOOT_SLOT_CLEARED", "LOOT_CLOSED" }) do
	pcall(lootFrame.RegisterEvent, lootFrame, event)
end

-- Schlossknacken-Wert gestiegen: Farben der Kartensymbole neu (höchstens alle 2 s).
local skillFrame, skillPending = CreateFrame("Frame"), false
pcall(skillFrame.RegisterEvent, skillFrame, "SKILL_LINES_CHANGED")
skillFrame:SetScript("OnEvent", function()
	if skillPending or not Imbue.db then return end
	skillPending = true
	C_Timer.After(2, function()
		skillPending = false
		PickPocket:UpdateBoxPins()
	end)
end)

-- Taschendiebstahl (Sven 2026-12-19): keine Karte, aber je NPC-ID merken, wie oft er bestohlen
-- wurde, welche Kassetten er brachte und wo (Koordinaten); Grundlage für einen späteren Tooltip.
local NPC_SPOTS_MAX = 30

local function AddNpcSpot(npc, pos)
	if not (pos and HBD) then return end
	npc.spots = npc.spots or {}
	for _, s in ipairs(npc.spots) do
		if s.map == pos.map then
			local dist = HBD:GetZoneDistance(pos.map, s.x, s.y, pos.map, pos.x, pos.y)
			if dist and dist <= MERGE_YARDS then
				-- Mittelwert: NPCs laufen umher, der Ort wandert zur Spawnmitte.
				s.x, s.y = (s.x * s.n + pos.x) / (s.n + 1), (s.y * s.n + pos.y) / (s.n + 1)
				s.n, s.ts = s.n + 1, time()
				return s
			end
		end
	end
	local s = { map = pos.map, x = pos.x, y = pos.y, n = 1, ts = time() }
	table.insert(npc.spots, 1, s)
	-- Älteste Orte fallen weg, damit die SavedVariables bei Wander-NPCs nicht wachsen.
	for i = #npc.spots, NPC_SPOTS_MAX + 1, -1 do npc.spots[i] = nil end
	return s
end
local function NpcID(guid)
	if type(guid) ~= "string" then return end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind == "Creature" then return tonumber(id) end
end

-- Aus PickPocket:Record nach jedem erfolgreichen Diebstahl.
function PickPocket:RememberBoxes(p, items)
	local id = NpcID(p.guid)
	if not id then return end
	local store = Imbue.db.global.pickPocket
	store.npcBoxes = store.npcBoxes or {}
	local npc = store.npcBoxes[id]
	if not npc then
		npc = { steals = 0, boxes = {} }
		store.npcBoxes[id] = npc
	end
	npc.name, npc.steals, npc.ts = p.mob or npc.name, npc.steals + 1, time()
	local spot = AddNpcSpot(npc, p.pos)
	for _, item in ipairs(items or {}) do
		if BOXES[item.id] then
			npc.boxes[item.id] = (npc.boxes[item.id] or 0) + (item.count or 1)
			if spot then spot.boxes = (spot.boxes or 0) + (item.count or 1) end
		end
	end
end

function PickPocket:ClearBoxSpots()
	wipe(Spots())
	self:UpdateBoxPins()
end

-- Export (Sven 2026-12-20): /imbue coords zeigt alle gemerkten Koordinaten in einem Textfeld,
-- denn Chatzeilen lassen sich im Spiel nicht kopieren. Eine Zeile je Ort, Felder mit ; getrennt.
local function MapName(mapID)
	local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
	return info and info.name or "?"
end

local function Clean(v)
	return (tostring(v or ""):gsub(";", ","))
end

local function SortedKeys(t)
	local keys = {}
	for k in pairs(t or {}) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	return keys
end

function PickPocket:CoordsExportText()
	local lines = { "# chest;objectID;name;mapID;map;x;y;looted;boxes(itemID=count)" }
	local spots = Spots()
	for _, mapID in ipairs(SortedKeys(spots)) do
		for _, s in ipairs(spots[mapID]) do
			local boxes = {}
			for _, id in ipairs(SortedKeys(s.boxes)) do boxes[#boxes + 1] = id .. "=" .. s.boxes[id] end
			lines[#lines + 1] = ("chest;%s;%s;%d;%s;%.2f;%.2f;%d;%s"):format(tostring(s.objectID), Clean(s.name), mapID,
				Clean(MapName(mapID)), s.x * 100, s.y * 100, s.n or 0, table.concat(boxes, ","))
		end
	end
	lines[#lines + 1] = "# npc;npcID;name;mapID;map;x;y;steals;boxes"
	local npcs = Imbue.db.global.pickPocket.npcBoxes or {}
	for _, id in ipairs(SortedKeys(npcs)) do
		local npc = npcs[id]
		for _, p in ipairs(npc.spots or {}) do
			lines[#lines + 1] = ("npc;%s;%s;%d;%s;%.2f;%.2f;%d;%d"):format(tostring(id), Clean(npc.name), p.map,
				Clean(MapName(p.map)), p.x * 100, p.y * 100, p.n or 0, p.boxes or 0)
		end
	end
	return table.concat(lines, "\n")
end

local exportFrame

function PickPocket:ShowCoordsExport()
	if not exportFrame then
		local f = CreateFrame("Frame", "ImbueCoordsExport", UIParent, "BasicFrameTemplateWithInset")
		f:SetSize(620, 420)
		f:SetPoint("CENTER")
		f:SetFrameStrata("DIALOG")
		f:SetMovable(true)
		f:EnableMouse(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving)
		f:SetScript("OnDragStop", f.StopMovingOrSizing)
		tinsert(UISpecialFrames, "ImbueCoordsExport")
		if f.TitleText then f.TitleText:SetText(L["COORDS_TITLE"]) end
		local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		hint:SetPoint("TOPLEFT", 14, -30)
		hint:SetText(L["COORDS_HINT"])
		local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 12, -48)
		scroll:SetPoint("BOTTOMRIGHT", -32, 12)
		local edit = CreateFrame("EditBox", nil, scroll)
		edit:SetMultiLine(true)
		edit:SetAutoFocus(false)
		edit:SetFontObject(ChatFontNormal)
		edit:SetWidth(560)
		edit:SetScript("OnEscapePressed", function() f:Hide() end)
		-- Nur zum Kopieren: Tippen setzt den Text zurück.
		edit:SetScript("OnTextChanged", function(box, user)
			if user then box:SetText(f.text or ""); box:HighlightText() end
		end)
		scroll:SetScrollChild(edit)
		f.edit = edit
		exportFrame = f
	end
	exportFrame.text = self:CoordsExportText()
	exportFrame.edit:SetText(exportFrame.text)
	exportFrame:Show()
	exportFrame.edit:SetFocus()
	exportFrame.edit:HighlightText()
end

-- Punkte -----------------------------------------------------------------------

local function ItemName(id)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local name, quality
	if get then name, _, quality = get(id) end
	local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
	return (color and color.hex or "|cffffffff") .. (name or ("Item " .. id)) .. "|r"
end

local function ShowTooltip(pin)
	local spot = pin.spot
	if not spot then return end
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:AddLine(spot.name or L["Chest"], 1, 1, 1)
	local skill = SpotSkillText(spot)
	if skill then
		GameTooltip:AddDoubleLine(L["Pick Lock"], skill, 1, 0.82, 0, 1, 1, 1)
		AddOwnSkill(GameTooltip)
	end
	if spot.known then
		GameTooltip:AddLine(L["CHEST_KNOWN"], 0.6, 0.6, 0.6, true)
	else
		GameTooltip:AddDoubleLine(L["Looted"], L["PP_BOXMAP_TIMES"]:format(spot.n or 1), 1, 0.82, 0, 1, 1, 1)
	end
	for id, count in pairs(spot.boxes or {}) do
		local need = BOXES[id]
		local label = ItemName(id)
		if type(need) == "number" then label = label .. " " .. Colored(need, "(" .. L["LOCK_MIN"]:format(need) .. ")") end
		GameTooltip:AddDoubleLine(label, L["PP_BOXMAP_TIMES"]:format(count), 1, 1, 1, 1, 1, 1)
	end
	if spot.ts then
		GameTooltip:AddDoubleLine(L["Last time"], date("%d.%m.%Y %H:%M", spot.ts), 1, 0.82, 0, 1, 1, 1)
	end
	GameTooltip:AddDoubleLine(L["Coordinates"], ("%.1f, %.1f"):format(spot.x * 100, spot.y * 100), 1, 0.82, 0, 1, 1, 1)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(Imbue:ColoredName())
	GameTooltip:Show()
end

-- Ein Frame kann nur an einer Karte hängen: Minimap und Weltkarte haben je einen eigenen Vorrat.
local KINDS = {
	minimap = { size = PIN_SIZE, pool = {}, used = {} },
	worldmap = { size = PIN_SIZE + 2, pool = {}, used = {} },
}

local function AcquirePin(kind)
	local pin = table.remove(kind.pool)
	if pin then return pin end
	local size = kind.size
	pin = CreateFrame("Frame", nil, UIParent)
	pin:SetSize(size, size)
	pin:EnableMouse(true)
	local icon = pin:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	pin.icon = icon
	-- Erst SetScript, dann HookScript: SetScript würde die Haken sonst wieder entfernen.
	pin:SetScript("OnEnter", ShowTooltip)
	pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- Maus drüber: Hover-Symbol (Sven 2026-12-21), nicht bei noch nicht bestätigten Truhen.
	pin:HookScript("OnEnter", function(self) if self.spot and not self.spot.known then icon:SetAtlas(ATLAS.hover) end end)
	pin:HookScript("OnLeave", function(self) if self.spot and not self.spot.known then icon:SetAtlas(ATLAS.default) end end)
	pin:Hide()
	return pin
end

local function ReleaseAll(kind)
	for _, pin in ipairs(kind.used) do
		pin.spot = nil
		pin:Hide()
		kind.pool[#kind.pool + 1] = pin
	end
	wipe(kind.used)
end

-- Nur auf der Karte der Zone selbst (Flag 0), nicht auf Kontinent/Welt: dort wären es zu viele.
local function AddPin(self, which, mapID, pin, spot)
	if which == "minimap" then
		-- Nicht am Rand schweben: nur Punkte im Sichtbereich der Minimap.
		return Pins:AddMinimapIconMap(self, pin, mapID, spot.x, spot.y, false, false)
	end
	return Pins:AddWorldMapIconMap(self, pin, mapID, spot.x, spot.y, 0)
end

local OPTION = { minimap = "boxMap", worldmap = "boxWorldMap" }

-- Mitgelieferte Orte (JunkboxData.lua) ohne die, die du selbst schon gemerkt hast (gleiche
-- Objekt-ID in MERGE_YARDS): eigener Punkt hat Zähler und Kassetten, darum geht er vor.
local knownCache
local function KnownSpots()
	if knownCache then return knownCache end
	local byMap = {}
	for _, row in ipairs(ns.KnownChests or {}) do
		local objectID, mapID, x, y = row[1], row[2], row[3] / 100, row[4] / 100
		local own = false
		for _, s in ipairs(Spots()[mapID] or {}) do
			if s.objectID == objectID then
				local dist = HBD and HBD:GetZoneDistance(mapID, s.x, s.y, mapID, x, y)
				if dist and dist <= MERGE_YARDS then own = true; break end
			end
		end
		if not own then
			byMap[mapID] = byMap[mapID] or {}
			table.insert(byMap[mapID], { kind = "chest", known = true, objectID = objectID, x = x, y = y, name = ns.KnownChestNames and ns.KnownChestNames[objectID] })
		end
	end
	-- GatherMate2-Schätze dazu, außer wo schon ein eigener oder mitgelieferter Punkt liegt.
	local gmData, extra = _G.GatherMate2TreasureDB, {}
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("GatherMate2")
	if loaded and type(gmData) == "table" and HBD then
		local AceAddon = LibStub("AceAddon-3.0", true)
		local gm = AceAddon and AceAddon:GetAddon("GatherMate2", true)
		for mapID, nodes in pairs(gmData) do
			if type(mapID) == "number" and type(nodes) == "table" then
				for coord, nodeID in pairs(nodes) do
					local r = type(coord) == "number" and GM_NODES[nodeID]
					if r then
						-- Kodierung von GatherMate2: x*10000 in den oberen, y*10000 in den unteren Stellen.
						local x = math.floor(coord / 1000000) / 10000
						local y = math.floor(coord % 1000000 / 100) / 10000
						local near = false
						for _, list in ipairs({ Spots()[mapID] or {}, byMap[mapID] or {} }) do
							for _, s in ipairs(list) do
								local dist = HBD:GetZoneDistance(mapID, s.x, s.y, mapID, x, y)
								if dist and dist <= MERGE_YARDS then near = true; break end
							end
							if near then break end
						end
						if not near then
							local name = gm and gm.GetNameForNode and gm:GetNameForNode("Treasure", nodeID)
							extra[#extra + 1] = { mapID, { kind = "chest", known = true, gm = nodeID, objectID = r.id, x = x, y = y, name = name } }
						end
					end
				end
			end
		end
	end
	-- Erst jetzt einfügen, damit dicht beieinander liegende GatherMate2-Punkte sich nicht verdrängen.
	for _, e in ipairs(extra) do
		byMap[e[1]] = byMap[e[1]] or {}
		table.insert(byMap[e[1]], e[2])
	end
	-- Gemerkt bis zum nächsten Neuzeichnen der Punkte: die Truhensuche fragt jede Sekunde.
	knownCache = byMap
	return byMap
end

-- Solange Imbue die Truhen zeigt, blendet es in GatherMate2 genau diese Truhenarten aus (Sven
-- 2026-12-21: „aber nur diese“), über GatherMate2s eigenen Filter. Was Imbue ausgeschaltet hat, merkt
-- es sich (global.pickPocket.gmHidden) und schaltet nur das wieder ein, wenn Imbue die Truhen nicht
-- mehr zeigt; eigene Filter-Einstellungen in GatherMate2 bleiben unberührt.
local function SyncGatherMate(show)
	local AceAddon = LibStub("AceAddon-3.0", true)
	local gm = AceAddon and AceAddon:GetAddon("GatherMate2", true)
	local filter = gm and gm.db and gm.db.profile and gm.db.profile.filter
	filter = filter and filter["Treasure"]
	if type(filter) ~= "table" then return end
	local store = Imbue.db.global.pickPocket
	store.gmHidden = store.gmHidden or {}
	local changed = false
	for nodeID in pairs(GM_NODES) do
		if show and filter[nodeID] ~= false then
			filter[nodeID] = false
			store.gmHidden[nodeID] = true
			changed = true
		elseif not show and store.gmHidden[nodeID] then
			filter[nodeID] = true
			store.gmHidden[nodeID] = nil
			changed = true
		end
	end
	local display = changed and gm.GetModule and gm:GetModule("Display", true)
	if display and display.UpdateMaps then pcall(display.UpdateMaps, display) end
end

function PickPocket:UpdateBoxPins()
	knownCache = nil
	-- Früher getrennt schaltbar: beide angleichen (an, wenn eins an war).
	local both = (db().boxMap or db().boxWorldMap) and true or false
	db().boxMap, db().boxWorldMap = both, both
	-- Immer nur ein Addon zeigt die Schlossknacken-Truhen (Sven 2026-12-21): zeigt Imbue sie auf
	-- Minimap oder Weltkarte, sind sie in GatherMate2 aus; zeigt Imbue keine, zeigt GatherMate2 sie.
	pcall(SyncGatherMate, self:IsEnabled() and (db().boxMap or db().boxWorldMap) and true or false)
	if self.WorldMapButton then
		self.WorldMapButton:Refresh()
		local wmb = LibStub("Krowi_WorldMapButtons-1.4", true)
		if wmb and wmb.SetPoints then wmb.SetPoints() end
	end
	if not Pins then return end
	Pins:RemoveAllMinimapIcons(self)
	Pins:RemoveAllWorldMapIcons(self)
	for which, kind in pairs(KINDS) do
		ReleaseAll(kind)
		if self:IsEnabled() and db()[OPTION[which]] then
			local function Place(mapID, spot)
				local pin = AcquirePin(kind)
				pin.spot = spot
				-- Noch nicht selbst geöffnet/bestätigt (nur mitgeliefert): verschlossene Truhe (Sven).
				pin.icon:SetAtlas(spot.known and ATLAS.locked or ATLAS.default)
				-- Stufe bekannt: Farbe nach eigenem Schlossknacken-Wert (Sven 2027-01-01).
				local r, g, b = SkillRGB(PickPocket.ChestNeed(spot))
				if r then
					pin.icon:SetDesaturated(true)
					pin.icon:SetVertexColor(r, g, b)
				elseif which == "minimap" then
					-- Minimap: in Schurkengelb (Klassenfarbe), sonst schlecht erkennbar (Sven 2026-12-21).
					local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS.ROGUE
					pin.icon:SetDesaturated(true)
					pin.icon:SetVertexColor(c and c.r or 1, c and c.g or 0.96, c and c.b or 0.41)
				else
					pin.icon:SetDesaturated(false)
					pin.icon:SetVertexColor(1, 1, 1)
				end
				if AddPin(self, which, mapID, pin, spot) then
					kind.used[#kind.used + 1] = pin
				else
					kind.pool[#kind.pool + 1] = pin
				end
			end
			for mapID, list in pairs(Spots()) do
				for _, spot in ipairs(list) do Place(mapID, spot) end
			end
			for mapID, list in pairs(KnownSpots()) do
				for _, spot in ipairs(list) do Place(mapID, spot) end
			end
		end
	end
end

-- Für die Truhensuche (ChestFinder.lua) ------------------------------------------

-- Alle Truhen einer Karte: eigene Funde und mitgelieferte/GatherMate2-Orte (ohne Doppelte).
function PickPocket.ChestSpots(mapID)
	local list = {}
	for _, s in ipairs(Spots()[mapID] or {}) do list[#list + 1] = s end
	for _, s in ipairs(KnownSpots()[mapID] or {}) do list[#list + 1] = s end
	return list
end

-- Alle Karten mit Truhen (für die Suche nach dem nächsten Gebiet).
function PickPocket.ChestMaps()
	local maps = {}
	for mapID, list in pairs(Spots()) do if #list > 0 then maps[mapID] = true end end
	for mapID in pairs(KnownSpots()) do maps[mapID] = true end
	return maps
end

-- Nötiger Schlossknacken-Wert eines Punkts (untere Grenze), nil = unbekannt.
function PickPocket.ChestNeed(spot)
	local fixed = spot.objectID and LOCK_SKILL[spot.objectID]
	if type(fixed) == "number" then return fixed end
	if fixed then return tonumber(tostring(fixed):match("%d+")) end
	local r = spot.objectID and ChestSkill()[spot.objectID]
	if r then return r[1] end
	if spot.gm and GM_NODES[spot.gm] then return GM_NODES[spot.gm][1] end
end

-- Eigener Schlossknacken-Wert inkl. Bonus, nil = nicht bekannt.
function PickPocket.OwnLockSkill()
	if not PickPocket.LockpickInfo then return end
	local _, rank, maxRank, modifier = PickPocket.LockpickInfo()
	if not rank or (maxRank or 0) <= 0 then return end
	return rank + (modifier or 0)
end

PickPocket.SkillColor = SkillColor

-- Debug (Sven 2026-12-20): Bei /imbue debug hängt Imbue an Tooltips von Weltobjekten und NPCs in
-- Grau alles an, was es dazu auslesen kann oder gespeichert hat.
local DEBUG_COLOR = 0.6
local inDebug

local function Hex(r, g, b)
	return ("%02x%02x%02x"):format(math.floor((r or 0) * 255 + 0.5), math.floor((g or 0) * 255 + 0.5), math.floor((b or 0) * 255 + 0.5))
end

local function DebugLine(tip, text)
	tip:AddLine("[Imbue] " .. text, DEBUG_COLOR, DEBUG_COLOR, DEBUG_COLOR, true)
end

local function DebugPosition(tip)
	local pos = PickPocket.PlayerPos()
	if not pos then
		DebugLine(tip, "Position: -")
		return pos
	end
	local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(pos.map)
	DebugLine(tip, ("Spieler: Karte %d (%s) %.2f, %.2f"):format(pos.map, info and info.name or "?", pos.x * 100, pos.y * 100))
	return pos
end

local function DebugTooltipData(tip)
	if not tip.GetPrimaryTooltipData then return end
	local ok, data = pcall(tip.GetPrimaryTooltipData, tip)
	if ok and type(data) == "table" then
		-- Alle Felder ausgeben: vielleicht steckt die Objekt-ID unter anderem Namen drin.
		local parts = {}
		for k, v in pairs(data) do
			if k ~= "lines" then parts[#parts + 1] = ("%s=%s"):format(tostring(k), tostring(Imbue.Safe(v))) end
		end
		table.sort(parts)
		DebugLine(tip, "TooltipData: " .. table.concat(parts, " "))
		for i, line in ipairs(type(data.lines) == "table" and data.lines or {}) do
			local lp = {}
			for k, v in pairs(line) do
				if k ~= "leftText" and k ~= "leftColor" and k ~= "rightColor" then lp[#lp + 1] = ("%s=%s"):format(tostring(k), tostring(Imbue.Safe(v))) end
			end
			table.sort(lp)
			if #lp > 0 then DebugLine(tip, ("TooltipData Zeile %d: %s"):format(i, table.concat(lp, " "))) end
		end
	end
end

local function DebugObject(tip)
	local base = tip:GetName()
	local name = Imbue.Safe(_G[base .. "TextLeft1"] and _G[base .. "TextLeft1"]:GetText())
	DebugLine(tip, "Weltobjekt (keine Einheit, kein Gegenstand)")
	for i = 1, tip:NumLines() do
		local line = _G[base .. "TextLeft" .. i]
		local text = line and Imbue.Safe(line:GetText())
		if text and not text:find("^%[Imbue%]") then
			local r, g, b = line:GetTextColor()
			local band = ColorBand(r, g, b)
			DebugLine(tip, ("Zeile %d: \"%s\" #%s%s"):format(i, text, Hex(r, g, b), band and (" (" .. band .. ")") or ""))
		end
	end
	DebugTooltipData(tip)
	if lastHover and lastHover.name == name then
		DebugLine(tip, ("Stufe aus Farbe: %d–%s"):format(lastHover.lo, lastHover.hi and tostring(lastHover.hi) or "?"))
	end
	local info = PickPocket.LockpickInfo and { PickPocket.LockpickInfo() }
	if info and info[2] then
		DebugLine(tip, ("Schlossknacken: %d (+%d) / %d%s"):format(info[2], info[4] or 0, info[3] or 0, info[5] and " (gemerkt)" or ""))
	else
		DebugLine(tip, "Schlossknacken: nicht gefunden")
	end
	if PickPocket.LockpickSources then DebugLine(tip, "Quellen: " .. PickPocket.LockpickSources()) end
	local pos = DebugPosition(tip)
	local found
	for _, s in ipairs(pos and HBD and Spots()[pos.map] or {}) do
		local dist = HBD:GetZoneDistance(pos.map, s.x, s.y, pos.map, pos.x, pos.y)
		if dist and dist <= 60 and (not name or s.name == name) then
			found = true
			local skill = ChestSkill()[s.objectID]
			DebugLine(tip, ("Gemerkt: Objekt-ID %s, %.1f m, %.2f, %.2f, geplündert %d, fest %s, geschätzt %s"):format(
				tostring(s.objectID), dist, s.x * 100, s.y * 100, s.n or 0, tostring(LOCK_SKILL[s.objectID] or "-"),
				skill and ("%d–%s"):format(skill[1], skill[2] and tostring(skill[2]) or "?") or "-"))
		end
	end
	if not found then DebugLine(tip, "Kein gemerkter Punkt in 60 m mit diesem Namen") end
	if lastPick then DebugLine(tip, ("Zuletzt geknackt: %s vor %.0f s"):format(tostring(lastPick.name), GetTime() - lastPick.at)) end
end

local function DebugUnit(tip, unit)
	local guid = Imbue.Safe(UnitGUID(unit))
	DebugLine(tip, ("Einheit %s, GUID %s"):format(unit, tostring(guid)))
	local npcID = NpcID(guid)
	if npcID then
		DebugLine(tip, "NPC-ID " .. npcID)
		local npc = (Imbue.db.global.pickPocket.npcBoxes or {})[npcID]
		if npc then
			local boxes = {}
			for id, n in pairs(npc.boxes or {}) do boxes[#boxes + 1] = id .. "=" .. n end
			DebugLine(tip, ("Bestohlen %d×, Kassetten %s, Orte %d"):format(npc.steals or 0, #boxes > 0 and table.concat(boxes, ",") or "-", #(npc.spots or {})))
			for i, p in ipairs(npc.spots or {}) do
				if i > 3 then break end
				DebugLine(tip, ("Ort: Karte %d %.2f, %.2f (%d×)"):format(p.map, p.x * 100, p.y * 100, p.n or 0))
			end
		else
			DebugLine(tip, "Noch nicht bestohlen")
		end
	end
	DebugTooltipData(tip)
	DebugPosition(tip)
end

local function OnTooltipDebug(tip)
	if inDebug or not Imbue:IsDebug() then return end
	local _, unit = tip:GetUnit()
	if unit then
		inDebug = true
		DebugUnit(tip, unit)
	else
		if tip.GetItem and tip:GetItem() then return end
		local focus = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
		if focus and focus ~= WorldFrame then return end
		inDebug = true
		DebugObject(tip)
	end
	-- Show passt die Größe an und löst OnShow erneut aus; inDebug verhindert die Schleife.
	tip:Show()
	inDebug = nil
end

-- Stufe auch im Tooltip der Truhe in der Welt (Sven 2026-12-20). Forever liefert beim Zeigen keine
-- Objekt-ID, darum: gleicher Name an einem Fundort (eigen oder mitgeliefert) bis 40 m entfernt,
-- sonst alle Objekt-IDs, zu denen dieser Name gemerkt ist.
local function ObjectByName(name)
	local pos = PickPocket.PlayerPos()
	if pos and HBD then
		local best, bestDist
		local lists = { Spots()[pos.map] or {}, KnownSpots()[pos.map] or {} }
		for _, list in ipairs(lists) do
			for _, s in ipairs(list) do
				if s.name == name and s.objectID then
					local dist = HBD:GetZoneDistance(pos.map, s.x, s.y, pos.map, pos.x, pos.y)
					if dist and dist <= 40 and (not bestDist or dist < bestDist) then best, bestDist = s.objectID, dist end
				end
			end
		end
		if best then return { best } end
	end
	-- Sonst Name → Objekt-ID über die gemerkten Namen (Sven 2026-12-20): gelernte Truhen (chestIDs),
	-- mitgelieferte Namen und eigene Fundorte. Mehrere IDs mit gleichem Namen werden alle geliefert.
	local ids, seen = {}, {}
	local function Add(id) if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
	for id, n in pairs(ChestIDs()) do if n == name then Add(id) end end
	for id, n in pairs(ns.KnownChestNames or {}) do if n == name then Add(id) end end
	for _, list in pairs(Spots()) do
		for _, s in ipairs(list) do if s.name == name then Add(s.objectID) end end
	end
	table.sort(ids)
	return ids
end

local function OnTooltipSkill(tip)
	if not PickPocket:IsEnabled() then return end
	local focus = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
	if focus and focus ~= WorldFrame then return end
	if tip:GetUnit() or (tip.GetItem and tip:GetItem()) then return end
	local first = _G[tip:GetName() .. "TextLeft1"]
	local name = first and Imbue.Safe(first:GetText())
	if not name or name == "" then return end
	local texts, seen = {}, {}
	for _, id in ipairs(ObjectByName(name)) do
		local t = SkillText(id)
		if t and not seen[t] then seen[t] = true; texts[#texts + 1] = t end
	end
	-- Sonst ein GatherMate2-Punkt gleichen Namens in der Nähe (Stufe aus der Truhenart).
	local pos = #texts == 0 and HBD and PickPocket.PlayerPos()
	for _, s in ipairs(pos and KnownSpots()[pos.map] or {}) do
		if s.gm and s.name == name then
			local dist = HBD:GetZoneDistance(pos.map, s.x, s.y, pos.map, pos.x, pos.y)
			if dist and dist <= 40 then texts[1] = SpotSkillText(s); break end
		end
	end
	if #texts == 0 then return end
	local skill = table.concat(texts, " / ")
	tip:AddDoubleLine(L["Pick Lock"], skill, 1, 0.82, 0, 1, 1, 1)
	AddOwnSkill(tip)
	inDebug = true
	tip:Show()
	inDebug = nil
end

if GameTooltip and GameTooltip.HookScript then
	GameTooltip:HookScript("OnShow", function(tip)
		if inDebug then return end
		pcall(OnTooltipShow, tip)
		if not pcall(OnTooltipSkill, tip) then inDebug = nil end
		local ok = pcall(OnTooltipDebug, tip)
		if not ok then inDebug = nil end
	end)
end

-- Eigener Wert auch am Zauber „Schloss knacken“ (Zauberbuch, Aktionsleiste) und an Kassetten aus
-- der Liste (Beutel, Bank, Beute): Blizzard nennt dort nur die nötige Stufe.
local PICK_LOCK = 1804

local function OnSpellTip(tip, id)
	if id == PICK_LOCK and PickPocket:IsEnabled() then AddOwnSkill(tip) end
end

local function OnItemTip(tip, id)
	if id and BOXES[id] and PickPocket:IsEnabled() then AddOwnSkill(tip) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, function(tip, data)
		pcall(OnSpellTip, tip, data and data.id)
	end)
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
		pcall(OnItemTip, tip, data and data.id)
	end)
elseif GameTooltip and GameTooltip.HookScript then
	-- Älterer Tooltip-Weg, falls der Client TooltipDataProcessor nicht hat.
	pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetSpell", function(tip)
		local _, id = tip:GetSpell()
		pcall(OnSpellTip, tip, id)
	end)
	pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tip)
		local _, link = tip:GetItem()
		pcall(OnItemTip, tip, link and tonumber(link:match("item:(%d+)")))
	end)
end

-- Knopf an der Weltkarte (Sven 2026-12-21): Truhen auf der Weltkarte ein-/ausblenden. Liegt in der
-- runden Knopfleiste links (Library Krowi_WorldMapButtons, die auch andere Addons nutzen) unter den
-- anderen Knöpfen; Aufbau wie Blizzards Karten-Pin-Knopf (WorldMapTrackingPinButtonTemplate).
local WMB = LibStub("Krowi_WorldMapButtons-1.4", true)
if WMB and WorldMapFrame then
	local ok, button = pcall(WMB.Add, WMB, nil, "BUTTON")
	if ok and button then
		button:SetSize(32, 32)
		button:SetFrameStrata("HIGH")
		local bg = button:CreateTexture(nil, "BACKGROUND")
		bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
		bg:SetSize(25, 25)
		bg:SetPoint("TOPLEFT", 3, -4)
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetAtlas(Imbue.ICON_ATLAS or "icons_64x64_poison")
		icon:SetSize(20, 20)
		icon:SetPoint("TOPLEFT", 7, -6)
		local mask = button:CreateMaskTexture()
		mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(icon)
		icon:AddMaskTexture(mask)
		local border = button:CreateTexture(nil, "OVERLAY", nil, 1)
		border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
		border:SetSize(54, 54)
		border:SetPoint("TOPLEFT")
		button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

		-- An = farbig, aus = grau (wie Imbues Symbol-Regel in den Optionen).
		function button:Refresh()
			-- Beim Laden der Datei gibt es noch keine Datenbank (erst nach ADDON_LOADED).
			if not Imbue.db then return end
			self:SetShown(PickPocket:IsEnabled())
			local on = (db().boxWorldMap or db().boxMap) and true or false
			icon:SetDesaturated(not on)
			icon:SetAlpha(on and 1 or 0.6)
		end

		button:SetScript("OnMouseDown", function() icon:SetPoint("TOPLEFT", 8, -8) end)
		button:SetScript("OnMouseUp", function() icon:SetPoint("TOPLEFT", 7, -6) end)
		button:SetScript("OnClick", function(self)
			-- Schaltet Minimap und Weltkarte gemeinsam (ein Addon für die Truhen, Sven 2026-12-21).
			local on = not (db().boxWorldMap or db().boxMap)
			db().boxWorldMap, db().boxMap = on, on
			PlaySound(on and SOUNDKIT.UI_MAP_WAYPOINT_BUTTON_CLICK_ON or SOUNDKIT.UI_MAP_WAYPOINT_BUTTON_CLICK_OFF)
			PickPocket:UpdateBoxPins()
			if Imbue.RefreshOptions then Imbue:RefreshOptions() end
			if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
		end)
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(Imbue:ColoredName())
			GameTooltip:AddLine(L["MAPBTN_TITLE"], 1, 1, 1)
			GameTooltip:AddLine((db().boxWorldMap or db().boxMap) and L["MAPBTN_ON"] or L["MAPBTN_OFF"], 0.6, 0.6, 0.6, true)
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", GameTooltip_Hide)
		button:HookScript("OnShow", button.Refresh)
		PickPocket.WorldMapButton = button
		if WMB.SetPoints then WMB.SetPoints() end
	end
end
