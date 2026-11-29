# A4 Schritt 1: Schaukasten-Probe Massiv mit Landeplateau (29.11.2026)

Zweig `task/gelaende-a4-massive-20261129` (auf L4n 6c96e4164), nicht gepusht. Bilder: `C:\dev\SternenBuergerchen-builds\schaukasten-2026-11-29\a4_1\` (`z9`, `z34`, `z120`, `z34_massiv`, `massiv_nah`, `tafel_z9/z34/z120.png` = "A2 Runde 8 | A4-1 | Zielbild", `hex\z34.png`, `hex\z34_massiv.png`, Logs).

## Nachtrag 12:55 (Entscheidung der Leitung): beide Punkte behoben
- **Wandkrone:** neue Markierung `F_CROWN` (Ring 3 von Massiven mit Oberseite). Im Kernkreis (0,3, Auslauf bis 0,5 Felder) wird die Hoehe nie unter T gezogen (nur angehoben, nie gesenkt), Glaettung/Warp schieben die Krone nur nach aussen. Pruefung unveraendert: `schaukasten_hoehe_verifier` **37/0**. Im Bild kleine Zinnen an der Oberkante.
- **Kamera:** Ursache: die orthogonale Kamera steht auf einem festen Abstand zum Boden (Hoehe mindestens 8, Abstand 1,08 x Groesse), unabhaengig von der Kartenhoehe; bei Groesse unter ~18 lag die Ebene der Kamera unter der Oberseite (12) und schnitt Gelaende ab (near 0,05 ist nicht schuld). Fix in `terrain_map_3d_view.gd` (`_update_camera_transform`): nur mit Landschaft wird der Abstand entlang der Blickrichtung (Bild bleibt gleich) auf mindestens `top / sin(Nick) + Groesse/2 * cot(Nick) + 2` gesetzt (top = hoechste Kartenhoehe). Schalter aus: unveraendert. Nahbild `massiv_nah.png` jetzt bei Groesse 9; Aufnahmen neu. `camera_wheel_wasd_scaling_verifier` laeuft ohne Fehler mit (kein Ergebnismarker). Kuerzel m4p7: landscape_height 22/0, kulisse 48/0, surface_placement 27/0, Import 0 Fehlerzeilen.
- Nicht geprueft: Kamera in einem echten Einsatz auf der Satelliten-Karte (noch keine Massive mit Daten-Hoehe), und Schatten bei grossem Kameraabstand (Schattenweite haengt an der Groesse, bei Groesse 5,5 wuchs der Abstand nur um wenige Einheiten).

## Ergebnis zuerst (Stand vor dem Nachtrag)
- Massiv mit Landeplateau steht im Schaukasten (23 x 20 im Bildraum, 530 Felder, T = 16, echte Hoehe 12 statt 2,2-fach gezeichnet), dazu ein Kulisse-Massiv (T = 13, 115 Felder); die Umland-Bloecke sind jetzt 86 Kulisse-Massive (T 13/16).
- **Ein Pruefer rot:** `schaukasten_hoehe_verifier` 36/1. Rot ist meine neue Pruefung "Wandkrone liegt auf T": 98 Kronenfelder, bei 20 bis 25 liegt die Feldmitte mehr als 0,35 unter T (bis 6,5 tiefer). Ursache: die Krone ist ein Feld breit; die Kantenglaettung (A2 R7) zieht Eckfelder mit mehreren Haldennachbarn in die Wand. Warp (0,12) und Glaettung (0,25) zu senken aenderte kaum etwas (21/20 Felder), also zurueckgestellt auf A2 R8. Im Bild sind es kleine Zacken an der Oberkante, Randfeld und Oberseite sind exakt. Ich habe die Pruefung NICHT gelockert (die Berechtigungspruefung hat das Lockern abgelehnt). Entscheidung der Leitung: Pruefung auf Anteil umstellen, oder Krone zwei Felder breit (Entwurf A aendern), oder Eckfelder im Feld nachziehen.
- Andere Pruefer auf dem Endstand: `landscape_height_verifier` 22/0, `landscape_kulisse_verifier` 48/0, `landscape_surface_placement_verifier` 27/0; kopfloser Import 0 Fehlerzeilen.

## Konstante (Leitung 12:3x)
Landeflaeche = mindestens **7 Felder mit Ring >= 7** (`LAND_MIN_RING`, `LAND_MIN_FIELDS` in `massif_layout.gd` und `tools/schaukasten_karte_bauen.py`); Rumpfrand `LAND_MARGIN` 3. Das Schaukasten-Massiv hat 110 Landemitten (eine Flaeche), die Kulisse keine.

## Was geaendert wurde
- `scripts/terrain/massif_layout.gd` (neu): reine Rechnung. Sperrfelder (nicht begehbar, sichtsperrend, ohne Objekt, Stufe >= 2, keine Strasse/Pad) = Massiv; umschlossene Flaeche (Flutung erreicht nie ein Feld ohne Karte, Stufe >= 2) = Oberseite; Ring = Abstand zum Aussen (1 Halde aussen, 2 innen, 3 Wandkrone, 4 Randfeld, ab 5 Oberseite); Landeflaechen; Kulisse = Massiv ohne Landeflaeche. `for_registry` cacht je Registry-Revision (Besitzer + Revision), `compute(tiles)` ohne Cache. Hilfen `halde_level`, `crown_level`.
- `landscape_height_field.gd`: `MASSIF_SCALE` 1,0; Massiv und Oberseite aus dem Layout (`_apply_layout`); Halde nur von aussen gezaehlt, Hoehen aus den Daten (`_fill_halde` und `HALDE_SHARE` entfernt); Wandkrone buendig auf T (keine Kante Krone/Randfeld); neue Markierungen `F_MASSIF_TOP`, `F_LAND` (Flaggen jetzt 32 Bit); Platten, Farbe und Relief auch auf der Oberseite, auf Landeflaechen Plattenversatz 0,035 und Kleinrelief x0,25 (gemessen groesste Abweichung von der Standhoehe 0,045 auf den Landemitten, Kernkreis exakt); Warp/Bruch nur am Massiv (Krone); Uebersicht mit demselben Hangfuss wie die Nahsicht.
- `tools/schaukasten_karte_bauen.py`: Ringe, Massiv, Kulisse, Umland-Massive, Erreichbarkeits-Pruefungen (Boden nie nach oben, Oberseite in sich verbunden). Karte `maps/schaukasten_gelaende.json` neu (5,4 MB).
- `schaukasten_hoehe_verifier` (37 Pruefungen): Ringdaten, Randfeld Deckung 25, Oberseite offen, feste Regel auch oben, Boden -> Oberseite kein Weg, Halde/Krone nicht begehbar, Wandkanten, Landeflaeche, Cache.
- `schaukasten_capture_probe.gd`: Schuesse `z34_massiv`, `massiv_nah` (drei Figuren: zwei Randfeld, eine Oberseite), z9 fuer das grosse Massiv; `tools/schaukasten_tafel.py`: Option `--namen`.

## Zahlen (A0, Spiel/Ziel, Tafel)
z9 Saett 75/74, Hell 45/42, Dunkel 12,3/7,3; z34 76/76, 46/45, Dunkel 7,3/1,5 (mehr Schatten durch das hoehere Massiv); z120 77/72, 44/46, Dunkel 15/3. Aufnahme: laden 16 s, gesamt 41 s (5 Bilder).

## Bekanntes / Offen
- Kameragroesse unter ~18 schneidet das Gelaende oben ab: die orthogonale Kamera steht dann unter der Oberseite (12). Gilt fuer jede Naheinstellung auf ein hohes Massiv, nicht nur die Probe.
- Bis zum Schreiben der Satelliten-Karte (Schritt 3) zeichnen die heutigen Massive ohne Daten-Halde glatt auf ihre echte Hoehe (6 statt 13, kein Schuttkegel).
- Hexmodus (Schalter aus): Saeulen der Stufe 16, Bilder `hex\`.
- Schatten im Hexmodus fehlen weiter (A2-Befund).
