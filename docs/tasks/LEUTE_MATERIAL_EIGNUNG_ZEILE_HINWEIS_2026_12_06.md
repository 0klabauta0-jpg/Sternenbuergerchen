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
- 5: In der Heimatbasis (`detach_storage`) entfällt die Leiste. Die Hinweiszeile lautet „Gegenstand ziehen · mit Umschalt nur 1 Stück“. Zwei Funktionen gab es nur in der Leiste. Sie gehen jetzt per Ziehen (dem Dirigenten am 06.12. vorgelegt):
  - Rucksack anlegen: einen Rucksack aus einem Lager auf den Stauraum neben der Figur ziehen.
  - Rucksack ablegen: den getragenen, leeren Rucksack-Block in ein Lager ziehen.
  - Beides nutzt denselben Befehl wie vorher: `inventory_equip` mit Fach `backpack`, Gegenstand `backpack` bzw. `none`.
- Das Detailfenster „Charakter ansehen“ (nicht abgelöstes Panel) behält seine Knöpfe.
- 6: siehe Abschnitt unten.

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
- [ ] 6: Das Hinweisfenster startet am Pfeil, ist verschiebbar und bleibt am abgelegten Ort. R6 und R4 sind grün.

## Betroffene Dateien
- `scripts/ui/components/personnel_inventory_panel.gd`
- `scripts/tests/personnel_badges_storage_bar_verifier.gd` (neu)

## Lokale Prüfung
- `personnel_badges_storage_bar_verifier`: vorher 7/10 (rot), nachher 24/0.
- Nachbarn: siehe Status in `docs/IMPLEMENTATION_STATUS.md`.
- Vorher/Nachher-Bilder 1280×720 (`personnel_preview_capture_probe.gd`) liegen im Notizordner des Dirigenten unter `leute_material_hinweis/`.

## Risiken / offen
- Bei langer Rolle (z. B. „Landefährenpilot“) bricht „Eignung“ in eine eigene Zeile um. Die Figur beginnt dann unter dieser Zeile.
- Die Figur sitzt im breiten Layout rund 58 px tiefer. Die Ausrüstungskarte wird dadurch höher. Bei 1280×720 passt sie, die Spalte scrollt nicht.
- Das Ziehen des Rucksack-Blocks ist nur strukturell und über die Befehle geprüft. Ein echter Mauszug ist nicht geprüft.
