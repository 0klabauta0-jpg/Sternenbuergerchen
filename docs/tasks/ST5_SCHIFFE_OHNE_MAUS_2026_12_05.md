# ST5: Schiffe ohne Maus zuordnen, entfernen und als Führung festlegen

## Ziel / Problem
Review `docs/reports/CODEREVIEW_2026_12_04.html`, Befund ST5. Im Schiffsgruppen-Panel (`scripts/ui/space_wing_panel.gd`) lassen sich Schiffe seit dem Umbau auf Schiffskarten (Commit `2bf88b61f`) nur noch per Ziehen mit der Maus zuordnen oder entfernen. Die Schiffskarten haben keinen Fokus; „Als Führung festlegen“ verlangt eine angeklickte Karte. Die Gruppen-Reiter sind zwar per Tab erreichbar, reagieren aber nur auf die Maus.

## Sinnhaftigkeit / Ursache
Gegen den Code geprüft (05.12.2026, `origin/main` 7909656d7): `_ship_card` setzt keinen `focus_mode`, `_ship_card_input` wertet nur Maustasten aus, die Reiter verbrauchen den Mausdruck in `gui_input` und haben kein `pressed`. Die früheren Auswahlfelder und Knöpfe „Schiff zuordnen“/„Schiff entfernen“ sind ersatzlos entfallen. Befund ist aktuell. Entscheidung des Nutzers: Option 2, Karten fokussierbar und Tastenaktionen, Ziehen bleibt.

## Umfang
- Schiffskarten (einfach und OM-Karte) fokussierbar, Fokuskontur aus `TacticalUITheme`.
- `ui_accept` auf der Karte wählt das Schiff wie der Klick; `ui_accept` auf dem Reiter wirkt wie der Klick (wählen, auf-/zuklappen).
- Neue, dauerhaft gebaute Zeile „Gewähltes Schiff“: Knopf „Zuordnen zu …“ (Liste der anderen Gruppen und „Neue Schiffsgruppe“), „Aus der Gruppe nehmen“, „Als Führung festlegen“ (wandert aus „Schiffsgruppen verwalten“ hierher).
- Bedienhilfe nennt die Bestätigungstaste aus der Input-Map.
- Fokus wird nach dem Neuaufbau der Karten auf das gleichnamige Control zurückgesetzt.

## Nicht-Ziele
- Keine Änderung am Ziehen mit der Maus, an Commands, an `SpaceWingState` oder am Laufzeitadapter.
- Keine Änderung an Sternkarte, Basisleiste (`scripts/meta/homebase_screen.gd`) oder Markern (paralleler Auftrag).
- Kein Speichern von Schiffsgruppen.

## Zustandsbesitz
Unverändert. Mitgliedschaft und Führung gehören `SpaceWingState` hinter `SimulationRoot` (Zugriff über `space_wing_command` des Laufzeitadapters). Das Panel hält wie bisher nur Auswahl (`_selected_craft`, `_selected_wings`) und Auf-/Zuklapp-Zustand. Die Tastaturknöpfe rufen `move_craft` bzw. `_set_leader` auf, also exakt den Weg des Ablegens (`wing_remove`, `wing_create`, `wing_assign`, `wing_leader_set`).

## Relevante Contracts / Dokumente
`docs/dev/ui_native_design_contract.md` (Abschnitt „Ziehen und Ablegen braucht einen Weg ohne Maus“), `docs/ARCHITECTURE.md` (UI-Regeln), Commit `2bf88b61f` (Einführung der Schiffskarten).

## Akzeptanzkriterien
1. Jede sichtbare Schiffskarte hat `FOCUS_ALL` und ist per `ui_focus_next` erreichbar; die fokussierte Karte zeichnet eine Fokuskontur.
2. Nur mit Fokus und Eingabeaktionen (keine Mausereignisse): Schiff wählen, einer anderen Gruppe zuordnen, in eine neue Gruppe legen, aus der Gruppe nehmen, als Führung festlegen. Ergebnis wird an einem echten `SpaceWingState` geprüft.
3. Die Tastaturwege senden dieselbe Command-Folge wie das Ablegen.
4. Nach jeder Aktion hält ein sichtbares Control des Panels den Fokus.
5. Regression: echtes Ziehen mit der Maus (Druck, Bewegung, Loslassen über `push_input`) ordnet weiter zu.
6. Nachbarprüfer unverändert grün bzw. unverändert im Vorstand.

## Betroffene Dateien
`scripts/ui/space_wing_panel.gd`, `scripts/tests/orbit_om_map_verifier.gd`, `docs/dev/ui_native_design_contract.md`, diese Datei, Bildbeleg unter `docs/qa/st5_schiffe_tastatur_20261205/`.

