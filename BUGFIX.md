# Bugfixes

## 0.5.15-beta.1
- Zaubersperre nach erfolgreichem Tritt erschien nur am Zielfenster, nicht am Namensschild (Sven): Die Sperre ist keine Aura, das Namensschild wird nur über das Ziel neu gezeichnet. Dabei las Imbue nur `namePlateUnitToken`, das Forever-Namensschilder oft nicht haben. Jetzt dient `UnitFrame.unit` als Rückfall, notfalls wird das Schild über die GUID des Ziels gesucht.

## 0.5.14-beta.1
- Kassetten ließen sich in den Taschen weder per Rechtsklick noch über das Zaubersymbol knacken (Sven): Der sichere Knopf über dem Taschenplatz hörte nur auf Loslassen, der Client löst bei „Aktion beim Drücken“ aber beim Drücken aus (wie beim Porträt in 0.3.5). Jetzt Drücken und Loslassen, Linksklick hebt die Kassette nur beim Loslassen auf. Außerdem lag der Knopf auch dann über dem Platz, wenn „Schloss knacken“ schon auf ein Ziel wartete, und fing den Klick ab. Jetzt verschwindet er, sobald ein Zauber ein Ziel sucht, und der Klick trifft den echten Taschenplatz.

## 0.5.13-beta.1
- Zaubersperre nach erfolgreichem Tritt wurde nicht immer angezeigt (Sven): Unterbrochene Kanalzauber melden nur das Kanalende, nicht „unterbrochen“, und wurden darum nie erkannt. Jetzt merkt sich Imbue beim Tritt, wie lange der Kanal noch laufen sollte, und wertet ein deutlich früheres Ende als Unterbrechung. Außerdem brach jede Sofortfähigkeit des Gegners (z. B. körperliche Angriffe) die Anzeige sofort ab; jetzt beenden sie nur noch neue Zauber mit Zauber- oder Kanalzeit. Das Zeitfenster zwischen Tritt und Unterbrechung ist von 0,6 auf 1 s gewachsen, und wo der Client den Unterbrecher mitliefert, wird er direkt genutzt.

## 0.5.9-beta.1
- Rauch fehlte in der Schleichen-Vorschau der Optionen (Sven): Die Vorschau prüfte noch `Stealth.SMOKE`, das mit dem eigenen Rauch in 0.3.11-beta.1 entfernt wurde. Seitdem blieb der Rauch dort immer aus, nur das Verschwinden-Symbol und das graue Porträt wurden noch gezeigt. Jetzt prüft sie die Rauch-Funktion selbst und zeigt die gewählte Blizzard-Textur wie im Spiel.
- Stufenkreis der Spielerfenster-Attrappe in den Vorschauen war oval statt rund (Sven): Die Attrappe nahm fest die Classic-Grafik mit festen Texturkoordinaten. Jetzt übernimmt sie Grafik und Koordinaten vom echten Blizzard-Spieler- bzw. Zielfenster (nur lesend), sonst wie bisher.

## 0.5.4-beta.1
- Zeile „Dein Schlossknacken“ fehlte in Kartenpunkt-, Truhen- und Kassetten-Tooltips (luacheck-Warnung): `A and A()` kürzte die Rückgabe auf einen Wert, Rang und Höchstwert blieben leer.

## 0.5.3-beta.1
- Steinzeit verschwand, sobald ein Gift auf die Waffe kam (Sven): Im Forever-Client bleibt der Stein neben dem Gift bestehen, GetWeaponEnchantInfo meldet je Hand aber nur eine Verzauberung. Die Steinansicht liest die Steinzeit jetzt aus der Tooltip-Zeile („Geschärft … (28 Min.)“) und nimmt den gemerkten Ablaufzeitpunkt des Steins für Sekunden.

## 0.5.2-beta.1
- Restzeit des Steins fehlte weiterhin in der Steinansicht (Sven): Ein selbst aufgelegter Stein wurde nur gemerkt, wenn die Restzeit dabei stieg. Auf einem Gift mit mehr Restzeit (bis 60 Min.) fiel sie aber auf 30 Min. Jetzt zählt auch eine neue Verzauberungs-ID. „Geschärft“/„Beschwert“ wird überall in der Tooltip-Zeile gesucht. Mit /imbue debug zeigt der Knopf-Tooltip, was die Erkennung sieht.

