# Gefechtseinsatz speichern in einer Feuerpause

## Ziel / Problem

Seit `GEFECHTS_SAVE_FORTSETZEN_2026_12_04.md` lässt sich ein Außenposteneinsatz mit Gegnern nur bis zum ersten Feindkontakt speichern. Danach ist Speichern bis zum Einsatzende gesperrt, auch lange nach dem letzten Schuss: Kontaktspeicher („zuletzt gesehen“), Munitionsstand, Überwachungs- und Ausweichsperren bleiben belegt, und nach einem Treffer auf einen Gegner bleibt `_enemy_reposition_ready_at_tick` für immer stehen. Wer einmal geschossen hat, kann den Einsatz nicht mehr sichern.

Produktentscheidung des Nutzers (05.12.2026): **Option c — Speichern nur in Feuerpausen.** Nicht gewählt: (a) exakter Stand samt laufender Schüsse und Nachladen, (b) bewusstes Zurücksetzen des Kampfgedächtnisses beim Laden.

## Gewünschtes Verhalten

1. Nach Feindkontakt ist Speichern wieder möglich, sobald eine **Feuerpause** besteht (Regel unten).
2. Während eines Schusswechsels und solange Sichtkontakt zu einem kampffähigen Gegner besteht (in beide Richtungen), lehnt Speichern mit `mission_fire_pause_required` ab. Der Spieler liest: „Im Einsatz erst in einer Feuerpause speicherbar: etwa 10 Sekunden ohne Schuss und ohne Sichtkontakt zu Gegnern. Es gilt der zuletzt gespeicherte Stand.“ Der letzte Einsatzstand bleibt bytegleich.
3. Ein in einer Feuerpause gespeicherter Stand stimmt nach dem Fortsetzen: Gegner (Lage, Gesundheit, Zustand, Befehl), Munition (eingelegtes Magazin, Schusszähler, Reservemagazine der Gegner, Waffenwechsel- und Leermerker) und das Kampfgedächtnis, soweit es in der Pause noch besteht (Kontaktspeicher „zuletzt gesehen“, Überwachungsbezug und -sperren, Ausweich- und Deckungssperren, Unterdrückungswerte, letzter Kontakt, Ereignisnummer, Funkbezug). Nichts davon wird beim Laden zurückgesetzt, was der Spieler bemerken würde.
4. Nach einem Treffer auf einen Gegner und einer anschließenden Feuerpause ist Speichern wieder möglich (Folgepunkt `_enemy_reposition_ready_at_tick`).
5. Ein Schusswechsel endet meist mit ausgeschalteten Gegnern oder Liegenden der Crew. Auch dann ist Speichern in der Pause möglich (Nachtrag 05.12. nach Rückfrage): Ausgeschaltete Gegner, Kopfgeld, Abschussmeldungen, Liegende und Verblutete, Zweitwaffe in der Hand stehen im Stand und kommen beim Fortsetzen unverändert zurück (kein zweites Kopfgeld, keine zweite Abschussmeldung, kein wiederauferstandener Gegner, keine Verblutete im Respawn).
6. Ein eingereihtes Verbluten (wirkt im nächsten Takt) lehnt mit `mission_bleedout_pending` ab: „Im Einsatz verblutet gerade eine Person; Speichern ist gleich danach wieder möglich. …“
7. Unter `mission_enemy_contact_unsupported` bleibt nur, was die Liste „Weiter gesperrt“ unten nennt.

## Feuerpausen-Regel

Besitzer: `CombatLoopDriver` (`get_checkpoint_fire_pause_blocker()`), Dauer `CHECKPOINT_FIRE_PAUSE_TICKS = 600` (10 s bei 60 Ticks/s) beim Driver. Gemessen in Simulationsticks (`_current_tick`, gleich `SimulationRoot.tick_counter`), nicht in Wanduhr; die Weltpause hält den Takt an und verlängert die Pause also nicht.

Eine Feuerpause besteht, wenn alle Bedingungen gelten:

