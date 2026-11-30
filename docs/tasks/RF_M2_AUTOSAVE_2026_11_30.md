# RF-M2 / RF-M2b: Aktiver Autosave profilieren und einstellbar machen (30.11.2026)

Branch `task/rf-m2-autosave-20261130`, Auftrag `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md` (Abschnitte 4 und M2) plus Zusatzauftrag M2b (Nutzer).

## Teil M2: Profil und Optimierung

### Ziel / Problem
`meta_layer_flow.gd::_process` stößt alle 5 Minuten `campaign_start_configuration.gd::save_active_checkpoint` an. Der Aufruf läuft synchron in einem Frame: Capture, JSON-Normalisierung, Rundlauf, zwei Validierungen (Welt und Szene, je einmal vor und einmal nach dem Serialisieren im Store), Schreiben mit Flush. Der Heimcheckpoint wird dabei mehrfach von Platte gelesen und geprüft. Frage: Wie lang ist der längste Frame, was dominiert, was ist vermeidbar.

### Methode
Probe `scripts/tests/m2_active_autosave_probe.gd` (Basis `pilot_stays_aboard_20261127_verifier.gd`): neue Kampagne, Auftrag `satellite_recovery`, echter Anflug und echte Landung auf `satellite_crash_site`, Pilot an Bord, Trupp draußen, danach zwei Sekunden Spielzeit. Gemessen wird der echte Aufruf `save_active_checkpoint` (derselbe wie im `_process` nach Ablauf des Timers; kein Fünf-Minuten-Warten nötig, der Aufruf ist vom Timer unabhängig), fünfmal hintereinander, Zeiten mit `Time.get_ticks_usec`. Teilzeiten werden daneben einzeln gemessen (jeweils derselbe Aufruf wie im Pfad). Lesevorgänge: ein statischer Zähler `real_loads` im Heimstore zählt die echten Plattenlesungen von `load_checkpoint` (dauerhaft drin, ein Integer-Inkrement). Isoliertes Profil über `run_godot.sh`.

### Szenario
Erste Landung der Kampagne mit Pilot an Bord (siehe oben). Aktive Datei 93.222 Byte, Heimdatei 39.031 bis 39.042 Byte. Ein „fortgeschrittenerer“ Stand als die Erstlandung ist im Verifier-Aufbau nicht ohne eigenen Spielverlauf herstellbar; die Zahlen gelten für diese Größe und skalieren grob mit ihr.

### Zahlen (ms, n = 5, Median / Max / Min)

| Teil | vorher | nachher |
|---|---|---|
| Gesamtaufruf `save_active_checkpoint` (= längster Frame) | 453,3 / 461,9 / 425,2 | 394,2 / 439,7 / 367,5 |
| Capture (einzeln) | 36,1 / 36,9 | 36,8 / 39,3 |
| Normalisierung | 7,0 | 7,5 |
| Stringify (kompakt) | 1,9 | 2,0 |
| JSON-Parse-Rundlauf | 2,9 | 2,7 |
| Welt-Preflight (`WORLD.prepare`, einzeln, mit Heimlesen) | 48,2 | 50,1 |
| Szenen-Preflight (`SCENE.prepare`, einzeln, mit Heimlesen) | 143,7 (112 bis 157) | 145,6 (116 bis 158) |
| Szenen-Validierung (`SCENE.validate`) | 1,3 | 1,4 |
| Heimcheckpoint einmal laden (Parse + Validierung) | 16,1 | 17,2 |
| SHA-256 der Heimdatei | 0,36 | 0,36 |
| Schreiben + Flush (Tmp-Datei) | 3,1 (einmal 89,4) | 3,2 |
| echte Plattenlesungen des Heimcheckpoints je Speichervorgang | 5 | 1 |

