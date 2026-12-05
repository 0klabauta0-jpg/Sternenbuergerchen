# Übergang „Schiff geht in den Warp“ (E5, 05.12.2026)

Zwei Ebenen für `scenes/ui/transition_warp.tscn`. Status: **Modellkandidat, nicht integriert, Nutzerurteil offen.**

| Datei | Inhalt | Maße | SHA-256 |
|---|---|---|---|
| `warp_hintergrund.png` | Sternfeld mit Nebel in Graphit/Petrol, warmem Sandlicht und Knochenweiß-Sternen; Warppunkt bei 60 % / 40 % der Bildfläche | 2304 × 1296 | `f425b61625721133bcef31bd23c588894d104d4c6478d1e29cea4e5555c95615` |
| `warp_schiff_entermesser.png` | Entermesser von hinten oben, freigestellt (Alpha), gemalt gefiltert | 1100 × 706 | `4af81ca5277da508a169d752a4245c0eec55e4e0795a237ccb5ccaee751eb3c5` |

## Herkunft

- **Schiff:** vorhandenes Modell `res://Assets/curated/frontier_illustrated_20261101/ships_pass05_astra_ultra/refinement_03/cutlass_01.glb` (SHA-256 `21484195affa66a1bc503f34b20ae561312057e46e077250e8a772b6881e6daf`, unverändert). Render in Blender 5.1 (Eevee, Hintergrundlauf): warmes Hauptlicht wie im Hauptmenübild, kühles Petrol-Randlicht, transparenter Hintergrund. Danach Modusfilter und leichter Farbabgleich in Richtung Petrol/Knochenweiß.
- **Hintergrund:** prozedural gemalt (Python, NumPy/Pillow, fester Seed 20261205): Rauschnebel, Farbschollen per Modusfilter, diagonale Pinselzüge.
- **Tripo:** nicht verwendet, 0 Credits. Das vorhandene Entermesser-Modell reichte für das Schiff. Tripo erzeugt 3D-Modelle und keine gemalten 2D-Hintergründe.
- **Stilreferenz:** Hauptmenübild `Assets/curated/main_menu/hauptmenue_rampe_mond_20261129.webp` (Petrol-Fläche, warmes Licht, gemalter Charakter).
- Erzeuger: `art/uebergang_warp_20261205/generator/render_ship.py` (Blender) und `paint_layers.py` (Python). Aufruf siehe Kopf der Skripte.

## Sichtbarer Abstand zur Stilreferenz

Das Hauptmenübild ist deutlich malerischer: sichtbare Pinselkanten, warmes Gegenlicht und mehr Bilddetail. Das Schiff zeigt noch eine glatte 3D-Ansicht mit leichtem Filter. Möglicher nächster Schritt: Schiff und Nebel als gemaltes 2D-Ziel anlegen, zum Beispiel als Übermalung der Renderebene, und dann neu vergleichen.
