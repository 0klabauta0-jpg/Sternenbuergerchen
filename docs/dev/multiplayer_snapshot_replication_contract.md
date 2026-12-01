# Multiplayer Snapshot Replication Contract

## Zweck
Der Multiplayer-Snapshot-Pfad ist eine reine Server-zu-Client-Spiegelung. Clients rendern/interpolieren empfangene Daten, setzen aber keine Gameplay-Wahrheit und enqueuen keine Commands oder Effects aus Snapshot-Anwendung.

## Zentrale Komponente
`scripts/multiplayer/multiplayer_snapshot_contract.gd` normalisiert das V1-Schema. `SimulationRoot` baut Snapshots ueber diesen Contract und wendet Remote-Snapshots mit Tick-Guard und Debug-Zaehlern an.

## Snapshot-Schema V1
Pflichtfelder:
- `schema_version`: aktuell `1`
- `snapshot_type`: `state`
- `transfer_mode`: `unreliable` (Chunk-Reihenfolge wird ueber `tick` und `chunk_index` selbst aufgeloest)
- `tick`
- `units`
- `vital_updates`
- `objective`
- `dropship`
- `contacts`
- `mission_result`

Unit-Felder:
- `unit_id`
- `position`
- `visible`
- `runtime_state`
- `fire_mode`
- `vital_state`
- `health`
- `bleedout_ticks`
- `vital_tick`: autoritativer Tick dieser Vitaldaten; gemeinsame Ordnung mit Reliable-Vital-Deltas.
- `tactical_stance`
- `tactical_stance_revision`
- `fireteam_id`

Anzeige-/Mission-Felder:
- `objective`: Owner, Capture-Fortschritt, Capturing-Team, Contest-State, optional Position/Radius.
- `dropship`: Sichtbarkeit, State, LZ, Position, Zielposition, Fortschritt.
  - Je Schiffskarte (`mission_drop_cards`) werden zusaetzlich `approach_angle`, `approach_style` (vorsichtig/normal/aggressiv), `approach_path` (steil/normal/tief) und `arrival_mode` (land/circle) repliziert (RF-N2, `docs/tasks/RF_N2_FLUGBEFEHLE_2026_11_30.md`). Die drei letzten Felder sind optional: fehlen sie, bleiben sie fehlend (Altstand); ein unbekannter Wert wird mit `AirDefenseApproachPlan.sanitize_*` zum Standardwert. Die Clientquittung eines Schiffsbefehls vergleicht genau diese Karte; der Host bleibt Owner.
- `contacts`: Fireteam, Contact-Unit, Team, Detection-State, letzte bekannte Position, letzter Tick.
- `mission_result`: Ergebnis, Gewinnerteam, Win-Condition, Dauer und optionale Teamstates.

## Transfer-Vertrag
- State-Snapshots: `unreliable` als komprimierte, maximal 1000 Byte grosse Nutzlast-Chunks ueber `SimulationRoot._receive_tick_state_chunk`. Chunks duerfen in beliebiger Reihenfolge eintreffen; der Client setzt nur vollstaendige Ticks zusammen und gibt danach denselben Dictionary-State an `apply_multiplayer_snapshot()` weiter.
- Vital-Deltas: `reliable` ueber `SimulationRoot._receive_vital_state_updates`.
- Mission-Result: `reliable`, bleibt fuer bestehende Combat-Result-RPCs und wird zusaetzlich im Snapshot-Schema gespiegelt.
- Start/Load: `reliable`, bleibt bei der Session-/Lobby-Schicht aus TASK_167.

### Begrenzte Chunk-Reassembly (Review 2, 2026-11-02)
- Teilstaende bleiben auch bei mehreren Ticks Chunk-Versatz zusammensetzbar,
  solange kein neuerer Snapshot angewendet wurde und die Puffergrenzen gelten.
  Chunks mit `tick <= last_applied_tick` werden nicht erneut gepuffert; nach
  erfolgreicher Anwendung werden ueberholte Teilstaende entfernt.
