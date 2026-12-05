# Review-Gruppen HB1–HB8 und HU3–HU8 (2026-12-05)

## Ziel / Problem

Die Befunde der Gruppen Heimatbasis (HB) und Missions-HUD/Shell (HU) aus `docs/reports/CODEREVIEW_2026_12_04.html` gegen den aktuellen Code prüfen und die noch vorhandenen beheben, zuerst die, die das Spielen betreffen.

## Sichtung gegen `origin/main` 349dd06b3

| Befund | Noch vorhanden | Betrifft Spielen | Aufwand | Ergebnis |
|---|---|---|---|---|
| HB1 Turmplatz-Ablehnung erst nach Einsteigen | nein: `validate_boarding_seats(..., seat)` prüft `gunner_taken`, `gunner_elsewhere` und `invalid_gunner` jetzt vor dem Einsteigen | – | – | schon behoben |
| HB2 Hinweis-Gedächtnis überlebt neue Kampagne/Laden | ja | ja | klein | behoben |
| HB3 Pilot eines anderen Schiffs als Passagier | ja | ja | klein | behoben |
| HB4 Hinweispfeil scannt alle 0,5 s den UI-Baum | ja | Leistung | klein | behoben (Teil offen, s. u.) |
| HB5 Schiffskarte zählt Turmschützen als Passagier | ja | ja (Anzeige) | klein | behoben |
| HB6 Schiffsschild-Viewport zeichnet jedes Bild | ja | Leistung | klein | behoben |
| HB7 Charakterblatt: `find_child` je Bild | ja | Leistung (gering) | klein | behoben |
| HB8 Auftragszeilen setzen Farben bei jedem Refresh | ja | Leistung (gering) | klein | behoben |
| HU3 Kontexthilfe im Personalfenster wird freigegeben | ja | ja | klein | behoben |
| HU4 Auswahlwinkel schweben außerhalb der Scroll-Liste | ja | ja (Anzeige) | klein | behoben |
| HU5 Angenommener Befehl zeigt Ablehnungssatz | ja (Pfad derzeit nur bei Datenlücke) | selten | klein | behoben, Controller-Teil offen |
| HU6 Scroll-Anker geht bei Doppelaufruf verloren | nein: ohne passende Höhenliste bleibt der Anker jetzt stehen (`tactical_event_log_panel.gd` 158–169) | – | – | schon behoben |
| HU7 Abbau eines alten Rahmens nullt den Einzug | ja | selten | klein | behoben |
| HU8 Klickton sucht den ganzen Baum | ja | Leistung (gering) | klein | behoben |

## Zustandsbesitz

- HB2: Sitzungsgedächtnis der Hinweise bleibt in `campaign_hint_arrows.gd` (statisch, nichts im Spielstand); `campaign_tutorial_presenter.configure()` läuft einmal je Kampagnen-Szene und setzt es zurück. Neue Kampagne, Laden und Rücksetzen nach gescheiterter Bergung bauen die Szene neu.
- HB3: Pilotenzuordnung bleibt beim `AircraftManager`; `homebase_screen._board_person` lehnt nur ab, statt sie zu ändern.
- HB5: Sitzregel bleibt `ship_seat_layout_contract.gd`; die Schiffskarte liest sie nur.
- Alle anderen Punkte sind reine Anzeige-/Leistungsänderungen ohne Gameplay-Zustand.

## Umfang und Nicht-Ziele

- Nur die Dateien der Gruppen plus `ui_selection_corners.gd` (Bauteil der Auswahlwinkel aus HU4).
- Nicht geändert: `meta_layer_flow.gd`, `singleplayer_runtime_adapter.gd`, `mission_tactical_sandbox_controller.gd`, `hex_movement_command_runtime.gd`, `singleplayer_services_presenter.gd`, `location_resource_runtime.gd` (andere Sitzung).

## Akzeptanz

- `review_hb_homebase_20261205_verifier` und `review_hu_hud_20261205_verifier` vor der Änderung rot, danach grün.
- Nachbarprüfer der berührten Besitzer bleiben auf ihrem Ausgangswert.

## Lokale Prüfung

Headless, je Lauf ein Wegwerfprofil (`APPDATA`, `SB_REVIEW2_USER_DIR` im Scratchpad).