Die Einzelzeilen sind unabhängige Messungen derselben Stufen; die Summe der Einzelzeilen ergibt den Gesamtaufruf nicht exakt, weil die Validierung zweimal läuft (jeweils Welt + Szene, zusammen etwa 2 × 190 ms) und die Einzelmessungen im Gegensatz zum Gesamtaufruf nicht im Lesebereich liefen.

Last: Die Läufe waren über die gemeinsame Sperre serialisiert (kein zweiter Godot-Prozess gleichzeitig). Ob andere Prozesse auf dem Rechner liefen, ist nicht bekannt; die Streuung (Min bis Max der Szenen-Preflights 112 bis 158 ms) deutet auf etwas Last hin. Der Messlauf ist headless; `Engine.time_scale` 4 betrifft die Simulation, nicht die Messung in Mikrosekunden.

### Bewertung
Der Autosave ist als einzelner Frame deutlich spürbar: rund 0,45 s am Reviewstand, alle fünf Minuten. Über 80 Prozent entfallen auf die beiden Validierungen (Welt 48 ms und Szene rund 145 ms, je zweimal). Darin stecken die fachlichen Restore-Vorprüfungen von Bodenstand, Transport und Lebenszyklus (`ground.prepare_restore`, `lifecycle.prepare_restore`, `prepare_transport_checkpoint_candidate`); das sind Besitzstellen anderer Pakete (Transport-Checkpoint gehört zu S2) und werden hier nicht angefasst.

Vermeidbar innerhalb der erlaubten Eingriffe war das mehrfache Lesen des Heimstands: Capture (1), Welt-Preflight (1) und Szenen-Preflight (1) je Validierung, und die Validierung läuft zweimal, ergibt 5 Lesungen à 16 bis 17 ms, zusammen rund 80 ms.

### Umsetzung (gemessene Verbesserung)
`campaign_checkpoint_store.gd` bekommt einen Lesebereich (`begin_read_scope` / `end_read_scope`). Nur innerhalb eines Bereichs liefert `load_checkpoint` den Heimstand als tiefe Kopie aus dem Speicher, und nur wenn die SHA-256 der Datei dem zuletzt wirklich gelesenen Stand gleicht (0,36 ms); sonst wird neu gelesen. Der Bereich umschließt genau einen synchronen `save_active_checkpoint` und verwirft den Merker am Ende. Außerhalb des Bereichs ändert sich nichts. Atomare Ersetzung (Tmp-Datei, Flush, Rename), beide Validierungen und die Restore-Prüfungen bleiben unverändert.

Ergebnis: 5 Plattenlesungen auf 1, Gesamtaufruf Median 453,3 auf 394,2 ms (minus 59 ms, 13 Prozent), Min 425,2 auf 367,5 ms; das Maximum fiel von 461,9 auf 439,7 ms. Bei n = 5 und unbekannter Fremdlast ist der Abstand der Mediane größer als jede Streuung innerhalb der beiden Reihen (Reihen überlappen sich nur im Maximum der „nachher“-Reihe); er stimmt zur erwarteten Ersparnis (4 × 16 bis 17 ms).

Nicht angefasst, begründeter Verzicht: Asynchrone Verarbeitung. Der Verbleibende Anteil (zwei Restore-Vorprüfungen, zusammen rund 330 ms) arbeitet auf lebenden Szenenobjekten und müsste dort Eigentum, Veralterung und atomare Veröffentlichung neu regeln; das lässt sich ohne die Besitzer (S2 und Missionscontroller) nicht verantworten. Ebenfalls nicht angefasst: die zweite Validierung im Store (Prüfung im tatsächlich gespeicherten Zahlenbereich) und die erste, weil sie die Restore-Sicherheit tragen. Offen für einen Folgetask: Vorprüfungsergebnisse zwischen erster und zweiter Validierung nur dann wiederverwenden, wenn der Zahlenbereich nachweislich identisch ist (die Daten durchlaufen vor dem Store bereits den JSON-Rundlauf in `save_active_checkpoint`).

