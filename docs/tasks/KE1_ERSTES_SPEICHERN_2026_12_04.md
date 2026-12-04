# KE1: Erstes Speichern scheitert einmal, Pfad bleibt gesperrt

## Ziel und Problem
Befund KE1 aus `docs/reports/CODEREVIEW_2026_12_04.html`. Scheitert beim allerersten Speichern einer noch nicht vorhandenen Datei das Verschieben der Temp-Datei einmal (etwa weil ein Virenscanner die frische Temp-Datei kurz offen haelt), meldet `scripts/core/atomic_file_writer.gd` `ERR_BUSY`, behaelt den Sperrordner `<datei>.write-lock` und die Temp-Datei. Jeder weitere Versuch scheitert an der Sperre. Betroffen sind z. B. eine neue Kampagne oder eine neu angelegte Karte im Editor.

## Ursache
Der native Austausch (`native/file_io/src/native_file_exchange.cpp`) verschiebt bei fehlendem Ziel mit `MoveFileExW`. Scheitert das, ist `target_present` falsch, weil das Ziel nie existierte. GDScript wertet `target_present == false` immer als „Ziel ging beim Austausch verloren" und haelt Sperre und Temp-Datei zur Handrettung fest. „Ziel war nie da" und „Ziel ging verloren" sind dort nicht unterscheidbar.

## Umfang
- In `_write_bytes_locked` vor dem Austausch festhalten, ob das Ziel nachweislich fehlte (`file_version(...) == "missing"`, also Oeffnen mit `ERR_FILE_NOT_FOUND`). Jeder andere Lesefehler gilt vorsichtig als „Ziel war da".
- Fehlte das Ziel, scheitert der Austausch, bleibt keine Sicherung zurueck und ist danach weiterhin kein Ziel vorhanden: Temp-Datei loeschen, gewoehnlichen Schreibfehler `ERR_FILE_CANT_WRITE` melden; `write_bytes` gibt die Sperre wie bei jedem anderen Schreibfehler frei.
- Zwischenzustaende bleiben beim bestehenden Verhalten: Sicherung behalten → `ERR_BUSY` wie bisher (Zweig steht davor). Ziel nach dem Fehlschlag doch vorhanden → bestehender Zweig `ERR_FILE_CANT_WRITE`, Temp-Datei wird geloescht, das fremde Ziel bleibt unberuehrt.

## Nicht-Ziele
- Keine Aenderung am C++-Teil, kein Neubau der DLL.
- Verwaiste Sperren nach Absturz (Besitzer/Zeitstempel), Kampagnensperre, Meldungstexte bleiben unberuehrt.
- Das Behalten von Sperre und Sicherung bzw. Temp-Datei, wenn ein vorhandenes Ziel beim Austausch verloren geht, bleibt unveraendert (`review_atomic_crash_restart_verifier`, `review_atomic_save_locked_verifier`).

## Zustandsbesitz
Der Zustandsbesitz bleibt unveraendert: `atomic_file_writer.gd` besitzt weiterhin allein Temp-Datei und Sperrordner eines Schreibvorgangs; neu ist nur eine lokale Merkvariable innerhalb eines Aufrufs.

## Relevante Dokumente
- `docs/reports/CODEREVIEW_2026_12_04.html` (KE1)
- `scripts/tests/review2_isolated_user_guard.gd` (Wegwerfprofil fuer Verifier)

## Akzeptanzkriterien
- Erstes Speichern, Austausch scheitert einmal ohne entstandenes Ziel: Rueckgabe ist ein gewoehnlicher Fehler (nicht `ERR_BUSY`), keine Sperre, keine Temp-Datei; der zweite Versuch gelingt und schreibt den Inhalt.
- Gegenfall: vorhandenes Ziel geht beim Austausch verloren → weiterhin `ERR_BUSY`, Sperre bleibt, Wiederholung wird abgewiesen.
- Gegenfall: Ziel fehlte, nach dem Fehlschlag existiert aber ein fremdes Ziel → fremdes Ziel bleibt unveraendert, Sperre frei, keine Temp-Datei.

## Betroffene Dateien
- `scripts/core/atomic_file_writer.gd`
- `scripts/tests/review_atomic_save_locked_verifier.gd`

## Lokale Pruefung
Im Wegwerfprofil (`APPDATA` auf neuen Ordner `%TEMP%\sb_*`, `SB_REVIEW2_USER_DIR`): `review_atomic_save_locked_verifier` erst rot auf unveraendertem Schreiber, danach gruen. Nachbarn: `review_atomic_crash_restart_verifier`, `review_atomic_no_extension_verifier`, `review_atomic_windows_long_path_verifier`, `review_campaign_checkpoint_lock_verifier`, `review_long_filename_verifier` vorher/nachher.

## Ergebnis 04.12.2026
Basis `ca18b0c5b` (`origin/main`). Alle Laeufe in Wegwerfprofilen `%TEMP%\sb_ke1_*`, ohne `SCRIPT ERROR`, `Parse Error` oder `ERROR:`.
- Umsetzung: Die Vorabpruefung oeffnet das Ziel nur lesend (kein Hash). Der neue Zweig greift nur, wenn der Austausch scheitert, keine Sicherung bleibt, der native Teil kein Ziel meldet, das Ziel vorher nachweislich fehlte und auch danach fehlt. Sonst bleiben die bisherigen Zweige.
- `review_atomic_save_locked_verifier` vorher 45/50 (`failures=5`, Rueckgabe 44 = `ERR_BUSY`), danach 50/50 (`failures=0`).
- Nachbarn vorher und nachher je PASS, Exit 0: `review_campaign_checkpoint_lock_verifier`, `review_checkpoint_replace_failure_verifier`, `review_long_filename_verifier`, `review_atomic_windows_long_path_verifier`, `review_atomic_crash_restart_verifier` (beide Stufen, jeweils nach `review_atomic_crash_child`).
- `review_atomic_no_extension_verifier` vorher und nachher nicht ausfuehrbar (`ISOLATION REFUSED`, verlangt eine umbenannte Review2-Kopie ohne native Erweiterung).
- `docs/IMPLEMENTATION_STATUS.md` nicht ergaenzt: Die Datei ist nicht durchgehend UTF-8 kodiert.

## Risiken und offene Punkte
- Zwischen der Vorabpruefung und dem Austausch koennte ein Schreiber ohne Sperre das Ziel anlegen. Dann findet der native Teil es vor und nutzt `ReplaceFileW`; geht es dabei verloren, ist eine Sicherung vorhanden (Zweig `ERR_BUSY`) oder es fehlt nach dem Fehlschlag. Letzteres wuerde als „nie da" gelten; das fremde Ziel war dann aber nicht vom eigenen Schreiber und lag weniger als einen Aufruf lang vor. Bewusst hingenommen.
- Verwaiste Sperren nach Absturz bleiben ein eigenes Thema (KE2/SP2).
