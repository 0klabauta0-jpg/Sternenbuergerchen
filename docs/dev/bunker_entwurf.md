# Bunker in der Steilklippe · Entwurf

Stand 06.12.2026, Branch `task/bunker-entwurf` auf `main` 0257b87d6. **Nur Entwurf, kein Code.** Umsetzung erst nach Abnahme durch Björn.

## Wunsch

Björn wünscht sich Bunker als wiederkehrendes Element auf Einsatzkarten, gekürzt:

> „… irgendwo, wo eine Steilklippe ist, da so eine Tür drin, oben drüber im bisschen mehr als das Bunkerprofil … nicht begehbare Fläche durch Steine und andere Assets. Und wenn man reingeht, wird das halt ausgeblendet … auf jeder Map, oder fast jeder Map so ein Bunkereingang … mit leicht, mittel, schwer, wenn man den annimmt. Ansonsten geht die Tür auch gar nicht auf … dementsprechend dann auch Gegner drin. Und dann anstatt Fliegern beim Bunker irgendwie Luftabwehr.“

Daraus ergeben sich sechs Anforderungen. Jede wird in den Prüfungen der Pakete einzeln abgehakt:

1. Ein Eingang mit Tür sitzt in einer Steilklippe.
2. Über dem Grundriss und einem Rand liegt eine Deckfläche aus Felsen. Dort kann niemand stehen.
3. Betritt eine eigene Figur den Bunker, wird die Deckfläche ausgeblendet, damit man hineinsieht.
4. Fast jede Einsatzkarte bekommt einen Bunker.
5. Die Tür öffnet sich nur, wenn ein Bunkerauftrag der Stufe leicht, mittel oder schwer angenommen ist.
6. Im Bunker sind Gegner. Statt Fliegern verteidigt ihn Flugabwehr.

## 1. Bestand

Die Kennzeichnung trennt *vorhanden* (im Code belegt), *fehlt* und *Folgerung*.

### Boden, Höhen und Klippen

- *vorhanden*: Jedes Hexfeld hat genau eine Standhöhe `height_level` (0–16), dazu `object_height`, `walkable`, `blocks_los` und `edge_type` (`cliff` als Standard, `slope`, `none`). Zu finden in `scripts/terrain/terrain_tile_data.gd:20-47`.
- *vorhanden*: Eine Klippenkante sperrt jeden Höhenwechsel. Ausnahmen sind eine ausdrückliche Hex-Rampe, `regional_grade` bei einer Stufe Unterschied oder ein Hang. Siehe `terrain_tile_data.gd:129-154` und `docs/dev/terrain_height_hill_rules.md`.
- *vorhanden*: Felsmassive bestehen aus „Sperrfeldern“: nicht begehbar, sichtsperrend, Stufe ≥ 1 (`scripts/terrain/massif_layout.gd`). Die Felswände im Bild stammen nur aus der Darstellung (`terrain_map_3d_view.gd:6666ff`, `regional_cliff_fracture.gd`). Weg und Sicht lesen ausschließlich die Felddaten.
- *vorhanden*: Laufzeitsperren schreiben Overrides in die `TerrainRegistry`, die Kartendatei bleibt unverändert. Beispiele sind Gebäude (`scripts/terrain/outpost_structure_blocking.gd:98`) und Türen (siehe unten).
- *vorhanden*: Die Karten liegen fertig als JSON unter `maps/`. Erzeugt werden sie offline mit Werkzeugen in `scripts/tools/` (`place_aschental_cliffs.py`, `place_planet_cliffs.py`, `place_regional_plateau_paths.py` und andere). Bearbeitet werden sie im Karteneditor `scripts/editor/map_editor.gd` (Höhenwerkzeug, `building_layout_authoring.gd`, `wall_gate_authoring.gd`).
- *fehlt*: Mehrere Stockwerke. Es gibt keinen zweiten Boden über einem Feld.
- *Folgerung*: Der Bunker kann nicht **unter** einem begehbaren Plateau liegen. Er wird aus dem Massiv **herausgeschnitten**. Seine Felder liegen auf der Höhe des Vorplatzes. Die Felsdecke darüber ist nur Darstellung (Abschnitt 2).

