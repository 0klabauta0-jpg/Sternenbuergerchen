extends RefCounted
## Paket A4: Massive der Karte erkennen und in Ringe/Terrassen einteilen. REINE RECHNUNG aus den Feldern der Karte bzw. der Registry
## (keine Darstellung, keine Spielregel); Darstellung (landscape_height_field.gd), Pruefer und spaeter die Landeregeln lesen dieselbe
## Einteilung. Entwurf: plan-massive-a4-20261129.md Abschnitt A; Terrassen-Massiv nach Bjoern 29.11. 13:35 (Hauptplateau 9, Terrassen 6 und
## 4, Sockel 1, dann Halde zum Boden).
##
## Erkennung ohne neues Kartenfeld:
##  1. Sperrfeld = nicht begehbar + sichtsperrend + ohne Objekt + Stufe >= 1 (+ nicht Strasse, nicht Pad/Gebaeude-Flaeche).
##  2. Oberseite ("Tasche") = freie Felder (begehbar usw.), die ganz von Sperrfeldern umschlossen sind (Flutung ueber alle Nicht-Sperrfelder
##     erreicht nie ein Feld ohne Karte), Stufe >= 1. Jede Terrasse ist eine eigene Tasche (aussen eigene Krone, innen die Krone der
##     hoeheren Terrasse). Tasche kann Randfeld und Oberseite enthalten: begehbar, nur aus der Luft zu erreichen.
##  3. Wandkrone = Sperrfeld mit einem Tasche-Nachbarn hoeherer Stufe (die Krone steht in den Daten bei T - 1, gezeichnet auf T). Halde:
##     uebrige Sperrfelder; Ring 1 = grenzt an Feld ausserhalb von Sperrfeldern und Taschen (Boden/Sockel), Ring 2 = daneben, Rest = Kern.
##     Taschenfelder: Tiefe 1 = grenzt an ein Sperrfeld (Randfeld), ab 2 Oberseite. ring_at: Halde 1/2, Krone 3, Kern 4, Tasche = Tiefe + 3.
##  4. Massiv = zusammenhaengende Sperrfelder + Taschen (alle Terrassen eines Berges). T = hoechste Stufe einer Tasche (Hauptplateau).
##  5. Landeflaeche = zusammenhaengende freie Taschenfelder ohne Objekt mit ring_at >= LAND_MIN_RING, mindestens LAND_MIN_FIELDS Felder
##     (Festlegung nach A4 Schritt 0). Massiv ohne Landeflaeche = Kulisse; Terrassen, die zu klein sind, bleiben begehbar ohne Landeflaeche.
## Ergebnis je Registry-Revision gecacht (for_registry).

const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const SELF_PATH := "res://scripts/terrain/massif_layout.gd"

const MIN_LEVEL := 1.0
## Groesste umschlossene Flaeche, die noch als Oberseite zaehlt (groessere Flutungen gelten als offenes Land und werden abgebrochen).
const POCKET_MAX_FIELDS := 60000
## Festlegung der leitenden Sitzung nach A4 Schritt 0: Rumpf Cutlass/Buccaneer reicht hoechstens 3 Felder von der Mitte, die 7 LZ-Felder
## liegen immer im Rumpf -> Landeflaeche = mindestens 7 Felder mit Ring >= 7 (Tiefe 4 in der Tasche).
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

## Hoehen der Halde zum Boden als Anteil der Terrassenstufe T (rund(0,15 T), rund(0,35 T), mindestens Stufe 1; Wandkrone T - 1).
const HALDE_SHARE_OUT := 0.15
const HALDE_SHARE_IN := 0.35

## Je Massiv ein Eintrag: id, top_level (T = Hauptplateau), levels (Terrassenstufen der Taschen, absteigend), field_count, block_count,
## pocket_count, edge_count, top_count, land_centers, land_fields, land_areas (Feldzahlen je Landeflaeche), has_landing, kulisse.
var massifs: Array = []
## Alle Felder der Massive (Vector2i).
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
var _flush := PackedFloat32Array()

static var _cache_owner_id := 0
static var _cache_revision := -1
static var _cache = null


