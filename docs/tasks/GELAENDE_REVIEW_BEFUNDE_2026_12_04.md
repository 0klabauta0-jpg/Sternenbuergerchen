# Gelände-Befunde GE1 bis GE8 aus der Code-Review vom 04.12.2026

## Ziel / Problem

Die [Code-Review vom 04.12.2026](../reports/CODEREVIEW_2026_12_04.html) meldet im Bereich Gelände und Landschaft acht Befunde (GE1 bis GE8). Die Review lief gegen einen älteren Stand (02.12.); nur GE7 ist dort bestätigt, die übrigen sind „plausibel“. Dieser Task prüft jeden Befund am aktuellen Code, stellt den Ablauf mit einem Verifier nach und behebt bestätigte Ursachen klein an der zuständigen Stelle.

## Sinnhaftigkeit / Ursache

Alle acht Befunde betreffen Darstellung und Ladeverhalten der 3D-Geländeansicht (`terrain_map_3d_view.gd`), ihre Regeln (`e2_object_rules.gd`), die Massiv-Einteilung (`massif_layout.gd`) und das Höhenfeld (`landscape_height_field.gd`). Einige verletzen Projektregeln (keine Baumsuchen und Dateizugriffe im Hotpath, Caches statt Neuaufbau), andere lassen Darstellung und Gameplay-Wahrheit auseinanderlaufen (gesperrtes Feld wirkt frei, Editor-Objekte im Einsatz).

## Einordnung je Befund

| Befund | Datei | Ergebnis am aktuellen Code | Vorgehen |
|---|---|---|---|
| GE1 | `e2_object_rules.gd` | stimmt | Ansicht führt „Editor-Objekte sichtbar“ ausdrücklich; Vorbereitung zählt als Einsatz |
| GE2 | `terrain_map_3d_view.gd` | stimmt (Ladefenster), entschieden 05.12. | Option b: fehlt das Landmarkenmodell, Felder freigeben und Stücke mit Blocker-Fels neu bauen; Ladefenster (Option a) bewusst nicht gewählt |
| GE3 | `massif_layout.gd` | stimmt, entschieden 05.12. | Felder einer offenen bzw. abgebrochenen Flutung zählen als offen (`seen = 2`) |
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
- Keine Regelentscheidung zu GE2 und GE3 durch den Task selbst; beide hat der Nutzer am 05.12.2026 entschieden (siehe „Umsetzung GE2 und GE3“).
- GE2: keine Änderung am Ladefenster (Option a nicht gewählt).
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
- GE2 (Option b): Fehlt ein Landmarkenmodell, trägt jedes verdeckte Sperrfeld in gebauten Stücken nach dem Aufbau der Kulisse Blocker-Fels; mit vorhandenen Modellen wird nichts freigegeben oder neu gebaut. Das Ladefenster bleibt unverändert und wird als `NICHT_GEWAEHLT` ausgewiesen.
- GE3: Ein Tal, das nur über Felder einer abgebrochenen Flutung mit dem offenen Land verbunden ist, ist keine Tasche und hat keine Landefläche; `POCKET_MAX_FIELDS` bleibt.

## Betroffene Dateien

- `scripts/terrain/e2_object_rules.gd`
- `scripts/terrain/terrain_map_3d_view.gd`
- `scripts/terrain/landscape_kulisse.gd`
- `scripts/terrain/landscape_height_field.gd`
- neue Verifier unter `scripts/tests/gelaende_ge*_verifier.gd`

## Lokale Prüfung

Verifier mit umgeleitetem `APPDATA` (Ordner unter `%TEMP%`, `SB_REVIEW2_USER_DIR` gesetzt), damit kein Prüfer echte Einstellungen oder Spielstände liest oder schreibt. Nachbar-Verifier zu Gelände, Massiv, Landschaft und 3D-Ansicht vorher und nachher.

## Risiken / offene Punkte

- GE7: Der Blut-Schalter ist weiter in gebaute und zwischengespeicherte Stücke eingebacken; für sie gilt der alte Wert bis zum nächsten Kartenaufbau. Neu gebaute Stücke lesen nach dem Anwenden der Einstellungen den neuen Wert (Nacharbeit).
- GE2, GE3: entschieden und umgesetzt (05.12.2026); offene Restpunkte im Abschnitt „Umsetzung GE2 und GE3“.

