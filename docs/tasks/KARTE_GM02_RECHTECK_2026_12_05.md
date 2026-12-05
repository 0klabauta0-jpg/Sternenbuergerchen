# GM02 Relaisgrat: Kartenform umstellen (05.12.2026)

> **Zielform offen (Stand 05.12.):** Der Nutzer klärt noch, ob die Karten Offset-Rechtecke oder „richtig ausgerichtete
> Parallelogramme“ werden. Die Abschnitte „Wahl des Rechtecks“, „Füllung“ und „Akzeptanz“ beschreiben bisher nur
> **Variante A (Offset-Rechteck)** als Planungsstand, nicht als Festlegung. Bestand, Inhaltslage, Prüferliste und
> Risiko 1 (Kartenhistorie) gelten für jede Zielform, die Felder abschneidet oder hinzufügt.

Sitzung karte-gm02-rechteck, Dirigent: Sitzung dirigent-2. Vorbild: `BASIS_KARTE_RECHTECK_2026_12_05.md` (Heimatbasis).

## Ziel / Problem

`maps/Ground_Mission02_128x128.json` (GM02, Orte Relaisgrat und Shady Research Lab) ist ein axiales Parallelogramm:
jede Zeile r hat q = 0..127. In der Ebene (x = q + r/2, z = √3/2·r) läuft der linke und rechte Rand
entlang der 60°-Achse, quer zu den Gebäudeachsen. Ziel ist ein Offset-Rechteck (odd-r) wie bei GM01, Aschental,
Handelsposten und Windbruch. Dazu wird je Zeile das Dreieck auf einer Seite abgeschnitten und auf der anderen
Seite angesetzt. Das Gelände läuft an den neuen Rändern ohne Naht weiter.

## Ursache / Sinnhaftigkeit

Die Kartenform ist reine Datenform. `TerrainMapData` nimmt jede Zellmenge, negative q eingeschlossen
(GM01: q −60..84). Kein Loader erzwingt das Parallelogramm. Die Umstellung ist deshalb eine Datenkonvertierung
ohne Laufzeitcode.

## Bestand (gemessen am 05.12. auf `d73b2b40c`)

- 16384 Felder, q 0..127, r 0..127; `grid_origin` (0,0), `grid_size` 128×128.
- Höhen: 0 (12303), 1 (22, Rampen), 2 (3175), 4 (829), 6 (55).
- 32 Rampenfelder, 227 Straßenfelder, 1779 Felder `frontier_scene_solid`, 605 Felsen `glut_sandstone_04`.
- **Der Generator `tools/build_ground_mission02.py` erzeugt die heutige Karte nicht mehr.** Nach ihm haben
  sieben Werkzeugläufe die Karte verändert: Tripo-Modelle (N3), Nebenorte versetzt, Standard-Landedecks,
  Feldeinbauten, Referenzlandschaft, Klippenrelief 1,5 (`scripts/tools/place_planet_cliffs.py`),
  Tafelberge und Rampenwege (`scripts/tools/place_regional_plateau_paths.py`).
  Ein Neulauf des Generators weicht in 3424 Feldern ab (Objekte, Höhen in 230 Feldern, Pads, Props).
  Die Karte wird deshalb **nicht neu erzeugt**, sondern umgeformt: Bestandsfelder bleiben bytegleich, nur
  neue Felder und das alte Randband kommen aus der Generatorregel.
- Marker liegen in alten Iso-Pixeln. Ebene = (x/128 + y/64, y/64 − x/128). Die Szenarien
  (`ground_mission02_128x128`, `flak_silence`, `relay_ridge_visit`, `shady_lab_visit`, `side_lab_cold_samples`,
  `side_relay_silence`) nennen Marker nur per Kennung. Sie bleiben unverändert.

## Wahl des Rechtecks (Variante A, nicht festgelegt)

Zeile r bekommt q = 40 − ⌊r/2⌋ … 167 − ⌊r/2⌋, also Ebene x ∈ [40, 168), Zeilen r = 0..127 unverändert.
Umsetzung mit `offset_q_range(r, col_min=40, cols=128)` aus `scripts/tools/reshape_homebase_offset_rows.py`.

Warum nicht `middle_row_col_min` (ergäbe col_min 32, x ∈ [32, 160))? Der Inhalt von GM02 liegt bei
x 55,5 … 155,5. Pad Alpha beginnt links bei x 55,5, die Oststeig-Rampe liegt bei x 155,5. Bei x0 = 32 bliebe
rechts nur ein Rand von 4,5 Feldern bis zur Rampe, und der neue Randwall (bis 7 Felder) würde den
Rampenfuß zuschütten. x0 = 40 lässt links 15,5 und rechts 12,5 Felder Abstand.

