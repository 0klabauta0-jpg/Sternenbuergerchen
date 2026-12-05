# Vertrag: Modellgrößen zentral (model_scale_contract)

Stand 05.12.2026. Gilt für alle 3D-Modelle (GLB, prozedurale Modellbausteine), die im Spiel eine physische Größe
darstellen: Figuren, Gebäude, Schiffe, Requisiten, Felsen und Plateaus. Ergänzt [Stilguide](../../STILGUIDE.md),
[Grafikreferenz- und Revisionsvertrag](graphics_reference_revision_contract.md) und
[Hex-Vertrag](hex_grid_v1_contract.md). Task: [MODELLGROESSEN_ZENTRAL](../tasks/MODELLGROESSEN_ZENTRAL_2026_12_05.md).

## Grundsatz

Jedes Modell hat seine Weltgröße **genau einmal** festgelegt. Platzierungen (Karten, Szenen, Code) setzen Größe 1
oder einen in diesem Vertrag dokumentierten Variationsbereich. Ein zweiter Faktor an der Platzierung ist ein Fehler,
weil er beim nächsten Umbau (z. B. Hochskalieren einer Karte) stehen bleibt und das Modell falsch groß macht.

## Einheit

- Modelle werden in **Metern** gebaut bzw. beschrieben.
- Die Umrechnung Meter → Welteinheiten hängt nur vom Darstellungsrahmen ab und steht ausschließlich in
  [`scripts/terrain/field_asset_scale.gd`](../../scripts/terrain/field_asset_scale.gd):

| Rahmen | Konstante | Welteinheiten je Meter | Bemerkung |
|---|---|---:|---|
| Einsatzkarten, Polisa (festes Spielhex) | `UNITS_PER_METER` | 1,1632 | = `LEGACY_UNITS_PER_METER` 0,2908 × `FACTOR` 4,00 |
| Heimatbasis (eigenes Viertelraster) | `HOME_UNITS_PER_METER` | 0,3383 | Figur 0,609 WE bei 1,80 m |
| Alter Einsatzmaßstab (nur Umrechnung) | `LEGACY_UNITS_PER_METER` | 0,2908 | Übergang für Leser im Altmaß (`legacy_scale`) |

Kataloge tragen `metres_per_unit` (Meter je Modelleinheit; GLB in Metern = 1,0). Umrechnung nur über
`field_asset_scale.gd`: `world_scale(metres_per_unit, units_per_meter)` für den Rahmen, `legacy_scale(metres_per_unit)`
nur noch für die Editor-Vorschau E4 (alter Editormaßstab) und die Vorgängerrevisionen alter Checkpoints. Die Einsatzansicht
liest `metres_per_unit` direkt (Restplan Teil 2, 05.12.2026); Kataloge liefern kein Übergangsfeld `scale` mehr.

Neue Konstanten mit diesen Zahlen in anderen Dateien sind verboten; dort `field_asset_scale.gd` laden.

Der Fußstaub der Modelle (`frontier_model_dust.gd`) ist in beiden Rahmen 0,6 m hoch: Heimatbasis mit
`HOME_UNITS_PER_METER`, Einsatz (Außenposten, Gebäude, Requisiten, Felsen) mit `UNITS_PER_METER`.

## Referenzgrößen (Sollmaße in Metern)

