extends SceneTree
## Task BASIS_SCHLAEFER_WEGE_2026_12_06: Kriterien-Verifier (kopflos) fuer den Playtest-Befund der Heimatbasis.
## Echte Kampagnen-Heimatbasis ueber den Spielfluss; Orakel ist das importierte Modell (Dreiecksnetz als Physik),
## nicht die Autorendaten.
##  1. Schlaefer: zwei Personen schlafen in den Pod-Betten (Laufzeit-Zustand, Anzeige ueber den Spielpfad
##     _update_personnel_visuals). Jeder Knochen der Figur liegt ueber der Matratze (Bettflaeche), keiner ueber
##     Kopfteil oder Wand; der Ruecken liegt auf der Matratzenoberkante (weder darin noch schwebend).
##  2. Wege: jedes Wegende liegt hoechstens 5 cm vor seiner Tuer (gemessene Aussenkante der Stufe bzw. Rampenfuss)
##     bzw. an der Padkante, mittig zur Oeffnung.
##  3. Gebaeude: keine Ueberlappung untereinander, mindestens 0,5 Abstand zu Landepads (samt Rampe) und keine
##     Ueberdeckung der Schiffsflaeche; Sperrflaechen decken das Modell; Benutzen-Stellen liegen ausserhalb.

const OVERRIDES := preload("res://scripts/meta/structure_model_overrides.gd")
const BLOCKING := preload("res://scripts/meta/structure_model_blocking.gd")
const SLEEPER_POSE := preload("res://scripts/meta/homebase_sleeper_pose.gd")
const CRAFT_FOOTPRINT := preload("res://scripts/meta/home_craft_footprint.gd")
const BASE_NAV := preload("res://scripts/meta/base_interior_navigation.gd")
const START := preload("res://scripts/meta/game_start_contract.gd")
const PAD_RAMP_LENGTH := 0.96
const PAD_RAMP_WIDTH := 0.90
const DOOR_TOLERANCE := 0.05
const PAD_CLEARANCE := 0.5
const MATTRESS_MIN_Y := 0.30
const WALL_MIN_Y := 0.60

var passed := 0
var failed := 0
var _space: PhysicsDirectSpaceState3D
var _oracle: Node3D


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print(("PASS: " if value else "FAIL: ") + label)


func _bounds(node: Node) -> AABB:
	var result := AABB()
	var first := true
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		var a: AABB = m.global_transform * m.get_aabb()
		result = a if first else result.merge(a)
		first = false
	return result


func _rect_xz(box: AABB) -> Rect2:
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


## Hoehe der obersten Flaeche des Orakels an (x, z); -INF ohne Treffer.
func _top_y(x: float, z: float) -> float:
	var hit: Dictionary = _space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 4.0, z), Vector3(x, -2.0, z)))
	return float(Vector3(hit.position).y) if not hit.is_empty() else -INF


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _run() -> void:
	START.request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	for i in 8:
		await process_frame
	var screen: Node = flow.get_node("HomebaseScreen")
	screen.call("request_operation", "navigate", {"mode": "base"})
	for i in 20:
		await process_frame
	var presenter: Control = screen.get("_operations_presenter")
	var base: Control = presenter.get("_base")
	var layout: Dictionary = base.get("_layout")
	var stage: Node3D = base.get("_authored_stage")
	var group: Node3D = stage.get_node_or_null(OVERRIDES.GROUP_NAME) as Node3D
	_check(group != null, "Heimatbasis mit den Gebaeudemodellen geladen")
	if group == null:
		_finish()
		return
	var holders: Dictionary = {}
	for holder in group.get_children():
		if holder.has_meta("structure_model_id"):
			holders[String(holder.get_meta("structure_model_id"))] = holder
	_check(holders.has("home_pod") and holders.has("lager_werkstatt") and holders.has("treibstofftank") and holders.has("frachtaufzug"), "vier Gebaeudemodelle in der Szene (%s)" % str(holders.keys()))
	# Orakel: Dreiecksnetz aller Gebaeudemodelle als statische Physik in einer eigenen Welt.
	_oracle = Node3D.new()
	root.add_child(_oracle)
	for holder: Node3D in holders.values():
		for n in holder.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var body := StaticBody3D.new()
			_oracle.add_child(body)
			body.global_transform = mi.global_transform
			var shape := CollisionShape3D.new()
			shape.shape = mi.mesh.create_trimesh_shape()
			body.add_child(shape)
	await physics_frame
	await physics_frame
	_space = _oracle.get_world_3d().direct_space_state
	await _check_sleepers(base, layout)
	_check_paths(stage, layout)
	_check_buildings(holders, layout, stage)
	_finish()


