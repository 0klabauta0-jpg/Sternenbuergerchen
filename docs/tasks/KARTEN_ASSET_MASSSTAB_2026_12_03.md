# Spielmaßstab der aktuellen Karten

Die übrige 3D-Ausstattung folgt dem festen Spielhex und der Aschental-Referenz mit 1,1632 Welteinheiten je Meter. Die Importgröße wird pro Familie aus Quelle und Einbaukette geprüft. Bereits kalibrierte Instanzen sowie zellgebundene Böden, Flugprojektion und UI-Größen behalten ihre jeweilige Funktion.

Die Prüfung deckt reguläre Kartenstarts, abgeleitete Hindernisse, Türen, Landeflächen, Editorplatzierung und Save/Load ab. Historische und interne Vergleichskarten bleiben für die vorhandenen Verifier direkt erreichbar und werden als solche im Karteninventar geführt. Der Editor startet mit einer neuen Hexkarte. Fehlgeschlagene Ladevorgänge nutzen ebenfalls eine leere Hexkarte.

Grundlagen sind der [Aschental-Kartenstand](PUMPSTATION_ASCHENTAL_KARTENSTAND_2026_12_03.md), der [Stilguide](../../STILGUIDE.md), der [Hexvertrag](../dev/hex_grid_v1_contract.md), die [produktiven Hexwege](../dev/productive_hex_rollout_contract.md) und der [Geländevertrag](../dev/terrain_truth_visual_audit_contract.md). Hier folgen die Maßketten, Prüfläufe und verbleibenden Ausnahmen.

## Karten und Maßketten

| Karten | Einstieg und Besitzer | Umgestellt oder überprüft | Ausstehend |
| --- | --- | --- | --- |
| Aschental, Kestrel, Windbruch, Relaisgrat (GM02) | Kampagne, Sternkarte und MissionSetup. Gemeinsame Ortsprojektion und vorhandene TerrainRegistry. | Direkt gesetzte Hallen, Wohnmodule, Fracht, Tanks, Kisten, Fässer, Technik, Solar, freie Schutt- und Felsprops. Acht Standarddecks und freie Feldlandungen verwenden die gemessenen Schiffsrümpfe. | Wracks, Tore und gebundene Geräte im Abschnitt zum Restbestand nachgewiesen. |
| Kestrel, Windbruch und Relaisgrat (benannte Nebenorte) | Separater Außenposten-Katalog mit transformierter Hülle und Zusatzaufzug. | Farm, Templanon, Relaisstation und Labor auf neu zugeschnittenen Bauflächen. Renderer und Registry verwenden jeweils denselben Anker, Maßstab und dieselbe Drehung. Vier geeignete zusätzliche Landedecks. | Die vorhandenen Missionsmarken und Startpads führen weiterhin an ihre bisherigen Positionen. |
| GM01 | Normaler Bodenstart über den eigenen Frontier-Generator. | Türblätter der drei geschlossenen Fassaden auf 2,10 m gebracht. Zwei maßhaltige Landedecks, drei östliche 6-m-Container und drei weitere Frachtgruppen im Feldmaß. Der neue Funkmast besitzt einen gesperrten Fuß. | Generator, Einrichtung und die nach der Bildsichtung erneuerten Gebäude stehen im Abschnitt zum Restbestand. |
| Heimatbasis (Start, Außenkarte, Feinnavigation) | Basisstart, ExplorableHomebase, BaseInteriorNavigation. | Figuren und parkende Schiffe verwenden die physische Kalibrierung der lokalen Basisnavigation. Vorhandene Gebäude und Einrichtung verwenden dieses eigene Raummaß. | Einzelmaße von fest verbauten Geräten und Möbeln sind noch nicht vollständig inventarisiert. |
| Polisa, Distress-Orbit | Kampagnen-Ortsinstanz und kontinuierliche Flugprojektion. | Polisa mit eigenen neu erzeugten Decks, Hexbelegung, Gangöffnungen und physisch kalibrierten Schiffen. | Distress-Orbit verwendet seine separate Flugprojektion. Überprüfungen der dekorativen Ring- und Raumimporte stehen noch aus. |
| Stationskarten 64 und 192 | Interne Stationskarten. Modulprojektion über gemeinsame Hex-Portachsen. | Höhe der Station-Set-Wände und Türteile gemeinsam angepasst. Native Sturzunterkante 2,101 m. Die Tür- und Wandachsen bleiben gekoppelt. | Möblierung und fest verbaute Geräte. Der Layout-Verifier meldet u. a. schon vorher die blockierten Zielzellen. |
| Fortified-Variante, Frontier Workyard, Drill, Wandtest und zwei Testmissionen | Interne Spiel-/Prüfkarten. | Im Editor als Testkarte angezeigt und beim Ressourcenaufbau erfasst. | Eigener alter Modellbestand bleibt als Prüfbestand. Die aktuelle Kampagnen-ID für den befestigten Außenposten nutzt Windbruch. |
| E2-Testkopie, E4-Testkarte, GM02 Legacy-Theme und Gelände-Schaukasten | Explizit geladene historische Vergleiche. | Als Archiv markiert und aus der automatischen Kartenaufnahme entfernt. | Historische Platzierungen werden für die Vergleiche erhalten. |

