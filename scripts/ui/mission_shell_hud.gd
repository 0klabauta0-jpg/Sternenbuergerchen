class_name MissionShellHud
extends Control
## Rahmen und Lagebild des Einsatzes (Pakete O5d und O10, 30.11.2026). Reine Anzeige: liest den vorhandenen Zustand des
## Einsatz-Controllers und schickt nur die Befehle, die es schon gibt (Navigationsknöpfe). Kein eigener Spielzustand.
##   O5d  Kopfzeile (UiShellHeader, Ort und Einsatzzeit) und Leiste (UiShellRail: Heimatbasis, FOB, Einsatz) wie in der Basis.
##        Die alten Knöpfe der TopNavPanel bleiben als Knoten bestehen (Prüfer, Abläufe) und sind nur unsichtbar.
##   O10  Zustand je Person auf den Bildern der Truppkarten (UiUnitVitals), Zielmarke und Weglinie des gewählten Trupps,
##        Pfeile am Bildrand für eigene Trupps und das Ziel außerhalb der Sicht, Meldungen in drei Stufen.
## Liegt als Kind der Ebene TacticalUI; die Fläche selbst fängt keine Maus ab (MOUSE_FILTER_IGNORE). Nur die Leiste, die Kopfzeile
## und der Schließen-Knopf einer Gefahr-Meldung nehmen Klicks an ihrer eigenen Fläche.

const LAYOUT: GDScript = preload("res://scripts/meta/drop_light_layout_contract.gd")
const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")
const ICONS: GDScript = preload("res://scripts/ui/shell/ui_shell_icons.gd")
const HEADER_SCRIPT: GDScript = preload("res://scripts/ui/shell/ui_shell_header.gd")
const RAIL_SCRIPT: GDScript = preload("res://scripts/ui/shell/ui_shell_rail.gd")
const VITALS_SCRIPT: GDScript = preload("res://scripts/ui/components/ui_unit_vitals.gd")
const BLEEDOUT: GDScript = preload("res://scripts/combat/bleedout_stages.gd")

const NODE_NAME: String = "MissionShellHud"
const NAV_ROW: String = "../TopNavPanel/NavMargin/NavRow/"
const MINI_CARDS: String = "../FireteamMiniPanel/MiniMargin/MiniVBox/MiniCardsScroll/MiniCardsVBox"
const TEAM_PANEL: String = "../BottomDock/BottomMargin/BottomRow/FireteamPanel"
const TEAM_PORTRAITS: String = TEAM_PANEL + "/A5TeamPortraits"
const REFRESH_SECONDS: float = 0.1
## Meldungen: Info kurz, Wichtig länger, Gefahr bleibt bis bestätigt (Knopf) oder abgeklungen (höchstens so lange).
const TOAST_INFO_SECONDS: float = 3.0
const TOAST_IMPORTANT_SECONDS: float = 6.0
const TOAST_DANGER_SECONDS: float = 30.0
const TOAST_MAX: int = 3
const ARROW_SIZE: float = 18.0
const ARROW_INSET: float = 28.0
const TIER_INFO: String = "info"
const TIER_IMPORTANT: String = "wichtig"
const TIER_DANGER: String = "gefahr"

var _controller: Node = null
var _header: Control = null
var _rail: Control = null
var _toasts: VBoxContainer = null
var _drawing: Control = null
var _edges: Control = null
var _refresh_left: float = 0.0
var _inset: Vector2i = Vector2i(-1, -1)
var _seen_events: Dictionary = {}
var _events_primed: bool = false
var _toast_until: Dictionary = {}
var _path_points: PackedVector2Array = PackedVector2Array()
var _target_point: Vector2 = Vector2.INF
var _arrows: Array = []
var _map_rect: Rect2 = Rect2()
var _nav_signature: String = ""


## Legt den Rahmen einmal an (oder gibt den vorhandenen zurück). layer = TacticalUI, controller = TacticalController.
static func ensure(controller: Node, layer: CanvasLayer) -> Control:
	if controller == null or layer == null:
		return null
	var existing := layer.get_node_or_null(NODE_NAME) as Control
	if existing != null:
		return existing
	var hud: Control = load("res://scripts/ui/mission_shell_hud.gd").new()
	hud.set("_controller", controller)
	layer.add_child(hud)
	return hud


