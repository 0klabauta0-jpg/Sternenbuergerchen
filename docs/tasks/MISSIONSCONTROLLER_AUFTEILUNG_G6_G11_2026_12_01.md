# Missionscontroller-Aufteilung · G6 bis G11 · Übergabe an Codex

**Status 02.12.2026:** G6 bis G11 verlagert und im Endstand verglichen; offene Export- und Performancefragen siehe unten.
**Branch:** `task/missionscontroller-aufteilung-g6-g11-20261201`, Basis `main` `0d9212b46`.
**Arbeitsort:** Worktree `C:\dev\SternenBuergerchen-worktrees\missionscontroller-aufteilung-20261130`. Der Hauptcheckout läuft parallel weiter und wird nicht benutzt.
**Vorgänger:** `MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md` (Matrix, G1 bis G5 verlagert), `MISSIONSSCHIFF_KARTEN_ARBEITSKOPIE_2026_12_01.md` (Schritt A umgesetzt, Schritt B ist G6 hier), `MISSIONSCONTROLLER_AUFTEILUNG_BESITZBELEGE_R2C_2026_12_01.md`.

## Ziel / Problem

Die Aufteilung des Missionscontrollers (36.150 Zeilen) wird fortgesetzt. Sechs Zustandsgruppen liegen noch als freie Felder im Controller und werden von vielen Funktionen direkt beschrieben:

| Gruppe | Inhalt | Schreibstellen im Controller |
|---|---|---|
| G6 | Missionsschiff-Karten, ausgewähltes Schiff | rund 200 Zeilen in 40 Funktionen |
| G7 | Anflugentscheidung (Winkel, Stil, Anflugart, Ankunft) | in G6 enthalten, siehe unten |
| G8 | Rückzug und Abflug | 14 |
| G9 | Direkte Einzelbefehle | 10 |
| G10 | Befehlspläne | 20 |
| G11 | Ausführungszustand der Trupps | 65 |

Ziel ist je Gruppe ein Owner mit Commands. Der Controller behält die alten Feldnamen nur als Properties, weil Checkpoint, die eingefrorene Oberfläche (`scripts/mission/controller/controller_api_surface.json`, 2272 Namen) und viele Prüfer sie per Name ansprechen.

## Was schon da ist

Diese Dateien liegen auf dem Branch. Der Controller benutzt sie noch nicht.

| Datei | Gruppe | Zweck |
|---|---|---|
| `scripts/mission/mission_departure_state.gd` | G8 | Abflug-Prüfungen des Metaflusses, Rückfrage vor dem Rückzug, letzte Ablehnung des Rückkehr-Schritts |
| `scripts/mission/mission_direct_unit_orders.gd` | G9 | herausgelöste Personen, laufende Einzelwege, Befehlsfolge, Abfragetakt, Aktionsprotokoll |
| `scripts/mission/mission_dropship_cards_state.gd` | G6, G7 | Kartenliste, Auswahl, Stand des ausgewählten Schiffs in drei Teilen |
| `scripts/tactical/mission_order_plan_store.gd` | G10 | Wegpunktpläne, Gebietsbefehle, gemeinsame Pläne, drei Zähler |
| `scripts/tactical/fireteam_execution_state.gd` | G11 | Planwegpunkt, Sofortbefehl und Rückkehr, Gebietsbefehle, Unterdrückung je Trupp |
| `scripts/tests/mca_g6_g11_owner_units_verifier.gd` | alle | Owner-Test ohne Szene |
| `docs/tasks/mca_g6_g11_uebergabe/patch_g8_g9.py` | G8, G9 | Umstellskript für den Controller, fertig |
| `docs/tasks/mca_g6_g11_uebergabe/patch_g10_g11.py` | G10, G11 | Umstellskript für den Controller, fertig |
| `docs/tasks/mca_g6_g11_uebergabe/patchlib.py` | | Hilfsfunktionen der Umstellskripte |
| `docs/tasks/mca_g6_g11_uebergabe/run_godot.sh`, `batch.sh`, `prueferliste.txt` | | serielle Prüfläufe mit isoliertem Profil |
| `docs/tasks/mca_g6_g11_uebergabe/sum_vorher.txt` | | Referenzwerte vor jeder Änderung |

