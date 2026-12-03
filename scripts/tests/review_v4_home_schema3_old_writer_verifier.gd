extends SceneTree
## Proves the existing reader/writer boundary using a copied genuine V4 home.
## This does not implement schema 3 or claim that the current build supports it.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const STORE = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const BINDING = preload("res://scripts/meta/campaign_system_binding.gd")
var passed := 0
var failed := 0

func _init() -> void: call_deferred("run")

func check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print("PASS " if value else "FAIL ", label)

func run() -> void:
	var isolation: Dictionary = GUARD.verdict_from_environment()
	if not isolation.get("ok", false): print("ISOLATION_REFUSED ", isolation); quit(2); return
	var source := OS.get_environment("SB_V4_SCHEMA_SOURCE")
	if source.is_empty() or not FileAccess.file_exists(source): print("SOURCE_MISSING"); quit(2); return
	var original := FileAccess.get_sha256(source)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://campaigns/schema_probe"))
	var copy := FileAccess.open("user://campaigns/schema_probe/old-source-copy.json", FileAccess.WRITE)
	if copy == null: quit(2); return
	copy.store_buffer(FileAccess.get_file_as_bytes(source)); copy.close()
	var prior: Dictionary = STORE.load_checkpoint_bound("user://campaigns/schema_probe/old-source-copy.json")
	if not prior.get("ok", false) or prior.get("payload", {}).get("schema_version") != 2 or prior.get("candidate", {}).get("version") != 4: print("SOURCE_INVALID ", prior.get("reason", "")); quit(2); return
	var schema3: Dictionary = prior.payload.duplicate(true)
	schema3.schema_version = 3
	schema3["ship_systems"] = {"version":1,"ships":{}}
	var fleet: Dictionary = prior.candidate.fleet.export_checkpoint_state()
	check(BINDING.prepare_persisted_home(schema3).get("reason", "") == "unsupported_home_schema", "old reader rejects schema 3")
	check(STORE.save_checkpoint_bound(schema3, fleet, "user://campaigns/schema_probe/future-candidate.json").get("reason", "") == "invalid_home_binding", "old bound writer rejects schema 3 candidate")
	var future := "user://campaigns/schema_probe/future-existing.json"
	var file := FileAccess.open(future, FileAccess.WRITE)
	if file == null: quit(2); return
	file.store_string(JSON.stringify(schema3, "\t", true)); file.close()
	var future_hash := FileAccess.get_sha256(future)
	var old_attempt: Dictionary = STORE.save_checkpoint_bound(prior.payload, fleet, future)
	check(not old_attempt.get("ok", false) and old_attempt.get("reason", "") == "previous_checkpoint_invalid", "old writer refuses to replace a schema 3 file")
	check(FileAccess.get_sha256(future) == future_hash, "future file remains byte-identical")
	check(FileAccess.get_sha256(source) == original, "genuine source remains byte-identical")
	print("V4_SCHEMA3_OLD_WRITER %d/%d" % [passed, failed])
	quit(1 if failed else 0)
