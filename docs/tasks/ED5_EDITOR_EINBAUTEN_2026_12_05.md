# ED5 Folgeauftrag: Editor sperrt bei begehbaren Läden dieselben Felder wie der Einsatz (05.12.2026)

Status: **umgesetzt, headless geprüft** auf `task/ed5-editor-einbauten-20261205` (Basis `integration/abnahme3-20261205`, lokal).
Anlass: unabhängige Prüfung nach Zusammenführung von [ED5 Editor](ED5_BEGEHBARE_LAEDEN_EDITOR_2026_12_05.md) und
[ED5 Innenraum-Daten](ED5_LAEDEN_INNENRAUM_DATEN_2026_12_05.md): Je nach Stellung sind 13 bis 87 Felder eines Ladens im Editor
frei, im Einsatz aber gesperrt (Theke, Regale, Vitrinen, Paletten). Ein Kartenautor kann dort Objekte ablegen oder Wege planen,
die im Einsatz in einem Einbau stecken.

## Ziel / Problem
Editor und Einsatz sind sich für die fünf Polisa-Läden bei jedem Feld einig, ob es gesperrt (Wand, Einbau, Innenfeld ohne Weg)
oder frei (Innenraum, Tür) ist, in allen Drehungen und üblichen Maßstäben. Eine einzige Quelle für die Regel.

## Ursache
Der Editor (`building_layout_authoring.gd::owns_reserved_grid`) leitet Rand/Anker aus der Katalog-Hülle mit eigener Randdicke
(`EDGE_DEPTH`) ab. Der Einsatz (`gebaeude_innenraum.gd`, Wandmodus) sperrt jedes Feld, dessen Sechseck ein Wandband (mit
Türlücke) oder einen Einbau aus `blockers_local_m` überlappt, dazu Innenfelder ohne Weg zur Tür. Zwei Regeln, zwei Geometrien.

## Lösung (Schnitt)
- `gebaeude_innenraum.gd` erhält eine schmale reine Abfrage `wall_mode_cells_for_prop(spec, cell)`: baut aus einem
  `place_presentation.props`-Eintrag dasselbe Gebäude wie `buildings()` und gibt `cells()` zurück; leer ohne Wandmodus-Eintrag.
  Laufzeitverhalten unverändert (neue Funktion, keine bestehende geändert).
- Der Editor fragt diese Abfrage für begehbare Bausteine auf Hexkarten (Ergebnis zwischengespeichert je Pfad, Mitte, Maßstab,
  Drehung) und behandelt genau die Wandfelder als Ladenfelder. Die Zellgröße kommt wie im Einsatz aus
  `outpost_structure_blocking.gd::cell_size()`.
- Ohne Wandmodus-Eintrag (anderes Modell, Requisit ohne `path`) oder auf Rechteckkarten bleibt die bisherige Editorregel
  (versetzte Hülle, Anker) unverändert.
- Zusatz: Hat ein Laden nach Setzen, Verschieben, Drehen oder Skalieren keine freien Türfelder (Einsatz sperrt dann den ganzen
  Innenraum), meldet der Editor das.

## Zustandsbesitz
Regel und Maße gehören allein `gebaeude_innenraum.gd`/`gebaeude_innenraum.json`; der Editor hält nur einen abgeleiteten
Zwischenspeicher ohne eigene Geometrie. Kartendaten unverändert.

## Umfang und Nicht-Ziele
- Umfang: `building_layout_authoring.gd`, `gebaeude_innenraum.gd` (nur neue Abfrage), `map_editor.gd` (Meldung), Prüfer, Verträge.
- Nicht-Ziel: Änderung der Einsatzregel oder der Datensätze; Rechteckkarten im Einsatz; Leistung von `id_at_grid` allgemein.

## Relevante Contracts / Dokumente
- `docs/dev/editor_building_authoring_contract.md` (beide ED5-Abschnitte), `docs/dev/map_editor_asset_workflow_contract.md`
- `docs/tasks/ED5_LAEDEN_INNENRAUM_DATEN_2026_12_05.md`, `docs/tasks/ED5_BEGEHBARE_LAEDEN_EDITOR_2026_12_05.md`

