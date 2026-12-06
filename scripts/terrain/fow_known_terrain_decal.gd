extends RefCounted

## Nebel „bekanntes Gelände“ als Projektion von oben (Task NEBEL_DECAL_2026_12_06).
##
## Statt einer Sechseckplatte je Feld (MultiMesh auf Landschaftshöhe) liegt ein einziges Decal über der ganzen Karte. Es dunkelt
## alles darunter gleichmäßig ab, auch Felsmodelle, die durch die alte Platte ragten. Die Sichtmaske ist eine kleine Textur mit
## genau einem Texel je Hexfeld in axialen Koordinaten (q, r). Das Decal bekommt dafür eine schräge Basis: Texelspalte = q-Achse,
## Texelzeile = r-Achse. So trifft jede Texelmitte genau die Feldmitte. Die lineare Filterung gibt an der Sichtgrenze eine weiche
## Kante von etwa einer Feldbreite.
##
## Besitz: Nur Darstellung. Die Wahrheit über sichtbare Felder bleibt beim Gameplay-Nebel (fog_of_war_system.gd); die Ansicht reicht
## nur die Gitter der sichtbaren Felder durch. Die Maske wird nur bei Sichtänderung über ein Dirty-Flag beschrieben, nie pro Frame,
## und beim Zoomen oder Schwenken nicht neu gebaut, weil sie die ganze Karte abdeckt.

const HEX_GRID_SCRIPT: GDScript = preload("res://scripts/terrain/hex_grid.gd")
const DECAL_NAME: String = "FoWKnownTerrainDecal"
## Alpha der Maske: 255 = bekannt (abgedunkelt), 0 = sichtbar oder kein Kartenfeld.
const MASK_KNOWN: float = 1.0
const MASK_CLEAR: float = 0.0

var decal: Decal = null
var image: Image = null
var texture: ImageTexture = null
var context_key: String = ""
var axial_origin: Vector2i = Vector2i.ZERO
var mask_size: Vector2i = Vector2i.ZERO
## Je Texel 1, wenn dort ein Kartenfeld liegt. Index = y * Breite + x.
var tile_present: PackedByteArray = PackedByteArray()
var tile_count: int = 0
## Gitter, die zuletzt als sichtbar in die Maske geschrieben wurden.
var written_visible: Dictionary = {}
var dirty: bool = false
var build_count: int = 0
var write_count: int = 0
var last_changed_texels: int = 0
var last_write_usec: int = 0
var last_build_usec: int = 0


## Maske und Decal-Geometrie für eine Karte vorbereiten. Gleicher Schlüssel = nichts zu tun (auch nach Zoom oder Schwenk).
## Rückgabe true, wenn neu gebaut wurde.
func configure(key: String, tiles: Array, axial_bounds: Rect2i) -> bool:
	if key == context_key and image != null:
		return false
	var started := Time.get_ticks_usec()
	context_key = key
	axial_origin = axial_bounds.position
	mask_size = Vector2i(maxi(axial_bounds.size.x, 1), maxi(axial_bounds.size.y, 1))
	tile_present = PackedByteArray()
	tile_present.resize(mask_size.x * mask_size.y)
	image = Image.create(mask_size.x, mask_size.y, false, Image.FORMAT_LA8)
	image.fill(Color(1.0, 1.0, 1.0, MASK_CLEAR))
	tile_count = 0
	for tile_data in tiles:
		if tile_data == null:
			continue
		var texel: Vector2i = Vector2i(tile_data.grid_position) - axial_origin
		if texel.x < 0 or texel.y < 0 or texel.x >= mask_size.x or texel.y >= mask_size.y:
			continue
		var index: int = texel.y * mask_size.x + texel.x
		if tile_present[index] == 0:
			tile_present[index] = 1
			tile_count += 1
		image.set_pixel(texel.x, texel.y, Color(1.0, 1.0, 1.0, MASK_KNOWN))
	texture = ImageTexture.create_from_image(image)
	written_visible = {}
	dirty = true
	build_count += 1
	last_build_usec = Time.get_ticks_usec() - started
	if is_instance_valid(decal):
		decal.texture_albedo = texture
	return true


