extends SceneTree
## Kartenansicht im Einsatz (06.12.2026, Task docs/tasks/KARTENANSICHT_EINSATZ_2026_12_06.md).
## Kopflos, echte TerrainMap3DView mit kleiner Hexkarte, ohne Kampagne:
##   1  Nebel-Overlay: Beim Kartenstück-Wechsel bleibt das fertige Overlay sichtbar, bis das neue fertig ist.
##   2  Zoomgrenze: Herauszoomen endet an einer endlichen Grenze (Einsatz mit Nebel: CAMERA_MAX_SIZE).
##   (3  entfällt: gemeint waren Rahmen um UI-Karten, siehe UI-Baukasten.)
##   4  Minimap: Bild, eigene Leute, Ziele, Kameraausschnitt, Klick fährt die Kamera, gedrosseltes Zeichnen.
##   5  Zielfeld: sechs gekippte Feldecken statt flacher Marke.
##   6  Bildrate-Anzeige: Vorgabe aus, Einstellung und F3.
## Aufruf: godot --headless --path . -s res://scripts/tests/karten_ansicht_einsatz_verifier.gd
## Abschluss: === RESULTS: N passed, M failed ===

const VIEW_SCRIPT = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const SETTINGS = preload("res://scripts/ui/game_settings_contract.gd")
const MINIMAP = preload("res://scripts/ui/mission_minimap.gd")
const OVERLAY = preload("res://scripts/ui/performance_overlay.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")

var passed := 0
var failed := 0


class StubController extends Node:
	var _primary_view_bridge = MissionPrimaryViewBridge.new()
	var units: Array = []
	func _get_displayable_fireteam_ids() -> PackedStringArray:
		return PackedStringArray(["ft1"])
	func _get_fireteam_units(_id: String, _alive: bool = true) -> Array:
		return units


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)
	return ok


func _make_view(root_node: Node, side: int) -> Node:
	var view: Node = VIEW_SCRIPT.new()
	view.name = "Primary3DView"
	root_node.add_child(view)
	view.set_process(false)
	view.call("set_mission_atmosphere_enabled", true)
	var map = MAP_DATA.create_empty("karten_ansicht_%d" % side, Vector2i(side, side), Vector2.ZERO, 64.0, 32.0, 3, "hex_axial_v1")
	view.call("configure_from_map", map)
	return view


func _run() -> void:
	var holder := Node.new()
	holder.name = "Mission"
	root.add_child(holder)
	await process_frame
	var view := _make_view(holder, 28)
	await process_frame
	await process_frame
	await _case_fow(view)
	view.call("set_mission_zoom_limit", float(SETTINGS.DEFAULT_MISSION_ZOOM_LIMIT))
	_case_zoom(view)
	_case_zoom_setting(view)
	await _case_minimap(view, holder)
	_case_target_corners(view)
	await _case_overlay()
	holder.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)


func _drain_fow(view: Node, frames: int) -> void:
	for _i in range(frames):
		if not bool(view.call("get_fow_overlay_rebuild_snapshot").pending):
			return
		view.call("_process_pending_fow_overlay_full_rebuild")


