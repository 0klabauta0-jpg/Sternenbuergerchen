extends Node3D
## Polisar: fuellt die toten, nicht begehbaren Flaechen der aktiven Station
## sparsam mit Technik. Rein visuell: keine Kollision, keine Navigation, kein
## Picking, keine Schatten. Gleichartige Teile teilen ein Mesh (MultiMesh), dazu
## wenige vorhandene Requisiten aus Assets/curated.
## Task: docs/tasks/POLISA_TOTE_RAEUME_2026_12_05.md
const DRUCKTANK := "res://Assets/curated/paket01_requisiten_20261128/drucktank_01.glb"
const GENERATOR := "res://Assets/curated/paket01_requisiten_20261128/generator_01.glb"
## Palette laut STILGUIDE.md
const GRAPHIT := Color("293539")
const PETROL := Color("365c62")
const KNOCHENWEISS := Color("dbcaaa")
const STAHL := Color("7d898b")
const OCKER := Color("e9a43c")
## Technikgehaeuse ueber den gesperrten Innenzonen: Oberkante deutlich ueber dem
## Deck, damit die Flaeche nicht als begehbarer Boden gelesen wird.
const HOUSING_ZONES: PackedStringArray = ["left_inner", "right_inner"]
const HOUSING_TOP := .85
const HOUSING_BOTTOM := -1.6
const HOUSING_INSET := .45
## Leitungsbuendel an der Aussenkante der beiden Dienstgaenge: [Richtung, Abstand].
## Die Spielkamera blickt von +x/+z: westlich verdeckt die 2,8 WE hohe Gangwand
## rund 1,4 WE, deshalb liegt das westliche Buendel weiter draussen.
const PIPE_CORRIDORS := {"administration_corridor": [-1.0, 1.25], "medical_corridor": [1.0, 0.0]}

var _boxes: Dictionary = {}
var _pipes: Dictionary = {}


func build(facts: Dictionary) -> void:
	name = "PolisarDeadSpaceFiller"
	for zone: Dictionary in facts.get("blocked_zones", []):
		if String(zone.id) in HOUSING_ZONES:
			_housing(_rect(zone.rect), String(zone.id))
	for deck: Dictionary in facts.get("decks", []):
		if PIPE_CORRIDORS.has(String(deck.id)):
			var run: Array = PIPE_CORRIDORS[String(deck.id)]
			_pipe_run(_rect(deck.rect), float(run[0]), float(run[1]))
	_commit_boxes()
	_commit_pipes()
	set_meta("filler_metrics", metrics())


func metrics() -> Dictionary:
	var instances := 0
	var draw_nodes := 0
	for node: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if node is MultiMeshInstance3D:
			instances += (node as MultiMeshInstance3D).multimesh.instance_count
			draw_nodes += 1
		elif node is MeshInstance3D:
			instances += 1
			draw_nodes += 1
	return {"instances": instances, "draw_nodes": draw_nodes,
		"collision_nodes": find_children("*", "CollisionObject3D", true, false).size()}


func _rect(values: Array) -> Rect2:
	var a := Vector2(float(values[0]), float(values[1]))
	var b := Vector2(float(values[2]), float(values[3]))
	return Rect2(a.min(b), (b - a).abs())


## Geschlossenes Technikdach: Graphitwanne, drei Petrol-Deckel mit Fugen,
## eine Leitung mit Ockerflanschen auf dem Dach und ein Drucktank.
func _housing(zone: Rect2, id: String) -> void:
	var r := zone.grow(-HOUSING_INSET)
	var center := r.get_center()
	var height := HOUSING_TOP - HOUSING_BOTTOM
	_add_box(GRAPHIT, Vector3(r.size.x, height, r.size.y), Vector3(center.x, HOUSING_BOTTOM + height * .5, center.y))
	var lid_count := 3
	var gap := .35
	var lid_depth := (r.size.y - gap * (lid_count + 1)) / lid_count
	var lid_width := r.size.x - gap * 2.0
	for i in lid_count:
		var z := r.position.y + gap + lid_depth * .5 + i * (lid_depth + gap)
		_add_box(PETROL, Vector3(lid_width, .12, lid_depth), Vector3(center.x, HOUSING_TOP + .06, z))
		if i != 1:
			# Lueftungsschlitze: vier dunkle Leisten quer zur Deckelmitte
			for s in 4:
				var slat_z := z - .75 + s * .5
				_add_box(GRAPHIT, Vector3(lid_width * .45, .05, .2), Vector3(center.x, HOUSING_TOP + .14, slat_z))
	# Wartungsluke auf dem mittleren Deckel
	_add_box(KNOCHENWEISS, Vector3(minf(2.2, lid_width * .4), .06, 1.4), Vector3(center.x, HOUSING_TOP + .15, center.y))
	# Leitung auf der Seite zur Hauptanlage
	var side := 1.0 if id == "left_inner" else -1.0
	var pipe_x := center.x + side * (r.size.x * .5 - .55)
	_add_pipe(Vector3(pipe_x, HOUSING_TOP + .42, r.position.y + .2), Vector3(pipe_x, HOUSING_TOP + .42, r.end.y - .2), .3)
	for t: float in [.18, .5, .82]:
		var z := lerpf(r.position.y, r.end.y, t)
		_add_pipe(Vector3(pipe_x, HOUSING_TOP + .42, z - .14), Vector3(pipe_x, HOUSING_TOP + .42, z + .14), .4, OCKER)
	if id == "left_inner":
		_prop(DRUCKTANK, Vector3(center.x - 1.2, HOUSING_TOP + .12, r.position.y + 4.2), 90.0)
	else:
		_prop(GENERATOR, Vector3(center.x - .3, HOUSING_TOP + .12, r.position.y + 3.0), 90.0)