## 0.5.1-beta.1
- Restzeit von Wetz- und Gewichtsstein fehlte in der Steinansicht (Shift gedrückt, Sven): Den Stein erkannte Imbue nur am Tooltip („Geschärft“/„Beschwert“) oder wenn es ihn selbst aufgelegt hatte. Lag der Tooltip beim ersten Lesen noch nicht vor, galt der Stein dauerhaft als Gift. Jetzt erkennt Imbue Steine zusätzlich an ihrer Verzauberungs-ID und prüft eine unbekannte Art alle 2 s neu.

## 0.3.5-beta.1
- Klick aufs Spielerporträt schaltete Schleichen nicht (Sven): Der sichere Knopf hörte nur auf Loslassen, der Client löst bei „Aktion beim Drücken“ aber beim Drücken aus; außerdem lag er womöglich unter den Kind-Frames des Spielerfensters. Jetzt Drücken und Loslassen wie bei den Waffenknöpfen, deutlich höhere Ebene, Lage nach dem Einloggen neu gemessen.

## 0.3.2-beta.1
- Lua-Fehler beim Einschalten von „Klick aufs Porträt schaltet Schleichen“ (Stealth.lua:216, „Cannot anchor protected frames to regions“, Sven): Der sichere Klickknopf hing direkt an der Porträt-Textur. Jetzt hängt er am Spielerfenster, an der gemessenen Stelle des Porträts.

## 0.2.32-beta.1
- GatherMate2-Truhen kamen nach dem Ausschalten der Imbue-Truhen nicht zurück (Sven): Imbue schaltete sie erst wieder ein, wenn Minimap UND Weltkarte aus waren. Jetzt hängt es an der Weltkarte (Imbue-Knopf an der Karte).

## 0.2.30-beta.1
- Truhensymbol auf der Karte wechselte bei Mouseover nicht auf das Hover-Symbol (Sven): Die Hover-Haken wurden vor dem Tooltip-Skript gesetzt und von diesem überschrieben.

## 0.2.29-beta.1
- Lua-Fehler beim Laden in 0.2.28-beta.1 (PickPocket.lua:53, „db“ nil, Sven): Der Imbue-Knopf an der Weltkarte las seine Einstellung schon beim Laden der Datei, bevor die Datenbank bereitstand. Er wartet jetzt darauf.

## 0.2.25-beta.1
- Schlossknacken-Leiste auf der Taschendiebstahl-Seite fehlte nach /reload, bis ein anderer Reiter geöffnet wurde (Sven): Forever liefert die Fertigkeit erst, wenn das Berufsfenster seine Daten geladen hat. Die Leiste fasst jetzt kurz nach (bis 3 s), reagiert auf die Berufsdaten-Ereignisse und zeigt bis dahin den zuletzt gemerkten Wert.

## 0.2.14-beta.1
- Porträt im Zielfenster der Vorschau blieb eckig: Preview.lua rief RoundMask auf, bevor die lokale Funktion definiert war; der Aufruf ging ins Leere. Jetzt vorwärts deklariert, das Porträt ist rund maskiert wie das Symbol.

## 0.2.13-alpha.1
- Restzeiten von Gift und Stein vermischten sich (Sven): Beim Wechsel Gift ↔ Stein las Imbue den Waffen-Tooltip einmal, solange er noch die alte Verzauberung zeigte, und behielt die falsche Art. Außerdem machte die Regel „kein Giftname = Stein“ Gifte zu Steinen. Jetzt wird bei jeder Änderung (andere Verzauberungs-ID oder neue Restzeit) 3 s lang neu erkannt; Gifte zusätzlich an ihrer Verzauberungs-ID; Steine an „Geschärft“/„Beschwert“ oder daran, dass Imbue sie aufgelegt hat.
- Frisch aufgelegtes Gift löste sofort die Bildschirmmeldung „läuft in 0 ab“ aus (Sven): Der Client meldet die neue Verzauberung im ersten Moment ohne Dauer. Eine Verzauberung ohne Dauer zählt jetzt noch nicht als aufgelegt.