## Seit Task NEBEL_DECAL_2026_12_06 zeichnet „bekanntes Gelände“ auf Hexkarten ein Decal (eigener Prüfer
## nebel_decal_verifier). Das Halten des alten Overlays gilt weiter für den MultiMesh-Weg, hier im Modus unexplored_blackout.
func _case_fow(view: Node) -> void:
	view.call("set_fog_of_war_state", {"mode": "unexplored_blackout", "team_id": "team_alpha", "visibility_revision": 1,
		"terrain_knowledge": {"visible_tile_ids": [], "explored_tile_ids": []}})
	_drain_fow(view, 200)
	var snap: Dictionary = view.call("get_fow_overlay_rebuild_snapshot")
	_check(snap.mode == "unexplored_blackout" and not snap.pending and snap.overlay_visible, "1: Nebel-Overlay (MultiMesh-Weg) fertig und sichtbar")
	var before := view.get("_fow_overlay_multimesh_instance") as Node
	# Wie _publish_regional_chunks beim Zoomen: Neuaufbau mit Weitergabe des fertigen Overlays.
	view.call("_rebuild_fog_of_war_visuals", true)
	snap = view.call("get_fow_overlay_rebuild_snapshot")
	var retained := view.get("_fow_overlay_retained_instance") as Node3D
	_check(snap.pending and not snap.overlay_visible, "1: neues Overlay baut stufenweise und ist noch verborgen")
	_check(retained != null and retained == before and retained.is_inside_tree() and retained.visible, "1: das bisherige Overlay bleibt während des Neuaufbaus sichtbar (keine Lücke)")
	_drain_fow(view, 200)
	snap = view.call("get_fow_overlay_rebuild_snapshot")
	_check(not snap.pending and snap.overlay_visible and not snap.retained and not is_instance_valid(before), "1: nach Abschluss ersetzt das neue Overlay das alte (altes freigegeben)")
	# Moduswechsel/Neuaufbau ohne Schalter: kein altes Overlay bleibt stehen.
	view.call("_rebuild_fog_of_war_visuals")
	_check(not bool(view.call("get_fow_overlay_rebuild_snapshot").retained), "1: Neuaufbau ohne Schalter (Modus, Team, Karte) verwirft das alte Overlay sofort")
	_drain_fow(view, 200)
	var source := FileAccess.get_file_as_string("res://scripts/terrain/terrain_map_3d_view.gd")
	var publish_at := source.find("func _publish_regional_chunks")
	var publish_body := source.substr(publish_at, source.find("\nfunc ", publish_at + 10) - publish_at)
	_check(publish_body.contains("_rebuild_fog_of_war_visuals(true)"), "1: Kartenstück-Wechsel (Zoom/Schwenk) nutzt den Weg mit sichtbarem altem Overlay")


func _case_zoom(view: Node) -> void:
	var limit := float(view.call("get_camera_zoom_limit"))
	_check(is_finite(limit) and limit <= float(VIEW_SCRIPT.CAMERA_MAX_SIZE) + 0.01, "2: Zoomgrenze im Einsatz endlich und höchstens %.0f (%.1f)" % [VIEW_SCRIPT.CAMERA_MAX_SIZE, limit])
	view.call("zoom_camera_by_factor_steps", -60.0)
	_check(is_equal_approx(float(view.call("get_camera_size")), limit), "2: 60 Rasten heraus enden genau an der Grenze")
	view.call("zoom_camera_by_factor_steps", 3.0)


func _case_zoom_setting(view: Node) -> void:
	_check(int(SETTINGS.get_default_settings().get(SETTINGS.KEY_MISSION_ZOOM_LIMIT, 0)) == 120, "2: Zoomgrenze-Einstellung hat den Standard 120")
	_check(int(SETTINGS.normalize_mission_zoom_limit(150)) == 160 and int(SETTINGS.normalize_mission_zoom_limit(10)) == 80 and int(SETTINGS.normalize_mission_zoom_limit(9999)) == 260, "2: Zoomgrenze rastet auf die nächste Stufe (80 bis 260)")
	_check(int(SETTINGS.normalize_mission_zoom_limit("weit")) == 120 and int(SETTINGS.normalize_mission_zoom_limit(NAN)) == 120, "2: kaputter Wert gibt den Standard 120")
	_check(int(SETTINGS.load_mission_zoom_limit(OS.get_user_data_dir().path_join("karten_ansicht_zoom.cfg.fehlt"))) == 120, "2: ohne Einstellungsdatei 120")
	var saved_path := OS.get_user_data_dir().path_join("karten_ansicht_zoom_verifier.cfg")
	SETTINGS.save_settings({SETTINGS.KEY_MISSION_ZOOM_LIMIT: 200}, saved_path)
	_check(int(SETTINGS.load_mission_zoom_limit(saved_path)) == 200, "2: Zoomgrenze wird in den Einstellungen gespeichert und gelesen")
	DirAccess.remove_absolute(saved_path)
	_check(SETTINGS.build_snapshot({}).get("gameplay", {}).has("mission_zoom_limit_choices"), "2: Einstellungs-Snapshot nennt die Stufen")
	var fit_limit := float(view.call("get_camera_zoom_limit"))
	view.call("zoom_camera_by_factor_steps", -60.0)
	view.call("set_mission_zoom_limit", 80.0)
	var low := float(view.call("get_camera_zoom_limit"))
	_check(low <= 80.01 and float(view.call("get_camera_size")) <= low + 0.01, "2: niedrigere Grenze greift sofort und zieht die Kamera heran (%.1f)" % float(view.call("get_camera_size")))
	view.call("set_mission_zoom_limit", 260.0)
	var high := float(view.call("get_camera_zoom_limit"))
	_check(high >= fit_limit - 0.01 and high <= 260.01, "2: höhere Grenze erlaubt weiter heraus, höchstens Kartengröße (%.1f)" % high)
	view.call("set_mission_zoom_limit", float(SETTINGS.DEFAULT_MISSION_ZOOM_LIMIT))
	_check(is_equal_approx(float(view.call("get_camera_zoom_limit")), fit_limit), "2: zurück auf 120 gibt die alte Grenze")
	view.call("zoom_camera_by_factor_steps", 3.0)