**Stand der Umstellskripte:** Beide laufen auf dem unveränderten Controller ohne Reststelle durch. Jede Ersetzung prüft ihre Trefferzahl, am Ende wird geprüft, dass kein alter Feldname außerhalb der Property-Deklaration und kein direkter Schreibzugriff am Owner vorbei übrig ist. Das Ergebnis wurde **noch nie von Godot übersetzt oder gestartet**. Für G6 gibt es kein Skript, nur den Plan unten.

## Reihenfolge

Ein Commit je Gruppe, jeweils mit Vorher/Nachher-Vergleich. Empfohlen: G8, G9, G10, G11, zuletzt G6 mit G7. G8 bis G11 sind unabhängig voneinander und von G6. G6 ist der große und riskante Teil.

## G8 Rückzug und Abflug

**Zustandsbesitz:** `MissionDepartureState` besitzt die drei Callables des Metaflusses, die Rückfrage je Schiff und den Ablehnungstext. Der Owner ruft die Prüfungen nicht selbst auf. Karten, Meldungen, der Ablauf-Timer und der Abflug bleiben am Controller. Die Zeit kommt als Argument, damit der Ablauf ohne Uhr prüfbar ist.

**Umstellung:**

```bash
python docs/tasks/mca_g6_g11_uebergabe/patch_g8_g9.py scripts/tests/mission_tactical_sandbox_controller.gd scripts/tests/mission_tactical_sandbox_controller.gd
```

Das Skript stellt G8 und G9 gemeinsam um. Für getrennte Commits die beiden Abschnitte des Skripts nacheinander ausführen (der Abschnitt `# ---- G9 ----` und die zugehörigen Namen in der Schlussprüfung lassen sich auskommentieren).

**Achten auf:**
- Die Controller-Konstanten `RETREAT_ARM_MSEC` und `RETREAT_ARM_MIN_GAP_MSEC` verweisen nach der Umstellung auf die Owner-Konstanten. Falls Godot das als Konstantenausdruck ablehnt, die Zahlen 4000 und 400 wieder direkt eintragen.
- `tanker_emergency_ui_verifier` und `campaign_casualty_departure_verifier` lesen `_campaign_departure_gate` per `get`. Die Property liefert das Callable des Owners.
- Die sieben Feldnamen bleiben nur lesbar. Ein Prüfer, der eines per `set` schreibt, würde still ins Leere schreiben. Die Suche im Repository hat keinen solchen gefunden.

## G9 Direkte Einzelbefehle

**Zustandsbesitz:** `MissionDirectUnitOrders` besitzt `_detached_units`, `_pending_direct_moves`, `_direct_unit_action_events`, `_direct_command_sequence`, `_direct_poll_remaining`. Befehle reiht weiter der Controller über `FireteamMovementController` und `SimulationRoot` ein.

**Bleibt bewusst am Controller:** `_selected_unit_id`. Das ist die Auswahl einer Person, also Eingabe wie G12. `scripts/ui/mission_shell_hud.gd` liest sie per Name.

**Prüfer:** Die Prüferliste enthält für G9 nur `mission_hud_o10_verifier`. Vor der Umstellung im Repository nach Prüfern für die Einzelsteuerung suchen (`select_single_unit`, `direct_unit_action_resolved`, `get_direct_unit_action_events`) und sie in die Liste aufnehmen. Fehlt einer, einen kleinen schreiben: Person einzeln wählen, Rechtsklick auf Boden, Ankunft meldet Erfolg, neuer Truppbefehl holt die Person zurück.

## G10 Befehlspläne

**Zustandsbesitz:** `MissionOrderPlanStore` besitzt die drei Tabellen und die drei Zähler. Eintragen, Entfernen, Leeren und Zählen laufen über Commands. Die Planobjekte selbst (Wegpunktlisten, Status eines Wegpunkts) verändert weiter die Planlogik des Controllers über die geholte Referenz.

**Umstellung:**

```bash
python docs/tasks/mca_g6_g11_uebergabe/patch_g10_g11.py scripts/tests/mission_tactical_sandbox_controller.gd scripts/tests/mission_tactical_sandbox_controller.gd
```

Ergebnis auf dem unveränderten Controller: 17 Schreibstellen auf Commands, 70 Lesestellen auf `_plans.<tabelle>`.

**Achten auf:**
- `scripts/mission/stable_mission_lifecycle_checkpoint.gd` verlangt leere `_order_plans_by_key` und `_area_orders_by_id` und liest sie per `get`. Die Properties liefern die Tabellen des Owners.
- Achtzehn Prüfer greifen auf `_order_plans_by_key` zu, einige ändern die geholte Tabelle direkt. Deshalb liefert der Getter die Referenz, der Setter ersetzt ohne Kopie.

