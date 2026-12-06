# Bauen-Fenster: kein Vorgriff auf die Geschichte (06.12.2026)

## Ziel / Problem
Playtest: Im Bauen-Fenster der Heimatbasis stand vor der Pilotenrettung eine gesperrte Karte „Zweites Landepad“ mit „Nach der Pilotenrettung verfügbar“. Das nimmt die Handlung vorweg.

## Ursache
Die Laufzeit blendet die Aktion `campaign_build_pad` vor `recruited_pilot` aus; `SingleplayerServicesPresenter` zeigte im Abschnitt Bauen jede ausgeblendete Aktion trotzdem als gesperrte Karte mit Grundtext.

## Umfang
`campaign_build_pad` bleibt im Bauen-Fenster verborgen, solange die Laufzeit sie nicht freigibt. Der Missionsname im Sperrtext entfällt. Kein Zustand verschoben; Freischaltung und Bauregel (`singleplayer_runtime_adapter.gd`) unverändert.

## Nicht-Ziele
Andere gesperrte Karten (Werkstatt: Erwerbserlaubnis, Daten) bleiben als gesperrt sichtbar; das sind keine Story-Vorgriffe. Übrige Texte im Spiel auf Vorgriffe prüfen ist ein eigener Durchgang.

## Prüfung
`build_window_no_story_spoiler_verifier` 4/0 (vorher 2/2). `base_management_access_verifier` 29/0; dessen Prüfung „unearned second pad remains explained and locked“ ist auf die neue Regel umgestellt. Nicht gelaufen: `campaign_five_actual_sorties_verifier` (langer Lauf).