## 0.2.10-alpha.1
- Restzeit eines Wetzsteins fehlte in der Steinansicht (Sven): Imbue erkannte einen Stein nur, wenn es ihn selbst aufgelegt und das Auflegen bemerkt hatte; sonst galt er als Gift. Jetzt gilt jede Verzauberung, deren Tooltip keinen Giftnamen nennt, als Stein.

## 0.2.8-alpha.1
- Giftrahmen: Lage nach Svens Messung im Spiel (oben links −2/+4, unten rechts +1/−1).

## 0.2.7-alpha.1
- Giftrahmen saß nach rechts unten versetzt (Sven, Bild): Er hing an Blizzards NormalTexture, die im Forever-Client nicht mittig liegt. Jetzt mittig um den Knopf, 1 px darüber hinaus.

## 0.2.6-alpha.1
- Linksklick legte seit 0.2.3 kein Gift mehr auf (Sven): Beim Umbau auf Blizzards ActionButtonTemplate stand die sichere Vorlage vor der Aktionsknopf-Vorlage, deren Klick-Verhalten den sicheren Klick überdeckte. Reihenfolge jetzt wie bei Blizzards Aktionsleiste (sichere Vorlage zuletzt).
- Giftauswahl wirkte nach dem Einloggen verloren (Sven): Die Auswahl war gespeichert, galt aber nur, wenn der Client das Giftrezept als gelernt meldete. Jetzt gilt sie auch, solange Fläschchen davon in den Taschen sind.

## 0.2.5-alpha.1
- Giftauswahl: Klick auf ein Gift wählte nichts aus (Sven). Die Auswahl schloss sich schon beim Drücken der Maustaste, weil Imbue nur prüfte, ob die Maus über dem (flächenlosen) Auswahlrahmen lag, nicht über den Einträgen.

## 0.2.4-alpha.1
- Schildhand ließ sich per Rechtsklick nicht auswählen (Sven): Vorbelegt war Tödliches Gift, das erst ab Stufe 30 gelernt wird. Imbue hielt die Hand dann für „nur Stein“ und öffnete keine Auswahl. Jetzt gilt bei nicht gelernter Auswahl das erste gelernte Gift; die Auswahl öffnet sich, sobald irgendein Gift gelernt ist.

## 0.2.1-alpha.1
- Lua-Fehler beim Laden (Sven, WeaponButtons.lua:597 „attempt to call a nil value“): Das Waffenmodul hatte AceEvent nicht eingebunden, RegisterEvent fehlte. Modul jetzt mit AceEvent-3.0; Events, die der Client nicht kennt, werden still übersprungen.

## 0.1.99-alpha.1
- ADDON_ACTION_BLOCKED „Frame:Hide()“ beim Öffnen der Taschendiebstahl-Seite im Kampf (Sven): Blizzards Rezeptseite ist im Kampf geschützt. Imbue blendet sie dann nicht aus, sondern legt die eigene Seite vorübergehend darüber (Schicht HIGH) und holt das Aus-/Einblenden nach dem Kampf nach.

## 0.1.96-alpha.1
- Taschendiebstahl zählte einen schon bestohlenen Gegner erneut als Versuch (Sven). „Schon bestohlen“ zählt jetzt gar nicht mehr; Imbue merkt sich bestohlene Gegner (GUID) und zählt weitere Versuche am selben Gegner nicht mit, auch bei „keine Taschen“.
- Gegner ohne Taschen zählen nicht mehr als Versuch (Sven).
- „Entdeckt“ nur noch, wenn der bestohlene Gegner dich angreift; vorher zählte jeder Kampfbeginn in den 3 s danach (z. B. ein anderer Gegner). Greift er erst bis 10 s später an, wird „leer“ nachträglich zu „entdeckt“.
- Bestohlene Gegner bleiben 15 Minuten gemerkt, auch über /reload.
- Makros mit @mouseover/@focus: Name und Kennung kommen jetzt vom tatsächlichen Ziel des Zaubers statt immer vom aktuellen Ziel.

