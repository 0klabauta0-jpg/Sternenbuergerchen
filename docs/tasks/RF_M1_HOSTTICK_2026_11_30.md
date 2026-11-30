# RF M1 · Hostkosten bei mehreren Orten und Teams (Messung)

Branch `task/rf-m1-hosttick-20261130`, Basis 5cf155cba (main cbc63dc49 + Doku). Auftrag: `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md`, Paket M1.

## Ziel / Problem
`SimulationRoot._broadcast_tick_state` läuft am Ende **jedes** Physik-Ticks (60 Hz). Je aktivem Ort baut der Host den Gesamtstand und projiziert, serialisiert, komprimiert und sendet je vertretenem Team. Der bisherige Harness `multiplayer_snapshot_performance_harness.gd` misst nur direktes Build/Apply, der Verifier `shared_team_multimap_enet_verifier.gd` nur Funktion. Gesucht: die komplette Host-Tickzeit im normalen Sendepfad bei einem Ort/einem Team gegenüber zwei Orten/mehreren Teams.

## Umfang und Nicht-Ziele
- Neue Probe `scripts/tests/m1_host_tick_multilocation_probe.gd` (echtes ENet auf localhost, Host + Clients, Session -> WorldRuntime -> echte Missionsszenen; kein direkter Build/Apply-Aufruf).
- Standardmäßig inaktiver Messhaken in `simulation_root.gd` (`host_tick_probe_enabled`). Aus: eine Bool-Prüfung je Hakenstelle, keine Zeitmessung, keine Allokation.
- Nicht-Ziele: Senderate, Gruppierung nach Team, Sichttrennung, READY-Grenzen, zuverlässige Vitaldaten und Rejoin bleiben unverändert. Projektionsdatei, `multiplayer_snapshot_contract.gd`, Manifest/Session/WorldRuntime/Lobby wurden nicht angefasst.

## Methode
- Szenarien (je ein Godot-Prozess, `-- scenario=A|B|C seconds=20 warmup=5 primary=<map> secondary=<map>`):
  - **A** ein Ort, ein Team: Host + 1 Client, Modus `coop`, 1 Empfänger je Ort.
  - **C** ein Ort, zwei Teams: Host + 2 Clients (alpha/bravo), 2 Empfänger, 2 Projektionen je Tick (Zerlegungsszenario).
  - **B** zwei Orte, zwei Teams: wie C, zusätzlich `open_location(secondary)` für alle Teams; beide Roots tickten für 2 Empfänger/2 Teams.
- Karten: `fireteam_command_drill_24x24` (9 Einheiten) und `frontier_workyard_24x20` (9 Einheiten). Einheiten stehen im Leerlauf (keine Befehle); der Zustand ist über Läufe gleich.
- Messfenster: 5 s Warmup (Terrain-/Sichtjobs, Erstsnapshots), danach 20 s. Gemessen wird am Ende des Ticks jedes Host-Roots (`_physics_process` bis nach `tick_processed`), je Physikframe über alle Roots summiert. Teilanteile im Hook: Rohstand, Sichtkontext, `project_state`, Terrain-Fog-Anhang, Serialisierung+Kompression, Chunk-Versand (RPC), Vitaldaten.
- Client: je Client-Root vollständig angewendete Snapshots (`multiplayer_snapshot_applied`), Deltas von `get_snapshot_transport_debug_snapshot()` (verfallen, verdrängt, veraltet, Reassembly-Fehler, ausstehend am Ende).
- Mikrobenchmark am selben Live-Stand nach dem Fenster (200 Wiederholungen): Rohstand, Sichtkontext, Projektionsprüfung `_context`, `duplicate(true)`, V1-Normalisierung, `project_state` gesamt, `var_to_bytes`, ZSTD.
- Aufruf: `bash run_godot.sh <worktree> res://scripts/tests/m1_host_tick_multilocation_probe.gd 300 -- scenario=B seconds=20 warmup=5` (der Runner setzt `SB_REVIEW2_USER_DIR` nicht; die Probe nutzt den Isolationsguard, daher muss der Aufruf `SB_REVIEW2_USER_DIR=<APPDATA>\Godot\app_userdata\Sternenbuergerchen` setzen. Die Läufe hier gingen über einen Bündel-Wrapper mit demselben isolierten Profil.)
- Budget: `project.godot` setzt keine `physics_ticks_per_second` -> Engine-Standard 60 Hz = **16,67 ms** je Physikframe (Summe aller Roots).

