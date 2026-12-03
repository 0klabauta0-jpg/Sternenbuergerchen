# Review H2: Flugautomatik im sicheren Heimatcheckpoint

## Ziel und Ursache
Die je Schiff ueber die Sternkarte gewaehlte Automatik muss nach sicherem Speichern an der Heimatbasis und Fortsetzen erhalten bleiben. Der aktive Orbit-Checkpoint speichert bereits `_surface_orbit_auto_disabled`, der Heimcheckpoint exportiert dieses Feld nicht. `false` ist bei heutiger Handflug-Vorgabe eine ausdruecklich aktivierte Automatik.

## Umfang und Nichtziele
Optionales Feld fuer Heimcheckpoint, validiert gegen die vorhandenen Schiffs-IDs; alte Staende bleiben mit Handflug als Vorgabe ladbar. Die aktiven Missions- und Orbit-Checkpointvertraege bleiben erhalten. Freies Speichern waehrend eines realen Hin- und Rueckflugs ist eine separate Abnahme.

## Grundlagen
Arbeitsplan 02.12.2026 H2; `docs/dev/orbit_quantum_travel_contract.md`, `docs/tasks/ORBIT_INTENT_CHECKPOINT_2026_11_12.md`, `docs/tasks/LOCAL_FLIGHT_FLEET_TRAVEL_CHECKPOINT_2026_11_12.md`.

## Akzeptanz
Zwei vorhandene Schiffe ueber echte Sternkartenbedienung auf unterschiedliche Modi setzen, Heimstand speichern, Anwendung neu starten, fortsetzen und Modi der naechsten Starts pruefen. Aktiver Einsatz als Gegenprobe; Altstand ohne Feld. Beide Boolwerte annehmen, unbekannte Schiffs-IDs und andere Werte abweisen. Dokumentiere Teil- und Prozessneustartbelege getrennt.

## Betroffene Besitzer und lokale Pruefung
`SingleplayerRuntimeAdapter` besitzt die Flugwahl; `campaign_checkpoint_store` validiert, `campaign_start_configuration` vermittelt Speicherstand. Verifier ueber echte Besitzer und Dateispeicher sowie bestehender `orbit_intent_checkpoint_verifier` im Wegwerfprofil.

## Risiken
Verlorene Schiffe duerfen keine verwaisten Eintraege im Heimstand erzwingen. Wiederherstellung darf aktiven Orbit-Checkpoint nicht ueberschreiben. Begehbarer Schiffs-/UI-Pfad und echter neuer Prozess sind getrennte Abnahmen.

## Kandidat und Nachweise 02.12.2026
- Basis `51295e95b`. Heimatcheckpoint traegt optional `orbit_auto_disabled`; Validierung akzeptiert beide Boolwerte und nur IDs der gespeicherten Flotte. Fehlendes Feld laedt als leere Wahl, damit gilt im heutigen Spiel Handflug. Beim Export werden Eintraege bereits entfernter Schiffe ausgelassen; der Live-Zustand bleibt unberuehrt. Der bestehende aktive Orbit-Checkpoint bleibt unveraendert und setzt seine eigene Projektion nach Heiminitialisierung.
- Wegwerfprofil, Godot 4.6.2 headless. Rotlauf mit echter Zwei-Schiff-Kampagnenfixture und Modusknopf: `H2_HOME phase=write passed=11 failed=2`; die fehlenden beiden gespeicherten Boolwerte waren die beiden erwarteten Fehler. Der Lauf enthielt zusaetzlich fehlende Asset-Importdateien und Abschlussreste; er ist nur Symptomnachweis.
- Nach Korrektur: `write` 14/0, `read` in neuem Godot-Prozess mit demselben Wegwerfprofil 8/0. Echter Sternkarten-Control-Knoten mit echten Modusknopfsignalen und echtem Runtime-Adapter; der Test waehlt die Schiffskennung im Snapshot-Provider, nicht ueber die Schiffsauswahl des laufenden Spiels. Er benutzt die vorhandene kuenstlich vorbereitete Zwei-Schiff-Kampagnenfixture, nicht einen eigenen kompletten Freispielverlauf. Originale, im Hauptarbeitsbaum unversioniert vorliegende Texturdateien wurden ohne Ueberschreiben fuer die isolierte Pruefumgebung kopiert; sie sind nicht Teil des Commits. Beide Laeufe meldeten UID-Fallbackwarnungen und beim Beenden ObjectDB-Reste sowie eine referenzierte Ressource; damit nach dem strengen Pruefgate kein fehlerfreier Gesamtlauf.
- `orbit_intent_checkpoint_verifier`: 39/0, Abschlussmarker vorhanden, ohne Fehler oder Leakwarnung. `orbit_auto_transit_ui_verifier`: bestanden, ohne Fehler oder Leakwarnung. Beide pruefen die vorhandenen Owner und UI; sie ersetzen keinen aktiven Einsatz-Continue.
- Noch offen fuer vollstaendige H2-Abnahme: echte Schiffsauswahl im laufenden Spiel und tatsaechlicher Start beider Schiffe nach Neustart; aktiv gespeicherter Einsatz mit Continue als Gegenprobe; Ursache der Abschlussreste im realen Heimatlauf. Separates freies Speichern waehrend eines realen Hin- und Rueckflugs wurde nicht bewertet. Kein Merge/Push.

