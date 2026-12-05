extends Node3D
## Polisar station presentation for the active Tripo modules and historical
## map revisions. The active support mesh contains only their connections.
## Geometry source: art/polisar_r09_20261114/build_station.py (same layout facts
## as the map tiles). Visual only: no collision, navigation or docking owner.
const FACTS := "res://art/polisar_r09_20261114/layout_compiled.json"
const MODEL := "res://Assets/curated/polisar_r09_20261114/polisar_station.glb"
const FIELD_LAYOUT := "res://art/polisar_r09_20261114/layout_field_compiled.json"
const FIELD_MODEL := "res://Assets/curated/polisar_r09_20261114/polisar_field.glb"
const ADMIN_LAYOUT := "res://art/polisar_r09_20261114/layout_administration_compiled.json"
const ADMIN_MODEL := "res://Assets/curated/polisar_r09_20261114/polisar_administration.glb"
const CLINIC_LAYOUT := "res://art/polisar_r09_20261114/layout_clinic_compiled.json"
const CLINIC_MODEL := "res://Assets/curated/polisar_r09_20261114/polisar_clinic.glb"
const AXIS_SOLAR_MODEL := "res://Assets/curated/polisar_r09_20261114/polisar_solar_space.glb"
const AXIS_TANK_MODEL := "res://art/tripo_models_20261124/basis_treibstofftank_01.glb"
const TRIPO_PADS := "res://Assets/curated/polisar_r09_20261114/polisar_pads_tripo.glb"
const ORIGINAL_LOBBY := "res://Assets/curated/polisar_r09_20261114/polisar_lobby_tripo.glb"
const CANDIDATE_LOBBY_SUPPORT := "res://Assets/curated/polisar_r09_20261114/polisar_lobby_support.glb"
const SHOP_LAYOUT := "res://art/polisar_r09_20261114/layout_shops_compiled.json"
const SHOP_MODEL := "res://Assets/curated/polisar_r09_20261114/polisar_shops.glb"
const SHOP_EXTRA_LAYOUT := "res://art/polisar_r09_20261114/layout_shops_extra_compiled.json"
const TRIPO_CONNECTIONS := "res://Assets/curated/polisar_r09_20261114/polisar_tripo_connections.glb"
const TRIPO_PRODUCTION_LAYOUT := "res://art/polisar_r09_20261114/layout_tripo_production_compiled.json"
const DEAD_SPACE_FILLER = preload("res://scripts/terrain/polisa_station_dead_space_filler.gd")
const FIGURE = preload("res://scripts/terrain/personnel_figure_builder.gd")
const SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const ARMOR = preload("res://scripts/terrain/personnel_armor_visual.gd")
const PERSON = preload("res://Assets/curated/frontier_illustrated_20261101/citizens_pass02/operator.glb")
const HULL := "d8dad0"
const STEEL := "7d898b"
const CYAN := "7fe0dc"
## 01.12.2026: Die zwei Speichenraeder (Ring_Links/Ring_Rechts) und die Heckbloecke weichen dem Tripo-Ring und den neuen Raeumen.
const HIDDEN_NODES: PackedStringArray = ["Daecher", "Ring_Links", "Ring_Rechts", "Heck_Dekoration"]
const ROOM_DIR := "res://Assets/curated/polisa_raeume_20261201/"
const RING_FILE := "ring.glb"
const SERVICE_CORRIDOR := "res://Assets/curated/polisa_raeume_20261201/gang_begehbar.glb"
const SERVICE_CORRIDOR_LENGTH := 12.0
## The normalized Tripo export rests on y = 0. Its center plane is at y = 0.0452.
const RING_LOCAL_MID_Y := 0.0452
## Raeume am Heck (hinter den Laeden, Tuer nach vorn zur Station): Verwaltung groesser und prunkvoller als die Laeden.
const REAR_ROOMS: Array[Dictionary] = [
	{"id": "administration", "file": "verwaltung.glb", "center": Vector2(-14, -34), "width": 28.0, "title": "VERWALTUNG"},
	{"id": "medical", "file": "krankenstation.glb", "center": Vector2(20, -32), "width": 20.0, "title": "KRANKENSTATION"}]
