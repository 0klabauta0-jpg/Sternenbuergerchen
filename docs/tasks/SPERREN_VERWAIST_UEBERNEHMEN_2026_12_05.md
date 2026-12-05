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
- `scripts/meta/campaign_checkpoint_store.gd`, `scripts/meta/campaign_v4_solo_slot.gd`, `scripts/meta/campaign_active_checkpoint_store.gd`, `scripts/mission/campaign_active_world_transaction.gd`, `scripts/meta/campaign_start_configuration.gd` (nur Sperrabfrage)
- `scripts/editor/map_editor.gd` (nur die beiden Texte bei gesperrtem Speichern)
- `scripts/ui/main_menu_screen.gd` (Startprüfung, Kadertext)
- `scripts/tests/save_lock_orphan_takeover_verifier.gd`, `scripts/tests/save_lock_holder_child.gd` (neu)
- `scripts/tests/review_atomic_crash_restart_verifier.gd`, `scripts/tests/review_atomic_crash_child.gd`, `scripts/tests/review_atomic_save_locked_verifier.gd`, `scripts/tests/review_campaign_checkpoint_lock_verifier.gd`, `scripts/tests/review_v1_capture_lock_verifier.gd`, `scripts/tests/review_v1_guard_crash_verifier.gd` (nur wo sie Handrettung erwarteten oder eine gehaltene Sperre von Hand löschten)
- `docs/dev/save_lock_contract.md`, `native/file_io/README.md`

## Lokale Prüfung
Jeder Lauf in eigenem Wegwerfprofil (`APPDATA=%TEMP%\sb_sperren_<nr>`, `SB_REVIEW2_USER_DIR`). Neuer Verifier zuerst rot gegen den unveränderten Stand, danach grün. Nachbarn vorher/nachher: Kampagnen-Checkpoint-, Kader- und Schreiber-Prüfer, `sp1_kampagne_ersetzen_menueweg_verifier`, `campaign_save_blocked_text_verifier`, `gefechts_save_fortsetzen_verifier`, `stable_mission_lifecycle_checkpoint_verifier`.

## Ergebnis 05.12.2026
Basis `origin/main` 7909656d7. Alle Läufe kopflos in Wegwerfprofilen `%TEMP%\sb_sperren_*`, ohne `SCRIPT ERROR`/`Parse Error` (Ausnahme: `review_v1_capture_exception_probe` erzeugt absichtlich einen Skriptfehler, vorher wie nachher). „Vorher" = Produktivdateien und Prüfer auf dem Stand der Basis.

Lebendprüfung: Der Halter hält `owner-<zufall>.json` im Sperrordner offen. Windows verweigert das Umbenennen eines Ordners, in dem eine Datei offen ist, und schließt beim Prozessende alle Griffe. Übernahme = Umbenennen auf `<sperre>.stale-<zufall>`. Vorab mit einer Probe bestätigt: offene Datei → Löschen und Ordner-Umbenennen scheitern, auch aus einem zweiten Prozess; nach `OS.kill` des Halters gelingt das Umbenennen sofort.

Neuer Prüfer `save_lock_orphan_takeover_verifier` (mit sechs echten Halterprozessen, drei Wettläufern): vorher 26/23 (rot), nachher 54/0. Zusätzlich vorher/nachher:

