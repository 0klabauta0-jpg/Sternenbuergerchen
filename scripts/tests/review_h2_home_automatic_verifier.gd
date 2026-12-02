extends SceneTree

## Run `write` then `read` in two separate processes with the same throwaway profile.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const FIXTURE = preload("res://scripts/tests/campaign_craft_loss_fixture.gd")
const STORE = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const START = preload("res://scripts/meta/game_start_contract.gd")
const FLOW = preload("res://scenes/meta/meta_layer_test.tscn")
const STAR_MAP = preload("res://scripts/ui/star_map_screen.gd")
const A := "dropship_1"
const B := "campaign_buccaneer_01"
var flow: Node
var adapter: Node
var selected := A
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> bool:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		printerr("FAIL: ", label)
	return ok

func snapshot() -> Dictionary:
	var result: Dictionary = adapter.call("get_snapshot")
	result["space_travel"] = adapter.call("get_space_travel_snapshot", selected)
	return result

func open_home() -> bool:
	OS.set_environment("CAMPAIGN_ACTIVE_TEST_ONLY", "1")
	OS.set_environment("CAMPAIGN_ACTIVE_TEST_ORBIT", "1")
	START.request_start(self, "campaign", "continue_home")
	flow = FLOW.instantiate()
	root.add_child(flow)
	current_scene = flow
	await process_frame
	adapter = flow.get("_singleplayer_runtime")
	return check(adapter != null, "echter Heimat-Adapter gestartet")

func choose(view: Node, craft: String, automatic: bool) -> void:
	selected = craft
	view.call("refresh")
	var button: Button = view.find_child("OrbitModeAutomatic" if automatic else "OrbitModeManual", true, false)
	if check(button != null and not button.disabled, "Modusknopf fuer " + craft):
		button.pressed.emit()
		check(bool(adapter.call("get_space_travel_snapshot", craft).get("orbit_transit_automatic")) == automatic, "echter Adapter ueber Modusknopf " + craft)

func run() -> void:
	var guard: Dictionary = GUARD.verdict_from_environment()
	if not guard.ok:
		print("H2_HOME refused: ", guard.reason)
		quit(2)
		return
	var phase := OS.get_environment("H2_PHASE")
	if phase == "write":
		var seed: Dictionary = FIXTURE.new().build().checkpoint
		if not check(STORE.save_checkpoint(seed).get("ok", false), "gueltiger alter Zwei-Schiff-Stand geschrieben"):
			quit(1); return
		if not await open_home(): quit(1); return
		check(not adapter.call("get_space_travel_snapshot", A).get("orbit_transit_automatic", true), "Altstand: Schiff A Handflug")
		check(not adapter.call("get_space_travel_snapshot", B).get("orbit_transit_automatic", true), "Altstand: Schiff B Handflug")
		var view = STAR_MAP.new()
		root.add_child(view)
		view.configure(snapshot, Callable(adapter, "request_operation"))
		await process_frame
		choose(view, A, true)
		choose(view, B, true)
		choose(view, B, false)
		view.queue_free()
		await process_frame
		adapter.get("_surface_orbit_auto_disabled")["removed_ship"] = false
		var saved: Dictionary = {}
		var deadline := Time.get_ticks_msec() + 60000
		while Time.get_ticks_msec() < deadline:
			saved = flow.call("request_campaign_save")
			if saved.get("ok", false): break
			await process_frame
		check(saved.get("ok", false), "echter sicherer Heimatstand gespeichert: " + str(saved.get("reason", "")))
		var disk: Dictionary = STORE.load_checkpoint().get("payload", {})
		check(disk.get("orbit_auto_disabled", {}).get(A, null) == false, "Automatik ausdruecklich gespeichert")
		check(disk.get("orbit_auto_disabled", {}).get(B, null) == true, "Handflug ausdruecklich gespeichert")
		check(not disk.get("orbit_auto_disabled", {}).has("removed_ship"), "verlorenes Schiff wird beim Speichern ausgelassen")
	elif phase == "read":
		var loaded: Dictionary = STORE.load_checkpoint()
		if not check(loaded.get("ok", false), "Heimatstand aus vorigem Prozess laedt"):
			quit(1); return
		var payload: Dictionary = loaded.payload
		var legacy := payload.duplicate(true)
		legacy.erase("orbit_auto_disabled")
		check(STORE.validate_payload(legacy).get("ok", false), "Altstand ohne Feld bleibt gueltig")
		var invalid := payload.duplicate(true)
		invalid["orbit_auto_disabled"] = {"unknown_ship": false}
		check(not STORE.validate_payload(invalid).get("ok", false), "fremde Schiffskennung wird abgewiesen")
		invalid["orbit_auto_disabled"] = {A: "true"}
		check(not STORE.validate_payload(invalid).get("ok", false), "falscher Datentyp wird abgewiesen")
		invalid["orbit_auto_disabled"] = []
		check(not STORE.validate_payload(invalid).get("ok", false), "kein Dictionary wird abgewiesen")
		if not await open_home(): quit(1); return
		check(adapter.call("get_space_travel_snapshot", A).get("orbit_transit_automatic", false), "Schiff A nach Prozessneustart automatisch")
		check(not adapter.call("get_space_travel_snapshot", B).get("orbit_transit_automatic", true), "Schiff B nach Prozessneustart Handflug")
	else:
		printerr("H2_PHASE must be write or read")
		quit(2); return
	if is_instance_valid(flow): flow.queue_free()
	await process_frame
	print("H2_HOME phase=%s passed=%d failed=%d" % [phase, passed, failed])
	quit(0 if failed == 0 else 1)