Der Editor öffnet eine ungespeicherte Hexkarte mit 32 × 32 Feldern. Ein falsch gespeicherter oder fehlender Kartenpfad liefert ebenfalls Hex als Ersatz. Explizit geöffnete Quadratkarten werden als Altkarte angezeigt. Die neun Requisiten und neun Tripo-Felsen aus der Palette verwenden bei neuer Platzierung eine aus dem importierten Mesh ermittelte Mehrfeldhülle. Die gespeicherte Instanzskala bleibt ein Größenfaktor. Die Darstellung wendet 1,1632 × Instanzfaktor an. Alter Einfeldbestand kann dadurch reproduziert werden. Deckungswert und Sichtsperre kommen aus dem bisherigen Katalog.

Die regionalen Kisten, Fässer und Container sind in Metern modelliert. Ein 6,00 m langer, 2,60 m hoher Container belegt vor Drehung etwa 6,98 × 3,02 × 2,91 Welteinheiten. Die normierte Dreiertankstation erhält Faktor 7,0858 und misst weiterhin 5,00 m hoch. Die Werkstattquelle verwendet 1,1632, der normierte Wohnpod 13,6. Im Kestrel-Hof wurden aus Platzgründen weniger einzelne Container und Masten gesetzt. Marken, Patrouillenpunkte und Padmittelpunkte bleiben erhalten. Weiter entfernte Kulissenfelsen verwenden das Feldmaß, lokale Deckungsfelsen passen weiterhin in ihre vorhandenen Blockergruppen. Für ältere laufende Regionalmissionen rekonstruiert der Checkpoint-Adapter die vier früheren Aufstellungen nur bei der jeweils exakt passenden Registry-Prüfsumme.

## Reproduktion

- `godot --headless --path . --script res://scripts/tools/measure_field_asset_bounds.gd` misst importierte Eltern-/Kind-Transformationen. Den vollständigen Text mit den `MODEL`-Zeilen an `python scripts/tools/place_field_scale_regional_assets.py BOUNDS_LOG AUSGABE --source QUELLKARTEN` übergeben. Die Ausgangsdaten für die vier Regionaldateien liegen auf Main im Stand `b38886e22` und in den kompatiblen Kartendeltas.
- `field_scale_regional_verifier.gd` lädt die vier Karten im festen Hex, prüft die Containerfaktoren, den früheren Terrain-Fingerprint, den importierten Sturz und die GM01-Fassaden. `field_scale_editor_verifier.gd` setzt im echten Editor einen Container, dreht und skaliert ihn, speichert die Karte und misst den erneut geladenen nativen Knoten.
- Der Kampagnenprüfer für Aschental läuft mit einem isolierten Profil durch Start, Landung, beide Durchgänge, Save und echtes Fortsetzen. Der Innenraum-Verifier prüft Kanten, Deckung/Sicht sowie GDScript- und native Wege auf den Außenkarten. Der Produktions-Renderer-Verifier erfasst 18 produktive und interne Starts über den jeweils aktiven Vorbereitungspfad.

