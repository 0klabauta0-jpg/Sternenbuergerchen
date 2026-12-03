# Spielmaßstab der aktuellen Karten

Die übrige 3D-Ausstattung folgt dem festen Spielhex und der Aschental-Referenz mit 1,1632 Welteinheiten je Meter. Die Importgröße wird pro Familie aus Quelle und Einbaukette geprüft. Bereits kalibrierte Instanzen sowie zellgebundene Böden, Flugprojektion und UI-Größen behalten ihre jeweilige Funktion.

Die Prüfung deckt reguläre Kartenstarts, abgeleitete Hindernisse, Türen, Landeflächen, Editorplatzierung und Save/Load ab. Historische und interne Vergleichskarten bleiben für die vorhandenen Verifier direkt erreichbar und werden als solche im Karteninventar geführt. Der Editor startet mit einer neuen Hexkarte. Fehlgeschlagene Ladevorgänge nutzen ebenfalls eine leere Hexkarte.

Grundlagen sind der [Aschental-Kartenstand](PUMPSTATION_ASCHENTAL_KARTENSTAND_2026_12_03.md), der [Stilguide](../../STILGUIDE.md), der [Hexvertrag](../dev/hex_grid_v1_contract.md), die [produktiven Hexwege](../dev/productive_hex_rollout_contract.md) und der [Geländevertrag](../dev/terrain_truth_visual_audit_contract.md). Hier folgen die Maßketten, Prüfläufe und verbleibenden Ausnahmen.

## Karten und Maßketten

| Karten | Einstieg und Besitzer | Umgestellt oder überprüft | Ausstehend |
| --- | --- | --- | --- |
| Aschental, Kestrel, Windbruch, Relaisgrat (GM02) | Kampagne, Sternkarte und MissionSetup. Gemeinsame Ortsprojektion und vorhandene TerrainRegistry. | Direkt gesetzte Hallen, Wohnmodule, Fracht, Tanks, Kisten, Fässer, Technik, Solar, freie Schutt- und Felsprops. Platzierung, Höhe und belegte Felder neu berechnet. | Die vorhandenen Missionswracks und fest an den Aufbau gebundenen Gates, Rümpfe, Pads und Geräte. |
| Kestrel, Windbruch und Relaisgrat (benannte Nebenorte) | Separater Außenposten-Katalog mit transformierter Hülle und Zusatzaufzug. | Bestehende Hüllen, Aufzüge und Padflächen werden beim Setzen der neuen Ortsprops freigehalten. | Farm, Labor, Templanon und deren gekoppelte Technik und Pod. Die Laborhülle würde im Zielmaß 23,264 × 23,264 Welteinheiten belegen. Die untersuchte Umgebung der alten Marke bot dafür keine zulässige ebene Fläche. |
| GM01 | Normaler Bodenstart über den eigenen Frontier-Generator. | Türblätter der drei geschlossenen Fassaden auf 2,10 m gebracht. Das seitliche Platzmaß kommt weiter aus dem vorhandenen Grundriss. | Generator, Frachtgruppen, Einrichtung, Wege, Landeflächen und Geländegruppen benötigen eine gemeinsame neue Aufstellung. |
| Heimatbasis (Start, Außenkarte, Feinnavigation) | Basisstart, ExplorableHomebase, BaseInteriorNavigation. | Der integrierte Produktionslauf erfasst alle drei Kartenquellen. | Komplette Basisgeometrie samt Betten, Eingängen, Schiffen und Auflagehöhen gehört zusammen. |
| Polisa, Distress-Orbit | Kampagnen-Ortsinstanz und kontinuierliche Flugprojektion. | Produktiver Ressourcenstart erfasst. | Physisches Maß von Polisa-Gängen, Andock- und Übergabeankern. Die entkoppelte Flug-/UI-Darstellung nutzt ihre jeweilige Projektion. |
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
