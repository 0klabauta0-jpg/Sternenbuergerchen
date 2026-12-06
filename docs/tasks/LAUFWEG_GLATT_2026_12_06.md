# Laufweg glatt: kein Zickzack, Blick in Laufrichtung, Clip passend zum Tempo (06.12.2026)

## Ziel / Problem
Playtest exe 53acf8ac7, Befunde 11 und 7:
- Einsatz: „läuft … immer so im Zickzack … 2 Schritte nach links, 2 Schritte nach rechts … Ich möchte nicht, dass die sich bei jedem Schritt drehen.“ Außerdem: „macht … quasi eine Sprintbewegung, aber geht ganz, ganz langsam vorwärts“, und normales Gehen „kann das ruhig ein bisschen zügiger sein“.
- Flugdeck der Heimatbasis: „wenn die Figuren im Flugdeck zum Schiff gehen, dann gucken die nicht zum Schiff … gehen sie mit dem Rücken Seite.“

## Ursache (gemessen, `laufweg_glatt_verifier`)
1. **Zickzack:** Die Simulation bewegt eine Figur Zelle für Zelle in den sechs Hexrichtungen. Echte Trupp-Befehle „Bewegen“ tragen Korridor- und Spurgewichte (`FireteamMovementController._build_stage_navigation_context`). Diese ziehen den Weg an die gerade Linie Start–Ziel. Ein schräger Weg ist darum eine Treppe, die jede Zelle um 60° die Richtung wechselt. Bei rund 0,86 s je Zelle sind das zwei Fußschritte pro Zelle, also „2 Schritte links, 2 rechts“. Die Darstellung folgte dieser Treppe mit 0,15 s Richtungsfilter und 200°/s Drehung. Die Figur drehte sich darum an jeder Zelle. Messung: 16 Felder schräg, 13 Drehrichtungswechsel, 837° Drehung bei 0° nötiger Drehung. Ohne Korridorgewichte läuft die Wegsuche einen L-Weg; der Prüfer setzt sie deshalb wie im Spiel.
   Weitere Kandidaten ausgeschlossen: Auf der Achse dreht nichts (0°), es gibt also kein Ausweich-Zittern. Der Wegpunktabstand ist eine volle Zelle.
2. **Sprint, aber langsam:** Die Haltung „travel“ (normales Bewegen) wählte immer den Rennclip. Tempo/Bezug war 0,44, das Clip-Tempo wurde auf 0,7 geklemmt, und die Füße rutschten.
3. **Flugdeck seitlich:** `explorable_homebase.gd` drehte Figuren mit `atan2(dx, dz)` (Front +Z). Die Figuren aus dem Figurenbaustein folgen dem Vertrag der Einsatzkarte: Drehung 0 blickt nach -X (Modellfront +Z, Modellknoten um 270° gedreht). Das ergibt genau 90° Fehler, gemessen im Mittel 89,2°.

