# Reviewfixes 30.11.2026 · Sammel-Task und Bericht

Auftrag: `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md` (Wortlaut Björn). Strukturfolge: `docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md`.

## Ziel / Problem
Die Befunde aus dem Review des Main `cbc63dc49` beheben oder messen: Multiplayerkarten (N1, N3), Flugbefehl-Quittung (N2), Geländeanflug und erster Bewegungsauftrag ohne Hauptthread-Blockade (P1, P2), Übersichtszoom (P3), Zustandsbesitz Turmschütze/Pilot (S1, S2), Nebenauftragsmeldung (B1), Messungen Host-Tick und Autosave (M1, M2).

## Basis und Abgleich (30.11.2026)
- `integration/core-foundation` steht auf `3cae5a216` (31.08.2026) und ist vollständig in `main` enthalten (main 1245 Commits voraus). Die tatsächliche Integration läuft über `Zusammenfuehren:`-Commits auf `main`. **Arbeitsbasis: `main` = `cbc63dc49` = `origin/main` = Reviewstand.**
- Aktive Oberflächenzweige ohne Integration: O7 (berührt `homebase_screen.gd` mit 3 Zeilen, Personal-/Inventar-Panels), O9/O11 (Debrief, Kopfzeile, Kasse), O12 (berührt `meta_layer_flow.gd` mit 5 Zeilen, Terminal). Keiner berührt Multiplayer-, Snapshot-, Navigations- oder Geländedateien. Konfliktstellen: S1 (`homebase_screen.gd`), P1/M2 (`meta_layer_flow.gd`).
- Keiner der Befunde ist auf einem anderen Zweig bereits behoben (Prüfung je Paket in dessen Task-Datei).
- Arbeitszweige: `task/reviewfixes-20261130` (Doku, Sammelbericht) und je Paket `task/rf-<paket>-20261130` in eigenem Worktree unter `C:\dev\SternenBuergerchen-worktrees\`.
- Tests: Godot 4.6.2 headless mit isoliertem `APPDATA`/`POLISA_TEST_PROFILE` je Lauf, immer nur ein Godot-Prozess gleichzeitig (Sperrdatei).

## Pakete
| Paket | Task-Datei | Branch | Bearbeiter (Modell, Reasoning) | Ergebnis | Nachweis |
|---|---|---|---|---|---|
| N1 Produktkarten im MP | `RF_N1_N3_MULTIPLAYERKARTEN_2026_11_30.md` | `task/rf-n1-mpkarten-20261130` | Subagent A (Sonnet, mittel): Diagnose, dann Fix | in Arbeit | Diagnose abgenommen (Ablehnungspfad Session/Welt/zusätzlicher Ort belegt) |
| N3 Lobby-Manifestcache | (wie N1) | (wie N1) | Subagent A (Sonnet, mittel), auf N1-Basis | in Arbeit | offen |
| N2 Flugbefehle | `RF_N2_FLUGBEFEHLE_2026_11_30.md` | `task/rf-n2-flugbefehle-20261130` | Subagent B (Sonnet, hoch: Reihenfolge Hostannahme/Clientquittung) | in Arbeit | offen |
| P2 Erreichbarkeit | `RF_P2_ERREICHBARKEIT_2026_11_30.md` | `task/rf-p2-erreichbarkeit-20261130` | Subagent C (Sonnet, hoch: Cache-Invalidierung/Revisionen) | in Arbeit | offen |
| P1 Anflug-Einrichtung | `RF_P1_ANFLUG_EINRICHTUNG_2026_11_30.md` | `task/rf-p1-p3-gelaende-20261130` | Subagent F (Opus, hoch: Threadgrenzen) | in Arbeit | offen |
| P3 Übersichtszoom | `RF_P3_UEBERSICHT_ZOOM_2026_11_30.md` | (wie P1, sequenziell) | Subagent F | in Arbeit | offen |
| S1 Turmschützensitz | `RF_S1_TURMSCHUETZE_2026_11_30.md` | `task/rf-s1-turmschuetze-20261130` | Subagent E (Sonnet, mittel); Owner-Entscheidung Orchestrator: BasePersonnelRuntime | in Arbeit | offen |
| S2 Pilotenwahl | `RF_S2_PILOTENWAHL_2026_11_30.md` | `task/rf-s2-pilotenwahl-20261130` | Subagent G (Sonnet, hoch: Save/Continue); Owner-Entscheidung Orchestrator: Transport-Checkpointfeld, Owner bleibt Controller | in Arbeit | offen |
| B1 Nebenauftragsmeldung | `RF_B1_NEBENAUFTRAG_MELDUNG_2026_11_30.md` | `task/rf-b1-nebenauftrag-20261130` | Subagent D (Sonnet, mittel) | in Arbeit | Ausgangslauf side_jobs_nachtrag 46/0 |
| M1 Host-Tick Mehrort | `RF_M1_HOSTTICK_2026_11_30.md` | `task/rf-m1-hosttick-20261130` | Subagent H (Sonnet, mittel) | in Arbeit | offen |
| M2 Autosave | `RF_M2_AUTOSAVE_2026_11_30.md` | `task/rf-m2-autosave-20261130` | Subagent I (Sonnet, mittel) | in Arbeit | offen |
| M2b Autosave-Einstellung (Zusatz Björn 30.11.) | `RF_M2B_AUTOSAVE_EINSTELLUNG_2026_11_30.md` | (wie M2, danach) | Subagent I | in Arbeit | offen |

## Pflichtnachweis Zustandsbesitz (Übergabe an den Controller-Task)
| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|

## Entscheidungen des Orchestrators
- **S1 Owner:** `BasePersonnelRuntime` (besitzt Basispositionen, Bordgruppen und den Basis-Checkpoint mit Transportzeugnis). Nur die Turmschützenbelegung wandert; Trupp-Payload (`_homebase_dropship_staged_fireteam_ids_by_craft`) und Pilotzuteilung bleiben vorerst im HomebaseScreen (Folgepunkt, kein Auftrag dieses Pakets).
- **S2 Owner:** Im Einsatz existiert am Reviewstand kein Transport-Owner außerhalb des Missionscontrollers; alle Transportfelder liegen dort und werden über `transport_checkpoint.FIELDS` gesichert. Die Pilotenwahl wird als zusätzliches Checkpointfeld gesichert (Altstand = Standard). Owner-Wechsel aus dem Controller = Folgepunkt im Missionscontroller-Task.
- **N1:** Identitätsprüfung installierter Produktkarten (`verify_identity`, Plausibilitätsdeckel 64 MiB) getrennt von der Transferprüfung (`verify_manifest`, 4 MiB unverändert). Der stille Legacy-Start mit leerem Kontext bei ungültigem Manifest bleibt unverändert (Befund, außerhalb Scope).
- **Godot-Läufe:** serialisiert über `run_godot.sh` mit Sperrdatei und isoliertem Profil je Lauf; ein paralleler fremder Chat kann zusätzliche Rechnerlast erzeugen (bei Messungen vermerkt).

## Risiken / offene Punkte
- Parallele UI-Arbeit an `homebase_screen.gd` und `meta_layer_flow.gd`.
- Messwerte aus `docs/gelaende/a4-*` sind historische Projektwerte und werden von eigenen Messungen getrennt ausgewiesen.