## Drei Rohre auf Hoehe der Gangbruestung entlang der Aussenkante eines Dienstgangs.
func _pipe_run(corridor: Rect2, outward: float, offset: float) -> void:
	var edge_x := (corridor.end.x if outward > 0.0 else corridor.position.x) + outward * offset
	var z0 := corridor.position.y + .6
	var z1 := corridor.end.y - .6
	var rows := [[.55, .35, .28], [1.15, .35, .22], [.85, .95, .18]]
	for row: Array in rows:
		var x := edge_x + outward * float(row[0])
		var y := float(row[1])
		_add_pipe(Vector3(x, y, z0), Vector3(x, y, z1), float(row[2]))
	var span := z1 - z0
	var brackets := maxi(2, int(span / 8.0))
	for i in brackets + 1:
		var z := lerpf(z0, z1, float(i) / brackets)
		_add_box(GRAPHIT, Vector3(1.5, .14, .3), Vector3(edge_x + outward * .85, .08, z))
		_add_pipe(Vector3(edge_x + outward * .55, .35, z - .1), Vector3(edge_x + outward * .55, .35, z + .1), .36, OCKER)


func _prop(path: String, position_on_station: Vector3, yaw_degrees: float) -> void:
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var prop := packed.instantiate() as Node3D
	prop.name = "Fuell_%s_%d" % [path.get_file().get_basename(), get_child_count()]
	prop.position = position_on_station
	prop.rotation_degrees.y = yaw_degrees
	add_child(prop)
	for mesh: GeometryInstance3D in prop.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_box(color: Color, size: Vector3, position_on_station: Vector3) -> void:
	if not _boxes.has(color): _boxes[color] = []
	_boxes[color].append(Transform3D(Basis.from_scale(size), position_on_station))


func _add_pipe(from: Vector3, to: Vector3, radius: float, color: Color = STAHL) -> void:
	var axis := to - from
	var length := axis.length()
	if length < .01: return
	var up := axis / length
	var side := up.cross(Vector3.FORWARD) if absf(up.dot(Vector3.FORWARD)) < .9 else up.cross(Vector3.RIGHT)
	side = side.normalized()
	var basis := Basis(side, up, side.cross(up).normalized())
	basis = basis * Basis.from_scale(Vector3(radius * 2.0, length, radius * 2.0))
	if not _pipes.has(color): _pipes[color] = []
	_pipes[color].append(Transform3D(basis, (from + to) * .5))


func _commit_boxes() -> void:
	var mesh := BoxMesh.new()
	for color: Color in _boxes:
		_multimesh("Kaesten_" + color.to_html(false), mesh, color, _boxes[color])


func _commit_pipes() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = .5
	mesh.bottom_radius = .5
	mesh.height = 1.0
	mesh.radial_segments = 14
	mesh.rings = 1
	for color: Color in _pipes:
		_multimesh("Rohre_" + color.to_html(false), mesh, color, _pipes[color])


func _multimesh(node_name: String, mesh: Mesh, color: Color, transforms: Array) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .62 if color != OCKER else .5
	material.metallic = .25 if color == STAHL else .08
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	# Pruefkopie: der Headless-Dummy-Renderer liefert keine Instanztransformationen zurueck.
	node.set_meta("instance_transforms", transforms.duplicate())
	node.multimesh = multimesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
