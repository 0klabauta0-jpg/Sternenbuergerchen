# RF-S1 · Turmschuetzensitz in der Personal-/Transportlaufzeit fuehren (30.11.2026)

Branch `task/rf-s1-turmschuetze-20261130`, Basis 5cf155cba (main cbc63dc49 + Doku). Auftrag: `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md`, Paket S1.

## Ziel / Problem
`homebase_screen.gd::_gunner_by_craft` hielt die Belegung craft_id -> unit_id. Der Basis-Checkpoint (`BasePersonnelRuntime._checkpoint_transport_context`) fragte dafuer beim Export den Bildschirm (`get_checkpoint_gunner_id`), der Adapter schrieb sie beim Laden per `restore_checkpoint_gunner` zurueck in den Bildschirm. Gameplay-Zustand lag damit in einem UI-Skript, der Export war ohne Bildschirm nicht moeglich.

## Ursache / Sinnhaftigkeit
Der Sitz wurde am 28.11. (Paket RE) als Sitzungsfeld im Bildschirm eingefuehrt und spaeter nur an den Checkpoint angehaengt. Owner der Zuordnung Person - Sitz - Schiff wird `BasePersonnelRuntime` (besitzt Basispositionen, Bordgruppen und den Basis-Checkpoint samt Transportzeugnis). UI ist nicht die Wahrheit (AGENTS.md Abschnitt 1).

## Umfang
- `BasePersonnelRuntime`: Feld `_gunner_by_craft`; Commands `assign_gunner(craft_id, unit_id) -> {ok, reason, message, unchanged}`, `release_gunner(craft_id)`, `release_gunner_units(unit_ids)` (Austritt); Projektion `get_gunner_id(craft_id)`; Checkpoint `get_checkpoint_gunner_id` / `restore_checkpoint_gunner`. Export im Transportzeugnis aus dem eigenen Zustand; die Payload-Pruefung (Person im Trupp-Payload, nicht Pilot) laeuft ueber die vorhandenen Payload-Leser, fehlen sie, gilt der beim Schreiben validierte Owner-Zustand.
- Validierung in `assign_gunner`: Schiff hat Turmplatz (Seat-Layout aus `ship_detail_panel.seat_layout`, Definition ueber `_flow._find_homebase_aircraft_definition`), Person nicht Pilot, Person im Payload des Schiffs, nicht schon Turmschuetze eines anderen Schiffs, Platz frei (Besetzer, der nicht mehr im Payload steht, gibt ihn frei).
- Bildschirm: `_gunner_by_craft` entfernt; sendet `assign_gunner`/`release_gunner`/`release_gunner_units` und liest `get_gunner_id` (Anzeige-Filter `_gunner_id_for_craft` bleibt). `get_checkpoint_gunner_id`/`restore_checkpoint_gunner` bleiben als duenne Delegation (Aufrufer: `gunner_checkpoint_20261128_verifier`).
- Adapter: Wegwerf-Kandidat (Preflight) und echtes Laden stellen den Sitz ueber `base.restore_checkpoint_gunner` her; Attrappenfeld `gunners` und Stub `get_checkpoint_gunner_id` am Kandidaten entfallen. Fehlt das Feld (alter Stand), wird der Platz explizit geleert.
- Ohne BasePersonnelRuntime (`_board_person` mit `runtime == null`): Turmschuetzenplatz wird mit `no_personnel_runtime` und klarer Meldung abgelehnt; keine zweite Wahrheit im Bildschirm.

## Nicht-Ziele
Trupp-Payload und Pilot-Zuordnung bleiben beim Bildschirm/Flow (Folgepunkt). Keine Layout-/Textaenderung, keine Schusslogik fuer Turmschuetzen, keine Checkpoint-Schemaaenderung (Feld `gunner` bleibt additiv, 4 statt 3 Felder).

## Contracts / Dokumente
`docs/ARCHITECTURE.md` (BasePersonnelRuntime), `docs/CODEX_RULES.md`, Auftrag Abschnitt 4 und S1; Checkpointformat: `hex_checkpoint_transaction.gd` (Feld `gunner`) und `campaign_checkpoint_store.gd` unveraendert.