## G11 Ausführungszustand der Trupps

**Zustandsbesitz:** `FireteamExecutionState` besitzt sieben Tabellen je Trupp. Zusammengesetzte Wechsel sind eigene Commands: `interrupt_plan`, `end_ad_hoc`, `clear_fireteam`, `clear_orders`, `clear_orders_for_phase_start`, `clear_suppression`. Der Tick holt einen Eintrag, rechnet darauf und legt ihn mit `set_*` wieder ab.

**Bleibt bewusst am Controller:** `_suppression_rules_cache` (abgeleiteter Cache der Regeldatei), `_ad_hoc_order_controller`, `_tactical_stance_controller`, `_multi_fireteam_plan_resolver` (bereits eigene Objekte).

Ergebnis des Skripts auf dem unveränderten Controller: 48 Schreibstellen auf Commands, 90 Lesestellen auf `_exec.<tabelle>`.

**Achten auf:**
- `scripts/mission/controller/mission_debug_snapshots.gd:1460` liest `host._phase_execution_by_fireteam`. Die Property deckt das ab.
- Hotpath: `_update_active_phase_execution`, `_update_area_attack_execution`, `_update_area_defense_execution` und `_update_ad_hoc_execution` laufen je Tick und Trupp. Die Lesestellen sind typisierte Memberzugriffe ohne Property-Getter. Die Schreibstellen sind jetzt je ein Methodenaufruf. Vorher und nachher `order_execution_tick_verifier` vergleichen.

## G6 Missionsschiff-Karten und G7 Anflugentscheidung

### Befund, der den Zuschnitt bestimmt

Schritt B verlangte „die Karte wird zur einzigen Quelle, die Einzelfelder werden Lese-Projektion". Das trägt der Code nicht, und zwar aus einem fachlichen Grund:

- `_get_mission_dropship_card_entries` und `_build_mission_drop_cards_snapshot` legen zuerst die Einzelfelder über die Karte des ausgewählten Schiffs und danach die laufende Absetzfolge (`_merge_active_drop_sequence_into_cards`).
- Solange eine Absetzfolge für das ausgewählte Schiff läuft, auch im gelandeten Zustand, gewinnt also die Absetzfolge bei LZ, Winkel, „angefordert", „bereitgestellt", Passagierzahl, Zustand und Fortschritt.
- Die Einzelfelder `_lz_position`, `_has_lz_position`, `_current_approach_*`, `_current_arrival_mode`, `_drop_ship_requested`, `_drop_ship_staged` halten in dieser Zeit die Wahl für den **nächsten** Flug. Die Karte zeigt den **laufenden** Flug.

Das erklärt die Auffälligkeit „Karte bleibt NW, Feld zeigt SE". Die Kartenform kann beides nicht gleichzeitig tragen. Eine reine Lese-Projektion würde die Wahl für den nächsten Flug verlieren, oder sie bräuchte neue Kartenschlüssel und damit ein neues Draht- und Speicherformat. Das ist laut Vorgängertask ausdrücklich kein Ziel.

**Folge:** G7 ist keine eigene Gruppe. Die vier Anflugfelder gehören mit LZ und Anforderung zum Teil „nächster Flug" des ausgewählten Schiffs.

### Zustandsbesitz

`MissionDropshipCardsState` hält eine Quelle je Angabe:

- `cards`: Kartenliste. Für nicht ausgewählte Schiffe die einzige Quelle.
- Für das ausgewählte Schiff drei benannte Teile: Identität, Flugstand, nächster Flug. Die Karte des ausgewählten Schiffs in `cards` ist der zuletzt abgelegte Stand.
- Schiffsübergreifend: Abklingzeit, Merker „Live-Start verbraucht".

Die Kartenprojektion (`_get_mission_dropship_card_entries`, `_write_current_mission_dropship_state_to_card`, `_merge_active_drop_sequence_into_cards`, Sanitierer) bleibt am Controller, weil sie Absetzfolge und Transportplanung braucht. Die Ablagepunkte `_store_selected_mission_dropship_plan` und `_store_active_drop_sequence_card` bleiben an ihren heutigen Stellen. 21 Schreiber verlassen sich auf das spätere Ablegen.

