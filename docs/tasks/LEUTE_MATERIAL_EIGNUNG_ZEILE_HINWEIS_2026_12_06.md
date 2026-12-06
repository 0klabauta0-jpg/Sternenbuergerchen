# Leute und Material: Eignungszeichen, alte Leiste, Hinweisfenster (Playtest exe 53acf8ac7, 06.12.2026)

Quelle: Playtest-Befunde des Nutzers zur exe 53acf8ac7, Punkte 4, 5 und 6, dazu R4 und R6 aus der Fehlersuche vom 06.12.

## Ziel / Problem
4. **Eignungszeichen:** In „Leute und Material“ standen die Eignungszeichen („Eignung:“ + Rangmarker) in der Statuszeile. Diese Zeile liegt neben der Figurenvorschau, deshalb ragten die Zeichen in den Helm. Nutzerwunsch: neben „Hauptrolle: Truppführer“ oder über dem Helm, nicht in der Figur.
5. **Alte Leiste:** Unter dem Basislager stand die Leiste „Menge − 1 + / Ziel / Verschieben / Fach / Ausrüsten“. Seit es Drag and Drop gibt, braucht man sie nicht mehr. Nutzer: „dann kann man die eigentlich wegmachen.“
6. **Hinweisfenster:** Der Hilfetext hat sich vom Hinweispfeil gelöst und steht weit rechts. Er soll am Pfeil starten, verschiebbar sein und dort bleiben, wo der Spieler ihn hinlegt. Dazu gehören R6 (der Pfeil „Volltanken“ zeigt etwa 420 px neben den Knopf) und R4 (die Hinweiskarte verdeckt bei `m2_return_home` den Knopf „Schließen“).

## Ursache
- 4: `personnel_inventory_panel.gd` setzt `PersonnelBadges` in die Statuszeile. `_layout_body_slots` lässt die Figur 92 px vor dem Ende des Kopfblocks beginnen, damit sie auf gleicher Höhe neben dem Text steht. Status und Eignung lagen damit im Bereich der Figur.
- 5: Die Leiste stammt aus der Zeit vor Drag and Drop (`detach_storage`, Paket O7).

## Umfang
- 4: Die Eignungszeichen stehen in der neuen Zeile `PrimaryRoleLine` direkt rechts neben „Hauptrolle: …“. Die Figurenvorschau beginnt frühestens 6 px unter dieser Zeile. Bei gestapeltem Layout (schmale Spalte) stand die Figur schon vorher unter dem Kopfblock.
- 5: In der Heimatbasis (`detach_storage`) entfällt die Leiste. Die Hinweiszeile lautet „Gegenstand ziehen · mit Umschalt nur 1 Stück“. Zwei Funktionen gab es nur in der Leiste. Sie gehen jetzt per Ziehen (vom Dirigenten am 06.12. bestätigt):
  - Rucksack anlegen: einen Rucksack aus einem Lager auf den Stauraum neben der Figur ziehen.
  - Rucksack ablegen: den getragenen, leeren Rucksack-Block in ein Lager ziehen.
  - Beides nutzt denselben Befehl wie vorher: `inventory_equip` mit Fach `backpack`, Gegenstand `backpack` bzw. `none`.
- Das Detailfenster „Charakter ansehen“ (nicht abgelöstes Panel) behält seine Knöpfe.
- 6: Die Hinweiskarte startet am Pfeil, nicht mehr auf einem festen Ankerplatz (`scripts/ui/campaign_hint_arrow.gd`, `arrow_card_layout`):
  - Mit Pfeil hängt sie wie früher am Pfeilende. Liegt dort ein Infofeld, rutscht sie in die nächste freie Fläche.
  - Ist der Pfeil unterdrückt (offenes Fenster, Eckwinkel am Leisteneintrag), steht sie direkt neben dem Leisteneintrag.
  - Die festen Ankerplätze (Usability M1, B1/B2) gelten nur noch für Hinweise ohne Ziel und als Rückfall, wenn nahe am Ziel nichts frei ist.
  - **Verschieben:** Die ganze Karte ist ein Griff (`HintCardGrip`, Verschiebe-Zeiger). Die Knöpfe „Hinweise aus“ und „Verstanden“ liegen darüber und bleiben klickbar. Die abgelegte Lage gilt für alle folgenden Hinweise dieser Sitzung und bleibt im Fenster. Ein Doppelklick legt die Karte zurück an den Pfeil.
- R4: Ist am gewählten Platz kein Fleck ganz frei, rutscht die Karte in die nächste Fläche ohne Knöpfe, statt „Schließen“ zu verdecken.
- R6: Der Pfeil zeigt richtig. Laut `data/campaign_hint_arrows.json` ist sein Ziel seit „Volltanken“ der Knopf `RefuelFull`. Veraltet war `campaign_hint_arrows_flow_verifier`: Er prüfte noch den Mengenknopf `RefuelCraft`. Er folgt jetzt dem Ziel und wartet, bis ein frisch sichtbares Ziel gefunden ist (Neusuche höchstens alle 500 ms). Auch A1 („Platz“) prüft das jetzt so.