## Lastvermerk und Build
- Debug-Engine (`godot_console.exe --headless`, `OS.is_debug_build()`), GDScript, 16 logische Prozessoren, **alles in einem Prozess** (Host + 2 Clients). Die Host-Tickzeit enthält keine Clientarbeit (Clients ticken nicht), konkurriert aber auf demselben Hauptthread um das Bild.
- Fremde Chats liefen parallel: CPU-Last vor den Läufen 77–93 % (Messreihe 2), 43–74 % (Messreihe 1). Die absoluten Millisekunden sind deshalb eher pessimistisch; Verhältnisse und Anteile sind stabiler.
- Kein Release-Export gemessen.

## Zahlen (Messreihe 2, je Szenario 3 Läufe, 20 s Fenster, Host-Tick = Summe aller Roots je Physikframe)

| Szenario | Orte x Teams / Empfänger | Host-Tick p50 (Median, Spanne) | p95 (Median, Spanne) | max (Median, Spanne) | erreichte Physikrate |
|---|---|---|---|---|---|
| A | 1 x 1 / 1 | 5,74 ms (5,54-7,20) | 12,49 ms (11,84-14,01) | 43,1 ms (37,6-45,4) | 59,9-60,0 /s |
| C | 1 x 2 / 2 | 8,00 ms (7,87-9,00) | 14,41 ms (14,14-16,34) | 55,6 ms (48,9-55,7) | 54,8-59,6 /s |
| B | 2 x 2 / 2 je Ort | 14,87 ms (14,65-19,02) | 22,88 ms (21,26-25,89) | 46,4 ms (45,8-80,4) | 32,0-41,0 /s |

Messreihe 1 (3 Läufe C/B, geringere Fremdlast) bestätigt es: C p95 13,1-17,5 ms, B p95 19,2-25,6 ms, B-Physikrate 35-44 /s.

Anteile am Host-Tick (stabil über alle Läufe, in %):

| Anteil | A | C | B |
|---|---|---|---|
| Rohstand bauen | 8,7 | 6,7 | 7,5 |
| Sichtkontext je Team | 8,2 | 13,8-14,3 | 16,0 |
| `project_state` je Team | 24,0-24,6 | 32,2-32,5 | 33,6-33,9 |
| Terrain-Fog-Anhang | 0,1 | 0,2 | 0,2 |
| Serialisierung + Kompression | 2,3-2,5 | 2,9 | 3,0 |
| Chunk-Versand (RPC) | 0,7-0,8 | 1,1 | 1,0-1,1 |
| Vitaldaten | 0,1 | 0,1 | 0,1 |
| Rest des Ticks (Simulation, Befehle, Rückrufe) | 55-56 | 42,4-42,8 | 38,1-38,5 |

Projektion (Sichtkontext + `project_state`) liegt damit bei 33 % (A), 46-47 % (C) und 50 % (B); Serialisierung, Kompression und Versand zusammen bei 3-4 %.

Datenstrom (Host -> Clients, Nutzlast ohne ENet/RPC-Kopf; Mittel über die Läufe):

| Szenario | Wire-Bytes/s | gesendete Snapshots/s | vollständig angewendet/s (Clients) | Rohbytes je Snapshot |
|---|---|---|---|---|
| A | 148,6-148,9 kB/s | 59,9-60,0 | 59,8-60,0 (Quote 0,998-1,0) | 15,8 kB |
| C | 258,9-281,3 kB/s | 109,7-119,1 | 109,7-119,1 (Quote 1,0) | 23,9 kB |
| B | 281,5-359,8 kB/s | 128,1-164,0 | 128,0-162,9 (Quote 0,99-1,0) | 22,0 kB je Ort |

