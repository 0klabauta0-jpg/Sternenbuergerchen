# Missionscontroller-Aufteilung Runde 2 · Besitzbelege R2a (G4 Transportbesatzung und Präsenz), 01.12.2026

**Basis:** `0927262e4` auf dem Branch `task/missionscontroller-aufteilung-20261130`. Der Controller hat 40.968 Zeilen. Zeilenangaben beziehen sich auf den Controller, sofern nichts anderes steht. In dieser Phase wurde nur gelesen.

## 1. Felder und Semantik (G4)

| Feld (Decl.) | Bedeutung | Schreibstellen / Nutzungen |
|---|---|---|
| `_embarked_unit_ids` (731) | unit_id → true, laut Transportplanung an Bord des ausgewählten bzw. aktiven Schiffs | 16 / 53 |
| `_deployed_unit_ids` (732) | unit_id → true, laut Transportplanung am Boden | 14 / 62 |
| `_deployed_unit_positions` (733) | unit_id → Vector2, Absetzpunkt (nur für ids aus deployed gültig) | 13 / 19 |
| `_runtime_activation_pending_fireteam_ids` (734) | ft → true; der Trupp wartet auf die Laufzeitaktivierung nach der Absetzung | 6 / 10 |
| `_post_drop_security_pending_fireteam_ids` (735) | ft → true; die Sicherung nach dem Absetzen steht noch aus und sperrt Befehle (1673) | 7 / 11 |
| `_field_landing_by_craft` (40220) | craft → {requested/resolved_lz_position, station_pad_id, ground_body_profile} | 8 / 18 |
| `_selected_team_boarding_requests` (39875) | ft → {craft_id, elapsed, poll}; der Trupp läuft gerade zum Schiff | 3 / 7 |
| `_campaign_extraction_craft_id/_poll/_elapsed` (39648-39650) | eine laufende Kampagnen-Abholung mit Abfragetakt von 0,25 s und Abbruch nach 180 s | 3 / 2 / 2 |

`_embarked_unit_ids` ist **nicht** dasselbe wie `_drop_sequence_embarked_unit_ids` aus G5. `_build_hud_embarked_unit_state` (5425) führt beide zusammen, dazu die Karten und die parallelen Sequenzen.

## 2. Schreiber nach Art der Mutation

- **Einsteigen** (embarked setzen, deployed und Position entfernen):
  - `_embark_units_for_drop` (38280-38282)
  - `request_campaign_crew_boarding` (14766-14768)
  - `begin_polisa_service_return_landing` (40748-40749; nur embarked)
- **Absetzen** (embarked entfernen, deployed und Position setzen, Trupp-Flags setzen):
  - `_deploy_next_embarked_unit_for_sequence` (38774-38800)
  - `_deploy_next_embarked_unit` (38913-38937)
  - `_advance_hex_drop_unit` (38743-38751)
  - `apply_air_crash` (20755-20766, mit Absturzposition)
- **Am Boden registrieren, ohne Schiff:**
  - `register_polisa_recruit_person` (14472-14473)
  - `register_polisa_resident` (20298-20299)
  - `_sync_initial_runtime_active_units` (22672, nur deployed)
  - `cancel_polisa_service_transfer` (14584: Person auf deployed, Pilot entfernen)
- **Nur Position setzen:**
  - `claim_polisa_resident` (20325)
  - `_apply_drop_presence_state_to_units` (39452, Ersatzposition; setzt außerdem in 39454 das Aktivierungs-Flag)
- **Entfernen:**
  - `_leave_lost_craft_without_cell` (20798, embarked)
  - `retire_location_craft_visit` (40480, alle drei)
  - `retire_polisa_service_after_home` (40701-40702)
  - `_prune_deployed_unit_positions` (39408-39411, Positionen ohne deployed-Eintrag)
- **Komplett ersetzen:**
  - `set_planning_state` (1385/1387/1389; Meta-Planung, danach Prune und `_sync_selected_…_from_card`)
  - `apply_meta_transport_planning_delta` (1504, nur embarked)
  - `apply_authoritative_mission_dropship_snapshot` (2600-2601, Host-Snapshot auf dem Client, deployed und embarked)
  - `_sync_selected_mission_dropship_payload_presence_from_card` (12874) und `_apply_mission_dropship_card_selection` (12982): **beim Kartenwechsel wird embarked aus der Kartenfracht neu gebaut**
  - `transport_checkpoint.publish` (`owner.set` für alle FIELDS, 294; die Dicts des Kandidaten werden **ohne Kopie** übernommen)
- **Trupp-Flags entfernen:**
  - `_apply_authoritative_fireteam_intent` (2902)
  - `_flush_pending_drop_runtime_phase_starts` (39565)
  - `_maybe_start_active_phase_for_fireteam` (39630, 39642)
