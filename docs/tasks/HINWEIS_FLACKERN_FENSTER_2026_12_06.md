# Kampagnenhinweis flackert bei offenem Fenster (06.12.2026)

## Ziel / Problem
Playtest exe 53acf8a: Wenn „Leute und Material“ oder „Flugdeck“ offen ist, flackert das Bild. Erwartet wird, dass der Kampagnenhinweis nach dem Öffnen ruhig steht, mit der Karte und dem Eckwinkel am Leisteneintrag.

## Ursache
Headless gemessen: Der Hinweis wechselt etwa 19-mal pro Sekunde zwischen zwei Zuständen. In 3 s waren es bei personnel 59 und bei mission 54 Wechsel.

Der Ablauf:
1. Der Pfeil ist unterdrückt (Ankermodus), weil ein Fenster offen ist.
2. `CampaignHintArrows.refresh` hält das für Platzmangel und fällt auf „nur Karte“ zurück. Dabei geht das Ziel verloren.
3. Der Presenter hebt daraufhin die Unterdrückung und den Eckwinkel auf.
4. Damit beginnt der Kreislauf wieder bei 1.

Die Figurenvorschau ist nicht beteiligt.

## Stand nach Zusammenführung
Behoben wird das in `RRR_WERKSTATT_BILDER_2026_12_06`: Ist der Pfeil unterdrückt und hat er ein Ziel, bleibt das Ziel erhalten. Dieser Task fügt nur den Prüfer für die beiden gemeldeten Fenster hinzu. Ein zweiter Mechanismus kommt nicht dazu.

## Akzeptanz / Prüfung
- `hint_arrow_no_flicker_verifier`: 5/0 mit der Werkstatt-Lösung allein, 0 Wechsel. Ohne Fix war das Ergebnis 3/2.
- `hint_corners_calm_verifier`: 13/0.

## Offen
Sichtprüfung in der exe.
