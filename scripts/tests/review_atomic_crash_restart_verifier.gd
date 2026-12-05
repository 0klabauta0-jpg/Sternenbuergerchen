extends SceneTree
## Laeuft nach review_atomic_crash_child.gd (gleiche SB_ATOMIC_CASE/SB_CRASH_STAGE) und prueft den Neustart.
## Seit SP2/KE2 (docs/dev/save_lock_contract.md) gibt es keine Handrettung mehr: Die Sperre des abgestuerzten
## Prozesses wird uebernommen; fehlt das Ziel, kommt die Sicherung (aelterer gueltiger Stand) automatisch zurueck.

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")

func _init() -> void:
	call_deferred("_run")

func _leftovers(absolute: String) -> PackedStringArray:
	var result := PackedStringArray()
	for name in DirAccess.get_files_at(absolute.get_base_dir()):
		if name.begins_with(absolute.get_file() + ".tmp-"):
			result.append(name)
	return result

func _run() -> void:
	var isolation: Dictionary = GUARD.verdict_from_environment()
	var case_name := OS.get_environment("SB_ATOMIC_CASE")
	if not isolation.ok or not case_name.begins_with("review_crash_"):
		quit(2)
		return
	var target := ("user://" + case_name).path_join("save.json")
	var absolute := ProjectSettings.globalize_path(target)
	var lock := ATOMIC.lock_path_for(absolute)
	if OS.get_environment("SB_CRASH_STAGE") == "during_write":
		# Absturz mitten im Schreiben: Ziel unberuehrt, Sperre und halbe Temp-Datei liegen.
		var intact: bool = DirAccess.dir_exists_absolute(lock) and FileAccess.get_file_as_string(target) == "original-before-crash" and _leftovers(absolute).size() == 1
		intact = intact and ATOMIC.write_text(target, "after-recovery") == OK and FileAccess.get_file_as_string(target) == "after-recovery"
		intact = intact and not DirAccess.dir_exists_absolute(lock) and _leftovers(absolute).is_empty()
		print("REVIEW_ATOMIC_CRASH_RESTART %s" % ["PASS" if intact else "FAIL"])
		quit(0 if intact else 1)
		return
	# Absturz waehrend des Austauschs: Ziel fehlt, Sicherung und Temp-Datei liegen, Sperre ohne lebenden Besitzer.
	var leftovers := _leftovers(absolute)
	var backups := 0
	for name in leftovers:
		if name.ends_with(".backup"):
			backups += 1
			if FileAccess.get_file_as_string(absolute.get_base_dir().path_join(name)) != "original-before-crash":
				backups = -100
	var ok: bool = DirAccess.dir_exists_absolute(lock) and not FileAccess.file_exists(target) and leftovers.size() == 2 and backups == 1
	# Die Wiederherstellung laeuft jetzt im Produktivpfad: Sie darf nie ein inzwischen vorhandenes Ziel
	# ueberschreiben (fremder Schreiber), und die Sicherung bleibt dabei erhalten.
	var backup_path := ""
	for name in leftovers:
		if name.ends_with(".backup"):
			backup_path = absolute.get_base_dir().path_join(name)
	if ok:
		var backend = ClassDB.instantiate("NativeFileExchange")
		var other := FileAccess.open(target, FileAccess.WRITE)
		other.store_string("other-writer")
		other.close()
		ok = not bool(backend.call("restore_backup_if_missing", absolute, backup_path)) and FileAccess.get_file_as_string(target) == "other-writer" and FileAccess.file_exists(backup_path)
		ok = ok and DirAccess.remove_absolute(absolute) == OK
	# Die Startpruefung bzw. jede Sperrabfrage uebernimmt die verwaiste Sperre und legt den alten Stand zurueck.
	ok = ok and ATOMIC.recover_stale_lock(target) == "reclaimed"
	ok = ok and FileAccess.get_file_as_string(target) == "original-before-crash" and _leftovers(absolute).is_empty() and not DirAccess.dir_exists_absolute(lock)
	ok = ok and ATOMIC.write_text(target, "after-recovery", ATOMIC.bytes_version("original-before-crash".to_utf8_buffer())) == OK
	ok = ok and FileAccess.get_file_as_string(target) == "after-recovery"
	print("REVIEW_ATOMIC_CRASH_RESTART %s" % ["PASS" if ok else "FAIL"])
	quit(0 if ok else 1)
