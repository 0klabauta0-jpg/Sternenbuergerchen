extends RefCounted
## Paket A4 Schritt 1: Massive der Karte erkennen und in Ringe einteilen. REINE RECHNUNG aus den Feldern der Karte bzw. der
## Registry (keine Darstellung, keine Spielregel); Darstellung (landscape_height_field.gd), Prueffaelle und spaeter die Landeregeln
## lesen dieselbe Einteilung. Entwurf: plan-massive-a4-20261129.md, Abschnitt A.
##
## Erkennung ohne neues Kartenfeld:
##  1. Sperrfeld = nicht begehbar + sichtsperrend + ohne Objekt + Stufe >= 2 (+ nicht Strasse, nicht Pad/Gebaeude-Flaeche).
##     Zusammenhaengende Sperrfelder (sechs Nachbarn) = ein Massiv.
##  2. Oberseite = begehbare (oder anders freie) Felder, die ganz von Sperrfeldern umschlossen sind (Flutung ueber alle Nicht-Sperrfelder
##     erreicht nie ein Feld ohne Karte), Stufe >= 2. Nach dem neuen Aufbau sind Randfeld und Oberseite BEGEHBAR, das Massiv besteht
##     aus seinen gesperrten Ringen plus der umschlossenen Flaeche.
##  3. Hochflaeche = Sperrfelder + Oberseite. Ring k = Abstand in Feldern zum naechsten Feld ausserhalb der Hochflaeche (aussen = 1).
##     Ring 1 Halde aussen, 2 Halde innen, 3 Wandkrone (alle gesperrt), 4 Randfeld, ab 5 Oberseite. Sperrfelder ab Ring 4 = Kern
##     einer Kulisse (kein Landeplatz).
##  4. Landeflaeche = zusammenhaengende freie Oberseitenfelder ohne Objekt mit Ring >= LAND_MIN_RING, mindestens LAND_MIN_FIELDS Felder
##     (Werte siehe Konstanten, aus A4 Schritt 0). Massiv ohne Landeflaeche = Kulisse.
## Ergebnis je Registry-Revision gecacht (for_registry).

const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const SELF_PATH := "res://scripts/terrain/massif_layout.gd"

const MIN_LEVEL := 2.0
## Groesste umschlossene Flaeche, die noch als Oberseite zaehlt (groessere Flutungen gelten als offenes Land und werden abgebrochen).
const POCKET_MAX_FIELDS := 60000
## Festlegung der leitenden Sitzung nach A4 Schritt 0: Rumpf Cutlass/Buccaneer reicht hoechstens 3 Felder von der Mitte, die 7 LZ-Felder
## liegen immer im Rumpf -> Landeflaeche = mindestens 7 Felder mit Ring >= 7.
const LAND_MIN_RING := 7
const LAND_MIN_FIELDS := 7
## Rand um die Landemitten (Felder), der noch zur Landeflaeche zaehlt (Rumpf des Schiffes, bis 3 Felder von der Mitte).
const LAND_MARGIN := 3

const K_NONE := 0
const K_HALDE_OUT := 1
const K_HALDE_IN := 2
const K_CROWN := 3
const K_CORE := 4
const K_EDGE := 5
const K_TOP := 6

## Hoehen der Halde als Anteil der Oberseitenstufe T (Entwurf A: rund(0,15 T), rund(0,35 T); Wandkrone T - 1).
const HALDE_SHARE_OUT := 0.15
const HALDE_SHARE_IN := 0.35

## Je Massiv ein Eintrag: id, top_level (T), field_count, block_count, pocket_count, edge_count, top_count, land_centers,
## land_fields, land_areas (Feldzahlen je Landeflaeche), has_landing, kulisse.
var massifs: Array = []
## Alle Felder der Hochflaechen (Vector2i).
var cells: Array = []
## Landemitten (Vector2i).
var land_cells: Array = []
var tile_count := 0
var build_msec := 0.0
var revision := -1

var _q_min := 0
var _r_min := 0
var _w := 0
var _h := 0
var _kind := PackedByteArray()
var _ring := PackedByteArray()
var _land := PackedByteArray()
var _mid := PackedInt32Array()

static var _cache_owner_id := 0
static var _cache_revision := -1
static var _cache = null


