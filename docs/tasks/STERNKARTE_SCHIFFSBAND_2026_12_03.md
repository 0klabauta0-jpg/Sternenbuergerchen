# Sternkarte – Platz für Himmelskörper und kurze Beschriftungen

## Ziel und Ursache

Der Spieler will Körper, Ortsmarken und Namen auf einen Blick zuordnen. Bei 1280 × 720 ließen Systembaum und rechtes Entermesser-Fenster zuletzt nur 490 Pixel für die Karte. Das Anpassen der Treffermindestgrößen hat Überschneidungen reduziert, aber die Körper bleiben in der echten Kampagnenansicht klein.

## Umfang und Besitz

In der Vollbild-Systemansicht wandert dasselbe Schiffs-/Kursfeld als kompaktes Band nach unten. Der Systembaum bleibt links. Auswahl, Kurs, Flugmodus, Treibstoff, Anflug, Ladestatus, Schiffsgruppen und Ortsbesuch verwenden die vorhandenen Controls und Befehlswege. Die lokale OM-Ansicht und die eingebettete Karte behalten ihre bisherigen Bedienbereiche. Die Kartenansicht nutzt die freie Breite für größere, deutlich getrennte Körper/Hexe und nah platzierte Namen. Planetenbahnen um Börner und die einzelnen Mondbahnen um ihre Planeten folgen einer einheitlichen visuellen Hierarchie. Die autoritativen Kataloge, Identitäten, Flugtarife und Saves bleiben bei den Reise- und Kampagnenbesitzern.

## Akzeptanz und Prüfung

Die freie Kartenfläche gewinnt bei 1280 × 720 deutlich an Breite. Das Band und der Systembaum verdecken keinen Karten-Trefferbereich. Auswahl, Start und Abbruch bleiben bedienbar. Neralis, Vesper/Kestrel, Eldaron/Polisar, Mare Nostrum, Blankenstein und seine vier Monde sind in echten Godot-Bildern bei 1280 × 720 und größer lesbar. Die vorhandenen Kartenverifier prüfen Klicks, Zoom, Kurs, Ladefehler und den Wechsel zur lokalen OM-Karte. Reale aktuelle Routenlängen der vier V4-Monde dienen als Vergleich, ohne ihre versionierten Ziele zu verschieben. Auch die 960er-Ansicht prüfen.

## Grundlagen, Dateien und Risiken

`docs/dev/starmap_smart_mobile_contract.md`, `docs/dev/orbit_quantum_travel_contract.md`, `STERNKARTE_DARSTELLUNG_2026_12_03.md`. Betroffen sind `star_map_screen.gd`, `star_map_canvas.gd` und die gezielten Sternkartenverifier. Auf kleinen Fenstern und mit langen Texten muss das Band bedienbar bleiben. Die vorhandene Kampagnenhilfe ist ein eigener Overlaypfad. Neuer Layoutbeleg, menschliche Sichtabnahme und V4-Hauptmenüfreigabe sind eigene Prüfungen.

## Ergänzung zur Beschriftung

Planeten und Monde in Börners V4-System tragen einheitliche graue Namenspillen am eigenen Körperhex. Die Ortsnamen behalten ihre Beschriftung am Punkt auf dem jeweiligen Körper. Die Kennungen und die Rolle als Stern, Planet, Mond oder Station stammen weiterhin aus dem Katalog. Polisar bleibt die orange angedockte Station.

## Umsetzung und Bildnachweis

Das Systemband nutzt die vorhandene Schiffsauswahl, Ansicht, Kursanzeige, Flugmodus, Start und Abbruch. Die lokale OM-Ansicht hängt dieselben Bedienelemente in ihre Seitenspalte zurück. Bei langen Zusatzinformationen kann das Band scrollen. Die UI verändert keine Reisekoordinaten oder gespeicherten Zustände.

V4-Körper sind größer, ihre grauen Pillen sitzen am zugehörigen Hex und die Ortsnamen werden getrennt am jeweiligen Punkt platziert. Aschental, Kestrel und Polisar bekommen Vorrang vor anderen Ortsschildern. Die drei Planetenbahnen um Börner teilen Stil und Perspektive; die einzelnen Mondbahnen treten optisch zurück. Polisar bleibt im orangefarbenen Hex an Eldaron angedockt. Wo in einer sehr engen Ansicht oder beim Schwenken kein Platz bleibt, bleiben einzelne Punkte über Karte und Baum bedienbar, auch wenn ihre Pille ausgeblendet wird.

D3D12/Forward+, RTX 4070 Ti SUPER, echter vertraglich gestarteter experimenteller V4-Kampagnenflow mit unverändertem Ortskatalog. Bei 1280 × 720 hat die freie Karte **792 statt 490 Pixel Breite**, also 302 Pixel mehr. Bei 960 × 540, 1280 × 720 und 1920 × 1080 sind alle neun Körperpillen und die drei wichtigen Ortsschilder sichtbar. Bei 1280 sind ihre Leitlinien rund **31/36/30 Pixel** lang. Alle neun Orbitmittelpunkte in diesen Bildern sind ihrer eigenen ID zugeordnet. Die Einführungshinweise wurden für die Aufnahmen über den vorhandenen Schalter ausgeblendet. Exit 0 ohne Engine-/Skriptfehler, mit zwei bekannten UID-Fallbacks und einer ObjectDB-Warnung beim Beenden des vollständigen Flows. Kein Teardown-Gate. Native Bilder und Rohlog unter `E:/sb-verification-20261203/sb_star_band_final/`. SHA-256 der 1280er-Aufnahme `1c22a443cae9485d1aed2f65982026fe1144c6aa45dec633cf5123b04838a83f`.

Die Routen vom ersten Marker der vier Blankenstein-Monde zum ersten Mare-Nostrum-Marker betragen **128/131/102/118 Hexübergänge** für Asterholm/Dyros/Vada/Tarin. Der V4-Reiseowner verwendet bei demselben Antrieb eine gemeinsame Laufzeitbasis von drei Sekunden. Vada liegt nach Rasterroute näher. Die Darstellung ändert weder die echte Route noch den Katalogfingerprint; eine spätere Verschiebung bestehender Reiseziele braucht einen eigenen Migrationsnachweis.

Verifikation auf dem Kandidaten: O9 zunächst **218/2** für fehlende Breite und fehlendes Band, zuletzt **222/0**. Die zusätzlichen OM-Prüfungen belegen denselben Schiffswähler, den erhaltenen vorgemerkten Kurs und die Rückkehr ins Band. V4 **65/0**, einschließlich aller Körperpillen, räumlich getrennter Klickziele und wichtiger Ortsnamen mit der tatsächlichen Bandbreite. Acht Nachbarprüfungen für Station, Orbit, Doppelklick, Vesper, Hintergrund, Börner, Reiseowner und Kursvorschau ohne Fehler-/Warnzeilen. Die visuelle Zustimmung des Spielers und die V4-Menüfreigabe gehören weiterhin zur eigenen Abnahme.
