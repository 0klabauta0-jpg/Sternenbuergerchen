# Schatten mit Tiefe auf der Einsatzkarte (06.12.2026)

Quelle: Entscheidung des Dirigenten (Sitzung local_eb793485, vom Nutzer übertragen), Schritt 3 nach den [Kartenstücken](KARTENSTUECKE_ZOOM_RUCKELN_2026_12_06.md) und dem [HUD-Durchgang](HUD_DURCHGANG_KOSTEN_2026_12_06.md). Vorschlag aus der Messung „Einsatzkarte: Flecken, Schatten, Ruckeln“: vier Kaskaden mit fester Reichweite, Schattenwurf der Felsen, optional eine Schattenmaske aus der Höhenkarte. Keine pauschale Absenkung. Branch `claude/mystifying-khorana-9edb3d`.

## Ziel / Problem

Im Einsatz „Satellitenbergung“ (Aschental) wirkt die Karte flach. Schiff, Gebäude und Kisten stehen ohne sichtbaren Schatten auf dem Boden, und die Canyonwände werfen keinen Schatten auf die tieferen Terrassen.

## Ursache (gemessen)

Messung mit `karten_zoom_flecken_probe` (`SB_ZOOM_SCHATTEN=1`, `SB_SCHATTEN_VARIANTEN=1`): echte Kampagne, Absturzstelle, Vulkan 1920×1080.

- **Lichtpfad:** Aschental nutzt den Referenzzweig von `_apply_editor_light_settings`. Dort gelten schon vier Kaskaden mit fester Reichweite 215. Die frühere Messung beschrieb dagegen den Frontier-Pfad mit einer Kaskade und Reichweite nach Zoomstufe.
- **Versätze zu groß:** Der Normalversatz 2,0 und der Versatz 0,1 schieben die Schatten vom Fuß der Modelle weg. Schatten an und aus unterscheiden sich nur in etwa 1,5 % der Pixel.
- **Klippen ohne Schattenwurf:** Die Klippenwände (`Klippen` in `AschentalReferenceLandscape`) werfen keinen Schatten. `art/aschental_reference/export_native.gd` übernimmt `cast_shadow` ungeprüft aus der Originalszene. Eine bewusste Entscheidung dazu ist nicht dokumentiert. Der `Hang` warf schon vorher Schatten.
- **Messfalle:** `_ensure_nodes` ruft `_apply_editor_light_settings()` mehrmals je Bild auf und setzt jede Lichtänderung von außen sofort zurück. Darum blieben frühere Lichtvarianten im Bild wirkungslos, auch die Werte „fest1/fest4“ der Messung. Die Probe setzt Varianten jetzt kurz vor dem Zeichnen (`RenderingServer.frame_pre_draw`).

## Zustandsbesitz

Unverändert. Licht und Schattenwurf gehören der Kartenansicht (`terrain_map_3d_view.gd`). Gameplay liest keinen dieser Werte, und das UI ist nicht betroffen.

## Umfang und Nicht-Ziele

- Umfang:
  - Referenzzweig der Sonne:
    - Versatz 0,1 → 0,03 und Normalversatz 2,0 → 0,6 (`REFERENCE_SHADOW_BIAS`, `REFERENCE_SHADOW_NORMAL_BIAS`)
    - weiche Kaskadenübergänge (`directional_shadow_blend_splits = true`)
    - Reichweite 215, vier Kaskaden, Deckkraft und Richtung bleiben gleich
  - Die Klippenwände des Referenzgeländes werfen Schatten (`REFERENCE_CLIFF_PIECE_NAME`).
  - Talboden und Horizontstreifen werfen weiter keinen Schatten.
  - Probe: Schattenmodus `SB_ZOOM_SCHATTEN=1` mit Lichtvarianten, Liste der Nicht-Werfer und Lichtern im Baum.
- Nicht-Ziele:
  - Keine Absenkung von Atlasgröße, Reichweite, Deckkraft oder Kaskadenzahl.
  - Keine Änderung am Frontier-Pfad (andere Einsatzkarten mit Landschaft) und keine an der Heimatbasis.
  - Keine Schattenmaske aus der Höhenkarte (siehe offene Punkte).

## Relevante Contracts / Dokumente

`STILGUIDE.md`, `docs/dev/graphics_reference_revision_contract.md`, `docs/dev/performance_warning_gate.md`, `AGENTS.md` Abschnitt 5.

## Akzeptanzkriterien

