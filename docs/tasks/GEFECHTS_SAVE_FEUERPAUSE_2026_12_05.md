# Gefechtseinsatz speichern in einer Feuerpause

## Ziel / Problem

Seit `GEFECHTS_SAVE_FORTSETZEN_2026_12_04.md` lässt sich ein Außenposteneinsatz mit Gegnern nur bis zum ersten Feindkontakt speichern. Danach ist Speichern bis zum Einsatzende gesperrt, auch lange nach dem letzten Schuss: Kontaktspeicher („zuletzt gesehen“), Munitionsstand, Überwachungs- und Ausweichsperren bleiben belegt, und nach einem Treffer auf einen Gegner bleibt `_enemy_reposition_ready_at_tick` für immer stehen. Wer einmal geschossen hat, kann den Einsatz nicht mehr sichern.

Produktentscheidung des Nutzers (05.12.2026): **Option c — Speichern nur in Feuerpausen.** Nicht gewählt: (a) exakter Stand samt laufender Schüsse und Nachladen, (b) bewusstes Zurücksetzen des Kampfgedächtnisses beim Laden.

## Gewünschtes Verhalten

1. Nach Feindkontakt ist Speichern wieder möglich, sobald eine **Feuerpause** besteht (Regel unten).
2. Während eines Schusswechsels lehnt Speichern mit `mission_fire_pause_required` ab. Der Spieler liest: „Speichern ist erst in einer Feuerpause möglich: etwa 10 Sekunden ohne Schuss, ohne Nachladen und ohne Gegner in Sicht. Es gilt der zuletzt gespeicherte Stand.“ Der letzte Einsatzstand bleibt bytegleich.
3. Ein in einer Feuerpause gespeicherter Stand stimmt nach dem Fortsetzen: Gegner (Lage, Gesundheit, Zustand, Befehl), Munition (eingelegtes Magazin, Schusszähler, Reservemagazine der Gegner, Waffenwechsel- und Leermerker) und das Kampfgedächtnis, soweit es in der Pause noch besteht (Kontaktspeicher „zuletzt gesehen“, Überwachungsbezug und -sperren, Ausweich- und Deckungssperren, Unterdrückungswerte, letzter Kontakt, Ereignisnummer, Funkbezug). Nichts davon wird beim Laden zurückgesetzt, was der Spieler bemerken würde.
4. Nach einem Treffer auf einen Gegner und einer anschließenden Feuerpause ist Speichern wieder möglich (Folgepunkt `_enemy_reposition_ready_at_tick`).
5. Zustände, die der Block nicht trägt und die auch in einer Pause bestehen bleiben, lehnen weiter mit `mission_enemy_contact_unsupported` ab (ausgeschaltete Gegner, eingereihtes Verbluten, Ausfälle der Crew, Zweitwaffe in der Hand, Patrouillen). Der Satz dazu nennt nicht mehr „nach dem ersten Feindkontakt“, sondern den Gefechtsstand.

## Feuerpausen-Regel

Besitzer: `CombatLoopDriver` (`get_checkpoint_fire_pause_blocker()`), Dauer `CHECKPOINT_FIRE_PAUSE_TICKS = 600` (10 s bei 60 Ticks/s) beim Driver. Gemessen in Simulationsticks (`_current_tick`, gleich `SimulationRoot.tick_counter`), nicht in Wanduhr; die Weltpause hält den Takt an und verlängert die Pause also nicht.

Eine Feuerpause besteht, wenn alle Bedingungen gelten:

| Bedingung | Belegt durch |
|---|---|
| seit mindestens 600 Ticks kein Schuss (Normalschuss, Überwachung, Bodenfeuer auf Luft) | `_last_shot_tick` (neu, gesetzt in `_append_fire_event`) |
| kein Geschoss/Schussereignis offen | `_recent_fire_events`, `_combat_outcome_by_fire_event_id` leer; `SimulationRoot.effects_queue` leer (Lebenszyklus-Wächter) |
| keine laufende Erkennung, kein Gegner in Schussbeziehung | `_detection_progress`, `_attack_contact_ids` leer |
| keine frischen Treffer-/Schussmerker | `_recent_hit_tick_by_shooter_and_group`, `_recent_shot_tick_by_shooter_and_group` leer (Aufräumen nach 400 Ticks) |
| niemand lädt nach, kein Waffenwechsel läuft | `CombatAmmo.has_reload_in_progress(tick)`, `_ammo_switch_ready_tick` ohne Eintrag in der Zukunft |
| keine Unterdrückungsstufe aktiv | `SuppressionTracker.any_active()` |
| keine Weitermeldung unterwegs | `ContactTracker` ohne Relay-Eintrag |
| keine Überwachungssperre läuft | `OverwatchController.has_active_fire_locks(tick)` |
| keine Ausweich-, Deckungs- oder Eigendeckungssperre läuft | aktive Einträge in `_enemy_reposition_ready_at_tick`, `_enemy_limbo_cover_ready_at_tick`, `_friendly_cover_ready_at_tick` |
| keine Alarmierung/Umsehen nach Kontakt | `_facing_alert_until` leer (läuft 600 Ticks nach Schuss oder Beschuss und wird danach geleert) |