## Ergebnis

Alle acht Befunde stimmen am Stand `origin/main` ca18b0c5b. Verifier je Befund unter `scripts/tests/gelaende_ge*_verifier.gd`, Ausgabe `N passed / M failed` (vorher → nachher):

| Befund | Ursache | Änderung | Verifier vorher → nachher |
|---|---|---|---|
| GE1 | `_is_mission_view` erkannte Einsatz nur am Geschwister `MissionSetup`; die Vorbereitung unter MetaLayerFlow zeichnete Editor-Objekte in den Zwischenspeicher | Ansicht mit ausgeblendeten Editor-Markierungen zählt als Einsatz (`are_authoring_markers_visible`) | `gelaende_ge1_e2_vorbereitung_verifier` 10/4 → 14/0 |
| GE2 | verdeckte Blocker-Felder werden ohne Fels gebaut, Landmarken folgen bildweise oder nie | 05.12.: Option b (fehlendes Modell → Fels) | `gelaende_ge2_landmarke_fenster_verifier` 4/2 → 10/0 (Ladefenster als `NICHT_GEWAEHLT` ausgewiesen) |
| GE3 | abgebrochene Flutung lässt gesehene Felder als Wand zurück | 05.12.: Felder offener Flutungen zählen als offen | `gelaende_ge3_flutung_obergrenze_verifier` 2/2 → 4/0 |
| GE4 | Geröll-Sichtbarkeit wird mit dem Ladestück zwischengespeichert | wiederhergestellte Stücke bekommen den Kamerastand der Ansicht | `gelaende_ge4_geroell_cache_verifier` 7/1 → 8/0 (`SB_GELAENDE_LANDSCHAFT=0`) |
| GE5 | `find_children` je Kulissenmodell bei jeder Nebeländerung; Geröll-Umschaltung über die ganze Ansicht | Mesh-Liste je Modell (`kulisse_meshes`), nur geänderte Nebelwerte; Geröll über die Ladestücke | `gelaende_ge5_kulisse_nebel_verifier` 2/3 → 5/0 (10 Änderungen, 30 Modelle: 300 Suchen/600 Schreibvorgänge → 0/0) |
| GE6 | wartender Einrichtungsschritt gehört nach dem Abbruch einer alten Generation und setzt `_is_rendering_map` nicht zurück | Abbruch beendet den Bauzustand | `gelaende_ge6_vorbereitung_abbruch_verifier` 3/2 → 5/0 |
| GE7 | `show_blood()` las je Blutkachel die Einstellungsdatei | Lesekopie je `render_map` | `gelaende_ge7_blut_schalter_verifier` 3/2 → 5/0 (6 Zugriffe → 1) |
| GE8 | Regionen-Cache verdrängt nach Bau-Reihenfolge | Verdrängung nach letzter Nutzung | `gelaende_ge8_regionen_cache_verifier` 4/1 → 5/0 (1 Neubau → 0) |

### Entscheidungsgrundlage (Stand 04.12., entschieden am 05.12., siehe unten)

- **GE3:** Auf dem aktuellen `satellite_crash_site` wirkt der Befund bereits: Mit der Korrektur „gesehene Felder einer offenen Flutung zählen als offen“ (Felder einer abgebrochenen Flutung auf `seen = 2`, Kontakt mit ihnen macht eine Flutung offen) sinkt die Zahl der Massivfelder von 8718 auf 8467 und der Landemitten von 1149 auf 1100; die vorbestehend roten Prüfungen „kein Massivfeld vom Boden erreichbar (251)“ und „Terrassen sind getrennte Inseln“ werden grün (`satellite_massif_verifier` 7/8 → 9/6). Weil sich Landeflächen einer ausgelieferten Karte ändern, ist die Übernahme eine Regelentscheidung. Empfehlung: diese Korrektur übernehmen (sie ändert die Größenregel `POCKET_MAX_FIELDS` nicht, sondern wendet sie folgerichtig an) und Landepunkte/Missionswege der Satellitenkarte danach prüfen.
- **GE2:** Auf Ground_Mission02 (Landschaft an) zeigen nach dem Direktstart alle 155 verdeckten Sperrfelder weder Fels noch Landmarke, bis die Kulisse nach etwa 115 Bildern (kopflos) steht; fehlt ein Modell, bleiben sie dauerhaft leer. Optionen: (a) Ladeanzeige bis `nodes_built` halten, (b) bei fehlendem Modell die Zellen freigeben und die betroffenen Stücke mit Blocker-Fels neu bauen, (c) Fels zeichnen und erst beim Stellen der Landmarke entfernen (Eingriff in die Sammelzeichnung). Empfehlung: (a) für das Ladefenster und (b) als Rückfall.

