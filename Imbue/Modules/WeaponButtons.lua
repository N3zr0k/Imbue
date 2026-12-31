local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Zwei Knöpfe im Aktionsleisten-Stil: links Waffenhand, rechts Schildhand.
-- Linksklick legt das gewählte Gift auf, Shift+Linksklick den passenden Wetz-/Gewichtsstein,
-- Rechtsklick öffnet die Giftauswahl, Alt+Ziehen verschiebt beide Knöpfe.
-- Auflegen braucht einen sicheren Knopf (Item benutzen + Waffenplatz anklicken). Seine Attribute
-- lassen sich im Kampf nicht ändern; Änderungen warten dann bis PLAYER_REGEN_ENABLED.
-- Bibliotheken geprüft: LibActionButton-1.0 hängt an Aktionsleisten-Plätzen und passt nicht auf
-- Item+Waffenplatz; das Pulsieren ist ein kleiner eigener Verlauf statt LibCustomGlow.
local Weapons = Imbue:GetModule("Weapons")
local Safe, IsRogue = Imbue.Safe, Imbue.IsRogue
local db, SLOTS, STONES = Weapons.db, Weapons.SLOTS, Weapons.STONES

local HANDS = { "mainHand", "offHand" }
local SIZE, GAP = 36, 8 -- SIZE wird beim Bau auf die Vorlagengröße des Clients gesetzt
local GREEN = { 0x5f / 255, 1, 0x4f / 255 } -- Primärfarbe der Marke (#5FFF4F)
local POISON_BORDER = "ui-debuff-border-poison-icon"
local POISON_BORDER_PLAIN = "ui-debuff-border-poison-noicon"
local POISON_DROP = "RaidFrame-Icon-DebuffPoison"

local holder, flyout
local buttons, states = {}, {}
local warned, pending = {}, {}
local secureDirty = false

local function HasAtlas(name)
	if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
	local ok, info = pcall(C_Texture.GetAtlasInfo, name)
	return ok and info ~= nil
end

local function FormatTime(seconds)
	if seconds >= 3600 then return ("%dh"):format(math.floor(seconds / 3600 + 0.5)) end
	if seconds >= 60 then return ("%dm"):format(math.ceil(seconds / 60)) end
	return ("%d"):format(math.max(0, math.floor(seconds)))
end

-- Waffenverzauberung -------------------------------------------------------------

-- Restzeit (s), Ladungen und Verzauberungs-ID eines Waffenplatzes oder nil.
local function EnchantInfo(slot)
	if not GetWeaponEnchantInfo then return nil end
	local v = { pcall(GetWeaponEnchantInfo) }
	if not v[1] then return nil end
	local base = slot == 16 and 1 or 5
	if not Safe(v[base + 1]) then return nil end
	-- Direkt nach dem Auflegen meldet der Client die Verzauberung kurz ohne Dauer (0 ms). Das ist
	-- noch keine Restzeit; sonst kam sofort die Warnung „läuft in 0 ab“ (Sven, 0.2.12).
	local ms = Safe(v[base + 2]) or 0
	if ms <= 0 then return nil end
	return ms / 1000, Safe(v[base + 3]) or 0, Safe(v[base + 4])
end

-- Giftnamen → Item. Wird neu gebaut, sobald der Item-Cache weitere Namen liefert.
local poisonByName
local function PoisonNames()
	if poisonByName then return poisonByName, true end
	local map, complete = {}, true
	for _, entry in ipairs(Weapons.POISONS) do
		for _, id in ipairs(entry.items) do
			local name = Weapons.ItemName(id)
			if name then map[name] = { itemID = id, key = entry.key } else complete = false end
		end
	end
	if complete then poisonByName = map end
	return map, complete
end

local scanner
local function TooltipLines(slot)
	local lines = {}
	if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
		local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
		if ok and type(data) == "table" and data.lines then
			for _, line in ipairs(data.lines) do
				local text = Safe(line.leftText)
				if text then lines[#lines + 1] = text end
			end
			return lines
		end
	end
	if not scanner then
		scanner = CreateFrame("GameTooltip", "ImbueWeaponScanTooltip", nil, "GameTooltipTemplate")
	end
	scanner:SetOwner(WorldFrame, "ANCHOR_NONE")
	scanner:ClearLines()
	pcall(scanner.SetInventoryItem, scanner, "player", slot)
	for i = 1, scanner:NumLines() do
		local fs = _G["ImbueWeaponScanTooltipTextLeft" .. i]
		local text = fs and Safe(fs:GetText())
		if text then lines[#lines + 1] = text end
	end
	scanner:Hide()
	return lines
end

-- Welches Gift liegt auf? Der Tooltip zeigt den Giftnamen wie das Fläschchen („… VI (30 Min.)“).
-- Wetzsteine erscheinen dort nur als Wirkung („Geschärft …“); dafür merkt sich Imbue,
-- was es selbst aufgelegt hat, und erkennt es an der passenden Ablaufzeit wieder.
-- Verzauberungs-IDs der Classic-Gifte (GetWeaponEnchantInfo, 4. bzw. 8. Wert), sprachunabhängig.
-- Ergänzt den Tooltip-Abgleich; unbekannte IDs entscheiden nichts.
local POISON_ENCHANTS = {
	[323] = true, [324] = true, [325] = true, [623] = true, [624] = true, [625] = true, -- Sofort wirkend
	[7] = true, [8] = true, [626] = true, [627] = true, [2630] = true,                -- Tödlich
	[22] = true, [603] = true,                                                       -- Verkrüppelnd
	[35] = true, [23] = true, [643] = true,                                          -- Gedankenbenebelnd
	[703] = true, [704] = true, [705] = true, [706] = true,                          -- Wund
}

-- Verzauberungs-IDs der Wetz- und Gewichtssteine, ebenso sprachunabhängig. Fehlte bisher: Erkannt
-- wurde nur über „Geschärft“/„Beschwert“ im Tooltip oder über selbst Aufgelegtes.
local STONE_ENCHANTS = {
	[40] = true, [13] = true, [14] = true, [483] = true, [1643] = true, [2506] = true, -- Wetzsteine
	[19] = true, [20] = true, [21] = true, [484] = true, [1703] = true,               -- Gewichtssteine
}

local function Identify(slot, remaining, enchantID)
	local names = PoisonNames()
	for _, text in ipairs(TooltipLines(slot)) do
		local plain = text:gsub("%s*%b()", ""):gsub("^%s+", ""):gsub("%s+$", "")
		local hit = names[plain]
		if hit then return hit.itemID, "poison" end
	end
	if enchantID and POISON_ENCHANTS[enchantID] then return nil, "poison" end
	if enchantID and STONE_ENCHANTS[enchantID] then
		local applied = Imbue.db.char.weaponsApplied
		local memo = applied and applied[slot]
		local known = memo and memo.kind == "stone" and math.abs(time() + remaining - memo.expires) < 120
		return known and memo.itemID or nil, "stone"
	end
	-- Steine nennt der Tooltip nur mit ihrer Wirkung (deDE „Geschärft“, Sven); irgendwo in der Zeile,
	-- falls der Client etwas voranstellt.
	for _, text in ipairs(TooltipLines(slot)) do
		for _, key in ipairs({ "ENCHANT_SHARPENED", "ENCHANT_WEIGHTED" }) do
			local word = L[key]
			if word and word ~= "" and text:find(word, 1, true) then return nil, "stone" end
		end
	end
	local applied = Imbue.db.char.weaponsApplied
	local memo = applied and applied[slot]
	if memo and math.abs(time() + remaining - memo.expires) < 120 then return memo.itemID, memo.kind end
	-- Ohne Treffer bleibt es offen (zählt als Gift). Die frühere Regel „kein Giftname = Stein“
	-- machte Gifte zu Steinen, solange der Tooltip noch nicht aktuell war (Sven, 0.2.12).
	return nil, nil
end

-- Stein neben dem Gift ------------------------------------------------------------------
-- Im Forever-Client bleibt ein Stein neben dem Gift auf der Waffe, GetWeaponEnchantInfo meldet je
-- Hand aber nur eine Verzauberung (dann das Gift). Die Steinzeit kommt dann aus der Tooltip-Zeile
-- („Geschärft (+2 Schaden) (28 Min.)“) und, sekundengenau, aus dem gemerkten Ablaufzeitpunkt (Sven).

-- Dauer in Klammern: Zahl + Einheit (deDE Sek./Min./Std., enUS sec/min/hour[s]).
local function ParseDuration(text)
	local value, unit
	for v, u in text:gmatch("%((%d+)%s*([^%d%s%)]+)%)") do value, unit = tonumber(v), u:lower() end
	if not value then return nil end
	local first = unit:sub(1, 1)
	if first == "h" or unit:sub(1, 2) == "st" then return value * 3600 end
	if first == "m" then return value * 60 end
	if first == "s" then return value end
	return nil
end

local stoneCache = {}
-- true/false (Steinzeile im Tooltip?) und deren Dauer in Sekunden; je Platz höchstens einmal pro Sekunde gelesen.
local function StoneLine(slot)
	local c, now = stoneCache[slot], GetTime()
	if c and now - c.at < 1 then return c.found, c.seconds end
	local found, seconds = false, nil
	for _, text in ipairs(TooltipLines(slot)) do
		for _, key in ipairs({ "ENCHANT_SHARPENED", "ENCHANT_WEIGHTED" }) do
			local word = L[key]
			if word and word ~= "" and text:find(word, 1, true) then
				found, seconds = true, ParseDuration(text)
			end
		end
	end
	stoneCache[slot] = { at = now, found = found, seconds = seconds }
	return found, seconds
end

local function StoneMemo(slot, itemID, expires)
	Imbue.db.char.weaponsStone = Imbue.db.char.weaponsStone or {}
	Imbue.db.char.weaponsStone[slot] = { itemID = itemID, expires = expires }
end

-- Restzeit (s) und Item des Steins oder nil.
local function StoneRemaining(s, remaining)
	local memos = Imbue.db.char.weaponsStone
	local memo = memos and memos[s.slot]
	if s.activeKind == "stone" then return remaining, s.activeItem or (memo and memo.itemID) end
	local found, seconds = StoneLine(s.slot)
	if not found then return nil end
	local left = memo and memo.expires - time()
	if left and left <= 0 then left = nil end
	-- Tooltip zeigt nur volle Minuten; der gemerkte Wert ist genauer, solange er dazu passt.
	if seconds and left and math.abs(left - seconds) <= 90 then return left, memo.itemID end
	if seconds then return seconds, nil end
	return left, left and memo.itemID or nil
end

-- Zustand je Hand -----------------------------------------------------------------

local function Compute(hand)
	local slot = SLOTS[hand]
	local s = { slot = slot, hasWeapon = Weapons.HasWeapon(slot) }
	do
		local entry = Weapons.Effective(hand)
		if entry then
			s.entry = entry
			s.poison, s.poisonCount = Weapons.BestItem(entry.items)
			s.poisonIcon = Weapons.ItemIcon(s.poison or entry.items[#entry.items])
		end
	end
	local kind = Weapons.StoneKind(slot)
	if kind then
		s.stoneKind = kind
		s.stone, s.stoneCount = Weapons.BestItem(STONES[kind])
		s.stoneIcon = Weapons.ItemIcon(s.stone or STONES[kind][1])
	end
	-- Ohne Gift (kein Schurke, noch keins gelernt) legt schon der Linksklick den Stein auf.
	s.stoneOnly = s.entry == nil
	return s
end

-- Grundgröße wie Blizzards Aktionsknöpfe (Sven): Knöpfe sind intern 36 px; der Faktor bringt sie
-- auf die Bildschirmgröße von ActionButton1, samt Skalierung der Aktionsleiste. Retail-Leisten haben 45 px.
local function ActionBarScale()
	local ref = _G.ActionButton1 or _G.MultiBarBottomLeftButton1
	if not ref then return 1 end
	local w, eff = Safe(ref:GetWidth()), Safe(ref:GetEffectiveScale())
	local base = UIParent:GetEffectiveScale()
	if not (w and eff and w > 0 and base > 0) then return 1 end
	return (w * eff) / (SIZE * base)
end

-- Abstand wie zwischen Blizzards Aktionsknöpfen (Sven), umgerechnet auf die Knopfgröße hier.
-- Classic-Leisten haben 6 px; gemessen wird ActionButton1 → ActionButton2.
function Weapons.ActionBarGap()
	local a, b = _G.ActionButton1, _G.ActionButton2
	if a and b then
		local right, left, w = Safe(a:GetRight()), Safe(b:GetLeft()), Safe(a:GetWidth())
		if right and left and w and w > 0 and left >= right then
			return math.floor((left - right) * SIZE / w + 0.5)
		end
	end
	return 6
end

local function CurrentGap()
	return db().gap or Weapons.ActionBarGap()
end
Weapons.CurrentGap = CurrentGap

-- Sichere Attribute; nur außerhalb des Kampfs.
local function ApplySecure()
	if not holder then return end
	if InCombatLockdown() then
		secureDirty = true
		return
	end
	secureDirty = false
	for _, hand in ipairs(HANDS) do
		local b, s = buttons[hand], states[hand]
		-- Stein im Vordergrund (läuft vor dem Gift ab): Linksklick legt dann den Stein auf.
		s.secureStone = s.stoneOnly or s.stoneFront
		local primary = s.secureStone and s.stone or s.poison
		if not s.hasWeapon then primary = nil end
		local stone = s.hasWeapon and s.stone or nil
		-- Auswahl offen (Sven): ein Klick auf die Knöpfe schließt sie nur und legt nichts auf.
		if flyout and flyout:IsShown() then primary, stone = nil, nil end
		b:SetAttribute("target-slot", s.slot)
		b:SetAttribute("type1", primary and "item" or "imbueNoop")
		b:SetAttribute("item1", primary and ("item:" .. primary) or nil)
		-- Ohne eigenen Eintrag fiele Shift+Klick auf type1 zurück und legte doch das Gift auf.
		b:SetAttribute("shift-type1", stone and "item" or "imbueNoop")
		b:SetAttribute("shift-item1", stone and ("item:" .. stone) or nil)
		-- Alt+Klick ist zum Verschieben da und soll nichts auflegen.
		b:SetAttribute("alt-type1", "imbueNoop")
	end
	local p = db().point or Weapons.DEFAULT_POINT
	holder:ClearAllPoints()
	holder:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	holder:SetScale((db().scale or 1) * ActionBarScale())
	-- Knöpfe hängen links und rechts am Halter; seine Breite bestimmt den Abstand.
	holder:SetSize(SIZE * 2 + CurrentGap(), SIZE)
	UnregisterStateDriver(holder, "visibility")
	if not (db().showButtons and Weapons:IsEnabled()) then
		holder:Hide()
	elseif db().hideInCombat then
		RegisterStateDriver(holder, "visibility", "[combat] hide; show")
	else
		holder:Show()
	end
end

-- Anzeige ---------------------------------------------------------------------------

-- Warnmeldung mit ausgeschriebener Einheit (Sven: am Bildschirm muss klar sein, ob Sekunden oder Minuten).
local function WarnTime(seconds)
	if seconds >= 60 then
		local m = math.ceil(seconds / 60)
		return (m == 1 and L["WEAPONS_MINUTE"] or L["WEAPONS_MINUTES"]):format(m)
	end
	local s = math.max(1, math.floor(seconds))
	return (s == 1 and L["WEAPONS_SECOND"] or L["WEAPONS_SECONDS"]):format(s)
end

local function Warn(hand, name, remaining)
	local text = L["WEAPONS_WARN"]:format(hand == "mainHand" and L["Main hand"] or L["Off hand"], name, WarnTime(remaining))
	if db().warnChat then Imbue:Print(text) end
	if db().warnScreen then
		if RaidNotice_AddMessage and RaidWarningFrame then
			RaidNotice_AddMessage(RaidWarningFrame, text, { r = GREEN[1], g = GREEN[2], b = GREEN[3] })
		elseif UIErrorsFrame then
			UIErrorsFrame:AddMessage(text, GREEN[1], GREEN[2], GREEN[3])
		end
	end
end

local function SetBorder(b, poisoned, stoned)
	stoned = stoned and not poisoned
	b.poisonBorder:SetShown(poisoned)
	b.poisonDrop:SetShown(poisoned and b.poisonDrop.needed)
	if stoned ~= b.stoneBorder:IsShown() then
		b.stoneBorder:SetShown(stoned)
		b.stoneSpark:SetShown(stoned)
		if stoned then b.stoneSpark.anim:Play() else b.stoneSpark.anim:Stop() end
	end
	b.normal:SetAlpha((poisoned or stoned) and 0 or (b.normalAlpha or 1))
end

-- Zeichnet einen Knopf (echter Knopf und Vorschau in den Optionen nutzen dasselbe).
-- p: icon, usable, count, countable, remaining (s oder nil), poisoned, stoned, low, charges.
function Weapons.Paint(b, p)
	b.icon:SetTexture(p.icon)
	-- Wie Blizzards Aktionsknopf, wenn eine Fähigkeit nicht nutzbar ist.
	local c = p.usable and 1 or 0.4
	b.icon:SetVertexColor(c, c, c)
	if p.poisoned then
		-- Gift liegt auf (Sven): statt des Vorrats die Aufladungen auf der Waffe, giftgrün; ohne
		-- Aufladungen bleibt die Ecke leer.
		local charges = p.charges or 0
		b.count:SetText(charges > 0 and charges or "")
		b.count:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
		b.count:SetShown(charges > 0)
	else
		b.count:SetText(p.count or 0)
		if (p.count or 0) > 0 then b.count:SetTextColor(1, 1, 1) else b.count:SetTextColor(1, 0.25, 0.25) end
		b.count:SetShown(p.countable and true or false)
	end
	SetBorder(b, p.poisoned and true or false, p.stoned and true or false)
	b.time:SetText(p.remaining and FormatTime(p.remaining) or "")
	if p.low then b.time:SetTextColor(GREEN[1], GREEN[2], GREEN[3]) else b.time:SetTextColor(1, 1, 1) end
	local pulse = p.low and db().warnPulse and true or false
	b.pulse.SetColor(p.stoned and true or false)
	if pulse ~= b.pulse:IsShown() then
		b.pulse:SetShown(pulse)
		if pulse then b.pulse.anim:Play() else b.pulse.anim:Stop() end
	end
end

local function UpdateButton(hand)
	local b, s = buttons[hand], states[hand]
	if not (b and s) then return end
	local remaining, charges, enchantID = EnchantInfo(s.slot)
	local shift = IsShiftKeyDown()
	local showStone = shift or s.stoneOnly
	local warnAt = db().warnSeconds or 300

	-- Sofort nach dem Auflegen merken, was es war (für Steine, die der Tooltip nicht nennt).
	local p = pending[s.slot]
	-- Erkannt am Sprung der Restzeit oder an einer neuen Verzauberungs-ID. Nur der Sprung reichte
	-- nicht: Stein (30 Min.) auf ein Gift mit mehr Restzeit (bis 60 Min.) lässt die Zeit fallen (Sven).
	if p and remaining and GetTime() - p.at < 15
		and (remaining > (p.before or -1) + 5 or (enchantID and enchantID ~= p.beforeID)) then
		Imbue.db.char.weaponsApplied = Imbue.db.char.weaponsApplied or {}
		Imbue.db.char.weaponsApplied[s.slot] = { itemID = p.itemID, kind = p.kind, expires = time() + remaining }
		if p.kind == "stone" then StoneMemo(s.slot, p.itemID, time() + remaining) end
		pending[s.slot] = nil
		s.identified = nil
	end
	-- Neu erkennen, sobald sich die Verzauberung ändert (andere ID oder Restzeit springt hoch) und
	-- danach noch 3 s lang: Der Tooltip zeigt beim Wechsel Gift ↔ Stein kurz noch das Alte, sonst
	-- blieb die alte Art hängen und die Zeiten landeten in der falschen Ansicht (Sven, 0.2.12).
	local now = GetTime()
	if remaining and (enchantID ~= s.identEnchant or (s.lastRemaining and remaining > s.lastRemaining + 5)) then
		s.identified, s.identUntil = nil, now + 3
	end
	-- Noch unbekannte Art alle 2 s neu prüfen: Lag beim ersten Lesen der Tooltip noch nicht vor,
	-- blieb ein Stein sonst dauerhaft „Gift“ und seine Restzeit fehlte in der Steinansicht (Sven).
	if remaining and s.activeKind == nil and now >= (s.identRetry or 0) then
		s.identified, s.identRetry = nil, now + 2
	end
	if remaining and (s.identified == nil or now < (s.identUntil or 0)) then
		s.activeItem, s.activeKind = Identify(s.slot, remaining, enchantID)
		s.identified, s.identEnchant = true, enchantID
	elseif not remaining then
		s.activeItem, s.activeKind, s.identified, s.identEnchant = nil, nil, nil, nil
	end
	s.lastRemaining = remaining
	-- Solange der Stein allein aufliegt, ist seine Zeit exakt bekannt: für später merken,
	-- auch wenn er aus den Taschen statt über den Knopf aufgelegt wurde.
	if remaining and s.activeKind == "stone" then
		local memos = Imbue.db.char.weaponsStone
		local old = memos and memos[s.slot]
		StoneMemo(s.slot, s.activeItem or (old and old.itemID), time() + remaining)
	end

	-- Läuft der Stein bald ab und das Gift länger, rückt der Stein auch ohne Shift nach vorn,
	-- mit weißem Pulsieren (Sven). Linksklick legt dann den Stein nach (außerhalb des Kampfs umgestellt).
	-- Ebenso ohne Gift: Liegt nur der Stein auf und läuft bald ab, rückt er nach vorn (Sven).
	local front = false
	if not showStone and remaining and s.stoneKind then
		if s.activeKind == "stone" then
			front = remaining <= warnAt
		else
			local stoneLeft = StoneRemaining(s, remaining)
			front = stoneLeft ~= nil and stoneLeft <= warnAt and remaining > stoneLeft
		end
	end
	if front ~= (s.stoneFront or false) then
		s.stoneFront = front
		ApplySecure()
	end
	if front then showStone = true end

	local icon, count, usable
	if showStone then
		icon, count = s.stoneIcon, s.stoneCount or 0
		usable = s.hasWeapon and s.stone ~= nil
	else
		icon, count = s.poisonIcon, s.poisonCount or 0
		usable = s.hasWeapon and s.poison ~= nil
	end
	-- Restzeit nur zu dem, was die Ansicht zeigt (Sven): Giftansicht = Restzeit des Gifts,
	-- Steinansicht (Shift oder ohne Gifte) = Restzeit des Steins. Unbekanntes zählt als Gift.
	local activeIsStone = s.activeKind == "stone"
	local shown, shownItem
	if showStone then
		shown, shownItem = StoneRemaining(s, remaining)
	elseif remaining and not activeIsStone then
		shown, shownItem = remaining, s.activeItem
	end
	-- Liegt das Gezeigte auf, zeigt der Knopf genau dieses Item.
	if shown then
		icon = (shownItem and Weapons.ItemIcon(shownItem)) or icon
	end
	if not icon then icon = GetInventoryItemTexture("player", s.slot) or 134400 end
	-- Ohne passenden Stein bzw. ohne gelerntes Gift gibt es nichts zu zählen.
	local countable = showStone and s.stoneKind ~= nil or not showStone and s.entry ~= nil
	local low = remaining and remaining <= warnAt
	local shownLow = shown and shown <= warnAt
	if low then
		-- Während gerade aufgelegt wird (bis 15 s), meldet der Client noch die alte Restzeit: keine Warnung.
		local applying = pending[s.slot] and GetTime() - pending[s.slot].at < 15
		if not warned[s.slot] and not applying then
			warned[s.slot] = true
			local name = s.activeItem and Weapons.ItemName(s.activeItem) or (hand == "mainHand" and L["Main hand"] or L["Off hand"])
			Warn(hand, name, remaining)
		end
	else
		warned[s.slot] = nil
	end
	Weapons.Paint(b, {
		icon = icon, usable = usable, count = count, countable = countable, remaining = shown,
		poisoned = shown ~= nil and not showStone, stoned = shown ~= nil and showStone,
		low = shownLow, charges = charges,
	})
	b.chargeCount = charges
	b.remaining = remaining
end

local function UpdateAll()
	for _, hand in ipairs(HANDS) do UpdateButton(hand) end
end

function Weapons:RefreshButtons()
	if not holder then return end
	for _, hand in ipairs(HANDS) do
		local old = states[hand]
		states[hand] = Compute(hand)
		-- Erkennung behalten, solange sich am Platz nichts geändert hat.
		if old then
			local new = states[hand]
			new.activeItem, new.activeKind, new.identified = old.activeItem, old.activeKind, old.identified
			new.identEnchant, new.identUntil, new.lastRemaining = old.identEnchant, old.identUntil, old.lastRemaining
			new.stoneFront = old.stoneFront
		end
	end
	ApplySecure()
	UpdateAll()
	if flyout and flyout:IsShown() then flyout:Hide() end
end

-- Tooltip -----------------------------------------------------------------------------

local function ItemLine(itemID, count)
	local name = itemID and Weapons.ItemName(itemID)
	return name and ("%s (%d)"):format(name, count or 0) or nil
end

local function ShowTooltip(b)
	local hand, s = b.hand, states[b.hand]
	if not s then return end
	GameTooltip:SetOwner(b, "ANCHOR_TOP")
	GameTooltip:AddLine(hand == "mainHand" and L["Main hand"] or L["Off hand"], 1, 1, 1)
	if not s.hasWeapon then
		GameTooltip:AddLine(L["No weapon equipped"], 1, 0.25, 0.25)
	elseif b.remaining then
		local name = s.activeItem and Weapons.ItemName(s.activeItem) or L["Unknown imbue"]
		GameTooltip:AddDoubleLine(name, FormatTime(b.remaining), GREEN[1], GREEN[2], GREEN[3], 1, 1, 1)
		if (b.chargeCount or 0) > 0 then GameTooltip:AddLine(L["Charges: %d"]:format(b.chargeCount), 0.8, 0.8, 0.8) end
	else
		GameTooltip:AddLine(L["Nothing applied"], 0.6, 0.6, 0.6)
	end
	-- Debug (/imbue debug): was die Erkennung sieht, grau wie der Debug-Tooltip der Weltobjekte.
	if Imbue:IsDebug() then
		local remaining, charges, enchantID = EnchantInfo(s.slot)
		GameTooltip:AddLine(("[Imbue] ID %s, %s s, %s, Art %s"):format(tostring(enchantID),
			remaining and math.floor(remaining) or "-", tostring(charges), tostring(s.activeKind)), 0.6, 0.6, 0.6)
		local found, seconds = StoneLine(s.slot)
		local stone = StoneRemaining(s, remaining)
		GameTooltip:AddLine(("[Imbue] Stein: Zeile %s, Tooltip %s s, Anzeige %s s"):format(tostring(found),
			tostring(seconds), stone and math.floor(stone) or "-"), 0.6, 0.6, 0.6)
		local memo = Imbue.db.char.weaponsApplied and Imbue.db.char.weaponsApplied[s.slot]
		if memo then
			GameTooltip:AddLine(("[Imbue] gemerkt %s %s, %d s"):format(tostring(memo.kind), tostring(memo.itemID),
				memo.expires - time()), 0.6, 0.6, 0.6)
		end
		for _, text in ipairs(TooltipLines(s.slot)) do GameTooltip:AddLine("[Imbue] " .. text, 0.6, 0.6, 0.6) end
	end
	GameTooltip:AddLine(" ")
	local leftStone = s.secureStone or s.stoneOnly
	local leftItem = leftStone and s.stone or s.poison
	local leftCount = leftStone and s.stoneCount or s.poisonCount
	GameTooltip:AddDoubleLine(L["Left-click"], ItemLine(leftItem, leftCount) or L["Nothing in your bags"], 1, 0.82, 0, 1, 1, 1)
	if not s.stoneOnly then
		local stone = s.stoneKind and (ItemLine(s.stone, s.stoneCount) or L["Nothing in your bags"]) or L["No fitting stone"]
		GameTooltip:AddDoubleLine(L["Shift-left-click"], stone, 1, 0.82, 0, 1, 1, 1)
		GameTooltip:AddDoubleLine(L["Right-click"], L["Choose poison"], 1, 0.82, 0, 1, 1, 1)
	end
	if not db().locked then GameTooltip:AddDoubleLine(L["Alt-drag"], L["Move"], 1, 0.82, 0, 1, 1, 1) end
	GameTooltip:Show()
end

-- Giftauswahl --------------------------------------------------------------------------

-- Richtung mit dem meisten Platz: unten im Bild nach oben, oben nach unten, sonst zur Bildmitte hin.
local function Direction(anchor)
	local x, y = anchor:GetCenter()
	if not (x and y) then return "UP" end
	local scale = anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()
	x, y = x * scale, y * scale
	local w, h = UIParent:GetWidth(), UIParent:GetHeight()
	if y < h * 0.35 then return "UP" end
	if y > h * 0.65 then return "DOWN" end
	return x < w / 2 and "RIGHT" or "LEFT"
end

local STEP = {
	UP = { "BOTTOM", "TOP", 0, 1 }, DOWN = { "TOP", "BOTTOM", 0, -1 },
	LEFT = { "RIGHT", "LEFT", -1, 0 }, RIGHT = { "LEFT", "RIGHT", 1, 0 },
}

-- Knopf aus Blizzards eigener ActionButtonTemplate (Sven: Rahmen und Symbol genau wie ein
-- Aktionsknopf). So stimmen Rahmen, Symbolmaske, Drück- und Hover-Grafik mit der Aktionsleiste des
-- jeweiligen Clients überein. Die Vorlage ist für „ActionButtonTemplate + SecureActionButtonTemplate“
-- ohne Aktionsplatz ausgelegt. Fehlt sie, entsteht ein schlichter Nachbau mit den Classic-Grafiken.
local function NewActionButton(name, parent, secure)
	-- Reihenfolge wie Blizzards ActionBarButtonTemplate: die sichere Vorlage zuletzt, sonst
	-- überschreibt die Flyout-Vorlage den sicheren Klick und Linksklick legt nichts mehr auf (0.2.3).
	local templates = secure and "ActionButtonTemplate, SecureActionButtonTemplate" or "ActionButtonTemplate"
	local ok, b = pcall(CreateFrame, "CheckButton", name, parent, templates)
	if ok and b and b.icon then
		b.normal = b.NormalTexture or b:GetNormalTexture()
		b.count = b.Count or _G[(name or "") .. "Count"]
		b.textLayer = b.TextOverlayContainer or b
		for _, key in ipairs({ "HotKey", "Name", "Border", "Flash", "NewActionTexture", "SpellHighlightTexture" }) do
			if b[key] then b[key]:Hide() end
		end
		if b.HotKey then b.HotKey:SetAlpha(0) end
		if b.Name then b.Name:SetAlpha(0) end
		return b
	end
	b = CreateFrame("CheckButton", name, parent, secure and "SecureActionButtonTemplate" or nil)
	b:SetSize(36, 36)
	b.icon = b:CreateTexture(nil, "BACKGROUND")
	b.icon:SetAllPoints()
	b.normal = b:CreateTexture(nil, "OVERLAY")
	b.normal:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	b.normal:SetSize(66, 66)
	b.normal:SetPoint("CENTER", 0, -1)
	b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	b.count:SetJustifyH("RIGHT")
	b.textLayer = b
	return b
end

local function CreateFlyout()
	flyout = CreateFrame("Frame", "ImbueWeaponFlyout", UIParent)
	flyout:SetFrameStrata("DIALOG")
	flyout:SetSize(1, 1)
	flyout:Hide()
	flyout:EnableMouse(true)
	flyout.bg = flyout:CreateTexture(nil, "BACKGROUND")
	flyout.bg:SetColorTexture(0.106, 0.122, 0.141, 0.9) -- #1B1F24
	flyout.entries = {}
	tinsert(UISpecialFrames, "ImbueWeaponFlyout") -- Esc schließt die Auswahl
	-- Geöffnet sind die Knöpfe stumm geschaltet; geschlossen legt Linksklick wieder auf.
	flyout:SetScript("OnShow", ApplySecure)
	flyout:SetScript("OnHide", ApplySecure)
	flyout:RegisterEvent("PLAYER_REGEN_DISABLED")
	pcall(flyout.RegisterEvent, flyout, "GLOBAL_MOUSE_DOWN")
	flyout:SetScript("OnEvent", function(self, event)
		if event == "GLOBAL_MOUSE_DOWN" then
			-- Der Rahmen selbst ist 1×1 ohne Fläche; maßgeblich sind die Einträge. Vorher schloss
			-- schon das Drücken auf einen Eintrag die Auswahl, bevor der Klick ankam (Sven, 0.2.4).
			-- Klicks auf die Waffenknöpfe schließen die Auswahl selbst (PostClick), nach dem Klick.
			for _, button in pairs(buttons) do
				if button:IsMouseOver() then return end
			end
			for _, e in ipairs(self.entries) do
				if e:IsShown() and e:IsMouseOver() then return end
			end
		end
		self:Hide()
	end)
end

local function FlyoutEntry(i)
	local e = flyout.entries[i]
	if e then return e end
	e = NewActionButton("ImbueWeaponFlyoutEntry" .. i, flyout, false)
	e:SetScript("OnDragStart", nil)
	e:SetScript("OnClick", function(self)
		Weapons:Select(flyout.hand, self.key)
		if InCombatLockdown() then Imbue:Print(L["WEAPONS_AFTER_COMBAT"]) end
		flyout:Hide()
	end)
	e:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.itemID and GameTooltip.SetItemByID then
			GameTooltip:SetItemByID(self.itemID)
		else
			GameTooltip:AddLine(self.name or "?", 1, 1, 1)
		end
		GameTooltip:Show()
	end)
	e:SetScript("OnLeave", function() GameTooltip:Hide() end)
	flyout.entries[i] = e
	return e
end

local function OpenFlyout(b)
	if not flyout then CreateFlyout() end
	if flyout:IsShown() and flyout.owner == b then
		flyout:Hide()
		return
	end
	local dir = STEP[Direction(b)]
	local shown, prev = 0, nil
	for _, entry in ipairs(Weapons.POISONS) do
		if Weapons.Knows(entry) then
			shown = shown + 1
			local e = FlyoutEntry(shown)
			local best, total = Weapons.BestItem(entry.items)
			e.key, e.itemID = entry.key, best or entry.items[#entry.items]
			e.name = Imbue.SpellName(entry.ranks[1])
			e.icon:SetTexture(Weapons.ItemIcon(e.itemID))
			local c = total > 0 and 1 or 0.4
			e.icon:SetVertexColor(c, c, c)
			e.count:SetText(total)
			-- Gewähltes Gift wie ein aktiver Aktionsknopf: Blizzards „Checked“-Leuchten.
			local effective = Weapons.Effective(b.hand)
			e:SetChecked(effective ~= nil and effective.key == entry.key)
			e:ClearAllPoints()
			if prev then
				e:SetPoint(dir[1], prev, dir[2], dir[3] * 4, dir[4] * 4)
			else
				e:SetPoint(dir[1], b, dir[2], dir[3] * 6, dir[4] * 6)
			end
			e:Show()
			prev = e
		end
	end
	for i = shown + 1, #flyout.entries do flyout.entries[i]:Hide() end
	if shown == 0 then
		Imbue:Print(L["WEAPONS_NO_POISONS"])
		return
	end
	-- Hintergrund über alle Einträge spannen: erster und letzter Eintrag begrenzen ihn.
	local first, last = flyout.entries[1], flyout.entries[shown]
	flyout.bg:ClearAllPoints()
	if dir[3] ~= 0 then
		local l, r = dir[3] > 0 and first or last, dir[3] > 0 and last or first
		flyout.bg:SetPoint("TOPLEFT", l, "TOPLEFT", -4, 4)
		flyout.bg:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 4, -4)
	else
		local top, bottom = dir[4] > 0 and last or first, dir[4] > 0 and first or last
		flyout.bg:SetPoint("TOPLEFT", top, "TOPLEFT", -4, 4)
		flyout.bg:SetPoint("BOTTOMRIGHT", bottom, "BOTTOMRIGHT", 4, -4)
	end
	flyout:SetScale(holder:GetEffectiveScale() / UIParent:GetEffectiveScale())
	flyout.owner, flyout.hand = b, b.hand
	flyout:Show()
end

-- Knöpfe ------------------------------------------------------------------------------

-- Grüner Verlauf vom Rand nach innen; tex = weiße Fläche, die per Verlauf eingefärbt wird.
local function Gradient(tex, orientation, fromAlpha, toAlpha, r, g, b)
	tex:SetColorTexture(1, 1, 1, 1)
	if not r then r, g, b = GREEN[1], GREEN[2], GREEN[3] end
	if tex.SetGradientAlpha then
		tex:SetGradientAlpha(orientation, r, g, b, fromAlpha, r, g, b, toAlpha)
	elseif CreateColor then
		tex:SetGradient(orientation, CreateColor(r, g, b, fromAlpha), CreateColor(r, g, b, toAlpha))
	end
end

-- Leuchten bei wenig Restzeit nach dem Vorbild des Uhr-Leuchtens in Can't Play Forever (Sven):
-- additive, giftgrüne Innenfläche plus weicher Verlauf, der am Rahmen am hellsten ist und nach
-- innen ausläuft. Alles additiv (ADD), damit das Symbol durchscheint statt grau überdeckt zu werden;
-- an Blizzards Symbolmaske gebunden, damit die runden Ecken des Aktionsknopfs passen.
-- Pulsieren als weiche Sinuskurve zwischen 25 % und 100 % statt hartem Auf und Ab.
local PULSE_PERIOD, PULSE_FILL, PULSE_EDGE, PULSE_DEPTH = 1.6, 0.30, 0.85, 0.42

local function CreatePulse(b)
	local f = CreateFrame("Frame", nil, b)
	f:SetAllPoints(b.icon)
	f:SetFrameLevel(b:GetFrameLevel() + 2)
	-- Eigene Maske im selben Frame wie die Leuchtflächen, nach Blizzards Symbolmaske (Atlas und Größe).
	local mask
	if b.IconMask and f.CreateMaskTexture and HasAtlas("UI-HUD-ActionBar-IconFrame-Mask") then
		mask = f:CreateMaskTexture()
		mask:SetAtlas("UI-HUD-ActionBar-IconFrame-Mask", true)
		mask:SetAllPoints(b.IconMask)
	end
	local layers = {}
	local function Layer()
		local tex = f:CreateTexture(nil, "OVERLAY")
		tex:SetBlendMode("ADD")
		if mask and tex.AddMaskTexture then tex:AddMaskTexture(mask) end
		layers[#layers + 1] = tex
		return tex
	end
	local fill = Layer()
	fill:SetAllPoints()
	fill:SetColorTexture(GREEN[1], GREEN[2], GREEN[3], PULSE_FILL)
	-- Randverläufe; Tiefe als Anteil der Knopfgröße, damit es bei jeder Größe gleich aussieht.
	local edges = {
		{ "TOPLEFT", "BOTTOMLEFT", "HORIZONTAL", PULSE_EDGE, 0, "width" },
		{ "TOPRIGHT", "BOTTOMRIGHT", "HORIZONTAL", 0, PULSE_EDGE, "width" },
		{ "TOPLEFT", "TOPRIGHT", "VERTICAL", 0, PULSE_EDGE, "height" },   -- VERTICAL: erst unten, dann oben
		{ "BOTTOMLEFT", "BOTTOMRIGHT", "VERTICAL", PULSE_EDGE, 0, "height" },
	}
	local edgeTex = {}
	for i, e in ipairs(edges) do
		local tex = Layer()
		tex:SetPoint(e[1])
		tex:SetPoint(e[2])
		tex.side = e[6]
		Gradient(tex, e[3], e[4], e[5])
		edgeTex[i] = tex
	end
	-- Farbe umschalten: giftgrün fürs Gift, weiß für den Stein (Sven).
	function f.SetColor(white)
		if f.white == white then return end
		f.white = white
		local r, g, bl = GREEN[1], GREEN[2], GREEN[3]
		if white then r, g, bl = 1, 1, 1 end
		fill:SetColorTexture(r, g, bl, PULSE_FILL)
		for i, e in ipairs(edges) do Gradient(edgeTex[i], e[3], e[4], e[5], r, g, bl) end
	end
	f:SetScript("OnSizeChanged", function(self, w, h)
		for _, tex in ipairs(layers) do
			if tex.side == "width" then tex:SetWidth(w * PULSE_DEPTH) elseif tex.side == "height" then tex:SetHeight(h * PULSE_DEPTH) end
		end
	end)
	local w, h = b:GetSize()
	f:GetScript("OnSizeChanged")(f, w, h)
	local started = 0
	local function Tick(self)
		local phase = ((GetTime() - started) % PULSE_PERIOD) / PULSE_PERIOD
		self:SetAlpha(0.25 + 0.75 * (0.5 + 0.5 * math.sin(phase * 2 * math.pi - math.pi / 2)))
	end
	-- Gleiche Schnittstelle wie vorher (anim:Play/Stop), damit Paint unverändert bleibt.
	f.anim = {
		Play = function()
			started = GetTime()
			f:SetScript("OnUpdate", Tick)
		end,
		Stop = function()
			f:SetScript("OnUpdate", nil)
		end,
	}
	f:Hide()
	b.pulse = f
end

local function CreatePoisonBorder(b)
	-- Blizzards Aura-Rahmen für Gift (Retail-Atlas). Fehlt er im Client: Rahmen ohne Tropfen
	-- plus eigener Tropfen, zuletzt ein schlichter grüner Rahmen.
	-- Ersetzt Blizzards Knopfrahmen (NormalTexture wird ausgeblendet). Mittig um den Knopf, nicht an
	-- der NormalTexture: deren Lage ist je nach Client versetzt (Svens Bild, 0.2.6).
	local border = b:CreateTexture(nil, "OVERLAY", nil, 2)
	-- Lage von Sven im Spiel ausgemessen (0.2.7): Der Atlas trägt oben den Tropfen, darum oben mehr Rand.
	border:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 4)
	border:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1)
	local drop = b:CreateTexture(nil, "OVERLAY", nil, 3)
	drop:SetSize(12, 12)
	drop:SetPoint("CENTER", b, "TOPRIGHT", -2, -2)
	if HasAtlas(POISON_BORDER) then
		border:SetAtlas(POISON_BORDER)
	elseif HasAtlas(POISON_BORDER_PLAIN) then
		border:SetAtlas(POISON_BORDER_PLAIN)
		drop.needed = true
	else
		border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		border:SetBlendMode("ADD")
		border:SetVertexColor(GREEN[1], GREEN[2], GREEN[3])
		border:ClearAllPoints()
		local w = b:GetWidth() > 0 and b:GetWidth() or SIZE
		border:SetSize(w * 62 / 36, w * 62 / 36) -- wie Blizzards „Border“ (62 px um 36 px)
		border:SetPoint("CENTER")
		drop.needed = true
	end
	if drop.needed and HasAtlas(POISON_DROP) then drop:SetAtlas(POISON_DROP) else drop.needed = false end
	border:Hide()
	drop:Hide()
	b.poisonBorder, b.poisonDrop = border, drop
end

-- Steinrahmen (Sven): wie der Giftrahmen, aber weiß leuchtend, oben rechts ein funkelnder Stern
-- statt des Tropfens. Gleiche Lage wie der Giftrahmen, damit beide Ansichten deckungsgleich sind.
local function CreateStoneBorder(b)
	local border = b:CreateTexture(nil, "OVERLAY", nil, 2)
	border:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 4)
	border:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1)
	if HasAtlas(POISON_BORDER_PLAIN) then
		-- Entsättigt + additiv wird der grüne Aura-Rahmen zu einem weißen Leuchten.
		border:SetAtlas(POISON_BORDER_PLAIN)
		border:SetDesaturated(true)
		border:SetBlendMode("ADD")
	else
		border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		border:SetBlendMode("ADD")
		border:ClearAllPoints()
		local w = b:GetWidth() > 0 and b:GetWidth() or SIZE
		border:SetSize(w * 62 / 36, w * 62 / 36)
		border:SetPoint("CENTER")
	end
	border:SetVertexColor(1, 1, 1)
	-- Funkeln: Stern der Abklingzeit-Grafik, dreht sich langsam und flackert auf.
	local spark = b:CreateTexture(nil, "OVERLAY", nil, 3)
	spark:SetTexture("Interface\\Cooldown\\star4")
	spark:SetBlendMode("ADD")
	spark:SetSize(20, 20)
	spark:SetPoint("CENTER", b, "TOPRIGHT", -7, -4) -- Lage von Sven im Spiel ausgemessen (0.5.6)
	local anim = spark:CreateAnimationGroup()
	anim:SetLooping("REPEAT")
	local spin = anim:CreateAnimation("Rotation")
	spin:SetDegrees(-90)
	spin:SetDuration(1.6)
	local fadeIn = anim:CreateAnimation("Alpha")
	fadeIn:SetFromAlpha(0.35)
	fadeIn:SetToAlpha(1)
	fadeIn:SetDuration(0.8)
	fadeIn:SetSmoothing("IN_OUT")
	fadeIn:SetOrder(1)
	local fadeOut = anim:CreateAnimation("Alpha")
	fadeOut:SetFromAlpha(1)
	fadeOut:SetToAlpha(0.35)
	fadeOut:SetDuration(0.8)
	fadeOut:SetSmoothing("IN_OUT")
	fadeOut:SetStartDelay(0.8)
	fadeOut:SetOrder(1)
	spark.anim = anim
	border:Hide()
	spark:Hide()
	b.stoneBorder, b.stoneSpark = border, spark
end

-- Restzeit, Giftrahmen und Pulsieren an einen Aktionsknopf hängen.
local function Decorate(b)
	-- Blizzards Rahmen hat je nach Client eigene Deckkraft (Classic Era 0,5); die bleibt erhalten.
	b.normalAlpha = b.normal:GetAlpha()
	b.time = b.textLayer:CreateFontString(nil, "OVERLAY")
	b.time:SetFont(STANDARD_TEXT_FONT, 14, "OUTLINE")
	b.time:SetPoint("CENTER", 0, 0)
	CreatePoisonBorder(b)
	CreateStoneBorder(b)
	CreatePulse(b)
	return b
end

-- Knopf ohne Funktion für die Vorschau in den Optionen; sieht aus wie der echte.
local previewCount = 0
function Weapons:CreatePreviewButton(parent)
	previewCount = previewCount + 1
	local b = Decorate(NewActionButton("ImbueWeaponPreview" .. previewCount, parent, false))
	b:EnableMouse(false)
	return b
end

local function CreateHandButton(hand)
	local name = hand == "mainHand" and "ImbueWeaponButtonMainHand" or "ImbueWeaponButtonOffHand"
	local b = Decorate(NewActionButton(name, holder, true))
	b.hand = hand
	-- Eigene Aktionsart „imbueNoop“: sichere Knöpfe rufen dafür die gleichnamige Methode auf.
	b.imbueNoop = function() end
	-- Neuere Clients lösen sichere Knöpfe je nach ActionButtonUseKeyDown beim Drücken oder Loslassen
	-- aus und filtern selbst; ältere kennen das nicht und würden doppelt auslösen.
	if SecureActionButtonMixin then b:RegisterForClicks("AnyUp", "AnyDown") else b:RegisterForClicks("AnyUp") end
	b:RegisterForDrag("LeftButton")
	b:SetScript("PreClick", function(self, button)
		if button ~= "LeftButton" or IsAltKeyDown() then return end
		local s = states[self.hand]
		if not s then return end
		local stone = IsShiftKeyDown() or s.secureStone
		local itemID = stone and s.stone or s.poison
		if itemID then
			local before, _, beforeID = EnchantInfo(s.slot)
			pending[s.slot] = { itemID = itemID, kind = stone and "stone" or "poison", at = GetTime(), before = before, beforeID = beforeID }
		end
	end)
	b:SetScript("PostClick", function(self, button, down)
		self:SetChecked(false) -- CheckButton der Vorlage hakt sich sonst bei jedem Klick ein
		if down then return end
		local open = flyout and flyout:IsShown()
		if open and (button ~= "RightButton" or flyout.owner == self) then
			flyout:Hide()
			return
		end
		if button == "RightButton" and not (states[self.hand] and states[self.hand].stoneOnly) then OpenFlyout(self) end
	end)
	b:SetScript("OnDragStart", function()
		if IsAltKeyDown() and not db().locked and not InCombatLockdown() then
			holder:StartMoving()
			holder.moving = true
		end
	end)
	b:SetScript("OnDragStop", function()
		if not holder.moving then return end
		holder:StopMovingOrSizing()
		holder.moving = false
		local point, _, relPoint, x, y = holder:GetPoint(1)
		db().point = { point, relPoint, x, y }
	end)
	b:SetScript("OnEnter", ShowTooltip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

local function Build()
	holder = CreateFrame("Frame", "ImbueWeaponButtons", UIParent, "SecureHandlerStateTemplate")
	holder:SetMovable(true)
	holder:SetClampedToScreen(true)
	buttons.mainHand = CreateHandButton("mainHand")
	SIZE = buttons.mainHand:GetWidth() > 0 and buttons.mainHand:GetWidth() or SIZE
	holder:SetSize(SIZE * 2 + GAP, SIZE)
	buttons.mainHand:SetPoint("LEFT", holder, "LEFT")
	buttons.offHand = CreateHandButton("offHand")
	buttons.offHand:SetPoint("RIGHT", holder, "RIGHT")
	local elapsed = 0
	holder:SetScript("OnUpdate", function(_, delta)
		elapsed = elapsed + delta
		if elapsed < 0.2 then return end
		elapsed = 0
		UpdateAll()
	end)
end

-- Ereignisse ----------------------------------------------------------------------------

function Weapons:OnInitialize()
	Imbue.db.RegisterCallback(self, "OnProfileChanged", "RefreshButtons")
	Imbue.db.RegisterCallback(self, "OnProfileCopied", "RefreshButtons")
	Imbue.db.RegisterCallback(self, "OnProfileReset", "RefreshButtons")
end

-- Unbekannte Events wirft RegisterEvent als Fehler; der Forever-Client kennt nicht jedes.
function Weapons:SafeRegister(event, handler)
	local ok = pcall(self.RegisterEvent, self, event, handler)
	if not ok then Imbue:Debug("Weapons: event missing", event) end
end

function Weapons:OnEnable()
	if not holder then Build() end
	local refresh = function() self:RefreshButtons() end
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED",
		"PLAYER_LEVEL_UP", "SPELLS_CHANGED" }) do
		self:SafeRegister(event, refresh)
	end
	self:SafeRegister("UNIT_INVENTORY_CHANGED", function(_, unit)
		if unit ~= "player" then return end
		-- Neues Gift oder Stein: Erkennung neu, Vorrat neu.
		for _, hand in ipairs(HANDS) do if states[hand] then states[hand].identified = nil end end
		refresh()
	end)
	self:SafeRegister("GET_ITEM_INFO_RECEIVED", function()
		poisonByName = nil
		for _, hand in ipairs(HANDS) do if states[hand] then states[hand].identified = nil end end
		UpdateAll()
	end)
	self:SafeRegister("MODIFIER_STATE_CHANGED", function()
		UpdateAll()
		local focus = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
		if focus and focus.hand and buttons[focus.hand] == focus then ShowTooltip(focus) end
	end)
	-- Kampfbeginn ohne Gift (Sven): grüne Meldung in der Bildschirmmitte, wie Blizzards Schlachtzugswarnung.
	-- Zählt nur Hände mit Waffe, wenn schon ein Gift gelernt ist; ein Stein allein ist kein Gift.
	self:SafeRegister("PLAYER_REGEN_DISABLED", function()
		if not db().warnNoPoison then return end
		local missing = {}
		for _, hand in ipairs(HANDS) do
			local s = states[hand]
			if s and s.hasWeapon and s.entry then
				local remaining = EnchantInfo(s.slot)
				if not remaining or s.activeKind == "stone" then
					missing[#missing + 1] = hand == "mainHand" and L["Main hand"] or L["Off hand"]
				end
			end
		end
		if #missing == 0 then return end
		local text = L["WEAPONS_NOPOISON"]:format(table.concat(missing, " " .. L["and"] .. " "))
		if RaidNotice_AddMessage and RaidWarningFrame then
			RaidNotice_AddMessage(RaidWarningFrame, text, { r = GREEN[1], g = GREEN[2], b = GREEN[3] })
		elseif UIErrorsFrame then
			UIErrorsFrame:AddMessage(text, GREEN[1], GREEN[2], GREEN[3])
		end
	end)
	self:SafeRegister("PLAYER_REGEN_ENABLED", function()
		if secureDirty then ApplySecure() end
	end)
	self:RefreshButtons()
end

function Weapons:OnDisable()
	if holder and not InCombatLockdown() then
		UnregisterStateDriver(holder, "visibility")
		holder:Hide()
	end
end
