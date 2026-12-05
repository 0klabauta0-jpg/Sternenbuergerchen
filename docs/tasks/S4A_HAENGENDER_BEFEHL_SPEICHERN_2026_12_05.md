# S4a: Ein endgültig gescheiterter Bewegungsbefehl sperrt das Speichern nicht mehr (2026-12-05)

Teil von Etappe A aus [ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md](ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md). Folgt aus [S5_SPEICHERHINWEIS_WARTEN_2026_12_05.md](S5_SPEICHERHINWEIS_WARTEN_2026_12_05.md) (Befund c) und der B1-Notiz in [A4_A5_UMLEITUNG_LADEN_NACHBARFELD_2026_12_05.md](A4_A5_UMLEITUNG_LADEN_NACHBARFELD_2026_12_05.md).

## Ziel / Problem
Ein Bewegungsbefehl auf ein unerreichbares Ziel endet in `HexMovementCommandRuntime` als `blocked` / `unreachable_target`, auch nach den höchstens drei Ausweichversuchen (`MAX_REDIRECT_RETRIES`). Die Einheit steht. Die Speicherprüfung lehnt trotzdem mit `mission_movement_pending` ab. Der Spieler liest „Bewegung abwarten: Gespeichert wird, sobald alle stehen.“, aber die Sperre löst sich erst, wenn er einen neuen Befehl gibt.

## Ursache
- `hex_checkpoint_transaction.gd` (`prepare`) zählte jeden gespeicherten Auftrag, der weder `arrived` noch `canceled` ist, als laufende Bewegung.
- `stable_mission_lifecycle_checkpoint.gd` (`_command_is_stable`) nahm einen `move_to_position`-Befehl nur nach Ankunft als ruhend an. Ein gescheiterter Befehl kommt nie an und sperrte dort ebenfalls.

## Zustandsbesitz
Unverändert: `HexMovementCommandRuntime` besitzt die Aufträge mit Status und Grund. Speicherprüfung und Lebenszyklusprüfung lesen nur. Der neue statische Helfer `HexMovementCommandRuntime.is_settled_failure(intent, pose)` liegt beim Besitzer und beantwortet eine Frage: Ruht dieser Auftrag als endgültig gescheitert?

## Umfang
- Ruhend gescheitert heißt: Status `blocked`, Grund `unreachable_target` oder `target_unwalkable`, keine Rückweich-Phase (`recovery`), die Einheit bewegt sich nicht und hält keine Wegreservierung. Offene Ausweichversuche stehen als `active`/`redirect_retry` und fallen damit nicht darunter.
- `hex_checkpoint_transaction.gd`: neue statische Prüfung `has_pending_movement` (arrived, canceled oder ruhend gescheitert sperren nicht). Die Prüfung auf laufende Wegstücke und bewegte Einheiten bleibt unverändert.
- `stable_mission_lifecycle_checkpoint.gd`: `_command_is_stable` nimmt zusätzlich einen ruhend gescheiterten Auftrag desselben Befehls (Token oder interne Kennung) als ruhend.
- Speichern und Laden tragen `blocked` schon: `_save_validate` lässt den Status zu, Status und Grund werden übernommen. Nach dem Laden sucht der Auftrag einmal neu und endet wieder als `blocked`/`unreachable_target`.

Gewählt wurde die Lesart „ruhend“ in der Prüfung statt eines neuen Endzustands: kein neuer Status, kein Eingriff in Ablauf, Speicherformat oder Anzeige. Ein Auftrag mit `blocked` sucht weiter neu, wenn sich Hindernisse ändern. Dann ist er wieder `active` und sperrt wie bisher.

## Nicht-Ziele
Kein neuer Auftragsstatus, keine Änderung am Speicherformat, keine Änderung an Wegsuche oder Ausweichlogik, kein neuer Hinweistext.

## Akzeptanz
- Befehl auf ein unerreichbares Ziel: Nach dem Scheitern sperrt das Speichern nicht mehr mit `mission_movement_pending`, weder in der Transaktions- noch in der Lebenszyklusprüfung.
- Der gespeicherte Stand lädt. Danach hat der Auftrag denselben Status und Grund und sperrt weiter nicht.
- Ein laufender Befehl sperrt weiter.

## Betroffene Dateien
- `scripts/core/hex_movement_command_runtime.gd` (`is_settled_failure`)
- `scripts/core/hex_checkpoint_transaction.gd` (`has_pending_movement`)
- `scripts/mission/stable_mission_lifecycle_checkpoint.gd` (`_command_is_stable`)
- `scripts/tests/speicherhinweis_warten_verifier.gd` (Fall c als Abnahme, neuer Fall d)

## Lokale Prüfung
`speicherhinweis_warten_verifier`: vorher rot (18 bestanden, 4 rot), nachher grün (22 bestanden). Die Nachbarn sind grün: `hex_goal_unfit_occupant_verifier` (38), `hex_movement_save_state_verifier` (33), `mission_actor_checkpoint_verifier` (17) und `stable_mission_lifecycle_checkpoint_verifier` (33).

## Risiken / offene Punkte
- `redirect_excluded` wird nicht gespeichert. Ein umgelenkter Auftrag, der nach drei Versuchen gescheitert ist, versucht nach dem Laden die Nachbarfelder erneut. Für diese wenigen Takte sperrt er das Speichern, dann ruht er wieder.
- Die Transaktion ist nur über ihre statische Prüfung getestet, nicht mit einem vollen Fortsetzen. Die langen Prüfer (`gefechts_save_*`, `campaign_active_mission_continue`) wurden nicht gestartet.
- Nur headless geprüft.
