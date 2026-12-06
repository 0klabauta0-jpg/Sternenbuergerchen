extends SceneTree
## Laufweg glatt (Playtest 06.12.2026, Punkte 7 und 11): Figuren laufen nicht im Zickzack, drehen sich nicht bei jedem Schritt,
## schauen in Laufrichtung, und der Laufclip passt zum Tempo.
## Teil A (Einsatz): echte SimulationRoot auf einer Hexkarte, echte TerrainMap3DView. Eine Figur laeuft schraeg zur Hexachse; je Bild
##   laeuft derselbe Darstellungsweg wie im Spiel (_advance_unit_proxy_motion). Gemessen werden Drehwinkel, Richtungswechsel,
##   Blickfehler zur Laufrichtung, Abstand zur Regelposition und der Halt auf der Zielzelle.
## Teil B (Animation): echter Tripo-Soldat, Clip und Clip-Tempo beim normalen Gehen.
## Teil C (Flugdeck): echte Heimatbasis, Trupp steigt ein; Blick der gehenden Figuren gegen ihre Laufrichtung.
## Spur (Kopf "SPUR"): Logik- und Darstellungsweg je Bild fuer das Spurbild (tools/laufweg_spur_bild.py).
const SIM = preload("res://scripts/core/simulation_root.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const UNITS = preload("res://scripts/registries/unit_registry.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const TEST_UNIT = preload("res://scripts/npc/test_unit.gd")
const CAT = preload("res://scripts/terrain/personnel_model_catalog.gd")
const START: GDScript = preload("res://scripts/meta/game_start_contract.gd")
const FLOW: PackedScene = preload("res://scenes/meta/meta_layer_test.tscn")

const DT := 1.0 / 60.0
const SIZE := Vector2i(28, 28)
const FIRETEAM_MOVEMENT = preload("res://scripts/tactical/fireteam_movement_controller.gd")
## Normales Gehen: Befehl "Bewegen" mit mittlerem Tempo-Talent (0,5), aus den Konstanten des Trupp-Bewegungsreglers.
var NORMAL_MOVE_FACTOR: float = lerpf(FIRETEAM_MOVEMENT.MOVE_RUSH_MIN_SPEED_FACTOR, FIRETEAM_MOVEMENT.MOVE_RUSH_MAX_SPEED_FACTOR, 0.5)

var passed := 0
var failed := 0
var _part := "all"
var _spur_path := ""


class Actor extends Node2D:
	var unit_id: String
	var current_command: RefCounted
	var target_position: Vector2
	var vital_state := "fit"
	var health := 100
	func get_unit_id(): return unit_id
	func get_team_id(): return "blue"
	func get_vital_state(): return vital_state
	func get_current_unit_command(): return current_command
	func assign_unit_command(value): current_command = value
	func set_target_position(value): target_position = value
	func get_target_position(): return target_position
	func get_move_speed_factor(): return 1.0
	func get_combat_speed_multiplier(): return 1.0
	func refresh_terrain_readability(): pass
	func get_health(): return health
	func apply_damage(_amount: int, _context: Dictionary = {}): return true


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--teil="):
			_part = arg.substr(7)
		if arg.begins_with("--spur="):
			_spur_path = arg.substr(7)
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)


func _run() -> void:
	if _part in ["all", "einsatz"]:
		await _mission_part()
	if _part in ["all", "flugdeck"]:
		await _flight_deck_part()
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)


# ---------------------------------------------------------------- Teil A + B