### Bildbelege

Nicht kopflos, 1280 × 720, Probe `scripts/tests/gelaende_review_capture_probe.gd`; Bilder liegen außerhalb des Projekts (siehe Bericht).

- **GE2:** Ground_Mission02, Direktstart: im ersten Bild stehen 3 von 102 Landmarken, die verdeckten Sperrfelder zeigen freien Boden; nach dem Aufbau der Kulisse stehen alle. Unterschied deutlich sichtbar.
- **GE4:** Streifenkarte 120 × 80, Stücke aus der Vorbereitung, Kamera 62: vorher 116 von 116 Geröllknoten sichtbar, nachher 0. Im Bild kaum sichtbar (rund 0,1 % abweichende Bildpunkte), weil das Geröll bei dieser Kamera klein ist; Nachweis daher vor allem über die Zählung.
- **GE5:** Kulisse unter Nebel (`known_terrain`), Aussehen unverändert; Nachweis über die Zählung (0 Baumsuchen, Schreibvorgänge nur bei geändertem Nebelwert).
- **GE6:** kein Bild, die Vorbereitungsansicht ist versteckt; nur strukturell geprüft.

## Nacharbeit nach Prüfung

Eine unabhängige Prüfung fand keinen ernsten Befund (GE6 ohne Befund) und fünf kleine Punkte. Jeder wurde zuerst am Code geprüft.

1. **GE2/GE3 erwartet rot, bestätigt.** Beide Verifier endeten wie ein echter Fehler und standen in keinem Manifest. Neu: Statusliste `scripts/tests/gelaende_review_20261204_manifest.json` mit `evidence_status` `expected_red_before_fix` (Muster aus `docs/qa/playtest_20261105/manifest.json`) für GE2 und GE3, `green_after_fix` für die übrigen. Es ist kein `run_checks.py`-Manifest, weil dessen Schema keine Statusfelder je Prüfung zulässt. Beide Verifier geben vor der Ergebniszeile `ERWARTET_ROT: Entscheidung GE2/GE3 offen, siehe …` aus; Exit 1 und Ergebniszeile bleiben rot.
2. **GE7 Lesekopie, bestätigt.** Ein zentraler Weg existiert: `global_escape_menu._apply_runtime_settings` ruft beim Anwenden der Einstellungen über die Gruppe `terrain_map_3d_views` `refresh_landscape_mode` auf. Dort wird die Lesekopie jetzt verworfen (ohne Suche, ohne Neuaufbau). Das nächste neu gebaute Ladestück liest den Schalter genau einmal neu. Schon gebaute und zwischengespeicherte Stücke behalten ihren Stand bis zum nächsten Kartenaufbau.
3. **GE4 Hysterese-Zustand, bestätigt.** Der Wiederherstellungsweg setzte `_cliff_rubble_visible` selbst; nach einer Kameraänderung ohne Transform-Update blieb danach Geröll auf stehenden Stücken sichtbar. Jetzt ruft der Wiederherstellungsweg zuerst `_update_cliff_rubble_visibility()` auf und liest den Zustand nur.
4. **GE1/GE5 Prüfabdeckung, bestätigt.** GE1 prüft zusätzlich die echte Übergabe (Vorbereitung → `set_prepared_terrain_resource_cache` → Einsatzansicht mit `MissionSetup`, Ground_Mission02) und die Heimatbasis. In der Heimatbasis entfallen nur im Editor sichtbare E2-Objekte jetzt gewollt (sie gehören zum Einsatz-Entwurf); im Spiel sichtbare (Kiste, Bodenfund, Händler, Hülsen, Blut) zeichnet sie wie der Editor. Derzeit enthält keine Karte unter `maps/` E2-Objekte, die Wirkung ist also vorsorglich. GE5 prüft zusätzlich den echten Bauweg `landscape_kulisse.build_nodes` mit echten Ringmodellen. Der GE1-Verifier läuft jetzt hinter dem Guard für umgeleitetes `APPDATA`, weil die Ansicht die Einstellungsdatei liest.
5. **GE7 Vorprüfung, bestätigt.** `_e2_skip_visual` endet für Nicht-E2-Objekte vor jedem Regelaufruf (gleiche Normalisierung wie `skip_visual`, Bedeutung unverändert).

