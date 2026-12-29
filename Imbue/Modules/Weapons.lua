local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Waffenmodul: Daten (Gifte, Wetz- und Gewichtssteine), Auswahl je Hand und die Optionsseite.
-- Die Knöpfe auf dem Bildschirm baut WeaponButtons.lua.
local Weapons = Imbue:NewModule("Weapons", "AceEvent-3.0")

-- Gifte des Schurken (Classic). ranks = Herstellungszauber (gelernt = irgendein Rang),
-- items = Fläschchen vom niedrigsten zum höchsten Rang.
local POISONS = {
	{ key = "instant", ranks = { 8681, 8687, 8691, 11341, 11342, 11343 },     -- Sofort wirkendes Gift
		items = { 6947, 6949, 6950, 8926, 8927, 8928 } },
	{ key = "deadly", ranks = { 2835, 2837, 11357, 11358, 25347 },           -- Tödliches Gift
		items = { 2892, 2893, 8984, 8985, 20844 } },
	{ key = "crippling", ranks = { 3420, 3421 },                              -- Verkrüppelndes Gift
		items = { 3775, 3776 } },
	{ key = "mind", ranks = { 5763, 8694, 11400 },                            -- Gedankenbenebelndes Gift
		items = { 5237, 6951, 9186 } },
	{ key = "wound", ranks = { 13220, 13228, 13229, 13230 },                  -- Wundgift
		items = { 10918, 10920, 10921, 10922 } },
}
Weapons.POISONS = POISONS

-- Wetzsteine (Klingen) und Gewichtssteine (stumpfe Waffen), niedrigster bis höchster Rang.
-- Geweihter Wetzstein fehlt bewusst: wirkt nur gegen Untote und soll nicht automatisch gewählt werden.
local STONES = {
	sharp = { 2862, 2863, 2871, 7964, 12404, 18262 },
	blunt = { 3239, 3240, 3241, 7965, 12643 },
}
Weapons.STONES = STONES

-- Waffen-Unterklassen (Itemklasse 2): Klingen bekommen Wetzsteine, Stumpfes Gewichtssteine.
-- Fernkampf, Angeln und Zauberstäbe fehlen, darauf passt kein Stein.
local STONE_KIND = {
	[0] = "sharp", [1] = "sharp", [6] = "sharp", [7] = "sharp", [8] = "sharp", [15] = "sharp",
	[4] = "blunt", [5] = "blunt", [10] = "blunt", [13] = "blunt",
}

Weapons.SLOTS = { mainHand = 16, offHand = 17 }
Weapons.DEFAULT_POINT = { "CENTER", "CENTER", 0, -160 }

Imbue.defaults.profile.weapons = {
	mainHand = "instant",
	offHand = "deadly",
	showButtons = true,
	hideInCombat = false,
	locked = false,
	scale = 1,
	gap = nil,    -- Abstand zwischen den Knöpfen (px); nil = wie Blizzards Aktionsleiste
	point = { "CENTER", "CENTER", 0, -160 },
	warnSeconds = 300, -- Warnschwelle in Sekunden (Sven: auch unter einer Minute einstellbar)
	-- Warnarten bei wenig Restzeit; jede einzeln schaltbar (Sven: Chat, Bildschirm oder Pulsieren).
	warnPulse = true,
	warnScreen = true,
	warnChat = false,
	warnNoPoison = true, -- Kampfbeginn ohne Gift: Meldung in der Bildschirmmitte (Sven)
}

local function db()
	local w = Imbue.db.profile.weapons
	-- Bis 0.2.34 stand die Schwelle in Minuten; alten Wert einmalig übernehmen.
	if w.warnMinutes ~= nil then
		w.warnSeconds, w.warnMinutes = w.warnMinutes * 60, nil
	end
	return w
end
Weapons.db = db

local IsRogue, Safe, SpellName = Imbue.IsRogue, Imbue.Safe, Imbue.SpellName

local function Knows(entry)
	local known = IsPlayerSpell or IsSpellKnown
	if not known then return true end
	for _, id in ipairs(entry.ranks) do
		local ok, value = pcall(known, id)
		if ok and Safe(value) then return true end
	end
	return false
end
Weapons.Knows = Knows

function Weapons.SpellIcon(id)
	local get = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
	local ok, icon = pcall(get, id)
	return ok and Safe(icon) or 134400
end

function Weapons.Find(key)
	for _, entry in ipairs(POISONS) do
		if entry.key == key then return entry end
	end
end