## Hoehe der Massive (Bjoern 29.11.: niedriger, Faktor 1,5 auf die heutigen Stufen 8 -> 12, 6 -> 9). EINE Stelle fuer den Wert;
## Schaukasten-Bauskript (T_HOCH/T_NIEDRIG) und die Satelliten-Karte (Schritt 3) rechnen damit.
const TOP_FACTOR := 1.5


## Oberseitenstufe T eines Massivs, das heute die Stufe old_level hat (8 -> 12, 6 -> 9; Stufen unter 2 bleiben).
static func new_top_level(old_level: int) -> int:
	if old_level < int(MIN_LEVEL):
		return old_level
	return int(floor(float(old_level) * TOP_FACTOR + 0.5))


## Stufe der Halde (Ring 1 aussen, 2 innen) bei Oberseitenstufe T.
static func halde_level(top_level: int, ring: int) -> int:
	var share := HALDE_SHARE_OUT if ring <= 1 else HALDE_SHARE_IN
	# Mindestens Stufe 2 (MIN_LEVEL): sonst wird die Halde nicht als Sperrfeld erkannt (T = 9: rund 1,35 waere 1).
	return maxi(int(MIN_LEVEL), int(floor(float(top_level) * share + 0.5)))


## Stufe der Wandkrone (Ring 3) in den Kartendaten (gezeichnet wird sie buendig auf T).
static func crown_level(top_level: int) -> int:
	return top_level - 1


static func compute(tiles: Array, flat_cells: Dictionary = {}):
	var layout = load(SELF_PATH).new()
	layout.build(tiles, flat_cells)
	return layout


## Einteilung der Registry, je Revision gecacht (ein Eintrag; eine neue Registry oder Revision rechnet neu).
static func for_registry(registry):
	if registry == null:
		return null
	var owner_id: int = registry.get_instance_id()
	var rev: int = int(registry.get_revision())
	if _cache != null and _cache_owner_id == owner_id and _cache_revision == rev:
		return _cache
	var layout = compute(Array(registry.get_all_tiles()))
	layout.revision = rev
	_cache = layout
	_cache_owner_id = owner_id
	_cache_revision = rev
	return layout


static func clear_cache() -> void:
	_cache = null
	_cache_owner_id = 0
	_cache_revision = -1


