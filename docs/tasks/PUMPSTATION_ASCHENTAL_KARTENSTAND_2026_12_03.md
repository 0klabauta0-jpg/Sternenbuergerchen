# Pumpstation Aschental und Maßstab am Spielhex

Stand 3. Dezember 2026. Abgleich mit der [Übergabe](UEBERGABE_PUMPSTATION_KARTEN_ASSETS_2026_12_03.md), dem [Maßstabsauftrag](HEX_MASSSTAB_3D_WELT_2026_12_02.md), dem [Hexvertrag](../dev/hex_grid_v1_contract.md), dem [Geländevertrag](../dev/terrain_truth_visual_audit_contract.md) und dem [Stilguide](../../STILGUIDE.md).

## Spielweg und Baumaßnahme

Zum [neuen Geländestand und Bildvergleich](ASCHENTAL_REFERENZLANDSCHAFT_2026_12_03.md) gehört das nach der Geländeübernahme neu ausgerichtete Deck.

Im Einzelspieler die Kampagne starten. Den Satellitenauftrag annehmen, mit der Cutlass abheben, zum Glut-Orbit springen und den Satellitenort Aschental anfliegen. Das große Landedeck liegt nordöstlich der Anlage. Über die Schiffskarte die Landezone setzen und auf das Deck klicken. Die Anflugplanung zentriert den Klick auf Hex (25, −22). Nach dem Absetzen den Trupp zunächst zum Vorfeld (−20, 3) führen. Die Tür liegt bei (−18, 0). Ein Bewegen-Auftrag auf das freie Werkstattfeld (4, −6) führt vom Vorfeld über den Homepod und die Gangreihe r = −6. Für den Rückweg das Vorfeld (−20, 3) anwählen. Der Anker „Pumpstation“ ist im Editor auffindbar.

Die Sternkartenliste hat in Aschental einen benannten Ort und 104 explizite Props auf 512 × 256 Feldern. Kestrel und Windbruch haben jeweils zwei Orte und 132 bzw. 141 Props. Relaisgrat hat 58 Props auf 128 × 128 Feldern. In der ersten Kartenrevision lag der Baustandort etwa 21 Einheiten vom Pad entfernt zwischen vorhandenem Hang und trockenem Bach. Die native Vorheraufnahme zeigt Felsgruppen, die beim Grundriss berücksichtigt werden mussten.

Der Autorenskriptlauf setzt die Anlage und die Zufahrt in die vorgesehene Karte. Beim Vergleich mit 948040faf sind 408 Tile-Datensätze geändert. Die bestehenden Missionsmarker und Patrouillen bleiben an ihren Positionen. Die Technik setzt auf den vorhandenen Talboden und Tageslicht. Wand, Tanks, Kisten, Generator und Ufersteine nutzen die vorhandene Blocker-Darstellung und die Tile-Wahrheit. Die Dächer reagieren auf Figuren im Innenraum.

### Dach, Tankstation, Stiefel und Rohr

- Der nachgebaute gerundete Dachrand bleibt in Originalposition. Der für die Öffnung nötige Ausschnitt liegt an der verdeckten Innenseite. Der importierte Innensturz hat über dem eingesetzten Laufboden weiterhin 2,100153 m lichte Höhe.
- Die drei stehenden Zylinder am Pad stammen aus der ursprünglichen Tankstation. Ihr Produktionsfaktor 7,0858 auf die normierte Quelle ergibt eine modellierte Höhe von 5,00 m. Das Depot steht am flachen neuen Platz und hält Abstand zum Pad und zum Pumpstationsrohr. Sein Fußabdruck sperrt die zugeordneten Hexfelder.
- Die Tripo-Animationen für Stand und Gehen führen eine aus den tatsächlich verformten Stiefeln gemessene Höhenkurve an der visuellen Modellwurzel. 19 Phasen pro Clip und Rüstung ergeben im Prüfer maximal rund 1,33 cm Sohlenabweichung vom Terrain. Die Laufanimation kann weiterhin eine Flugphase haben.
- Die offene Rohrleitung blockiert den Schritt auf ihre besetzten Felder. Begehbare Nachbarfelder erhalten leichte Deckung mit Wert 35 im bestehenden Geländeprofil. An der Padzufahrt liegt die Leitung unter dem Weg. Ein echter Bewegen-Befehl quert dort die Felder um (6, 9) und (7, 8). Klettern und Unterkriechen am offenen Rohr sind keine ausführbaren Bewegungsaktionen.