- [x] Schiff, Gebäude und Kisten werfen sichtbare Schatten an ihrem Fuß, ohne Schattenakne auf Boden und Landeplatte (Bild bei Größe 34).
- [x] Klippenkanten werfen Schatten auf die tieferen Terrassen (Bild bei Größe 80).
- [x] Vier Kaskaden und feste Reichweite über alle Zoomstufen (Prüfer).
- [x] Bildzeit und GPU-Zeit bleiben im Rahmen (gleiche Szene vorher/nachher).

## Betroffene Dateien

- `scripts/terrain/terrain_map_3d_view.gd`
- `scripts/tests/schatten_tiefe_verifier.gd` (neu)
- `scripts/tests/karten_zoom_flecken_probe.gd` (Schattenmodus)

## Lokale Prüfung

- `schatten_tiefe_verifier` 14/0. Mit der alten Kartenansicht bricht er rot ab, weil die Konstanten fehlen.
- Unverändert grün, vorher wie nachher:
  - `shadow_distance_steps_verifier` 35/0
  - `darstellung_rand_verifier` (`SB_DR_PART=aschental`) 8/0
- Bilder (Vulkan 1920×1080, Ruhe, Größen 34 und 80) im Notizordner des Dirigenten unter `schatten_tiefe/`:
  - Größe 34: Schiff, Gebäude, Tanks und Kisten haben jetzt Kontaktschatten auf Platte und Boden.
  - Größe 80: Terrassenkanten werfen dunkle Bänder auf die Stufen darunter.
  - Keine Akne auf Boden, Platte und Klippen. Abweichung zum Vorher-Bild: 33 000 bzw. 24 000 Pixel (Schwelle 12 von 255).

## Messung

`karten_zoom_flecken_probe` mit `SB_ZOOM_TIMING=1` (Ruhe, Zoom heraus/hinein, Schwenken), Vulkan 1920×1080. „Vorher“ ist die Kartenansicht von main 174d2c358. Werte als p50 / p95 in ms.

| Phase | Bild vorher | Bild nachher | GPU vorher | GPU nachher |
|---|---|---|---|---|
| Ruhe | 2,95 / 7,3 | 3,02 / 7,1 | 2,55 / 2,72 | 2,63 / 2,81 |
| Zoom heraus | 5,42 / 12,1 | 5,63 / 12,5 | 4,25 / 5,28 | 4,32 / 5,36 |
| Zoom hinein | 3,08 / 8,7 | 3,27 / 9,4 | 2,58 / 4,64 | 2,67 / 4,73 |
| Schwenk rechts | 2,42 / 7,4 | 2,31 / 6,7 | 1,64 / 2,23 | 1,72 / 2,10 |
| Schwenk weit | 4,14 / 10,9 | 4,03 / 9,9 | 3,71 / 3,89 | 3,62 / 3,76 |

Die GPU-Zeit steigt um 0,03–0,1 ms (p50). Bildzeiten und Ausreißer liegen im Rauschen eines Laufs.

## Risiken / offene Punkte

- **Andere Einsatzkarten:** Der Frontier-Pfad mit Landschaft hat vier Kaskaden, die Reichweite wechselt aber in Stufen nach der Zoomstufe (`_update_shadow_distance_for_camera`). Ein Wechsel auf feste Reichweite braucht eigene Bildbelege auf einer Landschaftskarte, etwa GM02. Ohne Landschaft gilt dort `SHADOW_ORTHOGONAL`, das laut A2 mit dieser Kamera keinen Schatten zeichnet. Betroffen sind Heimatbasis und Karten ohne Höhenstufen.
- **Schattenmaske aus der Höhenkarte:** Nicht gebaut. Mit den Klippenschatten ist der Gewinn geringer. Sinnvoll wäre sie noch für weiche Schatten jenseits der Reichweite 215, also für die Übersicht und den Horizont.
- **Licht je Bild neu gesetzt:** `_ensure_nodes` schreibt alle Sonnenwerte mehrmals je Bild. Das kostet wenig, verhindert aber jede Laufzeitänderung von außen. Wer künftig Lichtvarianten misst, muss sie kurz vor dem Zeichnen setzen, wie die Probe. Die Variantenwerte „fest1/fest4“ der früheren Messung sind dadurch ungültig.
- Horizontstreifen (`north_Klippen` usw.) bleiben ohne Schattenwurf, weil sie jenseits der Reichweite liegen.
- Nur die Absturzstelle ist im Bild geprüft. Weitere Aschental-Ausschnitte wie Bunker und Pumpstation zeigen dieselben Klippen, ein eigenes Bild davon fehlt.
