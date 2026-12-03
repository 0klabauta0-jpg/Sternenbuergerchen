# Checkpoint: konfigurierten Wellenbesitzer absichern

## Ziel und Ursache
Der bestehende enge Mission-Lifecycle-Checkpoint lehnt ausstehende Gegnerwellen bereits ab. War ein Wellenbesitzerpfad konfiguriert, aber das Ziel fehlte, war inkompatibel oder zum Loeschen vorgemerkt, wurde die Wellenpruefung dagegen still uebersprungen. Der Guard soll diese unklaren Besitzfaelle ablehnen; ein leerer, nicht konfigurierter Pfad bleibt aus Gruenden bestehender Missionen gueltig.

## Umfang, Besitzer und Grenzen
Nur `stable_mission_lifecycle_checkpoint.gd` und sein bestehender Verifier. Der echte CombatDriver liefert seinen konfigurierten Pfad und den Wellenowner; Wellenzaehler und Startstatus bleiben beim Wellenowner. Vor und nach synchroner Abfrage werden Lebensdauer und Bindung geprueft; erwartete Typen und ein nichtnegativer Zaehler sind erforderlich. Es entsteht keine zweite Spielwahrheit und keine Gefechts- oder Wellen-Savefreigabe. Der Guard ist keine Loesung fuer fehlende Wellen-Capture-/Restorevertraege, beliebiges externes A-B-A-Schreiben oder Gesamttick-/Scriptfehleratomaritaet.

## Abnahme und Pruefung
Auf Main `f22cebeb1`: echter Lifecycle-/Driver-Owner mit gezielt negativen Wellenfixtures. Fehlender konfigurierter Pfad, fehlende Methoden und queue_free-vorgemerkter Wellenowner vorher 28 / 3; nach dem Fix zusaetzlich Wellenowner, der sich waehrend eines synchronen Readcallbacks selbst zum Loeschen vormerkt: Erweiterungsrot 31 / 1, anschliessend 32 / 0. Leerer Pfad, null Wellen und vollstaendig begonnene Wellen bleiben zugelassen; ausstehende Wellen bleiben gesperrt. Keine Engine-/Scriptfehler, Warnungen oder ObjectDB-Reste. Logs `%TEMP%/sb_wave_owner_red_0ea5d393a1cf4136a7cccb17c9c720d2/run.log`, `%TEMP%/sb_wave_reentrant_red_265aa00193da4a69a554794d912c87c6/run.log`, `%TEMP%/sb_wave_owner_final_928c13a62d714137a4fa69b89272ca91/run.log`. Reale V4-Missionsregression laeuft gesondert.

Mit zusaetzlich ungueltigem Wellenzaehler bestehender Lifecycle-Verifier 33 / 0, ohne Fehler/Warnungen/ObjectDB (`%TEMP%/sb_wave_owner_final2_b857830d144443c585638a58e7987c64/run.log`). Reale V4-Satellitenroute mit echtem Active-Write, Stale-Write-Schutz und unveraenderten Introduction-Dateien: 47 / 0, 891 UID-Fallbackwarnungen, keine Engine-/Scriptfehler oder Teardown-Reste (`%TEMP%/sb_wave_owner_v4_0e351392e7644fa1a9c23afb8966c9e0/run.log`).