## 0.1.95-alpha.1
- Lua-Fehler beim Öffnen der Taschendiebstahl-Seite (Sven, PickPocketUI.lua:234): Die neue scrollbare Liste nutzte die Vorlagenprüfung, die erst weiter unten im Code stand. Sie steht jetzt davor.
- Zielfenster: Restdauerbalken ohne Symbol in der Mitte (Sven, Kopfnuss). Bei eingeschaltetem Porträt-Symbol wurde das Balkensymbol bewusst ausgeblendet; es bleibt jetzt immer sichtbar.

## 0.1.94-alpha.1
- Verlauf auf der Taschendiebstahl-Seite ragte unten aus dem Rahmen (Sven). Die Liste scrollt jetzt (Blizzards ScrollBox mit Scrollleiste wie die Rezeptliste).

## 0.1.93-alpha.1
- Lua-Fehler im Sitzungsdiagramm beim Öffnen der Seite (Sven, PickPocketUI.lua:390): Die Hilfe für die Verlaufsfläche stand im Code hinter dem Diagramm und war dort noch nicht bekannt. Sie steht jetzt davor; alle Taschendiebstahl-Dateien auf dieselbe Art Fehler geprüft.

## 0.1.91-alpha.1
- Filter auf der Taschendiebstahl-Seite saß höher als die Schlossknacken-Leiste (Svens Screenshot). Er wird jetzt senkrecht mittig zur Leiste ausgerichtet.

## 0.1.90-alpha.1
- Schlossknacken-Leiste ohne Schrift (Sven): Die Vorlage legt die Schrift auf eine feste Ebene, die unter der Seite lag. Text wird jetzt selbst gesetzt und über den Balken gehoben.

## 0.1.88-alpha.1
- Berufsfenster: Titel und Porträt des Berufs kamen auf der Taschendiebstahl-Seite manchmal zurück (Svens Screenshot), weil Blizzard sie bei jeder Aktualisierung neu setzt. Imbue hängt sich an SetTitle/SetTitleFormatted/SetPortraitToAsset/Refresh, merkt sich Blizzards neuen Stand für das Abwählen und setzt den eigenen wieder.

## 0.1.87-alpha.1
- Berufsfenster: Bei anderem gewähltem Beruf blieben oben Reste der Rezeptseite sichtbar (Rangbalken, Svens Screenshot), weil die Taschendiebstahl-Ansicht nur darübergelegt war. Jetzt eigene Seite wie Blizzard (pf.Pages ausblenden, Titel/Porträt setzen, beim Abwählen zurück); die Strata-Lösung aus 0.1.86 ist entfernt.

## 0.1.86-alpha.1
- Taschendiebstahl-Reiter ließ sich auswählen, aber nicht wieder abwählen (Sven). Der Reiter wählt jetzt nur aus (kein Umschalten mehr); abgewählt wird er, wenn Blizzard einen Beruf oder die Übersicht auswählt (RightTabSelected). Keine Haken mehr an fremden Reitern (Sven: „Du musst nichts verknüpfen“).
- Taschendiebstahl-Reiter saß in 0.1.85 unter dem Hilfe-Reiter (Svens Screenshot). Die Suche fremder Reiter per Lage ist entfernt; der Reiter hängt jetzt am letzten sichtbaren Blizzard-Reiter, bei geladenem ATT einen Platz weiter.
- Rangbalken der Berufsübersicht lagen auch in 0.1.85 über der Taschendiebstahl-Ansicht (Svens Screenshot), obwohl die Ebene (frameLevel) höher war. Die Ansicht bekommt jetzt eine Fensterschicht (Strata) über der höchsten des Berufsfensters; Strata schlägt Ebene.

## 0.1.85-alpha.1
- Taschendiebstahl-Reiter im Berufsfenster: Die Rangbalken der Berufsübersicht lagen über der Taschendiebstahl-Ansicht (Svens Screenshot). Die Ansicht liegt jetzt beim Öffnen über der höchsten Ebene des Berufsfensters.
- Diagramm-Legende zeigte leere Kästchen (Spielschrift kennt „■“ nicht); jetzt Farbfelder als Textur. Ohne Gold keine Achsenbeschriftung „1 Kupfer“ mehr.
- Taschendiebstahl-Reiter im Berufsfenster verdeckte den ATT-Reiter (Svens Screenshot 0.1.84): Die Suche nach der Reiterreihe fand den ATT-Reiter nicht. Ist ATT geladen und endet die gefundene Reihe mit einem Blizzard-Reiter, bleibt jetzt ein Reiterplatz für ATT frei.

