# R16: Basislayout vom Personalbesitzer lesen

## Ziel und Ursache
Beim Oeffnen der Basis laedt die Ansicht `BASE_NAV.layout` und verwirft dessen Ergebnis anschliessend, obwohl der bereits konfigurierte Personalbesitzer sein Layout bereitstellt. Der Aufruf liest auf dem Kampagnenpfad zwei grosse JSON-Dateien.

## Umfang und Nichtziele
Den Besitzer zuerst lesen; ohne Besitzer den bestehenden Karten-Fallback beibehalten. Keine neue Layout- oder Gameplay-Wahrheit, keine Aenderung der Navigation, Sicht, Betten, Terminalpositionen oder Darstellungsgeometrie.

## Grundlagen
Arbeitsplan 02.12.2026 Paket 7/R16, `docs/ARCHITECTURE.md`, `scripts/core/base_personnel_runtime.gd` und `scripts/meta/base_interior_navigation.gd`.

## Akzeptanz
Bei echtem Personalbesitzer kein zusaetzlicher `layout`-Aufruf beim Oeffnen; ohne Besitzer unveraenderter Fallback. Layoutdaten, Betten, Terminalpositionen, Terrain-/Sichtgeometrie und Laufweg gegen Vorher vergleichen. Kalte und warme Laeufe mit gleichen Eingaben separat ausweisen.

## Dateien und Pruefung
`scripts/meta/explorable_homebase.gd`, `scripts/meta/base_interior_navigation.gd` (kleiner Lesezaehler), neuer Verifier und diese Datei. Bestehende Basis-/Personalpruefer mit Wegwerfprofil; ausschliesslich isoliert messen.

## Risiken
Der Besitzer liefert gegebenenfalls angepasste Betten-/Gebaudedaten. Dessen Layout nicht durch den statischen Karten-Fallback ueberschreiben; fehlender Besitzer muss weiterhin funktional sein. Keine pauschale FPS-/Sichtfreigabe aus Headless-Assertions ableiten.

## Kandidat und lokale Belege 02.12.2026
- Basis `51295e95b`. Die Ansicht liest zuerst das Snapshot-Layout des vorhandenen Personalbesitzers und kopiert es. Bei fehlendem Layout oder fehlendem Besitzer bleibt `BASE_NAV.layout` der bisherige Rueckfall. Der Kartenaufbau, Registry-Besitz und Laufweg bleiben unveraendert.
- `review_r16_base_layout_verifier`: Vorher **6/1**, nur die Erwartung "keine Layout-JSONs erneut" schlug fehl; nachher **7/0**, Prozess 0. Der Zaehler meldet beim Oeffnen mit echtem Besitzer vorher **2**, nachher **0** Layout-Dateilesungen; ohne Besitzer weiter **2**. Geprueft: Betten, Terminaldaten, identischer Terrainbesitzer und dessen Revision, Sichtwert an einem Terminal und gleicher, nichtleerer Weg zum Bett. Dies sind keine isolierten Laufzeitmessungen und kein Sichtvergleich der gesamten 3D-Geometrie.
- Beide Laeufe meldeten je **74 Fehler-/Leckzeilen**, darunter **7 Skriptfehler**: fehlende SVG-Import-Sidecars verhindern das Vorladen von `inspect.svg` und `orbit_map.svg` in `star_map_navigation_tree.gd:4–5`; dadurch scheitern abhaengige Kompilierung und `new`/`refresh` in `star_map_screen.gd:244,935`. Daneben Modellladefehler sowie ObjectDB-/ein Ressourcenrest. Gleiche Fehlerzahlen vor und nach der Aenderung belegen keine Fehlerfreiheit; dieser Szenentest ist nur ein Teilbeleg.
- Vollprotokolle `%TEMP%/sb_r16_layout_red/engine.log` und `%TEMP%/sb_r16_layout_green/engine.log`. Kalte/warme isolierte Laufzeitmessungen, bestehende Basis-Regressionen und Sichtvergleich bleiben offen.
## Vergleich des Layoutpfads
Im isolierten Profil mit echtem Kampagnen-Personalbesitzer wurde auf Godot 4.6.2/Windows/Ryzen 7 7800X3D kopflos jeweils zehnmal abwechselnd der fruehere Pfad (zwei JSON-Lesungen und danach Uebernahme des Besitzerlayouts) und der heutige Pfad (Besitzerlayout direkt) aufgerufen. Die endgueltigen Layouts waren gleich. Alt in µs: 1414158, 1406620, 1441604, 1502371, 1443378, 1472433, 1412863, 1434904, 1450829, 1440145; neu: 38, 23, 42, 27, 40, 28, 40, 27, 43, 27. Median alt 1.440.874,5 µs, neu 33 µs. Exit 0, zwei bekannte UID-Fallbackwarnungen, keine Script-/ObjectDB-Fehler. Gemessen wurde der Layoutteil, nicht die gesamte Basisoeffnung. Das Betriebssystem-Dateicache wurde nicht geleert; eine echte Kaltmessung ist weiterhin offen. Das ungefilterte Dateilayout unterscheidet sich vom um Kampagnendaten ergaenzten Besitzerlayout; auch der alte Pfad ueberschrieb es anschliessend durch das Besitzerlayout.

## Nachpruefung mit importierten Assets
Auf unveraendertem Commit e4d6837dd in eigenem Checkout und Wegwerfprofil: REVIEW_R16_BASE_LAYOUT 7/0, Prozesscode 0, keine Script-/Enginefehler oder Ressourcenreste. Die beiden bekannten UID-Pfadfallback-Warnungen bleiben. Geprueft wurden die genannten Besitzer-, Betten-, Terminal-, Sicht- und Wegassertions sowie der Fallback; dies ersetzt weder eine echte Kaltmessung noch den gesamten visuellen Vergleich. Ein erster Aufruf mit falsch gesetztem Erwartungspfad wurde vom Profilguard vor der Probe abgelehnt und zaehlt nicht als Testlauf.
