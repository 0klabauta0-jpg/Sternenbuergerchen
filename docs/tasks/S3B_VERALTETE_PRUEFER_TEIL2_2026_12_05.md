# S3b: Veraltete Prüfer und Werkzeug, Teil 2 (2026-12-05)

Teil der Sichtung aus [BLOCK1_SPIELBARKEIT_2026_12_05.md](BLOCK1_SPIELBARKEIT_2026_12_05.md); Hintergrund zur Landemarke in [ASCHENTAL_SPAWN_ALPHA_LANDBAR_2026_12_05.md](ASCHENTAL_SPAWN_ALPHA_LANDBAR_2026_12_05.md).

## Ziel / Problem
Drei Prüfer und ein Werkzeug haben feste Erwartungen aus der Zeit vor den Kartenänderungen (GM01 vom 04.12., Aschental-Klippenrevision und Landefeld vom 04./05.12.). Sie sind rot oder tragen eine falsche Konstante, obwohl das Spiel das neue Verhalten absichtlich zeigt.

## Ursache je Prüfer
- `editor_e2_bestuecken_verifier` (82/2): Der Prüfer verlangt, dass `maps/editor_e2_gm01_testkopie.json` bytegleich mit `maps/Ground_Mission01_32x32.json` ist (Kopfkommentar: „Kopie von Ground Mission 01“). Die Kopie entstand mit Commit `c0b234b5a` (28.11.), GM01 wurde danach mehrfach geändert (zuletzt `1ac2dba85`). Gewollt ist die Kopie, daher neu aus der aktuellen GM01 erzeugt (`cp`, ein Erzeugungsskript gibt es nicht).
- `massif_landing_probe` (38/3): Die Probe wählte die Landemitte `(184,-2)` nur mit Radius-3-Prüfung (`_hull_free`). Das Spiel prüft die Schiffspose (`_validate_campaign_field_lz` → `_validate_ground_ship_pose`, Rumpf und Ausstieg) und lehnt dort zu Recht ab. Außerdem war `PAD = (7,11)` der Bodenbezug für Sortierung und Erreichbarkeit; das Landefeld liegt seit 05.12. auf `(25,-22)`.
- `satellite_massif_verifier` (9/6, zuletzt 10/5): feste Werte vom 29.11. (8 Landemassive, Stufen 9/6/4, 53 598 erreichbare Felder, 988 Felder ab Stufe 4). Der Aschental-Umbau hat die Karte geändert; gemessen jetzt 4 Landemassive, Stufen 7/5/3, 98 381 erreichbar, 62 674 ab Stufe 4. Das Landepad kam aus einem Eintrag, den `TerrainMapData` nicht durchreicht, daher fiel es auf `(7,11)` zurück.
- `tools/orte_verschieben_a4.py`: `PAD = (7, 11)` trägt noch den alten Marker.

## Zustandsbesitz
Unverändert. Es ändert sich kein Spiel-, Karten-Gameplay- oder UI-Zustand. Geändert werden nur Erwartungen in Prüfern, die Testkopie (Archivkopie für den E2-Prüfer) und eine Konstante in einem nicht ausgeführten Einmal-Werkzeug.

## Umfang
- Testkopie neu aus GM01.
- `massif_landing_probe`: Landemitte muss zusätzlich `_validate_campaign_field_lz` des Controllers bestehen; `PAD = (25,-22)`; Diagnosezeile `INFO Randfeld-Diagnose` bei Zeitüberschreitung.
- `satellite_massif_verifier`: Konstanten `PAD_FELD`, `MASSIF_LEVELS = [7,5,3]`, `REACHABLE_AFTER = 98381`, `HIGH_REACHED = 62674`, mindestens 4 Landemassive; Kommentare angepasst.
- `tools/orte_verschieben_a4.py`: `PAD = (25, -22)`.

## Nicht-Ziele
Kein Spielcode, keine Karte (`maps/satellite_crash_site.json` unberührt), Werkzeug wird nicht ausgeführt, kein Commit.

## Akzeptanz
- `editor_e2_bestuecken_verifier` und `satellite_massif_verifier` grün (Exit 0, Ergebniszeile).
- `massif_landing_probe`: Landemitte wird angenommen, LZ-Klick setzt auf das gewünschte Feld, die Plateau-Gegenproben sind grün.

## Betroffene Dateien
- `maps/editor_e2_gm01_testkopie.json`
- `scripts/tests/massif_landing_probe.gd`
- `scripts/tests/satellite_massif_verifier.gd`
- `tools/orte_verschieben_a4.py`

## Lokale Prüfung
| Prüfer | vorher | nachher |
| --- | --- | --- |
| `editor_e2_bestuecken_verifier` | 82/2 | 84/0 (Exit 0) |
| `satellite_massif_verifier` | 10/5 | 15/0 (Exit 0) |
| `massif_landing_probe` | 38/3 | 51/1 (Exit 1, siehe offene Punkte) |

## Risiken / offene Punkte
- Klickumrechnung geprüft: Das Feld `(-19,13)` im alten Protokoll war nur der unveränderte `_lz_position`-Wert nach der abgelehnten Landung (Ablehnung, kein Umrechnungsfehler). Mit gültiger Landemitte setzt der Klick exakt auf das gewünschte Feld `(222,5)`; kein Fehler in `6c6c19b41`.
- Offen (mögliche echte Ursache, nicht behoben): In `massif_landing_probe` startet der Marschbefehl der Person auf dem Plateau nicht. `execute_selected_fireteam_orders` liefert `true`, Befehlstext „FT1 MOVE E 16F N Walk“, aber die Person bleibt auf dem Zugangsfeld `(214,13)` (`moving=false`, keine Routenbindung), auch bei einem Ziel drei Felder entfernt, 15 s lang. Zeitüberschreitung in „Truppführer steht auf einem Randfeld“ (Probe 51/1). Ob Spiel (Routenplanung ab dem Schiffszugang auf dem Plateau) oder Probe (Auswahl/Zeitablauf kopflos), ist ungeklärt; der Rest der Probe (Rückweg, Abflug) läuft deshalb nicht.
- Frage an den Nutzer: Sind 4 statt 8 Landemassive nach dem Aschental-Umbau gewollt? Der Prüfer erwartet jetzt „mindestens 4“, entschieden ist das nicht.
- Die festen Zahlen in `satellite_massif_verifier` brechen bei jeder weiteren Kartenänderung am Aschental erneut.
- `editor_e2_gm01_testkopie.json` wird auch von `benit_editor_20261202_verifier` und `productive_ground_maps.gd` geladen; Inhalt entspricht jetzt GM01 vom 05.12.