| Bedingung | Belegt durch |
|---|---|
| seit mindestens 600 Ticks kein Schuss und kein Treffer (Normalschuss, Überwachung, Bodenfeuer auf Luft, Luftschlag) | `_last_shot_tick` (neu, gesetzt in `_append_fire_event`, `_ammo_note_shot` und bei jedem Schaden in `_on_unit_damage_applied`) |
| kein eingereihtes Verbluten (eigener Grund `mission_bleedout_pending`) | `_queued_bleedout_by_unit_id` leer |
| kein Geschoss/Schussereignis offen | `_recent_fire_events`, `_combat_outcome_by_fire_event_id` leer; `SimulationRoot.effects_queue` leer (Lebenszyklus-Wächter) |
| kein Sichtkontakt zu Gegnern (in beide Richtungen), kein Gegner in Schussbeziehung | kein Erkennungspaar in `_detection_progress` mit zwei kampffähigen Seiten (`_checkpoint_live_detection_key`); `_attack_contact_ids` leer |
| keine frischen Treffer-/Schussmerker | `_recent_hit_tick_by_shooter_and_group`, `_recent_shot_tick_by_shooter_and_group` leer (Aufräumen nach 400 Ticks) |
| niemand lädt nach, kein Waffenwechsel läuft | `CombatAmmo.has_reload_in_progress(tick)`, `_ammo_switch_ready_tick` ohne Eintrag in der Zukunft |
| keine Unterdrückungsstufe aktiv | `SuppressionTracker.any_active()` |
| keine Weitermeldung unterwegs | `ContactTracker` ohne Relay-Eintrag |
| keine Überwachungssperre läuft | `OverwatchController.has_active_fire_locks(tick)` |
| keine Ausweich-, Deckungs- oder Eigendeckungssperre läuft | aktive Einträge in `_enemy_reposition_ready_at_tick`, `_enemy_limbo_cover_ready_at_tick`, `_friendly_cover_ready_at_tick` |
| keine Alarmierung/Umsehen nach Kontakt | `_facing_alert_until` leer (läuft 600 Ticks nach Schuss oder Beschuss und wird danach geleert) |

Sichtkontakt ohne Schuss: Ein Erkennungspaar bleibt stehen, solange die Sichtlinie besteht (`_advance_detection_timers` löscht nur bei verlorener Sicht oder fehlender Einheit). Wer einen kampffähigen Gegner sieht oder von ihm gesehen wird, kann also nie speichern, auch ohne Schuss; das deckt sich mit dem Satz „ohne Sichtkontakt zu Gegnern“. Paare mit einer liegenden oder verbluteten Seite verschwinden im nächsten Takt, weil `_has_valid_los` für nicht kampffähige Einheiten falsch ist; `outcome.detection` ist in einer Pause also praktisch immer leer. Das Feld bleibt im Block, weil die Pausenregel solche Paare nicht ausschließt (`_checkpoint_live_detection_key` zählt nur Paare mit zwei kampffähigen Seiten) und ein im Speicherbild noch stehendes Paar sonst verloren ginge.

Weiter gesperrt mit `mission_enemy_contact_unsupported`:

- Gegnerstreife mit gesetzter Kontaktsperre (`_enemy_patrol_contact_locked` mit `true`): Streifen sind insgesamt noch nicht speicherbar, der Lebenszyklus-Block sperrt jede Streife über `_enemy_patrol_paths_by_unit_id` (Wegpunkt und Gesundheitsgrundlinie haben keinen Stand); die Kontaktsperre gehört in denselben späteren Schritt.

