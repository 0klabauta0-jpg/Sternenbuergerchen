# Spielmaßstab der aktuellen Karten

Die übrige 3D-Ausstattung folgt dem festen Spielhex und der Aschental-Referenz mit 1,1632 Welteinheiten je Meter. Die Importgröße wird pro Familie aus Quelle und Einbaukette geprüft. Bereits kalibrierte Instanzen sowie zellgebundene Böden, Flugprojektion und UI-Größen behalten ihre jeweilige Funktion.

Die Prüfung deckt reguläre Kartenstarts, abgeleitete Hindernisse, Türen, Landeflächen, Editorplatzierung und Save/Load ab. Historische und interne Vergleichskarten bleiben für die vorhandenen Verifier direkt erreichbar und werden als solche im Karteninventar geführt. Der Editor startet mit einer neuen Hexkarte. Fehlgeschlagene Ladevorgänge nutzen ebenfalls eine leere Hexkarte.

Grundlagen sind der [Aschental-Kartenstand](PUMPSTATION_ASCHENTAL_KARTENSTAND_2026_12_03.md), der [Stilguide](../../STILGUIDE.md), der [Hexvertrag](../dev/hex_grid_v1_contract.md), die [produktiven Hexwege](../dev/productive_hex_rollout_contract.md) und der [Geländevertrag](../dev/terrain_truth_visual_audit_contract.md). Hier folgen die Maßketten, Prüfläufe und verbleibenden Ausnahmen.

## Karten und Maßketten

| Karten | Einstieg und Besitzer | Umgestellt oder überprüft | Ausstehend |
| --- | --- | --- | --- |
| Aschental, Kestrel, Windbruch, Relaisgrat (GM02) | Kampagne, Sternkarte und MissionSetup. Gemeinsame Ortsprojektion und vorhandene TerrainRegistry. | Direkt gesetzte Hallen, Wohnmodule, Fracht, Tanks, Kisten, Fässer, Technik, Solar, freie Schutt- und Felsprops. Platzierung, Höhe und belegte Felder neu berechnet. | Die vorhandenen Missionswracks und fest an den Aufbau gebundenen Gates, Rümpfe, Pads und Geräte. |
| Kestrel, Windbruch und Relaisgrat (benannte Nebenorte) | Separater Außenposten-Katalog mit transformierter Hülle und Zusatzaufzug. | Farm, Templanon, Relaisstation und Labor auf neu zugeschnittenen Bauflächen. Renderer und Registry verwenden jeweils denselben Anker, Maßstab und dieselbe Drehung. Vier geeignete zusätzliche Landedecks. | Die vorhandenen Missionsmarken und Startpads führen weiterhin an ihre bisherigen Positionen. |
| GM01 | Normaler Bodenstart über den eigenen Frontier-Generator. | Türblätter der drei geschlossenen Fassaden auf 2,10 m gebracht. Das seitliche Platzmaß kommt weiter aus dem vorhandenen Grundriss. | Generator, Frachtgruppen, Einrichtung, Wege, Landeflächen und Geländegruppen benötigen eine gemeinsame neue Aufstellung. |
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
| Windbruch · Templanon | (−8, 110) | (−21, 135) |
| Relaisgrat · Shady Research Lab | (84, 42) | (59, 51) |
| Relaisgrat · Relaisstation | (74, 65) | (37, 72) |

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
