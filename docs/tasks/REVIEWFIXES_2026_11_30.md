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
| N1 Produktkarten im MP | `RF_N1_N3_MULTIPLAYERKARTEN_2026_11_30.md` | `task/rf-n1-mpkarten-20261130` (d1476b3b8, e0ef8b9ec) | Subagent A (Sonnet, mittel) | **abgenommen**: `verify_identity` (Deckel 64 MiB) für installierte Produktkarten in Manifestbau, `check_local_map`, Session (5 Stellen), World-Runtime; `verify_manifest` (4 MiB) bleibt für Download/Annahme; neuer Zustand `too_large_for_transfer`; produktiver Aufrufer `multiplayer_lobby_screen.gd::_launch_mission` (String-Call) | `REVIEW_N1_PRODUCT_MAP_IDENTITY` 33/16 → 57/0 (alle sechs SELECTABLE Host/Client, ENet Satellit primär + Handel als zusätzlicher Ort bis READY, Negativfälle); GM01 7/0, Multimap 113/0, Lobby-/Session-Consent 36/0 · 36/0, task_228 27/0 |
| N3 Lobby-Manifestcache | (wie N1) | (wie N1) 5547af775 | Subagent A | **abgenommen**: Identitätskern je (Pfad, mtime, Größe) inkl. Szenario, `author` frisch, `force_fresh` bei Clientabgleich/start_world/open_location; kein Snapshot bei unverändertem Manifest | `REVIEW_N3_MANIFEST_CACHE` 17/0: Namenszeichen, Team, Port ⇒ 0 Terrain-Ladevorgänge; Kartenwechsel genau 1; veränderte Kopie ⇒ neuer Hash |
| N2 Flugbefehle | `RF_N2_FLUGBEFEHLE_2026_11_30.md` | `task/rf-n2-flugbefehle-20261130` (4c8226c3c, 4c59a44a9, b365089e0) | Subagent B (Sonnet, hoch) | **abgenommen**: Snapshotvertrag repliziert approach_style/approach_path/arrival_mode (optional, sanitisiert); Zweitbefund: unveränderter Host-Snapshot prüft jetzt die ausstehende Quittung (Wiederholung desselben Werts sperrte bis Timeout) | `flight_command_ack_enet_verifier` 19/20 → 39/0 (zwei Peers, Folgebefehl sofort angenommen, Gegenproben fremdes Schiff/veralteter Snapshot/veraltete Command-ID); task_168 20/0, Projektion 20/0, air_arrival_circle 166/0, approach_profile 39/0, air_defense_landing 26/0 |
| P2 Erreichbarkeit | `RF_P2_ERREICHBARKEIT_2026_11_30.md` | `task/rf-p2-erreichbarkeit-20261130` (846331290…0beb01473) | Subagent C (Sonnet, hoch) | **abgenommen**: Tabelle je Registry, öffnende Revision, Aufbau in 2-ms-Scheiben; Folgeauftrag P2b (nativer Snapshot) an denselben Bearbeiter | Kalter Erstbefehl Satellit 454 ms → 13–17 ms; 10 Runden A/B: 10 → 0 Neuaufbauten; Deckungsänderung 0 Neuaufbauten; `CONNECTIVITY_COLD_TICK 37/0`, 12 Regressionen grün |
| P1 Anflug-Einrichtung | `RF_P1_ANFLUG_EINRICHTUNG_2026_11_30.md` | `task/rf-p1-p3-gelaende-20261130` (9565dfa4d, 24d8c3cfe) | Subagent F (Opus, hoch) | **abgenommen**: reine Datenrechnung (Höhenfeld, Feld-Prüfsumme, Splat-Maske, Landmarkenplan) im WorkerThreadPool auf eigener Eingabekopie; Ansichtszustand im Hauptthread mit Pausenpunkt je Teilschritt; Generationszähler verwirft alte Einrichtungen; verwaiste Pool-Aufgaben werden abgeholt. Folgeauftrag P1b (Ankunftsbild) läuft | configure-Aufruf 2418 → 2,2 ms; max. Hauptthread-Bild in der Vorbereitung 2418 → 131 ms (frischer Prozess einmalig 0,40–0,46 s Texturladen); Ressourcen-Prüfsumme gleich; `RF_P1_EINRICHTUNG 24/0` (Eingabe während Einrichtung zugestellt, Abbruch, erneuter Aufruf, Erstsortie); Mesh-Determinismus 16/0 |
| P1b Ankunftsbild (Folgeauftrag) | im P1-Task-Abschnitt „P1b“ | (wie P1) f04933c7e, 07bd7e70f, 99a39572f | Subagent F (Opus, hoch) | **abgenommen**: Missionsansicht übernimmt Höhenfeld, Feld-Prüfsumme, Landmarkenplan und Splat-Maske aus der Anflugvorbereitung (nur gleiche Karteninstanz, nach Prüfsummenabgleich; sonst bisheriger Weg); Aufnahmeproben L0/L1 warten auf die fertige Übersicht; Rest als Folge-Task `ANKUNFT_MISSIONSAUFBAU_HAENGER_2026_11_30.md` | Ankunftsbild (A/B im selben Prozess) Median 8843 → 6886 ms, Landschaftsanteil 1,9–2,2 s → 0,07–0,11 s; übernommenes Höhenfeld bitgleich (58/58 Netze); `RF_P1_EINRICHTUNG 26/0` |
| P3 Übersichtszoom | `RF_P3_UEBERSICHT_ZOOM_2026_11_30.md` | (wie P1) 8a9666248 | Subagent F | **abgenommen**: kein blockierendes Warten; Ausschnitt bleibt sichtbar bis die Übersicht fertig ist; Netzübernahme auf 5 Bilder verteilt | Längstes Bild erster Übergang 1310–1330 → 6,9–7,7 ms; rasch heraus/zurück 1297 → 6,9 ms; eingeschwungen p95 unverändert ~7 ms; Übersichts-Prüfsumme gleich; `RF_P3_ZOOM_RESULT 12/0` (Kartenwechsel, Kriegsnebel) |
| S1 Turmschützensitz | `RF_S1_TURMSCHUETZE_2026_11_30.md` | `task/rf-s1-turmschuetze-20261130` (e2aca33df, Nachbesserung 64a571fa1 durch Orchestrator) | Subagent E (Sonnet, mittel) | **abgenommen**: BasePersonnelRuntime besitzt den Sitz; Screen-Feld entfernt, Screen-Methoden delegieren; ohne Runtime wird der Turmplatz abgelehnt | `GUNNER_OWNER_RF_S1 21/0` (ohne Screen), `GUNNER_CHECKPOINT 23/0` unverändert, Flugdeck 24/0 und 150/0 |
| S2 Pilotenwahl | `RF_S2_PILOTENWAHL_2026_11_30.md` | `task/rf-s2-pilotenwahl-20261130` (bca499ba1, 9210c3c90) | Subagent G (Sonnet, hoch) | **abgenommen**: `_pilot_stays_aboard_by_craft` als optionales Transport-Checkpointfeld (Altstand = Standard), strenge Validierung, Restore in `publish`; Controller unverändert | `PILOT_CHOICE_CONTINUE` 59/5 → 66/0 (Menü-Speichern, Szene neu, Continue, 2. Zyklus, Absetzung); `TRANSPORT_PILOT_CHOICE` 24/10 Fehler → 24/0; Transport-Checkpoint 66/0, Pilot-Save 53/0, Pilot-Stays 61/0 |
| B1 Nebenauftragsmeldung | `RF_B1_NEBENAUFTRAG_MELDUNG_2026_11_30.md` | `task/rf-b1-nebenauftrag-20261130` (bcd48efd1, 7a5aaf412, 8d7cbe61b) | Subagent D (Sonnet, mittel) | **abgenommen**: ein Formatter (`SUPPLY.side_job_message`) für Spiel und Test, Mengen aus `side_items_booked/pending`; Rekrutenname = angekündigter Name (`side_recruit_name`); sichtbare Textänderung „<Name> trifft bei der Heimlandung ein“ | `SIDE_JOB_REPORT_B1` 37/3 → 40/0 über Missionsabschluss (leer/teilweise/voll, Wiederholung); Nachtrag 46/0, Rules 119/0, Campaign-Flow 71/0, Rewards 99/0 |
| M1 Host-Tick Mehrort | `RF_M1_HOSTTICK_2026_11_30.md` | `task/rf-m1-hosttick-20261130` (b0d7b6a4f, 615f69a00, e62ea13cb) | Subagent H (Sonnet, mittel) | **abgenommen**: Messung + inaktiver Messhaken; begrenzter Fix (teamunabhängige Projektion je Tick/Root) byte-gleich belegt, aber nur ~7 % des B-p95 (< 10 %-Schwelle) → zurückgenommen, Patch als Nachweis | A p95 12,5 ms, C 14,4 ms, B 22,9 ms (Einzelprozess mit Clients); Host allein B p95 ≈ 17–20 ms (Debug); Projektion je Team 50 % von B; nächster Hebel `get_multiplayer_visible_unit_ids` je Team; Multimap 113/0, Projektion 20/0, task_221 63/0 |
| M2 Autosave | `RF_M2_AUTOSAVE_2026_11_30.md` | `task/rf-m2-autosave-20261130` (7c7d5f51d) | Subagent I (Sonnet, mittel) | **abgenommen**: Lesebereich im Heimstore (SHA-gesichert), Heimstand je Speichervorgang einmal gelesen; Verzicht auf Async/Zusammenlegen der Vorprüfungen begründet (Owner anderer Pakete) | Gesamtaufruf (= längster Frame) Median 453 → 394 ms, Lesungen 5 → 1; ~80 % in den doppelten Welt-/Szenenvorprüfungen; `M2_AUTOSAVE 63/0` inkl. Schreibfehler und Fortsetzen; Continue 89/0 |
| M2b Autosave-Einstellung (Zusatz Björn 30.11.) | in `RF_M2_AUTOSAVE_2026_11_30.md` | (wie M2) d16a744e1, 4d6b75931 | Subagent I (Sonnet, mittel) | **abgenommen**: `autosave_enabled` (an) / `autosave_interval_minutes` (5; 2/5/10/15/30) im Gameplay-Abschnitt von Einstellungsmenü (Esc) UND Hauptmenü; Fluss liest nur bei Start/Änderung; nur der zeitgesteuerte Einsatz-Autosave ist schaltbar, ereignisbasierte Heim-Checkpoints bleiben | `M2B_AUTOSAVE_SETTING 85/0`, `M2B_AUTOSAVE_FLOW 52/0`, task_226 31/0, Respawn-Limit 66/0, Astra-Menü 60/0 |