Zahlen für x0 = 40: 14192 Felder bleiben, 2192 fallen weg, 2192 kommen neu dazu. Die Summe bleibt 16384,
`grid_size` bleibt 128×128.

### Was liegt heute im abgeschnittenen Dreieck?

| Inhalt | im Schnitt | Verbleib |
|---|---|---|
| Marker (8), Patrouillenpunkte (9) | 0 | unverändert |
| Pads (gm02_pad_alpha, gm02_pad_bravo, shady_lab_pad, relay_ridge_pad) | 0 | unverändert |
| Props (60, auch 2 Tafelberge, Hagel, Donnerkeil) | 0 | unverändert |
| Außenposten-Hüllen (relay_ridge, shady_lab, Lifte) | 0 | unverändert |
| Rampen (32), Straßen (227), Gebäudefelder | 0 | unverändert |
| Felsen `glut_sandstone_04` | 108 | entfallen, neue Felder bekommen Felsen nach Generatorregel |
| Gelände | 2192 Felder (Höhe 0: 1694, 2: 365, 4: 133) | entfallen |

Damit muss nichts verlegt werden. Feldkoordinaten aus Prüfern bleiben gültig, z. B. (16,104), (109,34),
(84,82), (90,85) und (81,86).

## Füllung der neuen Randfelder (keine Naht)

Der Generator bewertet alle Höhenformen in Ebenenkoordinaten: Plateau, Kuppe, 12 Höhenblobs bis Stufe 6,
Flussbett und Rauschen. Er läuft deshalb über die alte Grenze hinaus stetig weiter. Nur der Randwall
(`border()`, Höhe 2/4 innerhalb von etwa 7 Feldern zum Rand) hängt an der alten q-Grenze.

1. `border()` wird rechteckig: Abstand in Offset-Spalten `col = q + ⌊r/2⌋ − 40` und Zeilen,
   also `min(col, 127 − col, r, 127 − r)`.
2. Neue Felder bekommen `design_level` mit dem neuen Rand, dazu Oberfläche (Fels ab Stufe 2,
   Sand am Flussbett) und Felsen nach den Hash-Regeln des Generators. Es gibt keine Modell-Skala für neue
   Platzierungen außer der heutigen Felsregel. Die Skala gehört der Sitzung modellgroessen-zentral, siehe Risiken.
3. **Altes Randband:** In 1152 erhaltenen Feldern mit Abstand < 8 zur alten Schrägkante (q < 8 oder q > 119)
   liegt der alte Randwall, 479 Felder über Stufe 0. Er würde als diagonaler Grat durch die Karte laufen.
   Diese Felder werden mit derselben Regel und dem neuen Rand neu bewertet. Ausgenommen bleiben Felder in
   höchstens 2 Feldern Abstand zu Pad, Prop-Hülle, Marker, Patrouillenpunkt, Straße oder Rampe. Außerhalb des
   Bandes bleibt jedes Feld bytegleich.
4. Danach läuft der Generator-Glättungsschritt (keine Ein-Feld-Nadeln oder -Löcher) nur über neue Felder und
   Bandfelder.
5. Prüfung der Naht: An der Grenze zwischen Band und unverändertem Bestand weicht kein Feld mehr ab als die
   Generatorregel ohne Rand selbst. Höhensprünge ohne Rampe gibt es nur zwischen Stufen, die der Generator
   auch im Inneren erzeugt. Höchststufe bleibt 6.

Metadaten: `mark_offset_layout(data, 40, 0, 128, 128)` setzt `place_world.layout = odd_r_offset`,
`offset_min` und `axial_min`, dazu `place_world.reshape` mit Tasknamen.

Werkzeug: neuer Einstieg in `tools/build_ground_mission02.py`, z. B. `--reshape-offset`. Er liest die
aktuelle Karte, importiert `reshape_rows`, `offset_q_range` und `mark_offset_layout` aus dem
Heimatbasis-Konverter (keine Kopie) und ist idempotent: Ein zweiter Lauf erkennt das Layout und tut nichts.
Der Neubau-Pfad des Generators (`main`) nutzt dieselbe Zellmenge und denselben Rand, damit ein späterer
Neubau ebenfalls ein Rechteck ergibt.

## Prüfer

Direkt auf GM02 (kurz, headless):
- `ground_mission02_relay_ridge_verifier.gd`. GM02-eigener Prüfer, wird erweitert: odd-r-Zeilen
  (je Zeile genau 128 Felder ab 40 − ⌊r/2⌋), keine Doppelten, alle Marker, Patrouillen, Pads, Props und
  Hüllen im Rechteck, Höchststufe 6, keine Naht am Band und 32 Rampenfelder.
