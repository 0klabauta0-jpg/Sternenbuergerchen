# Debrief: Layout nach Verlassen des SceneTree

## Ziel und Ursache
Beim Continue eines nicht passenden Heimatstands kehrt der Flow ins Hauptmenue zurueck. Eine bereits eingeplante Debrief-Layoutarbeit erreicht danach einen aus dem SceneTree entfernten Debrief; `get_viewport_rect` meldet zwei Enginefehler. Der zuvor behobene Hinweispfeil-Fall betrifft eine andere Quelle.

## Umfang / Nichtziele
Nur den Lebenszyklus des bereits aufgeschobenen Layoutlaufs am Debrief absichern. Ein abgetrennter Debrief darf keinen Viewport abfragen; fuer lebende wiederangehaengte oder normale Ansichten muss das Layout weiterhin ausgefuehrt werden. Keine Aenderung an Checkpointvalidierung, Fehlermeldung, Spielfortschritt oder Stil.

## Grundlagen und Akzeptanz
`docs/tasks/REVIEW_TEAM_BIBLIOTHEK_DEBRIEF_2026_12_03.md`, `scripts/meta/debrief_screen.gd`, `ui_native_r2_debrief_shell_verifier.gd`. Echte Debriefszene einhaengen, Layout einplanen, vor Ausfuehrung abhaengen, ohne Viewportfehler verwerfen; anschliessend wieder einhaengen und funktionierendes Layout nachweisen. Fehler- und normalen Heimat-/Continue-Rueckweg getrennt mit Wegwerfprofil und vollstaendigem Log pruefen; Enginefehler unabhaengig von Assertions auswerten.

## Dateien, Pruefung und Risiken
Betroffen Debrief und gezielter neuer Verifier. Unterbrechung einer noch lebenden Szene darf kein dauerhaft ausstehendes Pending-Flag oder ein eingefrorenes spaeteres Layout hinterlassen. Echter historischer Fremdstand bleibt unberuehrt; seine Checkpoint-Inkompatibilitaet ist kein Gegenstand dieser Korrektur.

## Umsetzung und Vorher-/Nachherbelege
Auf `c0b3ca62c` setzt `_apply_native_review_geometry` das Pending-Flag wie bisher zurueck und beendet den verzögerten Lauf, wenn die Szene nicht mehr im Tree oder bereits zur Loeschung vorgesehen ist. Reale Debriefszene: nach Einplanen und Abhaengen vor Korrektur 4/1 mit genau den zwei Viewport-Enginefehlern (`%TEMP%/sb_debrief_detach_red_20261203/engine.log`); danach 5/0 ohne Fehler/Warnungen, inklusive erneutem Einhaengen und frischem Layout (`%TEMP%/sb_debrief_detach_green_20261203/engine.log`).

Ein unabhaengiger vorhandener realer Continue-Pruefer wurde fuer den Vergleich read-only aus `review-p6-rohstoffe-20261203/scripts/tests/review_p6_real_provision_probe.gd` in den eigenen Checkout kopiert und danach wieder entfernt. Er kopierte ausschliesslich den versionierten echten dritten Heimatstand in je ein Wegwerfprofil. Vorher und nachher bleibt der Continue erwartungsgemaess mit `checkpoint_map_mismatch` und Exit 1 rot; der Hauptmenue-Rueckweg enthaelt zuvor zwei Viewport-Enginefehler, nachher keine. Quell- und kopierter Checkpoint behalten SHA-256 `354a4a9f6841b51a8d906878c2b263e6cbb55136cbd9939dfdac7ca038c5e789`. Je zwei UID-Fallbacks und die gewollte Warnung zum ungueltigen Stand. Logs `%TEMP%/sb_debrief_real_return_red_20261203/engine.log`, `sb_debrief_real_return_green_20261203/engine.log`. Der Continue selbst bleibt gesondert offen.

Normalpfade: Bibliotheks-/Debriefpruefer 50/0, keine Fehler/Warnungen (`%TEMP%/sb_debrief_detach_team_library_20261203/engine.log`); Heimat-/Pause-/Orbitpruefer 23/0, zwei UID-Fallbacks, keine Engine-/Ressourcenfehler (`%TEMP%/sb_debrief_detach_world_pause_20261203/engine.log`). Die alten R2/R3-Debriefpruefer sind auf Basis und Kandidat identisch 45/2 bzw. 336/8, alle Fehl-Labels betreffen den bereits ausgeblendeten FOB-Rueckknopf; R3 meldet je 16 Fokuswarnungen. Logs `%TEMP%/sb_debrief_detach_native_r2{,_base}_20261203/engine.log`, entsprechend `native_r3`. Keine pauschale Abnahme dieser alten Pruefer oder visuelle Abnahme.

## Gegenprobe auf fortgeschrittenem Main
Die Korrektur wurde auf `07c64ddca211572b5b8e4d752f953f4311b3faa7` uebernommen. Der Arbeitscache stammt aus dem eigenen zuvor frisch importierten Checkout; zwischen jenem Importstand und diesem Main wurden Karten- und andere Quelldateien aktualisiert, kein frischer Import behauptet. Neuer Lauf des echten isolierten historischen Fehlerrueckwegs: unveraenderter Main wieder `checkpoint_map_mismatch`, Exit 1 und zwei Viewport-Enginefehler; Kandidat gleicher Fehler/Exit und null Enginefehler, jeweils zwei UID-Fallbacks und erwartete Warnung, beide kopierten Heimatdateien weiterhin SHA-256 `354a4a9f6841b51a8d906878c2b263e6cbb55136cbd9939dfdac7ca038c5e789`. Logs `%TEMP%/sb_debrief_latest_return_base_20261203/engine.log` und `%TEMP%/sb_debrief_latest_return_20261203/engine.log`. Der Continue bleibt ungeeignet; dieser Befund bereinigt nur den anschliessenden Debrief-Fehler.

Auf demselben Stand: Detach-/Reattachpruefer 5/0 ohne Fehler/Warnungen, Bibliotheks-/Debriefpruefer 50/0 ohne Fehler/Warnungen; Logs `%TEMP%/sb_debrief_latest_focused_20261203/engine.log` und `sb_debrief_latest_library_20261203/engine.log`. Kein Spiel- oder Render-Abnahmeanspruch.

Unabhaengige Wiederholung nach Uebernahme auf 07c64ddca: 5/0, Exit 0, kein ERROR/WARNING; separates Temp-Profil, %TEMP%/sb_debrief_independent_e9059559bda54f8aa46d44de3eac634c/probe.log.
