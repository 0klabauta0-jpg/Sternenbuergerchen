# HUD-Durchgänge im Einsatz günstiger: leichter Durchgang und primary_secondary (06.12.2026)

Quelle: Entscheidung des Dirigenten (Sitzung local_eb793485, vom Nutzer übertragen), Schritt 2 nach den [Kartenstücken](KARTENSTUECKE_ZOOM_RUCKELN_2026_12_06.md). Offener Punkt aus den [HUD-Spitzen](HUD_SPITZEN_EINSATZ_2026_12_06.md). Branch `claude/mystifying-khorana-9edb3d`.

## Ziel / Problem

Der leichte HUD-Durchgang (alle 0,35 s) und der schwere Auftrag `primary_secondary` (je Sekunde) kosten im Einsatz in Ruhe je ein Bild von 13–15 ms. Bei 60 Hz kippt das Bild damit regelmäßig über das Zeitbudget. Beide sollen günstiger werden, ohne Zustand oder Anzeige zu ändern.

## Ursache (gemessen)

Messung mit `karten_zoom_flecken_probe` (`SB_ZOOM_BISECT=1 SB_ZOOM_HUDPROF=2`): echte Kampagne, Absturzstelle, Vulkan 1920×1080, 12 s Ruhe, jeder Durchgang mit Teilzeiten. Dazu kommt jeder Baustein 20-mal direkt aufgerufen.

- Frühere Messungen (16–36 ms bzw. 28–60 ms) liefen mit dem veralteten gemeinsamen Importcache. Dort lud das HUD fehlende Symbole bei jedem Durchgang vergeblich. Mit vollständigem Cache sind es 13,9 ms bzw. 14,9 ms (p50).
- **Knopfvertrag dreifach:** `_apply_fireteam_panel_action_button_contract` (1,2 ms) lief je Durchgang dreimal: am Ende des Haltungsfelds, des Statusfelds und des Phasenfelds. Nur die letzte Anwendung bestimmt das Ergebnis.
- **Verborgene Quelltexte:** Das native Einsatz-HUD blendet `CommandFeedbackLabel` und `FireteamStatusLabel` aus. Es liest sie nur, wenn das Trupp-Detailfenster offen ist (`mission_a5_hud_layout._refresh_details_text`). Trotzdem baute jeder Durchgang ihren Text: Trupp-Status 2,7 ms, Türzeile 1,2 ms, Rest 0,5 ms.
- **Unverändert sichtbar gebraucht:** Flieger-Karte (2 ms), Stationsroute (1,4 ms, speist den Routen-Hinweis des nativen HUD über das Identitätslabel), Identität (1 ms).

## Zustandsbesitz

- Der Missionscontroller behält Zustand und Besitz. Neu sind nur Anzeige-Zähler und ein Bündelungszähler für den Knopfvertrag. Gameplay liest sie nie.
- Die nativen HUD-Dateien des UI-Baukastens (`mission_a5_hud_layout.gd`, Paket 3) bleiben unberührt.
- Die vorgemerkte Aufteilung des Controllers beginnt hier nicht.

## Umfang und Nicht-Ziele

- Umfang:
  - **Knopfvertrag bündeln:** Statusfeld und Phasenfeld laufen in einem Stapel (`_begin/_end_fireteam_button_contract_batch`). Darin merken Aufrufe des Knopfvertrags nur vor; er läuft einmal am Stapelende. Das ist dieselbe Reihenfolge wie bisher, weil er auch bisher zuletzt lief. Auch `_refresh_fireteam_status_panel` allein bündelt so.
  - **Verborgene Quelltexte im periodischen leichten Durchgang auslassen:** Nur der Durchgang aus `_process` (`_periodic_light_hud_pass_active`) lässt Befehls- und Trupp-Statustext aus, solange das Label verborgen und das Trupp-Detailfenster zu ist.
    - Befehls-Leichtdurchgänge (`_update_ui(false, false)` direkt nach einem Befehl) bauen weiter sofort, wie es der R4-Vertrag „Command-Light presents current feedback“ verlangt.
    - Der schwere Durchgang (je Sekunde) und jeder erzwungene Durchgang bauen ebenfalls immer. Das Detailfenster sieht also höchstens 1 s alten Text, solange es geschlossen war.
    - Die Türzeile läuft auch beim Auslassen weiter, weil `build_mission_interaction_door_authority_ui_feedback` den sichtbaren Türknopf mitführt.
  - Zähler über `get_hud_pass_cost_guard_snapshot()`, Profilmodus `SB_ZOOM_HUDPROF=2` in der Probe.