@export var field_layout := false
@export var administration_layout := false
@export var clinic_layout := false
@export var original_axis_equipment := false
@export var tripo_small_pads := false
@export var original_lobby := false
@export var lobby_candidate_support := false
@export var shop_layout := false
@export var shops_extra_layout := false
## The production assembly owns the deck, pad and axle visuals as one authored scene.
@export var production_assembly: PackedScene
@export var production_lobby: PackedScene
@export_file("*.json") var production_layout_facts := TRIPO_PRODUCTION_LAYOUT
## Sparsame Technikfuellung der toten, nicht begehbaren Flaechen (nur visuell).
@export var dead_space_filler := false
var _showcase_count := 0

func _ready() -> void:
	if get_child_count() > 0: return
	name = "PolisarR09Visual"
	var facts_path := FACTS
	var model_path := MODEL
	var production := production_assembly != null or production_lobby != null
	if production:
		if production_assembly == null or production_lobby == null:
			push_error("Polisar requires both the production assembly and the measured lobby")
			return
		facts_path = production_layout_facts
	elif shops_extra_layout:
		facts_path = SHOP_EXTRA_LAYOUT
		model_path = TRIPO_CONNECTIONS
	elif shop_layout:
		facts_path = SHOP_LAYOUT
		model_path = SHOP_MODEL
	elif clinic_layout:
		facts_path = CLINIC_LAYOUT
		model_path = CLINIC_MODEL
	elif administration_layout:
		facts_path = ADMIN_LAYOUT
		model_path = ADMIN_MODEL
	elif field_layout:
		facts_path = FIELD_LAYOUT
		model_path = FIELD_MODEL
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(facts_path))
	var connected_layout := facts.has("network_modules")
	var scene: PackedScene = production_assembly if production else load(model_path)
	if scene == null: return
	var model: Node3D = scene.instantiate()
	model.name = "PolisarModel"
	add_child(model)
	if clinic_layout and not connected_layout: _build_service_corridors(model, facts.decks)
	var axis_replacements := _build_original_axis_equipment(facts.engineering, not production) if original_axis_equipment else PackedStringArray()
	if production:
		var room: Node3D = production_lobby.instantiate()
		var lobby: Dictionary = facts.production_lobby
		room.name = "PolisarTripoProductionLobby"
		room.position = Vector3(float(lobby.center[0]), float(lobby.floor_height), float(lobby.center[1]))
		model.add_child(room)
	else:
		if clinic_layout and tripo_small_pads:
			_build_tripo_pads(model)
		if clinic_layout and original_lobby:
			_build_original_lobby(model)
	if production and dead_space_filler:
		var filler := DEAD_SPACE_FILLER.new()
		filler.build(facts)
		add_child(filler)
	var triangles := 0
	var mesh_nodes := 0
	var panel_materials: Dictionary = {}
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if String(part.name) in HIDDEN_NODES or String(part.name) in axis_replacements:
			part.visible = false
		if not part.visible: continue
		if production:
			_apply_production_panel_material(part, model.get_path_to(part).get_name(0), panel_materials)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_nodes += 1
		for surface in range(part.mesh.get_surface_count()):
			triangles += part.mesh.surface_get_array_index_len(surface) / 3
	set_meta("station_deck_owns_flat_ground", true) # Live, successfully built deck; root view owns cap/raster policy.
	var shops: Dictionary = facts.get("shop_modules", {})
	for room: Dictionary in facts.rooms:
		if shops.has(room.id):
			_build_original_shop(shops[room.id], connected_layout)
		else:
			_label_room(room)
	for item: Dictionary in facts.furniture:
		if String(item.kind) == "armor": _build_showcase(item)
	for pad: Dictionary in facts.pads:
		var c := Vector2(float(pad.center[0]), float(pad.center[1]))
		var depth := float(pad.size[1])
		var text_size := .022 if String(pad["class"]) == "S" else (.034 if String(pad["class"]) == "M" else .05)
		var number := String(pad.number) + " " + String(pad["class"])
		if connected_layout:
			var marker_depth := -.15 if String(pad.number) in ["04", "05"] else .25
			_label(number, Vector3(c.x, .16, c.y + depth * marker_depth), maxf(text_size * 1.65, .05), true, false)
		else:
			_label(number, Vector3(c.x, .05, c.y - depth * .5 + .95), text_size, true, false)
	var engineering: Dictionary = facts.engineering
	if not shops_extra_layout and not production:
		_build_legacy_dressing(facts)
	_build_kit_parts(engineering, facts, not production)
	set_meta("polisa_visual_metrics", {"static_triangles": triangles, "static_mesh_nodes": mesh_nodes, "primitive_boxes": 0,
		"showcase_rigs": _showcase_count, "collision_nodes": 0, "dynamic_lights": 0, "layout_sha256": facts.layout_sha256})


