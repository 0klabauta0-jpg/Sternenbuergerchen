# Entermesser: Flieger auf der Sternkarte sichtbar, Anzeigename statt „Cutlass" (06.12.2026)

## Ziel / Problem
Zwei Playtest-Befunde des Nutzers (exe 06.12.2026):
1. „Ich sehe gerade die Cutlass fliegen, aber so ganz offset links an der Seite. Die ist quasi hinter der Liste vom Börner-System."
2. „Die Cutlass heißt Cutlass. Die darf nicht Cutlass heißen. Entermesser heißt die." Gemeint ist das Neutrum: das Entermesser.

## Ursache
1. Die Sternkarte liegt randlos hinter Leiste, Systemliste („Börner / SYSTEM") und Detailband. Mitte und Gesamtansicht richten sich nach der freien Kartenfläche, Marke und 3D-Modell liegen deckungsgleich. Die Kamera folgte dem Schiff aber nie. War die Karte auf die Heimatbasis gezoomt (Doppelklick im Systembaum) oder zur Seite gezogen, flog das Schiff beim Warp-Sprung nach Polisa nach links oben. Es lag zuerst unter der Systemliste und verschwand dann aus dem Bild. In der Gesamtansicht trat der Fehler nicht auf (geprüft bei 1280×720, 1920×1080 und 2560×1080).
2. Mehrere Anzeigetexte nannten das Schiff noch „Cutlass": Auftrag 5, Briefing, Hinweis „Erster Orbitkampf", Tutorial, Raumbegegnung, Ablehnungsgründe, Handel, Gefecht-Start, Punktebudget, Funk („Piraten-Cutlass abgeschossen", über `model_id.capitalize()`) und das Spielerhandbuch.

## Umfang
- `scripts/ui/star_map_canvas.gd`: `_keep_flying_ship_in_view()` nach jeder Reisemeldung und beim Nachgleiten der Marke. Gilt nur im Warp-Sprung für das gewählte, sonst das aktive Schiff. Verlässt die Marke die freie Fläche (abzüglich Markengröße und 24 px Rand), gleitet die Kamera mit gleichem Zoom auf das Schiff (`_glide_camera`, mit reduzierter Bewegung sofort). Während der Spieler zieht oder die Kamera gleitet, wird nicht nachgeführt.
- Anzeigetexte auf „Entermesser" mit richtigen Artikeln: „Feindliches Entermesser besiegen", „das feindliche Entermesser", „ein Entermesser". Funk: `SimulationRoot.AIR_HOSTILE_DISPLAY_NAMES` (`cutlass` → `Entermesser`), sonst wie bisher `capitalize()`.
- Generator `build_campaign_chapter_one.py` und Spielerhandbuch `docs/handbook/handbuch.html` angeglichen.
- Vertrag: `docs/dev/orbit_quantum_travel_contract.md`, Abschnitt Sternkartenkamera.

## Nicht-Ziele
- Keine Kennung, kein Dateiname, kein Code-Bezeichner geändert. Diese bleiben: `cutlass`, `cutlass_01`, `hostile_cutlass`, `cutlass_contact`, `enemy_cutlass_destroyed`, `ship:cutlass`, `polisa_ship_cutlass`, `cutlass_hull`.
- Buccaneer: ihr deutscher Name kommt aus der Sitzung „Befehlsleiste". Hier wurde sie nicht angefasst.
- `data/reference/*` (datierte Fremdreferenzen) und interne Entwicklerdokumente bleiben unverändert. Sie werden nicht angezeigt.
- Kein Kamera-Nachführen im Orbit oder am Boden.

## Akzeptanzkriterien
- Im Warp-Sprung liegt die Marke des eigenen Schiffs ganz in der freien Kartenfläche und unter keinem Panel, auch wenn die Karte vorher gezoomt oder weggezogen war. Das 3D-Modell liegt auf der Marke.
- In der Gesamtansicht wird nicht nachgeführt; sie bleibt Gesamtansicht.
- Kein angezeigter Text enthält „Cutlass". Gemeint sind Daten-JSON, Karten, Zeichenkettenliterale in Skripten, Szenen, Generator und Handbuch. Die Kennungen bleiben unverändert, die Artikel stimmen.

## Betroffene Dateien
`scripts/ui/star_map_canvas.gd`, `scripts/core/simulation_root.gd`, `scripts/core/campaign_space_encounter.gd`, `scripts/meta/{campaign_space_encounter_presenter,campaign_tutorial_presenter,meta_layer_flow,singleplayer_runtime_adapter,skirmish_points_catalog}.gd`, `data/{campaign_hint_arrows.json, mission_scenarios/buccaneer_rescue.json, singleplayer/{job_briefings,trade_offers,ship_equipment}.json, skirmish/prepared_starts.json}`, `scripts/tools/build_campaign_chapter_one.py`, `docs/handbook/handbuch.html`, `docs/dev/orbit_quantum_travel_contract.md`. Neu sind `scripts/tests/sternkarte_flieger_sichtbar_verifier.gd` und `scripts/tests/entermesser_anzeigename_verifier.gd`.

## Lokale Prüfung
- `sternkarte_flieger_sichtbar_verifier` 74/0, vorher 60/14. Rot waren die Fälle „Heimatbasis gezoomt" und „Karte weggezogen". Der Prüfer baut die Sternkarte unter einer CanvasLayer wie `meta_layer_flow`. Sie ist zuerst versteckt und wird dann gezeigt. Die Prüfung fliegt den echten gebogenen Sprungkurs (`GRID.route_point`) von der Heimatbasis nach Polisa und misst Marke, 3D-Modell, freie Fläche und Panel-Rechtecke. Mit `SB_FLIEGER_NATIV=1` läuft er mit Projektstreckung bei 1920×1080 und 2560×1080 grün.
- `entermesser_anzeigename_verifier` 12/0. Er durchsucht 127 JSON-Dateien und 794 Skripte und prüft die Artikel sowie die unveränderten Kennungen.
- Nachbarprüfer: siehe Status in `docs/IMPLEMENTATION_STATUS.md`.
- Bildbeleg 1280×720 vorher und nachher (Notizordner `entermesser_flieger/`). Vorher: Das Schiff klebt links an der Liste „Börner / SYSTEM". Nachher: Es steht in der freien Karte.

## Risiken / offene Punkte
- Die geliehene Importablage kennt die Warp-Bilder und die Draufsicht vom 05.12. nicht. Das ergibt `ERROR`-Ladezeilen. Die Draufsicht lädt über den vorhandenen Rückfall trotzdem. Mit eigenem Import fehlen diese Zeilen.
- Playtest: Fühlt sich das Nachgleiten bei stark gezoomter Karte (mehrere Gleitschritte je 3-s-Sprung) gut an?
- Fremdtexte aus alten Spielständen (z. B. ein gespeicherter Schiffsname „Cutlass") werden nicht umgeschrieben. Alte Spielstände verfallen ohnehin.
