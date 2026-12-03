extends RefCounted
## Separate atomic file. A domain owner must validate the complete world on
## both write and read; the last safe home checkpoint is never touched here.
const DEFAULT_PATH := "user://campaigns/introduction/active_checkpoint_v1.json"
const HOME_PATH := "user://campaigns/introduction/checkpoint_v1.json"
const V4_HOME := "user://campaigns/blankenstein_v4/checkpoint_v2.json"
const V4_ACTIVE := "user://campaigns/blankenstein_v4/active_checkpoint_v2.json"
const V4_LOSS := "user://campaigns/blankenstein_v4/pending_total_loss_v2.json"
const MAX_BYTES := 8 * 1024 * 1024
const MAX_ITEMS := 65536
const MAX_DEPTH := 32
## V2 wraps typed owner values to preserve numeric precision through JSON.
## The legacy bound remains unchanged for every other schema.
const MAX_V2_DEPTH := 48
const V2_WIRE_ENCODING := "checkpoint_value_codec.ieee754le.v1"
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")

static func save_checkpoint(payload: Dictionary, validator: Callable, path: String = DEFAULT_PATH, prior_validator: Callable = Callable(), expected_version: String = "") -> Dictionary:
	var prepared := _prepare_checkpoint(payload, validator, path)
	if not prepared.get("ok",false): return prepared
	var lease: Dictionary = LOCK.acquire([path])
	if not lease.ok: return lease
	var result := _save_prepared_locked(prepared, validator, path, prior_validator, expected_version)
	if result.get("retain_lock", false): return result
	if not LOCK.release(lease): return _reject("checkpoint_lock_release_failed")
	return result

## Private V1 owner path. A directory existing on disk is insufficient:
## require the exact live in-process capability covering both coupled files.
static func _save_checkpoint_prelocked(payload: Dictionary, validator: Callable, path: String, prior_validator: Callable, expected_version: String, handle: Variant) -> Dictionary:
	if path != DEFAULT_PATH or not LOCK.guarded_covers(handle, [HOME_PATH, path]): return _reject("checkpoint_lock_scope_invalid")
	var prepared := _prepare_checkpoint(payload, validator, path)
	if not prepared.get("ok",false): return prepared
	if not LOCK.guarded_covers(handle, [HOME_PATH, path]): return _reject("checkpoint_lock_scope_invalid")
	return _save_prepared_locked(prepared, validator, path, prior_validator, expected_version, handle)

## Fixed solo capability: the caller holds the complete registered V4 lease.
## Both the current V4 home and its campaign/system binding are validated.
static func _save_v4_solo_prelocked(payload:Dictionary,validator:Callable,prior_validator:Callable,expected_version:String,home_version:String,handle:Variant)->Dictionary:
	var scope:=[V4_HOME,V4_ACTIVE,V4_LOSS]
	if not LOCK.guarded_covers(handle,scope):return _reject("checkpoint_lock_scope_invalid")
	if not expected_version in ["missing"] and not expected_version.begins_with("sha256:"):return _reject("active_checkpoint_changed")
	if not home_version.begins_with("sha256:") or ATOMIC.file_version(V4_HOME)!=home_version:return _reject("checkpoint_changed")
	if FileAccess.file_exists(V4_LOSS):return _reject("pending_total_loss_unapplied")
	for path:String in scope:
		if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)):return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
	if not load("res://scripts/mission/campaign_active_bootstrap_validation.gd").validate_v4(payload).get("ok",false):return _reject("invalid_active_checkpoint")
	var prepared:=_prepare_checkpoint(payload,validator,V4_ACTIVE,true)
	if not prepared.get("ok",false):return prepared
	if not LOCK.guarded_covers(handle,scope) or ATOMIC.file_version(V4_HOME)!=home_version or FileAccess.file_exists(V4_LOSS):return _reject("checkpoint_changed")
	return _save_prepared_locked(prepared,validator,V4_ACTIVE,prior_validator,expected_version,handle,home_version)

