# Aschental mit der wiederhergestellten Referenzlandschaft

Björn hat die Landschaft aus der Godot-Aufnahme `spielwinkel.jpg` ausdrücklich für die aktive Aschental-Karte beauftragt. Originalformen, Bachbett und Licht aus der wiederhergestellten Quelle bilden den Bildmaßstab. Der erste Umbau hat die Pumpstation auf dem vorhandenen Terrain platziert. Die Szene dieser Aufgabe überträgt das wiederhergestellte Relief selbst.

Der Autor leitet Kartenhöhen, begehbare Übergänge und Objektkontakt aus derselben Höhenquelle wie der Renderer ab. Hexkoordinaten, Missionskennungen und Routen zur Pumpstation, zur Bergung und zur Satellitenmission bleiben prüfbar. Die neue Kameraaufstellung reproduziert Fokus, Winkel und Bildmaßstab des Laborbilds. Eine vorhandene Landestelle wird auf gleichmäßig tragfähigen Boden geprüft. Historische Kartenversionen bleiben über die exakten gespeicherten Registry-Fingerprints zugänglich.

Grundlagen sind der [Stilguide](../../STILGUIDE.md), [Hexvertrag](../dev/hex_grid_v1_contract.md), [Geländevertrag](../dev/terrain_truth_visual_audit_contract.md) und die [bisherige Kartenabnahme](KARTEN_ASSET_MASSSTAB_2026_12_03.md). Maßgeblich sind der native Bildvergleich und ein Kampagnenlauf inklusive Landung, Bewegung, Türen, Rohrquerung und Fortsetzen. Die weiteren aktiven Außenkarten übernehmen die gemeinsame Farb- und Lichtabstimmung am eigenen Relief.

## Karten und Spielweg

| Karte | Einstieg und Änderung | Prüfung |
| --- | --- | --- |
| Aschental | Kampagne, Satellitenort. Die Originalformen, ihre Materialschichten, das Bachbett und die portierte Lichtumgebung bilden einen Ausschnitt der bestehenden Karte. Außerhalb der Spielgrenze setzt die Sichtkulisse das Bild fort. | Anflug mit der Cutlass, beidseitiger Weg durch Tür und Gang, Speicherstand in der Werkstatt, Durchgang und Deckung an der Leitung. |
| Kestrel | Sternkarte, Handelsposten oder Müllers Farm. Farbmaterial, Licht und gewölbte Dächer der gemeinsamen Gebäudemodelle auf dem bestehenden Relief. | Native Kartenansicht, Torwege in beiden Richtungen, Landedecks und Zugang zur Farm. |
| Windbruch | Sternkarte, Rebellenlager oder Templanon. Farbmaterial, Licht und dieselben Dachprofile. | Native Kartenansicht, Wracks, Landedecks und Servicezugang. |
| Relaisgrat | Sternkarte, Relaisstation oder Shady Research Lab. Farbmaterial, Licht und dieselben Dachprofile. | Native Kartenansicht, volle Cutlass- und Buccaneer-Kontur auf den Decks und Weg zum Dienstpunkt des versetzten Labors. |
| GM01 | Normales Einzelspieler-Menü und Gefecht. Der eigene Frontier-Aufbau verwendet die Referenzbeleuchtung und Materialabstimmung. | Hauptmenü bis echter Einsatz mit Ablieferung der Figuren und ausgeführtem GO-Befehl, 32 Prüfungen. |
| Heimathafen und Kampagnenstart | Beide Basis-Einstiege verwenden die gemeinsame Außenbeleuchtung. Der getrennte Grundriss für die Innenraumnavigation verwendet weiter seine gespeicherte Freigängigkeit. | Native Ansichten aus der Basisszene, 28 Basisprüfungen und 38 Prüfungen am Kampagnenstart. |
| Polisa und Fernwacht | Orbit und Stationsräume haben ihr eigenes Licht und ihre Raumdarstellung. Polisa benutzt die produktive Stationskonfiguration. | Prüfung der Stationsverwaltung aus dem normalen Kampagnenweg. Die Aschental-Korrektur für die kombinierte Geh-Schießanimation gilt auch in Polisa. |

Das Standarddeck liegt bei **(25, −22)**. Im Satellitenauftrag das Deck über die Schiffskarte als Landezone wählen, zum Vorplatz bei **(−20, 3)** gehen und von dort zur Werkstatt bei **(4, −6)**. Die Homepod-Tür sitzt bei **(−18, 0)**. Die Gangreihe ist **r = −6**. Der Rückweg führt zurück zum Vorplatz. Die exponierte Leitung blockiert das Überqueren und gibt auf den Nebenfeldern leichte Deckung. Die eingegrabene Strecke lässt den normalen Weg frei.

## Quellen und Wiederholung

