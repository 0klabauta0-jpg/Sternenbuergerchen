extends RefCounted
## Paket K2 (28.11.): Gerölllage am Fuss der Klippenwaende. REINE Positionsberechnung, nur Darstellung.
## Keine Kollision, keine Sperre, keine Deckung, kein Eintrag in Navigation oder Sicht, kein Zufallsgenerator:
## Platz, Drehung und Groesse folgen allein aus Feld und Kante (derselbe Schluessel wie in _append_cliff_face).
## Spaeter koennen groessere Brocken Deckung geben (eigener Auftrag); dann liefert dieselbe Funktion die Plaetze.

const HEX = preload("res://scripts/terrain/hex_grid.gd")
const MIN_STEPS: int = 2                 # nur Waende ab zwei Hoehenstufen
const MAX_SIZE_M: float = 0.8            # groesster Durchmesser eines Steins in Metern (Bjoern 28.11.)
const MIN_SIZE_M: float = 0.2
const MAX_OFFSET_CELLS: float = 0.24     # Abstand vor der Wand in Feldern (Obergrenze 0,25)
const GROUP_CHANCE: float = 0.20         # Wandstueck bekommt eine Gruppe; Mittel der Gruppe 2,5 -> 0,5 Steine je Stueck
const MAX_GROUP: int = 4
const STAND_RADIUS_CELLS: float = 0.2


## Derselbe Schluessel wie CLIFF_FRACTURE.append_face in _append_cliff_face.
static func face_key(cell: Vector2i, edge: int) -> int:
	return cell.x * 73856093 ^ cell.y * 19349663 ^ edge * 83492791


static func _hash(key: int, salt: int) -> int:
	var h: int = (absi(key) + salt * 0x9E3779B1) & 0xffffffff
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0xffffffff
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0xffffffff
	return h ^ (h >> 16)


static func _unit(key: int, salt: int) -> float:
	return float(_hash(key, salt) & 0xffff) / 65535.0


## Steine eines Wandstuecks. a/b = Oberkante, base_a/base_b = Fuss (Weltkoordinaten), center = Mittelpunkt des
## Feldes, dem die Wand gehoert (bestimmt die Aussenseite, die tiefe Seite). units_per_meter = Welteinheiten je Meter.
## Rueckgabe: Array von {position: Vector3 (Unterkante des Steins), rotation: Vector3 (Euler), size: float (groesster
## Durchmesser in Welteinheiten), cell: Vector2i, edge: int}. density 0 = keine Steine.
static func points(a: Vector3, b: Vector3, base_a: Vector3, base_b: Vector3, center: Vector3, cell: Vector2i, edge: int,
		cell_size: float, height_step: float, units_per_meter: float, density: float = 1.0,
		keep_stand_area: bool = false) -> Array:
	var result: Array = []
	if density <= 0.0 or height_step <= 0.0 or cell_size <= 0.0 or units_per_meter <= 0.0:
		return result
	var height: float = maxf(a.y - base_a.y, b.y - base_b.y)
	if height < float(MIN_STEPS) * height_step - 0.0001:
		return result
	var tangent := Vector3(b.x - a.x, 0.0, b.z - a.z)
	if tangent.length() < 0.00001:
		return result
	var key: int = face_key(cell, edge)
	if _unit(key, 1) >= clampf(GROUP_CHANCE * density, 0.0, 1.0):
		return result
	var count: int = 1 + int(_hash(key, 2) % MAX_GROUP)
	var outward := Vector3(tangent.z, 0.0, -tangent.x).normalized()
	var middle: Vector3 = (base_a + base_b) * 0.5
	if outward.dot(Vector3(middle.x - center.x, 0.0, middle.z - center.z)) < 0.0:
		outward = -outward
	var max_offset := cell_size * MAX_OFFSET_CELLS
	var band_width := cell_size * (0.5 - STAND_RADIUS_CELLS)
	var max_size := minf(MAX_SIZE_M * units_per_meter, max_offset / 0.55)
	if keep_stand_area:
		max_size = minf(max_size, band_width / 1.05)
	var min_size := minf(MIN_SIZE_M * units_per_meter, max_size)
	for index in range(count):
		var salt: int = 10 + index * 7
		var along: float = 0.08 + 0.84 * _unit(key, salt)
		var size: float = lerpf(min_size, max_size, pow(_unit(key, salt + 1), 2.2))  # viele kleine, wenige grosse
		# Keep the edge clear of the wall and the lower hex's standing area.
		var reach := minf(max_offset, band_width - size * 0.5) if keep_stand_area else max_offset
		var offset := lerpf(size * 0.55, reach, _unit(key, salt + 2))
		var foot: Vector3 = base_a.lerp(base_b, along)
		var position := Vector3(foot.x, foot.y - size * 0.12, foot.z) + outward * offset
		var rotation := Vector3((_unit(key, salt + 3) - 0.5) * 0.4, _unit(key, salt + 4) * TAU, (_unit(key, salt + 5) - 0.5) * 0.4)
		result.append({"position": position, "rotation": rotation, "size": size, "cell": cell, "edge": edge})
	return result