Neue Prüffälle vorher → nachher (vorher = Stand vor der jeweiligen Korrektur): GE7 11/2 → 13/0, GE4 9/1 → 10/0, GE1 19/10 → 29/0 (alle Terrain-Skripte auf `origin/main`), GE5 6/3 → 9/0 (`landscape_kulisse.gd` auf `origin/main`).

Endlauf (APPDATA unter `%TEMP%\sb_gelaende_nacharbeit`): GE1 29/0, GE2 4/2 (erwartet rot), GE3 2/2 (erwartet rot), GE4 10/0, GE5 9/0, GE6 5/0, GE7 13/0, GE8 5/0; Nachbarn `massif_rules` 73/0, `landscape_height` 22/0, `review_p8_prefill_exit_wake` 6/0, `review_p2_landscape_cancel` 6/0, `cliff_foot` 55/0.

## Umsetzung GE2 und GE3 (05.12.2026)

Entscheidungen des Nutzers: „GE2 Option B“, „GE3 folge ich deiner Empfehlung“. Zweig `task/gelaende-ge2-ge3-20261205` auf `origin/main` 7909656d7.

### GE2: fehlendes Landmarkenmodell zeigt wieder Blocker-Fels (Option b)

- **Umsetzung** (`terrain_map_3d_view.gd`): Liefert `landscape_kulisse.build_nodes` für eine Landmarke (kein Ringfels) kein Modell, gibt `_kulisse_release_landmark_cells` ihre Felder aus `_kulisse_hidden_cells` frei (vorher eigene Kopie, der Plan kann aus der Vorbereitung geteilt sein). Schon gebaute Ladestücke kommen in eine Warteliste; `_process_kulisse_rock_rebuilds` baut je Bild höchstens eines neu (nicht in einem Bild, das schon ein Ladestück gebaut hat) und übernimmt dessen Sichtbarkeit. Noch nicht gebaute Stücke zeichnen den Fels beim Nachladen selbst. Betroffene Stücke kommen in dieser Ansicht nicht mehr aus dem Ressourcen-Zwischenspeicher (`_kulisse_uncached_chunks`), weil der das Stück ohne Fels hält. Das Landschaftsnetz wird dabei aus dem vorhandenen Netz-Cache übernommen, nicht neu gerechnet.
- **Nicht geändert:** das Ladefenster (Option a nicht gewählt). Nach dem Direktstart zeigen die verdeckten Sperrfelder weiter freien Boden, bis die Kulisse steht. Der Verifier misst das und gibt es als `NICHT_GEWAEHLT: Option a (Ladefenster) …` aus; es zählt nicht als Prüfung und nicht als Fehlschlag.
- **Zustandsbesitz:** unverändert reine Darstellung. Gesperrt bleibt das Feld durch Kartendaten (`walkable = false`) und `TerrainRegistry`; die Freigabe betrifft nur, ob die Ansicht Fels oder Landmarke zeichnet. Warteliste, Zähler und Kopie der verdeckten Felder gehören der Ansicht und werden in `_clear_kulisse` verworfen.
- **Verifier** `gelaende_ge2_landmarke_fenster_verifier` (`SB_GELAENDE_LANDSCHAFT=1`): 4/2 → 10/0. Fall A (Modelle vorhanden): alle Landmarken stehen, nichts freigegeben oder neu gebaut; Ladefenster ausgewiesen (155 von 155 Feldern im ersten Bild ohne Fels und Landmarke, Kulisse nach etwa 104 Bildern kopflos). Fall B (alle 102 Modelle fehlen): 155 Felder freigegeben, 20 von 20 betroffenen gebauten Stücken in 19 Bildern neu gebaut, Fels in gebauten Stücken 61 → 100 (+39 für 39 freigegebene Felder darin), Felder in den Kartendaten weiter gesperrt.
- **Manifest** `scripts/tests/gelaende_review_20261204_manifest.json`: GE2 `green_after_fix` mit `decision` und `not_chosen` (Option a, Marker `NICHT_GEWAEHLT`, `counted_as_check: false`).