### Dach ausblenden

- *vorhanden, direkt nutzbar*: `scripts/terrain/gebaeude_dach.gd` schaltet alle 0,15 s den Knoten `roof_node` unsichtbar, solange eine **eigene** Figur in der Grundfläche steht. Feinde lösen das nicht aus. Die Umschaltung ist hart, ohne Blende. Das Team liest die Ansicht aus `_fog_of_war_team_id`.
- *vorhanden*: `data/visual/gebaeude_innenraum.json` und `scripts/terrain/gebaeude_innenraum.gd` legen je Modell fest: Grundriss, Türposition, Türrichtung, Innenboden und Dachknoten. Daraus entstehen Wandfelder (Weg und Sicht gesperrt) sowie Innen- und Türfelder (frei). Genutzt wird das für `lager_werkstatt` und `home_pod` auf GM02, Aschental, Freihafen, Windbruch und Festung.
- *vorhanden, wichtige Bedingung*: Ein Gebäude öffnet nur, wenn Innenraum und Tür **auf derselben Stufe ohne Rampe** liegen wie der Boden vor der Tür (`gebaeude_innenraum.gd:443-447`). Für den Bunker passt das: Vorplatz und Innenraum teilen dieselbe Stufe.
- *vorhanden*: Die Heimatbasis hat nur statische Schnittansichten (`explorable_homebase.gd:1588ff`). Für Stationen, Schiffsinnenräume und Entern gibt es keine Dachlogik.

### Türen

- *vorhanden*: Die Missions-Tür aus der TASK_69x-Reihe (Vertrag `docs/dev/mission_interaction_point_contract.md`). Sie ist ein Interaktionspunkt mit `interaction_type:"door"`, `required_order:"breach"`, `door_cells` (1–4 Felder) und `required_state:"door_open"`. Geschlossen sperrt sie Weg und Sicht (`mission_interaction_door_runtime_collision_los.gd:167-171`). Die Overrides schreibt `mission_combat_loop_driver.gd:309-319` zur Laufzeit in die Registry. Bedient wird sie über den echten Befehl „Aufbrechen“ (HUD-Knopf, Kürzel B). Ein vollständiges Beispiel steht in `station_route_one_screen_multiplayer_drill.json:179-233`.
- *vorhanden*: `locked` heißt, der Bindungsstatus ist `blocked`, weil ein vorausgesetzter Schritt fehlt (`requires_step_id`). Beispiel: In `wreck_crater_salvage.json` setzt die Kiste `clear_looters` voraus.
- *fehlt*: Ein Schloss „bis der Auftrag angenommen ist“. Die Kampagne löst das heute auf andere Weise: Ohne Auftrag lädt sie ein anderes Szenario für denselben Ort, etwa den friedlichen Besuch.
- *Hinweis*: Die Türlaufzeit liegt im CombatLoopDriver unter `scripts/tests/`. Das ist der sichtbare Missionspfad als Legacy-Brücke. Der Bunker nutzt ihn mit und verschiebt ihn nicht.

### Flugabwehr

- *vorhanden*: Die Einheiten `hagel` (Flak) und `donnerkeil` (Raketen) in `data/combat/air_defense_units.json`. Dazu gehören der Regelkern `scripts/combat/air_defense_engagement.gd` und der Landeanflug-Plan `scripts/mission/air_defense_approach_plan.gd`. Dessen Fahrzeuge kommen aus Karten-Props, und sie feuern nur, solange ihre `enemy_group_id` kampffähige Mitglieder hat. Vertrag: `docs/dev/ground_air_defense_engagement_contract.md`.
- *vorhanden*: Das Missionsziel `objective_type:"air_defense_shutdown"` (`mission_scenario_runtime_gates.gd:105-130`).
- *vorhanden*: Die Modelle `Assets/curated/flugabwehr_kit_20261114/fa_hagel.glb` und `fa_donnerkeil.glb`.
- *Platzhalter*: `flak_silence` ist ein leeres Szenario am Relaisgrat und hat keinen Eintrag in `jobs.json`.