## Ergaenzte End-to-End-Proben
- `review_h2_two_actual_launches_verifier`: ein simulierter Fortschrittsstand mit belegtem Kauf eines zweiten Transportschiffs, vier Personen, beiden Piloten und Mannschaften an Bord. Auf der echten Flow-Sternkarte waehlt die Pruefung per Schiffsauswahl und Modusknoepfen unterschiedliche Modi, speichert am Heimatort und beendet den Prozess (45/0). Ein neuer Godot-Prozess startet beide Schiffe durch die echten Startfreigaben und bestaetigt im Mondorbit je den gespeicherten Modus (9/0). Erstlauf: 27 Enginefehler, vor allem fehlende unversionierte Mittelruestungstexturen; zweiter Prozess: 33 Enginefehler, vor allem bekannte negative Hinweispfeil-Rechtecke, sowie Ressourcenrest. Daher Teilnachweis, kein fehlerfreies Gate.
- Aktive Einsatzgegenprobe: realer Start, Orbit und Satellitenlandung, automatischer Modus im Einsatz gegenueber aelterem Heimatstand mit Handflug. Die Basis `51295e95b` scheiterte beim aktiven Restore bereits vor H2 mit `invalid_systems_checkpoint`; Ursache und separater Fix: `docs/tasks/REVIEW_H2_INAKTIVES_SCHIFFSSYSTEM_2026_12_02.md`. Nach diesem Fix Save und Continue 71/0 Assertions und Continue in neuem Prozess 4/0. Wegen Requisiten-/Hinweispfeilfehlern und Ressourcenresten ebenfalls kein fehlerfreies Gate.
- Noch offen: saubere Gesamtabnahme ohne diese Engine-/Scriptfehler und Ressourcenreste; separat freies Speichern im realen Hin- und Rueckflug bewerten. Der Fortschrittsstand ist eine valide Fixture, nicht selbst erspielte Kampagnenhistorie.

## Integrierter Nachlauf
Nach den Hinweispfeil- und Headless-Korrekturen die Zwei-Schiff-Probe erneut in zwei getrennten Godot-Prozessen mit demselben isolierten Profil ausgefuehrt: Bedienung und Heim-Save 45/0, Continue und beide tatsaechlichen Starts 9/0, beide Prozesscodes 0. Das Protokoll enthaelt die zwei bekannten UID-Fallbackwarnungen, aber keine Engine-/Skriptfehler und keine ObjectDB-/Ressourcenwarnung. Die Fortschrittsfixture bleibt synthetisch vorbereitet; die aktive Einsatzgegenprobe und unabhaengiges Speichern im realen Hin-/Rueckflug sind dadurch nicht erneut abgenommen.

Separater Bewertungsfall `review_h2_strategic_flight_save_probe.gd`: Echter Kampagnenanflug auf den Satellitenort im Zustand `approach`; `request_campaign_save()` lehnt mit `world_active`, Detail `flight` und sichtbarer Erklaerung ab. Reisephase und Treibstoff bleiben beim Versuch unveraendert (vor Anflug 49, danach und nach Speicheranfrage 48). Exit 0, bekannte UID-Warnungen. Es ist kein Speicher-/Neustartbeweis und keine Rueckflugmessung: Fuer freie Flug-Checkpoints fehlen weiterhin ein passender Envelope ohne vorausgesetzte Bodenszene und dessen atomare Validierung/Wiederherstellung mit Flug-, Treibstoff-, Auftrags- und Receipt-Bindung. Das Gate wurde nicht aufgeweicht.

Aktive Gegenprobe nach weiteren Integrationen wiederholt: echter Flug mit Abbruch/Wiederaufnahme, Landung, aktivem Save und Continue 71/0; anschliessend separater Prozess mit demselben Wegwerfprofil 4/0 und aktivem Automatikmodus gegen den aelteren Heimstand. Beide Prozesscodes 0, keine Engine-/Skriptfehler, jedoch in beiden Prozessen ObjectDB-Warnung beim Beenden; kein vollstaendig sauberes Gate.

## Main-Nachlauf 03.12.2026
Auf `6ba29329237178743350941737f60864920c787b` erneut im bestehenden importierten eigenen Worktree und einem neuen Wegwerfprofil: echte Sternkarten-Schiffsauswahl und verschiedene Moduswahlen mit Heimat-Save 45/0, danach in einem getrennten Godot-Prozess Continue und zwei tatsaechliche Starts mit erhaltener Wahl 9/0. Beide Prozesscodes 0; keine Engine-/Skriptfehler oder ObjectDB-/Ressourcenwarnungen, jedoch die zwei bekannten UID-Fallbacks (im Schreibprozess zweimal geladen). Vollstaendige Protokolle und Profil `%TEMP%/sb_h2_main_audit_ecd7adade2f5470db9e7bc2adfa1d03d/`. Die Zwei-Schiff-Kampagnenhistorie ist eine vorbereitete Fixture. Ein aktiver Einsatz-Continue ohne ObjectDB-Rest und freies Speichern im Hin- und Rueckflug sind damit nicht erneut belegt.

## Main-Nachlauf mit der aktualisierten Sternkarte

Produktstand `06d93f273414b7a536485323d7058eaaefa283eb`, Godot 4.6.2 und isoliertes Profil auf E:. Die echte Schiffsauswahl auf der Sternkarte, zwei verschiedene Moduswahlen und Heimat-Save ergaben **45/0**. Der anschließende neue Prozess setzte fort und startete beide Schiffe tatsächlich im gewählten Modus (**9/0**). Beide Exit 0, nur die bekannten UID-Fallbacks, keine Engine-/Skriptfehler oder Ressourcenreste. Die Kampagnenvorgeschichte ist eine vorbereitete Zwei-Schiff-Fixture. Rohlogs `E:/sb-verification-20261203/sb_h2_current_06d93f273/write.log` und `read.log`. Eigenständiges Speichern im Hin- oder Rückflug und die saubere aktive Continue-Gegenprobe bleiben offen.