## Native Ansicht und Prüfläufe

[Kestrel vorher](../art/pumpstation_stil/kestrel-massstab-vorher.png) und [Kestrel im Spielmaß](../art/pumpstation_stil/kestrel-massstab-spiel.png) zeigen denselben Hof. Aufnahme 1920 × 1080 aus dem aktiven Kartenrenderer Godot 4.6.2 Forward+ D3D12 mit Fokus (7, 0, 6), Azimut 45°, Elevation 35° und orthografischer Größe 48. Der Vergleich zeigt 750 bzw. 738 Draw Calls in der dargestellten Momentaufnahme. Dies ist eine Sichtprobe des Hofes ohne laufende Truppe und keine Bildratenmessung. Die frühere freigegebene Pumpstations-Bildprobe bleibt innerhalb ihres ursprünglichen Vergleichs.

- Editorstart, Mehrfeldplatzierung, Drehung, Variation und Save/Load ohne Fehler.
- Regionalmaß, native Türmessung und alle vier Vorgänger-Fingerprints ohne Fehler. Aus denselben Eingabedaten erzeugte der Autorenskriptlauf die vier Kartendateien bytegleich.
- Innenraumprüfung 203/0. Aschental-Kampagne 44/0 einschließlich Hin- und Rückweg und Fortsetzen in der Werkstatt. Die ältere Aschental-Revision ist weiterhin mit exakt identischem Terrain-Fingerprint rekonstruierbar.
- Stationsdarstellung 158/0. Die historischen Stations-Layout- und GM01-Referenztests enthalten separate offene Abweichungen. Die neu gemessenen GM01-Fassaden bestehen die Höhenprüfung.

## Produktionsstand nach der Standortentscheidung

Björns Freigabe vom 3. Dezember erlaubt es, zu enge Baugruppen zu versetzen und Bauflächen örtlich zu ändern. Ausgangspunkt für die folgenden Standorte ist Main `1ef713a71`, einschließlich des korrigierten Hofzugangs in Windbruch.

| Ort | Gebäudehex (q, r) | Neues Landedeck (q, r) |
| --- | --- | --- |
| Kestrel · Müllers Farm | (−42, 13) | (−28, −15) |
| Windbruch · Templanon | (−8, 110) | (−18, 143) |
| Relaisgrat · Shady Research Lab | (84, 42) | (59, 51) |
| Relaisgrat · Relaisstation | (74, 65) | (43, 52) |

Das Labor belegt im Feldmaß 23,264 × 23,264 Welteinheiten vor Drehung. Alle Baugruppen erhalten getrennte Flächen für Gebäude, Aufzug und Landung. Der Boden ist unter diesen Teilflächen eben. Die neuen 13 × 16 großen Decks sind an ihren Mittelfeldern für Cutlass und Buccaneer geeignet. Die Körperprojektion verwendet Faktor 0,88 und richtet das Schiff für seinen tatsächlichen Rumpfgrundriss aus. Zur Landung das Mittelfeld des neuen Decks als Landezone setzen. Missionsmarker, Identitäten und die übrigen Anflüge behalten ihren Kartenbezug.

Die Heimatbasis hat ein eigenes Navigationsraster mit 0,25 Welteinheiten pro Schritt. Für Tripo-Figuren und geparkte Schiffe sind dort 0,3383 Welteinheiten/m wirksam. Die sichtbaren Schiffe und die Navigationssperren entstehen aus der gleichen Katalogkalibrierung. Die Basisprüfung fährt die tatsächliche Landsperre, Ein- und Ausstieg sowie das Fortsetzen ab.

Polisa nutzt 1,1632 Welteinheiten/m für Ganghöhe und Bodenschiffe. Der Sturz der neuen Durchgänge liegt im Autorendatensatz bei 2,10 m. Die mittleren Decks 01 und 02 messen je 13,5 × 18,5 Welteinheiten. Deck 03 misst 16 × 19. Die Station weist eine Cutlass am kleinen Deck ab. Die sieben Deckkennungen bleiben erhalten. Die exakten laufenden Kartenstände vor dem Umbau sind bei den drei betroffenen Außenkarten und Polisa über ihre gespeicherten Registry-Fingerprints adressierbar.

