extends SceneTree
## Luftrollen 3: Rolle CAS - das Schiff waehlt selbst gesichtete Bodengegner im Umkreis 8, dreht die Nase aufs Ziel, feuert, bricht nach Stil ab.
## Rein rechnerisch an der kleinen Attrappen-Mission von air_role_circle_verifier (Rundbahn um (10,10)); die Sicht liefert FixVision.
const ROOT_SCRIPT = preload("res://scripts/core/simulation_root.gd")
const FLEET = preload("res://scripts/core/singleplayer_fleet_travel_state.gd")
const EQUIPMENT = preload("res://scripts/core/singleplayer_ship_equipment_state.gd")
const ADAPTER = preload("res://scripts/meta/singleplayer_runtime_adapter.gd")
const TERRAIN_MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const TERRAIN = preload("res://scripts/terrain/terrain_registry.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const UNITS = preload("res://scripts/registries/unit_registry.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const NAV = preload("res://scripts/tactical/space_navigation_resolver.gd")
const DT := 0.05

var _passed := 0
var _failed := 0


class FixFlow extends Node:
	var _active_mission: Node
	var _craft_location_runtime := {}
	var _assigned_aircraft_pilot_by_craft := {}
	func get_active_mission() -> Node: return _active_mission

class FixPerson extends Node2D:
	var unit_id := ""
	var health := 100
	var team := "blue"
	func get_unit_id() -> String: return unit_id
	func get_team_id() -> String: return team
	func get_health() -> int: return health
	func get_character_profile_bundle() -> Dictionary: return {"platform_values":{"dropship_piloting":1.0, "fighter_piloting":1.0}}
	func apply_damage(amount: int, _context: Dictionary = {}) -> bool: health -= amount; return true

class FixVision extends Node:
	var ids: Array = []
	var calls := 0
	func get_multiplayer_visible_unit_ids(_team: String) -> PackedStringArray:
		calls += 1
		return PackedStringArray(ids)

class FixTransport extends Node:
	var boarded := true
	var landing_clear := true
	var style := "normal"
	func _find_mission_dropship_card_entry(_craft_id: String) -> Dictionary: return {"approach_style":style}
	var parked := {}
	var landed_position := {}
	func get_campaign_air_support_pilot_guard(craft_id: String) -> Dictionary:
		return {"ok":true, "pilot_unit_id":"pilot_" + craft_id} if boarded else {"ok":false, "reason":"pilot_boarding_pending"}
	func _is_parked_campaign_dropship(craft_id: String) -> bool: return bool(parked.get(craft_id, false))
	func _campaign_landed_craft_position(craft_id: String) -> Vector2: return landed_position.get(craft_id, Vector2.ZERO)
	func _ground_ship_touchdown_ready(_id: String, _position: Vector2, _visual: bool) -> bool: return landing_clear


func _check(ok: bool, label: String) -> bool:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("AIR_CAS_ROLE FAIL: ", label)
	return ok


# ---------------------------------------------------------------- Aufbau
## Felder 5..19, Landezone (10,10); Gegner (Team red) auf den angegebenen Feldern; sichtbar ist, was in vision.ids steht.
## shift verschiebt Felder und Landezone um einen Zellenversatz (Vorgabe 0; die Luftraum-Probe stellt so die Satelliten-Karte nach).
func _build(foes: Dictionary, visible: Array, friends: Dictionary = {}, model: String = "cutlass", shift: Vector2i = Vector2i.ZERO) -> Dictionary:
	var loc := "moon_site"
	var flow := FixFlow.new(); root.add_child(flow)
	var adapter = ADAPTER.new(); flow.add_child(adapter); adapter._flow = flow
	var source = ROOT_SCRIPT.new(); adapter.add_child(source); adapter._simulation = source
	var fleet = FLEET.new(); fleet.configure(); fleet.register_craft("ship")
	var equipment = EQUIPMENT.new(); equipment.configure([{"craft_id":"ship", "model_id":model}])
	source.configure_singleplayer_owners(null, null, null, fleet); source.configure_ship_equipment(equipment)
	source.configure_departure_adapter(adapter)
	source.get("_space_wing_state").ensure_flying_wings("singleplayer", ["ship"], ["ship"], {"ship":"pilot_ship"})
	flow._craft_location_runtime["ship"] = loc
	flow._assigned_aircraft_pilot_by_craft["ship"] = "pilot_ship"
	var mission := Node.new(); mission.set_meta("location_id", loc); flow.add_child(mission)
	var mission_root = ROOT_SCRIPT.new(); mission_root.name = "SimulationRoot"; mission.add_child(mission_root); flow._active_mission = mission
	_check(bool(adapter.bind_mission_air_support(mission).ok), "Aufbau: Luftunterstuetzung ist an die Mission gebunden")
	var terrain = TERRAIN.new(); terrain.name = "Terrain"; mission.add_child(terrain); terrain.configure_iso_grid(Vector2.ZERO, 64, 32, "hex_axial_v1")
	terrain.register_tile(TILE.new({"tile_id":"zero", "grid_position":Vector2i.ZERO, "explicit_hex_ramps":true}))
	var units = UNITS.new(); units.name = "Units"; mission.add_child(units)
	mission_root.unit_registry_path = mission_root.get_path_to(units); mission_root.terrain_registry_path = mission_root.get_path_to(terrain)
	var map = TERRAIN_MAP.create_empty(loc, Vector2i(4, 3), Vector2.ZERO, 64, 32, 3, "hex_axial_v1"); map.set_tactical_grid_rules("hex_tactical_v1")
	mission_root.configure_hex_ground_runtime(map, terrain)
	var pilot = FixPerson.new(); pilot.unit_id = "pilot_ship"; mission.add_child(pilot); units.register_unit(pilot.unit_id, pilot); mission_root.register_known_unit(pilot.unit_id, pilot)
	pilot.set_meta("dropship_embarked", true)
	var vision = FixVision.new(); vision.name = "CombatLoopDriver"; vision.ids = visible.duplicate(); mission.add_child(vision)
	var transport = FixTransport.new(); transport.name = "TacticalController"; mission.add_child(transport)
	for q in range(5, 20):
		for r in range(5, 20): terrain.register_tile(TILE.new({"tile_id":"air:%d:%d" % [q + shift.x, r + shift.y], "grid_position":Vector2i(q, r) + shift, "explicit_hex_ramps":true}))
	transport.landed_position["ship"] = terrain.grid_to_world(Vector2i(10, 10) + shift)
	transport.parked["ship"] = true
	var persons := {}
	var placements: Array[Dictionary] = []
	for id in foes.keys():
		var foe = FixPerson.new(); foe.unit_id = String(id); foe.team = "red"; mission.add_child(foe); units.register_unit(foe.unit_id, foe); mission_root.register_known_unit(foe.unit_id, foe)
		persons[id] = foe
		placements.append({"unit_id":String(id), "grid":foes[id]})
	# Eigene Leute (Team blue wie der Pilot); sie stehen nie in der Sichtliste.
	for id in friends.keys():
		var friend = FixPerson.new(); friend.unit_id = String(id); friend.team = "blue"; mission.add_child(friend); units.register_unit(friend.unit_id, friend); mission_root.register_known_unit(friend.unit_id, friend)
		persons[id] = friend
		placements.append({"unit_id":String(id), "grid":friends[id]})
	if not placements.is_empty(): mission_root.admit_hex_ground_units(placements)
	source.tick_counter = 50
	var events: Array = []
	mission_root.air_role_event.connect(func(event: Dictionary) -> void: events.append(event))
	var env := {"flow":flow, "adapter":adapter, "source":source, "fleet":fleet, "mission_root":mission_root, "transport":transport, "vision":vision, "pilot":pilot, "foes":persons, "events":events, "tick":50, "combat":source.get("_space_combat_state"), "shots":[], "nose_error_max":0.0}
	mission_root.air_support_ground_fired.connect(func(_event: Dictionary) -> void: _on_shot(env))
	return env


## Beim Schuss: Abweichung der Nase von der Richtung zum Ziel (das Ziel des Rottenbefehls).
func _on_shot(env: Dictionary) -> void:
	var pose: Dictionary = _pose(env, "ship")
	var order: Dictionary = _order(env)
	var grid: Variant = env.mission_root._air_ground_unit_grid(String(order.get("target_id", "")))
	var error := 999.0
	if typeof(grid) == TYPE_VECTOR2I:
		var aim: Vector2 = GRID.HEX.axial_to_plane(Vector2(grid)) - Vector2(pose.position_plane)
		error = absf(wrapf(aim.angle() - float(pose.heading_rad), -PI, PI))
	env.shots.append(error)
	env.nose_error_max = maxf(float(env.nose_error_max), error)


func _tick(env: Dictionary, seconds: float) -> void:
	var source: Node = env.source
	var mission_root: Node = env.mission_root
	for _i in range(int(round(seconds / DT))):
		env.tick = int(env.tick) + 1
		source.tick_counter = int(env.tick)
		# Wie im Spiel (Kern ~4882): der Missionskern zaehlt vor dem Feuer hoch; ohne das waere jede Kennung "auto-air:..." / "air-role-cas:..." nach dem
		# ersten Schuss ein replayed und die Faelle "kein Schuss mehr" koennten nicht scheitern (Pruefung Luftrollen 3, W3).
		mission_root.tick_counter = int(env.tick)
		source._advance_space_flights(DT, int(env.tick))
		mission_root._advance_air_support_orders(DT)


func _pose(env: Dictionary, id: String) -> Dictionary:
	return env.fleet.get_flight_state(id).get_snapshot()


func _sortie(env: Dictionary) -> Dictionary:
	return Dictionary(env.mission_root.get("_air_support_sorties")).get("ship", {})


func _target(env: Dictionary) -> String:
	return String(_sortie(env).get("role_target_id", ""))


## Rottenbefehl des Schiffs.
func _order(env: Dictionary) -> Dictionary:
	var binding: Dictionary = env.mission_root._resolve_air_support_craft("ship")
	if not binding.get("ok", false): return {}
	return Dictionary(binding.wings.get_snapshot().wings.get(binding.wing_id, {})).get("order", {})


func _count(env: Dictionary, kind: String) -> int:
	var n := 0
	for event in env.events:
		if event.craft_id == "ship" and event.kind == kind: n += 1
	return n


func _texts(env: Dictionary, kind: String) -> Array:
	var texts: Array = []
	for event in env.events:
		if event.craft_id == "ship" and event.kind == kind: texts.append(event.text)
	return texts


func _circle(env: Dictionary, role: String, request_id: String, center: Vector2i = Vector2i(10, 10)) -> Dictionary:
	return env.mission_root.request_air_support_circle({"craft_id":"ship", "center_hex":center, "role":role, "request_id":request_id})


# ---------------------------------------------------------------- Faelle
## Fall 1: Gegner auf (13,10) sichtbar: Ziel nach hoechstens 0,5 s, Angriffsbefehl, Schuesse mit Nase auf dem Ziel.
func _case_1() -> void:
	var tag := "[1 Ziel und Feuer] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_check(bool(_circle(env, "cas", "c1").get("ok", false)), tag + "Aufbau: CAS an (10,10)")
	_tick(env, 0.6)
	var order: Dictionary = _order(env)
	_check(_target(env) == "foe", tag + "nach 0,6 s ist role_target_id foe: '%s'" % _target(env))
	_check(order.get("verb") == "attack_target" and order.get("fire_rule") == "free" and order.get("target_id") == "foe", tag + "Rottenbefehl attack_target / free auf foe: " + str(order))
	_check(_texts(env, "target_engaged") == ["ship greift foe an."], tag + "Ereignis target_engaged mit dem Wortlaut, einmal: " + str(_texts(env, "target_engaged")))
	_tick(env, 20.0)
	_check(env.shots.size() >= 1, tag + "in 20 s mindestens ein air_support_ground_fired (%d)" % env.shots.size())
	_check(not env.shots.is_empty() and float(env.shots[0]) < deg_to_rad(10.0), tag + "beim ersten Schuss Nasenfehler unter 10 Grad: %.1f" % (rad_to_deg(float(env.shots[0])) if not env.shots.is_empty() else -1.0))
	_check(float(env.nose_error_max) < deg_to_rad(10.0), tag + "bei jedem Schuss Nasenfehler unter 10 Grad (groesster %.1f)" % rad_to_deg(float(env.nose_error_max)))
	_check(_count(env, "target_engaged") == 1 and _count(env, "role_ended") == 0, tag + "kein zweites target_engaged, Rolle laeuft")
	var bad := 0
	for _i in range(200):
		_tick(env, DT)
		var reason := String(env.combat.get_flight_status("ship").get("reason", ""))
		if reason == "occupied" or reason == "navigation_claimed": bad += 1
	_check(bad == 0, tag + "10 s weiter ohne occupied/navigation_claimed im Flugstatus (%d)" % bad)
	env.flow.free()


## Fall 2: nur ein Gegner auf (19,10), Abstand 9 zur Mitte: kein Ziel.
func _case_2() -> void:
	var tag := "[2 ausserhalb 8] "
	var env: Dictionary = _build({"foe":Vector2i(19, 10)}, ["foe"])
	_circle(env, "cas", "c2")
	_tick(env, 5.0)
	_check(_target(env) == "" and _order(env).get("verb") != "attack_target" and _count(env, "target_engaged") == 0, tag + "kein Ziel, kein Angriffsbefehl")
	env.flow.free()


## Fall 3: Wahl nach Abstand, Halten, Wechsel nur bei Tod.
func _case_3() -> void:
	var tag := "[3 Wahl, Halten, Wechsel] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10), "foe3":Vector2i(12, 10)}, ["foe", "foe3"])
	_circle(env, "cas", "c3")
	_tick(env, 0.6)
	_check(_target(env) == "foe3", tag + "der naechste (Abstand 2) wird gewaehlt: '%s'" % _target(env))
	var rt: Object = env.mission_root.get("_hex_ground_runtime")
	var moved: Dictionary = rt.relocate_unit("foe", Vector2i(11, 10), int(rt.get("_revision")))
	_check(bool(moved.get("ok", false)), tag + "Aufbau: foe rueckt auf (11,10): " + str(moved))
	_tick(env, 2.0)
	_check(_target(env) == "foe3" and _count(env, "target_engaged") == 1, tag + "kein Wechsel, obwohl foe jetzt naeher ist")
	env.foes["foe3"].health = 0
	_tick(env, 0.6)
	_check(_target(env) == "foe", tag + "foe3 tot: naechster Takt foe: '%s'" % _target(env))
	_check(_texts(env, "target_engaged") == ["ship greift foe3 an.", "ship greift foe an."], tag + "zwei Ereignisse target_engaged in Reihenfolge: " + str(_texts(env, "target_engaged")))
	env.flow.free()


## Fall 4: Ziel nicht mehr sichtbar: Feuerstopp, Ziel leer.
func _case_4() -> void:
	var tag := "[4 Sicht verloren] "
	# Nachbesserung 2 (A): wieder Mitte (10,10) am Kartenrand; die Notbremse haelt das Schiff dort nicht mehr fest.
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_circle(env, "cas", "c4")
	_tick(env, 0.6)
	_check(_target(env) == "foe", tag + "Aufbau: Ziel foe")
	_tick(env, 6.0)
	_check(env.shots.size() >= 2, tag + "Aufbau: vor dem Sichtverlust fallen mehrere Schuesse (jeder mit neuer Kennung): %d" % env.shots.size())
	env.vision.ids = []
	_tick(env, 0.6)
	_check(_target(env) == "" and _order(env).get("verb") != "attack_target", tag + "Feuerstopp und kein Ziel: '%s' / %s" % [_target(env), str(_order(env))])
	var shots_before: int = env.shots.size()
	_tick(env, 5.0)
	_check(env.shots.size() == shots_before, tag + "danach kein Schuss mehr")
	env.vision.ids = ["foe"]
	_tick(env, 0.6)
	_check(_target(env) == "foe" and _order(env).get("verb") == "attack_target" and _order(env).get("target_id") == "foe", tag + "wieder sichtbar: wieder Ziel foe und ein neuer Rottenbefehl (nicht nur ein replayed)")
	var shots_again: int = env.shots.size()
	_tick(env, 10.0)
	_check(env.shots.size() > shots_again, tag + "und es faellt wieder ein Schuss (%d -> %d)" % [shots_again, env.shots.size()])
	env.flow.free()


## Fall 5: Rollen none und air_defense waehlen nie ein Bodenziel.
func _case_5() -> void:
	var tag := "[5 none / air_defense] "
	for role in ["none", "air_defense"]:
		var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
		_check(bool(_circle(env, role, "c5" + role).get("ok", false)), tag + "Aufbau: " + role)
		_tick(env, 10.0)
		_check(_target(env) == "" and _order(env).get("verb") != "attack_target" and env.shots.is_empty() and env.vision.calls == 0, tag + "%s: in 10 s kein Bodenziel, kein Schuss, keine Sichtabfrage (%d)" % [role, env.vision.calls])
		env.flow.free()


## Fall 6: Rumpf 45 von 100, Stil normal: Abdrehen, Rueckflug, kein neuer Angriffsbefehl; Rueckflug wird nicht durch Pilotverlust beendet.
func _case_6() -> void:
	var tag := "[6 Abdrehen] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_circle(env, "cas", "c6")
	_tick(env, 0.6)
	_check(_target(env) == "foe", tag + "Aufbau: Ziel foe")
	env.mission_root.set("_air_asset_status_by_id", {"ship":{"asset_id":"ship", "asset_type":"dropship", "state":"damaged", "integrity":45, "max_integrity":100}})
	_tick(env, 1.0)
	var sortie: Dictionary = _sortie(env)
	_check(String(sortie.get("returning", "")) == "break_off" and Dictionary(sortie.get("air_role", {"x":1})).is_empty() and _target(env) == "", tag + "Rueckflug break_off, Rolle und Ziel leer: " + str(sortie.get("returning")))
	_check(_texts(env, "break_off_return") == ["ship bricht den Einsatz ab und fliegt zur Landezone."], tag + "Ereignis break_off_return mit dem Wortlaut, einmal: " + str(_texts(env, "break_off_return")))
	_check(_order(env).get("verb") != "attack_target", tag + "Angriffsbefehl beendet")
	var engaged: int = _count(env, "target_engaged")
	_tick(env, 3.0)
	_check(_order(env).get("verb") != "attack_target" and _count(env, "target_engaged") == engaged and _count(env, "break_off_return") == 1, tag + "kein neuer Angriffsbefehl im Rueckflug, Ereignis weiter einmal")
	env.transport.boarded = false
	env.pilot.set_meta("dropship_embarked", false)
	_tick(env, 2.0)
	_check(_count(env, "role_ended") == 0 and String(_sortie(env).get("returning", "")) == "break_off", tag + "Pilotverlust im Rueckflug: kein role_ended, Rueckflug bleibt")
	env.flow.free()
	# Treibstoff-Rueckflug: ebenfalls keine Zielwahl.
	var env2: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_circle(env2, "cas", "c6b")
	_tick(env2, 0.6)
	_check(bool(env2.mission_root._air_begin_return("ship", "fuel").get("ok", false)), tag + "Aufbau 2: Rueckflug wegen Treibstoff")
	var engaged2: int = _count(env2, "target_engaged")
	_tick(env2, 3.0)
	_check(_target(env2) == "" and _order(env2).get("verb") != "attack_target" and _count(env2, "target_engaged") == engaged2, tag + "im Treibstoff-Rueckflug keine Zielwahl")
	env2.flow.free()


## Fall 7: ohne Sortie wird die Sicht nie abgefragt.
func _case_7() -> void:
	var tag := "[7 keine Sortie] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_tick(env, 5.0)
	_check(env.vision.calls == 0 and Dictionary(env.mission_root.get("_air_support_sorties")).is_empty(), tag + "100 Ticks ohne Sortie: keine Sichtabfrage (%d)" % env.vision.calls)
	env.flow.free()


## Fall 8: manuelles "Feuer" ersetzt das Ziel, die Rolle bleibt.
func _case_8() -> void:
	var tag := "[8 manueller Angriff] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10), "foe3":Vector2i(12, 10)}, ["foe", "foe3"])
	_circle(env, "cas", "c8")
	_tick(env, 0.6)
	_check(_target(env) == "foe3", tag + "Aufbau: Ziel foe3")
	var manual: Dictionary = env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"foe", "request_id":"man8"})
	_check(bool(manual.get("ok", false)), tag + "Aufbau: manueller Angriffsbefehl auf foe: " + str(manual))
	_tick(env, 3.0)
	var snap: Dictionary = env.mission_root.get_air_support_role_snapshot("ship")
	_check(_target(env) == "foe" and String(snap.get("role", "")) == "cas" and _order(env).get("target_id") == "foe", tag + "Ziel foe, Rolle bleibt cas: %s / %s" % [_target(env), str(snap.get("role"))])
	env.flow.free()


