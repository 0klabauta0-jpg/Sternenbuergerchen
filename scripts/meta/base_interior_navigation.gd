class_name BaseInteriorNavigation
extends RefCounted
## Static authored clearance map. Original coarse MapData remains render authority.
const CAMPAIGN_BASE_PATH := "res://maps/campaign_intro_base.json"
const FIELD_ASSET_SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const BUNK_SIZE := Vector3(0.94, 0.48, 2.10) * FIELD_ASSET_SCALE.HOME_UNITS_PER_METER
const BUNK_PILLOW := Vector3(0.61, 0.12, 0.36) * FIELD_ASSET_SCALE.HOME_UNITS_PER_METER
const BUNK_CLEARANCE := 0.18
const BUNK_APPROACH := 0.66
const BUNK_SLEEP_HEIGHT := 0.57 * FIELD_ASSET_SCALE.HOME_UNITS_PER_METER
const BUNK_SLEEP_PIVOT := 0.30
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const NAV_PATH := "res://maps/base_interior_navigation.json"
const SCALE := 4
const STRUCTURE_BLOCKING = preload("res://scripts/meta/structure_model_blocking.gd")
const MODULAR_GEOMETRY = preload("res://scripts/meta/modular_base_geometry.gd")
## Diagnostik fuer doppelte Layout-Dateilesevorgaenge beim Basisaufbau.
static var layout_file_read_count: int = 0
static func supports(base_path: String) -> bool:
 return base_path.get_file() in ["campaign_intro_base.json", "homebase_frontier_exploration.json"]
## D6 (Ladezeit, 05.12.2026): Die feine Basiskarte (27 MB, rund 150 000 Felder) kostet beim Basisaufbau rund 4 s auf dem Hauptfaden.
## Der Ladedienst stoesst ihren Bau beim Szenenwechsel an; er laeuft im WorkerThreadPool parallel zum Hintergrundladen der Szene.
## load_map uebernimmt das Ergebnis genau einmal (frisches Objekt wie bisher, die Aufrufer veraendern es). Nur reine Daten (Datei,
## JSON, RefCounted), kein Szenenbaum.
static var _prefetch_task_id: int = -1
static var _prefetch_path: String = ""
static var _prefetch_box: Array = []
## Diagnostik: wie oft load_map ein vorab gebautes Ergebnis uebernommen hat.
static var prefetch_hit_count: int = 0
## Diagnostik: Dauer des letzten load_map-Aufrufs auf dem aufrufenden Faden (Mikrosekunden, Warten auf den Vorabbau eingeschlossen).
static var last_load_map_usec: int = 0
const START_REQUEST_META: StringName = &"game_start_request_v1"
## Stoesst den Vorabbau an, wenn die anstehende Meta-Szene eine Basis mit Personal aufbaut (Kampagne, Skirmish mit Vorgabe oder
## Punktekauf, siehe singleplayer_runtime_adapter.configure). Liest nur die Startanfrage am Baum. Rueckgabe: ob ein Bau laeuft.
static func request_prefetch_for_start(tree: SceneTree) -> bool:
 if tree == null or tree.root == null: return false
 var request: Variant = tree.root.get_meta(START_REQUEST_META, {})
 if not request is Dictionary: return false
 var mode := String(request.get("mode", ""))
 if mode != "campaign" and not (mode == "skirmish" and (request.has("preset_id") or request.has("points_draft"))): return false
 return request_prefetch(CAMPAIGN_BASE_PATH)
static func request_prefetch(base_path: String) -> bool:
 if _prefetch_task_id >= 0 and _prefetch_path == base_path: return true
 discard_prefetch()
 var box: Array = [null]
 _prefetch_box = box
 _prefetch_path = base_path
 _prefetch_task_id = WorkerThreadPool.add_task(func() -> void: box[0] = _build_map(base_path), false, "Basiskarte vorab")
 return true
## Verwirft einen nicht abgeholten Vorabbau (wartet ihn ab, jeder Auftrag muss einmal abgewartet werden).
static func discard_prefetch() -> void:
 if _prefetch_task_id >= 0: WorkerThreadPool.wait_for_task_completion(_prefetch_task_id)
 _prefetch_task_id = -1
 _prefetch_path = ""
 _prefetch_box = []
static func has_pending_prefetch() -> bool:
 return _prefetch_task_id >= 0
