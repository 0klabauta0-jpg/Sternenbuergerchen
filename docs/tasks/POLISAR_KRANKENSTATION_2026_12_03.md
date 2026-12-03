# Polisar: Begehbare Krankenstation

## Ziel

Eine verwundete Person vom Landedeck über den Stationsgang und eine offene Tür in die Krankenstation bringen und dort behandeln. Die Krankenstation bietet den vorhandenen Stationsbesuchen einen verständlichen Geh- und Behandlungsbefehl.

## Umfang und Zuständigkeit

Der östliche Flügel verbindet den vorhandenen Quergang mit der Tripo-Krankenstation. Die Stationskarte besitzt begehbare Flächen, Wände und Behandlungspunkt. SimulationRoot und der bestehende medizinische Zustandsbesitz autorisieren die Versorgung am realen Ort. Der taktische Sanitäter, die Versorgung an der Heimatbasis und ältere Spielstände verwenden weiter ihre bestehenden Wege. Eine eigenständige Trage- oder Intensivstationssimulation gehört nicht zu diesem Task.

## Abnahme

- Verwundete Besatzungsmitglieder des ausgewählten Schiffs erreichen das Behandlungsfeld über Gang und Tür. Wände sperren Bewegung und Sicht.
- Außerhalb der Krankenstation wird die Behandlung abgewiesen. Am Behandlungsplatz aktualisiert sie die echte Gesundheit. Das Personalmenü spiegelt den Zustand. Gesunde oder fremde Personen erhalten keine Behandlung.
- Nativer Kampagnenlauf von Landung, Verwundung und Weg bis zur Behandlung. Verwaltungsweg und historische Karten-Fingerprints werden erneut geprüft.

Betroffen sind Stationslayout, Blender-/Tripo-Ressourcen, Kartenhistorie, Stationsbedienung und vorhandene medizinische Laufzeit. Grundlage sind `docs/dev/campaign_casualty_retreat_contract.md`, `docs/dev/hex_grid_v1_contract.md`, `docs/dev/graphics_reference_revision_contract.md` und `docs/tasks/POLISAR_VERWALTUNG_TERMINAL_2026_12_03.md`.

## Maßstab und Stationsaufbau

Die Chats „Performance und Grafikstil prüfen“ und „Pumpstation in Einsatzkarte integrieren“ bestätigen den Versuchsmaßstab 3,97 und den Produktionsfaktor 4,00 für Figuren auf dem festen Einsatzhex. Der Polisar-Lauf misst für die tatsächliche Tripo-Figur 2,094 Welteinheiten beziehungsweise 1,80 m. Die bei der älteren Aufnahme am Datenterminal verwendete Tripo-Arbeitsplatte lag bei etwa 1,72 m. Der neue Terminaltisch hat 0,81 m Höhe, der Monitor reicht bis 1,37 m. Bei 73 beobachteten Schritten zeigte die alte Figur in Laufrichtung und am Terminal zum Tisch.

Die Krankenstation nutzt den östlichen Gang. Der Raum ist rund 10 Prozent breiter als der erste Einbau. Seine offene Tripo-Hülle enthält zwei Betten von 2,15 m Länge, Schränke und einen freien Mittelgang. Der neue Verwaltungstisch und die Klinikmöbel verwenden im selben Blender-Aufbau das Spielmaß 1,1632 Welteinheiten/m. Die begehbaren Türen beider Räume messen 2,10 m lichte Höhe. Tile-Blocker für die Einrichtung kommen aus denselben Grundrissen wie deren Modellabmessungen.

Die neue Szene nutzt `layout_clinic.json`, `polisar_clinic.blend`, `krankenstation_begehbar.blend` und `verwaltung_spielmass.blend` unter `art/polisar_r09_20261114`. Für Wiederaufbau die Schalter `SB_POLISA_FIELD_SCALE=1`, `SB_POLISA_ADMINISTRATION=1` und `SB_POLISA_CLINIC=1` setzen. `author_layout.py` und `build_candidate.py` wie bei der Verwaltung ausführen. `SB_POLISA_ADOPT_FIELD=1` schreibt die Produktionskarte. Mit Blender im Hintergrund `build_station.py` sowie `build_administration_room.py` mit `-- --clinic` beziehungsweise `-- --administration-fitout` ausführen.

Eigene Modellvorschau, Original und Spielimporte:

- `art/editor_polisa_20261201/vorschau_polisa_krankenstation.png` · SHA-256 `24eaafd4a4a801f7f74705fe1d3d1e2c64e6689e2c91ec81d19637d8c54f7d77`
- `Assets/curated/polisa_raeume_20261201/krankenstation.glb` · SHA-256 `d208d67772c7e95d044f81e8a7d95103c7bd36849513264cbb19a0aee1c87d15`
- `Assets/curated/polisa_raeume_20261201/krankenstation_begehbar.glb` · SHA-256 `2e15021d454717d3445f263d8fe91ab95da488d48b35e19540e7aa9d121ddcc0`
- `Assets/curated/polisa_raeume_20261201/verwaltung_spielmass.glb` · SHA-256 `49babb14a14b39a2d53df59c4f7375c20e7b254e34be002a65b4708fb7655b05`

## Prüfung

- 4.068 begehbare Hexfelder bilden einen zusammenhängenden Stationsboden. Türöffnungen, die sieben Decks sowie Verwaltungs- und Klinikmarken bestehen den Layoutcheck. Die beiden bearbeiteten Raummodelle bestehen die Blender-Assetprüfung ohne Fehler. UV-Nähte und einzelne verdeckte, rückseitig aufeinanderliegende Scanflächen wurden übernommen.
- Der native D3D12-Spieltest besteht 50 Prüfungen. Im isolierten Spielprofil verursacht die normale Schadensverarbeitung eine kontrollierte, gehfähige Verletzung (80/100 LP). Der Behandlungsversuch am Landedeck ist gesperrt. Die betroffene Person geht über 136 beobachtete Simulationshexes durch Ostgang und Tür. Die Behandlung hebt die tatsächliche Gesundheit auf 100/100. Gesunde und fremde Einheiten werden abgewiesen. Liegende und bewusstlose Einheiten gehören zur bestehenden Sanitätermechanik.
- Der Verwaltungsupload, Landedecks, Bodenausstieg, Stationsshuttle und Rekrutierung wurden separat erneut geprüft. Drei historische Polisar-Fingerprints stellen ihre jeweilige alte Karte und Szene wieder her. Der native Kliniktest endet nach der Behandlung. Der Transport einer bereits im Kader als verwundet gespeicherten Person ist separat zu prüfen. Laufende ältere Stationsbesuche können so auf ihrem bisherigen Kartenstand fortgesetzt werden.
