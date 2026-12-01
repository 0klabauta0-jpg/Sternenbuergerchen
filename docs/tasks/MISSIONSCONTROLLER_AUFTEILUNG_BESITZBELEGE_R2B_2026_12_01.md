# Missionscontroller-Aufteilung R2b · Besitzbelege G5 Absetzfolge (01.12.2026)

**Basis:** `94096c922`, Controller mit 40.976 Zeilen. In dieser Phase nur gelesen; es gab keinen Godot-Lauf. Patchplan, Owner und Test liegen unter den Dateinamen `…R2B…`.

## 1. Semantik

- **Aktive Sequenz.** Sie liegt in 20 Einzelfeldern `_drop_sequence_*` (Deklaration 691-716). Höchstens ein Schiff ist gleichzeitig „primär“ im Flug. Die Felder gliedern sich in vier Gruppen:
  - Regelzustand: `phase`, `timer`, `position`, `units`, `unit_index`, `hex_admission`, `embarked_unit_ids`
  - Kontext: `craft_id`, `display_name`, `lz_position`, `approach_angle`, `arrival_mode`, `fireteam_name`, `visual_only`
  - Anzeige-Interpolation G5d: `prev_position`, `tick_position`, `step_limit`, `last_presented`
  - Kreis-Diagnose: `circle_reason`, `circle_note`
- **Parallele Sequenzen.** `_parallel_drop_sequences_by_craft` (717) bildet craft_id auf ein Dict in der Form von `_capture_active_drop_sequence` ab. Dazu kommen Zusatzschlüssel wie `service_reentry` und Stationsfelder. Der Tick arbeitet je Sequenz auf einer `duplicate(true)`-Kopie und schreibt sie zurück; das ist heute so und bleibt unverändert.
- **Lebenszyklus der aktiven Sequenz:**
  1. `_prepare_drop_sequence_context` setzt den Kontext.
  2. `_try_start_drop_sequence` startet bzw. `_begin_hex_campaign_crew_deployment` steigt direkt in die Ausstiegsphase ein.
  3. Die Phasen laufen inbound → landed → unloading → complete → outbound.
  4. `_clear_drop_sequence_context` löscht. Alternativ parkt `_store_primary_drop_sequence_as_parallel` die Sequenz parallel. Beim Rückflug hält eine Rückkehrbindung sie kurz parallel.
- **Einheitlich als Dict je Schiff halten?** Ohne Formatänderung wäre das möglich. `transport_checkpoint` liest `call("_capture_active_drop_sequence")` und `get("_parallel_drop_sequences_by_craft")` und setzt `set("_drop_sequence_"+key)` für 13 Schlüssel plus `arrival_mode`. Die Form entsteht also in capture bzw. im Setter.
  - **Entscheidung dagegen.** Die Tickrechnung (`_update_primary_drop_sequence` hat 64 Feldzugriffe) liefe dann über String-Schlüssel, und alle Lesestellen müssten auf Dict-Syntax umgebaut werden.
  - Stattdessen hält der Owner die aktive Sequenz in **typisierten Einzelfeldern** und die parallelen Sequenzen als Dicts. `capture()` erzeugt die bisherige Form.

## 2. Schreiber nach Art der Mutation (Basis)

107 Schreibzeilen in 26 Funktionen. Dazu kommt die versteckte Form `Dictionary(_parallel…[id].get("embarked_unit_ids", {})).erase(id)` in `apply_air_crash` (20766).