### Nachweise

- `field_outpost_sites_verifier.gd` prüft die vier neuen Gebäude- und Aufzugshüllen in der Registry, zusammenhängende Wege zwischen Landedeck und Dienstpunkt und die Landeflächen mit beiden Schiffsrümpfen. Die drei vorherigen Außenkarten bauen ihre vollständigen Registry-Fingerprints nach. Der Windbruch-Prüfer bestätigt außerdem die älteren zwei Windbruch-Revisionen.
- `polisa_actual_station_collision_verifier.gd` prüft alle sieben Decks am aktiven Renderer, einschließlich Rumpfraster, Belegung und Zustieg. `polisa_shuttle_real_ground_verifier.gd` prüft den realen Shuttle-Ablauf mit 16 bestandenen Prüfungen. Die frühere Polisa-Checkpoint-Karte liefert im nativen Registry-Lauf den Fingerprint `13265ebd4573223c8142e7324f539b60eeda9938e06e0434ba9aaae047c16be9`.
- [Relaisgrat vorher](../art/pumpstation_stil/relaisgrat-labor-vorher.png), [Relaisgrat mit den neuen Standorten](../art/pumpstation_stil/relaisgrat-labor-spiel.png), [Polisa-Decks](../art/pumpstation_stil/polisa-landedeck-spiel.png). Godot 4.6.2, Forward+ D3D12, 1920 × 1080, orthografische Größe 48, Azimut 45°, Elevation 35°. Relaisgrat verwendet den Standortfokus (105, 0, 36,373), mit 735 bzw. 709 sichtbaren Draw Calls. Polisa verwendet (−16, 0, −37), mit 103 sichtbaren Draw Calls. Die Szenenaufnahmen zeigen den Kartenaufbau. Sie belegen keine Framezeit unter Spielbelastung.
- Beim Blender-Meshcheck von Polisa blieben koplanare Teilflächen und getrennte Bauteilinseln in den zusammengefassten Gruppen auffällig. Die drei großen Landedecks, das Hexraster und die Zugänge wurden im aktiven Godot-Lauf separat geprüft.

### Reproduktion

- `python scripts/tools/place_field_outposts.py BOUNDS_LOG AUSGABE --source QUELLKARTEN` liest die nativen `MODEL`-Zeilen aus `measure_field_asset_bounds.gd` und verwendet die drei unmodifizierten Karten aus `1ef713a71`.
- Mit `SB_POLISA_FIELD_SCALE=1` aus `art/polisar_r09_20261114/` zuerst `author_layout.py` und danach `build_candidate.py` ausführen. `SB_POLISA_ADOPT_FIELD=1` übernimmt beim zweiten Schritt Boden und Markenkoordinaten in die Produktionskarte. `blender --background --python art/polisar_r09_20261114/build_station.py` exportiert die dazugehörige Szene bei gesetztem `SB_POLISA_FIELD_SCALE`.

## Fortsetzung: Standard-Landedecks und GM01

Die frühen Standardpads brauchen dieselbe freie Stellfläche wie die vier späteren Außenstellen. Die vorhandenen Missionsmarken und Hexkoordinaten bleiben erhalten. Bei einem zu kleinen oder besetzten Standort wird das Deck auf die nächste ebene, freie Fläche versetzt. Ein gewähltes Deck muss zuverlässig am Mittelfeld anfliegen. Freie Feldlandungen und gebundene Rumpfprofile laufender Missionen werden getrennt geprüft. Der eigenständige GM01-Aufbau muss passende Ressourcen aus seiner Autorenszene und denselben gespeicherten Grundriss liefern.

Die Haupt- und Nebenplätze der vier Einsatzkarten behalten ihre ID. Die neuen GM01-Decks gehören dem Kartenaufbau. An den Decks zentriert die vorhandene Landeauswahl den Klick auf das Mittelfeld und verwendet den ausgeschriebenen Rumpfgrundriss. Die fünf Vorgänger sind über ihre exakten Registry-Prüfsummen rekonstruierbar.