| Referenz | Sollmaß | Wo festgelegt |
|---|---|---|
| Person in Rüstung (Ruhepose) | 1,80 m hoch (Messbereich 1,70–1,90) | `data/visual/personnel_tripo_soldiers.json` (`human_height_m`, `metres_per_unit` je Rüstung) |
| Tür (lichte Höhe) | 2,10 m (Toleranz ±0,05) | Modellrevision bzw. `STATION_DOOR_CLEARANCE_METERS` |
| Dropship Cutlass „Entermesser“ (Rumpflänge) | 12,1 m (Höhe 4,3 m); Feldfaktor 0,88 = `metres_per_unit` 0,7565 × `UNITS_PER_METER` | `data/frontier_ship_visual_catalog.json` (`metres_per_unit`), `frontier_ship_visuals.physical_ground_scale` |
| Buccaneer | Katalogmaß | `data/frontier_ship_visual_catalog.json` |
| Gebäude (Homepod, Lager/Werkstatt) | Tür 2,10 m, Geschosshöhe ≈ 3 m | `data/visual/structure_model_overrides.json` (Heimatbasis), `outpost_structure_models.json` (`metres_per_unit`, `outpost_structure_models.world_scale`) |
| Flachplateau / Tafelberg (Referenzort) | Grundfläche 18 m, Höhe 7 m (Stilguide: Relief 6–7,7 m), ±20 % | `data/terrain_3d_asset_mapping.json`, Eintrag `spacekit_rock_large_a` → `reference_mesa` |

## Wo die Größe festgelegt wird (Rangfolge)

1. **Im Modell selbst** (in Metern exportiert, Import `root_scale = 1.0`). Bevorzugt für neue Modelle.
2. **Sonst genau ein zentraler Katalogeintrag je Asset**, in Metern oder als Faktor auf Modelleinheiten:
   `personnel_tripo_soldiers.json` (Figuren), `structure_model_overrides.json` und `outpost_structure_models.json`
   (Gebäude), `frontier_ship_visual_catalog.json` (Schiffe), `terrain_3d_asset_mapping.json` (Requisiten, Felsen,
   Plateaus), `frontier_building_visual_catalog.json` (`field_metres`), `place_model_metres.json`
   (Ortsausstattung der Einsatzkarten, nur Modelle, die nicht in Metern vorliegen; sonst 1,0 bzw. Schiffskatalog).
3. Der Darstellungscode multipliziert nur noch: Katalogmaß × `*_UNITS_PER_METER` des Rahmens × erlaubte Variation.

## Erlaubte Variation an der Platzierung

| Asset / Familie | Feld | Bereich | Grund |
|---|---|---|---|
| Tile-Objekte allgemein | `object_scale` in Kartendaten | 1,0 (Altbestand: Editor-Größenfaktor, 0,25–2,5 geklemmt) | Editor-Aktion „skalieren“; Altkarten bleiben ladbar |
| Ortsausstattung (`place_presentation.props` / `structures`) mit `"field_metres": true` | `scale` bzw. `model_scale` = Platzierungsfaktor, fehlt bei 1 | 0,25–2,5 (Editor-Größenfaktor; Felsbrocken der Absturzstelle 0,47–0,76) | Weltfaktor = Faktor × `metres_per_unit` × `UNITS_PER_METER` (`scripts/terrain/place_model_scale.gd`); ohne `field_metres` ist der Wert Altbestand (fertiger Weltfaktor) |
| Plateau `spacekit_rock_large_a` (Referenzort) | aus Katalog `size_variation` | ±20 % deterministisch je Feld | natürliche Form, ohne Kartendaten |
| Kulissenfelsen `landscape_kulisse.gd` | Zufall im Code | 1,6–3,7 | Landschaftsring; als Altbestand geführt, Umzug in Katalog offen |

Kartenfelder wie `object_scale`, `scale`, `model_scale` ohne `field_metres` sind Altbestand. Beim Umspeichern einer Karte setzt der
Kartenbesitzer sie auf 1, sobald der Katalog die Größe trägt (Liste im Task).

## Verboten

- Größenfaktoren in Import-Einstellungen eines einzelnen Modells, die nicht im Katalog dokumentiert sind.
- Ein Modell an mehreren Stellen gleichzeitig skalieren (Katalog **und** Karte **und** Code).
- Modelle „auf ein Feld einpassen“ (Bounds → Feldbreite), wenn sie eine echte Weltgröße haben. Ausnahme: reine
  Spiel-Deckungsmarken, die eine Hexzelle darstellen (`homebase_rock_visual.gd`), siehe Ausnahmeliste.