Ausstehende/verfallene Teilstände im Fenster: in allen 9 Läufen 0 verfallen, 0 verdrängt, 0 veraltet, 0 Reassembly-Fehler, 0 ausstehend am Ende. Der Rückgang der Snapshots/s bei C/B folgt allein aus der gesunkenen Physikrate (Snapshot pro Tick), nicht aus Verlusten.

Mikrobenchmark je Tick und Team am Live-Stand (Debug, unter Fremdlast, Bereich über die Läufe): Rohstand 0,49-0,73 ms; Sichtkontext 0,58-0,95 ms; `_context`-Prüfung der Projektion 0,63-0,95 ms; `duplicate(true)` 0,06-0,11 ms; V1-Normalisierung 0,39-0,54 ms; `project_state` gesamt 1,49-2,12 ms; `var_to_bytes` 0,08-0,14 ms; ZSTD 0,02-0,03 ms.

## Bewertung
- **A** liegt innerhalb des Budgets (p95 12,5 ms = 75 %), hält 60 Hz. **C** ist knapp (p95 14,4 ms = 86 %, einzelne Läufe 16,3 ms; Rate 55-60 /s). **B** liegt klar **außerhalb** des 16,67-ms-Budgets (p95 ~22,9 ms = 137 %, Median-p50 14,9 ms; Physikrate 32-41 /s) und zwar in beiden Messreihen. Der Verzicht „p95 klar im Budget“ greift also nicht.
- Dominanter Anteil: die **Sichtprojektion je Team** (Sichtkontext + `project_state`, 46-50 % des Ticks), nicht Serialisierung/Kompression/Versand (3-4 %) und nicht der Bandbreitenbedarf (<0,4 MB/s). Darin tragen die Prüfung `_context` (u. a. `_plain` über den ganzen Rohstand), die V1-Normalisierung und der Sichtkontext je ca. 0,4-0,9 ms je Team und Tick. Die Kosten wachsen linear mit Orten x Teams, weil jeder Root bei jedem Tick je Team neu projiziert.
- Der restliche Tick (Simulation) ist in A mit 55 % der größte Posten und erklärt die Spitzen (max ~40-55 ms treten auch in A auf, also unabhängig vom Sendepfad; vermutlich Gefechts-/Pfad-/Sichtjobs, nicht Teil dieses Pakets).

## Fix oder begründeter Verzicht
**Kein Fix in diesem Paket.** Gründe:
1. Der dominante Anteil liegt in `multiplayer_visible_snapshot_projection.gd` (Prüfung, Kopie, V1-Normalisierung) und `_get_multiplayer_visibility_context`. Die Projektionsdatei ist Sicherheitsgrenze der Sichttrennung und gehört nicht zu diesem Paket (N2 arbeitet am Snapshotvertrag). Ein Eingriff dort (z. B. `_plain`-Prüfung des Rohstands einmal je Tick statt je Team) ändert den Vertrag und braucht dessen Owner.
2. Im Sendepfad von `simulation_root.gd` selbst wäre nur das Zwischenspeichern des teamunabhängigen Sichtkontext-Teils je Tick möglich. Nach dem Mikrobenchmark spart das höchstens ~0,4 ms je zusätzlichem Team und Tick (~3-5 % von B), erreicht das Budget nicht und erhöht das Risiko bei Teamwechsel/Rebind mitten im Tick.
3. Eine Senderate unter 60 Hz würde B rechnerisch unter das Budget bringen (Sendepfad ~50 % des Ticks), berührt aber Befehlsgefühl, Snapshotalter und Sichtwechsel und ist laut Auftrag ohne gesonderte Prüfung keine Lösung.

Empfehlung (Folgeaufgabe, nicht Teil von M1): (a) im Projektionsvertrag die teamunabhängigen Prüfungen und die Rohstandkopie einmal je Tick und Root statt je Team ausführen und Sichtkontext teamunabhängig vorbereiten (geschätzt 1,0-1,5 ms je Root und Tick bei 2 Teams), (b) danach mit dieser Probe nachmessen, (c) erst dann Sendetakt je Ort/Team (z. B. ruhende Hintergrundorte) mit Befehlsgefühl-, Snapshotalter- und Sichtwechselprüfung erwägen.