func _apply_production_panel_material(mesh: MeshInstance3D, module_name: StringName, materials: Dictionary) -> void:
	var label := String(module_name)
	var tint: Color
	if label.begins_with("Deck_"):
		tint = Color("b8c2c8")
	elif label.begins_with("Tripo_polisa_pad_"):
		tint = Color("d0d5d8")
	elif label.begins_with("Axle_") or label.begins_with("RingLink_") or label.begins_with("TankLink_") or label.begins_with("DeckSaddle_"):
		tint = Color("8c9da5")
	else:
		return
	for surface in mesh.mesh.get_surface_count():
		var source := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
		if source == null:
			continue
		# Every instance of this imported surface shares the same non-emissive finish.
		if not materials.has(source):
			var panel := source.duplicate() as StandardMaterial3D
			panel.albedo_color *= tint
			panel.metallic_specular = .14
			panel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			materials[source] = panel
		mesh.set_surface_override_material(surface, materials[source])

func _build_service_corridors(model: Node3D, decks: Array) -> void:
	var corridor_scene := load(SERVICE_CORRIDOR) as PackedScene
	if corridor_scene == null: return
	for deck: Dictionary in decks:
		var id := String(deck.id)
		if id not in ["administration_corridor", "medical_corridor"]: continue
		var rect: Array = deck.rect
		var width_center := (float(rect[0]) + float(rect[2])) * 0.5
		var start := float(rect[1])
		var length := float(rect[3]) - start
		var segment_count := ceili(length / SERVICE_CORRIDOR_LENGTH)
		var segment_length := length / segment_count
		for index in segment_count:
			var segment := corridor_scene.instantiate() as Node3D
			segment.name = "%s_%d" % [id, index + 1]
			segment.position = Vector3(width_center, 0.045, start + (index + 0.5) * segment_length)
			segment.scale.z = segment_length / SERVICE_CORRIDOR_LENGTH
			model.add_child(segment)


func _build_tripo_pads(model: Node3D) -> void:
	var previous := model.get_node_or_null("Pads") as MeshInstance3D
	var packed := load(TRIPO_PADS) as PackedScene
	if packed == null:
		return
	var pads := packed.instantiate() as Node3D
	if pads == null:
		return
	pads.name = "PolisarTripoPads"
	model.add_child(pads)
	if previous != null:
		previous.visible = false


func _build_original_lobby(model: Node3D) -> void:
	var lobby: PackedScene = load(ORIGINAL_LOBBY)
	if lobby == null:
		return
	if lobby_candidate_support:
		var existing := model.get_node_or_null("Struktur_Innenbereich") as MeshInstance3D
		var support: PackedScene = load(CANDIDATE_LOBBY_SUPPORT)
		if support == null or existing == null:
			return
		var replacement: Node3D = support.instantiate()
		replacement.name = "PolisarLobbyCandidateSupport"
		model.add_child(replacement)
		existing.visible = false
	var room: Node3D = lobby.instantiate()
	room.name = "PolisarOriginalLobby"
	model.add_child(room)

## Tripo-Bausatz (Ring, Verwaltung, Krankenstation): normierte Modelle (Breite 1), unten bei y = 0; hier auf Kartenmass skaliert.
func _build_kit_parts(engineering: Dictionary, facts: Dictionary, add_mounts: bool) -> void:
	var ring_count := _build_axle_rings(engineering, add_mounts)
	var placed := 0
	for entry: Dictionary in REAR_ROOMS:
		var open_room: Dictionary = facts.get(entry.id, {})
		if not open_room.is_empty():
			if _build_open_room(entry, open_room, facts.has("network_modules")): placed += 1
			continue
		var room := _place_kit_model(String(entry.file), "PolisaRoom_" + String(entry.id), entry.center, float(entry.width))
		if room == null: continue
		placed += 1
		_label(String(entry.title), Vector3(entry.center.x, 6.6, entry.center.y + float(entry.width) * .4), .06, false, false)
	set_meta("polisa_kit_parts", {"ring": ring_count > 0, "rear_rooms": placed})

