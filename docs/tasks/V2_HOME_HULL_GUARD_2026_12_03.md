# V2-Heimatstand: Schutz vor Verlust bekannter Rumpfschäden

## Ziel und Ursache
Der bisherige Heimat-Checkpoint speichert keinen SpaceCombatState. Ein vorhandener Schaden kann beim Fortsetzen daher verloren gehen. Bis zum versionierten Persistenzvertrag muss ein bekannter Schaden das Überschreiben des Heimatstands verhindern.

## Umfang und Besitz
Der V2-/Introduction-Heimatspeicher prüft die tatsächlichen Flotten-IDs über den lesenden SpaceCombatState-Ownerguard vor dem Autosave-Frühpfad sowie vor und nach Capture/Assembly; Simulation und Combat-Owner bleiben gebunden. Manuelles Speichern umgeht wie bisher die Zeitdrossel, nicht den Schutz. Fehler lassen HOME, ACTIVE und Verlustbelege unverändert. Kein Eingriff in Spielwerte, altes Dateiformat, Reparatur- oder Verlustregel. Leere nicht initialisierte Daten belegen keinen früheren Schaden; bereits verlorene Daten sind nicht rekonstruierbar.

## Akzeptanz und Prüfung
- Bekannter lebender Rumpfschaden und Totalschaden verhindern tatsächlich jeden V2-Heimatcommit und die Active-Archivierung; verständliche Hinweise unterscheiden beide Fälle.
- Force, Autosave-Drossel, erneuter Versuch nach Reparatur, mehrere Schiffe, Ownerwechsel und uninitialisierter Altstand sind getrennt zu prüfen.
- Dateiidentität und Pending-Loss bleiben bei Ablehnung erhalten; bestehender gültiger Loss-Prozess und bestehende V2-/V4-Nachbartests bleiben erhalten.
- Echte Prozess- und UI-Pfade und künstliche Negativfixtures getrennt ausweisen. Keine Gefechts- oder Persistenzfreigabe behaupten.

## Betroffene Dateien
`scripts/meta/campaign_start_configuration.gd`, passende Verifier; gemeinsame Guard-API und Spielertexte kommen aus dem separat vorbereiteten V4-Schutz.

## Risiken und offene Punkte
Schäden, die bereits in alten Dateien fehlen, lassen sich nicht rekonstruieren. Identitätschecks allein beweisen keine allgemeine ABA-/Reentranzatomarität. Natürlicher V2-Gefechts- und Reparaturrundlauf ist gesondert nachzuweisen.

## Befund am 03.12.2026 (Kandidat)
- Basis `d6edddb73`; gemeinsame lesende Guard-API als Cherry-pick `0bfa6eeb5` von `f84d3e87e`. Der V4-Capture/Wrapper ist parallel als `71c8906b2` vorbereitet; bei Zusammenführung Wrapper und Meldungstexte nur einmal führen.
- Isolierter `review_v2_home_hull_guard_verifier`: 13/0 mit echtem Flow und ausdrücklich synthetischer 1/100- bzw. 0/100-Ownerfixture, echter aktiver Drossel, unveränderten Home-/Active-/Loss-Sentineldateien und Owneraustausch. Kein natürlicher Gefechts- oder Reparaturrundlauf.
- `review_completion_home_save_verifier`: 24/0 mit echtem Heimatstand, Force/Retry, Boarding und Restore-Vorprüfung. `campaign_save_blocked_text_verifier`: 49/0.
- Die Godot-Läufe meldeten zwei vorhandene UID-Fallback-Warnungen der Heimatbasis-Szene. Performance unter paralleler Last wurde nicht beurteilt.

## Unabhaengige kombinierte Integrationspruefung
Auf `2f3801c58` im separaten Temp-Profil bestand die V2-Guardprobe mit 13/0 und die V4-Ownerwechselprobe nach Zusammenfuehren des gemeinsamen Guards mit 29/0; beide Exit 0, je zwei UID-Fallbackwarnungen, keine ERROR-Zeile. Protokolle `%TEMP%/sb_v2_combined_2c7c0efbf294413dbd02c01f88e64b98/`. Ein echter V2-Schadens- und Reparatur-Rundlauf bleibt offen.

Der getrennte Totalverlust-Nachbartest P1/P2/P3 bestand auf Kandidat `5bdea6cd7` mit 92/0, darunter zwei Continue-Runden und Wiederaufnahme nach Abbruch zwischen Speichern und Loeschen. Zwei UID-Fallbacks und eine erwartete Warnung zur bewusst veralteten Verlustdatei; keine Enginefehler im Testlog. Profil `%TEMP%/sb_v2_hull_loss_20261203`, Protokoll `%TEMP%/sb_v2_hull_loss.log`. Funktionspruefung unter paralleler Last, keine Leistungsmessung.