## Fall 9 (Plan Zeile 32): Pilot faellt waehrend der Rolle weg: role_ended "kein Pilot an Bord", das Schiff schwebt, kein Schuss, Treibstoff-Uhr unberuehrt.
func _case_9() -> void:
	var tag := "[9 Pilot weg] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_circle(env, "cas", "c9")
	_tick(env, 6.0)
	_check(env.shots.size() >= 2, tag + "Aufbau: vor dem Pilotverlust fallen mehrere Schuesse: %d" % env.shots.size())
	env.transport.boarded = false
	env.pilot.set_meta("dropship_embarked", false)
	_tick(env, 1.0)
	_check(_count(env, "role_ended") == 1 and _texts(env, "role_ended") == ["Rolle beendet – kein Pilot an Bord."], tag + "genau ein role_ended mit dem Wortlaut: " + str(_texts(env, "role_ended")))
	var snap: Dictionary = env.mission_root.get_air_support_role_snapshot("ship")
	_check(bool(snap.get("ok", false)) and bool(snap.get("airborne", false)) and String(snap.get("role", "x")) == "" and String(snap.get("returning", "x")) == "", tag + "das Schiff ist in der Luft, ohne Rolle: " + str(snap))
	var shots: int = env.shots.size()
	_tick(env, 10.0)
	_check(env.shots.size() == shots and _count(env, "role_ended") == 1, tag + "danach kein Schuss, kein zweites role_ended")