func _init() -> void:
	name = NODE_NAME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_meta("ui_sets_gameplay_truth", false)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Lagebild (Weglinie, Zielmarke, Randpfeile) liegt unter allen Karten und Bändern der Ebene.
	_drawing = Control.new()
	_drawing.name = "Lagebild"
	_drawing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drawing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drawing.z_index = -1
	_drawing.draw.connect(_draw_situation)
	add_child(_drawing)
	_edges = Control.new()
	_edges.name = "Randpfeile"
	_edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edges.z_index = 8
	_edges.draw.connect(_draw_edge_arrows)
	add_child(_edges)
	_header = HEADER_SCRIPT.new()
	_header.name = "EinsatzKopfzeile"
	_header.z_index = 6
	add_child(_header)
	var help: Button = _header.call("help_button")
	if help != null:
		help.visible = false
	var time_chip: Control = _header.call("time_chip")
	if time_chip != null:
		time_chip.visible = false
	var credits_chip: Control = _header.call("credits_chip")
	if credits_chip != null:
		credits_chip.visible = false
	_rail = RAIL_SCRIPT.new()
	_rail.name = "EinsatzLeiste"
	_rail.z_index = 6
	add_child(_rail)
	_rail.call("add_entry", "base", ICONS.get_icon("base"), "Heimatbasis")
	_rail.call("add_entry", "fob", ICONS.get_icon("build"), "FOB")
	_rail.call("add_entry", "mission", ICONS.get_icon("mission"), "Einsatz", "", "", true)
	_rail.call("set_active", "mission")
	_rail.connect("entry_pressed", _on_rail_entry)
	_rail.connect("collapsed_changed", _on_rail_collapsed)
	_toasts = VBoxContainer.new()
	_toasts.name = "Meldungen"
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.add_theme_constant_override("separation", UiTokens.SPACE_8)
	_toasts.z_index = 7
	add_child(_toasts)
	get_viewport().size_changed.connect(_apply_geometry)
	_apply_geometry()
	_refresh()


func _exit_tree() -> void:
	# Der Einzug gilt nur, solange dieser Einsatz-Rahmen lebt (Prüfer bauen mehrere Einsätze nacheinander).
	DropLightLayoutContract.mission_shell_inset = Vector2i.ZERO


func _process(delta: float) -> void:
	_refresh_left -= delta
	if _refresh_left > 0.0:
		return
	_refresh_left = REFRESH_SECONDS
	_refresh()


# ------------------------------------------------------------------ Rahmen (O5d)

func header() -> Control:
	return _header


func rail() -> Control:
	return _rail


func toasts() -> VBoxContainer:
	return _toasts


## Einzug für Karten links und oben: Leistenbreite und Kopfzeilenhöhe.
func shell_inset() -> Vector2i:
	var width: int = int(_rail.call("current_width")) if _rail != null else 0
	return Vector2i(width, int(HEADER_SCRIPT.HEIGHT))


func map_rect() -> Rect2:
	return _map_rect


func _apply_geometry() -> void:
	if not is_inside_tree() or _header == null:
		return
	var viewport_size := Vector2i(get_viewport().get_visible_rect().size)
	var inset := shell_inset()
	var changed := inset != _inset
	_inset = inset
	DropLightLayoutContract.mission_shell_inset = inset
	var layout: Dictionary = LAYOUT.get_mission_hud_layout(viewport_size)
	var band: Rect2i = layout.bottom_dock
	_header.position = Vector2.ZERO
	_header.size = Vector2(viewport_size.x, inset.y)
	_rail.position = Vector2(0, inset.y)
	_rail.size = Vector2(inset.x, maxi(0, band.position.y - inset.y))
	# Meldungen stehen über dem Protokoll (rechte Spalte, unter der Schiffskarte) und stapeln sich von unten nach oben;
	# Runde 1 lagen sie unter dem Einsatzziel und wurden dort von Marker-Hinweisen der Karte verdeckt.
	var log_rect: Rect2i = layout.event_log
	var ship_rect: Rect2i = layout.mission_control
	var top_y: float = float(ship_rect.end.y + UiTokens.SPACE_24)
	_toasts.alignment = BoxContainer.ALIGNMENT_END
	_toasts.position = Vector2(log_rect.position.x, top_y)
	_toasts.size = Vector2(log_rect.size.x, maxf(0.0, float(log_rect.position.y - UiTokens.SPACE_8) - top_y))
	_map_rect = Rect2(Vector2(inset.x, inset.y), Vector2(viewport_size.x - inset.x, band.position.y - inset.y))
	if changed and _controller != null and is_instance_valid(_controller):
		# Karten links und oben folgen der Leistenbreite: der Controller legt die festen Fenster neu an.
		_controller.remove_meta("native_a5_window_viewport")
		if _controller.has_method("_enforce_drop_light_fixed_hud_layout"):
			_controller.call_deferred("_enforce_drop_light_fixed_hud_layout")