| Prüfer | vorher | nachher |
|---|---|---|
| `review_atomic_crash_restart_verifier` (beide Stufen nach `review_atomic_crash_child`) | PASS/PASS (Handrettung) | PASS/PASS (automatische Wiederherstellung, Prüfer umgestellt) |
| `review_atomic_save_locked_verifier` | 55/0 | 55/0 (zwei Prüfungen auf Übernahme statt Handrettung, zwei auf neuen Kadertext umgestellt) |
| `review_campaign_checkpoint_lock_verifier` | PASS | PASS (behaltene Sperre wird kontrolliert freigegeben statt Ordner gelöscht; vor der Anpassung FAIL) |
| `review_v1_capture_lock_verifier` | 0 Fehler | 0 Fehler (Nachstellung „Ordner ersetzt" gibt erst den Halt ab; vor der Anpassung 6 Fehler) |
| `review_v1_guard_crash_verifier` | PASS (Handrettung) | PASS (erwartet jetzt Übernahme; vor der Anpassung FAIL) |
| `review_campaign_checkpoint_race_verifier`, `review_long_filename_verifier`, `review_atomic_windows_long_path_verifier`, `review_checkpoint_replace_failure_verifier`, `review_v1_capture_exception_probe`, `review_v1_guard_crash_verifier` | PASS | PASS |
| `review_roster_ensure_safety_verifier` | 6/0 | 6/0 |
| `review_archive_race_verifier` | 16/0 | 16/0 |
| `review_v1_restore_commit_guard_verifier` | 0 Fehler | 0 Fehler |
| `review_v4_active_store_guard_verifier` / `home_binding` / `hull_guard_owner_swap` / `live_home_capture` | 14/0, 41/0, 29/0, 27/0 | 14/0, 41/0, 29/0, 27/0 |
| `sp1_kampagne_ersetzen_menueweg_verifier` | 28/0 | 28/0 |
| `campaign_save_blocked_text_verifier` | 59/0 | 59/0 |
| `gefechts_save_fortsetzen_verifier` | 74/0 | 74/0 |
| `stable_mission_lifecycle_checkpoint_verifier` | 33/0 | 33/0 |
| `review_atomic_save_restart_verifier` | FAIL | FAIL (vorbestehend, unverändert) |
| `review_pending_checkpoint_guard_verifier` | Exit 2, Fixture fehlt | Exit 2, Fixture fehlt (im frischen Profil nicht lauffähig) |
| `review_v4_active_continue`, `_live_restart`, `_private_restart`, `_private_store`, `_home_throttle`, `review_v1_postcommit_flow`, `review_v1_world_candidate_seal` | Exit 2 (Fixture/Isolation verweigert) | nicht erneut gelaufen |

Begründung der Prüferanpassungen: Die Prüfer belegten bisher die Handrettung (Sperre bleibt nach Absturz, Mensch löscht Ordner) als gewollt. Die Nutzerentscheidung vom 05.12.2026 hebt genau das auf; sie prüfen jetzt die automatische Übernahme bzw. geben eine vom eigenen Prozess gehaltene Sperre über `SaveLock.release` frei, weil ein gehaltener Sperrordner seine offene Besitzerdatei enthält und sich nicht mehr per `remove_absolute` löschen lässt.

Nur kopflos geprüft; kein Bildbeleg (keine sichtbare Oberfläche verändert außer dem Kadertext). Nicht geprüft: exportiertes Spiel (gleiche Godot-Dateifunktionen, aber nicht ausgeführt), echter Stromausfall, Linux/macOS.

## Nacharbeit 05.12.2026 (Review des Dirigenten)
- **M1:** Alle Sperrabfragen „liegt eine Schreibsperre?" in `campaign_active_checkpoint_store.gd` (6 Stellen), `campaign_active_world_transaction.gd` (2) und `campaign_start_configuration.gd` (374, 427, 445, 493) laufen über `AtomicFileWriter.is_write_locked`. Eine während des Laufs verwaiste Schreibsperre blockiert Einsatzstand, Ausmustern und den Einstieg „Neue Kampagne" nicht mehr.
- **M2:** `SaveLock.release` liefert `true`, sobald der Halt aufgegeben ist, auch wenn der Ordner liegen bleibt (nur Warnung). Damit melden Kampagnensperre und Kader nach gelungenem Speichern nicht mehr `checkpoint_lock_release_failed`; ein echter Fehler (Gegenprobe: veraltete `expected_version` → `active_checkpoint_changed`) bleibt sichtbar. Die Lesekollision ist billig vermieden: Unter Windows liest der Übernehmer die Besitzerdatei erst nach dem Umbenennen; die Freigabe versucht das Umbenennen bis zu fünfmal (5, 10, 20, 40 ms Pause).
- **N1:** `acquire` versucht bei „existiert schon, aber gleich wieder weg" erneut statt Fehler 32 zu melden (insgesamt vier Versuche).
- **N2:** Prüfschärfe zurück: „other-writer"-Prüfung von `restore_backup_if_missing` im Absturzprüfer, Ziel + Sicherung, mehrere Sicherungen, eigene behaltene Sperre (`held`/`own`/Kadertext „neu starten"), Startprüfung bei lebenden Fremdhaltern.
- **N3:** Ein alter Stand taucht nicht wieder auf. Kleinste saubere Lösung: Zurückgelegt wird nur eine Sicherung `X.tmp-<s>.backup`, deren eigene Temp-Datei `X.tmp-<s>` noch liegt. Nur dieses Paar entsteht beim Absturz mitten im Austausch; eine Sicherung ohne Temp-Datei stammt aus einem gelungenen Austausch, deren Löschen scheiterte, und ist veraltet. Damit braucht es weder Zeitstempelvergleiche noch eine Merkdatei, und ein absichtlich entferntes Ziel (Archivieren, Ausmustern) wird nie aus einer alten Sicherung zurückgeholt.
- **N4:** Vertrag (`docs/dev/save_lock_contract.md`) und `native/file_io/README.md` richtiggestellt (Freigabe per Umbenennen auf `.stale-*`, Wiederholungen, Abräumen der `.stale-*`-Ordner durch die Startprüfung, rund 13 ms Totzeit nach dem Tod eines Halters, Rücklegeregel).
- **M3:** `map_editor.gd` nur die zwei Texte bei gesperrtem Speichern (keine Handrettung mehr). `campaign_save_projection.gd` und `campaign_save_blocked_text_verifier.gd` unberührt (Text zieht der Dirigent nach).
- `review_v1_guard_crash_verifier` war in der Schlussrunde zweimal rot: Er versuchte die Übernahme sofort nach `OS.kill`, also in der Totzeit von rund 13 ms (gemessen 12–18 ms bis zur Übernahme). Der Prüfer versucht jetzt bis zu einer Sekunde lang erneut; danach dreimal einzeln und einmal im Stapel grün.