# ---------------------------------------------------------------- Nachbesserung 1
const NEAR_CONFIG := {"circle":{"radius_hex":4, "waypoint_switch_distance":1.0, "arrival_starts_ring":true}, "cas":{"protect_radius":2.0, "pursuit_limit":1.0, "target_poll_seconds":0.5, "friendly_safety_hex":0}, "air_defense":{"protect_radius":8.0, "pursuit_limit":4.0}, "fuel":{"seconds_per_unit":60.0, "units_per_step":1.0, "land_margin":1.0}}

func _damage(env: Dictionary) -> void:
	env.mission_root.set("_air_asset_status_by_id", {"ship":{"asset_id":"ship", "asset_type":"dropship", "state":"damaged", "integrity":45, "max_integrity":100}})


## Fall 10 (W1): Abdrehen, aber der Rueckflug scheitert: Angriffsbefehl weg, kein Schuss mehr, Rolle = reines Kreisen, Meldung role_blocked; kein break_off_return.
func _case_10() -> void:
	var tag := "[10 Abdrehen ohne Rueckflug] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_circle(env, "cas", "c10")
	_tick(env, 3.0)
	_check(_target(env) == "foe" and env.shots.size() >= 1, tag + "Aufbau: CAS greift an und schiesst (%d Schuesse)" % env.shots.size())
	_sortie(env)["landing_grid"] = Vector2i(40, 40)  # Landezone unerreichbar: der Rueckflug scheitert
	_damage(env)
	_tick(env, 1.0)
	var shots: int = env.shots.size()
	_check(_order(env).get("verb") != "attack_target" and _target(env) == "", tag + "Angriffsbefehl geloescht, Zielwahl beendet: " + str(_order(env)))
	_check(String(env.mission_root.get_air_support_role_snapshot("ship").get("role", "")) == "none" and String(_sortie(env).get("returning", "x")) == "", tag + "Rolle faellt auf reines Kreisen zurueck, kein Rueckflug")
	_tick(env, 10.0)
	_check(env.shots.size() == shots and _count(env, "target_engaged") == 1, tag + "in 10 s kein Schuss und kein neuer Angriff (%d -> %d)" % [shots, env.shots.size()])
	_check(_count(env, "break_off_return") == 0, tag + "kein break_off_return, der Rueckflug begann nie")
	_check(_texts(env, "role_blocked") == ["ship bricht den Angriff ab und kreist weiter – Rückflug nicht möglich."] and not String(env.events.filter(func(e): return e.kind == "role_blocked")[0].get("reason", "")).is_empty(), tag + "role_blocked einmal, Wortlaut und Grund des Rueckflugs: " + str(env.events.filter(func(e): return e.kind == "role_blocked")))
	env.flow.free()


