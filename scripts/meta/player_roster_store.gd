class_name PlayerRosterStore
extends RefCounted

const START_ROSTER_GENERATOR_SCRIPT: GDScript = preload("res://scripts/meta/start_roster_generator.gd")
const ROSTER_RELATIONSHIP_MODEL_SCRIPT: GDScript = preload("res://scripts/meta/roster_relationship_model.gd")
const PERSONNEL_EVENT_MODEL_SCRIPT: GDScript = preload("res://scripts/meta/personnel_event_model.gd")
const MULTIPLAYER_ROSTER_CONTRACT_SCRIPT: GDScript = preload("res://scripts/multiplayer/multiplayer_roster_contract.gd")
const TEAM_NAME_GENERATOR_SCRIPT: GDScript = preload("res://scripts/meta/team_name_generator.gd")
const ATOMIC_FILE_WRITER = preload("res://scripts/core/atomic_file_writer.gd")
const SAVE_LOCK = preload("res://scripts/core/save_lock.gd")

const SCHEMA_VERSION: int = 1
const STORE_ID: String = "player_roster_store_v1"
const DEFAULT_PROFILE_ID: String = "local_player"
const DEFAULT_SAVE_ROOT: String = "user://profiles"


static func get_save_path(profile_id: String = DEFAULT_PROFILE_ID) -> String:
	var safe_profile_id: String = _sanitize_profile_id(profile_id)
	return "%s/%s/roster_v1.json" % [DEFAULT_SAVE_ROOT, safe_profile_id]


static func ensure_roster(seed: String = START_ROSTER_GENERATOR_SCRIPT.DEFAULT_SEED, roster_size: int = START_ROSTER_GENERATOR_SCRIPT.DEFAULT_ROSTER_SIZE, profile_id: String = DEFAULT_PROFILE_ID, save_path: String = "") -> Dictionary:
	var lock: Dictionary = _acquire_roster_lock(_resolve_save_path(profile_id, save_path))
	if not lock.ok:
		return lock
	return _release_roster_lock(lock, _ensure_roster_unlocked(seed, roster_size, profile_id, save_path))


static func _ensure_roster_unlocked(seed: String, roster_size: int, profile_id: String, save_path: String) -> Dictionary:
	var load_result: Dictionary = load_roster(profile_id, save_path)
	if bool(load_result.get("ok", false)):
		return {
			"ok": true,
			"created": false,
			"loaded": true,
			"reason": "loaded_existing_save",
			"path": String(load_result.get("path", "")),
			"profile_id": String(load_result.get("profile_id", profile_id)),
			"roster": Dictionary(load_result.get("roster", {})).duplicate(true),
			"version": String(load_result.get("version", "unreadable")),
			"summary": START_ROSTER_GENERATOR_SCRIPT.call("build_summary_snapshot", Dictionary(load_result.get("roster", {}))),
			"diagnostics": PackedStringArray(load_result.get("diagnostics", PackedStringArray())),
		}
	if bool(load_result.get("exists", false)):
		return {"ok": false, "created": false, "loaded": false, "reason": "existing_profile_invalid", "path": String(load_result.get("path", "")), "profile_id": _sanitize_profile_id(profile_id), "roster": {}, "diagnostics": PackedStringArray(load_result.get("diagnostics", PackedStringArray()))}
	var generated: Dictionary = Dictionary(START_ROSTER_GENERATOR_SCRIPT.call("generate_start_roster", seed, roster_size, profile_id))
	var save_result: Dictionary = _save_roster_unlocked(generated, profile_id, save_path)
	return {
		"ok": bool(save_result.get("ok", false)),
		"created": true,
		"loaded": false,
		"reason": "generated_missing_save",
		"path": String(save_result.get("path", _resolve_save_path(profile_id, save_path))),
		"profile_id": _sanitize_profile_id(profile_id),
		"roster": generated.duplicate(true),
		"summary": START_ROSTER_GENERATOR_SCRIPT.call("build_summary_snapshot", generated),
		"diagnostics": _merge_diagnostics(load_result, save_result),
		"version": String(save_result.get("version", "unreadable")),
		"save_error": int(save_result.get("error", OK)),
		"lock_path": String(save_result.get("lock_path", "")),
	}


