# Imbue – Entwickler-Doku

## Aufbau

```text
Imbue/                Spiel-Addon (wird nach Interface/AddOns kopiert)
  Imbue.toc           Metadaten, einzige Quelle für Version und Autor
  Imbue.xml           einzige Ladedatei der TOC
  Libs.xml            lädt alle Libraries
  Libs/               Ace3 (r1403, nur genutzte Module), LibDataBroker-1.1, DRList-1.0 (r82), HereBeDragons-2.0 (MINOR 35, Pins MINOR 17), Krowi_WorldMapButtons-1.4 (1.4.12, MINOR 11) – nicht bearbeiten
  Locales/            enUS.lua (Standard/Fallback), deDE.lua
  Core.lua            Addon-Objekt, SavedVariables, Helfer
  Options.lua         AceConfig-Baum: Übersicht, eine Seite je Modul (Imbue.optionPages), Profile
  Overview.lua        AceGUI-Widget ImbueOverview: Übersichtsseite (Kopf, Modulkarten, Allgemein, Chatbefehle) in Markenfarben
  SnapSlider.lua      AceGUI-Widgets ImbueSlider/ImbueSnapSlider: Blizzards Regler (MinimalSliderWithSteppersTemplate), Rasterpunkte aus `arg = { snap = {...} }`
                      (AceConfigDialog reicht `arg` an SetCustomData), ohne sichtbare Markierungen (Svens Vorgabe), rastet im Bereich 2 % ein.
  Preview.lua         AceGUI-Widget ImbuePreview: Live-Vorschau mit echten Frames oben auf den Modulseiten.
                      Namensschild: eigene Frames nach Blizzards Bauplan (Blueprint): liest NamePlateSetupOptions,
                      NamePlateEnemyFrameOptions und NamePlateDriverFrame:GetNamePlateWidth und wiederholt die Anordnung aus
                      NamePlateUnitFrameMixin:UpdateAnchors (Classic-Rahmen/Stufe oder moderner Balken, drei Namenslagen).
                      Nur lesen, nie Blizzard-Funktionen mit Schreibzugriff aufrufen. Rückfälle: Abbild (Snapshot) eines
                      sichtbaren Namensschilds, sonst Schätzung.
                      Zielfenster/Spielerfenster: feste Attrappe im Classic-Aussehen (UnitFramePreview.New, Maße aus
                      TargetFrame.xml/PlayerFrame.xml). Vom echten Frame (Imbue:FindUnitFrame) wird nur die Bildschirmbreite
                      übernommen (Skalierung k); ohne Ziel gelten die gemerkten Maße. Keine Kopie mehr (war instabil).
                      Kein echtes Blizzard-Namensschild (NamePlatePreviewMixin) nachbauen: aus Addon-Code „tainted“,
                      Lebenspunkte sind dann Secret-Werte und TextStatusBar wirft (0.1.45).
  Commands.lua        Slash-Befehle
  Util.lua            kleine gemeinsame Hilfen der Module: Imbue.Safe, Imbue.IsRogue, Imbue.SpellName, Imbue.Hex
  Compartment.lua     Eintrag im Addon-Sammelknopf der Minimap (AddonCompartmentFrame:RegisterAddon zur Laufzeit), Tooltip mit Version, Bedienung und Logo links daneben
  Modules/            interne Module (Modules.xml lädt sie)
    ComboPoints.lua   Kombopunkte am Namensschild des Ziels oder am eigenen Spielerfenster (Retail-Lage)
    Weapons.lua       Waffen: Gift-/Stein-Daten (Item-IDs je Rang), Vorrat und bester Rang (BestItem), Steinart je Waffe, Optionsseite
    WeaponButtons.lua Waffenknöpfe: sichere Knöpfe (type1/item1 = Gift, shift-type1/shift-item1 = Stein, target-slot = 16/17), Giftauswahl, Restzeit, Warnungen, Alt+Ziehen
    PickPocket.lua    Taschendiebstahl-Statistik: Erkennung (UNIT_SPELLCAST_*, UI_ERROR_MESSAGE, Kampfbeginn kurz nach dem Versuch, Beutefenster), Speicherung in ImbueDB.global.pickPocket.chars, Optionsseite
    PickPocketUI.lua  gemeinsame Bausteine der Anzeigen (Farben, Schrift, Kacheln, Tabelle, Diagramm, Ansicht mit Zeitraum-Reitern) in PickPocket.UI; OnChanged benachrichtigt alle Anzeigen
    PickPocketWindow.lua  Statistikfenster im Spiel (ausführlich/kompakt), Fensterlage, Tooltip-Zeilen
    PickPocketOptionsUI.lua  AceGUI-Widgets der Optionsseite: ImbuePickPocketPreview, ImbuePPColumn
    PickPocketProfessions.lua  Seite + Reiter Taschendiebstahl im Berufsfenster (ProfessionsFrame), Schlossknacken-Leiste, Öffnen per Minimap
    PickPocketMinimap.lua  eigenes Minimap-Symbol + LDB-Starter
    JunkboxData.lua   mitgelieferte Truhen-Fundorte ns.KnownChests { objectID, mapID, x%, y% } + ns.KnownChestNames
    JunkboxMap.lua    Truhen in der Welt nur per ID: GameObject-Beute (Objekt-ID aus GetLootSourceInfo) mit Kassette aus BOXES (Item-IDs) oder mit gelernter Objekt-ID (chestIDs, gelernt nach Schloss knacken an Weltobjekt, Hook PickPocket:OnWorldLockPicked; Tooltip-Zeile „Schloss knacken“ aus LOCK_SKILL[objectID] oder geschätzt in chestSkill aus der Farbe von „Verschlossen“ im GameTooltip, PickPocket.LockpickInfo aus PickPocketProfessions.lua) → ImbueDB.global.pickPocket.boxSpots[mapID], Punkte auf Minimap und Weltkarte über HereBeDragons-Pins; Taschendiebstahl je NPC-ID mit Koordinaten → npcBoxes (keine Karte)
    ChestFinder.lua   Truhensuche: Pfeil zur nächsten Truhe (HBD:GetWorldVector − GetPlayerFacing, SetRotation auf Interface\Minimap\MiniMap-QuestArrow), besuchte Orte je Sitzung (15 min), Fenster + AceGUI-Widget ImbueChestFinderPreview; Daten über PickPocket.ChestSpots/ChestNeed/OwnLockSkill aus JunkboxMap.lua, Start über Hook PickPocket:OnChestOpened
    Stealth.lua       Schleichen: setzt Charakterhervorhebung (findYourselfMode*, findYourselfAnywhere) und Silhouette (occludedSilhouettePlayer) per CVar nur im Schleichen; Ausgangswerte in ImbueDB char.stealthSaved, gesicherte CVars im Kampf erst nach PLAYER_REGEN_ENABLED
    CrowdControl.lua  Restdauer von Kontrolleffekten am Lebensbalken; Erkennung aus Dotty (Auren, eigene Casts), Kategorien aus DRList-1.0
  Media/              selbst gezeichnete Icons (TGA); Kombopunkte nutzen bewusst die Blizzard-Grafik aus dem Client
    PickPocketBackground.tga  Svens Hintergrundbild Taschendiebstahl (1024×512, auf Seitenverhältnis 1,4 zugeschnitten, Ränder links/oben schmal ausgeblendet, im Spiel 80 % der Fläche unten rechts)
    LockpickBackground.tga    Svens Hintergrundbild Schlossknacken (gleiches Format, Helligkeit/Farbton an PickPocketBackground angeglichen)
```

