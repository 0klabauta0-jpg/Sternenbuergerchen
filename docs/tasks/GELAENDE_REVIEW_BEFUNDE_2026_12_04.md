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

(wird mit Abschluss ergänzt)