## Lokale Prüfung
- `orbit_om_map_verifier` (erweitert: Tastaturweg + echtes Ziehen) vorher rot, nachher grün.
- Nachbarn: `playtest_20261112_wing_cards`, `button_hit_area_verifier`, `playtest_20261112_group_jump`, `playtest_20261112_group_real_adapter`, `starmap_course_preview_verifier`, `astra_menu_fixes_20261113`.
- Bildbeleg: nicht-headless 1280×720, Panel mit fokussierter Schiffskarte.

## Risiken / offene Punkte
- Die Liste „Zuordnen zu …“ ist ein Popup; Controller-Bedienung im Popup folgt Godots Standard (`ui_up`/`ui_down`/`ui_accept`).
- Menschliche Prüfung mit echtem Controller steht aus.

## Stand 05.12.2026
- Umgesetzt wie im Umfang beschrieben. Bedienform: fokussierte Karte + `ui_accept` wählt, darunter die dauerhafte Zeile „Gewähltes Schiff“ mit „Zuordnen zu …“ (MenuButton, Liste wird erst beim Öffnen gefüllt), „Aus der Gruppe nehmen“, „Als Führung festlegen“. Reiter: erster Druck wählt und öffnet, weiterer Druck auf die schon gewählte Gruppe klappt um. Die Bedienhilfe liest die Taste aus `ui_accept` (hier „Enter“).
- Fokusrahmen ist der Fokusrahmen von `TacticalUITheme` (`COLOR_ACTION` = Amber, 2 px), 3 px außen um die Karte. Die Auswahl ist ebenfalls Amber (dünne Innenkante, hellere Fläche); beide sind unterscheidbar, aber farbgleich, weil das Theme Fokus und Handeln in Amber führt.
- `orbit_om_map_verifier`: Ausgangsstand ohne Erweiterung 45 Prüfungen/2 Fehler; erweitert auf dem alten Panel 68/20 (rot: alle 18 neuen Tastaturprüfungen; die neue Zieh-Regression ist schon vorher grün); nach der Änderung 68/2. Die zwei verbleibenden Fehler („Systemansicht: Schiffsgruppen im Zielfeld rechts“, „Zurueck zur Systemansicht“) bestehen unverändert auf `origin/main` und betreffen die Sternkarte, nicht dieses Panel.
- Nachbarn vorher/nachher identisch: `playtest_20261112_wing_cards` 3/0, `button_hit_area_verifier` 104/0, `playtest_20261112_group_jump` 2/0, `playtest_20261112_group_real_adapter` 3/1 (vorbestehend), `starmap_course_preview_verifier` 69/0, `astra_menu_fixes_20261113` 60/0, `star_map_ui_verifier` 146/0, `star_map_o9_verifier` 222/0, `homebase_shell_verifier` 106/0 (vorher wie nachher RID-Leck-Meldungen beim Beenden), `ui_shell_verifier` 242/0.
- Bildbeleg erste Runde: `docs/qa/st5_schiffe_tastatur_20261205/vorher_erste_runde_schiffskarte_fokus_1280x720.png` (alte Darstellung, durch die Nacharbeit ersetzt).

## Nacharbeit 05.12.2026 (nach unabhängiger Prüfung)
Anlass: Die Prüfung des Zweigs fand sechs Punkte. Jeder wurde zuerst gegen den Code nachvollzogen.
1. **Enter auf der Schiffskarte startete den vorgemerkten Kurs.** `StarMapScreen._input` läuft vor der GUI; `_enter_means_start` nahm nur LineEdit, TextEdit, Tree und BaseButton aus. Jetzt gilt Enter nur als Start, wenn kein Control den Fokus hat, die Karte selbst oder „Start“ ihn hat (`scripts/ui/star_map_screen.gd`, nur `_enter_means_start` und sein Kommentar). Das Wählen per Enter wirkt wie der Klick auf die Karte; wechselt dabei Schiff/Gruppe, verwirft die Sternkarte das vorgemerkte Ziel wie beim Mausklick (K2), gestartet wird nichts.
2. **Rückmeldungen unsichtbar.** `_feedback` lag in der zugeklappten Verwaltung. Es heißt jetzt `WingFeedback` und steht in der Zeile „Gewähltes Schiff“ (Warnfarbe aus `TacticalUITheme.status_color("warning")`), sichtbar auch nach abgelehntem Ziehen.
3. **Fokus auf gesperrtem Knopf.** Nach erfolgreichem „Als Führung festlegen“ und „Aus der Gruppe nehmen“ geht der Fokus auf die Karte des Schiffs (sonst Reiter der Gruppe, sonst Überschrift).
4. **Fokus-Wiederherstellung über bereinigten Knotennamen.** Jetzt über die Metadaten `craft_id`/`wing_id`. Sondenkommentar „Teal“ korrigiert.
5. **Fokus und Auswahl schwer unterscheidbar.** Fokus = abgesetzter Ring (Fokusrahmen des Themes, 2 px, 5 px außen, Kartenabstand 10 px); Auswahl = hellere Fläche (`SURFACE_3`) mit 5-px-Kante links in `COLOR_BORDER_SELECTED`. Globale Fokusfarbe unverändert.
6. **Fehlende Prüfungen** ergänzt (siehe unten).