func _build_open_room(entry: Dictionary, layout: Dictionary, connected_layout: bool) -> bool:
	var dimensions := float(layout.scale)
	var center := Vector2(float(layout.center[0]), float(layout.center[1]))
	var filename := String(layout.get("file", String(entry.file).get_basename() + "_begehbar.glb"))
	var room := _place_kit_model(filename, "PolisaRoom_" + String(entry.id), center, dimensions)
	if room == null: return false
	room.position.y = float(layout.floor_offset)
	room.scale.x = float(layout.get("width_scale", dimensions))
	var doorway := Vector2(float(layout.door[0]), float(layout.door[1]))
	if not shops_extra_layout:
		var half_width := float(layout.door_width) * 0.5
		var clear_height := float(layout.door_height)
		var frame := SurfaceTool.new()
		frame.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in [-1.0, 1.0]:
			_box(frame, Vector3(.20, clear_height, .47), Vector3(doorway.x + side * (half_width + .10), clear_height * .5, doorway.y))
		_box(frame, Vector3(half_width * 2.0 + .40, .22, .47), Vector3(doorway.x, clear_height + .11, doorway.y))
		_commit(frame, "AdministrationDoorFrame" if entry.id == "administration" else "MedicalDoorFrame", HULL, false)
	var room_title_size := float(layout.get("entry_label_size", .058 if connected_layout else .030))
	_label(String(entry.title), Vector3(doorway.x, 5.0, doorway.y + 1.25), room_title_size, false, false)
	if entry.id == "administration":
		_label("Datenterminal", Vector3(float(layout.terminal_model[0]), 5.3, float(layout.terminal_model[1])), .034, false, true)
	else:
		var details: Dictionary = layout.get("treatment_label", {})
		var treatment: Array = details.get("position", layout.bed_model)
		var label_height := float(details.get("height", 5.3))
		var label_size := float(details.get("pixel_size", .034))
		_label("Behandlungsplatz", Vector3(float(treatment[0]), label_height, float(treatment[1])), label_size, false, true)
	return true

func _build_original_axis_equipment(engineering: Dictionary, add_mounts: bool) -> PackedStringArray:
	var replacements := PackedStringArray()
	var axle_y := float(engineering.axle_y)
	var axle_z := float(engineering.axle_z)
	var axle_radius := float(engineering.axle_radius)
	var hinge_radius := axle_radius * 0.8
	var solar_count := 0
	for wing: Dictionary in engineering.solar_wings:
		var offset := float(wing.center[1]) - axle_z
		var side := signf(offset)
		var span := absf(offset) + 0.5 * float(wing.size[1]) - hinge_radius
		var hinge := Vector3(float(wing.center[0]), axle_y, axle_z + side * hinge_radius)
		var solar := _place_station_model(AXIS_SOLAR_MODEL, "PolisaOriginalSolar_" + String(wing.id), hinge, span)
		if solar == null: continue
		# The exported pivot is at the round inboard hinge. Local +X runs down the spar.
		solar.rotation_degrees.y = -side * 90.0
		solar_count += 1
	if solar_count > 0:
		replacements.append("Solarfluegel_Links")

	var rows: Dictionary = {}
	for tank: Dictionary in engineering.fuel_tanks:
		var row: Array = rows.get_or_add(float(tank.center[1]), [])
		row.append(tank)
	var mounts := SurfaceTool.new()
	mounts.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tank_count := 0
	for z: float in rows:
		var row: Array = rows[z]
		var x := 0.0
		for tank: Dictionary in row:
			x += float(tank.center[0])
		x /= row.size()
		var width := float(row[0].length)
		var deck := axle_y - float(row[0].radius)
		var bay := _place_station_model(AXIS_TANK_MODEL, "PolisaOriginalTankBay_%d" % tank_count, Vector3(x, deck, z), width)
		if bay == null: continue
		bay.rotation_degrees.y = 180.0 if z < axle_z else 0.0
		if add_mounts:
			var bracket_width := width * 0.66
			var side := signf(z - axle_z)
			var footing := axle_z + side * axle_radius * 0.65
			_box(mounts, Vector3(bracket_width, 0.55, absf(z - footing) + 0.6), Vector3(x, deck - 0.26, (z + footing) * 0.5))
			_box(mounts, Vector3(bracket_width * 0.62, axle_y - axle_radius * 0.45 - deck, 1.1),
				Vector3(x, (axle_y - axle_radius * 0.45 + deck) * 0.5, footing))
		tank_count += 1
	if tank_count > 0:
		if add_mounts:
			_commit(mounts, "PolisaOriginalTankMounts", STEEL, false)
		replacements.append("Treibstofftanks_Rechts")
	return replacements