static func _load_v4_solo_prelocked(validator:Callable,handle:Variant,expected_loss_version:String = "missing")->Dictionary:
	var bootstrap: Script = load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
	return _load_v4_envelope_prelocked(validator, Callable(bootstrap,"validate_v4"), handle, expected_loss_version)

## Private Home3 wire reader. The enclosing restore must still prepare and
## validate every gameplay owner under this lease before world publication.
static func _load_v4_home3_solo_prelocked(handle: Variant) -> Dictionary:
	var bootstrap: Script = load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
	var validator := Callable(bootstrap, "validate_v4_home3")
	return _load_v4_envelope_prelocked(validator, validator, handle, "missing")

static func _load_v4_envelope_prelocked(validator: Callable, bootstrap: Callable, handle: Variant, expected_loss_version: String) -> Dictionary:
	var scope:=[V4_HOME,V4_ACTIVE,V4_LOSS]
	if not LOCK.guarded_covers(handle,scope):return _reject("checkpoint_lock_scope_invalid")
	if expected_loss_version!="missing" and not expected_loss_version.begins_with("sha256:"):return _reject("pending_changed")
	if ATOMIC.file_version(V4_LOSS)!=expected_loss_version:return _reject("pending_total_loss_unapplied")
	for path:String in scope:
		if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)):return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
	var home_version:=ATOMIC.file_version(V4_HOME)
	var active_version:=ATOMIC.file_version(V4_ACTIVE)
	if not home_version.begins_with("sha256:") or not active_version.begins_with("sha256:"):return _reject("checkpoint_missing")
	var loaded:=_load_checkpoint_internal(validator,V4_ACTIVE,true)
	if not loaded.get("ok",false):return loaded
	if validator != bootstrap and not bootstrap.call(loaded.payload).get("ok",false):return _reject("invalid_active_checkpoint")
	if not LOCK.guarded_covers(handle,scope) or ATOMIC.file_version(V4_HOME)!=home_version or ATOMIC.file_version(V4_ACTIVE)!=active_version or ATOMIC.file_version(V4_LOSS)!=expected_loss_version:return _reject("checkpoint_changed")
	loaded["written_version"]=active_version
	return loaded

static func _guarded_paths(path:String)->Array:
	return [V4_HOME,V4_ACTIVE,V4_LOSS] if path==V4_ACTIVE else [HOME_PATH,path]

static func _prepare_checkpoint(payload: Dictionary, validator: Callable, path: String, allow_v4:bool = false) -> Dictionary:
	if not _valid_path(path,allow_v4): return _reject("invalid_checkpoint_path")
	if not validator.is_valid() or not _json_payload(payload): return _reject("invalid_active_checkpoint")
	var validated: Variant = validator.call(payload.duplicate(true))
	if not validated is Dictionary or not validated.get("ok",false): return validated if validated is Dictionary else _reject("invalid_active_checkpoint")
	var content := JSON.stringify(payload, "\t", true, true)
	if content.to_utf8_buffer().size() > MAX_BYTES: return _reject("checkpoint_too_large")
	var parsed: Variant = JSON.parse_string(content)
	if not parsed is Dictionary: return _reject("invalid_active_checkpoint")
	validated = validator.call(parsed.duplicate(true))
	if not validated is Dictionary or not validated.get("ok",false): return validated if validated is Dictionary else _reject("invalid_active_checkpoint")
	return {"ok":true,"content":content,"parsed":parsed}

