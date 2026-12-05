extends RefCounted
## Cold authoring transactions on MapData. No UI or live-simulation ownership.
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const INNENRAUM = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const OUTPOST_BLOCKING = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const CATALOG_PATH := "res://data/frontier_building_visual_catalog.json"
const FIELDS := ["type_id","object_type_id","walkable","blocks_los","cover_value","height_level","ramp_direction","explicit_hex_ramps","regional_grade","surface_type","edge_type","object_height","object_rotation_degrees","object_scale"]
static var _catalog: Dictionary = {}

static func catalog() -> Dictionary:
	if _catalog.is_empty(): _catalog = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	return _catalog

static func supported(asset_id: String) -> bool:
	return catalog().has(asset_id)

## Editor S5: begehbare Bausteine (Polisa-Laeden) sind als Ganzes waehl-, dreh-, skalier- und verschiebbar,
## sperren aber keine Felder und kollidieren nicht mit anderen Gebaeuden (wie Polisa: reine Darstellung).
static func walkable(asset_id: String) -> bool:
	return bool(Dictionary(catalog().get(asset_id, {})).get("begehbar", false))

static func fields(tile) -> Dictionary:
	var result: Dictionary = {}
	for key in FIELDS: result[key] = tile.get(key)
	return result

static func set_fields(tile, values: Dictionary) -> void:
	for key in FIELDS:
		if values.has(key): tile.set(key, values[key])

static func key_at(grid: Vector2i) -> String:
	return "%d,%d" % [grid.x,grid.y]

static func grid_at(key: String) -> Vector2i:
	var parts := key.split(",")
	return Vector2i(int(parts[0]),int(parts[1]))

static func plane(map, grid: Vector2i) -> Vector2:
	return HEX.axial_to_plane(Vector2(grid)) if map.get_grid_topology() == HEX.TOPOLOGY_ID else Vector2(grid)

static func hull(prop: Dictionary) -> PackedVector2Array:
	var entry: Dictionary = catalog().get(String(prop.get("asset_id","")),{})
	if entry.is_empty(): return PackedVector2Array()
	var lo: Array = entry.min
	var hi: Array = entry.max
	var center: Array = prop.center
	var transform := Transform2D(-deg_to_rad(float(prop.get("rotation_degrees",0.0))),Vector2(float(center[0]),float(center[1])))
	var scale_value := float(prop.get("scale",1.0))
	var polygon := PackedVector2Array()
	for point in [Vector2(lo[0],lo[2]),Vector2(hi[0],lo[2]),Vector2(hi[0],hi[2]),Vector2(lo[0],hi[2])]:
		polygon.append(transform * (point * scale_value))
	return polygon

