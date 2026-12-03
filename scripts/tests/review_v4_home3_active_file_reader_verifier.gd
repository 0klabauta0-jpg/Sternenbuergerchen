extends SceneTree
## Run in a new Godot process on the profile created by the natural writer.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const ACTIVE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
const LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const SLOT = preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const PATHS = [SLOT.HOME_PATH, SLOT.ACTIVE_PATH, SLOT.LOSS_PATH]
var _passed := 0
var _failed := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok: _passed += 1
	else: _failed += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	if not GUARD.require_isolated_user_data(): return
	var written := ATOMIC.file_version(SLOT.ACTIVE_PATH)
	if not written.begins_with("sha256:") or written != OS.get_environment("SB_HOME3_ACTIVE_WRITTEN_VERSION"):
		printerr("isolated natural Active file and expected written version required")
		quit(2)
		return
	var before := _versions()
	_check(not ACTIVE._load_v4_home3_solo_prelocked(RefCounted.new()).get("ok",false),"fresh reader rejects a foreign lease")
	var lease := LOCK.acquire_guarded(PATHS)
	if lease.get("ok",false):
		var loaded := ACTIVE._load_v4_home3_solo_prelocked(lease.handle)
		_check(loaded.get("ok",false) and loaded.get("written_version")==written,"fresh process loads exactly the written version")
		if loaded.get("ok",false):
			var data: Dictionary = loaded.payload.components
			_check(data.get("home_sha256")==before[0].trim_prefix("sha256:") and data.get("identity",{}).get("location_id")=="satellite_crash","persisted mission and matching Home fingerprint recovered")
			var checked := CODEC.decode_value(loaded.payload.grounded_systems.get("payload"))
			_check(checked.get("ok",false) and checked.value.get("unknown_craft_ids",[])==["dropship_1"],"persisted split explicitly preserves the unknown starter")
		# Hold no bootstrap Script reference here. The old reader must also
		# enforce its own format even if the caller validator accepts.
		var caller := func(_value: Dictionary) -> Dictionary: return {"ok": true}
		_check(not ACTIVE._load_v4_solo_prelocked(caller,lease.handle).get("ok",false),"fresh legacy reader rejects the new version")
		_check(LOCK.release_guarded(lease.handle),"fresh reader releases its own lease")
	else:
		_check(false,"fresh reader acquires the complete V4 lease")
	_check(_versions()==before,"fresh read leaves Home, Active and Loss byte-identical")
	print("V4_HOME3_ACTIVE_FILE_READER %d/%d" % [_passed,_failed])
	quit(1 if _failed else 0)

func _versions() -> Array:
	var result: Array = []
	for path: String in PATHS:
		result.append(ATOMIC.file_version(path))
	return result
