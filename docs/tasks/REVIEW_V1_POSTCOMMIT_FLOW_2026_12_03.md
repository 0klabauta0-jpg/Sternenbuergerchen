# V1-Continue: unterbrochene Besitzerveroeffentlichung

## Ziel und Ursache

Ein Restore-Commit kann `publication_may_have_occurred=true` zurueckgeben, etwa wenn die Freigabe des Kampagnenlocks nach bereits erfolgtem Besitzerwechsel scheitert. Der bisherige Flow behandelte dieses Ergebnis wie eine ungueltige Speicherdatei. Gleichzeitig konnte ein manueller Speicherbefehl nach Lockfreigabe trotz noch laufendem Restore bis zum Capture gelangen.

## Umfang und Nicht-Ziele

Der Meta-Flow friert bei diesem Ergebnis seine Timer-/Autosave-Verarbeitung ein, setzt den bestehenden Restore-Saveguard und weist manuelles Speichern vor Capture ab. Der kontrollierte Rueckweg zum Hauptmenue zeigt die Unterbrechung und bietet den weiterhin vorhandenen Stand an. Nicht-Veroeffentlichungsfehler behalten ihren bisherigen Rueckweg. Dieser Schnitt repariert weder den zugrunde liegenden partiellen Restore-Commit noch Team-/Mehrschiff-Restore; deren Owner und gemeinsamer Lock bleiben unveraendert.

## Akzeptanz und Dateien

- Kein manueller oder automatischer Flow-Save nach markierter Unterbrechung; Home-Guard bleibt geschlossen.
- Rueckkehr ins Hauptmenue meldet Unterbrechung statt ungueltiger Datei; beim Scheitern des Rueckwegs sichtbarer Hinweis.
- Home-/Active-Dateihashes bleiben gleich; Precommit-Fehler bleiben gesondert behandelt.
- `scripts/meta/meta_layer_flow.gd`, `scripts/tests/review_v1_postcommit_flow_fixture_verifier.gd`.

## Lokale Pruefung und Grenzen

Die isolierte Flow-Fixture injiziert einen synthetischen Commitfehler; der echte Flow-Einstieg, manuelle Speicherbefehl, Home-Guard und echte Hauptmenuewechsel laufen durch. 9/0, Godot 4.6.2 Exit 0, erwartete Unterbrechungswarnung, keine Script-/ObjectDB-Warnung, `sb_postcommit_fixture_green3.log` im Temp-Ordner. Sie belegt keine echte Restore-Transaktion.

Ein zusaetzlicher kontrollierter echter Anflug-Continue mit dem noch nicht integrierten experimentellen Scene-/World-Schnitt veraenderte aus einem Actor-Callback den Tick nach Besitzerwechsel. Vorher wurde der manuellen Save-Anfrage nur zufaellig durch `checkpoint_clock_unsynced` widersprochen und das Menue zeigte den allgemeinen Ladefehler (`sb_postcommit_flow_red3.log`, Exit 1). Mit dem Flow-Schnitt wurden manueller Save und Home-Guard als `active_restore_pending` abgewiesen, beide Hashes blieben gleich und das echte Hauptmenue zeigte die Unterbrechung (`sb_postcommit_flow_green1.log`, eigener PASS, Exit 0). Der geerbte Normal-Restore-Verifier meldet beim absichtlichen Abbruch erwartungsgemaess FAIL; ausserdem ObjectDB-Leckwarnung. Der eigentliche World-Schnitt ist nicht Bestandteil dieses Tasks und nicht freigegeben.