## Integrationskandidat
Branch `task/reviewfixes-20261130`. Läufe auf dem integrierten Stand (isoliertes Profil je Skript, gemeinsame Sperre), getrennt von den Arbeitszweig-Läufen der Pakete:

**Runde 1 · HEAD 4d7521567 (S1, S2, B1, P2, M1) · 30.11.2026 17:10–17:19**
| Verifier | Ergebnis |
|---|---|
| gunner_owner_rf_s1 | 21/0 |
| gunner_checkpoint_20261128 | 23/0 |
| transport_pilot_choice_20261130 | 24/0 |
| transport_checkpoint | 66/0 |
| pilot_choice_continue_20261130 | 66/0 |
| pilot_aboard_save_20261128 | 53/0 |
| side_job_report_b1 | 40/0 |
| side_jobs_rewards | 99/0 |
| connectivity_cold_tick_probe | 37/0 |
| hex_movement | PASS |
| native_navigation_main | 668/0 |
| shared_team_multimap_enet | 113/0 |

**Runde 2 · HEAD 34032ded8 (zusätzlich N1/N3, N2, M2/M2b) · 30.11.2026 18:26–18:49**
| Verifier | Ergebnis |
|---|---|
| review_n1_product_map_identity | 57/0 (ENet Satellit + Handel bis READY, 92 s) |
| review_n3_manifest_identity_cache | 17/0 |
| playtest_20261105_multiplayer_gm01_manifest | 7/0 |
| shared_team_multimap_enet | 113/0 |
| flight_command_ack_enet | 39/0 |
| task_168_multiplayer_snapshot_contract | 20/0 |
| air_arrival_circle | 166/0 |
| m2_active_autosave_probe | 63/0 |
| m2b_autosave_setting | 85/0 |
| m2b_autosave_flow | 52/0 |
| task_226_main_menu_settings | 31/0 |
| campaign_active_mission_continue | 89/0 |
| pilot_choice_continue_20261130 | grün (68/0 Gesamtlauf) |
| gunner_checkpoint_20261128 | 23/0 |
| side_job_report_b1 | 40/0 |
| connectivity_cold_tick_probe | 37/0 |