### Gegner und Aufträge

- *vorhanden*: `data/singleplayer/open_garrisons.json` ordnet nur einem Ort ein Szenario zu (`fortified_outpost → windbruch_free_camp`). Einen Generator oder Stärkestufen gibt es nicht. Die Gegner stehen fest im Szenario unter `enemy_groups[]`, wahlweise mit `skill_accuracy` und `armor_id`.
- *vorhanden*: Nebenaufträge in `data/singleplayer/side_jobs.json` mit `repeatable`, Abklingzeit und `reward{credits, blueprint_id, items[{item_id, quantity}], recruits, reputation}`. Angenommen wird über das Auftragsbrett (`singleplayer_job_board_presenter.gd:342` → `singleplayer_campaign_state.gd:429`).
- *vorhanden*: Beute bucht `grants_items` an einem Interaktionspunkt beim Abschluss ins Schiff (`singleplayer_runtime_adapter.gd:1671-1692`).
- *vorhanden, nur als Kennung*: `hillside_bunker` steht bereits in `ADDITIVE_JOB_IDS` (`singleplayer_campaign_state.gd:17`). Auftrag, Szenario und Doku fehlen. Der Name passt und wird übernommen.
- *fehlt*: Schwierigkeitsstufen. In `data/` und `scripts/` gibt es weder `difficulty` noch `tier` noch `stufe`.

### Sichtnebel

- *vorhanden*: Die Rechnung steckt in `scripts/core/fog_of_war_system.gd` und `los_system.gd:108-146`. Ein Zwischenfeld blockiert die Sicht, wenn es `blocks_los` hat und `height_level + object_height` mindestens so hoch ist wie Beobachter und Ziel. Klippen, Innenwände und geschlossene Türen wirken also schon heute auf die Sicht. Die Mesh-Geometrie wirkt nicht.
- *nicht anfassen*: Die Darstellung liegt in `terrain_map_3d_view.gd`. Dort arbeitet gerade die Einsatzkarte-Sitzung. Der Bunker braucht in dieser Datei keine Änderung (siehe 2.4).

## 2. Aufbau eines Bunkers

```
        Plateau (Stufe T, begehbar)
   . . . . . . . . . . . . . . . .
   . . R R R R R R R R R . . . . .      R = Deckrand: Plateaufelder, durch Felsen gesperrt
   . . R # # # # # # # R . . . . .      # = Bunkerwand (gesperrt, sichtsperrend), Stufe L
   . . R # i i i i i # R . . . . .      i = Innenfeld, Stufe L, begehbar, sichtfrei
   . . R # i i i i i # R . . . . .
   . . R # # # D # # # R . . . . .      D = Türfeld in der Klippenwand
 ==========  K l i p p e  ==========    Höhensprung T → L (edge_type cliff)
            v v v                       v = Vorplatz, Stufe L, freigehalten
        Talboden (Stufe L)
```

### 2.1 Felder: ein Bunker ist ein Gebäude im Massiv

Ein Bunker wird genauso aufgebaut wie die begehbaren Außenposten, nur in den Fels gesetzt:

- **Innen- und Türfelder** werden in der Kartendatei auf die Stufe L des Vorplatzes gesetzt, also aus dem Massiv herausgeschnitten. Eine Klippenkante trennt sie von den Plateaufeldern ringsum. Damit führt kein Weg vom Plateau hinunter in den Bunker, auch keine Abkürzung.
- **Wandfelder** um den Innenraum sind gesperrt und sichtsperrend, mit hoher `object_height`. Das entspricht dem Wandmodus aus `gebaeude_innenraum.gd`.
- **Deckrand R**: Die Plateaufelder über und neben dem Grundriss, mindestens ein Hexring, sind nicht begehbar. Felsbrocken und Geröll machen das im Bild sichtbar. Damit ist Björns Anforderung erfüllt: Niemand steht auf oder neben einer Decke, die gleich verschwindet. Gesperrt wird über denselben Registry-Override wie bei Gebäuden; die Steine sind die Begründung im Bild.
- **Vorplatz**: Zwei Hexreihen vor der Tür bleiben frei und eben. Das ist die bestehende Regel für Gebäudezugänge.