Ladereihenfolge: `Imbue.toc → Imbue.xml → Libs.xml → Locales/Locales.xml → Core.lua → Util.lua → Options.lua → Commands.lua → Modules/Modules.xml → Compartment.lua → Preview.lua`.

## Internes Modul anlegen

1. Datei unter `Modules/` anlegen und in `Modules/Modules.xml` eintragen.
2. Profil-Defaults beim Laden in `Imbue.defaults.profile.<name>` setzen (vor `OnInitialize`).
3. Optionen als Gruppe in `Imbue.optionPages.<name>` eintragen; sie erscheint als Unterpunkt unter „Imbue“ in der Blizzard-Optionsliste (im Ace-Fenster als Baum); `hidden` wird beim Laden ausgewertet. `arg = { status = fn, summary = fn }` liefert Status und Kurztext für die Übersicht (AceConfig erlaubt keine eigenen Schlüssel). Eine Vorschau oben auf der Seite: `description` mit `dialogControl = "ImbuePreview"`. Zwei Spalten (Kombopunkte): je eine `inline`-Gruppe mit einem `description`-Eintrag `dialogControl = "ImbueColumn"` als erstem Eintrag; das Widget setzt beim Einhängen die Gruppe auf halbe Breite, weil AceConfigDialog Inline-Gruppen sonst immer voll breit legt. Die Vorschau `combo` darüber legt Spielerfenster und Namensschild auf die Mitten der beiden Hälften. In Optionstexten nie „Retail“ (Svens Vorgabe). Spieler- oder Zielfenster in einer Vorschau immer über `Imbue.UnitFramePreview` (Svens Vorgabe: überall gleich, mit erfundenen Werten), nie eigene Nachbauten oder Kopien. Die gemerkten Maße (`ImbueDB.global.unitFrames`) dürfen nur reine Werte enthalten, keine Frames oder Texturen. Jede `range`-Option bekommt `dialogControl = "ImbueSlider"` (oder `"ImbueSnapSlider"` mit Rasterpunkten), damit sie aussieht wie Blizzards Regler (Svens Vorgabe).
4. Auf `OnProfileChanged`/`OnProfileCopied`/`OnProfileReset` von `Imbue.db` reagieren.
5. Events, deren Existenz im Forever-Client unsicher ist, per `pcall(frame.RegisterEvent, …)` registrieren.