**Runde 3 · HEAD aaf9b8e77 (zusätzlich P1/P3) · 19:00–19:09** – lief versehentlich ohne `SB_GELAENDE_LANDSCHAFT=1`: `rf_p1_anflug_einrichtung` 20/2 und `rf_p3_uebersicht_zoom` 11/1 (FAIL „Landschaft aktiv“ bzw. Höhenfeld nicht gebacken – Umgebungsfehler, kein Codefehler); Mesh-Determinismus 16/0, m2b_autosave_flow 52/0, pilot_aboard_save 53/0, review_n1 57/0, side_job_report_b1 40/0. Wiederholt in Runde 4.

**Runde 4 · HEAD d37782482 (vollständiger Kandidat inkl. P1b) · `SB_GELAENDE_LANDSCHAFT=1` · 19:45–19:59**
| Verifier | Ergebnis |
|---|---|
| rf_p1_anflug_einrichtung | 26/0 |
| rf_p3_uebersicht_zoom_probe | 12/0 |
| landscape_mesh_determinism | 16/0 |
| review_completion_map_preparation | 67/0 |
| connectivity_cold_tick_probe | 37/0 |
| flight_command_ack_enet | 39/0 |
| campaign_active_mission_continue | 89/0 |
| m2_active_autosave_probe | 63/0 |

