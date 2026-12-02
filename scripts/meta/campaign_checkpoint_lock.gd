extends RefCounted
## Cooperative cross-process lock for the checkpoint files of each campaign.
## The directory is deliberately never removed on an uncertain release.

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
		if DirAccess.make_dir_absolute(lock_path) != OK:
			release({"locks":held})
			return {"ok":false, "reason":"checkpoint_write_locked"}
		held.append(lock_path)
	return {"ok":true, "locks":held}

static func release(lease: Dictionary) -> bool:
	var ok := true
	var held: Array = lease.get("locks", [])
	for index in range(held.size() - 1, -1, -1):
		if DirAccess.remove_absolute(held[index]) != OK: ok = false
	return ok