Sonst nichts: Ausfälle der Crew (`_was_downed_unit_ids`) und die Uhren der Liegenden trägt schon der Lebenszyklus-Block (`casualty_flags`), ausgeschaltete Gegner, Kopfgeld, Abschussmeldungen und Zweitwaffe der Kampfgedächtnis-Block.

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
| ausgeschaltete Gegner fürs Kopfgeld, schon abgerechnet, „kampffähig gesehen“, bekannte Zielgruppen (`_bounty_out`, `_bounty_settled`, `_bounty_seen_fit`, `_known_enemy_gate_groups`) | Driver | gespeichert (`outcome`); nach einem Abschuss fällt der Gegner aus der Taktiklage und lässt sich nicht mehr neu bilden |
| schon gemeldete Abschüsse (`_funk_enemy_kill_reported`) | Driver | gespeichert; vor dem Abschluss des Akteur-Aufbaus gesetzt, der die Lebenszustände erneut meldet |
| Zweitwaffe in der Hand (`_ammo_slot2_ids`) | Driver; der Platz am Akteur folgt (`set_combat_weapon_slot(2)` beim Veröffentlichen) | gespeichert |
| wirkungslose Erkennung (Paar mit liegender Seite; verschwindet im nächsten Takt, praktisch leer) | Driver (`_detection_progress`) | gespeichert |
| amtierende Truppführung bei liegender Führung (`_fireteam_acting_leads`) | Driver | gespeichert (`outcome.acting_leads`); sonst meldete der Funk nach dem Fortsetzen erneut „ACTING LEAD“ |
| wer im Einsatz am Boden lag, Uhren der Liegenden | Driver (`export_casualty_state`) | unverändert im Lebenszyklus-Block |
| Sicherheits-/Taktiklagen | Projektion im Driver | nicht gespeichert; jeden Entscheidungsschritt aus Lage und Taktik neu gebildet |
| Drehen/Umsehen (`_facing_*`) | Driver | nicht gespeichert; in der Pause abgelaufen (Bedingung), wird wie bisher beim Fortsetzen geleert |
| Taktschritt-Merker (`_attack_warmed_ids`, `_suppression_slot_memo`) | Driver | unverändert: nicht gespeichert, nicht sperrend |

### Nicht im Block (bewusst)

- Drehen/Umsehen (`_facing_*`): in der Pause abgelaufen (`_facing_alert_until` ist Bedingung), beim Fortsetzen wie bisher geleert.
- Abklingzeit der Sanitäter (`_medic_support_cooldown`): steht schon im Lebenszyklus-Block (`combat_cooldowns`).
- Flankenverwundbarkeit: standardmäßig aus; ohne Schalter kein Zustand.
- `_attack_warmed_ids`: Taktschritt-Merker (bestehende Entscheidung aus `GEFECHTS_SAVE_FORTSETZEN_2026_12_04`); nach dem Fortsetzen läuft der erste Anlauf einer Einheit neu.
- Sicherheits- und Taktiklagen der Gegnergruppen: Projektionen.
- `_medic_support_move_ready_tick`: Sperre von 4 Ticks nach einem Sanitäter-Laufbefehl; läuft lange vor dem Ende der Feuerpause ab, nach dem Fortsetzen darf der Sanitäter sofort wieder laufen (nicht bemerkbar).
- Luftschlag-Treffer (`_commit_air_ground_impact` → `_apply_damage_effect`) erzeugen kein Schussereignis. Seit diesem Schritt setzt jeder Schaden `_last_shot_tick` (`_on_unit_damage_applied`), die Pause beginnt also auch nach einem Luftschlag erst 10 s später. Vorher war Speichern direkt nach einem Luftschlag möglich, sofern sonst keine Bedingung griff; das Ergebnis wäre korrekt gespeichert worden (Schaden steht am Akteur), aber es war keine Feuerpause im Sinn der Regel.

### Nebenbefunde, im selben Schritt behoben

