# Übergang „Schiff geht in den Warp“ (E5, 05.12.2026)

Zwei Ebenen für `scenes/ui/transition_warp.tscn`. Status: **Modellkandidat, nicht integriert, Nutzerurteil offen.**

| Datei | Inhalt | Maße | SHA-256 |
|---|---|---|---|
| `warp_hintergrund.png` | Sternfeld mit Nebel in Graphit/Petrol, warmem Sandlicht und Knochenweiß-Sternen; Warppunkt bei 60 % / 40 % der Bildfläche | 2304 × 1296 | `b558f4a411ad31f446b8298a35a046959c799667e8ed1bff90c017ed8835d451` |
| `warp_schiff_entermesser.png` | Entermesser gerade von hinten, leicht erhöht, in Flugrichtung zum Warppunkt; freigestellt, mit Mal-Filter | 1100 × 533 | `90c76efc7f921c514f4947b142cfbcce3e0e489caaa6d4c2486d13319b5ea579` |
| `warp_schiff_entermesser_duesen.json` | Düsenmitten und -radien im Schiffsbild, als Anteil der Bildbreite; in `transition_warp.gd` als `NOZZLES` übernommen | – | – |

## Herkunft

- **Schiff:** vorhandenes Modell `res://Assets/curated/frontier_illustrated_20261101/ships_pass05_astra_ultra/refinement_03/cutlass_01.glb` (SHA-256 `21484195affa66a1bc503f34b20ae561312057e46e077250e8a772b6881e6daf`, unverändert). Render in Blender 5.1 mit Eevee als Hintergrundlauf. Die Kamera schaut gerade von hinten mit etwa 13° Erhöhung, damit die Fluchtrichtung zum Warppunkt passt. Das Hauptlicht kommt warm von rechts oben wie in der Stilreferenz, das Randlicht kühl in Petrol; der Hintergrund ist transparent. Die Düsenmitten stammen aus `mission_flight_visual.configure_cutlass_ref03` und sind in das Bild projiziert. Darüber liegt ein **Mal-Filter**: zweifacher Kuwahara-Filter (Radius 5 und 3) für flächige Pinselblöcke, fünf Helligkeitsstufen mit Zug zur Stilguide-Palette, Lichtverlauf von rechts oben, diagonale Pinselstruktur und weich ausgefranste Kanten.
- **Hintergrund:** prozedural gemalt (Python, NumPy/Pillow, fester Seed 20261205): Rauschnebel, Kuwahara-Filter (Radius 7), Farbschollen per Modusfilter und diagonale Pinselzüge.
- **Tripo:** nicht verwendet, 0 Credits. Nach der Nutzerentscheidung vom 05.12.2026 bleibt das 3D-Modell, darüber liegt der Mal-Filter. Die Triebwerke leuchten in Godot (`Engines` in `transition_warp.gd`) in den Strahlfarben aus `ENTERMESSER_ABGASSTRAHL_2026_12_02`.
- **Stilreferenz:** Hauptmenübild `Assets/curated/main_menu/hauptmenue_rampe_mond_20261129.webp` (Petrol-Fläche, warmes Licht, gemalter Charakter).
- Erzeuger: `art/uebergang_warp_20261205/generator/render_ship.py` (Blender) und `paint_layers.py` (Python). Aufruf siehe Kopf der Skripte.

## Sichtbarer Abstand zur Stilreferenz

Das Schiff wirkt nun flächig gemalt; Stil wie Aquarell oder Gouache. Das Hauptmenübild hat noch gröbere, deckende Pinselstriche und mehr warmes Gegenlicht. Der Nebel bleibt weicher als die Referenz. Das ist eine Annäherung durch Bildfilter, keine echte Malerei. Möglicher nächster Schritt: Hintergrund mit gröberen, deckenden Strichen und mehr warmem Licht am Warppunkt.