func _on_rail_collapsed(_collapsed: bool) -> void:
	_apply_geometry()


func _on_rail_entry(id: String) -> void:
	var button := _nav_button(id)
	if button != null and not button.disabled:
		button.pressed.emit()


func _nav_button(id: String) -> Button:
	var name_by_id := {"base": "HomebaseNavButton", "fob": "FOBNavButton", "mission": "MissionNavButton"}
	if not name_by_id.has(id):
		return null
	return get_node_or_null(NAV_ROW + String(name_by_id[id])) as Button


func _refresh_shell() -> void:
	var nav := get_node_or_null("../TopNavPanel") as Control
	if nav != null and nav.visible:
		nav.visible = false
		nav.set_meta("mission_shell_replaced", true)
	var fob := _nav_button("fob")
	var fob_wanted: bool = fob != null and fob.visible
	var fob_row: Control = (_rail.call("entry_button", "fob") as Control)
	if fob_row != null and fob_row.get_parent() is Control:
		(fob_row.get_parent() as Control).visible = fob_wanted
	var heading := get_node_or_null("../MissionIdentityPanel/A5MissionHeading") as Label
	var place: String = heading.text.strip_edges().capitalize() if heading != null else ""
	var timer := get_node_or_null(NAV_ROW + "MissionTimerLabel") as Label
	var time_text: String = timer.text.strip_edges() if timer != null else ""
	var signature := "%s|%s" % [place, time_text]
	if signature == _nav_signature:
		return
	_nav_signature = signature
	var parts := PackedStringArray(["Einsatz"])
	if not place.is_empty():
		parts.append(place)
	_header.call("set_location_path", parts)
	_header.call("set_saved_time", ("Einsatzzeit " + time_text) if not time_text.is_empty() else "")


## Karte des gewählten Trupps: amberfarbene Eckwinkel nur, solange ein Trupp gewählt ist (ohne Auswahl keine Auswahlmarke).
func _refresh_team_corners() -> void:
	var team := get_node_or_null(TEAM_PANEL) as Control
	if team == null:
		return
	var selected: String = String(_controller.call("_get_selected_fireteam_id")) if _controller.has_method("_get_selected_fireteam_id") else ""
	var corners := team.get_node_or_null("SelectionCorners")
	if not selected.strip_edges().is_empty() and corners == null:
		UiSelectionCorners.new().configure(10, 2, 3).attach(team)
	elif selected.strip_edges().is_empty() and corners != null:
		team.remove_child(corners)
		corners.queue_free()


# ------------------------------------------------------------------ Lagebild (O10)

func _refresh() -> void:
	if _controller == null or not is_instance_valid(_controller) or _header == null:
		return
	var wanted_visible: bool = bool(_controller.get("_tactical_ui_visible")) if "_tactical_ui_visible" in _controller else true
	if visible != wanted_visible:
		visible = wanted_visible
	if not wanted_visible:
		return
	if shell_inset() != _inset:
		_apply_geometry()
	_refresh_shell()
	_refresh_team_corners()
	_refresh_vitals()
	_refresh_situation()
	_refresh_toasts()


func _refresh_vitals() -> void:
	var portraits: Array = []
	var host := get_node_or_null(MINI_CARDS)
	if host != null:
		for card in host.get_children():
			var strip := (card as Node).get_node_or_null("Margin/VBox/FireteamMemberPortraitStrip")
			if strip != null:
				portraits.append_array(strip.get_children())
	var team_row := get_node_or_null(TEAM_PORTRAITS)
	if team_row != null:
		portraits.append_array(team_row.get_children())
	if portraits.is_empty():
		return
	var units := _units_by_id()
	var driver = _controller.call("_get_combat_loop_driver") if _controller.has_method("_get_combat_loop_driver") else null
	for portrait_variant in portraits:
		var portrait := portrait_variant as Control
		if portrait == null or not portrait.is_visible_in_tree():
			continue
		var unit_id: String = String(portrait.get_meta("mission_member_unit_id", portrait.get_meta("funk_band_unit_id", "")))
		var vitals := portrait.get_node_or_null(VITALS_SCRIPT.NODE_NAME) as Control
		if vitals == null:
			vitals = VITALS_SCRIPT.new()
			portrait.add_child(vitals)
		var state := unit_vitals(unit_id, units.get(unit_id, null), driver)
		vitals.call("set_state", float(state.health), int(state.magazines), bool(state.loaded), bool(state.down), float(state.bleed), PackedFloat32Array(state.marks))
		vitals.set_meta("o10_unit_id", unit_id)