Aktualisierte unabhaengige Fixture: 13/0, Godot Exit 0 (`%TEMP%/sb_postcommit_fixture_green5.log`). Sie prueft zusaetzlich bereits zerstoerte Szene, nicht publizierten Fehler und einen bewusst fehlgeschlagenen Menuewechsel. Die dabei gezielt ausgeloeste bestehende `ERROR: Rueckweg ins Hauptmenue gescheitert (20)` und die Unterbrechungswarnungen sind erwartete Fehlerpfad-Ausgaben; die angezeigte Ersatzmeldung und der geschlossene Saveguard werden geprueft. Der anschliessende reale experimentelle Unterbrechungslauf auf dem letzten Flow-Stand meldet eigenes `POSTCOMMIT_FLOW ... PASS=true`, Exit 0 und identische Dateihashes (`%TEMP%/sb_postcommit_flow_green_final.log`); sein geerbtes `FAIL: fresh process restores mission` ist beim absichtlich abgebrochenen Restore erwartet. Dieser letzte Lauf hatte zwei UID-Fallbacks und keine ObjectDB-Warnung, waehrend ein frueherer vergleichbarer Lauf eine ObjectDB-Warnung hatte; ein generell sauberer Teardown ist nicht belegt. Der reale Normal-Continue blieb 20/0 (`%TEMP%/sb_postcommit_normal_continue.log`, zwei UID-Fallbacks).

## Review-Nachtrag auf aktuellem Main

Auf dem unveraenderten `origin/main` `948040faf` bestaetigte der echte Callback-Gegenlauf den fehlenden Marker: `active_finalize_changed` wurde nach Besitzerpublikation ohne `publication_may_have_occurred` gemeldet; manueller Save gelangte bis zum Capture und scheiterte dort nur an `checkpoint_clock_unsynced`, Menue und Dateihashes blieben erhalten (`%TEMP%/sb_postcommit_main_red.log`, Godot Exit 1). Der frische Checkout-Import endete mit Exit 0, fuenf Asset-Placer-UID-Fallbacks und einem verkleinerten Reportbild (`%TEMP%/sb_postcommit_main_import.log`).

Der getrennte Fix kennzeichnet genau diesen bereits publizierten Fehlerpfad. Nach einer markierten Unterbrechung werden neben den Flow-Timern die Home-Simulation und die aktive Missionsszene vor dem Menuewechsel deaktiviert. Die unabhaengige Fixture verwendet zwei echte `SimulationRoot`-Instanzen: beide zaehlen vor der Unterbrechung echte Physics-Ticks und bleiben danach ueber drei Physicsframes stehen. Insgesamt 15/0, Godot Exit 0 (`%TEMP%/sb_postcommit_main_real_ticks.log`). Der darin absichtlich erzwungene fehlgeschlagene Menuewechsel erzeugt eine erwartete `ERROR`-Zeile und prueft den sichtbaren Ersatzhinweis sowie den geschlossenen Saveguard.

Der gleiche echte Main-Rueckruffall meldet nach dem Fix den Marker, unterbindet manuellen und Home-Save, schaltet beide Simulatoren ab, zeigt den Unterbrechungstext und erhaelt beide Datei-Hashes (`%TEMP%/sb_postcommit_main_green_clean_labels.log`, eigener PASS, Godot Exit 0). Der absichtlich abgebrochene normale Restore ist darin als `EXPECTED` kenntlich; zwei UID-Fallbacks und die beabsichtigte Unterbrechungswarnung bleiben. Der normale Main-Anflug-Continue mit Landung besteht 20/0, Exit 0 (`%TEMP%/sb_postcommit_main_normal.log`, zwei UID-Fallbacks). Die eigentliche atomare Restore-Publikation, die Scene-Staging-Experimente und der zuvor beobachtete intermittierende ObjectDB-Rest bleiben getrennt offen; dieser Schnitt behauptet keinen vollstaendigen atomaren Restore.

## Unabhängiger Integrationsnachlauf
Im isolierten Profil: kontrollierte Unterbrechung PASS, Datei-Hashes unverändert, manuelle/Home-Sperre und angehaltene Simulationen bestätigt; normaler anschließender Anflug-Continue 20/0. Beim ersten unabhängigen Lauf erschien beim Unterbrechungsprozess eine ObjectDB-Warnung und beim normalen Continue ein DummyMesh-RID-ERROR; eine Wiederholung derselben beiden Prüfungen bestand ohne diese Meldungen, jeweils mit den bekannten UID-Fallbacks und der erwarteten Unterbrechungswarnung. Der unveränderte Basisgegenlauf meldete in einem Lauf keinen ObjectDB-/RID-Rest, aber Threaded-Load-Meldungen und bekannte Shader-StringNames. Die schwankenden Abschlussreste sind damit weder als Regression bewiesen noch als behoben nachgewiesen; vollständige atomare Restore-Publikation bleibt gesondert offen.
