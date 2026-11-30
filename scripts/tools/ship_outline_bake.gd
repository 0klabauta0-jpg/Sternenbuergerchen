extends SceneTree
## Paket O8: backt je Schiff eine Draufsicht als einfarbigen Umriss (weiss auf durchsichtig) aus dem Modell, ohne Bildschirmaufnahme.
## Die Dreiecke des Modells (glb) werden von oben auf die Ebene x/z gelegt (Nase = +Z = oben im Bild) und flach gefuellt.
## Start (kopflos): godot_console.exe --headless --path . -s res://scripts/tools/ship_outline_bake.gd
## Ergebnis: res://Assets/curated/ui_umrisse_20261130/<schiff>.png (die Oberflaeche faerbt sie per self_modulate).
const OUT_DIR := "res://Assets/curated/ui_umrisse_20261130"
const MAX_EDGE := 256
const PAD := 3
const SHIPS := {
	"cutlass_01": "res://Assets/curated/frontier_illustrated_20261101/ships_pass05_astra_ultra/refinement_03/cutlass_01.glb",
	"buccaneer_01": "res://Assets/curated/frontier_illustrated_20261101/ships_pass05_astra_ultra/refinement_03/buccaneer_01.glb",
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var failed := 0
	for ship: String in SHIPS:
		if not _bake(ship, String(SHIPS[ship])):
			failed += 1
	print("OUTLINE_BAKE failed=%d" % failed)
	quit(1 if failed > 0 else 0)


func _bake(ship: String, path: String) -> bool:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error: int = document.append_from_file(ProjectSettings.globalize_path(path), state)
	if error != OK:
		printerr("OUTLINE_BAKE FAIL ", ship, " append_from_file ", error)
		return false
	var triangles: Array[PackedVector2Array] = []
	var meshes: Array = state.get_meshes()
	var nodes: Array = state.get_nodes()
	for index in nodes.size():
		var node: GLTFNode = nodes[index]
		if node.mesh < 0 or node.mesh >= meshes.size():
			continue
		var world: Transform3D = _world_of(nodes, index)
		var importer_mesh: ImporterMesh = (meshes[node.mesh] as GLTFMesh).mesh
		for surface in importer_mesh.get_surface_count():
			var arrays: Array = importer_mesh.get_surface_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var count: int = indices.size() if not indices.is_empty() else vertices.size()
			for i in range(0, count - 2, 3):
				var corner: Array[Vector3] = []
				for k in 3:
					corner.append(world * vertices[indices[i + k] if not indices.is_empty() else i + k])
				# Draufsicht: x nach rechts, Nase (+Z) nach oben.
				triangles.append(PackedVector2Array([Vector2(corner[0].x, -corner[0].z), Vector2(corner[1].x, -corner[1].z), Vector2(corner[2].x, -corner[2].z)]))
	if triangles.is_empty():
		printerr("OUTLINE_BAKE FAIL ", ship, " keine Dreiecke")
		return false
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for tri in triangles:
		for point in tri:
			low = low.min(point)
			high = high.max(point)
	var extent: Vector2 = high - low
	var scale: float = float(MAX_EDGE - 2 * PAD) / maxf(extent.x, extent.y)
	var width: int = int(ceil(extent.x * scale)) + 2 * PAD
	var height: int = int(ceil(extent.y * scale)) + 2 * PAD
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	for tri in triangles:
		_fill(image, (tri[0] - low) * scale + Vector2(PAD, PAD), (tri[1] - low) * scale + Vector2(PAD, PAD), (tri[2] - low) * scale + Vector2(PAD, PAD))
	_close_gaps(image)
	var target: String = ProjectSettings.globalize_path("%s/%s.png" % [OUT_DIR, ship])
	var saved: int = image.save_png(target)
	# Kontur: der Rand der Flaeche (1 Pixel breit), getrennt abgelegt, damit Fuellung und Strich getrennte Farben bekommen.
	var contour := Image.create(width, height, false, Image.FORMAT_RGBA8)
	contour.fill(Color(1, 1, 1, 0))
	for y in height:
		for x in width:
			if image.get_pixel(x, y).a < 0.5:
				continue
			var edge := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx: int = x + dx
					var ny: int = y + dy
					if nx < 0 or ny < 0 or nx >= width or ny >= height or image.get_pixel(nx, ny).a < 0.5:
						edge = true
			if edge:
				contour.set_pixel(x, y, Color(1, 1, 1, 1))
	var saved_contour: int = contour.save_png(ProjectSettings.globalize_path("%s/%s_kontur.png" % [OUT_DIR, ship]))
	print("OUTLINE_BAKE ", ship, " ", width, "x", height, " Dreiecke ", triangles.size(), " save=", saved, " kontur=", saved_contour)
	return saved == OK and saved_contour == OK


func _world_of(nodes: Array, index: int) -> Transform3D:
	var result := Transform3D.IDENTITY
	var guard := 0
	var current: int = index
	while current >= 0 and guard < 64:
		var node: GLTFNode = nodes[current]
		result = node.xform * result
		current = node.parent
		guard += 1
	return result


## Flaches Fuellen eines Dreiecks (Schwerpunktkoordinaten ueber die Pixelmitten).
func _fill(image: Image, a: Vector2, b: Vector2, c: Vector2) -> void:
	var min_x: int = maxi(int(floor(minf(a.x, minf(b.x, c.x)))), 0)
	var max_x: int = mini(int(ceil(maxf(a.x, maxf(b.x, c.x)))), image.get_width() - 1)
	var min_y: int = maxi(int(floor(minf(a.y, minf(b.y, c.y)))), 0)
	var max_y: int = mini(int(ceil(maxf(a.y, maxf(b.y, c.y)))), image.get_height() - 1)
	var area: float = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
	if is_zero_approx(area):
		return
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var w0: float = ((b.x - p.x) * (c.y - p.y) - (c.x - p.x) * (b.y - p.y)) / area
			var w1: float = ((c.x - p.x) * (a.y - p.y) - (a.x - p.x) * (c.y - p.y)) / area
			var w2: float = 1.0 - w0 - w1
			var eps := -0.02
			if w0 >= eps and w1 >= eps and w2 >= eps:
				image.set_pixel(x, y, Color(1, 1, 1, 1))


## Einzelne Loecher (Pixel, deren Nachbarn zum grossen Teil gefuellt sind) schliessen.
func _close_gaps(image: Image) -> void:
	var copy: Image = image.duplicate()
	for y in range(1, image.get_height() - 1):
		for x in range(1, image.get_width() - 1):
			if copy.get_pixel(x, y).a > 0.5:
				continue
			var around := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if (dx != 0 or dy != 0) and copy.get_pixel(x + dx, y + dy).a > 0.5:
						around += 1
			if around >= 6:
				image.set_pixel(x, y, Color(1, 1, 1, 1))
