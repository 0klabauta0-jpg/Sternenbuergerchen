extends Node
## Bounded location owner attached to the mission SimulationRoot. UI reads snapshots.
const LOS = preload("res://scripts/core/los_system.gd")
var _mission: Node
var _adapter: Node
var _controller: Node
var _registry: Node
var _terrain: Node
var _location_id := ""
var _definitions: Dictionary = {}
var _stock: RefCounted
var _sites: Dictionary:
	get:
		var all: Dictionary = _stock.get_snapshot() if _stock != null else {}
		var active: Dictionary = {}
		for id in _definitions:
			if all.has(id): active[id] = all[id]
		return active
var _visuals: Dictionary = {}
var last_use_diagnostic: Dictionary = {}
var _active: Dictionary = {}
var _pending: Dictionary = {}
var _positions: Dictionary = {}
var _los = LOS.new()
var _clock := 0.0
var _revision := 0
var _message := ""

## Editor-Szenariovorkommen werden vom Adapter im bestehenden Supply-Ortsowner registriert.
## Bereits vorhandene Quellen und deren Restbestand bleiben erhalten; entfernte Editor-Sites
## bleiben im Bestand, sind aber ohne passenden Szenarioeintrag nicht mehr sichtbar.
## Alte Testadapter ohne Registrierung behalten den bisherigen lokalen Fallback.
func configure(mission: Node, runtime_adapter: Node, location_id: String, restored: Dictionary = {}, extra_definitions: Dictionary = {}) -> Dictionary:
	_mission=mission
	_adapter=runtime_adapter
	_location_id=location_id
	_controller=mission.get_node_or_null("TacticalController")
	_registry=mission.get_node_or_null("UnitRegistry")
	_terrain=mission.get_node_or_null("TerrainRegistry")
	var raw: Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/location_resources.json"))
	if typeof(raw)!=TYPE_DICTIONARY or _controller==null or _registry==null or _terrain==null:
		return {"ok":false,"reason":"resource_runtime_unavailable"}
	_definitions=Dictionary(raw.get(location_id,{})).duplicate(true)
	if not restored.is_empty():
		var preflight_stock: RefCounted = _adapter.call("get_location_resource_stock", location_id)
		var preflight: Dictionary = _preflight_restore(restored, preflight_stock, extra_definitions)
		if not preflight.get("ok", false): return preflight
	var accepted_extras: Dictionary = extra_definitions.duplicate(true)
	var conflicts: PackedStringArray = []
	if not accepted_extras.is_empty() and _adapter.has_method("register_editor_resource_sites"):
		while not accepted_extras.is_empty():
			var registration: Dictionary = _adapter.call("register_editor_resource_sites", location_id, accepted_extras)
			if registration.get("ok", false): break
			var conflict_id := String(registration.get("site_id", ""))
			if registration.get("reason", "") != "resource_definition_conflict" or not accepted_extras.has(conflict_id): return registration
			conflicts.append(conflict_id)
			accepted_extras.erase(conflict_id)
	if not conflicts.is_empty():
		_message = "Geänderte Vorkommen übersprungen: " + ", ".join(conflicts)
	_stock = _adapter.call("get_location_resource_stock", location_id)
	if _stock == null and not extra_definitions.is_empty() and _definitions.is_empty():
		_definitions=extra_definitions.duplicate(true)
		_stock = load("res://scripts/core/location_runtime_state.gd").new()
		_stock.configure(_definitions)
	elif _stock != null:
		# Nur Quellen der aktuell geladenen Karte anzeigen; entfernte Editor-Sites
		# bleiben unsichtbar im dauerhaften Bestand, damit sie sich nicht auffuellen.
		for id in accepted_extras:
			_definitions[id] = Dictionary(accepted_extras[id]).duplicate(true)
	if _stock == null: return {"ok":false,"reason":"resource_stock_unavailable"}
	_positions={}
	var access_cells := _authored_resource_access_cells()
	for id in _definitions:
		var entry: Dictionary=_definitions[id]
		var grid: Array = access_cells.get(id, entry.grid)
		entry["grid"] = grid
		_positions[id]=_terrain.call("grid_to_world",Vector2i(int(grid[0]),int(grid[1])))
	if not restored.is_empty():
		var result:=_restore(restored)
		if not result.ok: return result
	var simulation:=mission.get_node_or_null("SimulationRoot")
	if simulation!=null and simulation.has_method("configure_location_resources"):
		simulation.call("configure_location_resources",self)
	set_process(not _definitions.is_empty())
	return {"ok":true, "warning": _message if not conflicts.is_empty() else ""}

