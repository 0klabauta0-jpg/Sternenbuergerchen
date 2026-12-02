# Entermesser: Triebwerksstrahl im Einsatz

## Ziel und Ursache
Der Abgasstrahl der Entermesser auf der Einsatzkarte wirkt wie einzelne Blasen. Die Darstellung soll als zusammenhaengender, gerichteter Triebwerksausstoss lesbar sein und zum Frontier-Stil passen.

## Umfang und Grenzen
Nur die sichtbare Flug- und Abgasdarstellung des bestehenden Cutlass auf der Einsatzkarte ueberarbeiten. Spielzustand, Flugregeln, Treibstoff und Schiffsmodelle bleiben beim bestehenden Besitzer. Keine neue Modellgeometrie oder externe Assets.

## Grundlagen
`STILGUIDE.md`, `docs/dev/graphics_reference_revision_contract.md`, `scripts/terrain/terrain_map_3d_view.gd`, `scripts/terrain/mission_flight_visual.gd`.

## Akzeptanz und Pruefung
Die Blasenwirkung ist im Flug durch einen gerichteten, optisch zusammenhaengenden Triebwerksstrahl ersetzt. Verankerung und Richtung folgen beiden Duesen, Landung und reduzierte Bewegung funktionieren weiterhin. Native Vorher-/Nachher-Aufnahmen bei gleicher Kamera und mehrere Animationszeitpunkte sowie bestehende Flugregressionen pruefen; Abweichungen und offene Sichtpruefung dokumentieren.

## Risiken
Additives Leuchten kann Landschaft oder Schiff ueberstrahlen; Strahlrichtung und Sichtbarkeit muessen in Godot am echten Modell geprueft werden. Die Nutzerbewertung bleibt offen.

## Umsetzung und Belege
Referenz: Nutzerhinweis zu blasenartigem Abgas auf der Einsatzkarte; das generierte Zielbild docs/art/warp_20261202/warp_ziel.png dient nur als Farb-/Lichtreferenz, nicht als Modellvorlage. Das vorhandene Cutlass-Modell bleibt unveraendert (SHA-256 21484195AFFA66A1BC503F34B20AE561312057E46E077250E8A772B6881E6DAF).

Die vorherigen breiten grauen Rundteilchen wurden durch kleine, nach hinten gerichtete und additiv leuchtende Partikel ersetzt. Zwei geschichtete, animierte blaue Duesenstrahlen bleiben direkt am Modell und wurden verlaengert; die Partikelrichtung folgt der Schiffsrotation. Die Simulation wird nicht veraendert.

Native feste Modell-/Emitterfixture, 1100x760, gleicher Kamerastand und OpenGL: vorher.png SHA-256 AA47B3D913555F326961EC2C413BD22F92D20216CBD0679C5F90CB051E199DC9; nachher.png SHA-256 678A9F11A2C06A1BE50C2BD73E60FBCF4D93A63D20AE32814A725466D410F53F. Forward+/D3D12-Zusatzbild nachher_d3d12.png SHA-256 ECB667F377BFF1EA45B9EA8C0B1395599AA11824EB883FDCA913FBA4577F9757. Die Bilder zeigen eine stationaere Testanordnung, keinen menschlichen Live-Spieltest; die generierte Warp-Referenz ist keine native Aufnahme.

playtest_20261105_flight_grid_verifier 21/0, mission_ship_flight_h_probe 82/0 sowie enthaltene Gesamtpruefung 84/0, Prozesscode 0; keine Engine- oder Ressourcenfehler, bekannte UID-Warnungen. Partikelemitter bei normalem Flug 2 mit 20 Teilchen, reduzierte Bewegung ohne Emission, Landung ohne Strahl. Separate GPU-/Bildzeitmessung, weitere Kamerawinkel und Nutzerurteil bleiben offen.
