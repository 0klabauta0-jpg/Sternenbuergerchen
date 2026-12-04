extends "res://scripts/tests/polisa_verwaltung_verifier.gd"

const SHOPS := [
	{"id":"infantry", "x":-16.0, "outside":Vector2i(25,-81), "inside":Vector2i(28,-87),
		"wall":Vector2i(30,-83), "counter":Vector2i(31,-94), "offer":"polisa_pistol"},
	{"id":"armor", "x":0.0, "outside":Vector2i(41,-81), "inside":Vector2i(44,-87),
		"wall":Vector2i(45,-83), "counter":Vector2i(47,-94), "offer":"polisa_backpack"},
]

func _run() -> void:
	if not ISOLATION.require_isolated_user_data(): return
	if not await _open_polisa_campaign():
		await _finish()
		return
	var rig := await _land_at_polisa("administration_terminal")
	if rig.is_empty():
		await _finish()
		return
	var station: Node = rig.station
	var controller: Node = rig.controller
	var hints_off := _button(root, "HintsOff")
	if hints_off != null and hints_off.is_visible_in_tree():
		await _click(hints_off)
	if not _check(await _wait(func(): return bool(controller.call("get_polisa_administration_access",_craft_id).get("can_walk",false)), TIMEOUT_MS), "Landed crew can start a ground walk"):
		await _finish()
		return
	var access: Dictionary = controller.call("get_polisa_administration_access", _craft_id)
	var unit_id := String(access.get("approach_unit_id", ""))
	var sim: Node = rig.simulation
	var unit: Node = sim.call("_resolve_known_unit", unit_id)
	if _check(is_instance_valid(unit), "Crew character comes from the regular campaign registry"):
		for shop: Dictionary in SHOPS:
			if not await _visit(rig, unit, unit_id, _network_shop_geometry(rig, shop)): break
	await _finish()

func _visit(rig: Dictionary, unit: Node, unit_id: String, shop: Dictionary) -> bool:
	var terrain: Node = rig.terrain
	var station: Node = rig.station
	var controller: Node = rig.controller
	var view: Node = rig.view
	var shop_id: String = shop.id
	var door: Vector2 = shop.get("door", Vector2(shop.x, -2.0))
	station.call("_select_page", "explore")
	for key: String in ["wall", "counter"]:
		var grid: Vector2i = shop[key]
		_check(terrain.call("get_tile_at_grid", grid) != null and not bool(terrain.call("is_walkable", grid))
			and bool(terrain.call("blocks_los_at_grid", grid)), shop_id + " blocks movement and sight at source " + key)
	for key: String in ["outside", "inside"]:
		var goal: Vector2i = shop[key]
		if not _check(bool(terrain.call("is_walkable", goal)), shop_id + " real tile " + key + " walkable"):
			return false
		if not _check(bool(controller.call("_send_direct_unit_command", unit, "move", terrain.call("grid_to_world", goal))), shop_id + " accepts regular move " + key):
			return false
		var reached := false
		var gate := Vector2i(999,999)
		var visited := {}
		var deadline := Time.get_ticks_msec() + 150000
		while Time.get_ticks_msec() < deadline:
			var state: Dictionary = rig.simulation.call("get_hex_unit_state", unit_id)
			if not state.is_empty():
				var grid: Vector2i = state.grid
				visited[grid] = true
				var local := STATION.iso_to_plane(terrain.call("grid_to_world", grid)) - STATION_ORIGIN
				if key == "inside" and absf(local.x - door.x) <= 2.05 and absf(local.y - door.y) <= .8:
					gate = grid
				if grid == goal:
					reached = true
					break
			await process_frame
		print("POLISAR_SHOPS_WALK shop=",shop_id," unit=",unit_id," goal=",goal," gate=",gate," observed_cells=",visited.size())
		if not _check(reached and (key == "outside" or gate.x != 999), shop_id + " crew moves through open threshold to " + key):
			return false
	if _capture_enabled():
		await _capture(view, terrain.call("grid_to_world", shop.inside), "polisar_shop_walk_" + shop_id)
	if not _check(await _click(_button(station, "PolisaCategory_" + shop_id)), shop_id + " regular shop button"):
		return false
	var product_name: String = "Product_" + shop.offer
	if not _check(station.find_child(product_name, true, false) != null, shop_id + " normal offer listed"):
		return false
	var buy := await _scroll_to_purchase(station, product_name)
	var before: Dictionary = _runtime.call("get_polisa_snapshot")
	var offer: Dictionary = before.offers[shop.offer]
	if not _check(await _click(buy), shop_id + " regular buy"):
		return false
	var after: Dictionary = _runtime.call("get_polisa_snapshot")
	_check(int(after.credits) == int(before.credits) - int(offer.unit_price), shop_id + " buy updates credits through station transaction")
	var supply: Dictionary = _runtime.call("get_snapshot").get("supply", {}).get("inventory", {})
	var cargo := int(supply.get("craft:" + _craft_id, {}).get("items", {}).get(offer.item_id, 0))
	var lift := int(supply.get("station:polisa:lift", {}).get("items", {}).get(offer.item_id, 0))
	_check(cargo + lift > 0, shop_id + " buy places item in actual stock (%d/%d)" % [cargo, lift])
	return true

func _scroll_to_purchase(station: Node, product_name: String) -> Button:
	var deadline := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < deadline:
		var product := station.find_child(product_name, true, false)
		if product != null:
			for control: Node in product.find_children("*", "Button", true, false):
				if control.text != "Kaufen":
					continue
				var button := control as Button
				if DisplayServer.get_name() == "headless":
					return button
				var scroll := button.get_parent()
				while scroll != null and not scroll is ScrollContainer:
					scroll = scroll.get_parent()
				if scroll == null or scroll.get_global_rect().has_point(button.get_global_rect().get_center()):
					return button
				scroll.ensure_control_visible(button)
				break
		await process_frame
	return null
