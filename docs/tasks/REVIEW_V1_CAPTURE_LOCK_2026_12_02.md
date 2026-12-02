# V1-Aktivspeicherung: Sperre ueber Aufnahme und Schreiben

## Ziel und Ursache

Der aktuelle V1-Aktivpfad nimmt den Livezustand vor Erwerb der Kampagnensperre auf; erst der Store sperrt und validiert vor dem Dateiaustausch erneut. Die gemeinsame Sperre soll bereits vor der Aufnahme bestehen und bis zum erfolgreichen oder kontrolliert fehlgeschlagenen Schreiben gehalten werden. Das erleichtert spaeter dieselbe Transaktionsgrenze fuer autorisierte Team- und Mehrschiffpfade.

## Umfang und Nicht-Ziele

Nur der vorhandene synchrone Einzelspieler-V1-Speicherpfad und der zugehoerige Active-Store werden angepasst. Der gemeinsame Kampagnenlock bleibt Besitzer der Sperre, der Active-Store Besitzer des Austauschs. Es gibt keine neue Teamautorisierung, keine V2-Freigabe, keine andere Zustandswahrheit und keine Aenderung von Home-/Active-Dateiformaten. Der Store darf nicht versuchen, dieselbe Sperre erneut zu erwerben. Fehler mit ungewissem Dateizustand muessen die Sperre weiterhin zurueckhalten.

## Akzeptanz und Pruefung

- Ein belegter Kampagnenlock verhindert schon die Aufnahme; eine getrennte Instanz des echten Heimat-Stores darf waehrend einer aktiven Aufnahme nicht schreiben.
- Freigabe und erneuter Versuch funktionieren bei fruehzeitigem Capturefehler. Bestehende Save-/Continue-, Dateikonflikt- und V1-Store-Regressionen bleiben erhalten.
- Der interne Storezugang verlangt den eigenen registrierten Handle fuer Heimat- und Aktivscope; gefaelschte, fremde, freigegebene und waehrend Validierung entzogene Handles werden abgewiesen. Ein unsicherer Dateiaustausch behaelt die Sperre.
- Getrennte Wegwerfprofile, vollstaendige Prozess- und Engineprotokolle, Rot-/Gruennachweis; keine Ausgabe als produktives Mehrschiff-Gate.

## Betroffene Dateien und Risiken

`scripts/meta/campaign_start_configuration.gd`, `scripts/meta/campaign_active_checkpoint_store.gd` und gezielte Verifier. Sperrbesitz, Retain-Lock-Fehler, moegliche Doppelverriegelung und synchrone Ausfuehrung sind beim Review gesondert zu pruefen. Bei Prozessabbruch bleibt eine Sperre bewusst bestehen; Team-Owner und transaktionaler Welt-/Szenencommit bleiben offen.

## Zwischenstand

Ein frischer Import auf `c99a9859a` endete mit Exit 0 (`%TEMP%/sb_review_v1_capture_lock_import.log`, UID-Fallbacks und Reporttexturwarnung). Der Rotlauf mit isoliertem Profil erreichte drei erwartete Fehler: kein verifizierter Handle/Storepfad, kein fruehes Ablehnen bei belegter Sperre und ein zweiter Heimatstore-Prozess, der waehrend Capture die Eingabepruefung statt der Sperre erreichte. Heimat und Active blieben unveraendert (`%TEMP%/sb_review_v1_capture_lock_red.log`).

