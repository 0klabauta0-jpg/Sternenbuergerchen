# Polisar – reguläre Landung auf den Stationsdecks

## Ziel und Ursache

Der Spieler erreicht Polisar und kann ein Deck anklicken. Beim Landebefehl blieb die Cutlass in der Landeauswahl mit „Landeplatz ist noch nicht bereit“. Der aktuelle Main reproduziert den Fehler. Der Stationsdienst verwendet die ausgerichteten Stationsdecks, während der normale Anflug das leere Kartenfeld `pads` liest. Beim Nordwestanflug bindet er den Rumpf mit rund 83,8 Grad statt der Deckausrichtung. Der daraus berechnete Rumpf für Deck 01 ragt über die vorhandenen Bodenzellen.

## Umfang und Besitz

Der gemeinsame Landevertrag liest bei der maßhaltigen Orbitalstation die bestehende Stationsdeck-Geometrie. Auswahl, Punktlandung und Renderer bekommen denselben Deckmittelpunkt. Der vorhandene Transportowner prüft und speichert Position, Profil und Belegung, SimulationRoot bestätigt die Bodenpräsenz. Die Karten- und Spielstanddaten behalten ihre IDs. Ausstieg und Wiederaufstieg nutzen die Deckkante zum Quergang. Die Landesequenz fand dort vor dem Fix auf den beiden M-Decks aus manchen Richtungen keine zusammenhängenden freien Felder für die Besatzung. Shuttles, andere Karten, freie Landeplätze und die Grenzen kleiner Decks behalten ihre bisherigen Verträge.

## Abnahme und Prüfung

Die richtige Cutlass passt mit realer Rumpfmaske auf die drei großen Decks. Deck 01 bleibt beim regulären Klick und Landebefehl in der Deckausrichtung, die Besatzung steht nach der Landung auf tatsächlichen Bodenzellen außerhalb des Rumpfs. Kleine oder belegte Decks werden weiterhin abgelehnt. Die Prüfung umfasst die bestehende Stationsgeometrie, einen echten Kampagnenanflug sowie die benachbarten Standarddecks. Betroffen sind `scripts/mission/field_landing_contract.gd`, `scripts/mission/polisa_station_craft_runtime.gd`, der TacticalController, der Stationsrenderer und die gezielten Kampagnen- und Stationsprüfer.

## Grundlagen

`docs/dev/homebase_direct_dropship_flow_contract.md`, `docs/dev/orbit_quantum_travel_contract.md`, `docs/tasks/KARTEN_ASSET_MASSSTAB_2026_12_03.md`. Der spielerische Abholvorgang nach dem Ausstieg ist ein nachgelagerter eigener Prüffall.

## Stationsmodelle und Ringachse

Die Feldkarte der Kampagne lädt `polisar_field.glb` aus der Blender-Fassung R09. Die Modellgruppen für Decks, langen Quergang und Hub mit Globus, fünf Läden, Achse, Solarflügel und Tanks bleiben zusammen. Die später eingebundenen Tripo-Räume bleiben am Heck sichtbar. Das Menü „Verwaltung“ enthält das funktionale Datenterminal. Der Weg zum frei begehbaren Terminal und die Behandlung in der Krankenstation fehlen weiterhin.

Die Linie zwischen Solarflügeln und Treibstofftanks ist die X-Achse des Stationsmodells. Die neuen Tripo-Ringe sitzen senkrecht auf den beiden vorhandenen Lagern und nutzen die vorhandene Achsmitte und den Radius aus dem Blender-Layout. Streben führen von den Lagern zu den inneren Streben des Tripo-Modells. Die bisherige flache Platzierung entfällt. Begehbare Decks und Laufwege werden weiterhin aus der Stationskarte gelesen. Abnahme im selben Spielwinkel und entlang der Achse.

- Eigene Godot-Achsreferenz, Blender-R09: `docs/qa/polisar_windbruch_gm02_20261114/polisar_nachher_r09/06_kontrolle_entlang_x.jpg`, SHA-256 `9c7086bda80193d1aadad544f26486a25ed8ca67baf2f6e62ef7c7cdaf4d15b2`.
- Modellquelle: `Assets/curated/polisa_raeume_20261201/ring.glb` aus `ae5f84214`, SHA-256 `0d0c38500e706f7e1e578e99bd380bc1092e8e1c88493cff9a2b81ef8ea079b3`.

## Geprüfter Spielweg

- Godot 4.6.2, Forward+/D3D12, 1280 × 720, Kopie eines im Spiel erspielten V4-Checkpoints. Quantenflug, normaler NW-Anflug, Klick auf Deck 01, zentrierter Touchdown, Bodenzustand außerhalb des Rumpfs, Pilot bleibt an Bord. Rucksack gekauft und per Frachtlift geladen. Der Trupp läuft mit dem regulären Aufsitzbefehl zum Schiff, geht an Bord und kehrt bis zum neuen Heimcheckpoint zurück. 36 Prüfungen, 0 Fehler.
- Godot 4.6.2, Forward+/D3D12, 1600 × 900. Vergleich entlang der Querachse in der stationseigenen Prüfkamera. Die Streben schließen in der Mitte an die Lager und außen an das Tripo-Modell an.
- Stationskollision und Ausstieg für alle drei zugelassenen Cutlass-Decks, Ablehnung der vier kleinen Decks und belegter Plätze. Stationstransport 10/0, Shuttle 16/0, Standarddecks und Feldlandungen 127/0.
