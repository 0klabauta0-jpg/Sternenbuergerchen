# Review-Arbeitsplan: Missionsuhr

## Ziel und Ursache
Die laufende Missionsuhr darf keine Karte laden: die Slotaufloesung in der Missionsdefinition liest sonst bei freiem Gefecht wiederholt die gesamte Karte. Das Zeitlimit wird bereits beim Missionsstart gespeichert.

## Umfang und Nichtziele
Uhrtext und seine Regression absichern; Kartenaufloesung beim Start und Spielregeln bleiben unveraendert. Weitere Pakete des Arbeitsplans sind getrennte Aufgaben.

## Grundlagen
Arbeitsplan vom 02.12.2026, `docs/dev/world_pause_contract.md`, `docs/ARCHITECTURE.md`.

## Akzeptanz
GM01 und Satellitenabsturzstelle ueber das Hauptmenue starten; je 120 Frames laufend und pausiert keine Kartenladeaufrufe aus dem Uhrpfad. Start, Zeitablauf, Pause, Fortsetzen und Missionsende pruefen. Mikroprobe und echter Spielpfad dokumentieren.

## Dateien und lokale Pruefung
`scripts/meta/meta_layer_flow.gd`, gezielter Verifier unter `scripts/tests/`, dieser Task. Wegwerfprofil verwenden; vor und nach der Aenderung gleiche Probe messen.

## Risiken und offene Punkte
Headless-Mikroprobe allein belegt weder den vollstaendigen Hauptmenuepfad noch sichtbare Bildzeiten. Ergebnisse und Grenzen hier ergaenzen.

## Zwischenstand 02.12.2026
- Basis `51295e95b`, identisch mit origin/main; separater Task-Worktree.
- Ursache bestaetigt: `_build_meta_mission_timer_text` loeste die Definition trotz bereits gespeichertem Limit erneut auf. Der Uhrtext liest nun das aktive Limit und die pausierbare Weltuhr. Das bestehende Label aktualisiert sich nur bei geaendertem Text.
- Isolierte Mikroprobe mit ueberschriebener Definitionsaufloesung, 120 Aufrufe: vorher `20:00`, 120 Aufloesungen, 287 µs; nachher `20:00`, 0 Aufloesungen, 250 µs. Die Probe simuliert die Aufloesung und misst deshalb weder das Laden der Satellitenkarte noch reale Bildzeiten.
- `world_pause_meta_verifier`: 23 Assertions bestanden, 0 fehlgeschlagen, im Wegwerfprofil. Der Lauf meldete die bereits im Arbeitsplan beschriebenen Fehler zu negativen Rechtecken im Hinweispfeil sowie ObjectDB-/Ressourcenreste; kein fehlerfreier Gesamtbeleg.
- `review_mission_timer_real_verifier` im Wegwerfprofil: Hauptmenue-Auswahl und Startvertrag, anschliessend echte Gefechtsstarts GM01 und Satellit; 28 Assertions, 0 Fehlermeldungen der Assertions. 120 laufende und 120 pausierte Frames pro Karte: jeweils null Slotaufloesungen innerhalb des Uhrpfads; Pause hielt den Text konstant. GM01 beim Start der Messung `19:54`, Satellit `39:43`. Zwei UID-Fallback-Warnungen sowie ObjectDB-/Ressourcenrest beim Beenden; nach strengem Pruefgate kein fehlerfreier Gesamtlauf. Der Zaehler erfasst den Slotaufloesungsweg, nicht global alle Kartenladeaufrufe.
- Wiederholung unter paralleler Importlast mit erweiterten Assertions: 32/0, Zeit laeuft nach Fortsetzen und Anzeige begrenzt abgelaufene Restzeit auf `00:00`. Dieselben UID-Warnungen und Ressourcenreste. Wegen Fremdlast keine Leistungsmessung.
- `review_mission_timer_benchmark`: Godot 4.6.2, Windows 10, Ryzen 7 7800X3D, kopflos, Satellitenkarte ohne explizite Slotzahl, Aufwaermaufruf und je sechs Einzelwerte, keine weiteren Godot-Prozesse. Der frueher je Uhrabfrage zusaetzlich ausgefuehrte echte Definitionsaufruf benoetigte 3672918 / 3634898 / 3653981 / 3699699 / 3583517 / 3693523 µs (Median 3663450 µs). Der neue Uhrtext benoetigte 16 / 4 / 3 / 3 / 2 / 2 µs (Median 3 µs), null Slotaufloesungen. Die Referenz misst den entfernten Teilaufruf, nicht die gesamte alte Uhrfunktion; kein FPS- oder GPU-Nachweis.
- Offen: tatsaechliches Missionsende und direkte globale Kartenladezaehlung. Paket nicht abgenommen; keine Mainintegration.

## Integrierter Nachlauf
Nach Integration der Pakete 3b und 8 erneut ueber den echten Freies-Gefecht-Pfad auf GM01 und Satellit: `TIMER_REAL checks=32 failures=0`, Prozesscode 0; je 120 laufende und pausierte Frames ohne Slotaufloesung, Pause/Fortsetzen und Anzeige `00:00` bestanden. Keine Scriptfehler oder ObjectDB-/Ressourcenrest im Protokoll; bekannte zwei UID-Warnungen greifen auf Textpfade zurueck. Ein eigenstaendiger Nachweis der wirklichen Missionsaufloesung am Zeitende sowie direkte Instrumentierung aller `TerrainMapData.load_from_file`-Aufrufe aus dem Uhrpfad sind noch offen; der vorhandene Zaehler deckt die Slotaufloesung ab.

Ergaenzter Lauf auf integriertem Stand: 36/0, Prozesscode 0, dieselben UID-Fallbackwarnungen, keine Scriptfehler oder ObjectDB-/Ressourcenwarnung. Fuer beide geladenen Karten wurde nach den laufenden und pausierten Frames die Uhr des echten CombatLoopDriver kuenstlich ueber das Limit gesetzt und dessen regulaere Aufloesung ausgefuehrt: beide Einsaetze endeten mit `time_limit`. Dies prueft die echte Aufloesung, wartet jedoch nicht die urspruengliche volle Einsatzdauer ab. Die direkte globale Kartenladeinstrumentierung bleibt offen.

## Direkte Kartenladeprobe nach Main-Integration
Auf Integrationsstand 14738db5e wurden ausschliesslich fuer diese Messung ein Print am Eintritt von `TerrainMapData.load_from_file` und Marken unmittelbar vor/nach den je 120 laufenden und pausierten Frames des bestehenden `review_mission_timer_real_verifier` eingefuegt; beide Quelldateien anschliessend bytegenau wiederhergestellt. Zwei echte Starts auf GM01 und Satellitenkarte im getrennten Temp-Profil, 36/0, Prozesscode 0. Zwischen jedem der vier Markenpaare gab es keinen einzigen Aufruf dieses globalen Kartenlade-Einstiegs; Kartenladeaufrufe vor den Marken wurden dagegen erfasst. Missionsende nach kuenstlichem Vorsetzen der Weltuhr war fuer beide Karten bestanden. Vollstaendiges Protokoll `%TEMP%/sb_timer_global_trace_20261202/trace.log`; zwei bekannte UID-Fallbackwarnungen pro Start, keine Engine-/Skriptfehler oder Ressourcenrestwarnung. Der Lauf ist eine funktionale Probe unter paralleler Testlast und keine Leistungsmessung; Kartenladepfade ausserhalb dieses Einstiegspunkts werden nicht erfasst.