## Zustand einer Person zum Zeichnen (nur gelesen): Gesundheit der Einheit, Munitionsstand des Treibers, Liegezeit des Treibers
## gegen die Stufen der Verblutungsregel (data/combat/bleedout_stages.json).
static func unit_vitals(unit_id: String, unit, driver) -> Dictionary:
	var result := {"health": -1.0, "magazines": -1, "loaded": true, "down": false, "bleed": -1.0, "marks": PackedFloat32Array()}
	if unit == null or not is_instance_valid(unit):
		return result
	if unit.has_method("get_health") and unit.has_method("get_max_health_points"):
		var top: int = int(unit.call("get_max_health_points"))
		if top > 0:
			result.health = clampf(float(unit.call("get_health")) / float(top), 0.0, 1.0)
	var vital_state: String = String(unit.call("get_vital_state")) if unit.has_method("get_vital_state") else "fit"
	result.down = vital_state == "down"
	if driver != null and driver.has_method("get_unit_ammo_status"):
		var ammo: Dictionary = Dictionary(driver.call("get_unit_ammo_status", unit_id))
		if String(ammo.get("state", "none")) != "none" and int(ammo.get("reserve", -1)) >= 0:
			result.magazines = 1 + int(ammo.get("reserve", 0))
			result.loaded = int(ammo.get("rounds", 0)) > 0
	if result.down and driver != null and driver.has_method("get_unit_down_seconds"):
		var lying: float = float(driver.call("get_unit_down_seconds", unit_id))
		var stages: Array = BLEEDOUT.call("stages")
		if lying >= 0.0 and not stages.is_empty():
			var last: float = float(Dictionary(stages[stages.size() - 1]).get("at_seconds", BLEEDOUT.FALLBACK_AT_SECONDS))
			if last > 0.0:
				result.bleed = clampf(1.0 - lying / last, 0.0, 1.0)
				var marks := PackedFloat32Array()
				for stage in stages:
					marks.append(float(Dictionary(stage).get("at_seconds", last)) / last)
				result.marks = marks
	return result


func _units_by_id() -> Dictionary:
	var result: Dictionary = {}
	if not _controller.has_method("_get_displayable_fireteam_ids"):
		return result
	for fireteam_id in PackedStringArray(_controller.call("_get_displayable_fireteam_ids")):
		for unit in Array(_controller.call("_get_fireteam_units", String(fireteam_id), true)):
			if unit != null and is_instance_valid(unit) and unit.has_method("get_unit_id"):
				result[String(unit.call("get_unit_id"))] = unit
	return result


func _to_screen(world_position: Vector2) -> Vector2:
	var bridge = _controller.get("_primary_view_bridge")
	if bridge == null:
		return Vector2.INF
	return Vector2(bridge.call("world_to_screen_position", _controller.get_parent(), _controller.get_viewport(), world_position))


func _refresh_situation() -> void:
	var path := PackedVector2Array()
	var target := Vector2.INF
	var arrows: Array = []
	var selected: String = String(_controller.call("_get_selected_fireteam_id")) if _controller.has_method("_get_selected_fireteam_id") else ""
	selected = selected.strip_edges().to_lower()
	var visualizer := _controller.get_node_or_null("../FireteamOrderVisualizer")
	if not selected.is_empty() and visualizer != null and visualizer.has_method("get_visible_waypoints"):
		var points: Array = []
		for waypoint in Array(visualizer.call("get_visible_waypoints")):
			var entry := Dictionary(waypoint)
			if String(entry.get("fireteam_id", "")).to_lower() == selected:
				points.append(entry)
		points.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("phase", 0)) * 1000 + int(a.get("index", 0)) < int(b.get("phase", 0)) * 1000 + int(b.get("index", 0)))
		if not points.is_empty():
			var anchor = _controller.call("_get_selection_anchor_for_fireteam", selected) if _controller.has_method("_get_selection_anchor_for_fireteam") else null
			if anchor is Node2D and is_instance_valid(anchor):
				path.append(_to_screen((anchor as Node2D).global_position))
			for entry in points:
				path.append(_to_screen(Vector2(entry.get("raw_position", entry.get("position", Vector2.ZERO)))))
			target = path[path.size() - 1]
	if _controller.has_method("_get_displayable_fireteam_ids"):
		for fireteam_id in PackedStringArray(_controller.call("_get_displayable_fireteam_ids")):
			var anchor = _controller.call("_get_selection_anchor_for_fireteam", String(fireteam_id)) if _controller.has_method("_get_selection_anchor_for_fireteam") else null
			if anchor is Node2D and is_instance_valid(anchor):
				var point := _to_screen((anchor as Node2D).global_position)
				if point.is_finite() and not _map_rect.grow(-ARROW_INSET).has_point(point):
					arrows.append({"point": point, "color": UiTokens.TEAL, "kind": "fireteam", "id": String(fireteam_id)})
	if target.is_finite() and not _map_rect.grow(-ARROW_INSET).has_point(target):
		arrows.append({"point": target, "color": UiTokens.AMBER, "kind": "target", "id": selected})
	if path != _path_points or target != _target_point or str(arrows) != str(_arrows):
		_path_points = path
		_target_point = target
		_arrows = arrows
		_drawing.queue_redraw()
		_edges.queue_redraw()