func _process(delta: float) -> void:
	_clock+=delta
	if _clock<.2: return
	var elapsed:=_clock
	_clock=0.0
	advance(elapsed)

func advance(delta: float) -> void:
	if not is_finite(delta) or delta<=0.0: return
	var units:=_live_units()
	var sites: Dictionary = _sites
	for id in sites:
		if bool(sites[id].discovered):
			_show_visual(id,_definitions[id])
			continue
		for unit: Node2D in units:
			if _in_reach(unit,id,float(_definitions[id].get("discovery_radius_world",384.0))):
				_stock.discover(id)
				sites[id] = _stock.get_site_snapshot(id)
				_revision+=1
				break
		if bool(sites[id].discovered): _show_visual(id,_definitions[id])
	if _active.is_empty(): return
	var worker: Node2D=_find_worker(String(_active.unit_id),units)
	var site_id:=String(_active.site_id)
	var guard:=_use_guard(site_id,worker)
	if not bool(guard.get("ok",false)):
		_active={}
		_pending={}
		_message="Abgebrochen: "+String(guard.get("message","Person nicht verfügbar"))
		_revision+=1
		return
	_active.elapsed=float(_active.elapsed)+delta
	_revision+=1
	if float(_active.elapsed)<float(_definitions[site_id].get("duration_seconds",4.0)): return
	var definition: Dictionary=_definitions[site_id]
	_pending={"completion_id":"resource:"+_location_id+":"+site_id,"location_id":_location_id,
		"site_id":site_id,"unit_id":String(_active.unit_id),"item_id":String(definition.item_id),"quantity":int(_stock.get_site_snapshot(site_id).remaining)}
	var result: Dictionary=_adapter.call("grant_resource_result",self,_pending.duplicate(true)) if _adapter.has_method("grant_resource_result") else {"ok":false,"message":"Ertragsowner nicht bereit"}
	if bool(result.get("ok",false)):
		_stock.consume(site_id)
		_message="Eingesammelt: %d × %s" % [int(_pending.quantity),String(definition.get("name",definition.item_id))]
	else:
		_message=String(result.get("message","Kein Platz im Rucksack; Quelle bleibt erhalten"))
	_pending={}
	_active={}

func request_use(site_id: String, unit_id: String = "") -> Dictionary:
	var simulation:=_mission.get_node_or_null("SimulationRoot")
	if simulation==null or not simulation.has_method("request_location_resource_command"):
		return {"ok":false,"reason":"resource_authority_unavailable","message":"Ressourcenowner nicht bereit"}
	return simulation.call("request_location_resource_command","start_use",{"site_id":site_id,"unit_id":unit_id})

func request_move_to(site_id: String) -> Dictionary:
	var site: Dictionary = _stock.get_site_snapshot(site_id) if _stock != null and _definitions.has(site_id) else {}
	if site.is_empty() or not bool(site.discovered): return {"ok":false,"reason":"unknown_site"}
	var accepted: bool=_controller.call("issue_ad_hoc_order","move",_positions[site_id])
	return {"ok":accepted,"message":"Bewegungsbefehl an ausgewählten Trupp" if accepted else "Zuerst einen verfügbaren Trupp auswählen"}

func apply_operation(operation: String, payload: Dictionary) -> Dictionary:
	if operation=="cancel_use":
		_active={}
		_pending={}
		_revision+=1
		return {"ok":true}
	if operation!="start_use": return {"ok":false,"reason":"unknown_operation"}
	if not _active.is_empty(): return {"ok":false,"reason":"resource_busy","message":"Bergung läuft bereits"}
	var id:=String(payload.get("site_id",""))
	var requested:=String(payload.get("unit_id",""))
	var units:=_live_units()
	var worker: Node2D=_find_worker(requested,units)
	if requested.is_empty():
		for unit: Node2D in units:
			if _use_guard(id,unit).get("ok",false): worker=unit; break
	var guard:=_use_guard(id,worker)
	if not bool(guard.get("ok",false)): return guard
	_active={"site_id":id,"unit_id":String(worker.call("get_unit_id")),"elapsed":0.0}
	_message="Bergung läuft; Person muss am Vorkommen bleiben"
	_revision+=1
	return {"ok":true}

