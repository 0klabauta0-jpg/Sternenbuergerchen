# Review 3b: Sichere Dateiuebernahme fuer Editor und Mannschaft

## Ziel und Ursache
Profil- und Archivdateien sowie Karten und Szenarien wurden direkt ins Ziel geschrieben. Abgebrochene oder fehlerhafte Schreibvorgaenge konnten die bisherige Datei zerstoeren oder still Erfolg melden. Bei Archivaktivierung muss die Quelle bis zur nachweislich gueltigen Uebernahme erhalten bleiben.

## Umfang und Nichtziele
Die vier Speicherpfade schreiben eine gepruefte temporaere Datei im Zielverzeichnis und melden Schreib-/Austauschfehler. Beim Aktivieren eines Archivs wird zuerst die serialisierte Uebernahme validiert und nach dem Schreiben erneut geprueft; erst dann wird die unveraenderte Quelle geloescht. Die bestehende Bibliothekssemantik bleibt erhalten. Keine Kampagnencheckpoint- oder Spielregelaenderung; Nachfolgeauftrag `CHECKPOINT_WINDOWS_AUSTAUSCH_2026_12_02.md`.

## Grundlagen
Review-Arbeitsplan 02.12.2026 Paket 3b, `docs/dev/character_roster_generation_contract.md`, `docs/dev/campaign_introduction_contract.md` und `native/file_io/README.md`.

## Akzeptanz
Fehler nach dem Oeffnen, nach teilweisem Schreiben und beim Ersetzen im Wegwerfprofil: Original/Archiv behalten ihren Hash und der Editor bleibt dirty. Erfolgswege laden nach Prozessneustart dieselben Inhalte. Wiederholung, parallele Aufrufe und Archivaktivierung pruefen; Fehler fuer Anwender sichtbar machen.

## Umsetzung und Dateien
`scripts/meta/player_roster_store.gd`, `scripts/terrain/terrain_map_data.gd`, `scripts/mission/mission_scenario_data.gd`, `scripts/editor/map_editor.gd`, `scripts/ui/main_menu_screen.gd`, `scripts/core/atomic_file_writer.gd` und `native/file_io/`. Eindeutige Tempdateien werden vor Uebernahme geschlossen und mit SHA-256 gelesen. Eine atomar angelegte Verzeichnissperre pro Ziel verhindert ueberschneidende eigene Dateischreiber. Eine gemeinsame zusaetzliche Profilverzeichnissperre schuetzt den Mehrschritt Archivieren/Aktivieren sowie eigene Profil- und Archivschreiber. Gleichzeitig belegte Sperren werden abgelehnt; nach Freigabe ist erneuter Versuch moeglich. Nicht-kooperierende Fremdprogramme nehmen nicht an dieser Sperre teil.

Auf Windows wird fuer existierende Ziele `ReplaceFileW` mit eindeutigem Backup verwendet; fuer neue Ziele `MoveFileExW` ohne Ueberschreiben. Bei fehlender Windows-Erweiterung wird Speichern verweigert und im Hauptmenue/Editor ein Hinweis angezeigt. Bei unklarer Namenslage bleibt die Dateisperre bestehen; Temp und vorhandenes Backup bleiben erhalten. Godots Unix-Backend ruft `rename(2)` auf; die Tempdatei liegt im selben Verzeichnis, ein plattformuebergreifender Praxistest steht aus. Details und manuelle Sperr-/Backup-Wiederherstellung: `native/file_io/README.md`.

## Lokale Pruefung und Grenzen
- Vorher 18 Checks / 10 Fehler; zusaetzlicher kontrollierter Konkurrenz-Rotlauf 33 / 4. Danach 43 / 0, darunter simuliertes Scheitern nach Oeffnen, Teilschreiben und in der Namenslage von Windows-Fehler 1177; offene Zieldatei, Hash-Erhalt, Wiederholung, gesperrte Profil-/Archivoperationen, Team-Editor-Hinweis und Speichern-unter-Pfad. Der simulierte 1177-Fall erzeugt absichtlich eine Warnung mit Backup-Pfad; kein echter Win32-1177 wurde erzwungen.
- Zwei Threads liefern einen vollstaendigen Stand oder eine kontrollierte Ablehnung; belegte Gruppensperre blockiert aktive Profil-/Archivschreiber, Aktivieren und Loeschen. Ein echter Cross-Process-Renntest steht aus; die Gruppenprobe verwendet eine kontrolliert bereits belegte atomare Verzeichnissperre.
- Echtes Beenden eines eigenen Prozesses waehrend eines partiellen Temp-Schreibvorgangs laesst Original und Sperre stehen; ein neuer Prozess verweigert den Retry bis zur kontrollierten manuellen Freigabe. Die gesonderte simulierte Backup-Namenslage prueft natives Restore und bewahrt ein zwischenzeitlich entstandenes Ziel. Ein Abbruch innerhalb von `ReplaceFileW` und Stromausfall sind nicht nachgewiesen.
- Godot 4.6.2: nach Native-Rebuild Import sauber; Einzelpruefungen fuer Neustart, TASK_360, Roster-Reset und 3a-Szenariowechsel gruen. Der Gesamtblock meldete 5/6: die Team-Bibliothekspruefung erreichte 49/1; Archivaktivieren/-loeschen bestanden, die Debrief-Transparenzassertion schlug mit ERROR fehl. Der Vergleich auf `9dee86a11` erreichte denselben Debrief-Fehler, aber der Baseline-Import war abgestuerzt (0xC0000005) und ein Folgelauf mit kopiertem Cache meldete fehlende Ressourcen; kein sauberer Baseline-Nachweis.
- Isoliertes Windows-Debug-Minimalpaket: mit DLL erfolgreicher Austausch; ohne DLL vier erwartete Engine-Ladefehler und `ERR_UNAVAILABLE`, Original unveraendert. Ein erster Minimalprojekt-Import stuerzte beim Beenden mit 0xC0000005 ab; Wiederholungsimport und Export waren erfolgreich. Fehlende DLL im Minimalprojekt ebenfalls isoliert geprueft. Vollstaendiger Spiel-Export und grafische UI-Abnahme fehlen; Paket 8 muss Preset, DLL und Startcheck zusammenfuehren.
- Keine pauschale Garantie gegen Stromausfall, ungepruefte Dateien oder nicht-kooperierende externe Schreiber. Dieser Stand ist ein Kandidat und keine Releaseabnahme.
