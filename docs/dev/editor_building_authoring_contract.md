# Aktuelle Gebaeude im Karteneditor

Stand10.11.2026; Auftrag: `docs/tasks/EDITOR_BUILDINGS_2026_11_10.md`.

## Besitz und Speicherung
`TerrainMapData.place_presentation.props` besitzt pro Gebaeude `building_id`,
`asset_id`, Szenenpfad, Zentrum in Kartenebene, Elevation, Scale, Yaw und
`reserved_grids`. Der Katalog `data/frontier_building_visual_catalog.json`
liefert die aktuellen Szenen und ihre realen Bounds. Tiles besitzen weiterhin
Walkability, LOS und Deckung; der Renderer veraendert keine dieser Fakten.

`building_authoring.schema_version=1` speichert `next_id` und `base_tiles`.
Letzteres enthaelt nur serialisierbare Terrainfelder unter kanonischen
`x,y`-Schluesseln fuer aktuell reservierte Zellen. Gemeinsame Rasterzellen
behalten ihren Untergrund und ihre Sperre, solange mindestens ein Gebaeude
sie besitzt. Erst der letzte Besitzer gibt sie frei. Die64er/192er-Station
besitzen2/18 stabile IDs und21/189 Untergrunddatensaetze aus dem Altbestand;
ersetzte Factory-Objekte werden beim Freigeben nicht wiederhergestellt.

## Atomare Operation
`building_layout_authoring.gd` plant ohne Mutation. Erst ein erfolgreiches
Ergebnis wird auf dieselbe MapData angewandt. Square-/Hex-Footprints werden
aus den gedrehten, skalierten Modellbounds und echten Zellpolygonen berechnet.
Reale Gebaeudehuellen duerfen nicht ueberlappen; grobe Rasterreservierungen
duerfen sich beruehren. Abgelehnt werden Kartenrandueberstand, belegter oder
unebener Untergrund, Wasser sowie neu blockierte begehbare Marker/Patrouillen.
Scale liegt zwischen0.25 und2.5. Neue Platzierungen verwenden den Palettenwert.
Ein gesetztes Gebaeude laesst sich nachtraeglich skalieren (Aktion `scale`,
Editor S2 01.12.2026): Mitte, Hoehe, Drehung und Kennung bleiben, Huelle und
reservierte Felder werden neu berechnet und wie bei `rotate` geprueft
(Ueberschneidung, Untergrund, Kartenrand, Marker/Patrouillen).

Jede erfolgreiche Operation speichert Presentation und betroffene Tile-
Snapshots in der vorhandenen Editor-Undo-Historie. Ein Strg+Z stellt Modelle,
Reservierungen, Untergrund und vorherige Auswahl gemeinsam wieder her.
Abgelehnte Operationen erzeugen keinen Undo-Schritt. Normale Terrain- und
Gebaeudeaktionen koennen in derselben Historie abwechseln. Ein Schritt nur mit
Gebaeudeplan (begehbare Bausteine aendern keine Kachel) ist ein vollwertiger
Undo-/Redo-Schritt: 3D-Ansicht und beide Stapel folgen (04.12.2026, ED1).

Begehbare Bausteine (Katalogfeld `begehbar: true`, Editor S5 01.12.2026, z. B.
die Polisa-Laeden) werden wie Gebaeude als Ganzes gesetzt, gewaehlt, gedreht,
skaliert, verschoben und entfernt. Ihre `reserved_grids` dienen nur der Auswahl:
Sie sperren keine Felder, legen keine Untergrunddaten an und duerfen sich mit
anderen Gebaeuden ueberschneiden. Im Editor gehoeren ihnen nur Anker und Rand
(05.12.2026, ED5, mit Nacharbeit): Rand = Felder, die nicht ganz in der um die
Randdicke (0,5, Katalogfeld `rand_dicke`) nach innen versetzten Huelle liegen.
Der Innenraum ist freier Boden zum Einrichten, aber ohne Hoehenaenderung; ein
Objekt auf Anker oder Rand geht dem Laden vor. Die Gebaeudeliste waehlt jedes
Gebaeude ueber seine Kennung. Regeln: `map_editor_asset_workflow_contract.md`,
Abschnitt „Begehbare Laeden einrichten".