Zustandsbesitz unverändert: Das Panel hält weiter nur Auswahl, Aufklappzustand und die Rückmeldung; Mitgliedschaft und Führung bleiben bei `SpaceWingState`.

Prüfung (je Lauf eigenes Wegwerfprofil):
- `orbit_om_map_verifier`: vorher (erste Runde) 68/2; Nacharbeitsprüfungen auf dem Stand der ersten Runde 80/7 (rot: N2 Entfernen-Rückmeldung, N2 Zieh-Rückmeldung, N3 zweimal Fokus, N4 Sonderzeichen-Kennung); nachher 80/2. Neu und schon vorher grün (Absicherung): gesperrte Zustände (kein Schiff, Schiff ohne Gruppe, schon Führung, volle Gruppe in der Liste), gewähltes Schiff verschwindet, kein Fokusdiebstahl aus dem Namensfeld, Mausklick auf Reiter klappt genau einmal um.
- `starmap_course_preview_verifier`: vorher 69/0; erweitert auf `origin/main` 85/6 (rot: in Systemansicht und OM-Karte startet Enter auf der Schiffskarte einen Sprung und wählt nicht); nachher 85/0. Geprüft im in die Sternkarte eingebetteten Panel, OM-Karte mit reichen Karten; der Fall „ohne Fokus startet Enter den Kurs“ bleibt grün.
- Die zwei bleibenden Fehler im `orbit_om_map_verifier` sind veraltete Prüfzeilen: `70c4a2287` („Give the star map a ship band…“, 03.12.2026) hat das Panel in der Systemansicht bewusst von `_details_information` nach `_details_tools` verlegt, ohne diesen Prüfer anzupassen.
- Nachbarn nachher (vorher identisch): `playtest_20261112_wing_cards` 3/0, `button_hit_area_verifier` 104/0, `playtest_20261112_group_jump` 2/0, `playtest_20261112_group_real_adapter` 3/1 (vorbestehend), `astra_menu_fixes_20261113` 60/0, `star_map_ui_verifier` 146/0, `starmap_smart_mobile_verifier` 146/0, `star_map_o9_verifier` 222/0, `homebase_shell_verifier` 106/0, `ui_shell_verifier` 242/0. `review_completion_ux_20261113` (prüft Enter-Verhalten von Menüs): auf `origin/main` wie nachher 6 FAIL, ein `SCRIPT ERROR` (`has_unsaved_progress` an einem Dictionary, Zeile 139) und kein Ende ohne Zeitlimit; vorbestehend, nicht von dieser Änderung.
- Bildbelege (ohne `--headless`, Vulkan, 1280×720; das Projekt skaliert die logische Fläche ins Fenster):
  - `docs/qa/st5_schiffe_tastatur_20261205/a_drei_zustaende_1280x720.png`: drei einfache Panels nebeneinander, „nur fokussiert“ (Alpha mit Ring), „nur gewählt“ (Bravo mit Fläche und Kante links), „gewählt und fokussiert“ (Alpha mit beidem). Aus zwei Aufnahmen zusammengesetzt, weil ein Fenster nur einen Tastaturfokus hat: das rechte Panel stammt aus der zweiten Aufnahme.
  - `docs/qa/st5_schiffe_tastatur_20261205/b_om_karte_fokus_1280x720.png`: reiche Schiffskarten wie in der OM-Karte (freistehendes Panel), Bravo gewählt, Alpha fokussiert.
  - `docs/qa/st5_schiffe_tastatur_20261205/c_rueckmeldung_abgelehnt_1280x720.png`: Charlie fliegt; „Aus der Gruppe nehmen“ abgelehnt, „Das Schiff fliegt gerade und kann nicht umgeordnet werden.“ steht sichtbar unter den Knöpfen.
- Offen: Prüfung mit echtem Controller; Bildbeleg im echten Sternkarten-Bildschirm (die Belege zeigen das Panel freistehend); der Fokusring ist bei 1280×720 durch die Skalierung schmal (2 px logisch).
