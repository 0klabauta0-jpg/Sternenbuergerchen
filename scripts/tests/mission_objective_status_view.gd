extends Node

const LABEL_NAME: String = "ObjectiveStatusLabel"
const TERRAIN_VIEW_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const LABEL_OFFSET: Vector2 = Vector2(-44.0, -54.0)

@export var simulation_root_path: NodePath
@export var objective_marker_path: NodePath
@export var preview_mode: bool = false

var _status_label: Label = null
var _overlay_visible: bool = true


func _ready() -> void:
	if preview_mode:
		_remove_label()
		return
	_ensure_label()
	_apply_overlay_visibility()
	_refresh()


func _process(_delta: float) -> void:
	if preview_mode or not _overlay_visible:
		return
	_refresh()


func set_preview_mode(is_preview: bool) -> void:
	preview_mode = is_preview
	if preview_mode:
		_remove_label()
		return
	if is_inside_tree():
		_ensure_label()
		_apply_overlay_visibility()
		_refresh()


func set_overlay_visible(is_visible: bool) -> void:
	_overlay_visible = is_visible
	_apply_overlay_visibility()


func _refresh() -> void:
	if _status_label == null:
		return

	var objective_marker := get_node_or_null(objective_marker_path) as Node2D
	if objective_marker != null:
		_status_label.global_position = objective_marker.global_position + LABEL_OFFSET

	var objective_status = _get_objective_status()
	if objective_status == null:
		_status_label.text = "Ziel unbekannt"
		_status_label.modulate = Color(0.9, 0.9, 0.9, 1.0)
		return

	var owner_id: String = String(objective_status.owning_team_id)
	var owner_text: String = TERRAIN_VIEW_SCRIPT.team_display_name(owner_id)

	var countdown_snapshot: Dictionary = _get_countdown_snapshot(objective_status)
	var progress_percent: int = int(round(clampf(float(objective_status.capture_progress), 0.0, 1.0) * 100.0))
	# Playtest 06.12.2026: Spielertext statt "OBJ / CAP / CONTESTED / TIME".
	var capture_text: String = "Einnahme %d %%" % progress_percent
	if bool(objective_status.call("is_contested")):
		capture_text = "%s · umkämpft" % capture_text
	elif not String(objective_status.capturing_team_id).is_empty() and owner_id != String(objective_status.capturing_team_id):
		capture_text = "%s · geht an %s" % [capture_text, TERRAIN_VIEW_SCRIPT.team_display_name(String(objective_status.capturing_team_id))]

	var header_text: String = "Ziel: %s" % owner_text
	if not countdown_snapshot.is_empty():
		header_text = "%s | %s" % [header_text, _format_countdown_text(countdown_snapshot)]
	_status_label.text = "%s\n%s" % [header_text, capture_text]
	_status_label.modulate = _build_status_color(objective_status, countdown_snapshot)


func get_objective_status_view_snapshot() -> Dictionary:
	var label := get_node_or_null(LABEL_NAME) as Label
	var objective_status = _get_objective_status()
	var countdown_snapshot: Dictionary = _get_countdown_snapshot(objective_status)
	return {
		"visible": label != null and label.visible,
		"text": label.text if label != null else "",
		"line_count": label.text.split("\n").size() if label != null else 0,
		"countdown_visible": not countdown_snapshot.is_empty(),
		"countdown": countdown_snapshot,
		"urgency": String(countdown_snapshot.get("urgency", "")),
		"fixed_layout": true,
		"label_font_size": int(label.get_theme_font_size("font_size")) if label != null else 0,
	}


func _ensure_label() -> void:
	_status_label = get_node_or_null(LABEL_NAME) as Label
	if _status_label == null:
		_status_label = Label.new()
		_status_label.name = LABEL_NAME
		_status_label.top_level = true
		_status_label.add_theme_font_size_override("font_size", 11)
		_status_label.add_theme_constant_override("outline_size", 2)
		_status_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		add_child(_status_label)


func _apply_overlay_visibility() -> void:
	if _status_label == null:
		return
	_status_label.visible = _overlay_visible and not preview_mode


func _remove_label() -> void:
	if _status_label != null:
		_status_label.queue_free()
		_status_label = null


func _get_objective_status():
	var simulation_root = get_node_or_null(simulation_root_path)
	if simulation_root == null or not simulation_root.has_method("get_objective_status"):
		return null

	return simulation_root.call("get_objective_status")


func _get_countdown_snapshot(objective_status) -> Dictionary:
	if objective_status == null or not objective_status.has_method("get_countdown_snapshot"):
		return {}
	return Dictionary(objective_status.call("get_countdown_snapshot")).duplicate(true)


func _format_countdown_text(countdown_snapshot: Dictionary) -> String:
	var seconds: int = maxi(int(ceil(float(countdown_snapshot.get("countdown_seconds", 0.0)))), 0)
	var minutes: int = int(seconds / 60)
	var remainder: int = seconds % 60
	var label: String = String(countdown_snapshot.get("timer_label", "")).strip_edges()
	if label.is_empty() or label.to_upper() == "TIME":
		label = "Zeit" # Kennung "TIME" aus der Laufzeit nur fuer die Anzeige eindeutschen
	return "%s %02d:%02d" % [label, minutes, remainder]


func _build_status_color(objective_status, countdown_snapshot: Dictionary = {}) -> Color:
	if not countdown_snapshot.is_empty():
		match String(countdown_snapshot.get("urgency", "")).strip_edges().to_lower():
			"expired", "critical":
				return Color(1.0, 0.45, 0.38, 1.0)
			"warning":
				return Color(1.0, 0.82, 0.38, 1.0)
			_:
				return Color(0.68, 1.0, 0.72, 1.0)
	if bool(objective_status.call("is_contested")):
		return Color(1.0, 0.78, 0.35, 1.0)

	match String(objective_status.owning_team_id):
		"team_alpha":
			return Color(0.55, 0.82, 1.0, 1.0)
		"team_bravo":
			return Color(1.0, 0.6, 0.6, 1.0)
		_:
			return Color(0.92, 0.92, 0.92, 1.0)