## Vertragsänderung
Usability M1 B2 („Karte auf festen Ankerplätzen“) wird ersetzt. Der Nutzer will am 06.12. ausdrücklich die Karte am Pfeil, verschiebbar, und sie bleibt, wo er sie hinlegt. Die Ankerplätze bleiben für Karten ohne Ziel.

## Nicht-Ziele
- Keine Änderung an Inventarregeln oder Befehlen (`singleplayer_supply_state.gd`). Die UI sendet weiter nur Befehle.
- Keine frei wählbare Menge per Ziehen. Ein Zug bewegt den ganzen Stapel, mit Umschalt genau 1 Stück. Für N Stück zieht man N-mal mit Umschalt.

## Zustandsbesitz
Er bleibt unverändert. Das Panel hält nur Anzeige- und Auswahlzustand. Ob ein Rucksack getragen wird (`capacity`, `armor_chip_capacity`), liest es aus dem Inventar-Schnappschuss des Owners.

## Akzeptanzkriterien
- [x] Die Eignungszeichen stehen in derselben Zeile rechts neben „Hauptrolle“ und überschneiden die Figurenvorschau nicht.
- [x] Die Figur beginnt unter der Eignungszeile.
- [x] In „Leute und Material“ sind Menge, Ziel, Verschieben, Fach und Ausrüsten nicht sichtbar, auch nicht, wenn eine Person gewählt ist.
- [x] Rucksack anlegen und ablegen gehen per Ziehen und senden denselben Befehl wie früher.
- [x] 6: Das Hinweisfenster startet am Pfeil, ist verschiebbar und bleibt am abgelegten Ort.
- [x] R4 ist auf Layout-Ebene geprüft.
- [x] R6 ist geprüft: Der Pfeil zeigt auf „Volltanken“.

## Betroffene Dateien
- `scripts/ui/components/personnel_inventory_panel.gd`
- `scripts/tests/personnel_badges_storage_bar_verifier.gd` (neu)
- `scripts/ui/campaign_hint_arrow.gd`
- `scripts/tests/hint_card_at_arrow_verifier.gd` (neu), `scripts/tests/hint_card_capture_probe.gd` (neu, Bildsonde)
- `scripts/tests/campaign_hint_arrows_flow_verifier.gd` (A1 wartet auf das Ziel, prüft Karte am Pfeil; A2 auf `RefuelFull`)

## Lokale Prüfung
- `personnel_badges_storage_bar_verifier`: vorher 7/10 (rot), nachher 24/0.
- `hint_card_at_arrow_verifier`: vorher Abbruch (Funktionen fehlten), nachher 21/0.
- `campaign_hint_arrows_flow_verifier`: vorher 41/4, nachher 44/2. Rot ist nur Teil C, umgebungsbedingt.
- Nachtrag „Personal“: Headless tritt der Fehler nicht auf; die neue Prüfung „A0: Karte … verdeckt keine Spaltenueberschrift“ im Flussprüfer ist Rückfallschutz. Beleg ist das gerenderte Bild `hinweis_nachher2/hinweis_1_auftrag_leiste_1280.png` (neues `vergleich_hinweis_1_auftrag_leiste.png`).
- Weitere Nachbarn: siehe Status in `docs/IMPLEMENTATION_STATUS.md`.
- Bilder der Hinweiskarte: `vergleich_hinweis_*.png` (vorher main 1084b3ce6, nachher), Bildsonde `hint_card_capture_probe.gd`.
- Vorher/Nachher-Bilder 1280×720 (`personnel_preview_capture_probe.gd`) liegen im Notizordner des Dirigenten unter `leute_material_hinweis/`.

## Risiken / offen
- Bei langer Rolle (z. B. „Landefährenpilot“) bricht „Eignung“ in eine eigene Zeile um. Die Figur beginnt dann unter dieser Zeile.
- Die Figur sitzt im breiten Layout rund 58 px tiefer. Die Ausrüstungskarte wird dadurch höher. Bei 1280×720 passt sie, die Spalte scrollt nicht.
- `guided_campaign_c_probe` (Beleg von R4) läuft in dieser Umgebung nicht. Die Skirmish-Fixture fehlt, die Sonde endet vor Mission 1. R4 ist nur auf Layout-Ebene geprüft (`hint_card_at_arrow_verifier`).
- Erledigt (Nachtrag 06.12.): Die Karte neben „Smart Mobile“ überdeckte bei offenem Leute-und-Material-Fenster ein Stück der Überschrift „Personal“. Ursache: Die Ausweichflächen wurden gerechnet, während das Fenster noch hereinglitt. Danach blieben sie abgeschnitten an alter Stelle stehen. `campaign_tutorial_presenter.gd` nimmt jetzt „Fensterbewegung läuft“ in den Schlüssel auf und rechnet nach dem Hereingleiten genau einmal neu.
- Die verschobene Lage ist pro Sitzung gemerkt, nicht im Spielstand.
- Das Ziehen des Rucksack-Blocks ist nur strukturell und über die Befehle geprüft. Ein echter Mauszug ist nicht geprüft.
