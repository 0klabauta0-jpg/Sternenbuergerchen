extends SceneTree
## A6 (Codex-Review 05.12.): Die Pleitepruefung (singleplayer_runtime_adapter._bankruptcy_sellable_proceeds) rechnet die
## Restnachfrage des Haendlers je Ort einmal, nicht je Schiff. Zwei Schiffe mit je einem Duenger bei Nachfrage 1 am
## selben Ort ergeben 34 (wie der tatsaechliche Verkauf); ein drittes Schiff an einem anderen Ort zaehlt getrennt.
const SUPPLY := preload("res://scripts/core/singleplayer_supply_state.gd")
var passed := 0
var failed := 0

class Adapter extends "res://scripts/meta/singleplayer_runtime_adapter.gd":
	var places := {"a":"muellers_farm", "b":"muellers_farm", "c":"templanon"}
	func _service_context(id: String) -> Dictionary:
		return {"location_id":String(places.get(id, "")), "service_ids":["trade"], "craft_busy":false}

func check(condition: bool, text: String) -> void:
	if condition: passed += 1
	else:
		failed += 1
		print("FAIL: " + text)

func _init() -> void: call_deferred("_run")

func _run() -> void:
	var supply = SUPPLY.new()
	var adapter = Adapter.new()
	supply.configure([])
	supply.configure_inventory([], ["a", "b", "c"])
	adapter._supply = supply
	for craft in ["a", "b", "c"]:
		supply._inventory["craft:" + craft].items["duenger"] = 1
	for place in ["muellers_farm", "templanon"]:
		supply._market_stock[supply._market_key(place, "duenger")] = 1
	var shared: int = supply.get_sellable_proceeds("muellers_farm", ["craft:a", "craft:b"])
	check(shared == 34, "Versorgung: gemeinsame Nachfrage am Ort ergibt 34 (%d)" % shared)
	var same_place: int = adapter._bankruptcy_sellable_proceeds(["a", "b"])
	check(same_place == 34, "Pleitepruefung: zwei Schiffe am selben Ort bei Nachfrage 1 ergeben 34 (%d)" % same_place)
	var two_places: int = adapter._bankruptcy_sellable_proceeds(["a", "b", "c"])
	check(two_places == 68, "Pleitepruefung: zweiter Ort wird getrennt gerechnet, 34 + 34 = 68 (%d)" % two_places)
	var sold := 0
	for craft in ["a", "b"]:
		var result: Dictionary = supply.apply_command({"contract_category":"singleplayer_supply","operation":"sell","request_id":"pleite-" + craft,"payload":{"source_container_id":"craft:" + craft,"item_id":"duenger","quantity":1}}, {"location_id":"muellers_farm","craft_busy":false,"craft_id":craft})
		sold += int(result.get("proceeds", 0))
	check(sold == same_place, "Schaetzung entspricht dem tatsaechlichen Verkauf am selben Ort (%d)" % sold)
	adapter.free()
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)
