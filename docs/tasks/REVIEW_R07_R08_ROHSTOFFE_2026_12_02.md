# Review R07/R08: Rohstoffe lesbar und fehlertolerant

## Ziel / Ursache
Die `_sites`-Eigenschaft kopiert bei jedem Zugriff den gesamten Bestand. Anzeige und Erkundung greifen innerhalb von Schleifen mehrfach darauf zu. Ein Definitionskonflikt einer Editorader laesst aktuell den gesamten Ressourcenowner entfallen.

## Umfang / Nichtziele
Einen Bestandssnapshot je Anzeige beziehungsweise Takt lesen und unmittelbar entdeckte Quellen im selben Takt sichtbar machen. Konflikte einzelner Editoradern erkennbar behandeln, Standardquellen und vorhandene Bestands-/Ertragsdaten erhalten. Kein neuer Rohstoffbesitzer oder UI-Zustand.

## Grundlagen
Arbeitsplan 02.12.2026 Paket 6, `docs/ARCHITECTURE.md`, `scripts/core/location_resource_runtime.gd`, `scripts/core/location_runtime_state.gd` und bestehende Benit-Verifier.

## Akzeptanz
Satellitenkarte mit drei Standardquellen und geaenderter Editorader: Foerderung, Werkzeugpruefung, Sichtlinie und Continue. 1/10/50/100 Quellen getrennt messen; keine pro sichtbarer Quelle zunehmende Anzahl Vollkopien. Definitionkonflikt darf Standardquellen und bestaende nicht entfernen.

## Besitzer / Pruefung / Risiken
Supply besitzt den dauerhaften Bestand, `LocationResourceRuntime` den ortsbezogenen Einsatzablauf. Gezielt Snapshot-Kopierzaehler und echte Benit-Pruefer im Wegwerfprofil. Aktualitaet neu entdeckter bzw. geleerter Quellen und Fehlertransparenz sind entscheidend.

## Zwischenstand
- Der Owner liest fuer Anzeige und Entdeckung jeweils einen Snapshot; bei einer Entdeckung wird der betroffene Einzelbestand unmittelbar aktualisiert. Einzelabfragen fuer Move/Use lesen gezielt den Bestand. Die Supply-Registrierung meldet bei Definitionskonflikt die betroffene ID, ohne zuvor Teilregistrierungen zu schreiben. Der Owner ueberspringt die konfliktbehaftete Editorader mit sichtbarer Meldung, behaelt Standardquellen und registriert andere gueltige Adern.
- Snapshot-Rotprobe (1/10/50/100 Quellen): **3/21/101/201** Gesamtkopien pro Aufruf; danach **1/1/1/1**. Einzelne Laufzeitwerte unter parallel laufenden Tests sind keine vergleichbare Leistungsmessung.
- Konflikttest: geaenderte Ader, vorhandener erschoepfter Bestand, zusaetzliche gueltige Ader, Standardquelle, Warnung, Altstand und produktiver Adapter mit vorhandenem Owner: bestanden. Die Altstandpruefung war vor dem Fix rot, wenn die neue Adermenge vom bereits gespeicherten Zustand abwich.
- `benit_live_kampagne_20261202_verifier` **33/0**, `benit_checkpoint_20261202_verifier` **69/0**, `benit_editor_20261202_verifier` **12/0**, `benit_kampagne_20261202_verifier` und `benit_runtime_20261202_verifier` bestanden; Ausgabe ohne Enginefehler, getrennte Testprofile.
- Isolierte Mikroprobe, Godot 4.6.2 kopflos, Ryzen 7 7800X3D, 30 warme Aufrufe je Fall, synthetische gleichartige entdeckte Quellen, direkt hintereinander auf Main `51295e95b` und Kandidat. Median in µs (vorher → nachher): 1 Quelle **7 → 4**, 10 **185 → 22**, 50 **4502 → 112**, 100 **15598,5 → 227,5**. Vollkopien pro Aufruf **3/21/101/201 → je 1**. Vollstaendige Einzelwerte: `docs/qa/review_rohstoffe_20261202/`. Basistest ist absichtlich rot (verlangt eine Kopie), Kandidat 0 Fehler. Keine andere Godot-Instanz lief; weitere Systemlast wurde nicht quantifiziert.
- Offen: separate Zeitmessung auf der typischen echten 3-Quellen-Karte und einer grossen echten Editorkarte. Kein abgeschlossenes Performance-Gate.

