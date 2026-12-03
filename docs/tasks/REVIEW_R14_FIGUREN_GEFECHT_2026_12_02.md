# Review R14: Figuren und echter Kampf

## Ziel und Ursache
Auf Arbeitsplan Paket 7/R14 bezogen klaeren, ob die Aktualisierung von Ausruestungs- und Modellschluesseln bei realer Figuren- und Gefechtslast relevant ist, bevor ein Eingriff vorgenommen wird. Gameplayzustand bleibt bei den vorhandenen Runtime- und Datenbesitzern, die Ansicht projiziert ihn nur.

## Umfang und Nichtziele
24 und 96 Figuren stehend und bewegt sowie einen echten Feuerwechsel mit gleicher Kamera, gleichem Seed und gleicher Einheitenzahl untersuchen. Eingabe, KI-/Kampftick, Figurenprojektion, Zeichnen und GPU soweit verfuegbar getrennt erfassen. Keine Grafikqualitaet oder Einheitenzahl reduzieren. Erst bei relevantem Messanteil gezielt invalidieren.

## Grundlagen und aktuelle Codepruefung
Arbeitsplan 02.12.2026 Paket 7/R14, Architektur- und Performance-Regeln; `scripts/terrain/terrain_map_3d_view.gd`, `scripts/tests/task_1188_unit_proxy_dirty_sync.gd`, `scripts/tests/performance_encounter_benchmark_20261113.gd`. `_sync_unit_proxies` baut derzeit fuer jede Figur die Inputsignatur auf; die ausfuehrlichere visuelle Signatur wird bereits nur nach Inputaenderung neu gebaut. Dieser statische Befund belegt keinen relevanten Zeitanteil.

## Akzeptanz und Pruefung
Isolierte Rohmessungen mit Engine, Hardware, Renderer, Aufloesung, Seed, Szenario, Kamera und Samplezahl dokumentieren. p50/p95/p99 und Grenzen getrennter CPU-/GPU-Messungen ausweisen; den Encounter-Lesebenchmark nur als Gleichheitskontrolle nutzen. Gleiches Verhalten fuer Bewegung, sichtbare Kontakte und Treffer sowie sofortiger Ausruestungswechsel. Betroffene Dateien und Vorher-/Nachher-Rohdaten bei Umsetzung nachtragen.

## Status und Risiken
Offen. Kein Messlauf und keine Aenderung. Headless belegt keine GPU- oder dargestellte Bildrate. Messung nur ohne andere Importe oder Benchmarks; existierende Gameplayinvarianten und Datenbesitz nicht veraendern.

## Vorbereitete Projektionssonde
`review_r14_projection_probe.gd` misst mit 24/96 `TestUnit`-Figuren die echte Terrain-Proxy-Synchronisierung und darin die Inputsignatur. Die Bewegung wird durch Positionsaenderungen im Test angeregt; es ist kein echter Gefechts- oder Eingabe-/KI-/GPU-Benchmark. Der Headless-Funktionslauf bei konkurrierender Last lieferte je 120 Proben fuer stehend und bewegt, Exit 0 ohne Fehler-/Warnzeilen (`%TEMP%/sb_r14_projection_smoke2/engine.log`); keine dieser Zeiten ist eine Leistungswertung. Isolierter Renderlauf, echter Kampf und die Entscheidung ueber einen Eingriff bleiben offen.

## Isolierte Ausgangsmessung 02.12.2026
Godot 4.6.2, Windows, Forward+, D3D12, Ryzen 7 7800X3D, RTX 4070 Ti SUPER, Viewport 1280×720; getrennt von anderen Godot-Prozessen/Imports. Pro Fall 120 manuelle Proxy-Sync-Aufrufe nach 20 Aufwaermframes, reale `TestUnit`-Proxys und synthetisch verstellte Positionen. CPU p50/p95/p99 in µs (Sync / davon Inputsignatur): 24 stehend **3121/4406/4901 / 107/174/264**, 24 bewegt **6899/9292/10164 / 100/158/176**, 96 stehend **10410/16213/17961 / 355/571/616**, 96 bewegt **10546/15132/16735 / 355/523/582**. Rohsamples/Kontext `docs/performance/review_20261202/r14_projection_cpu.json`. Die Einzelscope-Instrumentierung hat Messaufwand; die Zeitwerte sind kein Bildraten- oder GPU-Ergebnis, Positionen sind synthetisch und der geordnete Einzellauf kontrolliert keine Laufreihenfolgeeffekte. Ein grosser Anteil der Inputsignatur am Sync ist hier nicht sichtbar; daraus folgt noch keine Aussage ueber echten Kampf. Gefechtssequenz mit Eingabe, KI-/Kampftick, Projektion, Zeichnen und GPU bleibt offen. Kein R14-Produktionsfix ohne entsprechenden Befund.

## Funktionsnachlauf 03.12.2026
Die alte Sonde wurde auf Integrationsstand 045f8c8ce unter gleichzeitiger Godot-Last im getrennten Temp-Profil ausgefuehrt: vier Ergebnisbloecke fuer 24/96 stehende und synthetisch bewegte Testfiguren, Prozesscode 0, keine Fehler- oder Warnzeilen (%TEMP%/sb_r14_current_smoke.log). Dieser Lauf ist ausschliesslich ein Funktionscheck, keine vergleichbare Leistungsmessung. Die urspruenglichen Rohdaten und Sonden sind hier zur Weiterarbeit gesichert; die echte Gefechts- und GPU-Abnahme bleibt offen.
