extends Node3D
## Weltraum P4: Wrackstation im Trümmergürtel. Reine Leseschicht (keine Kollision, Navigation,
## Belegung oder Landung). Muster: scripts/terrain/polisa_station_visual.gd und
## polisa_station_dead_space_filler.gd. Geometrie und Marker stammen aus denselben Layoutfakten
## wie die Kartenkacheln (art/wrackstation_20261206/layout_wrack_compiled.json).
const FACTS := "res://art/wrackstation_20261206/layout_wrack_compiled.json"
const DECAY_SHADER := preload("res://shaders/terrain/wrack_decay.gdshader")
const ASTEROID_SHADER := preload("res://shaders/terrain/wrack_asteroid.gdshader")
const ROOM_DIR := "res://Assets/curated/polisa_raeume_20261201/"
const RING := "res://Assets/curated/polisa_raeume_20261201/ring.glb"
const AXLE := "res://Assets/curated/polisar_r09_20261114/polisar_tripo_axle.glb"
const ROCKS: Array[Dictionary] = [
	{"id": "klein", "path": "res://Assets/curated/felsen_20261129/brocken_klein_01.glb", "count": 190, "scale": Vector2(2.0, 6.0)},
	{"id": "mittel", "path": "res://Assets/curated/felsen_20261129/brocken_mittel_01.glb", "count": 110, "scale": Vector2(2.0, 5.5)},
	{"id": "gross", "path": "res://Assets/curated/felsen_20261129/brocken_gross_01.glb", "count": 55, "scale": Vector2(2.2, 5.0)},
	{"id": "turm", "path": "res://Assets/curated/felsen_20261129/felsturm_02.glb", "count": 18, "scale": Vector2(0.9, 1.8)},
]
## Ruhige, grau-rostige Umfärbung der Polisa-Präfixe („ein bisschen andere Farbe, rostig“).
const TINTS := {"Deck_": Color("a39a88"), "Tripo_wrack_pad_": Color("b0a690"), "Axle_": Color("7a7168"), "DeckSaddle_": Color("7a7168"),
	"Railing_": Color("8f8170"), "TripoKreuzung_": Color("a8a194"), "TripoGang_": Color("a8a194"), "TripoServiceFitout": Color("9a948a")}
const ROOM_TINT := Color("b4ab9b")
const LIGHT_SPOTS: Array[Dictionary] = [
	{"at": Vector3(-35.75, 2.7, 24.2), "color": Color("ff4a2e"), "energy": 1.6, "range": 10.0, "phase": 0.0},
	{"at": Vector3(-23.0, 2.7, 24.2), "color": Color("ff9a3c"), "energy": 1.4, "range": 9.0, "phase": 1.7},
	{"at": Vector3(-26.0, 3.2, 10.0), "color": Color("ff8a32"), "energy": 1.8, "range": 12.0, "phase": 3.1},
	{"at": Vector3(-37.0, 2.8, -6.0), "color": Color("ff3b26"), "energy": 1.3, "range": 10.0, "phase": 4.4},
	{"at": Vector3(-37.0, 3.4, -30.0), "color": Color("ffa04a"), "energy": 1.6, "range": 12.0, "phase": 5.9},
	{"at": Vector3(-2.0, 2.4, 22.5), "color": Color("ff4a2e"), "energy": 1.5, "range": 9.0, "phase": 7.3},
]
@export var assembly: PackedScene
@export_file("*.json") var layout_facts := FACTS
## Asteroiden-Kulisse um die Station (Leistungsvergleich: aus = false oder SB_WRACK_NO_ASTEROIDS=1).
@export var asteroid_backdrop := true
var _decay_materials: Dictionary = {}
var _decay_surfaces := 0


class FlickerClock extends Node:
	## Ein gemeinsamer Takt für alle Flackerlichter; Lichter selbst verarbeiten nichts.
	var lights: Array[OmniLight3D] = []
	var base_energy: PackedFloat32Array = []
	var phases: PackedFloat32Array = []
	var time := 0.0
	var since := 0.0
	func _process(delta: float) -> void:
		time += delta
		since += delta
		if since < 1.0 / 15.0: return
		since = 0.0
		for index in lights.size():
			var step := floori(time * 9.0 + phases[index] * 13.0)
			var roll := fposmod(sin(float(step) * 12.9898 + phases[index] * 78.233) * 43758.5453, 1.0)
			var level := 1.0
			if roll > 0.93: level = 0.05
			elif roll > 0.82: level = 0.45
			level *= 0.9 + 0.1 * sin(time * 7.0 + phases[index])
			lights[index].light_energy = base_energy[index] * level


