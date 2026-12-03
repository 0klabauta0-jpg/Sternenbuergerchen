# V4/V2: Kampfeinsatz sicher speichern und fortsetzen

## Problem und Ziel
Der gemeinsame Active-Capture akzeptiert gegenwaertig nur einen stabilen Ein-Schiff-Einsatz ohne Gegner und behandelt jedes UnitRegistry-Mitglied ausser der eigenen Crew als nicht unterstuetzt. Im echten V4-Aussenposteneinsatz steht der Gegner mit der Originalcrew in derselben Registry. Der laufende Einsatz wird deshalb mit `mission_crew_unsupported` sicher abgewiesen. Ziel ist eine belegbare Erweiterung fuer echte Kampfeinsaetze, ohne bisherigen Schutz zu lockern, bevor alle zustaendigen Besitzer wiederhergestellt werden.

## Umfang und Besitz
Erst dokumentieren und zuordnen: Gegneridentitaet, Team, Lebens-/Verwundungszustand, Hexposition, Waffen und Munition, Auftraege/AI, Sicht- und Kontaktzustand, Simulationszeit, Szenario-Gates, Schiffs-/Crew-/Transportbindung und laufende Ereignisse. Wahrheit verbleibt in SimulationRoot, CombatLoopDriver, UnitRegistry und ihren vorhandenen Checkpoint-Contracts. Prepare/Commit, Routen-/Datei-Lease und atomare Publikationsgrenzen bleiben erhalten; UI erhaelt keine zweite Wahrheit. V1 und isoliertes Solo-V4 muessen explizit getrennt gebunden werden. Mehrspieler, beliebige Mehrschiff-Welten und Menuefreigabe sind keine impliziten Ziele.

## Akzeptanz und Pruefung
Zuerst bestehende Capture-/Restore-Contracts und Szenario-Besitzer gegen Ist-Code lesen; konkrete Faelle und Versionierung festlegen. Einen natuerlich erspielten V2- und V4-Kampfeinsatz mit echten Gegnern, Bewegung, Kontakt und ggf. Munition speichern; im frischen Prozess unverfaelschte Identitaeten, Zustaende und Fortschritt fortsetzen und erneut speichern. Manipulierte oder unvollstaendige Gegner-, Team-, Flug-, Save- und Routenbindungen duerfen keine Teilpublikation ausloesen. Fehlende Besitzer muessen weiterhin abgelehnt werden. Altstaende, Intro-/V4-Dateiscope, Home-/Active-/Loss und reale Heimkehr gesondert absichern. Vorher kein Guard entfernen oder erweitern.

## Betroffene Bereiche und Risiken
Voraussichtlich `campaign_active_mission_capture.gd`, `mission_actor_checkpoint_batch.gd`, Szenario-/AI-/Combat-Owner, die entsprechenden Restore-Preflights, Tests und Contracts. Ungeklaert sind vollstaendige Gegner-/KI-/Kampftransaktion, Kontext- und Sessionautoritaet, partielle Publikation, physischer Schiffsverlust sowie Performance. Tests mit kuenstlichem Schaden, versetzten Akteuren oder erzeugtem Fortschritt belegen keinen echten Spielerpfad.

## Lokaler Ausgangsnachweis
V4-Polisar-Heimstand physisch erspielt und in neuem Prozess fortgesetzt (30/0 + 7/0); anschliessend echte V4-Folgemission mit originaler Crew und einem Gegner: sichere Ablehnung, kein Active-Save, diagnostisch 37/0; `%TEMP%/sb_v4_outpost_diag.log`. Der V2-Vergleich muss aus einem belegbar echten Verlauf erfolgen. Keine Benutzer- oder Produktfreigabe.
