extends RefCounted
## Writes complete bytes beside the destination, verifies them, then replaces it.
## Optional expected versions reject stale drafts while holding the target lock.

static var _name_lock: Mutex = Mutex.new()
static var _serial: int = 0

static func unique_suffix() -> String:
	_name_lock.lock()
	_serial += 1
	var suffix := "%d-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec(), _serial]
	_name_lock.unlock()
	return suffix

## Preserve the legacy lock name whenever it fits, so old and new processes
## continue to coordinate. Longer targets could never acquire that old lock.
static func lock_path_for(path: String) -> String:
	var absolute := ProjectSettings.globalize_path(path).simplify_path()
	var name := absolute.get_file()
	var units := int(name.to_utf16_buffer().size() / 2) if OS.get_name() == "Windows" else name.to_utf8_buffer().size()
	if units <= 244:
		return absolute + ".write-lock"
	var identity := absolute.to_lower() if OS.get_name() == "Windows" else absolute
	return absolute.get_base_dir().path_join(".sb-lock-" + identity.sha256_text())

static func write_bytes(path: String, data: PackedByteArray, write_operation: Callable = Callable(), exchange_operation: Callable = Callable(), expected_version: String = "") -> Error:
	if path.strip_edges().is_empty():
		return ERR_INVALID_PARAMETER
	var absolute := ProjectSettings.globalize_path(path)
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute.get_base_dir())
	if directory_error != OK:
		return directory_error
	var lock_path := lock_path_for(absolute)
	var lock_error := DirAccess.make_dir_absolute(lock_path)
	if lock_error != OK:
		return ERR_BUSY if DirAccess.dir_exists_absolute(lock_path) else lock_error
	var result := ERR_FILE_ALREADY_IN_USE if not expected_version.is_empty() and (expected_version == "unreadable" or file_version(absolute) != expected_version) else _write_bytes_locked(absolute, data, write_operation, exchange_operation)
	# A retained backup or uncertain target must not be overwritten on retry.
	if result == ERR_BUSY:
		return result
	if DirAccess.remove_absolute(lock_path) != OK:
		return ERR_CANT_CREATE
	return result

static func _write_bytes_locked(absolute: String, data: PackedByteArray, write_operation: Callable, exchange_operation: Callable) -> Error:
	var name := absolute.get_file()
	var units := int(name.to_utf16_buffer().size() / 2) if OS.get_name() == "Windows" else name.to_utf8_buffer().size()
	var temporary := absolute + ".tmp-" + unique_suffix() if units <= 180 else absolute.get_base_dir().path_join(".sb-tmp-" + unique_suffix())
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	# A caller can supply a writer for alternate storage or controlled IO failures.
	var written: bool = bool(write_operation.call(file, data)) if write_operation.is_valid() else file.store_buffer(data)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if not written or write_error != OK:
		DirAccess.remove_absolute(temporary)
		return write_error if write_error != OK else ERR_FILE_CANT_WRITE
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(data)
	if not FileAccess.file_exists(temporary) or FileAccess.get_sha256(temporary) != hasher.finish().hex_encode():
		DirAccess.remove_absolute(temporary)
		return ERR_FILE_CANT_WRITE
	var replace_error := ERR_UNAVAILABLE
	if OS.get_name() == "Windows":
		if not ClassDB.class_exists("NativeFileExchange"):
			DirAccess.remove_absolute(temporary)
			return ERR_UNAVAILABLE
		var backend = ClassDB.instantiate("NativeFileExchange")
		var backup := temporary + ".backup"
		# Nur ein bestaetigtes ERR_FILE_NOT_FOUND gilt als "Ziel fehlt"; jeder andere Lesefehler gilt als vorhanden.
		var target_probe := FileAccess.open(absolute, FileAccess.READ)
		var target_was_missing := target_probe == null and FileAccess.get_open_error() == ERR_FILE_NOT_FOUND
		if target_probe != null:
			target_probe.close()
		var exchange: Dictionary = exchange_operation.call(temporary, absolute, backup) if exchange_operation.is_valid() else backend.call("replace_file", temporary, absolute, backup)
		if bool(exchange.get("ok", false)):
			if bool(exchange.get("backup_retained", false)):
				push_warning("Speichern erfolgreich; Sicherung konnte nicht entfernt werden: %s" % backup)
			replace_error = OK
		elif bool(exchange.get("backup_retained", false)):
			push_warning("Speichern fehlgeschlagen; Sicherung erhalten: %s (Windows %s)." % [backup, str(exchange.get("win32_error", "?"))])
			return ERR_BUSY
		elif not bool(exchange.get("target_present", true)) and target_was_missing and not FileAccess.file_exists(absolute):
			# Erstes Speichern, Verschieben gescheitert: nichts ging verloren, also Temp-Datei weg und Sperre frei.
			push_warning("Erstes Speichern fehlgeschlagen (Windows %s); nichts ging verloren: %s" % [str(exchange.get("win32_error", "?")), absolute])
			replace_error = ERR_FILE_CANT_WRITE
		elif not bool(exchange.get("target_present", true)):
			push_warning("Speichern fehlgeschlagen; temporaere Datei erhalten: %s (Windows %s)." % [temporary, str(exchange.get("win32_error", "?"))])
			return ERR_BUSY
		else:
			replace_error = ERR_FILE_CANT_WRITE
	elif OS.get_name() in ["Linux", "FreeBSD", "NetBSD", "OpenBSD", "macOS"]:
		# Godot's Unix backend invokes rename(2); source and target share a directory.
		replace_error = DirAccess.rename_absolute(temporary, absolute)
	if replace_error != OK:
		DirAccess.remove_absolute(temporary)
	return replace_error

static func file_version(path: String) -> String:
	var probe := FileAccess.open(path, FileAccess.READ)
	if probe == null:
		return "missing" if FileAccess.get_open_error() == ERR_FILE_NOT_FOUND else "unreadable"
	probe.close()
	var digest := FileAccess.get_sha256(path)
	return "sha256:" + digest if not digest.is_empty() else "unreadable"

static func bytes_version(data: PackedByteArray) -> String:
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(data)
	return "sha256:" + hasher.finish().hex_encode()

static func write_text(path: String, text: String, expected_version: String = "") -> Error:
	return write_bytes(path, text.to_utf8_buffer(), Callable(), Callable(), expected_version)
