# Tastenbelegung: Tabelle, änderbar, Vorlagen, Standard (06.12.2026)

## Ziel / Problem
Nutzerwunsch: Die Tastenbelegung in den Einstellungen „schöner tabellenartig“, nach Sinn sortiert und änderbar machen,
z. B. Pfeiltasten statt WASD. Möglichst einfach: Dropdown oder Taste drücken. Zurücksetzen auf Standard muss gehen.
Bisher zeigte das Einstellungsfenster nur eine Textliste („Tastenbelegung (nur Anzeige)“), das Spielmenü (F1) eine Hilfeseite
mit fest eingetragenen Tastennamen.

## Ursache
Die Aktionen standen doppelt als Text (GameSettingsContract.get_input_action_descriptors und Hilfekatalog), ohne Verbindung zur
InputMap. Es gab keinen Speicherort für eigene Tasten.

## Umfang
- Eine Quelle: `scripts/ui/input_binding_catalog.gd` (Aktionen, Gruppen, Standardtasten, Vorlagen, feste Tasten, Konfliktprüfung,
  Speichern/Laden/Anwenden, Tastentexte für Anzeigen).
- Tabelle `scripts/ui/input_binding_table.gd`: Spalten Aktion, Taste 1, Taste 2, Standard. Gruppen: Kamera; Trupp und Befehle;
  Anzeige auf der Karte; Spiel und Fenster. Feld anklicken und Taste drücken, Esc bricht ab, Rechtsklick leert.
  Aufklappfeld „Vorlage“: Standard (WASD), Pfeiltasten; „Eigene Belegung“ wird angezeigt, wenn keine Vorlage passt.
  „Standard“ je Zeile und „Alle auf Standard“.
- Konflikt: Belegt die Taste schon eine andere Aktion, erscheint eine Leiste „Tauschen“ / „Abbrechen“. Doppelt belegte Felder
  (z. B. aus einer von Hand bearbeiteten Datei) sind rot mit Tooltip.
- Speichern in den Einstellungen `user://sternenbuergerchen_settings.cfg`, Abschnitt `[input]`, Schlüssel `bindings`
  (nicht im Spielstand). `GlobalEscapeMenu._ready` legt die Belegung beim Start auf die InputMap.
- Änderungen gelten sofort (InputMap und Datei), unabhängig von „Anwenden“/„Abbrechen“ des Einstellungsfensters.
  Begründung: einfache Bedienung, keine zweite Entwurfswahrheit für Tasten.
- Hauptmenü (Einstellungen) und Spielmenü (F1 „Kartensteuerung“) zeigen dieselbe Tabelle.
- Anzeigen lesen den Katalog: Tastenkappen der Befehlsleiste (`MissionA5HudLayout.key_text`), Gedanken-Hinweis
  (`ComicBubbleSettings.get_input_prompt_label`), Einstellungs-Schnappschuss (`get_input_action_descriptors`).
- Gitter-Taste H wird die Aktion `terrain_toggle_grid` (Standard H) und ist damit belegbar.

## Feste Tasten (Entscheidung)
Esc, F1 und F9 sind fest und nicht belegbar; sie stehen als graue Zeilen „fest“ in der Tabelle. F3 ist belegbar.
- Esc ist der Notausgang: Spielmenü, Zurück und Abbruch der Tastenaufnahme. Wäre Esc umbelegbar, könnte man sich aus Menüs
  und aus der Aufnahme selbst aussperren. Esc ist außerdem an rund zehn Stellen direkt abgefragt (Fenster, Karte, Intro).