func _case_minimap(view: Node, holder: Node) -> void:
	var controller := StubController.new()
	holder.add_child(controller)
	var unit := Node2D.new()
	holder.add_child(unit)
	var map = view.get("_terrain_map_data")
	unit.global_position = Vector2(map.call("get_tile_at_grid", Vector2i(3, 4)).world_position)
	controller.units = [unit]
	var minimap: Control = MINIMAP.new()
	minimap.call("setup", controller)
	minimap.size = Vector2(300, 140)
	root.add_child(minimap)
	minimap.call("refresh")
	for _i in range(400):
		if bool(minimap.call("snapshot").image_ready):
			break
		minimap.call("_build_image_step")
	var snap: Dictionary = minimap.call("snapshot")
	_check(snap.image_ready and Vector2i(snap.image_size).x > 0, "4: Kartenbild stufenweise fertig (%s)" % str(snap.image_size))
	minimap.call("refresh")
	snap = minimap.call("snapshot")
	_check(int(snap.own) == 1, "4: eigene Leute als Punkte (%d)" % int(snap.own))
	_check(PackedVector2Array(snap.footprint).size() == 4, "4: Kameraausschnitt als Viereck")
	await process_frame
	var draws_before := int(minimap.call("snapshot").draw_count)
	minimap.call("refresh")
	minimap.call("refresh")
	await process_frame
	_check(int(minimap.call("snapshot").draw_count) == draws_before, "4: ohne Änderung kein Neuzeichnen")
	# Klick in die Mitte der Minimap fährt die Kamera zur Kartenmitte (Kartenebene).
	var map_rect: Rect2 = minimap.call("map_draw_rect")
	var target_local := map_rect.position + map_rect.size * Vector2(0.75, 0.5)
	var target_plane: Vector2 = minimap.call("local_to_plane", target_local)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = target_local
	minimap.call("_gui_input", click)
	var focus_plane: Vector2 = HEX.axial_to_plane(Vector2(view.get("_focus_grid_position")))
	_check(focus_plane.distance_to(target_plane) < 0.6 and int(minimap.call("snapshot").jump_count) == 1, "4: Klick fährt die Kamera zum Kartenpunkt (Abstand %.2f)" % focus_plane.distance_to(target_plane))
	var source := FileAccess.get_file_as_string("res://scripts/ui/mission_minimap.gd")
	_check(source.contains("REFRESH_SECONDS") and not source.contains("func _physics_process"), "4: Auffrischung gedrosselt (REFRESH_SECONDS)")
	minimap.queue_free()
	controller.queue_free()
	unit.queue_free()