func build(tiles: Array, flat_cells: Dictionary = {}) -> void:
	var started := Time.get_ticks_usec()
	massifs = []
	cells = []
	land_cells = []
	tile_count = tiles.size()
	if tiles.is_empty():
		_w = 0
		_h = 0
		return
	var low := Vector2i(2147483647, 2147483647)
	var high := Vector2i(-2147483647, -2147483647)
	for tile in tiles:
		low = low.min(tile.grid_position)
		high = high.max(tile.grid_position)
	_q_min = low.x - 1
	_r_min = low.y - 1
	_w = high.x - low.x + 3
	_h = high.y - low.y + 3
	var count := _w * _h
	var offsets := PackedInt32Array()
	for d in range(6):
		var dir: Vector2i = HEX.DIRECTIONS[d]
		offsets.append(dir.y * _w + dir.x)
	var exists := PackedByteArray()
	exists.resize(count)
	var stand := PackedFloat32Array()
	stand.resize(count)
	var free := PackedByteArray()   # begehbar, ohne Objekt, keine Rampe (landefaehig)
	free.resize(count)
	var block := PackedByteArray()
	block.resize(count)
	for tile in tiles:
		var cell: Vector2i = tile.grid_position
		var i := (cell.y - _r_min) * _w + (cell.x - _q_min)
		exists[i] = 1
		var s: float = TILE.stand_height(tile)
		stand[i] = s
		var object_id := String(tile.object_type_id)
		if bool(tile.walkable):
			if object_id == "" and not TILE.is_explicit_ramp(tile):
				free[i] = 1
		elif object_id == "" and bool(tile.blocks_los) and s >= MIN_LEVEL and String(tile.surface_type) != "road" and not flat_cells.has(cell):
			block[i] = 1
	# 1. Massive = zusammenhaengende Sperrfelder.
	var comp := PackedInt32Array()
	comp.resize(count)
	comp.fill(-1)
	var comp_top: Array = []
	var queue := PackedInt32Array()
	for i in count:
		if block[i] == 0 or comp[i] != -1:
			continue
		var id := comp_top.size()
		comp[i] = id
		queue.clear()
		queue.append(i)
		var top := stand[i]
		var head := 0
		while head < queue.size():
			var c: int = queue[head]
			head += 1
			top = maxf(top, stand[c])
			for d in range(6):
				var n: int = c + offsets[d]
				if block[n] == 1 and comp[n] == -1:
					comp[n] = id
					queue.append(n)
		comp_top.append(top)
	var hid := PackedInt32Array()   # Massiv-Nr. der Hochflaechenfelder, sonst -1
	hid.resize(count)
	hid.fill(-1)
	var pocket := PackedByteArray()
	pocket.resize(count)
	var pocket_top: Array = []
	pocket_top.resize(comp_top.size())
	pocket_top.fill(-1.0)
	# 2. Umschlossene Flaechen neben Sperrfeldern.
	var seen := PackedByteArray()
	seen.resize(count)
	for i in count:
		if block[i] == 0:
			continue
		hid[i] = comp[i]
		for d in range(6):
			var j: int = i + offsets[d]
			if exists[j] == 0 or block[j] == 1 or seen[j] == 1:
				continue
			seen[j] = 1
			var flood := PackedInt32Array([j])
			var head := 0
			var open := false
			while head < flood.size():
				var c: int = flood[head]
				head += 1
				for e in range(6):
					var n: int = c + offsets[e]
					if exists[n] == 0:
						open = true
						continue
					if block[n] == 1 or seen[n] == 1:
						continue
					seen[n] = 1
					flood.append(n)
				if flood.size() > POCKET_MAX_FIELDS:
					open = true
					break
			if open:
				continue
			var lowest := INF
			var any_free := false
			var top := 0.0
			for c in flood:
				lowest = minf(lowest, stand[c])
				top = maxf(top, stand[c])
				if free[c] == 1:
					any_free = true
			if lowest < MIN_LEVEL or not any_free:
				continue
			var id: int = comp[i]
			for c in flood:
				pocket[c] = 1
				hid[c] = id
			pocket_top[id] = maxf(float(pocket_top[id]), top)
	# 3. Ringe von aussen nach innen (nur innerhalb der Hochflaeche).
	var hcells := PackedInt32Array()
	for i in count:
		if hid[i] != -1:
			hcells.append(i)
	_kind = PackedByteArray()
	_kind.resize(count)
	_ring = PackedByteArray()
	_ring.resize(count)
	_land = PackedByteArray()
	_land.resize(count)
	_mid = hid
	queue.clear()
	for c in hcells:
		var border := false
		for d in range(6):
			var n: int = c + offsets[d]
			if exists[n] == 0 or hid[n] == -1:
				border = true
				break
		if border:
			_ring[c] = 1
			queue.append(c)
	var head2 := 0
	while head2 < queue.size():
		var c: int = queue[head2]
		head2 += 1
		for d in range(6):
			var n: int = c + offsets[d]
			if hid[n] != -1 and _ring[n] == 0:
				_ring[n] = mini(int(_ring[c]) + 1, 255)
				queue.append(n)
	for c in hcells:
		var ring: int = _ring[c]
		if pocket[c] == 1:
			_kind[c] = K_EDGE if ring <= 4 else K_TOP
		else:
			_kind[c] = K_HALDE_OUT if ring <= 1 else (K_HALDE_IN if ring == 2 else (K_CROWN if ring == 3 else K_CORE))
	# 4. Massiv-Eintraege und Landeflaechen.
	for id in comp_top.size():
		var top_level := float(comp_top[id])
		if float(pocket_top[id]) >= 0.0:
			top_level = float(pocket_top[id])
		massifs.append({"id": id, "top_level": int(round(top_level)), "field_count": 0, "block_count": 0, "pocket_count": 0,
			"edge_count": 0, "top_count": 0, "land_centers": 0, "land_fields": 0, "land_areas": [], "has_landing": false, "kulisse": true})
	var centre := PackedByteArray()
	centre.resize(count)
	for c in hcells:
		var m: Dictionary = massifs[hid[c]]
		m["field_count"] = int(m["field_count"]) + 1
		match int(_kind[c]):
			K_EDGE:
				m["pocket_count"] = int(m["pocket_count"]) + 1
				m["edge_count"] = int(m["edge_count"]) + 1
			K_TOP:
				m["pocket_count"] = int(m["pocket_count"]) + 1
				m["top_count"] = int(m["top_count"]) + 1
				if free[c] == 1 and int(_ring[c]) >= LAND_MIN_RING:
					centre[c] = 1
			_:
				m["block_count"] = int(m["block_count"]) + 1
	var area_seen := PackedByteArray()
	area_seen.resize(count)
	for c0 in hcells:
		if centre[c0] == 0 or area_seen[c0] == 1:
			continue
		var area := PackedInt32Array([c0])
		area_seen[c0] = 1
		var ah := 0
		while ah < area.size():
			var c: int = area[ah]
			ah += 1
			for d in range(6):
				var n: int = c + offsets[d]
				if centre[n] == 1 and area_seen[n] == 0:
					area_seen[n] = 1
					area.append(n)
		if area.size() < LAND_MIN_FIELDS:
			continue
		var m: Dictionary = massifs[hid[c0]]
		m["has_landing"] = true
		m["kulisse"] = false
		m["land_centers"] = int(m["land_centers"]) + area.size()
		(m["land_areas"] as Array).append(area.size())
		# Randstreifen (Rumpf) wird mit Breitensuche ueber freie Oberseitenfelder markiert.
		var frontier := PackedInt32Array()
		for c in area:
			_land[c] = 1
			frontier.append(c)
			land_cells.append(_cell_of(c))
		for step in range(LAND_MARGIN):
			var next := PackedInt32Array()
			for c in frontier:
				for d in range(6):
					var n: int = c + offsets[d]
					if _land[n] == 0 and pocket[n] == 1 and free[n] == 1:
						_land[n] = 2
						next.append(n)
			frontier = next
	for c in hcells:
		cells.append(_cell_of(c))
		if _land[c] != 0:
			var m2: Dictionary = massifs[hid[c]]
			m2["land_fields"] = int(m2["land_fields"]) + 1
	build_msec = float(Time.get_ticks_usec() - started) / 1000.0


