# Darstellung: Aschental-Fugen, Station-192-Requisiten, Kartenrand der Offset-Karten (05.12.2026)

Sitzung darstellung-rand, Dirigent: Sitzung dirigent-2. Drei vom Nutzer freigegebene Darstellungsfehler.
Besitz: `scripts/terrain/terrain_map_3d_view.gd`, `scripts/terrain/landscape_ring.gd`. Kartendaten unverändert.

## Ziel / Problem

1. **Aschental** (`maps/satellite_crash_site.json`), ganz herausgezoomt: versetzte Geländeplatten mit hellen Fugen, ein
   durchscheinendes Viertel (Befund aus `BASIS_KARTE_RECHTECK_2026_12_05.md`, Bild `ganz_aschental.png`).
2. **Station 192** (`station_outpost_192x192`): Das Sichtfenster lädt nur einen Teil der Bodenstücke
   (`_hex_plane_window_chunks`), Gebäude, Requisiten und Pads der Ortsausstattung bleiben aber alle sichtbar und schweben
   außerhalb des geladenen Bodens.
3. **GM02** (`Ground_Mission02_128x128`, Offset-Rechteck odd-r) und sinngemäß alle Offset-Rechteck-Karten mit Landschaft:
   an der Kartenkante zur Kulisse kleine helle Himmelsspalten entlang der Hex-Treppe.

## Ursache

1. Aschental besteht aus drei Bodenquellen: dem Referenzgelände (ein Rechteck, 302 × 208 Einheiten, Shader mit
   `fog_disabled`), der Horizontschürze außerhalb der Karte (gleiche Materialien) und den Hexfeldern der übrigen
   512 × 256-Karte. Zwei Fehler:
   - **Nebel:** Die Referenzumgebung ist für die Referenzkamera eingestellt (Nebel ab 212, Dichte 0,57). Beim
     Herauszoomen rückt die orthogonale Kamera weit zurück (Größe 300: Abstand 396). Alle Hexfelder lagen dann im Nebel
     und nahmen den lila Nebelton an, das Referenzgelände und die Schürze nicht. Die Hexstreifen zwischen Referenz und
     Schürze wirkten wie helle Fugen, das große Hexgebiet im Osten wie ein durchscheinendes Viertel. Die „versetzten
     Platten“ sind Referenz und Schürze, getrennt durch diese Streifen.
   - **Naht:** Das Referenznetz endet an einer Geraden, die Hexfelder daneben an einer Zackenlinie. Felder, deren Mitte
     im Referenzrechteck liegt, zeichnen keinen eigenen Boden. Zwischen Gerade und Zacken blieben Dreiecke ohne Boden
     (helle gestrichelte Linie am Referenzrand, auch nah).
2. `_select_tiles_for_visual_render` wählt nur die Felder des Fensters; die Ortsausstattung
   (`place_reference_dressing.gd`, Kinder von `PlaceReferenceDressing`) hing an keiner Stückzuordnung.
3. Der Kulissenring (`landscape_ring.gd`) legt je Feld außerhalb der Karte ein Achsen-Parallelogramm, das Kartennetz
   (`landscape_chunk_mesh.gd`) deckt die Sechsecke der Kartenfelder samt kleinem Rand. An der Hex-Treppe und am oberen
   und unteren Rand decken beide Formen nicht alles; Stücke, die ganz von der Karte gedeckt sind (Zeile 0 und 127),
   bekamen überhaupt keinen Ring. Durch diese Lücken schien der Himmel.

## Änderung

1. `terrain_map_3d_view.gd`
   - `_sync_reference_fog_to_camera`: Nebelbeginn und -ende rücken mit dem Kameraabstand nach hinten; der Abstand hinter
     dem Fokus wächst mit dem Quadrat der Zoomstufe (Größe / Referenzgröße). Bei bloßer Verschiebung blieben ganz
     herausgezoomt lila Streifen. Nah (Abstand bis zur Referenzkamera) unverändert.
   - `_collect_reference_seam_cells`: Felder des Referenzgeländes, deren Sechseck den Rand kreuzt, bekommen eine Hexkappe
     knapp unter `min(Stufenhöhe, Referenzhöhe)`. Unter dem Referenznetz verdeckt, in den Zacken sichtbar. Gilt im
     Nahbild (`_add_tile_visual`) und in der Übersicht (`_set_regional_overview`). Die Kappen bekommen zu tieferen
     Nachbarn Wände (`_add_regional_cliff_faces`), sonst blieben nah helle Punkte. Spielwahrheit bleibt beim
     Referenzgelände.
2. `terrain_map_3d_view.gd`: `_sync_place_dressing_streaming` ordnet jedes Kind der Ortsausstattung einmal je Aufbau
   seinem Ankerstück zu (8 × 8-Bodenstück der Modellmitte, dieselbe Regel wie für Felder) und schaltet es beim
   Fensterwechsel mit dem Stück ein und aus. Nur auf Karten mit Sichtfenster ohne regionalen Pfad; kein Szenenbaum-Scan,
   nur die Zuordnung (36 Knoten auf der Station 192). Die Straßendecke (`_sync_built_road_deck`) wird auf diesen Karten
   nur noch über den Feldern des Fensters gebaut, sonst schwebten dunkle Straßenplatten außerhalb.
3. `landscape_ring.gd`: Unterfüllung. Unter Kartenfeldern bis zwei Felder vom Rand liegt ein eigenes Ring-Viereck je
   Feld (eigene Punkte), Höhe je Ecke = tiefste Stufe der vier anliegenden Felder bzw. Ringhöhe, minus 0,12. Dasselbe
   liegt unter den ersten zwei Ringfeldern vor der Karte, sonst sah die Kamera unter einer höheren Ringkante durch.
   Das Kartennetz bzw. der Ring deckt es von oben; sichtbar wird es nur in den Lücken. Ganz gedeckte Randstücke bekommen dafür ihren
   Ringblock. `landscape_ring.gd` steht jetzt im Kunst-Fingerabdruck des Gelände-Zwischenspeichers.