## Ob der angestossene Vorabbau fertig ist (load_map wartet dann nicht). Ohne Vorabbau false.
static func is_prefetch_ready() -> bool:
 return _prefetch_task_id >= 0 and WorkerThreadPool.is_task_completed(_prefetch_task_id)
static func load_map(base_path: String):
 var started := Time.get_ticks_usec()
 var data = _take_or_build_map(base_path)
 last_load_map_usec = Time.get_ticks_usec() - started
 return data
static func _take_or_build_map(base_path: String):
 if _prefetch_task_id >= 0 and _prefetch_path == base_path:
  WorkerThreadPool.wait_for_task_completion(_prefetch_task_id)
  var prefetched = _prefetch_box[0] if not _prefetch_box.is_empty() else null
  _prefetch_task_id = -1
  _prefetch_path = ""
  _prefetch_box = []
  if prefetched != null:
   prefetch_hit_count += 1
   return prefetched
 return _build_map(base_path)
static func _build_map(base_path: String):
 var data = MAP.load_from_file(NAV_PATH if supports(base_path) else base_path)
 if base_path.get_file() == "campaign_intro_base.json":
  preload("res://scripts/terrain/homebase_rock_rules.gd").apply_fine(data)
 if supports(base_path): STRUCTURE_BLOCKING.apply_to_map(data)
 return data
static func layout(base_path: String, navigation_map: RefCounted = null) -> Dictionary:
 var uses_interior_map := supports(base_path)
 var result: Dictionary
 if navigation_map != null:
  result = navigation_map.get_authoring_dictionary("homebase_exploration")
 else:
  layout_file_read_count += 1
  var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base_path))
  if uses_interior_map:
   layout_file_read_count += 1
   source = JSON.parse_string(FileAccess.get_file_as_string(NAV_PATH))
  result = Dictionary(source.get("homebase_exploration", {})).duplicate(true)
 if uses_interior_map:
  # Terminal-Lagen aus data/visual/structure_model_overrides.json überlagern die Karte.
  STRUCTURE_BLOCKING.apply_to_layout(result)
 return result
static func plane_at_grid(grid: Vector2i) -> Vector3:
 return Vector3((float(grid.x)+float(grid.y)*.5)/SCALE,0,float(grid.y)*sqrt(3.0)*.5/SCALE)
static func standing_y(plane: Vector3) -> float:
 if Rect2(10.6,4.10,3.8,3.92).has_point(Vector2(plane.x,plane.z)): return .165
 if Rect2(24.61,4.15,5.78,3.83).has_point(Vector2(plane.x,plane.z)): return .19
 return 0.0

# Derived graph cache: TerrainRegistry retains all navigation facts. The graph is
# rebuilt only when that registry revision changes; no scene/mesh/physics query.
var _graph := AStar2D.new()
var _graph_terrain
var _graph_revision := -1
var _graph_ids: Dictionary = {}
var _graph_world: Dictionary = {}
var _graph_build_ms := 0.0
var _field_beds: Array = []
var _housing: Array = []
var _craft_rectangles: Array[Rect2] = []
var _modular_rooms: Array = []
var _modular_beds: Array = []
var _field_disabled: Array[int] = []
var _clearance_revision := 0
var _clearance_cells: Array[Vector2i] = []
func set_modular_geometry(rooms: Array, beds: Array) -> void:
 _modular_rooms = rooms.duplicate(true)
 _modular_beds = beds.duplicate(true)
 _apply_field_beds()
func set_craft_rectangles(rectangles: Array[Rect2]) -> void:
 if _craft_rectangles==rectangles:return
 _craft_rectangles=rectangles.duplicate()
 _apply_field_beds()
func set_campaign_housing(houses: Array) -> void:
 _housing = houses.duplicate(true)
 _apply_field_beds()
func set_field_beds(beds: Array) -> void:
 _field_beds = beds.duplicate(true)
 _apply_field_beds()