-- Gift, das für die Hand wirklich gilt: die Auswahl, wenn gelernt, sonst das erste gelernte Gift.
-- Vorbelegt ist Tödliches Gift für die Schildhand, das erst ab Stufe 30 gelernt wird; ohne
-- Ersatz blieb die Schildhand bis dahin ohne Gift und ohne Auswahl (Sven, 0.2.3).
function Weapons.Effective(hand)
	if not IsRogue() then return nil end
	local entry = Weapons.Find(db()[hand])
	-- Gespeicherte Auswahl gilt auch, wenn der Client das Rezept (noch) nicht als gelernt meldet,
	-- z. B. direkt nach dem Einloggen, solange Fläschchen in den Taschen sind.
	if entry and (Knows(entry) or select(2, Weapons.BestItem(entry.items)) > 0) then return entry end
	for _, candidate in ipairs(POISONS) do
		if Knows(candidate) then return candidate end
	end
	return nil
end

-- Item-Helfer ------------------------------------------------------------------

local GetItemCountAPI = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetItemInfoAPI = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstantAPI = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

function Weapons.Count(itemID)
	local ok, count = pcall(GetItemCountAPI, itemID)
	return ok and Safe(count) or 0
end

function Weapons.ItemIcon(itemID)
	local ok, _, _, _, _, icon = pcall(GetItemInfoInstantAPI, itemID)
	return ok and Safe(icon) or 134400
end

-- Name aus dem Item-Cache; fehlt er, fordert der Client ihn an (GET_ITEM_INFO_RECEIVED).
function Weapons.ItemName(itemID)
	local ok, name = pcall(GetItemInfoAPI, itemID)
	name = ok and Safe(name) or nil
	if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
	return name
end

-- Mindeststufe aus dem Item-Cache; unbekannt zählt als benutzbar, der Client meldet sonst selbst.
local function Usable(itemID)
	local ok, _, _, _, _, minLevel = pcall(GetItemInfoAPI, itemID)
	minLevel = ok and Safe(minLevel) or nil
	return not minLevel or minLevel <= (UnitLevel("player") or 1)
end

-- Höchster benutzbarer Rang aus den Taschen und wie oft sich insgesamt auflegen lässt
-- (Summe aller benutzbaren Ränge: ist der höchste aufgebraucht, nimmt der Knopf den nächsten).
function Weapons.BestItem(items)
	local best, total = nil, 0
	for i = #items, 1, -1 do
		local id = items[i]
		local count = Weapons.Count(id)
		if count > 0 and Usable(id) then
			best = best or id
			total = total + count
		end
	end
	return best, total
end

local function WeaponClass(slot)
	local itemID = GetInventoryItemID("player", slot)
	if not itemID then return nil end
	local ok, _, _, _, _, _, classID, subclassID = pcall(GetItemInfoInstantAPI, itemID)
	if not ok then return nil end
	return Safe(classID), Safe(subclassID)
end

-- Art des Steins für die Waffe im Platz: "sharp", "blunt" oder nil (kein Stein passt).
function Weapons.StoneKind(slot)
	local classID, subclassID = WeaponClass(slot)
	if classID ~= 2 then return nil end
	return STONE_KIND[subclassID or -1]
end

-- Liegt im Platz eine Waffe (kein Schild, kein Gegenstand für die Schildhand)?
function Weapons.HasWeapon(slot)
	return WeaponClass(slot) == 2
end

-- Auswahl ändern; die Knöpfe übernehmen sie (im Kampf erst danach, sichere Attribute).
function Weapons:Select(hand, key)
	db()[hand] = key
	if self.RefreshButtons then self:RefreshButtons() end
	Imbue:RefreshOptions()
end

-- Optionsseite -----------------------------------------------------------------

local function RefreshButtons()
	if Weapons.RefreshButtons then Weapons:RefreshButtons() end
end

local function PoisonButtons(args, hand, order)
	for i, entry in ipairs(POISONS) do
		local base = entry.ranks[1]
		local function State()
			if not Knows(entry) then return "missing" end
			local effective = Weapons.Effective(hand)
			return effective and effective.key == entry.key and "on" or "off"
		end
		args[hand .. "_" .. entry.key] = {
			type = "execute",
			dialogControl = "ImbueSpellIcon",
			name = function() return SpellName(base) or entry.key end,
			desc = function()
				local state = State()
				return state == "missing" and L["Not learned yet"] or (state == "on" and L["Selected"] or L["Click to select"])
			end,
			image = function() return tostring(Weapons.SpellIcon(base)) .. "|" .. State() end,
			imageWidth = 32,
			imageHeight = 32,
			width = 0.5,
			order = order + i * 0.01,
			func = function()
				if State() == "missing" then return end
				Weapons:Select(hand, entry.key)
			end,
		}
	end