static func save_roster(roster: Dictionary, profile_id: String = DEFAULT_PROFILE_ID, save_path: String = "", expected_version: String = "") -> Dictionary:
	var lock: Dictionary = _acquire_roster_lock(_resolve_save_path(profile_id, save_path))
	if not lock.ok:
		return lock
	return _release_roster_lock(lock, _save_roster_unlocked(roster, profile_id, save_path, expected_version))


static func _save_roster_unlocked(roster: Dictionary, profile_id: String, save_path: String, expected_version: String = "") -> Dictionary:
	var path: String = _resolve_save_path(profile_id, save_path)
	if not expected_version.is_empty() and (expected_version == "unreadable" or ATOMIC_FILE_WRITER.file_version(path) != expected_version):
		return {"ok": false, "path": path, "reason": "version_conflict", "error": ERR_FILE_ALREADY_IN_USE}
	var payload: Dictionary = build_save_payload(roster, profile_id)
	var validation: Dictionary = validate_payload(payload)
	if not bool(validation.get("valid", false)):
		return {
			"ok": false,
			"path": path,
			"profile_id": _sanitize_profile_id(profile_id),
			"error": ERR_INVALID_DATA,
			"diagnostics": PackedStringArray(validation.get("errors", PackedStringArray())),
		}
	var dir_error: Error = _ensure_parent_dir(path)
	if dir_error != OK:
		return {
			"ok": false,
			"path": path,
			"profile_id": _sanitize_profile_id(profile_id),
			"error": dir_error,
			"diagnostics": PackedStringArray(["save_dir_failed:%s:%d" % [path, dir_error]]),
		}
	var content := JSON.stringify(payload, "\t")
	var parser := JSON.new()
	var parse_error := parser.parse(content)
	var roundtrip: Dictionary = validate_payload(parser.data) if parse_error == OK and parser.data is Dictionary else {"valid": false, "errors": PackedStringArray(["serialized_payload_invalid"])}
	if not bool(roundtrip.get("valid", false)):
		return {"ok": false, "path": path, "profile_id": _sanitize_profile_id(profile_id), "error": ERR_INVALID_DATA, "diagnostics": PackedStringArray(roundtrip.get("errors", PackedStringArray()))}
	var write_error: Error = ATOMIC_FILE_WRITER.write_text(path, content)
	if write_error != OK:
		return {
			"ok": false,
			"path": path,
			"profile_id": _sanitize_profile_id(profile_id),
			"error": write_error,
			"diagnostics": PackedStringArray(["save_write_or_replace_failed:%s:%d" % [path, write_error]]),
		}
	return {
		"ok": true,
		"path": path,
		"profile_id": _sanitize_profile_id(profile_id),
		"payload": payload,
		"version": ATOMIC_FILE_WRITER.bytes_version(content.to_utf8_buffer()),
		"error": OK,
		"diagnostics": PackedStringArray(),
	}


static func load_roster(profile_id: String = DEFAULT_PROFILE_ID, save_path: String = "") -> Dictionary:
	var path: String = _resolve_save_path(profile_id, save_path)
	var existence_probe := FileAccess.open(path, FileAccess.READ)
	var probe_error := FileAccess.get_open_error()
	if existence_probe != null:
		existence_probe.close()
	elif probe_error != ERR_FILE_NOT_FOUND:
		return {"ok": false, "exists": true, "path": path, "reason": "existing_profile_unreadable", "diagnostics": PackedStringArray(["load_open_failed:%s:%d" % [path, probe_error]])}
	if existence_probe == null:
		return {
			"ok": false,
			"exists": false,
			"path": path,
			"profile_id": _sanitize_profile_id(profile_id),
			"roster": {},
			"diagnostics": PackedStringArray(["save_missing:%s" % path]),
		}
	var version_before: String = ATOMIC_FILE_WRITER.file_version(path)
	var payload: Dictionary = _load_json(path)
	var version_after: String = ATOMIC_FILE_WRITER.file_version(path)
	if version_before != version_after or version_before == "unreadable":
		return {"ok": false, "exists": true, "path": path, "reason": "version_conflict", "diagnostics": PackedStringArray(["profile_changed_while_loading"])}
	var validation: Dictionary = validate_payload(payload)
	if not bool(validation.get("valid", false)):
		var diagnostics: PackedStringArray = PackedStringArray(validation.get("errors", PackedStringArray()))
		for load_diagnostic in PackedStringArray(payload.get("_load_diagnostics", PackedStringArray())):
			diagnostics.append(String(load_diagnostic))
		return {
			"ok": false,
			"exists": true,
			"path": path,
			"profile_id": _sanitize_profile_id(profile_id),
			"payload": payload,
			"roster": {},
			"diagnostics": diagnostics,
		}
	var roster: Dictionary = Dictionary(payload.get("roster", {})).duplicate(true)
	roster = TEAM_NAME_GENERATOR_SCRIPT.call("apply_team_name", roster, String(roster.get("team_name", "")), String(roster.get("seed", "")), int(Dictionary(roster.get("team_identity", {})).get("name_generation_index", 0)))
	return {
		"ok": true,
		"exists": true,
		"path": path,
		"profile_id": String(payload.get("profile_id", _sanitize_profile_id(profile_id))),
		"payload": payload,
		"version": version_before,
		"roster": roster,
		"summary": START_ROSTER_GENERATOR_SCRIPT.call("build_summary_snapshot", roster),
		"diagnostics": PackedStringArray(validation.get("warnings", PackedStringArray())),
	}


