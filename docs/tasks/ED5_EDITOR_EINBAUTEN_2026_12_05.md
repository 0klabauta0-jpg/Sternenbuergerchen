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

## Nacharbeit Bedienung (05.12.2026, nach Prüfung des Abgleichs)
Zustandsbesitz unverändert: Wand-, Tür- und Innenfelder kommen weiter nur aus `gebaeude_innenraum.gd`; neu ist dort die reine
Abfrage `reachable_inner(cells, is_free, open_min, not_outside)` (Laufzeit nutzt sie nicht). Der Editor liefert nur die
Kartenseite (Kachel begehbar, keine Wand/kein Einbau eines Ladens).

1. **Tür zustellbar** – gewählt: Türfelder bleiben im Editor freier Boden (wie im Einsatz), aber Pinsel mit Objekt oder
   unbegehbarem Ergebnis (Probe über den Katalog), Netzwerkteile mit Objekt/unbegehbar, Kachelwert „nicht begehbar“ und
   Objekt-Verschieben auf ein Türfeld werden abgelehnt („Türfeld eines Ladens bleibt frei …“). Höhe/Rampe/Klippe sind auch
   auf Türfeldern vor der Wand gesperrt (die liegen nicht in `reserved_grids`). Begründung: stellt den früheren Schutz her,
   ohne Türfelder zu Wand zu machen; zusätzlich meldet der Editor nach Pinsel und Objekt-Verschieben im Grundriss oder an der
   Tür eines Ladens, wenn ein Laden dadurch unerreichbar wird (Kistenring hinter der Tür).
2. **Zugangswarnung** – `building_layout_authoring.closed_shops(map)` prüft nach jeder Gebäudeaktion alle Wandmodus-Läden:
   Innenfelder, die von außen (mindestens 24 freie Felder außerhalb aller Läden, wie `_open_ground`) erreichbar sind.
   Erfasst Wand/Einbau eines anderen Ladens vor der Tür, Objekte und unbegehbare Kacheln, Tür ohne Innenfeld. Text nennt
   den Laden: „Achtung: Polisa: Laden … (building_N) ist in dieser Stellung von außen nicht begehbar (Tür zu, verstellt oder
   kein Innenraum); im Einsatz bleibt der Laden zu.“
3. **Eigenschaftsfelder am Anker** – bestätigt: bei gewähltem Gebäude ist das gewählte Feld der (bei Läden freie) Anker, und
   `_apply_property_controls_to_selected_tile` sowie `_explicit_terrain_selection` änderten ihn still. Jetzt: bei gewähltem
   Gebäude lehnen Eigenschaftsfelder und Geländeauswahl ab („Gebäude gewählt: Kachelwerte gelten nur für einzelne Felder.
   Erst ein Feld wählen.“), die Geländeauswahl ist leer, die Felder werden zurückgesetzt.
4. Kommentar und Tooltip der Gebäudeliste beschreiben die Wahl über Liste bzw. Wand/Einbau.
5. Hand-Orakel im Abgleich-Prüfer (Versorgung 0°, Maßstab 1,0): 11 Türfelder einzeln von Hand hergeleitet, benannte Wand-,
   Einbau-, Türkanten- und Innenfelder, Wandzahl 160 aus von Hand ausgeschriebenen Rechtecken (nicht aus `cells()`).
6. Leistung siehe unten.

Nicht geändert, nur festgehalten: Radierer und Entf auf einem Einbaufeld im Raum entfernen den ganzen Laden (ein Undo-Schritt),
gleiche Regel wie bisher am Rand.

### Prüfer der Nacharbeit
| Prüffall | rot (Stub mit altem Verhalten) | grün |
|---|---|---|
| `editor_ed5_laeden_bedienung_verifier` (neu, Punkte 1–4) | 11/12, Exit 1 | 23/0 |
| `editor_ed5_einbauten_abgleich_verifier`: Zugang 1320 Stellungen (5 Läden × 24 Drehungen × 11 Maßstäbe 0,3–1,0) | 120 Abweichungen (Tür ohne Innenfeld) | 0 Abweichungen, 210 zu |
| dito: Versorgung/Fracht 17 Felder, Rüstung/Infanterie 45° (9,9), Tür voller Kisten, Tür unbegehbar, Text mit Ladennamen | 7 rot | grün |
| dito: Hand-Orakel (3 Prüfungen) | – (neu, auf geändertem Code grün; aus `cells()` unabhängig) | grün |

### Leistung (AGENTS.md §5)
Messung `%TEMP%\sb_ed5_einbauten\perf_id_at_grid.gd`: Hexkarte 90×70, 1/5/20 Läden, 1620 Aufrufe auf einem Raster über die
Karte; alt = Quelltext von `integration/abnahme3-20261205` (per `git show`), im selben Lauf auf derselben Karte.

