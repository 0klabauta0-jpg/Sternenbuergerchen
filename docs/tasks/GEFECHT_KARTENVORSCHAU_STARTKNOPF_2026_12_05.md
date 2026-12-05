# Gefecht: Kartenvorschau, Angaben und Startknopf, 05.12.2026

## Ziel / Problem

Paket F aus [USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05](USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md): Im
Hauptmenü unter „Gefecht“ sieht man nur Kartennamen. Es fehlen eine Kartenvorschau, Angaben zu Größe und Gegnern und
ein ausdrücklicher Startknopf. Bisher startete ein Klick auf eine Truppenvorlage („Früh“, „Mittel“, „Spät“) oder
„Mit eigenem Team starten“ sofort das Gefecht. Der Nutzer hat die Kartenvorschau ausdrücklich bestätigt.

## Ursache

`MainMenuScreen._ensure_skirmish_entry` baut nur Umschaltknöpfe für die Karte und Startknöpfe je Truppe. Eine
Zusammenfassung der gewählten Karte gab es nicht.

## Umfang

- Neben der Menüleiste erscheint bei geöffnetem „Gefecht“ ein Feld „Gefecht“ mit
  - Draufsicht der gewählten Karte, erzeugt aus den Kartendaten (Felder, Höhen, Oberflächen, Marker) in derselben
    Ausrichtung wie im Spiel: Weltprojektion von `TerrainRegistry.grid_to_world`, Kamera 45°. Ein Rechteck in
    versetzten Zeilen (odd-r) erscheint dadurch als Parallelogramm mit Kanten parallel zu den Gebäudekanten.
  - Größe: Spalten × Zeilen in versetzten Zeilen, gezählt aus den Feldern der Karte.
  - Gegner: Anzahl Operatoren und Gruppen aus `enemy_groups` des Einsatzes, sonst „keine Gegner“.
  - Zeitlimit aus dem Gefecht-Katalog (`SkirmishStartConfiguration.SKIRMISH_MAPS`).
  - gewählte Truppe und Knopf „Gefecht starten“.
- Truppenvorlagen und „Eigenes Team“ wählen nur noch die Truppe; gestartet wird über „Gefecht starten“.
  „Mit Punktebudget zusammenstellen“ bleibt ein Dialog mit eigenem Start.
- Ohne gewählte Karte ist „Gefecht starten“ gesperrt.
- Die Vorschau entsteht einmal je Karte in einem Hintergrund-Thread (Karten bis 25 MB) und wird im Speicher und unter
  `user://cache/skirmish_map_previews/` mit Dateigröße und Änderungszeit als Schlüssel abgelegt. Nichts läuft pro Frame.

## Nicht-Ziele

- Keine Änderung an Karten, Einsätzen, Startvertrag (`GameStartContract`) oder Gefechtsablauf.
- Kein Umbau des Hauptmenüs (Paket D), keine Texte anderer Bereiche.
- Nicht angefasst: `terrain_map_3d_view.gd`, `homebase_screen.gd`, Ladebildschirm, `maps/*`, `singleplayer_*`,
  `polisa_station_screen.gd`, `data/campaign_hint_arrows.json`, `mission_tactical_sandbox_controller.gd`.

## Zustandsbesitz

Das Feld liest nur: Kartendatei, Einsatzdatei und Katalog. Die Wahl von Karte und Truppe bleibt wie bisher eine
Menüauswahl bis zum Start; die Startwahrheit liegt weiter im `GameStartContract`.

## Relevante Dokumente

- `docs/dev/player_terminology_contract.md` (Operatoren, Trupp)
- `docs/dev/ui_native_design_contract.md` (mindestens 13 px Schrift, Bildbeleg getrennt von Strukturprüfung)
- `docs/tasks/BASIS_KARTE_RECHTECK_2026_12_05.md` (Zielform der Karten)

## Akzeptanzkriterien

1. Für jede angebotene Gefecht-Karte erscheint nach der Wahl eine Vorschau (Bild nicht leer, mehr als ein Farbton).
2. Größe, Gegnerzahl und Zeitlimit stimmen mit Karten-, Einsatz- und Katalogdaten überein.
3. Die Vorschau eines odd-r-Rechtecks ist ein Parallelogramm in Spielausrichtung (Ecken aus der Weltprojektion).
4. „Gefecht starten“ startet mit gewählter Karte und Truppe; ohne Karte ist der Knopf gesperrt.
5. Ein zweiter Aufruf derselben Karte nutzt den Cache (kein neuer Thread).
6. Alle Texte deutsch, Schrift mindestens 13 px.
7. Bildbelege bei 1280×720 und 1920×1080 angesehen.

## Betroffene Dateien

- `scripts/ui/skirmish_map_preview_builder.gd` (neu): Lesen der Daten, Bild erzeugen, Cache
- `scripts/ui/skirmish_map_preview_panel.gd` (neu): Feld mit Vorschau, Angaben, Startknopf
- `scripts/ui/main_menu_screen.gd`: Truppenwahl statt Sofortstart, Feld einbinden
- `scripts/tests/skirmish_map_preview_probe.gd` (neu): Prüfer
- Bestehende Tests, die eine Truppe drücken und den Start erwarten, drücken danach „Gefecht starten“.

## Lokale Prüfung

- `skirmish_map_preview_probe.gd` (kopflos, unter 60 s)
- `skirmish_prepared_starts_test.gd`, `skirmish_map_start_test.gd`
- Bildbelege mit `skirmish_map_preview_capture.gd` bei 1280×720 und 1920×1080

## Risiken / offene Punkte

- Erste Vorschau einer 25-MB-Karte braucht einige Sekunden im Hintergrund; das Feld zeigt solange „Vorschau wird
  erstellt …“.
- Andere Sitzungen formen Karten um; der Cache-Schlüssel aus Größe und Änderungszeit erneuert die Vorschau dann.

## Ergebnis

- `skirmish_map_preview_probe` 0/2 (rot, Feld fehlte) → 62/0, rund 15 s ohne Cache.
- Nachbarn: `skirmish_prepared_starts_test` 209/0, `campaign_menu_start_test` 43/0.
- `skirmish_map_start_test` nach 110 s abgebrochen (echte Einsatzstarts je Karte), bis dahin kein FAIL. R14-Proben und
  `frontier_main_startup_verifier` nicht gelaufen (lange Läufe); dort wurde nur der Druck auf „Gefecht starten“ ergänzt.
- Bildbelege in `docs/qa/gefecht_kartenvorschau_20261205/` angesehen. Erste Vorschau einer 25-MB-Karte im Fenster
  2,4–3,1 s.
- Die `.uid`-Dateien der neuen Skripte fehlen noch; sie entstehen beim nächsten Editorstart (hier nicht gestartet,
  weil der Importordner nur lesend eingebunden ist).