## Decal unter parent anlegen oder wiederverwenden. y_min/y_max: senkrechter Bereich der Projektion (Boden bis Felsspitzen).
func ensure_node(parent: Node3D, cell_size: float, y_min: float, y_max: float, color: Color) -> Decal:
	if parent == null:
		return null
	if not is_instance_valid(decal) or decal.get_parent() != parent:
		if is_instance_valid(decal):
			decal.free()
		decal = Decal.new()
		decal.name = DECAL_NAME
		decal.upper_fade = 0.0
		decal.lower_fade = 0.0
		decal.normal_fade = 0.0
		decal.distance_fade_enabled = false
		decal.albedo_mix = 1.0
		parent.add_child(decal)
	decal.texture_albedo = texture
	decal.modulate = color
	decal.size = Vector3(1.0, maxf(y_max - y_min, 0.1), 1.0)
	decal.transform = decal_transform(cell_size, (y_min + y_max) * 0.5)
	decal.visible = true
	return decal


## Schräge Basis: lokale x-Achse = q-Richtung über die ganze Maskenbreite, lokale z-Achse = r-Richtung über die Maskenhöhe.
## Die Texelmitte (i, j) liegt damit genau auf der Feldmitte (axial_origin.x + i, axial_origin.y + j).
func decal_transform(cell_size: float, y_center: float) -> Transform3D:
	var q_axis: Vector2 = HEX_GRID_SCRIPT.axial_to_plane(Vector2(1.0, 0.0)) * cell_size
	var r_axis: Vector2 = HEX_GRID_SCRIPT.axial_to_plane(Vector2(0.0, 1.0)) * cell_size
	var basis := Basis(
		Vector3(q_axis.x, 0.0, q_axis.y) * float(mask_size.x),
		Vector3(0.0, 1.0, 0.0),
		Vector3(r_axis.x, 0.0, r_axis.y) * float(mask_size.y))
	var centre_axial := Vector2(axial_origin) + Vector2(mask_size) * 0.5 - Vector2(0.5, 0.5)
	var centre_plane: Vector2 = HEX_GRID_SCRIPT.axial_to_plane(centre_axial) * cell_size
	return Transform3D(basis, Vector3(centre_plane.x, y_center, centre_plane.y))


## Nur geänderte Felder schreiben und die Textur einmal hochladen. visible_grids: Vector2i -> true (Gitter sichtbarer Felder).
func apply_visible(visible_grids: Dictionary) -> int:
	if image == null:
		return 0
	var started := Time.get_ticks_usec()
	var changed := 0
	for grid in written_visible:
		if not visible_grids.has(grid):
			changed += _write_texel(grid, false)
	for grid in visible_grids:
		if not written_visible.has(grid):
			changed += _write_texel(grid, true)
	written_visible = visible_grids.duplicate()
	if changed > 0 and texture != null:
		texture.update(image)
	dirty = false
	write_count += 1
	last_changed_texels = changed
	last_write_usec = Time.get_ticks_usec() - started
	return changed


func _write_texel(grid: Vector2i, visible: bool) -> int:
	var texel: Vector2i = grid - axial_origin
	if texel.x < 0 or texel.y < 0 or texel.x >= mask_size.x or texel.y >= mask_size.y:
		return 0
	if tile_present[texel.y * mask_size.x + texel.x] == 0:
		return 0
	image.set_pixel(texel.x, texel.y, Color(1.0, 1.0, 1.0, MASK_CLEAR if visible else MASK_KNOWN))
	return 1


## Maskenwert eines Feldes (0..1), für Prüfer.
func mask_alpha_at(grid: Vector2i) -> float:
	if image == null:
		return -1.0
	var texel: Vector2i = grid - axial_origin
	if texel.x < 0 or texel.y < 0 or texel.x >= mask_size.x or texel.y >= mask_size.y:
		return -1.0
	return image.get_pixel(texel.x, texel.y).a


func hide() -> void:
	if is_instance_valid(decal):
		decal.visible = false


func release() -> void:
	if is_instance_valid(decal):
		decal.free()
	decal = null
	image = null
	texture = null
	context_key = ""
	tile_present = PackedByteArray()
	tile_count = 0
	written_visible = {}
	dirty = false


func snapshot() -> Dictionary:
	return {
		"active": is_instance_valid(decal) and decal.visible,
		"decal_id": decal.get_instance_id() if is_instance_valid(decal) else 0,
		"texture_id": texture.get_instance_id() if texture != null else 0,
		"mask_size": mask_size, "axial_origin": axial_origin, "tile_count": tile_count,
		"visible_written": written_visible.size(), "dirty": dirty,
		"build_count": build_count, "write_count": write_count,
		"last_changed_texels": last_changed_texels, "last_write_usec": last_write_usec, "last_build_usec": last_build_usec,
	}
