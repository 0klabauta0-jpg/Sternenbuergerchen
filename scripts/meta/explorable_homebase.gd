extends Control
## Base presentation. Real personnel state and actions remain with runtime owners.

signal terminal_open_requested(id: String)
signal world_selection_changed(kind: String, id: String)
signal exploration_exit_requested
## Esc bei offenem Seitenfenster: wirkt wie dessen "x" (der Besitzer schliesst das Fenster), sonst nichts.
signal side_window_close_requested
signal command_dock_geometry_changed
## Rueckmeldung eines Personenbefehls (O5b: steht im Funk der rechten Spalte, die Zeile _person_feedback ist unsichtbar).
signal person_feedback_posted(text: String)

## Vom Besitzer gesetzt: liefert wahr, solange ein Seitenfenster (Smart Mobile, Bauen, Lager, ...) ueber dem Basisbild offen ist.
var side_window_open_probe: Callable = Callable()

const MAP_PATH: String = "res://maps/homebase_frontier_exploration.json"
const CAMPAIGN_MAP_PATH: String = "res://maps/campaign_intro_base.json"
var _map_path: String = MAP_PATH
const MAP_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const PERSONNEL_IDENTITY = preload("res://scripts/terrain/personnel_visual_identity.gd")
const FIGURE_BUILDER = preload("res://scripts/terrain/personnel_figure_builder.gd")
const SLEEPER_POSE = preload("res://scripts/meta/homebase_sleeper_pose.gd")
const COMMANDER_ARMOR_ID := "medium"
const TERRAIN_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_registry.gd")
const UNITS_SCRIPT: GDScript = preload("res://scripts/registries/unit_registry.gd")
const SIM_SCRIPT: GDScript = preload("res://scripts/core/simulation_root.gd")
const AVATAR_SCRIPT: GDScript = preload("res://scripts/meta/homebase_commander_avatar.gd")
const FLIGHT_VISUAL_SCRIPT: GDScript = preload("res://scripts/terrain/mission_flight_visual.gd")
const HEX_SCRIPT: GDScript = preload("res://scripts/terrain/hex_grid.gd")
const PAD_SCRIPT: GDScript = preload("res://scripts/terrain/frontier_outpost_pad.gd")
const PAD_DECK_TOP: float = preload("res://scripts/terrain/place_reference_dressing.gd").PAD_DECK_TOP
const SHIP_VISUALS: GDScript = preload("res://scripts/terrain/frontier_ship_visuals.gd")
## Neue Gebaeudemodelle (24.11.): Zuordnung in data/visual/structure_model_overrides.json. Terminal-Lagen und Begehbarkeit
## stehen in den Karten bzw. in dieser Zuordnung; ein Umschalten zur Laufzeit gibt es daher nicht mehr (nur "enabled" in der Datei).
const STRUCTURE_MODELS_SCRIPT: GDScript = preload("res://scripts/meta/structure_model_overrides.gd")
var _structure_models: Node3D
var _replaced_asset_ids: Array = STRUCTURE_MODELS_SCRIPT.replaced_ids()
const INTERACTION_RADIUS: float = 1.8
const BASE_NAV: GDScript = preload("res://scripts/meta/base_interior_navigation.gd")
const TACTICAL_THEME: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const TACTICAL_ICONS: GDScript = preload("res://scripts/ui/native_ui_icons.gd")
const RANK_BADGES: GDScript = preload("res://scripts/meta/npc_rank_badge_resolver.gd")
## Rahmen nach Entwurf E1 (Paket O5b): Band, Leute-Karten, Auswahlmarke.
const SHELL_BAND: GDScript = preload("res://scripts/ui/shell/ui_shell_band.gd")
const SHELL_PEOPLE: GDScript = preload("res://scripts/ui/shell/ui_shell_people.gd")
const SHELL_STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")
const CORNERS: GDScript = preload("res://scripts/ui/components/ui_selection_corners.gd")
const BAND_H: float = 120.0
## Auswahlmarke um die gewaehlte Person (Bildschirmpunkt = Fuesse, Marke reicht nach oben).
const MARKER_SIZE: Vector2 = Vector2(36, 60)
## Kacheln im Band: Reihe 1 Bewegen, Einsteigen, Aussteigen, Ausruesten, Pilot; Reihe 2 Schlafen, Aufwecken, Details, Abbrechen.
const BAND_COMMANDS: Array = [["move", "Bewegen", "bewegen"], ["base_board", "Einsteigen", "einsteigen"], ["base_unboard", "Aussteigen", "aussteigen"],
	["equipment", "Ausrüsten", "ausruesten"], ["pilot", "Pilot", "pilot"], ["base_sleep", "Schlafen", "schlafen"], ["base_wake", "Aufwecken", "aufwecken"],
	["details", "Details", "details"], ["base_cancel", "Abbrechen", "abbrechen"]]
const COMMAND_TIPS: Dictionary = {"move": "Ziel mit Linksklick auswählen. Rechtsklick funktioniert weiterhin.",
	"base_board": "Zum Schiff gehen und bestätigt einsteigen. Truppmitglieder bleiben im bestehenden Trupp.",
	"base_unboard": "Das verfügbare Schiff verlassen. Die Pilotenplatzzuweisung bleibt erhalten.",
	"equipment": "Vorhandene Personalausrüstung für diese Person öffnen.",
	"base_sleep": "Ein freies Bett reservieren und zu Fuß aufsuchen. Führt keine Sofortheilung aus.",
	"base_wake": "Aufwecken und Bett freigeben.", "details": "Das vorhandene Charakterblatt dieser Person öffnen.",
	"pilot": "Dieser Person den Pilotenplatz zuweisen. Eine Truppperson zuerst im Truppmenü freigeben.",
	"base_cancel": "Den laufenden Basisweg abbrechen und die Bettreservierung freigeben."}
const STATUS_LABELS: Dictionary = {"outside": "In der Basis", "moving": "Unterwegs", "sleeping": "Schläft", "aboard": "An Bord", "boarding": "Geht zum Schiff", "away": "Im Einsatz"}

var _personnel_owner: WeakRef
## Review HB6: Schiffsschilder zeichnen einmal; beim Aktivieren der Basisansicht noch einmal (falls das erste Bild ausfiel).
var _ship_sign_views: Array[SubViewport] = []
var _personnel_command: Callable
var _selected_person_id: String = ""
var _person_visuals: Dictionary = {}
var _person_panel: VBoxContainer
var _person_name: LineEdit
var _name_person_id := ""
var _name_dirty := false
var _syncing_name := false
var _person_portrait: TextureRect
var _portrait_person_id := ""
var _person_badges: VBoxContainer
var _badge_signature := ""
## O5b: Leute-Karten (UiShellPeople) unten links; _other_people ist deren Kartenliste, _other_people_scroll deren Bildlauf.
var _other_people: Container
var _other_people_scroll: ScrollContainer
var _people: Control
var _band: Control
var _person_name_label: Label
var _person_gear: Label
## Rolle und Ausruestung je Person aus der Operationsansicht (hoechstens einmal je Sekunde gelesen).
var _person_facts: Dictionary = {}
var _person_facts_msec: int = -1000000
var _item_labels: Dictionary = {}
var _rename_button: Button
var _selection_marker: Control
var _alt_hint: PanelContainer
var _shell_left: float = 0.0
var _shell_top: float = 0.0
var _people_hidden := false
var _hover_key := ""
var _other_people_signature := ""
var _person_state: Label
var _person_feedback: Label
var _person_buttons: Dictionary = {}
var _move_armed := false
var _personnel_ui_elapsed: float = 0.0
var _camera_anchor: Node2D
var _navigation_data
var _navigation_graph: RefCounted


func _personnel_runtime() -> Node:
	return _personnel_owner.get_ref() if _personnel_owner != null else null


func configure_personnel_runtime(owner: Node, command: Callable) -> void:
	_personnel_command = command
	if owner == _personnel_runtime():
		return
	var previous: Node = _personnel_runtime()
	if previous != null and previous.is_connected("terminal_ready", _personnel_terminal_ready):
		previous.disconnect("terminal_ready", _personnel_terminal_ready)
	if previous != null and previous.is_connected("state_changed", _personnel_state_changed):
		previous.disconnect("state_changed", _personnel_state_changed)
	_personnel_owner = weakref(owner) if owner != null else null
	if owner != null:
		owner.connect("terminal_ready", _personnel_terminal_ready)
		owner.connect("state_changed", _personnel_state_changed)


func _personnel_state_changed() -> void:
	if _initialized:
		_update_personnel_visuals()
		if _authored_stage != null: _sync_capacity_visuals(_authored_stage)


func _personnel_terminal_ready(unit_id: String, terminal_id: String) -> void:
	# Arrival is an authoritative runtime event, even if another view is open.
	_select_person(unit_id)
	terminal_open_requested.emit(terminal_id)


func _personnel_action(operation: String, payload: Dictionary = {}) -> Dictionary:
	if not _personnel_command.is_valid() or _selected_person_id.is_empty():
		return {"ok": false, "reason": "no_person", "message": "Zuerst eine Person auswählen"}
	var data: Dictionary = payload.duplicate(true)
	data["unit_id"] = _selected_person_id
	# The personnel owner resolves an exit from the selected person's real ship.
	if operation == "base_unboard" and not data.has("craft_id"):
		data["craft_id"] = ""
	elif not data.has("craft_id") and not _transport_projection.is_empty():
		data["craft_id"] = String(_transport_projection[0].get("craft_id", ""))
	var result: Dictionary = _personnel_command.call(operation, data)
	_set_person_feedback(String(result.get("message", "")))
	return result


func _set_person_feedback(text: String) -> void:
	if _person_feedback != null:
		_person_feedback.text = text
	if not text.is_empty():
		person_feedback_posted.emit(text)


func _build_personnel_visuals(stage: Node3D) -> void:
	for person: Dictionary in _personnel_runtime().call("get_snapshot").get("units", []):
		var id: String = String(person.unit_id)
		if _person_visuals.has(id):continue
		# D5: dieselben Tripo-Soldaten wie im Einsatz (Figurenbaustein, Modell je Ruestungsstufe); avatar_visual nur als Rueckfall.
		var visual: Node3D = FIGURE_BUILDER.build_figure(_person_armor_id(id), true)
		var is_figure: bool = visual != null
		if visual == null:
			visual = _load_visual(Dictionary(_layout.get("avatar_visual", {})))
		if visual == null:
			continue
		visual.name = "RosterPerson_" + id.validate_node_name()
		visual.set_meta("unit_id", id)
		stage.add_child(visual)
		var player: AnimationPlayer = null
		var idle: String = ""
		var walk: String = ""
		if is_figure:
			player = FIGURE_BUILDER.figure_player(visual)
			idle = String(visual.get_meta("figure_idle_clip", ""))
			walk = String(visual.get_meta("figure_walk_clip", ""))
		else:
			PERSONNEL_IDENTITY.apply_to_model(visual, {"portrait_path": _portrait_path_for_person(id)})
			var players: Array[Node] = visual.find_children("*", "AnimationPlayer", true, false)
			player = players[0] as AnimationPlayer if not players.is_empty() else null
			if player != null:
				for clip in player.get_animation_list():
					if String(clip).to_lower().ends_with("idle"):
						idle = String(clip)
					if String(clip).to_lower().ends_with("walk"):
						walk = String(clip)
				if not idle.is_empty():
					player.play(idle)
		var label := Label3D.new()
		label.text = String(person.get("name", person.get("display_name", id)))
		label.font_size = 30
		label.pixel_size = 0.003
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position.y = float(visual.get_meta("figure_height", 0.6)) + 0.38 if is_figure else 0.85
		var marker := Node3D.new()
		stage.add_child(marker)
		marker.add_child(label)
		_person_visuals[id] = {"model": visual, "marker": marker, "label": label, "player": player, "idle": idle, "walk": walk, "previous": Vector2.INF, "moving": false, "figure": is_figure, "dims": {}}
	if _person_visuals.has(_selected_person_id):
		_model = _person_visuals[_selected_person_id].model


## Liegemasse der Figur (Laenge, Liegeseite) einmal aus der gestellten Figur messen und merken; bis die Animation
## angelaufen ist (Skelett sonst noch in T-Haltung), gelten die Standardmasse.
func _sleeper_dims(entry: Dictionary) -> Dictionary:
	var dims: Dictionary = entry.get("dims", {})
	if not dims.is_empty():
		return dims
	var player: AnimationPlayer = entry.get("player")
	if player == null or player.current_animation_position > 0.0:
		dims = SLEEPER_POSE.figure_dims(entry.model)
		if not dims.is_empty():
			entry["dims"] = dims
			return dims
	return SLEEPER_POSE.DEFAULT_FIGURE_DIMS


func _person_armor_id(id: String) -> String:
	var actor: Node = _personnel_runtime().call("get_actor", id) if _personnel_runtime() != null else null
	return String(actor.call("get_armor_id")) if actor != null and actor.has_method("get_armor_id") else "suit"


## Ruestungswechsel: die ganze Figur wird getauscht (wie im Einsatz), Stand und Blickrichtung bleiben.
func _swap_person_figure(id: String, armor_id: String) -> void:
	var entry: Dictionary = _person_visuals[id]
	var old: Node3D = entry.model
	var fresh: Node3D = FIGURE_BUILDER.build_figure(armor_id, true)
	if fresh == null or old.get_parent() == null:
		return
	fresh.name = old.name
	fresh.set_meta("unit_id", id)
	fresh.position = old.position
	fresh.rotation = old.rotation
	fresh.visible = old.visible
	old.get_parent().add_child(fresh)
	old.get_parent().remove_child(old)
	old.queue_free()
	entry["model"] = fresh
	entry["dims"] = {}
	entry["player"] = FIGURE_BUILDER.figure_player(fresh)
	entry["idle"] = String(fresh.get_meta("figure_idle_clip", ""))
	entry["walk"] = String(fresh.get_meta("figure_walk_clip", ""))
	(entry.label as Label3D).position.y = float(fresh.get_meta("figure_height", 0.6)) + 0.38
	if bool(entry.moving) and entry.player != null and not String(entry.walk).is_empty():
		(entry.player as AnimationPlayer).play(String(entry.walk))
	if _model == old:
		_model = fresh
	_view.call("_request_viewport_redraw")


func _select_person(id: String) -> bool:
	var owner: Node = _personnel_runtime()
	if owner == null or owner.call("get_actor", id) == null:
		return false
	_selected_person_id = id
	_move_armed = false
	_selected_world_craft_id = ""
	world_selection_changed.emit("person",id)
	_manual_camera = false
	_avatar = owner.call("get_actor", id)
	if _person_visuals.has(id):
		_model = _person_visuals[id].model
	if _personnel_command.is_valid():
		_personnel_command.call("focus_unit", {"unit_id": id})
	_update_personnel_controls()
	return true


