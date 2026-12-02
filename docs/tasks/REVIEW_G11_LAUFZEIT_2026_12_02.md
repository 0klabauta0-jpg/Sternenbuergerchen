# Review Paket 8: Laufzeit der Truppbefehlsausführung

## Ziel und Ursache
Die bei G11 ausgelagerte Truppausführung unabhängig von der Gesamtlaufzeit eines Verifiers messen. Paket 8 fordert einen eigenständigen Beleg; ein Gesamtprozesswert enthält auch Laden und Aufräumen.

## Umfang und Nichtziele
Die sechs realen Ausführungsschritte des TacticalController bei einem realen TAKE-Befehl der vorhandenen Missions-Testszene mit Uhrzeiten instrumentieren. Der Scope schließt beteiligte Controller ein und misst keine isolierten Dictionaryzugriffe oder gesamte Bild-/GPU-Zeit. Keine Änderung der Spielregeln oder Performanceoptimierung.

## Grundlagen und Akzeptanz
Arbeitsplan vom 02.12.2026 Paket 8, docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_G6_G11_2026_12_01.md, docs/ARCHITECTURE.md. Bestehenden echten Befehlsweg verwenden, erfolgreichen Start und fortschreitende Ticks prüfen, Einzelwerte und Umgebungsbedingungen erfassen. Bei Fremdlast nur funktional auswerten. Vorher/Nachher oder reale Framerate ohne Vergleich nicht behaupten.

## Dateien, Prüfung und Risiken
Testsonde unter scripts/tests, diese Taskdatei; produktiver Controller wird durch eine Testableitung umschlossen und bleibt unverändert. Getrenntes Benutzerprofil. Messung während einzelner Ticks führt Overhead ein; die Szene ist ein begrenztes Testszenario, kein vollständiger Kampf und kein 24-/96-Figuren-Lastnachweis.