- `task_413_terrain_theme_packs_ground_mission_variant.gd` mit festen Feldern (16,104), (109,34), (84,82).
- `editor_e1_eight_maps_load_verifier.gd`, `field_fixtures_verifier.gd`, `outpost_blocking_verifier.gd`,
  `n3_einsatzkarten_modelle_verifier.gd`, `landscape_kulisse_verifier.gd`, `small_outposts_locations_verifier.gd`,
  `luftraum_satellit_probe.gd` (Teil 1: GM02 ganz im Luftraum).
- Kartenhistorie: `field_scale_regional_verifier.gd`, `field_outpost_sites_verifier.gd`,
  `field_standard_pads_verifier.gd` (siehe Risiko 1).

Vorher schon rot, wegen L2 nicht Teil dieses Auftrags: `air_arrival_circle_verifier.gd`,
`air_defense_approach_landing_verifier.gd`, `approach_profile_flow_verifier.gd`. Ausgangswert vor der Änderung
festhalten und nachher nur „nicht schlechter“ belegen. Ihre Felder (90,85) und (81,86) bleiben erhalten.

## Akzeptanz (Variante A, nicht festgelegt)

- Jede Zeile r = 0..127 hat genau die Felder q = 40 − ⌊r/2⌋ … 167 − ⌊r/2⌋. Insgesamt sind es 16384 Felder,
  keines doppelt, `grid_size` 128×128.
- Erhaltene Felder außerhalb des Bandes sind bytegleich. Axiale Koordinaten ändern sich nicht.
- Alle Marker, Patrouillenpunkte, Pads, Props und Außenposten-Hüllen liegen im Rechteck. Alle Marker sind
  vom Landefeld aus erreichbar (Prüfer).
- An den neuen Rändern und am alten Band gibt es keine Naht. Die Höhen bleiben bei 0–6 mit Randwall entlang
  der Rechteckkanten.
- Bildbelege: vorher und nachher ganz herausgezoomt, dazu eine Nahaufnahme einer neuen Randkante.
  Gerendert mit eigenem Import-Cache, ohne weiße oder pinke Flächen.

## Betroffene Dateien (eigene)

- `maps/Ground_Mission02_128x128.json`
- `tools/build_ground_mission02.py`
- `scripts/tests/ground_mission02_relay_ridge_verifier.gd` (GM02-eigener Prüfer)
- `docs/tasks/KARTE_GM02_RECHTECK_2026_12_05.md`, `docs/IMPLEMENTATION_STATUS.md` (Anhang)

## Risiken / offene Punkte

1. **Kartenhistorie für alte Spielstände (außerhalb meiner Dateien, an Dirigent gemeldet).**
   `scripts/mission/field_scale_checkpoint_map.gd` baut frühere GM02-Stände aus der *aktuellen* Karte per
   Feld-Patch zurück. GM02 steht dort in fünf Tabellen: `REFERENCES`, `OUTPOST_REFERENCES`,
   `STANDARD_PAD_REFERENCES`, `FIXTURES_REFERENCES` und `PLANET_CLIFFS_REFERENCES`.
   `_apply_patch` verlangt, dass jedes Patch-Feld existiert. Fallen Felder weg, liefert die Rekonstruktion
   `null`. Kommen Felder dazu, stimmt der Fingerabdruck nicht mehr. Die drei Historienprüfer werden für GM02 rot.
   Alte Spielstände dürfen verfallen. Vorschlag: GM02 aus den fünf Tabellen nehmen und die fünf
   Dateien `data/reference/field_scale_legacy/{Ground_Mission02_128x128, Ground_Mission02_128x128_before_field_fixtures,
   Ground_Mission02_128x128_before_standard_pads, gm02_before_outpost_sites, gm02_before_plateau_paths}.json` löschen. Das braucht Freigabe
   oder eine andere Sitzung.
2. Felsen auf neuen Feldern nutzen `object_scale` wie die bestehende Generatorregel. Falls modellgroessen-zentral
   neue Platzierungen ohne eigene Skala verlangt (wie im Heimatbasis-Konverter), lasse ich `object_scale` weg.
   Das stimme ich vor Phase 2 ab.
3. `place_regional_plateau_paths.py` und `place_planet_cliffs.py` prüfen einen Fingerabdruck der alten Karte.
   Sie laufen danach nicht mehr auf GM02. Das ist gewollt, denn es sind einmalige Werkzeuge.
4. Kulisse und Landschaftsring richten sich nach den Kartengrenzen. Das Bild prüft, dass sie dem Rechteck
   folgen.

## Lokale Prüfung

Phase 2: Konverter laufen lassen, die Prüfer oben in kleinster Auswahl einzeln mit Ergebniszeilen,
Bildbelege mit eigenem Cache. Die Ergebnisse trägt Phase 2 hier nach.