## Fall 11 (W2a): "Feuer einstellen" des Spielers haelt die Zielwahl an; "Feuer frei" oder neue Rolle hebt den Halt auf.
func _case_11() -> void:
	var tag := "[11 Feuerhalt] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_circle(env, "cas", "c11")
	_tick(env, 3.0)
	_check(_target(env) == "foe" and env.shots.size() >= 1, tag + "Aufbau: CAS greift an und schiesst")
	env.mission_root.request_air_support_cease_fire("ship", "ui-air-stop:1")
	_tick(env, 3.0)
	var shots: int = env.shots.size()
	_check(_order(env).get("verb") != "attack_target" and _target(env) == "", tag + "nach Feuerstopp bleibt der Angriffsbefehl weg, kein neues Ziel in 3 s")
	_tick(env, 5.0)
	_check(env.shots.size() == shots and _count(env, "target_engaged") == 1, tag + "weiter kein Schuss, kein neues target_engaged")
	_check(_texts(env, "cas_hold") == ["ship hält das Feuer – Luftnahunterstützung wartet."], tag + "Ereignis einmal mit dem Wortlaut: " + str(_texts(env, "cas_hold")))
	var freed: Dictionary = env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"foe", "request_id":"ui-fire:1"})
	var shots_free: int = env.shots.size()
	var t_first := -1.0
	for _s in range(75):
		_tick(env, 0.2)
		_trace(env, "11")
		if env.shots.size() > shots_free:
			t_first = 0.2 * (_s + 1)
			break
	print("AIR_CAS_ROLE MESSUNG 11: erster Schuss nach dem Spielerbefehl nach %.1f s, Nasenfehler %.1f Grad" % [t_first, rad_to_deg(float(env.shots[shots_free])) if env.shots.size() > shots_free else -1.0])
	# Die Nase steht nach dem Feuerstopp bis zu 175 Grad neben dem Ziel; die Drehrate der Cutlass in der Atmosphaere (etwa 0,45 rad/s) braucht dafuer mehr als 10 s: Fenster 15 s.
	_check(t_first > 0.0 and float(env.shots[shots_free]) < deg_to_rad(10.0), tag + "Nachbesserung 2 (B): nach dem Spielerbefehl faellt in 15 s ein Schuss mit Nasenfehler unter 10 Grad (nach %.1f s)" % t_first)
	_tick(env, maxf(10.0 - maxf(t_first, 0.0), 0.0))
	# Ob die Nase den Schussbogen auf dieser engen Bahn trifft, prueft Fall 1 (CAS) und Fall 13 (Schweben); hier zaehlt: Befehl steht, Halt aufgehoben, Nase wird aufs Ziel gesetzt.
	var goal_now: Dictionary = Dictionary(Dictionary(env.combat.get_flight_controls().get("ship", {})).get("goal", {}))
	_check(bool(freed.get("ok", false)) and _order(env).get("target_id") == "foe" and not _sortie(env).has("cas_hold") and goal_now.get("face_plane") == env.mission_root._air_attack_target_plane("ship"), tag + "Feuer frei vom Spieler: Befehl steht, Halt aufgehoben, Nase aufs Ziel gesetzt: " + str(freed))
	env.mission_root.request_air_support_cease_fire("ship", "ui-air-stop:2")
	_tick(env, 2.0)
	_check(_order(env).get("verb") != "attack_target", tag + "zweiter Feuerstopp haelt wieder")
	_check(bool(_circle(env, "cas", "c11b").get("ok", false)), tag + "Aufbau: Rolle neu gesetzt")
	_tick(env, 1.0)
	_check(_target(env) == "foe" and _order(env).get("target_id") == "foe", tag + "neue Rolle hebt den Halt auf: CAS greift wieder an")
	env.flow.free()


