# K2: Feuerpause-Pruefer misst in Simulationszeit (2026-12-05)

Teil von Block 2 aus [ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md](ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md), Abschnitt 14.

## Ziel / Problem
`gefechts_save_feuerpause_verifier` wartet in `_save_in_pause` auf das Speichern in der Feuerpause und gab dafuer eine Frist in Wanduhrzeit (300 s, `Time.get_ticks_msec`) vor. Unter Last (Sammellauf, langsamer Rechner) laeuft die Simulation langsamer, die Frist reisst, und der Pruefer wird rot, obwohl das Spiel richtig arbeitet.

## Ursache
Die Feuerpause selbst ist in Simulationsticks definiert (`CHECKPOINT_FIRE_PAUSE_TICKS` = 600 in `mission_combat_loop_driver.gd`). Die Pruefgrenze nutzte dagegen Wanduhrzeit, die nicht mit der Spielzeit mitlaeuft.

## Zustandsbesitz
Unveraendert: Der Pruefer liest nur `SimulationRoot.tick_counter`; keine Spielzustaende, kein Produktivcode betroffen.

## Umfang
- `_save_in_pause`: Pruefgrenze ist jetzt 18000 Simulationsticks (5 Minuten Spielzeit bei 60 Takten je Sekunde), gemessen ab Beginn der Wartezeit an `tick_counter`.
- Die Wanduhr bleibt dort nur als grosszuegiges Sicherheitsnetz gegen Endlosschleifen (30 Minuten) und ist keine Pruefaussage.
- Die Abfrage `save_tick - last_shot >= CHECKPOINT_FIRE_PAUSE_TICKS` war schon in Ticks und bleibt.

## Nicht-Ziele
- Die Wartegrenzen von `_wait(...)` und `_save_when_stable(...)` stehen im Eltern-Pruefer `gefechts_save_fortsetzen_verifier.gd` und werden hier nicht angefasst.
- Kein Produktivcode, keine Aenderung der Feuerpause selbst.

## Akzeptanz
- Keine Pruefaussage haengt mehr an Wanduhrzeit; die verbleibende Wanduhr ist ein reines Sicherheitsnetz (30 Minuten).
- Syntaxpruefung ohne Parse Error.

## Betroffene Dateien
- `scripts/tests/gefechts_save_feuerpause_verifier.gd`

## Lokale Pruefung
- Syntax: `Godot --headless --path . --check-only -s res://scripts/tests/gefechts_save_feuerpause_verifier.gd` (ohne Parse Error).
- Der Lauf dauert etwa 11 Minuten und erfolgt im Sammellauf am Ende, nicht einzeln.

## Risiken / offene Punkte
- Laeuft die Simulation gar nicht (Stillstand), greift nur das 30-Minuten-Sicherheitsnetz.
- `_wait`/`_save_when_stable` im Eltern-Pruefer messen eventuell ebenfalls in Wanduhrzeit; ungeprueft, hier bewusst nicht Teil des Umfangs.
- Lauf steht aus (Sammellauf).