Alle Kandidatenläufe: Debug-Engine, kopflos, isoliertes Profil je Skript, parallel laufende fremde Godot-Prozesse eines anderen Chats (nicht unter der Sperre). Fenster-/Release-Messungen stehen aus.

**Runde 5 · HEAD 06b58d739 (Kandidat + aktueller `main` 9415ef2c4 mit O5c/O7/O9/O10/O11/O12) · 20:01–20:24**
Merge ohne Konflikte (homebase_screen, meta_layer_flow, terrain_map_3d_view, Missionscontroller automatisch zusammengeführt).
| Verifier | Ergebnis |
|---|---|
| review_n1_product_map_identity | 57/0 |
| review_n3_manifest_identity_cache | 17/0 |
| flight_command_ack_enet | 39/0 |
| shared_team_multimap_enet | 113/0 |
| connectivity_cold_tick_probe | 37/0 |
| native_navigation_main | 668/0 |
| rf_p1_anflug_einrichtung | 26/0 |
| rf_p3_uebersicht_zoom_probe | 12/0 |
| landscape_mesh_determinism | 16/0 |
| gunner_owner_rf_s1 / gunner_checkpoint | 21/0 · 23/0 |
| pilot_choice_continue_20261130 | 66/0 |
| side_job_report_b1 | 40/0 |
| m2_active_autosave_probe / m2b_setting / m2b_flow | 63/0 · 85/0 · 52/0 |
| task_226_main_menu_settings | 31/0 |
| people_material_o7 / cash_calendar_o11 / homebase_shell | 200/0 · 202/0 · 106/0 |
| star_map_o9 / mission_hud_o10 / terminal_panel | 97/0 · 298 Prüfungen 0 Fehler · 214/0 (nach `--import`; erster Lauf scheiterte an veraltetem Klassen-/Importcache im Worktree: fehlende `class_name` der neuen Main-Klassen und nicht importierte SVG-Zeichen) |