## Fall 12 (W2b): ein vom Spieler befohlenes Ziel jenseits Radius + Verfolgung bleibt; erst Tod oder Sichtverlust gibt es an CAS zurueck.
## Unterscheidung: Befehle mit Kennung "air-role-cas:" sind CAS-Ziele (order_id merkt sich der Sortie-Eintrag als cas_order_id), alle anderen gehoeren dem Spieler.
func _case_12() -> void:
	var tag := "[12 Spielerziel bleibt] "
	var env: Dictionary = _build({"near":Vector2i(11, 10), "far":Vector2i(16, 10)}, ["near", "far"])
	env.mission_root.set("_air_role_data_cache", NEAR_CONFIG.duplicate(true))
	_circle(env, "cas", "c12")
	_tick(env, 0.6)
	_check(_target(env) == "near", tag + "Aufbau: CAS waehlt das nahe Ziel (Radius 2, Verfolgung 1): '%s'" % _target(env))
	var manual: Dictionary = env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"far", "request_id":"ui-fire:12"})
	_check(bool(manual.get("ok", false)), tag + "Aufbau: Spieler befiehlt das ferne Ziel (Abstand 6): " + str(manual))
	_tick(env, 4.0)
	_check(_target(env) == "far" and _order(env).get("target_id") == "far", tag + "nach 4 s gilt weiter das Spielerziel, CAS hat es nicht verworfen: '%s'" % _target(env))
	env.foes["far"].health = 0
	_tick(env, 1.0)
	_check(_target(env) == "near" and _order(env).get("target_id") == "near", tag + "Spielerziel tot: CAS waehlt wieder selbst (near): '%s'" % _target(env))
	var again: Dictionary = env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"near", "request_id":"ui-fire:12b"})
	env.foes["far"].health = 100
	var far_order: Dictionary = env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"far", "request_id":"ui-fire:12c"})
	env.vision.ids = ["near"]
	_tick(env, 1.0)
	_check(bool(again.get("ok", false)) and bool(far_order.get("ok", false)) and _target(env) == "near" and _order(env).get("target_id") == "near", tag + "Spielerziel nicht mehr sichtbar: CAS uebernimmt wieder (near): '%s'" % _target(env))
	env.flow.free()


## Fall 13 (Luecke B): ein schwebendes Schiff ohne Rundbahn dreht auf den Angriffsbefehl des Spielers und schiesst, wenn der Platz frei ist.
func _case_13() -> void:
	var tag := "[13 Schweben, Nase aufs Ziel] "
	var env: Dictionary = _build({"foe":Vector2i(10, 15)}, ["foe"])
	_check(bool(env.mission_root.request_air_support_takeoff("ship").get("ok", false)), tag + "Aufbau: Start von Hand, keine Rundbahn")
	env.transport.parked["ship"] = false
	_tick(env, 3.0)
	var heading0: float = float(_pose(env, "ship").heading_rad)
	var pos: Vector2 = _pose(env, "ship").position_plane
	var bearing: float = (GRID.HEX.axial_to_plane(Vector2(10, 15)) - pos).angle()
	_check(absf(wrapf(bearing - heading0, -PI, PI)) > deg_to_rad(40.0), tag + "Aufbau: das Ziel liegt mehr als 40 Grad neben der Nase (%.0f)" % rad_to_deg(absf(wrapf(bearing - heading0, -PI, PI))))
	var ordered: Dictionary = env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"foe", "request_id":"ui-fire:13"})
	_check(bool(ordered.get("ok", false)), tag + "Aufbau: Angriffsbefehl auf foe: " + str(ordered))
	_tick(env, 20.0)
	var heading1: float = float(_pose(env, "ship").heading_rad)
	_check(env.shots.size() >= 1, tag + "nach dem Drehen faellt ein Schuss (%d)" % env.shots.size())
	_check(not env.shots.is_empty() and float(env.shots[0]) < deg_to_rad(10.0), tag + "beim ersten Schuss Nasenfehler unter 10 Grad: %.1f" % (rad_to_deg(float(env.shots[0])) if not env.shots.is_empty() else -1.0))
	_check(absf(wrapf(heading1 - heading0, -PI, PI)) > deg_to_rad(20.0), tag + "die Nase hat sich gedreht (%.0f Grad)" % rad_to_deg(absf(wrapf(heading1 - heading0, -PI, PI))))
	env.flow.free()


