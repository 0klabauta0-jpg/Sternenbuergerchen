# Gelände-Befunde GE1 bis GE8 aus der Code-Review vom 04.12.2026

## Ziel / Problem

Die [Code-Review vom 04.12.2026](../reports/CODEREVIEW_2026_12_04.html) meldet im Bereich Gelände und Landschaft acht Befunde (GE1 bis GE8). Die Review lief gegen einen älteren Stand (02.12.); nur GE7 ist dort bestätigt, die übrigen sind „plausibel“. Dieser Task prüft jeden Befund am aktuellen Code, stellt den Ablauf mit einem Verifier nach und behebt bestätigte Ursachen klein an der zuständigen Stelle.

## Sinnhaftigkeit / Ursache

Alle acht Befunde betreffen Darstellung und Ladeverhalten der 3D-Geländeansicht (`terrain_map_3d_view.gd`), ihre Regeln (`e2_object_rules.gd`), die Massiv-Einteilung (`massif_layout.gd`) und das Höhenfeld (`landscape_height_field.gd`). Einige verletzen Projektregeln (keine Baumsuchen und Dateizugriffe im Hotpath, Caches statt Neuaufbau), andere lassen Darstellung und Gameplay-Wahrheit auseinanderlaufen (gesperrtes Feld wirkt frei, Editor-Objekte im Einsatz).

## Einordnung je Befund

| Befund | Datei | Ergebnis am aktuellen Code | Vorgehen |
|---|---|---|---|
| GE1 | `e2_object_rules.gd` | stimmt | Ansicht führt „Editor-Objekte sichtbar“ ausdrücklich; Vorbereitung zählt als Einsatz |
| GE2 | `terrain_map_3d_view.gd` | stimmt (Ladefenster), Entscheidung nötig | Ablauf belegt, Optionen genannt, nicht geändert |
| GE3 | `massif_layout.gd` | stimmt, Entscheidung nötig | Ablauf mit rotem Verifier belegt, Optionen genannt, nicht geändert |
| GE4 | `terrain_map_3d_view.gd` | stimmt | Geröll eines wiederhergestellten Stücks auf den aktuellen Stand setzen |
| GE5 | `terrain_map_3d_view.gd` | stimmt | Mesh-Liste je Kulissenmodell beim Bau merken, nur geänderten Nebel neu schreiben; Geröll ohne Baumsuche umschalten |
| GE6 | `terrain_map_3d_view.gd` | stimmt | Abbruch setzt den Bauzustand zurück |
| GE7 | `e2_object_rules.gd` | stimmt | Blut-Schalter einmal je `render_map` lesen |
| GE8 | `landscape_height_field.gd` | stimmt | Treffer rückt die Region ans Ende der Verdrängungsreihenfolge |

Die Spalte „Ergebnis“ wird mit dem Abschluss im Abschnitt „Ergebnis“ unten bestätigt.

## Zustandsbesitz

- **GE1, GE7:** E2-Objekte sind Kartendaten (Kachel `object_type_id`) und Szenariodaten; Gegner, Vorkommen und Marker zeichnen im Einsatz ihre eigenen Darstellungen. Die Ansicht entscheidet nur, ob sie eine Kachel zeichnet. Der Blut-Schalter gehört der Einstellungsdatei (`game_settings_contract.gd`); die Ansicht hält nur eine Lesekopie je Aufbau.
- **GE2:** Ein gesperrtes Feld ist durch die Kartendaten (`walkable = false`) und die `TerrainRegistry` gesperrt, unabhängig davon, ob Blocker-Fels oder Landmarke schon gezeichnet sind. Der Befund betrifft nur die Darstellung.
- **GE3:** Die Massiv-Einteilung ist eine reine Rechnung aus den Kartendaten, liest aber in Landeflächen, Höhenfeld und Landeprüfung ein. Eine Änderung verschiebt Gameplay (Landeflächen) und braucht deshalb eine Regelentscheidung.
- **GE4, GE5, GE6:** Geröll, Nebeltönung der Kulisse und Bauzustand gehören der Ansicht; keine Gameplay-Wahrheit betroffen. Der Ressourcen-Zwischenspeicher bleibt geteilte Darstellungsquelle, Sichtbarkeit gehört der jeweiligen Ansicht.
- **GE8:** Der Regionen-Cache ist ein reiner Rechencache des Höhenfelds; Werte ändern sich nicht, nur wann neu gerechnet wird.

## Umfang

