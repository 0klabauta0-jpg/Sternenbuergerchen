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
| N1 Produktkarten im MP | `RF_N1_N3_MULTIPLAYERKARTEN_2026_11_30.md` | `task/rf-n1-mpkarten-20261130` | offen | offen | offen |
| N3 Lobby-Manifestcache | (wie N1) | (wie N1) | offen | offen | offen |
| N2 Flugbefehle | `RF_N2_FLUGBEFEHLE_2026_11_30.md` | `task/rf-n2-flugbefehle-20261130` | offen | offen | offen |
| P2 Erreichbarkeit | `RF_P2_ERREICHBARKEIT_2026_11_30.md` | `task/rf-p2-erreichbarkeit-20261130` | offen | offen | offen |
| P1 Anflug-Einrichtung | offen | offen | offen | offen | offen |
| P3 Übersichtszoom | offen | offen | offen | offen | offen |
| S1 Turmschützensitz | offen | offen | offen | offen | offen |
| S2 Pilotenwahl | offen | offen | offen | offen | offen |
| B1 Nebenauftragsmeldung | offen | offen | offen | offen | offen |
| M1 Host-Tick Mehrort | offen | offen | offen | offen | offen |
| M2 Autosave | offen | offen | offen | offen | offen |

## Pflichtnachweis Zustandsbesitz (Übergabe an den Controller-Task)
| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|

## Risiken / offene Punkte
- Parallele UI-Arbeit an `homebase_screen.gd` und `meta_layer_flow.gd`.
- Messwerte aus `docs/gelaende/a4-*` sind historische Projektwerte und werden von eigenen Messungen getrennt ausgewiesen.