## Nachtrag: Fix-Versuch "teamunabhängiges einmal je Tick" (zurückgenommen)
Auf Wunsch des Orchestrators wurde der begrenzte Fix umgesetzt und am selben Fall gemessen. Der vollständige Versuch liegt als Patch in `docs/tasks/RF_M1_HOSTTICK_geteilte_projektion_experiment.patch` (Projektion `prepare_shared`/`_context(shared)`, `_build_multiplayer_visibility_shared`, Gleichheitsprüfung der Probe, Referenzprojektion als Fixture).

Inhalt: Rohstand-Prüfung (`_plain`, Einheitenidentität, Listenform, Dropship/Interaktionen) und der teamunabhängige Sichtkontext (bekannte Einheiten, Fireteam-/Craft-/Asset-Zuordnung, Fahrer) einmal je Tick und Root; je Team blieben Sichtfilter, `own`/`visible`, Teamzuordnung, `duplicate(true)` und V1-Normalisierung, jede Teamsicht mit eigenen Kopien der Tabellen. Gleicher Rohstand wurde per `is_same` gebunden, fremder Rohstand führte zur vollständigen Prüfung.

**Gleichheitsbeleg (Probe, B/C/A, 10 Läufe, Live-Stand beider Roots):** 160/160 (B), 80/80 (C), 40/40 (A) Team-Snapshots byte-gleich (`var_to_bytes`) gegen die unveränderte Referenzprojektion und den alten Sichtkontext; Sichtkontexte gleich; 6 manipulierte Rohstände (doppelte Einheit, NaN, falsche Liste, Schema, Team nicht kanonisch, Interaktionen) lehnen mit identischem Ergebnis ab; ein fremder `shared`-Stand wird abgelehnt; die Teamkontexte teilen keine Tabellen.

**Ersparnis (gleicher Prozess, gleicher Zustand, abwechselnd alt/neu, 100 Wiederholungen, alle Teams eines Roots, µs je Root-Tick):**

| Szenario | alt | neu | Differenz |
|---|---|---|---|
| A (1 Team) | 1873-2061 | 1899-2094 | +1,6 % (Mehraufwand der Vorbereitung ohne zweites Team) |
| C (2 Teams) | 3517-4406 | 2893-3714 | -16 bis -18 % |
| B (2 Teams, je Root) | 3589-3965 | 2975-3283 | -16 bis -18 % |

In B entspricht das 0,6-0,7 ms je Root, also ~1,3-1,4 ms je Physikframe (zwei Roots). Gegen das Messreihen-3-Ergebnis (B-Host-Tick p95 Median 18,5 ms, Spanne 17,3-19,9 ms; p50 12,0 ms) sind das **~7 % des B-p95** (~11 % des p50). Das Budget (16,67 ms) wird damit nicht erreicht. Vor/nach-Vergleiche der Gesamtlaufzeiten über verschiedene Läufe sind wegen schwankender Fremdlast (34-96 % CPU) nicht belastbar; Reihe 3 lag deutlich niedriger als Reihe 2 (A p95 9,2 statt 12,5 ms), obwohl der A-Pfad unverändert ist.

**Entscheidung:** Ersparnis unter der Schwelle von 10 % des B-p95 -> Code zurückgenommen (Regel 4 des Orchestrators), Patch als Nachweis abgelegt. Der Messhaken (inaktiv) und die Probe bleiben.

**Anteil der im selben Prozess laufenden Clients (Reihe 3, mit Hook auf den Client-Roots):** die Anwendung der Snapshots (Reassemblierung+Dekodierung+`_apply_remote_state`) kostet in B im Mittel **5,9-6,3 ms je Physikframe** (C 3,9-4,1; A 2,8-3,1). Das ist nicht Teil der Host-Tickzeit oben (die misst nur die Host-Roots), verlängert aber die Framezeit im Einzelprozessaufbau: B-Framezeit 21,0-22,6 ms (44-48 Frames/s) bei mittlerer Host-Tickzeit 12,4-13,4 ms; A/C halten 60 Hz. Im echten Spiel läuft der Host ohne diese Clientlast; seine Tickzeit entspricht den Host-Werten in der Tabelle (B p95 17,3-19,9 ms bei mittlerer Last, 21-26 ms bei hoher Last), liegt also bei zwei Orten/zwei Teams weiterhin um etwa 4-20 % über dem Budget (Debug-Engine).

