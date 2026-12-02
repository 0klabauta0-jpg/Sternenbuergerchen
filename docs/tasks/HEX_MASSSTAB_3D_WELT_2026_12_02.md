# Zusatzaufgabe für den Arbeitsplan · 3D-Maßstab am festen Spielhex

**Geplant am 2. Dezember 2026.** Die Umsetzung beginnt bei den Größenkatalogen und der 3D-Darstellung. Die Kartenautoren prüfen anschließend Platzierung und begehbare Flächen. Als erster spielbarer Ausschnitt eignet sich ein Außenposten mit Eingang, zwei Figuren, Weg und benachbarter Felsdeckung.

## Ziel und Anlass

Eine ausgerüstete Person steht glaubwürdig auf einem logischen Hex. Zwei Figuren auf Nachbarfeldern können nebeneinander stehen und durch einen für eine Person vorgesehenen Eingang gehen. Das logische Spielraster bleibt die Bezugsgröße. Die Kalibrierung beginnt bei Figur und Tür, danach folgen das zugehörige Gebäude, seine Anschlüsse, Ausrüstung und Deckung.

In der Pumpstationsstudie war ein altes Laborhex 3,97 m von Spitze zu gegenüberliegender Spitze breit. Die beiden aktuellen Rüstungsmodelle maßen in der Ruhepose rund 1,73–1,75 m Höhe und 0,44–0,59 m Breite. Ein Laborhex mit 1,00 m zwischen den Spitzen und 0,866 m zwischen gegenüberliegenden Seiten ergab das gewünschte Größenbild. Diese Werte dienen als Vergleichsfoto für das Verhältnis. Der Umrechnungsfaktor für eine echte Karte ergibt sich aus deren Zellmaß und der dort tatsächlich importierten Figur.

## Erste Probe am Homepod

**Gewählter Stand.** Figuren und Homepod verwenden jeweils Faktor 3,97077 auf den bisherigen Einsatzmaßstab. Die F6-Szene lädt die [Modellrevision mit höherer Tür](../../art/homepod_massprobe/homepod_tuer_210.glb). Das Türblatt, die Zarge und die kleine Abdeckung über dem Eingang wurden an die nötige Höhe angepasst. Innenboden, Treppe, Gebäudefläche und Türbreite entsprechen der proportionalen Variante. Der [Geometrieexport](../../scripts/tests/homepod_massprobe/bake_entrance.py) erzeugt die Revision aus dem geschlossenen Original. SHA-256 des Exports: `63fd39198398a169c7b4a3065f3ebf4d5201a826cc530b5d005fc21701e506ee`.

Die native Godot-Aufnahme misst die Unterseite des Türsturzes mit einem senkrechten Strahl an den importierten Dreiecken in der Mitte des Rahmens. Über dem Innenboden liegen 2,10 m freie Höhe. Die mittlere Rüstung hat im gezeigten Stand 32 cm Kopffreiheit, die leichte 34 cm (auf ganze Zentimeter gerundet). Der Grundriss der Modellrevision verwendet dieselben registrierten Wand-, Innen- und Türfelder wie der ursprüngliche Homepod. Die Messwerte in der folgenden Tabelle dokumentieren die beiden vorausgegangenen Versuche.

Im Projekt die [Homepod-Szene](../../scenes/tests/homepod_massprobe/Homepod.tscn) mit F6 öffnen. Taste 1 zeigt das Gebäude im taktischen Winkel bei Kameragröße 22, Taste 2 den Eingang orthogonal von vorn und Taste 3 die beiden Standfelder vom Spielwinkel aus der Nähe. Der Startparameter `-- --proportional` zeigt den Vergleich mit gleichmäßig skaliertem Gebäude. Beide Varianten verwenden den geschlossenen Schutzraum aus `fortified_outpost.json`, die Einsatz-Proxys der leichten und mittleren Tripo-Rüstung sowie die bestehende Grundriss- und Weglogik auf einem flachen Kartenausschnitt.

Der Abstand der Feldmitten beträgt 1,000 Welteinheiten. Für die Probe entspricht der Spitzenabstand von 1,1547 Welteinheiten einem Meter. Daraus folgt für beide Figuren der Faktor 3,97077 auf den bisherigen Einsatzmaßstab. Die beiden Standfelder (27,26) und (28,26) teilen eine Kante. Gemessen an den verformten Körpervertices der gezeigten Idle-Pose sind die Rüstungen 0,73 und 0,76 Welteinheiten breit, die Stiefel stehen auf der Bodenebene.