Rotnachweis (Produktivdateien vorübergehend auf e77499685): `save_lock_orphan_takeover_verifier` 75/6, `review_atomic_save_locked_verifier` 58 Prüfungen, 1 Fehler (Editortext). Absturzpaar dort schon grün (die wieder aufgenommene Prüfung ist Regressionsschutz).

Schlussstand (alle Exit 0, kein `SCRIPT ERROR`/`Parse Error`, je Lauf eigenes Wegwerfprofil):

| Prüfer | Ergebnis |
|---|---|
| `save_lock_orphan_takeover_verifier` | 81/0 |
| `review_atomic_save_locked_verifier` | 58/0 |
| `review_atomic_crash_child` + `review_atomic_crash_restart_verifier` (`during_write`, `moved`) | PASS/PASS |
| `review_campaign_checkpoint_lock_verifier`, `review_campaign_checkpoint_race_verifier`, `review_long_filename_verifier`, `review_checkpoint_replace_failure_verifier`, `review_v1_guard_crash_verifier` | PASS |
| `review_v1_capture_lock_verifier`, `review_v1_restore_commit_guard_verifier` | 0 Fehler |
| `review_roster_ensure_safety_verifier` / `review_archive_race_verifier` | 6/0, 16/0 |
| `review_v4_active_store_guard` / `home_binding` / `hull_guard_owner_swap` / `live_home_capture` | 14/0, 41/0, 29/0, 27/0 |
| `sp1_kampagne_ersetzen_menueweg_verifier` (leeres Profil) | 28/0 |
| `campaign_save_blocked_text_verifier` | 59/0 |
| `gefechts_save_fortsetzen_verifier` | 74/0 |
| `stable_mission_lifecycle_checkpoint_verifier` | 33/0 |

