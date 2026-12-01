# Landschaft als Standard, in den Einstellungen abschaltbar (01.12.2026)

Status: umgesetzt auf Branch `task/landschaft-standard-20261201` (Basis main `c4aea50ab`).

## Ziel / Problem
Wunsch Björn: Die neue Geländegrafik (Paket L1–L4, „Gelände: Landschaft“) soll standardmäßig an sein und sich in den
Einstellungen abschalten lassen. Bisher war sie aus (`terrain_landscape` = false) und nur per Schalter einschaltbar.

## Ursache
- `game_settings_contract.gd` hatte den Standard `false`.
- Beim Speichern werden alle Einstellungen geschrieben. Jede vorhandene Datei (auch Björns) enthält daher
  `terrain_landscape=false`, obwohl nie bewusst gewählt. Nur den Standard zu ändern hätte bestehende Installationen nicht umgestellt.

## Umfang
- Standard `DEFAULT_TERRAIN_LANDSCAPE = true` im Einstellungsvertrag, im Menü-Rückfall und in `landscape_height_field.gd`.
- Einmalige Umstellung: neue Revision `display/terrain_landscape_revision = 2`. Fehlt sie in der Datei, gilt der gespeicherte
  Landschaftswert nicht, sondern der neue Standard. `save_settings` schreibt die Revision immer; danach zählt die Wahl im Menü.
- Schalter im Einstellungsmenü (`TerrainLandscapeCheckButton`, „Gelände: Landschaft (aus = Hexfelder)“) bleibt unverändert.
- Umgebungsvariable `SB_GELAENDE_LANDSCHAFT=0/1` für Prüfer/Aufnahmen geht weiter vor.

## Nicht-Ziele
Keine Änderung an der Landschaftsdarstellung selbst, keine Leistungsänderung.

## Relevante Dokumente
`docs/tasks/` Pakete Gelände L1–L4, `scripts/terrain/landscape_height_field.gd`, `scripts/ui/game_settings_contract.gd`.

## Akzeptanzkriterien
- Ohne Einstellungsdatei ist Landschaft an.
- Alte Datei mit `terrain_landscape=false` ohne Revision → einmalig an, andere Werte bleiben.
- Abschalten im Menü und Speichern → bleibt aus; wieder an → bleibt an.

## Lokale Prüfung
- Neu `landschaft_standard_verifier` 12/0.
- `task_226_main_menu_settings_shell_display_audio_input_gameplay` 31/0, `task_223_fog_of_war_modes_contract_and_settings` 39/0,
  `landscape_height_verifier` 22/0, `landscape_kulisse_verifier` 48/0, `landscape_surface_placement_verifier` 27/0,
  `landscape_mesh_determinism_verifier` 16/0, `rf_p1_anflug_einrichtung_verifier` 26/0, `editor_e1_eight_maps_load_verifier` 24/0.
- `m2b_autosave_setting_verifier` verweigert ohne Wegwerfprofil (Schutz, kein Fehler).

## Risiken / offene Punkte
- Landschaft gilt nur für regionale Hexkarten mit Ladestücken; andere Karten zeigen weiter Hexfelder.
- Prüfer ohne gesetzte Umgebungsvariable laufen jetzt mit Landschaft (Standard). Nicht alle Altprüfer wurden durchlaufen.
- Ladezeit mit Landschaft ist höher als mit Hexfeldern (siehe `ANKUNFT_MISSIONSAUFBAU_HAENGER_2026_11_30.md`).