- Nicht-Ziele:
  - keine Änderung an Theme, Rahmen oder Knotenstruktur (UI-Baukasten Paket 3)
  - keine Änderung an Flieger-Karte, Stationsroute oder Identität
  - keine Aufteilung des Controllers, keine Gameplay-Änderung

## Nachtrag: „Alle Trupps“ mit einem Stil-Besitzer (eigener Commit)

Hinweis aus dem UI-Baukasten (Paket 3b):

- **Befund:**
  - Der Controller (`_refresh_dynamic_button_styles` → `style_tactical_button`) und der Einsatz-Rahmen (`MissionShellHud._refresh_funk_switches`, Kitplatte über `UiKitHud.dress_button`) stylten „Alle Trupps“ bei jedem Auffrischen abwechselnd.
  - Dabei entstanden jedes Mal neue StyleBox-Objekte, und die Mindestgröße sprang.
- **Fix:**
  - Ist `MissionShellHud` vorhanden, lässt der Controller diesen Knopf in `_refresh_dynamic_button_styles` aus (`_mission_shell_hud_owns_all_fireteams_button`). Der Rahmen bleibt einziger Besitzer.
  - Dessen Stil galt schon bisher als Endzustand, denn laut „Runde 5“ zeigt er den Knopf ohne Amber.
  - Haltung und Feuer ohne Kit bleiben unverändert; sie gehören dem Baukasten.
- **Prüfer:**
  - `alle_trupps_stil_besitz_verifier` 5/0
  - Mit dem Controller vor dem Fix fällt der Prüfer rot: Die StyleBox-Objekte wechseln bei jedem Auffrischen.
  - Nachbarn unverändert: `mission_hud_o10_verifier` 300/0, `befehlsleiste_*` 28/0 und 89/0, `usability_m1_paket_d_verifier` 28/0, `funk_schalter_20261128_verifier` 200/0, `playtest_20261105_mission_hud_groups_verifier` 231/0.
  - Vorbestehend und vor dem Fix gleich: `task_257_button_reachability_and_interaction_verifier` 334/19 und `ui_a5_native_hud_verifier` 356/24.
- **Bild (Vulkan 1920×1080, Ruhe):** Vorher stand „Alle Trupps“ größer als die drei Nachbarknöpfe über dem Kartenrahmen. Nachher hat er deren Größe und sitzt im Rahmen. Der Rest des HUD ist pixelgleich.

## Relevante Contracts / Dokumente

`docs/ARCHITECTURE.md` (UI liest, Simulation besitzt), `docs/dev/performance_warning_gate.md`, `docs/dev/ui_native_design_contract.md`, `AGENTS.md` Abschnitt 5.

## Akzeptanzkriterien

- [x] Leichter Durchgang und `primary_secondary` in Ruhe messbar günstiger (gleiche Szene, p50 und max).
- [x] Knopfvertrag je Durchgang einmal, Endzustand der Knöpfe gleich.
- [x] Verborgene Quelltexte bleiben über den schweren Durchgang und bei offenem Detailfenster aktuell.
- [x] Nachbar-Verifier, die Befehls- und Statuslabel lesen oder den leichten Durchgang treiben, bleiben gleich (vorher/nachher).

## Betroffene Dateien

- `scripts/tests/mission_tactical_sandbox_controller.gd`
- `scripts/tests/karten_zoom_flecken_probe.gd` (Profilmodus `SB_ZOOM_HUDPROF=2`)
- `scripts/tests/hud_durchgang_kosten_verifier.gd` (neu)
- `scripts/tests/alle_trupps_stil_besitz_verifier.gd` (neu, Nachtrag)