func _build_axle_rings(engineering: Dictionary, add_mounts: bool) -> int:
	var diameter := float(engineering.ring_radius) * 2.0
	var axle_y := float(engineering.axle_y)
	var axle_z := float(engineering.axle_z)
	var mounts := SurfaceTool.new()
	mounts.begin(Mesh.PRIMITIVE_TRIANGLES)
	var placed := 0
	for value: float in engineering.ring_x:
		var ring_name := "PolisaKitRing" if value < 0.0 else "PolisaKitRingRight"
		var ring := _place_kit_model(RING_FILE, ring_name, Vector2(value, axle_z), diameter)
		if ring == null: continue
		# The shaft runs along X. Rotate the flat XZ ring into the YZ plane
		# and center its thickness on the bearing in the Blender model.
		ring.rotation_degrees.z = 90.0
		ring.position += Vector3(RING_LOCAL_MID_Y * diameter, axle_y, 0.0)
		placed += 1
		if not add_mounts:
			continue
		var bearing := Vector3(value, axle_y, axle_z)
		# Meet the four short inner arms in the Tripo mesh and carry them to the hub.
		for rise: float in [-1.0, 1.0]:
			for depth: float in [-1.0, 1.0]:
				var end := Vector3(0.0, rise * 0.176, depth * 0.190) * diameter
				var strut := BoxMesh.new()
				strut.size = Vector3(1.0, 1.2, end.length())
				mounts.append_from(strut, 0, Transform3D(Basis.looking_at(end), bearing + end * 0.5))
	if placed > 0 and add_mounts:
		_commit(mounts, "PolisaRingMounts", STEEL, false)
	return placed

func _place_kit_model(file: String, node_name: String, center: Vector2, width: float) -> Node3D:
	return _place_station_model(ROOM_DIR + file, node_name, Vector3(center.x, 0.0, center.y), width)

func _place_station_model(path: String, node_name: String, position_on_station: Vector3, width: float) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var scene := load(path) as PackedScene
	if scene == null: return null
	var node: Node3D = scene.instantiate()
	node.name = node_name
	node.scale = Vector3.ONE * width
	node.position = position_on_station
	add_child(node)
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _build_original_shop(shop: Dictionary, connected_layout: bool) -> void:
	var center := Vector2(float(shop.center[0]), float(shop.center[1]))
	var module := _place_kit_model(String(shop.file), "PolisaOriginalShop_" + String(shop.id), center, 1.0)
	if module == null: return
	var yaw := float(shop.get("yaw", 0))
	module.rotation_degrees.y = yaw
	var sign := Vector3(float(shop.door[0]), 3.95, float(shop.door[1])) + Vector3.BACK.rotated(Vector3.UP, deg_to_rad(yaw)) * 0.1
	var sign_size := .022 if String(shop.title).length() > 14 else .029
	if connected_layout:
		sign.y += .50
		sign_size *= 1.9
	_label(String(shop.title), sign, sign_size, false, false, yaw)

func _label_room(room: Dictionary) -> void:
	var r: Array = room.rect
	var c := Vector2((float(r[0]) + float(r[2])) * .5, (float(r[1]) + float(r[3])) * .5)
	var depth := float(r[3]) - float(r[1])
	_label(String(room.title), Vector3(c.x, .06, c.y + depth * .34), .028, true, false)
	# Small upright title on the sign bar of the rear wall, never a front billboard wall.
	if String(room.door_side) == "front" and String(room.id) != "armor":
		_label(String(room.title), Vector3(c.x, 3.02, float(r[1]) + .66), .02, false, false)