| Karte | Landedeck | Mittelfeld (q, r) |
| --- | --- | --- |
| Aschental | satellite_pad_01 | (24, −24) |
| Kestrel | trade_pad_01 | (−16, 5) |
| Kestrel | trade_pad_02 | (0, 45) |
| Windbruch | fortified_pad_01 | (−21, 79) |
| Windbruch | windbruch_pad_02 | (−36, 78) |
| Windbruch | windbruch_pad_03 | (−48, 103) |
| Relaisgrat | gm02_pad_alpha | (19, 86) |
| Relaisgrat | gm02_pad_bravo | (90, 17) |
| GM01 | gm01_pad_01 | (−17, 16) |
| GM01 | gm01_pad_02 | (34, −15) |

Die drei östlichen GM01-Frachtcontainer verwenden die bereits vermessene Quelle von 6,00 × 2,60 × 2,50 m. Ihre Deckungs- und Hindernisfelder kommen aus den sichtbaren Hüllen. Die übernommenen Kartenregeln, Rampen, Freihafen- und Missionsmarken bleiben in der vorhandenen Produktionskarte. Der historische breite GM01-Prüfer meldet weiterhin den Markercount, die alte Rampenhöhenannahme und Abweichungen zwischen seinem ursprünglichen Layout und der später bearbeiteten Gesamtkarte. Dieselben drei Meldungen treten auf der direkten Vorgängerkarte auf. Die gezielten Rumpf- und Frachtprüfungen prüfen die aktuelle Karte.

### Reproduktion der Landedecks

- Die fünf Karten aus `eff601dc4` als Quelldateien aus Git lesen. Den nativen Registry-Lauf für diese Versionen und das Godot-Protokoll aus `measure_field_asset_bounds.gd` für die Autorierung verwenden.
- `godot --headless --path . --script res://scripts/tools/build_gm01_frontier.gd -- --field-decks-only --adopt-from=PFAD_ZUR_GM01_QUELLKARTE --output=GM01_KANDIDAT` baut den historischen Zwischenstand mit den neuen Decks.
- `python -B scripts/tools/place_field_standard_pads.py BOUNDS_LOG AUSGABE FINGERPRINT_LOG REFERENZEN --source QUELLKARTEN --gm01-after GM01_KANDIDAT` erzeugt die fünf Produktionsdateien und ihre Vorgängerdeltas.
- `field_standard_pads_verifier.gd` prüft Deckfläche, tatsächlichen Rumpf, Zentrierung, GM01-Fracht und die exakten früheren Registry-Fingerprints. `aschental_pumpstation_campaign_verifier.gd -- --standard-deck` verwendet weiterhin in der Kampagne den realen Anflug und wählt das neue Deck per Kartenklick.

### Bildvergleich und Prüfstand

Godot 4.6.2 Forward+ D3D12, 1920 × 1080, Azimut 45° und Elevation 35°. Aschental hat bei Fokus (9, 0, −12) und orthografischer Größe 56 im Vergleich 959 bzw. 955 sichtbare Draw Calls. GM01 hat bei Fokus (−1, 0, 13) und Größe 46 im Vergleich 1020 bzw. 1011 sichtbare Draw Calls. Die vier PNGs liegen im Aufnahmeordner `Sternenbuergerchen-Standarddeck-20261203`. Die Einzelmessungen vergleichen die Renderlast der Kartenansichten. Eine Framezeitmessung unter laufender Spielbelastung steht aus.

Der Prüflauf der vier Außengebiete umfasst 72 bestandene Prüfungen. GM01 liefert 19 weitere bestandene Prüfungen einschließlich echter Rumpfgrenzen und Containerdeckung. Windbruchs aktiver Terrain-Fingerprint und vier ältere Stände bestehen 18 Prüfungen. Der Aschental-Kampagnenlauf besteht 48 Prüfungen. Die Cutlass landet per echtem Kartenklick im Mittelfeld des neuen Decks im Faktor 0,88. Der Trupp läuft vom Deck über das Vorfeld in die Werkstatt. Speichern, Fortsetzen auf demselben Hex und der Rückweg zum Vorfeld sind abgedeckt.