Verbleibende Hebel (nicht umgesetzt): Sichtkontext je Team ruft je Tick `get_multiplayer_visible_unit_ids` am Fahrer (größter Teil der 0,55-0,95 ms), V1-Normalisierung je Team (0,4-0,5 ms), Sendetakt je Ort/Team (mit Befehlsgefühl-, Snapshotalter- und Sichtwechselprüfung).

## Verifier nach dem Hakeneinbau (Basis b0d7b6a4f; erneut nach Rücknahme des Fix-Versuchs, mit Client-Hook, ebenso grün: Projektionsverifier `MULTIPLAYER_VISIBLE_PROJECTION passed=20 failed=0`, Multimap und task_221 unverändert grün)
- `shared_team_multimap_enet_verifier.gd`: `SHARED_TEAM_MULTIMAP passed=113 failed=0`.
- `multiplayer_snapshot_performance_harness.gd` ist eine RefCounted-Klasse ohne eigenen Einstieg; ihr Treiber ist `task_221_multiplayer_snapshot_serialization_performance_pass.gd`: `63 passed, 0 failed`.

## Messung mit großen Produktkarten
Satellit, Handel und Windbruch (je ~25 MB) sind am Reviewstand im Multiplayer noch durch Paket N1 blockiert (Manifest-Transfergrenze 4 MiB). Die Probe ist dafür parametrierbar: `primary=<res://maps/...>` und `secondary=<res://maps/...>`. Nach Integration von N1 sind die Läufe mit denselben Parametern und mehr sichtbaren Einheiten zu wiederholen; bis dahin gelten die Zahlen nur für die beiden kleinen Karten (je 9 Einheiten) und sind für große Karten eher eine untere Schranke.

## Akzeptanzkriterien
- Probe läuft über echtes ENet ohne direkten Build/Apply, liefert p50/p95/max, Anteile, Wire-Bytes/s, angewendete Snapshots/s, verfallene/ausstehende Teilstände. Erfüllt.
- Hook aus = keine Messkosten. Erfüllt (Bool-Prüfung).
- Gruppierung nach Team, Sichttrennung, READY-Grenzen, Vitaldaten, Rejoin unverändert: Sendepfad nur um Zeitmessungen ergänzt; Verifier bestätigt (siehe Abschnitt Verifier).

## Betroffene Dateien
- `scripts/tests/m1_host_tick_multilocation_probe.gd` (neu)
- `scripts/core/simulation_root.gd` (nur Messhaken, `host_tick_probe_enabled`)
- `docs/tasks/RF_M1_HOSTTICK_2026_11_30.md`

## Risiken / offene Punkte
- Debug-Engine unter 77-93 % Fremdlast: absolute Werte pessimistisch, kein Release-Vergleich. Anteile und Verhältnisse A:C:B sind stabil (Streuung zwischen Läufen ca. 10-25 %).
- Einheiten im Leerlauf, kleine Karten, 9 Einheiten je Ort; Gefechtslast und große Karten erhöhen `raw_build`, Sichtkontext und Projektion.
- Fensterlänge ist Wanduhr, die Probe rechnet mit tatsächlich erreichten Physikframes (bei B nur ~32-41 /s).
- Single-Prozess-Aufbau: Clientanwendung im selben Prozess verbraucht Hauptthread-Zeit zwischen den Ticks und senkt die Rate zusätzlich; sie ist nicht Teil der Host-Tickzeit.

## Pflichttabelle (Abschnitt 4 des Auftrags)

| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| M1 Messhaken + Probe (kein Fix) | Host-Sendepfad `SimulationRoot._broadcast_tick_state`; keine Änderung des Spielzustands | Host-`SimulationRoot` bleibt Owner, unverändert | keiner – Messung/Sendepfad SimulationRoot | keiner | Probe A/B/C je 3 Läufe; `shared_team_multimap_enet_verifier`, `multiplayer_snapshot_performance_harness` |