**Runde 6/7 · HEAD 06e4fbf6d → b8d72a02b (zusätzlich `main` 3470b1937 mit O8 Flugdeck) · 20:25–20:41**
- Runde 6 fand eine echte Integrationslücke: `flugdeck_o8_verifier` 142/1 – Ziehen einer Person von außen auf den Turmschützenplatz wurde von `BasePersonnelRuntime.assign_gunner` mit „Die Person steht nicht im Schiff.“ abgelehnt, weil sie während des Einstiegswegs noch nicht im Trupp-Payload steht. Nachbesserung S1 `64a571fa1`: Person in einer Einstiegsgruppe zu genau diesem Schiff wird angenommen (Verhalten wie vor S1; Anzeige/Speicherstand zeigen den Sitz erst an Bord).
- Runde 7 (b8d72a02b): flugdeck_o8 143/0, flugdeck_layout_v2 145/0, flugdeck_rest 24/0, gunner_owner_rf_s1 21/0, gunner_checkpoint 23/0; in Runde 6 außerdem personnel_dragdrop 45/0, homebase_shell 106/0, pilot_choice_continue 66/0.
- `flugdeck_layout_verifier` 34/1 („Flugdeck immediately precedes Sternkarte“) ist **auf reinem `main` 3470b1937 identisch rot** (Vergleichslauf im temporären Worktree) – vorbestehend aus den Oberflächenzweigen, nicht Teil der Reviewfixes.

