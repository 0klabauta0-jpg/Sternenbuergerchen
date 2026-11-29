extends Node
## N3 (29.11.2026, Bjoern): "Spaetestens wenn eine eigene Figur das Gebaeude betritt, wird das Dach ausgeblendet."
## Haengt an PlaceReferenceDressing (Einsatzkarten). Je Gebaeude mit Dach-Knoten (data/visual/gebaeude_innenraum.json, roof_node)
## wird das Dach unsichtbar, solange eine EIGENE Einheit (Team = Nebel-Team der Ansicht, sonst own_team_fallback) in der
## Grundflaeche steht; Feinde blenden nicht aus. Nur Darstellung, keine Regel. Prueft alle 0,15 s.
const INNENRAUM: GDScript = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const INTERVAL: float = 0.15

var _buildings: Array = []  # {"id", "dach": Node3D, "building": Dictionary (gebaeude_innenraum.buildings)}
var _accum: float = 0.0
var own_team_id: String = ""


func add_building(building: Dictionary, model: Node3D) -> bool:
	var name_: String = String(Dictionary(building.entry).get("roof_node", "Dach"))
	var dach: Node3D = model.find_child(name_, true, false) as Node3D
	if dach == null:
		return false
	_buildings.append({"id": String(building.id), "dach": dach, "building": building})
	return true


func building_count() -> int:
	return _buildings.size()


func roof_visible(index: int) -> bool:
	return index >= 0 and index < _buildings.size() and is_instance_valid(_buildings[index].dach) and bool(_buildings[index].dach.visible)


## units: [{"plane": Vector2 (Ebene x/z wie place_presentation), "team": String}]. Gibt die Zahl ausgeblendeter Daecher zurueck.
func refresh_from_units(units: Array, own_team: String = "") -> int:
	var own: String = own_team if not own_team.is_empty() else (own_team_id if not own_team_id.is_empty() else String(INNENRAUM.load_config().get("own_team_fallback", "team_alpha")))
	own = own.strip_edges().to_lower()
	var hidden: int = 0
	for item in _buildings:
		var inside: bool = false
		for unit_variant in units:
			var unit: Dictionary = unit_variant
			if String(unit.get("team", "")).strip_edges().to_lower() != own:
				continue
			if INNENRAUM.contains(Dictionary(item.building), Vector2(unit.get("plane", Vector2.INF))):
				inside = true
				break
		if is_instance_valid(item.dach):
			item.dach.visible = not inside
		if inside:
			hidden += 1
	return hidden


func _process(delta: float) -> void:
	_accum += delta
	if _accum < INTERVAL or _buildings.is_empty():
		return
	_accum = 0.0
	var view: Node = get_parent()
	while view != null and not view.has_method("set_unit_nodes"):
		view = view.get_parent()
	if view == null:
		return
	var proxies: Dictionary = view.get("_unit_proxies_by_id") if view.get("_unit_proxies_by_id") is Dictionary else {}
	var team: String = String(view.get("_fog_of_war_team_id")) if view.get("_fog_of_war_team_id") != null else ""
	var root3d := get_parent() as Node3D
	var units: Array = []
	for unit in Array(view.get("_unit_nodes")):
		if unit == null or not is_instance_valid(unit):
			continue
		var id: String = String(unit.call("get_unit_id")) if unit.has_method("get_unit_id") else str(unit.get_path())
		var proxy := proxies.get(id, null) as Node3D
		if proxy == null or not is_instance_valid(proxy) or root3d == null:
			continue
		var local: Vector3 = root3d.to_local(proxy.global_position)
		units.append({"plane": Vector2(local.x, local.z), "team": String(unit.call("get_team_id")) if unit.has_method("get_team_id") else ""})
	refresh_from_units(units, team)