Der Bunker liegt in einem einzigen Höhenfeld, das „über“ dem Innenraum nichts anderes kennt als den Innenraum. Deshalb kommt die Simulation ohne Stockwerk aus. Die Felsdecke ist reine Darstellung.

### 2.2 Innenraum

- Pilot: ein Hauptraum von etwa 3 × 5 Hexfeldern mit einem kurzen Gang zur Tür. Der Grundriss passt in eine Hexscheibe mit Radius 2 plus Wandring.
- Später: zwei bis drei Räume, verbunden durch Innentüren. Diese verwenden dieselbe Missions-Tür, zum Beispiel eine verschlossene Waffenkammer bei „schwer“.
- Alle Felder liegen auf Stufe L. Ein Innenraum mit Rampe würde die Bedingung aus `gebaeude_innenraum.gd:443` verletzen.

### 2.3 Deckschicht ausblenden

- Das Modell des Bunkers besteht aus zwei Knoten: **„Innen“** (Boden, Wände, Einrichtung) und **„Dach“** (Felsdecke mit Plateaukappe, Brocken und Geröll des Deckrands). Der Knoten „Dach“ wird als `roof_node` eingetragen.
- `gebaeude_dach.gd` übernimmt das Umschalten unverändert: Ist eine eigene Figur in der Grundfläche, wird „Dach“ ausgeblendet. Verlässt die letzte eigene Figur den Bunker, wird es wieder eingeblendet.
- Eine weiche Blende statt der harten Umschaltung ist ein späteres Paket (P5). Die harte Umschaltung reicht für die Spielbarkeit.

### 2.4 Nur für die Kamera, nicht für den Sichtnebel (Empfehlung)

Die Deckschicht wird **nur für die Darstellung** ausgeblendet. Der Sichtnebel bleibt die Wahrheit:

- Was die eigenen Figuren drinnen sehen, entscheidet wie bisher die Sichtlinie über die Felder. Wände und geschlossene Innentüren sperren die Sicht. Ein Gegner im Nebenraum bleibt also im Nebel, obwohl das Dach weg ist.
- Solange die Tür zu ist, sieht man von außen nichts. Die Tür sperrt die Sicht, und das Dach verdeckt die Figuren im Bild.
- Das Dach steuert keinen Spielzustand. Es ist eine Leseschicht nach `ARCHITECTURE.md`. Im Mehrspielerbetrieb blendet jede Ansicht nach ihrem eigenen Team aus.
- Deshalb ist **keine Änderung an `terrain_map_3d_view.gd`** und kein Eingriff in die Nebelarbeit der Einsatzkarte-Sitzung nötig.

*Offene Frage an Björn (F1)*: Soll ein Gegner, der im Bunker steht, über dem Dach erkennbar sein, wenn er in Sicht ist (Umriss oder Marker)? Vorschlag: nein. Der Bunker ist eine Überraschung, und Feindmarker zeigt das HUD ohnehin nur bei Sicht.

## 3. Anbindung an Aufträge

### 3.1 Tür verschlossen bis zur Annahme

Die Kampagne lädt bereits je nach Auftrag ein anderes Szenario. Darauf baut die Tür auf:

| Zustand | Szenario | Tür |
|---|---|---|
| kein Bunkerauftrag angenommen | normales Szenario oder freier Besuch | Türfelder fest gesperrt, ohne Interaktionspunkt. Beim Anklicken erscheint der Hinweis „Verriegelt. Bunkerauftrag am Auftragsbrett.“ |
| Bunkerauftrag angenommen | Bunkerszenario der gewählten Stufe | Interaktionspunkt `door`/`breach` ist aktiv; die Figur bricht die Tür auf |
| Bunker geräumt | wie „kein Auftrag“ (Tür wieder zu) oder offen ohne Gegner, siehe F3 | — |

Die Tür kennt also kein eigenes Kampagnenschloss. Ob sie aufgeht, folgt daraus, welches Szenario geladen ist. Gameplay-Wahrheit bleibt bei Kampagnenzustand und Szenario.

