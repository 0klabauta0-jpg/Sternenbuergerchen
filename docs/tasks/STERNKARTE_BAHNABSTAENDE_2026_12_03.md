# Sternkarte – Bahnen, Abstände und Namensposition

## Ziel und Ursache

Mare Nostrum steht in der V4-Übersicht zu nah an Börner. Die Mondbahnen erscheinen dadurch wie Bahnen durch die Sonne. Blankensteins Mondgruppe ist weit gespreizt, während rechts freie Fläche bleibt. Die Körpernamen sollen mittig unter der unteren Hexspitze stehen.

## Umfang und Besitz

Die Sternkartenprojektion von V4 ordnet Börner links unten an, gibt Mare Nostrum deutlich mehr Abstand zum Stern und rückt Blankenstein mit kompakteren Mondbahnen nach rechts. Die Gesamtansicht passt Körper und Namen ein; große Bahnkreise dürfen am Kartenrand angeschnitten werden. Projektion, inverse Mausabbildung, 3D-Körper, Marker und Kurslinien verwenden dieselbe Transformation. Systemkatalog, Quantum, Flugzeiten, gespeicherte Reiseziele und lokale Orbitkarte behalten die vorhandenen Owner.

## Abnahme und Prüfung

Die Mare-Nostrum-Mondbahnen halten Abstand zu Börner. Blankenstein nutzt die rechte Seite und seine vier Monde bleiben separat fokussierbar. Die neun Körpernamen sitzen unter den Hexen, ohne sich gegenseitig oder Ortsschilder zu überdecken. In sehr engen Ausschnitten oder beim Schwenken darf der Name platzbedingt ausweichen. Klicks, Zoom, Hintergrund, normale V2-Ansicht und Save-Identität prüfen. Native Godot-Bilder mit dem echten V4-Kampagnenflow bei 1280 × 720 und größer vergleichen.

## Grundlagen und Risiken

`STERNKARTE_SCHIFFSBAND_2026_12_03.md`, `docs/dev/starmap_smart_mobile_contract.md`, `docs/dev/orbit_quantum_travel_contract.md` und die vorangegangene native 1280er-Aufnahme als Bildreferenz. Betroffen sind die Anzeige und die zugehörigen Sternkartenprüfer. Die enge Ansicht und das Erreichen von Kurs- und Ortsmarkern vor dem Push nachprüfen.

## Umsetzung und Bildnachweis

Die V4-Gesamtansicht verwendet eine umkehrbare Kartenprojektion. Börner sitzt links unten, Mare Nostrum hat Platz für beide Mondbahnen und Blankenstein bildet rechts mit seinen vier Monden eine kompaktere Gruppe. Planeten- und Mondbahnen verwenden dieselbe Perspektive. Die großen Bögen enden an der freien Kartenfläche. Die Segmentgeometrie bleibt bis zum nächsten Kamera-, Ausschnitts- oder Geometriewechsel im bestehenden Cache.

Die neun Planeten- und Mondnamen stehen bei 1280 × 720 und 1920 × 1080 mittig unter der jeweiligen Hexspitze. Bei 960 × 540 sind alle neun Namen sichtbar. Blankenstein, Neralis und Tarin nutzen dort Ersatzpositionen mit Führungslinien. Aschental, Kestrel und Polisar sind in allen drei Aufnahmen lesbar. Ihre Führungslinien messen ungefähr 31/44/22 Pixel bei 1280 und 29/40/21 Pixel bei 960. Die neun Orbitmittelpunkte treffen in allen drei Ansichten ihre jeweilige Orbit-ID. Der unveränderte Reiseowner verwaltet Katalog, Quantum, Flugzeiten und Speicherstände.

Native Godot-4.6.2-Aufnahmen aus dem experimentellen V4-Kampagnenstart unter `E:/sb-verification-20261203/sb_star_orbit_native_release/`. Die Einführungshinweise wurden für die Aufnahme über den vorhandenen Schalter ausgeblendet. Der vollständige Flow meldet die beiden bekannten UID-Fallbacks und eine ObjectDB-Warnung beim Beenden.

Der V4-Sternkartenverifier deckt insbesondere Abstand zur Sonnenscheibe, Bahnzuschnitt, disjunkte Namen, den 960er-Ausschnitt, die Umkehrabbildung und Zoom um den Mauspunkt ab. Die Prüfung umfasst außerdem Orbit- und Stationsklicks sowie die V2-Kompatibilität. Nach Übernahme des aktuellen Remote-Main-Stands liefen elf Prüfer ohne Fehlerzeile. V4 77/0, Systemansicht und Schiffsbänder (O9) 222/0. Das Prüfprotokoll liegt unter `E:/sb-verification-20261203/sb_star_orbit_layout/check-output-integration/`. Eine neue Windows-EXE ist nicht Teil dieses UI-Schritts.