**Bleibt bewusst am Controller:** `_is_lz_placement_armed`, `_lz_placement_craft_id` (Eingabe).

### Umstellung, Schritt für Schritt

Deklaration: Die 26 Felder werden Properties auf `_cards` (typisiert als `MISSION_DROPSHIP_CARDS_STATE`). Getter liefert das Owner-Feld, Setter ruft das passende Command. Die Typen müssen gleich bleiben, weil `transport_checkpoint.validate_data` `typeof(owner.get(field))` vergleicht. `_mission_drop_cards` braucht einen Getter mit Referenz, weil `polisa_actual_station_collision_verifier` auf der geholten Liste `.clear()` aufruft.

Feldname im Controller und Feld im Owner:

| Controller | Owner |
|---|---|
| `_mission_drop_cards`, `_mission_drop_craft_id` | `cards`, `craft_id` |
| `_mission_drop_source`, `_display_name`, `_title_text`, `_texture_path`, `_pilot_text`, `_pilot_unit_id`, `_pilot_display_name`, `_pilot_portrait_path` | gleicher Name ohne `_mission_drop_` |
| `_mission_drop_state`, `_status_line`, `_progress`, `_eta_seconds`, `_passenger_count`, `_return_requested` | gleicher Name ohne `_mission_drop_` |
| `_has_lz_position`, `_lz_position` | `has_lz`, `lz_position` |
| `_drop_ship_requested`, `_drop_ship_staged` | `requested`, `staged` |
| `_current_approach_index`, `_current_approach_style`, `_current_approach_path`, `_current_arrival_mode` | `approach_index`, `approach_style`, `approach_path`, `arrival_mode` |
| `_drop_ship_cooldown_remaining`, `_live_drop_bootstrap_consumed` | `cooldown_remaining`, `live_drop_bootstrap_consumed` |

Schreibstellen (Zeilennummern des unveränderten Controllers):

| Stelle | Heute | Command |
|---|---|---|
| `set_planning_state` 1503–1553 | 24 Zuweisungen | `apply_planning_next_flight(planning_state, winkel_index)`, `apply_planning_identity_and_status(planning_state)`. Der Winkelindex ist `APPROACH_ANGLES.find(...)` des groß geschriebenen Werts, sonst -1 |
| `apply_meta_transport_planning_delta` 1671–1702 | 16 Zuweisungen | `set_staged(...)` wenn der Schlüssel da ist, dann `apply_planning_identity_and_status(delta)` |
| `_apply_mission_dropship_card_selection` 12829–12874 | 31 Zuweisungen | `load_identity_and_status_from_card(card)`, danach `card_count` wie heute bestimmen, dann `load_next_flight_from_card(card, card_count > 1, winkel_index, APPROACH_ANGLES.find("NW"), _coerce_vector2_value(...))`. Der Passagierabgleich am Ende bleibt und nutzt `set_passenger_count` |
| `_load_approach_choice_from_selected_card` 36015–36018 | 4 | `load_approach_choice_from_stored_card(card, winkel_index)` |
| 2955–2956, 3907–3908 | Position und „gesetzt" | `set_lz(position)` |
| 2962–2963 | LZ verwerfen | `clear_lz()` |
| 995, 34647 | nur Position | `move_lz(position)` |
| 2958, 4117 / 4078 / 4091 / 4104 | Anflugwahl | `set_approach_index`, `set_approach_style`, `set_approach_path`, `set_arrival_mode` |
| 4265–4266 | bereitgestellt, kein Rückflug | `stage_for_drop()` |
| 4268, 4276, 4279, 12818, 35593 | angefordert | `set_requested(...)` |
| 32997, 33018 | bereitgestellt | `set_staged(true)` |
| 15676–15681 | Rückflug beginnt | `begin_return(rueckflugziel)` |
| 33393–33396, 33588–33593 | Abflugphase | `begin_outbound(...)`. Bei 33588 liegt `_drop_seq.set_phase(OUTBOUND)` zwischen den Zuweisungen und der Fortschritt wird danach berechnet. Dort Einzel-Commands in der heutigen Reihenfolge verwenden |
| 33173–33177, 33419–33423 | Abflug beendet | `finish_return(rueckflugziel, 0.0)` bzw. `100.0` |
| 33626–33627 | Übergabe an die Karte | `end_request()` |
| 14714–14717, 36088–36091 | Pilot | `set_pilot(id, name, portrait, text)` |
| 35652 | Ortsbesuch beendet | `reset_after_visit_retire()` |
| 14690, 35802, 35855 | Karte entfernen | `remove_card(id)` |
| 35804–35806, 35857 | Auswahl nach Ausmustern | `clear_selection_after_retire()` |
| 1078, 2724 | Abklingzeit | `advance_cooldown(delta)` |
| 33159, 33407 | Abklingzeit starten | `start_cooldown(sekunden)` |
| übrige `_mission_drop_progress =`, `_passenger_count =`, `_state =`, `_live_drop_bootstrap_consumed =`, `_mission_drop_cards =` | einzeln | `set_progress`, `set_passenger_count`, `set_state`, `set_live_drop_bootstrap_consumed`, `replace_cards` |