func _ready() -> void:
	if get_child_count() > 0: return
	name = "WrackstationVisual"
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(layout_facts))
	if assembly == null:
		push_error("Wrackstation braucht die Baugruppe")
		return
	var model: Node3D = assembly.instantiate()
	model.name = "WrackModel"
	add_child(model)
	var deck_modules := model.get_child_count()
	_hide_foreign_fitout(model)
	_build_rooms(facts)
	_build_hanging_plate(facts)
	var wreck := _build_wreck(facts.engineering.wreck)
	_build_broken_ring(facts.engineering.broken_ring)
	var triangles := 0
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree(): continue
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var owner_name := _module_name(part)
		var tint := ROOM_TINT
		for prefix: String in TINTS:
			if owner_name.begins_with(prefix): tint = TINTS[prefix]
		_apply_decay(part, tint, 0.35 if part.is_ancestor_of(wreck) or wreck.is_ancestor_of(part) else 1.0)
		for surface in part.mesh.get_surface_count():
			triangles += part.mesh.surface_get_array_index_len(surface) / 3
	for pad: Dictionary in facts.pads:
		_label(String(pad.number) + " " + String(pad["class"]), Vector3(float(pad.center[0]), .16, float(pad.center[1]) + float(pad.size[1]) * .25), .056, true)
	var lights := _build_flicker_lights()
	var debris := _build_debris(facts)
	var rocks := 0
	if asteroid_backdrop and OS.get_environment("SB_WRACK_NO_ASTEROIDS") != "1":
		rocks = _build_asteroids(facts)
	set_meta("station_deck_owns_flat_ground", true)
	set_meta("wrack_visual_metrics", {"deck_modules": deck_modules, "decay_surfaces": _decay_surfaces, "decay_materials": _decay_materials.size(),
		"static_triangles": triangles, "dynamic_lights": lights, "debris_instances": debris, "asteroid_instances": rocks,
		"collision_nodes": 0, "layout_sha256": String(facts.get("layout_sha256", ""))})


func _module_name(part: Node) -> String:
	var node := part
	while node != null and node.get_parent() != self and node.get_parent() != null and String(node.get_parent().name) != "WrackModel":
		node = node.get_parent()
	return String(node.name) if node != null else ""


## Die Polisa-Ausstattung trägt auch Klinikbetten im Osten. Auf der Wrackstation fehlt die Klinik;
## Teile östlich der Bruchkante werden ausgeblendet.
func _hide_foreign_fitout(model: Node3D) -> void:
	var fitout := model.get_node_or_null("TripoServiceFitout") as Node3D
	if fitout == null: return
	for part: MeshInstance3D in fitout.find_children("*", "MeshInstance3D", true, false):
		var bounds: AABB = model.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		if bounds.get_center().x > -13.5: part.visible = false


func _build_rooms(facts: Dictionary) -> void:
	for id: String in facts.shop_modules:
		var shop: Dictionary = facts.shop_modules[id]
		var room := _place(ROOM_DIR + String(shop.file), "WrackRoom_frachtraum", Vector3(float(shop.center[0]), 0.0, float(shop.center[1])), 1.0)
		if room != null:
			room.rotation_degrees.y = float(shop.get("yaw", 0.0))
			_label(String(shop.title), Vector3(float(shop.door[0]), 4.45, float(shop.door[1]) + .1), .05, false)
	var admin: Dictionary = facts.administration
	var room := _place(ROOM_DIR + String(admin.file), "WrackRoom_verwaltung", Vector3(float(admin.center[0]), float(admin.floor_offset), float(admin.center[1])), float(admin.scale))
	if room != null:
		room.scale.x = float(admin.get("width_scale", admin.scale))
		_label("VERWALTUNG", Vector3(float(admin.door[0]), 5.0, float(admin.door[1]) + 1.25), .05, false)


## Ein Deckstück des Stegs hängt schräg in das westliche Loch.
func _build_hanging_plate(facts: Dictionary) -> void:
	var hole: Array = []
	for zone: Dictionary in facts.blocked_zones:
		if String(zone.id) == "loch_steg_west": hole = zone.rect
	if hole.is_empty(): return
	var plate := _place("res://Assets/curated/polisar_r09_20261114/polisar_tripo_deck_tile.glb", "WrackHangingPlate",
		Vector3(float(hole[0]) + 1.2, -1.15, (float(hole[1]) + float(hole[3])) * .5), 1.0)
	if plate == null: return
	plate.scale = Vector3(.33, 1.0, .5)
	plate.rotation_degrees = Vector3(0.0, 8.0, -38.0)