## Main-Nachpruefung 03.12.2026 (Funktionsumfang)
Stand `b38886e22`; getrenntes Temp-Profil, Godot 4.6.2 headless. Satelliten-Ownerprobe 33/0 (echte Satellitenkarte, Einheit, Terrain/Sichtlinie, Werkzeug und Supply; Testadapter), Konfliktprobe bestanden (geaenderte gespeicherte Definition bleibt uebersprungen, Bestand und Standardquelle bleiben erhalten), transaktionelle Supply-/Kampagnenfixture 69/0 (`%TEMP%/sb_p6_main3_e0091c3aec644eab851afb03d810e698`). Editor-Katalogtest: 12/0, platzieren, Menge aendern, speichern und reload (`%TEMP%/sb_p6_editor_8533670c114b4f26b5b4e983e240a839`). Zum Teststart im frischen Worktree mussten passende Importmetadaten und der vorhandene native File-IO-Extension-Eintrag bereitgestellt werden. Vor dieser Korrektur waren Testlaeufe mit Font-/Importfehlern bzw. ohne aktiven nativen Schreibbackend ungueltig.

Neue kombinierte Probe `review_p6_edited_satellite_verifier.gd`: reale Satellitenkarte und echte Editorfunktionen erzeugen und speichern eine auf 5 gesetzte Rot-Benit-Ader; das neu geladene Szenario wird am echten LocationResourceRuntime und Supply-Owner verarbeitet. Ohne Werkzeug abgewiesen, mit Werkzeug 5 gefoerdert, danach erschoepft; Supply-Export/Restore bewahrt Ader und Standardquelle. **13/0**, keine Enginefehler (`%TEMP%/sb_p6_combined_317d7f97cdd347a3a9425c3d7a82ce0c`). Dies ist eine in-process Besitzerprobe mit Testadapter, keine echte Kampagnenreise, keine Bedienungspruefung des Editors und kein dateibasierter Prozess-Continue nach der Foerderung. Sichtlinie ist fuer Standardadern in der separaten Runtimeprobe belegt, fuer die bearbeitete Ader nicht separat.

Performance-Abnahme weiterhin offen: Das vorhandene Echtkarten-Benchmark ergaenzt 100 Adern kuenstlich und ist keine grosse tatsaechlich vom Nutzer bestueckte Editorkarte. Die synthetische 1/10/50/100-Reihe steht oben; keine neue Leistungsmessung bei parallel laufenden Godot-Prozessen. Echter Editor-Datensatz, typische Karte und reproduzierbare Bedingungen separat pruefen.

Ergaenzter kombinierter Konfliktpfad: Nach erschoepfter und im Supply-Owner wiederhergestellter Ader wurde deren Menge mit den echten Editorfunktionen auf 9 geaendert, das Szenario gespeichert und neu geladen. Die neue Ortskonfiguration meldet den Definitionskonflikt, behaelt den Owner samt Standardquelle und fuellt den erschoepften Bestand nicht auf. Insgesamt **20/0**, kein Enginefehler (`%TEMP%/sb_p6_changed_c4a6d2b0a93d4d6db3c0d21d3c1d5c88`); weiterhin Testadapter und In-Process-Restore.

Unabhaengige Wiederholung des kombinierten Tests auf dem integrierten Stand im frischen Temp-Profil: 20/0, Prozesscode 0, keine ERROR-/WARNING-Zeile (%TEMP%/sb_p6_independent.log). Umfang und Einschraenkungen wie oben; keine weitere Performanceaussage.