Nicht in einer Pause, aber auch nicht vom Block getragen (Ablehnung `mission_enemy_contact_unsupported`): `_bounty_out`, `_was_downed_unit_ids`, `_queued_bleedout_by_unit_id`, `_ammo_slot2_ids`, `_enemy_patrol_contact_locked`/Patrouillen.

## Zustandsbesitz

| Zustand | Besitzer | In dieser Scheibe |
|---|---|---|
| Feuerpausen-Regel, Dauer | `CombatLoopDriver` (`CHECKPOINT_FIRE_PAUSE_TICKS`, `get_checkpoint_fire_pause_blocker`) | neu |
| letzter Schuss | `CombatLoopDriver._last_shot_tick` | neu, im Kampfgedächtnis-Block |
| Kontaktspeicher („zuletzt gesehen“) | `ContactTracker` (`export_checkpoint`/`validate_checkpoint`/`restore_checkpoint`) | gespeichert |
| Überwachungsbezug und -sperren | `OverwatchController` (dto.) | gespeichert |
| Unterdrückungswerte und Schusslückenzähler | `SuppressionTracker` und Driver | gespeichert (nur ohne aktive Stufe) |
| eingelegtes Magazin, Schusszähler | `CombatAmmo` (`export_checkpoint`/…) | gespeichert (nur ohne laufendes Nachladen) |
| Reservemagazine der Gegner (Einsatz-Vorrat) | `SimulationRoot._mission_ammo` (`get_mission_ammo_snapshot`/`restore_mission_ammo`) | gespeichert über den Driver-Block; Kampagnen-Magazine der Crew stehen wie bisher im Versorgungsblock |
| Waffenwechsel- und Leermerker, leere Gegner auf Deckungssuche | Driver (`_ammo_switch_ready_tick`, `_ammo_fully_empty_ids`, `_ammo_empty_enemy_state`) | gespeichert |
| Ausweich- und Deckungssperren der Gegner | Driver (`_enemy_reposition_ready_at_tick`, `_enemy_limbo_cover_ready_at_tick`) | gespeichert (absolute Ticks; der Takt wird mitgespeichert) |
| letzter Kontakt, Ereignisnummer, Funkbezug, Gegner-Entscheidungslog | Driver (`_last_contact`, `_last_contact_pair` als IDs, `_next_fire_event_sequence`, `_funk_last_attacker`, `_enemy_limbo_behavior_decisions`) | gespeichert |
| Kontaktmarke am Akteur, Schadenskontext | Akteur (`test_unit.gd`) | unverändert im Akteursblock |
| Lage, Gesundheit, Zustand, Befehl | Akteur- und Bodenblock | unverändert |
| Sicherheits-/Taktiklagen, Kopfgeld „gesehen“ (`_bounty_seen_fit`, `_known_enemy_gate_groups`) | Projektion im Driver | nicht gespeichert; jeden Entscheidungsschritt aus Lage und Taktik neu gebildet |
| Drehen/Umsehen (`_facing_*`) | Driver | nicht gespeichert; in der Pause abgelaufen (Bedingung), wird wie bisher beim Fortsetzen geleert |
| Taktschritt-Merker (`_attack_warmed_ids`, `_suppression_slot_memo`) | Driver | unverändert: nicht gespeichert, nicht sperrend |

UI hält keine Wahrheit: Das Spielmenü zeigt nur den Grund über `campaign_save_projection.gd`.

Der Block `mission_combat_memory.v1` (`scripts/mission/mission_combat_memory_checkpoint.gd`) besitzt keinen Zustand. Er holt die Teile beim Driver (`export_checkpoint_combat_memory`), bindet sie an den Takt des Lebenszyklus-Blocks und reicht sie beim Fortsetzen in Prepare/Validate/Publish an den Driver zurück (`prepare_checkpoint_combat_memory`, `publish_checkpoint_combat_memory`). Veröffentlicht wird nach dem Lebenszyklus-Block, der vorher das Aufbau-Gedächtnis der frischen Szene verwirft.

## Umfang

- Driver: Feuerpausen-Regel, `_last_shot_tick`, Export/Prüfung/Veröffentlichung des Kampfgedächtnisses; lesende und schreibende Checkpoint-Methoden in `ContactTracker`, `OverwatchController`, `SuppressionTracker`, `CombatAmmo`.
- `mission_enemy_precontact_checkpoint.gd`: fragt die Feuerpausen-Regel statt des Anfangszustands.
- Capture: neuer Pflichtblock `combat_memory` in Einsatzständen mit Gegnern; gegnerfreie Stände bleiben im Format unverändert.
- Fortsetzen: Weltvorprüfung kennt den Block; Szenenvorprüfung verlangt ihn bei Gegnern, prüft Takt und Inhalt, veröffentlicht nach dem Lebenszyklus-Block. Ein Einsatzstand mit Gegnern ohne diesen Block wird mit `mission_combat_memory_missing` abgelehnt (keine Migration).
- Neuer Ablehnungsgrund `mission_fire_pause_required` mit eigenem Satz; Satz zu `mission_enemy_contact_unsupported` angepasst.