### 3.2 Stufen und Datenform

Mit „Weltraum-Einsätze“ und „Lern-Missionen“ abgestimmt (06.12.2026): Es gibt keinen bestehenden Stufenschlüssel. Alle drei Entwürfe verwenden diese gemeinsame Form:

- `stufe`: `"leicht" | "mittel" | "schwer"` (String-Kennung, Anzeigetext getrennt)
- je Stufe `besatzung` (Anzahl und Verweis auf die Gegnergruppen), `reward` in der **vorhandenen** Form `{credits, items:[{item_id, quantity}], recruits, reputation}` und optional `empfohlen`
- optional als Geschwister: `abwehr` (Boden-Flugabwehr, beim Bunker) und `flieger` (Raum, bei den Weltraum-Einsätzen)
- Normalfall: feste Stufe je Auftrag. Bei **wiederholbaren** Aufträgen wählt der Spieler die Stufe beim Annehmen. Die gewählte Stufe speichert der Auftragszustand in `singleplayer_campaign_state.gd` mit dem Spielstand. Das ist eine Formatänderung; alte Spielstände verfallen ohnehin.

Bunkeraufträge sind wiederholbar, deshalb wählt der Spieler die Stufe beim Annehmen. Vorschlag für den Eintrag in `side_jobs.json`, mit Zahlen als Startwerten für den Playtest:

```json
{
  "id": "hillside_bunker",
  "title": "Bunker in der Klippe",
  "location_id": "windbruch_outpost",
  "repeatable": true,
  "stufe_wahl": "annehmen",
  "stufen": {
    "leicht": {"besatzung": {"gruppen": ["bunker_wache"], "anzahl": 3},
               "abwehr": [],
               "reward": {"credits": 150, "items": [{"item_id": "…", "quantity": 1}]}},
    "mittel": {"besatzung": {"gruppen": ["bunker_wache", "bunker_halle"], "anzahl": 6},
               "abwehr": [{"typ": "hagel", "anzahl": 1}],
               "reward": {"credits": 300, "items": [ … ]}},
    "schwer": {"besatzung": {"gruppen": ["bunker_wache", "bunker_halle", "bunker_kammer"], "anzahl": 10},
               "abwehr": [{"typ": "hagel", "anzahl": 1}, {"typ": "donnerkeil", "anzahl": 1}],
               "reward": {"credits": 600, "items": [ … ], "reputation": { … }}}
  }
}
```

Was die Stufen im Spiel unterscheidet:

| | leicht | mittel | schwer |
|---|---|---|---|
| Besatzung | 3 Wachen, leichte Rüstung, nur im Vorraum | 6, zwei Gruppen, Halle verteidigt | 10, drei Gruppen, bessere `skill_accuracy`/`armor_id`, verschlossene Kammer |
| Flugabwehr | keine | 1 Hagel auf dem Plateau | Hagel und Donnerkeil |
| Landung | frei | Landeplatz außer Reichweite oder Flak zuerst ausschalten | Flak bedroht den Anflug spürbar |
| Beute | Kiste im Vorraum | Kiste und Bauteil | Kammer mit Blaupause oder seltenem Teil |

### 3.3 Flugabwehr statt Flieger

- Bunkeraufträge bringen **keine** feindlichen Flieger. Die Bedrohung aus der Luft ersetzen Hagel und Donnerkeil auf dem Plateau über oder neben dem Bunker. Sie stehen außerhalb des Deckrands auf begehbarem Plateau, damit ein Trupp sie über eine Rampe erreichen kann.
- Angebunden wird über den vorhandenen Weg: Props mit `asset: "hagel"`, `air_defense_approach_plan` und `tactical_authoring.air_asset_risk.enemy_group_id`. Diese Gruppe ist die Flakbesatzung.
- Optionales Ziel `air_defense_shutdown`. Bei „schwer“ kann es eine Pflicht für den Abtransport der Beute werden (`blocks_cargo_until_complete` gibt es schon).

### 3.4 Ablauf im Einsatz

