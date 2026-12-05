# Map Editor Asset Workflow Contract

## Zweck
Dieser Contract beschreibt den ersten stabilen Asset-Authoring-Workflow fuer den Map Editor. Ziel ist ein schnellerer, menschlicherer Baufluss, ohne dass die UI Gameplay-Wahrheit besitzt.

## Autoritaet
- `TerrainTileData` besitzt pro Tile `type_id`, `object_type_id`, `object_rotation_degrees` und `object_scale`.
- `TerrainTileCatalog` bleibt Quelle fuer Palette-Typen, Displaynamen, Gruppen, Preview-Texturen und Gameplay-Felder.
- `TerrainMapData` speichert und laedt die Tile-Wahrheit.
- `TerrainMap3DView` und `TerrainMapRenderer` lesen diese Werte nur fuer Darstellung.
- Map-Editor-Controls senden Authoring-Commands und zeigen Status; sie sind nicht die Wahrheit.

## Palette
- Palette-Gruppen bleiben aus dem Katalog abgeleitet.
- Innerhalb einer aktiven Gruppe werden sichtbare Assets nach Displayname sortiert.
- Preview-Icons muessen gross genug sein, damit Space-Station-, Modular-, Factory- und Nature-Assets ohne Raten unterscheidbar sind.
- Wenn ein Palette-Typ einen `texture_path` besitzt, muss die Palette diese echte Preview-Textur anzeigen; generierte Platzhalter sind nur Fallback fuer fehlende Texturen.
- Der aktuell gewaehlte Palette-Typ darf in einem groesseren Preview-Block mit Name, Gruppe und Platzierungs-Scale angezeigt werden.
- Kategorieauswahl darf scrollbar sein; der Asset-Browser darunter bekommt den Hauptplatz.
- Asset-Listen duerfen als mehrspaltiger Icon-Browser dargestellt werden, solange die Palette-Metadaten und Selection-Snapshots stabil bleiben.

## Palette Search, Favorites and Presets
- Palette-Suche ist ein reiner UI-/Authoring-Filter auf Katalog-Displayname, Type-ID und Gruppe.
- Favoriten und Recent-Assets sind Editor-Hilfen. Sie duerfen keine Tile-, Terrain- oder Gameplay-Wahrheit speichern.
- Der Favoritenfilter zeigt Favoriten und zuletzt genutzte Assets, damit haeufige Station-/Factory-/Pipe-/Wall-Teile ohne Kategoriejagd erreichbar bleiben.
- Scale-Presets nutzen denselben Placement-Scale-Pfad wie die Spinbox. Der gespeicherte Tile-Wert bleibt `object_scale`.
- 1.6 bleibt als wichtiger Korrekturwert sichtbar, weil einige Kit-Teile bewusst ueber den Authoring-Scale angepasst werden muessen.
- Der Usability-Snapshot nennt Suchbegriff, Favoriten, Recent, Trefferzahl, Preview-Groessen und Scale-Presets.

## Persistent Palette Authoring Preferences
- Palette-Favoriten, Recent-Assets und Placement-Scale duerfen als lokale Arbeitspräferenz unter `user://map_editor_builder_preferences.json` persistiert werden.
- Diese Datei ist kein Map-Format, kein Terrain-Format und keine Gameplay-Wahrheit. Sie speichert nur Editor-Komfort fuer den lokalen Autor.
- Der Map-Editor laedt die Praeferenz beim Start und speichert sie bei Favoriten-, Recent- oder Placement-Scale-Aenderungen.
- Der Usability-Snapshot nennt Pfad, Schema, Lade-/Speicherstatus und `ui_sets_gameplay_truth = false`.

## Asset Scale Override Presets
- Pro Palette-`type_id` darf ein lokaler `asset_scale_override` gespeichert werden, damit haeufig korrigierte Kit-Teile beim Auswaehlen automatisch ihren Placement-Scale setzen.
- Scale-Overrides leben in derselben `user://`-Authoring-Praeferenz wie Favoriten und Recent-Assets. Sie werden nicht in Map-JSON geschrieben und sind keine Gameplay-Wahrheit.
- Das Setzen eines Overrides speichert nur den Placement-Default fuer zukuenftige Pinselstriche; bereits gesetzte Tiles behalten ihren eigenen `object_scale`.
- Der Usability-Snapshot nennt Override-Liste, Count, Selected-Override und weiter `ui_sets_gameplay_truth = false`.

