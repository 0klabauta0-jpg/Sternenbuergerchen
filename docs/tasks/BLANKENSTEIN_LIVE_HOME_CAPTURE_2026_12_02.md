# Blankenstein: vorbereiteter Home-Capture aus echten Runtime-Besitzern

## Ziel und Ursache
Der bisherige Heimat-Capture lässt aus Sicherheitsgründen nur V2 durch. Für den ausdrücklichen zukünftigen V4-Einzelspielerweg wird ein privater Schema-2-Kandidat benötigt, der dieselben echten Kampagnen-, Versorgungs-, Personal- und Schiffsbesitzer wie V1 ausliest und durch den bestehenden V4-/Fleet-Vertrag bindet.

## Umfang und Nichtziele
Nur synchroner, nicht publizierender Kandidaten-Capture; keine neuen Speicherdateien, keine UI-/Startauswahl, keine Team-/KI-Heimat und kein neuer regulärer V4-Spielstart. V1-Export und Prüfergebnisse müssen erhalten bleiben. Ein Rückgabewert erteilt keine Dateischreib- oder Teamautorität. V4-Active-/Totalverlust-/Restore- und Commitverträge bleiben separat offen.

## Grundlagen
`docs/ARCHITECTURE.md`, `docs/dev/orbit_quantum_travel_contract.md`, `docs/tasks/STERNKARTE_BLANKENSTEIN_PRODUKTPFAD_2026_12_02.md`, `scripts/meta/campaign_system_binding.gd`, `scripts/meta/campaign_start_configuration.gd`.

## Akzeptanz
Echter neuer Kampagnenflow, geerdete Flotte: V2-Capture bleibt Schema 1; mit echtem V4-Fleet und identischem SimulationRoot-Owner entsteht Schema 2 mit exakter Katalogkennung, identischen übrigen Daten und validierter Schiffsidentität. Unpassender/ungeerdeter/fremder Owner, beschädigter Zustand und fehlende Kennung werden ohne Dateiänderung abgewiesen. Keine gespeicherten Nutzerprofile. Normale V1-Save-/Continue-Regression prüfen.

## Besitzer, Dateien und Risiken
SimulationRoot und Runtimeadapter besitzen Fleet und Kampagnendaten; Kampagnenstart sammelt nur eine lesende Projektion. `singleplayer_runtime_adapter.gd`, `campaign_start_configuration.gd`, isolierter Prüfer. Kein direktes Schiffs-, Kosten- oder Missionsmutation. Der Kandidat ist alleine kein konsistenter gemeinsamer Datei-/Active-/Loss-Commit und darf nicht als nutzbares Save ausgegeben werden.

## Ergebnis und Grenzen
Im echten neuen Kampagnenflow wurde fuer die Probe nach dem V2-Vergleich eine separat konfigurierte V4-Flotte an dessen wirklichen Runtimeadapter und SimulationRoot gebunden; dies ist eine Testfixture und kein normaler V4-Spielstart. Der vorhandene V1-Capture liefert weiter Schema 1 und lehnt V4 ab. `capture_bound_home_candidate` liefert nach den herkoemmlichen Heimat-Guards, durchgehend gepruefter Ownerbindung, vollem V4-Fleetexport und Schema-/Fingerprintpruefung ausschliesslich einen privaten Schema-2-Kandidaten. Zwischenpruefung und vor Rueckgabe nochmaliger Owner-/Fleetsnapshot-/Guardvergleich begrenzen synchrone Aenderungen; dies ist keine Datei- oder Teamfreigabe. Der private Komponentenhelfer bildet nur die bestehenden Campaign-/Supply-/Hexdaten ab; ausschliesslich der bisherige V2-Export oder der validierende V4-Kandidatenpfad verwenden ihn.

Rot: **3/1** mit fehlendem Capture-Einstieg. Gruen auf festem Stand: **15/0**, Exit 0, im isolierten Profil; explizit geprueft werden unveraenderter V2-Payload, Schema/Fleetfingerprint, identische uebrige Daten, nicht am SimulationRoot gebundene Flotte, fremder Supply-/Flowowner, abgehobenes Schiff und unveraenderte Heimat-/Active-/Lossdateien. Ein separater echter historischer Main-Continue besteht, Exit 0; je beide Szenenlaeufe zwei bekannte UID-Fallbackwarnungen, keine Script-/Enginefehler. Ein vorheriger V1-Gegenlauf ueberschnitt sich mit einer Quellaenderung und wird nicht als Beleg gewertet; er wurde auf anschliessend unveraendertem Stand wiederholt. Vollstaendige Logs `%TEMP%/sb_v4_final_review_v4_live_home_capture_verifier.log` und `%TEMP%/sb_v4_final_main_legacy_checkpoint_verifier.log`.

Keine Datei wird erzeugt oder ersetzt. Die bestehende Sperre gegen V4 im regulaeren Home-Slot bleibt erhalten; Save-/Continue-Transaktion, Active-/Loss-Dateien, alte Versionen, Teamautorisierung, Echtstart und Spielabnahme sind offen. Die Arbeit baut auf noch nicht integrierten V4-Home-Bindingvorlaeufern `79159a8a5`/`8cf0146ae`/`63502ed78`/`ab10db808` auf und darf nicht als autonom freigegebene Funktion interpretiert werden.