- **Landung:**
  - setzen: `_try_start_drop_sequence` (38224, 38252), `admit_station_craft` (40818), `begin_polisa_service_return_landing` (40747)
  - entfernen: 14581, 40494, 40649, 40700
- **Laufende Vorgänge:**
  - `request_selected_team_boarding` (39914)
  - `_advance_selected_team_boarding` (39928, 39935)
  - `request_campaign_extraction` (39769-39771)
  - `_advance_campaign_extraction` (39853-39871)
- **Reset:** gibt es nicht. Weder `_exit_tree` noch ein Szenenwechsel leert diese Felder. Die Lebenszeit entspricht der Controller- bzw. Ortsinstanz; resident gehaltene Orte behalten den Stand.

## 3. Leser und Hotpaths

- **Pro Frame bzw. pro Simulationstick:**
  - `_advance_campaign_extraction` (897/2522) ruft `_advance_selected_team_boarding` auf; Abfragetakt 0,25 s.
  - `_flush_pending_drop_runtime_phase_starts` (923/2527); kehrt sofort zurück, wenn die Aktivierungsliste leer ist.
- **Pro Client-Snapshot:** `_apply_drop_presence_state_to_units` (2616; außerdem in `_ready` 879 und in `set_planning_state` 1447). Durchläuft alle befreundeten Einheiten mit 2–4 `has()`-Abfragen je Einheit.
- **Periodischer HUD-Job:**
  - `_build_hud_embarked_unit_state` hat 11 Aufrufer: 5272, 5313, 5319, 5422, 5630, 5794, 5816, 6705, 6745, 16889. Jeder Aufruf kopiert embarked per `duplicate(true)`.
  - `_build_selected_fireteam_cards_runtime_signature` (5808) bildet `str(_deployed_unit_ids)`. Läuft im periodischen Signaturpfad (4807 → 5952).
  - Die heutigen Kopien bleiben unverändert. Der Owner darf **keine zusätzlichen Kopien** erzeugen.
- **Ereignisgetrieben:**
  - Statustexte (7814, 8598, 8779)
  - Belegung und Pilotenschutz (5394, 14397, 14415)
  - Absetzen und Einsteigen (14717-14867, 38216-38262, 39257, 39274)
  - Anzeigewechsel und Karten (12376, 12700, 12759, 15781)
  - `get_planning_state` (1574-1576, sortierte Arrays und `_serialize_deployed_unit_positions`)
  - Audit (22211)
  - Landungsfläche: `get_ground_ship_blocked_cells` (40243) und `_build_mission_dropship_visual_entry` (17209-17231)

## 4. Externe Zugriffe

**Produktivcode, nur lesend:**

- `transport_checkpoint.gd`:
  - FIELDS 11-14
  - `stable()` 63 (boarding_requests und extraction_craft_id)
  - `validate_data` 170-182 (Präsenz gegen Actor-Meta bzw. `presence_bindings`, Positionen)
  - Landungen 246/270
  - `owner_stamp` (`get` aller FIELDS plus `duplicate(true)`)
  - `publish` 294 (`set`)
- `campaign_active_mission_capture.gd` 56/61 liest deployed und embarked.
- `campaign_active_scene_preflight.gd` 112 liest nur den gespeicherten Feldnamen.
- `location_resource_runtime.gd` 152, `polisa_shuttle_dispatcher.gd` 46 und `singleplayer_runtime_adapter.gd` 2715 lesen jeweils `get("_deployed_unit_ids")`.
- **Keine Treffer** in `simulation_root`, `meta_layer_flow`, `stable_mission_lifecycle_checkpoint`, im Presenter und in `scenes/**`.

**Tests:** 56 Dateien greifen per String zu.

- 74 Aufrufe von `set(...)`: deployed 29, positions 26, embarked 14, field_landing 3, boarding 2.
- Mutation über die zurückgegebene Referenz:
  - `campaign_respawn_pickup_recruit_verifier` 281/294: `get("_deployed_unit_ids").erase(...)`
  - `location_resource_runtime_verifier` 68: `controller._deployed_unit_ids["miner"]=true`
  - `polisa_real_visit_board_retire_probe` 50/113/213/214: Indexzugriff und `.clear()`
  - `polisa_recruit_controller_verifier` 84/85: `.erase`
  - `polisa_actual_station_collision_verifier` 60/78: `_field_landing_by_craft[...] =` und `.clear()`
- Die meisten Dateien (`task_5xx`/`6xx`/`11xx` usw.) haben je 2 Treffer: Szenario-Fixtures, die deployed und positions setzen.
- **Folge:** Die Properties müssen eine **Referenz** liefern, keine Kopie.