| Mutationsart | Stellen | Command |
|---|---|---|
| Kontext vorbereiten | `_prepare_drop_sequence_context` (39004-39011) | `prepare(...)` |
| Start Anflug | `_try_start_drop_sequence` 38232-38240 (Vorschau), 38260-38268 (live) | `start(units, name, embarked, staging)` |
| Start Ausstieg (Hex) | `_begin_hex_campaign_crew_deployment` 38687-38693 | `begin_unloading(units, embarked)` |
| Phase wechseln (+ Timer 0) | 38348, 38366, 38384, 38391, 38827, 38847 | `set_phase(p)` |
| Einheit abgesetzt | `_deploy_next_embarked_unit` 38898-38910; Hex-Zweig 38898-38900 | `advance_unit_index()`, `remove_embarked()`, `apply_hex_progress()` |
| Präsenz in der Sequenz | 14779, 14869, 20764 (embarked); 14520, 14586, 40917 (units) | `add_embarked`/`remove_embarked`, `add_unit`/`remove_unit`/`set_units` |
| Kreisen | 38359-38361, 38374 | `refuse_circle(reason, note)`, `clear_circle_note()` |
| Position auf LZ / Null | 38347, 38365, 38834, 38439, 38879 | `set_position(v)` |
| Tick-Interpolation | `_update_drop_sequence` 38300-38303 | `mark_tick_start()`, `mark_tick_end(step)` |
| Tickrechnung (bleibt direkt) | Position `move_toward` 38337/38405; Timer 38339/38382/38577/38582; `last_presented` 38324/38329 | direkte Schreibzugriffe über lokale typisierte Referenz `dseq` |
| Löschen | `_clear_drop_sequence_context` 39069-39083 | `clear()`; Hex-Abbruch bleibt im Controller, embarked wird in place geleert |
| Parallel parken/übernehmen | 15564, 38420, 38480, 38698, 38996, 40754, 40825 | `set_parallel(id, seq)` |
| Parallel löschen | 14591, 38446, 38485, 40501, 40656, 40707 | `forget_parallel(id)` |
| Feld einer geparkten Sequenz | 14524-14525, 14590, 14781, 14874, 20766, 40918 | `set_parallel_field`, `add_parallel_embarked`, `remove_parallel_embarked` |

## 3. Hotpaths

Die Sequenz läuft pro Simulationstick (`_update_drop_sequence`; als Rückfall je Bild). `_present_drop_sequence_interpolated` läuft je Bild, solange das Schiff fliegt. Im INBOUND- und OUTBOUND-Tick laufen außerdem `_store_active_drop_sequence_card` (über `_merge…`, ruft `_capture_active_drop_sequence`), `_build_active_drop_sequence_progress_value` und `_refresh_world_overlays` (über `_build_mission_dropship_visual_entries`/`_entry` und `_get_air_asset_position`).

**Zählung (statisch, Feldzugriffe je Funktionsaufruf, Kommentare ausgenommen).** Sie erfasst 23 Tickpfad-Funktionen:
- **Vorher:** 195 Zugriffe auf Controllerfelder. Bei einer 1:1-Verlagerung mit Properties wären das **195 Getter-Aufrufstellen** im Tickpfad gewesen; davon 64 in `_update_primary_drop_sequence`, 20 in `_deploy_next_embarked_unit`, 15 in `_capture_active_drop_sequence`, 14 in `_advance_primary_drop_sequence_unloading`, 12 in `_refresh_world_overlays` und 11 in `get_drop_sequence_display_position`.
- **Nachher:** **0 Property-Getter** im Tickpfad. Es bleiben 164 Memberzugriffe über eine typisierte Referenz (`dseq.`/`_drop_seq.`, statisch aufgelöst) sowie Command-Aufrufe (`mark_tick_start`/`mark_tick_end` je Tick, `set_phase` bei Wechseln, `capture`/`is_active`/`is_active_for_craft` als einzelne Methodenaufrufe statt 15 bzw. 5 Lesezugriffe).
- **Schätzung für einen INBOUND-Tick mit einem Schiff:** etwa 100–130 Feldlesezugriffe. Sie werden zu Memberzugriffen auf das Owner-Objekt, ohne Getterfunktion.
- **Keine neuen Kopien.** Die bestehenden Kosten bleiben unverändert: `capture()` dupliziert `units`, `hex_admission` und `embarked_unit_ids` wie bisher, und der Paralleltick kopiert per `duplicate(true)` wie bisher.
- 41 Lesezugriffe in 21 Funktionen (HUD, Signaturen, Ereignisse) bleiben über Properties; sie liegen nicht im Tickpfad.