func _build_wreck(info: Dictionary) -> Node3D:
	var wreck := _place(String(info.file), "WrackCutlass", Vector3(float(info.center[0]), -1.6, float(info.center[1])), 1.0)
	if wreck == null: return Node3D.new()
	var bounds := _bounds(wreck)
	var length := maxf(bounds.size.x, bounds.size.z)
	wreck.scale = Vector3.ONE * (float(info.length) / maxf(length, .001))
	wreck.rotation_degrees = Vector3(-7.0, float(info.yaw), 11.0)
	return wreck


func _build_broken_ring(info: Dictionary) -> void:
	var group := Node3D.new()
	group.name = "WrackBrokenRing"
	group.position = Vector3(float(info.center[0]), float(info.height), float(info.center[1]))
	var tilt: Array = info.tilt_degrees
	group.rotation_degrees = Vector3(float(tilt[0]), float(tilt[1]), float(tilt[2]))
	add_child(group)
	var ring := _place(RING, "Ring", Vector3.ZERO, float(info.radius) * 2.0, group)
	if ring == null: return
	# Zwei lose Ringglieder treiben neben dem Ring, ohne Anschluss an die Achse.
	for index in 2:
		var link := _place(AXLE, "LoseRingglied_%d" % index, Vector3(float(info.radius) * (1.15 + .25 * index), 2.0 - 4.5 * index, 3.0 * index), 1.0, group)
		if link != null:
			link.scale = Vector3(.3, 1.0, 1.1)
			link.rotation_degrees = Vector3(30.0 + 40.0 * index, 70.0 * index, 55.0)


func _build_flicker_lights() -> int:
	var clock := FlickerClock.new()
	clock.name = "WrackFlickerClock"
	clock.set_meta("wrack_flicker_clock", true)
	add_child(clock)
	for spot: Dictionary in LIGHT_SPOTS:
		var light := OmniLight3D.new()
		light.name = "WrackFlicker_%d" % clock.lights.size()
		light.position = spot.at
		light.light_color = spot.color
		light.light_energy = float(spot.energy)
		light.omni_range = float(spot.range)
		light.omni_attenuation = 1.4
		light.shadow_enabled = false
		add_child(light)
		clock.lights.append(light)
		clock.base_energy.append(float(spot.energy))
		clock.phases.append(float(spot.phase))
	return clock.lights.size()


## Schrott statt Technik (Muster polisa_station_dead_space_filler.gd): Platten und Träger als je ein MultiMesh,
## nur auf gesperrten Flächen, in den Löchern unter Deckhöhe und frei schwebend vor der Bruchkante.
func _build_debris(facts: Dictionary) -> int:
	var origin := Vector2.ZERO
	var plates: Array[Transform3D] = []
	var beams: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261206
	for zone: Dictionary in facts.blocked_zones:
		var r: Array = zone.rect
		var lo := Vector2(float(r[0]), float(r[1])) - origin
		var hi := Vector2(float(r[2]), float(r[3])) - origin
		var heap := String(zone.kind) != "missing_plates"
		var count := 26 if heap else 7
		for index in count:
			var at := Vector3(rng.randf_range(lo.x + .4, hi.x - .4), rng.randf_range(.1, 1.6) if heap else rng.randf_range(-3.2, -.9), rng.randf_range(lo.y + .4, hi.y - .4))
			var basis := Basis.from_euler(Vector3(rng.randf_range(-.7, .7), rng.randf_range(0, TAU), rng.randf_range(-.7, .7)))
			if index % 3 == 0:
				beams.append(Transform3D(basis.scaled(Vector3(rng.randf_range(2.0, 4.5), .22, .22)), at))
			else:
				plates.append(Transform3D(basis.scaled(Vector3(rng.randf_range(.8, 2.2), .08, rng.randf_range(.6, 1.6))), at))
	# Schwebende Trümmer östlich der Bruchkante zwischen Steg und Wrack.
	for index in 22:
		var at := Vector3(rng.randf_range(-12.0, 24.0), rng.randf_range(-9.0, -1.0), rng.randf_range(12.0, 36.0))
		var basis := Basis.from_euler(Vector3(rng.randf_range(0, TAU), rng.randf_range(0, TAU), rng.randf_range(0, TAU)))
		if index % 2 == 0: beams.append(Transform3D(basis.scaled(Vector3(rng.randf_range(1.5, 5.0), .25, .25)), at))
		else: plates.append(Transform3D(basis.scaled(Vector3(rng.randf_range(.8, 2.6), .1, rng.randf_range(.6, 1.8))), at))
	var made := _multimesh("WrackDebris_Platten", BoxMesh.new(), plates, _decay_material_for(null, Color("6f665c"), 1.0))
	made += _multimesh("WrackDebris_Traeger", BoxMesh.new(), beams, _decay_material_for(null, Color("5c5249"), 1.0))
	return made