## Paket A2 Runde 6: Brocken auf der Halde (aeussere Massivringe, nicht begehbar). Je Haldenfeld 3 bis 6 kleine und
## mittlere Steine, im aeusseren Ring mehr; Lage und Groesse fest aus dem Feld (kein Zufall), Hoehe aus hoehe(x, z).
static func landscape_halde_points(field, cell: Vector2i, cell_size: float, units_per_meter: float, density: float = 1.0) -> Array:
	var result: Array = []
	if density <= 0.0 or field == null or not field.has_method("halde_ring"):
		return result
	var ring: int = int(field.halde_ring(cell))
	# Runde 8: auch am Auslauf vor der Halde (Bodenfelder mit Schuttfuss >= 0,5) Steine, dort ausserhalb der Feldmitte.
	var apron: float = float(field.apron_of(cell)) if field.has_method("apron_of") else 0.0
	if ring <= 0 and apron < 0.5:
		return result
	var key: int = face_key(cell, 6)
	var count: int
	if ring > 0:
		count = int(round((6.0 + float(_hash(key, 3) % 6) + (2.0 if ring == 1 else 0.0)) * density))   # R6: 3-7
	else:
		count = int(round((2.0 + float(_hash(key, 3) % 3)) * density * apron))
	var centre: Vector2 = HEX.axial_to_plane(Vector2(cell))
	var max_size: float = MAX_SIZE_M * units_per_meter * 1.15
	var min_size: float = MIN_SIZE_M * units_per_meter
	var keep_stand_area: bool = field.is_walkable(cell)
	for index in range(count):
		var salt: int = 40 + index * 7
		var angle: float = _unit(key, salt) * TAU
		var radius: float = 0.48 * sqrt(_unit(key, salt + 1)) if ring > 0 else lerpf(0.26, 0.48, _unit(key, salt + 1))
		var p: Vector2 = centre + Vector2(cos(angle), sin(angle)) * radius
		var size: float = lerpf(min_size, max_size, pow(_unit(key, salt + 2), 2.6))
		if keep_stand_area:
			size = minf(size, 2.0 * cell_size * (radius - STAND_RADIUS_CELLS))
			if size <= 0.0:
				continue
		var y: float = float(field.height_at(p.x, p.y)) - size * 0.15
		var rotation := Vector3((_unit(key, salt + 3) - 0.5) * 0.5, _unit(key, salt + 4) * TAU, (_unit(key, salt + 5) - 0.5) * 0.5)
		result.append({"position": Vector3(p.x * cell_size, y, p.y * cell_size), "rotation": rotation, "size": size, "cell": cell, "edge": 6})
	return result


## Paket L3: Geroell am Wandfuss der LANDSCHAFT. Platz aus der Kantenlogik des Hoehenfelds (gesperrte Kante, Nachbar liegt
## hoeher; das Feld "cell" steht am Fuss), Hoehe aus hoehe(x, z). Deterministisch (derselbe Schluessel wie oben, kein Zufall),
## nur Darstellung. Die Steine liegen 0,10 bis 0,26 Felder vor der Kante (hinter dem Wandfuss), also ausserhalb des Kernkreises.
static func landscape_points(field, cell: Vector2i, edge: int, cell_size: float, height_step: float, units_per_meter: float,
		density: float = 1.0) -> Array:
	var result: Array = []
	if density <= 0.0 or field == null or height_step <= 0.0 or cell_size <= 0.0 or units_per_meter <= 0.0:
		return result
	if not field.is_wall_edge(cell, edge):
		return result
	var direction: Vector2i = HEX.DIRECTIONS[edge]
	var steps: float = (field.stand_height_of(cell + direction) - field.stand_height_of(cell)) / height_step
	if steps < 0.99:
		return result
	var key: int = face_key(cell, edge)
	# Paket A2 Stellschraube 3: am Fuss eines Massivs jedes Wandstueck mit Geroell, mehr und kleinere Steine, breiter gestreut.
	var massif: bool = field.has_method("is_massif_edge") and bool(field.is_massif_edge(cell, edge))
	var chance: float = GROUP_CHANCE * density * (1.0 if steps >= 1.99 else 0.55)
	if massif:
		chance = density
	if _unit(key, 1) >= clampf(chance, 0.0, 1.0):
		return result
	var count: int = 1 + int(_hash(key, 2) % MAX_GROUP)
	if massif:
		count = 3 + int(_hash(key, 2) % 4)
	var normal: Vector2 = HEX.axial_to_plane(Vector2(direction))
	var tangent := Vector2(-normal.y, normal.x)
	var centre: Vector2 = HEX.axial_to_plane(Vector2(cell))
	var max_size: float = MAX_SIZE_M * units_per_meter
	var min_size: float = MIN_SIZE_M * units_per_meter
	var keep_stand_area: bool = field.is_walkable(cell)
	for index in range(count):
		var salt: int = 10 + index * 7
		var along: float = (_unit(key, salt) - 0.5) * (0.85 if massif else 0.5)
		var size: float = lerpf(min_size, max_size, pow(_unit(key, salt + 1), 3.0 if massif else 2.2))
		var dist: float = (0.04 + 0.26 * _unit(key, salt + 2)) if massif else (0.10 + 0.16 * _unit(key, salt + 2))
		var offset: Vector2 = normal * (0.5 - dist) + tangent * along
		if keep_stand_area:
			size = minf(size, 2.0 * cell_size * (offset.length() - STAND_RADIUS_CELLS))
			if size <= 0.0:
				continue
		var p: Vector2 = centre + offset
		var y: float = float(field.height_at(p.x, p.y)) - size * 0.12
		var rotation := Vector3((_unit(key, salt + 3) - 0.5) * 0.4, _unit(key, salt + 4) * TAU, (_unit(key, salt + 5) - 0.5) * 0.4)
		result.append({"position": Vector3(p.x * cell_size, y, p.y * cell_size), "rotation": rotation, "size": size, "cell": cell, "edge": edge})
	return result