## 0.1.77-alpha.1
- ADDON_ACTION_FORBIDDEN beim Login (Svens Meldung 0.1.76, PickPocket.lua:471): Der Forever-Client sperrt COMBAT_LOG_EVENT_UNFILTERED für Addons, schon RegisterEvent ist eine geschützte Funktion (pcall fängt das nicht ab). Taschendiebstahl nutzt das Kampflog nicht mehr; „entdeckt“ = Kampfbeginn (PLAYER_REGEN_DISABLED) bis 3 s nach dem Versuch ohne Beutefenster.

## 0.1.74-alpha.1
- 0.1.73 machte die Zielfenster-Vorschau kaputt (Svens Screenshot: breiter grüner Balken unter dem Fenster, Balken verschoben). Die Änderungen aus 0.1.73 an Preview.lua sind zurückgenommen, Stand wieder 0.1.72. Ursache noch offen; Laufzeit-Texturen nicht mehr pauschal durchsichtig machen bzw. Füllung nicht ohne Prüfung im Spiel umstellen.

## 0.1.73-alpha.1
- Lebensbalken im Vorschau-Zielfenster schwarz (Svens Debug-Zeile 0.1.72: „health 23,40 125x20 L2 -13580“). ReFrames Balkentextur ist eine Laufzeit-Textur mit negativer Nummer; SetTexture damit zeichnet nichts. Solche Nummern werden jetzt verworfen, die Füllung nimmt die Standard-Balkentextur mit der Balkenfarbe (fast Weiß gilt als unbekannt → Standardfarbe). Wirkt auch für schon gemerkte Abbilder.
- „Rahmen nicht transparent“ (Svens Screenshot 0.1.72): Balkenhintergründe und Ränder von ReFrame sind Farbtexturen (negative Nummer). Die Kopie setzte sie per SetTexture und zeichnete dadurch deckend schwarz, die Stun-Leiste dahinter war verdeckt. Jetzt (Svens Vorgabe): Flächen komplett durchsichtig, schmale Streifen grau als Rand. Die echte Farbe ist nicht auslesbar.

## 0.1.72-alpha.1
- Kontrolleffekte-Vorschau: Stun-Balken lag noch vor dem Rahmen des Energiebalkens (Svens Screenshot 0.1.71). ReFrames Rand gehört zum Balken-Frame selbst (Backdrop, Schichten unter der Füllung), ließ sich also nicht über die Leiste legen. Wie im Spiel liegt die Leiste jetzt eine Ebene HINTER dem Balken-Frame; die Füllung ist währenddessen ausgeblendet. FrontLayer entfernt.
- Offen: Lebensbalken im gemerkten Zielfenster teils schwarz (freundliches Ziel); Debug-Zeile „Preview: target copy …“ zur Klärung.

## 0.1.71-alpha.1
- Kontrolleffekte-Vorschau: Effekt-Symbol im Porträt eckig über dem Ring (Svens Screenshot 0.1.70). Die runde Maske hing an der kopierten Porträt-Textur, die beim Kopieren in eine andere Ebene umgehängt wird. Das Symbol ist jetzt eine eigene Textur im Porträt-Frame mit fester runder Maske, 6 % eingerückt, also innerhalb des Rings.

## 0.1.70-alpha.1
- Kontrolleffekte-Vorschau (Svens Screenshots 0.1.69, „nur in der Vorschau, im Spiel passt es“): Stun-Balken vor dem Rahmen, Porträt-Ring unter dem Symbol, Lebensbalken schwarz. Ursache: Die Kopie legte jede Frame-Ebene direkt auf die nächste, eigene Frames (CC-Leiste, Uhr-Wischer) landeten so über allen Ebenen. Wie im Spiel (Blizzards TargetFrameContainer mit Rahmen und Porträt liegt über TargetFrameContent mit den Balken) bleiben jetzt Ebenen frei: CC-Leiste direkt über dem Energiebalken, Uhr-Wischer direkt über dem Porträt, alles Höhere darüber. Das echte Porträt wird nicht mehr mitkopiert, das Vorschau-Porträt liegt auf seiner Schicht. Füllungen liegen über Balkenhintergründen auf höherer Ebene (ReFrame). Altes Abbild wird einmal neu aufgenommen.