### GE3: Felder einer abgebrochenen Flutung zählen als offen

- **Umsetzung** (`massif_layout.gd`): `seen` hat drei Werte (0 ungesehen, 1 in einer Flutung gesehen, 2 offenes Land). Alle Felder einer offenen Flutung (Kartenrand erreicht oder an `POCKET_MAX_FIELDS` abgebrochen) bekommen `seen = 2`; eine spätere Flutung, die ein solches Feld berührt, ist offen. `POCKET_MAX_FIELDS` ist unverändert.
- **Zustandsbesitz:** unverändert, die Einteilung ist eine reine Rechnung aus den Kartendaten; sie liest in Landeprüfung (`_validate_campaign_field_lz`, Plateau-Regel), Boarding-Meldungen, Tiefflug um Massive und Höhenfeld ein. Kartendaten sind nicht geändert.
- **Verifier:** `gelaende_ge3_flutung_obergrenze_verifier` 2/2 → 4/0. `satellite_massif_verifier` 7/8 → 9/6 (Massivfelder 8718 → 8467, Landemitten 1149 → 1100, Massive mit Landefläche 5 → 4; grün geworden: „kein Massivfeld vom Boden erreichbar (251)“ und „Terrassen sind getrennte Inseln“; die übrigen sechs sind vorbestehend rot und unverändert).
- **Satellitenkarte vorher/nachher** (Messprobe `scripts/tests/gelaende_ge3_satellit_landestellen_probe.gd`, landbar = `FIELD_LANDING.validate` plus Plateau-Regel des Einsatzes):
  - Weggefallen sind 251 Massivfelder (184 Oberseite, 67 Randfeld) in zwei Flächen des Massivs Nr. 20 im Osten (q 146–173, r 79–100). Alle 251 Felder waren schon vorher zu Fuß vom Landepad erreichbar; sie waren fälschlich als nur aus der Luft erreichbare Plateau-Oberseite eingestuft. Begehbarkeit ändert sich nicht (Kartendaten unverändert).
  - Landemitten: 49 Plateau-Landemitten dort entfallen (q 149–162, r 86–95). Alle 49 bleiben landbar, jetzt als gewöhnlicher Boden statt als Plateau-Landefläche.
  - Landbare Felder 83 080 → 83 193: 0 verloren, 113 neu (Felder dieser Oberseite ohne Landemitte, die vorher an der Plateau-Regel scheiterten).
  - 198 weitere Sperrfelder wechseln von Wandkrone zu Halde (nur Höhe der Darstellung und Massiv-Art; weiter gesperrt).
  - Landepad `satellite_pad_01` (7, 11) und Deck (25, −22), alle Marker (`spawn_alpha`, `ship_return` (7, 11); `objective_point`, `satellite_data` (−86, 6); `spawn_bravo` (−62, −18); `trade_service` (38, −8); `aschental_pumpstation` (−18, 6)) und alle sechs Patrouillenpunkte von `wreck_looter_route`: Art, Plateau, Landemitte, begehbar, erreichbar und landbar vorher = nachher. Die Auftragsziele der vier Satellitenaufträge (`satellite_recovery`, `satellite_crash_visit`, `wreck_crater_salvage`, `benit_delivery`) sind ausschließlich diese Marker. Keine Kartenänderung nötig.
  - Vorbestehend und unverändert: Patrouillenpunkt 2 (−73, −7) ist vom Pad nicht zu Fuß erreichbar; `ship_return`/`spawn_alpha` (7, 11) scheitern als einzelnes Feld an `FIELD_LANDING.validate`, das Deck-Mittelfeld (25, −22) ist landbar; ob der Einsatz diesen Punkt über `authored_deck_center` auf das Deck lenkt, prüft die Probe nicht. Beides vorher = nachher.

