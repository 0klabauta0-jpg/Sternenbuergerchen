# Gefechtseinsatz speichern und fortsetzen: Gegner vor dem ersten Feindkontakt

## Ziel / Problem

Eine laufende Kampagne soll über Beenden und Neustart fortsetzbar sein, auch in einem Einsatz mit Gegnern. Heute verweigert das Spiel jeden Einsatzstand, sobald ein Gegner im Register steht: `campaign_active_mission_capture.gd` meldet `mission_enemy_unsupported`, der Lebenszyklus-Block (`stable_mission_lifecycle_checkpoint.gd`) lehnt jeden fremden Akteur (`mission_combat_unsupported`) und jede gefüllte Sicherheits- oder Taktiklage der Gegner (`mission_lifecycle_unsupported`) ab. Wer am Außenposten landet, kann bis zur Heimkehr nicht speichern.

Erster belastbarer Abschluss des Gesamtthemas: ein echter Außenpostenkampf, den man speichert, neu startet, weiterspielt und erneut speichert. Diese Scheibe liefert den ersten Teil davon: **Außenposten nach der Landung und vor dem ersten Feindkontakt** speichern, aus der Datei fortsetzen, erneut speichern. Nach dem ersten Kontakt bleibt das Speichern mit eigenem Grund gesperrt.

## Sinnhaftigkeit / Ursache

Die Restore-Bausteine sind bereits teamneutral: Der Akteursblock (`mission_actor_checkpoint_batch.gd`, `test_unit.gd: export_mission_actor_checkpoint`) sichert jeden registrierten Akteur mit Lage, Vital-, Laufzeit-, Befehls-, Kontakt- und Schadensstand; der Bodenblock (`hex_checkpoint_transaction.gd`) stellt alle Bodenakteure wieder her. Gegner fehlen nur, weil die Sperren sie pauschal ablehnen und das Fortsetzen nur die Crew zählt.

Vor dem ersten Feindkontakt ist das Kampfgedächtnis des `CombatLoopDriver` (Erkennung, Kontakt, Schussbelege, Munitionsverbrauch, Unterdrückung, Ausfälle) noch im Anfangszustand, in dem auch eine frische Szene beginnt. Die Gegner selbst baut die frische Szene aus dem Szenario auf, wenn ihre einzige Welle ohne Verzögerung schon beim Aufbau startet. Ihr Zustand kommt dann aus Akteur- und Bodenblock. Damit passt der gespeicherte Stand nach dem Laden zusammen, ohne neue Zustandsblöcke für Kampf, Munition oder Wellen.

## Zustandsbesitz

| Zustand | Owner (Export und Wiederherstellung) | In dieser Scheibe |
|---|---|---|
| Gegneridentität, Team | `EnemyWaveController._enemy_units` + `UnitRegistry` (Index); Szenario baut sie neu auf | Gegnerblock `mission_enemy_precontact.v1` nennt nur IDs und Team; Prüfung gegen die frische Szene |
| Lage, Gesundheit, Vitalstand, Befehl, Kontaktmarke der Gegner | Akteur (`test_unit.gd`) über `mission_actor_checkpoint_batch.gd` | unverändert, jetzt auch für Gegner |
| Hexbelegung, Bewegung | `SimulationRoot` über `hex_checkpoint_transaction.gd` | unverändert (laufende Bewegung bleibt `mission_movement_pending`) |
| Takt, RNG, Missionszeit, Befehlstokens, Ausfallmerker | `stable_mission_lifecycle_checkpoint.gd` (Root + Driver) | unverändert |
| Sicherheits-/Taktiklage der Gegnergruppen | Projektion im `CombatLoopDriver`, jeden Takt aus Lage, Taktik, Gelände neu gebildet | nicht gespeichert, nur nicht mehr sperrend, wenn die Gegnerprüfung besteht |
| Erkennung, Kontakt, Schussbelege, Munition, Unterdrückung, Wiederholsperren | `CombatLoopDriver`, `CombatAmmo` | nicht gespeichert; müssen leer sein, sonst `mission_enemy_contact_unsupported` |
| Wellenuhr | `EnemyWaveController` | nicht gespeichert; nur eine sofort startende Welle ist zugelassen, sonst `mission_enemy_unsupported` |