## Asset Rotation Override Presets
- Placement-Rotation ist ein lokaler Authoring-Default fuer neue Brush-Platzierungen (Knoepfe in 90-Grad-Schritten, gespeicherte Werte auf dem 15-Grad-Raster).
- Pro Palette-`type_id` darf ein lokaler `asset_rotation_override` gespeichert werden, damit haeufig ausgerichtete Door-, Wall-, Factory- oder Station-Teile beim Auswaehlen automatisch ihre Placement-Rotation setzen.
- Rotation-Overrides leben in derselben `user://`-Authoring-Praeferenz wie Favoriten, Recent und Scale-Overrides. Sie werden nicht in Map-JSON geschrieben und sind keine Gameplay-Wahrheit.
- Neue Brush-Platzierungen schreiben den aktuellen Placement-Default nach `object_rotation_degrees`; bereits gesetzte Tiles bleiben unveraendert.
- Der Usability-Snapshot nennt Placement-Rotation, Override-Liste, Count, Selected-Override und weiter `ui_sets_gameplay_truth = false`.
- Auto-Rotation/Snapping fuer Drag-Ketten und geteilte Team-/Projektprofile brauchen separate Vertraege.

## Save As
- Der Map-`Save As`-Dialog ist ein JSON-`FILE_MODE_SAVE_FILE`-Dialog im Projektressourcenbereich.
- Er startet bei `res://maps`, ist nicht per `root_subfolder` auf einen Sonderpfad eingeschraenkt und behaelt den JSON-Filter.
- Pfade ohne `.json` werden beim Speichern normalisiert; projekt-absolute Pfade werden intern wieder als `res://...` referenziert.

## Street and water plates
- Strassen- und Asphaltplatten, die als Boden gebaut werden, sind Terrain-/Surface-Varianten und keine Object-Layer-Props.
- Space-Kit-Strassenplatten schreiben `surface_type = road`, behalten vorhandene Objekt-Layer und werden in der 3D-Ansicht mit derselben Oberkante wie normale Bodenplatten gerendert.
- Wasser-/Flussplatten schreiben `surface_type = water`; spaeter gesetzte Hafen-, Kai-, Gebaeude- oder Objekt-Assets duerfen diese Surface-Wahrheit nicht auf `ground` zuruecksetzen.
- Wasser ist ein Surface-Typ fuer Editor- und Pfadkosten-Wahrheit. Spezielle Schiff-, Schwimm- oder Kai-Walkability-Regeln gehoeren in einen separaten Dock-/Harbor-Task.

## Objekte verschieben
- Ein gesetztes Einfeld-Objekt (Kachel mit `object_type_id`, kein Gebaeude) laesst sich ueber den Knopf `Verschieben` im Eigenschaftsbereich oder das Kontextmenue `Verschieben` auf ein anderes Feld setzen (Editor S4, 01.12.2026): Zielfeld anklicken, Esc bricht ab.
- Drehung, Massstab und Missionseigenschaften (E2, z. B. Kisteninhalt) wandern mit; das Quellfeld erhaelt wieder seine Bodenwerte.
- Im Kachelbereich geaenderte Werte des Objekts (Begehbarkeit, Sichtsperre, Deckung, Objekthoehe – Abweichung vom Katalogwert) wandern ebenfalls mit (04.12.2026, ED7).
- Abgelehnt werden belegte Felder, Gebaeudefelder, Felder ausserhalb der Karte und Felder ohne freien Boden (nicht begehbar, Wand/Fels/Klippe/Hang). Ein Undo-Schritt fuer beide Felder.
- Ein Objekt sitzt weiterhin immer in der Feldmitte; eine freie Position zwischen Feldmitten gibt es nicht.