func _build_showcase(item: Dictionary) -> void:
	var r: Array = item.rect
	var c := Vector2((float(r[0]) + float(r[2])) * .5, (float(r[1]) + float(r[3])) * .5)
	var model: Node3D = FIGURE.build_figure(String(item.armor), true, SCALE.UNITS_PER_METER) if field_layout else PERSON.instantiate()
	if model == null: return
	model.name = "Showcase_" + String(item.armor)
	model.position = Vector3(c.x, float(item.height) + .08, c.y)
	add_child(model)
	if not field_layout: ARMOR.apply_to_model(model, String(item.armor))
	for player: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		player.play("idle"); player.advance(0); player.pause()
	model.process_mode = Node.PROCESS_MODE_DISABLED
	_showcase_count += 1
	_label({"light": "LEICHT", "medium": "MITTEL", "heavy": "SCHWER"}[String(item.armor)], Vector3(c.x, 3.2, c.y - .3), .021, false, true)

func _build_legacy_dressing(facts: Dictionary) -> void:
	var engineering: Dictionary = facts.engineering
	for port: Dictionary in engineering.outer_ports:
		_label(String(port.label), Vector3(float(port.center[0]), float(engineering.axle_y) + 5.4, float(port.center[1]) + 2.0), .075, false, true)
	for block: Dictionary in facts.rear_decoration:
		if String(block.kind) == "sign":
			var r: Array = block.rect
			_label(String(facts.display_name), Vector3((float(r[0]) + float(r[2])) * .5 - 1.2, float(block.height) - 1.2, float(r[3]) + .46), .085, false, false)
	_build_space_extent(facts)


func _build_space_extent(facts: Dictionary) -> void:
	# A visual perimeter of the declared map extent, not extra navigable tiles.
	var o := Vector2(float(facts.origin_plane[0]), float(facts.origin_plane[1]))
	var r: Array = facts.space_bounds
	var lo := Vector2(float(r[0]), float(r[1])) - o
	var hi := Vector2(float(r[2]), float(r[3])) - o
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: float in [lo.y, hi.y]: _box(frame, Vector3(hi.x - lo.x, .03, 1.2), Vector3((lo.x + hi.x) * .5, -.25, z))
	for x: float in [lo.x, hi.x]: _box(frame, Vector3(1.2, .03, hi.y - lo.y), Vector3(x, -.25, (lo.y + hi.y) * .5))
	_commit(frame, "PolisarMapExtent", CYAN, true)
	var stars := SurfaceTool.new()
	stars.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(110):
		var x := lo.x + 4 + fposmod(float(index * 73), hi.x - lo.x - 8)
		var z := lo.y + 4 + fposmod(float(index * 97), hi.y - lo.y - 8)
		var size := .12 if index % 5 else .24
		_box(stars, Vector3(size, .025, size), Vector3(x, -18, z))
	_commit(stars, "PolisarStars", STEEL, false)
	_label(String(facts.display_name) + " ORBIT / 512 x 256", Vector3(0, .02, hi.y + 20), .16, true, false)

func _box(surface: SurfaceTool, size: Vector3, position: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	surface.append_from(mesh, 0, Transform3D(Basis.IDENTITY, position))

func _commit(surface: SurfaceTool, node_name: String, color: String, glow: bool) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.roughness = .78
	if glow:
		material.emission_enabled = true
		material.emission = Color(color)
		material.emission_energy_multiplier = .42
	var part := MeshInstance3D.new()
	part.name = node_name
	part.mesh = surface.commit()
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)

func _label(text: String, position: Vector3, pixel_size: float, floor_label: bool = false, billboard: bool = true, yaw_degrees: float = 0.0) -> void:
	var label := Label3D.new()
	label.text = text; label.position = position; label.pixel_size = pixel_size; label.font_size = 36
	label.modulate = Color(HULL); label.outline_size = 3
	label.no_depth_test = not floor_label and billboard
	if floor_label: label.rotation_degrees.x = -90
	elif billboard: label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.rotation_degrees.y = yaw_degrees
	add_child(label)