func _select_person_at(point: Vector2) -> bool:
	for key in _screen_world_labels:
		var label: Label=_screen_world_labels[key]
		if String(key).begins_with("person:") and label.visible and Rect2(label.position,label.size).has_point(point): return _select_person(String(key).trim_prefix("person:"))
	var nearest: String = ""
	var distance: float = 30.0
	for id: String in _person_visuals:
		var entry: Dictionary = _person_visuals[id]
		if not (entry.model as Node3D).visible:
			continue
		var actor: Node2D = _personnel_runtime().call("get_actor", id)
		var screen: Vector2 = _view.call("world_to_screen_position", actor.position)
		var candidate: float = screen.distance_to(point)
		if candidate < distance:
			nearest = id
			distance = candidate
	return _select_person(nearest) if not nearest.is_empty() else false


func _build_personnel_controls() -> void:
	_person_panel = VBoxContainer.new()
	_person_panel.name = "BasePersonnelActions"
	_person_panel.resized.connect(func(): command_dock_geometry_changed.emit())
	_person_panel.visibility_changed.connect(func(): command_dock_geometry_changed.emit())
	add_child(_person_panel)
	_person_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_person_panel.add_theme_constant_override("separation", 0)
	# O5b (Entwurf E1): das Band unten (UiShellBand, 120 hoch) von der rechten Kante der Leiste bis zum rechten Bildrand.
	# Links die Kacheln der Basisbefehle (5 x 2), daneben die Detailkarte der gewaehlten Person.
	_band = SHELL_BAND.new()
	_band.name = "BaseCommandDock"
	_band.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_person_panel.add_child(_band)
	var commands: Array = []
	for spec: Array in BAND_COMMANDS:
		commands.append({"id": String(spec[0]), "label": String(spec[1]), "icon": String(spec[2])})
	_band.call("set_commands", commands)
	_band.connect("command_pressed", _on_band_command)
	for spec: Array in BAND_COMMANDS:
		var tile: Button = _band.call("command_tile", String(spec[0]))
		tile.tooltip_text = String(spec[1]) + " · " + String(COMMAND_TIPS.get(String(spec[0]), ""))
		_person_buttons[String(spec[0])] = tile
	_build_selection_card()
	# Leute-Karten unten links (links Leistenbreite + 16, unten 16; mit Band unten 136). Alle Leute, die gewaehlte hervorgehoben.
	_people = SHELL_PEOPLE.new()
	_people.name = "OtherPeople"
	_people.call("set_title", "Leute in der Basis")
	_people.connect("person_pressed", func(id: String) -> void: _select_person(id))
	add_child(_people)
	_people.anchor_top = 1.0
	_people.anchor_bottom = 1.0
	_people.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_other_people_scroll = _people.call("scroll_container")
	_other_people = _people.get("_list")
	# Hinweis unten Mitte (E1a): ohne Auswahl, gehaltene Alt-Taste zeigt alle Namen.
	# Lesbarer Chip wie E1a: Grund SURFACE_1, Taste "Alt" als Kapsel, dann der Satz.
	_alt_hint = PanelContainer.new()
	_alt_hint.name = "AltNamesHint"
	_alt_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alt_hint.add_theme_stylebox_override("panel", SHELL_STYLE.tile_box(UiTokens.SURFACE_1, UiTokens.SURFACE_1, 0, Vector4(UiTokens.SPACE_12, UiTokens.SPACE_4, UiTokens.SPACE_12, UiTokens.SPACE_4)))
	var alt_row := HBoxContainer.new()
	alt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alt_row.add_theme_constant_override("separation", UiTokens.SPACE_8)
	_alt_hint.add_child(alt_row)
	var key_cap: Label = SHELL_STYLE.label("Alt", UiTokens.FONT_16, UiTokens.TEXT, true)
	key_cap.add_theme_stylebox_override("normal", SHELL_STYLE.box(UiTokens.SURFACE_3, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_8, 0, UiTokens.SPACE_8, 0), UiTokens.RADIUS_CHIP))
	alt_row.add_child(key_cap)
	alt_row.add_child(SHELL_STYLE.label("halten zeigt alle Namen", UiTokens.FONT_16, UiTokens.TEXT_MUTED))
	add_child(_alt_hint)
	_hint.tooltip_text = "Person anklicken · Rechtsklick Ziel · E Konsole"
	_resize_personnel_panel()
	_update_personnel_controls()


