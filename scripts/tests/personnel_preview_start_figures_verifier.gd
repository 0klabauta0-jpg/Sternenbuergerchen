extends SceneTree
## Figurenvorschau in "Leute und Material" (Playtest 06.12.2026: Ersatzkapsel mit pinkem Block statt Figur).
## Echte Heimatbasis einer neuen Kampagne: fuer jede Startfigur (mindestens Anja Voss und Tomas Ibarra) muss die
## Vorschau ein echtes Tripo-Modell laden, keine Fehlermarke, keinen pinken Block und keine Lesbarkeits-Kapsel zeigen.
## Zusaetzlich: faellt das Modell doch einmal aus, zeigt die Vorschau keinen pinken Block.
## Start: godot_console.exe --headless --path . -s scripts/tests/personnel_preview_start_figures_verifier.gd

const MODELS := preload("res://scripts/terrain/personnel_model_catalog.gd")
const PREVIEW := preload("res://scripts/ui/components/personnel_body_preview.gd")
const REQUIRED_NAMES := ["Anja Voss", "Tomas Ibarra"]

var passed := 0
var failed := 0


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


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	# Sicherung: ein Skriptfehler unterwegs darf den Lauf nicht offen haengen lassen.
	create_timer(180.0).timeout.connect(func() -> void:
		print("FAIL: Zeitlimit 180 s erreicht")
		quit(2))
	root.size = Vector2i(1920, 1080)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _settle(30)
	var screen: Control = flow.get_node("HomebaseScreen")
	var presenter: Control = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(6)
	presenter.call("set_nav_collapsed", false)
	((presenter.get("_shell_rail") as Control).call("entry_button", "personnel") as Button).pressed.emit()
	await _settle(12)
	var profiles: Dictionary = screen.get("_profiles_by_id")
	var seen_names: Array = []
	for unit_id: String in profiles.keys():
		screen.call("request_operation", "focus_unit", {"unit_id": unit_id})
		await _settle(8)
		var panel: Control = presenter.get("_inventory_panel")
		var preview: Control = panel.get("_body_preview") if panel != null else null
		var model: Node3D = preview.get("_model") if preview != null else null
		var view: Dictionary = screen.call("get_personnel_inventory_view", unit_id, screen.call("get_operations_snapshot"))
		var actor: Node = view.get("actor")
		var unit: Dictionary = view.get("unit", {})
		var display := String(unit.get("name", unit.get("display_name", unit_id)))
		var detail := "%s (%s) team=%s armor=%s family=%s pink=%s capsule=%s marker=%s" % [display, unit_id,
			str(actor.get("team_id")) if actor != null else "-",
			str(actor.call("get_armor_id")) if actor != null and actor.has_method("get_armor_id") else "-",
			str(model.get_meta("unit_model_family", "")) if model != null else "-",
			str(_has_named(model, "MissingAsset_")), str(_has_named(model, "UnitBodyReadabilityCore")), str(_has_named(model, "ModelErrorMarker"))]
		print("FIGUR ", detail)
		seen_names.append(display)
		if _check(is_instance_valid(model), display + ": Vorschau hat ein Modell"):
			_check(model.get_meta("unit_model_family", "") == MODELS.FAMILY, display + ": echtes Tripo-Figurenmodell")
			_check(not bool(preview.get_meta("preview_fallback", true)), display + ": Vorschau meldet keinen Rueckfall")
			_check(not _has_named(model, "MissingAsset_") and not _has_named(model, "UnitBodyReadabilityCore") and not _has_named(model, "ModelErrorMarker"), display + ": keine Ersatzpille, kein pinker Block, keine Fehlermarke")
	for name: String in REQUIRED_NAMES:
		_check(seen_names.has(name), "Startfigur %s wurde geprueft" % name)
	_check_fallback_not_pink()
	flow.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)


## Haertung: der Kartenproxy ohne Modell (wie im Playtest: pinker Block + Kapsel) wird in der Vorschau beruhigt.
func _check_fallback_not_pink() -> void:
	var view: Node = preload("res://scripts/terrain/terrain_map_3d_view.gd").new()
	var proxy := Node3D.new()
	view.call("_add_runtime_missing_asset_marker", proxy, Vector3(0, 0.42, 0), "MissingAsset_unit_model_probe")
	var capsule := MeshInstance3D.new()
	capsule.name = "UnitBodyReadabilityCore"
	capsule.mesh = CapsuleMesh.new()
	proxy.add_child(capsule)
	view.free()
	_check(_pink_meshes(proxy) > 0, "Gegenprobe: der Kartenproxy ohne Modell traegt einen pinken Block")
	var preview := PREVIEW.new()
	root.add_child(preview)
	preview.call("_harden_fallback", proxy)
	_check(_pink_meshes(proxy) == 0, "Rueckfall ohne Modell zeigt kein pinkes Material")
	_check(not _has_named(proxy, "UnitBodyReadabilityCore") and not _has_named(proxy, "MissingAsset_"), "Rueckfall ohne Modell: Kartenzeichen entfernt")
	_check(_has_named(proxy, "PreviewFallbackSilhouette") and bool(preview.get_meta("preview_fallback", false)), "Rueckfall ohne Modell: ruhige Silhouette und Meta preview_fallback")
	proxy.free()
	preview.free()


func _pink_meshes(node: Node) -> int:
	var count := 0
	for mesh: Node in node.find_children("*", "MeshInstance3D", true, false):
		var material := (mesh as MeshInstance3D).material_override as BaseMaterial3D
		if material != null and material.albedo_color.r > 0.8 and material.albedo_color.b > 0.5 and material.albedo_color.g < 0.4:
			count += 1
	return count


func _has_named(node: Node, prefix: String) -> bool:
	if node == null:
		return false
	if String(node.name).begins_with(prefix):
		return true
	for child in node.get_children():
		if _has_named(child, prefix):
			return true
	return false