Neuer Prüfbaustein: `scripts/mission/mission_enemy_precontact_checkpoint.gd`. Er besitzt keinen Zustand und liest nur. Er wird von Capture, Lebenszyklus-Block und Szenenvorprüfung gemeinsam benutzt. UI hält weiterhin keine Wahrheit. Der Ablehnungstext läuft über `campaign_save_projection.gd`.

## Umfang

- Capture: szenariogebundene Gegner zulassen, wenn die Vor-Kontakt-Prüfung besteht; optionaler Block `enemies` im Einsatzstand (nur wenn Gegner da sind; gegnerfreie Stände bleiben bytegleich im Format).
- Lebenszyklus-Block: dieselbe Prüfung statt der pauschalen Ablehnung fremder Akteure; Gegnerlagen als Projektion zulassen.
- Fortsetzen: Weltvorprüfung kennt den optionalen Block; Szenenvorprüfung gleicht ihn mit der frischen Szene ab und zählt die Gegner zu den wiederhergestellten Akteuren.
- Neuer Ablehnungsgrund `mission_enemy_contact_unsupported` mit eigenem Satz.

## Nicht-Ziele

- Kein Speichern nach dem ersten Kontakt, kein Kampf-, Munitions-, Erkennungs- oder Wellenuhrblock.
- Keine verzögerten oder mehrfachen Wellen, keine Patrouillen mit Kontaktgedächtnis über den Neustart.
- Keine Mehrschiff-, Mehrort-, Luft- oder Mehrspielerstände. V4-Solo-Pfad wird nicht gesondert freigegeben (er nutzt denselben Capture, ist aber nicht geprüft).
- Keine Migration alter Spielstände (Projektentscheidung: alte Stände verfallen).

## Relevante Verträge und Dokumente

`docs/dev/campaign_introduction_contract.md` (Abschnitt Checkpoint), `docs/dev/campaign_save_feedback_contract.md`, `docs/dev/world_pause_contract.md`, `docs/tasks/BLANKENSTEIN_GEFECHTS_SAVE_FOLGEAUFTRAG_2026_12_03.md`, `docs/tasks/SIMULATION_TICK_NOTIFICATION_CHECKPOINT_2026_12_03.md`, `docs/tasks/REVIEW_R14_ECHTES_GEFECHT_2026_12_03.md`, `docs/tasks/GM01_ERSTER_FEUERKONTAKT_WINDOWS_2026_12_04.md`, `docs/tasks/GM01_NEHMEN_WINDOWS_2026_12_04.md`.

## Akzeptanzkriterien

1. Neue Kampagne, echter Flug und Landung am Handelsaußenposten (`outpost_recovery`, Wache `outpost_recovery_guard_01`): Speichern über das Spielmenü gelingt vor dem ersten Kontakt; die Datei enthält Akteur- und Gegnerblock des Gegners.
2. Ablauf und Einsatzszene werden verworfen, Fortsetzen baut den Einsatz aus der geschriebenen Datei auf: dieselben Akteure inklusive Gegner, Lage (< 0,1), Gesundheit, Vitalstand, Team und Befehl gleich, Auftrag aktiv.
3. Der fortgesetzte Einsatz speichert erneut (neue Datei).
4. Echter Vormarsch bis zum Feindkontakt; danach lehnt Speichern mit `mission_enemy_contact_unsupported` ab, der letzte Einsatzstand bleibt bytegleich, der Satz nennt den geltenden letzten Stand.
5. Gegnerfreie Einsätze und bestehende Prüfungen unverändert (Nachbar-Verifier).

## Betroffene Dateien

