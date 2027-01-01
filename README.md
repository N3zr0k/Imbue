# Imbue

Imbue legt Waffenverzauberungen mit einem Klick auf und behält sie im Blick: Gifte, Wetzsteine, Gewichtssteine, Öle und Schamanen-Imbues. Das Addon ist für **WoW Forever** gebaut und läuft eigenständig, ohne andere Addons.

> **Status:** 0.6.0-latest.1 (neu: Rüstung schwächen am Namensschild und Zielfenster, Truhensuche als Beta). Enthalten: Kombopunkte, Kontrolleffekte, Waffenknöpfe (Gifte und Wetzsteine mit einem Klick), Rüstung schwächen am Lebensbalken, Taschendiebstahl- und Schlossknacken-Statistik mit Truhen auf Minimap und Weltkarte, das Modul Schleichen und ein giftgrüner Rangbalken für Gifte im Berufsfenster. Imbue lädt nur bei Schurken.

## Installation

1. Den Ordner `Imbue` (nicht den Repo-Ordner) nach `World of Warcraft\_classic_beta_\Interface\AddOns\` kopieren.
2. Spiel starten und in der Addon-Liste prüfen, dass **Imbue** aktiv ist.

Imbue ist nur für **Schurken** da. Mit jeder anderen Klasse bleibt es komplett still: keine Einstellungen, kein Chatbefehl, kein Minimap-Symbol, kein Eintrag im Addon-Sammelknopf. Gespeicherte Daten, etwa die kontoweite Taschendiebstahl-Statistik, bleiben dabei erhalten und sind beim nächsten Schurken wieder da.

## Bedienung

| Befehl | Wirkung |
| --- | --- |
| `/imbue` | Einstellungen öffnen |
| `/imbue debug` | Debug-Modus ein- oder ausschalten; im Debug-Modus zeigen Tooltips von Weltobjekten und NPCs in Grau alles, was Imbue dazu auslesen kann oder gespeichert hat (Zeilen mit Farbe, Objekt-ID/NPC-ID, Stufe, Koordinaten) |
| `/imbue diag` | Client-Diagnose ausgeben (Build, Interface-Version, verfügbare APIs, Waffenstatus) |
| `/imbue flashtest` | Aufleuchten der Kontrollzauber in der Aktionsleiste testen |
| `/imbue coords` | Gemerkte Koordinaten (Truhen, bestohlene NPCs) in einem Fenster zum Kopieren anzeigen (Strg+C) |
| `/imbue help` | Befehlsübersicht |

Die Einstellungen liegen in den Blizzard-Optionen unter **AddOns → Imbue**. Unter **Imbue** stehen in der linken Liste wie bei anderen Addons die Unterpunkte **Kombopunkte**, **Kontrolleffekte**, **Waffen** und **Profile**; Imbue selbst zeigt die Übersicht (Module mit Status, Allgemein mit Debug und **Hilfetexte**, Chatbefehle). Mit **Hilfetexte** stehen unter den Optionen kurze graue Erklärungen (ab Werk an). Oben auf Kombopunkte, Kontrolleffekte und Waffen läuft eine Vorschau mit echten Frames: ein Namensschild, das Imbue nach Blizzards eigenem Bauplan nachbaut (dieselben Maße, Grafiken und Anordnung von Balken, Rahmen, Name und Stufe wie im Spiel, mit erfundenen Werten) und das so jeder im Blizzard-Menü gewählten Darstellung und Größe folgt, auch ohne sichtbares Namensschild, das Zielfenster in der Mitte und ein Aktionsknopf. Spieler- und Zielfenster in der Vorschau sind feste Nachbildungen von Blizzards Fenstern mit erfundenen Werten (Lebens- und Energiebalken, Porträt). Sie übernehmen die Größe deiner echten Fenster, auch wenn ein Addon wie ReFrame, ElvUI oder EllesmereUI sie skaliert oder ersetzt. Die Größe deines Zielfensters merkt sich Imbue bei jedem Zielwechsel außerhalb des Kampfs und nutzt sie auch ohne Ziel. Jede Änderung siehst du dort sofort. Solange die Seite offen ist, läuft dieselbe Vorschau auch an den echten Frames im Spiel: Auf **Kombopunkte** füllen sich deine echten Kombopunkte (am Spielerfenster oder am Namensschild deines Ziels), auf **Kontrolleffekte** zeigen Namensschild, Zielfenster und Porträt deines aktuellen Ziels den Beispiel-Effekt (dafür ein Ziel wählen, auch ein freundliches).

## Kombopunkte (Schurke)

Imbue zeigt deine Kombopunkte über dem Namen am Namensschild deines Ziels, in der Original-Grafik der Retail-Schurkenleiste. Kennt der Client diese Grafik nicht, nimmt Imbue die Kombopunkte des Classic-Zielfensters. Sind alle fünf (oder mehr) voll, wechseln sie von Rot in eine eigene Farbe (ab Werk Weißgelb), leuchten und pulsieren als Signal für den Finisher. Die Farbe stellst du auf der Seite **Kombopunkte** unter **Volle Punktzahl** ein (**Standard** setzt sie zurück). Dafür müssen feindliche Namensschilder eingeschaltet sein (Taste **V**).

Oben auf der Seite **Kombopunkte** zeigt eine gemeinsame Vorschau links dein Spielerfenster (mit erfundenen Werten gefüllt) und rechts das Namensschild. Darunter stehen die Einstellungen in zwei Spalten, jeweils unter ihrer Hälfte der Vorschau. Über der Vorschau stehen ein Hinweis, dass die Vorschau auch an deinen echten Frames läuft, eine einblendbare Erklärung und die Knöpfe **0** bis **5** samt **Anhalten/Abspielen**, mit denen du eine feste Punktzahl zeigst. Ist eine Anzeige aus, verschwinden ihre Einstellungen und ein kurzer Satz sagt, was passiert.

- **Namensschild:** ein- und ausschalten, Skalierung (Standard 75 %, Knöpfe für 75 % und 100 % = Originalgröße), vertikaler Abstand gemessen von der Mitte des Lebensbalkens (−100 bis 100 Pixel, Standard −8, der Regler rastet bei −15 und 30 ein, dazu Knöpfe **Balken** (−15), **Name** (30) und **Standard** (−8)). In der Vorschau kannst du die Punkte auch mit der Maus nach oben oder unten ziehen.
- **Spielerfenster:** **Am Spielerfenster anzeigen** setzt die Punkte wie die Retail-Kombopunktleiste unter dein Spielerfenster (auch an Spielerfenstern von Addons wie ElvUI) und blendet Blizzards Kombopunkte am Zielfenster aus. Dazu wählst du, ob alle Sockel immer zu sehen sind wie in Retail oder nur die erhaltenen Punkte, die **Größe** (50 bis 150 %, Standard 100 %) und den **Abstand zum Fenster** (−30 bis 30 Pixel, Standard 0 = Lage wie in Retail). **Standard** setzt beides zurück.

Beide Anzeigen sind unabhängig voneinander. Für andere Klassen ist die Seite ausgeblendet.

## Kontrolleffekte an Namensschildern

Ist ein Gegner durch **deine** Zauber betäubt oder handlungsunfähig (beides blau), gefürchtet (lila), zum Schweigen gebracht (orange), bewegungsunfähig oder verlangsamt (beides gelb), legt Imbue direkt unter seinen Lebensbalken eine eigene Leiste mit halber Höhe, in der Grafik der Mana-/Energieleisten des Spiels. Buffs und Debuffs unter dem Lebensbalken rutschen so lange nach unten. Wie in Dotty wächst der Balken von links und rechts zur Mitte; treffen sich beide Hälften, ist der Effekt vorbei. In der Mitte sitzt das Symbol des Effekts, so hoch wie der Lebensbalken. Beim Nierenhieb richtet sich die Dauer nach den eingesetzten Kombopunkten. Unterbricht dein **Tritt** einen Zauber, zeigt Imbue die 5 Sekunden Zaubersperre als Stille an. Wirkt der Gegner vorher wieder einen Zauber, endet die Anzeige. Die Restsekunden lassen sich optional einblenden. Wirken mehrere Effekte, gewinnt der stärkere (Betäubung vor Handlungsunfähig vor Furcht vor Stille vor Bewegungsunfähig vor Verlangsamt).

Am Zielfenster erscheint die Anzeige auf dem Energie-/Manabalken und füllt ihn in voller Höhe; die Mana-/Energiefüllung wird solange ausgeblendet. Das Bild des Gegners im Zielfenster wird dabei durch das Symbol des Effekts ersetzt, darauf zeigt ein runder Uhr-Wischer die Abklingzeit deines Zaubers und die Zahl die Restzeit des Effekts. Ist der Zauber wieder bereit, während der Effekt noch läuft, blitzt der Rand einmal grün auf, sobald auch genug Energie dafür da ist. Unabhängig davon leuchtet das Symbol des Zaubers in deiner Aktionsleiste mit dem Proc-Leuchten des Spiels auf, sobald er wieder bereit ist und die Energie reicht. Beides lässt sich in den Optionen einzeln abschalten, außerdem für jeden Schurken-Kontrollzauber (Fieser Trick, Nierenhieb, Solarplexus, Kopfnuss, Blenden) getrennt: Klick auf das Symbol schaltet um; graues Symbol mit roter Schrift heißt aus, halb durchsichtiges Symbol mit dunkler Schrift heißt noch nicht gelernt. Mit „Aufleuchten testen“ in den Optionen siehst du den Effekt sofort. Endet der Effekt, kehrt das normale Porträt zurück.

Einstellungen auf der Seite **Kontrolleffekte**: ein- und ausschalten, auch am Zielfenster, Namensschilder nur für das aktuelle Ziel, Restsekunden, und für jede Art, die ein Schurke auslöst, ein eigener Schalter und eine eigene Farbe mit Transparenz (Betäubung, Handlungsunfähig, Furcht durch Blenden, Stille durch Tritt, Verlangsamt durch Verkrüppelndes Gift).

Effekte anderer Spieler erscheinen grau.

## Rüstung schwächen am Lebensbalken

Solange dein **Rüstung schwächen** auf einem Gegner liegt, zeigt Imbue es an seinem Namensschild und im Zielfenster. Drei Darstellungen stehen zur Wahl:

- **Silberner Auswahlrahmen** (Standard): Der gelbe Rahmen um das Namensschild deines ausgewählten Gegners (Lebensbalken und Stufe) pulsiert silbern. Diese Darstellung gibt es nur am Namensschild, im Zielfenster zeigt sie nichts.
- **Schraffur**: helle Schrägstreifen über dem Lebensbalken, die mit der Restzeit zurückweichen.
- **Silberner Balken**: Der Lebensbalken selbst wird silbern, solange Rüstung schwächen wirkt. Ein Kontrolleffekt färbt darüber, Quest-Orange liegt darunter.

In den letzten 5 Sekunden pulsiert die Anzeige schnell (abschaltbar). Einstellungen auf der Seite **Rüstung schwächen**: Darstellung, Farbe (Silber, bei der Schraffur Stahlblau), Namensschilder (auch nur aktuelles Ziel), Zielfenster und ein Probelauf am aktuellen Ziel. Erkennung wie bei den Kontrolleffekten: Ist die Aura lesbar, gilt sie; im Kampf merkt sich Imbue den eigenen Zauber (30 Sekunden).

## Waffen

Zwei Knöpfe im Stil der Aktionsleiste: links die Waffenhand, rechts die Schildhand.

- **Linksklick** legt das gewählte Gift auf. Imbue nimmt automatisch den höchsten Rang aus deinen Taschen, den du mit deiner Stufe benutzen darfst.
- **Shift+Linksklick** legt einen Wetzstein (Klingen) oder Gewichtsstein (stumpfe Waffen) auf, passend zur Waffe und zum Inhalt deiner Taschen. Solange Shift gedrückt ist, zeigen die Knöpfe den Stein. Charaktere ohne Gifte legen schon mit Linksklick den Stein auf.
- **Rechtsklick** öffnet die Giftauswahl. Sie klappt je nach Lage der Knöpfe nach oben, unten, links oder rechts auf. Im Kampf gilt eine neue Auswahl erst nach dem Kampf.
- **Alt+Ziehen** verschiebt beide Knöpfe zusammen, außer die Position ist in den Optionen fixiert.

Liegt ein Gift auf, zeigt der Knopf dieses Gift mit giftgrünem Rahmen und die Restzeit in der Mitte. Mit gedrückter Shift-Taste zeigt er den Wetz- oder Gewichtsstein; liegt der auf, leuchtet der Rahmen weiß mit einem Funkeln oben rechts, und in der Mitte steht die Restzeit des Steins (auch wenn zusätzlich ein Gift aufliegt). Läuft der Stein bald ab (Warnschwelle) und liegt kein Gift auf oder läuft das Gift länger, rückt der Stein auch ohne Shift nach vorn und pulsiert weiß; ein Linksklick legt dann den Stein nach (im Kampf erst nach dem Kampf umgestellt). Unten rechts steht, wie oft du noch auflegen kannst. Fehlt der Vorrat, wird der Knopf dunkel wie eine nicht nutzbare Fähigkeit. Läuft das Gift bald ab, warnt Imbue wahlweise mit pulsierendem Rahmen (grüner Verlauf nach innen), Bildschirmmeldung und Chatnachricht; ab welcher Restzeit, stellst du in Minuten und Sekunden ein (0:05 bis 15:00). Beginnt ein Kampf und liegt auf einer Waffe kein Gift, erscheint in der Bildschirmmitte eine grüne Meldung wie bei einer Schlachtzugswarnung (Option **Kein Gift bei Kampfbeginn**, ab Werk an).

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
- **Truhen auf Minimap und Weltkarte**: Plünderst du aus einer Truhe in der Welt eine Schrottkiste oder Schließkassette (feste Liste von Item-IDs: Junkboxes 16882–16885, 29569; Lockboxes 4632–4638, 5758–5760, 31952, 43622, 43624, 68729, 88567), merkt sich Imbue die Truhe an ihrer Objekt-ID mit Karte und Koordinaten und zeigt sie als kleinen Punkt mit Truhensymbol auf der Minimap und auf der Weltkarte (Karte der Zone). Knackst du eine Truhe in der Welt und öffnest sie, lernt Imbue ihre Objekt-ID, auch ohne Kassette darin; jede Truhe mit gelernter ID kommt ab dann bei jedem Plündern auf die Karte. Kassetten im Inventar oder im Handelsfenster zählen nicht. Mitgeliefert sind gut 500 bekannte Fundorte in 19 Zonen (eigene Messungen im Rotkammgebirge plus die Orte von Wowhead Forever für alle Schlossknacken-Truhen der offenen Welt: Schließkisten, Geldkassetten, Quest-Truhen); sie stehen ausgegraut auf der Karte, bis du sie selbst plünderst; dann wird der Punkt farbig. Die nötige Schlossknacken-Stufe schätzt Imbue aus der Farbe von „Verschlossen“ im Tooltip der Truhe (rot, orange, gelb, grün, grau) und deinem aktuellen Wert und grenzt sie bei jedem Draufzeigen weiter ein; der Kartenpunkt zeigt sie als „ca. 31–55“. Für bekannte Truhen (Übungsschließkassetten, Fußtruhen, Strongboxes, eisen- und mithrilbeschlagene Truhen; Objekt-IDs von warcraft.wiki.gg/Wowhead) steht stattdessen der feste Mindestwert, z. B. „ab 110“. Angenommen sind die Abstufungen der Sammelberufe (orange bis 25 unter deinem Wert, gelb 25–49, grün 50–99, grau ab 100). Erkannt wird nur über IDs, nicht über Namen; Truhen, die du nur gesehen oder nicht öffnen konntest, kennt Imbue darum nicht. Taschendiebstahl und Leichen kommen nicht auf die Karte. Maus über den Punkt zeigt Truhe, gefundene Kassetten mit ihrer Schlossknacken-Stufe (warcraft.wiki.gg), letzten Fund und Koordinaten. Alle Stufen sind nach deinem Wert eingefärbt: rot = Wert reicht noch nicht, orange/gelb/grün = noch Punkte möglich, grau = keine Punkte mehr. Ist die Stufe einer Truhe bekannt, hat auch ihr Kartensymbol diese Farbe (Minimap und Weltkarte); sonst bleibt es wie bisher. Die Stufe steht auch im Tooltip der Truhe in der Welt; da Forever dort keine Objekt-ID liefert, ordnet Imbue den Namen zu (Fundort gleichen Namens bis 40 m, sonst alle gemerkten Namen). Unter jeder Stufenangabe (Kartenpunkt, Truhe in der Welt) steht dein eigener Wert als „Dein Schlossknacken: 87 / 150“, ebenso am Zauber „Schloss knacken“ und an Kassetten aus der Liste im Beutel; Boni stehen grün dahinter, ein nur gemerkter Wert (Fertigkeitenliste zugeklappt) ist mit „gemerkt“ markiert. Die Truhen gelten für alle Charaktere des Accounts. Ist GatherMate2 installiert, zeigt Imbue zusätzlich dessen gesammelte Schlossknacken-Truhen (Übungsschließkassette, Ramponierte, Durchnässte, Verbeulte, Bemooste und Scharlachrote Fußtruhe) als nicht bestätigte Truhen mit Stufenspanne je Truhenart; es zeigt immer nur ein Addon diese Truhen: solange Imbue Truhen auf Minimap oder Weltkarte anzeigt, blendet es genau diese Truhenarten in GatherMate2 aus (andere Schätze bleiben); sind Imbues Truhen aus, zeigt GatherMate2 sie wieder. An der Weltkarte blendet ein Imbue-Knopf in der runden Knopfleiste links (unter den anderen Knöpfen, Library Krowi_WorldMapButtons) die Truhen auf Minimap und Weltkarte gemeinsam ein und aus (und damit die von GatherMate2 aus und ein). In den Optionen unter Taschendiebstahl → Allgemein mit einem Schalter für Minimap und Weltkarte zusammen abschaltbar, unter „Statistik zurücksetzen“ mit **Truhen löschen …** leerbar.
- **Kassetten per Rechtsklick knacken**: Rechtsklick auf eine verschlossene Schließkassette oder Schrottkiste in deinen Taschen wirkt „Schloss knacken“ direkt auf sie; der Tooltip zeigt dann zusätzlich „<Rechtsklick: Schloss knacken>“. Ist die Kassette geknackt, öffnet Rechtsklick sie wie gewohnt. Erkannt wird an der Zeile „Verschlossen“ im Tooltip, gilt also für jede verschlossene Kassette. Linksklick, Ziehen und Shift-Klick verhalten sich normal. Im Kampf nicht möglich (Blizzard sperrt geschützte Knöpfe). Abschaltbar unter Taschendiebstahl → Allgemein.
- **Bestohlene NPCs**: Zu jedem Taschendiebstahl merkt sich Imbue im Hintergrund die NPC-ID, wie oft der NPC bestohlen wurde, welche Schrottkisten und Schließkassetten er brachte und wo er stand (Koordinaten). Das ist die Grundlage für einen späteren Tooltip und wird nicht auf der Karte angezeigt.
- **Minimap-Symbol**: Linksklick öffnet Taschendiebstahl im Berufsfenster, Rechtsklick die Optionen. Für Broker-Leisten (Titan Panel, ChocolateBar) gibt es zusätzlich einen LibDataBroker-Starter.
- **Truhensuche**: Öffnest du eine Schlossknacken-Truhe in der Welt, erscheint ein Pfeil (Questpfeil des Spiels) mit Abstand und Namen, der zur nächsten Truhe im Gebiet zeigt. Bist du dort angekommen (bis 10 m), gilt der Ort als besucht, egal ob eine Truhe dasteht, und der Pfeil zeigt zur nächsten; jede geöffnete Truhe macht ihren Ort (bis 5 m) ebenfalls zu „besucht“. Besuchte Orte kommen nach 15 Minuten wieder in die Suche. Ist im aktuellen Gebiet keine passende Truhe (mehr) offen, nennt das Fenster das nächste Gebiet mit Truhen, die dir noch Punkte geben (Stufe bekannt, nicht grau), samt Abstand zur nächsten solchen Truhe, und der Pfeil zeigt bei laufender Suche dorthin (nur auf demselben Kontinent). Der Knopf **Gebiet »** im Fenster führt gezielt zum nächsten Gebiet mit gelben oder orangen Truhen (gute Punkte); jeder weitere Klick nimmt das nächstfernere Gebiet, im Zielgebiet geht die normale Suche weiter. Ist dein Schlossknacken-Wert unbekannt, zählt einfach das nächste Gebiet mit Truhen. Truhen über deinem Schlossknacken-Wert überspringt die Suche (abschaltbar), Truhen mit unbekannter Stufe bleiben drin. Ein kleines Fenster zeigt das Gebiet, die nächsten fünf Truhen mit Stufe (nach deinem Wert eingefärbt) und Abstand und einen Knopf **Start/Stopp**. Einstellungen wie beim Statistikfenster (anzeigen, nur im Schleichen, kompakt, Rahmen, Größe, Deckkraft, dazu Pfeilgröße) unter Taschendiebstahl → Truhensuche, mit Vorschau. Shift + Ziehen verschiebt Pfeil und Fenster, Rechtsklick auf den Pfeil stoppt die Suche. Das Fenster öffnet sich, sobald du eine Truhe in der Welt öffnest (Kassetten im Inventar nicht), und lässt sich über ein Aktionsleisten-Symbol (verschlossene Truhe) auf- und zuklappen: In den Optionen steht das Symbol selbst; zieh es auf eine Aktionsleiste (technisch ein Account-Makro „Truhensuche“). Das Kreuz oben rechts schließt das Fenster ebenfalls; der Pfeil läuft dabei weiter. Nach „Stopp“ startet das nächste Öffnen einer Truhe in der Welt die Suche wieder; Kassetten im Inventar lösen sie nicht aus.

## Schleichen

Auf Wunsch schaltet Imbue Blizzards **Charakterhervorhebung** (Spielmenü › Kampf) automatisch ein, solange du schleichst, und danach wieder auf deine vorherige Einstellung zurück. Die Art wählst du wie im Spielmenü: Kreis, Umriss, Symbol oder eine Kombination; Standard ist **Umriss**. Die Hervorhebung gilt dann überall, nicht nur im Schlachtzug. Hast du die Charakterhervorhebung schon selbst im Spielmenü eingeschaltet, lässt Imbue sie unverändert, und deine Art gilt. Zusätzlich lässt sich die **Silhouette bei Verdeckung** nur im Schleichen einschalten.

Das Modul ist ab Werk **aus** und wird auf der Seite **Schleichen** oder in der Übersicht eingeschaltet. Imbue merkt sich die Werte von vor dem Schleichen auch über Ausloggen und Abstürze hinweg. Falls der Client eine dieser Einstellungen im Kampf sperrt, holt Imbue die Umstellung direkt nach dem Kampf nach.

Weitere Schalter auf der Seite **Schleichen** (alle ab Werk aus):

- **Klick aufs Porträt schaltet Schleichen**: Linksklick auf dein Spielerporträt schaltet Schleichen ein oder aus. Rechtsklick öffnet weiter das Menü, Linksklick mit Shift, Strg oder Alt wählt dich wie gewohnt als Ziel.
- **Schleichen im Porträt anzeigen**: Solange du schleichst, zeigt dein Spielerporträt wahlweise **Rauch** (Standard; über dem Porträt, unter dem Rahmen des Spielerfensters), das Symbol von **Verschwinden** oder beides; danach kommt dein Porträt zurück. Als Rauch stehen acht Rauchbilder aus dem Spiel zur Wahl, die sich langsam drehen; Größe und Stärke lassen sich je Rauch einstellen.
- **Porträt beim Schleichen entfärben** (ab Werk an, sobald das Modul läuft): Dein Spielerporträt ist grau, solange du schleichst.
- **Abklingzeit von Schleichen im Porträt** (ab Werk an, sobald das Modul läuft): Nach dem Schleichen läuft über deinem Spielerporträt eine Uhr wie auf den Aktionsknöpfen ab, in der Mitte steht die Restzeit in Sekunden.
- **Vignette beim Schleichen** (ab Werk aus): Der Bildschirmrand wird abgedunkelt bzw. eingefärbt, solange du schleichst; die Mitte bleibt frei. Farbe, Intensität und Randbreite sind einstellbar.
- **Eigene Taste zum Schleichen**: Eine frei wählbare Taste (Standard **Shift + mittlere Maustaste**) schaltet Schleichen außerhalb des Kampfs, auch beim Laufen. Die Taste drückst du im Tastenfeld: Tastatur, Maustasten 3–5, Mausrad oder Controller-Taste, gern mit Shift, Strg oder Alt. Darunter steht im Klartext, was gewählt ist (z. B. „Shift + Maustaste 3“, „Taste F“, „Controller-Taste A“). Ist die Taste in Blizzards Tastenbelegung schon vergeben, weist Imbue darauf hin und überschreibt sie nicht. Links- und Rechtsklick lassen sich im Spiel nicht belegen.

Die Porträt-Funktionen haben eine Vorschau mit einem nachgebildeten Spielerfenster und sind auf Blizzards Standard-Spielerfenster abgestimmt. Änderungen an Klick und Taste, die du im Kampf machst, gelten erst nach dem Kampf.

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

Eingebettete Libraries: [Ace3](https://www.wowace.com/projects/ace3), [LibDataBroker-1.1](https://github.com/tekkub/libdatabroker-1-1), [DRList-1.0](https://github.com/wardz/DRList-1.0) (MIT), [HereBeDragons-2.0](https://github.com/Nevcairiel/HereBeDragons) (BSD), [Krowi_WorldMapButtons](https://github.com/TheKrowi/Krowi_WorldMapButtons) (BSD-3).

## Lizenz

MIT, siehe [LICENSE](LICENSE).