Editor = Einsatz (ED5 Einbauten, 05.12.2026): Hat ein begehbarer Baustein auf
einer Hexkarte einen Wandmodus-Datensatz (siehe naechster Absatz; heute die
fuenf Polisa-Laeden), gehoeren ihm im Editor genau die Felder, die der Einsatz
sperrt: Wand mit Tuerluecke, Felder unter Einbauten und Innenfelder ohne Weg zur
Tuer. Tuer- und freie Innenfelder (auch der Anker) sind frei; der Laden wird
ueber ein Wand- oder Einbaufeld oder die Gebaeudeliste gewaehlt. Einzige Quelle
ist `gebaeude_innenraum.gd::wall_mode_cells_for_prop` mit der Zellgroesse aus
`outpost_structure_blocking.gd::cell_size()`; der Editor haelt nur einen
abgeleiteten Zwischenspeicher je Modellpfad, Mitte, Massstab und Drehung. Die
Meldung nach Setzen, Verschieben, Drehen und Skalieren nennt Objekte „unter Wand
oder Einbau" und warnt, wenn der Laden keine freie Tuer hat (dann bleibt er im
Einsatz ganz gesperrt). Ohne Wandmodus-Datensatz (anderes Modell, Requisit ohne
`path`) und auf Rechteckkarten gilt die Anker-und-Rand-Regel oben unveraendert.
Abgleich: `editor_ed5_einbauten_abgleich_verifier`. Tuerfelder bleiben frei und
geschuetzt (keine Objekte, nicht unbegehbar, keine Hoehenaenderung); ob ein Laden
von aussen erreichbar ist, rechnet `gebaeude_innenraum.gd::reachable_inner` mit
den Kachelwerten der Karte und den Waenden aller Laeden (`closed_shops`, Meldung
im Editor). Die Schwelle von 24 freien Aussenfeldern ist eine Annahme des
Editors, keine Einsatzregel (der Wandmodus prueft keinen Zugang); Hoehenstufen
vor der Tuer erkennt sie nicht. Bedienung: `editor_ed5_laeden_bedienung_verifier`.

Im Einsatz (ED5 Option 3, 05.12.2026): Die fuenf Polisa-Laeden haben je einen
Innenraum-Datensatz in `data/visual/gebaeude_innenraum.json`. Beim Laden setzt
`gebaeude_innenraum.gd` ueber `outpost_structure_blocking.gd` nur im
`TerrainRegistry` (Karte bleibt unveraendert), im Wandmodus des Datensatzes
(`wall_thickness_local_m`): Jedes Feld, dessen Sechseck ein Wandband (0,5
dick, mit Tuerluecke) oder einen Einbau (Theke, Regale, Vitrinen, Paletten)
ueberlappt, sperrt Weg und Sicht; Innen- und Tuerfelder ohne Weg von draussen
werden ebenfalls gesperrt. Alle anderen Felder behalten ihre Kartenwerte: Der
Wandmodus oeffnet nichts, also bleiben Kisten und andere Objekte im Laden, an
der Wand und vor der Tuer gesperrt, sichtblockierend und mit ihrer Deckung.
Es gibt keinen Zustand `closed`: Rampe, Hoehenstufe oder zugestellter Eingang
aendern nichts daran, dass Wand und Einbauten sperren. Das gilt fuer jede
Drehung und jeden Massstab; unter etwa 0,55 (Oeffnung unter zwei Feldern) ist
die Tuer je nach Drehung zu und der Innenraum dann ganz gesperrt. Fenster sind
keine Sichtluecke, Einbauten sperren auch die Sicht (Regel der Spielkarte
Polisa). Eintraege ohne `wall_thickness_local_m` (Lager & Werkstatt, Home-Pod)
laufen unveraendert ueber den Wandguertel mit `closed`.

## Bedienung
- Palette `Gebaeude`: Habitat oder Freihafenhalle auswaehlen, auf freien Boden klicken.
- Auswahlwerkzeug oder Rechtsklick: eine reservierte Zelle waehlt das ganze Gebaeude.
- `Verschieben`: Ziel auf der Karte anklicken; Escape bricht ohne Mutation ab. Werkzeug-/Vorlagenwechsel, Entfernen sowie Strg+Z/Strg+Y beenden den Modus ebenfalls (auch beim Einfeld-Objekt).
- `-90°`/`+90°` und `-15°`/`+15°`: ausgewaehltes Gebaeude samt Footprint drehen (Drehwerkzeug: Klick 15 Grad, Umschalt 90 Grad, Strg zurueck).
- Massstab-Feld im Eigenschaftsbereich: ausgewaehltes Gebaeude samt Footprint skalieren; je Aenderung ein Undo-Schritt, abgelehnt bleibt der alte Wert stehen.
- `Entfernen`, Delete oder Radierer: ganzes Gebaeude entfernen; Strg+Z stellt es wieder her.
- Save/SaveAs und Reload erhalten stabile IDs, Modelle und Untergrunddaten.

Generische Terrain-, Hoehen-, Objekt-, Netzwerk- oder Inspector-Aenderungen
duerfen reservierte Gebaeudefelder nicht einzeln zerlegen. Auswahlmarkierungen
liegen am Boden mit Tiefentest und uebermalen die sichtbaren Modelle nicht.
Editor und Fallback-Compiler nutzen denselben Plan-/Apply-Pfad. Der Compiler
setzt normale Objekte zuerst, damit spaetere Objektkollisionen erkannt werden.

## Grenzen
Der Editor startet mit der bearbeitbaren64er-Station. Die feste GM01-Buehne
und Basisraeume mit eigener Feinnavigation bleiben geschuetzt. Unbekannte
migrierte Layouts ohne sichere Untergrunddaten werden nicht freigegeben.
Gebaeudeschritte lassen sich ueber die gemeinsame Editor-Historie rueckgaengig machen
und wiederholen (Strg+Z, Strg+Y bzw. Strg+Umschalt+Z); Redo stellt auch die Auswahl
des Gebaeudes wieder her. Kein Innenraum-/Tuerbau, Runtimebau oder automatische
Releasefreigabe.
