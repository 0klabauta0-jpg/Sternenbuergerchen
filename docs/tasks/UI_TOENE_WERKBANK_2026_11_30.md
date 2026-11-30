# UI-Töne: Vermessung und Werkbank (30.11.2026)

## Ziel / Problem
Die Bedientöne (Klick im Hauptmenü und überall) klingen laut Björn „zu billig“. Bevor neue Töne eingebaut werden, sollen die jetzigen vermessen und Kandidaten zum Anhören und Auswählen bereitgestellt werden.

## Ursache (Messung 30.11.2026, ffmpeg + numpy)
Gemessen an `Assets/used/audio/kenney_all_in_one/ui/*.ogg` (Zuordnung siehe `scripts/ui/ui_sound.gd`, `data/audio_sfx_catalog.json`):
- Lautheit uneinheitlich: Klick im Spiel etwa −38 dBFS RMS (−29 Datei, −9 Katalog), Bestätigen etwa −19 dBFS. Fast 20 dB Abstand.
- `ui_warning_error_01` übersteuert (Spitze +3,7 dBFS).
- `ui_switch_soft_01` hat 76 ms Stille vor dem Ton.
- Ablegen, Alarm und Meldung haben 55–65 % Energie über 4 kHz (dünn, blechern).
- Die sechs Töne stammen aus drei Kenney-Paketen mit verschiedenen Klangfamilien (Sinus-Treppe, Rechteck-Brummen, Rauschen).

## Umfang
- Kandidaten aus der lokalen Kenney-Sammlung (Interface Sounds, UI Audio, CC0) je Rolle auswählen.
- Je Kandidat eine Rohfassung und eine Feinschliff-Fassung: Stille vorn weg, Hochpass 90 Hz, Tiefpass 7 kHz, 20 ms Ausblenden, Lautheit auf Rollenziel (Klick −26, Ablegen/Abgelehnt −24, Bestätigen/Meldung −22, Alarm −20 dBFS RMS).
- Workbench `docs/reports/ui_toene_werkbank_20261130.html` nach `docs/dev/html_report_workbench_contract.md`: anhören, Gewinner und Fassung wählen, Lautstärke und Tonhöhe je Rolle, Satz und Klick-Serie mit ±3 % Streuung, `JSON exportieren`.
- Dateien unter `docs/reports/ui_toene_werkbank_20261130/` mit `.gdignore` (Godot importiert sie nicht).

## Nicht-Ziele
- Kein Einbau ins Spiel in diesem Schritt. Katalog, `UiSound` und `AudioEventBus` bleiben unverändert.
- Keine Musik, kein Triebwerk und keine Dauergeräusche (eigene Tasks, Reihenfolge: erst Sound, dann Musik).
- Keine neuen Auslöser (Hover, Slider), siehe Lücken in `docs/oberflaeche/o0-r1_und_toene-20261129.md`.

## Relevante Dokumente
- `docs/dev/audio_event_contract.md`
- `docs/dev/html_report_workbench_contract.md`
- `docs/oberflaeche/o0-r1_und_toene-20261129.md` (Bestand Bedientöne)
- `docs/tasks/TASK_242_audio_sfx_source_inventory_and_curated_import.md` (Kenney-Quelle)

## Akzeptanzkriterien
- Workbench öffnet lokal per `file://`. Alle Kandidaten spielen roh und fein ab, die Ist-Töne mit ihrer Katalog-Lautstärke.
- Je Rolle ist genau ein Gewinner wählbar. Der Export enthält Wahl, Fassung, Lautstärke, Tonhöhe und Messwerte unter `computed.auswahl`.
- Keine lokalen Benutzerpfade in den eingecheckten Dateien.

## Betroffene Dateien
- `docs/reports/ui_toene_werkbank_20261130.html` (neu)
- `docs/reports/ui_toene_werkbank_20261130/` (39 Kandidaten × roh/fein als Ogg, `daten.js`, `spek_ist_uebersicht.png`, `.gdignore`)
- `docs/tasks/UI_TOENE_WERKBANK_2026_11_30.md` (diese Datei)

## Lokale Prüfung
- Über einen lokalen HTTP-Server im Browser geprüft: Audiodateien laden (Dauer gelesen), 39 Zeilen, Gewinnerwahl exklusiv, Export mit allen sechs Rollen unter `computed.auswahl`.
- Messwerte stehen in `daten.js` (`mess_roh`, `mess_fein`).

## Folgeschritt
Björn wählt aus und exportiert das JSON. Danach: Gewinner nach `Assets/used/audio/` übernehmen, Katalogeinträge (`path`, `default_volume_db`, `random_pitch_range`) anpassen und einen Prüftest für die Lautheitsspanne der UI-Töne anlegen.

## Risiken / offene Punkte
- Lautheit von Tönen unter 400 ms ist als RMS über den hörbaren Teil gemessen, nicht als LUFS. Das ist für den Vergleich ausreichend, aber keine normgerechte Messung.
- Die Kenney-Auswahl ist begrenzt. Passt bei einer Rolle nichts, kommen Kandidaten aus dem Sonniss GDC Bundle oder aus einem KI-Werkzeug dazu (Entscheidung Björn).
