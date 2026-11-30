extends RefCounted
## Paket A4: Zusammenhangskomponenten des begehbaren Bodens (nur Gelaende: begehbar + Stufenregel explicit_hex_ramps_v1, ohne bewegliche
## Blocker). Beantwortet in O(1), ob ein Ziel ueberhaupt erreichbar sein kann: verschiedene Komponente = nie erreichbar (Blocker koennen
## einen Weg nur verschliessen, nie oeffnen). Damit sucht ein Gegner mit Ziel auf einer Insel (Massiv-Oberseite) nicht erst die ganze
## Bodenflaeche ab (GDScript-Rueckfall rund 4 s, inkrementell ueber viele Ticks), sondern meldet sofort "unreachable_target".
## Nur fuer Karten mit explicit_hex_ramps und Sechseck-Raster; sonst "unbekannt" (-1) und die Wegsuche laeuft wie bisher.
##
## Reviewfix P2 (docs/tasks/RF_P2_ERREICHBARKEIT_2026_11_30.md): Lebenszyklus und Vorbereitung.
##  - Besitz: Die Daten haengen als Meta an der konkreten TerrainRegistry (ein Ort/eine Karte = eine Registry). Zwei gleichzeitig aktive
##    Orte verdraengen sich nicht; mit der Registry wird auch die Tabelle freigegeben (kein statischer Cache, kein Leak). release()
##    gibt sie vorher frei (Ortsende).
##  - Gueltigkeit: nur an TerrainRegistry.get_navigation_open_revision() gebunden, NICHT an get_revision(). Diese Revision steigt nur,
##    wenn eine Aenderung Verbindungen OEFFNEN kann (Kacheln/Hoehen/Rampen/Raster, ein Feld wird begehbar). Deckung, Sicht, Objekthoehe
##    und reines Schliessen (Tor zu) lassen eine fertige Tabelle gueltig: sie ueberschaetzt dann nur den Zusammenhang, weist also nie
##    einen moeglichen Weg ab (verschiedene Komponente bleibt verschieden).
##  - Vorbereitung: advance() baut in Zeitscheiben (Standard 2 ms je Aufruf), ready_table() liefert nur eine gueltige fertige Tabelle.
##    Solange keine gueltige Tabelle existiert, liefert die Abfrage null/-1 und die budgetierte Wegsuche bleibt der korrekte Weg.
##    Eine veraltete Tabelle wird nie benutzt. for_registry() baut weiterhin synchron (Werkzeuge, Pruefer, Missionsvorbereitung).

const HEX = preload("res://scripts/terrain/hex_grid.gd")
const SELF_PATH := "res://scripts/terrain/terrain_connectivity.gd"
const RAMP_NONE := 255
const STATE_META := &"terrain_connectivity_state"
const DEFAULT_SLICE_USEC := 2000
const CHECK_EVERY := 512
const PH_INIT := 0
const PH_BOUNDS := 1
const PH_FILL := 2
const PH_LABEL := 3
const PH_DONE := 4

## Messzaehler fuer Pruefer: Anzahl und Anlass der Aufbauten (kein Gameplay-Zustand).
static var _stats := {"builds": 0, "restarts": 0, "build_msec": 0.0, "log": []}

var supported := false
var build_msec := 0.0
var build_slices := 0
var component_count := 0
## Revision (TerrainRegistry.get_navigation_open_revision), fuer die diese Tabelle gebaut wurde.
var open_revision := -1

var _q_min := 0
var _r_min := 0
var _w := 0
var _h := 0
var _label := PackedInt32Array()
# Aufbauzustand (nur waehrend des Aufbaus belegt)
var _phase := PH_INIT
var _tiles: Array = []
var _cursor := 0
var _low := Vector2i(2147483647, 2147483647)
var _high := Vector2i(-2147483647, -2147483647)
var _walk := PackedByteArray()
var _stand := PackedFloat32Array()
var _ramp := PackedByteArray()
var _offsets := PackedInt32Array()
var _queue := PackedInt32Array()
var _head := 0
var _scan := 0
var _next_label := 0
var _comp_open := false


## Je Registry: fertige Tabelle und ein laufender Aufbau. Haengt als Meta an der Registry (Lebenszyklus = Registry).
class State extends RefCounted:
	var table = null
	var builder = null
	var started_reason := ""


