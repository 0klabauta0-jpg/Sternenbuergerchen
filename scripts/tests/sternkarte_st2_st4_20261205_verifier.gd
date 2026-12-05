extends SceneTree
## Kopflos: Code-Review 04.12., ST2 und ST4 (Sternkarte).
## ST2: Ein Klick auf die gezeichnete Schiffsmarke waehlt das Schiff, auch beim zweiten Schiff am selben Punkt (Marke 30 px tiefer).
## ST4: Im Quantumflug wird das Schild-Layout nicht je Bild neu gestapelt; nach der Taktzeit kommt es frisch nach.
const SCREEN = preload("res://scripts/ui/star_map_screen.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
var passed := 0
var failed := 0
var definition: Dictionary = {}
var state: Dictionary = {}
var view: Control
var canvas: Control


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print(("PASS " if value else "FAIL ") + label)


func _frames(count: int = 3) -> void:
	for i in count: await process_frame


func _snapshot() -> Dictionary:
	return state.duplicate(true)


func _command(_operation: String, _payload: Dictionary = {}) -> Dictionary:
	return {"ok": true}


func _travel(point: Vector2) -> Dictionary:
	var route := {"phase": "quantum", "position": [point.x, point.y], "heading": 0.0}
	var travel: Dictionary = state.space_travel.duplicate(true)
	travel["phase"] = "quantum"
	travel["position"] = [point.x, point.y]
	travel["routes"] = {"ship_a": route.duplicate(), "ship_b": route.duplicate()}
	return travel


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	definition = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system.json"))
	var marker: Dictionary = definition.orbits["moon_orbit"].markers[0]
	var start: Vector2 = GRID.normalized(GRID.cell_from_record(marker))
	state = {"mode": "campaign", "crafts": [{"craft_id": "ship_a", "display_name": "A"}, {"craft_id": "ship_b", "display_name": "B"}],
		"space_wings": {"wings": {}}, "supply": {"credits": 500, "fuel_by_craft_id": {}, "fuel_capacity": 100.0},
		"campaign": {"selected_location_id": "", "locations": {}, "location_availability": {}, "jobs": {}, "job_availability": {}},
		"space_travel": {"phase": "orbit", "craft_id": "ship_a", "orbit_id": "moon_orbit", "orbit_marker_id": "orbit_1", "position": [start.x, start.y],
			"system_version": 2, "bodies": definition.bodies, "orbits": definition.orbits, "location_orbits": definition.location_orbits}}
	UiMotion.set_reduced(true)
	view = SCREEN.new()
	root.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.configure(_snapshot, _command)
	await _frames(4)
	canvas = view.find_child("SystemMap", true, false)
	canvas.call("reset_camera")
	await _frames(2)
	var point := start + Vector2(0.05, 0.02)
	state["space_travel"] = _travel(point)
	canvas.call("set_travel_snapshot", state.space_travel)
	await _frames(2)

	# ST2: Klick auf die Mitte jeder Marke trifft ihr Schiff.
	var centers := {}
	for base: Dictionary in canvas.call("_ship_mark_centers"): centers[String(base.craft_id)] = Vector2(base.center)
	_check(centers.has("ship_a") and centers.has("ship_b"), "ST2: beide Schiffe haben eine Marke (%s)" % str(centers.keys()))
	if centers.has("ship_a") and centers.has("ship_b"):
		_check(String(canvas.call("craft_at", centers.ship_a)) == "ship_a", "ST2: Klick auf die Marke von Schiff A waehlt A (%s)" % canvas.call("craft_at", centers.ship_a))
		_check(String(canvas.call("craft_at", centers.ship_b)) == "ship_b", "ST2: Klick auf die versetzte Marke von Schiff B waehlt B (%s)" % canvas.call("craft_at", centers.ship_b))
		_check(String(canvas.call("craft_at", Vector2(centers.ship_b) + Vector2(200.0, 200.0))).is_empty(), "ST2: Klick weit daneben trifft kein Schiff")

	# ST4: zehn Positionsmeldungen im Flug ohne Kamera- oder Filterwechsel stapeln die Schilder hoechstens einmal neu.
	canvas.call("get_location_labels")
	var before := int(canvas.get("_labels_layouts"))
	for step in range(10):
		state["space_travel"] = _travel(point + Vector2(0.004 * (step + 1), 0.0)) # die Ansicht liest ihren Snapshot nach
		canvas.call("set_travel_snapshot", state.space_travel)
		canvas.call("get_location_labels")
	var during := int(canvas.get("_labels_layouts")) - before
	_check(during <= 1, "ST4: zehn Flugmeldungen, Schild-Layouts %d (hoechstens 1)" % during)
	await create_timer(0.4, true, false, true).timeout
	await _frames(2)
	canvas.call("get_location_labels")
	_check(int(canvas.get("_labels_layouts")) - before >= 1, "ST4: nach der Taktzeit kommt das Layout zur neuen Schiffsposition nach")
	before = int(canvas.get("_labels_layouts"))
	canvas.call("set_filters", ["__keiner__"])
	canvas.call("get_location_labels")
	_check(int(canvas.get("_labels_layouts")) - before == 1, "ST4: Filterwechsel stapelt sofort neu (nicht getaktet)")

	UiMotion.set_reduced(false)
	view.queue_free()
	await process_frame
	print("STERNKARTE_ST2_ST4 passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
