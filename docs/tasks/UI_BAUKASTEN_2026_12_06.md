# UI-Baukasten: einheitliche Fensterrahmen und Bedienelemente (06.12.2026)

## Ziel / Problem
Der Nutzer wünscht einen eigenen UI-Baukasten im Sinne des Kenney-UI-Packs (`Assets/kenney_ui-pack/`), aber im eigenen Stil: „Fensterrahmen … für einheitlichen Guss, der nicht nach KI-Slop aussieht … schicker … Sci-Fi, Star-Citizen-like“.
Heute bauen die Fenster ihre Rahmen verstreut aus `StyleBoxFlat` (27 Dateien unter `scripts/ui/`, rund 150 Aufrufe von `StyleBoxFlat.new`, `build_flat_stylebox`, `new_box`), mit gerundeten Ecken und uneinheitlichen Zuständen.

## Sinnhaftigkeit / Ursache
Es gibt Farben (`UiTokens`) und Stilhelfer (`TacticalUITheme`, `UiShellStyle`), aber keine gemeinsamen Rahmenformen. Jedes Fenster entscheidet Linie, Ecke und Zustände selbst.

## Umfang
1. Stilvorschlag mit drei Mustertafeln (2D-Entwurf), Nutzerwahl. Ablage: Notizordner des Dirigenten, `ui_baukasten/`.
2. Nach der Wahl: 9-Slice-Rahmen als SVG mit `.import` unter `Assets/curated/ui_baukasten/`, Theme als `.tres`, geliefert über `TacticalUITheme.get_theme()`.
   Bauteile: Fensterrahmen, Kopfzeile, Knopf (normal, überfahren, gedrückt, aktiv, gesperrt, Fokus), Icon-Knopf, Reiter, Eingabefeld, Auswahlliste, Fortschrittsbalken, Tooltip, Trennlinie.
3. Pilot: genau ein Fenster (Werkstatt in der Heimatbasis), Vorher/Nachher bei 1920×1080.
4. Verifier: Theme lädt, alle Bauteile vorhanden, Pilotgrößen bleiben gleich.

## Nicht-Ziele
- Keine weiteren Fenster vor Freigabe durch Nutzer und Dirigent (parallel arbeiten Sitzungen an Heimatbasis-UI, Leute & Material, Befehlsleiste).
- Keine zweite Theme-Architektur, keine Änderung an Zustandsbesitz, Commands oder Layout-Rects.
- Tripo nur für Zierteile und nur nach Credit-Freigabe; Flächenrahmen werden gezeichnet.

## Relevante Dokumente
`STILGUIDE.md` (Palette), `docs/dev/graphics_reference_revision_contract.md` (Bildstatus), `docs/dev/ui_native_design_contract.md` (`TacticalUITheme` als einzige Theme-Quelle, Fokus/Auswahl/Hover getrennt), `scripts/ui/ui_tokens.gd`, `scripts/ui/tactical_ui_theme.gd`, `scripts/ui/shell/ui_terminal_panel.gd`.

## Akzeptanzkriterien
- Nutzer hat eine Tafel gewählt (Stand: offen).
- Theme lädt ohne Fehler; jedes Bauteil hat seine StyleBoxen für alle genannten Zustände.
- Pilotfenster sieht im nativen Bild wie die gewählte Tafel aus; Mindestgrößen und Rects der Pilotcontrols sind vorher/nachher gleich.
- Fokus, Auswahl, Hover und gesperrt bleiben unterscheidbar.
- Assets mit `.import` in git.

## Betroffene Dateien (geplant)
`Assets/curated/ui_baukasten/*.svg(.import)`, `Assets/curated/ui_baukasten/sternen_ui_theme.tres`, `scripts/ui/tactical_ui_theme.gd`, Pilot: `scripts/ui/shell/ui_terminal_panel.gd` bzw. das Werkstatt-Fenster, neuer Verifier unter `scripts/tests/`.

## Lokale Prüfung
Verifier headless; Vorher/Nachher-Bild nicht headless bei 1920×1080.

## Risiken / offene Punkte
- 9-Slice mit Eckschnitt: Schnittgröße muss im Randfeld liegen, sonst verzerrt der Schnitt bei kleinen Knöpfen.
- Variante B (Glas) braucht für Unschärfe einen Shader-Durchgang pro Fenster.
- Bis alle Fenster umgestellt sind, stehen alter und neuer Stil nebeneinander.
- Abstimmung Knopfrahmen/Icon-Satz mit der Sitzung „Befehlsleiste: Tooltips, Knöpfe, Icon-Satz“.
