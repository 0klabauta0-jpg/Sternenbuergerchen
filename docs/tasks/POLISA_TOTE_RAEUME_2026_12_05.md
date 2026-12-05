# Polisar: tote Räume sparsam auffüllen

## Ziel / Problem

Auf der aktiven Station Polisar (`polisar_tripo_clinic`, Szene `scenes/terrain/polisa_station_tripo_clinic_visual.tscn`) liegen zwischen und neben den begehbaren Räumen gesperrte Flächen ohne jede Geometrie. Aus der Spielkamera sieht man dort den schwarzen Weltraum durch die Station, die Anlage wirkt löchrig. Björns Vorgabe: „Rohre oder sowas, Füllmaterial, Kantendinger, einfach ein Dach drüber. Wirklich sparsam, soll aber gut aussehen.“

## Ursache

Der Kartenautor sperrt vier Technikzonen (`blocked_zones`: `left`, `left_inner`, `right`, `right_inner`). In den früheren Stationsfassungen standen dort Reaktorblöcke (`technical_modules`). Die Tripo-Produktionsbaugruppe lädt diese Altgeometrie nicht mehr und setzt dort auch kein Deck. Die Zonen blieben deshalb leer.

## Tote Flächen (Vorher-Befund)

Markiert im [Hexraster der aktiven Karte](../art/polisa_tote_raeume/tote_flaechen_hexraster.jpg). Grün ist begehbar, rot gesperrt, das Gitter zeigt Stationskoordinaten in 10-WE-Schritten.

| Fläche | Lage (x, z in WE) | Größe | Warum leer |
|---|---|---|---|
| A · `left_inner` | −34…−24, −18…2 | 10 × 20 | Gesperrte Technikzone zwischen Verwaltungsgang, Waffen und Versorgung, kein Deck, kein Modell. Gut sichtbar im Spielblick. |
| B · `right_inner` | 24…30,2, −18…2 | 6,2 × 20 | Dasselbe zwischen Technik/Lager und Klinikgang. |
| C · `left` | −46…−40, −18…21 | 6 × 39 | Außenstreifen westlich des Verwaltungsgangs bis zum Ring, offener Raum. |
| D · `right` | 40…46 (bis 35,2 am Gang), −18…21 | 6 × 39 | Außenstreifen östlich des Klinikgangs. |

Kein toter Raum ist der Streifen links von „Lager & Werkstatt“ (x 18,5…21,5, z 3…17). Dort verläuft eine begehbare Gasse. Ein erster Entwurf mit Frachtcontainer, Kistenstapel und Fass an dieser Stelle fiel im Prüfer durch und wurde entfernt.

## Lösung

Je Fläche die billigste stimmige Lösung, Palette nach [Stilguide](../../STILGUIDE.md):

