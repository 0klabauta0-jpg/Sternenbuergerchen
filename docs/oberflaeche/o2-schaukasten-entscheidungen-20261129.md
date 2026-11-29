# O2 – UI-Schaukasten: Ergebnis und Entscheidungen (29.11.2026)

Musterseite: `scripts/ui/ui_schaukasten.gd` (im Code gebaut, in keinem Menü). Aufnahme: `scripts/tests/ui_schaukasten_capture_probe.gd` (Fensterlauf, `SB_UI_OUT`, speichert `schaukasten_1920.png` und `schaukasten_1280.png`).
Bilder: `C:\dev\SternenBuergerchen-builds\oberflaeche-2026-11-29\o2_runde_1..3\`.

Bildkritik (je 0–3): Runde 1 12/21, Runde 2 16/21, Runde 3 17/21 (Schrift 2, Hauptknopf 3, Rahmen 3, Farbaufgaben 3, Lesbarkeit 1280 2, Abstände 2, Referenznähe 2 vorläufig – `03_UI` liegt nur im Hauptordner und wurde nicht gelesen).

## Björns Entscheidung
**Auswahl = Fassung B: Eckwinkel in Amber** (`scripts/ui/components/ui_selection_corners.gd`, `attach(ziel)`, Linie 2 px, Schenkel 12 px, Abstand 2 px, `mouse_filter` IGNORE). Der gelbe Vollrahmen (Fassung A, heutige `TacticalCard`-Auswahl) wird in den Bildschirm-Paketen O6–O14 ersetzt, Bildschirm für Bildschirm.

## Regeln aus der Musterseite für O4–O14
- Amber nur für: Hauptknopf (einer je Bildschirm), Auswahl (Eckwinkel), Warnung.
- Überfahren: Fläche eine Stufe heller (SURFACE_3), Rand TEXT_DISABLED, kein Amber. Im Spiel ist Überfahren seit O1 noch amber – Umstellung mit den Bildschirm-Paketen.
- Gedrückt: Fläche INK, Rand LINE, oberer Rand 3 px, Text 1 px tiefer.
- Wartend: Fläche SURFACE_1, Text gedämpft, Marke grau (TEXT_MUTED), nicht amber.
- Kleinste Schrift FONT_16; Marken FONT_16 Barlow Condensed SemiBold, Höhe 28; Tastenkappen FONT_16, Höhe 32, Mindestbreite 32.
- Kleine Kopfzeilen in Flächen: FONT_16 Barlow Condensed, TEXT_MUTED.