- Je Befund Prüfung am aktuellen Code, Verifier (vorher rot, nachher grün), kleine Korrektur, getrennte Commits.
- Zählungen als Nachweis bei GE5, GE7, GE8 (Aufrufe, Dateizugriffe, Neubauten), keine Zeitschranken.

## Nicht-Ziele

- Keine Änderung an Kartendaten unter `maps/`.
- Keine Regelentscheidung zu GE2 und GE3 (Optionen mit Empfehlung im Bericht).
- Kein Umbau von `meta_layer_flow.gd`, `map_editor.gd`, `editor_bestuecken.gd`, `mission_tactical_sandbox_controller.gd` (parallele Arbeit).
- Kein Neuaufbau gebauter Stücke beim Umschalten des Blut-Schalters im Einsatz (eigener Task, falls gewünscht).

## Relevante Dokumente

- `AGENTS.md` §5 (Hotpath-Regeln), `docs/CODEX_RULES.md`, `docs/ARCHITECTURE.md`
- `docs/reports/CODEREVIEW_2026_12_04.html` (Datenobjekt `REVIEW.findings`, GE1 bis GE8)
- `docs/tasks/REVIEW_P8_PREFILL_EXIT_WAKE_2026_12_03.md` (Einrichtung der Vorbereitung)

## Akzeptanzkriterien

- GE1: Eine versteckte Vorbereitungsansicht ohne Editor-Merkmal zeichnet keine nur im Editor sichtbaren E2-Objekte; der Editor zeichnet sie weiter.
- GE4: Ein aus dem Zwischenspeicher geholtes Stück zeigt Geröll nach dem aktuellen Kamerastand.
- GE5: Wiederholte Nebeländerungen lösen keine Baumsuche je Kulissenmodell aus; unveränderte Landmarken werden nicht neu geschrieben.
- GE6: Nach `cancel_terrain_resource_prefill` ist `_is_rendering_map` falsch, Nachladen und Kamera reagieren wieder.
- GE7: Je `render_map` höchstens ein Lesezugriff auf die Einstellungsdatei für den Blut-Schalter, unabhängig von der Zahl der Blutkacheln.
- GE8: Eine regelmäßig abgefragte Region wird bei mehr als `REGION_CACHE` neuen Regionen nicht verdrängt.
- GE2, GE3: roter Verifier belegt den Ablauf; Optionen und Empfehlung im Bericht.

## Betroffene Dateien

- `scripts/terrain/e2_object_rules.gd`
- `scripts/terrain/terrain_map_3d_view.gd`
- `scripts/terrain/landscape_kulisse.gd`
- `scripts/terrain/landscape_height_field.gd`
- neue Verifier unter `scripts/tests/gelaende_ge*_verifier.gd`

## Lokale Prüfung

Verifier mit umgeleitetem `APPDATA` (Ordner unter `%TEMP%`, `SB_REVIEW2_USER_DIR` gesetzt), damit kein Prüfer echte Einstellungen oder Spielstände liest oder schreibt. Nachbar-Verifier zu Gelände, Massiv, Landschaft und 3D-Ansicht vorher und nachher.

## Risiken / offene Punkte

- GE7: Der Blut-Schalter ist weiter in gebaute und zwischengespeicherte Stücke eingebacken; ein Umschalten im Einsatz wirkt erst beim nächsten Aufbau.
- GE2, GE3: offen bis zur Entscheidung.

## Ergebnis

Alle acht Befunde stimmen am Stand `origin/main` ca18b0c5b. Verifier je Befund unter `scripts/tests/gelaende_ge*_verifier.gd`, Ausgabe `N passed / M failed` (vorher → nachher):