## Lokale Prüfung

Alle Läufe mit eigenem Profil, auf main 9041ad8d1 aufgesetzt.

- `hud_durchgang_kosten_verifier` 14/0 (neu):
  - Knopfvertrag einmal je Durchgang, Endzustand der Knöpfe gleich
  - periodischer Durchgang lässt verborgene Quellen aus
  - Befehls-Leichtdurchgang, schwerer Durchgang, offenes Detailfenster und sichtbares Label bauen
- Grün und unverändert:
  - `runtime_hitches_r4_20261107_periodic_hud_queue_verifier` 59/0
  - `task_1067_mission_command_label_delta_rendering` 8/0
  - `task_1136_live_tactical_stance_effect_playtest_feedback` 17/0
  - `task_1153_mission_hud_light_path_snapshot_consolidation` 40/0
  - `task_1190_mission_runtime_index_hud_delta` 16/0
  - `continue_20261105_command_hud_batch_verifier` 49/0
  - `playtest_20261105_mission_hud_groups_verifier` 231/0
  - `review8_ux_evac_reachability_verifier` 40/0
  - `mission_hud_o10_verifier` 300/0
  - `ui_mission_r2_verifier` 86/0
  - `befehlsleiste_knopfreihen_verifier` 28/0
  - `befehlsleiste_tooltip_verifier` 89/0
  - `hud_spitzen_einsatz_verifier` 8/0
  - `task_716_station_route_run_readout_polish` alle bestanden
- Vorbestehend rot, mit dem unveränderten Controller in gleicher Zahl und gleichen Meldungen:
  - `task_698_door_authority_ui_feedback` 29/2
  - `task_702_door_authority_compact_hud_surface` 21/1
  - `task_718_station_route_door_go_reject_visual_polish` 29/1
  - `ui_a5_native_hud_verifier` 356 Prüfungen/24 Fehler
  - `ui_native_r3_mission_readout_verifier` 116/2
  - `ui_a5_reference_groups_verifier` 108/6
  - `task_977_…_hud_wiring` alle bestanden, aber 88 Skriptfehler
- Der erste Entwurf ließ die Texte auch im Befehls-Leichtdurchgang aus; R4 meldete das. Darum gilt die Auslassung nur für den periodischen Durchgang.

## Messung

Lauf `karten_zoom_flecken_probe` mit `SB_ZOOM_BISECT=1 SB_ZOOM_HUDPROF=2`: Vulkan 1920×1080, echte Kampagne, Absturzstelle, 12 s Ruhe. „Vorher“ ist der Controller von main 9041ad8d1.

| Durchgang | vorher p50 / max | nachher p50 / max |
|---|---|---|
| leicht (22 Durchgänge) | 14,4 / 17,8 ms | 9,6 / 10,5 ms |
| primary_secondary (12) | 16,0 / 28,3 ms | 13,7 / 22,5 ms |

- Feldblock (Haltung, Status, Phase): 5,0 → 2,1–2,3 ms in beiden Durchgängen.
- Trupp-Status- und Befehlstext im periodischen leichten Durchgang: 3,9 → 0 ms.
- Bildvergleich in Ruhe und mit HUD-Zielen: Das HUD-Band ist pixelgleich (0,00 %). Im Kartenbild weichen 0,02–0,03 % ab, das ist Animation.

## Risiken / offene Punkte

- Weiter teuer und sichtbar gebraucht: Flieger-Karte 2 ms, Stationsroute 1,4 ms, Identität 1 ms. Im schweren Durchgang kommen die Strategie-Texte dazu (Ausreißer bis 13 ms beim Signaturwechsel). Das wäre ein eigener Schritt.

- Ein Test, der den leichten Durchgang treibt und danach verborgene Quelllabel liest, sähe den Stand des letzten schweren Durchgangs. Die Nachbar-Verifier sind deshalb vorher und nachher gelaufen.
