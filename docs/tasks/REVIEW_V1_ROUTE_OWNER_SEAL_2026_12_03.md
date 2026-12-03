# V1-Restore: vorbereitete Routenbindung schuetzen

## Ziel und Ursache
Ein vorhandener V1-Kampagnenstand wird nach erfolgreichem Preflight in mehrere Laufzeitbesitzer uebernommen. Das zuvor offen liegende `world.route_bindings` konnte zwischen Prepare und Commit veraendert werden; ein fremdes Pad wurde dann publiziert. Dieselbe Gefahr besteht bei vertauschten vorbereiteten Besitzerobjekten.

## Umfang und Nichtziele
Der V1-Transaktionsbesitzer versiegelt Routenwerte, gespeicherte Identitaet, Datenhash und beteiligte Owneridentitaeten bei Prepare und kontrolliert sie vor der Veroeffentlichung erneut unter der vorhandenen Kampagnensperre. Der Schutz schaltet keinen Mehrschiff- oder Team-Restore frei und behebt nicht die separate, bereits nachgewiesene Reentranz-/Teilpublikationsgrenze.

## Besitzer und Grundlagen
`campaign_active_world_transaction.gd`, `campaign_active_restore_preflight.gd`, `campaign_active_scene_preflight.gd`, Kampagnenstart-Owner und gemeinsame Checkpointsperre; siehe auch `REVIEW_R06_AKTIVER_ANFLUG_CHECKPOINT_2026_12_02.md`.

## Akzeptanz und Dateien
Echte V1-Daten und Szene vorbereiten, danach Pad, Token, Datenbindung, Szene, Start- oder vorbereiteten Owner kontrolliert austauschen. Validierung und realer Commit muessen vor Publikation ablehnen; alte Live-Owner, Registry, Home-/Active-Dateihashes und wieder freigegebene Sperre nachweisen. Unveraenderter V1-Continue und bestehender Sperrenverifier bleiben funktionsfaehig. Betroffen sind der Transaktionsbesitzer und `scripts/tests/review_v1_world_candidate_seal_verifier.gd`.

## Lokale Pruefung und Grenzen
Unveraenderte Basis `948040faf`: echter Commit mit manipuliertem Pad erfolgreich, lebender Owner ausgetauscht und Pad uebernommen; 8/6, `%TEMP%/sb_world_candidate_commit_main_red_verbose.log`. Identischer Kandidatenlauf vor abschliessender Erweiterung 14/0, fremdes Pad abgewiesen, alte Besitzer und beide Hashes erhalten, Sperre freigegeben: `%TEMP%/sb_world_candidate_commit_green_verbose.log`. Basis und Kandidat zeigen bei Verbose dieselben drei verwaisten StringNames; ein weiterer Kandidatenlauf zeigte intermittierend eine ObjectDB-Warnung. Je zwei bestehende UID-Fallbackwarnungen. Es ist kein sauberer globaler Teardown-Nachweis.

Der unabhaengige bestehende Sperrverifier bestand nach der Aenderung mit 17/0 einschliesslich konkurrierendem zweitem Prozess und Retry: `%TEMP%/sb_route_guard_retry_20261203.log`. Echter V1-Neustart/Continue bis Landung, Personen und Treibstoff: 20/0, `%TEMP%/sb_route_seal_normal.log`, zwei UID-Fallbackwarnungen. Alle Profile lagen isoliert unter `%TEMP%/sb_*`. Die Siegelregistrierung haelt nur schwache Ownerreferenzen, raeumt verwaiste Eintraege beim naechsten Prepare auf und begrenzt gleichzeitig lebende Kandidaten auf 32; ein Kapazitaetsfehler lehnt sicher ab.

## Risiken und offene Punkte
Der V1-Schnitt garantiert keine atomare Publikation ueber Rueckrufe hinweg. Benachrichtigungsreihenfolge, Abbruch nach Teilpublikation, Mehrschiff, Team-Autorisierung und deren gemeinsamer Commit bleiben separate offene Arbeiten. Kein Export- oder Freigabenachweis.

Erweiterter Nachlauf mit identischer Dictionary-Wiederherstellung: 16/0, fremde Szene abgelehnt und unveraenderter Kandidat nach kontrollierter Ruecknahme erneut gueltig, `%TEMP%/sb_world_candidate_commit_final2_20261203.log`; dabei wieder ObjectDB-Warnung, ein RefCounted mit Zaehler 0, und dieselben drei verwaisten StringNames. Zwischenprobe `%TEMP%/sb_world_candidate_commit_diagnose_20261203.log` 15/1: Test hatte irrtuemlich das gebundene Request-Dictionary durch eine Kopie ersetzt; der Orbitbesitzer wies das als `orbit_candidate_stale` ab. Der Test stellt nun den Inhalt am urspruenglichen Objekt wieder her.
Letzter Lauf nach der zusaetzlichen Lebensdauerpruefung des Startowners: 16/0, Exit 0, zwei UID-Fallbackwarnungen, keine ObjectDB-Warnung in diesem Lauf: %TEMP%/sb_world_candidate_commit_final3_20261203.log. Die intermittierende Warnung bleibt trotzdem offen.

Nach Merge des zwischenzeitlich auf GitHub gelandeten Pumpstationsstands b38886e22 erneut im getrennten Temp-Profil: Routenbindung und echter Commit 16/0, anschliessend normaler Anflug-Continue mit Landung in frischem Profil 20/0, jeweils Godot Exit 0 und zwei UID-Fallbackwarnungen. Beide Funktionslaeufe unter paralleler Last; keine Leistungsbewertung. Protokolle %TEMP%/sb_postmerge_seal2.log und %TEMP%/sb_postmerge_restart.log.
