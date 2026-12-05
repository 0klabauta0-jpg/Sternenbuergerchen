# Karten-Grundfläche an der Gebäudeausrichtung (Iso-Ansicht), 05.12.2026

## Ziel / Problem

Nutzerbefund: In der Iso-Standardansicht stehen die Gebäude mit einer Ecke unten links, ihre Kante läuft nach rechts oben.
Die Grundfläche der Karte kippt dagegen von derselben Ecke nach links oben. Beim Herauszoomen wirkt das falsch,
schon der Umriss allein stört. In der Heimatbasis liegt zusätzlich ein braunes Kreuz in der Mitte, das genau dieser
schrägen Linie folgt. Wunsch: Felder, Hex-Koordinaten, Navigation und Spielstände unverändert lassen, nur die
sichtbare Grundfläche und das Kreuz an die Gebäudeachsen angleichen.

## Diagnose (Bildbelege, 1920 × 1080, nicht kopflos)

Aufnahmen mit `scripts/tests/karten_grundflaeche_capture_probe.gd` (Ordner `karten_grundflaeche_iso_2026_12_05/`):

- `basis_*`: echte begehbare Heimatbasis (`scenes/meta/explorable_homebase.tscn`) mit ihrer Standardkamera
  (Gier 24°, Neigung 40°, Größe 22) und herausgezoomt (Größe 120).
- `heimatbasis_*`, `aschental_*`: reine Kartenansicht mit Iso-Standardkamera (Gier 45°, Neigung 40°), Größe 30 und weit.

![Kartenrand gegen Gebäudeachse](karten_grundflaeche_iso_2026_12_05/diagnose_heimatbasis_rand_markiert.png)

![Straßenkreuz](karten_grundflaeche_iso_2026_12_05/diagnose_heimatbasis_kreuz_markiert.png)

### Ursache der Neigung

- Die Heimatbasis-Karten `maps/homebase_frontier_exploration.json` und `maps/campaign_intro_base.json` sind als
  **axiales Parallelogramm** gespeichert: jede Zeile r = −30…67 enthält q = −30…65 (96 × 98 = 9408 Felder).
- Ebene nach `hex_grid_v1_contract.md`: x = q + r/2, z = √3/2·r. Kanten mit konstantem r laufen entlang Welt-x,
  Kanten mit konstantem q laufen entlang der r-Achse, also 60° zur x-Achse statt 90°.
- Gebäude, Landedecks und gebaute Pfade stehen in Welt-x/z. Bei Gier 24° erscheint Welt −z im Bild nach rechts oben,
  die r-Achse (−r) dagegen leicht nach links oben. Genau das ist der beschriebene „Kopfknoten“ (rote gegen grüne Linie).
- Der Boden besteht aus einer Hexkappe pro Feld (`_add_ground_model_visual`/`_queue_ground_model_batch` in
  `terrain_map_3d_view.gd`). Der Umriss ist also exakt die Feldmenge. Die Heimatbasis nutzt keine Landschaft/Kulisse
  (`_landscape_active` braucht Höhenstufen), dahinter liegt nur Himmel.
- **Aschental** (`maps/satellite_crash_site.json`, 512 × 256) ist in versetzten Zeilen gespeichert. Seine Fläche ist in
  der Ebene ein Rechteck (x −170…341,5, z −93,5…127,3) und folgt damit bereits den Gebäudeachsen. Dort ist keine
  Änderung nötig (Bilder `aschental_*_vorher/nachher` zur Kontrolle).

### Ursache des Kreuzes

- In beiden Heimatbasis-Karten liegen 357 Felder mit `surface_type = "road"`: ein Band r = 10…18 (q = 1…34) entlang
  Welt-x und ein Arm q = 8…10 (r = 1…26) entlang der schrägen r-Achse. Die Karte stammt aus der Vorlage
  `frontier_workyard_24x20` (axial hochskaliert), das Kreuz ist ein Rest davon.
- Gezeichnet wird es vom Bodenshader `shaders/terrain/frontier_ground.gdshader`: Das Straßengewicht der
  Oberflächenmaske (`weights.r` → `tile_road`) blendet die Plattentextur `boden_08_bodenplatten_graubraun` ein.
  Zusätzlich bekommen Straßenfelder ein eigenes Material (`paved_surface`, Straßenfarbe), das Staub und Krustenbild
  verändert.
- **Funktion:** Für das Spiel ist es Kartenwahrheit (Oberfläche, Wegkosten). Die Heimatbasis läuft aber über ihre
  eigene Basisnavigation (Personal-Laufzeit bzw. `base_interior_navigation.gd`) und zeigt ihre echten Wege als gebaute Pfade
  (`HomebaseBuiltPaths`, graues Band mit Strichmarkierung) und Landedecks. Optisch ist das Kreuz deshalb ohne Aufgabe;
  der Shader-Kommentar zur Heimatbasis sagt bereits: „The base uses built paths, not a paint map of road/sand tiles.“

## Stopp-Kriterium

Beides lässt sich ohne Eingriff in Hex-Koordinaten, Kartendaten, Spielstände oder Navigation lösen. Daher umgesetzt.

## Umsetzung (einfachste Lösung, reine Darstellung)

