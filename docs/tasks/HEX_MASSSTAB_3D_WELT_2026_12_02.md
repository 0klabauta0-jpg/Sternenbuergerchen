# Zusatzaufgabe für den Arbeitsplan · 3D-Maßstab am festen Spielhex

**Geplant am 2. Dezember 2026.** Die Umsetzung beginnt bei den Größenkatalogen und der 3D-Darstellung. Die Kartenautoren prüfen anschließend Platzierung und begehbare Flächen. Als erster spielbarer Ausschnitt eignet sich ein Außenposten mit Eingang, zwei Figuren, Weg und benachbarter Felsdeckung.

## Ziel und Anlass

Eine ausgerüstete Person steht glaubwürdig auf einem logischen Hex. Zwei Figuren auf Nachbarfeldern können nebeneinander stehen und durch einen für eine Person vorgesehenen Eingang gehen. Das logische Spielraster bleibt die Bezugsgröße. Die Kalibrierung beginnt bei Figur und Tür, danach folgen das zugehörige Gebäude, seine Anschlüsse, Ausrüstung und Deckung.

In der Pumpstationsstudie war ein altes Laborhex 3,97 m von Spitze zu gegenüberliegender Spitze breit. Die beiden aktuellen Rüstungsmodelle maßen in der Ruhepose rund 1,73–1,75 m Höhe und 0,44–0,59 m Breite. Ein Laborhex mit 1,00 m zwischen den Spitzen und 0,866 m zwischen gegenüberliegenden Seiten ergab das gewünschte Größenbild. Diese Werte dienen als Vergleichsfoto für das Verhältnis. Der Umrechnungsfaktor für eine echte Karte ergibt sich aus deren Zellmaß und der dort tatsächlich importierten Figur.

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