static func reset_roster(seed: String, roster_size: int, profile_id: String = DEFAULT_PROFILE_ID, save_path: String = "", archive_existing: bool = true) -> Dictionary:
	var lock: Dictionary = _acquire_roster_lock(_resolve_save_path(profile_id, save_path))
	if not lock.ok:
		return lock
	return _release_roster_lock(lock, _reset_roster_unlocked(seed, roster_size, profile_id, save_path, archive_existing))


static func _reset_roster_unlocked(seed: String, roster_size: int, profile_id: String, save_path: String, archive_existing: bool) -> Dictionary:
	var archive_result: Dictionary = {}
	if archive_existing and FileAccess.file_exists(_resolve_save_path(profile_id, save_path)):
		archive_result = _archive_existing_roster_unlocked(profile_id, save_path)
		if not bool(archive_result.get("ok", false)):
			var retained: Dictionary = load_roster(profile_id, save_path)
			var retained_roster: Dictionary = Dictionary(retained.get("roster", {})).duplicate(true)
			return {
				"ok": false,
				"created": false,
				"loaded": bool(retained.get("ok", false)),
				"reason": "active_archive_failed",
				"path": _resolve_save_path(profile_id, save_path),
				"profile_id": _sanitize_profile_id(profile_id),
				"roster": retained_roster,
				"summary": START_ROSTER_GENERATOR_SCRIPT.call("build_summary_snapshot", retained_roster),
				"archive_path": String(archive_result.get("archive_path", "")),
				"archive_ok": false,
				"diagnostics": _merge_diagnostics(archive_result, retained),
			}
	var generated: Dictionary = Dictionary(START_ROSTER_GENERATOR_SCRIPT.call("generate_start_roster", seed, roster_size, profile_id))
	var save_result: Dictionary = _save_roster_unlocked(generated, profile_id, save_path)
	return {
		"ok": bool(save_result.get("ok", false)),
		"created": true,
		"loaded": false,
		"reason": "confirmed_reset",
		"version": String(save_result.get("version", "unreadable")),
		"path": String(save_result.get("path", _resolve_save_path(profile_id, save_path))),
		"profile_id": _sanitize_profile_id(profile_id),
		"roster": generated.duplicate(true),
		"summary": START_ROSTER_GENERATOR_SCRIPT.call("build_summary_snapshot", generated),
		"archive_path": String(archive_result.get("archive_path", "")),
		"archive_ok": bool(archive_result.get("ok", false)),
		"error": int(save_result.get("error", OK)),
		"diagnostics": _merge_diagnostics(archive_result, save_result),
	}


static func list_roster_entries(profile_id: String = DEFAULT_PROFILE_ID, save_path: String = "") -> Dictionary:
	var current_path: String = _resolve_save_path(profile_id, save_path)
	var entries: Array = []
	if FileAccess.file_exists(current_path):
		entries.append(_build_roster_entry(current_path, profile_id, true, false))
	var archive_dir: String = "%s/archive" % current_path.get_base_dir()
	var dir := DirAccess.open(archive_dir)
	if dir != null:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while not file_name.is_empty():
			if not dir.current_is_dir() and file_name.ends_with(".json"):
				var entry_path: String = "%s/%s" % [archive_dir, file_name]
				entries.append(_build_roster_entry(entry_path, profile_id, false, true))
			file_name = dir.get_next()
		dir.list_dir_end()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _sort_roster_entries(a, b))
	return {
		"ok": true,
		"profile_id": _sanitize_profile_id(profile_id),
		"active_path": current_path,
		"archive_dir": archive_dir,
		"entries": entries,
		"entry_count": entries.size(),
	}


