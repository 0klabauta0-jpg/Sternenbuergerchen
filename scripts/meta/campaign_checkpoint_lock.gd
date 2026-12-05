extends RefCounted
## Cooperative cross-process lock for the checkpoint files of each campaign.
## Speichersperre nach docs/dev/save_lock_contract.md: traegt eine Besitzerdatei, eine Sperre ohne lebenden
## Besitzer (Absturz, gescheiterte Freigabe) wird beim naechsten Sperrversuch oder der Startpruefung
## uebernommen. Eine fremde lebende Instanz und dieser Prozess selbst behalten ihre Sperre.
## release()/release_guarded() melden false nur, wenn der Halt nicht (mehr) bestand oder die Lease nicht passt;
## ein liegengebliebener Ordner nach aufgegebenem Halt ist kein Fehler, das Speicherergebnis bleibt gueltig.

const SAVE_LOCK = preload("res://scripts/core/save_lock.gd")

## In-process capability for callers which must keep the same cooperative
## lock over several synchronous owner operations. The underlying directory
## remains the existing cross-process exclusion primitive.
class GuardedLease extends RefCounted: pass
static var _guarded_leases: Dictionary = {}

static func acquire_guarded(paths: Array) -> Dictionary:
	if paths.is_empty(): return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
	var lease := acquire(paths)
	if not lease.get("ok",false): return lease
	var token := Crypto.new().generate_random_bytes(32).hex_encode()
	if token.length()!=64:
		return {"ok":false,"reason":"checkpoint_lock_marker_failed","retain_lock":not release(lease)}
	var marked: Array[String] = []
	for lock_path: String in lease.locks:
		var marker := lock_path.path_join(".lease")
		var file := FileAccess.open(marker,FileAccess.WRITE)
		if file == null:
			return _marker_failure(lease,marked)
		file.store_string(token); file.flush()
		var error := file.get_error(); file.close()
		marked.append(marker)
		if error != OK or FileAccess.get_file_as_string(marker)!=token:
			return _marker_failure(lease,marked)
	var handle := GuardedLease.new()
	_guarded_leases[handle.get_instance_id()] = {"handle":handle,"lease":lease,"token":token}
	return {"ok":true,"handle":handle}

static func _marker_failure(lease: Dictionary, marked: Array[String]) -> Dictionary:
	var cleaned := true
	for marker: String in marked:
		if DirAccess.remove_absolute(marker)!=OK: cleaned=false
	if not release(lease): cleaned=false
	return {"ok":false,"reason":"checkpoint_lock_marker_failed","retain_lock":not cleaned}

static func guarded_covers(handle: Variant, paths: Array) -> bool:
	if not handle is GuardedLease or paths.is_empty() or not _guarded_leases.has(handle.get_instance_id()): return false
	var record: Dictionary = _guarded_leases[handle.get_instance_id()]
	if record.handle != handle: return false
	var locks: Array = record.lease.locks
	for path: String in paths:
		var directory := ProjectSettings.globalize_path(path).simplify_path().get_base_dir()
		var wanted := directory.path_join(".campaign-checkpoint.lock")
		var marker := wanted.path_join(".lease")
		if not locks.has(wanted) or not DirAccess.dir_exists_absolute(wanted) or not FileAccess.file_exists(marker) or FileAccess.get_file_as_string(marker) != record.token: return false
	return true

static func release_guarded(handle: Variant) -> bool:
	if not handle is GuardedLease or not _guarded_leases.has(handle.get_instance_id()): return false
	var record: Dictionary = _guarded_leases[handle.get_instance_id()]
	if record.handle != handle: return false
	for lock_path: String in record.lease.locks:
		var marker := lock_path.path_join(".lease")
		if not FileAccess.file_exists(marker) or FileAccess.get_file_as_string(marker) != record.token: return false
	# Die Lease-Marke wandert sonst mit dem Ordner in die Uebernahmeablage; ein gescheitertes Loeschen haelt die
	# Freigabe nicht auf (save_lock_contract.md, Punkt 8/9).
	for lock_path: String in record.lease.locks:
		DirAccess.remove_absolute(lock_path.path_join(".lease"))
	if not release(record.lease): return false
	_guarded_leases.erase(handle.get_instance_id())
	return true

static func acquire(paths: Array) -> Dictionary:
	var directories: Array[String] = []
	for path: String in paths:
		var directory := ProjectSettings.globalize_path(path).simplify_path().get_base_dir()
		if not directories.has(directory): directories.append(directory)
	directories.sort()
	var held: Array[String] = []
	for directory in directories:
		if DirAccess.make_dir_recursive_absolute(directory) != OK:
			release({"locks":held})
			return {"ok":false, "reason":"checkpoint_directory_failed"}
		var lock_path := directory.path_join(".campaign-checkpoint.lock")
		var taken: Dictionary = SAVE_LOCK.acquire(lock_path)
		if not bool(taken.get("ok", false)):
			release({"locks":held})
			return {"ok":false, "reason":"checkpoint_write_locked", "holder":String(taken.get("holder", ""))}
		held.append(lock_path)
	return {"ok":true, "locks":held}

static func release(lease: Dictionary) -> bool:
	var ok := true
	var held: Array = lease.get("locks", [])
	for index in range(held.size() - 1, -1, -1):
		if not SAVE_LOCK.release(held[index]): ok = false
	return ok