func _apply_field_beds() -> void:
 for id: int in _field_disabled:
  if _graph.has_point(id): _graph.set_point_disabled(id, false)
 _field_disabled.clear()
 for housing: Dictionary in _housing:
  var raw: Array = housing.get("nav_delta", [])
  if raw.size() != 2: continue
  var delta := Vector2i(int(raw[0]), int(raw[1]))
  for x in range(12, 59):
   for y in range(14, 43):
    var source := Vector2i(x, y)
    var source_plane := plane_at_grid(source)
    if not Rect2(9.0, 3.0, 7.0, 6.0).has_point(Vector2(source_plane.x, source_plane.z)): continue
    var target := source + delta
    # Wandfelder der alten Habitat-Karte: vom Pod freigegebene Felder zaehlen weiter als Wand der Container.
    if (_graph_terrain.is_walkable(source) and not STRUCTURE_BLOCKING.was_made_walkable(_graph_terrain.get_tile_at_grid(source))) or not _graph_ids.has(target): continue
    var point: int = _graph_ids[target]
    _graph.set_point_disabled(point, true)
    _field_disabled.append(point)
 for bed: Dictionary in _field_beds:
  if bed.get("visual_kind", "") != "field_bunk": continue
  var pos: Array = bed.sleep_plane
  var half_size := Vector2(BUNK_SIZE.x, BUNK_SIZE.z) * 0.5 + Vector2.ONE * BUNK_CLEARANCE
  var bounds := Rect2(Vector2(float(pos[0]), float(pos[1])) - half_size, half_size * 2.0)
  var low_y := floori(bounds.position.y * SCALE / (sqrt(3.0) * 0.5))
  var high_y := ceili(bounds.end.y * SCALE / (sqrt(3.0) * 0.5))
  for y in range(low_y, high_y + 1):
   var low_x := floori(bounds.position.x * SCALE - y * 0.5)
   var high_x := ceili(bounds.end.x * SCALE - y * 0.5)
   for x in range(low_x, high_x + 1):
    var grid := Vector2i(x, y)
    if not _graph_ids.has(grid): continue
    var id: int = _graph_ids[grid]
    if bounds.has_point(_graph.get_point_position(id)):
     _graph.set_point_disabled(id, true)
     _field_disabled.append(id)
 for room: Dictionary in _modular_rooms:
  var center: Vector2 = MODULAR_GEOMETRY.center(room)
  var low_y := floori((center.y-3.25)*SCALE/(sqrt(3.0)*0.5))-1
  var high_y := ceili((center.y+3.25)*SCALE/(sqrt(3.0)*0.5))+1
  for y in range(low_y,high_y+1):
   var low_x := floori((center.x-3.25)*SCALE-float(y)*0.5)-1
   var high_x := ceili((center.x+3.25)*SCALE-float(y)*0.5)+1
   for x in range(low_x,high_x+1):
    var grid:=Vector2i(x,y)
    if not _graph_ids.has(grid):continue
    var id:int=_graph_ids[grid]
    if MODULAR_GEOMETRY.wall_blocks(room,_graph.get_point_position(id)):
     _graph.set_point_disabled(id,true)
     _field_disabled.append(id)
 for bed: Dictionary in _modular_beds:
  var raw: Array=bed.get("sleep_plane",[])
  if raw.size()!=2:continue
  var origin:=MODULAR_GEOMETRY.plane_grid(Vector2(float(raw[0]),float(raw[1])))
  for x in range(origin.x-10,origin.x+11):
   for y in range(origin.y-10,origin.y+11):
    var grid:=Vector2i(x,y)
    if not _graph_ids.has(grid):continue
    var id:int=_graph_ids[grid]
    if MODULAR_GEOMETRY.bed_blocks(bed,_graph.get_point_position(id)):
     _graph.set_point_disabled(id,true)
     _field_disabled.append(id)
 # Neue Gebaeudemodelle (data/visual/structure_model_overrides.json): Waende/Grundrisse sperren.
 var blocking_rects: Array[Rect2] = _craft_rectangles.duplicate()
 blocking_rects.append_array(STRUCTURE_BLOCKING.blocked_rects())
 for rect: Rect2 in blocking_rects:
  # Raster only the conservative local AABB, not the complete base graph.
  var first := rect.position
  var last := rect.end
  var low_y := floori(first.y*SCALE/(sqrt(3.0)*0.5))-1
  var high_y := ceili(last.y*SCALE/(sqrt(3.0)*0.5))+1
  for y in range(low_y,high_y+1):
   var low_x := floori(first.x*SCALE-float(y)*0.5)-1
   var high_x := ceili(last.x*SCALE-float(y)*0.5)+1
   for x in range(low_x,high_x+1):
    var grid:=Vector2i(x,y)
    if not _graph_ids.has(grid):continue
    var id:int=_graph_ids[grid]
    if rect.has_point(_graph.get_point_position(id)):
     _graph.set_point_disabled(id,true)
     _field_disabled.append(id)
 _clearance_cells.clear()
 var seen := {}
 for point: int in _field_disabled:
  var cell: Vector2i = _graph_terrain.world_to_grid(_graph_world[point])
  if not seen.has(cell):
   seen[cell] = true
   _clearance_cells.append(cell)
 _clearance_revision += 1