static func _save_prepared_locked(prepared: Dictionary, validator: Callable, path: String, prior_validator: Callable, expected_version: String, handle: Variant = null, home_version:String = "") -> Dictionary:
	var parsed: Dictionary = prepared.parsed
	var content: String = prepared.content
	# Home data can change between capture and acquiring the campaign lock.
	var validated: Variant = validator.call(parsed.duplicate(true))
	var result: Dictionary
	if handle != null and not LOCK.guarded_covers(handle, _guarded_paths(path)):
		result = _reject("checkpoint_lock_scope_invalid")
	elif not expected_version.is_empty() and (expected_version == "unreadable" or ATOMIC.file_version(path) != expected_version):
		result = _reject("active_checkpoint_changed")
	elif not validated is Dictionary or not validated.get("ok", false):
		result = validated if validated is Dictionary else _reject("invalid_active_checkpoint")
	else:
		result = _write_checkpoint_locked(content, path, prior_validator if prior_validator.is_valid() else validator, expected_version, handle, home_version)
	if result.get("ok", false): result["written_version"] = ATOMIC.bytes_version(content.to_utf8_buffer())
	return result

static func _write_checkpoint_locked(content: String, path: String, validator: Callable, expected_version: String, handle: Variant = null, home_version:String = "", archive_stale: bool = true) -> Dictionary:
	var prior_archive: Dictionary = {}
	if FileAccess.file_exists(path):
		var prior := _load_checkpoint_internal(validator, path, path==V4_ACTIVE)
		if handle != null and not LOCK.guarded_covers(handle, _guarded_paths(path)): return _reject("checkpoint_lock_scope_invalid")
		if not prior.get("ok", false):
			if not archive_stale or prior.get("reason", "") != "active_home_mismatch": return _reject("previous_checkpoint_invalid")
			var prior_sha := FileAccess.get_sha256(path)
			if prior_sha.is_empty(): return _reject("previous_checkpoint_invalid")
			prior_archive = _copy_stale_checkpoint_locked(prior_sha, path)
			if not prior_archive.get("ok", false): return prior_archive
	if handle != null and not LOCK.guarded_covers(handle, _guarded_paths(path)): return _reject("checkpoint_lock_scope_invalid")
	if path==V4_ACTIVE:
		for scoped_path:String in [V4_HOME,V4_ACTIVE,V4_LOSS]:
			if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(scoped_path)):return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
		if not home_version.begins_with("sha256:") or ATOMIC.file_version(V4_HOME)!=home_version or FileAccess.file_exists(V4_LOSS):return _reject("checkpoint_changed")
	var error := ATOMIC.write_text(path, content, expected_version)
	if error != OK:
		return {"ok":false,"reason":"checkpoint_replace_failed","retain_lock":DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path))}
	return {"ok":true,"prior_archive":prior_archive} if not prior_archive.is_empty() else {"ok":true}

## The old name remains intact until the new checkpoint was exchanged. A
## failed write can therefore never turn a stale-but-recoverable file into a
## missing active file. Existing archives are accepted only with equal hash.
static func _copy_stale_checkpoint_locked(expected_sha256: String, path: String) -> Dictionary:
	var archived := path.trim_suffix(".json") + ".retired-" + expected_sha256 + ".json"
	if FileAccess.file_exists(archived):
		return {"ok":true,"archived_path":archived} if FileAccess.get_sha256(archived) == expected_sha256 else _reject("active_archive_conflict")
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty() or FileAccess.get_sha256(path) != expected_sha256: return _reject("active_checkpoint_changed")
	var error := ATOMIC.write_bytes(archived, bytes, Callable(), Callable(), "missing")
	if error != OK:
		return {"ok":false,"reason":"active_archive_failed","retain_lock":DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(archived))}
	if FileAccess.get_sha256(archived) != expected_sha256: return _reject("active_archive_failed")
	return {"ok":true,"archived_path":archived}

static func load_checkpoint(validator: Callable, path: String = DEFAULT_PATH) -> Dictionary:
	return _load_checkpoint_internal(validator,path,false)