### Nachbarprüfer (vorher = `origin/main`, nachher = Zweig; je Lauf eigenes `APPDATA` unter `%TEMP%\sb_ge23_*`)

| Prüfer | vorher | nachher |
|---|---|---|
| `gelaende_ge1_e2_vorbereitung_verifier` | 29/0 (Stand 04.12.) | 29/0 |
| `gelaende_ge4_geroell_cache_verifier` (`SB_GELAENDE_LANDSCHAFT=0`) | 10/0 (Stand 04.12.) | 10/0 |
| `gelaende_ge5_kulisse_nebel_verifier` | 9/0 (Stand 04.12.) | 9/0 |
| `gelaende_ge6_vorbereitung_abbruch_verifier` | 5/0 (Stand 04.12.) | 5/0 |
| `gelaende_ge7_blut_schalter_verifier` | 13/0 (Stand 04.12.) | 13/0 |
| `gelaende_ge8_regionen_cache_verifier` | 5/0 (Stand 04.12.) | 5/0 |
| `massif_rules_verifier` | 73/0 | 73/0 |
| `landscape_height_verifier` | 22/0 | 22/0 |
| `cliff_foot_verifier` | 55/0 | 55/0 |
| `landscape_kulisse_verifier` | 47/1 | 47/1 (vorbestehend: „Kartenrand ohne Wand“ p95 0,425) |
| `campaign_active_mission_continue_verifier` (`POLISA_TEST_PROFILE=1`) | 30/1 | 30/1 (vorbestehend: „satellite_recovery actual map click places selected safe LZ“) |

### Nacharbeit nach unabhängiger Prüfung (05.12.2026)

Der Prüfer hat den Zweig abgenommen und alle Zahlen bestätigt. Er hat zwei Lücken gemeldet, beide geschlossen. Das Verhalten ist unverändert; neu sind nur zwei Messzähler in der Ansicht (`rock_rebuild_usec_total`, `rock_rebuild_usec_max` im Kulissen-Snapshot).

**Kosten des Neubaus.** Sie entstehen nur, wenn ein Landmarkenmodell fehlt. Mit vorhandenen Modellen wird nichts freigegeben und nichts neu gebaut (Fall A).

- Messweg: Der Verifier läuft kopflos auf Ground_Mission02 mit 102 fehlenden Modellen, 20 betroffenen gebauten Stücken und einem Neubau je Bild. Die Dauer je Neubau misst die Ansicht selbst. Die Bildzeiten werden ab dem Start gemessen, bis die Kulisse steht und keine Neubauten mehr warten; zum Vergleich folgen zehn Bilder ohne Neubau. `frame_kulisse_max` stammt aus dem Ladeprofil. Der Verifier gibt die Werte als `MESSUNG` aus, ohne Zeitschranke.
- Ergebnis (zwei Läufe, Werte des zweiten; der erste lag in derselben Größenordnung):

| Fall | Neubau je Stück Mittel / Max | Bilder mit Neubau Median / Max | Bilder ohne Neubau Median / Max | `frame_kulisse_max` |
|---|---|---|---|---|
| B: Direktstart ohne Zwischenspeicher | 4,0 / 8,9 ms | 6,9 / 28,5 ms | 6,9 / 7,6 ms | 24,7 ms |
| D: mit vorbereitetem Zwischenspeicher | 4,0 / 6,9 ms | 6,9 / 27,1 ms | 6,9 / 6,9 ms | 25,5 ms |