## Blockierend: liefert die fuer die aktuelle Revision gueltige Tabelle (baut sie bei Bedarf sofort ganz).
static func for_registry(registry):
	if registry == null:
		return null
	var state: State = _state_of(registry)
	var revision: int = _open_revision_of(registry)
	var table = state.table
	if table != null and table.open_revision == revision:
		return table
	var builder = state.builder
	if builder == null or builder.open_revision != revision:
		builder = _begin(state, registry, revision, "blockierend")
	builder.step(registry, 0)
	_publish(state, builder, registry)
	return state.table


## Nur lesen: gueltige fertige Tabelle oder null. Baut nie.
static func ready_table(registry):
	if registry == null or not (registry is Object) or not registry.has_meta(STATE_META):
		return null
	var state: State = registry.get_meta(STATE_META)
	var table = state.table
	if table != null and table.open_revision == _open_revision_of(registry):
		return table
	return null


## In Zeitscheiben vorbereiten: ein Aufruf arbeitet hoechstens ~budget_usec. Liefert die gueltige fertige Tabelle oder null.
static func advance(registry, budget_usec: int = DEFAULT_SLICE_USEC):
	if registry == null or not (registry is Object):
		return null
	var state: State = _state_of(registry)
	var revision: int = _open_revision_of(registry)
	var table = state.table
	if table != null and table.open_revision == revision:
		return table
	var builder = state.builder
	if builder != null and builder.open_revision != revision:
		# Waehrenddessen wurde etwas geoeffnet: Teilergebnis ist unbrauchbar.
		_stats["restarts"] = int(_stats["restarts"]) + 1
		state.builder = null
		builder = null
	if builder == null:
		builder = _begin(state, registry, revision, "erster_aufbau" if state.table == null else "oeffnende_aenderung")
	builder.step(registry, maxi(1, budget_usec))
	_publish(state, builder, registry)
	return ready_table(registry)


## Ortsende: Tabelle und laufenden Aufbau dieser Registry sofort freigeben (sonst mit der Registry).
static func release(registry) -> void:
	if registry != null and registry is Object and registry.has_meta(STATE_META):
		registry.remove_meta(STATE_META)


static func get_stats() -> Dictionary:
	return _stats.duplicate(true)


static func reset_stats() -> void:
	_stats = {"builds": 0, "restarts": 0, "build_msec": 0.0, "log": []}


static func _state_of(registry) -> State:
	if registry.has_meta(STATE_META):
		return registry.get_meta(STATE_META)
	var state := State.new()
	registry.set_meta(STATE_META, state)
	return state


static func _open_revision_of(registry) -> int:
	if registry.has_method("get_navigation_open_revision"):
		return int(registry.call("get_navigation_open_revision"))
	return int(registry.call("get_revision"))


static func _begin(state: State, registry, revision: int, reason: String):
	var builder = load(SELF_PATH).new()
	builder.open_revision = revision
	state.builder = builder
	state.started_reason = reason
	return builder


static func _publish(state: State, builder, registry) -> void:
	if builder._phase != PH_DONE:
		return
	state.builder = null
	if builder.open_revision != _open_revision_of(registry):
		# Aenderung zwischen letzter Scheibe und Abschluss: nicht veroeffentlichen, spaeter neu beginnen.
		_stats["restarts"] = int(_stats["restarts"]) + 1
		return
	state.table = builder
	_stats["builds"] = int(_stats["builds"]) + 1
	_stats["build_msec"] = float(_stats["build_msec"]) + builder.build_msec
	var log: Array = _stats["log"]
	if log.size() < 64:
		log.append({"reason": state.started_reason, "owner_id": registry.get_instance_id(), "revision": builder.open_revision, "msec": builder.build_msec, "slices": builder.build_slices})


## Aufbau komplett und synchron (wie bisher).
func build(registry) -> void:
	open_revision = _open_revision_of(registry)
	_phase = PH_INIT
	step(registry, 0)


## Eine Zeitscheibe des Aufbaus; budget_usec <= 0 = unbegrenzt. true = fertig.
func step(registry, budget_usec: int) -> bool:
	if _phase == PH_DONE:
		return true
	var started := Time.get_ticks_usec()
	var deadline := started + budget_usec if budget_usec > 0 else -1
	while _phase != PH_DONE:
		var finished := true
		match _phase:
			PH_INIT:
				_step_init(registry)
			PH_BOUNDS:
				finished = _step_bounds(deadline)
			PH_FILL:
				finished = _step_fill(registry, deadline)
			PH_LABEL:
				finished = _step_label(deadline)
		if not finished:
			break
		if deadline >= 0 and _phase != PH_DONE and Time.get_ticks_usec() >= deadline:
			break
	build_slices += 1
	build_msec += float(Time.get_ticks_usec() - started) / 1000.0
	return _phase == PH_DONE