## Pflichtnachweis Zustandsbesitz (Übergabe an den Controller-Task)
| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| S1 e2aca33df | Turmschützensitz je Schiff an der Heimatbasis, Speichern/Laden im Basis-Checkpoint | HomebaseScreen `_gunner_by_craft` → BasePersonnelRuntime `_gunner_by_craft` (assign/release/get, Checkpoint-Export/-Restore) | keiner – der Zustand verlässt den HomebaseScreen | Screen sendet Befehle, liest `get_gunner_id`; Runtime liest Pilot und Trupp-Payload weiter über den Screen (Folgepunkt) | Owner-Test ohne Screen 21/0, Checkpoint-Rundlauf 23/0 |
| P2 ed97cffa4 | Erreichbarkeitstabelle je Karte, erster Bewegungsauftrag | statischer Einzel-Cache in TerrainConnectivity → Meta an der konkreten TerrainRegistry, Freigabe mit ihr | keiner – der Fix betrifft Terrain-Konnektivität | Controller ruft weiter synchron `for_registry` an zwei Stellen (Folgepunkt in P2b geprüft) | Kalter Tick 454 → 13–17 ms, 0 Verdrängungen |
| B1 7a5aaf412 | Abschlussmeldung eines Nebenauftrags | Meldung aus versprochener Menge im Adapter → Meldung aus Buchungsergebnis der Versorgung | keiner – der Fix betrifft die Abschlussmeldung im Runtime-Adapter | Adapter ruft Formatter | 40/0 über Missionsabschluss |
| M1 b0d7b6a4f | Host-Sendepfad (Messhaken, standardmäßig aus) | unverändert | keiner – Messung/Sendepfad SimulationRoot | – | Mehrort-ENet-Probe |
| S2 9210c3c90 | Entscheidung je Schiff über die nächste Absetzung (Pilot steigt mit aus) über Einsatz-Continue | Missionscontroller `_pilot_stays_aboard_by_craft` (nur Laufzeit) → Missionscontroller + Transport-Checkpointfeld `fields._pilot_stays_aboard_by_craft` (optional, Rückfall `{}`) | keiner – Folgepunkt Missionscontroller-Task: das Feld wandert mit den übrigen Transportfeldern in einen Transport-Owner (am Reviewstand existiert keiner außerhalb des Controllers) | Controller setzt per `request_campaign_pilot_disembark_toggle`, liest beim Absetzen | Menü-Speichern → Continue → Absetzung 66/0 |
| N2 4c8226c3c, 4c59a44a9 | Flugbefehl je Schiff: angenommener Anflugstil/-art/Ankunft (Gameplay-Wahrheit) und ausstehende Clientquittung (kurzlebiger Ablaufzustand) | unverändert: Host-Controller/SimulationRoot besitzt die Karte, Client-Controller die Quittung | keiner – Drahtformat des Snapshotvertrags und Quittungsprüfung im Dedupe-Zweig; Host bleibt Owner | Controller liest die Kartenprojektion für den Quittungsvergleich | zwei Peers 39/0, nächster Befehl angenommen |
| M2 7c7d5f51d | Aktiver Einsatz-Autosave | unverändert (Heimstore liest innerhalb eines Speichervorgangs einmal) | keiner – Autosave-Pfad Meta/Store | – | 63/0 |
| M2b d16a744e1 | Autosave-Schalter und -Intervall (Einstellung, kein Spielstand) | GameSettingsContract (Datei) → MetaLayerFlow cached Werte bei Start/Änderung | keiner – Einstellung/Meta-Autosave-Takt | Menü schreibt, Fluss liest über `apply_autosave_settings` | 52/0 |
| N1 d1476b3b8 | Identität installierter Produktkarten im MP (Host-Manifest, Clientabgleich, zusätzlicher Ort) | unverändert (Manifest/Session/World-Runtime); nur Prüfgrenze getrennt | keiner – der Fix betrifft Kartenmanifest/Session | – | 57/0 inkl. ENet bis READY |
| N3 5547af775 | Kartenidentität in der Lobby | Neuberechnung je Änderung → Cache je Dateistand im Manifest-Helfer (abgeleitete Daten, keine Wahrheit) | keiner – der Fix betrifft Kartenmanifest/Lobby | Lobby liest Manifest | 17/0 |
| P1 24d8c3cfe | Kartenvorbereitung beim Anflug | unverändert (Anflugeintrag im MetaLayerFlow besitzt die Vorbereitung; Pool-Aufgaben arbeiten auf Kopien) | keiner – der Fix betrifft Geländeansicht/Anflugvorbereitung | – | 24/0, max. Bild 131 ms |
| P1b 07bd7e70f | Übergabe der vorbereiteten Geländedaten an die Missionsansicht | Ressourcen-Zwischenspeicher der Vorbereitung (bisher Netze) trägt zusätzlich Feldprüfsumme/Höhenfeld/Landmarken/Splat; Missionsansicht prüft und übernimmt | keiner – der Fix betrifft Geländeansicht/Zwischenspeicher | – | A/B 8,8 → 6,9 s, bitgleich |
| P3 8a9666248 | Geländeübersicht beim Herauszoomen (Darstellung) | unverändert | keiner – der Fix betrifft die Geländeansicht | – | 12/0, max. Bild ~7 ms |

## Entscheidungen des Orchestrators
- **S1 Owner:** `BasePersonnelRuntime` (besitzt Basispositionen, Bordgruppen und den Basis-Checkpoint mit Transportzeugnis). Nur die Turmschützenbelegung wandert; Trupp-Payload (`_homebase_dropship_staged_fireteam_ids_by_craft`) und Pilotzuteilung bleiben vorerst im HomebaseScreen (Folgepunkt, kein Auftrag dieses Pakets).
- **S2 Owner:** Im Einsatz existiert am Reviewstand kein Transport-Owner außerhalb des Missionscontrollers; alle Transportfelder liegen dort und werden über `transport_checkpoint.FIELDS` gesichert. Die Pilotenwahl wird als zusätzliches Checkpointfeld gesichert (Altstand = Standard). Owner-Wechsel aus dem Controller = Folgepunkt im Missionscontroller-Task.
- **N1:** Identitätsprüfung installierter Produktkarten (`verify_identity`, Plausibilitätsdeckel 64 MiB) getrennt von der Transferprüfung (`verify_manifest`, 4 MiB unverändert). Der stille Legacy-Start mit leerem Kontext bei ungültigem Manifest bleibt unverändert (Befund, außerhalb Scope).
- **Godot-Läufe:** serialisiert über `run_godot.sh` mit Sperrdatei und isoliertem Profil je Lauf; ein paralleler fremder Chat kann zusätzliche Rechnerlast erzeugen (bei Messungen vermerkt).