## 4. Abgrenzung

- **MissionTransportState (R2a)** hält Präsenz und Planung über alle Sequenzen hinweg: wer an Bord oder am Boden ist, Landungen, Boarding und Abholung. G5 ist ein kurzlebiger Flugvorgang mit eigener Mitglieder- und Einstiegsliste der Sequenz. Die Sequenz-embarked-Liste und die Präsenz-embarked-Liste sind bewusst getrennt und werden vom Controller parallel geschrieben.
- **G6** besitzt die Kartenfelder, `_lz_position`/`_has_lz_position` und `_drop_ship_*`. `_drop_ship_staged = true` beim Start bleibt im Controller. Die Karten werden aus `capture()` bzw. den parallelen Dicts projiziert (`_store_active_drop_sequence_card`, `_update_mission_dropship_card_fields`).

## 5. Ownerwahl

**Eigener Owner `scripts/mission/mission_drop_sequence_state.gd`.** MissionTransportState wird nicht erweitert. Begründung am Lebenszyklus:
- MissionTransportState lebt über alle Sequenzen und wird nie automatisch zurückgesetzt. Die aktive Sequenz dagegen lebt nur von `start`/`begin_unloading` bis `clear` und wird zwischendurch parallel geparkt und übernommen.
- G5 ist der einzige Teil, der je Tick rechnet. Er braucht typisierte Felder und einen eigenen Command-Satz.
- Eine Vermischung würde den Planungs-Owner zum Tick-Owner machen.

Lebenszeit des Owners: eine Controller- bzw. Ortsinstanz. Gehalten wird er im Controller als `_drop_seq`.

## 6. Externe Zugriffe

- **Produktiv:**
  - `transport_checkpoint` (`call("_capture_active_drop_sequence")` 26/150/241; `get("_parallel…")` 30/31/241; `set("_drop_sequence_"+key)` 300 für 13 Schlüssel plus 301 `arrival_mode`; `set("_parallel…")` 304)
  - `meta_layer_flow` 1281/1282 (`call("_complete_drop_sequence_deployment")`, `call("_advance_primary_drop_sequence_unloading", 999.0)`). Beide Methoden bleiben bestehen.
- **Tests:** 60 Dateien.
  - Zugriffe per `get`: `_drop_sequence_phase` 68×, `position` 13×, `_parallel…` 12×, `craft_id` 8×, `arrival_mode` 6×, `units`/`lz_position` je 4×.
  - Zugriffe per `set`: phase 6×, `_parallel…` 4×, `arrival_mode` 4×.
  - 26 direkte Punktzugriffe.
- **Folge:** Kompatibilitäts-Properties für alle 21 Namen. Der Getter gibt das Owner-Member zurück, der Setter schreibt ohne Kopie.

## 7. Risiken

- **Typisierung.** `var _drop_seq: MISSION_DROP_SEQUENCE_STATE` mit Preload-Konstante als Typ muss im Godot-Lauf kompilieren. `dseq` ist ein neuer lokaler Name und im Controller noch unbenutzt; `ds` wäre belegt gewesen.
- **Startreihenfolge.** Die Argumente von `start(...)` werden vor dem Setzen ausgewertet. `_get_drop_sequence_staging_position()` liest nur lz und approach aus `prepare` und ist deshalb gleichwertig.
- **Referenzsemantik.** `clear()` leert embarked in place, wie bisher. Der Hex-Ausstieg übergibt `sequence.embarked_unit_ids` als Referenz an die aktive Sequenz; das ist unverändert.
- **Patchumfang.** Die ganzen Funktionen werden ersetzt (44 Einträge). Ein paralleler Eingriff in eine dieser Funktionen macht den Patch ungültig; die Eindeutigkeitsprüfung erkennt das.