1. **Bodenschürze** (`explorable_homebase.gd`, `_build_ground_apron`): eine flache Fläche in Welt-x/z, 4 % einer
   Feldhöhe unter den Hexkappen, so groß wie die Karte plus 320 Felder Rand. Sie nutzt den Heimatbasis-Bodenshader
   mit denselben Kacheln, liest aber die Oberflächenmaske nicht (neuer Schalter `surface_mask_neutral`; sonst würde die
   am Rand festgeklemmte Maske Randfelder als lange Streifen nach außen ziehen). Keine Kollision, keine Felder;
   Auswahl und Navigation lesen weiter die Kartendaten.
2. **Kreuz entfernt**, nur in der Heimatbasis-Palette: Der Bodenshader setzt dort das Straßengewicht der Maske auf 0,
   und `FrontierArtProfile.surface_material_for("road")` liefert bei `homebase_palette` das Bodenmaterial.
   Die 357 Straßenfelder bleiben in den Karten. Einsatzkarten behalten Pflaster und Maske unverändert.

## Nicht-Ziele

- Keine Änderung an Kartendateien, Hex-Koordinaten, Feldzahl, Navigation, Spielständen oder Gebäudepositionen.
- Keine Änderung an Einsatzkarten (Aschental ist bereits rechteckig).
- Keine neue Landschaft/Kulisse für die Heimatbasis.

## Relevante Verträge / Dokumente

`docs/dev/hex_grid_v1_contract.md`, `docs/dev/gm01_frontier_map_contract.md`,
`docs/dev/graphics_reference_revision_contract.md`, `STILGUIDE.md`.

## Akzeptanzkriterien

- Herausgezoomt endet der Boden der Heimatbasis nicht mehr an der schrägen Parallelogrammkante.
- Das graubraune Kreuz ist weg; die gebauten Pfade bleiben sichtbar.
- Kartendaten (9408 Felder, q −30…65, r −30…67, 357 Straßenfelder) und Basisnavigation unverändert.
- Einsatzkarten zeigen Straßen unverändert.

## Betroffene Dateien

- `scripts/meta/explorable_homebase.gd` (Bodenschürze)
- `scripts/terrain/frontier_art_profile.gd` (Straßenmaterial in der Heimatbasis-Palette)
- `shaders/terrain/frontier_ground.gdshader` (Schalter `surface_mask_neutral`, Straßengewicht 0 in der Heimatbasis)
- `scripts/tests/karten_grundflaeche_verifier.gd` (neu), `scripts/tests/karten_grundflaeche_capture_probe.gd` (neu)

## Lokale Prüfung

Siehe Abschnitt „Ergebnis“.

## Ergebnis

Vorher/Nachher bei gleicher Kamera, gleichem Renderer (Forward+, Vulkan, 1920 × 1080, nicht kopflos):

![Heimatbasis nah](karten_grundflaeche_iso_2026_12_05/vergleich_basis_nah.png)

![Heimatbasis weit](karten_grundflaeche_iso_2026_12_05/vergleich_basis_weit.png)

![Aschental weit (unverändert)](karten_grundflaeche_iso_2026_12_05/vergleich_aschental_weit.png)

- Heimatbasis nah: Das graubraune Kreuz ist weg. Die gebauten Pfade (graues Band mit Strichmarkierung) verbinden
  Wohnmodul, Tanks, Halle und beide Landedecks und folgen den Gebäudeachsen.
- Heimatbasis weit: Kein Himmel mehr um eine schräge Parallelogrammscheibe; der Boden läuft in Gebäuderichtung bis
  an den Bildrand. Nur das feine Hexraster zeigt die Kartenfläche noch schwach.
- Aschental (`vergleich_aschental_nah/weit`): nah pixelgleich; weit nur ein 15 × 26 px großer Fleck am Schiff anders (bewegte Darstellung), Boden unverändert.

Prüfer (kopflos, Strukturprüfung; Bildbeleg oben getrennt):

| Prüfer | Ergebnis |
|---|---|
| `karten_grundflaeche_verifier` (neu) | 18/0 |
| `playtest_20261105_explorable_homebase_verifier` (Laufen, Konsolen, Ein-/Ausstieg) | 28/0 |
| `playtest_20261109_base_interior_pad_verifier` | 137/2, vorbestehend (gleich auf unverändertem Stand) |
| `homebase_visual_coherence_verifier` | 2 FAIL, vorbestehend (gleich auf unverändertem Stand) |
| `grafikpass_r123_surface_verifier` | 80/68, vorbestehend (gleich auf unverändertem Stand) |
| `ground_tiles_verifier` | 122/0 |
| `frontier_model_dust_verifier` | 46/0 |
| `mission_atmosphere_20261127_verifier` | 58/0 |
| `homebase_refuel_terminal_verifier` | 16/0 |
| `editor_e1_eight_maps_load_verifier` (acht Karten laden) | 24/0 |

Die Vorbestand-Werte stammen aus einem Lauf derselben Prüfer mit den drei unveränderten Quelldateien im selben
Arbeitsbaum.

## Risiken / offene Punkte

- Das Hexraster (feine Linien) liegt weiter nur auf den echten Feldern. Herausgezoomt ist deshalb eine sehr schwache
  Parallelogramm-Grenze des Linienmusters erkennbar; Boden und Farbe laufen durch.
- Die Bodenvariation „ground“ gegen „sand“ (z. B. der Block q = 1…34, r = 1…26) folgt ebenfalls den Feldern; sie ist
  weich und nur als ruhige Fläche sichtbar, nicht als Kante.
- Der Kartenumriss selbst bleibt ein Parallelogramm. Ein echter Umbau auf versetzte Zeilen wäre eine
  Kartendatenänderung und ist ausdrücklich nicht Teil dieses Tasks.