- [Technische Herkunft der Geometrie und des Lichts](../../art/aschental_reference/provenance.json). Importfertige Geländeteile, Höhenfeld, Material und Kulisse sind versioniert. Die Hausdächer an der Referenzstation entsprechen der späteren Produktionsgeometrie.
- Das Höhenfeld wird mit [dem Kartenautor](../../scripts/tools/place_aschental_reference.py) auf die vorhandenen Hexes projiziert. Der Autor liest die vorherige Aschental-Karte aus `fc18f3ee6`, das versionierte `heightmap.f32` und den bisherigen Registry-Fingerprint `ec11f7ed039c75e4c359a83d64ff156008502f1cb15588cf21071ab4c3959901`. Renderhöhe und Hex-Stufe teilen den Ursprung und den Faktor 1,1632 Welteinheiten/m. Die begehbaren Übergänge bleiben reguläre Kartenrampen.
- [Native Vergleichsaufnahme](../../scripts/tests/aschental_reference_capture.gd) in Godot 4.6.2 Forward+ Vulkan. `--out=` wählt den Zielordner und `--before=` liest die vorherige Aschental-JSON. Der Referenzblick misst orthografisch 126,72 Spieleinheiten bei 45° Azimut und 35,1° Elevation. Für die Tür und die Figuren zeigen die Aufnahmen des [Pumpstationsprüfers](../../scripts/tests/aschental_pumpstation_verifier.gd) dieselbe Station bei 27,94 und 33,52.
- [Kampagnenprüfer](../../scripts/tests/aschental_pumpstation_campaign_verifier.gd) mit isoliertem Profil für Flug, Deck, Absetzen, normalen Bewegungspfad und Fortsetzen. `--wreck` prüft die Bergung und `--free-field` die freie Landung. `SB_ASCHENTAL_CAMPAIGN_CAPTURE` schreibt im grafischen Lauf den Referenzblick nach dem Rückweg.
- Frühere Kartenstände bleiben über die exakten Registry-Fingerprints zugänglich. Der Prüfpfad für Requisiten lädt den früheren Stand aus der gespeicherten Kartenrevision und prüft das vollständige rekonstruierte Register.

Die Laboraufnahme ist Björns Bildfreigabe. Die Aufnahmen der neuen Karten sind der technische Vergleich für die Sichtung. Archivierte und Editor-Testkarten behalten ihre Vergleichsaufgaben und bleiben außerhalb der Spielauswahl.

## Prüfbelege

- Nativer Kampagnenlauf am Standarddeck mit 51 bestandenen Prüfungen einschließlich 1920 × 1080 Aufnahme der laufenden Mission. Die freie Landung bei (−38, 6) besteht 48 Prüfungen. Die Wrackroute besteht 40 Prüfungen ab (136, −50). Der Bergungszugang bei (111, −48) wird im Spiel entdeckt. Der alte Kartensatz ließ sich am vollständigen Registry-Abdruck wiederherstellen.
- 124 Requisiten- und Kartenprüfungen, 125 Standarddeckprüfungen und alle Prüfungen der Nebenorte bestanden. Die beiden Figuren standen bei der Nahaufnahme in leichter bzw. mittlerer Rüstung auf (−20, 2) und (−21, 2). Die lichte Homepod-Türhöhe am importierten Rahmen beträgt 2,100153 m.
- Die Ansaugung sitzt am Relief. An allen 39 als Hindernis registrierten Rohrfeldern liegt das Rohr sichtbar frei. Alle neun Querungsfelder lassen den Weg über das vergrabene Rohr frei.
- Die neue Reliefszene, das Höhenfeld, die Kulisse, die Details und die Lichtumgebung wurden separat aus Git in ein leeres Projekt übernommen, als PCK exportiert und aus dem PCK geladen. Das exportierte Höhenfeld hatte denselben SHA-256 wie das Original. Der reguläre Windows-Export ergänzt den dafür nötigen Dateifilter bei vorhandenen Profilen.
- Auf dem zusammengeführten Polisa-Stand bestehen Klinik 46 und Verwaltung 53 Prüfungen. Die Behandlung stellt die Lebenspunkte der tatsächlich angelaufenen Figur von 80 auf 100 wieder her. Die Verwaltung nimmt den Chip am Terminal (24, −123) entgegen.
- Bei vier produktiven Rüstungen wurden Stehen, Gehen und die Kombination aus Gehen und Schießen geprüft. Letztere übernimmt den Bodenabgleich der tatsächlich verwendeten Beinanimation. Der höchste gemessene Fußversatz der geprüften Varianten liegt bei 1,33 cm. Die übrigen Animationen wurden in dieser Runde nicht vollständig durchgespielt.

Beim letzten Vergleich auf der RTX 4070 Ti SUPER wurden je 60 Neuzeichnungen mit demselben Ausschnitt gemessen. Median und p95 steigen von 4,346 / 5,654 ms auf 6,441 / 15,589 ms. Die sichtbaren Zeichenaufrufe sinken von 477 auf 414, während sichtbare Primitive von 0,80 auf 3,92 Mio. steigen. Im weiten Bild ist an der äußeren Kartengrenze eine schmale Naht zur Sichtkulisse erkennbar.