static func _load_checkpoint_internal(validator: Callable, path: String, allow_v4:bool) -> Dictionary:
	if not _valid_path(path,allow_v4): return _reject("invalid_checkpoint_path")
	if not validator.is_valid(): return _reject("invalid_active_checkpoint")
	if not FileAccess.file_exists(path): return _reject("checkpoint_missing")
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES: return _reject("checkpoint_unreadable")
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK: return _reject("invalid_checkpoint_json")
	var parsed: Variant = parser.data
	if not parsed is Dictionary or not _json_payload(parsed): return _reject("invalid_checkpoint_json")
	var validated: Variant = validator.call(parsed.duplicate(true))
	if not validated is Dictionary or not validated.get("ok",false): return validated if validated is Dictionary else _reject("invalid_active_checkpoint")
	return {"ok":true,"payload":parsed}

# Preserve the exact prior artifact, including malformed JSON. The expected
# digest prevents a newly written active save from being retired by stale work.
static func archive_checkpoint(expected_sha256: String, path: String = DEFAULT_PATH) -> Dictionary:
	if not _valid_path(path): return _reject("invalid_checkpoint_path")
	var lease: Dictionary = LOCK.acquire([path])
	if not lease.ok: return lease
	var result := _archive_checkpoint_locked(expected_sha256, path)
	if result.get("retain_lock", false): return result
	if not LOCK.release(lease): return _reject("checkpoint_lock_release_failed")
	return result

static func _archive_checkpoint_locked(expected_sha256: String, path: String) -> Dictionary:
	if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)): return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
	if not FileAccess.file_exists(path): return {"ok":true,"unchanged":true}
	if expected_sha256.length() != 64 or FileAccess.get_sha256(path) != expected_sha256: return _reject("active_checkpoint_changed")
	var archived := path.trim_suffix(".json") + ".retired-" + expected_sha256 + ".json"
	if FileAccess.file_exists(archived):
		if FileAccess.get_sha256(archived) != expected_sha256: return _reject("active_archive_conflict")
		if DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) != OK: return _reject("active_archive_failed")
		return {"ok":true,"archived_path":archived}
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(archived)) != OK: return _reject("active_archive_failed")
	return {"ok":true,"archived_path":archived}

static func _valid_path(path: String, allow_v4:bool = false) -> bool:
	if load("res://scripts/meta/campaign_checkpoint_store.gd")._is_v4_solo_path(path): return allow_v4 and path==V4_ACTIVE
	if not path.begins_with("user://campaigns/") or path.contains("\\") or not path.to_lower().ends_with(".json"): return false
	var relative := path.substr("user://campaigns/".length())
	if relative.contains(":"): return false
	for segment in relative.split("/", true):
		if segment in ["", ".", ".."]: return false
	return path.to_lower() != HOME_PATH.to_lower()

static func _json_payload(value: Dictionary) -> bool:
	# Recognize the complete fixed outer envelope before choosing the V2 bound;
	# the supplied owner validator still has to validate all component contents.
	var is_v2: bool = value.size() == 3 and value.has_all(["schema", "wire_encoding", "components"]) and value.get("schema") == "campaign_active_checkpoint.v2" and value.get("wire_encoding") == V2_WIRE_ENCODING and value.get("components") is Dictionary
	var limit := MAX_V2_DEPTH if is_v2 else MAX_DEPTH
	return _json_value(value, 0, limit)

static func _json_value(value: Variant, depth: int = 0, max_depth: int = MAX_DEPTH) -> bool:
	if depth > max_depth: return false
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_STRING: return true
		TYPE_INT: return abs(float(value)) <= 9007199254740991.0
		TYPE_FLOAT: return is_finite(value)
		TYPE_ARRAY:
			if value.size() > MAX_ITEMS: return false
			for child in value:
				if not _json_value(child,depth+1,max_depth): return false
			return true
		TYPE_DICTIONARY:
			if value.size() > MAX_ITEMS: return false
			for key in value:
				if typeof(key) != TYPE_STRING or not _json_value(value[key],depth+1,max_depth): return false
			return true
	return false

static func _reject(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}