## Entscheidung: was die Regeln glätten und was nur die Darstellung
- **Weg (Regel) bleibt unverändert.** Zellen, Reservierungen, Zeiten und Ankunft gehören zur Hex-Wahrheit (`hex_grid_v1_contract.md`, `native_navigation_runtime_contract.md`). Auf einem Hexraster ist jeder Weg schräg zu den Achsen eine Treppe; ein „glatter“ Regelweg ist dort nicht möglich.
- **Darstellung glättet:** Die Figur folgt dem gleitenden Mittel ihres Weges über ±1 Feld, gerechnet in der unverzerrten Hex-Ebene. Ein Fenster von zwei Feldern hebt die 2-Zellen-Treppe exakt auf; 1,5 Felder waren schlechter (13 Richtungswechsel). Der Blick folgt der Ableitung des Mittels, also dem Unterschied der Fensterenden. Dazu kommen der bestehende SmoothDamp-Nachlauf und die Drehbegrenzung von 200°/s. An Start und Ziel schrumpft das Fenster: Die Figur steht genau auf der Regelzelle. Gemessene Abweichung zur Regelposition höchstens 0,32 Feld.
- **Wegvorschau:** `SimulationRoot._project_hex_route_preview` legt die nächsten vier Wegzellen als Meta `hex_ground_route_ahead` an den Akteur. Neu gebaut wird nur, wenn sich der Weg ändert. Gelesen wird über `HexMovementCommandRuntime.get_route_preview`. Die Regeln lesen diese Meta nie.
- **Clip nach Tempo:** Gehen oder Rennen richtet sich nach der gemessenen Figurengeschwindigkeit (Mitte zwischen den Bezugstempi, ±10 % gegen Pendeln), nicht nach der Haltung allein. So bleibt das Clip-Tempo im Bereich 0,7..1,4 des Bezugs, in dem es genau der Bewegung folgt.
- **Regeländerung „zügiger“:** Der Befehl „Bewegen“ ist rund 25 % schneller: `MOVE_RUSH_MIN/MAX_SPEED_FACTOR` von 0,92/1,22 auf 1,15/1,5. Kampf-Rush, Bounding und Caterpillar bleiben unverändert. Das ist eine bewusste Spielregel und kein Darstellungstrick, weil der Nutzer ausdrücklich schnelleres Gehen wollte.
- **Flugdeck:** Figuren drehen nach dem -X-Vertrag (`person_facing_yaw`), gedämpft mit 360°/s (`person_turn_toward`), höchstens ein Schritt je Bild, weil die Personenansicht teils mehrmals je Bild aktualisiert. Das rohe Rückfallmodell behält +Z.

## Umfang / Nicht-Ziele
- Umfang: Laufdarstellung der Figuren auf der Einsatzkarte (Hex-Boden), Clipwahl, Tempo des Befehls „Bewegen“, Blick der Personen in der Heimatbasis bzw. auf dem Flugdeck.
- Nicht-Ziele: Wegsuche bzw. Kostenmodell, Kampf- und Anschleichtempo, Square-Karten ohne Hex-Boden (Darstellung wie bisher), Gegner-Haltungen, Avatar-Altpfad ohne Personalruntime.

## Contracts / Dokumente
`docs/dev/hex_grid_v1_contract.md`, `docs/dev/native_navigation_runtime_contract.md`, `docs/dev/fireteam_runtime_execution_path_contract.md`, `docs/ARCHITECTURE.md` (SimulationRoot ist die Wahrheit, die Ansicht nur Lesefläche).

## Akzeptanzkriterien (Prüfer `scripts/tests/laufweg_glatt_verifier.gd`)
- Schräger Treppenweg (Ecken zusammen mindestens 300°): höchstens zwei Drehrichtungswechsel, Drehung höchstens ein Viertel der Treppenecken.
- Achsweg: Drehung unterwegs höchstens 5°.
- Blick zur Laufrichtung im Mittel höchstens 8°, nie mehr als 30° (nach 0,4 s Andrehen).
- Darstellung höchstens 0,45 Feld neben der Regelposition, am Ende genau auf der Zielzelle.
- Normales Gehen (Haltung „travel“ und „tactical“) spielt den Gehclip, Tempo/Bezug im Bereich 0,7..1,4.
- Modellfront der Figur folgt dem Kartenvertrag (-X bei Drehung 0).
- Flugdeck, echte Basis, „Trupp einsteigen“: auf geraden Stücken (Laufrichtung seit 0,6 s Spielzeit innerhalb 5° stabil) Blick im Mittel höchstens 15°, nie über 45°. Je Bild dreht eine Figur höchstens 360°/s mal Spielzeit plus 5° (gedämpft, kein Sprung). An Ecken ist der Rest der gedämpften Wende gewollt und wird nicht als Blickfehler gezählt.

## Messung vorher / nachher
| Messgröße | vorher | nachher |
|---|---|---|
| schräg A: Drehung / Richtungswechsel | 837° / 13 | 120° / 1 |
| schräg B: Drehung / Richtungswechsel | 956° / 14 | 120° / 0 |
| Achse: Drehung | 0° | 0° |
| Abstand zur Regelposition (max) | 0,17 Feld | 0,32 Feld |
| Clip bei „Bewegen“, Tempo/Bezug | run, 0,44 (geklemmt 0,7, rutscht) | walk, 0,76 |
| Figurentempo „Bewegen“ (3D-Einheiten/s) | 1,13 | 1,44 auf dem Regelweg |
| Flugdeck Blickfehler Mittel / max (gerade Stücke) | 89,2° / 90° | 0,0° / 0,0° |