func _use_guard(site_id: String, worker: Node2D) -> Dictionary:
	var site: Dictionary = _stock.get_site_snapshot(site_id) if _stock != null and _definitions.has(site_id) else {}
	if site.is_empty() or not bool(site.discovered): return _reject("unknown_site","Vorkommen noch nicht entdeckt")
	if int(site.remaining)<=0: return _reject("depleted","Vorkommen ist erschöpft")
	if worker==null: return _reject("worker_unavailable","Keine einsatzfähige Person am Boden")
	var definition: Dictionary=_definitions[site_id]
	if not _in_reach(worker,site_id,float(definition.get("radius_world",96.0))): return _reject("out_of_range","Person zum Vorkommen bewegen")
	var id:=String(worker.call("get_unit_id"))
	var snapshot: Dictionary=_adapter.call("get_snapshot")
	var container: Dictionary=Dictionary(Dictionary(snapshot.get("supply",{})).get("inventory",{})).get("unit:"+id+":backpack",{})
	if int(Dictionary(container.get("items",{})).get(String(definition.required_tool),0))<=0:
		return _reject("missing_tool","Passendes Werkzeug muss im persönlichen Rucksack liegen")
	# Platz im Rucksack: dieselbe Pruefung wie die Anzeige (_candidate) und die Entnahme, damit niemand vier Sekunden umsonst arbeitet.
	if _adapter.has_method("preview_resource_collection"):
		var room: Dictionary=_adapter.call("preview_resource_collection",_location_id,site_id,id)
		if not bool(room.get("ok",false)): return room
	return {"ok":true}

func _live_units() -> Array:
	var result: Array=[]
	if not is_instance_valid(_registry) or not is_instance_valid(_controller): return result
	var deployed: Dictionary=_controller.get("_deployed_unit_ids")
	var team:=String(_controller.call("get_local_command_team_id"))
	for unit in Array(_registry.call("get_all_units")):
		if not is_instance_valid(unit) or not unit is Node2D or not unit.has_method("get_unit_id") or not unit.has_method("get_team_id"): continue
		var id:=String(unit.call("get_unit_id"))
		if not deployed.has(id) or String(unit.call("get_team_id"))!=team or bool(unit.get_meta("dropship_embarked",false)): continue
		if not unit.has_method("get_health") or int(unit.call("get_health"))<=0: continue
		if unit.has_method("get_vital_state") and String(unit.call("get_vital_state"))!="fit": continue
		result.append(unit)
	return result

func _find_worker(unit_id: String, units: Array) -> Node2D:
	for unit in units:
		if String(unit.call("get_unit_id"))==unit_id: return unit
	return null

func _in_reach(unit: Node2D, site_id: String, radius: float) -> bool:
	return _los.has_line_of_sight_between_points(unit.global_position,_positions[site_id],radius,_terrain)

func get_pending_receipt() -> Dictionary:
	if _pending.is_empty() or _active.is_empty(): return {}
	var worker:=_find_worker(String(_active.unit_id),_live_units())
	return _pending.duplicate(true) if _use_guard(String(_active.site_id),worker).get("ok",false) else {}

func get_snapshot() -> Dictionary:
	var visible: Array=[]
	var sites: Dictionary = _sites
	for id in sites:
		if not bool(sites[id].discovered): continue
		var entry: Dictionary=_definitions[id].duplicate(true)
		entry.merge({"site_id":String(id),"remaining":int(sites[id].remaining),"world_position":_positions[id]},true)
		visible.append(entry)
	return {"location_id":_location_id,"sites":visible,"active_use":_active.duplicate(true),"message":_message,"revision":_revision}

func export_state() -> Dictionary:
	var all: Dictionary = _stock.export_state()
	var active: Dictionary = {}
	for id in _definitions:
		if all.has(id): active[id] = all[id]
	return {"version":1,"location_id":_location_id,"sites":active}

