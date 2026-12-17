# Imbue

Imbue legt Waffenverzauberungen mit einem Klick auf und behält sie im Blick: Gifte, Wetzsteine, Gewichtssteine, Öle und Schamanen-Imbues. Das Addon ist für **WoW Forever** gebaut und läuft eigenständig, ohne andere Addons.

> **Status:** 0.2.14-beta.1 – Gerüst, Kombopunkte, Kontrolleffekte, Taschendiebstahl-Statistik, Waffenknöpfe (Gifte und Wetzsteine mit einem Klick), das Modul Schleichen, ein giftgrüner Rangbalken für Gifte im Berufsfenster und neu: Imbue lädt nur noch bei Schurken.

## Installation

1. Den Ordner `Imbue` (nicht den Repo-Ordner) nach `World of Warcraft\_classic_beta_\Interface\AddOns\` kopieren.
2. Spiel starten und in der Addon-Liste prüfen, dass **Imbue** aktiv ist.

Imbue ist nur für **Schurken** da. Mit jeder anderen Klasse bleibt es komplett still: keine Einstellungen, kein Chatbefehl, kein Minimap-Symbol, kein Eintrag im Addon-Sammelknopf. Gespeicherte Daten, etwa die kontoweite Taschendiebstahl-Statistik, bleiben dabei erhalten und sind beim nächsten Schurken wieder da.

## Bedienung

| Befehl | Wirkung |
| --- | --- |
| `/imbue` | Einstellungen öffnen |
| `/imbue debug` | Debug-Modus ein- oder ausschalten |
| `/imbue diag` | Client-Diagnose ausgeben (Build, Interface-Version, verfügbare APIs, Waffenstatus) |
| `/imbue flashtest` | Aufleuchten der Kontrollzauber in der Aktionsleiste testen |
| `/imbue help` | Befehlsübersicht |

Die Einstellungen liegen in den Blizzard-Optionen unter **AddOns → Imbue**. Unter **Imbue** stehen in der linken Liste wie bei anderen Addons die Unterpunkte **Kombopunkte**, **Kontrolleffekte**, **Waffen** und **Profile**; Imbue selbst zeigt die Übersicht (Module mit Status, Debug, Chatbefehle). Oben auf Kombopunkte, Kontrolleffekte und Waffen läuft eine Vorschau mit echten Frames: ein Namensschild, das Imbue nach Blizzards eigenem Bauplan nachbaut (dieselben Maße, Grafiken und Anordnung von Balken, Rahmen, Name und Stufe wie im Spiel, mit erfundenen Werten) und das so jeder im Blizzard-Menü gewählten Darstellung und Größe folgt, auch ohne sichtbares Namensschild, das Zielfenster in der Mitte (eine Kopie deines echten Zielfensters, auch wenn ein Addon wie ReFrame, ElvUI oder EllesmereUI es umbaut oder ersetzt; dazu einmal ein Ziel wählen) und ein Aktionsknopf. Spieler- und Zielfenster in der Vorschau sind Kopien deiner echten Fenster, gefüllt mit erfundenen Werten (Lebens- und Energiebalken, Porträt). Imbue merkt sich, wie dein Zielfenster aussieht (bei jedem Zielwechsel außerhalb des Kampfs), und zeigt es so auch ohne Ziel. Jede Änderung siehst du dort sofort. Solange die Seite offen ist, läuft dieselbe Vorschau auch an den echten Frames im Spiel: Auf **Kombopunkte** füllen sich deine echten Kombopunkte (am Spielerfenster oder am Namensschild deines Ziels), auf **Kontrolleffekte** zeigen Namensschild, Zielfenster und Porträt deines aktuellen Ziels den Beispiel-Effekt (dafür ein Ziel wählen, auch ein freundliches).

## Kombopunkte (Schurke)

Imbue zeigt deine Kombopunkte über dem Namen am Namensschild deines Ziels, in der Original-Grafik der Retail-Schurkenleiste. Kennt der Client diese Grafik nicht, nimmt Imbue die Kombopunkte des Classic-Zielfensters. Sind alle fünf voll, leuchten und pulsieren sie als Signal für den Finisher. Dafür müssen feindliche Namensschilder eingeschaltet sein (Taste **V**).

Oben auf der Seite **Kombopunkte** zeigt eine gemeinsame Vorschau links dein Spielerfenster (mit erfundenen Werten gefüllt) und rechts das Namensschild. Darunter stehen die Einstellungen in zwei Spalten, jeweils unter ihrer Hälfte der Vorschau. Über der Vorschau stehen ein Hinweis, dass die Vorschau auch an deinen echten Frames läuft, eine einblendbare Erklärung und die Knöpfe **0** bis **5** samt **Anhalten/Abspielen**, mit denen du eine feste Punktzahl zeigst. Ist eine Anzeige aus, verschwinden ihre Einstellungen und ein kurzer Satz sagt, was passiert.

- **Namensschild:** ein- und ausschalten, Skalierung (Standard 75 %, Knöpfe für 75 % und 100 % = Originalgröße), vertikaler Abstand gemessen von der Mitte des Lebensbalkens (−100 bis 100 Pixel, Standard −8, der Regler rastet bei −15 und 30 ein, dazu Knöpfe **Balken** (−15), **Name** (30) und **Standard** (−8)). In der Vorschau kannst du die Punkte auch mit der Maus nach oben oder unten ziehen.
- **Spielerfenster:** **Am Spielerfenster anzeigen** setzt die Punkte wie die Retail-Kombopunktleiste unter dein Spielerfenster (auch an Spielerfenstern von Addons wie ElvUI) und blendet Blizzards Kombopunkte am Zielfenster aus. Dazu wählst du, ob alle Sockel immer zu sehen sind wie in Retail oder nur die erhaltenen Punkte, die **Größe** (50 bis 150 %, Standard 100 %) und den **Abstand zum Fenster** (−30 bis 30 Pixel, Standard 0 = Lage wie in Retail). **Standard** setzt beides zurück.

Beide Anzeigen sind unabhängig voneinander. Für andere Klassen ist die Seite ausgeblendet.

## Kontrolleffekte an Namensschildern

Ist ein Gegner durch **deine** Zauber betäubt oder handlungsunfähig (beides blau), gefürchtet (lila), zum Schweigen gebracht (orange), bewegungsunfähig oder verlangsamt (beides gelb), legt Imbue direkt unter seinen Lebensbalken eine eigene Leiste mit halber Höhe, in der Grafik der Mana-/Energieleisten des Spiels. Buffs und Debuffs unter dem Lebensbalken rutschen so lange nach unten. Wie in Dotty wächst der Balken von links und rechts zur Mitte; treffen sich beide Hälften, ist der Effekt vorbei. In der Mitte sitzt das Symbol des Effekts, so hoch wie der Lebensbalken. Beim Nierenhieb richtet sich die Dauer nach den eingesetzten Kombopunkten. Unterbricht dein **Tritt** einen Zauber, zeigt Imbue die 5 Sekunden Zaubersperre als Stille an. Wirkt der Gegner vorher wieder einen Zauber, endet die Anzeige. Die Restsekunden lassen sich optional einblenden. Wirken mehrere Effekte, gewinnt der stärkere (Betäubung vor Handlungsunfähig vor Furcht vor Stille vor Bewegungsunfähig vor Verlangsamt).

Am Zielfenster erscheint die Anzeige auf dem Energie-/Manabalken und füllt ihn in voller Höhe; die Mana-/Energiefüllung wird solange ausgeblendet. Das Bild des Gegners im Zielfenster wird dabei durch das Symbol des Effekts ersetzt, darauf zeigt ein runder Uhr-Wischer die Abklingzeit deines Zaubers und die Zahl die Restzeit des Effekts. Ist der Zauber wieder bereit, während der Effekt noch läuft, blitzt der Rand einmal grün auf, sobald auch genug Energie dafür da ist. Unabhängig davon leuchtet das Symbol des Zaubers in deiner Aktionsleiste mit dem Proc-Leuchten des Spiels auf, sobald er wieder bereit ist und die Energie reicht. Beides lässt sich in den Optionen einzeln abschalten, außerdem für jeden Schurken-Kontrollzauber (Fieser Trick, Nierenhieb, Solarplexus, Kopfnuss, Blenden) getrennt: Klick auf das Symbol schaltet um; graues Symbol mit roter Schrift heißt aus, halb durchsichtiges Symbol mit dunkler Schrift heißt noch nicht gelernt. Mit „Aufleuchten testen“ in den Optionen siehst du den Effekt sofort. Endet der Effekt, kehrt das normale Porträt zurück.

Einstellungen auf der Seite **Kontrolleffekte**: ein- und ausschalten, auch am Zielfenster, Namensschilder nur für das aktuelle Ziel, Restsekunden, und für jede Art, die ein Schurke auslöst, ein eigener Schalter und eine eigene Farbe mit Transparenz (Betäubung, Handlungsunfähig, Furcht durch Blenden, Stille durch Tritt, Verlangsamt durch Verkrüppelndes Gift).

Effekte anderer Spieler erscheinen grau.

## Waffen

Zwei Knöpfe im Stil der Aktionsleiste: links die Waffenhand, rechts die Schildhand.

- **Linksklick** legt das gewählte Gift auf. Imbue nimmt automatisch den höchsten Rang aus deinen Taschen, den du mit deiner Stufe benutzen darfst.
- **Shift+Linksklick** legt einen Wetzstein (Klingen) oder Gewichtsstein (stumpfe Waffen) auf, passend zur Waffe und zum Inhalt deiner Taschen. Solange Shift gedrückt ist, zeigen die Knöpfe den Stein. Charaktere ohne Gifte legen schon mit Linksklick den Stein auf.
- **Rechtsklick** öffnet die Giftauswahl. Sie klappt je nach Lage der Knöpfe nach oben, unten, links oder rechts auf. Im Kampf gilt eine neue Auswahl erst nach dem Kampf.
- **Alt+Ziehen** verschiebt beide Knöpfe zusammen, außer die Position ist in den Optionen fixiert.

Liegt ein Gift auf, zeigt der Knopf dieses Gift mit giftgrünem Rahmen und die Restzeit in der Mitte. Unten rechts steht, wie oft du noch auflegen kannst. Fehlt der Vorrat, wird der Knopf dunkel wie eine nicht nutzbare Fähigkeit. Läuft das Gift bald ab, warnt Imbue wahlweise mit pulsierendem Rahmen (grüner Verlauf nach innen), Bildschirmmeldung und Chatnachricht; ab wie vielen Minuten, stellst du ein.

Auf der Seite **Waffen** wählst du außerdem das Gift je Hand, die Größe der Knöpfe, ob sie im Kampf ausgeblendet werden, und setzt ihre Position zurück.

**Erkennung** (übernommen aus Dotty): Außerhalb des Kampfes liest Imbue die Debuffs direkt. Im Kampf verbirgt der WoW-Forever-Client fremde Auren vor Addons; dann merkt sich Imbue deine eigenen Zauber auf das Ziel und nimmt die Dauer aus der Zauberbeschreibung. Ein Effekt, der bei Schaden bricht (z. B. Kopfnuss, Solarplexus), endet beim ersten Treffer, ein Ausweichen direkt nach dem Zauber gilt als widerstanden. Kontrolleffekte anderer Spieler zeigt Imbue im Kampf über die vom Client freigegebene Restzeit an, ohne Art, also grau.

Die Zuordnung Zauber → Art kommt aus DRList-1.0 und der Zauberliste aus Dotty, Verlangsamungen aus einer eigenen Liste.

## Taschendiebstahl-Statistik

Imbue zählt deine Taschendiebstähle: **Versuche**, **Erfolge**, **leer** (keine Taschen oder schon bestohlen) und **entdeckt** (das Ziel hat dich bemerkt), dazu erbeutetes **Gold**, **Gegenstände** mit Händlerwert und **Schließkassetten** als eigener Posten. Der Ertrag wird je **Gegnerart** und je **Zone** aufgeschlüsselt. **Gold je Stunde** rechnet Gold plus Händlerwert durch die Zeit im Schleichen.

Jeder Diebstahl wird dauerhaft mit Datum und Uhrzeit gespeichert, alle Werte bleiben über Ausloggen und `/reload` erhalten. Drei Zeiträume: **Heute** (Kalendertag ab Mitternacht, Ausloggen und `/reload` zählen weiter, in den Optionen zurücksetzbar), **Charakter** und **Account** (Summe aller Charaktere, mit Liste je Charakter).

Anzeigen:

- **Optionsseite Taschendiebstahl**: Schalter für Fenster, Chat und Minimap-Symbol eine Vorschau des Statistikfensters und Knöpfe zum Zurücksetzen. Die Werte selbst stehen im Statistikfenster und im Berufsfenster.
- **Statistikfenster** im Spiel: ausführlich oder kompakt (Rechtsklick wechselt), Shift + Ziehen verschiebt, auf Wunsch nur im Schleichen sichtbar.
- **Chatmeldung** nach jedem Diebstahl mit Ziel und Beute, auf Wunsch auch Fehlschläge, alle 25 Erfolge ein Zwischenstand.
- **Berufsfenster**: Imbue hängt einen Reiter **Taschendiebstahl** an die Reiter rechts am Berufsfenster (hinter Blizzards Berufe; zeigt ATT seinen Reiter, direkt darunter). Die Seite zeigt Kacheln, ein Diagramm (Heute: Gold über die Zeit mit entdeckten Versuchen und Pausen; Charakter/Account: Balken der letzten 14 Tage) und den Verlauf mit Datum und Uhrzeit, unten die Reiter Heute/Charakter/Account.
- **Schlossknacken**: Imbue zählt auch „Schloss knacken“ (geknackt oder abgebrochen) und die Beute aus geöffneten Kassetten und geknackten Truhen. Oben rechts auf der Seite wählt ein Filter Taschendiebstahl, Schlossknacken oder beides. Bei beiden stehen die Balken schmaler nebeneinander, Gold und Gegenstände zeigen die Quelle. Nur Schlossknacken: Überschrift „Schlossknacken“, Diebeswerkzeug als Symbol und eigenes Hintergrundbild.
- **Minimap-Symbol**: Linksklick öffnet Taschendiebstahl im Berufsfenster, Rechtsklick die Optionen. Für Broker-Leisten (Titan Panel, ChocolateBar) gibt es zusätzlich einen LibDataBroker-Starter.

## Schleichen

Auf Wunsch schaltet Imbue Blizzards **Charakterhervorhebung** (Spielmenü › Kampf) automatisch ein, solange du schleichst, und danach wieder auf deine vorherige Einstellung zurück. Die Art wählst du wie im Spielmenü: Kreis, Umriss, Symbol oder eine Kombination; Standard ist **Umriss**. Die Hervorhebung gilt dann überall, nicht nur im Schlachtzug. Hast du die Charakterhervorhebung schon selbst im Spielmenü eingeschaltet, lässt Imbue sie unverändert, und deine Art gilt. Zusätzlich lässt sich die **Silhouette bei Verdeckung** nur im Schleichen einschalten.

Das Modul ist ab Werk **aus** und wird auf der Seite **Schleichen** oder in der Übersicht eingeschaltet. Imbue merkt sich die Werte von vor dem Schleichen auch über Ausloggen und Abstürze hinweg. Falls der Client eine dieser Einstellungen im Kampf sperrt, holt Imbue die Umstellung direkt nach dem Kampf nach.

## Addon-Sammelknopf

Imbue erscheint auch im Addon-Sammelknopf oben rechts an der Minimap. Der Tooltip zeigt Version und Bedienung, links daneben das Logo. Linksklick öffnet Taschendiebstahl im Berufsfenster, Rechtsklick die Optionen.

## Sprachen

Deutsch und Englisch. Die Sprache folgt automatisch dem Client.

## Geplanter Funktionsumfang

- Ein Button je Waffenhand mit Icon, Vorrat, Restzeit und Ladungen
- Linksklick legt auf, Rechtsklick öffnet die Auswahl
- Automatisch der höchste vorhandene Rang
- Profile (z. B. Dungeon, PvP)
- Erinnerung vor Ablauf, Tooltip-Infos, Ersteinrichtung

## Fahrplan

| Schritt | Inhalt | Stand |
| --- | --- | --- |
| Gerüst | TOC, Ace3, Lokalisierung, Optionsseite, Slash-Befehl, Debug | erledigt (0.1.0) |
| Kombopunkte | Kombopunkte des Schurken am Namensschild | erledigt (0.1.1) |
| Kontrolleffekte | Restdauer von Betäubung & Co. am Lebensbalken | erledigt (0.1.12) |
| Kern | sichere Buttons pro Waffenhand, Item-Daten, Auflegen, Vorrat und Restzeit | in Arbeit |
| Auswahl und Profile | Rechtsklick-Auswahl, Auto-Rang, Profile, Kampfsperre | in Arbeit (Profile offen) |
| Komfort | Erinnerung, Tooltip, Ersteinrichtung, Tastenbelegung | offen |

## Danksagung

Die Idee stammt von [EzPoison](https://github.com/wierdthing/EzPoison), Imbue übernimmt keinen Code daraus. Die Erkennung der Kontrolleffekte stammt aus Dotty (MIT, vom selben Autor).

Eingebettete Libraries: [Ace3](https://www.wowace.com/projects/ace3), [LibDataBroker-1.1](https://github.com/tekkub/libdatabroker-1-1), [DRList-1.0](https://github.com/wardz/DRList-1.0) (MIT).

## Lizenz

MIT, siehe [LICENSE](LICENSE).