| Befund | Ursache | Änderung | Verifier vorher → nachher |
|---|---|---|---|
| GE1 | `_is_mission_view` erkannte Einsatz nur am Geschwister `MissionSetup`; die Vorbereitung unter MetaLayerFlow zeichnete Editor-Objekte in den Zwischenspeicher | Ansicht mit ausgeblendeten Editor-Markierungen zählt als Einsatz (`are_authoring_markers_visible`) | `gelaende_ge1_e2_vorbereitung_verifier` 10/4 → 14/0 |
| GE2 | verdeckte Blocker-Felder werden ohne Fels gebaut, Landmarken folgen bildweise oder nie | keine (Entscheidung) | `gelaende_ge2_landmarke_fenster_verifier` 4/2, bleibt rot |
| GE3 | abgebrochene Flutung lässt gesehene Felder als Wand zurück | keine (Entscheidung) | `gelaende_ge3_flutung_obergrenze_verifier` 2/2, bleibt rot |
| GE4 | Geröll-Sichtbarkeit wird mit dem Ladestück zwischengespeichert | wiederhergestellte Stücke bekommen den Kamerastand der Ansicht | `gelaende_ge4_geroell_cache_verifier` 7/1 → 8/0 (`SB_GELAENDE_LANDSCHAFT=0`) |
| GE5 | `find_children` je Kulissenmodell bei jeder Nebeländerung; Geröll-Umschaltung über die ganze Ansicht | Mesh-Liste je Modell (`kulisse_meshes`), nur geänderte Nebelwerte; Geröll über die Ladestücke | `gelaende_ge5_kulisse_nebel_verifier` 2/3 → 5/0 (10 Änderungen, 30 Modelle: 300 Suchen/600 Schreibvorgänge → 0/0) |
| GE6 | wartender Einrichtungsschritt gehört nach dem Abbruch einer alten Generation und setzt `_is_rendering_map` nicht zurück | Abbruch beendet den Bauzustand | `gelaende_ge6_vorbereitung_abbruch_verifier` 3/2 → 5/0 |
| GE7 | `show_blood()` las je Blutkachel die Einstellungsdatei | Lesekopie je `render_map` | `gelaende_ge7_blut_schalter_verifier` 3/2 → 5/0 (6 Zugriffe → 1) |
| GE8 | Regionen-Cache verdrängt nach Bau-Reihenfolge | Verdrängung nach letzter Nutzung | `gelaende_ge8_regionen_cache_verifier` 4/1 → 5/0 (1 Neubau → 0) |

### Offene Entscheidungen

- **GE3:** Auf dem aktuellen `satellite_crash_site` wirkt der Befund bereits: Mit der Korrektur „gesehene Felder einer offenen Flutung zählen als offen“ (Felder einer abgebrochenen Flutung auf `seen = 2`, Kontakt mit ihnen macht eine Flutung offen) sinkt die Zahl der Massivfelder von 8718 auf 8467 und der Landemitten von 1149 auf 1100; die vorbestehend roten Prüfungen „kein Massivfeld vom Boden erreichbar (251)“ und „Terrassen sind getrennte Inseln“ werden grün (`satellite_massif_verifier` 7/8 → 9/6). Weil sich Landeflächen einer ausgelieferten Karte ändern, ist die Übernahme eine Regelentscheidung. Empfehlung: diese Korrektur übernehmen (sie ändert die Größenregel `POCKET_MAX_FIELDS` nicht, sondern wendet sie folgerichtig an) und Landepunkte/Missionswege der Satellitenkarte danach prüfen.
- **GE2:** Auf Ground_Mission02 (Landschaft an) zeigen nach dem Direktstart alle 155 verdeckten Sperrfelder weder Fels noch Landmarke, bis die Kulisse nach etwa 115 Bildern (kopflos) steht; fehlt ein Modell, bleiben sie dauerhaft leer. Optionen: (a) Ladeanzeige bis `nodes_built` halten, (b) bei fehlendem Modell die Zellen freigeben und die betroffenen Stücke mit Blocker-Fels neu bauen, (c) Fels zeichnen und erst beim Stellen der Landmarke entfernen (Eingriff in die Sammelzeichnung). Empfehlung: (a) für das Ladefenster und (b) als Rückfall.

### Bildbelege

Nicht kopflos, 1280 × 720, Probe `scripts/tests/gelaende_review_capture_probe.gd`; Bilder liegen außerhalb des Projekts (siehe Bericht).

- **GE2:** Ground_Mission02, Direktstart: im ersten Bild stehen 3 von 102 Landmarken, die verdeckten Sperrfelder zeigen freien Boden; nach dem Aufbau der Kulisse stehen alle. Unterschied deutlich sichtbar.
- **GE4:** Streifenkarte 120 × 80, Stücke aus der Vorbereitung, Kamera 62: vorher 116 von 116 Geröllknoten sichtbar, nachher 0. Im Bild kaum sichtbar (rund 0,1 % abweichende Bildpunkte), weil das Geröll bei dieser Kamera klein ist; Nachweis daher vor allem über die Zählung.
- **GE5:** Kulisse unter Nebel (`known_terrain`), Aussehen unverändert; Nachweis über die Zählung (0 Baumsuchen, Schreibvorgänge nur bei geändertem Nebelwert).
- **GE6:** kein Bild, die Vorbereitungsansicht ist versteckt; nur strukturell geprüft.