## Nicht-Ziele

- Kein Speichern mitten im Schusswechsel (Option a), kein Zurücksetzen beim Laden (Option b).
- Keine ausgeschalteten Gegner, kein Kopfgeld über den Neustart, keine Patrouillen, keine Zweitwaffe in der Hand, keine verzögerten oder mehrfachen Wellen, keine laufende Gegnerbewegung (alles weiter gesperrt; Reihenfolge in `GEFECHTS_SAVE_FORTSETZEN_2026_12_04.md`).
- Keine Migration alter Spielstände.

## Stufen

1. Verhalten, Regel und Stufen dokumentiert; roter Verifier `gefechts_save_feuerpause_verifier` (echter Spielweg).
2. Feuerpausen-Regel beim Driver, Grund `mission_fire_pause_required` mit Satz, Ausweichsperre nur noch solange aktiv.
3. Kampfgedächtnis-Block mit Export, Prepare/Validate/Publish und Taktbindung; Speichern nach Kontakt und Pause, Fortsetzen mit gleichem Stand.

## Relevante Verträge und Dokumente

`docs/tasks/GEFECHTS_SAVE_FORTSETZEN_2026_12_04.md`, `docs/dev/campaign_introduction_contract.md` (Checkpoint), `docs/dev/campaign_save_feedback_contract.md`, `docs/dev/world_pause_contract.md`, `docs/dev/combat_loop_authority_contract.md`, `docs/dev/contact_report_contract.md`.

## Akzeptanzkriterien

1. Echter Außenposteneinsatz (`outpost_recovery`), Feuerfreigabe, Vormarsch auf die Wache bis zum ersten Schuss: Speichern lehnt mit `mission_fire_pause_required` ab, der Satz nennt die Feuerpause, die Datei bleibt bytegleich.
2. Nach einem Treffer auf die Wache, Feuer halten und Rückzug: Speichern gelingt, sobald die Feuerpause besteht; die Datei enthält `combat_memory` mit dem Takt des Lebenszyklus-Blocks.
3. Fortsetzen aus der Datei in frischer Szene: Akteure inkl. Gegner (Lage < 0,1, Gesundheit, Zustand, Befehl), Munition je Einheit (Magazin, Reserve, Schusszähler), Kontaktspeicher, Ereignisnummer, letzter Schuss und Ausweichsperre wie gespeichert.
4. Der fortgesetzte Einsatz speichert erneut.
5. Gegnerfreie Einsätze und Vor-Kontakt-Stand unverändert; Nachbar-Verifier wie vorher.

## Betroffene Dateien

- `scripts/tests/mission_combat_loop_driver.gd`
- `scripts/tactical/contact_tracker.gd`, `scripts/tactical/overwatch_controller.gd`, `scripts/tactical/suppression_tracker.gd`, `scripts/combat/combat_ammo.gd`
- `scripts/mission/mission_combat_memory_checkpoint.gd` (neu)
- `scripts/mission/mission_enemy_precontact_checkpoint.gd`, `scripts/mission/campaign_active_mission_capture.gd`, `scripts/mission/campaign_active_restore_preflight.gd`, `scripts/mission/campaign_active_scene_preflight.gd`
- `scripts/meta/campaign_save_projection.gd`
- `scripts/tests/gefechts_save_feuerpause_verifier.gd` (neu), `scripts/tests/gefechts_save_fortsetzen_verifier.gd`, `scripts/tests/campaign_save_blocked_text_verifier.gd`
- `docs/dev/campaign_introduction_contract.md`

## Lokale Prüfung

Nur mit Wegwerfprofil (`APPDATA` unter `%TEMP%\sb_*`, `SB_REVIEW2_USER_DIR`, Guard `review2_isolated_user_guard.gd`):

`godot --headless --path . -s res://scripts/tests/gefechts_save_feuerpause_verifier.gd`

Nachbarn: `gefechts_save_fortsetzen_verifier`, `stable_mission_lifecycle_checkpoint_verifier`, `campaign_save_blocked_text_verifier`, `task_111_verifier`, `sp1_kampagne_ersetzen_menueweg_verifier`, `campaign_casualty_roster_verifier`, `playtest_wrackfeld_befehl_verifier`.

## Risiken / offene Punkte

- Die Feldinventur des Drivers ist von Hand: Ein neues Kampffeld muss in Feuerpausen-Regel oder Block eingeordnet werden. Die Tabelle oben ist der Stand vom 05.12.
- Die Feuerpause verlangt, dass kein Gegner gesehen wird. Wer mit „Feuer halten“ in Sichtweite steht, kann nicht speichern; das ist bewusst eng.
- Ausfälle der Crew (`_was_downed_unit_ids`) und ausgeschaltete Gegner sperren weiter.
- Nachweis unten.

## Nachweis

(folgt)