## Akzeptanzkriterien
1. Neuer Abgleich-Prüfer: fünf Läden × Drehungen 0..330° in 30°-Schritten × Maßstäbe 0,75/1,0/1,25/1,5 auf Hex: Menge der
   Editor-Ladenfelder = Menge der Einsatz-Sperrfelder, Feld für Feld. Zusätzlich je Laden einmal über den echten
   `TerrainRegistry`-Weg (`outpost_structure_blocking.apply_to_registry`).
2. Am Code vor der Änderung rot, danach grün.
3. Ohne Wandmodus-Eintrag und auf Rechteckkarten verhält sich der Editor wie vorher (Teil A von
   `editor_ed5_laeden_nacharbeit_verifier` unverändert grün, gleiche INFO-Zeilen).
4. Nachbarprüfer unverändert: `editor_ed5_laeden_nacharbeit_verifier`, `editor_polisa_bausteine_verifier`,
   `gebaeude_innenraum_verifier`, `field_fixtures_verifier`; vorbestehend rot `outpost_blocking_verifier`,
   `gebaeude_dach_verifier` mit denselben Zahlen.

## Betroffene Dateien
`scripts/editor/building_layout_authoring.gd`, `scripts/terrain/gebaeude_innenraum.gd`, `scripts/editor/map_editor.gd`,
`scripts/tests/editor_ed5_einbauten_abgleich_verifier.gd` (neu), angepasste Editor-Prüfer, Verträge.

## Lokale Prüfung
Wegwerfprofil je Lauf unter `%TEMP%\sb_ed5_einbauten\`, Godot 4.6.2 headless, jeweils Exit-Code, Ergebniszeile, keine
`SCRIPT ERROR`/`Parse Error`.

| Prüfer | Basis (Integrationszweig) | vor der Änderung (neuer Prüfer) | nach der Änderung |
|---|---|---|---|
| `editor_ed5_einbauten_abgleich_verifier` (neu) | – | 3/241, Exit 1 | 249/0, Exit 0 |
| `editor_ed5_laeden_nacharbeit_verifier` | 370/0 | – | 370/0 (Teil A und INFO-Zeilen zeichengleich) |
| `editor_polisa_bausteine_verifier` | 133/0 | – | 137/0 |
| `gebaeude_innenraum_verifier` | 2715/0 | – | 2715/0 |
| `field_fixtures_verifier` | 129/0 | – | 129/0 |
| `outpost_blocking_verifier` (vorbestehend rot) | 107/23 | – | 107/23, gleiche FAIL-Zeilen |
| `gebaeude_dach_verifier` (vorbestehend rot) | 17/2 | – | 17/2, gleiche FAIL-Zeilen |

Der rote Lauf zeigte je Stellung 6 bis 33 Felder „nur Editor" (Anker, Türlücke) und 28 bis 63 Felder „nur Einsatz" (Einbauten).
Der 15°-Block (5 Prüfungen) kam nach dem roten Lauf hinzu. Angepasste Prüfer: Anker-Klick ersetzt durch Wandfeld bzw.
Gebäudeliste; Orakel für Einbauten und Tür ist der Einsatzweg; Meldungstext „Wand oder Einbau".

## Risiken / offene Punkte
- Der Anker eines Wandmodus-Ladens gehört dem Laden nur noch, wenn der Einsatz ihn sperrt (meist nicht); Wahl des Ladens über
  ein Wand-/Einbaufeld oder die Gebäudeliste.
- Rechteckkarten: Editor behält die Hüllen-Regel; der Einsatz rechnet axial (nur Hex). Nicht abgeglichen.
- Objekt auf Wand-/Einbaufeld: im Editor gehört das Feld dem Objekt (wählbar, löschbar), im Einsatz bleibt es gesperrt;
  bewusst, gemeldet als „unter Wand oder Einbau".
- Nicht Teil des Abgleichs: andere Sperren der Karte (Objekte, Klippen, Hüllen anderer Gebäude); Maßstäbe außerhalb
  0,75–1,5 nur über die Zugangswarnung (0,5) geprüft; Drehungen in 15°-Schritten nur bei Maßstab 1,0.
- Sichtprüfung im laufenden Editor (Fenster) nicht gemacht; nur headless.