## Begehbare Laeden einrichten (05.12.2026, ED5)
- Ein begehbarer Baustein (Katalogfeld `begehbar: true`, z. B. Polisa-Laeden) gehoert im Editor nur an **Anker** und **Rand** zum Gebaeude. Anker ist das Feld unter seiner Mitte (`center`). Rand sind die Felder aus `reserved_grids`, die nicht vollstaendig in der um die Randdicke nach innen versetzten Huelle liegen (Huelle = gedrehtes, skaliertes Rechteck der Modellgrenzen; Randdicke 0,5 Feldabstaende, oder Katalogfeld `rand_dicke`). Damit gehoert jedes Feld, durch das die Huellkante laeuft, zum Rand; der Ring ist bei jedem Massstab und jeder Drehung geschlossen und mindestens etwa ein Feld dick (Nacharbeit 05.12.2026; die erste Regel „Huelle deckt das Feld nicht ganz" liess bei manchen Massstaeben fast den ganzen Rand weg). Beides wird abgeleitet und nicht gespeichert.
- Alle uebrigen Felder des Ladens (Innenraum) verhalten sich in Pinsel, Kachelwerten, Auswahl, Verschieben, Drehen, Loeschen/Radierer/Entf und Netzwerkwerkzeugen wie freier Boden. Objekte darin werden gesetzt, gewaehlt, verschoben, gedreht und geloescht wie ueberall.
- **Hoehe im Laden:** Hoehe, Rampe und Kante (Klippe/Hang) lassen sich im ganzen Grundriss eines begehbaren Ladens (Anker, Rand, Innenraum) nicht aendern, auch nicht ueber die Klippenlinie; Meldung „Hoehe im Laden nicht aenderbar … Laden zuerst versetzen." Untergrund, uebrige Kachelwerte, Objekte und Rohre bleiben frei.
- **Objekt vor Laden:** Liegt auf Anker oder Rand ein Objekt (z. B. nach Drehen, Verschieben oder Skalieren des Ladens, oder weil der Laden darauf gesetzt wurde), gehoert das Feld dem Objekt: Klick waehlt das Objekt, es ist verschiebbar, Loeschen, Radierer und Entf entfernen das Objekt. Erst das leere Feld gehoert wieder dem Laden; der naechste Loeschbefehl dort entfernt den Laden. Den Laden waehlt man dann ueber ein anderes Randfeld oder die Liste.
- Setzen, Verschieben, Drehen und Skalieren eines begehbaren Ladens melden in Gebaeudeleiste und Statuszeile „N Objekte liegen jetzt unter Wand oder Anker.", wenn das zutrifft.
- **Editor = Einsatz (ED5 Einbauten, 05.12.2026):** Fuer Laeden mit Wandmodus-Datensatz in `data/visual/gebaeude_innenraum.json` (die fuenf Polisa-Laeden) auf Hexkarten sind „Rand und Anker" oben ersetzt durch die Einsatz-Sperrfelder: Wand mit Tuerluecke, Felder unter Theke/Regalen/Vitrinen/Paletten und Innenfelder ohne Weg zur Tuer gehoeren dem Laden; Tuer und freier Innenraum (auch der Anker) sind freier Boden. Auswahl des Ladens ueber ein Wand- oder Einbaufeld oder die Gebaeudeliste. Die Meldung lautet dann „… unter Wand oder Einbau."; hat der Laden keine freie Tuer (kleiner Massstab), haengt sie „Achtung: Der Laden hat bei diesem Massstab keinen begehbaren Zugang; im Einsatz bleibt er ganz gesperrt." an. Regel und Masse kommen allein aus `gebaeude_innenraum.gd` (siehe [Gebaeudevertrag](editor_building_authoring_contract.md)).
- **Tuer bleibt frei (ED5 Nacharbeit, 05.12.2026):** Tuerfelder eines Ladens sind freier Boden, aber Objekte (Pinsel, Netzwerkteile, Verschieben), unbegehbarer Boden und der Kachelwert „nicht begehbar" werden dort abgelehnt („Tuerfeld eines Ladens bleibt frei …"); Hoehe, Rampe und Klippe sind auch auf Tuerfeldern vor der Wand gesperrt.
- **Zugang:** Nach jeder Gebaeudeaktion, nach dem Laden einer Karte und nach Pinsel, Netzwerkwerkzeug (auch Mauer mit Tor) oder Objekt-Verschieben im Grundriss oder an der Tuer eines Ladens prueft der Editor alle Laeden der Karte und meldet jeden, dessen Innenraum man im Einsatz von aussen nicht erreicht: „Achtung: <Laden> (<Kennung>) ist in dieser Stellung von aussen nicht begehbar (Tuer zu, verstellt oder kein Innenraum); im Einsatz bleibt der Laden zu." Die Schwelle „Weg zu mindestens 24 freien Feldern ausserhalb aller Laeden" ist eine Annahme des Editors, keine Regel des Einsatzes (kleiner geschlossener Hof vor der Tuer = falscher Alarm). Nicht erkannt: Hoehenstufen vor der Tuer, unbegehbares Gebaeude ueber einem Teil der Tuer; Undo/Redo pruefen nicht neu.
- **Feldauswahl:** Flaechen- und Umschalt-Auswahl sind Feldauswahl, auch wenn ihr letztes Feld einem Gebaeude gehoert; Gebaeudefelder darin lehnt der Kachelweg je Feld ab.
- **Gewaehltes Gebaeude:** Eigenschaftsfelder und Gelaendeauswahl aendern keine Kachel (auch nicht den Anker); Meldung „Gebaeude gewaehlt: Kachelwerte gelten nur fuer einzelne Felder. Erst ein Feld waehlen."
- Radierer und Entf auf einem Wand- oder Einbaufeld entfernen den ganzen Laden (ein Undo-Schritt), wie bisher am Rand.
- **Gebaeudeliste** „Gebaeude auf der Karte" im Eigenschaftsbereich: Ein Eintrag waehlt das Gebaeude ausdruecklich ueber seine Kennung, auch wenn es ganz in einem anderen liegt; Drehen, Skalieren, Verschieben und Loeschen treffen dann dieses Gebaeude. Die Kennung ist reine Editor-Auswahl: nicht gespeichert, verfaellt bei jeder anderen Auswahl, wenn das Gebaeude verschwindet (Loeschen, Undo/Redo, Kartenwechsel). Undo/Redo einer Gebaeudeaktion stellt die Auswahl von vorher wieder her, solange das Gebaeude existiert. Eine gescheiterte Auswahl meldet sich sichtbar. Die Liste liest `place_presentation.props` und wird nur neu gebaut, wenn sich die Gebaeude aendern.
- **Entf** entfernt nach Gebaeude und Marker auch das Objekt des gewaehlten Feldes (wie „Objekt loeschen" im Kontextmenue), auch auf freiem Boden.
- Einrichtung wandert beim Verschieben, Drehen oder Entfernen des Ladens nicht mit.
- Nicht begehbare Gebaeude besitzen weiter alle ihre `reserved_grids`.

## Rotation
- Manuelle Rotation laeuft in 15-Grad-Schritten (Editor S3, 01.12.2026): Drehwerkzeug-Klick +15 Grad, Umschalt-Klick 90 Grad, Strg dreht zurueck; Knoepfe -15/+15 und -90/+90 im Eigenschaftsbereich und bei Gebaeuden. Hex-Rampen drehen weiter in 60-Grad-Schritten.
- Placement-Rotation rastet auf das 15-Grad-Raster; alte 90-Grad-Werte bleiben gueltig.
- Rotierbare Assets speichern Rotation pro Tile in `object_rotation_degrees`.
- Rotation ist visuell und authoring-relevant, aber keine zweite Gameplay-Wahrheit.

## Aktuelle Gebaeude
- Habitat und Freihafenhalle verwenden den [Mehrzellen-Vertrag](editor_building_authoring_contract.md).
- Ihre Platzierung, Rotation, Verschiebung und Entfernung veraendern Modell und alle reservierten Tiles atomar; jeweils ein vorhandener Undo-Schritt.
- Kategorie `gebaeude` zeigt diese beiden aktuellen Vorlagen. Modulare Kit-Strukturen bleiben unter `space_station` verfuegbar.
- Der MapData-Prop speichert Rotation/Scale fuer diese Gebaeude; die Tile-Objektwerte markieren nur ihre Hinderniszellen.

## Runtime Builder Workbench
- Der primaere Zielworkflow ist der Sternenbuergerchen-Map-Editor, nicht ein Godot-Editor-Dock.
- `scenes/editor/map_builder_workbench.tscn` dient als F6-Einstieg fuer Sichttests und startet im sichtbaren Spielmodus den Runtime-Map-Editor `scenes/editor/map_editor.tscn`.
- Der Map-Editor darf eine linke Builder-Toolleiste anbieten, solange sie bestehende Authoring-Kommandos ausloest und keine zweite Tile-/Mission-Wahrheit speichert.
- Quick-Tools fuer Terrain, Road und Asset waehlen nur Katalog-`type_id`s aus und aktivieren den vorhandenen Brush.
- Erase, Height, Marker, Patrol und Rotation bleiben Wrapper um bestehende Editor-Funktionen.
- Der Godot-Plugin-/GridMap-Pfad bleibt ein Legacy-/Compiler-Fallback und darf nicht als alleiniger Zielworkflow fuer spielbare Editor-Bedienung gelten.

## Network Drag Tools
- Sichtbare Linienwerkzeuge fuer den aktuellen Station-/Outpost-Builder sind Pipe, Wall und Cliff.
- Road- und Rail-Line bleiben vorbereitete/Legacy-Backend-Pfade fuer Tests oder spaetere Karten, sind aber kein sichtbarer Hauptworkflow fuer den aktuellen Builder.
- Ein Drag-Stroke baut einen orthogonalen Pfad aus Start- und End-Tile und ist ein Undo-Schritt.
- Varianten werden aus lokalen Verbindungen abgeleitet: End, Straight, Corner, Split und Cross, soweit die Asset-Familie diese Teile besitzt.
- Auto-Snapping muss dieselbe Piece-Aufloesung fuer Preview und Apply verwenden: Grid, Connection-Mask, Piece-Key, Type-ID und Rotation werden als read-only Snapshot ausgegeben.
- Der Grundstrassensatz nutzt `spacekit_terrain_road_straight`, `spacekit_terrain_road_corner`, `spacekit_terrain_road_end`, `spacekit_terrain_road_split` und `spacekit_terrain_road_cross`.
- Rails nutzen `spacekit_rail*`, Pipes nutzen `spacekit_pipe*`; beide bleiben Object-Layer-Assets und duerfen vorhandene Ground-/Road-/Water-Surfaces nicht ueberschreiben.
- Factory-, SpaceKit-, StationSet-, Modular-, Wall- und Cliff-Prefixe duerfen den Placement-Scale nutzen, damit zu grosse Kit-Teile lokal korrigierbar bleiben.
- Logistik-Bedeutung wie Energie, Oel, Rohstoffe oder Abwasser wird nur vorbereitet. Die echte Ressourcen-/Pipeline-Simulation gehoert in einen spaeteren Gameplay-Contract.
- Aktive Network-Tools liefern einen kompakten Drag-Preview-Snapshot mit Art, Start, Ziel, Pfadlaenge, Segmenten, lesbarem Label und `ui_sets_gameplay_truth = false`.
- Der Drag-Preview-Snapshot liefert zusaetzlich Handles fuer Start, Zwischenpunkte und Target sowie Segmentnummern mit Orientierung. Diese Daten sind nur Lesbarkeitshilfen und duerfen keine Tile- oder Gameplay-Wahrheit setzen.
- Die FullHD-Art-Direction im `Primary3DView` darf Handle-, Segment- und Auto-Snap-Piece-Daten als `Label3D`-Overlays anzeigen. Diese Labels sind transiente Preview-Visuals, verschwinden bei Apply/Cancel/Toolwechsel und setzen keine Tile-Wahrheit.
- Sichtbare Drag-Preview-Linien fuer Pipe, Wall und Cliff lesen ausschliesslich diesen Snapshot. Apply/Cancel/Toolwechsel muessen die Preview loeschen; echte Tile-Aenderungen passieren erst ueber den bestehenden Network-Apply-Pfad.

## Station Doors
- `M+T` ergänzt das vorhandene Mauer-Ziehwerkzeug: ein Zug setzt die Mauer und
  ein mittiges gerades Zweizellen-Tor. Die Vorschau markiert beide Torzellen.
  Ganze Strecke und angrenzende Anschlüsse werden vor dem Schreiben geprüft;
  unzulässige Belegung oder fehlende Assets erzeugen keine Teilmauer.
- Rahmen/Blatt verwenden vorhandene Stationassets und genau ein bestehendes
  Scenario-Interaktionsbinding mit `door_cells`. MapData besitzt den Marker;
  Runtimezustand bleibt beim Mission-/SimulationRoot-Vertrag. Karte und Szenario
  werden über ihre vorhandenen Speicheraktionen gespeichert.
- Mauer, Marker und Binding teilen einen Undo-Schritt und das vorhandene
  Hex-Redo. Andere Marker/Interaktionen werden dabei nicht zurückgesetzt.
- Space-Station-Tueren werden im Editor als Authoring-States behandelt: Closed, Half und Open.
- Quick-Brushes nutzen `station_wall_door`, `station_set_door_single_closed`, `station_set_door_single_half` und `station_set_door_single`.
- Double-Door-Varianten (`station_set_door_double_closed`, `station_set_door_double_half`, `station_set_door_double`) bleiben im Authoring-Contract sichtbar und ueber die Palette nutzbar.
- Der Editor speichert weiterhin nur Tile-Typ, Rotation und Scale; er erzeugt keine zweite Runtime-Tuer-Wahrheit.
- Spaetere Runtime-Animation darf aus Closed/Half/Open-Assetfamilien ableiten, muss aber einen eigenen Door-/Computer-Interaction-Contract bekommen.

## Mission Interaction Points
- Door-, Computer- und Hold-/Capture-Punkte werden als Marker-Authoring vorbereitet, nicht als Editor-Gameplay.
- `interaction_door`, `interaction_computer` und `interaction_hold_zone` sind platzierbare Editor-Marker fuer spaetere Scenario-Bindings.
- Der zugehoerige Runtime-Contract lebt in `docs/dev/mission_interaction_point_contract.md`.
- Markerposition, Tile-Asset und Scenario-Gate duerfen verbunden werden; Door-State, Computer-Fortschritt und Capture-Erfolg bleiben Runtime-/`SimulationRoot`-Wahrheit.
- Der Editor darf diese Punkte sichtbar labeln und validieren, aber keine Mission als abgeschlossen, geoeffnet oder gehalten markieren.

## E2-Objekte und Marker in der Historie (04.12.2026)
- Ein E2-Objekt (Kiste, Bodenfund, Haendler, Gegnergruppe, Vorkommen, Markerobjekt wie „Landepunkt Spieler") besitzt Anker ausserhalb seiner Kachel: Marker in der Karte, Eintraege im Szenario (`scripts/editor/editor_bestuecken.gd`).
- Ankermarker folgen ihrem Objekt. Der Abgleich nach Rueckgaengig/Wiederholen und vor dem Speichern setzt sie auf die Kachel des Objekts. Das Marker-Werkzeug versetzt oder loescht einen Ankermarker deshalb nicht, sondern meldet das Feld des Objekts; verschoben oder entfernt wird das Objekt.
- Ein Kachel-Undo setzt Ankermarker nur fuer E2-Objekte auf Kacheln derselben Transaktion zurueck. Einmalige Marker (Landepunkt Spieler, Startpunkt Gegner, Einsatzziel …), die mit dem Marker-Werkzeug angelegt oder gezogen wurden, bleiben bei fremden Undo-/Redo-Schritten stehen.
- Marker haben keinen eigenen Undo-Schritt.
- Uebermalen laesst ein E2-Objekt samt Ankern stehen, wenn der Pinseltyp das Objekt nicht ersetzt und das Feld danach noch als Standort taugt (dieselbe Bedingung wie beim Verschieben: begehbar, keine Struktur, Wand, Fels, Klippe, Hang). Sonst entfernt der Pinsel das E2-Objekt samt Ankern und Auftragswerten im selben Undo-Schritt (04.12.2026, ED4 mit Nacharbeit).
- Der Szenario-Bereich „Gegnergruppen" aendert nur, was ausdruecklich geaendert wurde (04.12.2026, ED3 mit Nacharbeit): ein eigenes Taktikprofil, eine Waffe oder Ruestung ausserhalb der Listen erscheint als eigener Eintrag und bleibt; „Keine Vorgabe" steht fuer eine leere Waffe bzw. fehlende Ruestung. Bei eigenem Profil ist der Streifenweg gesperrt und die vorhandene Bindung bleibt. Eine Auswahl ohne Wirkung meldet keine Aenderung. Das Eigenschaftsfeld einer E2-Gruppe zeigt fremde Werte ebenso als eigenen Eintrag und schreibt nur das geaenderte Feld.
- Endgueltig in diesem Bereich: Er hat keinen Undo-Schritt. „Eigenes Profil → Wache/Streife/Halten" laesst sich nicht zuruecknehmen (das fremde Profil ist danach nicht mehr waehlbar). Eine einmal gesetzte Ruestung schaltet den endlichen Gegnerbestand (`vertical_slice.finite_enemy_roster`) dauerhaft ein; „Keine Vorgabe" entfernt sie nicht.

## Auftrag und Kartenwechsel (04.12.2026, ED6)
- Karte laden und Neue Karte fragen wie das Hauptmenue bei ungespeicherter Karte oder ungespeichertem Auftrag.
- Nach dem Laden einer Karte bleibt der Auftrag nur, wenn sein `map_file_path` die geladene Karte ist; ungespeicherte Aenderungen daran werden nach bestaetigter Rueckfrage aus der Auftragsdatei neu gelesen. Sonst und nach „Neu" beginnt ein frischer Standard-Auftrag ohne Pfad und ohne „ungespeichert".
- „Auftrag speichern" lehnt eine Zieldatei ab, die auf der Platte zu einer anderen Karte gehoert (vor dem Ankerabgleich). Ein Auftrag wird so nie still auf eine fremde Karte umgehaengt.

## Scale
- Neue Objekt-/Struktur-Assets koennen mit einem Platzierungs-Scale gepinselt werden.
- Der gespeicherte Tile-Wert ist `object_scale`.
- `object_scale` wird auf einen sicheren Bereich geklemmt. TASK_483 nutzt 0.25 bis 2.5, damit 1.6 als korrigierender Authoring-Wert moeglich ist.
- Der Default ist 1.0. Defaultwerte duerfen beim Speichern ausgelassen werden.
- Eraser setzt `object_scale` wieder auf 1.0, wenn das Objekt oder die Struktur entfernt wird.
- Visuals multiplizieren ihren bestehenden Mapping-Scale mit `object_scale`; Mapping-Skalen bleiben weiterhin im Asset-Mapping.
- Die Kenney-`Modular Space Kit`-Modelle sind in 4er-Modul-Einheiten authoriert. Ihr Mapping-Scale nutzt `0.25`, damit `modular_wall`/`modular_gate` ein Tile breit bleiben, waehrend groessere Raum-/Korridor-Teile bewusst multi-tile sind.

## Naechste Editor-Slices
- Weitere Politur der sichtbaren Drag-Preview fuer Pipe-, Wand- und Cliff-Linien: Handles, Segmentnummern und finale FullHD-Art-Direction.
- Auto-Rotation/Snapping fuer Ketten von Waenden, Tueren und Cliffs.
- Scenario-Binding und Runtime-Snapshot fuer Door-/Computer-/Hold-Interactions.
- Geteilte Asset-Override-Profile pro Team oder Projekt.
