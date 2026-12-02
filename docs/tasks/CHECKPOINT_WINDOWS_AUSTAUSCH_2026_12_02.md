# Nachfolgeauftrag: Kampagnencheckpoints auf Windows sicher austauschen

## Problem und Ursache
Godot 4.6.2 entfernt im Windows-Backend bei `DirAccess.rename_absolute` fuer unterschiedliche Namen ein vorhandenes Ziel, bevor `MoveFileW` aufgerufen wird. Scheitert der zweite Schritt oder endet der Prozess dazwischen, kann der bisherige Checkpoint unter seinem Originalnamen fehlen. Quelle: [Godot 4.6.2 `DirAccessWindows::rename`](https://github.com/godotengine/godot/blob/4.6.2-stable/drivers/windows/dir_access_windows.cpp#L1593).

## Umfang und Nichtziele
Die getrennten Besitzer `scripts/meta/campaign_active_checkpoint_store.gd` (aktiver Einsatz) und `scripts/meta/campaign_checkpoint_store.gd` (Heimcheckpoint und `save_pending_total_loss`) samt ihren Aufrufern `scripts/meta/campaign_start_configuration.gd` und den Checkpoint-/Fortsetzen-Pfaden pruefen. Ihre Validierung, Archivsemantik und Abwaertskompatibilitaet erhalten. Keine Veraenderung der Spielstandsregeln ohne eigenen Contract.

## Akzeptanz
- Bisherigen aktiven und Heimstand vor jeder Austauschoperation validieren und erhalten; Fehler vor/nach temporarem Schreiben und im Austausch mit Hashvergleich im Wegwerfprofil belegen.
- Konkurrenz, Wiederholung, Absturz und Sperr-/Backup-Wiederherstellung einschliesslich fehlender Windows-Erweiterung pruefen; keine aktiven oder fremden Sperren automatisch entfernen.
- Existierende Checkpoint- und Continue-Verifier sowie echten Spielpfad separat bestehen lassen. Ein exportiertes Windows-Paket mit und ohne DLL pruefen.

## Grundlagen / Risiken
Der 3b-Kandidat enthaelt eine eigenstaendige Windows-GDExtension mit `ReplaceFileW`, Backup und Fail-closed-Verhalten. Microsoft dokumentiert besondere Fehler mit verschobenen Namen und nur bei angegebenem Backup erhaltenem alten Inhalt: [ReplaceFileW](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-replacefilew). Diese Primitive nicht ohne gezielte Integration und eigene Regression als bestehende Checkpoint-Loesung behaupten. Keine pauschale Stromausfallgarantie.

## Stand
Nur Befund und Auftrag; die Kampagnencheckpoint-Implementierung wurde hier nicht veraendert. Betroffen sind `save_checkpoint` der aktiven und Heim-Stores sowie `save_pending_total_loss` im Heim-Store; Archivierungs- und Wiederanlaufpfade muessen ebenfalls einzeln untersucht werden.

## Umsetzungskandidat 02.12.2026
Die Stores fuer aktiven Stand, Heimstand und ausstehenden Totalverlust verwenden die Windows-Primitive aus Paket 3b statt des destruktiven Godot-Zielaustauschs. Eine gemeinsame Verzeichnissperre serialisiert die zusammengehoerigen Dateien; der Heim-Save haelt sie von der Pruefsumme des aktiven Stands bis zum Archivieren. Der Heimowner vergleicht seine beim Laden beobachtete Dateiversion, der aktive Save validiert nach Erwerb der Sperre erneut. Vorhandene kaputte Checkpoints bleiben erhalten. Passende Verlustdateien duerfen durch einen anderen alten Heimowner nicht ueberholt oder ersetzt werden; der eigene bisherige Staging-Ablauf bleibt moeglich. Vergleiche und Loeschen der Verlustdatei verwenden deren Hash. Bei zurueckbehaltener Dateisperre bleibt auch die Transaktionssperre bestehen; keine fremden oder verwaisten Sperren werden automatisch entfernt.

Gezielt geprueft: echter Zweiprozess-Sperrkonflikt mit anschliessender Wiederholung; ungueltiger alter Stand und veralteter Heimowner bleiben erhalten; native Austauschfehlersituation durch Windows-Dateisperre mit Original-Hash und erfolgreichem Retry; active-store-Verifier; Benit-/Kampagnenkette 69/0. Vorherige Verlustregression P9 14/0 und Totalverlust 92/0 liefen auf einem vorherigen Zwischenstand; letzterer enthielt vor der separaten UI-Korrektur einen Enginefehler sowie ObjectDB-Warnung. Finale Wiederholung, unabhängige Codepruefung, tatsaechliche Win32-Sonderfehler 1175–1177 und Pakettest mit/ohne DLL sind noch offen. Fremde Prozesse, die diese Sperre nicht respektieren, Dateisystemaliasse und Stromausfall sind nicht durch diesen Test garantiert.
