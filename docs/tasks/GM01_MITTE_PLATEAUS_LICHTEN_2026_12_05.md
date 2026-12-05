# GM01: Hof in der Mitte, Plateaus an den Rand (2026-12-05)

## Ziel / Problem
Auf dem ganz herausgezoomten GM01-Bild (`docs/tasks/basis_karte_rechteck_2026_12_05/ganz_gm01.png`)
ist die Mitte zwischen den Gebäuden dicht mit Felsformationen zugestellt. Der Nutzer:
„ziemlich voll“, „so ein Plateau-Dingsbums raus. Oder 2, 3.“ Danach erweitert: „Plateaus können
ja auch am Rand sein … In der Mitte muss halt quasi so ein Hof sein … mit vielleicht maximal
einem so einem Plateau. Und dann schön verteilt, homogen.“ Die generierte Umrandung außerhalb
der Karte bleibt unverändert.

## Ursache
Die Geologie von `gm01_frontier_outpost_v1` (`scripts/terrain/frontier_gm01_layout.gd`,
`frontier_art_geology.gd`) baut zehn `MesaCluster_*`, vier Felsnadeln und eine Reihe Randrücken
und Erweiterungsfelsen fast alle in die Mitte. Zusammen schließen sie eine Felswand zwischen
Lagerhalle/Landedeck 02 im Norden und dem Einsatzbereich (Ziel, Spawns, Patrouille) im Süden.
Der einzige Weg lief um den Westrand: Hallenfront (12, −9) → Einsatzziel 85 Schritte,
Landedeck 02 (32, −13) → Ziel 105 Schritte.

## Hof
`YARD_RECT` im Layout: Ebene x −2 … 55, z −9 … 40. Das ist der Raum zwischen Habitat und Halle
(Norden), Landedeck 01 (Westen), Landedeck 02 und Osthalle (Osten, x 55–65, z 21,7–40,3).
Im Hof bleibt nur Tafelberg 9 (`MesaCluster_9`, Sichtblocker des Kantenprüfers).
Der Landetafelberg (`LandingMesa`, Mitte z 41,9) bildet den Südrand des Hofs und bleibt stehen.

## Neue Plätze
26 Gruppen ziehen in Maßstab 1 an die vier Ränder (`RELOCATED_PLATEAUS`, Werte sind die neuen
Bodenpunkte auf der Ebene). Die bisherigen 3×-Tafelberge 5, 6, SW-Rücken und Südbruchrücken
werden dabei Maßstab 1. Blocker-IDs bleiben gleich.

| Seite | Gruppen |
|---|---|
| West (x < −4) | MesaCluster_0, Spire_10, MesaCluster_5, EasternShoulder, MesaCluster_1, SouthwestRidge, SouthernLowShoulder, SoutheastBoundary |
| Süd (z > 46) | NorthernEastButtress, MesaCluster_2, Spire_11, MesaCluster_8, MesaCluster_6, SoutheastRidge, SouthernEastCrown, SouthernLongRidge |
| Ost (x > 56) | EasternBrokenWall, MesaCluster_7, MesaCluster_3, Spire_12, NortheastRidge, SouthernBrokenRidge |
| Nord (z < −6) | EasternEscarpment, MesaCluster_4, EasternInteriorSpur, Spire_13 |

Die Tabelle ordnet nach Bodenpunkt. Der Prüfer zählt nach Hüllmitte, Eckgruppen gehören dort
zu zwei Seiten.

Kein neuer Platz liegt auf einer Straße, Rampe oder einem erhöhten Feld; Abstand zu Landedecks
mindestens 2 Felder, zu Markern mindestens 3 Felder. Ergebnis: Hallenfront → Ziel 23 Schritte,
Landedeck 02 → Ziel 28 Schritte.

Verlauf der Wahl: erst 1/2/7 heraus (öffnete keinen Weg, Solarfeld und Tafelberg 8 sperrten),
dann 2/7/8 heraus (Wege 24/31), dann auf Nutzerwunsch Hof mit Verteilung an den Rand statt Löschen.

## Umfang
- `scripts/terrain/frontier_gm01_layout.gd`: `YARD_RECT`, `RELOCATED_PLATEAUS` und `_relocate`
  verschieben die Gruppen samt Blocker; der Aufbau liefert `relocated_plateaus` (alte und neue Hülle).
  Eine Neugenerierung bringt die alte Mitte nicht zurück.
