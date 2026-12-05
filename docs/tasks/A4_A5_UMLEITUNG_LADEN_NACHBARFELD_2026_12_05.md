# A4/A5: Umgeleiteter Bewegungsbefehl übersteht das Laden und versucht weitere Nachbarfelder (2026-12-05)

Teil von Etappe A aus [ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md](ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md).

## Ziel / Problem
- **A4:** Liegt auf dem Zielfeld eine nicht fitte Einheit, lenkt `HexMovementCommandRuntime` den Befehl auf ein freies Nachbarfeld um und merkt sich die befohlene Zelle (`redirected_from`). Dieses Feld fehlte im Speicherstand. Nach dem Laden gilt die befohlene Zelle nicht mehr als erreicht: `has_hex_position_arrived` und die Speicherprüfung melden „nicht angekommen", das nächste Speichern bleibt mit `mission_movement_pending` gesperrt. Codex-Beleg: `review_clean.log` (FAIL „REVIEW original goal after publish", „REVIEW actual current actor command stable after publish").
- **A5:** Je Ring wird genau ein bestes Ausweichfeld gewählt. Ist es nicht erreichbar (Sackgasse hinter dem Gefallenen), bleibt der Befehl bei `unreachable_target` stehen, obwohl ein anderes Nachbarfeld erreichbar wäre. Codex-Beleg: `review_alternative_clean.log` (Automatik wählt (0,2) und bleibt stehen, direkter Befehl auf (1,0) kommt an).

## Ursache
- A4: `export_state` schrieb `redirected_from` nicht, `_save_validate` kannte das Feld nicht, und der Fingerabdruck des geladenen Auftrags nannte die Ausweichzelle statt der befohlenen. Ein erneut gesendeter gleicher Befehl hätte deshalb nach dem Laden einen neuen Auftrag erzeugt.
- A5: `_redirect_goal_held_by_unfit` merkt sich keine fehlgeschlagenen Ausweichfelder, und der Fehlschlag der Wegsuche führt direkt zu `blocked`.

## Zustandsbesitz
Unverändert: `HexMovementCommandRuntime` besitzt die angenommenen Aufträge einschließlich `redirected_from` und neu `redirect_excluded` (nur im Laufzeitauftrag). `SimulationRoot` fragt weiter über `effective_goal_for`. Kein UI- oder Controller-Zustand.

## Umfang
- Speicherformat `hex_movement_v1`: jedes Intent trägt `redirected_from` (`[]` oder `[q,r]`). `_save_validate` prüft Typ, Gitterbereich und „nicht gleich dem Ziel"; das Laden stellt das Feld wieder her und bildet den Fingerabdruck aus der befohlenen Zelle.
- `_retry_failed_redirect`: Schlägt die Wegsuche zu einer Ausweichzelle fehl (Suche ohne Weg oder Komponenten-Absage), wird die Zelle für diesen Auftrag ausgeschlossen, das Ziel auf die befohlene Zelle zurückgesetzt und im nächsten Tick das nächstbeste Nachbarfeld gewählt. Höchstens `MAX_REDIRECT_RETRIES` (3) weitere Versuche je Auftrag, also höchstens vier Wegsuchen; kein Neuversuch im selben Tick.

## Nicht-Ziele
- B1 („Speichern während laufender Bewegung ist gesperrt") wird nicht bearbeitet.
- Keine Änderung an Fireteam-Stufenbefehlen (`phase`), Ausweichrouten (`recovery`) oder an der Wahl des ersten Ausweichfelds.
- `redirect_excluded` wird nicht gespeichert.

## Akzeptanz
- A4: Nach Laden und Übernehmen (`publish_prepared_restore`) liefert `effective_goal_for` für die befohlene Zelle die Ausweichzelle, `has_hex_position_arrived` und `_command_is_stable` melden „angekommen", das nächste Speichern trägt `redirected_from` weiter, ein erneut gesendeter gleicher Befehl behält Auftrag und Zelle.
- A5: Der Engpass-Fall aus dem Beleg kommt auf (1,0) an (zwei Wegsuchen). Ist kein Nachbarfeld erreichbar, endet der Befehl nach genau vier Wegsuchen bei `unreachable_target`, danach entsteht keine weitere Suche.
- K1 und K2 bleiben grün (kein Pendeln, kein Umleiten ins Leere, zwei Einheiten auf verschiedenen Zellen).

## Betroffene Dateien
- `scripts/core/hex_movement_command_runtime.gd`
- `scripts/tests/hex_goal_unfit_occupant_verifier.gd` (erweitert: A4 nach Übernahme, A5 nächstes Nachbarfeld, A5 Obergrenze mit Zähler der Wegsuchen)

## Lokale Prüfung
`hex_goal_unfit_occupant_verifier`: vorher 28 bestanden / 9 rot, nachher 38 / 0. Nachbarn: `mission_actor_checkpoint_verifier`, `stable_mission_lifecycle_checkpoint_verifier`, `gefechts_save_fortsetzen_verifier`, `hex_movement_save_state_verifier`.

## Risiken / offene Punkte
- Alte Spielstände ohne `redirected_from` werden als `invalid_movement_save_intent` abgelehnt (gewollt: alte Stände verfallen).
- Nach dem Laden beginnt die Zählung der Ausweichversuche neu (`redirect_excluded` wird nicht gespeichert); höchstens vier weitere Wegsuchen je Laden.
- Eine Ausweichzelle, die nur vorübergehend nicht erreichbar war (fitte Einheit läuft durch), bleibt für diesen Auftrag ausgeschlossen.
- **B1-Notiz:** A4 erklärt einen Teil der Speichersperre, aber nicht die Sperre während laufender Bewegung: Nach dem Laden eines Stands mit umgeleitetem Befehl blieb `mission_movement_pending` dauerhaft stehen, bis ein neuer Befehl kam. Ebenso sperrt ein Auftrag, der auf `blocked`/`unreachable_target` hängen bleibt, über `hex_checkpoint_transaction` (Intents außer `arrived`/`canceled`) das Speichern dauerhaft; A5 macht diesen Fall seltener, beseitigt ihn aber nicht (Obergrenze erreicht).
- Nur headless geprüft.

## Gegenprüfung (Sonnet, nur Diff und Task-Datei)

Keine blockierenden Befunde. Gering und offen: Die Formatprüfung verlangt nicht, dass `redirected_from` höchstens zwei Ringe vom Ziel liegt (nur bei manipulierten Ständen von Belang). Wird die Ausweichzelle später selbst von einem Gefallenen belegt, lenkt `_redirect_goal_held_by_unfit` erneut um, ohne die Obergrenze zu zählen; das ist ereignisgebunden, kein Neuversuch je Bild. Das QA-Spielstandspaar `docs/qa/review_completion_20261113/return_source_pair/` enthält einen Bewegungsauftrag ohne das neue Feld und würde jetzt abgelehnt; `legacy_checkpoint_rejection_verifier` bleibt 12/0, `remote_inspection_verifier` und `review_completion_ship_access_verifier` waren laut Kopfkommentar schon vorher nicht lauffähig.