- Maximal 32 unvollstaendige Ticks bleiben gepuffert. Bei Ueberschreitung
  entfallen die kleinsten Ticks zuerst. Ein Teilstand laeuft 1500 ms nach seinem
  ersten Chunk ab; weitere Chunks verlaengern diese Frist nicht. Auch ohne neue
  Pakete prueft der laufende `_process()` den Puffer im Abstand von 250 ms.
- Pro Snapshot gelten maximal 256 Chunks mit je 1000 Byte Nutzlast und maximal
  8 MiB unkomprimierte Daten. Chunk-Anzahl, Raw-Groesse und Kompressionsflag
  muessen innerhalb eines Ticks uebereinstimmen. Der dekodierte Snapshot-Tick
  muss dem Chunk-Header-Tick entsprechen, bevor der State angewendet wird.
- Unvollstaendige, abgelaufene oder verworfene Teilstaende erzeugen keine
  Gameplay-Commands oder Effects. Debugdaten melden pending, expired, evicted
  und stale sowie das Pufferlimit und die Ablaufzeit.

### Transportuebergreifende Vital-Reihenfolge (Review 2026-11-02)
- Jeder neue Unit-Vitalsnapshot und jedes Reliable-Vital-Delta traegt `vital_tick`.
  Die drei Vitalwerte werden gemeinsam angewendet, nur wenn dieser Tick neuer
  als der zuletzt angewendete Vital-Tick derselben Unit ist. Ein gleicher Tick
  ist ein Duplikat. Die Markierung ist Receive-Metadatum, keine Gameplay-Wahrheit.
- Alte Snapshot-Daten ohne `vital_tick` nutzen den umgebenden Snapshot-Tick.
  Reliable-Daten ohne Version duerfen bereits geordnete Vitaldaten nicht ersetzen.
- Ein Snapshot mit aelteren Vitaldaten darf weiterhin neuere Positions-/Runtime-
  Daten tragen. Seine Vitalwerte bleiben auf dem bereits angewendeten Unitstand;
  andere Units haben jeweils ihre eigene Versionsgrenze.
- Positions-only-Snapshots verbrauchen keinen Vital-Tick. Neuere Heilungen und
  Respawns bleiben gueltig. Delta-Dedupe vergleicht Vitalinhalte ohne Tick, damit
  unveraenderte Units nicht jeden Simulationstick ein Reliable-Paket erzeugen.

## Anwendung auf Clients
`SimulationRoot.apply_multiplayer_snapshot()`:
- normalisiert den Snapshot ueber den Contract
- ignoriert Snapshots mit `tick <= last_applied_tick`
- wendet Unit-Snapshots nur auf bekannte Units an
- zaehlt fehlende Units, ohne SceneTree-Vollscan
- wendet Objective-State als Spiegelung an
- enqueued keine Commands oder Effects

Debug:
- `last_applied_tick`
- `apply_count`
- `out_of_order_count`
- `missing_unit_count`
- `last_reject_reason`
- `transfer_contract`
- `get_snapshot_transport_debug_snapshot()`: Chunkzahl, maximale Chunk-Nutzlast, Raw-/Wire-Bytes, Reassembly- und Fehlerzaehler.

## Einbindung bestehender Mission
- `MissionCombatLoopDriver` publiziert Contacts und Mission-Result in den Snapshot-Kontext.
- `MissionTacticalSandboxController` publiziert Dropship-Anzeigezustand in den Snapshot-Kontext.
- `SimulationRoot` bleibt die zentrale Stelle, die den finalen Multiplayer-Snapshot baut.

## Manuelle Pause (01.12.2026)
Waehrend einer Host-Pause stehen die Host-Ticks; es entstehen keine neuen Snapshots.
Der Pausenstand (pausiert, von wem, Revision) laeuft deshalb nicht im Tick-Snapshot,
sondern als eigener zuverlaessiger RPC des Autoloads `WorldPause`
(`_receive_pause_state`, Host -> alle, auch beim Verbinden eines Peers). Clients
setzen damit nur ihre lokale Pause und Anzeige; Client-Anfragen lehnt der Host ab
(`host_only`). Vertrag: `world_pause_contract.md`.

## Nicht enthalten
- Prediction/Rollback
- Interest Management
- dedizierter Server
- Matchmaking
- Client-Autoritaet fuer Position, Combat, Objective oder Dropship
