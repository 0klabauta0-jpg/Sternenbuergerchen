# Verstaendlicher Hinweis bei fehlendem Landemodell

## Ziel, Ursache und Umfang
Der normale Gefechtstart kann Modellplatzhalter als Transportschiff anbieten. Auf GM01 und GM02 verweigert der verbindliche Landeowner fuer den Mid-Vanguard die Landung, weil keine zum Schiff gebundene Bodengeometrie existiert. Das pauschale „Landeplatz ist noch nicht bereit“ erklaert den Grund nicht. Der bestehende Controller soll nur fuer `ground_ship_geometry_unbound` die fehlende Schiffsbasis benennen; alle Geometrie-, Autoritaets- und Platzpruefungen bleiben unangetastet. Ein neues Schiffsmodell oder ein Ersatzrumpf ist nicht Teil dieses Tasks.

## Akzeptanz und Dateien
`polisa_ground_body_profile.gd`, `frontier_ship_visuals.gd`, Landeowner in `mission_tactical_sandbox_controller.gd`, reale Menue-/Drop-Probe `review_r14_roster_gm01_probe.gd`, R14-Figurenzahl-Task. Derselbe reale Benutzerweg muss die gebundene Fehlermeldung im Kartenfeedback ausgeben und das Schiff wartend samt Fracht erhalten. Andere Gruende behalten ihre bisherigen Meldungen; ein zugelassener Cutlass bleibt regulaer landefaehig. Kein Eingriff in Spielstaende oder Autoritaet. Wegwerfprofil, keine Leistungsmessung.

## Risiko und offene Punkte
Der Hinweis macht den Mid-Transport nicht landefaehig. Dafuer werden ein eigener legitimierter Rumpf, identischer visueller und physischer Assetvertrag und passende positive und negative Tests benoetigt. Das betrifft auch andere Platzhalter; der Test belegt den konkreten Mid-Vanguard auf GM01.

## Rot-/Gruenbeleg
Unveraenderte Basis `d5ab2317042fe739afa8d7011bb032be6bd5d1e2`, echte Auswahl GM01/Mid, normaler LZ- und Drop-Handler, frische isolierte Profile. Vorher 9/1, Exit 1: Meldung lautete allgemein „Landeplatz ist noch nicht bereit“, Schiff blieb wartend (`%TEMP%/sb_r14_mid_gm01_message_red_20261203/engine.log`). Danach 9/0, Exit 0: spezifischer Hinweis „Für dieses Schiff ist noch kein gültiges Landemodell verfügbar.“ im Controller und in der Schiffskarte; vier Personen blieben an Bord, Drop blieb abgelehnt (`%TEMP%/sb_r14_mid_gm01_message_green_20261203/engine.log`). Beide Logs: zwei UID-Fallbacks, keine Enginefehler. Keine Leistungswertung.

Cutlass-Gegenlauf GM01/Early nach der Aenderung: normaler Drop, echte Bewegung, Contact, Feuer, Schaden und zugeordneter Treffer 17/0, Exit 0; zwei UID-Fallbacks, keine Enginefehler (`%TEMP%/sb_r14_early_gm01_hint_regression_20261203/engine.log`). Kein GPU- oder Leistungsnachweis.

## Spielerfreundliche Formulierung
Die angezeigte Meldung lautet jetzt „Dieses Schiff kann derzeit nicht landen.“ Der urspruengliche Rotlauf und der damalige Gruenlauf bleiben oben als historische Belege erhalten. Der echte GM01/Mid-Drop mit der neuen Formulierung bestand 9/0, Exit 0; die Schiffskarte zeigte den Satz, vier Passagiere und das wartende Schiff blieben erhalten (`%TEMP%/sb_r14_mid_gm01_plain_hint_20261203/engine.log`). GM01/Early-Cutlass bestand 17/0, Exit 0 mit echter Bewegung, Contact, Feuer und zugeordnetem Schaden (`%TEMP%/sb_r14_early_gm01_plain_hint_20261203/engine.log`). Beide Logs: zwei UID-Fallbacks, keine Enginefehler. Die nach den Laeufen nur redaktionell angepasste Bezeichnung der Assertion beschreibt die Meldung, ohne eine technische Ursachenaufklaerung gegenueber Spielern zu behaupten. Keine Leistungswertung.

Unabhaengige Wiederholung auf dem inzwischen integrierten V4-Unterbau: echtes GM01/Mid 9/0 und GM01/Early-Cutlass 17/0 mit Kontakt, Feuer und zugeordnetem Schaden, je Exit 0, zwei UID-Fallbacks und keine ERROR-/Leakwarnung. Logs in den Temp-Ordnern sb_r14_mid_integrated_412aba52ef8946a0b5cd6980a8e78b52 und sb_r14_early_integrated_4911627ae8084fecb407435cd17bb695. Parallele Last; keine Leistungsbewertung.