## Asteroiden-Kulisse: je Brockenvariante ein MultiMesh, ohne Kollision und Schatten, nur außerhalb der Station.
func _build_asteroids(facts: Dictionary) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var station := Vector2(-22.0, 0.0)
	var total := 0
	for rock: Dictionary in ROCKS:
		var source := _first_mesh(String(rock.path))
		if source.is_empty(): continue
		var transforms: Array[Transform3D] = []
		var range_scale: Vector2 = rock.scale
		while transforms.size() < int(rock.count):
			var angle := rng.randf_range(0.0, TAU)
			var distance := rng.randf_range(80.0, 240.0)
			var at := Vector3(station.x + cos(angle) * distance * 1.35, 0.0, station.y + sin(angle) * distance * .8)
			# Nahe Brocken liegen tief unter dem Deck, damit sie die Spielkamera nicht verdecken.
			at.y = rng.randf_range(-75.0, -30.0) if distance < 130.0 else rng.randf_range(-85.0, 0.0)
			var size := rng.randf_range(range_scale.x, range_scale.y) * (1.0 + distance / 160.0)
			var basis := Basis.from_euler(Vector3(rng.randf_range(0, TAU), rng.randf_range(0, TAU), rng.randf_range(0, TAU))).scaled(Vector3.ONE * size)
			transforms.append(Transform3D(basis, at))
		# Ein geteiltes Material je Brockenvariante: Textur entsättigt, beidseitig (offene Felsunterseite).
		var rock_material := ShaderMaterial.new()
		rock_material.shader = ASTEROID_SHADER
		var source_material: Material = source.material
		var texture: Texture2D = (source_material as BaseMaterial3D).albedo_texture if source_material is BaseMaterial3D else null
		rock_material.set_shader_parameter("use_albedo_texture", texture != null)
		if texture != null: rock_material.set_shader_parameter("albedo_texture", texture)
		var shaded: Material = rock_material
		total += _multimesh("WrackAsteroids_" + String(rock.id), source.mesh as Mesh, transforms, shaded, 700.0)
	return total


func _first_mesh(path: String) -> Dictionary:
	if not ResourceLoader.exists(path): return {}
	var scene := load(path) as PackedScene
	if scene == null: return {}
	var root := scene.instantiate()
	var result := {}
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		result = {"mesh": part.mesh, "material": part.get_active_material(0)}
		break
	root.free()
	return result


func _multimesh(node_name: String, mesh: Mesh, transforms: Array[Transform3D], material: Material, visibility_end: float = 0.0) -> int:
	if transforms.is_empty(): return 0
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in transforms.size():
		multimesh.set_instance_transform(index, transforms[index])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if visibility_end > 0.0: node.visibility_range_end = visibility_end
	node.set_meta("instance_transforms", transforms)
	add_child(node)
	return transforms.size()


func _apply_decay(part: MeshInstance3D, tint: Color, strength: float) -> void:
	for surface in part.mesh.get_surface_count():
		var source := part.get_active_material(surface)
		if source is BaseMaterial3D and (source as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		part.set_surface_override_material(surface, _decay_material_for(source, tint, strength))
		_decay_surfaces += 1


## Ein ShaderMaterial je Quellmaterial, Farbe und Stärke; alle Instanzen teilen es.
func _decay_material_for(source: Material, tint: Color, strength: float) -> ShaderMaterial:
	var key := "%d|%s|%.2f" % [source.get_instance_id() if source != null else 0, tint.to_html(), strength]
	if _decay_materials.has(key): return _decay_materials[key]
	var material := ShaderMaterial.new()
	material.shader = DECAY_SHADER
	var color := tint
	if source is StandardMaterial3D:
		var standard := source as StandardMaterial3D
		color = standard.albedo_color * tint
		if standard.albedo_texture != null:
			material.set_shader_parameter("albedo_texture", standard.albedo_texture)
			material.set_shader_parameter("use_albedo_texture", true)
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("rust_amount", .55 * strength)
	material.set_shader_parameter("soot_amount", .6 * strength)
	material.set_shader_parameter("crack_amount", .5 * strength)
	material.set_shader_parameter("desaturation", .55 * strength)
	_decay_materials[key] = material
	return material


func _place(path: String, node_name: String, at: Vector3, width: float, parent: Node = null) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var scene := load(path) as PackedScene
	if scene == null: return null
	var node: Node3D = scene.instantiate()
	node.name = node_name
	node.scale = Vector3.ONE * width
	node.position = at
	(parent if parent != null else self).add_child(node)
	return node


func _bounds(node: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = node.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


func _label(text: String, at: Vector3, pixel_size: float, floor_label: bool) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.pixel_size = pixel_size
	label.font_size = 36
	label.modulate = Color("c9b9a0")
	label.outline_size = 3
	if floor_label: label.rotation_degrees.x = -90
	add_child(label)
