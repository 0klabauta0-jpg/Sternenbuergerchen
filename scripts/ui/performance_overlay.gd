extends PanelContainer
## Kartenansicht im Einsatz (06.12.2026, Punkt 6): abschaltbare Anzeige von Bildrate und ein paar Spieldaten.
## Vorgabe aus (Einstellung „Bildrate und Spieldaten zeigen“, Taste F3 schaltet für die Sitzung um).
## Nur Anzeige: liest Engine-/Performance-Zähler und, falls vorhanden, Kameragröße der offenen Kartenansicht.
## Aktualisiert gedrosselt (UPDATE_SECONDS), baut nichts je Frame neu auf.

const UPDATE_SECONDS: float = 0.5

var _label: Label = null
var _left: float = 0.0
var _text: String = ""


func _ready() -> void:
	name = "PerformanceOverlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.06, 0.08, 0.78)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	add_theme_stylebox_override("panel", style)
	_label = Label.new()
	_label.name = "PerformanceText"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.86, 0.93, 0.9))
	add_child(_label)
	# Oben links neben der Seitenleiste, unter der Kopfzeile des Einsatz-HUD.
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(56.0, 40.0)
	set_process(visible)
	visibility_changed.connect(func() -> void:
		set_process(visible)
		if visible:
			_left = 0.0)


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = UPDATE_SECONDS
	refresh_text()


## Liest die Zähler und setzt den Text nur bei Änderung. Für Prüfer öffentlich.
func refresh_text() -> String:
	var fps: float = Engine.get_frames_per_second()
	var frame_ms: float = 1000.0 / maxf(fps, 0.001) if fps > 0.0 else 0.0
	var process_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var physics_ms: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var memory_mb: float = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var video_mb: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var lines: PackedStringArray = []
	lines.append("%d FPS · %.1f ms" % [roundi(fps), frame_ms])
	lines.append("Skript %.1f ms · Physik %.1f ms" % [process_ms, physics_ms])
	lines.append("Zeichenaufrufe %d · Dreiecke %s" % [draw_calls, _compact(primitives)])
	lines.append("Knoten %d · Speicher %d MB · Grafik %d MB" % [nodes, roundi(memory_mb), roundi(video_mb)])
	var zoom_line := _map_view_line()
	if not zoom_line.is_empty():
		lines.append(zoom_line)
	var text := "\n".join(lines)
	if text != _text:
		_text = text
		_label.text = text
	return text


func _map_view_line() -> String:
	var tree := get_tree()
	if tree == null:
		return ""
	# Kein Baumscan: die Kartenansichten stehen in ihrer Gruppe (wenige Knoten).
	for view in tree.get_nodes_in_group("terrain_map_3d_views"):
		if view is CanvasItem and (view as CanvasItem).is_visible_in_tree() and view.has_method("get_camera_size"):
			var size: float = float(view.call("get_camera_size"))
			var limit: float = float(view.call("get_camera_zoom_limit")) if view.has_method("get_camera_zoom_limit") else 0.0
			return "Zoom %.0f / %.0f" % [size, limit]
	return ""


static func _compact(value: int) -> String:
	if value >= 1000000:
		return "%.1f Mio." % (float(value) / 1000000.0)
	if value >= 1000:
		return "%.0f Tsd." % (float(value) / 1000.0)
	return str(value)