- Driver-Befehle an Gegner (Ausweichen nach Treffer) tragen kein Token und kein Team. `stable_mission_lifecycle_checkpoint._command_is_stable` nimmt für sie die Kennung der Bewegungslaufzeit; `test_unit.prepare_mission_actor_restore` nimmt einen Befehl ohne Team an (ein genanntes Team muss das eigene sein). Sonst blieb ein angekommener Gegner für immer „in Bewegung“.
- Liegende behalten ihren letzten Befehl (der Trupp gibt ihnen „Halten“, ein Gegner behält sein Ausweichziel). Er ist wirkungslos (Bewegungslaufzeit stoppt mit `unit_not_fit`, Genesung löscht ihn); der Akteurblock nimmt ihn jetzt mit dem Lebenszustand an, `_command_is_stable` gilt für Liegende ohne Bewegung als stabil.
- Wiederholte Funksprüche beim Fortsetzen: `finalize_mission_vital_restore` meldet den Lebenszustand erneut, damit Driver und Anzeigen ihn übernehmen. Der Akteur trägt dabei kurz die Marke `checkpoint_vital_replay`; `_on_unit_vital_status_changed` übergeht diese Meldung (kein „liegt“, kein „Kamerad gefallen“, keine Ereigniszeile). Die amtierende Truppführung steht im Block (`outcome.acting_leads`), damit „ACTING LEAD“ nicht neu ausgerufen wird.
- Vertragsänderung Akteurblock: Vorher lehnte `prepare_mission_actor_restore` einen Befehl an einer liegenden Einheit ab („downed actor cannot restore a live command“). Jetzt nimmt er ihn an; Genesung (`apply_heal`) und Respawn (`begin_respawn`) löschen ihn, bevor die Einheit handelt. Ein Befehl ohne Team wird angenommen, ein fremdes Team oder eine fremde `unit_id` weiter abgelehnt. `mission_actor_checkpoint_verifier` prüft das. Kein Vertrag unter `docs/dev/` nannte die alte Regel.
- `meta_layer_flow._restore_active_campaign` setzt die Ausfallregeln der Kampagne jetzt vor dem Veröffentlichen, nicht danach. Sonst schickte der Driver beim erneuten Melden der Lebenszustände eine verblutete Person der Crew in den Respawn.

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
- Keine Patrouillen, keine verzögerten oder mehrfachen Wellen, keine laufende Gegnerbewegung (alles weiter gesperrt; Reihenfolge in `GEFECHTS_SAVE_FORTSETZEN_2026_12_04.md`).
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
4a. Gegner in Sicht ohne Schuss: keine Feuerpause, Spielmenü lehnt mit `mission_fire_pause_required` ab.
4b. Wache im echten Gefecht ausgeschaltet, Rückzug, Speichern in der Pause gelingt. Nach dem Fortsetzen: Wache weiter ausgeschaltet, Kopfgeldzahl 1, Abschuss gemeldet, Liegende/Verblutete der Crew im selben Zustand; zwei Sekunden später unverändert; erneut speicherbar.
5. Gegnerfreie Einsätze und Vor-Kontakt-Stand unverändert; Nachbar-Verifier wie vorher.

## Betroffene Dateien

- `scripts/tests/mission_combat_loop_driver.gd`
- `scripts/tactical/contact_tracker.gd`, `scripts/tactical/overwatch_controller.gd`, `scripts/tactical/suppression_tracker.gd`, `scripts/combat/combat_ammo.gd`
- `scripts/mission/mission_combat_memory_checkpoint.gd` (neu)
- `scripts/mission/mission_enemy_precontact_checkpoint.gd`, `scripts/mission/campaign_active_mission_capture.gd`, `scripts/mission/campaign_active_restore_preflight.gd`, `scripts/mission/campaign_active_scene_preflight.gd`
- `scripts/meta/campaign_save_projection.gd`, `scripts/meta/meta_layer_flow.gd` (Reihenfolge Ausfallregeln beim Fortsetzen)
- `scripts/mission/stable_mission_lifecycle_checkpoint.gd` (Stabilität von Gegnerbefehlen und Liegenden), `scripts/npc/test_unit.gd` (Akteurblock: Befehl Liegender, Befehl ohne Team)
- `scripts/tests/gefechts_save_feuerpause_verifier.gd` (neu), `scripts/tests/gefechts_save_fortsetzen_verifier.gd`, `scripts/tests/campaign_save_blocked_text_verifier.gd`
- `docs/dev/campaign_introduction_contract.md`
- `docs/tasks/GEFECHTS_SAVE_FORTSETZEN_2026_12_04.md` (Vorgänger; Reihenfolge der weiter gesperrten Teile)
- `scripts/tests/mission_actor_checkpoint_verifier.gd` (Vertragsänderung: Befehl Liegender)

## Lokale Prüfung

Nur mit Wegwerfprofil (`APPDATA` unter `%TEMP%\sb_*`, `SB_REVIEW2_USER_DIR`, Guard `review2_isolated_user_guard.gd`):

`godot --headless --path . -s res://scripts/tests/gefechts_save_feuerpause_verifier.gd`

Nachbarn: `gefechts_save_fortsetzen_verifier`, `mission_actor_checkpoint_verifier`, `mission_actor_checkpoint_batch_verifier`, `mission_ground_actor_transaction_verifier`, `hex_goal_unfit_occupant_verifier`, `bleedout_stages_verifier`, `stable_mission_lifecycle_checkpoint_verifier`, `campaign_save_blocked_text_verifier`, `task_111_verifier`, `sp1_kampagne_ersetzen_menueweg_verifier`, `campaign_casualty_roster_verifier`, `playtest_wrackfeld_befehl_verifier`.

