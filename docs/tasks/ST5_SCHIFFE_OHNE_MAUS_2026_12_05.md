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

## Stand
(wird nach der Umsetzung ergänzt)