## Ist das Feld im Wegegraph vorhanden und nicht gesperrt (Wand, Moebel, Schiff, Grundriss)?
func is_grid_open(grid: Vector2i) -> bool:
 if _graph_terrain == null or not _graph_ids.has(grid): return false
 return not _graph.is_point_disabled(int(_graph_ids[grid]))

func get_ground_clearance_mask() -> Dictionary:
 if not is_instance_valid(_graph_terrain): return {"ok":false,"reason":"base_clearance_unavailable"}
 return {"ok":true,"registry_id":_graph_terrain.get_instance_id(),"source_signature":str([_graph_revision,_clearance_revision]),"blocked_cells":_clearance_cells.duplicate()}

func configure_graph(terrain) -> void:
 if terrain == _graph_terrain and _graph_revision == int(terrain.get_revision()): return
 var begin := Time.get_ticks_usec()
 _graph_terrain = terrain
 _graph_revision = int(terrain.get_revision())
 _graph.clear();_graph_ids.clear();_graph_world.clear();_field_disabled.clear()
 var id := 0
 for tile in terrain.get_all_tiles():
  if not terrain.is_walkable(tile.grid_position): continue
  _graph_ids[tile.grid_position] = id
  _graph_world[id] = Vector2(tile.world_position)
  var plane := plane_at_grid(tile.grid_position)
  _graph.add_point(id,Vector2(plane.x,plane.z))
  id += 1
 for pos: Vector2i in _graph_ids:
  for direction in [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,1)]:
   var neighbor: Vector2i = pos + direction
   if _graph_ids.has(neighbor):_graph.connect_points(int(_graph_ids[pos]),int(_graph_ids[neighbor]))
 _apply_field_beds()
 _graph_build_ms = (Time.get_ticks_usec()-begin)/1000.0
func find_world_path(from_world: Vector2,to_world: Vector2) -> Array:
 if _graph_terrain == null:return []
 configure_graph(_graph_terrain)
 var from_grid: Vector2i = _graph_terrain.world_to_grid(from_world)
 var to_grid: Vector2i = _graph_terrain.world_to_grid(to_world)
 if not _graph_ids.has(from_grid) or not _graph_ids.has(to_grid):return []
 if _graph.is_point_disabled(int(_graph_ids[from_grid])) or _graph.is_point_disabled(int(_graph_ids[to_grid])):return []
 var result: Array = []
 for id in _graph.get_id_path(int(_graph_ids[from_grid]),int(_graph_ids[to_grid])):
  result.append(_graph_world[id])
 return result
func nearest_available_world(from_world: Vector2) -> Vector2:
 if _graph_terrain == null: return from_world
 configure_graph(_graph_terrain)
 var origin: Vector2i = _graph_terrain.world_to_grid(from_world)
 var best := from_world
 var distance := INF
 for x in range(origin.x-12, origin.x+13):
  for y in range(origin.y-12, origin.y+13):
   var grid := Vector2i(x,y)
   if not _graph_ids.has(grid) or _graph.is_point_disabled(int(_graph_ids[grid])): continue
   var world: Vector2 = _graph_terrain.grid_to_world(grid)
   var d := from_world.distance_squared_to(world)
   if d < distance: distance = d; best = world
 return best
func is_available_world(world: Vector2) -> bool:
 if _graph_terrain == null: return false
 configure_graph(_graph_terrain)
 var grid: Vector2i = _graph_terrain.world_to_grid(world)
 return _graph_ids.has(grid) and not _graph.is_point_disabled(int(_graph_ids[grid]))
func get_graph_diagnostics() -> Dictionary:
 return {"points":_graph.get_point_count(),"build_ms":_graph_build_ms,"terrain_revision":_graph_revision}
