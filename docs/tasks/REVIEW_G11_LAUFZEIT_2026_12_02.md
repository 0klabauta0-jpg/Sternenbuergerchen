# Review Paket 8: Laufzeit der Truppbefehlsausführung

## Ziel und Ursache
Die bei G11 ausgelagerte Truppausführung unabhängig von der Gesamtlaufzeit eines Verifiers messen. Paket 8 fordert einen eigenständigen Beleg; ein Gesamtprozesswert enthält auch Laden und Aufräumen.

## Umfang und Nichtziele
Die sechs realen Ausführungsschritte des TacticalController bei einem realen TAKE-Befehl der vorhandenen Missions-Testszene mit Uhrzeiten instrumentieren. Der Scope schließt beteiligte Controller ein und misst keine isolierten Dictionaryzugriffe oder gesamte Bild-/GPU-Zeit. Keine Änderung der Spielregeln oder Performanceoptimierung.

## Grundlagen und Akzeptanz
Arbeitsplan vom 02.12.2026 Paket 8, docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_G6_G11_2026_12_01.md, docs/ARCHITECTURE.md. Bestehenden echten Befehlsweg verwenden, erfolgreichen Start und fortschreitende Ticks prüfen, Einzelwerte und Umgebungsbedingungen erfassen. Bei Fremdlast nur funktional auswerten. Vorher/Nachher oder reale Framerate ohne Vergleich nicht behaupten.

## Dateien, Prüfung und Risiken
Testsonde unter scripts/tests, diese Taskdatei; produktiver Controller wird durch eine Testableitung umschlossen und bleibt unverändert. Getrenntes Benutzerprofil. Messung während einzelner Ticks führt Overhead ein; die Szene ist ein begrenztes Testszenario, kein vollständiger Kampf und kein 24-/96-Figuren-Lastnachweis.

## Drei funktionale Zeitläufe am aktiven TAKE-Befehl
Godot 4.6.2 Windows, Ryzen 7 7800X3D, Headless; drei frische Prozesse in isoliertem Profil. Die echte mission_reactivity_test-Szene startet den TAKE-Befehl für fünf eigene und zwei gegnerische Figuren; 300 manuell ausgelöste Simulationsticks pro Lauf, Befehl in allen 300 Ticks aktiv. Die Testableitung misst um den unveränderten Aufruf der sechs Ausführungsschritte herum und schließt deren Controllerarbeit ein. Median / p95 / Maximum in Mikrosekunden: 1737,5 / 2418 / 3382; 1576 / 2226 / 2990; 1744 / 2244 / 3102. Alle drei Ausgaben PASS, keine ERROR-/WARNING-Zeile. Rohwerte `docs/qa/review_g11_20261202/run1.log` bis `run3.log`.

Vor und nach der Serie war in der Prozessliste kein anderer Godot sichtbar, zwischen den Läufen wurde nicht überwacht; kurze Fremdprozesse und sonstige Systemlast sind daher nicht ausgeschlossen. Reihenfolge unverändert, erste Ticks enthalten Warmlauf. Dies ist ein aktueller Teilpfad auf einer kleinen Testszene, einschließlich Zeitmessungs- und Testableitungsaufwand; er isoliert weder den reinen G11-Dictionaryzugriff noch zeigt er GPU, Eingabe, vollständige Framezeit, einen Echtkampf oder einen Vorher/Nachher-Effekt.
