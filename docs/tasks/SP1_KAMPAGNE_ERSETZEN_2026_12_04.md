# SP1: Kampagne ersetzen bei ungültigem Basisstand

## Ziel / Problem
Wer im Hauptmenü „Kampagne ersetzen“ bestätigt, während der vorhandene Basisstand `user://campaigns/introduction/checkpoint_v1.json` nicht mehr gültig lädt (zum Beispiel nach einem Formatwechsel), spielt eine neue Kampagne, die nie auf die Platte kommt. Schon der Startstand und jeder weitere Speicherversuch enden mit `previous_checkpoint_invalid`; nach Spielende ist die Datei unverändert ungültig. Ziel: Der ausdrücklich bestätigte Weg „neue Kampagne ersetzt vorhandenen Stand“ legt einen ungültigen alten Basisstand weg und schreibt danach den neuen Startstand.

## Ursache
- `CampaignCheckpointStore._save_checkpoint_locked` lädt eine vorhandene Datei vor dem Überschreiben. Lädt sie nicht, wird abgelehnt (`previous_checkpoint_invalid`). Das ist der einzige Schreibweg für den Basisstand.
- Die Prüfung stammt aus `0f2388c42` („Kampagnencheckpoints transaktional absichern“, Task `CHECKPOINT_WINDOWS_AUSTAUSCH_2026_12_02.md`): „Vorhandene kaputte Checkpoints bleiben erhalten.“ Ein normaler Heimspeicher darf einen kaputten, eventuell noch rettbaren Stand nicht still überschreiben. Diese Regel bleibt.
- `CampaignStartConfiguration._prepare_checkpoint_entry_locked` merkt sich für `new` nur die Dateiversion des alten Stands und räumt ihn nicht weg. Das Hauptmenü fragt schon bei bloßer Existenz der Datei nach dem Ersetzen (`main_menu_screen.gd`, `_campaign_checkpoint_exists`).
- Kein Produktivskript löscht, verschiebt oder archiviert `checkpoint_v1.json`.

## Umfang
- Neue Store-Funktion `_retire_invalid_checkpoint_locked(expected_sha256, path)` im Heim-Store: Der Aufrufer hält die Kampagnensperre. Ein gültiger Vorgänger bleibt unberührt. Ein ungültiger Vorgänger mit genau der erwarteten Prüfsumme wird bytegleich nach `checkpoint_v1.retired-<sha256>.json` umbenannt (Vorbild: `CampaignActiveCheckpointStore._archive_checkpoint_locked`). Liegt dort schon ein Archiv mit gleicher Prüfsumme, wird nur das Original entfernt; ein abweichendes Archiv ist ein Konflikt.
- `_prepare_checkpoint_entry_locked` ruft sie nur für `action == "new"` auf, unter der Sperre, die `configure` bereits über Basis-, Einsatz- und Malusdatei hält. Danach gilt die Basisversion als `missing`, und der erste Basisspeicher schreibt wie bei einer Erstinstallation.
- Scheitert das Weglegen, lehnt der Start mit einer eigenen Meldung ab; die alte Datei bleibt unverändert (Umbenennen ist atomar, bei Fehler passiert nichts).
- Als ungültig gilt nur ein Parse- oder Validierungsfehler (auch eine lesbare Datei über `MAX_BYTES`). Eine nicht lesbare, etwa kurz gesperrte Datei wird nicht weggelegt; der Start lehnt dann ab (`checkpoint_unreadable`, in der Praxis schon vorher über `file_version == "unreadable"` bzw. eine leere Prüfsumme).
- Das Weglegen greift bei jedem Start mit Aktion `new`, nicht nur nach dem Ersetzen-Dialog des Hauptmenüs: auch beim Neustart aus dem Bankrott-Bildschirm (`meta_layer_flow._on_bankruptcy_action`, `request_start(tree, "campaign", "new")`) und bei Prüfern, die `request_start(..., "campaign", "new")` aufrufen.
- Warum vor dem ersten Speichern und nicht wie beim Einsatzstand erst beim ersten Commit: Beim Einsatzstand bleibt der alte Basisstand die Wahrheit, bis der neue Commit dessen Prüfsumme festhält. Ein ungültiger Basisstand ist dagegen selbst das Hindernis für jeden Commit, und der Basis-Schreibweg soll ihn weiterhin nie überschreiben. Deshalb räumt der Start ihn unter derselben Sperre weg, und die Prüfung in `_save_checkpoint_locked` bleibt unverändert. Bricht das Spiel zwischen Weglegen und erstem Speichern ab, gibt es keinen Basisstand mehr; der alte liegt bytegleich als Archiv vor.