## Risiken / offene Punkte
- Folge-Task `ANKUNFT_MISSIONSAUFBAU_HAENGER_2026_11_30.md`: Ankunftsbild bleibt ~6,9 s (Live-`configure_from_map` 1,7 s, erster Kriegsnebel-Abgleich 1,25 s, `prewarm_navigation` 1,0–1,15 s, TerrainRegistry 0,5–0,6 s, erster Anflug im Prozess zusätzlich Szenenladen ~3,3 s).
- Wiederanflug nach Benutzerabbruch wird mit `request_id_conflict` abgelehnt – **vorbestehend** auf 5cf155cba belegt: `_cancel_space_approach` setzt über `enter_space_orbit` zurück, `SimulationRoot._commit_singleplayer_reapproach` verlangt eine Rückkehr-Quittung `local-cancel:<departure_id>:…`, die dieser Abbruchweg nie anlegt. Spielerrelevant; Folgepunkt.
- `orbit_quantum_safety_verifier` springt zu `planet_orbit`, `satellite_crash` liegt in `glut_1a_orbit` – vermutlich veraltet (P1-Nebenbefund).
- Gelände-Proben brauchen `SB_GELAENDE_LANDSCHAFT=1`; ohne die Variable melden `rf_p1_anflug_einrichtung_verifier`/`rf_p3_uebersicht_zoom_probe` erwartungsgemäß FAIL (Integrationsrunde 3 lief versehentlich ohne; Runde 4 mit).
- N1/N3: `check_local_map` baut für jede Kandidatenkarte frisch das ganze Terrain, nur um die `map_id` zu ermitteln (bei leerer Kandidatenliste alle bekannten Karten); vorbestehend, Folgepunkt (z. B. `map_id` ohne Terrainaufbau lesen).
- `multiplayer_runtime_context_verifier.gd` scheitert vorbestehend (host_ready setzt nur einen Peer, MIN_START_PLAYERS=2; aus Code geschlossen, kein Baseline-Lauf).
- Legacy-Start mit leerem Kontext bei ungültigem Manifest unverändert (sichtbar als „Kartenstart abgelehnt“ in der Lobby).
- Autosave bleibt ein spürbarer Einzelframe (~0,4 s); Folgepunkt: Vorprüfungsergebnis zwischen erster und zweiter Validierung wiederverwenden, wenn der Zahlenbereich nachweislich identisch ist (M2).
- `task_1113_connected_dropship_pending_feedback_double_submit_guard` ist bereits auf `main` rot (10/6): Fixture bindet keinen Multiplayer-Laufzeitkontext; Hex-Karten verlangen ihn. Verwandte ENet-Fixtures (task_1111/1112) ungeprüft. Folgepunkt Testpflege.
- Folge-Task `NATIVE_SNAPSHOT_TEILAKTUALISIERUNG_2026_11_30.md`: Deckungs-/Sichtänderung löst ~1,2 s synchronen Neuaufbau des nativen Snapshots aus (P2b, Deckung geht in Kosten ein).
- Testumgebung: Worktrees brauchen die `.import`-Deskriptoren unversionierter Assets aus dem Hauptcheckout, sonst lädt die Meta-Szene nicht (B1-Befund).
- Parallele UI-Arbeit an `homebase_screen.gd` und `meta_layer_flow.gd`.
- Messwerte aus `docs/gelaende/a4-*` sind historische Projektwerte und werden von eigenen Messungen getrennt ausgewiesen.