- Das Bildmaximum fällt in das erste Bild der Kulisse. Dort laufen alle 102 Modellversuche zusammen mit dem ersten Neubau. Ein Neubau allein kostet höchstens 8,9 ms, weil das Landschaftsnetz aus dem Netz-Cache kommt.
- Der Prüfer hat auf seinem Messweg höhere Werte gesehen: Bilder mit Neubau Median 4,9 ms, Maximum 44,8 ms; `frame_kulisse_max` 49,2 ms; ein frisch gebautes Stück samt Landschaftsnetz etwa 19,6 ms. Er hat ein Stück mit `resources_only` direkt gebaut, also mit neu gerechnetem Netz.

**Prüfabdeckung** `gelaende_ge2_landmarke_fenster_verifier` (`SB_GELAENDE_LANDSCHAFT=1`): 10/0 → 24/0, in zwei Läufen.

- E, Kartenneuaufbau mitten in der Warteliste: `render_map` bei 19 wartenden Neubauten. Danach gibt es keine doppelten Stücke (30 Knoten unter `_map_root` = 30 Einträge im Verzeichnis), und die Felszahl ist gleich (100 = 100).
- D, vorbereiteter Zwischenspeicher (`configure_terrain_resource_prefill` → `set_prepared_terrain_resource_cache`):
  - Die Einsatzansicht holt 30 Stücke aus dem Zwischenspeicher. Die 20 betroffenen Stücke baut sie ohne Zwischenspeicher mit Fels neu; danach steht derselbe Fels wie im Direktstart (100).
  - Die Prüfsummen aller 256 Stücke im Zwischenspeicher sind danach unverändert: `capture_chunk` überschreibt nichts.
  - Ein betroffenes Stück, entladen und wieder geladen, kommt mit Fels zurück (6 → 6) und nicht aus dem Zwischenspeicher.
  - Eine zweite Ansicht mit demselben Zwischenspeicher und vorhandenen Modellen gibt nichts frei, zeigt denselben Fels wie der Direktstart mit Modellen (61) und keinen Fels auf Landmarkenfeldern.
  - Die Vorbereitungsansicht selbst gibt nichts frei.
- G, gemischt (nur `brocken_gross_01` fehlt, 5 Landmarken): Nur dessen 5 Felder werden frei, 150 bleiben verdeckt, 97 von 97 übrigen Landmarken stehen. Die 5 Felder liegen in Stücken, die beim Start nicht gebaut sind; einen Neubau prüft dieser Fall deshalb nicht.
- Kein Fall hat einen Fehler gezeigt.

Nachbarn nach der Nacharbeit: `gelaende_ge4_geroell_cache_verifier` 10/0, `gelaende_ge5_kulisse_nebel_verifier` 9/0.

### Offene Punkte

- GE2: nur kopflos geprüft, kein Bildbeleg des neu gebauten Felses. Die Messwerte sind kopflos und hängen vom Rechner ab.
- GE2: Der Ressourcen-Zwischenspeicher behält das Stück ohne Fels. Eine spätere Ansicht derselben Karte findet das fehlende Modell erneut und baut wieder neu (Fall D belegt das).
- GE2, nicht abgedeckt: eine Geländeansicht ohne Ladestücke (`_regional_tiles_by_chunk` leer). Dort gibt es mit Landschaft derzeit keine Kulisse.
- GE2: Das Ladefenster bleibt nach Entscheidung bestehen.
- GE3: Der Tiefflug um Massive (`avoid_massifs`) behandelt die 251 Felder nicht mehr als Massiv. Kein eigener Prüfer für einen Anflugweg über diese Fläche.
- Folgepunkt, vorbestehend und nicht geändert: `satellite_massif_verifier` liest Marker über `x`/`y` im Markereintrag. Die Daten liegen normalisiert unter `position` (`get_marker_position`), daher landen dort alle Marker auf demselben Feld. Die Messprobe nutzt `get_marker_position`.
- `.uid`-Dateien sind im Projekt per `.gitignore` (`*.uid`) ausgeschlossen. Die lokal erzeugte `.uid` der Messprobe wird deshalb nicht eingecheckt, wie bei allen Skripten unter `scripts/tests/`.