## 5. Wahrheit: Controller-Dict, Actor-Meta oder SimulationRoot?

- **Physische Präsenz:** Die Actor-Meta `dropship_embarked` und die Sichtbarkeit setzt ausschließlich `SimulationRoot`.
  - Beim Commit der Effekte `dropship_embark_unit` bzw. `dropship_deploy_unit` (5819-5821, 8007/8026).
  - Bei Hex-Aufnahmen und -Veröffentlichung (140, 228, 3133, 3177, 3393, 3477).
  - Ausnahmen: der Checkpoint-Publish über `presence_bindings` (`transport_checkpoint.gd` 307), `base_personnel_runtime` 918, `mission_test_setup` 329/907 und der Controller in einem Fall (20797, verlorenes Schiff).
- **Transportplanung:** Die Controller-Dicts schreiben die **Absicht sofort**, wenn der Effekt eingereiht wird (`_enqueue_dropship_*_effect` 39508-39516). Die Meta folgt erst mit dem Commit.
  - In der Zwischenzeit weichen Dict und Meta bewusst voneinander ab.
  - `transport_checkpoint.stable()` lehnt deshalb ab, solange solche Effekte in der Queue stehen. `validate_data` verlangt danach Gleichheit.
- **Folgerung:** Die Dicts sind die Planungs- und Besitzwahrheit des Transports, also wer zu welchem Schiff gehört und wohin abgesetzt wird. Der bestätigte Aufenthalt ist SimulationRoot (Meta, Hex-State). Im Mehrspieler ist der Host-Snapshot (2600) maßgeblich, der Client spiegelt nur.
- Der neue Owner wird **Planungs-Owner**. Er setzt keine Meta und reiht keine Effekte ein; das bleibt Aufgabe von Controller bzw. SimulationRoot.

## 6. Vorschlag `scripts/mission/mission_transport_state.gd` (RefCounted)

**Zustand:** alle G4-Felder unter gleichem Namen und in gleicher Dict-Form. `_campaign_extraction_*` und `_selected_team_boarding_requests` gehören fachlich dazu, weil `stable()` sie als laufende Transportvorgänge liest.

**Commands:**

- `mark_embarked(id)`: embarked setzen, deployed und Position entfernen.
- `mark_deployed(id, position: Variant = null)`: embarked entfernen, deployed setzen, Position nur bei Vector2.
- `register_ground(id, position)`: Fall ohne Schiff; deployed und Position setzen, embarked unberührt. Grund: 14472 und 20298 entfernen embarked heute nicht.
- `set_deployed_position(id, pos)`, `forget_unit(id)` (alle drei), `forget_embarked(id)`.
- `replace_presence(embarked: Dictionary, deployed = null, positions = null)` für Snapshot, Planung und Kartenwechsel. Ist ein Wert null, bleibt der Teil unverändert.
- `prune_positions()`.
- `mark_fireteam_landed(ft, needs_security := true)`, `clear_activation(ft)`, `clear_security(ft)`.
- `set_landing(craft, landing)`, `forget_craft(craft)` (Landung).
- `begin_team_boarding(ft, craft)`, `end_team_boarding(ft)`.
- `advance_team_boarding(delta) -> Array` (fällige Trupps; die Prüfung bleibt beim Controller).
- `begin_extraction(craft)`, `advance_extraction(delta) -> {due: bool, craft_id, elapsed}`, `end_extraction()`.
- `reset()`.

**Lesen:**

- `is_embarked(id)`, `is_deployed(id)`, `get_position(id)`, `embarked_count()`.
- `sorted_embarked_ids()` und `sorted_deployed_ids()` (die heutige `_build_sorted_drop_unit_id_array`), `serialize_positions()`.
- `has_pending_activation(ft)`, `has_pending_security(ft)`, `get_landing(craft)`.
- `is_stable_for_checkpoint()` (boarding leer und keine Abholung).
- Referenzen für die Kompatibilität: `embarked_raw()`, `deployed_raw()`, `positions_raw()` usw.

**TransportNextDropChoice:** als Member komponieren (`transport_state.next_drop_choice`), aber eigene Klasse und eigene Tests behalten. Lebenszeit und Checkpoint-Block sind identisch, die Fachgrenze bleibt sichtbar. Die bestehende Controller-Property aus Runde 1 delegiert dann auf `transport_state.next_drop_choice`.

**Kompatibilitäts-Properties am Controller** (Speicher nur im Owner, Getter liefert Referenz):

