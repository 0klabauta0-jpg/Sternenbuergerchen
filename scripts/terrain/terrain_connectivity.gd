extends RefCounted
## Paket A4: Zusammenhangskomponenten des begehbaren Bodens (nur Gelaende: begehbar + Stufenregel explicit_hex_ramps_v1, ohne bewegliche
## Blocker). Beantwortet in O(1), ob ein Ziel ueberhaupt erreichbar sein kann: verschiedene Komponente = nie erreichbar (Blocker koennen
## einen Weg nur verschliessen, nie oeffnen). Damit sucht ein Gegner mit Ziel auf einer Insel (Massiv-Oberseite) nicht erst die ganze
## Bodenflaeche ab (GDScript-Rueckfall rund 4 s, inkrementell ueber viele Ticks), sondern meldet sofort "unreachable_target".
## Je Registry-Revision gecacht. Nur fuer Karten mit explicit_hex_ramps_v1 und Sechseck-Raster; sonst "unbekannt" (-1) und die
## Wegsuche laeuft wie bisher.

const HEX = preload("res://scripts/terrain/hex_grid.gd")
const SELF_PATH := "res://scripts/terrain/terrain_connectivity.gd"
const RAMP_NONE := 255

static var _cache_owner_id := 0
static var _cache_revision := -1
static var _cache = null
## Messzaehler fuer Pruefer: Anzahl und Anlass der Neuaufbauten (kein Gameplay-Zustand).
static var _stats := {"builds": 0, "build_msec": 0.0, "log": []}

var supported := false
var build_msec := 0.0
var component_count := 0

var _q_min := 0
var _r_min := 0
var _w := 0
var _h := 0
var _label := PackedInt32Array()


static func for_registry(registry):
	if registry == null:
		return null
	var owner_id: int = registry.get_instance_id()
	var rev: int = int(registry.get_revision())
	if _cache != null and _cache_owner_id == owner_id and _cache_revision == rev:
		return _cache
	var reason := "erster_aufbau"
	if _cache != null:
		reason = "andere_registry" if _cache_owner_id != owner_id else "revision"
	var result = load(SELF_PATH).new()
	result.build(registry)
	_note_build(reason, owner_id, rev, result.build_msec)
	_cache = result
	_cache_owner_id = owner_id
	_cache_revision = rev
	return result


static func get_stats() -> Dictionary:
	return _stats.duplicate(true)


static func reset_stats() -> void:
	_stats = {"builds": 0, "build_msec": 0.0, "log": []}


static func _note_build(reason: String, owner_id: int, rev: int, msec: float) -> void:
	_stats["builds"] = int(_stats["builds"]) + 1
	_stats["build_msec"] = float(_stats["build_msec"]) + msec
	var log: Array = _stats["log"]
	if log.size() < 64:
		log.append({"reason": reason, "owner_id": owner_id, "revision": rev, "msec": msec})


static func clear_cache() -> void:
	_cache = null
	_cache_owner_id = 0
	_cache_revision = -1


func build(registry) -> void:
	var started := Time.get_ticks_usec()
	supported = false
	if registry.call("get_grid_topology") != HEX.TOPOLOGY_ID:
		return
	var tiles: Array = registry.call("get_all_tiles")
	if tiles.is_empty():
		return
	var low := Vector2i(2147483647, 2147483647)
	var high := Vector2i(-2147483647, -2147483647)
	for tile in tiles:
		if not tile.explicit_hex_ramps:
			return
		low = low.min(tile.grid_position)
		high = high.max(tile.grid_position)
	_q_min = low.x - 1
	_r_min = low.y - 1
	_w = high.x - low.x + 3
	_h = high.y - low.y + 3
	var count := _w * _h
	var walk := PackedByteArray()
	walk.resize(count)
	var stand := PackedFloat32Array()
	stand.resize(count)
	var ramp := PackedByteArray()
	ramp.resize(count)
	ramp.fill(RAMP_NONE)
	for tile in tiles:
		var cell: Vector2i = tile.grid_position
		var i := (cell.y - _r_min) * _w + (cell.x - _q_min)
		if not bool(registry.call("is_walkable", cell)):
			continue
		walk[i] = 1
		stand[i] = float(tile.height_level)
		if int(tile.ramp_direction) >= 0:
			# Explizite Rampe: Stufe + Richtungen wie TerrainTileData._endpoint_height; ungueltige Rampe (zu hoch) nie begehbar.
			if int(tile.ramp_direction) < 6 and int(tile.height_level) < 16:
				ramp[i] = int(tile.ramp_direction)
			else:
				walk[i] = 0
	var offsets := PackedInt32Array()
	for d in range(6):
		var dir: Vector2i = HEX.DIRECTIONS[d]
		offsets.append(dir.y * _w + dir.x)
	_label = PackedInt32Array()
	_label.resize(count)
	_label.fill(-1)
	var next_label := 0
	var queue := PackedInt32Array()
	for i0 in count:
		if walk[i0] == 0 or _label[i0] != -1:
			continue
		_label[i0] = next_label
		queue.clear()
		queue.append(i0)
		var head := 0
		while head < queue.size():
			var i: int = queue[head]
			head += 1
			for d in range(6):
				var j: int = i + offsets[d]
				if walk[j] == 0 or _label[j] != -1:
					continue
				var a := _endpoint(i, d, stand, ramp)
				var b := _endpoint(j, (d + 3) % 6, stand, ramp)
				if absf(a - b) < 0.0001:
					_label[j] = next_label
					queue.append(j)
		next_label += 1
	component_count = next_label
	supported = true
	build_msec = float(Time.get_ticks_usec() - started) / 1000.0


static func _endpoint(i: int, d: int, stand: PackedFloat32Array, ramp: PackedByteArray) -> float:
	var rd: int = ramp[i]
	if rd == RAMP_NONE:
		return stand[i]
	if d == rd:
		return stand[i] + 1.0
	if d == (rd + 3) % 6:
		return stand[i]
	return stand[i] + 0.5


## 1 = gleiche Komponente (Weg moeglich), 0 = verschiedene Komponenten (nie erreichbar), -1 = unbekannt (Karte nicht unterstuetzt,
## Feld ohne Karte oder nicht begehbar): dann normal suchen.
func connected(a: Vector2i, b: Vector2i) -> int:
	if not supported:
		return -1
	var ia := _index(a)
	var ib := _index(b)
	if ia < 0 or ib < 0:
		return -1
	var la: int = _label[ia]
	var lb: int = _label[ib]
	if la < 0 or lb < 0:
		return -1
	return 1 if la == lb else 0


func component_of(cell: Vector2i) -> int:
	var i := _index(cell)
	return int(_label[i]) if supported and i >= 0 else -1


func _index(cell: Vector2i) -> int:
	var qq := cell.x - _q_min
	var rr := cell.y - _r_min
	if qq < 0 or rr < 0 or qq >= _w or rr >= _h:
		return -1
	return rr * _w + qq