- `scripts/tools/relocate_gm01_yard_plateaus.gd` (ersetzt `remove_gm01_central_plateaus.gd`):
  schreibt die Karte aus dem Stand von `origin/main` um. Alte Felder werden normaler Boden
  (`ground_flat`, begehbar, Höhe 0, `sand`, kein Objekt); liegt ein verbleibender Kleinblocker
  darüber, wird das Feld wie vom Generator auf Höhe 0 gesperrt. Neue Felder werden mit allen
  überdeckenden Blockern gestempelt (gesperrt, Sicht, Objekthöhe, Deckung je Höchstwert).
  Deckung angrenzender Bodenfelder nach Generatorregel (65 % des Felsnachbarn, höchstens 50).
  Lauf: freed=1043, resolid=11, placed=958, cover_updates=1037.
- `maps/Ground_Mission01_32x32.json`: 9408 Felder, 2963 geändert; `rock_surface_cells` 227 → 69,
  `rock_body_cells` 349 → 45, `gm01_plateau_layout` nur noch `MesaCluster_9`.
- GM01-Kartenhistorie abgeschafft (wie GM02 in `baf424c4b`, alte Spielstände verfallen):
  `scripts/mission/field_scale_checkpoint_map.gd` ohne GM01-Einträge und -Zweige;
  gelöscht `data/reference/field_scale_legacy/Ground_Mission01_32x32_before_field_fixtures.json`,
  `…_before_standard_pads.json`, `Ground_Mission01_before_field_installations.json`,
  `gm01_before_plateau_paths.json`, `gm01_before_revised_field_props.json`.

## Geänderte Erwartungen
- `scripts/tests/field_standard_pads_verifier.gd`: die drei GM01-Historienprüfungen
  (`_verify_gm01_previous_plateaus/_props/_installations`) fallen weg, weil es die Historie nicht
  mehr gibt; die GM01-Karte wird weiter auf die aktuellen Decks geprüft.
- `scripts/tests/field_fixtures_verifier.gd`: Kartenpfad als Literal statt `HISTORY.GM01_MAP`.
- `gm01_central_plateaus_removed_verifier.gd` heißt jetzt `gm01_yard_plateaus_verifier.gd` und
  prüft den Hof-Stand.

## Nicht-Ziele
- Keine Änderung an Umrandung außerhalb der Karte, Markern, Patrouillen, Decks, Rampen, Gebäuden.
- GM02, `mission_tactical_sandbox_controller.gd`, `terrain_map_3d_view.gd` unberührt.

## Contracts / Dokumente
`docs/dev/model_scale_contract.md`, `STILGUIDE.md`, `docs/tasks/GM01_TAFELBERGE_TERRASSEN_2026_12_04.md`.

## Akzeptanz
`scripts/tests/gm01_yard_plateaus_verifier.gd` rot → grün (alte Karte mit neuem Layout 6/7,
neue Karte 13/0):
- 9408 Felder auf 96 × 98, Marker und Patrouille (4 Punkte) unverändert;
- keine Kappen-, Körper- oder 3×-Einträge für verschobene Gruppen, mindestens 8 verschoben, Maßstab 1;
- im Hof höchstens eine Geologiehülle (nachher nur `geology_09`);
- mindestens 2 Gruppen je Seite (nachher West 9, Ost 6, Nord 4, Süd 7);
- Felder unter neuen Hüllen gesperrt auf Höhe 0, keine Straße/Rampe in 1,0 um eine neue Hülle;
- alte Felder frei und ohne Resthöhe;
- Abstand Decks ≥ 2, Marker ≥ 3; Hallenfront → Ziel ≤ 30, Landedeck 02 → Ziel ≤ 36 Schritte.

Vorhandene GM01-Prüfer grün oder nur vorbestehend rot (Ergebnisse im Statusnachtrag).

## Bildbeleg
Gleiche Kamera wie `basis_karte_rechteck_2026_12_05/ganz_gm01.png` (Sonde
`scripts/tests/basis_karte_rechteck_capture_probe.gd`, `SB_BR_WHOLE`, Größe 120, Gier 45°,
Forward+/Vulkan 1920 × 1080, abgelegt in 1280 × 720):

![vorher](gm01_mitte_plateaus_2026_12_05/ganz_gm01_vorher.png)
![nachher](gm01_mitte_plateaus_2026_12_05/ganz_gm01_nachher.png)
![nebeneinander](gm01_mitte_plateaus_2026_12_05/vergleich_ganz.png)

Keine weißen oder pinken Flächen; Umrandung und Gebäude unverändert.

## Risiken / offen
- Freie Sichtlinien über den Hof: Gegner bei Verteidigung und Patrouille sehen früher; gewollt
  (Wege frei). Im Spiel nachprüfen.
- Die Ränder tragen jetzt viele kleine Gruppen; ob das „homogen“ genug wirkt, im Spiel ansehen.
- `scripts/tools/author_gm01_plateaus.gd` führt die alten 3×-Platzierungen noch; das Werkzeug ist
  historisch, der Aufbau verschiebt die Gruppen trotzdem.
