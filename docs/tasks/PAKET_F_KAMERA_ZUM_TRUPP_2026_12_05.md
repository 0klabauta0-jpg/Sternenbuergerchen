# Paket F: Kamera zum Trupp (05.12.2026)

## Ziel / Problem
Auf großen Einsatzkarten (GM02 hat 512 × 256 Felder) verliert man den eigenen Trupp schnell aus dem Blick. Es gibt keinen schnellen Weg, die Kamera zurück zum Trupp zu holen; nur der Klick auf die Truppkarte oder auf einen Randpfeil fokussiert. Wunsch aus `docs/tasks/USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md`, Paket F („Kamera zum Trupp“).

## Vertrag (Zielverhalten)
- Taste **Pos1** (Aktion `tactical_camera_focus_fireteam`) oder der Zeichen-Knopf in der Kopfzeile der Truppkarte fährt die Kamera auf den gewählten Trupp.
- Ist kein Trupp gewählt, geht sie zum ersten eigenen Trupp und wählt ihn.
- Ein weiterer Druck, solange die Kamera noch auf diesem Trupp steht, springt zum nächsten Trupp (am Ende wieder der erste) und wählt ihn. Hat der Spieler die Kamera inzwischen weggeschoben, holt der Druck sie erst wieder zum gewählten Trupp.
- Sind mehrere Trupps gewählt („Alle Trupps“), bleibt die Auswahl beim Durchschalten erhalten; die Kamera geht der Reihe nach von Trupp zu Trupp.
- Ohne eigenen Trupp auf der Karte passiert nichts (kein Fehler, keine Meldung).
- Die Fahrt dauert 0,3 s und läuft weich aus; mit „Bewegungen reduzieren“ (`UiMotion.is_reduced()`) springt die Kamera sofort. Sie läuft auch während der Pause.
- Kartenrand (`_clamp_focus_to_map`) und Zoom bleiben gültig; der Zoom ändert sich nicht.
- Tooltip: „Kamera zum Trupp (Pos1). Nochmal: nächster Trupp“.

### Wahl der Taste
- Pos1 ist in `project.godot` frei und wird im Code nirgends abgefragt; sie bedeutet „zurück zum Ausgangspunkt“ und ist in Strategiespielen für „Kamera zur Einheit“ üblich.
- Die Leertaste scheidet aus: Sie löst bei fokussierten Knöpfen „Drücken“ aus (Truppkarten reagieren auf Enter/Leertaste) und ist im Spiel als Pausentaste naheliegend und dafür freizuhalten.

## Zustandsbesitz
- Die Kamera ist reine Darstellung. Die Fahrt (`glide_focus_to_world_position`) liegt in der 3D-Ansicht `terrain_map_3d_view.gd`, die schon Fokus, Zoom und Kartenrand besitzt; der Tween hängt an der Ansicht.
- Die Truppliste kommt aus dem Runtime-Index (`_get_displayable_fireteam_ids`), die Position aus `_get_selection_anchor_for_fireteam` (Truppführer, sonst erstes Mitglied) über `MissionRuntimeIndex`; kein SceneTree-Scan.
- Die Wahl des Ziels ist eine statische Funktion ohne Zustand (`scripts/mission/fireteam_camera_focus.gd`). Der Controller merkt sich nur, welcher Trupp zuletzt angefahren wurde und wohin (Darstellungsmerker für das Durchschalten, kein Gameplay-Zustand).
- Die Auswahl läuft über den bestehenden Weg `_set_selected_fireteams` wie beim Klick auf die Truppkarte.

## Nicht-Ziele
- Kein Kamerafolgen (die Kamera bleibt nach der Fahrt stehen).
- Kein Umbelegen von Tasten (eigener Punkt in Paket F).
- Keine Änderung an Zoom, Drehen oder WASD.

