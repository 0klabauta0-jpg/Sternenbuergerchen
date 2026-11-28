extends RefCounted
## Paket K2 (28.11.): Gerölllage am Fuss der Klippenwaende. REINE Positionsberechnung, nur Darstellung.
## Keine Kollision, keine Sperre, keine Deckung, kein Eintrag in Navigation oder Sicht, kein Zufallsgenerator:
## Platz, Drehung und Groesse folgen allein aus Feld und Kante (derselbe Schluessel wie in _append_cliff_face).
## Spaeter koennen groessere Brocken Deckung geben (eigener Auftrag); dann liefert dieselbe Funktion die Plaetze.

const MIN_STEPS: int = 2                 # nur Waende ab zwei Hoehenstufen
const MAX_SIZE_M: float = 0.8            # groesster Durchmesser eines Steins in Metern (Bjoern 28.11.)
const MIN_SIZE_M: float = 0.2
const MAX_OFFSET_CELLS: float = 0.24     # Abstand vor der Wand in Feldern (Obergrenze 0,25)
const GROUP_CHANCE: float = 0.20         # Wandstueck bekommt eine Gruppe; Mittel der Gruppe 2,5 -> 0,5 Steine je Stueck
const MAX_GROUP: int = 4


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
		cell_size: float, height_step: float, units_per_meter: float, density: float = 1.0) -> Array:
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
	var max_size: float = MAX_SIZE_M * units_per_meter
	var min_size: float = MIN_SIZE_M * units_per_meter
	for index in range(count):
		var salt: int = 10 + index * 7
		var along: float = 0.08 + 0.84 * _unit(key, salt)
		var size: float = lerpf(min_size, max_size, pow(_unit(key, salt + 1), 2.2))  # viele kleine, wenige grosse
		# Mittelpunkt mindestens einen Radius vor der Wand (Rand ragt nicht hinein), hoechstens 0,24 Felder.
		var reach: float = cell_size * MAX_OFFSET_CELLS
		var near: float = minf(size * 0.55, reach)
		var offset: float = near + (reach - near) * _unit(key, salt + 2)
		var foot: Vector3 = base_a.lerp(base_b, along)
		var position := Vector3(foot.x, foot.y - size * 0.12, foot.z) + outward * offset
		var rotation := Vector3((_unit(key, salt + 3) - 0.5) * 0.4, _unit(key, salt + 4) * TAU, (_unit(key, salt + 5) - 0.5) * 0.4)
		result.append({"position": position, "rotation": rotation, "size": size, "cell": cell, "edge": edge})
	return result