| Prüfer | vorher | nachher | Dauer |
|---|---|---|---|
| `review_hu_hud_20261205_verifier` (neu) | 6/4 rot: HU3, HU4, HU7, HU8 | 10/0 | 3 s |
| `review_hb_homebase_20261205_verifier` (neu) | 3/8 rot: HB2, HB3, HB4 (2), HB5, HB6, HB7, HB8 | 11/0 | 37 s |
| `funk_persoenlichkeit_20261128_verifier` | – | 121/0 | 20 s |
| `campaign_hint_arrows_toggle_verifier` | – | 57/0 | 1 s |
| `compact_singleplayer_panels_verifier` | – | 9/0 | 22 s |
| `homebase_shell_verifier` | – | 107/0 | 47 s |
| `ui_toene_auswahl_verifier` | – | 43/0 | 1 s |
| `flugdeck_o8_verifier` | – | 143/0 | 42 s |
| `campaign_polisa_help_verifier` | – | PASS | 2 s |
| `mission_hud_o10_verifier` | – | 298/0 | 29 s |

HU5 war nicht rot nachstellbar: Die Anlasstabelle liefert heute für jeden Befehl einen Standardsatz. Die Prüfung bleibt als Schutz stehen.

Lange Prüfer für den Sammellauf am Ende (nicht hier gestartet): `campaign_hint_arrows_flow_verifier`, `guided_campaign_c_probe`, `review_cutlass_gunner_release_reentry_verifier`, `review_cutlass_capacity_owner_verifier`, `gunner_checkpoint_20261128_verifier`, `flugdeck_rest_20261127_verifier`, `review_completion_job_briefing_verifier`, `smart_mobile_o6_verifier`, `playtest_20261105_mission_hud_groups_verifier`, `task_210_fireteamleader_command_feedback_bubbles`, `task_211_comic_bubble_toggles_cooldowns_and_settings`.

Nur headless geprüft: Schiffsschild mit `UPDATE_ONCE` (HB6) und Auswahlwinkel beim Scrollen (HU4) sind nicht im Bild gesehen.

## Risiken / offene Punkte

- HB4: Ausweichflächen werden weiter alle 0,5 s gerechnet, solange Hinweise an sind; nur unsichtbare Teilbäume und ausgeschaltete Hinweise fallen weg. Ein Neurechnen nur bei Ansichts- oder Layoutwechsel ist ein eigener Schritt.
- HU5: Die toten Kontextfelder im Controller (`mission_tactical_sandbox_controller.gd`) bleiben stehen; die Datei ist gesperrt.
- HU4: Eine nur teilweise sichtbare Karte verliert die Winkel, bis sie ganz in der Liste steht.

## Statuseintrag (Entwurf)

### 2026-12-05 Review-Gruppen HB und HU (Heimatbasis, Missions-HUD)

- Sichtung von HB1–HB8 und HU3–HU8 aus `CODEREVIEW_2026_12_04.html` gegen `349dd06b3`: HB1 und HU6 waren schon behoben, die übrigen zwölf sind behoben.
- Spielrelevant: Der Pilot eines anderen Schiffs lässt sich nicht mehr als Passagier oder Turmschütze setzen (HB3). Eine neue Kampagne oder ein geladener Stand zeigt die Erklärkarten wieder (HB2). Die Schiffskarte zählt den Turmschützen nicht mehr als Passagier (HB5). Die Kontexthilfe zu „Anlegen“ und „Verschieben“ überlebt den Neuaufbau (HU3). Die Auswahlwinkel verschwinden mit der weggescrollten Karte (HU4). Ein angenommener Befehl ohne Funksatz zeigt keinen Ablehnungssatz (HU5). Der Abbau eines alten HUD-Rahmens nullt den Einzug des neuen nicht mehr (HU7).
- Leistung: Hinweisflächen ohne Abstieg in Unsichtbares und ohne Rechnen bei ausgeschalteten Hinweisen (HB4), Schiffsschild zeichnet einmal (HB6), Charakterblatt und Auftragszeilen suchen und färben nicht mehr je Bild (HB7, HB8), Klickton merkt sich den Audio-Bus (HU8).
- Prüfer: `review_hb_homebase_20261205_verifier` 11/0, `review_hu_hud_20261205_verifier` 10/0; acht Nachbarn grün (siehe `docs/tasks/REVIEW_HB_HU_2026_12_05.md`).
- Offen: HB4 rechnet bei eingeschalteten Hinweisen weiter alle 0,5 s; tote Kontextfelder zu HU5 im gesperrten Controller.
