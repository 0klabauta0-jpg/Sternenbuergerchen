extends SceneTree
## Befund 1 (Kampagne, 05.12.2026): Kaufen und Tanken am Handelsposten waren gesperrt, weil die Versorgungsflaechen
## (place_presentation.ground_services) noch auf den alten Deckkoordinaten standen, waehrend die Landedecks gleicher ID
## (place_presentation.pads) seit 4bd6527d1 auf Spielmass verschoben sind. Ein auf dem Deck gelandetes Schiff muss den
## Dienst erhalten (ground_service_access.at_position), abseits davon nicht.
const ACCESS = preload("res://scripts/mission/ground_service_access.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")

var _passed := 0
var _failed := 0


## Stub: Weltposition == Axialkoordinate. at_position liest nur world_to_grid_float.
class AxialRegistry extends Node:
	func world_to_grid_float(position: Vector2) -> Vector2:
		return position


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _init() -> void:
	var registry := AxialRegistry.new()
	var map := TerrainMapData.load_from_file("res://maps/trade_outpost.json")
	var presentation := map.get_place_presentation()
	var services: Array = presentation.get("ground_services", [])
	_check(services.size() >= 2, "trade_outpost hat Versorgungsflaechen")
	for pad: Dictionary in Array(presentation.get("pads", [])):
		var id := String(pad.get("id", ""))
		var has_service := false
		for service: Dictionary in services:
			has_service = has_service or String(service.get("id", "")) == id
		if not has_service:
			continue
		var center := Vector2(float(pad.center[0]), float(pad.center[1]))
		var landed_world := HEX.plane_to_axial(center)
		var access: Dictionary = ACCESS.at_position(map, registry, landed_world, true)
		_check(String(access.get("pad_id", "")) == id and Array(access.get("services", [])).has("refuel")
			and Array(access.get("services", [])).has("trade"),
			"Landung auf Deck %s gibt Kaufen und Tanken frei (%s)" % [id, access])
		var corner := center + Vector2(float(pad.size[0]), float(pad.size[1])) * 0.45
		_check(String(ACCESS.at_position(map, registry, HEX.plane_to_axial(corner), true).get("pad_id", "")) == id,
			"Deckrand von %s liegt noch in der Versorgungsflaeche" % id)
	var far := ACCESS.at_position(map, registry, HEX.plane_to_axial(Vector2(200.0, 200.0)), true)
	_check(far.is_empty(), "Abseits der Decks kein Versorgungsdienst")
	var unauthorized := ACCESS.at_position(map, registry, HEX.plane_to_axial(Vector2(-13.5, 4.330127)), false)
	_check(unauthorized.is_empty(), "Ohne Berechtigung kein Versorgungsdienst")
	registry.free()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
