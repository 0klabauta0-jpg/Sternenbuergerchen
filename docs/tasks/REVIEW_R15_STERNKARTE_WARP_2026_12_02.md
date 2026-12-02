# Review R15: Sternkarte waehrend Warp

## Ziel und Ursache
Arbeitsplan Paket 7/R15: Aufwand des wiederholten Bahnaufbaus waehrend einer echten Warp-Animation messen und nur bei relevantem Gewinn zwischenspeichern. UI bleibt Projektion des bestehenden Reise- und Kartenzustands.

## Umfang und Nichtziele
Identische Kamera, Fenster, Zoom, Animation und reduzierte Bewegung fuer Vergleich und Regression. Kein Verlust von Bahnen, Beschriftungen oder Ueberdeckung; kein verstecktes Abschalten visueller Effekte. Eine moegliche Zwischenspeicherung muss bei Geometrie-, Zoom- und Fensteraenderungen invalidieren und darf keine veralteten Punkte darstellen.

## Grundlagen und Codepruefung
Arbeitsplan 02.12.2026 Paket 7/R15; `scripts/ui/star_map_canvas.gd`, `scripts/ui/star_map_world_view.gd`, vorhandene `star_map_*_verifier`. `_draw_orbit` erzeugt je Zeichenaufruf 193 projizierte Punkte pro Bahn; `_draw` zeichnet diese vor Route und Effekten. Das zeigt Arbeit, jedoch keinen verwertbaren Leistungsgewinn.

## Akzeptanz und Pruefung
Echte Warp-Animation mit identischem Seed, gleicher Kamera, Groesse und Renderer messen, Rohsamples und Hardware ausweisen und den Bahnaufbau separat erfassen. Vorher/nachher dieselben Bahnpunkte sowie Zoom, Resize, Labels, Ueberdeckung und reduzierte Bewegung vergleichen; reale Renderer- und GPU-Grenzen offenlegen. Betroffene Dateien und Belege nachtragen.

## Status und Risiken
Offen. Kein Messlauf und keine Implementierung. Nur isoliert messen; ein Geometrie-Mikrobenchmark alleine belegt keine Bildratenverbesserung. Eine falsche Cacheinvalidierung wuerde Bahnen beim Zoomen oder Verschieben veralten lassen.

## Vorbereitete Messsonde
`review_r15_warp_draw_probe.gd` verwendet den echten Reisebesitzer und eine instrumentierte Ableitung der echten Kartenleinwand. Sie protokolliert je Zeichenlauf die CPU-Dauer fuer gesamtes Zeichnen und Bahnaufrufe und dazu Engine, Grafiktreiber, Anzeige, Hardware, Aufloesung und Rohsamples. Ein Headless-Funktionslauf bei konkurrierender Last lieferte 120 Proben mit sechs Bahnen, Exit 0 ohne Fehler-/Warnzeilen (`%TEMP%/sb_r15_probe_smoke2/engine.log`); die Werte sind keine verwertbare Leistungsmessung. GPU-Zeit ist nicht vorhanden. Isolierter Echt-Renderer-Lauf, geometrische Regression und Entscheidung ueber einen Fix sind offen.

## Isolierte Ausgangsmessung 02.12.2026
Godot 4.6.2, Windows, Forward+, D3D12, Ryzen 7 7800X3D, RTX 4070 Ti SUPER, Viewport 1280×720. Echter Reisebesitzer im Warp nach `glut_1a_orbit`, feste 0,01-s-Fortschrittsschritte, 30 Aufwaermframes; ein separater Lauf ohne parallele Godot-Prozesse/Imports. 240 gemessene Zeichenaufrufe mit sechs Bahnen; CPU-Zeit `draw_usec` p50/p95/p99 **4520/5328/5687 µs**, darin die instrumentierten Bahnaufrufe **1324/1594/1784 µs**. Rohsamples und Kontext `docs/performance/review_20261202/r15_warp_cpu.json`. Die Instrumentierung summiert Aufrufe von `_draw_orbit`; sie misst CPU-Zeichencode, keine GPU-Zeit oder Bildrate und keine vollständige menschliche Bedienung. Ein Lauf belegt noch keine Vorher/Nachher-Aenderung. Ein relevanter Anteil ist beobachtet; ein geometrie- und kameraabhaengiger Cache darf jetzt gegen dieselbe Szene und unveraenderte Punkte geprueft werden.

## Bahncache und Vergleich
Die unveraenderte Bahn wird mit exakten Mittelpunkt-/Radiuswerten und der aktuellen Bildtransformation gecacht; Zoom, Verschiebung und sichtbarer Bereich invalidieren den Cache. Hoechstens 64 Bahnkurven bleiben erhalten. Punktvergleicher Rot 0/1, Gruen 8/0, einschliesslich Transformation, Geometrieaenderung und Cachegrenze. `star_map_camera_verifier` 29/0 und `starmap_smart_mobile_verifier` 146/0 ohne Enginefehler; `star_map_o9_verifier` 218/0 mit ObjectDB- und einer Ressourcenwarnung beim Prozessende.

Isolierter Windows-Forward+-Vergleich mit D3D12 auf derselben RTX 4070 Ti SUPER und demselben realen Reisebesitzer: abwechselnd Basis/Kandidat, dreimal, je 30 Aufwaermframes und 240 erfasste Zeichenaufrufe mit sechs Bahnen. Median CPU-Zeichenzeit je Lauf in µs: Basis **5856/5391/5436**, Kandidat **4158/4148/4208**; davon Bahnaufrufe Basis **1666/1510/1576**, Kandidat **331/327/344**. Alle sechs Prozesse Exit 0 ohne Fehler-/Warnzeilen. Vollstaendige Rohsamples und Hardwarekontext: `docs/performance/review_20261202/r15_orbit_cache_3plus3.json`. Keine Messung der GPU, Bildrate oder menschlichen Bedienung; Scopeinstrumentierung hat eigene Kosten. Die Geometrie wurde exakt numerisch verglichen; ein visueller Bildvergleich steht noch aus. R15 ist bis dahin nicht endabgenommen.
