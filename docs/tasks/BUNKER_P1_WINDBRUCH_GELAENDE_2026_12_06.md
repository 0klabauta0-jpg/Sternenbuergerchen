# Bunker P1 · Pilot-Gelände auf Windbruch (06.12.2026)

Entwurf und Abnahme: [bunker_entwurf.md](../dev/bunker_entwurf.md). Björn hat am 06.12.2026 F1–F5 entschieden und Windbruch als Pilotkarte gewählt.

## Ziel

Auf Windbruch steht ein Bunker in einer Steilklippe. Man sieht ihn von außen: Fassade mit Tür in der Felswand, darüber Felsdecke, ringsum ein Rand aus Felsbrocken. Die Tür bleibt in P1 verschlossen. Erst P2 öffnet sie über den Bunkerauftrag. Innenraum, gesperrter Deckrand und das Ausblenden der Decke sind bereits angelegt und geprüft.

## Ursache und Sinn

Die Karte kennt je Feld nur eine Höhe. Deshalb wird der Bunker aus dem Plateau herausgeschnitten: Seine Felder liegen auf der Höhe des Vorplatzes. Die Felsdecke darüber ist ein Dachknoten, den `gebaeude_dach.gd` ausblendet. Den Innenraum öffnet `gebaeude_innenraum.gd` zur Laufzeit, so wie bei Lager und Home-Pod.

## Umfang

- **Karte** `maps/windbruch_outpost.json`. Das Werkzeug `scripts/tools/place_bunker_site.py` arbeitet nachvollziehbar und verweigert eine unerwartete Ausgangslage. Es setzt:
  - Bunkerfelder (innen, Wand, Tür) auf Stufe 0. In der Karte sind sie gesperrt; die Laufzeit öffnet den Innenraum.
  - Den Deckrand: ein Ring Plateaufelder um den Bunker wird gesperrt (Felsbrocken).
  - Den Requisiteneintrag für das Bunkermodell.
- **Bunkermodell** `scenes/terrain/bunker/bunker_klippe_v1.tscn` in Metern (Requisit mit `field_metres`). Es hat vier Knoten:
  - „Innen“: Boden, Wände, Stützen, Kisten (einfache Formen)
  - „Fassade“: Tripo-Portal `bunkerportal_01.glb` mit offenem Durchgang 0,85 × 2,04 m und separatem Türblatt `bunker_tuerblatt_01.glb` (Knoten `Fassade/Tuerblatt`, P2 öffnet es), immer sichtbar
  - „Dach“: die Felsdecke mit Brocken aus dem Felsen-Kit 29.11., ausblendbar
  - „Deckrand“: Brocken aus dem Felsen-Kit, immer sichtbar
- **Tripo-Modelle** (Björn, 06.12.2026: „Bunkereingang von Tripo, Tür separat, Solarzellen neu und überall ersetzen“) unter `Assets/curated/bunker_solar_tripo_20261206/` mit `kit_manifest.json` (Aufträge, Maße, Bunkereingang als `bunkereingang_portal_01` / `bunkereingang_tuerblatt_01`).
- **Solarfeld ersetzt:** `wb_solar_array.glb` → `solarfeld_01.glb` in Windbruch, Handelsposten, Absturzstelle, `data/terrain_3d_asset_mapping.json` (`bodenstation_solaranlage_01`) und `data/visual/editor_e4_modelle.json`. Gleiche Länge 2,6 m, Tiefe 0,81 m: die gesperrten Felder bleiben.
- **Kulisse entfernt:** Das alte Kulissenmodell `wb_bunker_entrance` (rund 9 Felder entfernt, Stufe 2) nimmt das Werkzeug heraus und gibt seine 18 Sperrfelder frei (Dirigent im Auftrag Björns, 06.12.2026: zwei Bunkertüren verwirren).
- **Daten** `data/visual/gebaeude_innenraum.json`: ein Eintrag `bunker_klippe` mit `door_locked: true`.
- **Code** `scripts/terrain/gebaeude_innenraum.gd`: Bei `door_locked` bleiben die Türfelder gesperrt für Weg und Sicht. Der Innenraum wird trotzdem auf Stufe und Zugang geprüft.

## Nicht-Ziele

- Auftrag, Stufen, Gegner, Flugabwehr und Beute (P2)
- Weitere Tripo-Modelle für Innenraum und Deckrand (P3)
- `Ground_Mission02_128x128.json`: trägt noch zwei alte Solarfelder; die Karte wird parallel umgebaut, der Pfadtausch folgt dort
- Andere Karten (P4)
- Keine Änderung an `terrain_map_3d_view.gd`, dort läuft die Nebelarbeit der Einsatzkarte-Sitzung

