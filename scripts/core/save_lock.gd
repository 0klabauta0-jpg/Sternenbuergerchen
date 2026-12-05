extends RefCounted
## Prozessuebergreifende Speichersperre fuer Spielstaende (Vertrag docs/dev/save_lock_contract.md).
##
## Eine Sperre ist ein Ordner. Wer ihn anlegt, legt darin eine Besitzerdatei owner-<zufall>.json an
## (Prozesskennung, Laufkennung, Prozessstart, Anlagezeit) und haelt sie offen, solange er die Sperre haelt.
## Lebt der Besitzer? Unter Windows verhindert eine offene Datei im Ordner, dass der Ordner umbenannt wird;
## stirbt der Prozess, schliesst Windows alle Griffe. Die Uebernahme ist darum ein einzelnes Umbenennen des
## Sperrordners auf <sperre>.stale-<zufall>: gelingt es, war die Sperre verwaist, und nur ein Uebernehmer kann
## gewinnen. Prozesskennungen werden wiederverwendet und dienen deshalb nur der Diagnose und der Erkennung der
## eigenen Sperre (Laufkennung); unter Unix ergaenzt OS.is_process_running die Pruefung (bestmoeglich).
## Altsperren ohne Besitzerdatei gelten bis LEGACY_STALE_SECONDS nach ihrer Anlage als gehalten.
## Besitzer: die Speicherwege (atomic_file_writer, campaign_checkpoint_lock, player_roster_store). Keine UI.

const OWNER_PREFIX := "owner-"
const STALE_INFIX := ".stale-"
const LEGACY_STALE_SECONDS := 300.0
## Freigabeversuche mit wachsender Pause (5, 10, 20, 40 ms): Ein Mitbewerber, der gerade die Besitzerdatei
## liest oder prueft, haelt sie nur Mikrosekunden offen; danach gelingt das Umbenennen.
const RELEASE_ATTEMPTS := 5

## Altersgrenze fuer Sperren ohne Besitzerdatei; nur Verifier setzen sie voruebergehend herab.
static var legacy_stale_seconds: float = LEGACY_STALE_SECONDS
static var _run_id: String = ""
static var _process_started_unix: float = 0.0
## Normalisierter Sperrpfad -> {"file": FileAccess, "owner": String}. Nur dieser Prozess.
static var _held: Dictionary = {}
static var _held_mutex: Mutex = Mutex.new()

static func run_id() -> String:
	if _run_id.is_empty():
		_run_id = Crypto.new().generate_random_bytes(16).hex_encode()
		_process_started_unix = Time.get_unix_time_from_system() - Time.get_ticks_msec() / 1000.0
	return _run_id

static func _key(lock_path: String) -> String:
	var key := lock_path.replace("\\", "/").simplify_path().trim_suffix("/")
	return key.to_lower() if OS.get_name() == "Windows" else key

static func holds(lock_path: String) -> bool:
	_held_mutex.lock()
	var held := _held.has(_key(lock_path))
	_held_mutex.unlock()
	return held

## Nimmt den Eintrag aus der Liste und gibt ihn zurueck (leer, wenn nicht gehalten).
static func _take_held(lock_path: String) -> Dictionary:
	_held_mutex.lock()
	var key := _key(lock_path)
	var record: Dictionary = _held.get(key, {})
	_held.erase(key)
	_held_mutex.unlock()
	return record

## Legt die Sperre an oder uebernimmt eine verwaiste. Ergebnis:
## {"ok":true, "reclaimed":bool, "reclaimed_owner":Dictionary} oder
## {"ok":false, "reason":"locked"|"failed", "error":Error, "holder":"own"|"other_instance"|"recent_unknown"}.
static func acquire(lock_path: String) -> Dictionary:
	var reclaimed := false
	var reclaimed_owner: Dictionary = {}
	for _attempt in 4:
		var error := DirAccess.make_dir_absolute(lock_path)
		if error == OK:
			if _claim(lock_path):
				return {"ok": true, "reclaimed": reclaimed, "reclaimed_owner": reclaimed_owner}
			continue
		if not DirAccess.dir_exists_absolute(lock_path):
			# Der Ordner war beim Anlegen da und ist jetzt weg (ein anderer hat ihn gerade freigegeben oder
			# uebernommen): neu versuchen. Nur ein Fehler bei sicher fehlendem Ordner ist ein echter Fehler.
			if error == ERR_ALREADY_EXISTS:
				continue
			return {"ok": false, "reason": "failed", "error": error}
		var stale := reclaim_if_stale(lock_path)
		if bool(stale.get("reclaimed", false)):
			reclaimed = true
			reclaimed_owner = stale.get("owner", {})
			continue
		if stale.get("holder", "") != "gone":
			return {"ok": false, "reason": "locked", "error": ERR_BUSY, "holder": String(stale.get("holder", "other_instance"))}
	return {"ok": false, "reason": "locked", "error": ERR_BUSY, "holder": describe(lock_path)}