Zustandsbesitz unverändert: nur Darstellung, keine Spielwahrheit in der Ansicht.

## Nicht-Ziele

Keine Kartendaten (`maps/`), keine Horizontschürze neu modellieren, keine Änderung am Sichtfenster selbst, an
`fireteam_movement_controller.gd`, `mission_tactical_sandbox_controller.gd`, `homebase_screen.gd`, `scripts/meta/*`.

## Relevante Dokumente

`AGENTS.md` Abschnitt 5 (Hotpath), `BASIS_KARTE_RECHTECK_2026_12_05.md`, `KARTE_GM02_RECHTECK_2026_12_05.md`,
`KARTE_STATIONEN_RECHTECK_2026_12_05.md`, `STILGUIDE.md`.

## Akzeptanzkriterien

- Aschental: Proben im Band ± 0,6 Felder um das Referenzrechteck liegen alle auf Boden; der Fokus liegt bei jeder
  Zoomstufe vor dem Nebelbeginn. Bild ganz herausgezoomt: keine Fugen, kein durchscheinendes Viertel.
- Station 192: Jede Requisite ist genau dann sichtbar, wenn ihr Ankerstück geladen ist, auch nach einem Schwenk.
- GM02: Proben um alle 508 Randfelder sind vom Kartennetz (Abdeckregel Auflösung 4 und 8) oder einem Ringdreieck gedeckt.
  Unter jedem Feld des Randbands (Randfelder und zwei Ringfelder davor) liegt eine Fläche unter der Stufe des Feldes.
  Nahbild des Westrands ohne Himmelspunkte.

## Betroffene Dateien

- `scripts/terrain/terrain_map_3d_view.gd`, `scripts/terrain/landscape_ring.gd`
- `scripts/tests/darstellung_rand_verifier.gd` (neu), `scripts/tests/darstellung_rand_capture_probe.gd` (neu)
- `docs/tasks/DARSTELLUNG_RAND_2026_12_05.md`, `docs/tasks/darstellung_rand_2026_12_05/*.png`,
  `docs/IMPLEMENTATION_STATUS.md` (Anhang)

## Lokale Prüfung

Prüfer `scripts/tests/darstellung_rand_verifier.gd` (Teile über `SB_DR_PART=gm02|aschental|station`, ganz rund 20 s):

| Lauf | Ergebnis |
|---|---|
| Endstand | 21/0, Exit 0 |
| alter Ring (`landscape_ring.gd` aus HEAD), Teil gm02 | 1/2: 382 von 73152 Proben offen, 1532 von 1542 Feldern ohne Unterfüllung |
| alte Ansicht (`terrain_map_3d_view.gd` aus HEAD), Teil aschental | 5/3: 6693 von 116768 Nahtproben ohne Boden; Nebelbeginn 212 vor dem Fokus bei Größe 300 (Abstand 396) und 520 |
| alte Ansicht, Teil station | 6/4: 32 Requisiten folgen ihrem Stück nicht, Straßenband über ungeladenem Boden (Start und nach Schwenk) |

Nachbarn (Ausgangswert vor der Änderung jeweils gleich):

| Prüfer | Ergebnis |
|---|---|
| `aschental_pumpstation_verifier` | failures=0 |
| `gebaeude_dach_verifier` | 19/0 |
| `station_outpost_offset_rows_verifier` | 21/0 |
| `gelaende_ge5_kulisse_nebel_verifier` | 9/0 |
| `playtest_20261110_place_dressing_verifier` | 1 FAIL, vorbestehend („saved navigation and LOS cover actual closed exterior geometry“) |
| `landscape_kulisse_verifier` | 47/1, vorbestehend („Kartenrand ohne Wand“ p95 0,425) |

Bildbelege (`scripts/tests/darstellung_rand_capture_probe.gd`, 1920 × 1080 Vulkan, abgelegt auf 1280 px) unter
`docs/tasks/darstellung_rand_2026_12_05/`:

- `aschental_ganz_vorher/nachher.png` (Größe 300): Fugen und lila Viertel weg.
- `aschental_ost_vorher/nachher.png` (Größe 60): Naht Referenz/Hexfelder geschlossen.
- `station_192_fenster_vorher/nachher.png` (Größe 150): Requisiten und Straße nur über geladenem Boden.
- `gm02_rand_west_vorher/nachher.png`, `gm02_rand_west_vergleich.png` (Größe 34): Himmelspunkte an der Hex-Treppe weg
  (blaue Pixel im Kantenbereich 72 → 0).

## Risiken / offene Punkte

- Aschental: Die Hexfelder östlich und westlich des Referenzgeländes bleiben gestufte Hexkappen neben dem glatten
  Referenzgelände; das ist der Kartenstand, kein Darstellungsfehler. Hexkappen am Rand, die tiefer liegen als die
  Referenz, zeigen in den Zacken eine kleine Stufe statt Himmel.
- Die Unterfüllung liegt 0,12 unter der tiefsten anliegenden Stufe. Senkt das Landschaftsnetz an einem Randfeld tiefer ab
  (Wandfuß), kann sie dort knapp durchstoßen; im Bild nicht beobachtet.
- Requisiten über mehreren Stücken folgen nur dem Stück ihrer Mitte; am Fensterrand kann ein Pad halb über
  ungeladenem Boden stehen oder fehlen, obwohl sein Rand schon Boden hat.