static func delete_roster_entry(entry_path: String, profile_id: String = DEFAULT_PROFILE_ID, save_path: String = "") -> Dictionary:
	var lock: Dictionary = _acquire_roster_lock(_resolve_save_path(profile_id, save_path))
	if not lock.ok:
		return lock
	return _release_roster_lock(lock, _delete_roster_entry_unlocked(entry_path, profile_id, save_path))


static func _delete_roster_entry_unlocked(entry_path: String, profile_id: String, save_path: String) -> Dictionary:
	var path: String = entry_path.strip_edges()
	var current_path: String = _resolve_save_path(profile_id, save_path)
	if path.is_empty():
		return {"ok": false, "reason": "missing_entry_path", "path": path}
	if path == current_path:
		return {"ok": false, "reason": "active_roster_protected", "path": path}
	var archive_dir: String = "%s/archive" % current_path.get_base_dir()
	if not _is_archive_entry_path(path, archive_dir):
		return {"ok": false, "reason": "outside_roster_archive", "path": path, "archive_dir": archive_dir}
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "entry_missing", "path": path}
	var error: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return {
		"ok": error == OK,
		"reason": "deleted" if error == OK else "delete_failed",
		"error": error,
		"path": path,
	}


static func activate_roster_entry(entry_path: String, profile_id: String = DEFAULT_PROFILE_ID, save_path: String = "") -> Dictionary:
	var lock: Dictionary = _acquire_roster_lock(_resolve_save_path(profile_id, save_path))
	if not lock.ok:
		return lock
	return _release_roster_lock(lock, _activate_roster_entry_unlocked(entry_path, profile_id, save_path))


static func _activate_roster_entry_unlocked(entry_path: String, profile_id: String, save_path: String) -> Dictionary:
	var path: String = entry_path.strip_edges()
	var current_path: String = _resolve_save_path(profile_id, save_path)
	if path.is_empty():
		return {"ok": false, "reason": "missing_entry_path", "path": path}
	if path == current_path:
		var active_load: Dictionary = load_roster(profile_id, save_path)
		return {
			"ok": bool(active_load.get("ok", false)),
			"reason": "already_active",
			"version": String(active_load.get("version", "unreadable")),
			"path": current_path,
			"profile_id": _sanitize_profile_id(profile_id),
			"roster": Dictionary(active_load.get("roster", {})).duplicate(true),
			"diagnostics": PackedStringArray(active_load.get("diagnostics", PackedStringArray())),
		}
	var archive_dir: String = "%s/archive" % current_path.get_base_dir()
	if not _is_archive_entry_path(path, archive_dir):
		return {"ok": false, "reason": "outside_roster_archive", "path": path, "archive_dir": archive_dir}
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "entry_missing", "path": path}
	var source_hash := FileAccess.get_sha256(path)
	var load_result: Dictionary = load_roster(profile_id, path)
	if not bool(load_result.get("ok", false)):
		return {
			"ok": false,
			"reason": "entry_invalid",
			"path": path,
			"diagnostics": PackedStringArray(load_result.get("diagnostics", PackedStringArray())),
		}
	var archive_result: Dictionary = {}
	if FileAccess.file_exists(current_path):
		archive_result = _archive_existing_roster_unlocked(profile_id, save_path)
		if not bool(archive_result.get("ok", false)):
			return {
				"ok": false,
				"reason": "active_archive_failed",
				"path": path,
				"archive": archive_result,
				"diagnostics": PackedStringArray(archive_result.get("diagnostics", PackedStringArray())),
			}
	var roster: Dictionary = Dictionary(load_result.get("roster", {})).duplicate(true)
	var save_result: Dictionary = _save_roster_unlocked(roster, profile_id, save_path)
	if bool(save_result.get("ok", false)):
		var expected_text := JSON.stringify(Dictionary(save_result.get("payload", {})), "\t")
		var verified: Dictionary = load_roster(profile_id, save_path)
		if not bool(verified.get("ok", false)) or FileAccess.get_sha256(current_path) != expected_text.sha256_text():
			save_result["ok"] = false
			save_result["diagnostics"] = PackedStringArray(["activated_roster_verification_failed:%s" % current_path])
	var diagnostics: PackedStringArray = _merge_diagnostics(load_result, save_result)
	for diagnostic in PackedStringArray(archive_result.get("diagnostics", PackedStringArray())):
		diagnostics.append(String(diagnostic))
	var removed_source := false
	if bool(save_result.get("ok", false)) and FileAccess.file_exists(path):
		if FileAccess.get_sha256(path) == source_hash:
			var remove_error := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			removed_source = remove_error == OK
			if remove_error != OK:
				diagnostics.append("activated_archive_remove_failed:%s:%d" % [path, remove_error])
		else:
			diagnostics.append("activated_archive_changed:%s" % path)
	return {
		"ok": bool(save_result.get("ok", false)),
		"reason": "activated" if bool(save_result.get("ok", false)) else "save_failed",
		"path": current_path,
		"activated_from_path": path,
		"profile_id": _sanitize_profile_id(profile_id),
		"roster": roster,
		"save": save_result,
		"archive": archive_result,
		"removed_activated_archive": removed_source,
		"diagnostics": diagnostics,
	}