# --- 1. Schlaefer -----------------------------------------------------------------------------------------------

func _check_sleepers(base: Control, layout: Dictionary) -> void:
	var pod_beds: Array = Array(layout.get("beds", [])).filter(func(b: Dictionary) -> bool: return String(b.get("room_id", "")) == "habitat_cutaway_01")
	_check(pod_beds.size() == 2, "zwei Betten im Pod (%d)" % pod_beds.size())
	for bed: Dictionary in pod_beds:
		_check(String(bed.get("visual_kind", "")) == "pod_bed", "%s: Bettlage aus dem Pod-Modell (visual_kind %s)" % [String(bed.id), String(bed.get("visual_kind", ""))])
	var personnel: Node = base.call("_personnel_runtime")
	_check(personnel != null, "Personal-Laufzeit der Kampagnenbasis vorhanden")
	if personnel == null:
		return
	var states: Dictionary = personnel.get("_states")
	var ids: Array = states.keys()
	_check(ids.size() >= 2, "mindestens zwei Personen in der Basis (%d)" % ids.size())
	if ids.size() < 2 or pod_beds.size() < 2:
		return
	for index in 2:
		states[ids[index]]["status"] = "sleeping"
		states[ids[index]]["bed_id"] = String(pod_beds[index].id)
	base.call("_update_personnel_visuals")
	for i in 6:
		await process_frame
	var visuals: Dictionary = base.get("_person_visuals")
	for index in 2:
		var id: String = String(ids[index])
		var bed: Dictionary = pod_beds[index]
		var model: Node3D = visuals[id].model
		_check(model.visible, "%s schlaeft sichtbar in %s" % [id, String(bed.id)])
		var head_dir: Vector3 = SLEEPER_POSE.head_direction(bed)
		var surface: float = float(bed.get("surface_y", 0.0))
		var measured_surface := _top_y(float(bed.sleep_plane[0]), float(bed.sleep_plane[1]))
		_check(absf(measured_surface - surface) <= 0.01, "%s: Matratzenoberkante aus dem Modell %.3f stimmt mit dem Netz %.3f" % [String(bed.id), surface, measured_surface])
		var skeletons: Array = model.find_children("*", "Skeleton3D", true, false)
		_check(not skeletons.is_empty(), "%s: Figur hat ein Skelett" % id)
		if skeletons.is_empty():
			continue
		var skeleton := skeletons[0] as Skeleton3D
		var outside: Array = []
		var head := Vector3.INF
		var head_tip := Vector3.INF
		var tip_reach := -INF
		var lowest := INF
		for bone in skeleton.get_bone_count():
			var point: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
			var name_lower := skeleton.get_bone_name(bone).to_lower()
			if head == Vector3.INF and name_lower.contains("head"):
				head = point
			var reach := point.dot(head_dir)
			if reach > tip_reach:
				tip_reach = reach
				head_tip = point
			lowest = minf(lowest, point.y)
			var top := _top_y(point.x, point.z)
			if top < MATTRESS_MIN_Y or top > WALL_MIN_Y or point.y < top - 0.005:
				outside.append("%s %.2f/%.2f/%.2f ueber %.2f" % [skeleton.get_bone_name(bone), point.x, point.y, point.z, top])
		_check(outside.is_empty(), "%s: alle %d Knochen liegen ueber der Bettflaeche, keiner ueber Kopfteil/Wand oder in der Matratze %s" % [id, skeleton.get_bone_count(), str(outside.slice(0, 4))])
		# Auf der Matratze: unterste Koerperseite (tiefster Knochen minus Haut) liegt auf der gemessenen Oberkante.
		var body_bottom: float = lowest - SLEEPER_POSE.SKIN
		_check(body_bottom >= measured_surface - 0.01 and body_bottom <= measured_surface + 0.02, "%s: Koerperunterseite %.3f liegt auf der Matratze %.3f (nicht darin, nicht schwebend)" % [id, body_bottom, measured_surface])
		_check(head != Vector3.INF, "%s: Kopfknochen gefunden" % id)
		if head == Vector3.INF:
			continue
		# Kopf am Kissen: Kopf liegt in der kopfseitigen Betthaelfte, die Kopfspitze vor der Wandflucht.
		var center := Vector3(float(bed.sleep_plane[0]), 0.0, float(bed.sleep_plane[1]))
		_check((head - center).dot(head_dir) > 0.15, "%s: Kopf liegt am Kopfende (%.2f vor der Bettmitte)" % [id, (head - center).dot(head_dir)])
		var tip_probe: Vector3 = head_tip + head_dir * 0.06
		var tip_top := _top_y(tip_probe.x, tip_probe.z)
		_check(tip_top >= MATTRESS_MIN_Y and tip_top < WALL_MIN_Y, "%s: Kopfspitze plus 6 cm liegt noch auf Kissen/Matratze (Hoehe %.2f), nicht in Kopfteil oder Wand" % [id, tip_top])


