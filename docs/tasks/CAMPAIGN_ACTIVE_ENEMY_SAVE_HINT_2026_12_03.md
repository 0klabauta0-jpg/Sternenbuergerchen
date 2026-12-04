# Klarer Speicherhinweis fuer echte Kampfauftraege

## Ziel und Ursache
Ein aktiver Kampagnen-Save lehnt einen normalen Outpost-Einsatz mit registriertem Gegner bisher als `mission_crew_unsupported` ab; die Anzeige faellt dadurch auf eine nichtssagende Standardmeldung. Der bisher enge Ein-Schiff-/Gegnerfrei-Vertrag bleibt unveraendert. Ein erkannter fremder Teamactor bekommt einen eigenen sicheren Ablehnungsgrund und eine verstaendliche, keine verdeckte Gegnerposition verratende Meldung. Unbekannte oder nicht eindeutig zuordenbare Actor-/Teamdaten behalten den bisherigen fail-closed Crewgrund.

## Umfang / Nichtziele und Besitzer
Nur lesende Klassifikation des bestehenden `UnitRegistry`-Inhalts im `campaign_active_mission_capture.gd` sowie Textprojektion durch `campaign_save_projection.gd`. Kein Ueberspringen, Herausfiltern, Exportieren oder Veraendern eines Actors; keine oeffnende Aenderung an Capture, Actor-, Kampf-, Wellen-, Ground-, Lock- oder Restoreguards. Keine neue Spielwahrheit in UI, keine Gefechts-Savefreigabe. Enemy-/Actor-/Wave-Gesamtvertrag bleibt `BLANKENSTEIN_GEFECHTS_SAVE_FOLGEAUFTRAG_2026_12_03.md`.

## Akzeptanz
Reale V4-Outpost-Folge nach physisch erspieltem, hashgebundenem Heimstand: unveraenderter echter Flug, Landung und Gegner-Registry; abgesicherter Save wird weiter verweigert, keine Active-Datei wird geschrieben, Text nennt die Speichersperre und den letzten Stand ohne Offenlegung unbekannter Gegner. Vorher echte Rotprobe: erwarteter neuer Grund gegen unveraenderten Code scheitert, nach Fix gruen. Zusaetzlich Einzelpruefungen fuer fremdes Team, freundlichen Nicht-Crew-Actor, leere/fehlende/nicht-string/gleiche Teamzuordnung, ungueltigen Actor und ungueltiges freundliches Team; unklare Daten duerfen nicht als sicher gewertet werden. V1/V4-Crew- und bestehende Textpfade regressieren. Originalprofil und Originalstand bleiben bytegleich; jede Probe nutzt eine separate gepruefte Tempkopie.

## Lokale Pruefung und Risiken
Betroffen: Capture-Guard, Save-Textresolver und gezielte Verifier. Echter User-Folgestand `%TEMP%/sb_v4_polisar_return_fixed_20261203` ist ausschliesslich lesbare Quelle; Home-SHA-256 wird vor/nach Lauf geprueft. Assertionergebnisse, Engine-/Scriptfehler, UID-Fallbacks und Teardown getrennt ausweisen. Realer Kriegssave, Nutzer-/Grafikabnahme und Multiplayer bleiben offen.

## Durchgefuehrte Pruefungen (2026-12-03)
Basis `f8bd7f0fe`; isolierter Task-Worktree. Echte Outpost-Route aus getrennten, vorab hashgleichen Profilkopien: vor Fix 36 bestanden / 2 erwartete Fehler, nach Fix 38 / 0. Der echte registrierte Gegner blieb unveraendert; der Save wurde weiterhin verweigert und keine Active-Datei angelegt. Die Quelle mit zehn Dateien blieb nach beiden Laeufen SHA-256-identisch; Home-SHA-256 `3ff83a0fbae41c6779ec83c1759f8e66445bad081b2ad3687c559a2da910b504`. Beide Laeufe meldeten je 1047 UID-Textpfad-Fallback-Warnungen, aber keine Engine-/Scriptfehler oder ObjectDB-Restmeldung. Logs: `%TEMP%/sb_enemy_hint_31a8cb76245e4267b33e82af38f64706/red.log` und `green.log`.

Synthetische Klassifikation einschliesslich unklarer und widerspruechlicher Zustaende: 16 / 0. Bestehende Meldungsregression: 48 / 0. Echter V1-Schema-/V2-Active-Satellitenpfad mit World-/Scene-Preflight: 42 / 0. Diese Pruefungen erlauben keinen Schluss auf implementiertes Speichern oder Wiederherstellen laufender Gefechte.
Echter V4-Active-Satellitenpfad einschliesslich gebundenem Capture, Stale-Write-Schutz und unveraenderten Introduction-Dateien: 47 / 0. Bei V2 und V4 je 876 UID-Fallback-Warnungen, keine Engine-/Scriptfehler oder Teardown-Restmeldungen. Getrennte Testprofile und Logs: `%TEMP%/sb_enemy_hint_regress_6945ae4be61d4fa48068773372127a67`.

## Hinweis zur Einsatzphase
Der Ablehnungsgrund setzt einen registrierten, vom EnemyWaveController gefuehrten Actor mit eindeutig fremdem Team voraus; er schaltet keinen Spielzustand oder Save frei. Die Anzeige nennt nur die aktuelle Einsatzphase: Eine explizite Gegnernennung wuerde die Existenz bisher unentdeckter Gegner verraten. Aus der Meldung folgt nicht, dass die Entfernung aller Gegner fuer sich genommen einen Save ermoeglicht.

Textnachlauf: Textpruefung vor Aenderung 48 / 1 (erwarteter Wortlaut fehlt), danach 49 / 0; Klassifikation 16 / 0. Echter Outpost mit frischer Profilkopie 38 / 0, kein Active-Save; 1047 UID-Fallbacks, keine Engine-/Scriptfehler oder Teardown-Reste. Quelle aller zehn Dateien nach Lauf weiterhin hashgleich. Log `%TEMP%/sb_phase_e63dba218cd84cefb1cb6560807712ca/real.log`; Text- und Klassifikationslogs `%TEMP%/sb_phase_checks_10261230f4a14d929e6330c78900cc0b`.

Unabhaengige Wiederholung nach Uebernahme auf dem Freigabestand: Klassifikation 16/0 und Spieltexte 49/0, je Exit 0 ohne ERROR-/WARNING-Zeile. Protokolle unter %TEMP%/sb_enemy_hint_review_enemy_save_hint_classification_verifier_integrated_92eced8301ee4fb182ca4e1ba83f257c und sb_enemy_hint_campaign_save_blocked_text_verifier_integrated_10f549727aa641bea3bfa0a1e3d8a340. Keine Gefechts-Savefreigabe.