## 0.1.69-alpha.1
- Kontrolleffekte-Vorschau, Zielfenster kaputt (Svens Screenshots 0.1.68): Namensleiste blau überdeckt, Lebens- und Energiebalken schwarz, eckiger Kasten hinter dem runden Porträt. Ursache: der Rahmen-Fix aus 0.1.65 holte ALLE Teile vor Balken und Porträt nach vorn, auch Hintergründe, die die erfundenen Füllungen zudeckten. Jetzt nur noch schmale Randstreifen und Grafiken, die den Energiebalken ganz umschließen; beim Porträt nichts mehr, stattdessen sitzt der Uhr-Wischer 6 % eingerückt.

## 0.1.65-alpha.1
- Kontrolleffekte-Vorschau: Der blaue Stun-Balken und das Effekt-Symbol im Porträt lagen über dem Rahmen des kopierten Zielfensters (Svens Screenshot). Sie sind eigene Frames über der Kopie. Alle Rahmenteile, die im Abbild vor Balken oder Porträt liegen, werden jetzt auf einer eigenen Leinwand obenauf noch einmal gezeichnet; die Restzeit liegt darüber.

## 0.1.64-alpha.1
- Kontrolleffekte-Vorschau zeigte „Tot“ und einen leeren Lebensbalken (Svens Screenshot, aus 0.1.62): Das gemerkte Zielfenster stammte von einem toten Ziel. Tote Ziele werden nicht mehr gemerkt, und Texte in den Balken übernimmt die Vorschau nicht mehr. Das alte Abbild wird beim nächsten lebenden Ziel ersetzt.
- Kontrolleffekte-Vorschau: Die Restzeit saß nicht mittig im Porträt. Sie hing an einer festen Stelle mit fester Größe; jetzt liegt sie wie im Modul in einem Rahmen über dem tatsächlichen Porträt, mittig, Größe 42 % des Porträts.
- Addon-Symbol erschien weder in der Addon-Liste noch in der Optionsliste (Svens Meldung): Der Forever-Client wertet ## IconAtlas nicht aus. Das Symbol steckt jetzt als eingebettete Grafik im Titel und im Namen der Optionskategorie.

## 0.1.63-alpha.1
- Lua-Fehler „CrowdControl.lua:250: Target-of-target unit tokens are not allowed for this call“ (Svens Meldung, 550-mal): UNIT_COMBAT kommt auch für Einheiten wie „targettarget“; KeyFor fragte dafür C_NamePlate.GetNamePlateForUnit, das solche Tokens nicht annimmt. Namensschilder werden jetzt über einen geschützten Helfer gesucht, der zusammengesetzte Tokens auslässt.

## 0.1.62-alpha.1
- Kontrolleffekte-Vorschau: Das Porträt zeigte kein Effekt-Symbol, keinen Uhr-Wischer und keine Restzeit (Svens Screenshot). Die Vorschau setzte das Symbol nur über SetPortraitToTexture, das der Forever-Client offenbar nicht kennt; das Modul selbst hatte schon den Rückfall SetTexture. Die Vorschau nutzt jetzt denselben Rückfall.
- Kontrolleffekte-Vorschau: Ohne Ziel erschien das alte Classic-Ersatzfenster statt Svens ReFrame-Zielfenster, weil es ohne Ziel kein Zielfenster zum Kopieren gibt. Imbue merkt sich jetzt das Aussehen des Zielfensters (siehe CHANGELOG).

## 0.1.59-alpha.1
- Kombopunkte: Die beiden Spalten begannen auf verschiedener Höhe (Svens Screenshot, aus 0.1.56). AceGUIs Flow-Layout richtet Nachbarn in einer Reihe an ihrer Mitte aus, die kürzere Spalte rutschte darum nach unten. Alle Spalten bekommen jetzt die Höhe der höchsten.