## Fortsetzung: freie Feldlandungen und gebundene Ausstattung

Auf den kalibrierten Einsatzkarten sollen neu angesetzte Feldlandungen denselben physischen Rumpfstand verwenden wie die Standarddecks. Die gewählte Richtung bestimmt dabei den freien Rumpfbereich. Der Landungsbesitzer prüft die Stellfläche und den Ausstieg vor dem Start. Falls die Streuung den vollständigen Rumpf aus der freien Fläche trägt, bleibt das ursprünglich gewählte Feld der einzige Rückfallpunkt. Gespeicherte Rumpfprofile laufen mit ihrem gespeicherten Maß weiter. Für zusätzliche fest verbaute Ausstattung sind sichtbare und gespeicherte Grundrisse gemeinsam zu prüfen.

Aschental, Kestrel, Windbruch, Relaisgrat und GM01 wenden für freie Landungen den Modellfaktor 0,88 auf Cutlass und Buccaneer an. Im Feld folgt die Rumpfdrehung dem Anflug. Ein Klick auf ein Standarddeck verwendet weiter dessen Mittelfeld und Ausrichtung. Die kleine Feldprüfung und die Prüfung der vollständigen Rumpfmaske erfolgen vor der Bindung. Sie berücksichtigen Steigung, Hindernisse, fremde Rümpfe, Simulationsbelegung und einen legal erreichbaren Ausstieg. Gespeicherte Landeprofile haben bei der Darstellung und Bodensperre Vorrang.

In GM01 ersetzen drei Gruppen aus dem metrischen 6,00 × 2,60 × 2,50 m großen Frachtmodell die kleinen Stapel. Eine Gruppe stapelt zwei Container. Die Einzelteile messen in der Karte 6,98 × 3,02 × 2,91 Welteinheiten vor Drehung. Ihre Hexhüllen sperren Bewegung und Sicht und geben 40 Deckung. Der Funkmast verwendet das 2,838 × 10,00 × 2,936 m große Modell bei 1,1632 Welteinheiten/m. Die Hülle seines Fußes sperrt Bewegung, lässt die Sicht durch das Gitter frei und gibt 10 Deckung. Die Stapel stehen bei X/Z (3,2 / 19), (50 / 5) und (54 / 16). Der Mast steht bei (26 / 21). Decks, Missionsmarker und Rampen bleiben erreichbar.

Der GM01-Autor baut die neue Variante bei `--adopt-from=` mit der Produktionskarte aus `6dd904a85` als Quelle. Der native Kandidat ändert gegenüber dieser Karte 253 Hindernisfelder. Die Rückwärtsdatei rekonstruiert exakt den Checkpoint-Fingerprint vor den Einbauten. Die frühere Variante vor den Standarddecks wird weiterhin getrennt rekonstruiert.

- `field_standard_pads_verifier.gd` besteht 127 Prüfungen über fünf Karten. Abgedeckt sind gemessene Deck- und Feldrümpfe, Anflugdrehung, Vorrang alter Rumpfprofile, die physische GM01-Ausstattung und die früheren Terrain-Fingerprints.
- `aschental_pumpstation_campaign_verifier.gd -- --free-field` besteht 49 Prüfungen. Die Cutlass landet im regulären Anflug auf (−50, −6), abseits des Decks. Der Trupp steigt aus. Vom Vorfeld (−20, 3) läuft er über Tür (−18, 0) und Gang (−5, −6) in die Werkstatt. Speichern und Fortsetzen erhalten das erreichte Feld. Der Rückweg führt durch dieselben Öffnungen.
- Der allgemeine Hex-Aufstellungsprüfer steht vor und nach diesem Schritt bei 68 bestandenen Prüfungen und derselben Abweichung am synthetischen H8-Rampenanker.
- Der GM01-Kartenvergleich verwendet Godot 4.6.2 Forward+ D3D12 bei 1920 × 1080, Fokus (15, 0, 16), Azimut 45°, Elevation 35° und Größe 39. In der Aufnahme sind vor dem Umbau 1027 und danach 997 Draw Calls sichtbar. Die PNGs liegen im Aufnahmeordner `Sternenbuergerchen-GM01-Einbauten-20261203`. Die Zahlen gelten für den dargestellten Kartenrahmen.