- Zahlen 1,1632 / 0,3383 / 0,2908 / 4,0 als neue Literale außerhalb von `field_asset_scale.gd`.
- Ein stiller Rückfall auf alte Figurenmodelle (Kenney, `citizens_pass02`) im regulären Spielweg.

## Ausnahmeliste (vom Prüfer zugelassen)

| Stelle | Grund |
|---|---|
| `scripts/terrain/homebase_rock_visual.gd` | Deckungsfels stellt genau eine Hexzelle mit Spielhöhe dar (Sicht/Deckung) |
| `scripts/terrain/frontier_place_props.gd` kleine Requisiten (Konsole, Container, Fässer, Schüssel) | prozedural in Metern gebaut |
| Einheit ohne Modell in `terrain_map_3d_view.gd` | zeigt `scripts/terrain/model_error_marker.gd` (1,8 m, „Modell fehlt“); keine 2D-Notfallkarte, keine Kapsel, kein Ersatz nach Namen (Teil 2) |
| Ortsausstattung mit Wert 1,0 (Freihafen-Bausatz `fh_*` in `trade_outpost`), Szenen `.tscn` (`station_outpost_*` 0,85) und `fortified_outpost` (Gebäude ein Viertel bis ein Drittel des Einsatzmaßes) | Altbestand ohne `field_metres`; Angleichen wäre sichtbar und braucht eine Entscheidung |
| Szenen unter `scenes/terrain/polisa_station_tripo_*_assembly.tscn`, `scenes/terrain/editor_polisa/*` | nicht-uniforme Baukasten-Anpassung (Deckplatten), kein Modellmaß |
| Landschaftsring `landscape_kulisse.gd` | siehe Variation |
| Vorgängerrevisionen alter Checkpoints (`field_scale_checkpoint_map._restore`) | tragen die Marke `outpost_legacy_scale`; `outpost_structure_models.entries_for_map` zeigt die Außenposten dort im Altmaß, damit Hüllen und Fingerabdrücke gleich bleiben. Aktuelle Karten: Katalog in Metern |

## Sichtbare Größe und Sperren

Wird ein Modell größer als sein Feld, muss der Kartenbesitzer die überdeckten Felder sperren. Sichtbares und
Begehbares müssen übereinstimmen. Für Plateaus liefert `mesa_footprint_radius(seed, upm)` in `scripts/terrain/frontier_place_props.gd` den
Radius aus dem Katalog (seed = `q * 1709 + r * 73`). Die Darstellung verändert keine Navigation.

## Prüfung

`scripts/tests/model_scale_contract_verifier.gd` wird rot, wenn

- eine `.import`-Datei eines Modells `root_scale` ≠ 1 setzt,
- eine Szene außerhalb der Ausnahmeliste ein Modell mit Skala ≠ 1 instanziert,
- Code außerhalb von `field_asset_scale.gd` die Maßstabsliterale neu einführt (Liste bekannter Altstellen im Prüfer),
- der reguläre Figurenweg nicht auf den Tripo-Satz auflöst,
- ein Katalog (Figuren, Schiffe, Außenposten) wieder ein Altmaß-Feld `scale` statt `metres_per_unit` trägt oder sich die
  sichtbaren Größen gegenüber dem eingefrorenen Vorher-Stand ändern (Figur, Schiffe 0,88, Außenposten, Editor-E4-Basen),
- eine Szene unter `scenes/terrain/editor_e4/` wieder einen eigenen Faktor trägt (Vorschau baut `editor_e4_catalog_model.gd`),
- eine Einsatzkarte (GM02, Händlerposten, Windbruch, Absturzstelle) wieder eigene Modellskalen ohne `field_metres` oder
  Außenposten-Skalen trägt, sich die Summe der Weltfaktoren ihrer Ausstattung ändert oder `place_model_metres.json` ein
  Modell des Gebäudekatalogs führt,
- eine Einheit ohne Modell etwas anderes als die Fehlermarke zeigt,
- die gemessenen Referenzgrößen (Figur, Plateau) außerhalb der Sollmaße liegen.