## Vor jeder Registrierung pruefen, damit ein kaputter Altstand keine neue Quelle hinterlaesst.
func _preflight_restore(state: Dictionary, stock: RefCounted, extras: Dictionary) -> Dictionary:
	if state.get("version") != 1 or state.get("location_id") != _location_id or typeof(state.get("sites")) != TYPE_DICTIONARY:
		return _reject("invalid_resource_state", "Ortsressourcen passen nicht zur Karte")
	var saved: Dictionary = state.sites
	for id in _definitions:
		if not saved.has(id): return _reject("invalid_resource_state", "Ortsvorkommen fehlt")
	for id in saved:
		var definition: Dictionary = Dictionary(_definitions.get(id, {}))
		if definition.is_empty() and stock != null and String(id).begins_with("e2_vorkommen_"): definition = stock.get_site_snapshot(id)
		if definition.is_empty() and extras.get(id) is Dictionary: definition = extras[id]
		if definition.is_empty() or typeof(saved[id]) != TYPE_DICTIONARY: return _reject("invalid_resource_state", "Unbekanntes Vorkommen")
		var item: Dictionary = saved[id]
		var amount: Variant = item.get("remaining")
		if typeof(item.get("discovered")) != TYPE_BOOL or typeof(amount) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(amount)) or float(amount) not in [0.0, float(definition.get("quantity", -1))]:
			return _reject("invalid_resource_state", "Ressourcenstand ungueltig")
	return {"ok": true}

func _restore(state: Dictionary) -> Dictionary:
	if state.get("version")!=1 or state.get("location_id")!=_location_id or typeof(state.get("sites"))!=TYPE_DICTIONARY: return _reject("invalid_resource_state","Ortsressourcen passen nicht zur Karte")
	var restored_sites: Dictionary = Dictionary(state.sites).duplicate(true)
	# Ein frueherer Checkpoint kann mittlerweile entfernte Editor-Sites enthalten.
	# Den Bestand dafuer im Supply-Owner erhalten, aber nicht in der Karte zeigen.
	for id in restored_sites.keys():
		if not _definitions.has(id):
			if not String(id).begins_with("e2_vorkommen_") or _stock.get_site_snapshot(id).is_empty():
				return _reject("invalid_resource_state","Unbekanntes Vorkommen")
			restored_sites.erase(id)
	# Vorhandene Alt-Checkpoints kennen spaeter gesetzte Editorvorkommen noch nicht.
	# Deren bereits von Supply verwalteten Bestand erhalten; andere Luecken bleiben Fehler.
	for id in _sites:
		if not restored_sites.has(id) and String(id).begins_with("e2_vorkommen_"):
			var existing: Dictionary = _stock.get_site_snapshot(id)
			restored_sites[id] = {"remaining": existing.get("remaining"), "discovered": existing.get("discovered")}
	if restored_sites.size()!=_sites.size(): return _reject("invalid_resource_state","Ortsressourcen passen nicht zur Karte")
	for id in _sites:
		var entry: Variant=restored_sites.get(id)
		if typeof(entry)!=TYPE_DICTIONARY or typeof(entry.get("discovered"))!=TYPE_BOOL or typeof(entry.get("remaining")) not in [TYPE_INT,TYPE_FLOAT]: return _reject("invalid_resource_state","Ressourcenstand ungültig")
		var amount:=float(entry.remaining)
		if not is_finite(amount) or amount!=floor(amount) or amount<0 or amount>int(_definitions[id].quantity): return _reject("invalid_resource_state","Ressourcenmenge ungültig")
	var full_state: Dictionary = _stock.export_state()
	full_state.merge(restored_sites, true)
	if not _stock.restore_state(full_state): return _reject("invalid_resource_state","Ressourcenstand ungültig")
	return {"ok":true}

func _reject(reason: String, message: String) -> Dictionary:
	return {"ok":false,"reason":reason,"message":message}