Lesestellen: alle übrigen Vorkommen der 26 Namen im Controller auf `_cards.<feld>` umstellen, wie in `patch_g10_g11.py` (`reads`). In den Tickfunktionen einmal `var cards: MISSION_DROPSHIP_CARDS_STATE = _cards` holen, wie R2b es mit `dseq` tut.

Schlussprüfung wie in den vorhandenen Skripten: kein direkter Schreibzugriff auf `_cards.<feld>`, kein alter Name außerhalb der Properties.

### Zusätzlich zu klären (eigener Commit nach der Verlagerung)

1. **Export ist heute vom Lesen abhängig.** `mca_r2c_dropship_cards_verifier` meldet `export_changes_after_get_planning_state=true`, weil `get_planning_state` die Karten ablegt. Vorschlag: `export_transport_checkpoint` legt vor dem Erfassen selbst ab (`_store_selected_mission_dropship_plan`, `_store_active_drop_sequence_card`). Dann ändert das Lesen des Planungsstands den Export nicht mehr. Das Ablegen in `get_planning_state` bleibt, weil sich Schreiber darauf verlassen. Vorher prüfen, ob `transport_checkpoint_verifier` einen veralteten Stand absichtlich erwartet (`transport_selected_identity_invalid`).
2. **Winkelwahl bei gelandetem Schiff.** Entscheidung des Users nötig: Soll die Karte während der laufenden Absetzfolge den Winkel des laufenden Flugs zeigen (heute) oder die neue Wahl? Die Probe `mca_r2c_approach_continue_probe` bleibt bis dahin rot. Nicht ohne Rückfrage ändern.

## Nicht-Ziele

- Kein neues Draht- oder Speicherformat. Kartenform, `transport_checkpoint.FIELDS` und der Dropship-Snapshot bleiben.
- Keine Verhaltensänderung in G8 bis G11 und in der Verlagerung von G6.
- Kein Umbau von CombatLoopDriver, Geländeansicht oder Meta-Layer.
- G12 bis G18 bleiben laut Matrix am Szeneneinstieg.
- Der Controllerpfad unter `scripts/tests/` bleibt.

## Relevante Verträge und Dokumente

`AGENTS.md`, `docs/ARCHITECTURE.md`, `docs/CODEX_RULES.md`, `docs/dev/runtime_script_layout_contract.md`, `docs/dev/multiplayer_world_runtime_contract.md`, die drei Vorgängerdateien oben, `docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_R2B_PATCHPLAN_2026_12_01.md` (Form des Tickzugriffs).

## Akzeptanzkriterien

- Je Gruppe: Die Felder sind im Controller nur noch Properties. Kein direkter Schreibzugriff am Owner vorbei (Schlussprüfung des Skripts, zusätzlich `git grep`).
- `controller_api_surface_verifier` bleibt bei 2272/0.
- `mca_g6_g11_owner_units_verifier` ist grün.
- Alle Prüfer aus `prueferliste.txt` haben nachher dasselbe Ergebnis wie in `sum_vorher.txt`. Vorher rote Prüfer bleiben gleich rot und zählen nicht als Beleg.
- Für G6 zusätzlich: Datei-Continue (`anflugwahl_continue_20261201_verifier`, `pilot_choice_continue_20261130_verifier`), ENet-Quittung (`flight_command_ack_enet_verifier`, `mca_g1_client_ack_verifier`), `mca_r2c_dropship_cards_verifier`.
- Nachweis je Extraktion als Tabellenzeile in `MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md` (Form wie Runde 1 und 2), Matrix und `docs/IMPLEMENTATION_STATUS.md` aktualisiert.

## Betroffene Dateien

