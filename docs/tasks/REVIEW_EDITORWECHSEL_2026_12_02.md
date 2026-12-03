# Review 3a: Szenariowechsel schuetzt Editorentwuerfe

## Ziel und Ursache
Der aktive Szenariodialog ersetzt bisher das Szenario ohne Nachfrage und laedt bei abweichender Karte unmittelbar die Karte; ungespeicherte Aenderungen und Karten-Undo koennen verloren gehen.

## Umfang und Nichtziele
Den Dialog an dieselbe Bestaetigung fuer betroffene Karten- und Szenarioentwuerfe binden. Szenario und gegebenenfalls Zielkarte vor dem Austausch lesen und auf Ladefehler pruefen. Kein Umbau des Speicherns (Paket 3b), keine Gameplay-Zustaende.

## Grundlagen
Arbeitsplan vom 02.12.2026 Paket 3a; `docs/ARCHITECTURE.md`, `docs/CODEX_RULES.md`.

## Akzeptanz
Alle vier Kombinationen der Dirty-Marker mit gleicher und abweichender Karte pruefen. Abbruch behaelt Inhalt, Pfad, Marker und Undo/Redo beider Entwuerfe. Fehlerhafte oder fehlende Zielressourcen ersetzen nichts. Erfolgreicher Wechsel uebernimmt das Szenario und nur bei abweichendem Pfad die gepruefte Karte.

## Dateien und Pruefung
`scripts/editor/map_editor.gd`, `scripts/editor/map_editor_mission_scenario_panel.gd`, neuer Editor-Verifier. Godot 4.6.2 in isoliertem Profil; vorhandene Editor-Regressionen mit ausfuehren.

## Risiken
Ein Szenarioentwurf kann fachlich unvollstaendig sein; deshalb nur Dateiladefehler und defekte Karten blockieren, nicht jede fachliche Missionsvalidierung. Eine bereits geladene Zielkarte wird bei Bestaetigung weiterverwendet, um erneute IO-Rennen zu vermeiden.

## Ergebnis 02.12.2026
- Der aktive Dateidialog bereitet Szenario und, wenn noetig, die andere Zielkarte vor und fragt bei ungespeichertem betroffenen Entwurf nach. Dieselbe Karte bleibt samt Karten-Undo bestehen, wenn nur das Szenario gewechselt wird. Abbruch verwirft lediglich die vorbereitete Auswahl.
- Fehlende Karten, fehlerhaft geladene Karten und Szenario-Dateiladefehler lassen den bisherigen Editorinhalt unangetastet. Unvollstaendige fachliche Szenarien koennen weiterhin bearbeitet werden. Die direkte API zum programmatischen Laden bleibt ohne Dialog, wendet aber dieselbe Ressourcenpruefung an.
- Godot 4.6.2, isoliertes Wegwerfprofil: `review_editor_scenario_switch_verifier` vor dem Fix 55 Checks / 30 Fehler, nach dem Fix 55 Checks / 0 Fehler; `task_360_mapeditor_mission_scenario_panel_extraction` bestanden. Der portable Runner meldet 2/2 ohne Enginefehler und ohne Leaks. Der Rotlauf enthielt durch bewusst fehlerhafte JSON-Syntax zusaetzlich einen Parserfehler; der Gruenlauf verwendet fuer den ungueltigen Dateityp korrektes JSON und ist frei davon.
- Der Test loest das Signal des echten Szenario-Dateidialogs aus und vergleicht Inhalte, Pfade, Dirty-Marker sowie Undo-/Redo-Inhalt; er ist headless. Eine manuelle Sichtpruefung des Dialoglayouts wurde nicht durchgefuehrt. Paket 3b (atomisches Speichern) ist unabhaengig und hier nicht enthalten.

## Aktueller Einzelspieler-Nachlauf 03.12.2026
Auf Main `1fcd583f6087f13fe3a6b4dc871dfb9c4cdff42a` im eigenen Worktree/isolierten Profil der unveraenderte `review_editor_scenario_switch_verifier` **55/0**, Exit 0 ohne ERROR/WARNING. Er prueft weiterhin alle vier Dirty-Kombinationen bei gleicher und anderer Zielkarte, Abbruch, Inhalt/Pfad/Undo/Redo und ungueltige Ziele ueber das Signal des echten Szenariodialogs. Dies ist ein aktueller funktionaler Nachweis; eine menschliche Sichtpruefung des Dialogs und seiner Formulierungen bleibt offen. [Log](../qa/review_p3_current_20261203/editor_switch.log).
