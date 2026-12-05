# Speichersperren: Besitzer, Lebendprüfung, Übernahme

Stand: 05.12.2026 (Task `docs/tasks/SPERREN_VERWAIST_UEBERNEHMEN_2026_12_05.md`, Befunde SP2 und KE2 aus `docs/reports/CODEREVIEW_2026_12_04.html`). Ersetzt die bisherige Absicht „liegengebliebene Sperre nur von Hand entfernen" (Kopfkommentar der Kampagnensperre, `native/file_io/README.md`).

## Geltungsbereich

Drei Sperren schützen Spielstände prozessübergreifend. Alle drei nutzen denselben Baustein `scripts/core/save_lock.gd`:

| Sperre | Ordner | Besitzer im Code |
|---|---|---|
| Atomarer Schreiber, je Zieldatei | `<datei>.write-lock` oder `.sb-lock-<sha256>` (lange Namen) | `scripts/core/atomic_file_writer.gd` |
| Kampagnensperre, je Kampagnenordner | `.campaign-checkpoint.lock` | `scripts/meta/campaign_checkpoint_lock.gd` |
| Kadersperre, je Profilordner | `.roster-write-lock` | `scripts/meta/player_roster_store.gd` |

Die Sperren gehören dem Speicherweg (Store/Schreiber). UI liest höchstens eine Beschreibung des Sperrzustands für ihren Hinweistext und hält keinen eigenen Sperrzustand.

## Gewünschtes Verhalten

1. **Besitzerangabe.** Wer eine Sperre anlegt, legt im Sperrordner eine Besitzerdatei `owner-<zufall>.json` an mit Prozesskennung (`pid`), Laufkennung (`run_id`, zufällig je Prozess), Startzeit des Prozesses (`process_started_unix`) und Anlagezeit (`created_unix`). Er hält diese Datei offen, solange er die Sperre hält.
2. **Lebt der Besitzer?** Unter Windows ist das offene Handle selbst der Lebensbeweis: Solange ein Prozess eine Datei im Sperrordner offen hält, lässt Windows den Ordner nicht umbenennen. Stirbt der Prozess (Absturz, Abschuss, Stromausfall), schließt das Betriebssystem alle Handles. Die Prozesskennung allein wird **nicht** zur Lebendprüfung verwendet, weil Windows Kennungen wiederverwendet. `pid`, `run_id` und Startzeit stehen in der Datei für Diagnose und für die Erkennung „eigene Sperre".
3. **Übernahme.** Findet ein Prozess eine Sperre vor, die er nicht selbst hält, versucht er, den Sperrordner auf einen eindeutigen Namen `<sperre>.stale-<zufall>` umzubenennen. Gelingt das, hielt niemand mehr eine Datei darin offen: Die Sperre war verwaist, der Prozess räumt den umbenannten Ordner ab und legt die Sperre neu an. Gelingt es nicht, gilt die Sperre als von einer lebenden Instanz gehalten. Das Umbenennen ist atomar; von zwei gleichzeitigen Übernehmern gewinnt höchstens einer.
4. **Eigene Sperre bleibt gültig.** Eine Sperre, die derselbe Prozess noch hält (offener Griff in diesem Prozess), wird nie übernommen, auch nicht vom eigenen Prozess. Das betrifft auch die bewusst behaltene Sperre des atomaren Schreibers nach einem unsicheren Austausch (`ERR_BUSY`): Sie blockiert diese Datei bis zum Ende des Laufs und wird beim nächsten Start mit Wiederherstellung übernommen.
5. **Fremde lebende Instanz wird nie überschrieben.** Zwei gleichzeitig laufende Spiele nehmen sich gegenseitig keine Sperre. Wer warten muss, bekommt eine Ablehnung (Kampagne: `checkpoint_write_locked`, Kader: `roster_write_locked`, Schreiber: `ERR_BUSY`).
6. **Altsperren ohne Besitzerdatei** (frühere Spielversionen, oder ein lebender Prozess in den Millisekunden zwischen Ordneranlage und Besitzerdatei): gelten als gehalten, solange der Ordner jünger als `LEGACY_STALE_SECONDS` = 300 s ist; danach werden sie wie verwaiste Sperren übernommen. Begründung: Jede Sperre wird nur für einen synchronen Speichervorgang gehalten (Sekundenbruchteile bis wenige Sekunden). Fünf Minuten liegen weit darüber und blockieren trotzdem nicht ewig.
7. **Aufräumen beim atomaren Schreiber.** Nach der Übernahme einer verwaisten Schreibsperre (noch unter der neuen Sperre, vor dem Schreiben) gilt für die Zieldatei `X` und ihre Reste `X.tmp-*` und `X.tmp-*.backup`:
   - Fehlt `X` und gibt es Sicherungen (`.backup`, also frühere Inhalte von `X`), wird die jüngste Sicherung über `NativeFileExchange.restore_backup_if_missing` (Windows) bzw. Umbenennen (Unix) nach `X` zurückgelegt. Das ist der ältere gültige Stand; eine dabei liegengebliebene neuere Temp-Datei war nicht bestätigt und wird verworfen.
   - Ist `X` (danach) vorhanden, werden alle Temp-Dateien und Sicherungen zu `X` gelöscht.
   - Fehlt `X` und gibt es keine Sicherung, bleiben vorhandene Temp-Dateien liegen (ihre Vollständigkeit ist unbekannt; nichts wird vernichtet). Warnung im Log.
   - Für lange Dateinamen (`.sb-tmp-*`) ist keine Zuordnung zur Zieldatei möglich; dort wird nur die Sperre übernommen.