`scripts/tests/mission_tactical_sandbox_controller.gd`, die fünf Owner-Dateien, `scripts/tests/mca_g6_g11_owner_units_verifier.gd`, neue Verhaltensprüfer je Gruppe nach Bedarf, die Doku oben. `transport_checkpoint.gd` und `meta_layer_flow.gd` nur lesend prüfen.

## Lokale Prüfung

Immer nur ein Godot-Prozess. `run_godot.sh` nimmt dafür eine Sperre und legt je Lauf ein leeres Profil an, damit keine Spielstände des Users berührt werden.

```bash
bash docs/tasks/mca_g6_g11_uebergabe/run_godot.sh "$(pwd)" res://scripts/tests/mca_g6_g11_owner_units_verifier.gd 300
```

```bash
bash docs/tasks/mca_g6_g11_uebergabe/batch.sh nachher_g8 docs/tasks/mca_g6_g11_uebergabe/prueferliste.txt
```

Der Stapel schreibt `sum_<name>.txt` neben das Skript. Die ganze Liste braucht über eine Stunde. Während eines Stapels den Controller nicht ändern, sonst mischen sich Stände.

## Vorher-Werte (01.12.2026, `main` `0d9212b46`, Controller unverändert)

Vollständig in `docs/tasks/mca_g6_g11_uebergabe/sum_vorher.txt`. 59 Prüfer, 39 grün, 20 nicht grün. Maßstab für „nachher" ist Gleichheit mit dieser Liste, nicht „alles grün".

**Grün und als Beleg brauchbar (Auswahl):** `controller_api_surface` 2272/0, `mca_r2c_dropship_cards` 43/0, `transport_checkpoint` 66/0, `mca_r2a` 26/0, `mca_r2b` 20/0, `mca_g2` 21/0, `mca_g3` 30/0, `flight_command_ack_enet` 39/0, `anflugwahl_continue` 55/0, `mission_ship_flight_h_probe` 82/0, `mission_dropship_reland_probe` 69/0, `air_fuel` 183/0, `air_sortie_checkpoint` 249/0, `air_arrival_circle` 166/0, `pilot_aboard_save` 53/0, `pilot_choice_continue` 66/0, `tanker_emergency_ui` 124/0, `mission_hud_o10` 298/0, `stable_mission_lifecycle_checkpoint` 27/0, `order_execution_tick` 16/0, `suppression_combat` 203/0, `task_417` 17/0, `task_419` 19/0, `task_420` 17/0, `task_468` 23/0, `task_432` 34/0, `hud_architecture_20261106_active_order_readout` 46/0, `bugfix_mission_right_click_order_flow` 21/0.

**Schon vorher nicht grün:**

| Prüfer | Vorher | Bemerkung |
|---|---|---|
| `mca_g1_client_ack_verifier` | 32/7 | dokumentiert war 39/0; einzeln wiederholen, bevor er als Beleg zählt |
| `mca_r2c_approach_continue_probe` | rot | Winkelwahl, siehe G6 Punkt 2 |
| `bugfix_dropship_mission_flow_verifier` | rot | stillgelegter Altprüfer, verweist auf `run_task_1145_player_flow_regression_gate.ps1`; aus der Liste nehmen |
| `bugfix_mission_multi_dropship_cards` | 41/20 | zweites Schiff startet in der Testszene nicht |
| `polisa_actual_station_collision_verifier` | 10 Fehler | |
| `mission_drop_refusal_message_verifier` | 66/2 | erwartet noch das Hochladen in der Heimatbasis |
| `campaign_active_mission_continue_verifier` | 87/2 | wie oben |
| `task_110` 42/26, `task_418` 16/3, `task_422` 20/1, `task_462` 14/6, `task_463` 17/4, `task_465` 28/5, `task_466` 18/4, `task_467` 12/2, `task_473` 23/1 | rot | ältere Trupp-Prüfer; für G10/G11 nur als „gleich rot" verwendbar |
| `campaign_craft_loss_crew_verifier`, `campaign_casualty_departure_verifier` | Zeitgrenze 900 s | hängen; für G8 fehlt damit ein grüner Abflug-Prüfer außer `tanker_emergency_ui` und `campaign_casualty_final_fix` |
| `cpu_hud_r8_20261108_waypoint_verifier` | Zeitgrenze 900 s | Übersetzungsfehler in einem abhängigen Skript |
| `playtest_20261105_move_after_autodefend_verifier` | Abbruch nach 1 s | startet nicht |