Der Gegenlauf bestand 21 gepruefte Faelle mit Exit 0 (`%TEMP%/sb_review_v1_capture_lock_green4.log`), darunter gefaelschte, fremde, freigegebene und waehrend verschiedener Validatoren entzogene Handles, ein fremd neu belegtes Sperrverzeichnis, Hash-Erhalt, zurueckgehaltene Sperre bei blockierter Datei und echte Zweitprozess-Konkurrenz im Capture. Ein gezielt ausgeloester Capture-Assertionsfehler gab die Sperre frei (Exit 0, `%TEMP%/sb_review_v1_capture_lock_fault2.log`); das dortige `SCRIPT ERROR` ist Bestandteil der Fehlerprobe und kein sauberer Engine-Gate. Ein separater, bewusst beendeter Childprozess hinterliess den Marker und blockierte erneuten Zugriff; nach Beiseitelegen seines Sperrordners im Wegwerfprofil war erneuter Erwerb moeglich (Exit 0, `%TEMP%/sb_review_v1_guard_crash.log`).

Echter Einzelspieler-Anflug mit Marker: Speichern und Wiederholung 39/0, danach separater Neustart und Landung 20/0; beide Exit 0, je zwei UID-Fallbacks, keine Enginefehler/Objektreste (`%TEMP%/sb_review_v1_capture_real2_save.log`, `%TEMP%/sb_review_v1_capture_real2_restart.log`). V1-Store-, V2-Tiefen- und Zwei-Prozess-Checkpointregression bestanden (je Exit 0, `%TEMP%/sb_review_v1_capture_store_reg.log`, `%TEMP%/sb_review_v1_capture_depth_reg.log`, `%TEMP%/sb_review_v1_capture_race_reg.log`). Dies belegt weder Teamautoritaet noch Mehrschiff- oder Welttransaktionsfreigabe.

## Sperrmarker und Wiederherstellung

Die V1-Lease legt in der bereits bestehenden `.campaign-checkpoint.lock` einen zufaelligen `.lease`-Marker ab und vergleicht ihn bei jeder Handlepruefung und vor der Freigabe. Die registrierte In-Process-Identitaet und der Marker verhindern, dass ein fremder, bereits freigegebener oder nach kontrolliertem Entfernen neu belegter Lock wie die urspruengliche Lease verwendet wird. Markerpruefung und Entfernung sind keine einzelne native atomare Operation: Ein anderer Prozess, der entgegen dem kooperativen Vertrag eine aktive Sperre entfernt und zugleich ersetzt, kann weiterhin ein nicht getestetes Interleave erzeugen. Aktive Fremdsperren werden niemals automatisch geloescht.

Nach einem Absturz kann das Verzeichnis mit `.lease` absichtlich liegenbleiben; die Speicherdateien und moegliche `.write-lock`-/Backupreste sind dabei nicht automatisch aufgeloest. Zur manuellen Diagnose erst alle Spiel- und Godot-Prozesse wirklich beenden und sicherstellen, dass kein anderer Nutzer oder Prozess dasselbe Profil schreibt. Danach kann das verwaiste Verzeichnis `%APPDATA%/Godot/app_userdata/Sternenbuergerchen/campaigns/introduction/.campaign-checkpoint.lock` einschliesslich `.lease` als Ganzes neben dem Profil zur Beweissicherung umbenannt werden. Vorhandene `.write-lock`, temporaere Dateien und Backups nicht loeschen oder ueberschreiben; ihr Zustand erfordert gesonderte Pruefung. Anschliessend Spielstand und erneutes Speichern pruefen. Bei geteilter oder umgeleiteter Profilablage gilt der tatsaechliche `user://`-Pfad; bei unklarer Prozesslage nicht eingreifen.

## Unabhängiger Integrationsnachlauf
Auf dem aktuellen Freigabestand mit zusätzlichem Blankenstein-Vorbereitungskatalog im frischen Temp-Profil: `review_v1_capture_lock_verifier` 21/0 einschließlich echtem Zweitprozess und ABA-Gegenprobe, `campaign_active_checkpoint_store_verifier` PASS und V2-Tiefenprüfung 7/0, jeweils Exit 0 ohne ERROR-/WARNING-Zeilen. Die getrennten echten Save-/Continue-Läufe oben stammen aus dem eigenen, frisch importierten Kandidatenworktree; eine Mehrschiff- oder Teamfreigabe folgt daraus nicht.