## Physischer Bezug und Belege

- Die Produktionskonvention beträgt 1,1632 Welteinheiten/m. Der Faktor 4,00 multipliziert 0,2908 Welteinheiten/m aus der älteren Einsatzkalibrierung. Die Hexzentren bleiben 1,0 Welteinheit auseinander. Die Laborprobe verwendete 3,970772.
- Alle vier Rüstungen verwenden im taktischen 3D-Pfad denselben Körperfaktor. Waffenlängen werden mit derselben Meterkonvention eingestellt. Ausrüstungs- und Griffpunktanker laufen durch die vorhandene Skeletthierarchie. Die Root-Belegung behält ihr Hexmaß.
- Homepod 13,6 Welteinheiten pro Rohmodelleinheit. Die Stationssammlung misst nativ in Metern. Gang, Werkstatt, Pumpen, Tank und Rohrleitung liegen in derselben Transformationskette. Der Strahl vom importierten Innenboden an die Unterkante des inneren Sturzes misst 2,100153 m. Bewegungsstrahlen in Schulterbreite prüfen den tatsächlichen Gang. Der benachbarte geschlossene Wandstreifen blockiert Dreiecksprobe, Weg und Sicht.
- Leichte und mittlere Rüstung stehen im Vergleich auf (−20, 2) und (−21, 2). Die Modellbibliothekprüfung umfasst 209 Prüfungen zu Rüstungen, Waffenlängen, Griffen, Schrittrichtung und Körperankern. Der Stationstest benutzt echte TestUnit-Darstellung, Root-Bewegung und die vorhandene Registry.
- [Startbild](../art/pumpstation_stil/aschental-start.jpg), [zweiter Zoom](../art/pumpstation_stil/aschental-uebersicht.jpg), [Türfront](../art/pumpstation_stil/aschental-tuer.jpg), [Schritt durch die Tür](../art/pumpstation_stil/aschental-tuerschritt.jpg) und [Vorher](../art/pumpstation_stil/aschental-vorher.jpg) stammen aus Godot 4.6.2 Forward+ D3D12 auf der echten Karte mit 1920 × 1080. Der Paarvergleich verwendet 45° Azimut, 35° Elevation und orthografische Größen 27,94 und 33,52. Björns Bildentscheidung gilt der Laborprobe. [Bildnachweis](../art/pumpstation_stil/bildquellen.json)

## Kartenerfassung

Die [native Erfassung](assets/pumpstation-karteninventar.json) enthält alle 22 Karten mit Topologie, Abmessungen, Tiletypen, direkt gesetzten Modellpfaden und gemessenen Rohmaßen. „Erfasst“ beschreibt den Ladevorgang und vorhandene Maßketten.