# --- 2. Wege bis an die Tueren ----------------------------------------------------------------------------------

## Aussenkante des Eingangs: letzter Treffer des Modells auf der Linie nach draussen, und die Mitte der Oeffnung quer dazu.
func _measured_entrance(point: Vector2, outward: Vector2) -> Dictionary:
	var edge := INF
	var step := -1.0
	while step <= 1.0:
		var p := point + outward * step
		if _top_y(p.x, p.y) > -INF:
			edge = step
		step += 0.005
	if edge == INF:
		return {}
	var lateral := Vector2(-outward.y, outward.x)
	var line := point + outward * (edge - 0.03)
	var low := 0.0
	var high := 0.0
	while _top_y((line + lateral * (low - 0.005)).x, (line + lateral * (low - 0.005)).y) > -INF and low > -1.5:
		low -= 0.005
	while _top_y((line + lateral * (high + 0.005)).x, (line + lateral * (high + 0.005)).y) > -INF and high < 1.5:
		high += 0.005
	return {"edge": point + outward * edge, "center": line + lateral * ((low + high) * 0.5) + outward * 0.03, "width": high - low}


func _check_paths(stage: Node3D, layout: Dictionary) -> void:
	var dressing: Node = stage.get_node_or_null("HomebaseBuiltPaths")
	_check(dressing != null, "Wege der Basis gebaut")
	if dressing == null:
		return
	var paths: Dictionary = {}
	for path: Dictionary in dressing.get("_paths"):
		paths[String(path.id)] = path
	var entrances: Dictionary = BLOCKING.entrances(layout)
	for pair in [["home_spine", "habitat_cutaway_01", "Wohnmodul"], ["home_hall", "freihafen_hall_01", "Lager/Werkstatt"]]:
		_check(paths.has(pair[0]) and entrances.has(pair[1]), "Weg zum %s vorhanden" % pair[2])
		if not paths.has(pair[0]) or not entrances.has(pair[1]):
			continue
		var start: Vector2 = Vector2(PackedVector2Array(paths[pair[0]].samples)[0])
		var entrance: Dictionary = entrances[pair[1]]
		var measured := _measured_entrance(Vector2(entrance.point), Vector2(entrance.outward))
		_check(not measured.is_empty(), "%s: Eingang am Modell gemessen" % pair[2])
		if measured.is_empty():
			continue
		var outward: Vector2 = entrance.outward
		var gap: float = (start - Vector2(measured.edge)).dot(outward)
		var off_center: float = absf((start - Vector2(measured.center)).dot(Vector2(-outward.y, outward.x)))
		_check(gap >= -DOOR_TOLERANCE and gap <= DOOR_TOLERANCE, "%s: Wegende %.3f vor der Aussenkante der Tuerschwelle (erlaubt +-%.2f; Kante %.2f/%.2f)" % [pair[2], gap, DOOR_TOLERANCE, Vector2(measured.edge).x, Vector2(measured.edge).y])
		_check(off_center <= DOOR_TOLERANCE, "%s: Wegende mittig zur Oeffnung (Abweichung %.3f, Oeffnung %.2f breit, Mitte %.3f/%.3f)" % [pair[2], off_center, float(measured.width), Vector2(measured.center).x, Vector2(measured.center).y])
	for pad: Dictionary in Array(layout.get("landing_pads", [])):
		var path_id := "home_" + String(pad.id)
		if not bool(pad.get("built", true)) or not paths.has(path_id):
			continue
		var start: Vector2 = Vector2(PackedVector2Array(paths[path_id].samples)[0])
		var edge := Vector2(float(pad.plane[0]), float(pad.plane[1]) - float(pad.size[1]) * 0.5)
		_check(start.distance_to(edge) <= DOOR_TOLERANCE, "%s: Wegende an der Padkante (Abstand %.3f)" % [String(pad.id), start.distance_to(edge)])