static func archive_existing_roster(profile_id: String = DEFAULT_PROFILE_ID, save_path: String = "") -> Dictionary:
	var lock: Dictionary = _acquire_roster_lock(_resolve_save_path(profile_id, save_path))
	if not lock.ok:
		return lock
	return _release_roster_lock(lock, _archive_existing_roster_unlocked(profile_id, save_path))


static func _archive_existing_roster_unlocked(profile_id: String, save_path: String) -> Dictionary:
	var path: String = _resolve_save_path(profile_id, save_path)
	if not FileAccess.file_exists(path):
		return {
			"ok": false,
			"archive_path": "",
			"diagnostics": PackedStringArray(["archive_source_missing:%s" % path]),
		}
	var archive_dir: String = "%s/archive" % path.get_base_dir()
	var dir_error: Error = _ensure_dir(archive_dir)
	if dir_error != OK:
		return {
			"ok": false,
			"archive_path": "",
			"diagnostics": PackedStringArray(["archive_dir_failed:%s:%d" % [archive_dir, dir_error]]),
		}
	var archive_path: String = _build_unique_archive_path(archive_dir)
	var source_file := FileAccess.open(path, FileAccess.READ)
	if source_file == null:
		return {
			"ok": false,
			"archive_path": archive_path,
			"diagnostics": PackedStringArray(["archive_source_open_failed:%s" % path]),
		}
	var source_length: int = source_file.get_length()
	var source_bytes: PackedByteArray = source_file.get_buffer(source_length)
	var source_error: Error = source_file.get_error()
	source_file.close()
	if source_bytes.size() != source_length or source_error not in [OK, ERR_FILE_EOF]:
		return {
			"ok": false,
			"archive_path": archive_path,
			"diagnostics": PackedStringArray(["archive_source_read_failed:%s:%d" % [path, source_error]]),
		}
	var archive_error: Error = ATOMIC_FILE_WRITER.write_bytes(archive_path, source_bytes)
	if archive_error != OK:
		return {
			"ok": false,
			"archive_path": archive_path,
			"diagnostics": PackedStringArray(["archive_write_failed:%s:%d" % [archive_path, archive_error]]),
		}
	return {
		"ok": true,
		"archive_path": archive_path,
		"diagnostics": PackedStringArray(),
	}