func _case_target_corners(view: Node) -> void:
	var map = view.get("_terrain_map_data")
	var world := Vector2(map.call("get_tile_at_grid", Vector2i(10, 10)).world_position)
	var corners := PackedVector2Array(view.call("hex_cell_screen_corners", world))
	_check(corners.size() == 6, "5: Zielfeld hat sechs Ecken aus der Kamera")
	if corners.size() != 6:
		return
	var box := Rect2(corners[0], Vector2.ZERO)
	for point in corners:
		box = box.expand(point)
	var center: Vector2 = view.call("world_to_screen_position", world)
	var mean := Vector2.ZERO
	for point in corners:
		mean += point / 6.0
	_check(box.size.y < box.size.x * 0.95, "5: Zielfeld gekippt wie die Karte (Höhe %.1f < Breite %.1f)" % [box.size.y, box.size.x])
	_check(mean.distance_to(center) < 3.0, "5: Zielfeld liegt um die Feldmitte (%.1f px)" % mean.distance_to(center))
	var hud_source := FileAccess.get_file_as_string("res://scripts/ui/mission_shell_hud.gd")
	_check(hud_source.contains("hex_cell_screen_corners") and hud_source.contains("_target_corners.size() == 6"), "5: Einsatz-HUD zeichnet die gekippten Ecken")


func _case_overlay() -> void:
	_check(SETTINGS.get_default_settings().get(SETTINGS.KEY_SHOW_PERFORMANCE_OVERLAY, true) == false, "6: Bildrate-Anzeige ist standardmäßig aus")
	var normalized: Dictionary = SETTINGS.normalize_settings({SETTINGS.KEY_SHOW_PERFORMANCE_OVERLAY: true})
	_check(bool(normalized[SETTINGS.KEY_SHOW_PERFORMANCE_OVERLAY]), "6: Einstellung lässt sich einschalten")
	var temp_path := OS.get_user_data_dir().path_join("karten_ansicht_verifier_settings.cfg")
	_check(not bool(SETTINGS.load_show_performance_overlay(temp_path + ".fehlt")), "6: ohne Einstellungsdatei aus")
	var overlay: Control = OVERLAY.new()
	root.add_child(overlay)
	var text := String(overlay.call("refresh_text"))
	_check(text.contains("FPS") and text.contains("Zeichenaufrufe") and text.contains("Knoten"), "6: Anzeige zeigt Bildrate und Spieldaten")
	overlay.queue_free()
	var menu = load("res://scripts/ui/global_escape_menu.gd").new()
	menu.set("_settings_config_path", temp_path + ".fehlt")
	root.add_child(menu)
	await process_frame
	_check(not bool(menu.call("is_performance_overlay_visible")), "6: im Spielmenü-Autoload standardmäßig verborgen")
	_check(InputMap.has_action("toggle_performance_overlay"), "6: F3 ist als Aktion toggle_performance_overlay eingetragen (Tastentabelle)")
	var f3 := InputEventKey.new()
	f3.keycode = KEY_F3
	f3.physical_keycode = KEY_F3
	f3.pressed = true
	menu.call("_input", f3)
	_check(bool(menu.call("is_performance_overlay_visible")), "6: F3 blendet die Anzeige ein")
	menu.call("_input", f3)
	_check(not bool(menu.call("is_performance_overlay_visible")), "6: zweites F3 blendet sie aus")
	var views := root.get_tree().get_nodes_in_group("terrain_map_3d_views")
	menu.call("_apply_runtime_settings", {SETTINGS.KEY_MISSION_ZOOM_LIMIT: 80})
	var applied_ok := not views.is_empty()
	for v: Node in views:
		applied_ok = applied_ok and is_equal_approx(float(v.call("get_mission_zoom_limit_setting")), 80.0)
	_check(applied_ok, "2: Anwenden im Spielmenü setzt die Zoomgrenze der laufenden Karte ohne Neustart")
	menu.call("_apply_runtime_settings", {})
	menu.queue_free()
	await process_frame