## Detailkarte im Band: Portraet 96 (Doppelklick = Charakterblatt), Name mit Stift-Knopf (Umbenennen), Status, Rangabzeichen,
## "Automatisch ruhen". Das Namensfeld (SelectedPersonName) erscheint erst nach dem Stift und uebernimmt mit Enter.
func _build_selection_card() -> void:
	var card := HBoxContainer.new()
	card.name = "SelectedPersonCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_constant_override("separation", UiTokens.SPACE_12)
	_person_portrait = TextureRect.new()
	_person_portrait.name = "SelectedPersonPortrait"
	_person_portrait.custom_minimum_size = Vector2(96, 96)
	_person_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_person_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_person_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_person_portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	_person_portrait.tooltip_text = "Doppelklick: Charakterblatt"
	_person_portrait.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).double_click and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_personnel_action("details"))
	card.add_child(_person_portrait)
	# Rangabzeichen: Knoten und Inhalt bleiben (Pruefer zaehlen sie), im Band nach E1b nicht sichtbar (stehen im Charakterblatt).
	_person_badges = VBoxContainer.new()
	_person_badges.name = "SelectedPersonBadges"
	_person_badges.visible = false
	card.add_child(_person_badges)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_theme_constant_override("separation", 2)
	card.add_child(details)
	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_theme_constant_override("separation", UiTokens.SPACE_8)
	details.add_child(name_row)
	_person_name_label = SHELL_STYLE.label("", UiTokens.FONT_20, UiTokens.TEXT, true)
	_person_name_label.name = "SelectedPersonTitle"
	_person_name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(_person_name_label)
	_person_name = LineEdit.new()
	_person_name.name = "SelectedPersonName"
	_person_name.tooltip_text = "Name bearbeiten · Enter übernimmt den Namen"
	_person_name.max_length = 48
	_person_name.custom_minimum_size = Vector2(220, UiTokens.H_COMPACT)
	_person_name.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	_person_name.visible = false
	_person_name.text_changed.connect(func(_text: String):
		if not _syncing_name: _name_dirty = true)
	_person_name.text_submitted.connect(_commit_person_name)
	_person_name.focus_exited.connect(func() -> void:
		if _person_name.visible and not _name_dirty: _show_name_editor(false))
	name_row.add_child(_person_name)
	_rename_button = SHELL_STYLE.icon_button("stift", Vector2(UiTokens.H_COMPACT, UiTokens.H_COMPACT), 16, UiTokens.TEXT_MUTED)
	_rename_button.name = "RenamePerson"
	_rename_button.tooltip_text = "Umbenennen"
	_rename_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rename_button.pressed.connect(func() -> void: _show_name_editor(not _person_name.visible))
	name_row.add_child(_rename_button)
	# Zeile 1: Rolle · Ort/Zustand; Zeile 2: Ausruestung (E1b).
	_person_state = SHELL_STYLE.label("", UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	_person_state.name = "SelectedPersonState"
	details.add_child(_person_state)
	_person_gear = SHELL_STYLE.label("", UiTokens.FONT_16, UiTokens.TEXT)
	_person_gear.name = "SelectedPersonGear"
	details.add_child(_person_gear)
	var rest := CheckBox.new()
	rest.name = "AutomaticRest"
	rest.text = "Automatisch ruhen"
	rest.tooltip_text = "Bei Leerlauf zu einem freien Bett gehen. Aus: nach manuellen Befehlen stehen bleiben."
	rest.toggled.connect(func(enabled: bool): _personnel_action("base_auto_rest", {"enabled":enabled}))
	rest.add_theme_font_override("font", UiTokens.font_body(UiTokens.WEIGHT_REGULAR))
	rest.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		rest.add_theme_color_override(color_name, UiTokens.TEXT)
	rest.focus_mode = Control.FOCUS_NONE
	details.add_child(rest)
	_person_buttons["auto_rest"] = rest
	var hint: Label = SHELL_STYLE.label("Doppelklick auf das Porträt: Charakterblatt", UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	hint.name = "PortraitHint"
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_child(hint)
	# Rueckmeldung: unsichtbar (steht im Funk), Pruefer lesen den Text.
	_person_feedback = Label.new()
	_person_feedback.name = "PersonFeedback"
	_person_feedback.visible = false
	details.add_child(_person_feedback)
	_band.call("set_detail", card)


func _show_name_editor(show_editor: bool) -> void:
	_person_name.visible = show_editor
	_person_name_label.visible = not show_editor
	if show_editor:
		_person_name.grab_focus()
		_person_name.select_all()
	else:
		_name_dirty = false
		_update_personnel_controls()


func _on_band_command(operation: String) -> void:
	if operation == "move":
		_move_armed = true
		_set_person_feedback("Bewegen: Ziel auf dem Boden anklicken.")
		_host.grab_focus()
	elif operation == "equipment":
		_personnel_action("focus_unit")
		_personnel_action("navigate", {"mode": "personnel"})
	else:
		_personnel_action(operation)


## Vom Rahmen gesetzt: Breite der Leiste (das Band beginnt dort) und Hoehe der Kopfzeile.
func set_shell_insets(left: float, top: float) -> void:
	if is_equal_approx(left, _shell_left) and is_equal_approx(top, _shell_top):
		return
	_shell_left = left
	_shell_top = top
	_resize_personnel_panel()


## Waehrend ein Fenster des Rahmens die Ecke unten links belegt, sind die Leute-Karten aus.
func set_people_hidden(hidden: bool) -> void:
	if hidden == _people_hidden:
		return
	_people_hidden = hidden
	_update_personnel_controls()


## Oberkante der Leute-Karten samt Titel (global), so wie sie stehen, wenn sie sichtbar sind; -1 ohne Leute.
func get_people_top() -> float:
	if _people == null or Array(_people.call("person_ids")).is_empty():
		return -1.0
	var inset: float = BAND_H if is_band_visible() else 0.0
	return get_viewport_rect().size.y - float(UiTokens.SPACE_16) - inset - _people.get_combined_minimum_size().y


func is_band_visible() -> bool:
	return _band != null and _person_panel != null and _person_panel.is_visible_in_tree() and bool(_band.call("has_selection"))

func _commit_person_name(value: String) -> void:
	if _name_person_id != _selected_person_id: return
	var result: Dictionary = _personnel_action("base_rename", {"display_name":value})
	if bool(result.get("ok", false)):
		_name_dirty = false
		_update_personnel_controls()


## Rechteck des Bandes (Unterkante fuer Charakterblatt, Fenster und Hinweise); leer ohne Auswahl.
func get_command_dock_rect() -> Rect2:
	return _person_panel.get_global_rect() if is_band_visible() else Rect2()


## Band: von der Leistenkante (global _shell_left) bis zum rechten Bildrand, unten buendig, 120 hoch.
## Leute-Karten und Alt-Hinweis: links Leistenbreite + 16, unten 16 (mit Band 136).
func _resize_personnel_panel() -> void:
	if _person_panel == null: return
	var viewport_size := get_viewport_rect().size
	var origin := global_position
	_person_panel.anchor_left = 0.0
	_person_panel.anchor_right = 1.0
	_person_panel.anchor_top = 1.0
	_person_panel.anchor_bottom = 1.0
	_person_panel.offset_left = _shell_left - origin.x
	_person_panel.offset_right = viewport_size.x - (origin.x + size.x)
	_person_panel.offset_bottom = viewport_size.y - (origin.y + size.y)
	_person_panel.offset_top = _person_panel.offset_bottom - BAND_H
	_layout_people()


func _layout_people() -> void:
	if _people == null: return
	var viewport_size := get_viewport_rect().size
	var origin := global_position
	var inset: float = BAND_H if is_band_visible() else 0.0
	_people.offset_left = _shell_left + float(UiTokens.SPACE_16) - origin.x
	_people.offset_bottom = viewport_size.y - (origin.y + size.y) - float(UiTokens.SPACE_16) - inset
	_people.offset_top = _people.offset_bottom
	if _alt_hint != null:
		_alt_hint.reset_size()
		_alt_hint.position = Vector2(_shell_left + (viewport_size.x - _shell_left - _alt_hint.size.x) * 0.5 - origin.x, viewport_size.y - origin.y - float(UiTokens.SPACE_16) - _alt_hint.size.y - inset)


func _update_personnel_controls() -> void:
	if _person_panel == null or _personnel_runtime() == null:
		return
	var band_wanted: bool = _active and not _pad_preview and not _selected_person_id.is_empty()
	_person_panel.visible = band_wanted
	if band_wanted and not bool(_band.call("has_selection")):
		_band.call("show_selection", _selected_person_id, _band.call("content") if _band.call("content") != null else _person_portrait.get_parent())
	elif not band_wanted and bool(_band.call("has_selection")):
		_band.call("clear_selection", false)
		if _person_name.visible: _show_name_editor(false)
	var units: Array = _personnel_runtime().call("get_snapshot").get("units", [])
	_refresh_person_facts()
	_refresh_person_cards(units)
	_people.visible = _active and not _pad_preview and not _people_hidden and not units.is_empty()
	_alt_hint.visible = _active and not _pad_preview and _selected_person_id.is_empty()
	_layout_people()
	for person: Dictionary in units:
		var id := String(person.unit_id)
		if not _person_visuals.has(id): continue
		var actor: Node = _personnel_runtime().call("get_actor", id)
		var armor_id := String(actor.call("get_armor_id"))
		var model: Node3D = _person_visuals[id].model
		if bool(_person_visuals[id].get("figure", false)):
			if String(model.get_meta("figure_requested_armor_id", "")) != armor_id:
				_swap_person_figure(id, armor_id)
			continue
		if PERSONNEL_IDENTITY.apply_to_model(model, {"portrait_path": _portrait_path_for_person(id)}):
			_view.call("_request_viewport_redraw")
		if String(model.get_meta("worn_armor_id", "")) != armor_id:
			preload("res://scripts/terrain/personnel_armor_visual.gd").apply_to_model(model, armor_id)
			_view.call("_request_viewport_redraw")
	for index in units.size():
		var person: Dictionary = units[index]
		if String(person.unit_id) != _selected_person_id:
			continue
		if _name_person_id != _selected_person_id:
			_name_person_id = _selected_person_id
			_name_dirty = false
			_person_name.release_focus()
		var display_name: String = String(person.get("name", person.get("display_name", person.unit_id)))
		if not _name_dirty:
			_syncing_name = true
			_person_name.text = display_name
			_syncing_name = false
		_person_name_label.text = display_name
		var status: String = String(person.get("status", "outside"))
		var facts: Dictionary = Dictionary(_person_facts.get(_selected_person_id, {}))
		var role: String = String(facts.get("role", ""))
		_person_state.text = (role + " · " if not role.is_empty() else "") + String(STATUS_LABELS.get(status, status))
		_person_gear.text = String(facts.get("gear", ""))
		_person_gear.visible = not _person_gear.text.is_empty()
		# Gesperrte Kacheln bleiben stehen (Rand SURFACE_2, Schrift TEXT_DISABLED).
		_band.call("set_command_enabled", "base_board", not status in ["aboard", "away"])
		_band.call("set_command_enabled", "move", not status in ["aboard", "away", "boarding"])
		(_person_buttons.auto_rest as BaseButton).set_pressed_no_signal(bool(person.get("auto_rest_enabled",true)))
		_band.call("set_command_enabled", "base_unboard", status == "aboard")
		_band.call("set_command_enabled", "base_wake", status == "sleeping")
		_band.call("set_command_enabled", "base_sleep", not status in ["aboard", "sleeping", "away"])


## Rolle und Ausruestungszeile ("Anzug · Pistole") je Person aus der Operationsansicht des Bildschirms (nur Anzeige).
func _refresh_person_facts() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _person_facts_msec < 1000:
		return
	_person_facts_msec = now
	var owner := _personnel_runtime()
	var screen: Node = owner.get("_screen") if owner != null else null
	if not is_instance_valid(screen) or not screen.has_method("get_operations_snapshot"):
		return
	if _item_labels.is_empty():
		_item_labels = load("res://scripts/ui/components/personnel_inventory_panel.gd").LABELS
	var facts: Dictionary = {}
	for unit_variant in Array(screen.call("get_operations_snapshot", false).get("roster", [])):
		var unit: Dictionary = Dictionary(unit_variant)
		var gear: PackedStringArray = PackedStringArray()
		var loadout: Dictionary = Dictionary(unit.get("loadout", {}))
		for key: String in ["armor", "weapon_1", "weapon_2"]:
			var item: String = String(loadout.get(key, ""))
			if not item.is_empty() and item != "none":
				gear.append(String(_item_labels.get(item, item)))
		facts[String(unit.get("id", ""))] = {"role": String(unit.get("role", "")), "gear": " · ".join(gear)}
	_person_facts = facts


func _portrait_path_for_person(id: String) -> String:
	var owner := _personnel_runtime()
	if owner == null: return ""
	var screen: Node = owner.get("_screen")
	if not is_instance_valid(screen) or not screen.has_method("_get_profile_portrait_path"): return ""
	return String(screen.call("_get_profile_portrait_path", id))


func _portrait_for_person(id: String) -> Texture2D:
	var path := _portrait_path_for_person(id)
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null


func _refresh_person_cards(units: Array) -> void:
	if _person_portrait == null or _other_people == null: return
	_refresh_person_badges()
	if _portrait_person_id != _selected_person_id:
		_person_portrait.texture = _portrait_for_person(_selected_person_id)
		_portrait_person_id = _selected_person_id
	if _people == null: return
	var entries: Array = []
	var signature := ""
	for person: Dictionary in units:
		var id := String(person.get("unit_id", ""))
		if id.is_empty(): continue
		var status: String = String(person.get("status", "outside"))
		var role: String = String(Dictionary(_person_facts.get(id, {})).get("role", ""))
		var entry: Dictionary = {"id": id, "name": String(person.get("name", person.get("display_name", id))), "status": (role + " · " if not role.is_empty() else "") + String(STATUS_LABELS.get(status, status))}
		signature += "|%s:%s:%s" % [id, entry.name, entry.status]
		entries.append(entry)
	if signature != _other_people_signature:
		_other_people_signature = signature
		for entry: Dictionary in entries:
			entry["portrait"] = _portrait_for_person(String(entry.id))
		_people.call("set_people", entries)
		# Altnamen der Karten (Pruefer und Wegweiser suchen SelectPerson_<id>).
		for entry: Dictionary in entries:
			var card: Button = _people.call("card", String(entry.id))
			if card != null:
				card.name = "SelectPerson_" + String(entry.id).validate_node_name()
				card.tooltip_text = "Person auswählen: " + String(entry.name)
	if String(_people.call("selected_id")) != _selected_person_id:
		_people.call("set_selected", _selected_person_id)


func _refresh_person_badges() -> void:
	if _person_badges == null: return
	var owner := _personnel_runtime()
	var screen: Node = owner.get("_screen") if owner != null else null
	var profile: Variant = null
	if is_instance_valid(screen):
		var profiles: Dictionary = screen.get("_profiles_by_id")
		profile = profiles.get(_selected_person_id)
		if profile == null and screen.has_method("_get_available_unit_data"):
			profile = screen.call("_get_available_unit_data", _selected_person_id)
	var badges: Array = RANK_BADGES.get_badges_for_profile(profile) if profile != null else []
	var signature := _selected_person_id + JSON.stringify(badges)
	if signature == _badge_signature: return
	_badge_signature = signature
	for child in _person_badges.get_children():
		_person_badges.remove_child(child)
		child.queue_free()
	for badge: Dictionary in badges:
		var path := String(badge.get("path", ""))
		if path.is_empty() or not ResourceLoader.exists(path): continue
		var icon := TextureRect.new()
		icon.name = "RankBadge_" + String(badge.get("badge_id", "")).validate_node_name()
		icon.custom_minimum_size = Vector2(24, 24)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = load(path)
		icon.tooltip_text = RANK_BADGES.format_badge_tooltip(badge)
		_person_badges.add_child(icon)
	call_deferred("_resize_personnel_panel")


var _boarding_ids: Dictionary = {}
var _boarding_refresh_msec: int = -1000000
var _preview_people_elapsed: float = 0.0
var _preview_had_boarders: bool = false


## D1: Wer gerade zum Schiff geht (Einsteigebefehl laeuft) oder am Schiff auf die Gruppe wartet; nur gelesen, alle 150 ms neu.
func _refresh_boarding_ids(force: bool = false) -> void:
	var now: int = Time.get_ticks_msec()
	if not force and now - _boarding_refresh_msec < 150:
		return
	_boarding_refresh_msec = now
	var ids: Dictionary = {}
	var owner: Node = _personnel_runtime()
	if owner != null:
		for person: Dictionary in owner.call("get_snapshot").get("units", []):
			var status: String = String(person.get("status", ""))
			var kind: String = String(Dictionary(person.get("action", {})).get("type", ""))
			if status == "boarding" or (status == "moving" and kind in ["crew_board", "pilot_board"]):
				ids[String(person.get("unit_id", ""))] = true
	_boarding_ids = ids


func get_boarding_person_ids() -> Array:
	_refresh_boarding_ids(true)
	return _boarding_ids.keys()


## Blick in Laufrichtung (Playtest 06.12.2026, Flugdeck: "gehen mit dem Ruecken/seitlich zum Schiff"). Figuren aus dem
## Figurenbaustein folgen dem Vertrag der Einsatzkarte: Drehung 0 blickt nach -X (Modellfront +Z, Modellknoten um 270 Grad
## gedreht). Nur das rohe Rueckfallmodell (avatar_visual, glTF-Front +Z) nimmt die alte Formel.
const PERSON_TURN_DEGREES_PER_SECOND: float = 360.0

static func person_facing_yaw(displacement: Vector3, figure_contract: bool) -> float:
	return atan2(displacement.z, -displacement.x) if figure_contract else atan2(displacement.x, displacement.z)


## Gedaempfte Drehung auf kuerzestem Weg, damit Wegecken und das Losgehen nicht als Sprung erscheinen.
static func person_turn_toward(current: float, target: float, delta: float) -> float:
	if delta <= 0.0:
		return target
	return rotate_toward(current, target, deg_to_rad(PERSON_TURN_DEGREES_PER_SECOND) * delta)


func _update_personnel_visuals() -> void:
	_refresh_boarding_ids()
	var units: Array = _personnel_runtime().call("get_visual_personnel_states")
	var current_ids := {}
	var needs_visuals := false
	for person: Dictionary in units:
		current_ids[String(person.unit_id)] = true
		needs_visuals = needs_visuals or not _person_visuals.has(String(person.unit_id))
	for id in _person_visuals.keys():
		if current_ids.has(id): continue
		var entry: Dictionary = _person_visuals[id]
		entry.model.queue_free()
		entry.marker.queue_free()
		_person_visuals.erase(id)
	# O5b: keine stille Wiederwahl. Verschwindet die gewaehlte Person (oder ist keine gewaehlt), bleibt die Auswahl leer und das
	# Band weg; die Kamera haelt sich an die erste Person (oder den Ankerpunkt), gewaehlt wird nur durch einen Klick.
	if not _selected_person_id.is_empty() and not current_ids.has(_selected_person_id):
		_selected_person_id = ""
		_model = null
	if _selected_person_id.is_empty() and (_avatar == null or not is_instance_valid(_avatar)):
		_avatar = _personnel_runtime().call("get_actor", String(units[0].unit_id)) if not units.is_empty() else _camera_anchor
	if _authored_stage != null and needs_visuals: _build_personnel_visuals(_authored_stage)
	if _person_visuals.has(_selected_person_id): _model = _person_visuals[_selected_person_id].model
	for person: Dictionary in units:
		var id: String = String(person.unit_id)
		if not _person_visuals.has(id):
			continue
		var entry: Dictionary = _person_visuals[id]
		entry["display_name"]=String(person.get("name",person.get("display_name",id)))
		(entry.label as Label3D).text="" if _screen_labels_host!=null else String(entry.display_name)
		var model: Node3D = entry.model
		var actor: Node2D = _personnel_runtime().call("get_actor", id)
		var status: String = String(person.get("status", "outside"))
		model.visible = status not in ["aboard", "away"] and (not _pad_preview or _boarding_ids.has(id))
		(entry.marker as Node3D).visible = model.visible
		var plane: Vector3 = _view.call("_world_to_3d_position", actor.position, 0.0)
		var position_3d: Vector3 = plane + Vector3.UP * (_standing_y(plane) + _pad_deck_lift_at(plane))
		var sleep_pose: Dictionary = {}
		if status == "sleeping":
			for bed: Dictionary in _layout.get("beds", []):
				if String(bed.id) == String(person.get("bed_id", "")) and bed.has("sleep_plane"):
					sleep_pose = SLEEPER_POSE.pose(bed, _sleeper_dims(entry))
					position_3d = sleep_pose.position
		var previous: Vector2 = entry.previous
		var moving: bool = previous.is_finite() and actor.position.distance_squared_to(previous) > 0.00001
		var displacement: Vector3 = position_3d - model.position
		model.position = position_3d
		if not sleep_pose.is_empty():
			model.rotation = sleep_pose.rotation
		else:
			model.rotation.x = 0.0
			model.rotation.z = 0.0
		if moving and status != "sleeping":
			# Diese Aktualisierung laeuft teils mehrmals je Bild: gedreht wird hoechstens einmal je Bild.
			var frame: int = Engine.get_process_frames()
			if int(entry.get("turn_frame", -1)) != frame:
				entry["turn_frame"] = frame
				model.rotation.y = person_turn_toward(model.rotation.y, person_facing_yaw(displacement, bool(entry.get("figure", false))), get_process_delta_time())
			if id == _selected_person_id and not _manual_camera and not _pad_preview:
				_view.call("focus_world_position", actor.position)
		(entry.marker as Node3D).position = position_3d
		(entry.label as Label3D).modulate = UiTokens.AMBER if id == _selected_person_id else UiTokens.TEXT
		if moving != bool(entry.moving) and entry.player != null:
			var clip: String = String(entry.walk if moving else entry.idle)
			if not clip.is_empty():
				(entry.player as AnimationPlayer).play(clip, 0.15)
		entry.moving = moving
		entry.previous = actor.position
	_view.call("_request_viewport_redraw")

var _active: bool = false
var _initialized: bool = false
var _host: SubViewportContainer
var _viewport: SubViewport
var _runtime: Node
var _view: CanvasLayer
var _terrain: Node
var _units: Node
var _sim: Node
var _avatar: Node2D
var _model: Node3D
var _player: AnimationPlayer
var _idle_clip: String = ""
var _walk_clip: String = ""
var _walking: bool = false
var _previous_position: Vector2 = Vector2.ZERO
var _terminals: Array[Dictionary] = []
var _terminal_labels: Dictionary = {}
var _layout: Dictionary = {}
var _asset_sources: Array[Dictionary] = []
var _structure_visual_nodes: Dictionary = {}
var _asset_visual_nodes: Dictionary = {}
var _structure_visual_records: Dictionary = {}
var _refuel_service_available: bool = false
var _map_bounds: Rect2
var _map_data
var _hint: Label
var _nearby_terminal: String = ""
var _keys: Dictionary = {}
var _keyboard_move: bool = false
var _move_cadence: float = 0.0
var _movement_command_count: int = 0
var _command_sequence: int = 0
var _drone_model: Node3D
var _drone_helper: Node3D
var _cutaway_wall_visual_count: int = 0
var _authored_stage: Node3D
var _transport_projection: Array = []
var _transport_signature: String = ""
var _craft_visuals: Dictionary = {}
var _focused_craft_id: String = ""
var _camera_dragging := false
var _camera_drag_last := Vector2.ZERO
var _manual_camera := false
var _context_elapsed := 0.0
var _world_context_hint: Label
var _base_owns_cursor := false
var _selected_world_craft_id := ""
var _screen_world_labels: Dictionary = {}
var _screen_labels_host: Control
const CONTEXT_ACTIONS = preload("res://scripts/mission/world_context_action_contract.gd")
var _pad_preview: bool = false
var _preview_surface_size: Vector2 = Vector2.ZERO
var _preview_pad_id: String = ""


func set_pad_preview(active: bool, craft_id: String = "", pad_id: String = "") -> void:
	_clear_base_context()
	if _screen_labels_host!=null: _screen_labels_host.visible=not active
	if not active:
		set_active(false)
		return
	var changed_pad := pad_id != _preview_pad_id
	_preview_pad_id = pad_id
	if _pad_preview and _active and _initialized:
		if changed_pad or _focused_craft_id != craft_id:
			_focus_preview_pad(craft_id)
		if size != _preview_surface_size:
			_preview_surface_size = size
			_view.call("_resize_subviewport")
			_view.call("_request_viewport_redraw")
			_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		return
	set_active(true)
	_pad_preview = true
	if _screen_labels_host!=null: _screen_labels_host.hide()
	_clear_base_context()
	_preview_surface_size = size
	_clear_keyboard_input()
	if _personnel_runtime() == null:
		_sim.call("clear_queues")
		_sim.set_physics_process(false)
	_runtime.process_mode = Node.PROCESS_MODE_DISABLED
	if _model != null:
		_model.visible = false
	_update_personnel_controls()
	for entry: Dictionary in _person_visuals.values():
		(entry.model as Node3D).hide()
		(entry.marker as Node3D).hide()
	_host.release_focus()
	_host.focus_mode = Control.FOCUS_NONE
	_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_node("ExplorationHelp").visible = false
	if _drone_helper != null:
		_drone_helper.call("set_operating_visual", false)
	set_process(true)
	set_physics_process(false)
	set_process_unhandled_key_input(false)
	_focus_preview_pad(craft_id)
	_view.call("_request_viewport_redraw")
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func set_transport_snapshot(snapshot: Dictionary) -> void:
	if not _initialized:
		_map_path = CAMPAIGN_MAP_PATH if String(snapshot.get("mode", "")) == "campaign" else MAP_PATH
	# Presentation cache only. Actual membership, pad occupancy and phase arrive
	# from the runtime adapter; this scene never creates or moves a real craft.
	_refuel_service_available = not Dictionary(snapshot.get("supply", {})).is_empty()
	var economy: Dictionary = snapshot.get("skirmish_economy", {})
	if not economy.is_empty():
		_refuel_service_available = int(economy.infrastructure.get("workshop", 0)) > 0 and not Array(snapshot.get("crafts", [])).is_empty()
	for terminal in _terminals:
		if String(terminal.get("id", "")) == "refuel":
			terminal["enabled"] = _refuel_service_available
			if not economy.is_empty(): terminal["title"] = "Auftanken"
	var crafts: Array = Array(snapshot.get("crafts", [])).duplicate(true)
	var shuttle: Dictionary = Dictionary(snapshot.get("space_travel", {})).get("service_shuttle_home", {})
	if String(shuttle.get("phase", "")) in ["inbound", "landed", "departing"] and not String(shuttle.get("craft_id", "")).is_empty():
		crafts.append({"craft_id":String(shuttle.craft_id),"landing_pad_id":String(shuttle.get("landing_pad_id", "")),"craft_type":"dropship","model_id":"cutlass","display_name":"Stationsshuttle","location_id":"homebase","visible_on_pad":true,"service_only":true,"pad_visual":Dictionary(shuttle.get("pad_visual", {})).duplicate(true)})
	var signature: String = JSON.stringify(crafts, "", true)
	if signature == _transport_signature:
		return
	_transport_signature = signature
	_transport_projection = crafts
	if _initialized:
		_update_craft_projection()


func focus_craft_pad(craft_id: String) -> bool:
	if not _initialized or not _craft_visuals.has(craft_id):
		return false
	var entry: Dictionary = _craft_visuals[craft_id]
	var pad: Dictionary = _pad_definition(String(entry.landing_pad_id))
	if pad.is_empty():
		return false
	_focused_craft_id = craft_id
	if _pad_preview: _view.set("_camera_size",8.5)
	_view.call("focus_world_position", _world_at_grid(pad.grid))
	_view.call("_request_viewport_redraw")
	if _pad_preview:
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	return true


func _focus_preview_pad(craft_id: String) -> void:
	if _preview_pad_id.is_empty():
		focus_craft_pad(craft_id)
		return
	var pad := _pad_definition(_preview_pad_id)
	if pad.is_empty(): return
	_focused_craft_id = craft_id
	_view.set("_camera_size", 8.5)
	_view.call("focus_world_position", _world_at_grid(pad.grid))
	_view.call("_request_viewport_redraw")


func _pad_definition(pad_id: String) -> Dictionary:
	for pad in Array(_layout.get("landing_pads", [])):
		if String(pad.get("id", "")) == pad_id:
			return Dictionary(pad)
	return {}


func _update_craft_projection() -> void:
	if _authored_stage == null:
		return
	_sync_capacity_visuals(_authored_stage)
	var present: Dictionary = {}
	var occupied_pads: Dictionary = {}
	for craft in _transport_projection:
		var craft_id: String = String(craft.get("craft_id", ""))
		var pad_id: String = String(craft.get("landing_pad_id", ""))
		var pad: Dictionary = _pad_definition(pad_id)
		if craft_id.is_empty() or pad.is_empty() or (Dictionary(craft.get("pad_visual",{})).is_empty() and (not bool(craft.get("visible_on_pad", false)) or String(craft.get("location_id", "")) != "homebase")) or occupied_pads.has(pad_id):
			continue
		present[craft_id] = true
		occupied_pads[pad_id] = craft_id
		var identity: Dictionary = SHIP_VISUALS.get_ui_identity(craft)
		var model_path: String = String(identity.get("model_path", ""))
		if _craft_visuals.has(craft_id):
			var previous: Dictionary = _craft_visuals[craft_id]
			if String(previous.model_path) == model_path and String(previous.landing_pad_id) == pad_id:
				_apply_pad_flight_display(previous,craft)
				continue
			(previous.node as Node3D).queue_free()
		var owner := Node3D.new()
		owner.name = "ActualCraft_" + craft_id.validate_node_name()
		owner.set_meta("craft_id", craft_id)
		owner.set_meta("landing_pad_id", pad_id)
		owner.position = _plane_position(pad.plane)
		_authored_stage.add_child(owner)
		if not model_path.is_empty() and ResourceLoader.exists(model_path):
			var model: Node3D = _load_visual({"id": craft_id, "path": model_path, "scale": SHIP_VISUALS.home_ground_scale(identity), "source_status": "real craft projected at assigned runtime pad"})
			if model != null:
				owner.add_child(model)
				model.rotation_degrees.y = float(identity.get("root_rotation_y_degrees", 0.0))
				if String(identity.get("asset_id",""))=="cutlass_01" or String(identity.get("model_id","")).contains("cutlass") or model_path.to_lower().contains("cutlass"):
					var exhaust: Node3D=FLIGHT_VISUAL_SCRIPT.new(); exhaust.name="ReadOnlyFlightVisual"; model.add_child(exhaust); exhaust.configure_cutlass_ref03()
		# O8: Schiffsschild im Rahmenstil: SURFACE_1-Schild mit LINE-Rand, Anzeigename in FONT_16 (ohne technische Kennung);
		# gezeichnet in einem kleinen Viewport und als Sprite ueber das Schiff gestellt (kein Text mit Kontur ueber dem Modell).
		var sign_text: String = SHIP_VISUALS.get_ui_display_name(craft)
		var sign_view := SubViewport.new()
		sign_view.name = "ShipSignView"
		sign_view.transparent_bg = true
		sign_view.disable_3d = true
		sign_view.size = Vector2i(220, 36)
		# Review HB6: das Schild aendert sich nicht; einmal zeichnen (ein neuer Name baut die Schiffe neu).
		sign_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		var sign_panel := PanelContainer.new()
		sign_panel.add_theme_stylebox_override("panel", load("res://scripts/ui/tactical_ui_theme.gd").new_box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_12, UiTokens.SPACE_4, UiTokens.SPACE_12, UiTokens.SPACE_4)))
		sign_view.add_child(sign_panel)
		sign_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var sign_label := Label.new()
		sign_label.text = sign_text
		sign_label.add_theme_font_size_override("font_size", UiTokens.FONT_16)
		sign_label.add_theme_color_override("font_color", UiTokens.TEXT)
		sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sign_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sign_panel.add_child(sign_label)
		owner.add_child(sign_view)
		_ship_sign_views.append(sign_view)
		var label := Sprite3D.new()
		label.name = "ShipSign"
		label.texture = sign_view.get_texture()
		label.pixel_size = 0.0065
		label.position = Vector3(0.0, 1.65, 0.0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.shaded = false
		label.set_meta("sign_text", sign_text)
		owner.add_child(label)
		_craft_visuals[craft_id] = {"node": owner, "landing_pad_id": pad_id, "model_path": model_path}
		_apply_pad_flight_display(_craft_visuals[craft_id],craft)
	for craft_id in _craft_visuals.keys():
		if not present.has(craft_id):
			# D2: Ein zum Abheben vorgemerktes Schiff wird nicht abgeraeumt, sondern fuer die Abhebe-Darstellung behalten.
			if craft_id == _liftoff_armed:
				_liftoff_held[craft_id] = _craft_visuals[craft_id]
			else:
				(_craft_visuals[craft_id].node as Node3D).queue_free()
			_craft_visuals.erase(craft_id)
	if not _craft_visuals.has(_focused_craft_id):
		_focused_craft_id = ""
	_view.call("_request_viewport_redraw")
	if _pad_preview:
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host = SubViewportContainer.new()
	_host.name = "BaseWorldViewport"
	_host.stretch = true
	_host.mouse_filter = Control.MOUSE_FILTER_STOP
	_host.focus_mode = Control.FOCUS_ALL
	add_child(_host)
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_host.gui_input.connect(_on_world_gui_input)
	_host.focus_exited.connect(_clear_keyboard_input)
	_viewport = SubViewport.new()
	_viewport.name = "BaseWorld"
	_viewport.own_world_3d = true
	_viewport.world_2d = World2D.new()
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_host.add_child(_viewport)
	_build_overlay()
	visibility_changed.connect(_on_visibility_changed)
	set_active(_active)


func set_active(active: bool) -> void:
	# D2: Waehrend das Schiff abhebt, bleibt die Basis stehen (die Oberflaeche wechselt schon zur Raumansicht); danach wird sie nachgeholt.
	if not active and (is_liftoff_running() or not _liftoff_armed.is_empty()):
		_liftoff_deactivate_after = true
		return
	_liftoff_deactivate_after = false
	var was_preview: bool = _pad_preview
	_pad_preview = false
	_active = active
	if not active: _move_armed = false
	if not is_node_ready():
		return
	visible = active
	if _screen_labels_host!=null: _screen_labels_host.visible=active
	if active and not _initialized:
		_initialize_runtime()
	if active and was_preview and _view != null:
		_view.set("_camera_size", 26.0)
		_view.call("focus_world_position", _world_at_grid([68,52]))
	if _runtime != null:
		_runtime.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
		if _personnel_runtime() == null:
			_sim.set_physics_process(active)
		if _model != null:
			_model.visible = true
	_host.focus_mode = Control.FOCUS_ALL
	_host.mouse_filter = Control.MOUSE_FILTER_STOP
	# O5b: die Tastenhilfe steht im Tooltip des "?" der Kopfzeile; das kleine "?" bleibt als Knoten (unsichtbar).
	get_node("ExplorationHelp").visible = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if active:
		var live_signs: Array[SubViewport] = []
		for sign_view: Variant in _ship_sign_views:
			if is_instance_valid(sign_view):
				(sign_view as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
				live_signs.append(sign_view)
		_ship_sign_views = live_signs
	if _drone_helper != null:
		_drone_helper.call("set_operating_visual", active)
	if not active:
		_camera_dragging = false
		_clear_base_context()
		_clear_keyboard_input()
		if _sim != null and _personnel_runtime() == null:
			_sim.call("clear_queues")
	set_process(active)
	set_physics_process(active)
	set_process_unhandled_key_input(active)
	if active:
		_host.grab_focus()
		_update_nearby_terminal()


func _on_visibility_changed() -> void:
	if _active and not is_visible_in_tree():
		set_active(false)


func _initialize_runtime() -> void:
	var personnel: Node = _personnel_runtime()
	var personnel_snapshot: Dictionary = personnel.call("get_snapshot") if personnel != null else {}
	_layout = Dictionary(personnel_snapshot["layout"]).duplicate(true) if personnel_snapshot.has("layout") else BASE_NAV.layout(_map_path)
	_map_data = MAP_SCRIPT.load_from_file(_map_path)
	if _map_path == CAMPAIGN_MAP_PATH:
		preload("res://scripts/terrain/homebase_rock_rules.gd").apply_coarse(_map_data)
	# The campaign owner already loaded its fine movement map. The view only
	# needs coarse render extents and borrows that owner's registry below.
	_navigation_data = BASE_NAV.load_map(_map_path) if personnel == null else _map_data
	_runtime = Node.new()
	_runtime.name = "HomebaseRuntime"
	# Manuelle Pause: die Basisansicht bleibt fuer Kamera und Menues bedienbar, ihr Laufzeitteil steht (MANUELLE_PAUSE_2026_12_01).
	_runtime.add_to_group("world_pause_world")
	_viewport.add_child(_runtime)
	if personnel != null:
		_terrain = personnel.call("get_terrain_registry")
		_units = personnel.call("get_unit_registry")
		_sim = personnel.call("get_simulation_root")
	else:
		_terrain = TERRAIN_SCRIPT.new()
		_terrain.name = "TerrainRegistry"
		_runtime.add_child(_terrain)
		var tile_size: Dictionary = _navigation_data.get_tile_size()
		_terrain.call("configure_iso_grid", _navigation_data.get_grid_origin(), tile_size["half_width"], tile_size["half_height"], _navigation_data.get_grid_topology())
	var first: bool = true
	for tile in _navigation_data.get_tiles():
		if personnel == null:
			_terrain.call("register_tile", tile)
		if first:
			_map_bounds = Rect2(tile.world_position, Vector2.ZERO)
			first = false
		else:
			_map_bounds = _map_bounds.expand(tile.world_position)
	if personnel == null:
		_navigation_graph = BASE_NAV.new()
		_navigation_graph.call("configure_graph", _terrain)
		_units = UNITS_SCRIPT.new()
		_units.name = "UnitRegistry"
		_runtime.add_child(_units)
		_sim = SIM_SCRIPT.new()
		_sim.name = "SimulationRoot"
		_sim.set("unit_registry_path", NodePath("../UnitRegistry"))
		_sim.set("terrain_registry_path", NodePath("../TerrainRegistry"))
		_runtime.add_child(_sim)
		_avatar = AVATAR_SCRIPT.new()
		_avatar.name = "CommanderAvatar"
		_runtime.add_child(_avatar)
		_avatar.position = _world_at_grid(_layout.get("avatar_spawn_grid", [7, 11]))
		_units.call("register_unit", AVATAR_SCRIPT.UNIT_ID, _avatar)
		_sim.call("register_known_unit", AVATAR_SCRIPT.UNIT_ID, _avatar)
	else:
		_camera_anchor = Node2D.new()
		_camera_anchor.name = "EmptyBaseCameraAnchor"
		_runtime.add_child(_camera_anchor)
		_camera_anchor.position = _world_at_grid(_layout.get("avatar_spawn_grid", [36, 40]))
		_avatar = _camera_anchor
		var people: Array = personnel.call("get_snapshot").get("units", [])
		# O5b: Start ohne Auswahl (E1a, Band weg); die Kamera schaut auf die erste Person.
		if not people.is_empty():
			_avatar = personnel.call("get_actor", String(people[0].unit_id))
	_view = VIEW_SCRIPT.new()
	_view.name = "Primary3DView"
	_runtime.add_child(_view)
	_view.call("set_frontier_art_enabled", true)
	_view.call("set_homebase_visuals_enabled", true)
	_view.call("set_hex_grid_visible", true)
	_view.call("set_authoring_markers_visible",false)
	_view.call("configure_from_map", _map_data)
	var points_base := not Dictionary(_layout.get("paid_infrastructure", {})).is_empty()
	# O5b (E1a): Basisstart etwas weiter heraus, damit Landeplatz und Gebaeude ganz im Bild sind (vorher 16).
	_view.set("_camera_size", 26.0 if points_base else 22.0)
	_view.set("_camera_yaw_degrees", 24.0)
	_view.set("_camera_pitch_degrees", VIEW_SCRIPT.DEFAULT_CAMERA_PITCH_DEGREES)
	_view.call("focus_world_position", _world_at_grid([68, 52]) if points_base else _avatar.position)
	var world: Node3D = _view.get_node("ViewportContainer/SubViewport/WorldRoot") as Node3D
	var stage := Node3D.new()
	_authored_stage = stage
	stage.name = "HomebaseAuthoredVisuals"
	world.add_child(stage)
	for asset_variant in Array(_layout.get("assets", [])):
		var asset: Dictionary = Dictionary(asset_variant)
		# Historical authored prop remains in source data for traceability, but
		# only real craft definitions may instantiate a ship on an occupied pad.
		if String(asset.get("id", "")) == "cutlass_01":
			continue
		# Ersetztes Bestandsgebaeude: Modell und Einrichtung werden gar nicht geladen (kein unsichtbarer Knoten).
		if String(asset.get("id", "")) in _replaced_asset_ids:
			continue
		var visual: Node3D = _load_visual(asset)
		if visual != null:
			stage.add_child(visual)
			visual.position = _plane_position(asset.get("plane", [0.0, 0.0]))
			visual.visible = bool(asset.get("built", true))
			_asset_visual_nodes[String(asset.id)] = visual
			if String(asset.get("id", "")) in ["habitat_cutaway_01", "freihafen_hall_01"]:
				# Furnished cutaway sources are the user's base target. Navigation
				# remains in MapData; source meshes are never replaced or rewritten.
				var id: String = String(asset.id)
				_structure_visual_nodes[id] = visual
				_structure_visual_records[id] = {"source_path": String(asset.path), "actual_sha256": String(_asset_sources.back().get("actual_sha256", "")), "route": String(asset.get("visual_route", "original_furnished_cutaway_glb")), "original_path": String(asset.get("original_path", asset.path))}
	_build_landing_pads(stage)
	_build_ground_apron(stage)
	_structure_models = STRUCTURE_MODELS_SCRIPT.new()
	stage.add_child(_structure_models)
	_structure_models.call("build", _layout, _asset_visual_nodes)
	var paths := preload("res://scripts/terrain/frontier_art_dressing.gd").new()
	paths.name = "HomebaseBuiltPaths"
	stage.add_child(paths)
	paths.build_homebase_paths(_layout, _view.get("_frontier_art_profile"))
	_sync_capacity_visuals(stage)
	# Natural authored geology replaces the former decorative block fence.
	# Modellgroessen-Vertrag: Kommandant ist dieselbe aktuelle Tripo-Figur wie das Personal (Figurenkatalog);
	# avatar_visual der Karte (alter citizens_pass02-Operator) nur noch als gemeldeter Rueckfall.
	_model = null
	if personnel == null:
		_model = FIGURE_BUILDER.build_figure(COMMANDER_ARMOR_ID, true)
		if _model != null:
			_player = FIGURE_BUILDER.figure_player(_model)
			_idle_clip = String(_model.get_meta("figure_idle_clip", ""))
			_walk_clip = String(_model.get_meta("figure_walk_clip", ""))
		else:
			push_warning("Kommandant: Figurenkatalog liefert keine Figur, alter avatar_visual als Rueckfall")
			_model = _load_visual(Dictionary(_layout.get("avatar_visual", {})))
	if _model != null and _player != null:
		_model.name = "CommanderVisual"
		stage.add_child(_model)
		if not _idle_clip.is_empty():
			_player.play(_idle_clip)
	elif _model != null:
		_model.name = "CommanderVisual"
		stage.add_child(_model)
		var players: Array[Node] = _model.find_children("*", "AnimationPlayer", true, false)
		_player = players[0] as AnimationPlayer if not players.is_empty() else null
		if _player != null:
			for clip in _player.get_animation_list():
				if String(clip).to_lower().ends_with("idle"):
					_idle_clip = String(clip)
				if String(clip).to_lower().ends_with("walk"):
					_walk_clip = String(clip)
			if not _idle_clip.is_empty():
				_player.play(_idle_clip)
	_build_terminals(stage)
	_build_service_drone(stage)
	# These stored blockers are the footprints of the authored scene above.
	# Register its visual ownership so generic missing-asset boxes do not draw
	# through the real buildings and parked ship. Navigation facts stay intact.
	var footprint_visuals: Dictionary = {}
	for tile in _map_data.get_tiles():
		if not bool(tile.walkable) and String(tile.object_type_id).is_empty():
			footprint_visuals[Vector2i(tile.grid_position)] = stage
	_view.call("set_external_terrain_object_visuals", footprint_visuals)
	_previous_position = _avatar.position
	_initialized = true
	if personnel != null:
		_build_personnel_visuals(stage)
		_build_personnel_controls()
	_update_craft_projection()
	_update_avatar_visual()


func _load_visual(source: Dictionary) -> Node3D:
	var path: String = String(source.get("path", ""))
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var visual: Node3D = scene.instantiate() as Node3D
	visual.scale = Vector3.ONE * float(source.get("scale", 1.0))
	var fact: Dictionary = source.duplicate(true)
	fact["actual_sha256"] = FileAccess.get_sha256(path)
	_asset_sources.append(fact)
	return visual


func _world_at_grid(raw_grid: Variant) -> Vector2:
	var grid: Array = Array(raw_grid)
	return _terrain.call("grid_to_world", Vector2i(int(grid[0]), int(grid[1])))


func _standing_y(plane: Vector3) -> float:
	var module_geometry := preload("res://scripts/meta/modular_base_geometry.gd")
	var relative := Vector2(plane.x, plane.z) - module_geometry.ORIGIN
	var cell := Vector2i(roundi(relative.x / module_geometry.ROOM_SIZE), roundi(relative.y / module_geometry.ROOM_SIZE))
	if _modular_floor_cells.has(cell):
		var local := (relative - Vector2(cell) * module_geometry.ROOM_SIZE).abs()
		if local.x <= module_geometry.HALF_ROOM and local.y <= module_geometry.HALF_ROOM:
			return preload("res://scripts/meta/modular_base_room_visual.gd").FLOOR_SKIN
	for housing: Dictionary in Array(_layout.get("campaign_housing", [])):
		var delta: Array = housing.get("nav_delta", [])
		if delta.size() != 2: continue
		var offset: Vector3 = BASE_NAV.plane_at_grid(Vector2i(int(delta[0]), int(delta[1])))
		if Rect2(10.6 + offset.x, 4.10 + offset.z, 3.8, 3.92).has_point(Vector2(plane.x, plane.z)): return 0.165
	var infrastructure: Dictionary = _layout.get("paid_infrastructure", {})
	if not infrastructure.is_empty():
		if int(infrastructure.get("habitat", 0)) == 0 and plane.x < 20.0: return 0.0
		if int(infrastructure.get("workshop", 0)) == 0 and plane.x >= 20.0: return 0.0
	return BASE_NAV.standing_y(plane)


func _visual_bounds(visual: Node3D) -> AABB:
	var bounds := AABB()
	var first: bool = true
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var current: AABB = mesh.global_transform * mesh.get_aabb()
		bounds = current if first else bounds.merge(current)
		first = false
	return bounds


func _plane_position(raw_plane: Variant) -> Vector3:
	var plane: Array = Array(raw_plane)
	return Vector3(float(plane[0]), 0.0, float(plane[1]))


func request_walk_to(world_position: Vector2) -> bool:
	if _pad_preview or not _active or not _initialized or not is_visible_in_tree():
		return false
	if _personnel_runtime() != null:
		var result: Dictionary = _personnel_action("base_move", {"target_position": world_position})
		if bool(result.get("ok", false)):
			_movement_command_count += 1
		return bool(result.get("ok", false))
	var grid: Vector2i = _terrain.call("world_to_grid", world_position)
	if not bool(_terrain.call("is_walkable", grid)):
		return false
	var target: Vector2 = _terrain.call("grid_to_world", grid)
	var path: Array = _navigation_graph.call("find_world_path", _avatar.position, target)
	if path.is_empty():
		return false
	_command_sequence += 1
	_sim.call("enqueue_command", {
		"type": "move_to_position", "unit_id": AVATAR_SCRIPT.UNIT_ID,
		"target_position": target, "path": path,
		"navigation_path_terrain_revision": _terrain.call("get_revision"),
		"command_token": "homebase_walk_%d" % _command_sequence,
		"requeue_until_target": true,
	})
	_movement_command_count += 1
	return true


func request_terminal(id: String) -> bool:
	if _pad_preview or not _active or not _initialized or not is_visible_in_tree():
		return false
	if _personnel_runtime() != null:
		return bool(_personnel_action("base_terminal", {"terminal_id": id}).get("ok", false))
	for terminal in _terminals:
		if String(terminal["id"]) == id and bool(terminal.get("enabled", true)) and _terminal_distance(terminal) <= INTERACTION_RADIUS:
			_stop_avatar()
			terminal_open_requested.emit(id)
			return true
	return false


func _stop_avatar() -> void:
	if _sim == null:
		return
	if _personnel_runtime() != null:
		_personnel_action("base_cancel")
		return
	_command_sequence += 1
	_sim.call("enqueue_command", {"type": "hold_position", "unit_id": AVATAR_SCRIPT.UNIT_ID, "command_token": "homebase_hold_%d" % _command_sequence})


func _on_world_gui_input(event: InputEvent) -> void:
	if not _active or not _initialized:
		return
	if event is InputEventMouseButton and event.pressed:
		_host.grab_focus()
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			_camera_dragging = true
			_camera_drag_last = _host.get_global_transform_with_canvas() * event.position
			_manual_camera = true
			_host.accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_move_armed = false
			var context := get_base_world_context(event.position)
			if not context.is_empty():
				activate_base_world_context(event.position)
				_host.accept_event()
				return
			var local: Vector2 = event.position * Vector2(_viewport.size) / _host.size.max(Vector2.ONE)
			var target: Variant = _view.call("screen_to_world_plane_position", local)
			if typeof(target) == TYPE_VECTOR2:
				var plane: Vector3 = _view.call("_world_to_3d_position", Vector2(target), 0.0)
				target = _view.call("screen_to_world_plane_position", local, _standing_y(plane))
				request_walk_to(Vector2(target))
			_host.accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_manual_camera = true
			_view.call("zoom_camera_at_screen_position", 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0, event.position * Vector2(_viewport.size) / _host.size.max(Vector2.ONE))
			_host.accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if _move_armed:
				_move_armed = false
				var local: Vector2 = event.position * Vector2(_viewport.size) / _host.size.max(Vector2.ONE)
				var target: Variant = _view.call("screen_to_world_plane_position", local)
				if typeof(target) == TYPE_VECTOR2:
					var plane: Vector3 = _view.call("_world_to_3d_position", Vector2(target), 0.0)
					target = _view.call("screen_to_world_plane_position", local, _standing_y(plane))
					request_walk_to(Vector2(target))
				_host.accept_event()
				return
			if _select_person_at(event.position):
				if event.double_click: _personnel_action("details")
				_host.accept_event()
				return
			var context := get_base_world_context(event.position)
			if not context.is_empty() and context.kind=="ship":
				select_world_craft(String(context.id))
				_host.accept_event()
				return
			clear_world_selection()
			_host.accept_event()
			return


func _unhandled_key_input(event: InputEvent) -> void:
	if not _active or not _initialized or not event is InputEventKey:
		return
	var key: Key = event.physical_keycode
	# Gehen mit WASD nur, wenn das Basisbild den Fokus hat; E (Konsole) wirkt unabhaengig vom Fokus,
	# damit es auch nach einem Klick auf einen Leistenknopf (Bauen, Lager, ...) wirkt. Esc gehoert dem Spielmenue (siehe _input).
	if key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		if not _host.has_focus():
			return
		_keys[key] = event.pressed
		get_viewport().set_input_as_handled()
	elif event.pressed and not event.echo and key == KEY_E:
		request_terminal(_nearby_terminal)
		get_viewport().set_input_as_handled()


func _escape_belongs_to_base() -> bool:
	var menu: Node = get_node_or_null("/root/GlobalEscapeMenu")
	if menu != null and menu.has_method("is_overlay_open") and bool(menu.call("is_overlay_open")):
		return false
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	return not (focus_owner is LineEdit or focus_owner is TextEdit)


func _physics_process(delta: float) -> void:
	if not _active or not _initialized:
		return
	if get_tree().paused:
		# Manuelle Pause: kein Laufen per Tastatur; nach dem Fortsetzen gilt wieder, was gedrueckt ist.
		_move_cadence = 0.0
		return
	var direction := Vector2(float(bool(_keys.get(KEY_D, false))) - float(bool(_keys.get(KEY_A, false))), float(bool(_keys.get(KEY_S, false))) - float(bool(_keys.get(KEY_W, false))))
	if direction.is_zero_approx() or not _host.has_focus():
		if _keyboard_move:
			_stop_avatar()
		_keyboard_move = false
		_move_cadence = 0.0
		return
	_keyboard_move = true
	_move_cadence -= delta
	if _move_cadence > 0.0:
		return
	_move_cadence = 0.16
	var yaw: float = deg_to_rad(float(_view.call("get_camera_yaw_degrees")))
	var plane_direction: Vector2 = Vector2(cos(yaw), -sin(yaw)) * direction.normalized().x + Vector2(sin(yaw), cos(yaw)) * direction.normalized().y
	var origin_3d: Vector3 = _view.call("_world_to_3d_position", _avatar.position, 0.0)
	var target: Vector2 = _view.call("_position_3d_to_world", origin_3d + Vector3(plane_direction.x, 0.0, plane_direction.y) * 1.4)
	request_walk_to(target)


func _clear_keyboard_input(stop_legacy_movement: bool = true) -> void:
	_keys.clear()
	# The campaign owner keeps accepted movement running while its view is
	# hidden. Clearing local input must not emit a gameplay cancel command.
	if stop_legacy_movement and _keyboard_move and _personnel_runtime() == null:
		_stop_avatar()
	_keyboard_move = false


func _process(delta: float) -> void:
	if not _active or not _initialized: return
	# Manuelle Pause: Abhebe-/Landeeffekte der Pads, Abflug und Laufanimation stehen mit der Welt.
	var world_running: bool = not get_tree().paused
	if world_running:
		_advance_pad_flight_effects(delta)
		_advance_liftoff(delta)
	if _pad_preview:
		# D1: Auch in der Flugdeck-Vorschau sieht man, wie Besatzung und Pilot zum Schiff gehen (und dort verschwinden).
		if world_running:
			_advance_preview_figures(delta)
		_preview_people_elapsed -= delta
		if _personnel_runtime() != null and _preview_people_elapsed <= 0.0:
			_preview_people_elapsed = 0.05
			_refresh_boarding_ids()
			if not _boarding_ids.is_empty() or _preview_had_boarders:
				_preview_had_boarders = not _boarding_ids.is_empty()
				_update_personnel_visuals()
				_view.call("_request_viewport_redraw", true, 300)
				_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		return
	_context_elapsed += delta
	if _context_elapsed >= .1:
		_context_elapsed = 0.0
		_refresh_base_context()
		_refresh_screen_world_labels()
	_update_avatar_visual()
	_personnel_ui_elapsed -= delta
	if _personnel_runtime() != null and _personnel_ui_elapsed <= 0.0:
		_personnel_ui_elapsed = 0.2
		_update_personnel_controls()
	_update_nearby_terminal()
	if _drone_helper != null and bool(_drone_helper.call("advance_visual", delta)):
		_view.call("_request_viewport_redraw")


## D5: In der Flugdeck-Vorschau ist _runtime abgeschaltet (PROCESS_MODE_DISABLED), die Player der Figuren stuenden still;
## wer sichtbar ist, bekommt den Takt von Hand (Gehen zum Schiff soll Beine bewegen, nicht gleiten).
func _advance_preview_figures(delta: float) -> void:
	for id in _person_visuals.keys():
		var entry: Dictionary = _person_visuals[id]
		var player: AnimationPlayer = entry.get("player") as AnimationPlayer
		if player != null and bool(entry.get("figure", false)) and (entry.model as Node3D).visible and not player.can_process():
			player.advance(delta)


func _update_avatar_visual() -> void:
	if _personnel_runtime() != null:
		_update_personnel_visuals()
		return
	if _model == null:
		return
	var position_3d: Vector3 = _view.call("_world_to_surface_3d_position", _avatar.position, 0.006)
	position_3d.y += _pad_deck_lift_at(position_3d)
	var displacement: Vector3 = position_3d - _model.position
	var moving: bool = _avatar.position.distance_squared_to(_previous_position) > 0.00001
	_model.position = position_3d
	if moving:
		_focused_craft_id = ""
		_model.rotation.y = atan2(displacement.x, displacement.z)
		if not _manual_camera: _view.call("focus_world_position", _avatar.position)
	if moving != _walking and _player != null:
		var clip: String = _walk_clip if moving else _idle_clip
		if not clip.is_empty():
			_player.play(clip, 0.15)
	_walking = moving
	_previous_position = _avatar.position
	_view.call("_request_viewport_redraw")


func _build_terminals(stage: Node3D) -> void:
	for raw_terminal in Array(_layout.get("terminals", [])):
		var terminal: Dictionary = Dictionary(raw_terminal).duplicate(true)
		if String(terminal.get("id", "")) == "flightdeck": terminal["title"] = "Flugdeck"
		if String(terminal.get("id", "")) == "refuel":
			terminal["enabled"] = _refuel_service_available
			if not Dictionary(_layout.get("paid_infrastructure", {})).is_empty(): terminal["title"] = "Auftanken"
		terminal["world_position"] = _world_at_grid(terminal["grid"])
		_terminals.append(terminal)
		var position_3d: Vector3 = _view.call("_world_to_surface_3d_position", terminal["world_position"], 0.0)
		# The furnished rooms already have desks and monitors. Mark their usable
		# approach points instead of intersecting them with extra console boxes.
		var label := Label3D.new()
		label.text = String(terminal["title"])
		label.font_size = 32
		label.pixel_size = 0.004
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = UiTokens.TEXT
		label.position = position_3d + Vector3(0.0, 0.95, 0.0)
		label.visible = bool(terminal.get("enabled", true))
		stage.add_child(label)
		_terminal_labels[String(terminal["id"])] = label


func _build_authored_interiors(stage: Node3D) -> void:
	# Read authoring facts only: this builder never mutates a terrain tile.
	for raw_room in Array(_layout.get("interiors", [])):
		var room: Dictionary = Dictionary(raw_room)
		var owner := Node3D.new()
		owner.name = "Cutaway_" + String(room["id"])
		owner.set_meta("visual_status", String(room.get("visual_status", "candidate")))
		stage.add_child(owner)
		for raw_floor in Array(room.get("floor_grids", [])):
			var point: Vector3 = _view.call("_world_to_3d_position", _world_at_grid(raw_floor), 0.0)
			_hex_column(owner, point, 0.025, UiTokens.MAP_BASE_FLOOR, -0.025)
		for raw_wall in Array(room.get("wall_grids", [])):
			var point: Vector3 = _view.call("_world_to_3d_position", _world_at_grid(raw_wall), 0.0)
			_hex_column(owner, point, 1.35, UiTokens.MAP_BASE_WALL, 0.0)
			_hex_column(owner, point, 0.10, UiTokens.MAP_BASE_TRIM, 1.35)
			_cutaway_wall_visual_count += 1
		var door: Vector3 = _view.call("_world_to_3d_position", _world_at_grid(room["door_grid"]), 0.0)
		_box(owner, Vector3(1.12, 0.16, 0.18), door + Vector3(0.0, 1.53, 0.0), UiTokens.MAP_BASE_TRIM)
		for side in [-1.0, 1.0]:
			_box(owner, Vector3(0.10, 1.52, 0.18), door + Vector3(side * 0.54, 0.76, 0.0), UiTokens.MAP_BASE_TRIM)


func _hex_column(parent: Node3D, point: Vector3, height: float, color: Color, bottom: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 1
	mesh.top_radius = 0.58
	mesh.bottom_radius = 0.58
	mesh.height = height
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	visual.material_override = material
	visual.position = point + Vector3(0.0, bottom + height * 0.5, 0.0)
	parent.add_child(visual)


func _build_landing_pads(stage: Node3D) -> void:
	for raw_pad in Array(_layout.get("landing_pads", [])):
		var pad: Dictionary = Dictionary(raw_pad)
		var visual: Node3D = PAD_SCRIPT.new()
		visual.name = String(pad["id"])
		visual.set_meta("landing_pad_id", String(pad["id"]))
		stage.add_child(visual)
		var center: Array = Array(pad["plane"])
		var pad_size: Array = Array(pad["size"])
		visual.call("build", Vector2(float(center[0]), float(center[1])), Vector2(float(pad_size[0]), float(pad_size[1])), String(pad["designation"]) if bool(pad.get("built",true)) else "BAUPLATZ · PAD 02")
		_apply_pad_deck_height(visual, pad)


## Display only: built pads are low raised decks (same height as on mission maps).
## Unbuilt building sites keep the old sunken look. Pad plane/size/nav stay untouched.
func _apply_pad_deck_height(visual: Node3D, pad: Dictionary) -> void:
	var built: bool = bool(pad.get("built", true))
	visual.scale.y = PAD_DECK_TOP / PAD_SCRIPT.DECK_HEIGHT if built else 0.15
	visual.position.y = float(pad.get("surface_y", 0.0)) + (0.0 if built else 0.012 - PAD_SCRIPT.DECK_HEIGHT)
	if built:
		visual.call("use_raised_deck_shadows")


## Visual lift for anything standing on a built pad deck (0.0 elsewhere).
func _pad_deck_lift_at(plane: Vector3) -> float:
	for pad: Dictionary in Array(_layout.get("landing_pads", [])):
		if not bool(pad.get("built", true)): continue
		var center: Array = Array(pad.plane)
		var extent: Array = Array(pad.size)
		var size := Vector2(float(extent[0]), float(extent[1]))
		if Rect2(Vector2(float(center[0]), float(center[1])) - size * 0.5, size).has_point(Vector2(plane.x, plane.z)): return PAD_DECK_TOP
	return 0.0


## Karten-Grundflaeche 05.12.: Die Basiskarte ist als axiales Parallelogramm gespeichert; ihre Seitenkante folgt der
## r-Achse (60 Grad) statt der Gebaeudeachse. Eine flache Bodenschuerze in Gebaeuderichtung (Welt x/z) liegt knapp unter
## den Hexkappen und reicht bis weit hinter den Bildrand. So endet der Boden nicht mehr an der schraegen Kante.
## Reine Darstellung: keine Kollision, keine Felder, Navigation und Auswahl lesen weiter die Kartendaten.
const GROUND_APRON_MARGIN_CELLS: float = 320.0
const GROUND_APRON_DROP: float = 0.04

func _build_ground_apron(stage: Node3D) -> void:
	var profile: RefCounted = _view.get("_frontier_art_profile")
	if profile == null or _map_data == null:
		return
	var low := Vector3(INF, 0.0, INF)
	var high := Vector3(-INF, 0.0, -INF)
	for tile in _map_data.get_tiles():
		var point: Vector3 = _view.call("_world_to_3d_position", tile.world_position, 0.0)
		low = Vector3(minf(low.x, point.x), 0.0, minf(low.z, point.z))
		high = Vector3(maxf(high.x, point.x), 0.0, maxf(high.z, point.z))
	if not is_finite(low.x):
		return
	var cell: float = float(_view.call("_get_3d_cell_size"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(high.x - low.x, high.z - low.z) + Vector2.ONE * (2.0 * GROUND_APRON_MARGIN_CELLS * cell)
	var apron := MeshInstance3D.new()
	apron.name = "HomebaseGroundApron"
	apron.mesh = plane
	# Eigenes Material: gleicher Bodenshader und dieselben Kacheln, aber ohne Oberflaechenmaske (reiner Sand).
	var material: ShaderMaterial = (profile.call("surface_material_for", "sand") as ShaderMaterial).duplicate()
	material.set_shader_parameter("surface_mask_neutral", true)
	FrontierArtProfile.register_ground_material(material)
	apron.material_override = material
	apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	apron.position = Vector3((low.x + high.x) * 0.5, -GROUND_APRON_DROP * cell, (low.z + high.z) * 0.5)
	stage.add_child(apron)


func _build_boundary_rocks(stage: Node3D) -> void:
	var size_value: Vector2i = _map_data.get_grid_size()
	for tile in _map_data.get_tiles():
		var grid: Vector2i = tile.grid_position
		if grid.x != 0 and grid.y != 0 and grid.x != size_value.x - 1 and grid.y != size_value.y - 1:
			continue
		var point: Vector3 = _view.call("_world_to_3d_position", tile.world_position, 0.0)
		_hex_column(stage, point, 0.45 + float(posmod(grid.x + grid.y, 3)) * 0.15, UiTokens.MAP_BASE_EDGE, 0.0)


func _terminal_distance(terminal: Dictionary) -> float:
	var avatar_plane: Vector3 = _view.call("_world_to_3d_position", _avatar.position, 0.0)
	var terminal_plane: Vector3 = _view.call("_world_to_3d_position", terminal["world_position"], 0.0)
	return avatar_plane.distance_to(terminal_plane)


func _update_nearby_terminal() -> void:
	var nearest: String = ""
	var distance_value: float = INTERACTION_RADIUS
	for terminal in _terminals:
		var distance_candidate: float = _terminal_distance(terminal)
		if bool(terminal.get("enabled", true)) and distance_candidate <= distance_value:
			distance_value = distance_candidate
			nearest = String(terminal["id"])
	if nearest == _nearby_terminal:
		return
	_nearby_terminal = nearest
	for id in _terminal_labels:
		(_terminal_labels[id] as Label3D).modulate = UiTokens.AMBER if String(id) == nearest else UiTokens.TEXT


func _build_service_drone(stage: Node3D) -> void:
	var drone_owner := Node3D.new()
	drone_owner.name = "AuthoredServiceDrone"
	drone_owner.position = _plane_position(Dictionary(_layout.get("service_drone", {})).get("plane", [17.1, 10.7]))
	stage.add_child(drone_owner)
	_drone_model = Node3D.new()
	_drone_model.name = "ServiceDroneVisual"
	_drone_model.position.y = 0.85
	drone_owner.add_child(_drone_model)
	_box(_drone_model, Vector3(0.38, 0.15, 0.28), Vector3.ZERO, UiTokens.MAP_DRONE_BODY)
	_box(_drone_model, Vector3(0.18, 0.05, 0.22), Vector3(0.0, 0.10, 0.0), UiTokens.MAP_DRONE_PLATE)
	_box(_drone_model, Vector3(0.09, 0.06, 0.025), Vector3(0.0, 0.0, 0.15), UiTokens.MAP_DRONE_LIGHT)
	_drone_helper = FLIGHT_VISUAL_SCRIPT.new()
	_drone_helper.name = "ReadOnlyDroneMotion"
	drone_owner.add_child(_drone_helper)
	var nozzles: Array[Vector3] = [Vector3(0.0, 0.76, 0.0)]
	_drone_helper.call("configure_service_drone", _drone_model, nozzles)
	_drone_helper.call("set_operating_visual", true)


func _box(parent: Node3D, size_value: Vector3, position_value: Vector3, color: Color) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size_value
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	visual.material_override = material
	visual.position = position_value
	parent.add_child(visual)
	return visual


func _layout_exploration_help() -> void:
	# Playtest L04/L01: "Konsole aufsuchen" sat completely underneath the full-width
	# command dock and could not be clicked. Keep the help block above the dock.
	var panel := get_node_or_null("ExplorationHelp") as Control
	if panel == null:
		return
	var dock_height: float = _person_panel.size.y if _person_panel != null and _person_panel.visible else 0.0
	panel.offset_bottom = -(dock_height + 12.0) if dock_height > 0.0 else -22.0
	panel.offset_top = panel.offset_bottom - 96.0


func _build_overlay() -> void:
	var panel := VBoxContainer.new()
	panel.name = "ExplorationHelp"
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.offset_left = -420.0
	panel.offset_top = -118.0
	panel.offset_right = -24.0
	panel.offset_bottom = -22.0
	# Wunsch 24.11.: Die schwebenden Knoepfe "E · Personal" (Konsole) und "Übersicht · Esc" sind entfernt.
	# Die Tasten E (Konsole, _unhandled_key_input) und Esc (zurueck zur Uebersicht, _input vor dem Autoload GlobalEscapeMenu) wirken unabhaengig vom Fokus.
	_hint = Label.new()
	_hint.text = "?"
	_hint.tooltip_text = "WASD gehen · Rechtsklick Ziel · E Konsole"
	_hint.mouse_filter = Control.MOUSE_FILTER_STOP
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_hint)
	_layout_exploration_help()


func get_exploration_snapshot() -> Dictionary:
	var projected_crafts: Array = []
	for craft_id in _craft_visuals:
		var entry: Dictionary = _craft_visuals[craft_id]
		projected_crafts.append({"craft_id": String(craft_id), "landing_pad_id": String(entry.landing_pad_id), "model_path": String(entry.model_path), "visual_instance_id": (entry.node as Node3D).get_instance_id()})
	var result: Dictionary = {
		"initialized": _initialized, "active": _active,
		"preview_mode": _pad_preview,
		"map_path": _map_path, "movement_owner": "SimulationRoot",
		"owns_roster": false, "owns_transport": false, "owns_inventory": false,
		"ephemeral_commander": _personnel_runtime() == null, "read_only": true,
		"selected_person_id": _selected_person_id,
		"personnel": _personnel_runtime().call("get_snapshot") if _personnel_runtime() != null else {},
		"tree_paused": get_tree().paused if is_inside_tree() else false,
		"projected_crafts": projected_crafts, "focused_craft_id": _focused_craft_id,
	}
	if not _initialized:
		return result
	result.merge({
		"map_grid_size": _map_data.get_grid_size(), "map_bounds": _map_bounds,
		"avatar_position": _avatar.position, "avatar_instance_id": _avatar.get_instance_id(),
		"registered_unit_count": Array(_units.call("get_all_units")).size(),
		"simulation_ticks": int(_sim.get("tick_counter")),
		"movement_command_count": _movement_command_count,
		"terminals": _terminals.duplicate(true), "nearby_terminal": _nearby_terminal,
		"interiors": Array(_layout.get("interiors", [])).duplicate(true),
		"landing_pads": Array(_layout.get("landing_pads", [])).duplicate(true),
		"expansion_areas": Array(_layout.get("expansion_areas", [])).duplicate(true),
		"cutaway_wall_visual_count": _cutaway_wall_visual_count,
		"structure_visuals": _get_structure_visual_snapshot(),
		"initial_walk_target": _world_at_grid(_layout.get("initial_walk_target_grid", [9, 11])),
		"blocked_test_position": _world_at_grid(_layout.get("blocked_test_grid", [11, 9])), "distant_terminal_id": "flightdeck",
		"asset_sources": _asset_sources.duplicate(true),
		"service_drone": {"decorative": true, "runtime_unit": false, "model_local_position": _drone_model.position, "model_local_rotation": _drone_model.rotation, "exhaust": _drone_helper.call("get_visual_snapshot")},
		"viewport_size": _viewport.size, "world_focus": _host.has_focus(),
	}, true)
	return result


func _get_structure_visual_snapshot() -> Dictionary:
	var result: Dictionary = {}
	for id in _structure_visual_nodes:
		var visual: Node3D = _structure_visual_nodes[id]
		if is_instance_valid(visual):
			var record: Dictionary = Dictionary(_structure_visual_records[id]).duplicate(true)
			record["visible"] = visual.visible
			result[id] = record
	return result


var _modular_floor_cells: Dictionary = {}
func _sync_modular_room_visuals(stage: Node3D, plan: Dictionary) -> void:
	var old := stage.get_node_or_null("ModularRooms")
	if old != null:
		stage.remove_child(old)
		old.queue_free()
	var group := Node3D.new()
	group.name = "ModularRooms"
	stage.add_child(group)
	var room_visual := preload("res://scripts/meta/modular_base_room_visual.gd")
	_modular_floor_cells.clear()
	for room: Dictionary in Array(plan.get("rooms", [])):
		_modular_floor_cells[Vector2i(int(room.get("x", 0)), int(room.get("y", 0)))] = true
		group.add_child(room_visual.build(room, _map_data, _view))
	for bed: Dictionary in Array(_layout.get("beds", [])):
		if String(bed.get("visual_kind", "")) != "modular_bed": continue
		var plane: Array = bed.get("sleep_plane", [])
		if plane.size() != 2: continue
		var visual := Node3D.new()
		visual.name = String(bed.get("id", "bed"))
		visual.position = Vector3(float(plane[0]), 0, float(plane[1]))
		visual.rotation.y = float(int(bed.get("room_rotation", 0))) * PI * 0.5
		group.add_child(visual)
		var original_bed := MeshInstance3D.new()
		original_bed.mesh = preload("res://scripts/meta/original_habitat_bed_mesh.gd").mesh()
		visual.add_child(original_bed)


var _capacity_visual_signature: String = ""
func _sync_capacity_visuals(stage: Node3D) -> void:
	var personnel: Node = _personnel_runtime()
	if personnel == null: return
	var layout: Dictionary = personnel.call("get_snapshot").get("layout",{})
	var signature := JSON.stringify([layout.get("capacity", {}), layout.get("paid_infrastructure", {}), layout.get("landing_pads", []), layout.get("modular_base", {})])
	if signature == _capacity_visual_signature: return
	_capacity_visual_signature = signature
	_layout=layout.duplicate(true)
	_sync_modular_room_visuals(stage, Dictionary(layout.get("modular_base", {})))
	for asset: Dictionary in layout.get("assets", []):
		var id := String(asset.id)
		if id.begins_with("campaign_habitat_") and not _asset_visual_nodes.has(id):
			var housing: Node3D = _load_visual(asset)
			if housing != null:
				stage.add_child(housing)
				housing.position = _plane_position(asset.plane)
				_asset_visual_nodes[id] = housing
		if _asset_visual_nodes.has(id): _asset_visual_nodes[id].visible = bool(asset.get("built", true))
		if not _structure_visual_nodes.has(id): continue
		var built := bool(asset.get("built", true))
		_structure_visual_nodes[id].visible = built
		var plot_name := "ConstructionPlot_" + id
		var plot: Node3D = stage.get_node_or_null(plot_name)
		if not built and plot == null:
			plot = Node3D.new()
			plot.name = plot_name
			stage.add_child(plot)
			plot.position = _plane_position(asset.plane)
			var dimensions := Vector2(7.5, 5.5) if id == "habitat_cutaway_01" else Vector2(9.0, 5.5)
			for side: float in [-1.0, 1.0]:
				_box(plot, Vector3(dimensions.x, 0.025, 0.07), Vector3(0, 0.015, side * dimensions.y * 0.5), UiTokens.MAP_BASE_PLOT)
				_box(plot, Vector3(0.07, 0.025, dimensions.y), Vector3(side * dimensions.x * 0.5, 0.015, 0), UiTokens.MAP_BASE_PLOT)
			var label := Label3D.new()
			label.text = "BAUPLATZ · HABITAT" if id == "habitat_cutaway_01" else "BAUPLATZ · WERKHALLE"
			label.font_size = 32
			label.pixel_size = 0.006
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.position.y = 0.3
			plot.add_child(label)
		if plot != null: plot.visible = not built
	for terminal: Dictionary in _terminals:
		for updated: Dictionary in layout.get("terminals", []):
			if String(terminal.id) == String(updated.id):
				terminal["enabled"] = bool(updated.get("enabled", true))
				if _terminal_labels.has(String(terminal.id)):
					_terminal_labels[String(terminal.id)].visible = bool(terminal.enabled)
	for bed: Dictionary in Array(layout.get("beds",[])):
		if String(bed.get("visual_kind",""))!="field_bunk" or stage.has_node(String(bed.id)):continue
		var owner:=Node3D.new(); owner.name=String(bed.id); stage.add_child(owner)
		var plane: Array=bed.get("sleep_plane",bed.get("rest_plane",[0,0]))
		owner.position=Vector3(float(plane[0]),0,float(plane[1]))
		var mesh := BoxMesh.new()
		mesh.size = BASE_NAV.BUNK_SIZE
		var cot := MeshInstance3D.new()
		cot.mesh = mesh
		cot.position.y = BASE_NAV.BUNK_SIZE.y * 0.5
		owner.add_child(cot)
		var material:=StandardMaterial3D.new(); material.albedo_color=UiTokens.MAP_BASE_COT; cot.material_override=material
		var pillow := MeshInstance3D.new()
		var pillow_mesh := BoxMesh.new()
		pillow_mesh.size = BASE_NAV.BUNK_PILLOW
		pillow.mesh = pillow_mesh
		pillow.position = Vector3(0, BASE_NAV.BUNK_SIZE.y + BASE_NAV.BUNK_PILLOW.y * 0.5,
			-(BASE_NAV.BUNK_SIZE.z - BASE_NAV.BUNK_PILLOW.z) * 0.5)
		owner.add_child(pillow)
	for pad: Dictionary in Array(layout.get("landing_pads",[])):
		if stage.has_node(String(pad.id)):
			_apply_pad_deck_height(stage.get_node(String(pad.id)),pad)
			var designation: Node=stage.get_node(String(pad.id)).get_node_or_null("PadDesignation")
			if designation!=null:designation.text=String(pad.designation) if bool(pad.get("built",true)) else "BAUPLATZ · PAD 02"
			continue
		var visual: Node3D=PAD_SCRIPT.new(); visual.name=String(pad.id); stage.add_child(visual)
		visual.set_meta("landing_pad_id",String(pad.id))
		visual.call("build",Vector2(float(pad.plane[0]),float(pad.plane[1])),Vector2(float(pad.size[0]),float(pad.size[1])),String(pad.designation))
		_apply_pad_deck_height(visual,pad)
	# Neue Gebaeudemodelle: Das Ausblenden ersetzter Bestandsgebaeude muss nach jedem Sync erneut greifen.
	if _structure_models != null: _structure_models.call("refresh", layout)

func cancel_modal_input() -> void:
	_camera_dragging = false
	_camera_drag_last = Vector2.ZERO
	# Dropping local input must not cancel an already accepted movement order.
	_clear_keyboard_input(false)
	_move_cadence = 0.0
	_clear_base_context()


func _input(event: InputEvent) -> void:
	if not _active or _pad_preview or not is_visible_in_tree(): _camera_dragging=false; return
	# Esc: Der Autoload GlobalEscapeMenu nimmt Esc in seinem _unhandled_input an (global_escape_menu.gd:146) und oeffnet das Spielmenue.
	# Szenenknoten bekommen _input vor dem _unhandled_input der Autoloads. Reihenfolge: Ist ein Seitenfenster offen, gehoert das erste Esc
	# dem Fenster (wie sein "x"); sonst gehoert es einer scharfen Bewegungsauswahl (nur sie wird abgebrochen); erst danach nimmt
	# das Basisbild Esc NICHT an, es geht an den Autoload und oeffnet das Spielmenue. Tippt man in ein Textfeld
	# oder ist das Spielmenue schon offen, bleibt Esc bei diesen.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE and _initialized and _escape_belongs_to_base():
		if side_window_open_probe.is_valid() and bool(side_window_open_probe.call()):
			side_window_close_requested.emit()
			get_viewport().set_input_as_handled()
			return
		if _move_armed:
			_move_armed = false
			_set_person_feedback("")
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_MIDDLE and not event.pressed:
		_camera_dragging=false
	elif event is InputEventMouseMotion and _camera_dragging:
		if (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE) == 0:
			_camera_dragging = false
			_camera_drag_last = Vector2.ZERO
			return
		var transform := _host.get_global_transform_with_canvas().affine_inverse()
		var scale := Vector2(_viewport.size)/_host.size.max(Vector2.ONE)
		_view.call("pan_camera_between_screen_positions",(transform*_camera_drag_last)*scale,(transform*event.position)*scale)
		_camera_drag_last=event.position
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED: _resize_personnel_panel()
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_EXIT_TREE]:
		_camera_dragging=false
		_clear_base_context()

func get_base_world_context(point: Vector2) -> Dictionary:
	if not _active or _pad_preview or _personnel_runtime()==null: return {}
	var scale := _host.size.max(Vector2.ONE)/Vector2(_viewport.size).max(Vector2.ONE)
	for key in _screen_world_labels:
		var label: Label=_screen_world_labels[key]
		if not label.visible or not Rect2(label.position,label.size).has_point(point): continue
		if String(key).begins_with("ship:"):
			var ship_id := String(key).trim_prefix("ship:")
			if not bool(_find_projected_craft(ship_id).get("service_only", false)): return {"id":ship_id,"kind":"ship","label":"Einsteigen"}
	var candidates: Array=[]
	for id in _craft_visuals:
		var entry: Dictionary=_craft_visuals[id]
		if bool(_find_projected_craft(String(id)).get("service_only", false)): continue
		var pad: Dictionary=_pad_definition(String(entry.landing_pad_id))
		if pad.is_empty(): continue
		candidates.append({"id":id,"kind":"ship","label":"Einsteigen","screen_position":Vector2(_view.call("world_to_screen_position",_world_at_grid(pad.grid)))*scale})
	for terminal: Dictionary in _terminals:
		candidates.append({"id":terminal.id,"kind":"terminal","label":String(terminal.get("title","Benutzen")),"blocked":not bool(terminal.get("enabled",true)),"screen_position":Vector2(_view.call("world_to_screen_position",terminal.world_position))*scale})
	return CONTEXT_ACTIONS.choose(point,candidates)

func activate_base_world_context(point: Vector2) -> Dictionary:
	var action:=get_base_world_context(point)
	if action.is_empty(): return {"ok":false,"reason":"no_target"}
	if action.get("blocked",false): return {"ok":false,"reason":"unavailable"}
	if action.kind=="ship" and _selected_person_id.is_empty(): return {"ok":false,"message":"Zuerst eine Person auswählen"}
	if action.kind=="ship": return _personnel_action("base_board",{"craft_id":String(action.id)})
	return {"ok":request_terminal(String(action.id))}

func _refresh_base_context() -> void:
	if _world_context_hint==null:
		_world_context_hint=Label.new(); _world_context_hint.name="BaseWorldContextHint"; _world_context_hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
		_world_context_hint.add_theme_font_size_override("font_size",16); add_child(_world_context_hint)
	var point := _host.get_local_mouse_position()
	var action:=get_base_world_context(point) if Rect2(Vector2.ZERO,_host.size).has_point(point) and get_viewport().gui_get_hovered_control()==_host and not _camera_dragging else {}
	# O5b: das Namensschild eines Gebaeudes/Schiffs erscheint nur beim Ueberfahren (siehe _refresh_screen_world_labels).
	_hover_key = "" if action.is_empty() else String(action.kind) + ":" + String(action.id)
	if action.is_empty(): _clear_base_context(); return
	_world_context_hint.text="Schiffdetails · Linksklick" if action.kind=="ship" and _selected_person_id.is_empty() else String(action.label)+(" · nicht verfügbar" if action.get("blocked",false) else " · Rechtsklick")
	_world_context_hint.position=get_local_mouse_position()+Vector2(18,22); _world_context_hint.show()
	Input.set_default_cursor_shape(Input.CURSOR_FORBIDDEN if action.get("blocked",false) else Input.CURSOR_POINTING_HAND); _base_owns_cursor=true

func _clear_base_context() -> void:
	if _world_context_hint!=null: _world_context_hint.hide()
	if _base_owns_cursor: Input.set_default_cursor_shape(Input.CURSOR_ARROW); _base_owns_cursor=false

func get_selected_world_craft_id() -> String:
	return _selected_world_craft_id

func select_world_craft(craft_id: String) -> bool:
	if not _craft_visuals.has(craft_id): return false
	_selected_world_craft_id=craft_id
	_selected_person_id=""
	world_selection_changed.emit("ship",craft_id)
	_update_personnel_controls()
	return true

func clear_world_selection() -> void:
	_selected_person_id=""
	_selected_world_craft_id=""
	world_selection_changed.emit("","")
	_update_personnel_controls()

func _refresh_screen_world_labels() -> void:
	if _screen_labels_host==null:
		_screen_labels_host=Control.new(); _screen_labels_host.name="ScreenWorldLabels"; _screen_labels_host.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(_screen_labels_host)
	var entries: Array=[]
	var removed_world_text := false
	var overview_labels := float(_view.call("get_camera_size"))>32.0
	for id in _person_visuals:
		var actor: Node2D=_personnel_runtime().call("get_actor",id)
		var entry: Dictionary=_person_visuals[id]
		removed_world_text = (entry.label as Label3D).visible or removed_world_text
		(entry.label as Label3D).hide()
		if actor!=null and (entry.model as Node3D).visible and (not overview_labels or id==_selected_person_id):
			var person_text: String = String(entry.get("display_name",(entry.label as Label3D).text))
			if _boarding_ids.has(id): person_text += " · geht zum Schiff"  # D1: Hervorhebung, wer gerade zum Schiff geht
			entries.append({"id":"person:"+id,"text":person_text,"position":actor.position})
	for id in _terminal_labels:
		removed_world_text = (_terminal_labels[id] as Label3D).visible or removed_world_text
		(_terminal_labels[id] as Label3D).text=""
		(_terminal_labels[id] as Label3D).hide()
	for terminal: Dictionary in _terminals:
		if overview_labels and String(terminal.id) not in ["personnel","team","flightdeck"]: continue
		if not bool(terminal.get("enabled", true)) and not Dictionary(_layout.get("paid_infrastructure", {})).is_empty(): continue
		entries.append({"id":"terminal:"+String(terminal.id),"text":String(terminal.title),"position":terminal.world_position})
	for id in _craft_visuals:
		var craft: Dictionary=_craft_visuals[id]
		for child in (craft.node as Node3D).get_children():
			if child is Label3D:
				removed_world_text=child.visible or removed_world_text
				child.text=""
				child.hide()
		if overview_labels and id!=_selected_world_craft_id: continue
		entries.append({"id":"ship:"+id,"text":SHIP_VISUALS.get_ui_display_name(_find_projected_craft(id)),"position":_world_at_grid(_pad_definition(String(craft.landing_pad_id)).grid)})
	var shown: Dictionary={}
	var occupied: Array[Rect2]=[]
	var scale := _host.size.max(Vector2.ONE)/Vector2(_viewport.size).max(Vector2.ONE)
	# O5b (E1): Gebaeude- und Schiffsnamen nur beim Ueberfahren, Personenname nur bei der gewaehlten Person; gehaltene Alt-Taste zeigt alle.
	var show_all: bool = Input.is_key_pressed(KEY_ALT)
	var marker_rect := Rect2()
	for entry: Dictionary in entries:
		var point: Vector2=Vector2(_view.call("world_to_screen_position",entry.position))*scale+_host.position
		if not Rect2(_host.position,_host.size).has_point(point): continue
		var label: Label=_screen_world_labels.get(entry.id)
		if label==null:
			label=Label.new(); label.name="WorldLabel_"+String(entry.id).validate_node_name(); label.mouse_filter=Control.MOUSE_FILTER_IGNORE
			label.add_theme_font_size_override("font_size",16); label.add_theme_color_override("font_shadow_color",UiTokens.INK); label.add_theme_constant_override("shadow_outline_size",3)
			_screen_labels_host.add_child(label); _screen_world_labels[entry.id]=label
		var key: String = String(entry.id)
		var selected_person: bool = key == "person:" + _selected_person_id and not _selected_person_id.is_empty()
		var boarding_person: bool = key.begins_with("person:") and _boarding_ids.has(key.trim_prefix("person:"))
		var allowed: bool = show_all or selected_person or boarding_person or key == _hover_key or key == "ship:" + _selected_world_craft_id
		label.text=String(entry.text); label.reset_size(); label.size=label.get_combined_minimum_size()
		label.add_theme_color_override("font_color", UiTokens.AMBER if selected_person or boarding_person else UiTokens.TEXT)
		if not allowed: continue
		var lift: float = 10.0
		if selected_person:
			marker_rect = Rect2(point - Vector2(MARKER_SIZE.x * 0.5, MARKER_SIZE.y), MARKER_SIZE)
			lift = MARKER_SIZE.y + 6.0
		var rect:=Rect2(point-Vector2(label.size.x*.5,label.size.y+lift),label.size)
		for attempt in range(mini(entries.size()+1,48)):
			if not occupied.any(func(other:Rect2):return other.grow(3).intersects(rect)): break
			rect.position.y-=maxf(label.size.y+6,22.0)
		label.position=rect.position; label.show(); shown[entry.id]=true; occupied.append(rect)
	for id in _screen_world_labels:
		if not shown.has(id): (_screen_world_labels[id] as Label).hide()
	_place_selection_marker(marker_rect)

	if removed_world_text:
		_view.call("_request_viewport_redraw")
		_viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE

## Eckwinkel (AMBER, 10 lang, 2 stark, 3 aussen) um die gewaehlte Person auf der Karte; leeres Rechteck = aus.
func _place_selection_marker(rect: Rect2) -> void:
	if _selection_marker == null:
		_selection_marker = Control.new()
		_selection_marker.name = "SelectedPersonMarker"
		_selection_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_screen_labels_host.add_child(_selection_marker)
		# z_index 0: die Marke liegt in der Karte und darf nicht ueber Fenstern des Rahmens gezeichnet werden.
		(CORNERS.new().configure(10, 2, 3).attach(_selection_marker) as Control).z_index = 0
	_selection_marker.visible = rect.has_area() and _active and not _pad_preview
	if _selection_marker.visible:
		_selection_marker.position = rect.position
		_selection_marker.size = rect.size


func get_selection_marker() -> Control:
	return _selection_marker


func _find_projected_craft(id: String) -> Dictionary:
	for craft: Dictionary in _transport_projection:
		if String(craft.get("craft_id",""))==id: return craft
	return {}

func _apply_pad_flight_display(entry: Dictionary, craft: Dictionary) -> void:
	var node: Node3D=entry.node
	var pad: Dictionary=_pad_definition(String(entry.landing_pad_id))
	var anchor:=_plane_position(pad.plane)+Vector3.UP*_pad_deck_lift_at(_plane_position(pad.plane))
	var motion: Dictionary=craft.get("pad_visual",{})
	var phase:=String(motion.get("phase","landed"))
	node.position=anchor; node.rotation=Vector3.ZERO
	var thrust:=0.0
	if not motion.is_empty():
		var sample: Dictionary=FLIGHT_VISUAL_SCRIPT.sample_maneuver(phase,float(motion.progress))
		var departure:=phase=="departing"
		var offset:=float(sample.route_fraction) if departure else 1.0-float(sample.route_fraction)
		var identity: Dictionary=SHIP_VISUALS.get_ui_identity(craft)
		var forward:=Vector3(0,0,1).rotated(Vector3.UP,deg_to_rad(float(identity.get("root_rotation_y_degrees",0.0))))
		node.position=anchor+forward*(8.0*offset*(1.0 if departure else -1.0))+Vector3.UP*float(sample.clearance)
		node.basis=Basis(Vector3.UP.cross(forward).normalized(),-deg_to_rad(float(sample.pitch_degrees)))
		thrust=float(sample.thrust_fraction)
	for child in node.get_children():
		if not child is Node3D: continue
		var helper: Node=child.get_node_or_null("ReadOnlyFlightVisual")
		if helper!=null: helper.call("set_flight_response",phase,thrust)

## D2: Abheben sichtbar. Reine Darstellung: das Schiff steigt vom Landeplatz, kippt leicht, wird kleiner und verschwindet nach oben;
## ein sparsamer Abgasdunst bleibt zurueck. Der Regelzustand (Abflug, Treibstoff, Ort) liegt beim Aufrufer und aendert sich nicht.
## Ablauf des Aufrufers: arm_liftoff(schiff) VOR dem Abflugbefehl, nach gelungenem Befehl start_liftoff(schiff) (liefert die Dauer, 0 =
## nichts zu zeigen), bei Ablehnung cancel_liftoff(). Mit "Bewegungen reduzieren" und ohne sichtbare Basis gibt es keine Darstellung (0).
const LIFTOFF_SECONDS: float = 2.2
const LIFTOFF_HEIGHT: float = 20.0
const LIFTOFF_DRIFT: float = 5.0
const LIFTOFF_TILT_DEGREES: float = 9.0
const LIFTOFF_END_SCALE: float = 0.45
var _liftoff_armed: String = ""
var _liftoff_held: Dictionary = {}
var _liftoff_ghosts: Array = []
var _liftoff_last: Dictionary = {}
var _liftoff_deactivate_after: bool = false
var _liftoff_forward: Vector3 = Vector3(0, 0, 1)


func arm_liftoff(craft_id: String) -> bool:
	_liftoff_armed = ""
	_liftoff_held.erase(craft_id)
	if craft_id.is_empty() or not _initialized or not _active or not is_visible_in_tree() or not _craft_visuals.has(craft_id) or UiMotion.is_reduced():
		return false
	_liftoff_armed = craft_id
	# Blickrichtung des Schiffs jetzt festhalten (nach dem Abflug steht es nicht mehr im Stand der Basis).
	var identity: Dictionary = SHIP_VISUALS.get_ui_identity(_find_projected_craft(craft_id))
	_liftoff_forward = Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(float(identity.get("root_rotation_y_degrees", 0.0))))
	return true


func cancel_liftoff() -> void:
	if _liftoff_held.has(_liftoff_armed):
		# Schiff blieb doch da (Befehl abgelehnt): der naechste Stand legt es wieder auf den Platz.
		(Dictionary(_liftoff_held[_liftoff_armed]).node as Node3D).queue_free()
	_liftoff_held.erase(_liftoff_armed)
	_liftoff_armed = ""
	_release_liftoff_pin()


## Die Basis war zum Abheben festgehalten (set_active(false) wurde aufgeschoben): ohne laufende Darstellung jetzt nachholen.
func _release_liftoff_pin() -> void:
	if _liftoff_deactivate_after and _liftoff_ghosts.is_empty() and _liftoff_armed.is_empty():
		set_active(false)


func is_liftoff_running() -> bool:
	return not _liftoff_ghosts.is_empty()


## Zustand der laufenden Abhebe-Darstellung fuer Pruefer und Aufnahmen ({} ohne Darstellung; nach dem Ende bleibt der letzte Stand in "last").
func get_liftoff_state() -> Dictionary:
	if _liftoff_ghosts.is_empty():
		return {"running": false, "last": _liftoff_last.duplicate()}
	var ghost: Dictionary = _liftoff_ghosts[0]
	var node: Node3D = ghost.node
	return {"running": true, "craft_id": String(ghost.craft_id), "progress": clampf(float(ghost.elapsed) / float(ghost.duration), 0.0, 1.0),
		"height": node.position.y - float(ghost.base.y), "scale": node.scale.x, "tilt_degrees": float(ghost.get("tilt", 0.0)), "duration": float(ghost.duration),
		"haze": ghost.haze != null and (ghost.haze as CPUParticles3D).emitting, "last": _liftoff_last.duplicate()}.merged(_liftoff_screen(node))


## Bildschirmlage des Schiffs in Pixeln des 3D-Bildes (y nach unten) und Hoehe dieses Bildes; fuer Pruefer.
func _liftoff_screen(node: Node3D) -> Dictionary:
	var camera: Camera3D = _view.get("_camera") as Camera3D if _view != null else null
	if camera == null or not node.is_inside_tree():
		return {}
	var point: Vector2 = camera.unproject_position(node.global_position)
	return {"screen_y": point.y, "screen_x": point.x, "view_height": camera.get_viewport().get_visible_rect().size.y}


func start_liftoff(craft_id: String) -> float:
	var entry: Dictionary = {}
	if craft_id.is_empty() or craft_id != _liftoff_armed:
		_liftoff_armed = ""
		_release_liftoff_pin()
		return 0.0
	if _liftoff_held.has(craft_id):
		entry = _liftoff_held[craft_id]
	elif _craft_visuals.has(craft_id):
		entry = _craft_visuals[craft_id]
		_craft_visuals.erase(craft_id)
	_liftoff_held.erase(craft_id)
	_liftoff_armed = ""
	if entry.is_empty() or not is_instance_valid(entry.node) or _authored_stage == null:
		_release_liftoff_pin()
		return 0.0
	var node: Node3D = entry.node
	var forward: Vector3 = _liftoff_forward
	var sign_node: Node = node.get_node_or_null("ShipSign")
	if sign_node != null:
		(sign_node as Node3D).visible = false
	var haze := CPUParticles3D.new()
	haze.name = "LiftoffHaze"
	haze.amount = 22
	haze.lifetime = 1.2
	haze.local_coords = false
	haze.emitting = true
	haze.direction = Vector3.DOWN
	haze.spread = 85.0
	haze.initial_velocity_min = 1.2
	haze.initial_velocity_max = 2.8
	haze.gravity = Vector3.ZERO
	haze.scale_amount_min = 0.5
	haze.scale_amount_max = 1.0
	var puff := SphereMesh.new()
	puff.radius = 0.3
	puff.height = 0.6
	var puff_material := StandardMaterial3D.new()
	puff_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_material.vertex_color_use_as_albedo = true
	puff.material = puff_material
	haze.mesh = puff
	var fade := Gradient.new()
	fade.set_color(0, Color(UiTokens.TEXT_MUTED, 0.22))
	fade.set_color(1, Color(UiTokens.TEXT_MUTED, 0.0))
	haze.color_ramp = fade
	node.add_child(haze)
	_liftoff_ghosts.append({"craft_id": craft_id, "node": node, "elapsed": 0.0, "duration": LIFTOFF_SECONDS, "base": node.position,
		"forward": forward, "haze": haze, "tilt": 0.0, "start_scale": node.scale})
	_liftoff_last = {"craft_id": craft_id, "started": true, "finished": false, "max_height": 0.0, "min_scale": 1.0, "duration": LIFTOFF_SECONDS}
	_view.call("_request_viewport_redraw", true, int(LIFTOFF_SECONDS * 1000.0) + 300)
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	return LIFTOFF_SECONDS


func _advance_liftoff(delta: float) -> void:
	if _liftoff_ghosts.is_empty():
		return
	for ghost: Dictionary in _liftoff_ghosts.duplicate():
		var node: Node3D = ghost.node
		if not is_instance_valid(node):
			_liftoff_ghosts.erase(ghost)
			continue
		ghost.elapsed = float(ghost.elapsed) + delta
		var t: float = clampf(float(ghost.elapsed) / float(ghost.duration), 0.0, 1.0)
		var base: Vector3 = ghost.base
		var forward: Vector3 = ghost.forward
		# Erst langsam anheben, dann schneller steigen; Drift nach vorn und leichtes Kippen mit der Nase nach oben.
		var rise: float = pow(t, 1.6)
		var tilt: float = LIFTOFF_TILT_DEGREES * sin(minf(t * 1.6, 1.0) * PI * 0.5)
		node.position = base + Vector3.UP * (LIFTOFF_HEIGHT * rise) + forward * (LIFTOFF_DRIFT * rise)
		node.basis = Basis(Vector3.UP.cross(forward).normalized(), -deg_to_rad(tilt)).scaled(Vector3(ghost.start_scale) * lerpf(1.0, LIFTOFF_END_SCALE, rise))
		ghost.tilt = tilt
		var haze: CPUParticles3D = ghost.haze
		if haze != null and is_instance_valid(haze):
			haze.emitting = t < 0.8
		for child in node.get_children():
			if not child is Node3D:
				continue
			var helper: Node = child.get_node_or_null("ReadOnlyFlightVisual")
			if helper != null:
				helper.call("set_flight_response", "departing", lerpf(0.55, 1.0, t))
				helper.call("advance_visual", delta)
		_liftoff_last["max_height"] = maxf(float(_liftoff_last.get("max_height", 0.0)), node.position.y - base.y)
		_liftoff_last["min_scale"] = minf(float(_liftoff_last.get("min_scale", 1.0)), node.scale.x)
		if t >= 1.0:
			_liftoff_last["finished"] = true
			_liftoff_ghosts.erase(ghost)
			node.queue_free()
			if _liftoff_ghosts.is_empty() and _liftoff_deactivate_after:
				set_active(false)
				return
	_view.call("_request_viewport_redraw", true, 300)
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func _advance_pad_flight_effects(delta: float) -> void:
	var changed:=false
	for entry: Dictionary in _craft_visuals.values():
		for child in (entry.node as Node3D).get_children():
			var helper: Node=child.get_node_or_null("ReadOnlyFlightVisual")
			if helper!=null: changed=bool(helper.call("advance_visual",delta)) or changed
	if changed:
		_view.call("_request_viewport_redraw")
		_viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