static func build_save_payload(roster: Dictionary, profile_id: String = DEFAULT_PROFILE_ID) -> Dictionary:
	var normalized_roster: Dictionary = roster.duplicate(true)
	normalized_roster = TEAM_NAME_GENERATOR_SCRIPT.call("apply_team_name", normalized_roster, String(normalized_roster.get("team_name", "")), String(normalized_roster.get("seed", "")), int(Dictionary(normalized_roster.get("team_identity", {})).get("name_generation_index", 0)))
	var validation: Dictionary = Dictionary(START_ROSTER_GENERATOR_SCRIPT.call("validate_roster", normalized_roster))
	normalized_roster["valid"] = bool(validation.get("valid", false))
	normalized_roster["validation"] = validation
	var units: Array = Array(normalized_roster.get("units", []))
	return {
		"schema_version": SCHEMA_VERSION,
		"store_id": STORE_ID,
		"profile_id": _sanitize_profile_id(profile_id),
		"saved_at_unix_time": int(Time.get_unix_time_from_system()),
		"generator_id": String(normalized_roster.get("generator_id", "")),
		"generator_seed": String(normalized_roster.get("seed", "")),
		"progression_schema_version": int(normalized_roster.get("progression_schema_version", 1)),
		"roster_size": units.size(),
		"roster": normalized_roster,
		"multiplayer_boundary": {
			"scope": "local_player_profile",
			"host_policy": "host_uses_own_profile_or_explicit_scenario_roster",
			"join_policy": "joining_player_keeps_private_profile_roster",
			"public_preview_policy": "identity_role_portrait_fireteam_badges_only",
			"snapshot_policy": "owner_source_and_calculated_mission_state_only",
		},
	}


static func rename_team(roster: Dictionary, next_team_name: String, profile_id: String = DEFAULT_PROFILE_ID, save_path: String = "", expected_version: String = "") -> Dictionary:
	var renamed_roster: Dictionary = TEAM_NAME_GENERATOR_SCRIPT.call("apply_team_name", roster, next_team_name, String(roster.get("seed", "")), int(Dictionary(roster.get("team_identity", {})).get("name_generation_index", 0)))
	var save_result: Dictionary = save_roster(renamed_roster, profile_id, save_path, expected_version)
	return {
		"ok": bool(save_result.get("ok", false)),
		"roster": renamed_roster,
		"summary": START_ROSTER_GENERATOR_SCRIPT.call("build_summary_snapshot", renamed_roster),
		"save": save_result,
	}


static func validate_payload(payload: Dictionary) -> Dictionary:
	var errors: PackedStringArray = PackedStringArray()
	var warnings: PackedStringArray = PackedStringArray()
	if payload.is_empty():
		errors.append("payload_missing_or_invalid")
		return {"valid": false, "errors": errors, "warnings": warnings}
	if int(payload.get("schema_version", 0)) != SCHEMA_VERSION:
		errors.append("schema_version_invalid")
	if String(payload.get("store_id", "")) != STORE_ID:
		errors.append("store_id_invalid")
	if String(payload.get("profile_id", "")).strip_edges().is_empty():
		errors.append("profile_id_missing")
	if String(payload.get("generator_seed", "")).strip_edges().is_empty():
		errors.append("generator_seed_missing")
	var roster: Dictionary = Dictionary(payload.get("roster", {}))
	var roster_validation: Dictionary = Dictionary(START_ROSTER_GENERATOR_SCRIPT.call("validate_roster", roster))
	if not bool(roster_validation.get("valid", false)):
		for error in PackedStringArray(roster_validation.get("errors", PackedStringArray())):
			errors.append("roster_%s" % error)
	for unit_variant in Array(roster.get("units", [])):
		if typeof(unit_variant) != TYPE_DICTIONARY:
			continue
		var unit: Dictionary = Dictionary(unit_variant)
		var unit_id: String = String(unit.get("unit_id", "")).strip_edges()
		if String(unit.get("portrait_id", "")).strip_edges().is_empty():
			errors.append("unit_portrait_id_missing:%s" % unit_id)
		if PackedStringArray(unit.get("trait_ids", PackedStringArray())).is_empty():
			warnings.append("unit_traits_empty:%s" % unit_id)
	var relationship_validation: Dictionary = Dictionary(ROSTER_RELATIONSHIP_MODEL_SCRIPT.call("validate_roster_relationships", Array(roster.get("units", [])), Array(roster.get("relationship_pairs", []))))
	if not bool(relationship_validation.get("valid", false)):
		for relationship_error in PackedStringArray(relationship_validation.get("errors", PackedStringArray())):
			errors.append("roster_%s" % relationship_error)
	for relationship_warning in PackedStringArray(relationship_validation.get("warnings", PackedStringArray())):
		warnings.append("roster_%s" % relationship_warning)
	var personnel_validation: Dictionary = Dictionary(PERSONNEL_EVENT_MODEL_SCRIPT.call("validate_events", Array(roster.get("personnel_events", []))))
	if not bool(personnel_validation.get("valid", false)):
		for personnel_error in PackedStringArray(personnel_validation.get("errors", PackedStringArray())):
			errors.append("personnel_%s" % personnel_error)
	return {
		"valid": errors.is_empty(),
		"errors": errors,
		"warnings": warnings,
	}