## Pflichttabelle
| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher -> nachher | Was verlaesst den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| S1 Turmschuetzensitz | Person auf Turmplatz eines Heimatschiffs setzen/wechseln/freigeben, Austritt aus dem Payload, Speichern/Laden | `HomebaseScreen._gunner_by_craft` -> `BasePersonnelRuntime._gunner_by_craft` | keiner – der Zustand verlaesst den HomebaseScreen (`_gunner_by_craft`) in BasePersonnelRuntime | Bildschirm sendet `assign_gunner`/`release_*`, liest `get_gunner_id`; Runtime liest Pilot und Payload ueber die Bildschirm-Leser (`_get_assigned_pilot_id`, Payload-Fireteams) und die Schiffsdefinition ueber den Flow | `gunner_owner_rf_s1_verifier`, `gunner_checkpoint_20261128_verifier`, `flugdeck_rest_20261127_verifier` |

## Akzeptanzkriterien
- Besetzen, Wechsel, Freigabe, anderweitig zugeteilte Person, Austritt, alter Stand ohne Feld, Speichern/Laden mit belegtem Platz bestehen.
- Der Owner exportiert und stellt den Platz ohne HomebaseScreen wieder her (`gunner_owner_rf_s1_verifier`).
- Im Bildschirm gibt es keine eigene Belegungskopie mehr.

## Betroffene Dateien
`scripts/core/base_personnel_runtime.gd`, `scripts/meta/homebase_screen.gd` (nur Turmschuetzenstellen), `scripts/meta/singleplayer_runtime_adapter.gd` (nur Gunner-Wiederherstellung), neu `scripts/tests/gunner_owner_rf_s1_verifier.gd`.

## Lokale Pruefung (Schlusszeilen)
Vorher (Basis 5cf155cba) / nachher: siehe unten.

| Test | Vorher (Basis 5cf155cba) | Nachher |
|---|---|---|
| `gunner_owner_rf_s1_verifier` (neu, Owner ohne HomebaseScreen) | n/a | `GUNNER_OWNER_RF_S1 checks=21 failures=0 passed=21` |
| `gunner_checkpoint_20261128_verifier` | `GUNNER_CHECKPOINT checks=23 failures=0 passed=23` | `GUNNER_CHECKPOINT checks=23 failures=0 passed=23` |
| `flugdeck_rest_20261127_verifier` | `FLUGDECK_REST checks=24 failures=0` | `FLUGDECK_REST checks=24 failures=0` |
| `flugdeck_layout_v2_verifier` | `FLUGDECK_LAYOUT_V2 passed=150 failed=0` | `FLUGDECK_LAYOUT_V2 passed=150 failed=0` |
| `air_defense_engagement_verifier` | `AIR_DEFENSE_ENGAGEMENT passed=39 failed=0` | `AIR_DEFENSE_ENGAGEMENT passed=39 failed=0` |
| `campaign_craft_loss_crew_verifier` | Zeitueberschreitung nach 300 s ohne Schlusszeile (exit 124) | gleiches Verhalten, ohne Schlusszeile (vorbestehend, unabhaengig) |

Die `SCRIPT ERROR`-Zeilen (fehlende SVG-/Font-Importe im Worktree) sind vor und nach der Aenderung identisch.

## Risiken / offene Punkte
- Trupp-Payload und Pilot bleiben im Bildschirm/Flow; der Owner liest sie ueber die Bildschirm-Leser (Folgepunkt: Transportzustand in den Owner).
- Ohne BasePersonnelRuntime ist ein Turmschuetzenplatz nicht belegbar (bewusst, Meldung `no_personnel_runtime`).
- `assign_gunner` verlangt Payload-Mitgliedschaft; schlaegt das nach dem Einsteigen fehl, sitzt die Person als Passagier und der Befehl meldet die Ablehnung.
- Der Screen-Pfad (Ablegen per `board_person`) ist durch `flugdeck_rest` und `gunner_checkpoint` abgedeckt; die Owner-Semantik (Wechsel, Austritt, anderes Schiff) nur im Owner-Test.