func _mission_part() -> void:
	var terrain = REGISTRY.new()
	terrain.name = "WalkTerrain"
	root.add_child(terrain)
	terrain.configure_iso_grid(Vector2.ZERO, 64, 32, "hex_axial_v1")
	for x in range(SIZE.x):
		for y in range(SIZE.y):
			terrain.register_tile(TILE.new({"tile_id": "%d_%d" % [x, y], "grid_position": Vector2i(x, y)}))
	var registry = UNITS.new()
	registry.name = "WalkUnits"
	root.add_child(registry)
	var sim = SIM.new()
	root.add_child(sim)
	sim.unit_registry_path = sim.get_path_to(registry)
	sim.terrain_registry_path = sim.get_path_to(terrain)
	var map = MAP.create_empty("laufweg", SIZE, Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	map.set_tactical_grid_rules("hex_tactical_v1")
	sim.configure_hex_ground_runtime(map, terrain)
	var view = VIEW.new()
	root.add_child(view)
	view.configure_from_map(map)
	for i in 4:
		await process_frame
	var spacing: float = Vector2(view.call("_world_to_3d_position", terrain.grid_to_world(Vector2i(0, 0)), 0.0).x, 0.0).distance_to(Vector2.ZERO)
	var a3: Vector3 = view.call("_world_to_3d_position", terrain.grid_to_world(Vector2i(10, 10)), 0.0)
	var b3: Vector3 = view.call("_world_to_3d_position", terrain.grid_to_world(Vector2i(11, 10)), 0.0)
	spacing = Vector2(a3.x - b3.x, a3.z - b3.z).length()
	print("HEX_SPACING_3D %.4f" % spacing)
	var spur_lines: PackedStringArray = PackedStringArray()
	# Drei Wege von (4, 20): schraeg zu den Achsen (zwei Richtungen) und als Gegenprobe genau auf einer Achse.
	var routes := [
		{"name": "schraeg_a", "start": Vector2i(4, 20), "goal": Vector2i(20, 12), "straight": false},
		{"name": "schraeg_b", "start": Vector2i(4, 20), "goal": Vector2i(12, 4), "straight": false},
		{"name": "achse", "start": Vector2i(4, 20), "goal": Vector2i(20, 20), "straight": true},
	]
	var index := 0
	var speeds: Array[float] = []
	for route: Dictionary in routes:
		var result: Dictionary = await _walk_route(sim, terrain, registry, view, route, index, spacing)
		index += 1
		if result.is_empty():
			continue
		speeds.append(float(result.mean_speed))
		for line: String in result.spur:
			spur_lines.append(line)
		var label: String = route.name
		print("WEG %s frames=%d hexweg_ecken=%.0f turn_total=%.1f net=%.1f reversals=%d heading_err_mean=%.1f heading_err_max=%.1f lateral_max=%.3f hex end_err=%.4f speed=%.3f" % [
			label, int(result.frames), float(result.hex_turn), float(result.turn_total), float(result.net_turn), int(result.reversals), float(result.heading_err_mean),
			float(result.heading_err_max), float(result.lateral_max) / spacing, float(result.end_err), float(result.mean_speed)])
		if bool(route.straight):
			_check(float(result.turn_total) <= 5.0, "%s: auf der Achse keine Drehung unterwegs (%.1f Grad)" % [label, float(result.turn_total)])
		else:
			_check(float(result.hex_turn) >= 300.0, "%s: der Regelweg ist eine Hex-Treppe (Ecken zusammen %.0f Grad), sonst prueft dieser Weg nichts" % [label, float(result.hex_turn)])
			_check(int(result.reversals) <= 2, "%s: hoechstens zwei Drehrichtungswechsel unterwegs statt Zickzack (%d)" % [label, int(result.reversals)])
			_check(float(result.turn_total) <= 0.25 * float(result.hex_turn), "%s: Figur dreht sich %.1f Grad, hoechstens ein Viertel der Treppenecken (%.0f Grad)" % [label, float(result.turn_total), float(result.hex_turn)])
		_check(float(result.heading_err_mean) <= 8.0, "%s: Blick im Mittel in Laufrichtung (%.1f Grad)" % [label, float(result.heading_err_mean)])
		_check(float(result.heading_err_max) <= 30.0, "%s: Blick nie mehr als 30 Grad neben der Laufrichtung (%.1f Grad)" % [label, float(result.heading_err_max)])
		_check(float(result.lateral_max) <= 0.45 * spacing, "%s: Darstellung bleibt nah am Regelweg (%.2f Hex)" % [label, float(result.lateral_max) / spacing])
		_check(float(result.end_err) <= 0.02 * spacing, "%s: Figur steht am Ende genau auf der Zielzelle (%.4f)" % [label, float(result.end_err)])
	if not _spur_path.is_empty():
		var file := FileAccess.open(_spur_path, FileAccess.WRITE)
		if file != null:
			file.store_string("\n".join(spur_lines))
			file.close()
			print("SPUR geschrieben: ", _spur_path)
	var mean_speed: float = 0.0
	for s in speeds:
		mean_speed += s / float(maxi(speeds.size(), 1))
	_animation_part(view, mean_speed)
	view.queue_free()
	sim.queue_free()
	registry.queue_free()
	terrain.queue_free()
	await process_frame


func _walk_route(sim: Node, terrain: Node, registry: Node, view: Node, route: Dictionary, index: int, spacing: float) -> Dictionary:
	var id := "walker_%d" % index
	var actor := Actor.new()
	actor.unit_id = id
	root.add_child(actor)
	actor.global_position = terrain.grid_to_world(route.start)
	registry.register_unit(id, actor)
	sim.register_known_unit(id, actor)
	var batch: Array[Dictionary] = [{"unit_id": id, "grid": route.start}]
	var admitted: Dictionary = sim.admit_hex_ground_units(batch)
	if not bool(admitted.get("ok", true)):
		_check(false, "%s: Figur zugelassen (%s)" % [route.name, str(admitted)])
		return {}
	var proxy := Node3D.new()
	proxy.name = "Laeufer_%d" % index
	view.add_child(proxy)
	var goal_world: Vector2 = terrain.grid_to_world(route.goal)
	# Wie ein echter Trupp-Befehl "Bewegen" (FireteamMovementController._build_stage_navigation_context, Haltung normal):
	# Korridor und Spur entlang der Linie Start-Ziel. Ohne diese Gewichte laeuft die Wegsuche einen L-Weg.
	var command := {"type": "move_to_position", "unit_id": id, "team_id": "blue", "target_position": goal_world, "move_speed_factor": NORMAL_MOVE_FACTOR, "command_token": "move_" + id, "requeue_until_target": true}
	if bool(route.get("corridor", true)):
		command.merge({"navigation_cover_aware": true, "navigation_corridor_enabled": true, "navigation_corridor_start_position": actor.global_position,
			"navigation_corridor_end_position": goal_world, "navigation_corridor_half_width_world": 96.0, "navigation_corridor_weight": 0.62,
			"navigation_lane_enabled": true, "navigation_lane_sample_position": goal_world, "navigation_lane_offset_world": 0.0, "navigation_lane_weight": 0.78,
			"navigation_exposure_weight": 0.62, "navigation_cover_weight": 0.42, "navigation_blocker_clearance_weight": 0.32, "navigation_blocker_clearance_radius": 1})
	sim.enqueue_command(command)
	var frames := 0
	var turn_total := 0.0
	var reversals := 0
	var last_sign := 0
	var heading_err_sum := 0.0
	var heading_err_max := 0.0
	var heading_samples := 0
	var lateral_max := 0.0
	var first_yaw := NAN
	var last_moving_yaw := 0.0
	var distance := 0.0
	var moving_time := 0.0
	var spur: PackedStringArray = PackedStringArray()
	var previous_proxy := Vector3.INF
	var previous_yaw := NAN
	var settle := 0
	var moving_seconds := 0.0
	var hex_turn := 0.0
	var last_segment_dir := Vector2.ZERO
	view.call("_advance_unit_proxy_motion", proxy, actor, actor.global_position, DT, false, {}, Vector2.ZERO, "lowered")
	while frames < 60 * 90:
		sim._physics_process(DT)
		var motion: Dictionary = view.call("_advance_unit_proxy_motion", proxy, actor, actor.global_position, DT, false, {}, Vector2.ZERO, "lowered")
		frames += 1
		var hex_motion: Dictionary = view.call("_get_hex_unit_motion_visual", actor)
		var logic: Vector3 = hex_motion.get("position", proxy.position)
		var yaw: float = proxy.rotation_degrees.y
		spur.append("SPUR %s %d %.4f %.4f %.4f %.4f %.2f %d" % [route.name, frames, logic.x, logic.z, proxy.position.x, proxy.position.z, yaw, 1 if bool(motion.moving) else 0])
		if bool(motion.moving):
			if is_nan(first_yaw):
				first_yaw = yaw
			var step := Vector2(proxy.position.x - previous_proxy.x, proxy.position.z - previous_proxy.z) if previous_proxy.is_finite() else Vector2.ZERO
			if not is_nan(previous_yaw):
				var d: float = wrapf(yaw - previous_yaw, -180.0, 180.0)
				turn_total += absf(d)
				var rate: float = d / DT
				if absf(rate) > 20.0:
					var s := 1 if rate > 0.0 else -1
					if last_sign != 0 and s != last_sign:
						reversals += 1
					last_sign = s
			var speed: float = step.length() / DT
			distance += step.length()
			moving_time += DT
			moving_seconds += DT
			var seg: Dictionary = actor.get_meta("hex_ground_surface_segment", {})
			if typeof(seg.get("from_axial")) == TYPE_VECTOR2 and typeof(seg.get("to_axial")) == TYPE_VECTOR2:
				var seg_dir: Vector2 = Vector2(seg.to_axial) - Vector2(seg.from_axial)
				if seg_dir.length() > 0.5:
					if last_segment_dir != Vector2.ZERO and not seg_dir.normalized().is_equal_approx(last_segment_dir):
						hex_turn += rad_to_deg(absf(last_segment_dir.angle_to(seg_dir.normalized())))
					last_segment_dir = seg_dir.normalized()
			# Das erste Andrehen (0,4 s) aus der Ruhe zaehlt nicht zum Blickfehler unterwegs.
			if speed > 0.35 * spacing and moving_seconds > 0.4:
				var forward := Vector2(-cos(deg_to_rad(yaw)), sin(deg_to_rad(yaw)))
				var err: float = rad_to_deg(absf(forward.angle_to(step.normalized())))
				heading_err_sum += err
				heading_err_max = maxf(heading_err_max, err)
				heading_samples += 1
			lateral_max = maxf(lateral_max, Vector2(proxy.position.x - logic.x, proxy.position.z - logic.z).length())
			last_moving_yaw = yaw
			settle = 0
		else:
			settle += 1
		previous_proxy = proxy.position
		previous_yaw = yaw
		if sim.has_hex_destination_arrived(id, "move_" + id) and settle > 60:
			break
	var goal3: Vector3 = view.call("_world_to_3d_position", goal_world, 0.0)
	var end_err: float = Vector2(proxy.position.x - goal3.x, proxy.position.z - goal3.z).length()
	_check(sim.has_hex_destination_arrived(id, "move_" + id), "%s: Ziel nach Regel erreicht (%d Bilder)" % [route.name, frames])
	var net_turn: float = absf(wrapf(last_moving_yaw - (first_yaw if not is_nan(first_yaw) else last_moving_yaw), -180.0, 180.0))
	proxy.queue_free()
	return {"frames": frames, "turn_total": turn_total, "net_turn": net_turn, "reversals": reversals,
		"heading_err_mean": heading_err_sum / float(maxi(heading_samples, 1)), "heading_err_max": heading_err_max,
		"lateral_max": lateral_max, "hex_turn": hex_turn, "end_err": end_err, "mean_speed": distance / maxf(moving_time, 0.001), "spur": spur}


func _animation_part(view: Node, measured_speed: float) -> void:
	if not CAT.is_enabled():
		_check(false, "Tripo-Katalog an (%s)" % CAT.last_disable_reason)
		return
	var actor: Node2D = TEST_UNIT.new()
	actor.unit_id = "laufweg_anim"
	actor.team_id = "team_alpha"
	actor.armor_id = "light"
	actor.weapon_1_id = "rifle"
	actor.weapon_2_id = "rifle"
	var proxy: Node3D = view.call("_create_unit_proxy", actor)
	_check(proxy != null and String(proxy.get_meta("unit_model_family", "")) == CAT.FAMILY, "echter Tripo-Soldat als Figur")
	if proxy == null:
		return
	view.add_child(proxy)
	# Vertrag der Einsatzkarte: Drehung 0 blickt nach -X. Die Modellvorderseite muss dazu passen (Grundlage fuer Teil C).
	proxy.rotation_degrees.y = 30.0
	var contract := Vector2(-cos(deg_to_rad(30.0)), sin(deg_to_rad(30.0)))
	var model_forward := _figure_forward(proxy)
	_check(model_forward != Vector2.ZERO and rad_to_deg(absf(model_forward.angle_to(contract))) < 5.0, "Figurenvorderseite folgt dem Kartenvertrag (Blick bei Drehung 0 nach -X): %s gegen %s" % [str(model_forward), str(contract)])
	var player: AnimationPlayer = view.call("_find_unit_visual_animation_player", proxy)
	var references: Dictionary = proxy.get_meta("unit_anim_reference_speed", {})
	# Haltung beim normalen Befehl "Bewegen" ist "travel" (Marsch).
	for posture in ["travel", "tactical"]:
		proxy.set_meta("unit_motion_speed", measured_speed)
		view.call("_update_unit_visual_animation", proxy, true, false, DT, "lowered", posture, player, measured_speed)
		var clip: String = String(proxy.get_meta("unit_visual_animation_name", ""))
		var reference: float = float(references.get(clip, 0.0))
		var ratio: float = measured_speed / reference if reference > 0.0 else 0.0
		print("ANIM posture=%s clip=%s speed=%.3f reference=%.3f ratio=%.2f" % [posture, clip, measured_speed, reference, ratio])
		var low: float = VIEW.UNIT_ANIM_SPEED_FACTOR_MIN
		var high: float = VIEW.UNIT_ANIM_SPEED_FACTOR_MAX
		_check(clip.begins_with("walk"), "Haltung %s: normales Gehen spielt den Gehclip, keinen Sprint (%s)" % [posture, clip])
		_check(ratio >= low and ratio <= high, "Haltung %s: Clip %s laeuft im Tempo der Figur (Tempo/Bezug %.2f in %.2f..%.2f, Fuesse rutschen nicht)" % [posture, clip, ratio, low, high])
	proxy.queue_free()
	actor.free()


# ---------------------------------------------------------------- Teil C

func _flight_deck_part() -> void:
	root.size = Vector2i(1280, 720)
	UiMotion.set_reduced(true)
	Engine.time_scale = 4.0
	START.request_start(self, "campaign", "new")
	var flow: Node = FLOW.instantiate()
	root.add_child(flow)
	await process_frame
	var screen: Node = flow.get_node("HomebaseScreen")
	screen.request_operation("navigate", {"mode": "mission"})
	var presenter: Node = screen.get("_operations_presenter")
	for i in 30:
		await process_frame
	presenter.call("refresh")
	for i in 6:
		await process_frame
	var operations: Dictionary = screen.call("get_operations_snapshot")
	var craft_id := String(Dictionary(operations.get("selected_craft", {})).get("id", ""))
	var team_id := ""
	for team: Dictionary in Array(operations.get("fireteams", [])):
		if not Array(team.get("members", [])).is_empty():
			team_id = String(team.id)
			break
	var base: Control = presenter.get("_base") as Control
	_check(not craft_id.is_empty() and not team_id.is_empty() and base != null, "Flugdeck: Schiff %s, Trupp %s, 3D-Basis" % [craft_id, team_id])
	if base == null or team_id.is_empty():
		flow.queue_free()
		Engine.time_scale = 1.0
		return
	var board: Dictionary = screen.call("request_operation", "board", {"craft_id": craft_id, "fireteam_id": team_id})
	if not bool(board.get("ok", false)):
		board = screen.call("request_operation", "base_board", {"craft_id": craft_id, "fireteam_id": team_id, "whole_fireteam": true})
	_check(bool(board.get("ok", false)), "Einsteigen angenommen")
	var previous: Dictionary = {}
	var samples := 0
	var err_sum := 0.0
	var err_max := 0.0
	var turn_excess_max := -INF
	var previous_game_dt := 0.0
	var previous_yaw: Dictionary = {}
	var steady_time: Dictionary = {}
	var last_direction: Dictionary = {}
	var started := Time.get_ticks_msec()
	var last_usec := Time.get_ticks_usec()
	while Time.get_ticks_msec() - started < 60000:
		await process_frame
		var now_usec := Time.get_ticks_usec()
		var frame_dt: float = maxf(float(now_usec - last_usec) / 1000000.0, 0.0001)
		last_usec = now_usec
		var ids: Array = base.call("get_boarding_person_ids")
		var visuals: Dictionary = base.get("_person_visuals")
		var any_walking := false
		for id: String in ids:
			if not visuals.has(id):
				continue
			var entry: Dictionary = visuals[id]
			var model: Node3D = entry.model
			if not model.visible or not bool(entry.get("figure", false)):
				previous.erase(id)
				continue
			var position := model.global_position
			if previous.has(id):
				var step := Vector2(position.x - Vector3(previous[id]).x, position.z - Vector3(previous[id]).z)
				if bool(entry.moving) and step.length() > 0.0005:
					any_walking = true
					# Blick nur auf geraden Stuecken werten: Laufrichtung seit 0,6 s Spielzeit innerhalb 5 Grad stabil (180 Grad Wende bei 360 Grad/s = 0,5 s).
					# An Ecken dreht die Figur gedaempft nach; dort ist ein Rest-Fehler gewollt und kein Seitwaertsgehen.
					var direction := step.normalized()
					var steady: float = float(steady_time.get(id, 0.0))
					# Bezug ist die Richtung zu Beginn des geraden Stuecks, nicht das Vorbild: sonst gilt ein enger Bogen als gerade.
					if last_direction.has(id) and rad_to_deg(absf(Vector2(last_direction[id]).angle_to(direction))) < 5.0:
						steady += frame_dt * Engine.time_scale
					else:
						steady = 0.0
						last_direction[id] = direction
					steady_time[id] = steady
					var forward := _figure_forward(model)
					if forward != Vector2.ZERO and steady > 0.6:
						var err: float = rad_to_deg(absf(forward.angle_to(direction)))
						err_sum += err
						err_max = maxf(err_max, err)
						samples += 1
				# Drehsprung: Der alte Weg setzte die Drehung sofort auf das Ziel. Gedaempft sind je Bild hoechstens
				# 360 Grad/s mal Spielzeit erlaubt. process_frame kommt vor dem _process der Basis; gemessen wird also die
				# Drehung des Vorbilds. Darum der groesste Takt aus Wanduhr, Basis und Vorbild, plus 5 Grad.
				if previous_yaw.has(id) and bool(entry.moving):
					var jump: float = absf(wrapf(model.rotation_degrees.y - float(previous_yaw[id]), -180.0, 180.0))
					var game_dt: float = maxf(maxf(frame_dt * Engine.time_scale, base.get_process_delta_time()), previous_game_dt)
					turn_excess_max = maxf(turn_excess_max, jump - (360.0 * game_dt + 5.0))
			previous[id] = position
			if bool(entry.moving):
				previous_yaw[id] = model.rotation_degrees.y
			else:
				previous_yaw.erase(id)
				steady_time.erase(id)
				last_direction.erase(id)
		previous_game_dt = maxf(frame_dt * Engine.time_scale, base.get_process_delta_time())
		if samples > 30 and not any_walking:
			break
	var mean := err_sum / float(maxi(samples, 1))
	print("FLUGDECK samples=%d heading_err_mean=%.1f heading_err_max=%.1f turn_excess_max=%.1f" % [samples, mean, err_max, turn_excess_max])
	_check(samples > 10, "Flugdeck: gehende Figuren gemessen (%d Proben)" % samples)
	_check(mean <= 15.0, "Flugdeck: Figuren schauen beim Gang zum Schiff in Laufrichtung (Mittel %.1f Grad)" % mean)
	_check(err_max <= 45.0, "Flugdeck: nie seitlich oder rueckwaerts (max. %.1f Grad)" % err_max)
	_check(turn_excess_max <= 0.0, "Flugdeck: Drehung gedaempft statt Sprung (Ueberschuss ueber 360 Grad/s: %.1f Grad)" % turn_excess_max)
	flow.queue_free()
	Engine.time_scale = 1.0
	await process_frame


## Blickrichtung der Figur in der Bodenebene: die Vorderseite des Modells (+Z im Modellraum des glTF, durch die Drehung des
## Modellknotens im Figurenbaustein gefuehrt) in Weltkoordinaten.
func _figure_forward(figure: Node3D) -> Vector2:
	var model_root: Node3D = figure.find_child("FigureModel", true, false) as Node3D
	if model_root == null:
		for child in figure.get_children():
			if child is Node3D and String(child.name).begins_with("UnitModel_"):
				model_root = child
	if model_root == null:
		return Vector2.ZERO
	var z: Vector3 = model_root.global_transform.basis.z
	var flat := Vector2(z.x, z.z)
	return flat.normalized() if flat.length() > 0.0001 else Vector2.ZERO
