# Übergang „Schiff geht in den Warp“ (E5, 05.12.2026)

Hintergrundebene für `scenes/ui/transition_warp.tscn`. Status: **Kandidat, nicht integriert, Nutzerurteil offen.**

| Datei | Inhalt | Maße | SHA-256 |
|---|---|---|---|
| `warp_hintergrund.png` | Sternfeld mit Nebel in Graphit/Petrol, warmem Sandlicht und Knochenweiß-Sternen; Warppunkt bei 60 % / 40 % der Bildfläche | 2304 × 1296 | `b558f4a411ad31f446b8298a35a046959c799667e8ed1bff90c017ed8835d451` |

## Herkunft

- **Hintergrund:** prozedural gemalt mit Python, NumPy und Pillow, fester Seed 20261205: Rauschnebel, Kuwahara-Filter (Radius 7), Farbschollen per Modusfilter und diagonale Pinselzüge. Erzeuger: `art/uebergang_warp_20261205/generator/paint_layers.py <ausgabeordner>`. Mit demselben Seed entsteht dieselbe Datei byte für byte.
- **Schiff:** Es gibt kein Bild. Godot zeichnet die kleine, seitliche und bewusst undefinierbare Silhouette selbst (`HULL` in `scripts/ui/transition_warp.gd`): flach in Graphit, mit schmaler warmer Lichtkante und Düsenglühen in den Strahlfarben aus `ENTERMESSER_ABGASSTRAHL_2026_12_02`. So entfallen Winkel- und Malfilterprobleme eines 3D-Renders. Die früheren Entermesser-Renderstände liegen nur in der Git-Historie dieses Zweigs.
- **Tripo:** nicht verwendet, 0 Credits.
- **Stilreferenz:** Hauptmenübild `Assets/curated/main_menu/hauptmenue_rampe_mond_20261129.webp` (Petrol-Fläche, warmes Licht, gemalter Charakter).

## Sichtbarer Abstand zur Stilreferenz

Der Nebel nähert den gemalten Look über Bildfilter an und bleibt weicher als die deckenden Pinselstriche der Referenz. Es fehlt auch etwas warmes Gegenlicht. Möglicher nächster Schritt: gröbere, deckende Striche und mehr warmes Licht am Warppunkt.
