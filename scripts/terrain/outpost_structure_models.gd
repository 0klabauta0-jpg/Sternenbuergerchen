extends RefCounted
## Gebaeudemodelle der kleinen Aussenposten (Daten: data/visual/outpost_structure_models.json). Dieses Skript zeichnet nur
## (kein Kollisionskoerper). Die Sperre fuer Weg und Sicht (Eintraege mit blocks_movement) setzt outpost_structure_blocking.gd
## beim Laden des Einsatzes. Die Einsatzansicht ruft build() nach dem Kartenaufbau.
const CONFIG_PATH: String = "res://data/visual/outpost_structure_models.json"
const NODE_NAME: String = "OutpostStructureModels"
const PAD_SCRIPT: GDScript = preload("res://scripts/terrain/frontier_outpost_pad.gd")
const DUST: GDScript = preload("res://scripts/terrain/frontier_model_dust.gd")
const FIELD_SCALE := preload("res://scripts/terrain/field_asset_scale.gd")


static func load_config() -> Dictionary:
	if not FileAccess.file_exists(CONFIG_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	return Dictionary(parsed) if parsed is Dictionary else {}


## One authored projection for the rendered model and its registry footprint.
static func entries_for_map(map_data) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var config := load_config()
	if map_data == null or not bool(config.get("enabled", true)):
		return result
	var presentation: Dictionary = map_data.get_place_presentation()
	var overrides: Dictionary = presentation.get("outpost_field_sites", {})
	# Vorgaengerrevision fuer alte Checkpoints (field_scale_checkpoint_map.gd): Altmass wie damals.
	var legacy_revision: bool = bool(presentation.get("outpost_legacy_scale", false))
	var marker_ids: PackedStringArray = map_data.get_marker_ids()
	for source: Dictionary in config.get("entries", []):
		if source.get("map_name") != map_data.get_map_name() or not marker_ids.has(source.get("marker_id", "")):
			continue
		var resolved := source.duplicate(true)
		resolved.merge(overrides.get(source.id, {}), true)
		for extra: Dictionary in resolved.get("extras", []):
			extra.merge(overrides.get(extra.id, {}), true)
		# Restplan Teil 2: die Karten tragen keinen Wert mehr; der Katalog in Metern gilt (world_scale).
		for part: Dictionary in [resolved] + Array(resolved.get("extras", [])):
			if part.has("metres_per_unit") and not part.has("scale"):
				var metres := float(part.metres_per_unit)
				part["scale"] = FIELD_SCALE.legacy_scale(metres) if legacy_revision else FIELD_SCALE.world_scale(metres)
		result.append(resolved)
	return result


## Weltfaktor eines Eintrags (Gebaeude oder Zusatzmodell): Katalogmeter x UNITS_PER_METER (field_asset_scale.gd).
## Ein scale aus place_presentation.outpost_field_sites einer alten Karte ist Altbestand und gewinnt.
static func world_scale(entry: Dictionary) -> float:
	if entry.has("scale"):
		return float(entry.get("scale", 1.0))
	return FIELD_SCALE.world_scale(float(entry.get("metres_per_unit", 1.0)))


## Tiefste Gelaendehoehe unter der (gedrehten) Grundflaeche, 3 x 3 Proben. half = halbe Breite/Tiefe in Einheiten.
static func lowest_ground(view: Node, center: Vector3, rotation_y: float, half: Vector2) -> float:
	var low: float = INF
	var basis := Basis(Vector3.UP, rotation_y)
	for ix in range(3):
		for iz in range(3):
			var local := Vector3(lerpf(-half.x, half.x, ix / 2.0), 0.0, lerpf(-half.y, half.y, iz / 2.0))
			var world: Vector2 = view.call("_position_3d_to_world", center + basis * local)
			low = minf(low, float(view.call("_get_world_surface_y", world)))
	return 0.0 if low == INF else low


## Setzt den Halter so, dass die echte Unterkante des Modells (tiefster Mesh-Punkt, aus den Mesh-AABBs mit ihren
## Transformen bis zum Halter, nach der Skalierung) genau auf der Gelaendehoehe ground liegt. Keine Annahme ueber den Ursprung.
static func _seat_on_ground(holder: Node3D, center: Vector3, ground: float) -> void:
	var low := INF
	for n in holder.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		var t := Transform3D.IDENTITY
		var node: Node = m
		while node != null and node != holder:
			if node is Node3D:
				t = (node as Node3D).transform * t
			node = node.get_parent()
		low = minf(low, (t * m.get_aabb()).position.y)
	if low == INF:
		low = 0.0
	holder.position = Vector3(center.x, ground - holder.scale.y * low, center.z)


## Grafik S1: Staub-Material auf das Modell (nur wenn der Schalter an ist; sonst unveraendert). Boden = tiefste Stelle des Modells,
## dort sitzt es auf dem Gelaende. dust_base_y_model (Eintrag) ueberstimmt (Modell-Einheiten).
static func _apply_dust(view: Node, visual: Node3D, entry: Dictionary, strength_from: Dictionary) -> void:
	var block: Dictionary = DUST.load_block()
	if not DUST.is_enabled(block):
		return
	var opts: Dictionary = DUST.options_for(block, "outpost", DUST.dust_color_for(view.get("_frontier_art_profile")), strength_from)
	if entry.has("dust_base_y_model"):
		opts["ground_y_model"] = float(entry.get("dust_base_y_model", 0.0))
	DUST.apply_to_model(visual, opts)


## Haengt je passendem Eintrag (Kartenname + Marke vorhanden) genau ein Gebaeude in parent. Gibt den Wurzelknoten zurueck oder null.
static func build(view: Node, parent: Node, map_data) -> Node3D:
	if map_data == null or parent == null:
		return null
	var root: Node3D = null
	for entry: Dictionary in entries_for_map(map_data):
		var scene := load(String(entry.get("model", ""))) as PackedScene
		if scene == null:
			push_warning("Aussenposten-Modell laedt nicht: %s" % String(entry.get("model", "")))
			continue
		var visual := scene.instantiate() as Node3D
		if visual == null:
			continue
		var scale_factor: float = world_scale(entry)
		var marker_world: Vector2 = map_data.call("get_marker_position", String(entry.get("marker_id", "")))
		var marker_3d: Vector3 = view.call("_world_to_3d_position", marker_world, 0.0)
		var offset: Array = entry.get("offset", [0.0, 0.0])
		var rotation_y: float = deg_to_rad(float(entry.get("rotation_y_deg", 0.0)))
		var center := Vector3(marker_3d.x + float(offset[0]), 0.0, marker_3d.z + float(offset[1]))
		var footprint: Array = entry.get("footprint_m", [0.0, 0.0])
		var half := Vector2(float(footprint[0]), float(footprint[1])) * 0.5 * scale_factor
		var ground: float = lowest_ground(view, center, rotation_y, half)
		var holder := Node3D.new()
		holder.name = String(entry.get("id", "model"))
		holder.set_meta("outpost_structure_id", String(entry.get("id", "model")))
		holder.rotation.y = rotation_y
		holder.scale = Vector3(scale_factor, scale_factor * float(entry.get("scale_y_factor", 1.0)), scale_factor)
		holder.add_child(visual)
		_apply_dust(view, visual, entry, entry)
		_seat_on_ground(holder, center, ground)
		if root == null:
			root = Node3D.new()
			root.name = NODE_NAME
			parent.add_child(root)
		root.add_child(holder)
		for extra: Dictionary in entry.get("extras", []):
			if not bool(extra.get("dressed_by_map", false)):
				_build_extra(view, root, marker_3d, extra)
	return root


## Frachtaufzug (Modell) und Landepad (Pad-Darstellung der Heimatbasis, flach auf Gelaendehoehe) am Haendler-Platz.
static func _build_extra(view: Node, root: Node3D, marker_3d: Vector3, extra: Dictionary) -> void:
	var offset: Array = extra.get("offset", [0.0, 0.0])
	var center := Vector3(marker_3d.x + float(offset[0]), 0.0, marker_3d.z + float(offset[1]))
	var rotation_y: float = deg_to_rad(float(extra.get("rotation_y_deg", 0.0)))
	var holder: Node3D = null
	if String(extra.get("kind", "")) == "pad":
		var size_array: Array = extra.get("size", [3.4, 4.2])
		var size := Vector2(float(size_array[0]), float(size_array[1]))
		holder = PAD_SCRIPT.new()
		holder.call("build", Vector2(center.x, center.z), size, String(extra.get("designation", "PAD 01")))
		var deck_top: float = float(extra.get("deck_top", 0.03))
		holder.scale.y = deck_top / float(PAD_SCRIPT.DECK_HEIGHT)
		var ground: float = float(view.call("_get_world_surface_y", view.call("_position_3d_to_world", center)))
		holder.position.y = ground - 0.02
		holder.rotation.y = rotation_y
		holder.call("use_raised_deck_shadows")
	else:
		var scene := load(String(extra.get("model", ""))) as PackedScene
		var visual: Node3D = scene.instantiate() as Node3D if scene != null else null
		if visual == null:
			push_warning("Aussenposten-Zusatzmodell laedt nicht: %s" % String(extra.get("model", "")))
			return
		var scale_factor: float = world_scale(extra)
		var footprint: Array = extra.get("footprint_m", [0.0, 0.0])
		var ground: float = lowest_ground(view, center, rotation_y, Vector2(float(footprint[0]), float(footprint[1])) * 0.5 * scale_factor)
		holder = Node3D.new()
		holder.rotation.y = rotation_y
		holder.scale = Vector3(scale_factor, scale_factor * float(extra.get("scale_y_factor", 1.0)), scale_factor)
		holder.add_child(visual)
		_apply_dust(view, visual, extra, extra)
		_seat_on_ground(holder, center, ground)
	holder.name = String(extra.get("id", "extra"))
	holder.set_meta("outpost_extra_id", String(extra.get("id", "extra")))
	holder.set_meta("outpost_extra_kind", String(extra.get("kind", "model")))
	root.add_child(holder)
