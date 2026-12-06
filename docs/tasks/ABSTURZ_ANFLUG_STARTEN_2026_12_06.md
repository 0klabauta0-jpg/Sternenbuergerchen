# Absturz nach „Anflug starten“ (06.12.2026)

## Ziel / Problem
Spielrunde 06.12.2026 mit `Sternenbuergerchen_2026_12_06\Sternenbuergerchen.exe` (Stand 101f6bbc4): Sternkarte → Sprung zum Satellitenplaneten →
Orbitdurchflug mit Automatik läuft durch → Klick auf „Anflug starten“ → harter Absturz. Windows meldet APPCRASH 01:55:24,
Ausnahme `0xc0000005` (Zugriffsverletzung) in `Sternenbuergerchen.exe` bei Offset `0x1f40ba2`. Ziel: Ursache finden und beheben, Ablauf inklusive
Doppelklick durch einen Prüfer absichern.

## Befundlage
- Minidump: nicht mehr vorhanden (`C:\ProgramData\Microsoft\Windows\WER\Temp\` leer). Erhalten ist nur der WER-Bericht unter
  `WER\ReportArchive\AppCrash_Sternenbuergerch_b37cfe…` (Signatur wie oben, ohne Stack). Das offizielle Exportvorlagen-Binary hat keine Symbole.
- Godot-Log des Laufs: verloren (siehe Nebenbefund).
- Der Orbitdurchflug (Automatik/Handflug) ist kopflos ohne Umgebungsvariablen **aus** (`meta_layer_flow.gd`, `_surface_orbit_path_enabled` nur mit
  Bildschirm). Kein Ablaufprüfer ohne `CAMPAIGN_ACTIVE_TEST_ONLY=1`/`CAMPAIGN_ACTIVE_TEST_ORBIT=1` fährt diesen Weg.

## Umfang
- Codepfad Sternkarte `_begin_approach` → Adapter `space_begin_approach` (vorgemerkter Anflug am Planetentor, `_finish_surface_orbit_approach`)
  → `MetaLayerFlow._begin_space_approach` / `_finish_space_approach` → Einsatzszene.
- Ursache beheben, Prüfer `scripts/tests/anflug_doppelklick_verifier.gd` (Durchflug an, Automatik, Klick auf den echten Knopf, Doppelklick).

## Nicht-Ziele
- Kein Umbau der Anflugvorbereitung oder des Orbitdurchflugs über die Ursache hinaus.
- Keine Dateien der parallelen Sitzungen (Heimatbasis-Menüs, „Leute und Material“, 3D-Basis).

## Relevante Dokumente
- `docs/dev/orbit_*`-Verträge, `docs/tasks/USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md`

## Akzeptanzkriterien
- Ablauf Sprung → Automatik → „Anflug starten“ (auch doppelt, auch einmal während der Automatik) endet ohne Absturz in genau einem Einsatz.
- Weitere Klicks nach angenommenem Anflug werden abgelehnt, ohne zweiten Anflug.

## Betroffene Dateien
- `scripts/tests/anflug_doppelklick_verifier.gd` (neu; Kampagnenprobe kam nicht bis zum Anflug, nur im Notizordner)
- `scripts/terrain/place_reference_dressing.gd`, `scripts/terrain/frontier_gm01_layout.gd` (Fix)
- `scripts/tests/anflug_modell_fehlt_verifier.gd` (neu, Kriterien-Prüfer zum Fix)

## Lokale Prüfung
- `anflug_doppelklick_verifier` kopflos (Varianten `ANFLUG_VARIANT=pending|arrived`) und mit Fenster (`--resolution 1280x720`).

## Nebenbefund: Absturzlogs gehen verloren
exe, Editor und alle Prüferläufe schreiben nach `%APPDATA%\Godot\app_userdata\Sternenbuergerchen\logs`; die Rotation behält 5 Dateien
(`debug/file_logging/max_log_files`). Nach einem Absturz überschreiben die nächsten Prüferläufe das Log binnen Minuten.
Vorschlag (klein): Prüferläufe bekommen immer ein eigenes `--log-file` (im Skill `sternenbuergerchen-godot` und im Manifest-Runner als Vorgabe),
und/oder die exe-Exporte setzen `debug/file_logging/max_log_files` höher (z. B. 30). Nicht umgesetzt, solange nicht bestätigt.

## Risiken / offene Punkte
- Ohne Dump und Log ist die Ursache nur über Nachstellung zu belegen.

## Ergebnis
**Ursache:** Beim Anflug baut die Kartenvorbereitung die Ortsausstattung der Absturzstelle (`place_reference_dressing.build`). In der exe
fehlen in der `.pck` die beim Import extrahierten GLB-Texturen (nicht in Git, `embedded_image_handling=1`), darum liefert
`load(model) as PackedScene` null. `instantiate()` auf null meldet im Editor nur „Cannot call method 'instantiate' on a null value“; die
Release-Vorlage prüft den validierten Aufruf nicht und stürzt mit 0xc0000005 ab. Nachweis: Sitzung „Fehlersuche: exe durchspielen“ (Release-exe
3/3 Abstürze direkt nach „Failed loading resource …frachtcontainer_01.glb“ in `frontier_gm01_layout.gd:516`, Debug-Vorlage mit derselben `.pck`
nur Skriptfehler); meine Fensterläufe zeigten dieselbe Meldung in `place_reference_dressing.gd:56/89`, ohne Absturz (Editorbinary).
Der Orbitdurchflug, die Automatik und der Doppelklick sind unbeteiligt (Prüfer `anflug_doppelklick_verifier` 37/0 mit Fenster).

**Fix (Zustandsbesitz unverändert, nur Darstellung):** Beide Dateien laden Modelle über `_instance_or_null(path)`: null → `push_error` mit Pfad,
das Stück wird weggelassen (Gebäude mit Eigenmodell, Gebäudemodell, Requisite; GM01: Feldgebäude mit leerem Anker, Generator, Mast, Container).
Leere Zugangsanker überschreiben die Vorgaben nicht. Fehlt ein Modell, fehlt auch sein Blocker; das ist sichtbar gemeldet und besser als ein Absturz.

**Nicht behoben (eigener Auftrag, Befunde der exe-Fehlersuche):** Exportlücke selbst – extrahierte GLB-Texturen und `heightmap_plateaus_3.f32`
fehlen in der `.pck`. Weitere `load(...).instantiate()`-Stellen ohne Null-Prüfung (14 außerhalb der Tests, z. B. `frontier_worklife.gd:87`,
`location_resource_visuals.gd:19`) bleiben, solange ihre Modelle exportiert werden.

**Prüfung:** `anflug_modell_fehlt_verifier` vorher 3/2 mit „Cannot call method 'instantiate' on a null value“, nachher 8/0 (die zwei
`ERROR: …Modell nicht ladbar, uebersprungen`-Zeilen sind die erwartete Meldung). `anflug_doppelklick_verifier` mit Fenster 37/0 (auch ohne `.f32`).
