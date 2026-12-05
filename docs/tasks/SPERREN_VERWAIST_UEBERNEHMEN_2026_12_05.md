# SP2/KE2: Verwaiste Speichersperren übernehmen

## Ziel und Problem
Befunde SP2 und KE2 aus `docs/reports/CODEREVIEW_2026_12_04.html`. Stürzt das Spiel während eines Speichervorgangs ab (oder scheitert das Entfernen einer Sperre einmal, etwa wegen eines Virenscanners), bleibt ein Sperrordner liegen. Danach scheitern Fortsetzen, neue Kampagne und jedes Speichern in allen künftigen Sitzungen; der Hinweistext rät zum späteren Versuch, der nie hilft. Betroffen:
- `scripts/meta/campaign_checkpoint_lock.gd`: `.campaign-checkpoint.lock`, Grund `checkpoint_write_locked`.
- `scripts/core/atomic_file_writer.gd`: `<datei>.write-lock` bzw. `.sb-lock-<hash>`, `ERR_BUSY` für immer; liegengebliebene Temp-Dateien räumt nichts ab; scheitert nur das Entfernen der Sperre, meldet der Schreiber `ERR_CANT_CREATE`, obwohl die Datei schon ersetzt ist.
- `scripts/meta/player_roster_store.gd`: `.roster-write-lock`, gleiches Muster.