## Verträge und Dokumente

- `docs/dev/bunker_entwurf.md`
- `data/visual/gebaeude_innenraum.json` (Notiz im Kopf)
- `docs/dev/terrain_height_hill_rules.md`
- `docs/dev/hex_grid_v1_contract.md`
- `STILGUIDE.md`, Maßstab: 1,1632 Einheiten je Meter (`field_asset_scale.gd`), Durchgang mindestens 2,0 m hoch (Figur 1,8 m); eine Höhenstufe auf Windbruch ist 0,75 × Relief 1,5 = 1,125 Einheiten, das Plateau (Stufe 4) liegt bei 4,5 Einheiten = 3,869 m
- `docs/dev/model_scale_contract.md` (GLB-Instanzen mit Skala 1, Szene in Metern)

## Akzeptanz

1. Die Bunkerfelder liegen auf Stufe 0, die Vorplatzstufe. Kein erlaubter Schritt führt vom Plateau in den Bunker.
2. Zur Laufzeit sind die Innenfelder begehbar und lassen Sicht durch. Wandfelder sind gesperrt. Türfelder bleiben gesperrt, solange `door_locked` gilt.
3. Vom Vorplatz führt kein Weg in den Bunker. Ohne `door_locked` (Prüfvariante) führt einer hinein.
4. Die Deckrandfelder auf dem Plateau sind nicht begehbar.
5. Eine eigene Figur im Grundriss blendet „Dach“ aus. Eine feindliche Figur tut das nicht. Verlässt die eigene Figur den Grundriss, wird „Dach“ wieder eingeblendet.
6. Die Bestandsprüfer laufen ohne neue Fehler:
   - `gebaeude_innenraum_verifier`
   - `gebaeude_dach_verifier`
   - `windbruch_outpost_verifier`
   - `windbruch_take_endziel_erreichbar_verifier`
   - `windbruch_checkpoint_map_verifier`; dessen neuer Fingerabdruck wird eingetragen
   - `model_scale_contract_verifier`, Abschnitt Szenen
7. Bildbeleg im Spielwinkel mit 1280 × 720: Bunker von außen, dann mit Figur im Inneren und ausgeblendeter Decke.

## Betroffene Dateien

- `maps/windbruch_outpost.json`
- `scripts/tools/place_bunker_site.py` (neu)
- `scenes/terrain/bunker/bunker_klippe_v1.tscn` (neu)
- `data/visual/gebaeude_innenraum.json`
- `scripts/terrain/gebaeude_innenraum.gd`
- `scripts/tests/bunker_klippe_verifier.gd` (neu)
- `scripts/tests/windbruch_checkpoint_map_verifier.gd` (Fingerabdruck)
- `scripts/tests/gebaeude_innenraum_verifier.gd` (verschlossene Tür)
- `Assets/curated/bunker_solar_tripo_20261206/` (neu: Portal, Türblatt, Solarfeld, Vorschaubilder, Manifest)
- `maps/trade_outpost.json`, `maps/satellite_crash_site.json`, `data/terrain_3d_asset_mapping.json`, `data/visual/editor_e4_modelle.json` (Solarpfad)

## Lokale Prüfung

- Neuer Prüfer `bunker_klippe_verifier`
- Die Bestandsprüfer aus Akzeptanz 6, jeweils mit Stand vorher und nachher
- Bildbeleg über ein Aufnahmeskript ohne `--headless`

## Risiken und offene Punkte

- **Fingerabdruck:** Neue Felder ändern den Prüf-Fingerabdruck von Windbruch. Ein Spielstand, der mitten in einem Windbruch-Einsatz gespeichert wurde, passt danach nicht mehr. Das ist so gewollt, denn alte Spielstände verfallen.
- **Geröll im Bunker:** Der Generator für Geröll am Klippenfuß (`cliff_foot_rubble.gd`) könnte Geröll in den Bunker legen. Das zeigt der Bildbeleg.
- **Fassade:** Die Felswände der Geländedarstellung könnten die Fassade durchdringen. Das zeigt der Bildbeleg.
- **Portal-Nachbearbeitung:** Tripo lieferte nur eine flache Türnische. Der Durchgang ist in Blender boolesch geschnitten, die Laibung ist einfarbig graphit. Das Portal ist leicht ungleichmäßig skaliert (Höhe ×7,0, Breite ×5,67) und oben auf Deckhöhe gekappt; ein Gesims deckt die Schnittkante.
- **Deckhöhe fest:** Portal und Felsdecke sind auf die Windbruch-Deckhöhe (Stufe 4, Relief 1,5) zugeschnitten. Andere Karten (P4) brauchen eine eigene Szenenvariante oder eine Höhe aus der Karte.
