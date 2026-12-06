# Anflugart und Haltung direkt auf der Fliegerkarte (2026-12-06)

## Ziel / Problem
Bei der Landepunktwahl zeigt die Schiffskarte rechts oben nur die Anflugrichtung (Wahlscheibe NW/NE/SW/SE).
Anflugart (Tief / Normal / Steil) und Haltung (Vorsichtig / Normal / Aggressiv) liegen im Detailfenster hinter „Mehr“.
Nutzerwunsch (Playtest 06.12.): beides direkt auf der Karte wählen, „nur Icons“, Name beim Überfahren,
Karte bleibt genauso groß.

## Sinnhaftigkeit / Ursache
Die Wahl gehört zum selben Moment wie Landezone und Richtung. Der Umweg über „Details → Mehr“ kostet drei Klicks
und verdeckt die Karte. Die Befehle gibt es schon (`set_dropship_approach_path`, `set_dropship_approach_style`).

## Umfang
- Neue Darstellung `scripts/ui/components/approach_profile_picker.gd`: zwei Zeilen mit je drei Zeichenknöpfen
  (30×26), selbst gezeichnete Strichzeichen im Stil der `UiShellIcons` (Strich 1,6), Farben aus `UiTokens`.
  Ruhe: SURFACE_2/LINE; gewählt: Füllung AMBER, Zeichen INK; gesperrt: SURFACE_1, Zeichen TEXT_DISABLED.
- Hinweis je Knopf: „Anflug: Tiefflug / Normal / Steil“ bzw. „Haltung: Vorsichtig (defensiv) / Normal / Aggressiv“,
  „(gewählt)“ beim aktiven Knopf, darunter die vorhandenen Regeltexte (`path_tooltip`, `STYLE_TOOLTIPS`).
- `mission_a5_dropship_presenter.gd`: Die Knöpfe ersetzen die Überschrift „Anflugrichtung“ links neben der Wahlscheibe
  in derselben Zeile (`ApproachRow`, Höhe 56 = Scheibe). Sichtbar wie die Scheibe (nicht gelandet, nicht in der Luft).
- Klick ruft `_on_mission_dropship_card_approach_path_pressed` / `_on_mission_dropship_card_approach_style_pressed`
  des Controllers, also denselben Weg wie das Detailfenster (lokal `_select_approach_*`, im Netz der autoritative Befehl).
  Die aktive Wahl wird bei jedem Auffrischen aus der Karte bzw. dem Controllerplan gelesen.

## Zustandsbesitz
Unverändert: Anflugart und Haltung besitzt `MissionDropshipCardsState` (`_cards`) im Missionscontroller;
`SimulationRoot._air_attack_style` liest weiter die Schiffskarte. Die UI speichert nichts.

## Nicht-Ziele
- Keine Änderung an Regeln, Zahlen oder Befehlen von Anflugart/Haltung.
- Detailfenster bleibt wie es ist (Zeilen hinter „Mehr“ bleiben, gleicher Befehlsweg).
- Keine eigenen SVG-Dateien: die Zeichen kommen aus dem gemeinsamen Icon-Satz (siehe Nachtrag).

## Relevante Dokumente
- `docs/dev/ui_native_design_contract.md`, `scripts/ui/ui_tokens.gd`, `scripts/ui/shell/ui_shell_icons.gd`
- `scripts/mission/air_defense_approach_plan.gd` (Stil/Weg-Kennungen, Hinweistexte)
- `docs/tasks/FLUGABWEHR_ANFLUGSTIL_REPARATUR_2026_11_15.md` (Anflugstil), Task LA (Anflugweg)

## Akzeptanzkriterien
1. Bei Landepunktwahl sind sechs Zeichenknöpfe sichtbar, ohne Text, mit Namen im Hinweis.
2. Je Zeile ist genau ein Knopf aktiv; er entspricht dem Plan des Controllers.
3. Klick setzt Anflugart/Haltung über die Controllermethode des Detailfensters; die Karte folgt auch Änderungen von dort.
4. Kartengröße exakt wie ohne die Knöpfe, mit zwei Schiffen und gesetzter Landezone gemessen:
   - Auf main 248b8cfcc: 304×206 (1280×720), 320×219 (1920×1080), 376×239 (3440×1440).
   - Nach dem Rebase auf main 1bd49a69f: 304×200, 320×211, 376×231. Gemessen mit dem main-Presenter ohne Knöpfe; die Karte ist durch main-Änderungen niedriger geworden.
   - Zusätzlich gilt unabhängig von main: Die Mindesthöhe des Wählers ist nicht größer als die der Scheibe, und seine Mindestbreite passt neben die Scheibe.
5. Knöpfe liegen in der Karte und überdecken die Wahlscheibe nicht.

## Betroffene Dateien
- `scripts/ui/components/approach_profile_picker.gd` (neu)
- `scripts/ui/mission_a5_dropship_presenter.gd`
- `scripts/tests/fliegerkarte_anflug_haltung_verifier.gd` (neu)

## Lokale Prüfung
- `fliegerkarte_anflug_haltung_verifier` (Auswahl, Hinweise, Befehlsweg, Kartengröße an drei Auflösungen)
- Nachbarn: `mission_a5_dichte_verifier`, `approach_profile_flow_verifier`, `air_defense_approach_landing_verifier` u. a. (siehe Status)
- Vorher/Nachher-Bild 1280×720 und 1920×1080 im Notizordner des Dirigenten (`anflug_haltung_fliegerkarte/`)

## Risiken / offene Punkte
- Die Überschrift „Anflugrichtung“ entfällt auf der kleinen Karte; die Richtungsknöpfe behalten ihre Hinweise.
  Falls der Nutzer die Überschrift vermisst: als Hinweis der Scheibe oder kleiner Zeilenkopf (kostet Breite).
- Bildbeleg mit dem gemeinsamen Importcache: die Barlow-Schriften fehlen dort, Bilder zeigen die Ersatzschrift.
- Hover-Hinweis ist nur strukturell geprüft (Text), nicht im Bild.

## Nachtrag 06.12.: Icon-Satz statt gezeichneter Zeichen
- Seit main 1bd49a69f gibt es `anflug_tief|normal|steil` und `haltung_vorsichtig|normal|aggressiv` als weiße SVGs in
  `Assets/curated/ui_icons/`, registriert in `UiShellIcons.PARAMETER_IDS`. Die Haltungszeichen sind dieselben wie in der Haltungsreihe der Befehlsleiste.
- Die Knöpfe setzen `button.icon = UiShellIcons.get_icon(...)`, mit Icon-Breite 20 px und mittig ausgerichtet.
  Die Farbe kommt über die Icon-Farben des Knopfes: TEXT in Ruhe, INK auf AMBER, wenn gewählt, TEXT_DISABLED, wenn gesperrt.
- Liefert `get_icon` null, zeichnet `GlyphButton._draw` das alte Strichzeichen als Ersatz. Die Knopfgröße bleibt 30×26.
- Prüfumgebung: Der gemeinsame Importcache kennt die neuen SVGs noch nicht. Der Prüfer und die Bildprobe lesen deshalb die
  echten SVG-Dateien und legen sie vorab als Textur in den Zwischenspeicher von `UiShellIcons`. Im Spiel und im Export übernimmt das der Import.
- Bilder: `anflug_haltung_fliegerkarte/icons/` im Notizordner des Dirigenten (vorher, nachher, vergleich_icons, je 1280×720 und 1920×1080).