### Tests (Probe, 63 Prüfungen, `M2_AUTOSAVE passed=63 failed=0`)
- Lesebereich: zweiter Zugriff auf identische Datei liest nicht erneut; Änderung an der Kopie schlägt nicht auf den Merker durch; geänderte Datei wird neu gelesen; außerhalb des Bereichs wird jedes Mal gelesen.
- Fünf echte Autosaves in Folge: `ok`.
- Schreibfehler (Tmp-Ziel nicht öffnbar: `checkpoint_write_failed`; Ersetzen scheitert: `checkpoint_replace_failed`): aktive Datei bleibt byteweise gleich (SHA-256), weiterhin lesbar und gültig.
- Fortsetzen über frische Szene nach dem Autosave: Einsatz wird wiederhergestellt, Pilot an Bord, Besatzung draußen.

### Risiken / offen
- Der Lesebereich ist prozessweit statisch; er ist nur für synchrone, nicht verschachtelte Speichervorgänge gedacht (Zähler für Verschachtelung ist vorhanden). Ein Abbruch durch einen Fehler mitten im Speichern würde den Bereich offen lassen; die Sicherung ist der SHA-Vergleich je Zugriff, so bleibt auch dann ein veralteter Stand ausgeschlossen.
- Fehlende, im Hauptcheckout untrackte Assets im Worktree (Symbole, Soldaten-Texturen) erzeugen im Log Ladefehler und stören die Läufe nicht.

## Teil M2b: Autosave an- und abschaltbar, Intervall einstellbar

### Ziel
„Autosave soll in den Spieleinstellungen an- und abschaltbar sein, und das Intervall soll einstellbar sein.“

### Umfang
- `game_settings_contract.gd`: Schlüssel `autosave_enabled` (Standard an) und `autosave_interval_minutes` (Standard 5, erlaubt 2/5/10/15/30, andere endliche Zahlen auf den nächsten erlaubten Wert, sonst 5), Abschnitt `gameplay` der Einstellungsdatei, Leser `get_autosave_enabled` / `get_autosave_interval_minutes`, Schnappschuss. Einstellung, kein Spielstand.
- `global_escape_menu.gd` (Einstellungen im Spiel): Kontrollkästchen „Automatisch speichern (im Einsatz)“ und Auswahl „Alle N Minuten“ (bei Aus gesperrt) nach dem Muster der vorhandenen Schalter. Beim Anwenden wird der normalisierte Stand per Gruppenaufruf `autosave_settings_listeners` an den Fluss gegeben. Das Hauptmenü (`main_menu_screen.gd`, eigene Oberfläche, Gameplay-Abschnitt direkt nach „Respawns je Person“) hat dieselben zwei Bedienelemente: `AutosaveEnabledCheckButton` und `AutosaveIntervalOptionButton` (bei Aus gesperrt); „Auf Standard zurücksetzen“ setzt sie auf an / 5. Beide Menüs schreiben dieselbe Datei. Keine weiteren Layoutänderungen.
- `meta_layer_flow.gd`: Fluss liest beide Werte einmal in `_ready` und danach nur über `apply_autosave_settings`, nie pro Frame. Aus: kein zeitgesteuerter Einsatz-Autosave. Jede Änderung von Schalter oder Abstand setzt den Termin zurück, der nächste Autosave kommt also ein volles Intervall nach Wiedereinschalten bzw. Änderung. Der Wiederholungswert nach Fehlschlag (30 s) bleibt intern (`AUTOSAVE_RETRY_MSEC`). Das manuelle Speichern setzt den Termin auf ein volles Intervall.