func _cell_of(i: int) -> Vector2i:
	return Vector2i(i % _w + _q_min, i / _w + _r_min)


func _index(cell: Vector2i) -> int:
	var qq := cell.x - _q_min
	var rr := cell.y - _r_min
	if qq < 0 or rr < 0 or qq >= _w or rr >= _h:
		return -1
	return rr * _w + qq


## K_NONE ... K_TOP (siehe Konstanten).
func kind_at(cell: Vector2i) -> int:
	var i := _index(cell)
	return int(_kind[i]) if i >= 0 else K_NONE


## Ring 1.. (1 = aussen), 0 = nicht Teil einer Hochflaeche.
func ring_at(cell: Vector2i) -> int:
	var i := _index(cell)
	return int(_ring[i]) if i >= 0 else 0


## Nr. des Massivs (Index in massifs), -1 = keins.
func massif_at(cell: Vector2i) -> int:
	var i := _index(cell)
	return int(_mid[i]) if i >= 0 else -1


## 0 = nicht Landeflaeche, 1 = Landemitte, 2 = Randstreifen der Landeflaeche.
func land_at(cell: Vector2i) -> int:
	var i := _index(cell)
	return int(_land[i]) if i >= 0 else 0


func is_massif_field(cell: Vector2i) -> bool:
	var k := kind_at(cell)
	return k >= K_HALDE_OUT and k <= K_CORE


func is_top_field(cell: Vector2i) -> bool:
	var k := kind_at(cell)
	return k == K_EDGE or k == K_TOP


## Massive ohne Landeflaeche (Kulisse).
func kulisse_massifs() -> Array:
	var out: Array = []
	for m in massifs:
		if bool(m["kulisse"]):
			out.append(m)
	return out


## Massive mit Landeflaeche.
func landing_massifs() -> Array:
	var out: Array = []
	for m in massifs:
		if not bool(m["kulisse"]):
			out.append(m)
	return out