## Risiken / offene Punkte

- Die Feldinventur des Drivers ist von Hand: Ein neues Kampffeld muss in Feuerpausen-Regel oder Block eingeordnet werden. Die Tabelle oben ist der Stand vom 05.12.
- Die Feuerpause verlangt, dass kein kampffähiger Gegner gesehen wird. Wer mit „Feuer halten“ in Sichtweite steht, kann nicht speichern; das ist bewusst eng.
- Offen (Spielgefühl): Eine Ablehnung kann einen ungesehenen Gegner verraten. Die Regel zählt auch Paare Gegner→Crew und ein laufendes Erkennen (DETECTING), bevor die Crew den Gegner kennt. Ablauf: Der Spieler sieht keinen Gegner, will speichern, liest „ohne Sichtkontakt zu Gegnern“ und weiß damit, dass ihn jemand sieht. Die Regel bleibt so (ein solcher Stand wäre nicht ruhig); ob der Satz das verschleiern soll, ist eine Produktfrage.
- Bekannte Grenze: Ein alter Einsatzstand mit Gegnern ohne `combat_memory` landet beim Fortsetzen mit allgemeinem Satz im Hauptmenü (`mission_combat_memory_missing`). Gewollt, alte Spielstände verfallen.
- Die Sichtprobe (Akzeptanz 4a) setzt ein Erkennungspaar als Testaufbau und prüft die Regel im selben Bild; das dauerhafte Stehenbleiben des Paars bei Sichtlinie ist aus dem Code belegt, nicht aus einem langen Lauf.
- Nachweis unten.

## Nacharbeit nach dem Review (05.12.)

Vollvergleich des Kampfgedächtnisses: Der Prüfer hält `export_checkpoint_combat_memory().memory` im Bild des erfolgreichen Speicherns fest und vergleicht ihn nach dem Fortsetzen mit dem Export der neuen Szene, Feld für Feld. Gleich sein muss alles außer Feldern, die mit vergangenen Takten weiterlaufen (zwischen Speichertakt und Vergleich lagen 4 Takte):

- `ammo.magazines.entries.*.*.last`: Takt der letzten Fortschreibung; `CombatAmmo` schreibt ihn bei jeder Abfrage neu, ohne laufendes Nachladen (Pausenbedingung) wirkungslos; darf nur wachsen. Der Magazininhalt wird genau verglichen.
- `suppression.slots.*`: Schrittzähler je Einheit; darf nur wachsen.
- `suppression.groups.*.value/gains/stability/threshold_factor`: Abklingschritt; `value` darf nicht steigen.
- `enemy_decisions`: wird bei jeder Gegnerauswertung neu geschrieben.

Vor dem Speichern belegt (beide Pausen): Unterdrückungsgruppen, `last_contact`, `last_contact_pair`, `funk_last_attacker`, Kontaktspeicher. In einer echten Pause nicht belegbar:

- `enemy_decisions`: Adapter vorhanden, Schalter an, aber die Gruppentaktik (`_try_enqueue_enemy_team_tactics_move`) nimmt die Wache vor dem LimboAI-Pfad; in diesem Einsatz 0 Einträge. Ob andere Einsätze es belegen, ist nicht untersucht.
- `outcome.slot2`: Die Angriffsphase prüft jede Gelegenheit über `_ammo_unit_can_fire` und wechselt mit geladener Hauptwaffe oder Reserve sofort auf Platz 1 zurück. Belegt ist es in einer Pause nur, wenn die Hauptwaffe leer ist und keine Reserve mehr hat. Ein Versuch mit Wechsel in der Pause (zweite Pistole aus dem Basislager, Wechsel über die Driver-Methode bei Takt 20311) stand beim Speichern 180 Takte später wieder auf Platz 1. Der Testaufbau hat keine Einheit ohne Reserve; die Wiederherstellung von `slot2` ist nur durch Prüfung und Veröffentlichung im Driver belegt, nicht im echten Lauf.
- `outcome.detection`: Paare mit liegender Seite verschwinden im nächsten Takt (siehe oben).
- `outcome.acting_leads`: Im laufenden Kampagneneinsatz war die Führungsliste leer (`_init_fireteam_leadership` fand beim Szenenaufbau offenbar noch keine Truppführung); nach dem Fortsetzen war sie zunächst mit `ft1` gefüllt. Das Veröffentlichen übernimmt jetzt die gespeicherte Liste auch für fehlende Trupps (sonst „LEAD BACK“/„ACTING LEAD“ nach dem Fortsetzen); der Vollvergleich ist damit gleich. Dass die Nachfolge im Kampagneneinsatz nicht greift, ist ein Nebenbefund, nicht untersucht.