| Variante | Faktor auf den Einsatz-Homepod | Höhe bis zum inneren Sturz über Innenboden | Innenbreite des Rahmens | Platz über dem Helm |
| --- | ---: | ---: | ---: | ---: |
| Figur und Gebäude gleich vergrößert | 3,97 | ca. 1,38 m | ca. 1,18 m | 39–40 cm fehlen |
| Ganzen Homepod auf die Türhöhe bemessen | 6,04 | ca. 2,10 m | ca. 1,80 m | 32–33 cm frei |

Die Rahmenmaße sind aus der geschlossenen Modellgeometrie abgeschätzt. Im lokalen Modell liegt die innere Sturzunterkante bei y ≈ 0,184, der Boden bei 0,066 und die lichte Breite bei etwa 0,101. Die gerenderten Idle-Höhen der Figuren wurden von der belasteten Sohle bis zum Helm bestimmt. In der zweiten Variante wächst der gesamte Gebäudegrundriss gegenüber der ersten in Länge und Breite um 52 Prozent. Die visuelle Entscheidung über diesen Grundriss ist offen.

Der [Türprüfer](../../scripts/tests/homepod_massprobe/verify_homepod.gd) prüft in Godot 4.6.2 pro Variante sechs Bedingungen, einschließlich Weg durch das Türfeld (28,24) und gesperrter Wandfelder. Das Türblatt im Einsatzmodell ist statisch geschlossen. Die Wegprüfung gilt für die registrierten Hexzellen. Die Probe ändert die einzelnen Einsatzkarten und den globalen Figurenkatalog erst bei einer späteren Übernahme. Spielstände und Durchschreit-Animation gehören zur späteren Integration.

**Geprüfte Modellquellen, SHA-256**

- Einsatz-Homepod `basis_home_pod_4k_01_geschlossen.glb` · `431f7ebccd48ba662930eb47e98b992dcacbe7777e1cdabd8706db2668460c76`
- Mittlere Rüstung `soldat_medium_01.glb` · `3e3582b7e4c44a3d08680683df235fd7d1c05de686d1104ecb83b7993d23a8e7`
- Leichte Rüstung `soldat_light_01.glb` · `9c321fe2b85b11349cdb3cd81b389033183d920ce1e4e86a71762f462db0b132`

## Maßstabsprobe der ganzen Pumpstation

Die [Pumpstationsszene](../../scenes/tests/pumpstation_massprobe/Pumpstation.tscn) startet mit F6. Taste 1 zeigt die vollständige Anlage im taktischen Startwinkel. Taste 2 zoomt bei gleichem Fokus eine Mausradstufe hinaus. Bei 1920 × 1080 betragen die orthografischen Kameragrößen 27,94 und 33,52. Der Ausschnitt berücksichtigt auch Antenne und Ansaugfundament.

Der Homepod verwendet die gewählte Modellrevision. Die native Strahlmessung ergibt 2,100 m vom Innenboden bis zur Zarge. Zwei aktuelle Tripo-Einsatzfiguren stehen auf den axialen Nachbarfeldern (−17,6) und (−16,6), je eine weitere an der geöffneten Pumpenkammer und der Ansaugung. Raster und Einsatz-Proxys beziehen das Zellmaß aus dem Spiel. Die in Metern gebaute Labortechnik und die Landschaft werden gemeinsam in diese Welteinheiten umgerechnet. Die gegenüberliegenden Hexspitzen entsprechen einem Meter.

Die beiden Pumpen liegen rund 84 cm hinter der Werkstattfront. An der exportierten Rohrgeometrie treffen zwölf über den Werkstattflansch verteilte Proben die Durchführung mit rund 0,1 mm Abstand. Die Rohrenden reichen 28 und 35 cm in den Puffertank sowie 34 cm in den Ansaugstutzen. Die Befunde beschreiben die sichtbare Geometrie. Rohrbetrieb und Missionsablauf sind eigene Spielsysteme.

Die Vorlage liegt im lokalen Grafikpaket `Frontier-Labor-20261202/Pumpstation/Stilbild/Station.tscn`. Die gebündelten Szenen für Technik, Gelände und Licht sind im Projekt unter [art/pumpstation_massprobe](../../art/pumpstation_massprobe) enthalten. Der Homepod, seine Stufen und die Einsatzfiguren stammen aus dem Spielprojekt. Die Wohnsohle folgt der Außenwand und springt nur an der Treppe vor. Der Flutlichtmast steht seitlich des Eingangs.