8. **Freigabe.** Freigeben heißt: Griff schließen, Besitzerdatei löschen, Ordner löschen (mit drei kurzen Wiederholungen, z. B. gegen Virenscanner). Scheitert das Löschen, bleibt ein Ordner ohne offenen Griff zurück, den jeder spätere Zugriff (auch derselbe Prozess) übernimmt.
9. **Gelungener Austausch ist Erfolg.** Hat der atomare Schreiber die Zieldatei ersetzt und scheitert danach nur die Freigabe der Sperre, meldet er `OK` (mit Warnung), nicht `ERR_CANT_CREATE`.
10. **Start und Einstieg.** Beim Start des Hauptmenüs prüft `SaveLock.recover_user_saves()` die Spielstandsordner (`user://`, `user://campaigns/*`, `user://profiles/*` samt `archive`) einmal auf verwaiste Sperren und übernimmt sie (beim Schreiber samt Aufräumen nach Punkt 7). Zusätzlich übernimmt jeder Sperrversuch und jede Sperrabfrage der Stores (`AtomicFileWriter.is_write_locked`) eine verwaiste Sperre sofort.
11. **Hinweistext.** Der Spieler erfährt von einem früheren Absturz nichts. Eine Sperrmeldung erscheint nur, wenn wirklich eine Sperre besteht; sie nennt dann die zweite laufende Spielinstanz als Grund (bzw. beim eigenen, nach einem Fehler behaltenen Schreibstand den Neustart).

## Grenzen der Lebendprüfung

- **Windows (Zielplattform, auch im exportierten Spiel):** Benötigt nur Godots `FileAccess`/`DirAccess`; kein Editor, keine Zusatzprogramme. Fehlurteile:
  - *Lebend, obwohl tot* (harmlos, vorübergehend): Ein anderes Programm (Virenscanner, Indexdienst, Explorer-Vorschau, Sicherungsprogramm) hält kurz eine Datei im Sperrordner offen. Dann scheitert das Umbenennen einmal; der nächste Versuch übernimmt.
  - *Tot, obwohl lebend:* nur bei Altsperren ohne Besitzerdatei, die ein noch laufender Prozess einer früheren Spielversion länger als 300 s hält (praktisch ausgeschlossen, da Sperren nur während eines Speichervorgangs gehalten werden), oder bei Netzlaufwerken, deren Server offene Handles nicht durchsetzt (Spielstände liegen unter `%APPDATA%`, nicht vorgesehen).
  - Ein hängender, aber lebender Prozess gilt als lebend; seine Sperre wird nicht übernommen.
- **Linux/macOS (nicht Zielplattform, nur bestmöglich):** Offene Dateien verhindern dort kein Umbenennen. Vor dem Umbenennen gilt eine Sperre mit Besitzerdatei deshalb als lebend, wenn `OS.is_process_running(pid)` wahr ist (und die `run_id` nicht die eigene ist). Fehlurteil: eine wiederverwendete Prozesskennung hält eine tote Sperre fest, bis dieser fremde Prozess endet. Zwischen Prüfung und Umbenennen besteht dort ein kleines Wettlauf-Fenster.

## Wettlaufsicherheit

- Anlegen bleibt `make_dir` (atomar, exklusiv).
- Übernahme ist ein einzelnes `rename` auf einen eindeutigen Namen; nur ein Übernehmer kann den Ordner bewegen.
- Ein Prozess, der gerade selbst eine Sperre anlegt, könnte zwischen Ordneranlage und Öffnen der Besitzerdatei von einem Übernehmer verschoben werden. Darum prüft der Anleger nach dem Öffnen, dass im Sperrordner genau **seine** Besitzerdatei liegt; sonst zieht er sich zurück (Datei löschen, Ablehnung) und versucht es höchstens einmal erneut.

## Prüfung

`scripts/tests/save_lock_orphan_takeover_verifier.gd` (mit Kindprozess `save_lock_holder_child.gd`) prüft im Wegwerfprofil mit echten Zweitprozessen: Übernahme nach getötetem Besitzer (Kampagne, Kader, Schreiber), lebender fremder Besitzer bleibt, eigene Sperre bleibt, Altsperre jung/alt, Temp-Datei- und Sicherungsreste, Freigabefehler nach gelungenem Austausch, gleichzeitige Übernahme. `review_atomic_crash_restart_verifier.gd` prüft die automatische Wiederherstellung nach echtem Absturz.