Dauerlauf-Probe (Wegwerfskript, nicht eingecheckt): drei Prozesse, je 300 Runden „dieselbe Datei atomar schreiben + dieselbe Kampagnensperre nehmen und freigeben". Ergebnis: 0 andere Schreibfehler als `ERR_BUSY` (kein Fehler 32), 0 gescheiterte Freigaben, 0 andere Sperrgründe als `checkpoint_write_locked`; `ERR_BUSY` bzw. „gesperrt" nur bei echter Gleichzeitigkeit (Schreiben 115–160, Sperre 26–37 von 300 je Prozess). Danach lag nur die Zieldatei im Ordner. Im Log erscheinen Engine-Zeilen `Couldn't open directory` (Verzeichnisliste eines Sperr- bzw. `.stale-*`-Ordners, den ein anderer Prozess gerade umbenannt oder gelöscht hat); sie dringen nicht als Fehler nach außen, sind aber Lognoise.

## Risiken / offene Punkte
- **Kampagnen-Hinweistext, erledigt beim Zusammenführen (05.12.2026):** `blocked_text("checkpoint_write_locked", <Besitzer>)` nennt bei `other_instance` die zweite laufende Instanz und rät bei `own` zum Neustart; `meta_layer_flow.gd` reicht `holder` der Kampagnensperre als Zusatz durch. `campaign_save_blocked_text_verifier` 72/3 → 75/0. Geprüft ist der Textweg; das Durchreichen im Speicherweg ist nur am Code gelesen. Wege, die die Sperre über `ATOMIC.is_write_locked` erkennen, kennen keinen Besitzer und behalten den allgemeinen Satz. Ursprünglicher Punkt:
- **Kampagnen-Hinweistext (Parallel-Task-Datei):** `campaign_save_projection.gd` `blocked_text("checkpoint_write_locked")` sagt weiter „… oder ist nach einem Fehler gesperrt. Bitte später erneut versuchen." Vorschlag: „Eine zweite laufende Spielinstanz verwendet den Spielstand gerade. Bitte die andere Instanz schließen." Die Stores liefern dazu jetzt `holder` (`other_instance`, `own`, `recent_unknown`) im Ergebnis der Kampagnensperre; für `own` (nach unsicherem Schreibfehler in diesem Lauf) passt „Bitte das Spiel neu starten". `campaign_save_blocked_text_verifier` prüft den heutigen Satz (59/0) und müsste mitgezogen werden.
- ~~`campaign_active_checkpoint_store.gd` fragt Schreibsperren direkt per `dir_exists` ab~~ Erledigt in der Nacharbeit (siehe unten).
- `campaign_start_configuration.gd`: Nur Zeilen 371–374 (Autosave-Drosselung) prüfen weiterhin per `dir_exists` auf den Kampagnensperrordner; das schaltet nur die Drosselung ab. Die frühere Aussage, die Datei prüfe nur für die Drosselung, war falsch: Die Abfragen bei 427, 445 und 493 blockierten den Einstieg und laufen seit der Nacharbeit über `is_write_locked`.
- Lange Dateinamen (`.sb-lock-<hash>`, `.sb-tmp-*`): Die Startprüfung überspringt sie; der nächste Schreibversuch übernimmt die Sperre, kann `.sb-tmp-*`-Reste aber keiner Datei zuordnen und lässt sie liegen.
- Erstes Speichern abgestürzt (Ziel fehlt, keine Sicherung): Die Temp-Datei bleibt dauerhaft liegen (bewusst, Vollständigkeit unbekannt).
- Eine Sperre, die ein Prozess nach unsicherem Austausch behält (`ERR_BUSY`), blockiert diese Datei bis zum Ende des Laufs (Vertrag Punkt 4).
- Altsperren ohne Besitzerdatei blockieren bis zu 300 s; ebenso ein seltener leerer Ordner aus einem abgebrochenen Anlegeversuch.
- Unix nur bestmöglich (PID-Prüfung, Wettlauf-Fenster), nicht ausgeführt.
- `.uid`-Dateien der neuen Skripte sind wie im übrigen Repo nicht eingecheckt.
