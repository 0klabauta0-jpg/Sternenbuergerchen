# Realer Missionsdrop: Personal- und Schiffssitze beim Rueckflug

## Ziel und Ursache
Auf dem unveraenderten GM02-Punktebasisweg (`e5d89ca2f`) werden sieben Personen echt abgesetzt, waehrend Pilot und leere Cutlass regulaer zurueckkehren. Die sieben Mission-Actors behalten im Basispersonal-Owner `aboard` und die Craft-ID; nach Rueckkehr leitet `_unit_is_home` daraus wieder Heimat ab. Zugleich bleibt ein Teil der alten Home-Payloadzuordnung bestehen. Die zweite Vierergruppe wird korrekt nach den falschen Besitzdaten als ueberfuellt abgewiesen. Nicht den Sitzguard lockern.

## Besitz- und Uebergabevertrag
- Ausschliesslich ein erfolgreich vom Missions-SimulationRoot bestaetigter Hex-Bodentransfer derselben live gebundenen Mission, Craft-ID und Unit-ID kann den Bodeneinsatz belegen. Eine blosse Controller-Meldung, ein Name, die Anzahl oder ein Exit-Timer sind kein Beleg.
- Der Basispersonal-Owner braucht einen unterscheidbaren, durchsetzbar gebundenen Abwesenheitszustand; die historische Crew-/Checkpointbindung darf nicht als heutiger Sitz interpretiert werden. Bestehende `station`-/`outside`-Zustaende bedeuten etwas anderes. Der Pilot und nicht abgesetzte oder wieder aufgenommene Passagiere bleiben im zutreffenden Ownerzustand; Teildrop, Mehrschiff und fremde Missionen strikt abgrenzen.
- Home-Staging-/Payload-Owner, Basispersonal und Missionsboden muessen denselben konkret bestaetigten Transfer erhalten. Keine Oeffentlichkeit von Teilzustaenden bei synchronen Signalen; Abbruch, Doppelsignal und Verlust stale Identitaet fail-closed. Aufnahme vom Boden ins Schiff sowie Heimaufnahme brauchen den inversen Besitzervertrag.
- Bestehendes Base-Personnel-Checkpointformat und `_checkpoint_away_craft_member` behandeln `aboard`/Craft auch als historische Crewbindung. Vor Aenderung ein versioniertes Schema samt echtem Restore-/Continuevertrag und konservativer Behandlung von Altstaenden definieren; niemals still eine fehlende Mission oder Zugehoerigkeit erfinden. Separate pruefbare Dateitransaktionen und unerlaubte/alte Saves fail-closed.

## Umfang / Nichtziele
Nur realer Drop-/Zweitflugpfad und notwendige besitzgebundene Schnittstellen. Keine Positions-, Zeit-, HP-, Transports- oder Save-Manipulation, keine pauschale Crewloeschung, keine Aenderung der Flugdeckkapazitaet und kein rein UI-basierter Parallelzustand. Allgemeiner Combat-Save und Multiplayer sind nicht Ziel.

## Akzeptanz und Pruefung
Im vorhandenen echten 1500-Punkte-GM02-Lauf sieben Figuren physisch absetzen; nach Rueckkehr Pilot und wirklich Mitreisende korrekt, sieben Bodenpersonen abwesend von Heim-Payload, vier plus eine weitere Person physisch einschiffen und zweite Fahrt starten. Vorher echter Rotbeleg `sb_r14_points_second_board_20261203.log` 58/1. Ground-/Transportowner, teilweises Absetzen, echter Reboard, fremde/mehrere Schiffe, Pilot, Signale/Reentry, wiederholte Zustellung, Abbruch, Verlust und dokumentierter Save/Continue-/Altstand-Gegenlauf. Vollstaendige 24-Figuren- und native Performanceabnahme bleiben eigene Nachweise.

## Dateien, Risiken, Stand
Wahrscheinlich `scripts/core/base_personnel_runtime.gd`, `scripts/meta/meta_layer_flow.gd`, `scripts/meta/homebase_screen.gd`, taktischer Root-/Dropowner und versionierter Checkpoint. Noch kein Produktionsfix; isolierter Branch basiert auf `6ba293292` mit R14-Belegcommits `d0c82bd9c`, `996f95e89`, `e5d89ca2f`. Gesicherte reale Protokolle und Einschraenkungen in `REVIEW_R14_REALE_FIGURENZAHL_2026_12_03.md`.
- Ein weiterer unveraenderter Realweg `%TEMP%/sb_r14_drop_receipts_20261203.log` (59/1 wegen desselben blockierten Zweitboardings) liest unmittelbar nach der echten Absetzung fuer alle sieben IDs Registry-Actor und Root-`get_hex_ground_deployment_receipt` mit zugehoeriger `admission_id` erfolgreich aus. Der Receipt belegt den kommittierten Bodenzustand; er enthaelt selbst keine Craft-/Missionsbindung und ist kein Save-/ABA-Nachweis.
- Versions-/Restoregrenze: `BasePersonnelRuntime.export_checkpoint_state` emittiert Base-Version 2, `_checkpoint_candidate` akzeptiert exakt diese Version und feste Unit-Keys; `CampaignCheckpointStore._validate_hex_payload` verlangt ebenfalls Version 2. `HexCheckpointTransaction` bindet vorbereitete Base-/Ground-/Movement- und Transportdaten. Fuer ein persistentes, missionsortgebundenes Personalmodell muessen diese Stellen und der beim Wiederaufbau noch nicht lebende Missionsowner gemeinsam versioniert werden. Der V2-Homeguard verweigert bei aktiver Mission (`away_from_checkpoint`), was allein keinen Active-Save-/Wiederaufnahmevertrag ersetzt.

## Eigenständiger Truppbefehl an der Heimatbasis

Beim Ein- und Aussteigen eines ganzen Trupps bezog der Befehlsadapter zusätzlich die zuletzt fokussierte Einzelperson ein. Nach einem Truppwechsel konnte sie zu einer anderen Besatzung oder zum Einsatz am Boden gehören. Der Adapter bindet einen Gruppenbefehl jetzt an das angeforderte Fireteam. Die explizite Einzelpersonenbuchung verwendet weiter ihre angegebene ID.

Die direkte Befehlsprobe auf Main `fc25e4b26` scheiterte für Ein- und Aussteigen mit fremdem Personenfokus. Der Basis-Boardingprüfer inklusive der drei neuen Assertions läuft danach 68/0. Beleg `E:/sb-verification-20261203/sb_home_fireteam_command_20261203/green.log`. Die Freigabe des zweiten Flugs bleibt Teil des separaten Besitzerexperiments.
