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
| Alter Einsatzmaßstab (nur Umrechnung) | `LEGACY_UNITS_PER_METER` | 0,2908 | Kataloge, die noch in diesem Maß stehen |

Neue Konstanten mit diesen Zahlen in anderen Dateien sind verboten; dort `field_asset_scale.gd` laden.

## Referenzgrößen (Sollmaße in Metern)

| Referenz | Sollmaß | Wo festgelegt |
|---|---|---|
| Person in Rüstung (Ruhepose) | 1,80 m hoch (Messbereich 1,70–1,90) | `data/visual/personnel_tripo_soldiers.json` (`human_height_m`, `scale` je Rüstung) |
| Tür (lichte Höhe) | 2,10 m (Toleranz ±0,05) | Modellrevision bzw. `STATION_DOOR_CLEARANCE_METERS` |
| Dropship Cutlass „Entermesser“ (Rumpflänge) | 12,1 m (Höhe 4,3 m), Feldprojektion × 0,88 | `data/frontier_ship_visual_catalog.json` (`scale` 0,22 im Altmaß) |
| Buccaneer | Katalogmaß | `data/frontier_ship_visual_catalog.json` |
| Gebäude (Homepod, Lager/Werkstatt) | Tür 2,10 m, Geschosshöhe ≈ 3 m | `data/visual/structure_model_overrides.json`, `outpost_structure_models.json` |
| Flachplateau / Tafelberg (Referenzort) | Grundfläche 18 m, Höhe 7 m (Stilguide: Relief 6–7,7 m), ±20 % | `data/terrain_3d_asset_mapping.json`, Eintrag `spacekit_rock_large_a` → `reference_mesa` |

## Wo die Größe festgelegt wird (Rangfolge)

1. **Im Modell selbst** (in Metern exportiert, Import `root_scale = 1.0`). Bevorzugt für neue Modelle.
2. **Sonst genau ein zentraler Katalogeintrag je Asset**, in Metern oder als Faktor auf Modelleinheiten:
   `personnel_tripo_soldiers.json` (Figuren), `structure_model_overrides.json` und `outpost_structure_models.json`
   (Gebäude), `frontier_ship_visual_catalog.json` (Schiffe), `terrain_3d_asset_mapping.json` (Requisiten, Felsen,
   Plateaus), `frontier_building_visual_catalog.json` (`field_metres`).
3. Der Darstellungscode multipliziert nur noch: Katalogmaß × `*_UNITS_PER_METER` des Rahmens × erlaubte Variation.

## Erlaubte Variation an der Platzierung

| Asset / Familie | Feld | Bereich | Grund |
|---|---|---|---|
| Tile-Objekte allgemein | `object_scale` in Kartendaten | 1,0 (Altbestand: Editor-Größenfaktor, 0,25–2,5 geklemmt) | Editor-Aktion „skalieren“; Altkarten bleiben ladbar |
| Plateau `spacekit_rock_large_a` (Referenzort) | aus Katalog `size_variation` | ±20 % deterministisch je Feld | natürliche Form, ohne Kartendaten |
| Kulissenfelsen `landscape_kulisse.gd` | Zufall im Code | 1,6–3,7 | Landschaftsring; als Altbestand geführt, Umzug in Katalog offen |

Kartenfelder wie `object_scale`, `scale`, `model_scale` sind Altbestand. Beim Umspeichern einer Karte setzt der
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
| 2D-Notfallkarten `astronautA/B` in `terrain_map_3d_view.gd` | nur für Einheiten ganz ohne Modelleintrag; Prüfer friert die Zahl ein |
| Altliterale in `frontier_model_dust.gd`, `personnel_model_catalog.gd`, `terrain_map_3d_view.gd` | Bestand 05.12.; Prüfer friert die Zahl ein, Umzug offen |
| Szenen unter `scenes/terrain/polisa_station_tripo_*_assembly.tscn`, `scenes/terrain/editor_polisa/*` | nicht-uniforme Baukasten-Anpassung (Deckplatten), kein Modellmaß |
| Szenen unter `scenes/terrain/editor_e4/*` | Editor-Vorschau, Werte identisch mit `outpost_structure_models.json`; Umstellung offen |
| Landschaftsring `landscape_kulisse.gd` | siehe Variation |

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
- die gemessenen Referenzgrößen (Figur, Plateau) außerhalb der Sollmaße liegen.
