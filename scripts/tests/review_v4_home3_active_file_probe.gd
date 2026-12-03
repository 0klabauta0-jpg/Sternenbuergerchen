extends "res://scripts/tests/review_v4_home3_active_lease_natural_probe.gd"
## Real V4 Home3 campaign and satellite mission, with file tests only in the
## inherited isolated profile. No product save caller enables this path.
const ACTIVE_STORE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const ACTIVE_BOOT = preload("res://scripts/mission/campaign_active_bootstrap_validation.gd")
const FIELD_LANDING = preload("res://scripts/mission/field_landing_contract.gd")
const HEX_GRID = preload("res://scripts/terrain/hex_grid.gd")

func _landing_target(map: Variant) -> Vector2:
	# Current terrain authors the deck independently of the legacy spawn marker.
	var mission: Node = _flow.get("_active_mission")
	var terrain := mission.get_node("TerrainRegistry")
	for pad: Dictionary in FIELD_LANDING.authored_decks(map):
		if pad.get("id") == "satellite_pad_01":
			var center: Array = pad.center
			return terrain.call("grid_to_world", HEX_GRID.round_axial(HEX_GRID.plane_to_axial(Vector2(center[0], center[1]))))
	return super._landing_target(map)

func _launch_and_land(scenario_id: String, map_path: String) -> bool:
	await super._launch_and_land(scenario_id, map_path)
	if _failed == 0:
		_check_active_file()
	return false

func _check_active_file() -> void:
	var transaction: Script = ACTIVE_TX
	if not _check(transaction.get_script_method_list().any(func(method): return method.name == "save_envelope_held"), "guarded Home3 Active writer is available"):
		return
	var lease := ACTIVE_LOCK.acquire_guarded(ACTIVE_PATHS)
	if not _check(lease.get("ok",false),"file probe acquires the complete V4 lease"):
		return
	_exercise_writes(transaction, lease.handle)
	_check(ACTIVE_LOCK.release_guarded(lease.handle),"file probe releases the complete V4 lease")
	var ordinary := ACTIVE_SLOT.load_candidate()
	_check(ordinary.get("reason","")=="home3_active_unsupported", "regular Continue remains gated despite the valid experimental file")
	var intro_after: Array = []
	for path: String in INTRO_PATHS:
		intro_after.append(ACTIVE_ATOMIC.file_version(path))
	_check(intro_after == intro_before, "file probe preserves the Introduction slot")

func _exercise_writes(transaction: Script, lease: RefCounted) -> void:
	var start: RefCounted = _flow.get("_campaign_start")
	var home_version := ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.HOME_PATH)
	if not _check(ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.ACTIVE_PATH)=="missing" and ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.LOSS_PATH)=="missing", "file probe starts with no Active or Loss file"):
		return
	_check_malformed_prior(transaction, lease, start)
	var prepared := ACTIVE_TX.prepare_held(_flow, _runtime, lease)
	if not _check(prepared.get("ok",false), "actual settled mission prepares a writer handle"):
		return
	var owner: RefCounted = prepared.prepared
	var wrong_lease: Dictionary = transaction.call("save_envelope_held", owner, RefCounted.new(), _flow, _runtime)
	_check(not wrong_lease.get("ok",false) and not FileAccess.file_exists(ACTIVE_SLOT.ACTIVE_PATH), "foreign lease cannot write the slot")
	var loss_lock := ACTIVE_ATOMIC.lock_path_for(ACTIVE_SLOT.LOSS_PATH)
	if _check(DirAccess.make_dir_absolute(loss_lock)==OK, "companion lock fixture is created"):
		var locked: Dictionary = transaction.call("save_envelope_held",owner,lease,_flow,_runtime)
		_check(locked.get("reason","")=="checkpoint_write_locked" and locked.get("retain_lock",false) and not FileAccess.file_exists(ACTIVE_SLOT.ACTIVE_PATH), "companion lock prevents Active publication")
		_check(DirAccess.remove_absolute(loss_lock)==OK,"companion lock fixture is removed")
	var saved: Dictionary = transaction.call("save_envelope_held", owner, lease, _flow, _runtime)
	var written_version := ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.ACTIVE_PATH)
	_check(saved.get("ok",false) and saved.get("written_version")==written_version and written_version.begins_with("sha256:"), "live capture writes the exact Active version (%s)" % String(saved.get("reason","")))
	if saved.get("ok",false):
		var stale: Dictionary = transaction.call("save_envelope_held", owner, lease, _flow, _runtime)
		_check(not stale.get("ok",false) and ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.ACTIVE_PATH)==written_version, "pre-publication handle cannot authorize a second write")
		_check(not ACTIVE_STORE._load_v4_solo_prelocked(Callable(ACTIVE_BOOT,"validate_v4"),lease).get("ok",false), "existing V4 file reader rejects the new format")
		var reader: Script = ACTIVE_STORE
		if _check(reader.get_script_method_list().any(func(method): return method.name == "_load_v4_home3_solo_prelocked"), "guarded Home3 reader is available"):
			var loaded: Dictionary = reader.call("_load_v4_home3_solo_prelocked", lease)
			_check(loaded.get("ok",false) and loaded.get("written_version")==written_version and loaded.payload.get("schema")==ACTIVE_BOOT.HOME3_SCHEMA, "same lease reads exactly the committed Home3 version")
	_check(ACTIVE_TX.release(owner),"writer handle is released")
	if saved.get("ok",false):
		_check_invalid_receipt(transaction, lease, start)
		# The test models version adoption because the product Save entry is
		# gated. No squad, ship system or simulation value is altered.
		start.set("_v4_active_version",written_version)
		var retry := ACTIVE_TX.prepare_held(_flow,_runtime,lease)
		if _check(retry.get("ok",false), "owner observed the current Active version"):
			var replacement: Dictionary = transaction.call("save_envelope_held",retry.prepared,lease,_flow,_runtime)
			_check(replacement.get("ok",false) and replacement.get("written_version")==ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.ACTIVE_PATH), "current version can be written again (%s)" % String(replacement.get("reason","")))
			if replacement.get("ok",false):
				print("HOME3_ACTIVE_WRITTEN_VERSION ", replacement.written_version)
			_check(ACTIVE_TX.release(retry.prepared),"replacement handle is released")
	_check(ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.HOME_PATH)==home_version and not FileAccess.file_exists(ACTIVE_SLOT.LOSS_PATH), "Active writes leave Home and Loss untouched")

