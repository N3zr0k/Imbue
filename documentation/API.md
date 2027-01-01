# Imbue – API

Stand 0.1.103-alpha.1. Die API ist bis 1.0 nicht stabil.

| Funktion | Beschreibung |
| --- | --- |
| `Imbue.version` | Version aus der TOC |
| `Imbue.author` | Autor aus der TOC |
| `Imbue.db` | AceDB-Objekt (`ImbueDB`), `db.profile` je Profil, `db.global` addonweit |
| `Imbue:Debug(...)` | Chat-Ausgabe nur bei aktivem Debug-Modus |
| `Imbue:IsDebug()` | `true`, wenn der Debug-Modus aktiv ist |
| `Imbue:SetDebug(enabled)` | Debug-Modus setzen |
| `Imbue:HasAPI(path)` | Prüft einen Pfad wie `"C_TooltipInfo.GetBagItem"` gegen `_G` |
| `Imbue:GetAPI(path)` | Liefert den Wert hinter dem Pfad oder `nil` |
| `Imbue:HasMethod(object, name)` | Prüft, ob `object[name]` eine Funktion ist |
| `Imbue:GetNameplateHealthBar(plate)` | Lebensbalken eines Namensschilds (oder `nil`) |
| `Imbue:GetTargetFrameHealthBar()` | Lebensbalken des Blizzard-Zielfensters (oder `nil`) |
| `Imbue:GetTargetFrameManaBar()` | Energie-/Manabalken des Blizzard-Zielfensters (oder `nil`) |
| `Imbue:GetTargetFramePortrait()` | Porträt-Textur des Blizzard-Zielfensters (oder `nil`) |
| `Imbue:GetPlayerFramePortrait()` | Porträt-Textur des Blizzard-Spielerfensters (oder `nil`) |
| `Imbue:PrintDiagnostics()` | Gibt Client-Build, APIs, Events und Waffenstatus aus |
| `Imbue.defaults` | AceDB-Defaults; Module ergänzen `defaults.profile` beim Laden |
| `Imbue:ColoredName()`, `Imbue:IconMarkup(size)`, `Imbue.ICON`, `Imbue.COLORS` | Name IMBUE mit grünem U, eingebettetes Symbol, Markenfarben |
| `Imbue.optionPages` | AceConfig-Gruppen, je eine Seite in der Seitenleiste; `arg = { status = fn, summary = fn, icon, color (Hex), setStatus = fn(value), soon = bool }` füllt die Modulkarte der Übersicht (Schalter nur mit `setStatus`) (`generalOptions` ist ein Alias) |
| `Imbue:RefreshOptions()` | Optionen neu zeichnen |
| `Imbue:ShowHelp()`, `Imbue:SetShowHelp(enabled)` | Schalter Allgemein › Hilfetexte (`db.global.showHelp`, Standard an) |
| `Imbue:HelpText(text, order, extraHidden)` | AceConfig-Eintrag: graue kleine Hilfezeile, nur sichtbar mit Hilfetexten; `text` String oder Funktion, `extraHidden` optionale Funktion |
| `Imbue:GetNameplateSettings()` | Namensschild-Spieleinstellungen: `larger`, `horizontal`, `vertical`, `global`, `selected` |
| `Imbue:GetNameplateMetrics()` | Breite, Lebensbalkenhöhe, Skalierung und Textur eines Namensschilds (gemessen oder aus den Einstellungen); bei sichtbarem Namensschild zusätzlich `source` (Lebensbalken), `ratio`, `unitFrame` als Vorlage für die Vorschau |
| `Imbue:OpenOptions(page)` | Öffnet die Übersicht oder mit Seitenschlüssel (z. B. `"crowdControl"`) den Unterpunkt |
| `Imbue:DescribeNameplateSettings()` | Textzeile mit den Einstellungen für die Optionen |
| `Imbue:FindUnitFrame(unit)` | Unit-Frame der Einheit (`"target"`, `"player"`): Blizzards Frame, wenn es zu sehen ist, sonst das größte sichtbare Addon-Frame mit Attribut/Feld `unit` (nicht durchsichtig, auf dem Bildschirm, mit Lebensbalken); nur lesend |
| `Imbue:GetModule("ComboPoints"):GetPlayerFrameAnchor(root)` | Lage der Kombopunkte am Spielerfenster wie in Retail: `point, relativePoint, x, y` |
| `Imbue:GetModule("CrowdControl"):SetLiveControl(control)` | Live-Vorschau: erfundener Effekt an den echten Frames des aktuellen Ziels; `nil` beendet |
| `Imbue:GetModule("ComboPoints").previewState` | Gemeinsamer Vorschau-Takt `{ points, hold }`; `hold` = feste Punktzahl (Knöpfe 0–5, Anhalten), `nil` = Animation |
| `Imbue:GetModule("ComboPoints"):SetOffsetFromDrag(value, finished)` | Abstand am Namensschild aus dem Ziehen in der Vorschau setzen (rastet bei -15/30, -100..100); gibt den Wert zurück |
| `Imbue:GetModule("ComboPoints"):GetPlayerScale()` / `:PlayerOffsets(x, y)` | Größe und Lage der Leiste am Spielerfenster mit `playerScale`/`playerOffsetY` |
| `Imbue:GetModule("ComboPoints"):SetLivePoints(points)` | Live-Vorschau: echte Kombopunkte-Anzeige zeigt `points`; `nil` beendet |
| AceGUI-Widget `ImbueSnapSlider` | Schieberegler mit Rasterpunkten; `dialogControl = "ImbueSnapSlider"`, `arg = { snap = { ... } }` |
| AceGUI-Widget `ImbuePreview` | Vorschau als `dialogControl` einer `description`; Name = Szene `cc`, `combo` oder `weapons` |
| `Imbue.UnitFramePreview.New(parent, unit, opts)` | Feste Attrappe eines Unit-Frames (`"player"`, `"target"`) im Blizzard-Classic-Aussehen mit erfundenen Werten. `frame:Refresh()` übernimmt die Bildschirmgröße des echten Frames (Blizzard oder Addon) und füllt neu; `frame.k` (Skalierung), `frame.body` (skalierter Körper, Anker für eigene Teile), `frame.health`/`.mana` (StatusBars), `frame.portrait`, `frame.anchor` (Kombopunkte-Lage), `frame.geometry`, `frame:SetPortraitUnit(unit)`. `opts`: `caption`, `values` (`{ health, power }`), `portrait` (Einheit oder `false`) |
| `Imbue.UnitFramePreview.Measure(unit)` | Maße des echten Frames: `{ version, scale, w, h, name }` (UIParent-Einheiten, `scale` = Bildschirmbreite / 232) oder `nil`; nur lesend |
| `Imbue.UnitFramePreview.Capture(unit)` / `.GetGeometry(unit)` | Maße messen und merken bzw. lesen (`ImbueDB.global.unitFrames[unit]`, nur reine Werte) |
| `Imbue.UnitFramePreview.IsDead(unit)` | Tote Einheiten werden nicht ausgemessen |
| `Imbue.UnitFramePreview.VALUES` | Erfundene Werte je Einheit (Spieler 100 %/100 %, Ziel 72 %/60 %) |
| AceGUI-Widget `ImbueOverview` | Teile der Übersicht als `dialogControl` einer `description`; `name` = `"header"`, `"module:<Seite>"`, `"general"` oder `"commands"` |
| AceGUI-Widgets `ImbueSlider` / `ImbueSnapSlider` | Blizzards Regler aus dem Optionsmenü (`MinimalSliderWithSteppersTemplate`) als `dialogControl` einer `range`-Option; `ImbueSnapSlider` mit `arg = { snap = { ... } }` für Rasterpunkte. Ohne die Vorlage: AceGUI-Regler |
| AceGUI-Widget `ImbueColumn` | Unsichtbarer erster Eintrag (`description` mit `dialogControl`) einer Inline-Gruppe: setzt die Gruppe auf halbe Breite, zwei Gruppen stehen dann nebeneinander; alle Spalten eines Containers bekommen die Höhe der höchsten |
| `Imbue:GetModule("ComboPoints"):CreatePreview(parent)` / `:ShowPreview(frame, anchor, points)` | Kombopunkte für die Vorschau |
| `Imbue:GetModule("CrowdControl"):CreatePreviewBar(parent, onPlate)` / `:ApplyPreviewBar(overlay, bar, control, full)` | Kontrollbalken für die Vorschau |
| `Imbue:GetModule("CrowdControl"):FlashPreviewButton(button)` | Proc-Leuchten an einem beliebigen Knopf |
| `Imbue:GetModule("Weapons").db()` | Giftauswahl je Hand (`mainHand`, `offHand`), Lage (`point`, `scale`, `locked`) und Warnungen (`warnSeconds`, `warnPulse`, `warnScreen`, `warnChat`) |
| `Imbue:GetModule("Weapons"):Select(hand, key)` | Gift für `"mainHand"`/`"offHand"` wählen (`instant`, `deadly`, `crippling`, `mind`, `wound`); im Kampf gilt es danach |
| `Imbue:GetModule("Weapons"):RefreshButtons()` | Waffenknöpfe neu berechnen (Vorrat, Rang, sichere Attribute) |
| `Imbue:GetModule("Weapons").BestItem(items)` | Höchster benutzbarer Rang aus den Taschen und Gesamtvorrat einer Item-Liste |
| `Imbue:GetModule("ComboPoints"):Refresh()` | Kombopunkt-Anzeige nach Einstellungsänderung neu aufbauen |
| `Imbue:GetModule("CrowdControl"):Refresh()` | Kontrolleffekt-Anzeige neu aufbauen |
| `Imbue:GetModule("CrowdControl"):UpdateUnit(unit)` | Anzeige für eine Namensschild-Unit (`nameplateN`) neu berechnen |
| `Imbue:GetModule("PickPocket"):GetStats(scope[, sources])` | Werte für `"session"`, `"char"` oder `"account"`; `sources` = `"pickpocket"` (Standard), `"lockpick"` oder eine Liste beider (zusammengezählt): `attempts, success, empty, detected, failed, money, items, itemValue, boxes, stealth, since` und die Tabellen `loot`, `mobs`, `zones` (`{ n, v }`) |
| `Imbue:GetModule("PickPocket"):GetCharacters()` / `:GetLog()` | Charaktere mit Werten (Konto-Ansicht) bzw. dauerhafter Verlauf des Charakters (neueste zuerst; `ts`, `mob`, `zone`, `result`, `money`, `loot`, `quality`) |
| `Imbue:GetModule("PickPocket"):Reset(scope)` | `"session"`, `"char"` oder `"all"` (alle Charaktere) zurücksetzen |
| `Imbue:GetModule("PickPocket"):UpdateBoxPins()` / `:ClearBoxSpots()` | Truhen-Punkte (Minimap, Weltkarte) neu setzen bzw. alle Truhen löschen. Daten: `ImbueDB.global.pickPocket.boxSpots[uiMapID]` = Liste `{ kind = "chest", objectID, x, y, name, zone, n, boxes = { [itemID] = Anzahl }, ts }` (Koordinaten 0–1) |
| `ImbueDB.global.pickPocket.chestIDs[objectID]` | Gelernte Truhen-Objekt-IDs (Name oder `true`): aus geknackten Truhen in der Welt und aus Truhen mit Kassette |
| `ImbueDB.global.pickPocket.chestSkill[objectID]` | Geschätzte Schlossknacken-Stufe `{ lo, hi }` (`hi` nil = nach oben offen), aus der Tooltipfarbe von „Verschlossen“ und dem eigenen Wert |
| `ImbueDB.global.pickPocket.npcBoxes[npcID]` | Bestohlene NPCs (ohne Karte): `{ name, steals, ts, boxes = { [itemID] = Anzahl }, spots = { { map, x, y, n, boxes, ts } } }`, höchstens 30 Orte je NPC |
| `Imbue:GetModule("PickPocket"):ToggleMainWindow(forceShow)` | Seite Taschendiebstahl im Berufsfenster öffnen/schließen (das eigene Imbue-Fenster gibt es nicht mehr) |
| `Imbue:GetModule("PickPocket").OnChanged` | Wird nach jeder Buchung aufgerufen (Anzeigen aktualisieren) |
| `Imbue:GetModule("PickPocket"):StartFinder()` / `:StopFinder()` / `:ToggleFinder()` / `:NextFinderZone()` / `:ToggleFinderWindow()` / `:PickupFinderMacro()` / `:UpdateFinder()` | Truhensuche starten, stoppen, umschalten bzw. Ziel, Pfeil und Fenster neu berechnen. Einstellungen: `ImbueDB.profile.pickPocket.finder` |
| `Imbue:GetModule("PickPocket").ChestSpots(uiMapID)` | Alle Truhen einer Karte (eigene + mitgelieferte + GatherMate2) als Liste der Punkt-Tabellen |
| `Imbue:GetModule("PickPocket").ChestMaps()` | Menge aller uiMapIDs mit Truhen (`{ [uiMapID] = true }`) |
| `Imbue:GetModule("PickPocket").ChestNeed(spot)` / `.OwnLockSkill()` | Nötiger Schlossknacken-Wert eines Punkts (untere Grenze, `nil` = unbekannt) bzw. eigener Wert inkl. Bonus |
| AceGUI-Widget `ImbueChestFinderPreview` | Vorschau des Truhensuche-Fensters; aktualisiert sich über `PickPocket:UpdateFinderPreviews()` |
| AceGUI-Widget `ImbuePickPocketPreview` | Vorschau des Statistikfensters; aktualisiert sich über `PickPocket:UpdatePreviews()` |
