# Review Paket 8: Windows-Export und vertrauenswuerdige Pruefer

## Ziel / Ursache
Ein frischer Checkout braucht einen reproduzierbaren Windows-Export. Das bisherige Exportskript erwartet die ignorierte lokale `export_presets.cfg`; eine versionierte Vorlage fehlt. Native Navigation und Enginefehler muessen im Paket- und Pruefnachweis gesondert sichtbar sein.

## Umfang / Nichtziele
Portable Vorlage und Generator ohne Ueberschreiben bestehender lokaler Konfiguration, Verwendung durch den vorhandenen Exportworkflow dokumentieren. Weitere Paket-8-Arbeiten: DLL-/Backend-Startcheck, TASK_222 ohne ignorierte Fehler, Teardown-/Timeoutdiagnose und G11-Einzelmessung. Keine Releasefreigabe allein aufgrund eines erfolgreichen Exports.

## Grundlagen
Arbeitsplan vom 02.12.2026 Paket 8, `data/export_runtime_package_contract.json`, `scripts/tools/export_runtime_release.ps1`, `docs/tasks/TASK_222_performance_regression_gate_and_manual_profile_checklist.md`.

## Akzeptanz
Frischer Checkout und leerer Importcache: exportieren, Commit und PCK-Hash, Hauptmenue und erste Mission im Paket pruefen. Ohne Navigations-DLL muss Startcheck fehlschlagen. Prozesscode, Assertions und Enginefehler getrennt; Teardown und drei fruehere Haenger einzeln klaeren. Kein Ueberschreiben lokaler Presets.

## Dateien / Risiken / lokale Pruefung
Versionierte Vorlagendatei, Generator und Test unter `scripts/tools/` bzw. `scripts/tests/`. Generator mit leerem Ziel und existierender Datei testen; Export mit Godot 4.6.2 in separatem Checkout und Wegwerfprofil. Neue native Speicher-DLL aus Paket 3b braucht bei Integration dieselbe Paketpruefung.

## Zwischenstand
`scripts/tools/generate_windows_export_preset.ps1` erstellt die ignorierte lokale `export_presets.cfg` aus der versionierten Windows-Vorlage ausschliesslich, wenn die Zieldatei noch nicht existiert. Danach kann der bestehende `export_runtime_release.ps1` die versionierten Filter und den Ausgabepfad aus dem Exportvertrag anwenden. Der Generator-Test prueft Erstellung, notwendige Einstellungen und Byte-Erhalt eines vorhandenen Presets; vor Generator rot, danach `WINDOWS_PRESET_GENERATOR PASS`. Der bestehende Workflow mit `-SkipExport` hat die erzeugte Vorlage geladen, temporaer angepasst und wiederhergestellt.

Der tatsaechliche Export mit leerem Importcache, Starttest mit/ohne Navigation und alle weiteren Paket-8-Abnahmen sind noch offen. Die Vorlage ist bis zum echten Export kein nachgewiesenes Releasepaket.

## TASK-222-Fehlerdiagnose
Der Wrapper wertet Exitcode, Assertions, Enginefehler, Erfolgssignal und Leaks getrennt aus. Zuvor uebersah er Enginefehler bei Exit 0; unter Windows PowerShell 5 brach native stderr vor der Auswertung ab. Der Fake-Prozess-Test war fuer Enginefehler, stderr und leere Assertion-Suite rot und ist nun gruen.

Der echte Lauf meldete zuvor 82/0 Assertions, aber ObjectDB- und Ressourcenreste. Der Verbose-Lauf identifizierte zwei Tweens und `res://scripts/ui/ui_motion.gd`: Der Tween-Abschlusscallback hielt den Tween selbst fest. Ein gezielter Freigabetest war vor dem Fix rot und meldete Leak/Ressourcenrest, nach Umstellung auf schwache Referenzen gruen ohne diese Meldungen. Bestehender `ui_motion_verifier`: **65/0**. Offizieller `run_task_222_performance_gate.ps1`: **82/0**, Prozesscode 0, 0 Enginefehler, 0 Leakwarnungen und Erfolgssignal vorhanden. Zwei bekannte UID-Pfadfallback-Warnungen bleiben; sie sind keine Enginefehler oder Leakmeldungen. Das ist die TASK-222-Gate-Pruefung, keine allgemeine Freigabe aller anderen Pruefer oder des Windows-Pakets.