func _check_malformed_prior(transaction: Script, lease: RefCounted, start: RefCounted) -> void:
	var fixture := FileAccess.open(ACTIVE_SLOT.ACTIVE_PATH, FileAccess.WRITE)
	if not _check(fixture != null,"malformed prior fixture is created in the fresh profile"):
		return
	fixture.store_string("{ malformed Home3 Active negative fixture }")
	fixture.close()
	var version := ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.ACTIVE_PATH)
	start.set("_v4_active_version",version)
	var prepared := ACTIVE_TX.prepare_held(_flow,_runtime,lease)
	if _check(prepared.get("ok",false),"owner observes the exact prior fixture version"):
		var rejected: Dictionary = transaction.call("save_envelope_held",prepared.prepared,lease,_flow,_runtime)
		_check(rejected.get("reason","")=="previous_checkpoint_invalid" and ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.ACTIVE_PATH)==version, "invalid previous Active remains byte-identical")
		_check(ACTIVE_TX.release(prepared.prepared),"malformed-prior handle is released")
	_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(ACTIVE_SLOT.ACTIVE_PATH))==OK,"malformed prior fixture is removed")
	start.set("_v4_active_version","missing")

func _check_invalid_receipt(transaction: Script, lease: RefCounted, start: RefCounted) -> void:
	var original := FileAccess.get_file_as_bytes(ACTIVE_SLOT.ACTIVE_PATH)
	var tampered: Dictionary = JSON.parse_string(original.get_string_from_utf8())
	tampered.components.root_receipts.schema = "foreign_fixture"
	_check(ACTIVE_BOOT.validate_v4_home3(tampered).get("ok",false),"receipt fixture still passes the wire and Home binding")
	var file := FileAccess.open(ACTIVE_SLOT.ACTIVE_PATH, FileAccess.WRITE)
	if not _check(file != null,"receipt fixture can replace the probe's own file"):
		return
	file.store_string(JSON.stringify(tampered, "\t", true, true))
	file.close()
	var version := ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.ACTIVE_PATH)
	start.set("_v4_active_version",version)
	var prepared := ACTIVE_TX.prepare_held(_flow,_runtime,lease)
	if _check(prepared.get("ok",false),"owner observes the receipt fixture version"):
		var rejected: Dictionary = transaction.call("save_envelope_held",prepared.prepared,lease,_flow,_runtime)
		_check(rejected.get("reason","")=="previous_checkpoint_invalid" and ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.ACTIVE_PATH)==version,"world-invalid receipt fixture remains byte-identical")
		_check(ACTIVE_TX.release(prepared.prepared),"receipt-fixture handle is released")
	file = FileAccess.open(ACTIVE_SLOT.ACTIVE_PATH, FileAccess.WRITE)
	if _check(file != null,"own original active file can be restored after the fixture"):
		file.store_buffer(original)
		file.close()
		_check(FileAccess.get_file_as_bytes(ACTIVE_SLOT.ACTIVE_PATH)==original,"original active file restored byte for byte")
