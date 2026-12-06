# Zoomgrenze im Einsatz einstellbar, F3 als Aktion (06.12.2026)

Quelle: Wunsch des Nutzers über den Dirigenten („Die Zoom-Grenze würde ich gerne in den Einstellungen einstellen können.“). Folgt auf [Kartenansicht im Einsatz](KARTENANSICHT_EINSATZ_2026_12_06.md). Branch `claude/mystifying-khorana-9edb3d`.

## Ziel / Problem

- Die Grenze beim Herauszoomen im Einsatz war fest 120. Der Spieler soll sie in den Spieleinstellungen wählen können.
- Die Bildrate-Anzeige hing an einer fest verdrahteten F3-Taste. Sie soll als Eingabeaktion eingetragen sein, damit die Tastenbelegungs-Tabelle sie anzeigen kann.

## Sinnhaftigkeit

- Weiter heraus zeigt mehr Karte, kostet aber mehr sichtbare Kartenstücke. Die Messung dazu steht in der Kartenansicht-Task.
- Das soll der Spieler selbst abwägen können. Der Standard bleibt bei 120.

## Umfang

- **`game_settings_contract.gd`:**
  - neuer Schlüssel `mission_zoom_limit`, Standard 120
  - Stufen 80, 100, 120, 160, 200, 260
  - neue Funktionen:
    - `normalize_mission_zoom_limit`: rastet auf die nächste Stufe; kaputte Werte geben 120
    - `mission_zoom_limit_label`
    - `load_mission_zoom_limit`
  - Der Wert steht im Snapshot unter „gameplay“, zusammen mit den Stufen.
  - Gespeichert wird in der Einstellungsdatei, nicht im Spielstand.
- **`terrain_map_3d_view.gd`:**
  - neue Funktionen `set_mission_zoom_limit` und `get_mission_zoom_limit_setting`
  - Eine neue Ansicht liest den Wert beim ersten Bedarf einmal aus den Einstellungen.
  - Im Einsatz gilt die Einstellung jetzt mit und ohne Nebel. Die Grenze „ganze Karte passt ins Bild“ gilt weiter.
  - Wird die Grenze gesenkt, zieht die Kamera sofort heran.
- **Spielmenü (`global_escape_menu.gd`):**
  - Auswahl „Zoomgrenze im Einsatz“ unter dem Speicherabstand
  - „Anwenden“ setzt die Grenze der laufenden Karte über die Gruppe `terrain_map_3d_views`, ohne Neustart.
  - F3 läuft über die Aktion `toggle_performance_overlay`. Fehlt die Aktion, gilt weiter die Taste F3.
- **Hauptmenü (`main_menu_screen.gd`):** dieselbe Auswahl unter „Abstand beim automatischen Speichern“. Sie wirkt ab dem nächsten Einsatz.
- **`project.godot`:** Aktion `toggle_performance_overlay` mit der physischen Taste F3.

## Nicht-Ziele

- Die Tastenbelegungs-Tabelle selbst baut die Sitzung „Tastenbelegung“ (`input_binding_catalog.gd`).
- Hier keine Änderung an `get_input_action_descriptors()` oder `_section_for_key`.
- Keine Zoomgrenze für Heimatbasis und Orbit. Dort gelten die eigenen Grenzen unverändert.
- Keine Änderung an Kartenstück-Streaming oder Nebel.

## Relevante Contracts / Dokumente

`docs/ARCHITECTURE.md` (UI sendet, Ansicht besitzt die Kamera), `docs/dev/ui_native_design_contract.md`, `docs/tasks/KARTENANSICHT_EINSATZ_2026_12_06.md`.

## Akzeptanzkriterien

- [x] Spielmenü und Hauptmenü bieten die Stufenwahl. Standard ist 120.
- [x] Der Wert wird in den Einstellungen gespeichert und gelesen.
- [x] Im Spielmenü wirkt „Anwenden“ sofort auf die laufende Karte, aus dem Hauptmenü ab dem nächsten Einsatz.
- [x] Eine niedrigere Grenze zieht die Kamera sofort heran. Eine höhere erlaubt weiter heraus, höchstens bis die ganze Karte ins Bild passt.
- [x] F3 ist als Aktion `toggle_performance_overlay` eingetragen und schaltet die Anzeige weiter um.

## Betroffene Dateien

- `scripts/ui/game_settings_contract.gd`
- `scripts/terrain/terrain_map_3d_view.gd`
- `scripts/ui/global_escape_menu.gd`
- `scripts/ui/main_menu_screen.gd`
- `project.godot`
- `scripts/tests/karten_ansicht_einsatz_verifier.gd`
- `scripts/tests/zoomgrenze_einstellung_capture_probe.gd` (neu, Bildlauf)

## Lokale Prüfung

- **`karten_ansicht_einsatz_verifier` 36/0.** Neu geprüft:
  - Standard, Einrasten und kaputte Werte
  - Speichern und Lesen
  - Snapshot
  - Senken und Anheben an der echten Ansicht
  - „Anwenden“ im Spielmenü
  - F3-Aktion
- **Weitere Verifier:**
  - `task_226_main_menu_settings_shell_display_audio_input_gameplay` 31/0
  - `einstellungen_st3_st6_20261205_verifier` 10/0
  - `m2b_autosave_setting_verifier` 85/0, mit Wegwerf-Profil unter `%TEMP%\sb_*`
- Der Editorstart läuft kopflos ohne Skriptfehler.
- Die Porträtfehler `crew_m`/`crew_n` kommen aus dem gemeinsamen Importcache. Sie sind bekannt und nicht neu.
- **Bildlauf** `zoomgrenze_einstellung_capture_probe` (Vulkan, 1920×1080): Hauptmenü, Spielmenü und Spielmenü mit offener Auswahl. Die Bilder liegen im Notizordner des Dirigenten unter `kartenansicht_einsatz/zoomgrenze_*.png`.
- Ein Vorher-Bild gibt es nicht, weil das Bedienelement neu ist.

## Risiken / offene Punkte

- **Verhaltensänderung:** Einsätze ohne Nebel waren bisher nur durch die Kartengröße begrenzt, also bis 520. Jetzt gilt auch dort die Einstellung, als Standard 120.
- **Last:** Stufen über 120 zeigen mehr Kartenstücke. Das ist im Spiel nicht gemessen. Die Stufe 260 ist deshalb mit „mehr Last“ beschriftet.
