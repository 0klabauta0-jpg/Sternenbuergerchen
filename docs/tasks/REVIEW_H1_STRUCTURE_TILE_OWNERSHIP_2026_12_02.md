# Heimat: Modellfreigaben an Kachelbesitz statt globale Koordinaten binden

## Ziel und Ursache
`StructureModelBlocking` merkt Modellfreigaben bisher in einer statischen globalen Koordinatentabelle. Zwei getrennte Heimatkarten können am selben Gridpunkt unterschiedliche Ursprungssperren haben; die zweite erbt dennoch den Status der ersten. Dies verhindert auch eine saubere getrennte Vorbereitung.

## Besitz und Umfang
Die Herkunft einer durch die Modellregel geöffneten Kachel wird an genau diesem TerrainTileData-Objekt als nicht persistente Laufzeitmetadaten abgelegt; `BaseInteriorNavigation` liest sie vom Kachelobjekt seiner eigenen Registry. Der bestehende Lade- und Graphpfad und sichtbare Geometrie bleiben unverändert. Kein neuer Gameplay-Owner, kein globaler Scan, keine Teamstartfreigabe. Die allgemeine Tile-Mutation und graphübergreifende Immutabilität bleiben unabhängig offen.

## Grundlagen und Akzeptanz
`docs/ARCHITECTURE.md`, `scripts/meta/structure_model_blocking.gd`, `scripts/meta/base_interior_navigation.gd`. Zwei echte Karten mit identischer Gitterposition und unterschiedlicher Ursprungssperre bleiben unabhängig, auch in umgekehrter Ladereihenfolge und nach Neuaufbau. Echte Standard-Heimat lädt gleiche Tilewerte und Graphwege; vorhandene Bett-/Kapazitäts- und Einzelspielerpfade bleiben grün. Keine dauerhaften Metadaten in Map-/Saveformaten.

## Prüfung und Risiken
Rot-/Grünfall, zwei unabhängige Karten, erneutes Anwenden und echte Heimatszene; existierende Base-Navigation-/Bed-Regressionen in Wegwerfprofil. Entscheidend ist, dass Meta an demselben Tileobjekt wie die Registry hängt; explizite spätere Tileklone und Editorpfade müssen separat geprüft werden. Keine Sicherheitsgarantie gegen beliebige direkte Tileänderungen.

## Ergebnis und Grenzen
Gezielter Rotlauf 5/3 auf dem bisherigen globalen Besitzer, danach 6/0 ohne ERROR-/WARNING-Zeilen: getrennte Karten gleicher Koordinate in beiden Ladereihenfolgen, wiederholte Regel und unverändertes Serialisierungsformat (`%TEMP%/sb_h1_tile_owner_red.log`, `%TEMP%/sb_h1_tile_suite_review_h1_structure_tile_ownership_verifier.log`). `base_capacity_layout_test` 169/0, `campaign_bed_actual_geometry_verifier` PASS und `hex_campaign_continue_verifier` 17/0, jeweils Exit 0 ohne ERROR-/WARNING-Zeilen (`%TEMP%/sb_h1_tile_suite_base_capacity_layout_test.log`, `%TEMP%/sb_h1_tile_more_campaign_bed_actual_geometry_verifier.log`, `%TEMP%/sb_h1_tile_more_hex_campaign_continue_verifier.log`).

`base_real_personnel_geometry_verifier` ist kein grüner Beleg: Kandidat wie unveränderte Ausgangsdateien zeigen identisch 323 Habitat-Meshdurchdringungen und 148637 Graphpunkte; alle strukturellen JSON-Daten stimmen, nur reine Zeitwerte differieren. Vollprotokolle `%TEMP%/sb_h1_tile_suite_base_real_personnel_geometry_verifier.log` und `%TEMP%/sb_h1_tile_geo_base_2824badcd4a34124a53ac42be19f2311/baseline.log`. Einzelspieler- und Team-Gesamtspiel sowie mögliche explizite spätere Kachelklone sind damit nicht vollständig abgenommen. Die Herkunftsmetadaten werden beim regulären Laden auf dem registrierten Tile erzeugt und absichtlich nicht in das Mapformat geschrieben; der Aufrufvertrag für spätere Kopien muss sie erneut herstellen. Allgemeine Immutabilität wird nicht behauptet.

## Unabhängiger Integrationsnachlauf
Auf dem aktuellen Freigabestand im isolierten Temp-Profil bestanden die Kachelbesitzprobe 6/0, `base_capacity_layout_test` 169/0, die tatsächliche Bettgeometrie und der echte Hex-Continue 17/0; alle Prozesse Exit 0 ohne ERROR-/WARNING-Zeilen. Die oben beschriebenen bereits auf der Basis bestehenden Meshdurchdringungen und die Semantik späterer expliziter Tileklone bleiben offen; dieser Schnitt aktiviert keinen Teamstart.