- `scripts/mission/mission_enemy_precontact_checkpoint.gd` (neu)
- `scripts/mission/campaign_active_mission_capture.gd`
- `scripts/mission/stable_mission_lifecycle_checkpoint.gd`
- `scripts/mission/campaign_active_restore_preflight.gd`
- `scripts/mission/campaign_active_scene_preflight.gd`
- `scripts/meta/campaign_save_projection.gd`
- `scripts/tests/gefechts_save_fortsetzen_verifier.gd` (neu)
- `scripts/tests/campaign_save_blocked_text_verifier.gd`
- `docs/dev/campaign_introduction_contract.md`

## Lokale Prüfung

Nur mit Wegwerfprofil (`APPDATA` unter `%TEMP%\sb_*`, `SB_REVIEW2_USER_DIR`, Guard `review2_isolated_user_guard.gd`):

`godot --headless --path . -s res://scripts/tests/gefechts_save_fortsetzen_verifier.gd`

Nachbarn: `stable_mission_lifecycle_checkpoint_verifier`, `review_enemy_save_hint_classification_verifier`, `mission_actor_checkpoint_batch_verifier`, `simulation_tick_checkpoint_boundary_verifier`, `review_kestrel_dynamic_mask_verifier`, `campaign_active_mission_continue_verifier`.

Ergebnisse stehen unten im Abschnitt Nachweis.

## Risiken / offene Punkte

- Die Liste der Kampfgedächtnisfelder ist eine Inventur des heutigen Drivers. Ein neues Feld, das Kontakt speichert, muss dort ergänzt werden, sonst würde es beim Fortsetzen leer beginnen.
- Der Verifier fährt Speichern und Fortsetzen im selben Prozess mit frischer Ablauf- und Einsatzszene aus der Datei, nicht in einem neuen Prozess.
- Testaufbau: Der Vorgängerauftrag wird über die echten Kampagnenbefehle ohne Flug abgeschlossen; die Landestelle wird im Ring 1800 bis 2600 um die Wache über die echte Landeprüfung (`_validate_campaign_field_lz`) gesucht (der Marker `spawn_alpha` liegt auf einem abgetrennten Geländeteil; vermutlich derselbe Grund lässt `campaign_active_mission_continue_verifier` auf der Satellitenkarte schon vorher rot werden).
- Vorlagen-Gegner: Die Einsatzszene hat zwei Gegner-Vorlagen, das Szenario nutzt eine. Die zweite (`enemy_echo`) steht in `EnemyWaveController._enemy_units`, wird bei `wave_count 1`/`units_per_wave 1` aber nie aktiviert und bleibt unregistriert. Die Prüfung lässt solche Einträge jenseits der einzigen Welle nur zu, wenn sie nicht registriert sind; die frische Szene baut sie identisch auf.
- `_suppression_slot_count_by_unit_id` zählt jede fällige Schussgelegenheit ab Einsatzbeginn, auch ohne Kontakt. Er wirkt nur bei aktiver Unterdrückung und wird wie bei jedem Zwischenstand beim Fortsetzen geleert. Die Prüfung verlangt deshalb keine aktive Unterdrückung statt eines leeren Zählers.
- **Befund außerhalb dieser Scheibe:** Nach der Landung schickt die automatische 360-Sicherung (`mission_tactical_sandbox_controller.gd: _issue_fireteam_post_drop_360_security_positions`) den Piloten auf Feld (77, 29), das im Bodenstand als belegt gilt (Schiffsmaske oder Aufnahmefeld, nicht weiter eingegrenzt). Der Befehl bleibt in `waiting_reservation`/`target_occupied` stehen; Speichern wartet dann dauerhaft mit `mission_movement_pending`, bis der Spieler selbst einen Befehl gibt. Der Verifier protokolliert das (`GEFECHTS_SAVE_LANDING_SAVE`) und gibt danach wie ein Spieler einen kurzen Bewegungsbefehl.

## Danach noch offen (Reihenfolge)