## Schreibt und haelt die eigene Besitzerdatei; prueft danach, dass sie die einzige ist.
static func _claim(lock_path: String) -> bool:
	var nonce := Crypto.new().generate_random_bytes(12).hex_encode()
	var owner := lock_path.path_join(OWNER_PREFIX + nonce + ".json")
	# WRITE_READ statt WRITE: Godot schreibt WRITE ueber eine Zwischendatei, die erst beim Schliessen erscheint.
	var file := FileAccess.open(owner, FileAccess.WRITE_READ)
	if file == null:
		# Meist hat ein Uebernehmer den frischen Ordner verschoben. Den Ordner nur entfernen, wenn er leer ist
		# (remove_absolute scheitert an jedem Inhalt, also nie an der Besitzerdatei eines anderen).
		DirAccess.remove_absolute(lock_path)
		return false
	var now := Time.get_unix_time_from_system()
	file.store_string(JSON.stringify({"pid": OS.get_process_id(), "run_id": run_id(), "process_started_unix": _process_started_unix, "created_unix": now}))
	file.flush()
	var owners := _owner_files(lock_path)
	if owners.size() != 1 or owners[0] != owner.get_file() or file.get_error() != OK:
		file.close()
		DirAccess.remove_absolute(owner)
		DirAccess.remove_absolute(lock_path)
		return false
	_held_mutex.lock()
	_held[_key(lock_path)] = {"file": file, "owner": owner}
	_held_mutex.unlock()
	return true

## Gibt eine selbst gehaltene Sperre frei: Griff schliessen, Ordner atomar auf einen Uebernahmenamen
## umbenennen (ab hier ist die Sperre frei), dann abraeumen. true, sobald der Halt aufgegeben ist, auch wenn der
## Ordner liegen blieb (etwa weil ein Virenscanner oder ein pruefender Mitbewerber eine Datei darin offen hielt):
## Er behaelt dann seine Besitzerdatei ohne offenen Griff und wird beim naechsten Zugriff uebernommen, auch von
## diesem Prozess; dafuer gibt es nur eine Warnung. false nur, wenn dieser Prozess die Sperre gar nicht hielt.
static func release(lock_path: String) -> bool:
	var record := _take_held(lock_path)
	if record.is_empty():
		return false
	var file: FileAccess = record.file
	file.close()
	for _attempt in RELEASE_ATTEMPTS:
		var grave := lock_path + STALE_INFIX + Crypto.new().generate_random_bytes(8).hex_encode()
		if DirAccess.rename_absolute(lock_path, grave) == OK:
			_remove_tree(grave)
			return true
		if not DirAccess.dir_exists_absolute(lock_path):
			return true
		OS.delay_msec(5 << _attempt)
	push_warning("Speichersperre konnte nicht entfernt werden, wird beim naechsten Zugriff uebernommen: %s" % lock_path)
	return true

## Wie steht es um diese Sperre? "none", "own", "other_instance" (lebender Besitzer oder unklar gehalten),
## "recent_unknown" (junge Sperre ohne Besitzerdatei), "stale" (verwaist, noch nicht uebernommen).
static func describe(lock_path: String) -> String:
	if not DirAccess.dir_exists_absolute(lock_path):
		return "none"
	if holds(lock_path):
		return "own"
	var owners := _owner_files(lock_path)
	if owners.is_empty():
		return "recent_unknown" if _age_seconds(lock_path) < legacy_stale_seconds else "stale"
	if OS.get_name() == "Windows":
		# Ohne die Sperre zu veraendern: eine fremd offen gehaltene Besitzerdatei laesst sich nicht umbenennen.
		# Gelingt es, wird sie sofort zurueckbenannt (der Ordner behaelt seinen Besitzerdatensatz).
		for name in owners:
			var owner := lock_path.path_join(name)
			if DirAccess.rename_absolute(owner, owner + ".probe") != OK:
				return "other_instance"
			DirAccess.rename_absolute(owner + ".probe", owner)
		return "stale"
	var record := _read_owner(lock_path, owners)
	return "other_instance" if _unix_owner_alive(record) else "stale"

## Uebernimmt die Sperre, wenn ihr Besitzer nicht mehr lebt. Haelt danach nichts; der Aufrufer legt neu an.
## {"reclaimed":bool, "holder":"own"|"other_instance"|"recent_unknown"|"gone", "owner":Dictionary}
static func reclaim_if_stale(lock_path: String) -> Dictionary:
	if holds(lock_path):
		return {"reclaimed": false, "holder": "own"}
	if not DirAccess.dir_exists_absolute(lock_path):
		return {"reclaimed": false, "holder": "gone"}
	var owners := _owner_files(lock_path)
	if owners.is_empty():
		if _age_seconds(lock_path) < legacy_stale_seconds:
			return {"reclaimed": false, "holder": "recent_unknown"}
	elif OS.get_name() != "Windows" and _unix_owner_alive(_read_owner(lock_path, owners)):
		return {"reclaimed": false, "holder": "other_instance"}
	# Unter Windows wird die Besitzerdatei vor dem Umbenennen nicht geoeffnet: Ein Lesegriff wuerde sonst die
	# Freigabe des lebenden Halters kurz blockieren. Gelesen wird erst im umbenannten Ordner (nur Diagnose).
	var grave := lock_path + STALE_INFIX + Crypto.new().generate_random_bytes(8).hex_encode()
	if DirAccess.rename_absolute(lock_path, grave) != OK:
		if not DirAccess.dir_exists_absolute(lock_path):
			return {"reclaimed": false, "holder": "gone"}
		return {"reclaimed": false, "holder": "other_instance"}
	var record := _read_owner(grave, _owner_files(grave))
	_remove_tree(grave)
	if not record.is_empty():
		print_verbose("Verwaiste Speichersperre uebernommen: %s (pid %s)" % [lock_path, str(record.get("pid", "?"))])
	return {"reclaimed": true, "holder": "gone", "owner": record}

