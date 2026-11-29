# Bildauftrag: Hauptmenü-Hintergrund im Stil der Porträts (29.11.2026)

Björn 29.11.: Das Hauptmenü-Bild soll im Stil der Konzeptbilder und Porträts sein (z. B. Porträt von Anja Voss), nicht im heutigen Pixel-Comic-Stil.

## Heute
- `Assets/curated/main_menu/sternenbuerger_main_menu_bg.jpeg` (1376×768, Pixel-Comic, Innenraum Truppentransporter, rothaarige Soldatin vorne rechts). Geladen über `background_image_catalog.gd`, Kennung `main_menu_shell`, Rückfall `BACKGROUND_PATH` in `scripts/ui/main_menu_screen.gd`.
- Stilvorlage: `Assets/curated/portraits/frontier_20261105/sheets/crew_a.png` … `crew_e.png`.

## Stil der Vorlage (was das Bild treffen muss)
- Gemalt, digitale Ölfarbe/Gouache, sichtbare flache Pinselstriche, kantige Farbflächen, keine Fotoschärfe, keine Pixelkunst, keine Comic-Konturen.
- Warmes Licht von vorn-seitlich, gedeckte Farben.
- Palette: Creme/Sand (Anzüge), Petrol-Dunkel als Grund (`#0c2630` bis `#133640`), Bernstein-Akzente (`#efb65a`), wenig Teal (`#4fc6c4`). Kein Rot als Fläche.
- Ausrüstung: cremefarbene Frontier-Anzüge mit Petrol-Einsätzen und kleinen Bernstein-Abzeichen, Gurtzeug, Taschen.

## Bildinhalt (Vorschlag)
Abendlicher Außenposten am Rand einer Wüstenwelt: zwei, drei Leute des Trupps (eine davon Anja Voss, Rücken- oder Halbprofil, Gesicht nicht zentral) am offenen Heck eines Landungsschiffs, dahinter Felsen und ein großer Mond am Himmel. Ruhige Stimmung „vor dem Aufbruch“.

## Technik
- Format 16:9, mindestens 2560×1440 (Grundgröße des Spiels 1920×1080; bei 1280×720 wird verkleinert).
- **Linkes Drittel ruhig und dunkel** (Petrol, wenig Einzelheiten): dort steht die Menüliste (O13: „Liste über lebendem Bild“, „Fortsetzen“ als Karte). Menschen und Schiff in der rechten Hälfte.
- Keine Schrift, kein Logo, kein Spieltitel im Bild.
- Wenn möglich zusätzlich dieselbe Szene als zwei Ebenen (Vordergrund freigestellt, Hintergrund), damit O13 eine leichte Bewegung (langsames Verschieben, Staub) machen kann.

## Text für den Bilderzeuger (englisch, so wie die Porträts entstanden sind)
> Painterly digital illustration, gouache and oil texture with visible flat brush strokes and angular color planes, muted warm palette: cream and sand, deep dark teal background, small amber accents. A frontier outpost at dusk on a desert planet: three soldiers in cream-colored frontier suits with dark teal panels and small amber insignia, harness and pouches, standing at the open rear ramp of a landing ship on the right half of the image, a red-haired woman in half profile among them. Rocky mesas and a large pale moon behind. The left third of the image is calm, dark teal sky and shadow with little detail. Soft warm side light, quiet mood before departure. No text, no logo, no pixel art, no comic outlines, no photorealism. 16:9, 2560x1440.

## Abnahme
Bild nach `C:\dev\SternenBuergerchen\Assets\Trip\` (Lieferordner) legen; die leitende Sitzung übernimmt es nach `Assets/curated/main_menu/`, trägt es im Katalog ein und macht Aufnahmen des Hauptmenüs bei 1920×1080 und 1280×720 (Menüliste lesbar?).