## Für Prüfer: aktuelle Weglinie (Bildschirmpunkte), Zielmarke und Randpfeile.
func situation_snapshot() -> Dictionary:
	return {"path": _path_points, "target": _target_point, "arrows": _arrows.duplicate(true), "map_rect": _map_rect, "read_only": true}


func _draw_situation() -> void:
	if _path_points.size() >= 2:
		for index in range(1, _path_points.size()):
			var from := _path_points[index - 1]
			var to := _path_points[index]
			if from.is_finite() and to.is_finite():
				# Dunkler Saum unter der Linie, damit sie auf hellem Boden und am Schiff lesbar bleibt.
				_drawing.draw_dashed_line(from, to, Color(UiTokens.INK, 0.7), 6.0, 12.0, true)
				_drawing.draw_dashed_line(from, to, UiTokens.TEAL, 4.0, 12.0, true)
	if _target_point.is_finite() and _map_rect.has_point(_target_point):
		var hexagon := PackedVector2Array()
		for corner in range(7):
			var angle := TAU * float(corner) / 6.0
			hexagon.append(_target_point + Vector2(cos(angle) * 16.0, sin(angle) * 9.0))
		_drawing.draw_polyline(hexagon, Color(UiTokens.INK, 0.8), 5.0, true)
		_drawing.draw_polyline(hexagon, UiTokens.AMBER, 2.5, true)
		_drawing.draw_circle(_target_point, 3.0, UiTokens.AMBER)


## Randpfeile liegen über den Karten am Rand (eigene Fläche, z_index 8): sonst verdeckte z. B. das Protokoll unten rechts den Pfeil.
func _draw_edge_arrows() -> void:
	for arrow in _arrows:
		_draw_edge_arrow(Vector2(arrow.point), Color(arrow.color))


func _draw_edge_arrow(point: Vector2, color: Color) -> void:
	var inner := _map_rect.grow(-ARROW_INSET)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return
	var center := inner.get_center()
	var direction := (point - center).normalized()
	if direction == Vector2.ZERO:
		return
	# Schnitt der Richtung mit dem inneren Rand der Kartenfläche.
	var scale_x: float = (inner.size.x * 0.5) / maxf(absf(direction.x), 0.0001)
	var scale_y: float = (inner.size.y * 0.5) / maxf(absf(direction.y), 0.0001)
	var tip := center + direction * minf(scale_x, scale_y)
	var side := Vector2(-direction.y, direction.x)
	# Schmaler Keil (Breite 0,8 der Länge), damit die Richtung auch klein eindeutig ist.
	var triangle := PackedVector2Array([tip, tip - direction * ARROW_SIZE + side * ARROW_SIZE * 0.4, tip - direction * ARROW_SIZE - side * ARROW_SIZE * 0.4])
	# Dunkle Scheibe dahinter: der Pfeil bleibt auf Karte und Kartenrändern gleich gut lesbar.
	_edges.draw_circle(tip - direction * ARROW_SIZE * 0.55, ARROW_SIZE * 0.85, Color(UiTokens.INK, 0.8))
	_edges.draw_colored_polygon(triangle, color)
	_edges.draw_polyline(PackedVector2Array([triangle[0], triangle[1], triangle[2], triangle[0]]), UiTokens.INK, 1.5, true)