## Konventionen

- Texte nur über AceLocale, jeder Schlüssel in `enUS.lua` **und** `deDE.lua`.
- APIs vor der Nutzung prüfen (`Imbue:HasAPI`), nicht nach Client-Version verzweigen.
- Auflegen später ausschließlich über `SecureActionButtonTemplate`; Attribute nie im Kampf ändern.
- Neue Libraries nur in `Libs.xml` eintragen.

## Slash-Befehl erweitern

In `Commands.lua` einen Eintrag in der Tabelle `commands` anlegen:

```lua
mycmd = {
	order = 5,
	help = "CMD_MYCMD",          -- Locale-Schlüssel, in beiden Sprachen anlegen
	run = function(input) ... end,
},
```

## Erweitern als Modul oder eigenes Addon

Imbue ist ein AceAddon und global als `Imbue` erreichbar. Internes oder externes Modul:

```lua
local Imbue = LibStub("AceAddon-3.0"):GetAddon("Imbue")
local MyModule = Imbue:NewModule("MyModule", "AceEvent-3.0")

function MyModule:OnEnable()
	Imbue:Debug("MyModule aktiv")
end
```

Ein externes Addon trägt `## Dependencies: Imbue` in seine TOC ein.

Imbue lädt nur bei Schurken. Bei anderen Klassen setzt `Core.lua` `ns.inactive` und bricht ab, jede weitere Datei beginnt mit `if ns.inactive then return end`; es gibt dann weder das AceAddon noch `_G.Imbue`, und `ImbueDB` bleibt unberührt. Neue Dateien bekommen dieselbe Zeile direkt nach `local _, ns = ...`. Ein externes Addon prüft `LibStub("AceAddon-3.0"):GetAddon("Imbue", true)` auf `nil`.

Die öffentlichen Funktionen stehen in [API.md](API.md).

## Release (CI)

Veröffentlicht wird über GitHub Actions (`.github/workflows/release.yml`), gesteuert allein durch `## Version` in `Imbue/Imbue.toc`:

1. Jeder Push und jeder Pull Request läuft durch luacheck (`.luacheckrc`). Unbekannte globale Namen brechen den Lauf ab; neue WoW-APIs deshalb in `read_globals` eintragen.
2. Ist auf `main` die TOC-Version neu (noch kein gleichnamiger Tag) und der Lint grün, setzt die CI den Tag, baut das Paket mit dem BigWigs-Packager (`.pkgmeta`) und legt ein GitHub-Release mit der ZIP an.
3. Stufe aus der Version:

| TOC-Version | GitHub | CurseForge |
| --- | --- | --- |
| `x.y.z-alpha.N` | Prerelease | kein Upload |
| `x.y.z-beta.N` | normales Release, Titel „(Beta)“ | Beta |
| `x.y.z` oder `x.y.z-latest.N` | normales Release | Release |

Fehlt das Secret, bricht der Lauf bei Beta und Release ab. Ein ausgefallener Upload lässt sich unter Actions › CI › Run workflow mit „curseforge_nachholen“ nachholen. Der CurseForge-Upload braucht das Repo-Secret `CF_API_TOKEN` (Token von https://authors.curseforge.com/#/settings/api-tokens). Projekt-ID und Spielversion liest der Packager aus der TOC (`X-Curse-Project-ID`, `## Interface`). Die Release-Notizen auf GitHub sind die CHANGELOG-Abschnitte der aktuellen Minor-Linie; CurseForge zeigt die ganze `CHANGELOG.md`.