func _finish_unsupported() -> void:
	supported = false
	_release_build_state()
	_phase = PH_DONE


func _release_build_state() -> void:
	_tiles = []
	_walk = PackedByteArray()
	_stand = PackedFloat32Array()
	_ramp = PackedByteArray()
	_offsets = PackedInt32Array()
	_queue = PackedInt32Array()


func _step_init(registry) -> void:
	supported = false
	_cursor = 0
	if registry.call("get_grid_topology") != HEX.TOPOLOGY_ID:
		_finish_unsupported()
		return
	_tiles = registry.call("get_all_tiles")
	if _tiles.is_empty():
		_finish_unsupported()
		return
	_phase = PH_BOUNDS


func _step_bounds(deadline: int) -> bool:
	var count := _tiles.size()
	var work := 0
	while _cursor < count:
		var tile = _tiles[_cursor]
		_cursor += 1
		if not tile.explicit_hex_ramps:
			_finish_unsupported()
			return true
		_low = _low.min(tile.grid_position)
		_high = _high.max(tile.grid_position)
		work += 1
		if work >= CHECK_EVERY:
			work = 0
			if deadline >= 0 and Time.get_ticks_usec() >= deadline:
				return false
	_q_min = _low.x - 1
	_r_min = _low.y - 1
	_w = _high.x - _low.x + 3
	_h = _high.y - _low.y + 3
	var cells := _w * _h
	_walk = PackedByteArray()
	_walk.resize(cells)
	_stand = PackedFloat32Array()
	_stand.resize(cells)
	_ramp = PackedByteArray()
	_ramp.resize(cells)
	_ramp.fill(RAMP_NONE)
	_cursor = 0
	_phase = PH_FILL
	return true


func _step_fill(registry, deadline: int) -> bool:
	var count := _tiles.size()
	var work := 0
	while _cursor < count:
		var tile = _tiles[_cursor]
		_cursor += 1
		var cell: Vector2i = tile.grid_position
		var i := (cell.y - _r_min) * _w + (cell.x - _q_min)
		if bool(registry.call("is_walkable", cell)):
			_walk[i] = 1
			_stand[i] = float(tile.height_level)
			if int(tile.ramp_direction) >= 0:
				# Explizite Rampe: Stufe + Richtungen wie TerrainTileData._endpoint_height; ungueltige Rampe (zu hoch) nie begehbar.
				if int(tile.ramp_direction) < 6 and int(tile.height_level) < 16:
					_ramp[i] = int(tile.ramp_direction)
				else:
					_walk[i] = 0
		work += 1
		if work >= CHECK_EVERY:
			work = 0
			if deadline >= 0 and Time.get_ticks_usec() >= deadline:
				return false
	_offsets = PackedInt32Array()
	for d in range(6):
		var dir: Vector2i = HEX.DIRECTIONS[d]
		_offsets.append(dir.y * _w + dir.x)
	_label = PackedInt32Array()
	_label.resize(_w * _h)
	_label.fill(-1)
	_tiles = []
	_queue = PackedInt32Array()
	_head = 0
	_scan = 0
	_next_label = 0
	_comp_open = false
	_phase = PH_LABEL
	return true


func _step_label(deadline: int) -> bool:
	var count := _w * _h
	var work := 0
	while true:
		if _comp_open and _head >= _queue.size():
			_comp_open = false
			_next_label += 1
			_queue.clear()
			_head = 0
		if not _comp_open:
			while _scan < count and (_walk[_scan] == 0 or _label[_scan] != -1):
				_scan += 1
				work += 1
				if work >= CHECK_EVERY:
					work = 0
					if deadline >= 0 and Time.get_ticks_usec() >= deadline:
						return false
			if _scan >= count:
				break
			_label[_scan] = _next_label
			_queue.append(_scan)
			_comp_open = true
		var i: int = _queue[_head]
		_head += 1
		for d in range(6):
			var j: int = i + _offsets[d]
			if _walk[j] == 0 or _label[j] != -1:
				continue
			var a := _endpoint(i, d, _stand, _ramp)
			var b := _endpoint(j, (d + 3) % 6, _stand, _ramp)
			if absf(a - b) < 0.0001:
				_label[j] = _next_label
				_queue.append(j)
		work += 1
		if work >= CHECK_EVERY:
			work = 0
			if deadline >= 0 and Time.get_ticks_usec() >= deadline:
				return false
	component_count = _next_label
	supported = true
	_release_build_state()
	_phase = PH_DONE
	return true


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