## Fall 14 (K1): Haltepunkt aus dem Bremsweg; Buccaneer und Cutlass: nach 3 s Tempo unter 0,1, hoechstens ein Feld ueber den Haltepunkt hinaus.
func _case_14() -> void:
	for model in ["cutlass", "buccaneer"]:
		var tag := "[14 Bremsweg %s] " % model
		var env: Dictionary = _build({}, [], {}, model)
		_check(bool(_circle(env, "none", "c14" + model).get("ok", false)), tag + "Aufbau: Kreisen")
		_tick(env, 14.0)
		var pose0: Dictionary = _pose(env, "ship")
		var speed0: float = Vector2(pose0.velocity_plane).length()
		var cleared: Dictionary = env.mission_root.request_air_support_role_clear("ship", "k14" + model)
		_check(bool(cleared.get("ok", false)), tag + "Aufbau: Kreisen aus: " + str(cleared))
		var control: Dictionary = Dictionary(env.combat.get_flight_controls().get("ship", {}))
		var goal: Vector2 = Dictionary(control.get("goal", {})).get("target_plane", Vector2(pose0.position_plane))
		var direction: Vector2 = Vector2(pose0.velocity_plane).normalized()
		var overshoot := -INF
		for _i in range(60):
			_tick(env, DT)
			overshoot = maxf(overshoot, (Vector2(_pose(env, "ship").position_plane) - goal).dot(direction))
		var speed: float = Vector2(_pose(env, "ship").velocity_plane).length()
		print("AIR_CAS_ROLE MESSUNG %s: Tempo beim Kommando %.2f, nach 3 s %.3f, Ueberschuss ueber den Haltepunkt %.2f Felder" % [model, speed0, speed, overshoot])
		_check(speed < 0.1, tag + "nach 3 s Tempo unter 0,1 (%.3f)" % speed)
		_check(overshoot <= 1.0, tag + "hoechstens ein Feld ueber den Haltepunkt hinaus (%.2f)" % overshoot)
		env.flow.free()


## Fall 15 (K6): kein selbst gewaehltes Ziel mit eigenen Leuten im Umkreis 2; Meldung hoechstens einmal je 10 s; Handfeuer bleibt frei.
func _case_15() -> void:
	var tag := "[15 eigene Leute] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"], {"friend":Vector2i(14, 10)})
	_circle(env, "cas", "c15")
	_tick(env, 5.0)
	_check(_target(env) == "" and _order(env).get("verb") != "attack_target" and env.shots.is_empty(), tag + "eigene Einheit 1 Feld neben dem Gegner: kein Ziel, kein Schuss")
	_check(_texts(env, "cas_friendly_close") == ["ship: Ziel zu nah an eigenen Leuten – kein Angriff."], tag + "Meldung einmal mit dem Wortlaut: " + str(_texts(env, "cas_friendly_close")))
	_tick(env, 4.0)
	_check(_count(env, "cas_friendly_close") == 1, tag + "nach 9 s weiter nur eine Meldung")
	_tick(env, 3.0)
	_check(_count(env, "cas_friendly_close") == 2, tag + "nach 12 s die zweite (alle 10 s)")
	var manual: Dictionary = env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"foe", "request_id":"ui-fire:15"})
	_check(bool(manual.get("ok", false)), tag + "Handfeuer des Spielers bleibt moeglich: " + str(manual))
	env.flow.free()
	var env2: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"], {"friend":Vector2i(16, 10)})
	_circle(env2, "cas", "c15b")
	_tick(env2, 1.0)
	_check(_target(env2) == "foe" and _count(env2, "cas_friendly_close") == 0, tag + "eigene Einheit 3 Felder entfernt: Ziel wird gewaehlt")
	env2.flow.free()


## Fall 16 (K5): nach Angriffsende wird die Ausrichtung aufs alte Ziel sofort geloest.
func _case_16() -> void:
	var tag := "[16 Ausrichtung loesen] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_circle(env, "cas", "c16")
	_tick(env, 3.0)
	_check(bool(_sortie(env).get("aim_attack", false)), tag + "Aufbau: Ausrichtung aufs Ziel gesetzt")
	env.foes["foe"].health = 0
	_tick(env, 1.0)
	_check(not _sortie(env).has("aim_attack") and _target(env) == "", tag + "Ziel tot: aim_attack nach 1 s geloest")
	env.flow.free()


## Fall 17 (Nachbesserung 2, A): Rundbahn an der Kartenkante (Mitte (10,10)), Angriff / Feuerstopp / Angriff, 30 s: nie 2 s starr bei Tempo oder Drall, Wegpunkt wechselt.
func _case_17() -> void:
	var tag := "[17 Kartenrand] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_circle(env, "cas", "c17")
	var st := {}
	_watch(env, 3.0, st)
	env.mission_root.request_air_support_cease_fire("ship", "ui-air-stop:17")
	_watch(env, 3.0, st)
	var again: Dictionary = env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"foe", "request_id":"ui-fire:17"})
	_watch(env, 24.0, st)
	print("AIR_CAS_ROLE MESSUNG 17: laengste Starre %.2f s, Wegpunktwechsel %d, Status %s" % [float(st.max_still), int(st.get("changes", 0)), String(env.combat.get_flight_status("ship").get("reason", ""))])
	_check(bool(again.get("ok", false)), tag + "Aufbau: zweiter Angriffsbefehl: " + str(again))
	_check(float(st.max_still) < 2.0, tag + "nie 2 s starr bei Tempo/Drall ueber 0,05 (%.2f s)" % float(st.max_still))
	_check(int(st.get("changes", 0)) >= 2, tag + "der Wegpunkt wechselt mindestens zweimal (%d)" % int(st.get("changes", 0)))
	env.flow.free()