| Gebündelte Szene | SHA-256 |
| --- | --- |
| technik.scn | `b6fd3594be205b687bde13a65b079d614b9d3582cb6891d4b8d3b605e3e28bbe` |
| landschaft.scn | `9db9bab9ee463b61944d024b435081a7f28be8d81a02c13525881debf0a300f0` |
| licht.scn | `d5b3bec9f7cba8b22d18c6cd7a3b7bb14f5681ec76248606baf6afb9bc44f0a7` |

## Umsetzung im Folgeauftrag

1. **Ausgangszustand erfassen.** Im Außenposten, auf einem offenen Einsatzfeld und in der begehbaren Heimatbasis jeweils Zellabstand, Figur in Idle samt Rüstung, Türöffnung und Deckung in derselben Welt messen. Bei einem regulären Hex beträgt der Abstand gegenüberliegender Spitzen das Doppelte des Radius. Der Abstand benachbarter Mittelpunkte entspricht der Breite zwischen flachen Seiten. Den verwendeten Wert und Modellpfad je Szene festhalten.
2. **Eine Familie kalibrieren.** Ein Zielverhältnis aus Figur, einem festen Hex und einer tatsächlich durchschreitbaren Tür herstellen. Den abgeleiteten Maßstab einmal beim zuständigen Katalog oder Import anwenden. Türschwelle, Rig, Laufstrecke je Schritt, Handgerät und Deckungshöhe vergleichen. Polisar-Gang, Pumpe, Tank und Rohranschluss übernehmen denselben physischen Bezugsmaßstab wie ihr Gebäudemodul.
3. **Kartenplatzierung berücksichtigen.** Ein größer dargestelltes Gebäude braucht auf bestehenden Karten möglicherweise mehr Zellen. Sichtbare Wände, Öffnungen und Stufen mit ihrem tatsächlich registrierten Grundriss, der begehbaren Tür und den Blockerzellen abgleichen. Nur erforderliche Platzierungskorrekturen am Kartenbesitzer vornehmen. Einzelbelegung und Wegreservierung am zuständigen Simulationspfad prüfen.
4. **In beiden Kameradistanzen abnehmen.** Vorher und nachher dieselben Figuren aus dem normalen Startwinkel und nach zwei Mausradstufen aufnehmen. Eine Nahaufnahme ergänzt die Fußpositionen auf zwei Nachbarfeldern und die Passage durch den Eingang.

## Akzeptanz und Prüfung

- Zwei Soldaten erhalten verschiedene benachbarte Standfelder. Ein Befehl für beide auf dieselbe belegte Zelle folgt der gemeinsamen Reservierungsregel. Füße, Auswahl und angewähltes Feld stimmen überein.
- Eine Figur geht aus dem Gebäude über die Schwelle zur vorgesehenen Deckung. Die angezeigte Öffnung ist begehbar, die sichtbare Wand blockiert. Die Deckungsanzeige und die Sichtlinie entsprechen den dort hinterlegten Kartenfakten.
- Einen bestehenden Spielstand in einer Kopie laden. Distanz in Zellen, zulässige Wege und Reservierungen sowie beide Platzierungen vor und nach erneutem Laden vergleichen. Startkamera und Zoom zeigen Station, Trupp und Zugang.
- Passende vorhandene Verifier für [Hexgeometrie und Navigation](../../scripts/tests/frontier_hex_foundation_verifier.gd), [Standplätze](../../scripts/tests/hex_admission_slots_verifier.gd), [Türprüfung](../../scripts/tests/hex_door_guard_verifier.gd) und [Gebäudegröße im Editor](../../scripts/tests/editor_building_scale_verifier.gd) mit den szenischen Prüfungen kombinieren.

## Umfang, Zuständigkeit und Risiken

Für die erste Messung sind der [Figurenkatalog](../../data/visual/personnel_tripo_soldiers.json), die [3D-Kartenansicht](../../scripts/terrain/terrain_map_3d_view.gd), die Objektdefinitionen der gewählten Karte und der [Hex-Vertrag](../dev/hex_grid_v1_contract.md) relevant. Die Karten- und Simulationsbesitzer führen Zellen, Wege und Belegung. Die Darstellung liest diese über die vorhandenen Verträge. Änderungen der Gridtopologie, der Entfernungsmetrik, der Save-Koordinaten oder der KI-Berechnung liegen außerhalb dieses Auftrags. Hauptgefahren sind mehrfach angewandte Skalierung, versetzte Türöffnungen und Deckungsmodelle, die über ihre registrierten Zellen ragen. Der Umsetzungszweig dokumentiert je Szenenfamilie den gemessenen Bezugswert. [Geländevertrag](../dev/terrain_truth_visual_audit_contract.md) · [Stilguide](../../STILGUIDE.md)