- Alle 10 Feldnamen (`get`/`set` aus Checkpoint, 6 Produktivdateien und 56 Testdateien).
- Der Setter ersetzt den Speicher **ohne Kopie**, wie heute.
- `_campaign_extraction_poll/_elapsed` haben keinen externen Zugriff. Sie können entfallen oder als Property bleiben.

## 7. Schrittfolge und Bewertung

1. **R2a-1, Speicher umziehen:** Owner mit Referenz-Properties. Alle rund 60 internen Schreibstellen funktionieren unverändert weiter, weil der Indexzugriff über die Referenz-Property läuft. Danach liegt der Speicher nur noch im Owner. Das ist mechanisch und gut rücknehmbar.
2. **R2a-2, Schreiber umstellen:** Die rund 60 internen Schreibstellen aus Abschnitt 2 werden auf Commands umgestellt. Realistisch in einem Durchgang: ca. 20 Methoden; die Muster wiederholen sich als die fünf Arten aus Abschnitt 2.
   - Danach greift nur noch Testcode und `transport_checkpoint.publish` per Referenz bzw. Setter auf den Zustand zu.
   - Die Tests lassen sich nicht im selben Schritt umstellen, weil es 56 Dateien sind. Sie bleiben auf der Referenz-Property; das ist zulässig, weil der Speicher allein im Owner liegt.
3. **R2a-3, Lesen gezielt umstellen:** nur in Hotpaths, also `_apply_drop_presence_state_to_units` und in der HUD-Signatur. Die Referenz wird einmal lokal geholt statt bei jeder Einheit über den Property-Getter (ein Funktionsaufruf je Zugriff).

## 8. Risiken

- **Checkpoint-Typprüfung:** `validate_data` vergleicht `typeof(data.fields[f]) == typeof(owner.get(f))`, und `owner_stamp` kopiert jedes Feld per `duplicate(true)`. Die Getter müssen deshalb immer Dictionary bzw. String liefern, nie null.
  - `publish` übergibt die Dicts des Kandidaten als Referenz. Kopiert der Owner beim Ersetzen, ändert sich nur die Aliasierung, nicht das Verhalten. Empfehlung: **nicht** kopieren, damit Verhalten und Messungen gleich bleiben.
- **Snapshot-Apply (2600):** ersetzt nur deployed und embarked, die Positionen bleiben stehen. `replace_presence` braucht deshalb null-Teile; ein gemeinsames Ersetzen würde die Client-Positionen löschen.
- **`set_planning_state`:** ersetzt jeden Teil nur dann, wenn sein Schlüssel vorhanden ist, und prunt danach immer.
- **Kartenwechsel (12874/12982):** ersetzt embarked still. Die Pilotenlogik (`campaign_active_mission_capture` 61) hängt davon ab, dass der verbleibende Pilot dort steht. Das Verhalten muss exakt gleich bleiben.
- **Hotpaths:** Ein Property-Getter in den Einheitenschleifen (39414ff., 22664, 32793) kostet je Aufruf einen GDScript-Call. Das ist messbar, aber klein; die Referenz lokal holen. Im Owner kein `duplicate` auf Lesepfaden; `_build_hud_embarked_unit_state` behält seine eine Kopie.
- **Trennung Planung/Meta:** Wer im Owner einen Effekt einreiht oder die Meta setzt, verwischt die in Abschnitt 5 belegte Grenze. Das ist ausdrücklich verboten.
- **Fehlender Reset:** Resident gehaltene Orte tragen den Stand weiter. `reset()` wird angeboten, aber nicht automatisch verdrahtet, damit sich das Verhalten nicht ändert.

## 9. Grobkartierung R2b und R2c

- **G5** (`_drop_sequence_*`, 21 Felder; `_parallel_drop_sequences_by_craft`):
  - 309 Nutzungen, rund 101 Schreibstellen.
  - Extern im Produktivcode nur `transport_checkpoint` (publish setzt 13 `_drop_sequence_*`-Schlüssel per String; dazu `_capture_active_drop_sequence` per `call`).
  - 37 Testdateien.
  - Enge Kopplung an Actor-Referenzen (`units`) und an `hex_admission`.
- **G6** (`_mission_drop_*`, `_lz_position`/`_has_lz_position`, `_drop_ship_*`, `_current_approach_index`; 22 Felder):
  - 467 Nutzungen, rund 150 Schreibstellen.
  - Extern im Produktivcode: `transport_checkpoint` (8), `mission_a5_dropship_presenter` (2) und `meta_layer_flow` (1).
  - 24 Testdateien.
- **Empfehlung:** G5 vor G6. Die Kartendaten in G6 sind zugleich die Anzeigeprojektion und überschneiden sich mit dem Kartenwechsel aus R2a (12874/12982).