## Fall 18 (Nachbesserung 2, A): gesetzte Einfrierlage (Kurs -88 Grad, Tempo 0,5 zum Rand): nach hoechstens 2 s bewegt sich das Schiff wieder.
func _case_18() -> void:
	var tag := "[18 Einfrierlage] "
	var env: Dictionary = _build({}, [])
	_circle(env, "none", "c18")
	_tick(env, 2.0)
	var flight: RefCounted = env.fleet.get_flight_state("ship")
	# Die aeusserste Lage nahe Reihe 6, in der die Huelle bei Kurs -88 Grad noch ganz auf der Karte liegt (ruhend gueltig; erst der Schritt zum Rand ragt hinaus).
	var edge: Vector2 = GRID.HEX.axial_to_plane(Vector2(10, 5))
	var inner: Vector2 = GRID.HEX.axial_to_plane(Vector2(10, 10))
	var spot: Vector2 = GRID.HEX.axial_to_plane(Vector2(10, 6))
	var footprint: Array = env.mission_root._resolve_air_support_craft("ship").equipment.get_space_flight_profile("ship").footprint_hexes
	for k in range(0, 41):
		var candidate: Vector2 = edge.lerp(inner, float(k) / 40.0)
		var probe: Dictionary = flight.get_snapshot()
		probe.merge({"position_plane":candidate, "heading_rad":deg_to_rad(-88.0), "footprint_hexes":footprint}, true)
		var swept: Dictionary = NAV.preview_swept_cells(probe, probe)
		if swept.get("ok", false) and env.mission_root._air_support_cells_on_map(swept.cells):
			spot = candidate
			break
	var outward: Vector2 = (edge - inner).normalized()
	env.tick = int(env.tick) + 1
	var forced: Dictionary = flight.commit_motion({"expected_revision":flight.get_snapshot().revision, "position_plane":spot, "heading_rad":deg_to_rad(-88.0), "velocity_plane":outward * 0.5, "angular_velocity":0.0}, int(env.tick))
	_check(bool(forced.get("ok", false)), tag + "Aufbau: Einfrierlage gesetzt: " + str(forced))
	var st := {}
	for _d in range(10):
		_watch(env, 0.2, st)
		var dp: Dictionary = _pose(env, "ship")
		print("AIR_CAS_ROLE TRACE 18 pos=%s head=%.1f v=%.3f w=%.3f wp=%d status=%s ctl=%s" % [str(dp.position_plane), rad_to_deg(float(dp.heading_rad)), Vector2(dp.velocity_plane).length(), float(dp.angular_velocity), int(_sortie(env).get("waypoint_index", -1)), String(env.combat.get_flight_status("ship").get("reason", "")), str(env.combat.get_flight_controls().has("ship"))])
	var before: Vector2 = _pose(env, "ship").position_plane
	var heading_before: float = float(_pose(env, "ship").heading_rad)
	_watch(env, 1.0, st)
	var moved: float = before.distance_to(_pose(env, "ship").position_plane)
	var turned: float = absf(wrapf(float(_pose(env, "ship").heading_rad) - heading_before, -PI, PI))
	print("AIR_CAS_ROLE MESSUNG 18: Starre %.2f s, Weg in 1 s %.3f, Drehung %.4f, Status %s" % [float(st.max_still), moved, turned, String(env.combat.get_flight_status("ship").get("reason", ""))])
	_check(float(st.max_still) < 2.0 and (moved > 0.02 or turned > 0.002), tag + "nach hoechstens 2 s bewegt sich das Schiff wieder (Starre %.2f s, Weg %.3f)" % [float(st.max_still), moved])
	env.flow.free()


## Fall 19 (Nachbesserung 2, N1): Abbruch mit gescheitertem Rueckflug, danach Spieler-Angriffsbefehl: in 10 s faellt ein Schuss (der Feuerstopp kommt nur einmal).
func _case_19() -> void:
	var tag := "[19 Feuer nach Abbruch] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_circle(env, "cas", "c19")
	_tick(env, 3.0)
	_sortie(env)["landing_grid"] = Vector2i(40, 40)
	_damage(env)
	_tick(env, 2.0)
	var shots: int = env.shots.size()
	# Solange der Rumpf unter der Grenze des Stils liegt, lehnt der Angriffsbefehl ab (hull_too_damaged); erst ein anderer Stil (aggressiv: Grenze 10 %) gibt ihn frei.
	env.transport.style = "aggressiv"
	var ordered: Dictionary = env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"foe", "request_id":"ui-fire:19"})
	# Die Rolle ist jetzt "none": das Schiff kreist weiter und dreht die Nase (aus beliebiger Lage) aufs Ziel; der erste Schuss kommt, sobald sie im Bogen steht (hier bis 30 s).
	for _s in range(150):
		_tick(env, 0.2)
		if env.shots.size() > shots: break
	_check(bool(ordered.get("ok", false)) and env.shots.size() > shots, tag + "Spielerbefehl nach gescheitertem Abbruch: in 30 s ein Schuss (%d -> %d) %s" % [shots, env.shots.size(), str(ordered)])
	# Wieder unter der Grenze (Stil normal): der Abbruch-Zweig laeuft weiter, loescht den Spielerbefehl aber nicht noch einmal (der Feuerstopp kam schon).
	env.transport.style = "normal"
	_tick(env, 2.0)
	_check(_order(env).get("verb") == "attack_target" and bool(_sortie(env).get("break_off_stopped", false)), tag + "der Abbruch-Zweig sendet keinen zweiten Feuerstopp: " + str(_order(env)))
	env.flow.free()


## Fall 20 (Nachbesserung 2, N2): eigene Leute ruecken an das laufende CAS-Ziel heran: CAS gibt es auf (Meldung einmal), ein Spielerziel bleibt.
func _case_20() -> void:
	var tag := "[20 Freund rueckt an] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"], {"friend":Vector2i(16, 10)})
	_circle(env, "cas", "c20")
	_tick(env, 3.0)
	_check(_target(env) == "foe" and env.shots.size() >= 1, tag + "Aufbau: CAS greift an und schiesst")
	var rt: Object = env.mission_root.get("_hex_ground_runtime")
	var moved: Dictionary = rt.relocate_unit("friend", Vector2i(14, 10), int(rt.get("_revision")))
	_check(bool(moved.get("ok", false)), tag + "Aufbau: Freund rueckt neben das Ziel: " + str(moved))
	_tick(env, 1.0)
	var shots: int = env.shots.size()
	_check(_target(env) == "" and _order(env).get("verb") != "attack_target", tag + "CAS gibt das Ziel auf: '%s' / %s" % [_target(env), str(_order(env))])
	_tick(env, 3.0)
	_check(env.shots.size() == shots and _count(env, "cas_friendly_close") == 1, tag + "danach kein Schuss, Meldung einmal (%d Schuesse, %d Meldungen)" % [env.shots.size() - shots, _count(env, "cas_friendly_close")])
	var manual: Dictionary = env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"foe", "request_id":"ui-fire:20"})
	_tick(env, 3.0)
	_check(bool(manual.get("ok", false)) and _target(env) == "foe" and _order(env).get("target_id") == "foe", tag + "ein Spielerziel bleibt unberuehrt: '%s'" % _target(env))
	env.flow.free()