| Karten | Einstieg und Aufbau | Nachweis und offene Geometrie |
|---|---|---|
| satellite_crash_site | Kampagne, Besuch und Bergung. MissionSetup mit regionalem Terrain, PlaceReferenceDressing und Stationsasset | Anlage und Figuren im Produktionsmaß. Simulation bewegt einen ausgerüsteten Akteur durch beide Öffnungen in beide Richtungen. Normaler Kampagnenanflug, Hinweg, Fortsetzen in der Werkstatt und Rückweg separat belegt. Alte Handelshalle, Einzelprops, Schiff und Pad bleiben als offene Maßketten erfasst. |
| trade_outpost, windbruch_outpost, fortified_outpost | Kestrel, Windbruch sowie historische B/C-Variante. Regionale Karten, direkte Werkstatthallen/Pads/Props und zusätzlicher Outpost-Katalog | Kartendaten und begehbare Innenräume geprüft. Taktische Figuren über den gemeinsamen Faktor. Gebäudeflächen, Fracht, Tech und weitere maßabhängige Anker brauchen ihre lokale Umstellung. |
| Ground_Mission01_32x32, editor_e2_gm01_testkopie | GM01/Skirmish und Editor. FrontierGm01Layout und build_gm01_frontier.gd | Gebäude und physische Meshhüllen entstehen unabhängig von den Direktplatzierungen. Figurenpfad gemeinsam. Bauteile und Wegedurchlässe sind offen. |
| Ground_Mission02_128x128, Ground_Mission02_128x128_legacy_theme_fixture | Relaisgrat und Bodenmission; getrennte historische Terrainfixture | Aktive Karte mit Tripo-Posten und Katalogmaßen erfasst. Türen, Räume, Tech und Geräte lokal offen. Die historische Fixture bleibt Vergleichsquelle. |
| station_outpost_64x64, station_outpost_192x192 | Skirmish/Editor. Modulprojektion, Einzelprops, Zellenböden und Padfläche | Lage der Grundflächen und Autorenwerte erfasst. Raumhöhe, Toröffnung, Drehung und Ports im neuen Maß offen. Der breite Map-Verifier findet bei beiden eine blockierte Zielzelle. |
| frontier_workyard_24x20, fireteam_command_drill_24x24 | Boden-/Skirmishaufbau mit einzelnen Tile-Props | Figuren über den gemeinsamen Pfad. Tank- und Deckungsmaße sowie kleinräumige Wege offen. |
| campaign_intro_base, homebase_frontier_exploration, base_interior_navigation | Heimübersicht und begehbare Basis über ExplorableHomebase, separate Innenraumnavigation | Clearance-Verifier 12/0. Gemeinsame Rüstungsquellen, eigener Basis-Transform. Gebäude, Einrichtung, Übergänge und Pads bleiben im Basismaß und benötigen einen gemeinsamen Vergleich, damit die Basis benutzbar bleibt. |
| polisa_station, distress_orbit | Polisa-Ortsinstanz und Distress-Orbit | Bodenfiguren im gemeinsamen Pfad. Polisa-Kombiszene und Flughülle haben getrennte Transformationsketten. Innenraum, Gang, Andockpunkte und Raummaß brauchen getrennte Messungen. |
| editor_e4_testkarte, schaukasten_gelaende | Editor/Schaukasten mit Autorenmaß, Selbstdrehung und reservierten Modellflächen | Skalieren/Speichern/Laden im Editor-Verifier 27/0. Neue Maße der Bibliotheksmodelle und ihre daraus abgeleiteten Grundrisse sind offen. |
| test_mission, test_mission_32x32_slots8, wall_test_4x4 | Kleine Test-/Skirmishkarten, teils ältere Zellobjekte | Gemeinsamer Figurenpfad und Topologieladung erfasst. Alte Mauern, Container, Bodenmodule und testgebundene Hindernisse brauchen eine Größenprüfung im jeweiligen Testzweck. |

Für direkt gesetzte Referenz-Props sind Fass 0,60 × 0,90 × 0,60 m, Kistenstapel 1,60 × 1,40 × 1,21 m, Container 6,00 × 2,60 × 2,50 m, Generator 2,50 × 1,60 × 1,50 m und Funkmast 2,84 × 10,00 × 2,94 m nativ gemessen. In den älteren Orten werden sie noch mit 0,2908 eingebaut. Stapelaufstellungen, Padkanten und Wandsegmente beanspruchen eigenen Raum. Schiffe und Fahrzeuge besitzen modellabhängige Rumpf- und Zugangsprofile. Modulböden folgen dem festen Zellenraster, Architekturteile den Verbundports und Höhenübergängen. Felsen, Vegetation und Kleindressing setzen sich aus direkt gesetzten Assets, Tiletypen und prozeduralen Gruppen zusammen. Der Inventarbeleg erfasst direkte Instanzen. Die vollständige physische Kalibrierung dieser übrigen Pfade steht aus.