| Messung | 1 Laden | 5 Läden | 20 Läden |
|---|---|---|---|
| `id_at_grid` alt, je Aufruf | 72 µs | 392 µs | 1561 µs |
| `id_at_grid` neu, Zwischenspeicher warm | 44–53 µs | 235 µs | 994 µs |
| neu, erster Aufruf nach Änderung (alle Läden neu berechnet) | 14 ms | 104 ms | 372 ms (≈ 15–22 ms je Laden) |
| `walkable_footprint_id` alt / `height_locked_shop_id` neu (Höhenvorschau, Höhensperre) | 75 / 87 µs | 322 / 429 µs | 1225 / 1845 µs |
| `door_shop_id` neu (je Pinselfeld, Verschieben) | 42 µs | 223 µs | 962 µs |
| `closed_shops` neu (je Gebäudeaktion, Pinsel im Laden) | 0,6 ms | 3,1 ms | 12,8 ms |

Bewertung: `id_at_grid` ist mit warmem Zwischenspeicher schneller als vorher (keine versetzte Hülle je Aufruf). Die
Höhenvorschau je Bild (`id_at_grid` + Höhensperre) bleibt etwa gleich (20 Läden: alt 2,8 ms, neu 2,8 ms). Der Pinsel wird je
Feld um `door_shop_id` teurer (20 Läden: ≈ +1 ms je Feld, ≈ +25 %); einmalig kostet ein geänderter Laden 15–22 ms. Den größten
Anteil trägt in allen Pfaden die Tiefkopie `get_place_presentation()` je Aufruf (vorbestehend). Folgepunkt: eine
nicht kopierende Lesefunktion für `props` bzw. ein Index Feld → Laden mit Dirty-Flag; nicht Teil dieses Tasks.

## Letzte Runde (05.12.2026)
- Netzwerkwerkzeug (`_apply_network_path`) und Mauer mit Tor (`_apply_wall_gate_path`) lösen die Zugangsprüfung aus; Mauer
  mit Tor lehnt Türfelder ab wie der Pinsel (Probe auf der abgelösten Kachel). Pinsel meldet erst nach der Auswahl, die die
  Statuszeile leert. Klippenbild (`_apply_auto_cliff_visual_tile`, macht unbegehbar) lässt Türfelder aus (ohne eigenen Prüffall).
- Flächen- und Umschalt-Auswahl gelten als Feldauswahl (`_field_selection_active`), auch wenn das letzte Feld einem Gebäude
  gehört; Gebäudefelder darin lehnt der Kachelweg je Feld ab. Die Sperre „Gebäude gewählt“ gilt nur bei echter
  Gebäudewahl (Liste, Klick auf Gebäudefeld, nach Setzen/Verschieben).
- Nach dem Laden einer Karte nennt die Statuszeile geschlossene Läden.
- `editor_ed5_laeden_bedienung_verifier`: rot 27/5 (gegen den Stand `2333405f8`), grün 32/0.

**Annahme des Editors, keine Regel des Einsatzes:** `reachable_inner` verlangt einen Weg zu mindestens 24 freien Feldern
außerhalb aller Läden. Der Wandmodus des Einsatzes prüft keinen Zugang und nutzt `_open_ground` nicht. Folge: falscher Alarm
bei einem kleinen, ringsum geschlossenen Hof vor der Tür (gemessen: 7 freie Felder → Editor „zu“, im Einsatz vom Hof aus
betretbar). Ebenfalls nicht erkannt bzw. nicht verhindert: Höhenstufen vor der Tür (gemessen 40 von 40 Fällen verpasst), ein
unbegehbares Gebäude über einem Teil der Tür (wird nicht abgelehnt), Undo/Redo (prüfen nicht neu).

## Risiken / offene Punkte
- Der Anker eines Wandmodus-Ladens gehört dem Laden nur noch, wenn der Einsatz ihn sperrt (meist nicht); Wahl des Ladens über
  ein Wand-/Einbaufeld oder die Gebäudeliste.
- Zugangswarnung kennt keine Höhenunterschiede/Klippen zwischen Tür und Umgebung und keine Sperrhüllen von
  Außenposten-Modellen (`outpost_structure_blocking.hulls`); Höhe ist im Laden und auf Türfeldern gesperrt, ein Höhensprung
  direkt vor der Tür bleibt möglich.
- Netzwerkteile mit Objekt (z. B. Rohre) sind auf Türfeldern jetzt abgelehnt.
- Ein Kistenring im Innenraum wird gemeldet, nicht verhindert.
- Rechteckkarten: Editor behält die Hüllen-Regel; der Einsatz rechnet axial (nur Hex). Nicht abgeglichen.
- Objekt auf Wand-/Einbaufeld: im Editor gehört das Feld dem Objekt (wählbar, löschbar), im Einsatz bleibt es gesperrt;
  bewusst, gemeldet als „unter Wand oder Einbau".
- Nicht Teil des Abgleichs: andere Sperren der Karte (Objekte, Klippen, Hüllen anderer Gebäude); Maßstäbe außerhalb
  0,75–1,5 nur über die Zugangswarnung (0,5) geprüft; Drehungen in 15°-Schritten nur bei Maßstab 1,0.
- Sichtprüfung im laufenden Editor (Fenster) nicht gemacht; nur headless.