# --- 3. Gebaeude ------------------------------------------------------------------------------------------------

func _check_buildings(holders: Dictionary, layout: Dictionary, stage: Node3D) -> void:
	var rects: Dictionary = {}
	for id in holders:
		rects[id] = _rect_xz(_bounds(holders[id]))
		print("INFO %s Rahmen x %.2f..%.2f z %.2f..%.2f" % [id, rects[id].position.x, rects[id].end.x, rects[id].position.y, rects[id].end.y])
	var ids: Array = rects.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			_check(not (rects[ids[i]] as Rect2).intersects(rects[ids[j]]), "keine Ueberlappung: %s / %s" % [ids[i], ids[j]])
	var config: Dictionary = OVERRIDES.load_config()
	for entry: Dictionary in Array(config.get("entries", [])):
		var id: String = String(entry.get("id", ""))
		if not rects.has(id) or id == "home_pod":
			continue
		var rect: Rect2 = rects[id]
		var covered := true
		for ix in 6:
			for iz in 6:
				var sample := rect.position + rect.size * Vector2(float(ix) / 5.0, float(iz) / 5.0)
				var inside := false
				for raw: Array in Array(entry.get("block_rects", [])):
					inside = inside or Rect2(float(raw[0]), float(raw[1]), float(raw[2]), float(raw[3])).grow(0.03).has_point(sample)
				covered = covered and inside
		_check(covered, "%s: Sperrflaechen decken das gedrehte/verschobene Modell" % id)
	for pad: Dictionary in Array(layout.get("landing_pads", [])):
		# Deck und die Rampe an der Ostkante (frontier_outpost_pad.gd: 0,96 lang, 0,90 breit, mittig) getrennt.
		var size := Vector2(float(pad.size[0]), float(pad.size[1]))
		var pad_center := Vector2(float(pad.plane[0]), float(pad.plane[1]))
		var pad_rect := Rect2(pad_center - size * 0.5, size)
		var ramp_rect := Rect2(Vector2(pad_rect.end.x, pad_center.y - PAD_RAMP_WIDTH * 0.5), Vector2(PAD_RAMP_LENGTH, PAD_RAMP_WIDTH))
		var craft: Dictionary = CRAFT_FOOTPRINT.rect_for_craft({"craft_id": "probe", "model_id": "cutlass", "craft_type": "dropship"}, pad)
		_check(bool(craft.get("ok", false)), "%s: Schiffsflaeche bestimmbar" % String(pad.id))
		for id in rects:
			var rect: Rect2 = rects[id]
			_check(not rect.intersects(pad_rect.grow(PAD_CLEARANCE)) and not rect.intersects(ramp_rect.grow(PAD_CLEARANCE)), "%s haelt %.1f Abstand zu %s und seiner Rampe (Anflug und Zugang frei)" % [id, PAD_CLEARANCE, String(pad.id)])
			if bool(craft.get("ok", false)):
				_check(not rect.intersects(craft.rect), "%s ueberdeckt keine Schiffsflaeche auf %s" % [id, String(pad.id)])
	for terminal: Dictionary in Array(layout.get("terminals", [])):
		var grid: Array = terminal.get("grid", [])
		if grid.size() != 2:
			continue
		var plane: Vector3 = BASE_NAV.plane_at_grid(Vector2i(int(grid[0]), int(grid[1])))
		for id in rects:
			if id == "home_pod":
				continue
			_check(not (rects[id] as Rect2).grow(0.3).has_point(Vector2(plane.x, plane.z)), "Terminal %s (%.2f/%.2f) liegt nicht in %s" % [String(terminal.id), plane.x, plane.z, id])