func project_bindings(snapshot: Dictionary) -> Dictionary:
	if _stock==null: return snapshot
	var result:=snapshot.duplicate(true)
	for id in _sites:
		var site: Dictionary=_stock.get_site_snapshot(id)
		if not site.discovered: continue
		var selected: PackedStringArray=_controller.get("_selected_fireteam_ids")
		var gate:=_candidate(site,String(selected[0]) if not selected.is_empty() else "",false)
		var complete:=int(site.remaining)==0
		result.bindings.append({"interaction_id":id,"interaction_type":"computer","display_name":site.name,"marker_position":_positions[id],"marker_id":"","required_order":"operate","required_team":"player","radius_world":site.radius_world,"duration_seconds":site.duration_seconds,"step_id":"","gate_id":"","status":"complete" if complete else ("available" if gate.get("ok",false) else "blocked"),"complete":complete,"blocked":not complete and not gate.get("ok",false),"blocked_reason":String(gate.get("message","")),"asset_hint":"resource_"+String(site.kind),"read_only":true})
	result.binding_count=result.bindings.size()
	return result
func _candidate(site: Dictionary, team: String, require_range: bool=true) -> Dictionary:
	var reason: Dictionary={"ok":false,"message":"Lokalen Trupp auswählen"}
	if team.is_empty(): return reason
	for unit: Node2D in _live_units():
		if String(_controller.call("_get_deployed_unit_fireteam_id",String(unit.call("get_unit_id")))) != team: continue
		if require_range and not _in_reach(unit,String(site.id),float(site.radius_world)): continue
		var gate: Dictionary=_adapter.call("preview_resource_collection",_location_id,String(site.id),String(unit.call("get_unit_id")))
		if gate.get("ok",false): gate.unit_id=String(unit.call("get_unit_id")); return gate
		reason=gate
	return reason

func accept_progress(payload: Dictionary, complete: bool) -> Dictionary:
	var id:=String(payload.get("interaction_id",""))
	var site: Dictionary=_stock.get_site_snapshot(id)
	if site.is_empty() or int(site.remaining)==0: return {"accepted":true}
	var gate:=_candidate(site,String(payload.get("fireteam_id","")))
	last_use_diagnostic={"payload":payload.duplicate(true),"gate":gate.duplicate(true)}
	if not gate.get("ok",false): return {"accepted":false,"complete":false,"reason":String(gate.get("message","Entnahme nicht möglich"))}
	if not complete: return {"accepted":true}
	if float(payload.get("hold_seconds",0))+0.001<float(site.duration_seconds): return {"accepted":false,"complete":false,"reason":"use_duration_incomplete"}
	var result: Dictionary=_adapter.call("collect_location_resource",self,_location_id,id,String(gate.unit_id))
	_revision+=1
	return {"accepted":bool(result.get("ok",false)),"complete":bool(result.get("ok",false)),"reason":String(result.get("message",""))}

func _authored_resource_access_cells() -> Dictionary:
	var result := {}
	if not _controller.has_method("_get_active_mission_terrain_map_data_for_readability"):
		return result
	var map: TerrainMapData = _controller.call("_get_active_mission_terrain_map_data_for_readability")
	if map == null:
		return result
	for prop: Dictionary in map.get_place_presentation().get("props", []):
		var id := String(prop.get("resource_site_id", ""))
		var cell: Variant = prop.get("resource_access_grid")
		if _definitions.has(id) and cell is Array and cell.size() == 2:
			var grid := Vector2i(int(cell[0]), int(cell[1]))
			if _terrain.is_walkable(grid):
				result[id] = [grid.x, grid.y]
	return result


func _show_visual(id: String, site: Dictionary) -> void:
	if _visuals.has(id): return
	var view: Node=_mission.get_node_or_null("Primary3DView")
	if view==null or view.get("_world_root")==null: return
	# A placed wreck already has its visible geometry and matching authored
	# cells. Discovery adds the interaction; it need not spawn a second hull.
	var authored: Node3D = view.call("get_authored_resource_visual", id) if view.has_method("get_authored_resource_visual") else null
	if authored != null:
		_visuals[id] = authored
		return
	var node: Node3D=load("res://scripts/terrain/location_resource_visuals.gd").build(site)
	view.get("_world_root").add_child(node)
	node.position=view.call("_world_to_surface_3d_position",_positions[id],0.0)
	_visuals[id]=node
