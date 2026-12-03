# R14: Kamera-Fenster fuer spaetere Gefechtsmessung

## Ziel und Ursache
Die vorbereitete reale Gefechtsprofilsonde vergleicht nur Kamera-Endpunkte. Ein zwischenzeitlicher Schwenk zurueck zum Ausgangspunkt bleibt dadurch unbemerkt. Ein solcher Lauf darf nicht als Messreihe mit fester Kamera gelten.

## Umfang und Nichtziele
Im opt-in Testverifier die Kameraidentitaet und relevanten Projektions-/Posewerte waehrend jedes beobachteten Process-Frames protokollieren und eine Abweichung oder fehlende Kamera fuer das Profilfenster ablehnen. Keine Spiel-/Kamera-/Actorwerte manipulieren, keine Produktionslogik aendern. Das ist eine frameweise Beobachtung, kein Nachweis fuer Render-Subframes oder GPU-Dauer; Instrumentierungsaufwand ist separat auszuweisen.

## Akzeptanz
Ein kleiner Test prueft konstante, zwischenzeitlich geaenderte und zurueckgesetzte sowie verlorene/ersetzte Kamera; keine Zwischenaenderung darf durch gleiche Endpunkte verdeckt werden. Bestehende echte Gefechts-/Profilprobe bleibt funktional; parallel ausgefuehrte Tests sind keine Leistungswerte. 24/96 reale Figuren, genug lange Kampfdauer, native GPU und drei isolierte Wiederholungen bleiben eigene offene Kriterien.

## Dateien und Risiken
Test-only `scripts/tests/review_r14_real_combat_probe.gd`, eigener Kamerabeobachter-/Verifier unter `scripts/tests` und diese Taskdatei. Pro-Frame-Abfragen sind Messaufwand; Kamera-Samples koennen Aenderungen zwischen Process-Frames nicht ausschliessen. Nicht aus einem Profilgate eine Produkt- oder Performancefreigabe ableiten.

## Vorbereitungsstand 03.12.2026
Die opt-in Kamera-Sonde erfasst Identitaet, Transform, Projektion, Bildausschnitt und aktive Kamera an jedem beobachteten Process-Frame. `review_r14_camera_observer_verifier.gd`: 5/0 unter paralleler Last; konstante Kamera, zwischenzeitliches Hin- und Zurueckbewegen, Projektionsaenderung, geloeschte und ersetzte Kamera. `review_r14_real_combat_probe.gd --check-only` geparst. Keine Leistungsmessung. Ein erster echter Profillauf wurde durch eine waehrenddessen vorgenommene Testquellaenderung nicht als quellfester Beleg gewertet; finaler quellfester Funktionslauf folgt. Rohprofil ist kein GPU-Nachweis.