end

local function Toggle(key, name, desc, order, after)
	return {
		type = "toggle",
		name = name,
		desc = desc,
		width = "full",
		order = order,
		get = function() return db()[key] end,
		set = function(_, value)
			db()[key] = value
			if after then after() end
		end,
	}
end

local args = {
	preview = { type = "description", dialogControl = "ImbuePreview", name = "weapons", order = 0 },
	usage = { type = "description", name = L["WEAPONS_USAGE"], fontSize = "medium", order = 0.5 },
	notRogue = {
		type = "description",
		name = L["WEAPONS_NOT_ROGUE"],
		fontSize = "medium",
		order = 0.6,
		hidden = function() return IsRogue() end,
	},
	mainHeader = { type = "header", name = L["Main hand"], order = 1, hidden = function() return not IsRogue() end },
	offHeader = { type = "header", name = L["Off hand"], order = 3, hidden = function() return not IsRogue() end },
	optionsHeader = { type = "header", name = L["Display"], order = 5 },
	showButtons = Toggle("showButtons", L["Show weapon buttons"], L["WEAPONS_BUTTONS_DESC"], 5.1, RefreshButtons),
	locked = Toggle("locked", L["Lock position"], L["WEAPONS_LOCK_DESC"], 5.2),
	hideInCombat = Toggle("hideInCombat", L["Hide in combat"], L["WEAPONS_COMBAT_DESC"], 5.3, RefreshButtons),
	scale = {
		type = "range",
		dialogControl = "ImbueSlider",
		name = L["Size"],
		min = 0.5, max = 2, step = 0.05, isPercent = true,
		order = 5.4,
		get = function() return db().scale end,
		set = function(_, value)
			db().scale = value
			RefreshButtons()
		end,
	},
	gap = {
		type = "range",
		dialogControl = "ImbueSlider",
		name = L["Button spacing"],
		desc = L["WEAPONS_GAP_DESC"],
		min = 0, max = 60, step = 1,
		order = 5.45,
		get = function() return Weapons.CurrentGap and Weapons.CurrentGap() or db().gap or 6 end,
		set = function(_, value)
			db().gap = value
			RefreshButtons()
		end,
	},
	resetGap = {
		type = "execute",
		name = L["Spacing like action bar"],
		order = 5.46,
		func = function()
			db().gap = nil
			RefreshButtons()
			Imbue:RefreshOptions()
		end,
	},
	resetPosition = {
		type = "execute",
		name = L["Reset position"],
		order = 5.5,
		func = function()
			local p = Weapons.DEFAULT_POINT
			db().point = { p[1], p[2], p[3], p[4] }
			RefreshButtons()
		end,
	},
	warnHeader = { type = "header", name = L["Warning when running low"], order = 6 },
	warnSeconds = {
		type = "range",
		dialogControl = "ImbueSlider", -- Blizzards Regler aus dem Optionsmenü
		name = L["Warn at remaining time"],
		desc = L["WEAPONS_WARNTIME_DESC"],
		min = 5, max = 900, step = 5,
		arg = { time = true }, -- Wert als m:ss statt roher Sekunden
		order = 6.1,
		get = function() return db().warnSeconds end,
		set = function(_, value) db().warnSeconds = value end,
	},
	warnPulse = Toggle("warnPulse", L["Pulse the frame"], L["WEAPONS_PULSE_DESC"], 6.2, RefreshButtons),
	warnScreen = Toggle("warnScreen", L["Screen message"], L["WEAPONS_SCREEN_DESC"], 6.3),
	warnChat = Toggle("warnChat", L["Chat message"], L["WEAPONS_CHAT_DESC"], 6.4),
	warnNoPoison = Toggle("warnNoPoison", L["No poison at combat start"], L["WEAPONS_NOPOISON_DESC"], 6.5),
}
PoisonButtons(args, "mainHand", 2)
PoisonButtons(args, "offHand", 4)
for key, option in pairs(args) do
	if key:find("^mainHand_") or key:find("^offHand_") then
		option.hidden = function() return not IsRogue() end
	end
end

Imbue.optionPages.weapons = {
	type = "group",
	name = L["Weapons"],
	order = 30,
	-- Für die Übersicht: Kurzbeschreibung (arg, weil AceConfig keine eigenen Schlüssel erlaubt).
	arg = {
		status = function() return db().showButtons end,
		setStatus = function(value)
			db().showButtons = value and true or false
			RefreshButtons()
		end,
		summary = function() return L["WEAPONS_CARD"] end,
		icon = "Interface\\Icons\\Ability_Poisons",
	},
	args = args,
}