1. Annehmen und Stufe wählen. Das Briefing nennt Besatzung, Flugabwehr und Beute.
2. Anflug: Bei „mittel“ und „schwer“ wertet die Flugabwehr den Landeanflug aus, wie es heute schon geschieht.
3. Vorplatz: Befehl „Aufbrechen“ an der Tür.
4. Hinein: Das Dach blendet aus, der Raumkampf beginnt.
5. Beute: `grants_items` an der Kiste im Bunker.
6. Zurück zum Schiff, Abschluss, `reward`.

## 4. Platzierung auf fast jeder Karte

### 4.1 Wo es geeignete Klippen gibt

Ein Suchlauf über die Kartendateien hat nur gelesen und nichts geändert. Gesucht wurde ein begehbarer Vorplatz auf Stufe L mit zwei freien Feldern davor, direkt dahinter eine Wand, und dahinter eine Hexscheibe mit Radius 2 plus Rand, die vollständig auf Stufe ≥ L+H liegt. Kandidaten im Abstand von etwa 12 Feldern wurden zusammengefasst, die Zählung ist also grob:

| Karte (auswählbar) | Kandidaten bei Wand ≥ 2 Stufen | bei Wand ≥ 4 Stufen | Bemerkung |
|---|---|---|---|
| GM01 (`Ground_Mission01_32x32`) | 2 | 1 | wenig Relief, knapp |
| GM02 (`Ground_Mission02_128x128`) | 319 | 3 | wird gerade auf Rechteck umgebaut, Kandidaten danach neu prüfen |
| Aschental (`satellite_crash_site`) | 228 | 52 | stärkstes Relief, Vorplätze oft auf höheren Stufen |
| Freihafen (`trade_outpost`) | 436 | 237 | sehr gut geeignet |
| Windbruch (`windbruch_outpost`) | 464 | 51 | hat schon das Kulissenmodell `wb_bunker_entrance` |
| Festung (`fortified_outpost`, nicht auswählbar) | 369 | 105 | — |
| Polisa | 0 | 0 | flach, Station: **kein Bunker** |

Ergebnis: Fünf der sechs auswählbaren Bodenkarten haben passende Wände. Auf GM01 wird es eng. Polisa bekommt keinen Bunker. Das deckt „fast jede Karte“.

*Im Pilot gemessen (06.12.2026)*: Eine Stufe ist auf Windbruch `get_regional_height_step()` = 0,75 × Relief 1,5 = 1,125 Welteinheiten, also rund 0,97 m (1,1632 Einheiten je Meter). Das Plateau auf Stufe 4 liegt bei 4,5 Einheiten = 3,87 m. Das reicht für einen 2,04 m hohen Durchgang und die Felsdecke darüber.

### 4.2 Wie Bunker auf die Karten kommen (Empfehlung: offline gesucht, gespeichert, im Editor nachjustiert)

- **Kein Laufzeitgenerator.** Die Karten sind fertige JSONs. Ein Bunker verändert Felder (herausgeschnittener Innenraum, gesperrter Rand) und muss deshalb gespeichert, reproduzierbar und vorher geprüft sein. Zufall beim Laden würde Wegsuche und Vorbereitung der Navigation bei jedem Start ändern.
- **Werkzeug `scripts/tools/place_bunker_sites.py`**: Es arbeitet nach dem Muster von `place_aschental_cliffs.py`, sucht wie oben beschrieben und schlägt je Karte 1–2 Orte vor. Dabei hält es Abstand zu Spawn, Landeplätzen, Missionsmarken und Gebäuden. Es schreibt einen Block `bunker_sites` in die Karte und schneidet die Felder zu. Wiederholte Läufe mit demselben Eingang ergeben dasselbe Ergebnis.
- **Karteneditor**: Ein Bunkerwerkzeug zeigt die Vorschläge, verschiebt oder dreht den Ort und prüft dabei die Regeln: Wandhöhe, freier Vorplatz, geschlossener Deckrand. Das ist ein Paket nach dem Pilot.
- Vorschlag für die Daten in der Karte:

```json
"bunker_sites": [{
  "id": "bunker_01",
  "layout": "bunker_klein_v1",
  "door_cells": [[q, r]],
  "facing": [dq, dr],
  "apron_level": 0,
  "footprint_cells": [[q, r], …],
  "wall_cells": [[q, r], …],
  "deck_rim_cells": [[q, r], …],
  "plateau_props": ["flak_platz_a"]
}]
```

## 5. Assets

| Teil | vorhanden | fehlt / Vorschlag |
|---|---|---|
| Eingang außen | `windbruch_kit_20261114/wb_bunker_entrance.glb` (2,9 × 2,6 × 2,0 m, Kulisse, nicht begehbar, Tür nicht getrennt) | **neu**: Panzertür in Betonrahmen für den Felseinbau, Türblatt als eigener Knoten (zu/offen), lichte Höhe 2,10 m nach dem Maßstab im STILGUIDE (Faktor 4,00, Schwellenmitte und Außenrichtung markiert) |
| Felsdecke und Deckrand | `felsen_20261129/` (Brocken klein/mittel/groß, Brockenfeld, Felsmassiv, Tafelberg) | Wiederverwenden (im Pilot für Felsdecke und Deckrand verwendet). Die untracked Farb-, ORM- und Normal-Texturen entstehen beim Import aus den eingecheckten GLB; sie fehlen nur, wenn ein Export ohne Import gebaut wird (vgl. Absturz „Anflug starten“ vom 06.12.). |
| Innenraum | Kenney `modular_space` (corridor-wide, room-wide, gate-door), `factory/door*`, `space_station/wall*`, `polisa_raeume_20261201/gang_begehbar` | Pilot: Kenney-Teile als Platzhalter. Danach **neu über Tripo**: ein kleiner Bunkerbausatz aus Gangstück, Raumwand mit Stütze, Innentür, Kisten und Lampe, in Graphit, Petrol und Signalocker nach STILGUIDE, Fels nur an der Außenhaut |
| Flugabwehr | `flugabwehr_kit_20261114/fa_hagel.glb`, `fa_donnerkeil.glb` | vorhanden; eventuell ein Sandsackring als Stellungsrand |
| Türlaufzeit (zu, halb, offen) | Kenney-Türgruppe aus dem Interaktionsvertrag | für den Pilot ausreichend |

Für Tripo gilt der Ablauf aus `STILGUIDE.md`: pro Objekt eine saubere Einzelansicht, gleicher Stiltext für die ganze Familie, Ergebnis-IDs festhalten und eine Revision nach `graphics_reference_revision_contract.md`. Vor dem Tripo-Auftrag eine eigene 2D-Zielvorlage für Tür und Rahmen erstellen und Björn vorlegen.

## 6. Aufwand in spielbaren Paketen

Jedes Paket endet spielbar und hat eigene Prüfer. Zahlen sind grobe Schätzungen in Sitzungen.

| Paket | Inhalt | Ergebnis im Spiel | Aufwand |
|---|---|---|---|
| **P1 Pilot-Gelände** | Ein Bunker auf **Windbruch** an einem Kandidaten mit Wand ≥ 4 Stufen, das Kulissenmodell wird ersetzt. Felder herausschneiden, Wand und Deckrand sperren, Dachknoten über `gebaeude_innenraum.json` mit `gebaeude_dach.gd`. Tür fest zu. Platzhalter aus Kenney und Felsen. | Man sieht den Bunker. Rand und Decke sind nicht begehbar. Ein Prüfer öffnet die Tür und stellt eine Figur hinein: Das Dach verschwindet. | 1–2 |
| **P2 Pilot-Auftrag** | `hillside_bunker` in `side_jobs.json` mit drei Stufen, Stufenwahl beim Annehmen und Speicherung im Kampagnenzustand. Bunkerszenario mit Tür (`breach`), Gegnergruppen je Stufe, Hagel/Donnerkeil über `air_defense_approach_plan`, Beutekiste. | Ganzer Ablauf von Annahme bis Belohnung auf Windbruch, in drei Stufen spielbar | 2–3 |
| **P3 Bunker-Assets** | 2D-Ziel, Tripo-Tür mit Rahmen und Innenbausatz, Einbau, Bildbeleg im Spielwinkel | Bunker im Stil der Pumpstation | 1–2 |
| **P4 Verallgemeinerung** | `place_bunker_sites.py` für die Kampagnen-Bodenkarten Freihafen, Aschental und GM02 (ohne Polisa und GM01). Bunkerszenario als Überlagerung: Stufeninhalt wird in das Ortsszenario eingemischt, damit es nicht 5 × 3 Szenariodateien gibt. Je Ort ein Bunkerauftrag. | Fast jede Karte hat einen Bunker | 2–3 |
| **P5 Feinschliff** | Editorwerkzeug, weiche Dachblende, mehrere Räume und Innentüren, Grundrissvarianten | — | nach Bedarf |