Wartezeit bis zum Speichern (grüner Lauf `f1`): letzter Schuss bei Takt 17496, letzte Feuerpausen-Ablehnung bei Takt 18095 (also nach ≈600 Takten, 10 s wie im Satz). Danach lehnte `checkpoint_pending_work` ab, bis bei Takt 20333 gespeichert wurde: in der Befehlswarteschlange stand der Rückzugsbefehl der Truppführung (`move_to_position`, Quelle `move`, `campaign_leader`) von Takt 18111 bis 20286, also die eigene Bewegung (≈2175 Takte, 36 s). In der Kampfphase davor standen `engage_area`/`hold_position` aus dem Vormarsch (ab Takt 9574, dort gleichzeitig Schusswechsel). Beim zweiten Pausenstand dasselbe: letzte Feuerpausen-Ablehnung Takt 28337, Rückzugsbefehl Takt 28353–30620, gespeichert Takt 30666. Gleiches Bild in den Läufen n1–n4. Das ist keine Speicherregel, sondern Speichern während einer Bewegung (bestehende Sperre). Der Satz zu `checkpoint_pending_work` sagt jetzt, worauf er wartet: „Speichern wartet, bis laufende Befehle und Bewegungen abgeschlossen sind. Danach noch einmal versuchen.“ (vorher „… Gleich noch einmal versuchen.“). Speichern während der Bewegung bleibt offen (eigener Schritt).

Funk nach dem Fortsetzen: Die Zähler des neuen Funkbands (`get_funk_band_lines()._counters`) enthalten nach beiden Fortsetzungen und zwei Sekunden später keinen Eintrag `|liegt`, `|kamerad_faellt`, `|gegner_erledigt` (im zweiten Stand verblutet der Pilot, der Akteur-Aufbau meldet `bleedout` erneut). Vor der Marke `checkpoint_vital_replay` hätte das `kamerad_faellt` ausgelöst (Codepfad `_funk_note_vital_state`; nicht als roter Lauf gezeigt).

Auftragsschritte: `completed_step_ids` vor dem Speichern nach dem Abschuss `["clear_outpost"]`, nach dem Fortsetzen und zwei Sekunden Spielzeit `["clear_outpost"]`. Ob Tutorial-Hinweise dabei erneut erscheinen, ist headless nicht sichtbar; der Präsentierer liest dieselben Schritte (`campaign_tutorial_presenter`, `mission_steps`).

## Nachweis

Alle Läufe headless (Godot 4.6.2, `--headless -s`), je Prüfer ein eigenes Wegwerfprofil unter `%TEMP%\sb_feuerpause_<lauf>_<prüfer>`, Zeitgrenze 1800 s, nach vollem `--import`. Bestanden heißt: Exit 0, Ergebniszeile, kein `SCRIPT ERROR`/`Parse Error`.

| Prüfer | vorher (Zweig ohne Verdrahtung, 05.12.) | nachher (05.12.) |
|---|---|---|
| `gefechts_save_feuerpause_verifier` | Exit 1, 44/4 (rot wie beabsichtigt) | Exit 0, 102/0 |
| `gefechts_save_fortsetzen_verifier` | Exit 0, 74/0 | Exit 0, 75/0 (4a erwartet jetzt Speichern nach verlorener Sicht) |
| `stable_mission_lifecycle_checkpoint_verifier` | Exit 0, 33/0 | Exit 0, 33/0 |
| `campaign_save_blocked_text_verifier` | Exit 0, 59/0 | Exit 0, 69/0 (zwei neue Gründe) |
| `task_111_verifier` | Exit 0, 33/0 | Exit 0, 33/0 |
| `sp1_kampagne_ersetzen_menueweg_verifier` | Exit 0, 28/0 | Exit 0, 28/0 |
| `campaign_casualty_roster_verifier` | Exit 0, 330/0 | Exit 0, 330/0 (vier `ERROR:`-Zeilen sind absichtliche Negativproben) |
| `playtest_wrackfeld_befehl_verifier` | Exit 0, 56/0 | Exit 0, 56/0 |