## Betroffene Dateien
- `project.godot` (neue Aktion `tactical_camera_focus_fireteam`, Pos1)
- `scripts/terrain/terrain_map_3d_view.gd` (Fahrt, Kartenrand auch bei `focus_world_position`)
- `scripts/mission/fireteam_camera_focus.gd` (neu, Zielwahl)
- `scripts/tests/mission_tactical_sandbox_controller.gd` (Taste, Knopf-Handler, Legende)
- `scripts/ui/mission_a5_hud_layout.gd` (Knopf `A5CameraFocusButton` in der Kopfzeile der Truppkarte)
- `scripts/tests/paket_f_kamera_zum_trupp_verifier.gd` (neu)

## Akzeptanz / lokale Prüfung
- `paket_f_kamera_zum_trupp_verifier`: Taste ist Pos1; Taste und Knopf setzen das Kameraziel auf die Truppposition; zweiter Druck geht zum nächsten Trupp; ohne Trupp nichts und kein Fehler; reduzierte Bewegung springt sofort; Fahrt endet am Ziel; Kartenrand begrenzt das Ziel; Zoom bleibt.
- Nachbarn: `camera_wheel_wasd_scaling_verifier`, `playtest_cursor_camera_verifier`.
- Keine langen Einsatzläufe (Nutzerregel).

## Risiken / offen
- Wirkung im echten Einsatz (GM02, Fahrtgefühl, Knopfplatz in der Kopfzeile) nur strukturell geprüft; offen für den Playtest.
- WASD während der 0,3-s-Fahrt wird von der Fahrt überschrieben, bis sie endet.

## Teil 2: Knopf je Truppkarte und auf der Schiffskarte (05.12.2026, Ergänzung des Nutzers)
### Vertrag
- Jede Truppkarte links im Einsatz-HUD hat einen kleinen „ziel“-Knopf links vom Funk-Knopf („Kamera zu diesem Trupp“). Er fährt genau zu diesem Trupp und wählt ihn wie ein Klick auf die Karte. Ein Pos1 danach geht von dort zum nächsten Trupp.
- Die Schiffskarte (`CompactCard`) hat denselben Knopf vor „Details“ („Kamera zu diesem Schiff“). Er fährt zum Schiff dieser Karte; die Truppauswahl bleibt. Ohne Schiff oder ohne bekannte Position passiert nichts.
- Pos1 und der Knopf in der großen Truppkarte bleiben unverändert.

### Zustandsbesitz
- Eine Kamerafunktion für beide: `focus_camera_on_unit(kind, id)` im Controller; sie nutzt dieselbe Fahrt `glide_focus_to_world_position` der Ansicht.
- Truppposition über den Truppanker (Runtime-Index); Schiffsposition über `_ship_world_position`: in der Luft `SimulationRoot.get_air_support_world_pose`, gelandet die Landeabfolge (`_campaign_landed_craft_position`), wie beim Anklicken eines Schiffs.
- Den Knopf baut `MissionA5HudLayout.build_camera_focus_button` (ein Baustein für alle drei Stellen). Der Presenter liest die Schiffskennung beim Klick von der Karte und ruft nur den Controller; kein Zustand im Presenter.

### Zusätzliche Dateien
- `scripts/ui/mission_a5_dropship_presenter.gd` (Freigabe des Dirigenten, nur der Knopf und seine Breite in der Titelrechnung)

### Akzeptanz
- `paket_f_kamera_zum_trupp_verifier`: Truppkarten-Knopf (vorhanden, links vom Funk, fährt zu genau diesem Trupp, wählt ihn, Pos1 danach weiter); Schiff (fährt zum Schiff, Auswahl bleibt, unbekanntes Schiff ohne Wirkung); Schiffskarten-Knopf an der echten `CompactCard` (vorhanden, vor „Details“, fährt zum Schiff der Karte, ohne Schiff nichts).
- Offen für den Playtest: gelandetes Schiff (nur über den Codeweg, der Prüfer nutzt ein fliegendes), Platz in schmalen Truppkarten bei 1280×720.