Für P1 und P2 empfehle ich Windbruch als Pilotkarte. Gründe:

- Sie ist auswählbar.
- Sie hat schon einen Bunkereingang als Kulisse.
- Es gibt 51 Kandidaten mit hoher Wand, viele mit Vorplatz auf Stufe 0.
- Sie wird gerade von keiner anderen Sitzung umgebaut. GM02 bekommt derzeit eine Rechteckform, Aschental ist Stilreferenz.

## 7. Risiken und offene Punkte

- **Nebelarbeit**: Die Einsatzkarte-Sitzung ändert `terrain_map_3d_view.gd`. Der Bunker vermeidet diese Datei (2.4). Falls sich in P1 doch eine Darstellungsänderung zeigt, wird sie mit dieser Sitzung abgestimmt.
- **Höhe in Metern** unbekannt (4.1). Im Pilot messen, bevor das Suchwerkzeug die Mindesthöhe festlegt.
- **Felstexturen:** entstehen beim Import aus den GLB; nur für Exporte ohne vorherigen Import relevant (Abschnitt 5).
- **Navigationsvorbereitung**: Herausgeschnittene Felder ändern die Terrainrevision. Die Karte muss danach neu vorbereitet werden (native Navigation), und Verifier wie `gm01_yard_plateaus_verifier` bzw. die Windbruch-Prüfer laufen mit.
- **Türlaufzeit unter `scripts/tests/`**: Sie ist der produktive Missionspfad als Legacy-Brücke. Ein Umzug ist nicht Teil dieses Vorhabens.
- **Alte Spielstände**: Die Stufe im Auftragszustand ist eine Formatänderung. Alte Stände verfallen, wie bisher entschieden.

## Entscheidungen Björn (06.12.2026)

- **F1 angenommen:** Die Deckschicht wird nur für die Kamera ausgeblendet. Wo man hineinsieht, muss der Nebel weg sein. Das regelt die Sichtlinie: Sobald eine eigene Figur drin ist, werden die Felder in ihrer Sichtlinie frei. Räume hinter Wänden oder geschlossenen Innentüren bleiben im Nebel. Am Nebel selbst ändert sich nichts.
- **F2 angenommen:** Die Stufe wird beim Annehmen gewählt. Je Ort gibt es einen wiederholbaren Bunkerauftrag.
- **F3 angenommen:** Nach dem Räumen kehrt der Auftrag nach einer Abklingzeit zurück, mit neuer Besatzung. Bis dahin ist die Tür wieder zu.
- **F5 angenommen:** Bunker gibt es nur auf Bodenkarten. Polisa und andere Raumstationen bekommen keinen. Es muss nicht jede Karte einen haben; GM01 (die kleine Frontier-Standardkarte für Rasterkampf und FOB-Transfer, kein Kampagnenort) wird übersprungen. Ziel sind die Kampagnen-Bodenkarten Windbruch, Freihafen, Aschental und GM02.
- **F4 angenommen:** Pilotkarte Windbruch („Ja, Windbruch“).
- **Nachtrag P1 (06.12.2026):** Bunkereingang und Solarfeld kommen schon im Pilot von Tripo (Björn: „Lass das Bunkereingangsmodell bitte von Tripo machen … die Solarzellen auch … alle ersetzen“; Tür separat). Ablage `Assets/curated/bunker_solar_tripo_20261206/`. Die 2D-Zielvorlage für Tür und Rahmen entfällt dafür; Innenbausatz bleibt P3.
