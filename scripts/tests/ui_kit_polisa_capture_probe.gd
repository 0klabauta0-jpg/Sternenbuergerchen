extends SceneTree
## Bildbeleg UI_BAUKASTEN_2026_12_06, Paket 2b: Polisa-Stationsmenue und Laden (Seite Handwaffen mit Produktkarten) mit Kit
## (nachher) und gleich danach ohne Kit (vorher). Station mit Fixture-Adapter (wie polisa_recruit_ui_wiring_verifier) vor dunklem
## Grund; die 3D-Station gehoert nicht zum Beleg. Ohne --headless: --resolution 1920x1080 -- <ausgabeordner>
## Dateien: paket2b_polisa_{menue,laden}_{vorher,nachher}.png
class FixtureAdapter extends Node:
	func get_polisa_globe_controller() -> Node: return null
	func get_polisa_snapshot() -> Dictionary:
		var offers := {
			"rifle_std": {"category": "infantry", "item_id": "rifle", "name": "Sturmgewehr M4", "unit_price": 120, "unlimited": true},
			"pistol_std": {"category": "infantry", "item_id": "pistol", "name": "Dienstpistole", "unit_price": 60, "unlimited": true},
			"ammo_rifle": {"category": "infantry", "item_id": "ammo_rifle", "name": "Gewehrmunition", "unit_price": 10, "unlimited": true},
			"backpack": {"category": "infantry", "item_id": "backpack", "name": "Rucksack", "unit_price": 40, "unlimited": false},
		}
		return {"service_ready": true, "campaign_mode": true, "craft_id": "ship", "craft_name": "Pallasch", "credits": 900,
			"fuel": 60.0, "fuel_capacity": 100.0, "local_crafts": [{"craft_id": "ship", "name": "Pallasch"}], "stock": {"backpack": 3},
			"offers": offers, "inventory": {}, "people": [{"unit_id": "u1", "name": "Mara Voss", "equipment_allowed": true}]}
	func request_operation(_operation: String, _payload: Dictionary = {}) -> Dictionary:
		return {"ok": true}


func _init() -> void:
	call_deferred("_run")


func _wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
	await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	var image: Image = root.get_viewport().get_texture().get_image()
	image.save_png(path)
	print("CAPTURED ", path, " ", image.get_size())


func _pair(screen: Control, out_dir: String, label: String) -> void:
	_save(out_dir.path_join("paket2b_polisa_%s_nachher.png" % label))
	for kit_root: Control in screen.get("_kit_roots"):
		UiKit.apply(kit_root, false)
	await _wait(0.4)
	_save(out_dir.path_join("paket2b_polisa_%s_vorher.png" % label))
	screen.call("_apply_kit")
	await _wait(0.3)


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	UiMotion.set_reduced(true)
	var ground := ColorRect.new()
	ground.color = Color("1b2a30")
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(ground)
	var adapter := FixtureAdapter.new()
	root.add_child(adapter)
	var screen: Control = load("res://scripts/ui/polisa_station_screen.gd").new()
	root.add_child(screen)
	screen.theme = TacticalUITheme.get_theme()
	screen.call("configure", adapter)
	screen.call("refresh", adapter.get_polisa_snapshot())
	await _wait(0.8)
	await _pair(screen, out_dir, "menue")
	screen.call("_select_page", "infantry")
	screen.call("refresh", adapter.get_polisa_snapshot())
	await _wait(0.8)
	await _pair(screen, out_dir, "laden")
	quit(0)