## Abschlussbericht an Björn (30.11.2026)
**Stand:** Kandidat `task/reviewfixes-20261130` enthält den aktuellen `main` (3470b1937, inkl. O7–O12) und ist darauf in Runde 5 grün. Alle elf Pakete des Auftrags plus Zusatz M2b und Folgeaufträge P1b/P2b sind abgenommen und in `task/reviewfixes-20261130` integriert (Kandidat `d37782482`, danach nur Doku). Vier Integrationsrunden, zuletzt vollständig grün. Nichts gepusht, nichts nach `main` übernommen.

**Die drei Vorrangziele:**
1. *Alle sechs angebotenen Produktkarten funktionieren mit identischen Installationen im Multiplayer* – erfüllt (N1, ENet Satellit + Handel bis READY).
2. *Client kann nach bestätigtem Flugauftrag sofort den nächsten Befehl geben* – erfüllt (N2, zwei Peers).
3. *Erster Anflug und erster Bewegungsauftrag auf großer Karte halten die Simulation bedienbar* – **während der Geländevorbereitung und beim ersten Bewegungsauftrag erfüllt** (P1 max. Bild 131 ms; P2 erster Tick 13–17 ms). **Nicht erfüllt beim Ankunftsbild selbst**: der Missionsaufbau bei der Landung steht weiterhin ~6,9 s in einem Bild (vorher 8,8 s) → Folge-Task `ANKUNFT_MISSIONSAUFBAU_HAENGER_2026_11_30.md`.

**Neue Befunde aus der Arbeit (nicht im Review):**
- Wiederanflug nach Benutzerabbruch scheitert mit `request_id_conflict` (vorbestehend, belegt auf 5cf155cba) – spielerrelevant.
- Deckungs-/Sichtänderung ⇒ ~1,2 s Neuaufbau des nativen Navigations-Snapshots (P2b) → Folge-Task `NATIVE_SNAPSHOT_TEILAKTUALISIERUNG_2026_11_30.md`.
- Unveränderter Host-Snapshot quittierte einen wiederholten Flugbefehl nie (N2, behoben).
- Rekrutenname der Meldung wich vom aufgenommenen Namen ab (B1, behoben).
- Vorbestehend rote Tests: `flugdeck_layout_verifier` (34/1 auf reinem main 3470b1937), `task_1113_…double_submit_guard` (Fixture ohne Laufzeitkontext), `multiplayer_runtime_context_verifier` (aus Code geschlossen); `orbit_quantum_safety_verifier` vermutlich veraltet.

**Strukturfragen für den Missionscontroller-Task** (`MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md`, Start auf dem integrierten Stand dieser Reviewfixes):
- Transport-Owner im Einsatz fehlt: alle `transport_checkpoint.FIELDS` inkl. der neuen Pilotenwahl liegen im Controller (S2).
- Flugbefehl-Quittung (`_pending_network_dropship_commands_by_craft`) und Anflugzustand (`_current_approach_*`) sind Controllerfelder (N2).
- Ankunftsbild: Controller-`_ready`, erster Kriegsnebel-Abgleich und `prewarm_navigation` laufen synchron im Aufbaubild.
- Zwei synchrone `TerrainConnectivity.for_registry`-Aufrufe im Controller (Einsteigeprüfung, Nachabsetz-Platzierung) können kalt bauen (P2b-Lesebefund).
- An der Heimatbasis liegen Trupp-Payload und Pilotzuteilung weiter im HomebaseScreen; BasePersonnelRuntime liest sie von dort (S1).

**Prozessnotizen:** Godot-Läufe über eine gemeinsame Sperre seriell (Wartezeiten bis >60 min bei 9 parallelen Bearbeitern). Ein Paketcommit enthielt versehentlich 351 `.import`-Dateien; vor der Integration neu gebaut (keine `.import`-Datei im Kandidaten).