Die Prüfer mit Zeitgrenze kosten je 15 Minuten. Für die Nachher-Läufe aus `prueferliste.txt` nehmen oder die Zeitgrenze in `batch.sh` senken.

Während des Laufs wurde zwischen 21:29 und 21:35 Uhr zusätzlich eine Windows-Exe aus dem Hauptordner gebaut und kurz gestartet. Der Bau lief in derselben Sperre, also nicht gleichzeitig mit einem Prüfer; der Starttest (18 s) lief parallel zu einem Prüfer.

## Risiken / offene Punkte

- Die Umstellskripte sind nur textlich geprüft. Der erste Godot-Lauf nach dem Anwenden kann Übersetzungsfehler zeigen (Typen der Command-Argumente, Konstantenausdruck in G8).
- G6 berührt die Landung, den Rückflug und den Client-Snapshot. Fehler dort treffen den Kern des Spielflusses. Deshalb zuletzt und mit der vollen Liste.
- Ein laufender Einsatz kann auf einem alten Speicherstand beruhen. Alte Spielstände dürfen verfallen, die Test-Spielstände der Prüfer müssen laden.
- `mca_g1_client_ack_verifier` war im Vorher-Lauf rot (32/7, viele Skriptfehlermeldungen), dokumentiert ist 39/0. Vor G6 einzeln wiederholen und klären, ob ein zweiter Godot-Prozess den ENet-Port belegt hatte.
- `bugfix_mission_multi_dropship_cards` (zweites Schiff startet in der Testszene nicht) und `mca_r2c_approach_continue_probe` sind vorbestehend rot.
- Parallele Arbeit am Controller in anderen Zweigen macht Zeilennummern und Trefferzahlen der Skripte ungültig. Die Skripte brechen dann mit der betroffenen Ersetzung ab.

## Ausführung G8

G8 umgesetzt; Vergleich `sum_nachher_g8.txt`: 56 Prüfer stimmen in Ergebnissen mit dem Vorherlauf überein, außer `mca_g1_client_ack` (vorher 32/7, nachher 39/0, Ursache unklar). Drei vorbestehende 900-s-Hänger wurden auf Nutzerhinweis ausgelassen; kein Nachherbeleg. `tanker_emergency_ui` 124/0 und `campaign_casualty_final_fix` bestanden, API 2272/0, Owner 57/0.

Für G9 wurde `playtest_direct_unit_control_verifier` gefunden. Vorher 100/101: Multiplayer-Hinweismeldung vorbestehend rot; Bewegung, Ankunft und Rückkehr in den Trupp bestanden.

Nutzerentscheidung: Während einer laufenden Absetzfolge zeigt die Karte den Winkel des laufenden Flugs.

## Ausführung G9

G9 umgesetzt. Einzelsteuerung vorher/nachher 100/101 mit gleichem vorbestehendem Multiplayer-Hinweisfehler; alle sonstigen Vergleichszähler gleich bis auf ACK 32/7 → 39/0. Drei vorbestehende Timeouts ausgelassen. Ergebnisse: `sum_nachher_g9.txt`.

## Endstand 02.12.2026

G6/G7, G8, G9, G10 und G11 verlagert. Die G11-Reviewkorrektur führt drei zuvor indirekte Dictionary-Änderungen über `set_phase`; die G6-Ausmusterung läuft über einen Owner-Command. Ergebnisliste: `sum_endstand_g6.txt`; ergänzter Owner-Verifier 59/0. 56 Prüfer gegen Vorher: gleiche Ergebniszähler, mit Ausnahme von `mca_g1_client_ack` 32/7 → 39/0. Einzelsteuerung 100/101 → 101/101. Drei vorbestehende Timeouts wurden auf Nutzerhinweis ausgelassen und sind nicht nachher belegt.

Die im Auftrag nur zu klärende Exportfrage bleibt offen: Vor dem Capture abzulegen kann eine ungültige Pilotenidentität überdecken und bei fehlgeschlagenem Export den Livezustand verändern; `get_planning_state` aktualisiert zusätzlich Fortschritt. Der sichere Vorschlag erfordert weitere Tests und voraussichtlich eine Änderung an `transport_checkpoint.gd`, die dieser Auftrag nur lesend erlaubt. G11-Hotpath-Performance nicht separat gemessen. Die Polisa-Ausmusterungsprobe zeigt unverändert elf Scriptfehler trotz 37/0.
