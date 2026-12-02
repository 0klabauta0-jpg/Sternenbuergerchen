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
- Offen: isolierte wiederholte Zeitreihe 1/10/50/100 und Gegenueberstellung typischer 3-Quellen-Karte / grosser Editorkarte. Kein abgeschlossenes Performance-Gate.