## 0.1.57-alpha.1
- Vorschau: Am Spielerfenster füllten sich die Kombopunkte bei „Alle Sockel immer“ nicht (Svens Meldung, aus 0.1.56). Die Kopie des echten Spielerfensters nahm Imbues eigene Kombopunkt-Leiste am Spielerfenster mit; als Standbild lagen deren leere Sockel genau über den animierten Vorschau-Punkten. Bei „Nur erhaltene Punkte“ war die echte Leiste ohne Punkte versteckt, darum ging es dort. Die eigene Leiste wird jetzt beim Kopieren übersprungen.
- Vorschau: Lebens- und Energiebalken des Spielerfensters waren leer und das Porträt schwarz, weil der Client die echten Füllungen nicht lesbar macht. Die Vorschau füllt sie jetzt selbst mit erfundenen Werten (85 % Leben, 70 % Energie) und zeichnet das Porträt.

## 0.1.55-alpha.1
- Blizzards Kombopunkte am Zielfenster blieben sichtbar, obwohl die Punkte aufs Spielerfenster gestellt waren (Svens Meldung, seit 0.1.49): Imbue setzte nur die Deckkraft auf 0, Blizzards ComboFrame_Update blendet das Frame bei neuen Punkten aber mit UIFrameFadeIn wieder auf 1 (classic_era ComboFrame.lua). Jetzt wird ComboFrame beim Zeigen sofort wieder versteckt; schaltet man zurück aufs Zielfenster, zeichnet ComboFrame_Update es neu.

## 0.1.52-alpha.1
- Kombopunkte am Spielerfenster fehlten ganz (Svens Meldung, aus 0.1.50): Die Fenstersuche verlangte einen Lebensbalken höchstens drei Ebenen tief. Im Retail-artigen Spielerfenster liegt er auf Ebene vier (PlayerFrame > PlayerFrameContent > PlayerFrameContentMain > HealthBarsContainer > HealthBar), darum fand Imbue kein Spielerfenster und blendete die Punkte aus. Jetzt wird bis Ebene sechs gesucht, und Blizzards eigenes Spieler- und Zielfenster zählt immer, wenn es zu sehen ist.

## 0.1.50-alpha.1
- Kombopunkte am Spielerfenster standen oben rechts statt unter dem Spielerfenster (Svens Screenshot, aus 0.1.49): Die Suche nahm das größte sichtbare Frame mit `unit = "player"`. Das war vermutlich eine große Fläche ohne Lebensbalken, etwa die Buff-Leiste oben rechts. Jetzt zählen nur Frames, die wirklich zu sehen sind (nicht durchsichtig, auf dem Bildschirm, mit Lebensbalken), und Blizzards eigenes Spielerfenster hat Vorrang. Die Lage selbst entspricht Retail (Blizzard_UnitFrame/Mainline: Container mit TOP an PlayerFrame BOTTOM +30/+25, Leiste mit topPadding 10).

## 0.1.46-alpha.1
- Lua-Fehler „TextStatusBar.lua:110: attempt to compare a secret number value (execution tainted by 'Ace3')“ (aus 0.1.45): Das in der Vorschau nachgebaute echte Blizzard-Namensschild lief als Addon-Code und bekam die Lebenspunkte als Secret-Werte, Blizzards Balken-Code konnte sie dann nicht vergleichen. Blizzards eigene Vorschau funktioniert nur, weil sie selbst nicht „tainted“ ist. Imbue baut kein echtes Namensschild mehr, sondern übernimmt die Grafik eines sichtbaren Namensschilds (wie in 0.1.44).

## 0.1.31-alpha.1
- Solarplexus wurde gar nicht mehr angezeigt (Fehler aus 0.1.30): Ignoriert wurde nur der erste Treffer, der Gift-Proc desselben Schlags beendete die Anzeige trotzdem, und die bisherige 0,2-s-Schonfrist fehlte. Jetzt zählen bei Solarplexus alle Treffer der ersten Sekunde nicht, bei anderen Effekten die ersten 0,2 s wie vorher.