### Abgrenzung: zeitgesteuerte Speicherungen
- Einsatz-Autosave (`_process`): Schalter und Intervall gelten.
- Heim-Checkpoint (`save_home_checkpoint`, jede Dienstwartung, nur bei Änderung): ereignisbasiert, bleibt unverändert und immer aktiv, weil der aktive Einsatzstand an seine SHA-256 gebunden ist und Fortsetzen ihn braucht. Im Hex-Boden-Modus drosselt `HEX_AUTOSAVE_INTERVAL_MSEC` (5 Minuten) nur den teuren Export dieses Heimstands; das ist eine Lastbremse, kein Spieler-Autosave, und gehört nicht zum Schalter.
- Ereignisbasierte Speicherungen (Landung, Speichern-Befehl, Beenden): unverändert.

### Tests
`m2b_autosave_setting_verifier.gd` (Vertrag: Standard, ungültige Werte, Speichern/Laden, kaputte Datei, Schnappschuss; Menü: Bedienelemente vorhanden, schreiben den Wert) und `m2b_autosave_flow_verifier.gd` (echte Landung; Aus: kein Autosave bei vorgestelltem Termin; Wiedereinschalten: Termin ein volles Intervall später; fälliger Termin: echter Autosave, Folgetermin im eingestellten Abstand; Menü gibt Stand an den Fluss). Bestehende Verifier: `task_226_main_menu_settings_shell_display_audio_input_gameplay`, `campaign_respawn_limit_setting_verifier`, `astra_menu_fixes_20261113`, `campaign_hex_autosave_interval_verifier`, `pilot_aboard_save_20261128_verifier`, `campaign_active_mission_continue_verifier`. Schlusszeilen (Arbeitszweig, isoliertes Profil mit `SB_REVIEW2_USER_DIR`):
- `m2b_autosave_setting_verifier`: `M2B_AUTOSAVE_SETTING passed=85 failed=0` (Vertrag, Escape-Menü, Hauptmenü inklusive Zurücksetzen)
- `m2b_autosave_flow_verifier`: `M2B_AUTOSAVE_FLOW passed=52 failed=0`
- `task_226_main_menu_settings_shell_display_audio_input_gameplay`: `=== RESULTS: 31 passed, 0 failed ===` (nach der Hauptmenü-Änderung)
- `campaign_respawn_limit_setting_verifier`: `CAMPAIGN_RESPAWN_LIMIT_SETTING passed=66 failed=0`
- `astra_menu_fixes_20261113`: `ASTRA_MENU_FIXES passed=60 failed=0`
- `campaign_hex_autosave_interval_verifier`: `CAMPAIGN_HEX_AUTOSAVE_INTERVAL passed=17 failed=0`
- `pilot_aboard_save_20261128_verifier`: `PILOT_ABOARD_SAVE passed=53 failed=0`
- `campaign_active_mission_continue_verifier`: `CAMPAIGN_ACTIVE_CONTINUE passed=89 failed=0`
- `m2_active_autosave_probe`: `M2_AUTOSAVE passed=63 failed=0`

## Pflichttabelle

| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| M2 Lesebereich Heimstand (`campaign_checkpoint_store.gd`, `campaign_start_configuration.gd`) | Autosave im Einsatz: Heimcheckpoint-Lesen und -Prüfen innerhalb eines Speichervorgangs | Heimstore liest weiterhin (Owner unverändert), nur der Mehrfachzugriff innerhalb eines Vorgangs entfällt | keiner – Autosave-Pfad Meta/Store | Capture und Preflights rufen unverändert `load_checkpoint` | `m2_active_autosave_probe`: 5 auf 1 Lesung, Mittel 453 auf 394 ms, Schreibfehler, Fortsetzen |
| M2b Einstellung Autosave (`game_settings_contract.gd`, `global_escape_menu.gd`, `meta_layer_flow.gd`) | Zeitgesteuerter Einsatz-Autosave: Schalter und Abstand | Konstanten 300000/30000 im Fluss → Einstellung im Vertrag, Flusswert nur Cache | keiner – Einstellung/Meta-Autosave-Takt | Fluss liest Cache; Menü meldet Änderungen | `m2b_autosave_setting_verifier`, `m2b_autosave_flow_verifier` |
