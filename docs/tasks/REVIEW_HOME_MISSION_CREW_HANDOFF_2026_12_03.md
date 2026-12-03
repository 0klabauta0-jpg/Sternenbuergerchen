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

## GM02 – Zweite Fahrt im laufenden Punktegefecht

Die Cutlass soll nach der Landung auf der Heimatbasis weitere Leute aufnehmen. Beim erneuten Anflug soll derselbe Einsatz weiterlaufen. Die abgesetzte Crew und die Gegner behalten ihre laufenden Actors und ihre Hex-Zulassung. Der neue Trupp kommt erst über Landung und Ausstieg zu Boden.

Umfang dieses Schritts ist der direkte Heimtransport einer Cutlass im laufenden GM02-Punktegefecht mit an Bord gebliebenem Piloten. Zuständig für den Wechsel sind der bestätigte Hex-Transfer, der Transport-Owner, die bestehende Auswahltransaktion im MissionSetup und das Basispersonal. Sitzgrenzen, Kampagne, Mehrschiff und die Dateiversion für Live-Missionsspeicher bleiben außerhalb des Auftrags. Maßgeblich sind [Hex Tactical Runtime](../dev/hex_tactical_runtime_contract.md) und [Ortsidentität und Besitz](../dev/persistent_location_runtime_contract.md).

Abnahme auf normalem Menüpfad: erste Crew absetzen, leeres Schiff zur Basis fliegen, fünf zusätzliche Leute regulär aufnehmen, erneut anfliegen, eine gültige Landezone anweisen und alle fünf absetzen. Identität und Admission der ersten Crew und der Gegner bleiben erhalten. Die neuen Personen lassen sich auf der Karte befehligen. Derselbe Pilot bleibt an Bord. Gegenprüfung für volle Sitze, Rückkehr und Behandlung des Laufzeitzustands beim Einsatzende.

Betroffen sind `MetaLayerFlow`, `BasePersonnelRuntime`, `MissionSetup`, der taktische Transport und der GM02-Spielprüfer. Der laufende Bodenstand benötigt weiterhin eine lebende Einsatzinstanz.

Beim ersten geprüften Wiedereinstieg waren nach dem Einzelboarding tatsächlich der Pilot und fünf weitere Personen an Bord. Die bisherige Staging-Projektion führte nur die zuletzt eingeschiffte Person. Der Zweitstart verwendet deshalb die bestätigten Sitz-IDs des Basispersonal-Owners und ergänzt nur deren Profile und Truppzuordnung im laufenden MissionSetup. Der Debrief bezieht auch Plätze oberhalb der acht ursprünglichen Szenenslots ein.

Die gezielten Godot-Prüfungen auf Basis `e48377430` bestanden mit 41/0 für bestätigte Ausstiege und mit 64/0 für den Basispersonal-Owner einschließlich Rejection und terminaler Aufnahme. Der breitere ältere Kampagnen-Continue-Verifier reproduzierte dieselben sechs Fehler bereits auf unverändertem `e48377430`. Die Diagnose zeigte einen gedrosselten Speicheraufruf sowie Zugriffe des Tests auf das alte Schema. Baseline `E:/sb-verification-20261203/sb_base_personnel_e48377430_20261203/pristine.log`.

Die Boarding-Transaktion bindet außerdem die bestätigte Trupp-ID an die jeweilige Bordperson. Die erste Vollprobe erreichte bereits den zweiten Bodenausstieg und zwölf Personen im Debrief. Dabei bescheinigte der Root allen fünf Verstärkungen eine neue Admission, während vier fehlende Trupp-IDs die HUD-Auswahl verhinderten. Der isolierte Gegenlauf bestätigte den Zusammenhang und nach Übergabe der Trupp-IDs die Auswahl aller fünf sowie einen tatsächlich angekommenen Direktbefehl. Nachweis `E:/sb-verification-20261203/sb_gm02_reinforcement_selection_and_move_9ba594b730ab4ec7a543276f6130ad99/engine.log`.

### Spielprüfung auf Main-Basis e48377430

Der native Godot-4.6.2-D3D12-Lauf besteht 89/0 mit Exit 0. Die Cutlass holt nach dem echten Heimflug fünf weitere Personen und landet regulär auf einem zweiten freien GM02-Pad. Während der ganzen Fahrt bleiben die erste Crew mit sieben Leuten, die zwölf Gegner und die ursprüngliche Einsatzuhr an dieselbe Missionsinstanz gebunden. Die fünf neuen Figuren sind im HUD auswählbar. Trupp FT3 führt vier davon, die einzeln eingestiegene Person kommt zu FT1. Die Einzelsteuerung bewegt Nr. 012 tatsächlich von (36, 53) nach (35, 54). Der Debrief führt zwölf eigene Bodenfiguren. Derselbe Pilot bleibt an Bord. Protokoll und native Bilder `E:/sb-verification-20261203/sb_gm02_reinforcement_native6/`.
