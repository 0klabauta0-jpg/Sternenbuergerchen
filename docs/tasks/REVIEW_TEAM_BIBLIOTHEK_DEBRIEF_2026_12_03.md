# Review Paket 3: Team-Bibliothekspruefung und Debrief-Stil

## Ziel und Ursache
Der gemeinsame Bibliotheks-/Debriefpruefer meldet seit dem O11-Debriefumbau 49/1. Die alte Assertion fordert ein halbtransparentes Panel. O11 hat stattdessen eine Fensterflaeche `UiTokens.SURFACE_1` eingefuehrt; der Kataloghintergrund und seine Abdunklung bleiben eigenstaendig vorhanden.

## Umfang und Nichtziele
Nur den veralteten Testvertrag auf den bereits integrierten O11-Fensterstil aktualisieren. Keine Aenderung an Darstellung, Teamarchiv, Speicherbesitz oder Spielzustand. Die bestehenden Pruefungen fuer Hintergrund, Zuschnitt, Abdunklung und Teamarchiv bleiben bestehen.

## Grundlagen und Akzeptanz
Arbeitsplan Paket 3b, `REVIEW_SICHERES_SPEICHERN_2026_12_02.md`, O11-Implementierung `scripts/meta/debrief_screen.gd`, `scripts/ui/ui_tokens.gd`. Der aktuelle Stil wird anhand des tatsaechlichen StyleBox-Farbwerts geprueft; fehlendes Panel oder abweichende Farbe muessen scheitern. Bibliothekstest im getrennten Temp-Profil, Enginefehler und Rueckgabewert separat pruefen.

## Betroffene Dateien und lokale Pruefung
`scripts/tests/bugfix_debrief_background_and_main_menu_team_library.gd` und diese Taskdatei. Basis auf 625b6fc38: 49/1, Fehler ausschliesslich alte Transparenzannahme, `%TEMP%/sb_debrief_current_red.log`.

## Risiken und offene Punkte
Dies ist eine Testkorrektur fuer eine bereits getroffene Designentscheidung, keine visuelle Neuabnahme des Berichts und keine neue Absicherung gegen konkurrierende fremde Dateischreiber. O11s alte Metadatenbezeichnung `translucent_high_contrast_panel` bleibt separat zu klaeren.

Nach Korrektur im frischen separaten Temp-Profil: 50/0, Godot 4.6.2 Prozesscode 0, keine ERROR-/WARNING-Zeile (%TEMP%/sb_debrief_current_green.log). Die neue Assertion prueft die aktuelle Farbkonstante und verlangt eine vorhandene StyleBox; alle uebrigen Assertions blieben erhalten.