## Zustandsbesitz
Der Zustandsbesitz bleibt beim Heim-Store (`campaign_checkpoint_store.gd`): Er entscheidet, ob der Vorgänger gültig ist, und legt ihn weg. Die Startkonfiguration ruft nur unter der bestehenden Sperre auf und übernimmt die neue Dateiversion. UI und Hauptmenü bleiben unverändert.

## Nicht-Ziele
- Keine Aufweichung von `previous_checkpoint_invalid` für normale Heimspeicher, Fortsetzen oder „Letzten Basisstand laden“.
- Keine Migration oder Reparatur alter Stände (Projektentscheidung: alte Spielstände verfallen mit einer neuen Version).
- Kein Archiv für einen gültigen alten Stand beim Ersetzen (bisheriges Verhalten bleibt).
- Malus-Zusatzdatei und Einsatzstand: unverändert. Die Malusdatei räumt der bestehende Weg `meta_layer_flow._apply_pending_total_loss_penalty` für `new` unabhängig vom Basisstand weg; ein alter Einsatzstand wird wie bisher beim ersten Basis-Commit der neuen Kampagne über `retired_active_checkpoint_sha256` archiviert. Beide Wege hängen nicht an der Gültigkeit der alten Basisdatei.
- Keine Änderung an Sperrlogik, Meldungstexten anderer Fälle, V4-Pfad (`campaign_v4_solo_slot.gd`) oder Hauptmenü.

## Relevante Contracts / Dokumente
- `docs/dev/campaign_introduction_contract.md` (Abschnitt Checkpoint: „Neue Kampagne ersetzt einen vorhandenen Stand nur nach Menübestätigung“, Archivierung des Einsatzstands als `.retired-<sha256>`)
- `docs/dev/campaign_save_feedback_contract.md`
- `docs/tasks/CHECKPOINT_WINDOWS_AUSTAUSCH_2026_12_02.md`

## Akzeptanzkriterien
1. Ungültige Altdatei, Start `new` unter der Sperre: Start gelingt, die Altdatei liegt bytegleich als `checkpoint_v1.retired-<sha256>.json` vor, `checkpoint_v1.json` fehlt.
2. Der anschließende Basis-Commit der neuen Kampagne schreibt den Startstand; erneutes Laden mit `load_checkpoint()` gelingt.
3. Gegenfall: Ein normaler Heimspeicher (Owner-Pfad `_commit_home_checkpoint_locked` und `save_checkpoint`) über einem ungültigen Vorgänger bleibt mit `previous_checkpoint_invalid` abgelehnt; die Datei bleibt bytegleich.
4. Weglegen scheitert (abweichendes Archiv vorhanden): Start lehnt mit Meldung ab, Altdatei und vorhandenes Archiv bleiben bytegleich.
5. Gültiger alter Stand und Start `new`: kein Archiv, Datei unverändert bis zum ersten Basisspeicher (bisheriges Verhalten).

## Betroffene Dateien
- `scripts/meta/campaign_checkpoint_store.gd`
- `scripts/meta/campaign_start_configuration.gd`
- `scripts/tests/review_pending_checkpoint_guard_verifier.gd` (erweitert)
- diese Task-Datei