Gerenderter Beleg (1280×720, Vulkan, echter Tripo-Soldat, gleiche Szene: schräg über die Hex-Treppe, dann einmal abbiegen): `laufweg_glatt/laufweg_render_vorher_nachher.png` und `laufweg_render_nah.gif` im Notizordner der Dirigent-Sitzung, erzeugt mit `scripts/tests/laufweg_render_probe.gd` (Umgebung `SB_CAPTURE_OUT`, `SB_CAPTURE_TAG`). Vorher-Stand ist main plus die verhaltensgleiche Auslagerung `_advance_unit_proxy_motion`. Gleicher Weg vorher 9,4 s, nachher 7,2 s.

Spurbild (Draufsicht, Regelweg grau, Figur farbig, Blickpfeile, Gierwinkel über die Zeit): `laufweg_glatt/laufweg_spur_vorher_nachher.png` im Notizordner der Dirigent-Sitzung, erzeugt mit `tools/laufweg_spur_bild.py`.

## Betroffene Dateien
- `scripts/terrain/terrain_map_3d_view.gd`: `_advance_unit_proxy_motion` (ausgelagerter Bewegungsblock), `_smooth_hex_walk`, `_polyline_point_at`, `_select_unit_gait_by_speed`, Konstanten `UNIT_WALK_*`, `UNIT_GAIT_PAIRS`
- `scripts/core/simulation_root.gd`: `_project_hex_route_preview`
- `scripts/core/hex_movement_command_runtime.gd`: `get_route_preview`
- `scripts/tactical/fireteam_movement_controller.gd`: `MOVE_RUSH_*`
- `scripts/meta/explorable_homebase.gd`: `person_facing_yaw`, `person_turn_toward`
- `scripts/tests/laufweg_glatt_verifier.gd`, `scripts/tests/laufweg_render_probe.gd`, `tools/laufweg_spur_bild.py` (alle neu)

## Lokale Prüfung
`godot --headless --path . -s res://scripts/tests/laufweg_glatt_verifier.gd` (Teile: `-- --teil=einsatz|flugdeck`, Spur: `-- --spur=<datei>`), dazu die Nachbarprüfer (nach Rebase auf 763dfbe64):
- grün: `laufweg_glatt_verifier` 34/0 (Teil Flugdeck sechsmal in Folge grün), `hex_movement_verifier` 47/0, `task_423_normal_move_parallel_spacing`, `task_188_fireteam_advance_styles_map_readability`, `campaign_two_person_formation_test`, `take_occupied_target_verifier` 111/0, `task_403_runtime_animation_combat_cases`, `boarding_liftoff_d12_verifier` 53/0, `game_time_rules_verifier` 29/0.
- vorbestehend rot, auf main identisch: `task_421_move_stance_posture_speed_sight` 30/2, `task_425_live_move_stance_update` 41/1, `task_404_fireteam_movement_posture_bridge` 13/9, `personnel_model_catalog_verifier` 228 Fehler (Waffenmündungen), `landscape_surface_placement_verifier` 2 Fehler, `playtest_direct_unit_control_verifier` 100/1 (Mehrspieler-Client-Meldung).
- Umgebung: `Assets/curated/smart_mobile_icons/*.svg` haben kein versioniertes `.import`; in frischen Checkouts melden Läufe mit der Heimatbasis deshalb Skriptfehler (auch auf main).

## Risiken / offen
- Kein Bildbeleg aus der exe. Die Spur stammt aus dem echten Darstellungsweg (headless, gleiche Funktionen); ein Blick im Spiel bleibt offen.
- Regeländerung Tempo: Missionen mit Zeitbezug (Rettung, Flucht) werden etwas leichter. Bitte im Playtest beurteilen.
- Längere Treppen mit Periode 4 (zwei Zellen je Richtung) dämpft das Fenster nur teilweise; gemessen tritt das nur an Wegenden auf (eine Beule von etwa 30°).
- Mehrspieler-Client nicht geprüft: Ohne Wegvorschau-Meta fällt die Ansicht auf die alte Darstellung zurück (Weg ohne Glättung).