static var _startup_recovered: bool = false

## Startpruefung genau einmal je Lauf (das Hauptmenue wird bei jeder Rueckkehr neu aufgebaut).
static func recover_user_saves_once() -> Dictionary:
	if _startup_recovered:
		return {}
	_startup_recovered = true
	return recover_user_saves()

## Startpruefung: verwaiste Sperren in den Spielstandsordnern uebernehmen und beim atomaren Schreiber
## dessen Reste aufraeumen. Laeuft einmal beim Start des Hauptmenues, nicht im Hotpath.
static func recover_user_saves() -> Dictionary:
	var writer: Script = load("res://scripts/core/atomic_file_writer.gd")
	var report := {"reclaimed": 0, "held": 0, "graves_removed": 0}
	var roots: Array[String] = [OS.get_user_data_dir()]
	for parent_name in ["campaigns", "profiles"]:
		var parent := OS.get_user_data_dir().path_join(parent_name)
		if not DirAccess.dir_exists_absolute(parent):
			continue
		for child in DirAccess.get_directories_at(parent):
			if child.contains(STALE_INFIX):
				continue
			var child_path := parent.path_join(child)
			roots.append(child_path)
			if DirAccess.dir_exists_absolute(child_path.path_join("archive")):
				roots.append(child_path.path_join("archive"))
	for directory in roots:
		for name in DirAccess.get_directories_at(directory):
			var path := directory.path_join(name)
			if name.contains(STALE_INFIX):
				# Ueberbleibsel einer Uebernahme, deren Abraeumen scheiterte; enthaelt keine offene Datei mehr,
				# sonst haette das Umbenennen nicht geklappt.
				if _remove_tree(path):
					report.graves_removed += 1
				continue
			var state := ""
			if name.ends_with(".write-lock"):
				state = String(writer.call("recover_stale_lock", directory.path_join(name.trim_suffix(".write-lock"))))
			elif name == ".campaign-checkpoint.lock" or name == ".roster-write-lock":
				var taken := acquire(path)
				state = "reclaimed" if bool(taken.get("ok", false)) and bool(taken.get("reclaimed", false)) else ("free" if bool(taken.get("ok", false)) else "held")
				if bool(taken.get("ok", false)):
					release(path)
			# .sb-lock-<hash> (lange Namen) laesst sich keiner Zieldatei zuordnen; der naechste Schreibversuch
			# auf diese Datei uebernimmt und raeumt mit bekannter Zieldatei auf.
			if state == "reclaimed":
				report.reclaimed += 1
			elif state == "held":
				report.held += 1
	return report

static func _owner_files(lock_path: String) -> PackedStringArray:
	var result := PackedStringArray()
	for name in DirAccess.get_files_at(lock_path):
		if name.begins_with(OWNER_PREFIX) and name.ends_with(".json"):
			result.append(name)
	return result

static func _read_owner(lock_path: String, owners: PackedStringArray) -> Dictionary:
	for name in owners:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(lock_path.path_join(name)))
		if parsed is Dictionary:
			return parsed
	return {}

static func _unix_owner_alive(record: Dictionary) -> bool:
	var pid_value: Variant = record.get("pid", null)
	var run_value: Variant = record.get("run_id", null)
	if not (pid_value is float or pid_value is int):
		# Unlesbarer Datensatz eines eventuell gerade schreibenden Besitzers: im Zweifel lebend.
		return true
	if run_value is String and run_value == run_id():
		return false
	var pid := int(pid_value)
	return pid != OS.get_process_id() and OS.is_process_running(pid)

static func _age_seconds(path: String) -> float:
	var modified := FileAccess.get_modified_time(path)
	if modified <= 0:
		return 0.0
	return Time.get_unix_time_from_system() - float(modified)

## Loescht einen umbenannten Sperrordner samt Inhalt (Besitzer-, Lease- und Fremddateien). Nur flach:
## Sperrordner enthalten keine Unterordner.
static func _remove_tree(path: String) -> bool:
	for name in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(name))
	return DirAccess.remove_absolute(path) == OK

## Nur fuer Verifier: verhaelt sich, als waere der haltende Prozess gestorben (Griff zu, Eintrag weg).
static func abandon_for_test(lock_path: String) -> void:
	var record := _take_held(lock_path)
	if not record.is_empty():
		var file: FileAccess = record.file
		file.close()