## Sinnhaftigkeit / Ursache
Die Sperren sind leere Ordner ohne Besitzer und ohne Zeit. Niemand kann erkennen, ob ihr Besitzer noch lebt. Bisher war das Liegenlassen Absicht („Handrettung": Spieler schließt alle Instanzen und löscht den Ordner von Hand, `native/file_io/README.md`). Nutzerentscheidung (Option 1, 05.12.2026): Die Sperre trägt Prozesskennung und Startzeit, Sperren ohne lebenden Besitzer werden beim Start bzw. Einstieg übernommen; die Handrettung als Absicht entfällt. Der Spieler soll von einem früheren Absturz nichts merken.

Befunde gegen den aktuellen Code (`origin/main` 7909656d7) geprüft: Alle drei Stellen unverändert wie im Bericht; `restore_backup_if_missing` wird außerhalb der Tests weiterhin nirgends aufgerufen.

## Umfang
- Neuer gemeinsamer Baustein `scripts/core/save_lock.gd` (Anlegen mit Besitzerdatei, Lebendprüfung, wettlaufsichere Übernahme, Freigabe, Beschreibung des Sperrzustands, Startprüfung der Spielstandsordner). Verhalten in `docs/dev/save_lock_contract.md`.
- Atomarer Schreiber, Kampagnensperre und Kadersperre nutzen den Baustein statt eigener `make_dir`/`remove`-Paare.
- Schreiber: nach Übernahme Aufräumen/Wiederherstellen (jüngste `.backup` zurücklegen, wenn das Ziel fehlt, über `restore_backup_if_missing`), gelungener Austausch mit gescheiterter Sperrfreigabe meldet `OK`.
- Neue Abfrage `AtomicFileWriter.is_write_locked(path)` (übernimmt Verwaistes, meldet nur echte Sperren). Die direkten `DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(...))`-Abfragen in `campaign_checkpoint_store.gd` und `campaign_v4_solo_slot.gd` nutzen sie.
- Startprüfung `SaveLock.recover_user_saves()` beim Start des Hauptmenüs.
- Kader-Hinweistext im Hauptmenü: nur bei echter Sperre, dann mit Grund „zweite laufende Spielinstanz" bzw. „nach einem Speicherfehler, Spiel neu starten".
- `review_atomic_crash_restart_verifier.gd`/`review_atomic_crash_child.gd` auf automatische Wiederherstellung umgestellt; Verifier, die eine vom Schreiber behaltene Sperre von Hand löschten, nutzen die Testfreigabe.

## Nicht-Ziele
- Keine Änderung an der nativen DLL (`native/file_io`), kein Neubau.
- Keine Migration alter Spielstände (Projektentscheidung: alte Stände verfallen).
- Keine Änderungen in den Dateien des parallel laufenden Gefechts-Save-Tasks (`scripts/mission/mission_enemy_precontact_checkpoint.gd`, `scripts/tests/mission_combat_loop_driver.gd`, `scripts/meta/campaign_active_*`, `scripts/meta/campaign_save_projection.gd`). Nötige Änderungen dort stehen unter „Offene Punkte".
- Keine Menüaktion „Sperre aufheben".

## Zustandsbesitz
- Sperren gehören dem Speicherweg: `save_lock.gd` besitzt die prozessinterne Liste der gehaltenen Sperren (offene Besitzerdateien) und die Laufkennung; `atomic_file_writer.gd`, `campaign_checkpoint_lock.gd` und `player_roster_store.gd` bleiben die einzigen Aufrufer, die Sperren anlegen und freigeben, und behalten ihren bisherigen Umfang (Schreiber: Temp-Dateien und Sicherungen seiner Zieldatei; Kampagnensperre: Lease-Marken).
- Aus keinem Controller wird Zustand herausgelöst; die UI (`main_menu_screen.gd`) bekommt nur eine lesende Beschreibung des Sperrzustands für ihren Text und stößt die Startprüfung an.

## Relevante Dokumente
- `docs/dev/save_lock_contract.md` (neu)
- `docs/dev/campaign_save_feedback_contract.md`, `docs/dev/player_roster_save_contract.md`
- `docs/tasks/KE1_ERSTES_SPEICHERN_2026_12_04.md`
- `native/file_io/README.md` (Abschnitt Wiederherstellung angepasst)

## Akzeptanzkriterien
1. Sperre eines getöteten zweiten Prozesses (Kampagne, Kader, Schreiber) wird übernommen; Speichern, Kampagnenstart (Sperre über den Kampagnenordner) und Laden/Speichern danach gelingen.
2. Sperre eines lebenden zweiten Prozesses bleibt bestehen und wird abgewiesen; nach dessen Ende gelingt die Übernahme.
3. Sperre des eigenen Prozesses wird nicht übernommen.
4. Altsperre ohne Besitzer: jünger als 300 s blockiert, älter wird übernommen.
5. Temp-Datei-Rest: Ziel vorhanden → Reste weg, Ziel unverändert; Ziel fehlt + Sicherung → Sicherung zurück, danach Schreiben möglich; Ziel fehlt ohne Sicherung → Temp-Datei bleibt.
6. „Entfernen der Sperre scheitert nach gelungenem Austausch" meldet `OK`.
7. Zwei gleichzeitige Übernehmer: höchstens einer erhält die Sperre.
8. Der Absturz-Prüfer belegt die automatische Wiederherstellung nach echtem Prozessabschuss.

## Betroffene Dateien
- `scripts/core/save_lock.gd` (neu), `scripts/core/atomic_file_writer.gd`
- `scripts/meta/campaign_checkpoint_lock.gd`, `scripts/meta/player_roster_store.gd`
- `scripts/meta/campaign_checkpoint_store.gd`, `scripts/meta/campaign_v4_solo_slot.gd` (nur Sperrabfrage)
- `scripts/ui/main_menu_screen.gd` (Startprüfung, Kadertext)
- `scripts/tests/save_lock_orphan_takeover_verifier.gd`, `scripts/tests/save_lock_holder_child.gd` (neu)
- `scripts/tests/review_atomic_crash_restart_verifier.gd`, `scripts/tests/review_atomic_crash_child.gd`, weitere Verifier nur wo sie eine vom Schreiber behaltene Sperre von Hand löschten
- `docs/dev/save_lock_contract.md`, `native/file_io/README.md`

## Lokale Prüfung
Jeder Lauf in eigenem Wegwerfprofil (`APPDATA=%TEMP%\sb_sperren_<nr>`, `SB_REVIEW2_USER_DIR`). Neuer Verifier zuerst rot gegen den unveränderten Stand, danach grün. Nachbarn vorher/nachher: Kampagnen-Checkpoint-, Kader- und Schreiber-Prüfer, `sp1_kampagne_ersetzen_menueweg_verifier`, `campaign_save_blocked_text_verifier`, `gefechts_save_fortsetzen_verifier`, `stable_mission_lifecycle_checkpoint_verifier`.

## Ergebnis
(wird nach der Umsetzung ergänzt)

## Risiken / offene Punkte
- Kampagnen-Hinweistext liegt in `campaign_save_projection.gd` (Datei des Parallel-Tasks) und wird hier nicht geändert.
- `campaign_active_checkpoint_store.gd` (Parallel-Task) fragt Schreibsperren weiter direkt per `dir_exists` ab; die Startprüfung räumt verwaiste Sperren vorher ab, eine im laufenden Spiel verwaiste Sperre erkennt dort erst der nächste Sperrversuch.
