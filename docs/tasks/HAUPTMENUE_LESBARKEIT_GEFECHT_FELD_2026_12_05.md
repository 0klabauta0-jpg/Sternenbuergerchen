# Hauptmenü: linke Seite lesbar, Gefecht-Feld als ruhige Tafel, 05.12.2026

## Ziel / Problem

Nutzerrückmeldung zum Bild `docs/qa/gefecht_kartenvorschau_20261205/gefecht_gm02_1920x1080.png`:

1. Das Hauptmenübild „Vor dem Aufbruch“ (Rothaarige im Schiff) hat links ein helles Fenster. Die Menüschrift liegt
   darauf und ist schwer lesbar (gemessen: Hinweistext unter „Gefecht“ 1,38:1).
2. Das neue Gefecht-Feld mit Kartenvorschau und „Gefecht starten“ wirkt „irgendwie hässlich“: harter, flacher
   Petrol-Kasten, Vorschau schwebt mit viel Leerraum, Titelzeile am Rand, Startknopf als voller Ockerbalken,
   Legende und Angaben gedrängt.

## Ursache

- Der Abdunkler `Shade` dunkelt das ganze Bild gleichmäßig (0,4 bei diesem Bild). Die Menüleiste `MenuRail` ist seit
  der durchgehenden Bilddarstellung durchsichtig. Helle Bildstellen links bleiben damit hell.
- `skirmish_map_preview_panel.gd` nutzte `style_card`, Innenabstand 6 px, Angaben als Fließtextzeilen
  „Bezeichnung: Wert“ und `style_command_button(..., "accent")` über die ganze Breite.

## Umfang

- `MainMenuScreen._ensure_menu_scrim`: neue `TextureRect` „MenuScrim“ zwischen `Shade` und `MenuRail`, 1040 px breit,
  Verlauf in Tinte (`UiTokens.INK`): 0,90 links, 0,86 bis x 478, 0,50 bei x 749, 0 bei x 1040. Das Gesicht im Bild
  beginnt bei x ≈ 1230 und bleibt frei. Rein darstellend (`MOUSE_FILTER_IGNORE`), gilt für alle Rotationsbilder.
  `menu_scrim_alpha_at(x)` liefert den Wert für Prüfer.
- Gefecht-Feld (`scripts/ui/skirmish_map_preview_panel.gd`), nur Darstellung:
  - Tafel 600 px, `SURFACE_1` zu 86 % deckend, 1 px `LINE`, Radius 4, Schatten 8/2/0,35, Innenabstand 24 rundum,
    Abstand zwischen Blöcken 16.
  - Kopf: Überzeile „GEFECHTSKARTE“ (gedämpft, gesperrt), darunter Kartenname in Barlow Condensed 26.
  - Vorschau in einer dunklen Mulde 552 × 294, Bild 536 × 278; Statuszeile („Vorschau wird erstellt …“) liegt
    mittig in der Mulde, die Höhe springt nicht.
  - Legende als Farbpunkte in den Builder-Markerfarben: Eure Landestelle, Gegner, Ziel.
  - Angaben als Raster Bezeichnung (gedämpft) / Wert (Creme): Größe, Gegner, Zeitlimit, Truppe. Die Wert-Labels
    behalten ihre Namen (`GefechtSizeLabel`, `GefechtEnemyLabel`, `GefechtTimeLabel`, `GefechtTroopSummaryLabel`).
  - Trennlinie, dann „Gefecht starten“ rechtsbündig 240 × 44: dunkle Fläche `SURFACE_2`, Creme-Schrift in Barlow
    Condensed 20, schmaler Ocker-Strich links (3 px, aus bei gesperrtem Knopf), Hover `SURFACE_3` mit Ockerrahmen,
    Fokus abgesetzter Ockerring.
- `skirmish_map_preview_capture.gd`: optional Zielordner und feste Hintergrundstufe; der Rotationszähler wird danach
  zurückgesetzt.

## Nicht-Ziele

- Bedienlogik unverändert: Karte/Truppe wählen, Start nur über „Gefecht starten“, gesperrt ohne Karte, Start über
  `GameStartContract`. Kartennamen (Textsitzung) unverändert.
- Keine Änderung an `homebase_screen.gd`, Ladebildschirm, `star_map_canvas.gd`, `scripts/terrain/*`, `maps/*`,
  `skirmish_start_configuration.gd`.

## Contracts / Dokumente

`docs/dev/ui_native_design_contract.md` (Petrolflächen, Creme-Text, Nebeninformation, kein dunkler Text auf dunkler
Fläche), `STILGUIDE.md`, `UiTokens`.

## Akzeptanzkriterien

- Jede sichtbare Schrift der Menüleiste (Hauptpunkte, Hinweis, Kartenliste, Truppe, Teams, Statuszeile) hat auf
  beiden Rotationsbildern mindestens 4,5:1 gegen das 95. Perzentil der Hintergrundhelligkeit unter dem Text.
- Tafel halbtransparent, gleichmäßiger Innenabstand, endet vor dem Gesicht, Vorschau mindestens 520 × 260.
- Startknopf höchstens halb so breit wie der Inhalt, nicht ockergefüllt, Ocker nur als Strich.
- `skirmish_map_preview_probe` und `skirmish_prepared_starts_test` grün.

## Betroffene Dateien

- `scripts/ui/main_menu_screen.gd` (Verlauf)
- `scripts/ui/skirmish_map_preview_panel.gd` (Tafel)
- `scripts/tests/main_menu_readability_probe.gd` (neu)
- `scripts/tests/skirmish_map_preview_probe.gd`: Gegnerprüfung liest den Wert ohne „Gegner: “-Präfix, gleiche Zahl.
- `scripts/tests/skirmish_map_preview_capture.gd` (Zielordner, Hintergrundstufe)
- Bilder `docs/qa/hauptmenue_lesbarkeit_gefecht_feld_20261205/`

## Lokale Prüfung

- `main_menu_readability_probe` 25/0, kopflos 3 s. Gegenprobe ohne Verlauf: rot, schwächste Schrift 1,38:1 auf
  „Vor dem Aufbruch“. Mit Verlauf schwächste 7,14:1 („Vor dem Aufbruch“), 8,22:1 („Rampe mit Mond“).
- `skirmish_map_preview_probe` 62/0, `skirmish_prepared_starts_test` 209 Prüfungen/0 Fehler,
  `main_menu_background_rotation_verifier` 23/0, `task_199_main_menu_shell_background_image_verifier` 52/0.
- Bildbelege vorher/nachher 1280 × 720 und 1920 × 1080, Hintergrund „Vor dem Aufbruch“, Karte Relay Ridge.

## Risiken / offene Punkte

- Der Verlauf dunkelt auch das Bild „Rampe mit Mond“ links weiter ab; dort war die linke Seite schon dunkel.
- Kontrast ist aus Bilddaten gerechnet; Hover-Zustände der Untereinträge nutzen Creme und liegen darüber.
- Menschliche Abnahme des Gesamteindrucks steht aus.