static func roster_to_unit_array(roster: Dictionary) -> Array:
	var result: Array = []
	for unit_variant in Array(roster.get("units", [])):
		if typeof(unit_variant) != TYPE_DICTIONARY:
			continue
		result.append(Dictionary(unit_variant).duplicate(true))
	return result


static func build_public_roster_preview(roster: Dictionary, owner_peer_id: int = 1, roster_source: String = "player", roster_mode: String = "player_rosters") -> Dictionary:
	var preview: Dictionary = Dictionary(MULTIPLAYER_ROSTER_CONTRACT_SCRIPT.call("build_public_roster_preview", roster, owner_peer_id, roster_source, roster_mode))
	var validation: Dictionary = Dictionary(MULTIPLAYER_ROSTER_CONTRACT_SCRIPT.call("validate_public_roster_payload", preview))
	preview["valid"] = bool(validation.get("valid", false))
	preview["public_validation"] = validation
	return preview


static func delete_roster_for_tests(profile_id: String = DEFAULT_PROFILE_ID, save_path: String = "") -> void:
	var path: String = _resolve_save_path(profile_id, save_path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _build_roster_entry(path: String, profile_id: String, active: bool, archived: bool) -> Dictionary:
	var load_result: Dictionary = load_roster(profile_id, path)
	var roster: Dictionary = Dictionary(load_result.get("roster", {})).duplicate(true)
	var payload: Dictionary = Dictionary(load_result.get("payload", {}))
	var identity: Dictionary = Dictionary(TEAM_NAME_GENERATOR_SCRIPT.call("build_team_identity_snapshot", roster))
	var team_name: String = String(identity.get("team_name", "")).strip_edges()
	if not bool(load_result.get("ok", false)):
		team_name = "Ungueltiger Team-Save"
	return {
		"entry_id": path,
		"path": path,
		"profile_id": String(load_result.get("profile_id", _sanitize_profile_id(profile_id))),
		"team_name": team_name,
		"seed": String(roster.get("seed", payload.get("generator_seed", ""))),
		"roster_size": Array(roster.get("units", [])).size(),
		"saved_at_unix_time": int(payload.get("saved_at_unix_time", 0)),
		"active": active,
		"archived": archived,
		"valid": bool(load_result.get("ok", false)),
		"can_delete": not active,
		"source": "current" if active else "archive",
		"diagnostics": PackedStringArray(load_result.get("diagnostics", PackedStringArray())),
	}


static func _sort_roster_entries(a: Dictionary, b: Dictionary) -> bool:
	if bool(a.get("active", false)) != bool(b.get("active", false)):
		return bool(a.get("active", false))
	var a_saved: int = int(a.get("saved_at_unix_time", 0))
	var b_saved: int = int(b.get("saved_at_unix_time", 0))
	if a_saved != b_saved:
		return a_saved > b_saved
	return String(a.get("path", "")) < String(b.get("path", ""))


static func _is_archive_entry_path(path: String, archive_dir: String) -> bool:
	if path.is_empty() or archive_dir.is_empty():
		return false
	if not path.ends_with(".json"):
		return false
	var normalized_archive_dir: String = archive_dir
	while normalized_archive_dir.ends_with("/"):
		normalized_archive_dir = normalized_archive_dir.substr(0, normalized_archive_dir.length() - 1)
	var prefix: String = "%s/" % normalized_archive_dir
	return path.begins_with(prefix)


static func _build_unique_archive_path(archive_dir: String) -> String:
	var timestamp: int = int(Time.get_unix_time_from_system())
	var candidate := "%s/roster_v1_%d_%s.json" % [archive_dir, timestamp, ATOMIC_FILE_WRITER.unique_suffix()]
	while FileAccess.file_exists(candidate):
		candidate = "%s/roster_v1_%d_%s.json" % [archive_dir, timestamp, ATOMIC_FILE_WRITER.unique_suffix()]
	return candidate


static func _resolve_save_path(profile_id: String, save_path: String) -> String:
	var normalized_path: String = save_path.strip_edges()
	if not normalized_path.is_empty():
		return normalized_path
	return get_save_path(profile_id)


static func _sanitize_profile_id(profile_id: String) -> String:
	var normalized: String = profile_id.strip_edges().to_lower()
	var result: String = ""
	for index in range(normalized.length()):
		var character: String = normalized.substr(index, 1)
		if (character >= "a" and character <= "z") or (character >= "0" and character <= "9"):
			result += character
		elif character == "_" or character == "-":
			result += character
	if result.is_empty():
		result = DEFAULT_PROFILE_ID
	return result.substr(0, 48)


## The same profile-directory lock covers edits of the active file and its archive.
## Speichersperre nach docs/dev/save_lock_contract.md: Eine Sperre ohne lebenden Besitzer (Absturz) wird
## uebernommen; eine lebende zweite Instanz behaelt sie ("holder" = "other_instance").
static func _acquire_roster_lock(path: String) -> Dictionary:
	var parent := path.get_base_dir().simplify_path()
	if parent.get_file().to_lower() == "archive":
		parent = parent.get_base_dir()
	var dir_error := _ensure_dir(parent)
	if dir_error != OK:
		return {"ok": false, "reason": "save_dir_failed", "error": dir_error, "diagnostics": PackedStringArray(["save_dir_failed:%s:%d" % [parent, dir_error]])}
	var lock_path := ProjectSettings.globalize_path(parent.path_join(".roster-write-lock"))
	var taken: Dictionary = SAVE_LOCK.acquire(lock_path)
	if not bool(taken.get("ok", false)):
		var locked: bool = taken.get("reason", "") == "locked"
		var error: int = int(taken.get("error", ERR_CANT_CREATE))
		return {"ok": false, "reason": "roster_write_locked" if locked else "roster_lock_failed", "error": ERR_BUSY if locked else error, "lock_path": lock_path, "holder": String(taken.get("holder", "")), "diagnostics": PackedStringArray(["roster_lock_failed:%s:%d" % [lock_path, error]])}
	return {"ok": true, "lock_path": lock_path}


static func _release_roster_lock(lock: Dictionary, result: Dictionary) -> Dictionary:
	# Scheitert nur die Freigabe, bleibt das Ergebnis des Vorgangs gueltig: Der liegengebliebene Ordner hat
	# keinen offenen Griff mehr und wird beim naechsten Zugriff uebernommen (save_lock_contract.md, Punkt 8/9).
	if not SAVE_LOCK.release(String(lock.lock_path)):
		var error := ERR_CANT_CREATE
		var diagnostics := PackedStringArray(result.get("diagnostics", PackedStringArray()))
		diagnostics.append("roster_lock_release_failed:%s:%d" % [String(lock.lock_path), error])
		result["diagnostics"] = diagnostics
	return result


static func _ensure_parent_dir(path: String) -> Error:
	return _ensure_dir(path.get_base_dir())


static func _ensure_dir(path: String) -> Error:
	if path.strip_edges().is_empty():
		return ERR_INVALID_PARAMETER
	return DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))


static func _merge_diagnostics(first: Dictionary, second: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for entry in PackedStringArray(first.get("diagnostics", PackedStringArray())):
		result.append(String(entry))
	for entry in PackedStringArray(second.get("diagnostics", PackedStringArray())):
		result.append(String(entry))
	return result


static func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"_load_diagnostics": PackedStringArray(["load_missing:%s" % path])}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"_load_diagnostics": PackedStringArray(["load_open_failed:%s:%d" % [path, FileAccess.get_open_error()]])}
	var length: int = file.get_length()
	if length <= 0:
		file.close()
		return {"_load_diagnostics": PackedStringArray(["load_empty:%s" % path])}
	var text: String = file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		return {"_load_diagnostics": PackedStringArray(["load_empty:%s" % path])}
	var json := JSON.new()
	var parse_error: Error = json.parse(text)
	if parse_error != OK:
		return {
			"_load_diagnostics": PackedStringArray([
				"load_parse_failed:%s:%d:%s" % [path, int(json.get_error_line()), json.get_error_message()]
			])
		}
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"_load_diagnostics": PackedStringArray(["load_not_dictionary:%s" % path])}
	return Dictionary(parsed)