## 0.1.30-alpha.1
- Solarplexus wurde im Kampf nur kurz angezeigt: Der Zauber verursacht selbst Schaden, und dieser Treffer galt als „Schaden bricht den Effekt“. Der erste Treffer innerhalb von 1,5 s nach dem Zauber zählt jetzt nicht (gefunden über Svens Debug-Log).

## 0.1.28-alpha.1
- Kontrollbalken am Zielfenster war bei Gegnern mit Mana/Energie nicht zu sehen: Er liegt auf der Ebene des Manabalkens und verlor gegen dessen Füllung. Die Füllung wird jetzt ausgeblendet, solange der Balken läuft, und danach wiederhergestellt.

## 0.1.27-alpha.1
- Porträt wurde weiterhin nicht ersetzt: Eigene Texturen über dem Porträt lagen je nach Aufbau des Zielfensters darunter. Imbue setzt das Symbol jetzt direkt in Blizzards Porträt-Textur (SetPortraitToTexture) und stellt danach das Bild des Ziels wieder her (SetPortraitTexture).

## 0.1.26-alpha.1
- Porträt wurde gar nicht mehr ersetzt: Seit 0.1.22 lag unser Frame auf der Ebene von TargetFrame und damit unter dessen Porträt-Textur. Symbol und Zeit sind jetzt Texturen von TargetFrame selbst (BORDER, Unterebene 7): über dem Porträt, unter dem Rahmen.

## 0.1.25-alpha.1
- Porträt im Zielfenster wurde nicht zuverlässig ersetzt: Bei fremden Effekten im Kampf verbirgt der Client das Symbol, dann blieb das Porträt. Jetzt erscheint ein Ersatzsymbol.
- Restzeit fehlte bei verborgener Dauer: Sie kam nur über die Cooldown-Zahlen des Spiels, die standardmäßig aus sind. Imbue schreibt die Zeit jetzt selbst aus dem DurationObject.

## 0.1.24-alpha.1
- Kontrollbalken und Porträt fehlten manchmal beim Stun: Ein verfehlter Auto-Angriff kurz nach dem Stun galt als „widerstanden“ und löschte ihn. Fehlschläge prüft Imbue jetzt nach 0,5 s über die Kontrolleffekt-Liste des Ziels.
- Nierenhieb lief nur 1 Sekunde: Aus der Beschreibung wurde die erste Dauer gelesen (1 Punkt). Jetzt zählt die Dauer zu den Kombopunkten beim Absenden.
- Kombopunkte blieben an toten Zielen sichtbar: Der Client behält sie bis zum Zielwechsel. Tote Ziele zeigen jetzt keine Kombopunkte und keine Kontrolleffekte.

## 0.1.22-alpha.1
- Kontrollbalken und Porträt-Symbol lagen über dem Rahmen des Zielfensters. Laut Blizzard-Quelle (TargetFrame.xml) liegen Balken und Porträt auf der Ebene des Zielfensters, der Rahmen eine darüber; Imbue legt seine eigenen Frames jetzt auf diese Ebene.

## 0.1.21-alpha.1
- Kontrollbalken am Zielfenster fehlte: Das Overlay war ein Kind des Manabalkens und wurde mit ihm versteckt (NPCs ohne Energie). Es hängt jetzt am Zielfenster und ist nur am Manabalken verankert. (Vermutete Ursache, im Spiel noch unbestätigt.)

## 0.1.15-alpha.1
- Lua-Fehler „Auras cannot be accessed when secret while tainted“: Der Client sperrt fremde Auren im Kampf. Alle Aura-Abfragen laufen jetzt geschützt (`pcall`), Secret-Werte gelten als fehlend; im Kampf erkennt Imbue die eigenen Zauber über den Cast (Ansatz aus Dotty).

## 0.1.14-alpha.1
- Kontrolleffekte erschienen nicht: Der Lebensbalken der Namensschilder liegt im Client unter `UnitFrame.HealthBarsContainer.healthBar`, gesucht wurde nur `UnitFrame.healthBar`. Kombopunkte hingen deshalb an der Mitte des Namensschilds statt an der Lebensbalken-Mitte.