## Restbestand der aktuellen Spielkarten

Die vier Sternkartenregionen, GM01, die Heimatbasis und Polisa werden für die verbleibenden fest verbauten Geräte, Möbel, Wracks und Tore erneut gegen ihre regulären Ladepfade geprüft. Für historische Vergleichskarten gelten die bisherigen Archivregeln. Für die freien Spielpfade gelten weiterhin der Geländevertrag und die Besitzer der jeweiligen Registry. Ein kalibriertes Modell braucht eine passende gebaute Hülle, die gewohnten Zugänge und erhaltene Interaktionskennungen. Betroffen sind die Kartenautorierung, statische Ortsprojektion und der GM01-Builder. Alte laufende Einsätze wählen anhand ihres Kartenfingerprints weiterhin ihre bisherige Aufstellung.

Björn hat die bisherigen Kartenbilder gesichtet. Die Frachtkisten in Aschental und GM01 werden als tragbare Feldboxen in der Größenklasse des Generators gesetzt. Die sichtbaren GM01-Altbauten für Wohnen und Fracht weichen dem jüngeren HomePod und Lagerhaus. Geräumte Straßen, runde Dächer und die reparierte Ansaugung werden im nativen Spielrenderer gegengeprüft.

### Sichtung und neuer Kartenstand

- **Aschental.** Das 6-m-Modell läuft hier als kompakte Feldbox. Drei Einzelboxen passen in die Generatorabmessungen und nutzen neue Hindernisflächen. Zwei Kistenstapel stehen abseits des Fahrwegs. HomePod, Gang, Verteiler und beide Gebäude unterhalb der Anlage haben neue gekrümmte Dachhauben. Die Ansaugung endet sichtbar in einem runden Filter mit Flansch. Die Rohrzellen bleiben identisch und der Durchgang hat 2,100153 m lichte Höhe.
- **GM01.** Der neue HomePod und zwei neue Lagerhäuser ersetzen das frühere Habitat und die alten Hallen. Die freigehaltenen Gebäudevorplätze liegen auf (−10, −2), (27, −17) und (48, 24). Der Generator verwendet die 2,50 × 1,60 × 1,50 m große metrische Quelle. Die sieben Frachtboxen passen auch gedreht in seine Weltabmessungen. Sitzbank, Konsole, Paletten und Generator haben eigene Hindernisflächen. Die sichtbaren Straßen folgen den flach verlegten mineralischen Wegen aus dem Aufbau. Die doppelte Asphaltgeometrie ist in der aktuellen GM01-Variante deaktiviert. Fracht und Kisten liegen außerhalb der Fahrspur.
- **Aschentaler Bergung.** Das 24-m-Cutlass-Wrack steht bei (109, −63), der bergbare Punkt bei (111, −48). Eine einzige Karteninstanz stellt den sichtbaren Rumpf dar. Die Entdeckung bindet diese Instanz an dieselbe Ressourcen-ID. Der Satellit nutzt die vermessene Quelle und behält seinen Missionspunkt.
- **Kestrel, Windbruch und Relaisgrat.** Beide Kestrel-Tore sind in beide Richtungen begehbar und bieten 2,106 m lichte Höhe. Ihre Pfeiler und Wachenhäuschen sperren eigene Hexfelder. In Windbruch liegen der abgestellte Buccaneer-Rumpf und der Bunkereingang auf passenden Flächen. In Relaisgrat sind Hagel und Donnerkeil auf ihre metrischen Technikmodelle abgestimmt. Die Missionsmarken bleiben gültig.
- **Basis und Polisa.** Feldbetten verwenden die lokale Basiskalibrierung, auch für den vom Wegegraphen gesperrten Bereich. Die eingebauten Möbel der heutigen Polisa-Läden sind im Stationsmaß enthalten und liegen auf gebauten Sperrzellen. Alle sieben Landedecks wurden gegen den parallel übernommenen Polisa-Stand geprüft. Markierte historische Vergleichs- und Übungskarten behalten ihren Darstellungszweck.

