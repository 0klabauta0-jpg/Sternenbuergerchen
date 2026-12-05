# S5: Der Speicherhinweis nennt, worauf der Spieler warten muss (2026-12-05)

## Ziel / Problem
Bei laufender Bewegung, alarmierter Gegnerstreife und verzögerten oder mehrfachen Gegnerwellen sagten die Hinweise nur, dass „noch nicht" gespeichert werden kann. Der Spieler erfuhr nicht, worauf er warten muss.

## Ursache
Die Texte in `CampaignSaveProjection.blocked_text` waren zustandsbeschreibend („in der aktuellen Phase noch nicht", „mit einer alarmierten Gegnerstreife noch nicht"). Die tatsächlichen Gründe sind:
- `mission_movement_pending` (`hex_checkpoint_transaction.gd`): offener Bewegungsbefehl oder laufendes Wegstück.
- `mission_enemy_contact_unsupported` (`CombatLoopDriver.get_checkpoint_fire_pause_blocker`): alarmierte Streife (`_enemy_patrol_contact_locked`).
- `mission_enemy_unsupported` (`mission_enemy_precontact_checkpoint.gd` Z. 47ff., `campaign_active_mission_capture.gd`): mehr als eine Welle, verzögerte Welle oder nicht alle Wellen gestartet.
- `mission_fire_pause_required` nennt Feuerpause und Dauer bereits und bleibt unverändert.

## Zustandsbesitz
Unverändert. Die Sperrgründe kommen von Runtime und Checkpoint-Prüfung; `CampaignSaveProjection` übersetzt sie nur in Text. Keine Sperrbedingung wird angefasst.

## Umfang
Nur drei Texte: Bewegung („Bewegung abwarten: …"), Streife und Wellen („Gefecht läuft – warten, bis …").

## Nicht-Ziele
Keine Änderung an Speichersperren, Checkpoint-Prüfung, Runtime oder Umbau des Speicherns.

## Akzeptanz
- Die drei Texte nennen das Warten und worauf.
- Bewegungs-Sperre löst sich nach Ankunft (Prüfer (b)).
- Die Gegenprobe (c) ist als Befund festgehalten, nicht behoben.

## Betroffene Dateien
- `scripts/meta/campaign_save_projection.gd` (Texte)
- `scripts/tests/speicherhinweis_warten_verifier.gd` (neu)
- `scripts/tests/campaign_save_blocked_text_verifier.gd` (eine Prüfzeile auf den neuen Wellen-Text angepasst, weil sie den alten Text wörtlich verglich)

## Lokale Prüfung
`speicherhinweis_warten_verifier` (vorher rot 5/3, nachher grün), Nachbarn `campaign_save_blocked_text_verifier` (75/0) und `review_completion_ux_20261113`.

## Risiken / offene Punkte
- Befund (c), nicht behoben (gehört zu Speichern/Bewegung): Ein Befehl zu einem unerreichbaren Ziel bleibt bei `blocked` / `unreachable_target` stehen und gilt für die Speicherprüfung weiter als offen (Status nicht `arrived`/`canceled`). Die Sperre `mission_movement_pending` bleibt dann dauerhaft, bis der Befehl ersetzt oder abgebrochen wird. Der Text „Bewegung abwarten" wäre in diesem Fall irreführend.
- Der Prüfer bildet die Bewegungsbedingung mit `export_state()` von Bewegung und Boden nach (dieselbe Bedingung wie in `hex_checkpoint_transaction.gd`), ruft die Transaktion aber nicht selbst auf.
- Nur headless geprüft.
