# Runtime Script Layout Contract

## Zweck
Dieser Contract klaert die aktuelle Ordnergrenze fuer autoritative Runtime-, Mission- und Tactical-Skripte. Er verhindert, dass der leere Ordner `scripts/simulation/` als neue Wahrheit missverstanden wird.

## Entscheidung
`scripts/core/` bleibt kurzfristig und bis zu einem eigenen Migrations-Task der definierte Runtime-Kernpfad.

Eine mechanische Verschiebung nach `scripts/simulation/` findet in TASK_498 bewusst nicht statt. Godot-Szenen, Preloads und Tests referenzieren viele konkrete `res://`-Pfade; ein Pfadumzug waere ein breiter Refactor ohne Gameplay-Nutzen.

## Aktuelles Inventar
- `scripts/core/`: autoritative Runtime-Kernskripte wie `simulation_root.gd`, `damage_model.gd`, `objective_status.gd`, `respawn_manager.gd`, `event_router.gd`, `update_manager.gd`, LOS/Fog-of-War und Waffenlesedaten.
- `scripts/mission/`: mission-scope Contracts, Adapter und Bridges. Diese duerfen Mission-Payloads normalisieren, Commands/Effects bauen und Visual-/Input-Grenzen kapseln, aber keine zweite Gameplay-Wahrheit neben `SimulationRoot` erzeugen.
- `scripts/tactical/`: taktische Resolver, Controller und UI-/Visual-Adapter fuer Fireteam-Execution, Movement, Security, Combat-Entscheidung, Kommunikation und Overlays. Tactical-Code darf Command-Dictionaries und Snapshots bauen; autoritative Mutationen laufen weiter ueber `SimulationRoot`.
- `scripts/tests/`: Verifier, Harnesses und historisch gewachsene Szenen-Driver. Produktiv genutzte Komponenten duerfen dort nur als Legacy-Bridge verbleiben, bis ein kleiner Extraction-Task sie nach `scripts/mission/` oder `scripts/tactical/` verschiebt.
- `scripts/simulation/`: inaktiver, reservierter Pfad. Keine neuen produktiven Skripte hier ablegen, solange kein eigener Migration-Task die Pfadstrategie samt Kompatibilitaet festlegt.

## Schreibregeln fuer neue Tasks
- Autoritative State-Mutationen, Command-/Effect-Commit und globale Runtime-Kernlogik: `scripts/core/`.
- Mission-Setup, Mission-Snapshot-Vertraege, Dropship-/Briefing-/Result-Adapter und Mission-Input-Gates: `scripts/mission/`.
- Fireteam-, Enemy-, Movement-, Cover-, Contact-, Communication- und Order-Resolver: `scripts/tactical/`.
- Headless-Verifier, Harnesses und reine Test-Szenen-Helfer: `scripts/tests/`.
- Neue produktive Skripte duerfen nicht in `scripts/tests/` oder `scripts/simulation/` landen, ausser die zugehoerige Task-Datei begruendet die Ausnahme explizit.

## Migration-Regeln
Eine spaetere Migration nach `scripts/simulation/` braucht einen eigenen Task und muss mindestens enthalten:
- Inventar aller `res://scripts/core/...`-Referenzen in Szenen, Skripten, Tests und Doku.
- Kompatibilitaetsstrategie fuer bestehende Godot-Preloads und Szenenressourcen.
- Headless-Import/Compile und relevante Runtime-Regressionen.
- Kein gleichzeitiges Verhalten-Refactoring.

Bis dahin gilt: Ordnernamen sind Organisation, nicht Gameplay-Wahrheit. Die Wahrheit bleibt bei `SimulationRoot`, Runtime-Komponenten, Registries und den dokumentierten Contracts.

## Interaktionsautorität · Reviewabschluss 13.11.2026

`scripts/mission/mission_network_interaction_authority.gd` kapselt die
hostseitige Bindungsauflösung, die exklusive Pending-Use-Belegung und deren
Bedienzeit-/Abbruchlebenszyklus. Der CombatDriver besitzt genau eine Instanz;
seine bisherigen Signal-/Preflight- und Snapshot-Einstiegspunkte delegieren.
Die Komponente hält nur eine schwache Referenz auf den vorhandenen Driver.
Unit-/Marker-/Gate-/Completion-Fakten liest sie dort beziehungsweise bei den
bisherigen Registries; Ergebnisse gehen durch den bestehenden
`update_mission_interaction_runtime_progress`-Commit. Keine zweite Unit- oder
Missionswahrheit, keine zusätzliche Queue und kein SceneTree-Scan.

Die vorhandenen echten ENet-/Stations-/Paralleltrupp-/Türprüfungen sichern die
kompatible Schnittstelle. Ein Dateiumzug des gesamten Drivers gehört nicht zu
dieser klar abgegrenzten Extraction.

## Missionscontroller-Aufteilung · Runde 1 (01.12.2026)

Drei Zustandsgruppen haben den produktiven Missionscontroller (`scripts/tests/mission_tactical_sandbox_controller.gd`, Szeneneinstieg bleibt) verlassen. Jeder Owner ist ein `RefCounted` unter `scripts/mission/`, wird vom Controller einmal je Instanz erzeugt und kennt weder Controller noch Nodes:

- `MissionNetworkCommandReceipts` (`mission_network_command_receipts.gd`): ausstehende Client-Befehle für Missionsschiffe und Trupps, Hostquittung, kurzlebige Rückmeldung, command_id-Zähler. Bestätigter Zustand bleibt beim Host.
- `TransportNextDropChoice` (`transport_next_drop_choice.gd`): Wahl je Schiff, ob der Pilot bei der nächsten Absetzung an Bord bleibt. Getrennt von der aktuellen Besatzung; der Transport-Checkpoint liest und schreibt sie weiter unter dem Feldnamen `_pilot_stays_aboard_by_craft`.
- `PolisaStationServiceLedger` (`polisa_station_service_ledger.gd`): Idempotenz- und Dienstbelege der Polisa-Stationsshuttles, gebunden an die Instanz-ID des Controllers.

- Runde 2a (01.12.2026): `MissionTransportState` (`mission_transport_state.gd`) besitzt die Transportplanung im Einsatz: an Bord/abgesetzt je Person, Absetzpositionen, Truppflags nach der Landung, Landeplätze je Schiff, laufende Einstiegs- und Extraktionsvorgänge. Er setzt weder Actor-Meta noch Effekte; die bestätigte Präsenz bleibt bei `SimulationRoot`. `TransportNextDropChoice` ist dort als `next_drop_choice` eingehängt.

- Runde 2b (01.12.2026): `MissionDropSequenceState` (`mission_drop_sequence_state.gd`) besitzt die aktive Absetzsequenz und die geparkten Sequenzen je Schiff (Phase, Einheiten, Position/Timer, Hex-Aufnahme, Ankunftsmodus, an Bord in der Sequenz). Der Controller orchestriert den Tick über eine typisierte Referenz; Zustandswechsel laufen über Commands.

Kompatibilitäts-Properties am Controller halten keinen eigenen Speicher. Weitere Gruppen und ihre Reihenfolge stehen in der Matrix von `docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md`.