## Stufe der Halde (Ring 1 aussen, 2 innen) bei Terrassenstufe T.
static func halde_level(top_level: int, ring: int) -> int:
	var share := HALDE_SHARE_OUT if ring <= 1 else HALDE_SHARE_IN
	return maxi(int(MIN_LEVEL), int(floor(float(top_level) * share + 0.5)))


## Stufe der Wandkrone in den Kartendaten (gezeichnet wird sie buendig auf der Terrassenstufe T).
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
	# 1. Taschen: von Sperrfeldern umschlossene Flaechen. seen: 0 = ungesehen, 1 = in einer Flutung gesehen, 2 = offenes Land.
	# Review GE3 (Entscheidung 05.12.2026): eine an POCKET_MAX_FIELDS abgebrochene Flutung laesst ungeflutete Reste zurueck. Die Felder
	# jeder offenen Flutung zaehlen deshalb als offen (seen = 2); eine spaetere Flutung, die eines davon beruehrt, ist ebenfalls offen,
	# statt es wie Wand zu behandeln. Die Groessenregel POCKET_MAX_FIELDS bleibt unveraendert.
	var seen := PackedByteArray()
	seen.resize(count)
	var pocket := PackedByteArray()
	pocket.resize(count)
	for i in count:
		if block[i] == 0:
			continue
		for d in range(6):
			var j: int = i + offsets[d]
			if exists[j] == 0 or block[j] == 1 or seen[j] != 0:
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
					if block[n] == 1:
						continue
					if seen[n] == 2:
						open = true
						continue
					if seen[n] == 1:
						continue
					seen[n] = 1
					flood.append(n)
				if flood.size() > POCKET_MAX_FIELDS:
					open = true
					break
			if open:
				for c in flood:
					seen[c] = 2
				continue
			var lowest := INF
			var any_free := false
			for c in flood:
				lowest = minf(lowest, stand[c])
				if free[c] == 1:
					any_free = true
			if lowest < MIN_LEVEL or not any_free:
				continue
			for c in flood:
				pocket[c] = 1
	# 2. Wandkrone: Sperrfeld mit einem Taschennachbarn hoeherer Stufe; gezeichnet buendig auf dessen Stufe.
	_flush = PackedFloat32Array()
	_flush.resize(count)
	var crown := PackedByteArray()
	crown.resize(count)
	var hcells := PackedInt32Array()
	for i in count:
		if block[i] == 1:
			hcells.append(i)
			var top := 0.0
			for d in range(6):
				var n: int = i + offsets[d]
				if pocket[n] == 1 and stand[n] > stand[i]:
					top = maxf(top, stand[n])
			if top > 0.0:
				crown[i] = 1
				_flush[i] = top
		elif pocket[i] == 1:
			hcells.append(i)
	# Kronen-Nasen: Sperrfeld gleicher Stufe neben einer Krone gehoert zur Krone (Eckfelder ohne eigenen Taschennachbarn).
	var cq := PackedInt32Array()
	for i in count:
		if crown[i] == 1:
			cq.append(i)
	var ch := 0
	while ch < cq.size():
		var c: int = cq[ch]
		ch += 1
		for d in range(6):
			var n: int = c + offsets[d]
			if block[n] == 1 and crown[n] == 0 and is_equal_approx(stand[n], stand[c]):
				# nur wenn sie an den Aussenrand der Hochflaeche grenzt (kein Tasche-Nachbar noetig), sonst waere es Halde
				crown[n] = 1
				_flush[n] = _flush[c]
				cq.append(n)
	# 3. Halde: uebrige Sperrfelder; Ring 1 grenzt ausserhalb, Ring 2 daneben.
	_kind = PackedByteArray()
	_kind.resize(count)
	_ring = PackedByteArray()
	_ring.resize(count)
	_land = PackedByteArray()
	_land.resize(count)
	var queue := PackedInt32Array()
	for c in hcells:
		if block[c] == 0 or crown[c] == 1:
			continue
		for d in range(6):
			var n: int = c + offsets[d]
			if exists[n] == 0 or (block[n] == 0 and pocket[n] == 0):
				_ring[c] = 1
				queue.append(c)
				break
	var qh := 0
	while qh < queue.size():
		var c: int = queue[qh]
		qh += 1
		if _ring[c] >= 2:
			continue
		for d in range(6):
			var n: int = c + offsets[d]
			if block[n] == 1 and crown[n] == 0 and _ring[n] == 0:
				_ring[n] = 2
				queue.append(n)
	# 4. Taschentiefe: 1 = grenzt an ein Sperrfeld.
	var depth := PackedByteArray()
	depth.resize(count)
	queue.clear()
	for c in hcells:
		if pocket[c] == 0:
			continue
		for d in range(6):
			if block[c + offsets[d]] == 1:
				depth[c] = 1
				queue.append(c)
				break
	qh = 0
	while qh < queue.size():
		var c: int = queue[qh]
		qh += 1
		for d in range(6):
			var n: int = c + offsets[d]
			if pocket[n] == 1 and depth[n] == 0:
				depth[n] = mini(int(depth[c]) + 1, 252)
				queue.append(n)
	for c in hcells:
		if pocket[c] == 1:
			_ring[c] = int(depth[c]) + 3
			# Randfeld = Tiefe 1 an der EIGENEN Krone der Terrasse (Krone gezeichnet auf die Stufe des Feldes); am Fuss der Wand einer
			# hoeheren Terrasse (Krone hoeher) liegt nur Oberseite.
			var own_crown := false
			if depth[c] <= 1:
				for d in range(6):
					var n: int = c + offsets[d]
					if crown[n] == 1 and is_equal_approx(_flush[n], stand[c]):
						own_crown = true
						break
			_kind[c] = K_EDGE if own_crown else K_TOP
		elif crown[c] == 1:
			_ring[c] = 3
			_kind[c] = K_CROWN
		elif _ring[c] == 1:
			_kind[c] = K_HALDE_OUT
		elif _ring[c] == 2:
			_kind[c] = K_HALDE_IN
		else:
			_ring[c] = 4
			_kind[c] = K_CORE
	# 5. Massive = zusammenhaengende Sperrfelder + Taschen.
	_mid = PackedInt32Array()
	_mid.resize(count)
	_mid.fill(-1)
	var level_sets: Array = []
	for c0 in hcells:
		if _mid[c0] != -1:
			continue
		var id := massifs.size()
		_mid[c0] = id
		queue.clear()
		queue.append(c0)
		var mh := 0
		var top_pocket := 0.0
		var top_block := 0.0
		var levels := {}
		while mh < queue.size():
			var c: int = queue[mh]
			mh += 1
			if pocket[c] == 1:
				top_pocket = maxf(top_pocket, stand[c])
				levels[int(round(stand[c]))] = true
			else:
				top_block = maxf(top_block, stand[c])
			for d in range(6):
				var n: int = c + offsets[d]
				if (block[n] == 1 or pocket[n] == 1) and _mid[n] == -1:
					_mid[n] = id
					queue.append(n)
		var level_list: Array = levels.keys()
		level_list.sort()
		level_list.reverse()
		massifs.append({"id": id, "top_level": int(round(top_pocket if top_pocket > 0.0 else top_block)), "levels": level_list, "field_count": 0, "block_count": 0,
			"pocket_count": 0, "edge_count": 0, "top_count": 0, "land_centers": 0, "land_fields": 0, "land_areas": [], "has_landing": false, "kulisse": true})
	var centre := PackedByteArray()
	centre.resize(count)
	for c in hcells:
		var m: Dictionary = massifs[_mid[c]]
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
	# 6. Landeflaechen.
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
		var m: Dictionary = massifs[_mid[c0]]
		m["has_landing"] = true
		m["kulisse"] = false
		m["land_centers"] = int(m["land_centers"]) + area.size()
		(m["land_areas"] as Array).append(area.size())
		# Randstreifen (Rumpf) wird mit Breitensuche ueber freie Taschenfelder markiert.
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
			var m2: Dictionary = massifs[_mid[c]]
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


## Halde 1/2, Krone 3, Kern 4, Tasche = Tiefe + 3 (Randfeld 4, Oberseite ab 5); 0 = nicht Teil eines Massivs.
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


## Stufe, auf die eine Wandkrone gezeichnet wird (Stufe der hoechsten Nachbar-Tasche); 0 = keine Krone.
func flush_level_at(cell: Vector2i) -> float:
	var i := _index(cell)
	return float(_flush[i]) if i >= 0 else 0.0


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