static func _area(polygon: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(polygon.size()): sum += polygon[i].cross(polygon[(i+1)%polygon.size()])
	return absf(sum)*.5

static func _intersects(a: PackedVector2Array,b: PackedVector2Array) -> bool:
	for polygon in Geometry2D.intersect_polygons(a,b):
		if _area(polygon) > .000001: return true
	return false

static func _cell_polygon(map, grid: Vector2i) -> PackedVector2Array:
	var center:=plane(map,grid)
	return HEX.corners(center) if map.get_grid_topology()==HEX.TOPOLOGY_ID else PackedVector2Array([center+Vector2(-.5,-.5),center+Vector2(.5,-.5),center+Vector2(.5,.5),center+Vector2(-.5,.5)])

static func footprint(map, prop: Dictionary) -> Array:
	var polygon := hull(prop)
	var minimum := Vector2(INF,INF)
	var maximum := Vector2(-INF,-INF)
	var hex: bool = map.get_grid_topology()==HEX.TOPOLOGY_ID
	for point in polygon:
		var axial: Vector2 = HEX.plane_to_axial(point) if hex else point
		minimum=minimum.min(axial); maximum=maximum.max(axial)
	var result: Array=[]
	for x in range(floori(minimum.x)-1,ceili(maximum.x)+2):
		for y in range(floori(minimum.y)-1,ceili(maximum.y)+2):
			if _intersects(polygon,_cell_polygon(map,Vector2i(x,y))): result.append([x,y])
	return result

## Feld unter der Mitte des Gebaeudes (beim Setzen/Verschieben das angeklickte Feld).
static func anchor_grid(map, prop: Dictionary) -> Vector2i:
	var center: Array=prop.get("center",[0.0,0.0])
	var point:=Vector2(float(center[0]),float(center[1]))
	return HEX.round_axial(HEX.plane_to_axial(point)) if map.get_grid_topology()==HEX.TOPOLOGY_ID else Vector2i(roundi(point.x),roundi(point.y))

## Randdicke begehbarer Bausteine in Ebeneneinheiten (Feldabstand 1), wenn der Katalog kein "rand_dicke" nennt.
const EDGE_DEPTH := 0.5

## Huelle, um die Randdicke nach innen versetzt; leer, wenn kein Innenraum bleibt.
static func inner_hull(prop: Dictionary) -> PackedVector2Array:
	var depth := float(Dictionary(catalog().get(String(prop.get("asset_id","")),{})).get("rand_dicke",EDGE_DEPTH))
	var parts: Array=Geometry2D.offset_polygon(hull(prop),-depth,Geometry2D.JOIN_MITER)
	return parts[0] if parts.size()==1 else PackedVector2Array()

## ED5 Einbauten (05.12.2026): Begehbare Bausteine mit Wandmodus-Eintrag in gebaeude_innenraum.json (die Polisa-Laeden)
## sperren im Editor genau die Felder, die der Einsatz sperrt (Wandband mit Tuerluecke, Einbauten, Innenfelder ohne Weg zur Tuer).
## Einzige Quelle ist gebaeude_innenraum.gd::wall_mode_cells_for_prop mit der Zellgroesse des Einsatzes; hier nur ein
## abgeleiteter Zwischenspeicher je Pfad, Mitte, Massstab und Drehung. Nur Hexkarten (der Einsatzweg rechnet axial).
## Rueckgabe {"wall": {Vector2i: true}, "door": {Vector2i: true}, "cells": cells()} oder {} ohne Wandmodus (dann gilt die
## Huellen-Regel unten).
static var _wall_mode_cache: Dictionary = {}
static var _cell_size := -1.0

static func wall_mode_cells(map, prop: Dictionary) -> Dictionary:
	if map==null or map.get_grid_topology()!=HEX.TOPOLOGY_ID or not walkable(String(prop.get("asset_id",""))): return {}
	var path := String(prop.get("path",""))
	if path.is_empty(): return {}
	var key := "%s|%s|%s|%s" % [path,str(prop.get("center",[])),str(prop.get("scale",1.0)),str(prop.get("rotation_degrees",0.0))]
	if _wall_mode_cache.has(key): return _wall_mode_cache[key]
	if _cell_size<0.0: _cell_size=OUTPOST_BLOCKING.cell_size()
	var cells: Dictionary=INNENRAUM.wall_mode_cells_for_prop(prop,_cell_size)
	var result: Dictionary={}
	if not cells.is_empty():
		var wall: Dictionary={}
		for grid in cells.wall: wall[grid]=true
		var door: Dictionary={}
		for grid in cells.door: door[grid]=true
		result={"wall":wall,"door":door,"cells":cells}
	if _wall_mode_cache.size()>256: _wall_mode_cache.clear()
	_wall_mode_cache[key]=result
	return result

## ED5 Nacharbeit: Kennung des Wandmodus-Ladens, zu dessen Tuer das Feld gehoert (Tuerfelder bleiben frei begehbar), sonst "".
static func door_shop_id(map, grid: Vector2i) -> String:
	if map==null or map.get_grid_topology()!=HEX.TOPOLOGY_ID: return ""
	for prop in Array(map.get_place_presentation().get("props",[])):
		var cells:=wall_mode_cells(map,prop)
		if not cells.is_empty() and Dictionary(cells.door).has(grid): return String(prop.get("building_id",""))
	return ""

## Feld eines begehbaren Ladens, auf dem Hoehe, Rampe und Klippe gesperrt sind: Grundriss (reserved_grids) und Tuerfelder.
## Ein Durchlauf ueber die Requisiten (eine Kopie der Darstellung je Aufruf).
static func height_locked_shop_id(map, grid: Vector2i) -> String:
	var hits:=walkable_shops_touching(map,[grid])
	return String(hits[0]) if not hits.is_empty() else ""

## Kennungen begehbarer Laeden, deren Grundriss oder Tuer eines der Felder enthaelt (fuer Hoehensperre und Zugangsmeldung).
static func walkable_shops_touching(map, grids: Array) -> Array:
	var result: Array=[]
	if map==null or grids.is_empty(): return result
	for prop in Array(map.get_place_presentation().get("props",[])):
		if not walkable(String(prop.get("asset_id",""))): continue
		var hit:=false
		var cells:=wall_mode_cells(map,prop)
		for grid in grids:
			if not cells.is_empty() and Dictionary(cells.door).has(grid): hit=true; break
		if not hit:
			for cell in Array(prop.get("reserved_grids",[])):
				if grids.has(Vector2i(int(cell[0]),int(cell[1]))): hit=true; break
		if hit: result.append(String(prop.get("building_id","")))
	return result

## ED5 Nacharbeit: Wandmodus-Laeden der Karte, deren Innenraum man im Einsatz von aussen nicht erreicht. Wand-, Tuer- und
## Innenfelder kommen aus derselben Abfrage (gebaeude_innenraum), begehbar ist ein Feld wie im Einsatz: Kachel begehbar
## (Objekte, Mauern, Gebaeude der Karte sperren) und keine Wand oder kein Einbau irgendeines Ladens. Hoehenunterschiede und
## Sperrhuellen von Aussenposten-Modellen beruecksichtigt der Editor nicht.
static func closed_shops(map) -> Array:
	var result: Array=[]
	if map==null or map.get_grid_topology()!=HEX.TOPOLOGY_ID: return result
	var shops: Array=[]
	var blocked: Dictionary={}
	var interiors: Dictionary={}
	for prop in Array(map.get_place_presentation().get("props",[])):
		var cells:=wall_mode_cells(map,prop)
		if cells.is_empty(): continue
		shops.append([String(prop.get("building_id","")),cells])
		blocked.merge(Dictionary(cells.wall))
		interiors.merge(Dictionary(cells.door))
		for grid in Array(Dictionary(cells.cells).inner): interiors[grid]=true
	if shops.is_empty(): return result
	var is_free:=func(grid: Vector2i) -> bool:
		if blocked.has(grid): return false
		var tile=map.get_tile_at_grid(grid)
		return tile!=null and bool(tile.walkable)
	for shop in shops:
		if INNENRAUM.reachable_inner(Dictionary(shop[1]).cells,is_free,24,interiors).is_empty(): result.append(shop[0])
	return result

## Feld, das ein begehbarer Baustein im Editor sperrt (fuer Wandmodus auch ausserhalb von reserved_grids).
static func _owns_grid(map, prop: Dictionary, grid: Vector2i) -> bool:
	var cells:=wall_mode_cells(map,prop)
	if not cells.is_empty(): return Dictionary(cells.wall).has(grid)
	for cell in Array(prop.get("reserved_grids",[])):
		if Vector2i(int(cell[0]),int(cell[1]))==grid: return owns_reserved_grid(map,prop,grid)
	return false

## ED5 (05.12.2026, Nacharbeit): Gehoert ein Feld aus reserved_grids im Editor zum Gebaeude? Nicht begehbare Gebaeude: immer.
## Begehbare Bausteine mit Wandmodus: genau die Einsatz-Sperrfelder (siehe wall_mode_cells). Sonst (Huellen-Regel): Anker und Rand.
## Rand = Feld, das nicht vollstaendig in der um die Randdicke nach innen versetzten Huelle liegt. Jedes Feld, durch das die
## Huellkante laeuft, ist damit Rand, und der Ring ist mindestens etwa ein Feld dick.
static func owns_reserved_grid(map, prop: Dictionary, grid: Vector2i) -> bool:
	if not walkable(String(prop.get("asset_id",""))): return true
	var cells:=wall_mode_cells(map,prop)
	if not cells.is_empty(): return Dictionary(cells.wall).has(grid)
	if grid==anchor_grid(map,prop): return true
	var inner:=inner_hull(prop)
	if inner.is_empty(): return true
	for corner in _cell_polygon(map,grid):
		if not Geometry2D.is_point_in_polygon(corner,inner): return true
	return false

## Kachel traegt ein Objekt (nicht den Sperrwert eines Gebaeudes).
static func _tile_has_object(map, grid: Vector2i) -> bool:
	var tile=map.get_tile_at_grid(grid)
	if tile==null or not (tile.object_type_id is String): return false
	var object_id:=String(tile.object_type_id).strip_edges()
	return not object_id.is_empty() and object_id!="frontier_scene_solid"

## Kennung des begehbaren Bausteins, in dessen reserved_grids das Feld liegt (Rand, Anker oder Innenraum), sonst "".
static func walkable_footprint_id(map, grid: Vector2i) -> String:
	if map==null: return ""
	for prop in Array(map.get_place_presentation().get("props",[])):
		if not walkable(String(prop.get("asset_id",""))): continue
		for cell in Array(prop.get("reserved_grids",[])):
			if Vector2i(int(cell[0]),int(cell[1]))==grid: return String(prop.get("building_id",""))
	return ""

## Objekte auf Anker oder Rand eines begehbaren Bausteins (fuer die Meldung nach Drehen, Verschieben, Skalieren).
static func objects_under_walls(map, prop: Dictionary) -> int:
	if map==null or not walkable(String(prop.get("asset_id",""))): return 0
	var count:=0
	var cells:=wall_mode_cells(map,prop)
	if not cells.is_empty():
		for grid in Dictionary(cells.wall):
			if _tile_has_object(map,grid): count+=1
		return count
	for cell in Array(prop.get("reserved_grids",[])):
		var grid:=Vector2i(int(cell[0]),int(cell[1]))
		if _tile_has_object(map,grid) and owns_reserved_grid(map,prop,grid): count+=1
	return count

## Ein Objekt auf Anker oder Rand eines begehbaren Bausteins geht vor: Das Feld gehoert dann nicht dem Baustein
## (Auswahl, Verschieben, Loeschen treffen das Objekt). Erst das leere Feld gehoert wieder dem Laden.
static func id_at_grid(map, grid: Vector2i) -> String:
	if map==null: return ""
	var best := ""
	var distance := INF
	var point:=plane(map,grid)
	var has_object:=_tile_has_object(map,grid)
	for prop in Array(map.get_place_presentation().get("props",[])):
		if not supported(String(prop.get("asset_id",""))): continue
		if walkable(String(prop.get("asset_id",""))):
			if not _owns_grid(map,prop,grid): continue
		else:
			var contains:=false
			for cell in Array(prop.get("reserved_grids",[])):
				if Vector2i(int(cell[0]),int(cell[1]))==grid: contains=true; break
			if not contains: continue
		if has_object and walkable(String(prop.get("asset_id",""))): continue
		var center: Array=prop.center
		var next: float=point.distance_squared_to(Vector2(center[0],center[1]))
		if next<distance: distance=next; best=String(prop.get("building_id",""))
	return best

static func _error(message: String) -> Dictionary:
	return {"ok":false,"error":message}

static func _occupied(props: Array) -> Dictionary:
	var cells: Dictionary={}
	for prop in props:
		if not supported(String(prop.get("asset_id",""))) or walkable(String(prop.get("asset_id",""))): continue
		for cell in Array(prop.get("reserved_grids",[])): cells[key_at(Vector2i(cell[0],cell[1]))]=true
	return cells

static func _world_grid(map, world: Vector2) -> Vector2i:
	var size: Dictionary=map.get_tile_size()
	var offset: Vector2=world-map.get_grid_origin()
	var axial:=Vector2((offset.x/float(size.half_width)+offset.y/float(size.half_height))*.5,(offset.y/float(size.half_height)-offset.x/float(size.half_width))*.5)
	return HEX.round_axial(HEX.plane_to_axial(axial)) if map.get_grid_topology()==HEX.TOPOLOGY_ID else Vector2i(roundi(axial.x),roundi(axial.y))

static func _protected_points(map) -> Dictionary:
	var result: Dictionary={}
	for id in map.get_marker_ids():
		var grid:=_world_grid(map,map.get_marker_position(id))
		var tile=map.get_tile_at_grid(grid)
		if tile!=null and tile.walkable: result[key_at(grid)]=true
	for points in map.get_patrol_paths().values():
		for point in points: result[key_at(_world_grid(map,Vector2(point)))]=true
	return result

static func plan(map, action: String, payload: Dictionary) -> Dictionary:
	if map==null: return _error("Keine Karte geladen.")
	if map.has_authoring_metadata("homebase_exploration"): return _error("Basisraeume besitzen separate Feinnavigation und bleiben hier geschuetzt.")
	if not map.get_authored_visual_layout_id().is_empty(): return _error("Festes GM01-Ensemble bleibt geschuetzt.")
	var regional_step: float = map.get_regional_height_step()
	var height_step := regional_step if regional_step > 0.0 else 0.5
	var before: Dictionary=map.get_place_presentation()
	var after: Dictionary=before.duplicate(true)
	var props: Array=Array(after.get("props",[])).duplicate(true)
	var metadata: Dictionary=Dictionary(after.get("building_authoring",{})).duplicate(true)
	if not String(before.get("migration_id","")).is_empty() and int(metadata.get("schema_version",0))!=1: return _error("Alt-Layout besitzt noch keine sicheren Untergrunddaten.")
	var base: Dictionary=Dictionary(metadata.get("base_tiles",{})).duplicate(true)
	var old_cells:=_occupied(props)
	for prop in props:
		if supported(String(prop.get("asset_id",""))) and String(prop.get("building_id","")).is_empty(): return _error("Alt-Layout besitzt noch keine sicheren Untergrunddaten.")
	for key in old_cells:
		if not base.has(key): return _error("Untergrunddaten fehlen; Layout bleibt unveraendert.")
	var id: String=payload.get("building_id","")
	var index: int=-1
	for i in range(props.size()):
		if String(props[i].get("building_id",""))==id and not id.is_empty(): index=i; break
	var edited: Dictionary={}
	var affected: Dictionary={}
	if action=="place":
		var asset_id: String=payload.get("asset_id","")
		if not supported(asset_id): return _error("Unbekannte Gebaeudevorlage.")
		var next: int=int(metadata.get("next_id",1))
		id="building_%d"%next
		while props.any(func(p:Dictionary):return String(p.get("building_id",""))==id): next+=1; id="building_%d"%next
		metadata.next_id=next+1
		edited={"building_id":id,"asset_id":asset_id,"path":catalog()[asset_id].model_path,"scale":payload.get("scale",1.0),"rotation_degrees":payload.get("rotation_degrees",0.0)}
		var asset: Dictionary = catalog()[asset_id]
		if bool(asset.get("field_metres", false)):
			edited["field_metres"] = true
			edited["dust"] = bool(asset.get("dust", false))
		props.append(edited); index=props.size()-1
	elif index<0: return _error("Kein Gebaeude ausgewaehlt.")
	else:
		edited=Dictionary(props[index]).duplicate(true)
		for cell in Array(edited.get("reserved_grids",[])): affected[key_at(Vector2i(cell[0],cell[1]))]=true
	if action not in ["place","move","rotate","scale","remove"]: return _error("Unbekannte Gebaeudeaktion.")
	if action in ["place","move"]:
		var grid: Vector2i=payload.get("grid",Vector2i(-999,-999))
		var anchor=map.get_tile_at_grid(grid)
		if anchor==null: return _error("Gebaeude liegt ausserhalb der Karte.")
		var point:=plane(map,grid)
		edited.center=[point.x,point.y]
		edited.elevation = float(anchor.height_level) * height_step
	if action=="rotate": edited.rotation_degrees=float(edited.get("rotation_degrees",0.0))+float(payload.get("delta_degrees",90.0))
	# Nachtraeglich skalieren: Mitte, Hoehe und Drehung bleiben; Huelle und reservierte Felder folgen unten wie bei rotate.
	if action=="scale": edited.scale=float(payload.get("scale",edited.get("scale",1.0)))
	if action=="remove": props.remove_at(index)
	else:
		var scale_value:=float(edited.get("scale",1.0))
		var yaw:=float(edited.get("rotation_degrees",0.0))
		if not is_finite(scale_value) or scale_value<.25 or scale_value>2.5 or not is_finite(yaw): return _error("Ungueltiger Massstab oder Winkel.")
		edited.rotation_degrees=fposmod(yaw,360.0)
		edited.reserved_grids=footprint(map,edited)
		for cell in edited.reserved_grids: affected[key_at(Vector2i(cell[0],cell[1]))]=true
		for other in props:
			if walkable(String(edited.get("asset_id",""))) or walkable(String(other.get("asset_id",""))): continue
			if String(other.get("building_id",""))!=id and supported(String(other.get("asset_id",""))) and _intersects(hull(edited),hull(other)): return _error("Gebaeude ueberlappt ein anderes Gebaeude.")
		var protected:=_protected_points(map)
		var edited_walkable:=walkable(String(edited.get("asset_id","")))
		for cell in edited.reserved_grids:
			var grid:=Vector2i(cell[0],cell[1]); var key:=key_at(grid)
			var tile=map.get_tile_at_grid(grid)
			if tile==null: return _error("Gebaeude reicht ueber den Kartenrand.")
			if edited_walkable: continue
			var substrate: Dictionary=base.get(key,fields(tile))
			if bool(substrate.get("explicit_hex_ramps", false)) and int(substrate.get("ramp_direction", -1)) >= 0: return _error("Gebaeude braucht ein Plateau, keine Rampe.")
			if not bool(substrate.walkable) or not String(substrate.object_type_id).is_empty() or String(substrate.surface_type)=="water": return _error("Gebaeude kollidiert mit Terrain oder einem Objekt.")
			if not is_equal_approx(float(substrate.height_level) * height_step,float(edited.elevation)): return _error("Gebaeude braucht einen ebenen Untergrund.")
			if protected.has(key) and not old_cells.has(key): return _error("Gebaeude wuerde Marker oder Patrouille blockieren.")
		props[index]=edited
	var new_cells:=_occupied(props)
	var all_cells:=old_cells.duplicate(); all_cells.merge(new_cells)
	var new_base: Dictionary={}
	var changes: Array=[]
	var ordered: Array=all_cells.keys(); ordered.sort()
	for key in ordered:
		var grid:=grid_at(key); var tile=map.get_tile_at_grid(grid)
		var original: Dictionary=fields(tile)
		var substrate: Dictionary=Dictionary(base.get(key,original)).duplicate(true)
		var next: Dictionary=substrate.duplicate(true)
		if new_cells.has(key):
			new_base[key]=substrate
			var height_class := 0
			var blocks_los := false
			var cover_value := 0
			for prop in props:
				var asset_id := String(prop.get("asset_id", ""))
				if not supported(asset_id) or walkable(asset_id):
					continue
				for cell in Array(prop.get("reserved_grids", [])):
					if Vector2i(int(cell[0]), int(cell[1])) == grid:
						var asset: Dictionary = catalog()[asset_id]
						height_class = maxi(height_class, mini(3, ceili(float(asset.max[1]) * float(prop.get("scale", 1.0)) / 0.42)))
						cover_value = maxi(cover_value, int(asset.get("cover_value", 80)))
						blocks_los = blocks_los or bool(asset.get("blocks_los", true))
						break
			next.merge({"object_type_id":"frontier_scene_solid","walkable":false,"blocks_los":blocks_los,"cover_value":cover_value,"object_height":height_class,"object_rotation_degrees":0.0,"object_scale":1.0},true)
		if not affected.has(key): continue
		changes.append({"grid":grid,"before":original,"after":next})
	metadata.schema_version=1; metadata.base_tiles=new_base
	after.props=props; after.building_authoring=metadata
	return {"ok":true,"building_id":id,"changes":changes,"before":before,"after":after}

static func apply(map, transaction: Dictionary) -> void:
	if not bool(transaction.get("ok",false)): return
	for change in transaction.changes: set_fields(map.get_tile_at_grid(change.grid),change.after)
	map.set_place_presentation(transaction.after)