# ------------------------------------------------------------------ Meldungen (O10)

## Stufe einer Meldung aus der vorhandenen Dringlichkeit des Protokolls: critical = Gefahr, warning = Wichtig, info = Info.
## "low" bleibt nur im Protokoll (keine Einblendung).
static func tier_for_severity(severity: String) -> String:
	match severity.strip_edges().to_lower():
		"critical":
			return TIER_DANGER
		"warning":
			return TIER_IMPORTANT
		"info":
			return TIER_INFO
	return ""


func _refresh_toasts() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	for toast in _toasts.get_children():
		var until: float = float(_toast_until.get(toast.get_instance_id(), 0.0))
		if until > 0.0 and now >= until and (toast as Control).visible and not bool(toast.get_meta("o10_closing", false)):
			_close_toast(toast as Control)
	if not _controller.has_method("get_tactical_event_log_snapshot"):
		return
	var entries: Array = Array(_controller.call("get_tactical_event_log_snapshot", {"limit": 8, "newest_first": true}))
	var fresh: Array = []
	for entry_variant in entries:
		var entry := Dictionary(entry_variant)
		var event_id := String(entry.get("event_id", ""))
		if event_id.is_empty() or _seen_events.has(event_id):
			continue
		_seen_events[event_id] = true
		if _events_primed:
			fresh.push_front(entry)
	_events_primed = true
	for entry in fresh:
		var tier := tier_for_severity(String(entry.get("severity", "")))
		var text := String(entry.get("short_text", "")).strip_edges()
		if text.is_empty():
			text = String(entry.get("detail_text", "")).strip_edges()
		if tier.is_empty() or text.is_empty():
			continue
		show_toast(text, tier)


## Blendet eine Meldung ein (auch für Prüfer und Aufnahmen). Gibt die Meldungskarte zurück.
func show_toast(text: String, tier: String) -> Control:
	while _toasts.get_child_count() >= TOAST_MAX:
		var oldest := _toasts.get_child(0)
		_toasts.remove_child(oldest)
		_toast_until.erase(oldest.get_instance_id())
		oldest.queue_free()
	var danger := tier == TIER_DANGER
	var card := PanelContainer.new()
	card.name = "Meldung_%s" % tier
	card.set_meta("o10_tier", tier)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border: Color = UiTokens.RED if danger else UiTokens.LINE
	card.add_theme_stylebox_override("panel", STYLE.tile_box(UiTokens.SURFACE_1, border, 2 if danger else 1, Vector4(UiTokens.SPACE_12, UiTokens.SPACE_8, UiTokens.SPACE_8 if danger else UiTokens.SPACE_12, UiTokens.SPACE_8)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	if danger:
		var icon: TextureRect = ICONS.icon_rect("warnung", 20, UiTokens.RED)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
	var color: Color = UiTokens.TEXT_MUTED
	if tier == TIER_IMPORTANT:
		color = UiTokens.TEXT
	elif danger:
		color = UiTokens.RED
	var label: Label = STYLE.label(text, UiTokens.FONT_14 if tier == TIER_INFO else UiTokens.FONT_16, color, danger)
	label.name = "Text"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = 2
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	var seconds: float = TOAST_INFO_SECONDS
	if tier == TIER_IMPORTANT:
		seconds = TOAST_IMPORTANT_SECONDS
	elif danger:
		seconds = TOAST_DANGER_SECONDS
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var close: Button = STYLE.icon_button("schliessen", Vector2(UiTokens.H_COMPACT, UiTokens.H_COMPACT), 16, UiTokens.TEXT)
		close.name = "Bestaetigen"
		close.tooltip_text = "Meldung bestätigen"
		close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		close.pressed.connect(func() -> void: _close_toast(card))
		row.add_child(close)
	_toasts.add_child(card)
	_toast_until[card.get_instance_id()] = Time.get_ticks_msec() / 1000.0 + seconds
	# Nur Deckkraft: die Lage gehört dem Stapel (VBoxContainer); eine Lage-Bewegung würde neue Karten übereinanderlegen.
	UiMotion.fade_in(card)
	return card


func _close_toast(card: Control) -> void:
	if card == null or not is_instance_valid(card):
		return
	card.set_meta("o10_closing", true)
	_toast_until.erase(card.get_instance_id())
	UiMotion.disappear(card)
	get_tree().create_timer(UiTokens.T_150, true, false, true).timeout.connect(func() -> void:
		if is_instance_valid(card):
			card.queue_free())