## Navigations-Startcheck (Zwischenstand)
Der Startcheck verlangt die externe `native_navigation.windows.template_release.x86_64.dll` und startet anschliessend die gepackte Konsolen-EXE in einem frischen temporaeren Profil. Der kurze Verifier baut ein Hexfeld und fuehrt ueber den produktiven `NativeNavigation`-Adapter eine Wegsuche aus; ausschliesslich ein erfolgreiches Ergebnis mit Backend `native` gilt. Prozesscode, Assertion-Zaehler und Enginefehler werden getrennt im Manifest ausgegeben; Timeout, fehlendes Erfolgssignal oder Fallback sind Fehler. TASK_1073: 15/0, darunter fehlende DLL und ungueltiger Pruefprozess; lokaler echter Adapter: 1/0, Backend native. Die Pruefung aus einem echten exportierten Paket mit und ohne DLL steht noch aus. Der Check startet dafuer einen isolierten Prozess, veraendert aber kein Spielerprofil.

## Export-Startpruefung
Der Paketpruefer wird explizit ueber ein User-Argument im Hauptmenue vor dessen Initialisierung ausgefuehrt. Ein Timeout beendet ausschliesslich den eigenen gestarteten Prozessbaum. Die Paketpruefung auf diesem Integrationsstand bleibt bis zum Export offen.

## Speicher-DLL im Startcheck
Der Paketstartcheck erfasst auch die native Speicherkomponente. Ein Export und die Gegenprobe auf diesem Integrationsstand sind noch offen.

## Kampagnencheckpoint-Integration
Die Kampagnen- und Active-Checkpointbesitzer verwenden den atomaren Dateiaustausch und Versionspruefung; die spezifischen Sperr-, Fehler- und Restarttests sind auf diesem Integrationsstand nachzuholen. Der naechste Paketexport muss die Speicher-DLL erneut enthalten.

## Verzoegerte Sitzanimation
Ein bereits freigegebenes Sitz-Control kann bei einem aufgeschobenen Aufruf einen Argument-Konvertierungsfehler ausloesen. Der Einstieg nimmt den Wert nun ungezwungen entgegen und prueft Lebenszeit und Control-Typ vor Zugriff; der fokussierte Rotfall wurde nach der Korrektur fehlerfrei geprueft.

## Polisa-Ausmusterung und Read-Model-Lebenszeit
Die Polisa-Probe meldete zuvor elf Scriptfehler bei bool(null) fuer fehlende Fuehrungsmerkmale. Der Controller behandelt ein fehlendes Merkmal nun als nicht gesetzt. Selbst erzeugte Index-/HUD-Fallbacks sind seine Kinder; vorhandene externe Modelle bleiben in deren Besitz. Vorher und nachher wurden Lebenszeit und reale Polisa-Probe separat getestet; ein neuer Nachlauf auf diesem Stand folgt.

## Dritter früherer Hänger erneut geprüft
Der früher 900 s lang hängende `cpu_hud_r8_20261108_waypoint_verifier` meldete damals einen Kompilierungsfehler. Auf dem aktuellen Freigabestand mit eigenem Temp-Profil wurde derselbe Prüfer mit einer Höchstlaufzeit von 35 Sekunden wiederholt: Exit 0, `R8_WAYPOINT_DONE` 46/0, keine ERROR-/SCRIPT-ERROR-/WARNING- oder Ressourcenrestzeilen. Rohprotokolle `docs/qa/review_r8_timeout_20261202/`. Damit ist dieser Hänger heute in diesem Lauf nicht reproduziert; die ursprüngliche Ursache wurde nicht rückwirkend bewiesen. Die beiden anderen ehemaligen Hänger wurden separat vollständig mit 572/0 beziehungsweise 566/0 wiederholt. Die Probe lief unter paralleler Testlast und ist keine Leistungsmessung.

## Absoluter Windows-Ausgabepfad
Ein Zwischenexport scheiterte mit einem absoluten Windows-Ausgabepfad: Das Skript behandelte ihn bei der Provenienz als relativen Pfad und schrieb Backslashes ungeeignet in das Godot-Preset. Ziel ist eine robuste Auflösung absoluter und relativer Pfade sowie eine gültige Preset-Zeile. Der existierende relative Standardpfad und das Wiederherstellen des lokalen Presets bleiben erhalten. Akzeptanz: isolierte Testverträge und temporäre Presets für absolute Pfade mit Leerzeichen/Sonderzeichen sowie relative Pfade, beide mit und ohne anschließende Wiederherstellung; ein vollständiger Paketexport und Spieltest werden dadurch nicht behauptet. Betroffen: `scripts/tools/export_runtime_release.ps1` und eine lokale Prüfroutine. Risiko: falsches Escaping könnte das Exportziel verändern; keine vorhandenen Nutzerpresets überschreiben.

Gezielter Rot-/Grünlauf: Der Prüfer scheiterte vorher am absoluten Windows-Pfad; nach der Korrektur bestehen absolute und relative Pfade mit Leerzeichen und `$&`, einschließlich unveränderter Wiederherstellung des jeweils nur für den Test erzeugten Presets. Die reale Resolver-Funktion wird zusätzlich für beide Pfadarten geprüft. Kein vollständiger Paketexport in diesem Nachlauf; ein Export mit absolutem Ziel bleibt für die abschließende Paketabnahme gesondert zu prüfen.