Zwischenläufe des Feuerpausen-Prüfers, je ein Befund: 53/1 `_was_downed_unit_ids` sperrte (Liegende der Crew), 53/1 Gegner nach Ausweichen „in Bewegung“ (Befehl ohne Token), 53/1 `invalid_actor_command` (Befehl ohne Team), 90/1 liegender Gegner mit Ausweichbefehl „in Bewegung“, 101/1 verbluteter Pilot (`campaign_pilot`) nach dem Fortsetzen im Respawn (Ausfallregeln zu spät gesetzt).

Im grünen Lauf: Feuerpause nach dem Treffer bei Takt 20330 (letzter Schuss 17496); `campaign_pilot` liegt beim ersten Pausenstand und ist beim zweiten verblutet; Wache beim zweiten Pausenstand ausgeschaltet (`down`), Kopfgeldzahl 1, Abschuss gemeldet, nach Fortsetzen und zwei Sekunden Spielzeit unverändert.

### Nachweis der Nacharbeit (05.12., Läufe `f1`/`f2`, je Prüfer frisches Wegwerfprofil, Zeitgrenze 1800 s)

| Prüfer | vor der Nacharbeit | nach der Nacharbeit |
|---|---|---|
| `gefechts_save_feuerpause_verifier` | Exit 0, 102/0 | Exit 0, 121/0 (Vollvergleich beider Pausen, Pflichtteile belegt, Funkzähler, Auftragsschritte) |
| `mission_actor_checkpoint_verifier` | Exit 1, 10/1 (Review: „downed actor cannot restore a live command“) | Exit 0, 17/0 (Liegender mit Halte-Befehl, Gegnerbefehl ohne Team; fremdes Team und fremde `unit_id` abgelehnt; nach Genesung und Respawn kein alter Befehl) |
| `mission_actor_checkpoint_batch_verifier` | Exit 0, 21/0 (Review) | Exit 0, 21/0 |
| `mission_ground_actor_transaction_verifier` | Exit 0, 10/0 (Review) | Exit 0, 10/0 |
| `hex_goal_unfit_occupant_verifier` | Exit 0, 23/0 (Review) | Exit 0, 23/0 |
| `bleedout_stages_verifier` | Exit 0, 138/0 (Review) | Exit 0, 138/0 |
| `gefechts_save_fortsetzen_verifier` | Exit 0, 75/0 | Exit 0, 75/0 |
| `stable_mission_lifecycle_checkpoint_verifier` | Exit 0, 33/0 | Exit 0, 33/0 |
| `campaign_save_blocked_text_verifier` | Exit 0, 69/0 | Exit 0, 71/0 (Sichtkontakt-Satz, Wartesatz nennt Bewegungen) |
| `task_111_verifier` | Exit 0, 33/0 | Exit 0, 33/0 |
| `sp1_kampagne_ersetzen_menueweg_verifier` | Exit 0, 28/0 | Exit 0, 28/0 |
| `campaign_casualty_roster_verifier` | Exit 0, 330/0 | Exit 0, 330/0 |
| `playtest_wrackfeld_befehl_verifier` | Exit 0, 56/0 | Exit 0, 56/0 |

Zwischenläufe der Nacharbeit: n1 120/4 (Zweitwaffe nicht ausrüstbar, `acting_leads` nach dem Fortsetzen neu gefüllt, `last` der Magazine als Alterungsfeld), n2 121/3 und n3/n4 122/2 (Zweitwaffe springt in der Pause auf Platz 1 zurück, siehe oben; danach als nicht belegbar benannt). In `f1` lag der Pilot beim zweiten Pausenstand im Verbluten (`bleedout -> bleedout`), Funkzähler nach dem Fortsetzen leer.