## Lokale Prüfung
- Isoliertes Wegwerfprofil: `APPDATA` zeigt auf `%TEMP%\sb_sp1_*`, `SB_REVIEW2_USER_DIR` auf den daraus folgenden `user://`-Ordner; der Verifier bricht ohne bestätigte Isolation ab (`review2_isolated_user_guard.gd`). Das Profil erhält vorher das versionierte Fixture `scripts/tests/fixtures/main_639a49d65_checkpoint.json` als Basisstand.
- `review_pending_checkpoint_guard_verifier` vor der Änderung (rot für SP1) und danach (grün).
- Nachbarn mit demselben Owner: `review_campaign_checkpoint_lock_verifier`, `review_campaign_checkpoint_race_verifier`, `review_checkpoint_replace_failure_verifier`, `review_pending_loss_schema_verifier`, `campaign_active_checkpoint_store_verifier`, `campaign_checkpoint_run_id_verifier`, `review_atomic_no_extension_verifier`.
- Spielerweg (Nachweis 04.12.2026): `sp1_kampagne_ersetzen_menueweg_verifier` startet im Wegwerfprofil die echte Szene `main_menu.tscn`, drückt „Kampagne“, „Neue Kampagne“ und den OK-Knopf des Ersetzen-Dialogs. Danach baut `meta_layer_test.tscn` die Kampagne mit echter Sperre auf und schreibt den Startstand. Ausgangslage ist das Fixture ohne `craft`. Geprüft: Startstand `ok`, Datei lädt gültig, Archiv bytegleich daneben, `.campaign-checkpoint.lock` weg, keine Startfehlermeldung.
- Bankrottweg im selben Lauf: Der Basisstand wird wieder schemaungültig, Tanks leer, Konto −1600. Der Pleite-Bildschirm erscheint über den regulären `_process`-Takt. „Neue Kampagne“ wird zweimal gedrückt (erst Bestätigung), dann folgt der echte Szenenwechsel mit denselben Prüfungen.
- Ergebnis: mit Fix 28/0; gegen die Produktivdateien von `83cbb2fd1` 22/6 (Startstand `previous_checkpoint_invalid`, Datei bleibt ungültig, kein Archiv, je Weg). Headless und gerendert (Vulkan, 1280×720) jeweils 28/0.
- Bildbeleg (außerhalb des Repos): Ersetzen-Dialog im Hauptmenü und Heimatbasis der neuen Kampagne mit „Gespeichert“ und Funkzeile „Basisstand gespeichert“. Den Pleite-Bildschirm zeigt kein Bild.

## Ergebnis 04.12.2026
Basis `83cbb2fd1` (`origin/main`). Alle Läufe in Wegwerfprofilen `%TEMP%\sb_sp1_*`, ohne `SCRIPT ERROR`, `Parse Error` oder `ERROR:`.
- `review_pending_checkpoint_guard_verifier` vor der Änderung 3/4 (ursprüngliche Prüfung PASS; `sp1_retire_failure_rejects_start_and_keeps_files`, `sp1_replace_start_retires_invalid_home`, `sp1_replace_writes_start_checkpoint` mit `previous_checkpoint_invalid`, `sp1_replaced_checkpoint_reloads_and_archive_kept` FAIL), danach 7/0.
- Nachbarn vorher und nachher je PASS, Exit 0: Kampagnensperre, Wettlauf, Austauschfehler, Malus-Schema, Einsatz-Store, Laufkennung.
- `review_atomic_no_extension_verifier` nicht ausführbar: Er verlangt eine umbenannte Review2-Projektkopie ohne native Erweiterung und bricht hier wie vorgesehen mit `ISOLATION REFUSED` ab.
- Nacharbeit nach unabhängiger Prüfung: zweiter Durchlauf mit gültigem JSON in ungültigem Schema (Fixture ohne `craft`) und eine Prüfung mit exklusiv gesperrtem gültigem Basisstand. Gegen die unveränderten Produktivdateien von `83cbb2fd1` 7/8 (alle acht Ersatz-Prüfungen beider Durchläufe rot), mit Fix 15/0. Die Sperrprüfung ist auch ohne Fix grün: Ein gesperrter Stand wird schon über `file_version == "unreadable"` abgelehnt; der neue Zweig in `_retire_invalid_checkpoint_locked` deckt nur das Rennen zwischen Prüfsumme und Öffnen ab und lässt sich nicht gezielt nachstellen.
- `docs/IMPLEMENTATION_STATUS.md` nicht ergänzt: Die Datei ist nicht UTF-8 kodiert und wurde nicht bytegenau bearbeitet.

## Risiken / offene Punkte
- Bestätigt der Spieler das Ersetzen und beendet das Spiel vor dem ersten Basisspeicher, fehlt danach der Basisstand; der alte Stand liegt als Archiv vor. Da der alte Stand ohnehin nicht ladbar war, geht nichts Spielbares verloren.
- Prüfer, die ohne Wegwerfprofil `request_start(..., "campaign", "new")` aufrufen, legen jetzt einen ungültigen echten Basisstand weg (vorher scheiterte nur das Speichern). Das Original bleibt als Archiv erhalten.
- Archivdateien sammeln sich an und werden nicht aufgeräumt (wie beim Einsatzstand).
- Die echte Menüführung (Bestätigungsdialog bis zur Mondbasis) ist nur strukturell über den Owner-Pfad geprüft, nicht im sichtbaren Spiel.