## Fall 21 (Nachbesserung 2, K1): Zielen im Schweben rutscht nicht auf den Gegner zu (Lage aendert sich um weniger als 0,1 Felder).
func _case_21() -> void:
	var tag := "[21 Schweben ohne Kriechen] "
	var env: Dictionary = _build({"foe":Vector2i(10, 15)}, ["foe"])
	env.mission_root.request_air_support_takeoff("ship")
	env.transport.parked["ship"] = false
	_tick(env, 3.0)
	var pos0: Vector2 = _pose(env, "ship").position_plane
	env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"foe", "request_id":"ui-fire:21"})
	var far := 0.0
	var turned := 0.0
	var heading0: float = float(_pose(env, "ship").heading_rad)
	for _s in range(40):
		_tick(env, 0.2)
		far = maxf(far, Vector2(_pose(env, "ship").position_plane).distance_to(pos0))
		turned = maxf(turned, absf(wrapf(float(_pose(env, "ship").heading_rad) - heading0, -PI, PI)))
	_check(turned > deg_to_rad(20.0), tag + "Aufbau: die Nase dreht (%.0f Grad)" % rad_to_deg(turned))
	_check(far < 0.1, tag + "die Lage aendert sich beim Drehen um weniger als 0,1 Felder (%.3f)" % far)
	env.flow.free()


## Fall 22 (Nachbesserung 2, K2/K3): Liste der Systemvorsaetze; cas_hold im Snapshot.
func _case_22() -> void:
	var tag := "[22 Kennungen] "
	var env: Dictionary = _build({}, [])
	for id in ["air-return:x", "air-role-cas-lost:x", "air-role-nopilot:x", "air-break-off:x", "ground-fire-break-off:x", "shootdown-stop:x"]:
		_check(env.mission_root._air_system_request(id), tag + "Systemkennung: " + id)
	for id in ["air-support-order:x", "air-support-fire:x", "air-support-cease:x", "ui-air-stop:x", "ui-air-role-clear:x", "ui-fire:x", ""]:
		_check(not env.mission_root._air_system_request(id), tag + "Spielerkennung: '%s'" % id)
	_circle(env, "cas", "c22")
	_check(not bool(env.mission_root.get_air_support_role_snapshot("ship").get("cas_hold", true)), tag + "K2: cas_hold im Snapshot, anfangs false")
	env.mission_root.request_air_support_cease_fire("ship", "air-support-cease:22")
	_check(bool(env.mission_root.get_air_support_role_snapshot("ship").get("cas_hold", false)), tag + "K3: ein Feuerstopp des Adapters haelt CAS an, Snapshot cas_hold true")
	env.flow.free()


## Luftrollen 4b, Nachbesserung 1 (K2): Wechsel CAS -> nur kreisen beendet den Angriffsbefehl, den CAS selbst gegeben hat; danach kein Schuss mehr, cas_order_id geloescht.
func _case_23() -> void:
	var tag := "[23 CAS -> kreisen] "
	var env: Dictionary = _build({"foe":Vector2i(13, 10)}, ["foe"])
	_check(bool(_circle(env, "cas", "c23").get("ok", false)), tag + "Aufbau: CAS an (10,10)")
	_tick(env, 3.0)
	_check(_order(env).get("target_id") == "foe" and String(_sortie(env).get("cas_order_id", "")) != "", tag + "Aufbau: CAS hat selbst den Befehl auf foe gegeben: " + str(_order(env)))
	_check(bool(_circle(env, "none", "c23b").get("ok", false)), tag + "Spieler setzt nur kreisen")
	_check(_order(env).get("verb") != "attack_target" and _target(env) == "" and not _sortie(env).has("cas_order_id"), tag + "Befehl beendet, Ziel leer, cas_order_id geloescht: " + str(_order(env)))
	var shots_before: int = env.shots.size()
	_tick(env, 5.0)
	_check(env.shots.size() == shots_before and _order(env).get("verb") != "attack_target", tag + "danach kein Schuss mehr (%d -> %d)" % [shots_before, env.shots.size()])
	env.flow.free()


## Nur zur Diagnose (Nachbesserung 2, B): Zustand der Ausrichtung alle 0,2 s.
func _trace(env: Dictionary, label: String) -> void:
	var pose: Dictionary = _pose(env, "ship")
	var goal: Dictionary = Dictionary(Dictionary(env.combat.get_flight_controls().get("ship", {})).get("goal", {}))
	var desired: Variant = env.mission_root._air_attack_target_plane("ship")
	var err := -1.0
	if desired != null: err = rad_to_deg(absf(wrapf((Vector2(desired) - Vector2(pose.position_plane)).angle() - float(pose.heading_rad), -PI, PI)))
	print("AIR_CAS_ROLE TRACE %s t=%d face=%s err=%.1f w=%.3f wp=%d status=%s" % [label, int(env.tick), str(goal.has("face_plane")), err, float(pose.angular_velocity), int(_sortie(env).get("waypoint_index", -1)), String(env.combat.get_flight_status("ship").get("reason", ""))])


## Beobachtet den Flug: laengste Zeit ohne Lageaenderung bei Tempo oder Drall ueber 0,05, und Zahl der Wegpunktwechsel.
func _watch(env: Dictionary, seconds: float, st: Dictionary) -> void:
	for _i in range(int(round(seconds / DT))):
		_tick(env, DT)
		var pose: Dictionary = _pose(env, "ship")
		var moving: bool = Vector2(pose.velocity_plane).length() > 0.05 or absf(float(pose.angular_velocity)) > 0.05
		if st.has("pos") and Vector2(pose.position_plane).distance_to(st.pos) < 0.0005 and absf(wrapf(float(pose.heading_rad) - float(st.heading), -PI, PI)) < 0.0005 and moving: st["still"] = float(st.get("still", 0.0)) + DT
		else: st["still"] = 0.0
		st["max_still"] = maxf(float(st.get("max_still", 0.0)), float(st.still))
		st["pos"] = Vector2(pose.position_plane)
		st["heading"] = float(pose.heading_rad)
		var wp: int = int(_sortie(env).get("waypoint_index", -1))
		if st.has("wp") and wp != int(st.wp): st["changes"] = int(st.get("changes", 0)) + 1
		st["wp"] = wp


func _initialize() -> void:
	_case_1()
	_case_2()
	_case_3()
	_case_4()
	_case_5()
	_case_6()
	_case_7()
	_case_8()
	_case_9()
	_case_10()
	_case_11()
	_case_12()
	_case_13()
	_case_14()
	_case_15()
	_case_16()
	_case_17()
	_case_18()
	_case_19()
	_case_20()
	_case_21()
	_case_22()
	_case_23()
	print("AIR_CAS_ROLE passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)