## Reproduktion und Speicherstände

- Die [Godot-Quelldatei](../../scripts/tools/build_aschental_pumpstation.gd) baut die Station mit aktiver Rendering-Ausgabe. Das [Platzierungsskript](../../scripts/tools/place_aschental_pumpstation.py) reproduziert Standfläche und Zufahrt. Die ursprüngliche F6-Szene und ihre Bilder bleiben als Vorprobe erhalten.
- Der [Stationsverifier](../../scripts/tests/aschental_pumpstation_verifier.gd) prüft Grundmaß, native Dreiecke, Tür, Gang, Wand, Belegung und die reale Root-Route. SB_PUMP_MAP_CAPTURE benennt den Ausgabeordner der optionalen 1920 × 1080-Aufnahmen. Für den identischen Vorhervergleich SB_PUMP_BASELINE_MAP auf die Aschental-JSON von 948040faf setzen. Der [Kampagnenverifier](../../scripts/tests/aschental_pumpstation_campaign_verifier.gd) verwendet das normale Kampagnenrouting aus einem privaten Profil.
- Bei aktiven Aschental-Checkpoints mit genau dem registrierten Vorgänger-Fingerprint rekonstruiert der [Checkpoint-Adapter](../../scripts/mission/aschental_checkpoint_map.gd) den vorherigen Kartenstand für diesen Einsatz. Der volle Registry-Fingerprint bleibt Teil der normalen Restore-Prüfung. Das Argument --legacy-map am Stationsverifier weist die frühere Registry exakt nach. Eine neue Ankunft lädt die Karte mit der Station.
- Frischer Git-Import und der Stationsverifier wurden getrennt vom vorhandenen Importcache ausgeführt. Messungen am unveränderten Renderer liefern bei 33,52 vor und nach Einbau 410 bzw. 552 sichtbare Draw Calls und 841.104 bzw. 918.284 sichtbare Primitive. Die kurzen Einzelmessungen erfassen keinen isolierten GPU-Zeitvergleich, weil auf dem Rechner andere Godot-Läufe liefen.

## Teststand

| Prüfung | Ergebnis |
|---|---|
| Figur/Rüstung/Ausrüstung | 209 Prüfungen, 0 Fehler |
| Station, Bewegung, Tür-/Wandprobe | 0 Fehler im fokussierten Root-Test |
| Hexgrundlage, Türguard, Editor und Innenraum | 42/0, 63/0, 27/0 und 202/0 |
| Kartenstart und Ressourcenübergabe | 67/0 über alle 18 produktiven Boden-/Basisstarts. Aschental bereitete alle 2.161 Chunks vor. |
| Basis-Clearance und Befehlsspeicherung | 12/0 und 18/0 |
| Admission und breite Kartenprüfung | 68/1 bei der ungültigen H8-Rampe und 307/2 bei den Zielzellen der zwei Stationskarten |
| Einzelspieler ab neuem Landedeck | 48/0. Echter Anflug im Feldmaß, Weg vom Deck zum Vorfeld, Tür und Gang in beide Richtungen. In der Werkstatt gespeichert und auf demselben Hex fortgesetzt. |
| Globale Asset-Migration | Offen. Karteninventar, gemeinsame Figurenkalibrierung und Aschental-Integration bilden den ersten Stand. |

[Pull Request #4](https://github.com/0klabauta0-jpg/Sternenbuergerchen/pull/4) enthält den Aschental-Kartenstand und die gemeinsame Figurenkalibrierung. Die vollständige Größenumstellung der übrigen Karten-Assets bleibt ein eigener Arbeitsschritt.