- **A und B: Technikdach.** Eine Graphitwanne (#293539) bis 0,85 WE über dem Deck. Darauf liegen drei Petrol-Deckel (#365C62) mit Fugen, Lüftungsschlitze, eine knochenweiße Wartungsluke (#DBCAAA) und eine Stahlleitung mit Ockerflanschen (#E9A43C). Auf A steht der vorhandene `drucktank_01`, auf B `generator_01` aus `Assets/curated/paket01_requisiten_20261128/`. Durch die Höhe liest man die Fläche nicht als begehbaren Boden.
- **C und D: Kantenstück.** Ein Bündel aus drei Rohren mit Graphithalterungen und Ockerschellen läuft an der Außenkante des Dienstgangs. Westlich liegt es 1,25 WE weiter draußen, weil die 2,8 WE hohe Gangwand aus der Spielkamera rund 1,4 WE verdeckt.

Umsetzung: `scripts/terrain/polisa_station_dead_space_filler.gd` liest Zonen und Gänge aus den Layoutfakten der Karte und baut `PolisarDeadSpaceFiller` als Geschwister von `PolisarModel`. Gleichartige Kästen und Rohre teilen je Farbe ein Mesh in einem MultiMesh. Kollision, Navigation, Picking und Schatten gibt es nicht. `polisa_station_visual.gd` erhält den Schalter `dead_space_filler`, nur die aktive Klinikszene setzt ihn. Historische Kartenstände und ihre Szenen bleiben unverändert. Karte, Registry-Fingerprint und Marker bleiben unberührt.

Umfang: 66 Instanzen in 7 Zeichenknoten (5 MultiMeshes, 2 Requisitenmeshes), keine neuen Assets, kein Tripo-Auftrag.

## Nicht-Ziele

Keine Änderungen an Karte, Hexsperren, Wegen, Türen, Kamera, Stationsoberfläche oder Raummodellen. Die Flächen hinter den Läden (außerhalb der Stationssilhouette) bleiben offen.

## Vorher / Nachher

Native Godot-4.6.2-Aufnahmen, Forward+ D3D12, 1920 × 1080, gleiche Kamera, gleiches Licht. Die Aufnahmen sind orthografisch. Der Spielblick verwendet Fokus (0, 0, 13,7), Größe 66 und die Richtung der Klinik-Abnahme. Links steht jeweils vorher, rechts nachher.

| Blick | Vergleich |
|---|---|
| Spielblick | [vergleich_spielblick.jpg](../art/polisa_tote_raeume/vergleich_spielblick.jpg) |
| Heck links (Fläche A, C) | [vergleich_heck_links.jpg](../art/polisa_tote_raeume/vergleich_heck_links.jpg) |
| Heck rechts (Fläche B, D) | [vergleich_heck_rechts.jpg](../art/polisa_tote_raeume/vergleich_heck_rechts.jpg) |
| Mitte und Läden | [vergleich_mitte_laeden.jpg](../art/polisa_tote_raeume/vergleich_mitte_laeden.jpg) |
| Gesamte Station | [vergleich_station.jpg](../art/polisa_tote_raeume/vergleich_station.jpg) |
| Draufsicht | [vergleich_draufsicht.jpg](../art/polisa_tote_raeume/vergleich_draufsicht.jpg) |

Einzelbilder liegen unter `docs/art/polisa_tote_raeume/vorher/` und `nachher/`. Aufnahme: `godot --path . --rendering-method forward_plus --resolution 1920x1080 -s res://scripts/tests/polisa_tote_raeume_capture.gd` mit `SB_POLISA_VISUAL_OUT=<Ordner>`. Mit `SB_POLISA_NO_FILLER=1` wird die Füllung ausgeblendet. Die PNGs wurden für das Repo nach JPG gewandelt.

Bildstatus: nativer Ist-Stand, tatsächlich integrierte Variante. Kein Nutzerurteil bisher.

## Akzeptanz

- Die aktive Station lädt und baut die Füllung. Die Lobby und die Tripo-Baugruppe bleiben unverändert.
- Kein Füllteil berührt mit 0,35 WE Abstand eines der 3.415 begehbaren Hexzentren.
- Höchstens 80 Instanzen und 14 Zeichenknoten. Keine Kollisionskörper, keine Schatten.
- Bestehende Polisar-Prüfer bleiben grün: Boden unter allen begehbaren Hexen, Klinik-Sichtproben, Türen, Landung, Ausstieg, Verwaltung und Klinikweg.

## Prüfung

- `polisa_tote_raeume_verifier` **10/0**: 66 Instanzen, 7 Zeichenknoten, 0 Kollisionen, 0 Treffer auf 3.415 begehbaren Hexen.
- `polisa_tripo_production_verifier` **35/0** mit Füllung: Türen, Bettsicht [15, 15, 15, 15, 12]/15 wie zuvor, alle 3.415 begehbaren Hexe haben Boden.
- Isolierte Kampagnenläufe mit Füllung (Runner nach dem Muster der Klinik-Abnahme, eigenes `sb_*`-Profil unter `E:/sb-verify-tote-raeume/`, jeweils ohne Engine- oder Skriptfehler): `polisa_verwaltung_verifier` **53/0** (echter Gehweg und Chip-Upload), `polisa_krankenstation_verifier` **56/0** (Fußweg durch die Kliniktür, Behandlung, historische Karten), `polisa_actual_station_collision_verifier` und `polisa_actual_ground_deployment_verifier` **PASS** (Landung, Ausstieg).
- `polisa_tripo_lobby_verifier -- --active` **18/7 vorbestehend**: Ohne Füllung (Szene auf HEAD) ergeben sich dieselben sieben Fehlschläge. Sie betreffen Layout-Identitäten und Marker der früheren kompakten Fassung, nicht die Visualszene.
- Im Bild geprüft: Spielblick, beide Heckseiten, Mitte, Gesamtstation und Draufsicht. Strukturell geprüft: Fußabdrücke, Instanzzahl, Kollision, Schatten.

## Betroffene Dateien

- `scripts/terrain/polisa_station_dead_space_filler.gd` (neu)
- `scripts/terrain/polisa_station_visual.gd` (Schalter und Aufruf)
- `scenes/terrain/polisa_station_tripo_clinic_visual.tscn` (`dead_space_filler = true`)
- `scripts/tests/polisa_tote_raeume_verifier.gd`, `scripts/tests/polisa_tote_raeume_capture.gd` (neu)
- `docs/art/polisa_tote_raeume/` (Bilder)

## Risiken / offene Punkte

- Der Drucktank ist kupferfarben und wärmer als die Signalfarbe. Wenn er stört, im Stilguide-Ton nachfärben oder gegen einen zweiten Generator tauschen.
- Die Deckel sind einfarbige Primitive ohne Textur. Für einen späteren Detailpass könnte ein eigenes Tripo-Modell „Technikdach mit Lüftung“ (10 × 20 WE, flach) entstehen. Das ist nur ein Vorschlag, beauftragt wurde nichts.
- Die neue Polisar-Kartenrevision eines späteren Autorlaufs muss den Schalter in ihrer eigenen Visualszene setzen.
- Headless liefert MultiMesh-Instanztransformationen nur als Identität zurück. Der Filler legt deshalb eine Prüfkopie als Metadaten `instance_transforms` ab.