- F1 öffnet die Kartensteuerung mit dieser Tabelle; sie muss immer erreichbar sein, um eine verbaute Belegung zu reparieren.
- F9 (Bodenkacheln) ist ein Prüfschalter, der direkt per Tastencode abgefragt wird; als feste Taste kollidiert er mit keiner Aktion.
- F3 (Bildrate und Spieldaten): Die Sitzung Einsatzkarte hat F3 als Eingabeaktion `toggle_performance_overlay` angelegt
  (Abstimmung 06.12.2026). Damit ist F3 eine normale Zeile in „Anzeige auf der Karte“, Standard F3. Sie schaltet nur eine
  Anzeige und kann niemanden aussperren, deshalb kein Schutz. Fehlt die Aktion in project.godot, legt der Katalog sie an.
Alternative „geschützt, aber belegbar mit Warnung“ verworfen: mehr Zustände, kaum Nutzen.
Mausaktionen (Auswählen, Befehl, Zoomen, Drehen ziehen) sind ebenfalls nur angezeigt.

## Nicht-Ziele
- Maus- und Controllerbelegung, Belegung je Spielmodus (Sternkarte/Einsatz getrennt).
- Umbau der fest abgefragten Tasten (Esc an vielen Stellen, F1, F3, F9, Tab im Menüfokus).

## Relevante Dokumente
- `docs/dev/ui_native_design_contract.md`, UI-Baukasten `docs/tasks/UI_BAUKASTEN_2026_12_06.md` (Tabelle nutzt `TacticalUITheme.get_kit_theme()`).
- Einstellungen ST3–ST6 (`einstellungen_st3_st6_20261205_verifier`).

## Akzeptanzkriterien
- Tabelle mit Aktion/Taste 1/Taste 2, nach Gruppen, änderbar per Klick und Tastendruck. ✔
- Vorlage Pfeiltasten: Kamera auf den Pfeilen, WASD frei, Drehen auf Ende / Bild ab (Q/E als Taste 2). ✔
- Konflikt fragt: tauschen oder abbrechen. ✔
- Standard je Zeile und für alle. ✔
- Speichern in user://, beim Start auf InputMap. ✔
- Hauptmenü und Spielmenü zeigen dieselbe Tabelle. ✔
- Vorher/Nachher-Bild 1920×1080 (Notizordner `tastenbelegung/`). ✔
- Prüfer `tastenbelegung_verifier`; bestehende Einstellungsprüfer grün.

## Betroffene Dateien
- neu: `scripts/ui/input_binding_catalog.gd`, `scripts/ui/input_binding_table.gd`, `scripts/tests/tastenbelegung_verifier.gd`,
  `scripts/tests/tastenbelegung_capture_probe.gd`
- geändert: `scripts/ui/game_settings_contract.gd` (Beschreibungen aus dem Katalog), `scripts/ui/main_menu_screen.gd`
  (Abschnitt Tastenbelegung), `scripts/ui/global_escape_menu.gd` (Start-Anwendung, F1-Feld mit Tabelle),
  `scripts/ui/mission_a5_hud_layout.gd`, `scripts/ui/comic_bubble_settings.gd`, `scripts/terrain/terrain_map_3d_view.gd` (H als Aktion),
  `data/contextual_help_catalog.json` (Kartensteuerung ohne fest eingetragene Tasten)

## Lokale Prüfung
- `tastenbelegung_verifier` (headless)
- Nachbarn: Einstellungen, Hauptmenü, Spielmenü, Hilfe, Tastenkappen (siehe IMPLEMENTATION_STATUS)
- Bildsonde `tastenbelegung_capture_probe.gd` (gerendert, 1920×1080): Einstellungen, Konfliktleiste, Spielmenü F1

## Risiken / offene Punkte
- Tastenkappen in einer schon gebauten Befehlsleiste zeigen eine neue Taste erst beim nächsten Neuaufbau der Leiste.
- Physische Tasten: Auf AZERTY liegt „W“ an der Stelle von Z; die Tabelle zeigt den Namen der jeweiligen Tastaturbelegung.
- `tactical_cycle_fireteam_next` (Tab) passt auch bei Umschalt + Tab (unveränderte Altregel der InputMap).
- Echter Playtest in der exe offen.
