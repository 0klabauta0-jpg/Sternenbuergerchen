# Main Menu Background

Status: TASK_199 curated project copy

Quelle: vom User bereitgestelltes lokales Bild aus dem Sternenbuerger-Assetordner
Projektpfad: `res://Assets/curated/main_menu/sternenbuerger_main_menu_bg.jpeg`
Zweck: Hauptmenue-Hintergrund fuer den App-Shell-Einstieg

Die Runtime darf nur den Projektpfad verwenden. Der lokale Quellpfad bleibt ausschliesslich in der Task-Dokumentation.

## Neues Hauptmenübild (29.11.2026)

Quelle: Björn, Bild „Vor dem Aufbruch – Rote Marine im Landungsschiff“ (auf Björns Wunsch, gemalter Stil wie die Porträts).
Datum: 29.11.2026
Projektpfad: `res://Assets/curated/main_menu/hauptmenue_vor_dem_aufbruch_20261129.png`
Maße: 1672 × 941, 2 437 598 Bytes, sha256 `8efb4598089adfc215173d7059f75d3b6bd10eb124725849e67e6e0015615c50`
Status: ist seit 29.11.2026 das Hauptmenü-Hintergrundbild und der Rückfall in `scripts/ui/main_menu_screen.gd`. Das TASK199-Bild `sternenbuerger_main_menu_bg.jpeg` bleibt unverändert liegen.

## Zweites Hauptmenübild und Wechsel (29.11.2026)

Quelle: Björn, Bild „Rampe mit Trupp, Mond und Außenposten“ (linkes Drittel dunkles Petrol für die Menüliste).
Projektpfad: `res://Assets/curated/main_menu/hauptmenue_rampe_mond_20261129.webp`
Maße: 1672 × 941, 246 428 Bytes, sha256 `a82cfb1e2499c164853ab7af213ea3138fc102f269b7c0168dfe9a7392d5d691`
Status: erstes Bild der Rotation und `res_path` von `main_menu_shell` im Katalog. „Vor dem Aufbruch“ (PNG oben) bleibt als zweites Bild der Rotation.

Wechsel: `data/background_image_catalog.json`, Eintrag `main_menu_shell`, Liste `rotation`. Bei jedem Programmstart zeigt das Hauptmenü das nächste Bild der Liste (Reihenfolge wie in der Liste, danach wieder von vorn). Der Zähler steht in `user://main_menu_background.cfg` (Schlüssel `last_index`, eigene Datei, nicht im Spielstand und nicht in den Einstellungen). Fehlt die Datei oder ist sie kaputt, beginnt es bei Index 0. Während einer Sitzung bleibt das Bild gleich. Fehlt ein Bild, wird das nächste genommen.
Neues Bild eintragen: Datei nach `Assets/curated/main_menu/` legen und in `rotation` einen Eintrag mit `res_path`, `width`, `height`, `file_size_bytes`, `sha256`, `source_file` anhängen.

Schriften der Oberfläche: `res://Assets/curated/ui_fonts/` (Barlow, Barlow Condensed; Lizenz OFL.txt).
