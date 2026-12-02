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
