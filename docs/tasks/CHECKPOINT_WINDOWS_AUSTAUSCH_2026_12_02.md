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