### Abnahme des Restbestands

Der reguläre Aschental-Kampagnenlauf ist über den normalen Anflug bis zur Pumpstation und zum echten Fortsetzen im Innenraum belegt. Ein zweiter Lauf landet am Wrack, bewegt den Trupp zum Bergungsfeld und entdeckt den sichtbaren Rumpf mit der neuen Interaktionsposition. Der Beleg umfasst Entdeckung und Zugang. `aschental_pumpstation_campaign_verifier.gd -- --wreck` reproduziert diesen Weg im isolierten Profil.

Der reguläre GM01-Start über das Gefecht-Menü besteht 32 Prüfungen. Die Cutlass landet am gewählten Deck, setzt echte Figuren ab und der Bewegungsbefehl wird ausgeführt.

`field_fixtures_verifier.gd` prüft 115 Fälle einschließlich der nativen Torstrahlen, Polisa-Einrichtung, Wrackhülle und fünf älterer Registry-Fingerprints. `field_standard_pads_verifier.gd` besteht 125 Fälle einschließlich der Generatorabmessungen und GM01-Container. Der Aschental-Renderer-/Bewegungsprüfer besteht alle 37 Prüfungen. Die Basisprüfung besteht 41 Fälle für Kapazität und Erreichbarkeit, die Basisoberfläche weitere 28.

Die native Bildrunde verwendet Godot 4.6.2 Forward+ D3D12 bei 1920 × 1080. Paaraufnahmen liegen in den lokalen Bildordnern `Sternenbuergerchen-Aschental-Runddach-20261203`, `Sternenbuergerchen-GM01-Bildkorrektur-20261203` und `Sternenbuergerchen-Kartenkorrektur-20261203`. Beim GM01-Gesamtbild mit Fokus X/Z (16, 9), Azimut 45°, Elevation 35° und Größe 47 waren vorher 1034 und danach 903 Draw Calls sichtbar. Das sind Werte dieser Kartenansichten.

Die Autorierung startet mit den Quellkarten auf Main `749411f45`. Zuerst native Rohmaße mit `measure_field_asset_bounds.gd` erfassen. Den GM01-Kandidaten mit `build_gm01_frontier.gd -- --adopt-from=PFAD_ZUR_QUELLKARTE --output=KANDIDAT` bauen. `place_field_fixtures.py` übernimmt diesen Kandidaten und platziert die regionalen Modelle aus den vermessenen Quellen. Der native Registry-Lauf des Ausgangsstands liefert das Fingerprint-Protokoll. Die Rückwärtsdeltas erhalten die früheren gespielten Kartenstände einschließlich voriger Landedecks, Wrackhüllen und GM01-Gebäude.

### Geländereferenz und aktueller Renderpfad

Björns angehängter Weitblick ist pixelgleich mit `docs/art/pumpstation_stil/spielwinkel.jpg`. Die hinterlegte native Quelle `Stilbild-Zoom2.png` stimmt mit der registrierten Prüfsumme überein. Das Gelände wird im Labor mit eigenen Höhenfeldern, Geländedetails und Licht aufgebaut. Die Station in Aschental übernimmt die Technik, den HomePod und einzelne Ufersteine aus dem Probenbestand. Das regionale Gelände, der trockene Bach und das Missionslicht kommen aus der Karte und ihrem Renderer. Die Korrektur von Dächern und Ansaugung erreicht den beschriebenen Einbau. Sie belegt keine Übernahme der übrigen Referenzlandschaft.

Für eine Abnahme der Referenzlandschaft die zugehörigen Laborquellen der Zielaufnahme bestimmen und Geländeform, Ufer, Farbwirkung und Licht am selben Kameraausschnitt in der aktiven Karte vergleichen. Die daraus autorisierten Höhen und Sperren müssen vom Kartenbesitzer geladen werden. Die begehbare Zufahrt, Eingang und Gang, Rohrquerung, Missionszugänge und bestehende Kartenrevisionen bleiben Prüfkriterien. Das Laborbild bleibt die Bildreferenz. Die Kartenansichten dokumentieren den tatsächlich erreichten Spielstand.