## Frischer Windows-Export auf b38886e22 (03.12.2026)
Eigener Checkout `codex/review-windows-export-20261203` auf `b38886e227abe417f628d0780ea2626748d7c506`, anfangs leerer Importcache und getrennte temporäre Roaming-/Local-Profile. Unveränderter versionsgebundener Windows-Generator erzeugte das lokale ignorierte Preset; ein separater temporärer Exportvertrag wies auf einen neuen Testordner. Der Workflow stellte das Preset anschließend wieder her. Keine vorhandenen Spielerprofile oder Exportordner verändert.

- Import Exit 0: fünf Asset-Placer-UID-Fallbackwarnungen und ein verkleinertes Reportbild, keine ERROR-/Leakwarnung; vollständiges `%TEMP%/sb_windows_export_b388_20261203/import.log`.
- Export Exit 0, 15 UID-Fallbackwarnungen und keine ERROR-/Leakwarnung; `%TEMP%/sb_windows_export_b388_20261203/export.log`. Paket `%TEMP%/sb_windows_export_b388_20261203/package/` enthält EXE, Konsolen-EXE, PCK und vier DLLs einschließlich Navigation und Speicher. PCK 743269152 Bytes, SHA-256 `513d1b4e0f4198fdd84da4f5d8473d5d08c6e9cf6e72493053fc738242ad31d1`; Provenienz vermerkt den obigen Commit und einen sauberen versionierten Arbeitsbaum.
- Paketstartcheck: `pass`, Exit 0, echte native Wegsuche 1/0, `backend=native`, Speicherklasse vorhanden, keine Enginefehler. `%TEMP%/sb_windows_export_b388_20261203/startcheck_full_manifest.json`.
- Wegwerfkopie ohne Navigations-DLL: `fail`, Exit 2, `missing_required_file`; der Check startet bei fehlender Navigation keine Backendprobe. Kopie ohne Speicher-DLL: `fail`, Exit 2, fehlende Datei und fehlschlagende Probe, Prozess Exit 1, Navigation weiterhin nativ, `file_io_available=false`. Die vier Enginefehler dieser gezielten Fehl-DLL-Probe dokumentieren das erwartete Scheitern der Extension. Manifeste `without_navigation_manifest.json` und `without_file_io_manifest.json` im selben Testordner. Das Originalpaket und dessen PCK-Hash blieben unverändert.
- Paketierte EXE normal ohne Prüfschalter headless gestartet und nach 180 Frames beendet: Exit 0 ohne Fehler/Warnungen, eigenes neues Profil (`normal_menu.log`). Das ist ein Startlauf ohne Sichtprüfung oder nachgewiesene Benutzerinteraktionen; der native Probeaufruf endet sogar vor der regulären Menüinitialisierung. Weder ein echter visueller Hauptmenütest noch das Spielen der ersten Mission wurde damit abgenommen. Die Speicher-DLL wurde auf Klassenverfügbarkeit und Fehlermeldung geprüft, nicht auf einen echten Datei-Austausch im Paket.

Andere Godot-Prozesse liefen parallel. Daher gelten diese Befunde ausschließlich funktional, nicht als Ladezeit- oder Performanceabnahme. Bisherige offene Paket-8-Aufgaben, insbesondere echte erste Mission, renderer-/teardownbezogene Restfälle und separate Leistungsmessungen, bleiben offen.

Aktueller Nachlauf 03.12.2026 auf Main `4a0ad28f2`: `res://scripts/tests/polisa_real_visit_board_retire_probe.gd`, Godot 4.6.2 headless, isoliertes Wegwerfprofil und kopierter Importcache des zuvor regulaer importierten P6-Main-Worktrees. Prozess Exit 0, **37 Assertions bestanden / 0 fehlgeschlagen**, **0 SCRIPT ERROR, 0 Engine ERROR, 0 WARNING, keine ObjectDB-/Resource-Reste** (`%TEMP%/sb_p8_polisa_29c3a5a8087d497a86b7a9d1adc8d8e2/polisa.log`). Die historisch elf `bool(null)`-Scriptfehler wurden im heutigen Lauf nicht reproduziert. Der Verifier nutzt echten Flow, Controller, SimulationRoot, Ground und Registry; Actorpraesentation und gelandete Schiffskartenprojektion sind Fixture-Eingaben. Dies ist kein physischer Polisa-Rundflug und keine Paket-/EXE-Abnahme. Kein neuer Codefix, da dieser Lauf keinen heutigen Fehler zeigte; keine Performanceaussage unter parallelen Godot-Prozessen.
