extends RefCounted
## Writes complete bytes beside the destination, verifies them, then replaces it.
## Concurrent writers get separate temporary files; completed writes are last-writer-wins.

static var _name_lock: Mutex = Mutex.new()
static var _serial: int = 0

static func unique_suffix() -> String:
	_name_lock.lock()
	_serial += 1
	var suffix := "%d-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec(), _serial]
	_name_lock.unlock()
	return suffix

static func write_bytes(path: String, data: PackedByteArray, write_operation: Callable = Callable(), exchange_operation: Callable = Callable()) -> Error:
	if path.strip_edges().is_empty():
		return ERR_INVALID_PARAMETER
	var absolute := ProjectSettings.globalize_path(path)
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute.get_base_dir())
	if directory_error != OK:
		return directory_error
	var lock_path := absolute + ".write-lock"
	var lock_error := DirAccess.make_dir_absolute(lock_path)
	if lock_error != OK:
		return ERR_BUSY if DirAccess.dir_exists_absolute(lock_path) else lock_error
	var result := _write_bytes_locked(absolute, data, write_operation, exchange_operation)
	# A retained backup or uncertain target must not be overwritten on retry.
	if result == ERR_BUSY:
		return result
	if DirAccess.remove_absolute(lock_path) != OK:
		return ERR_CANT_CREATE
	return result

static func _write_bytes_locked(absolute: String, data: PackedByteArray, write_operation: Callable, exchange_operation: Callable) -> Error:
	var temporary := absolute + ".tmp-" + unique_suffix()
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
		var exchange: Dictionary = exchange_operation.call(temporary, absolute, backup) if exchange_operation.is_valid() else backend.call("replace_file", temporary, absolute, backup)
		if bool(exchange.get("ok", false)):
			if bool(exchange.get("backup_retained", false)):
				push_warning("Speichern erfolgreich; Sicherung konnte nicht entfernt werden: %s" % backup)
			replace_error = OK
		elif bool(exchange.get("backup_retained", false)):
			push_warning("Speichern fehlgeschlagen; Sicherung erhalten: %s (Windows %s)." % [backup, str(exchange.get("win32_error", "?"))])
			return ERR_BUSY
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

static func write_text(path: String, text: String) -> Error:
	return write_bytes(path, text.to_utf8_buffer())
