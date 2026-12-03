# Paket 8: Nativen Dateiaustausch im Paketstart pruefen

## Ziel und Ursache
Der bisherige paketierte Startcheck prueft eine echte native Navigation, fuer den Windows-Dateiaustausch aber nur das Vorhandensein der Klasse. Eine ladbare, aber nicht funktionsfaehige Speicher-DLL wuerde so nicht erkannt.

## Umfang und Nichtziele
Im ausdruecklich angeforderten Paketstartcheck eine eindeutig benannte Testdatei im temporaeren Systemordner neu schreiben, mit dem produktiven atomaren Writer ersetzen und Inhalt sowie Aufraeumen pruefen. Kein Spielstand, kein regulaerer Menustart und keine Runtime-Autoritaet werden veraendert.

## Grundlagen und Akzeptanz
Arbeitsplan Paket 8; `REVIEW_WINDOWS_EXPORT_2026_12_02.md`, `scripts/core/atomic_file_writer.gd`, `native/file_io/README.md`. Startprobe meldet Dateiaustausch getrennt und schlaegt bei fehlendem Backend oder fehlgeschlagenem Austausch fehl. Testdatei darf keinen bestehenden Pfad ersetzen; vollstaendige Paketpruefung mit vorhandener und fehlender DLL, Profilisolierung und Ergebnisprotokoll.

## Dateien und Pruefung
`scripts/terrain/native_navigation_start_probe.gd`, Startcheck-Vertrag und gezielte Verifier. Godot 4.6.2; isolierter Profil- und Tempordner; Dateiinhalt und Bereinigung pruefen. Frischen Windows-Export gesondert nachweisen.

## Risiken und offene Punkte
Kein Nachweis fuer Stromausfall oder Netzwerkfreigaben. Der Startcheck ersetzt keine visuelle Hauptmenue- und Missionsabnahme.

## Lokale Pruefung 03.12.2026
Die echte Startprobe mit nativer Navigation und Datei-DLL erstellte und ersetzte die temporaere Datei, las den erwarteten Inhalt und entfernte ihren exklusiven Ordner: `file_exchange_ok=true`, Exit 0, ohne Fehler-/Warnzeilen. Kontrollierter Gegenfall: Als TEMP/TMP wurde eine regulaere Datei vorgegeben; die Probe meldete `file_exchange_ok=false` und Exit 1, der bestehende Dateiinhalt blieb unveraendert. Beide in getrennten Temp-Profilen.

Der vorhandene Provenienz-Wrapper bestand 16/0, Exit 0, protokollierte beim absichtlich ungueltigen Testprogramm mehrere Unicode-Dekodiermeldungen. Diese sind keine nachgewiesene fehlerfreie Wrapper-Ausfuehrung. Vollstaendiger frischer Export der Aenderung und DLL-Gegenproben stehen noch aus; die obigen Proben sind kein Paketnachweis.

## Paketnachlauf
Windows-Export des sauberen Commits `6a20d377d` mit vorhandenem Importcache: Exit 0, 15 UID-Fallbackwarnungen, keine ERROR-/Leakwarnung. PCK-SHA-256 `8df362416e973a373ba4cd9ad92f5fbc51a99b70e8f5826b805678fd5eb17312`. Das exportierte Paket meldet beim echten Startcheck `gate=pass`, Navigation nativ und `file_exchange_ok=true`; Exit 0, keine Enginefehler. In separater Paketkopie ohne Speicher-DLL meldet der Check Exit 2, fehlende DLL und `file_exchange_ok=false`; vier Extension-Ladefehler sind dort erwartet. Ein weiterer direkter Paketprozess mit vorhandener DLL und absichtlich durch eine regulaere Datei blockiertem TEMP meldet Exit 1 und `file_exchange_ok=false`, ohne diese Datei zu veraendern. Belege `%TEMP%/sb_exchange_package_fc4f1188ad4c457a8e9fffc555d4c81a/`. Kein frischer Importcache in diesem Nachlauf; der separate vollstaendig frische Export des Vorgaengerstands steht im Windows-Exporttask. Weder visuelle Bedienung noch erste Mission oder ein spaeterer Git-Stand sind dadurch paketabgenommen.