0. **360-Sicherung nach der Landung** (klein, eigener Task): Sicherungsziel darf kein belegtes Feld sein (Schiffsmaske/Aufnahmefeld wie unbegehbare Felder behandeln oder auf Halten zurückfallen), sonst ist der Einsatz bis zum ersten Spielerbefehl nicht speicherbar.
1. **Kampfgedächtnis-Block** (groß): Erkennung, Kontakt, Wiederholsperren und Unterdrückung des Drivers als versionierter Block mit Export, Prepare/Validate/Publish und Tick-Bindung. Voraussetzung: Entscheidung, was mit einem laufenden Feuergefecht beim Laden geschieht (siehe unten).
2. **Munitionsblock** (mittel): `CombatAmmo` (`_entries`, `_shots`) mit Akteur-/Waffenbindung und seitenwirkungsfreiem Lesezugang (Codex-Vorarbeit `codex/mission-ammo-epoch-20261203` ist ausdrücklich nicht integrationsreif; `status()` legt Vorräte an).
3. **Wellenuhr** (klein bis mittel): verzögerte und mehrfache Wellen; Codex-Vorarbeit `codex/active-feind-save-20261203` (`observe_wave_clock_for_checkpoint`) als lesender Anfang.
4. **Gegnerbewegung beim Speichern** (mittel): laufende Bewegungsabsichten statt `mission_movement_pending`.
5. **Ausgeschaltete Gegner** (klein): tote oder ausgefallene Gegner nach dem Kampf, Kopfgeld (`_bounty_seen_fit`/`_bounty_out`) und Gate-Gruppen.
6. **Neuer Prozess** (klein): derselbe Verifier mit Prozessgrenze zwischen Speichern und Fortsetzen.
7. **V4-Solo** (klein): gleicher Ablauf im V4-Slot.

## Offene Produktentscheidung

Was passiert beim Laden mitten im Feuergefecht? Optionen: (a) exakter Stand inklusive laufender Schüsse und Nachladen, (b) Kampfgedächtnis wird beim Laden bewusst zurückgesetzt (Erkennung beginnt neu, Magazine wie gespeichert), (c) Speichern nur in Feuerpausen (z. B. 10 s ohne Schuss). Empfehlung: (c) zuerst, weil es ohne Tick-genaue Schussbelege auskommt und für Spieler verständlich ist; (a) erst mit vollständigem Kampfblock.

## Nachweis

Alle Läufe headless mit Wegwerfprofil, 04.12.2026, Godot 4.6.2.

| Verifier | vorher (Code unverändert) | nachher |
|---|---|---|
| `gefechts_save_fortsetzen_verifier` (neu) | 39 passed, 1 failed: `Einsatz mit Gegner vor dem Feindkontakt wird gespeichert (mission_enemy_unsupported)` | 63 passed, 0 failed, Exit 0 (zwei Läufe) |
| `stable_mission_lifecycle_checkpoint_verifier` | 33/0 | 33/0 |
| `review_enemy_save_hint_classification_verifier` | 16/0 | 16/0 |
| `mission_actor_checkpoint_batch_verifier` | 21/0 | 21/0 |
| `simulation_tick_checkpoint_boundary_verifier` | 9/0 | 9/0 |
| `review_kestrel_dynamic_mask_verifier` | 11/0 | 11/0 |
| `campaign_save_blocked_text_verifier` | 55/0 | 59/0 (neuer Grund) |
| `mission_ground_actor_transaction_verifier` | 10/0 | 10/0 |
| `campaign_guard_vital_gate_verifier` | failures=0 | failures=0 |
| `windbruch_garrison_verifier` | 69/0 | 69/0 |
| `air_shootdown_verifier` | 209/0 | 209/0 |
| `campaign_save_first_part_verifier` | 245/3 (vorbestehend) | 245/3, dieselben drei |
| `campaign_active_mission_continue_verifier` | 30/1 (vorbestehend, Landefeld) | 30/1, derselbe Fehler |

Im grünen Lauf: erstes Speichern nach dem Bewegungsbefehl `ok`, Fortsetzen aus der Datei mit denselben drei Akteuren (Wache, Truppführer, Pilot), zweites Speichern `ok` mit neuer Datei, nach dem Vormarsch Erkennung (`_detection_progress` 1, noch kein Schuss) und Ablehnung `mission_enemy_contact_unsupported` bei bytegleicher Datei.
