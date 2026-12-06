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
## Usability E3: Erklärung der Einsatzzeit in der Kopfzeile.
const MISSION_TIME_TOOLTIP: String = "Einsatzzeit: Restzeit dieses Einsatzes. Sie läuft ab der Landung am Einsatzort und steht, solange du pausierst.\nLäuft sie ab, scheitert der Einsatz. Bis dahin: Auftrag erfüllen, zurück zum Schiff und abheben."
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
## HU1: Gefahr wird nie verdrängt. Stehen schon TOAST_MAX Gefahr-Karten, warten weitere (höchstens so viele, gleicher Text
## nur einmal) auf einen Platz; die jüngste rückt zuerst nach, bei Überlauf fällt die älteste wartende weg.
const TOAST_DANGER_PENDING_MAX: int = 20
## HU2: Obergrenze der gemerkten Ereignis-IDs (sonst nur IDs, die noch im Protokoll stehen; Protokoll kürzt auf 100).
const SEEN_EVENTS_MAX: int = 256
## Runde 4: Stapel 420 breit (Gefahr klar dominant), Info und Wichtig 360 rechtsbündig darin.
const TOAST_WIDTH: float = 480.0
const TOAST_SMALL_WIDTH: float = 360.0
const TOAST_DANGER_HEIGHT: float = 96.0
## Randpfeil: Strichzeichen 32 px (Runde 4), Abstand zum Rand der Kartenfläche, Schild daneben.
const ARROW_ICON: float = 32.0
## Mittelpunkt des Pfeils 32 px vom Rand der Kartenfläche = 16 px Innenabstand bis zur Pfeilkante.
const ARROW_INSET: float = 32.0
## Mindestabstand zwischen zwei Randpfeilen samt Schild.
const ARROW_GAP: float = 16.0
const TARGET_HEX: float = 40.0
## Schrift der Schilder (Randpfeile, Ankunft, Liegt): Runde 5 FONT_16 – 14 wirkte im Bild wie 11–12 px.
const CHIP_FONT: int = UiTokens.FONT_16
## Zeichen-Knöpfe der Truppkarten-Kopfzeile (Funk, Details, Alle).
const ICON_BUTTON: float = 28.0
const FUNK_SWITCH_NAME: String = "A5FunkSwitch"
## Kamera-zum-Trupp-Knopf der Minikarten (Name wie MissionA5HudLayout.CAMERA_FOCUS_BUTTON).
const MISSION_A5_CAMERA_FOCUS_BUTTON: String = "A5CameraFocusButton"
const RAIL_TOOLTIPS: Dictionary = {"base": "Heimatbasis zeigen (Einsatz läuft weiter)", "fob": "FOB zeigen (Einsatz läuft weiter)", "mission": "Einsatz (hier)"}
const TIER_INFO: String = "info"
const TIER_IMPORTANT: String = "wichtig"
const TIER_DANGER: String = "gefahr"

var _controller: Node = null
var _header: Control = null
var _rail: Control = null
var _toasts: VBoxContainer = null
var _drawing: Control = null
var _edges: Control = null
var _arrow_click_held: bool = false
var _refresh_left: float = 0.0
var _inset: Vector2i = Vector2i(-1, -1)
var _seen_events: Dictionary = {}
var _events_primed: bool = false
var _last_toast_event_revision: int = -1
var _toast_until: Dictionary = {}
var _pending_dangers: Array[String] = []
var _path_points: PackedVector2Array = PackedVector2Array()
var _target_point: Vector2 = Vector2.INF
## Punkt 5 (06.12.2026): Ecken des Zielfeldes, gekippt wie die Hexfelder der Karte (leer = flache Marke).
var _target_corners: PackedVector2Array = PackedVector2Array()
## Punkt 4 (06.12.2026): Minimap unten rechts.
var _minimap: Control = null
var _arrows: Array = []
var _map_rect: Rect2 = Rect2()
var _nav_signature: String = ""
var _base_rail_collapsed: bool = false
var _eta_label: String = ""
var _stats_signature: String = ""
var _down_marks: Array = []
var _other_paths: Array = []
var _other_paths_signature: String = ""
var _chip_font_cache: Font = null
## Eigener Leistenzustand des Einsatzes (gilt, solange das Spiel läuft); die Basis behält ihren geteilten Zustand.
static var mission_rail_collapsed: bool = true
## Rahmen, der den Einzug zuletzt gesetzt hat; nur er nullt ihn beim Abbau (Review HU7).
static var _inset_owner_id: int = 0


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
	# Runde 2: Im Einsatz hat die Leiste einen eigenen Zustand (Vorgabe eingeklappt, mehr Karte); der Zustand der Basis bleibt.
	var base_collapsed: bool = RAIL_SCRIPT.shared_collapsed
	_rail = RAIL_SCRIPT.new()
	_rail.name = "EinsatzLeiste"
	_rail.z_index = 6
	add_child(_rail)
	_rail.call("set_collapsed", mission_rail_collapsed)
	UiShellRail.shared_collapsed = base_collapsed
	_base_rail_collapsed = base_collapsed
	_rail.call("add_entry", "base", ICONS.get_icon("base"), "Heimatbasis")
	_rail.call("add_entry", "fob", ICONS.get_icon("build"), "FOB")
	_rail.call("add_entry", "mission", ICONS.get_icon("mission"), "Einsatz", "", "", true)
	_rail.call("set_active", "mission")
	_rail.connect("entry_pressed", _on_rail_entry)
	_rail.connect("collapsed_changed", _on_rail_collapsed)
	_minimap = load("res://scripts/ui/mission_minimap.gd").new()
	_minimap.call("setup", _controller)
	_minimap.z_index = 6
	add_child(_minimap)
	_toasts = VBoxContainer.new()
	_toasts.name = "Meldungen"
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.add_theme_constant_override("separation", UiTokens.SPACE_12)
	_toasts.z_index = 7
	add_child(_toasts)
	get_viewport().size_changed.connect(_apply_geometry)
	_apply_geometry()
	_refresh()


func _exit_tree() -> void:
	# Der Einzug gilt nur, solange dieser Einsatz-Rahmen lebt (Prüfer bauen mehrere Einsätze nacheinander).
	if _inset_owner_id == get_instance_id():
		_inset_owner_id = 0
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
	_inset_owner_id = get_instance_id()
	var layout: Dictionary = LAYOUT.get_mission_hud_layout(viewport_size)
	var band: Rect2i = layout.bottom_dock
	_header.position = Vector2.ZERO
	_header.size = Vector2(viewport_size.x, inset.y)
	_rail.position = Vector2(0, inset.y)
	_rail.size = Vector2(inset.x, maxi(0, band.position.y - inset.y))
	# Runde 2: Meldungen oben rechts unter der Kopfzeile, rechtsbündig unter dem Einsatzziel, höchstens TOAST_WIDTH breit
	# (Runde 1 standen sie über dem Protokoll auf der Straße unten rechts).
	var identity: Rect2i = layout.mission_identity
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_place_toasts()
	_map_rect = Rect2(Vector2(inset.x, inset.y), Vector2(viewport_size.x - inset.x, band.position.y - inset.y))
	_place_minimap(layout, viewport_size)
	if changed and _controller != null and is_instance_valid(_controller):
		# Karten links und oben folgen der Leistenbreite: der Controller legt die festen Fenster neu an.
		_controller.remove_meta("native_a5_window_viewport")
		if _controller.has_method("_enforce_drop_light_fixed_hud_layout"):
			_controller.call_deferred("_enforce_drop_light_fixed_hud_layout")


## Punkt 4: Minimap unten rechts im Band, rechts neben den Truppwerten; reicht der Platz nicht, steht sie rechts über dem Band.
func _place_minimap(layout: Dictionary, viewport_size: Vector2i) -> void:
	if _minimap == null:
		return
	var band: Rect2i = layout.bottom_dock
	var parameters: Rect2i = layout.team_parameters
	var edge: float = float(UiTokens.SPACE_12)
	var free_width: float = float(viewport_size.x) - float(parameters.end.x) - 2.0 * edge
	var rect := Rect2()
	if free_width >= 200.0:
		var width: float = minf(free_width, 320.0)
		var height: float = maxf(float(band.size.y) - 2.0 * float(UiTokens.SPACE_8), 90.0)
		rect = Rect2(Vector2(float(viewport_size.x) - edge - width, float(band.position.y) + float(UiTokens.SPACE_8)), Vector2(width, height))
	else:
		var small := Vector2(220.0, 124.0)
		rect = Rect2(Vector2(float(viewport_size.x) - edge - small.x, float(band.position.y) - small.y - edge), small)
	_minimap.position = rect.position
	_minimap.size = rect.size


func minimap() -> Control:
	return _minimap


## Runde 4: Meldungen rechtsbündig mit SPACE_16 Abstand unter der Schiffskarte (deren Höhe wechselt, darum je Auffrischung).
func _place_toasts() -> void:
	var viewport_size := Vector2i(get_viewport().get_visible_rect().size)
	var layout: Dictionary = LAYOUT.get_mission_hud_layout(viewport_size)
	var ship_rect := Rect2(layout.mission_control)
	var ship := get_node_or_null("../MissionDropshipPanel") as Control
	if ship != null and ship.is_visible_in_tree():
		ship_rect = ship.get_global_rect()
	var place := Vector2(ship_rect.end.x - TOAST_WIDTH, ship_rect.end.y + UiTokens.SPACE_24)
	if not _toasts.position.is_equal_approx(place):
		_toasts.position = place
	if not is_equal_approx(_toasts.size.x, TOAST_WIDTH):
		_toasts.size = Vector2(TOAST_WIDTH, 0)


func _on_rail_collapsed(collapsed: bool) -> void:
	mission_rail_collapsed = collapsed
	UiShellRail.shared_collapsed = _base_rail_collapsed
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
	var stats := mission_stats()
	if str(stats) != _stats_signature:
		_stats_signature = str(stats)
		_fill_stats(stats)
	var signature := "%s|%s" % [place, time_text]
	if signature == _nav_signature:
		return
	_nav_signature = signature
	for entry_id in RAIL_TOOLTIPS.keys():
		var entry := _rail.call("entry_button", String(entry_id)) as Button
		if entry != null:
			entry.tooltip_text = String(RAIL_TOOLTIPS[entry_id])
	var parts := PackedStringArray(["Einsatz"])
	if not place.is_empty():
		parts.append(place)
	_header.call("set_location_path", parts)
	# Usability E3: Ohne Zeitlimit ("--:--") keine Einsatzzeit; sonst ein Kurztext, was die Zeit bedeutet.
	var has_limit: bool = not time_text.is_empty() and time_text != "--:--"
	_header.call("set_saved_time", ("Einsatzzeit " + time_text) if has_limit else "")
	if _header.has_method("set_saved_time_tooltip"):
		_header.call("set_saved_time_tooltip", MISSION_TIME_TOOLTIP if has_limit else "")


## Zahlen des Einsatzes für die Kopfzeile (Runde 3), nur gelesen: Trupps, Leute im Einsatz, Verwundete (weniger als volle
## Lebenspunkte oder liegend).
func mission_stats() -> Dictionary:
	var teams := 0
	if _controller.has_method("_get_displayable_fireteam_ids"):
		teams = PackedStringArray(_controller.call("_get_displayable_fireteam_ids")).size()
	var people := 0
	var wounded := 0
	for unit in _units_by_id().values():
		people += 1
		var state: String = String(unit.call("get_vital_state")) if unit.has_method("get_vital_state") else "fit"
		var hurt: bool = unit.has_method("get_health") and unit.has_method("get_max_health_points") and int(unit.call("get_health")) < int(unit.call("get_max_health_points"))
		if state != "fit" or hurt:
			wounded += 1
	return {"teams": teams, "people": people, "wounded": wounded}


## Zahlen rechts in der Kopfzeile wie in der Basis (Wert TEXT, Wort TEXT_MUTED, FONT_16) – in die Zahlen-Zeile des Bausteins.
func _fill_stats(stats: Dictionary) -> void:
	var box := _header.find_child("Zahlen", true, false) as HBoxContainer
	if box == null:
		return
	STYLE.clear_children(box)
	var pairs: Array = [
		[str(int(stats.teams)), "Trupp" if int(stats.teams) == 1 else "Trupps"],
		[str(int(stats.people)), "Person im Einsatz" if int(stats.people) == 1 else "Leute im Einsatz"],
		[str(int(stats.wounded)), "verwundet"],
	]
	for pair_parts in pairs:
		var pair := HBoxContainer.new()
		pair.name = "Einsatzzahl"
		pair.add_theme_constant_override("separation", UiTokens.SPACE_4)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var number: Label = STYLE.label(String(pair_parts[0]), UiTokens.FONT_16, UiTokens.TEXT, true)
		number.name = "Wert"
		pair.add_child(number)
		var word: Label = STYLE.label(String(pair_parts[1]), UiTokens.FONT_16, UiTokens.TEXT_MUTED)
		word.name = "Wort"
		pair.add_child(word)
		box.add_child(pair)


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


## Funk-Knöpfe an den Truppkarten als Zeichen-Knopf (Runde 2): nur Darstellung. Stufe, Befehl, Text und Tooltip bleiben beim
## Funk-Paket (Text liegt unsichtbar darunter, Prüfer und Vorlesen lesen ihn weiter). An = Zeichen TEXT, Minimiert = TEXT_MUTED,
## Aus = durchgestrichenes Zeichen TEXT_DISABLED.
func _refresh_funk_switches() -> void:
	var switches: Array = []
	var camera_buttons: Array = []
	var host := get_node_or_null(MINI_CARDS)
	if host != null:
		for card in host.get_children():
			var switch := (card as Node).get_node_or_null("Margin/VBox/HeaderRow/" + FUNK_SWITCH_NAME)
			if switch != null:
				switches.append(switch)
			var camera := (card as Node).get_node_or_null("Margin/VBox/HeaderRow/" + MISSION_A5_CAMERA_FOCUS_BUTTON) as Button
			if camera != null:
				camera_buttons.append(camera)
	var team_switch := get_node_or_null(TEAM_PANEL + "/" + FUNK_SWITCH_NAME)
	if team_switch != null:
		switches.append(team_switch)
	# Runde 5: An der Truppkarte gibt es nur zwei Amber-Ebenen (Eckwinkel = Trupp gewählt, Rand am Bild = Person gewählt).
	# Der Knopf „Alle Trupps" wurde vom Controller als „gewählt" (Amber-Rand) gezeichnet; hier bleibt er im Rahmenstil.
	var all := get_node_or_null(TEAM_PANEL + "/FireteamMargin/FireteamVBox/FireteamHeaderRow/AllFireteamsButton") as Button
	if all != null:
		var normal := all.get_theme_stylebox("normal") as StyleBoxFlat
		var pressed_now := all.get_theme_stylebox("pressed") as StyleBoxFlat
		# UI-Baukasten 3b: Die neutrale Kitplatte (UiKitHud, ohne Amber) gilt ebenfalls als Rahmenstil.
		var kit_plate: bool = all.get_theme_stylebox("normal").has_meta(UiKitHud.META_KIT) and all.get_theme_stylebox("pressed").has_meta(UiKitHud.META_KIT)
		if not kit_plate and (normal == null or pressed_now == null or normal.border_color != UiTokens.LINE or pressed_now.border_color != UiTokens.LINE):
			STYLE.style_button(all, UiTokens.SURFACE_1, UiTokens.LINE, Vector4.ZERO)
			var pressed: StyleBoxFlat = STYLE.box(UiTokens.SURFACE_3, UiTokens.LINE, 1, Vector4.ZERO)
			all.add_theme_stylebox_override("pressed", pressed)
			all.add_theme_stylebox_override("hover_pressed", pressed)
			all.add_theme_stylebox_override("focus", STYLE.box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4.ZERO))
		UiKitHud.dress_button(all, "button")
	for switch_variant in switches:
		style_funk_switch(switch_variant as Button)
		# UI-Baukasten 3c: Funk-Knoepfe (Minikarten und grosse Truppkarte) als Metallplatte, nach ihrem letzten Stilbesitzer.
		UiKitHud.dress_button(switch_variant as Button, "button")
	for camera_variant in camera_buttons:
		UiKitHud.dress_button(camera_variant as Button, "button")


static func style_funk_switch(button: Button) -> void:
	if button == null:
		return
	var level: String = String(button.get_meta("funk_level", "an"))
	var key: String = "%s|%s" % [level, String(button.get_meta("funk_style_key", ""))]
	if String(button.get_meta("o10_funk_icon_key", "")) == key:
		return
	button.set_meta("o10_funk_icon_key", key)
	STYLE.style_button(button, UiTokens.SURFACE_1, UiTokens.LINE, Vector4.ZERO)
	button.icon = ICONS.get_icon("funk_aus" if level == "aus" else "funk")
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", 16)
	var icon_color: Color = UiTokens.TEXT
	if level == "minimiert":
		icon_color = UiTokens.TEXT_MUTED
	elif level == "aus":
		icon_color = UiTokens.TEXT_DISABLED
	for color_name in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(color_name, icon_color)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(color_name, Color(UiTokens.INK, 0.0))
	button.clip_text = true
	button.custom_minimum_size = Vector2(ICON_BUTTON, 24)
	button.size = Vector2(ICON_BUTTON, 24)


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
	var view := _controller.get_parent().get_node_or_null("Primary3DView") if _controller.get_parent() != null else null
	if view != null and "hud_draws_order_path" in view and not bool(view.get("hud_draws_order_path")):
		view.set("hud_draws_order_path", true)
	_refresh_shell()
	_refresh_team_corners()
	_refresh_funk_switches()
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
	var selected_unit: String = String(_controller.get("_selected_unit_id")) if "_selected_unit_id" in _controller else ""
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
		var person_selected: bool = not unit_id.is_empty() and unit_id == selected_unit
		vitals.call("set_state", float(state.health), int(state.magazines), bool(state.loaded), bool(state.down), float(state.bleed), PackedFloat32Array(state.marks), person_selected)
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
	var target_world := Vector2.INF
	var arrows: Array = []
	var selected: String = String(_controller.call("_get_selected_fireteam_id")) if _controller.has_method("_get_selected_fireteam_id") else ""
	selected = selected.strip_edges().to_lower()
	var visualizer := _controller.get_node_or_null("../FireteamOrderVisualizer")
	var waypoints: Array = Array(visualizer.call("get_visible_waypoints")) if visualizer != null and visualizer.has_method("get_visible_waypoints") else []
	if not selected.is_empty():
		var own := _team_path(waypoints, selected)
		path = own.path
		target_world = own.target_world
		if path.size() >= 1 and own.has_target:
			target = path[path.size() - 1]
	# Runde 4: Die 3D-Ansicht zeichnet keine eigenen Planlinien mehr (hud_draws_order_path); andere Trupps bekommen hier ihre
	# Weglinie blasser (ohne Zielmarke), damit kein Plan unsichtbar wird.
	var others: Array = []
	if _controller.has_method("_get_displayable_fireteam_ids"):
		for other_id in PackedStringArray(_controller.call("_get_displayable_fireteam_ids")):
			if String(other_id).to_lower() != selected:
				var other := _team_path(waypoints, String(other_id).to_lower())
				if PackedVector2Array(other.path).size() >= 2:
					others.append(other.path)
	_other_paths = others
	if _controller.has_method("_get_displayable_fireteam_ids"):
		for fireteam_id in PackedStringArray(_controller.call("_get_displayable_fireteam_ids")):
			var anchor = _controller.call("_get_selection_anchor_for_fireteam", String(fireteam_id)) if _controller.has_method("_get_selection_anchor_for_fireteam") else null
			if anchor is Node2D and is_instance_valid(anchor):
				var world := (anchor as Node2D).global_position
				var point := _to_screen(world)
				if point.is_finite() and not _map_rect.grow(-ARROW_INSET).has_point(point):
					var label: String = String(_controller.call("_get_fireteam_display_label", String(fireteam_id))) if _controller.has_method("_get_fireteam_display_label") else String(fireteam_id).to_upper()
					arrows.append({"point": point, "world": world, "color": UiTokens.TEAL, "kind": "fireteam", "id": String(fireteam_id), "label": label})
	if target.is_finite() and not _map_rect.grow(-ARROW_INSET).has_point(target):
		arrows.append({"point": target, "world": target_world, "color": UiTokens.AMBER, "kind": "target", "id": selected, "label": "Ziel"})
	var view_center: Vector2 = _to_world(_map_rect.get_center())
	var obstacles := _arrow_obstacles()
	for arrow in arrows:
		# D5 (05.12.2026): Trupp misst ab Bildmitte, Ziel ab dem gewählten Trupp; Meter über den Feldmaßstab der 3D-Ansicht
		# (vorher 2D-Weltpixel mit „m“, ein Hexfeld = 128 px).
		var from_world: Vector2 = view_center
		if String(arrow.kind) == "target":
			var own_anchor = _controller.call("_get_selection_anchor_for_fireteam", selected) if _controller.has_method("_get_selection_anchor_for_fireteam") else null
			if own_anchor is Node2D and is_instance_valid(own_anchor):
				from_world = (own_anchor as Node2D).global_position
		var distance: float = _distance_metres(from_world, Vector2(arrow.world))
		arrow["text"] = "%s · %d m" % [String(arrow.label), roundi(distance)] if distance >= 0.0 else String(arrow.label)
		_place_edge_arrow(arrow, obstacles)
		# Folgende Pfeile weichen diesem aus (Runde 2: Trupp- und Zielpfeil lagen in derselben Richtung übereinander).
		obstacles.append(Rect2(arrow.arrow_rect).grow(ARROW_GAP))
		obstacles.append(Rect2(arrow.chip_rect).grow(ARROW_GAP))
	var eta_text := _eta_text(selected) if target.is_finite() else ""
	var target_corners := PackedVector2Array()
	if target.is_finite() and target_world.is_finite():
		var bridge = _controller.get("_primary_view_bridge")
		if bridge != null and bridge.has_method("hex_cell_screen_corners"):
			target_corners = bridge.call("hex_cell_screen_corners", _controller.get_parent(), target_world)
	# Liegende eigene Leute: deutsches Schild „Liegt"/„Verblutet" über der Figur (statt des englischen 3D-Schilds DOWN).
	var down_marks: Array = []
	for unit in _units_by_id().values():
		var state: String = String(unit.call("get_vital_state")) if unit.has_method("get_vital_state") else "fit"
		if state in ["down", "bleedout"] and unit is Node2D:
			var point := _to_screen((unit as Node2D).global_position)
			if point.is_finite() and _map_rect.has_point(point):
				down_marks.append({"point": point, "text": "Liegt" if state == "down" else "Verblutet"})
	var others_signature := str(_other_paths)
	if path != _path_points or target != _target_point or target_corners != _target_corners or str(arrows) != str(_arrows) or eta_text != _eta_label or str(down_marks) != str(_down_marks) or others_signature != _other_paths_signature:
		_other_paths_signature = others_signature
		_path_points = path
		_target_point = target
		_target_corners = target_corners
		_arrows = arrows
		_eta_label = eta_text
		_down_marks = down_marks
		_drawing.queue_redraw()
		_edges.queue_redraw()


## Bildpunkte der Weglinie eines Trupps aus den vorhandenen Wegpunkten (Anker der Truppführung, dann die Wegpunkte in Reihenfolge).
func _team_path(waypoints: Array, fireteam_id: String) -> Dictionary:
	var result := {"path": PackedVector2Array(), "target_world": Vector2.INF, "has_target": false}
	var points: Array = []
	for waypoint in waypoints:
		var entry := Dictionary(waypoint)
		if String(entry.get("fireteam_id", "")).to_lower() == fireteam_id:
			points.append(entry)
	if points.is_empty():
		return result
	points.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("phase", 0)) * 1000 + int(a.get("index", 0)) < int(b.get("phase", 0)) * 1000 + int(b.get("index", 0)))
	var path := PackedVector2Array()
	var anchor = _controller.call("_get_selection_anchor_for_fireteam", fireteam_id) if _controller.has_method("_get_selection_anchor_for_fireteam") else null
	if anchor is Node2D and is_instance_valid(anchor):
		path.append(_to_screen((anchor as Node2D).global_position))
	for entry in points:
		result.target_world = Vector2(entry.get("raw_position", entry.get("position", Vector2.ZERO)))
		path.append(_to_screen(result.target_world))
	result.path = path
	result.has_target = true
	return result


func _primary_view() -> Node:
	var bridge = _controller.get("_primary_view_bridge")
	return bridge.call("get_primary_view", _controller.get_parent()) as Node if bridge != null else null


## Meter zwischen zwei Weltpunkten (−1, wenn keine 3D-Ansicht rechnen kann).
func _distance_metres(from_world: Vector2, to_world: Vector2) -> float:
	if not from_world.is_finite() or not to_world.is_finite():
		return -1.0
	var view := _primary_view()
	if view == null or not view.has_method("world_distance_metres"):
		return -1.0
	return float(view.call("world_distance_metres", from_world, to_world))


## D5: Klick auf einen Randzeiger holt die Kamera. Trupp: vorhandene Truppauswahl samt Fokus (wie Klick auf die Truppkarte);
## Ziel: Kamera auf die Zielmarke. Reine Ansicht/Auswahl, kein neuer Befehl.
func _input(event: InputEvent) -> void:
	if _arrows.is_empty() or not (event is InputEventMouseButton):
		return
	var button := event as InputEventMouseButton
	if button.button_index != MOUSE_BUTTON_LEFT or not is_visible_in_tree():
		return
	if not button.pressed:
		# Das Loslassen gehört zum Klick auf den Zeiger und geht nicht an die Karte.
		if _arrow_click_held:
			_arrow_click_held = false
			get_viewport().set_input_as_handled()
		return
	var local := _edges.get_global_transform_with_canvas().affine_inverse() * button.position
	for arrow in _arrows:
		if not Rect2(arrow.get("arrow_rect", Rect2())).merge(Rect2(arrow.get("chip_rect", Rect2()))).has_point(local):
			continue
		if String(arrow.kind) == "fireteam" and _controller.has_method("_on_fireteam_group_pressed"):
			_controller.call("_on_fireteam_group_pressed", String(arrow.id))
		else:
			var view := _primary_view()
			if view != null and view.has_method("focus_world_position"):
				view.call("focus_world_position", Vector2(arrow.world))
		_arrow_click_held = true
		get_viewport().set_input_as_handled()
		return


func _to_world(screen_position: Vector2) -> Vector2:
	var bridge = _controller.get("_primary_view_bridge")
	if bridge == null:
		return Vector2.INF
	return Vector2(bridge.call("screen_to_world_position", _controller.get_parent(), _controller.get_viewport(), screen_position))


## Vorhandene Ankunftsschätzung der Wegvorschau (eta_seconds_estimate), deutsch; ohne Schätzung kein Schild.
func _eta_text(fireteam_id: String) -> String:
	if fireteam_id.is_empty() or not _controller.has_method("_build_waypoint_intent_preview_entries"):
		return ""
	for entry_variant in Array(_controller.call("_build_waypoint_intent_preview_entries")):
		var entry := Dictionary(entry_variant)
		if String(entry.get("fireteam_id", "")).strip_edges().to_lower() == fireteam_id:
			var seconds: int = maxi(int(ceil(float(entry.get("eta_seconds_estimate", 0.0)))), 0)
			return "Ankunft in %d s" % seconds if seconds > 0 else ""
	return ""


## Karten am Rand der Kartenfläche, die ein Randpfeil nicht überdecken darf (Protokoll, Truppkarten, Ziel, Schiff, Meldungen).
func _arrow_obstacles() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if _minimap != null and _minimap.is_visible_in_tree():
		rects.append(_minimap.get_global_rect().grow(float(UiTokens.SPACE_8)))
	for path in ["../TacticalEventLogPanel", "../FireteamMiniPanel", TEAM_PANEL, "../MissionIdentityPanel", "../MissionDropshipPanel"]:
		var control := get_node_or_null(path) as Control
		if control != null and control.is_visible_in_tree():
			rects.append(control.get_global_rect().grow(float(UiTokens.SPACE_8)))
	for toast in _toasts.get_children():
		if (toast as Control).visible:
			rects.append((toast as Control).get_global_rect().grow(float(UiTokens.SPACE_8)))
	return rects


## Lage von Pfeil und Schild: am inneren Rand der Kartenfläche in Richtung des Ziels; liegt dort eine Karte, rückt beides
## auf derselben Richtung nach innen, bis es frei ist (Runde 1 lag der Pfeil im Protokoll-Kasten).
func _place_edge_arrow(arrow: Dictionary, obstacles: Array[Rect2]) -> void:
	var inner := _map_rect.grow(-ARROW_INSET)
	var center := inner.get_center()
	var direction := (Vector2(arrow.point) - center).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	var scale_x: float = (inner.size.x * 0.5) / maxf(absf(direction.x), 0.0001)
	var scale_y: float = (inner.size.y * 0.5) / maxf(absf(direction.y), 0.0001)
	var edge_point := center + direction * minf(scale_x, scale_y)
	# Runde 3: Der Pfeil bleibt am Rand der freien Kartenfläche. Liegt dort eine Karte oder ein anderer Pfeil, rutscht er ENTLANG
	# des Randes (nicht nach innen); das Schild klebt immer direkt am eigenen Pfeil, zur Bildmitte hin.
	var on_side_edge: bool = scale_x <= scale_y
	var tangent := Vector2(0.0, 1.0) if on_side_edge else Vector2(1.0, 0.0)
	var chip_size := _chip_size(String(arrow.text))
	var arrow_rect := Rect2()
	var chip_rect := Rect2()
	var offsets: Array[float] = [0.0]
	for step in range(1, 70):
		offsets.append(float(step) * UiTokens.SPACE_12)
		offsets.append(-float(step) * UiTokens.SPACE_12)
	for offset in offsets:
		var anchor := edge_point + tangent * offset
		anchor = Vector2(clampf(anchor.x, inner.position.x, inner.end.x), clampf(anchor.y, inner.position.y, inner.end.y))
		arrow_rect = Rect2(anchor - Vector2(ARROW_ICON, ARROW_ICON) * 0.5, Vector2(ARROW_ICON, ARROW_ICON))
		var inward := -direction
		var chip_center := anchor + inward * (ARROW_ICON * 0.5 + float(UiTokens.SPACE_4) + absf(inward.x) * chip_size.x * 0.5 + absf(inward.y) * chip_size.y * 0.5)
		chip_rect = Rect2(chip_center - chip_size * 0.5, chip_size)
		var blocked := false
		for rect in obstacles:
			if rect.intersects(arrow_rect) or rect.intersects(chip_rect):
				blocked = true
				break
		if not blocked and _map_rect.encloses(arrow_rect) and _map_rect.encloses(chip_rect):
			break
	arrow["direction"] = direction
	arrow["arrow_rect"] = arrow_rect
	arrow["chip_rect"] = chip_rect


func _chip_font() -> Font:
	if _chip_font_cache == null:
		_chip_font_cache = UiTokens.font_body(UiTokens.WEIGHT_MEDIUM)
	return _chip_font_cache


func _chip_size(text: String) -> Vector2:
	var text_size := _chip_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, CHIP_FONT)
	return Vector2(ceilf(text_size.x) + UiTokens.SPACE_8 * 2, 26.0)


## Schild in Rahmenstil: Fläche SURFACE_1, Rand LINE, Schrift CHIP_FONT (Runde 5: 16, wirkte in 14 zu klein) TEXT.
func _draw_chip(canvas: Control, rect: Rect2, text: String) -> void:
	canvas.draw_style_box(STYLE.box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4.ZERO, UiTokens.RADIUS_CHIP), rect)
	var font := _chip_font()
	var baseline := rect.position.y + (rect.size.y + font.get_ascent(CHIP_FONT) - font.get_descent(CHIP_FONT)) * 0.5
	canvas.draw_string(font, Vector2(rect.position.x + UiTokens.SPACE_8, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, CHIP_FONT, UiTokens.TEXT)


## Für Prüfer: aktuelle Weglinie (Bildschirmpunkte), Zielmarke, Randpfeile und Schilder liegender Leute.
func situation_snapshot() -> Dictionary:
	var eta_rect := Rect2()
	if not _eta_label.is_empty() and _target_point.is_finite():
		var eta_size := _chip_size(_eta_label)
		eta_rect = Rect2(_target_point + Vector2(_target_half_width() + UiTokens.SPACE_8, -eta_size.y * 0.5), eta_size)
	return {"path": _path_points, "target": _target_point, "arrows": _arrows.duplicate(true), "map_rect": _map_rect, "eta": _eta_label, "eta_rect": eta_rect, "down_marks": _down_marks.duplicate(true), "target_size": TARGET_HEX, "target_corners": _target_corners, "chip_font_size": CHIP_FONT, "chip_scale": _edges.get_global_transform().get_scale().y, "read_only": true}


func _draw_situation() -> void:
	for other in _other_paths:
		var points := PackedVector2Array(other)
		for index in range(1, points.size()):
			if points[index - 1].is_finite() and points[index].is_finite():
				_drawing.draw_dashed_line(points[index - 1], points[index], Color(UiTokens.INK, 0.5), 6.0, 14.0, true)
				_drawing.draw_dashed_line(points[index - 1], points[index], Color(UiTokens.TEAL, 0.55), 3.0, 14.0, true)
	if _path_points.size() >= 2:
		for index in range(1, _path_points.size()):
			var from := _path_points[index - 1]
			var to := _path_points[index]
			if from.is_finite() and to.is_finite():
				# Runde 3: Weglinie 4 px TEAL gestrichelt mit 2 px INK-Kontur auf jeder Seite (sichtbar auf Landefeld und Schiff).
				_drawing.draw_dashed_line(from, to, UiTokens.INK, 8.0, 14.0, true)
				_drawing.draw_dashed_line(from, to, UiTokens.TEAL, 4.0, 14.0, true)
	if _target_point.is_finite() and _map_rect.has_point(_target_point):
		# Runde 3: Zielmarke Sechseck 40 px, Strich AMBER 3 px über 2 px INK-Kontur; daneben das Schild mit der Ankunftszeit.
		var hexagon := PackedVector2Array()
		if _target_corners.size() == 6:
			# Punkt 5: Zielfeld wie die Kartenfelder gekippt (Ecken des Feldes in der Höhe seiner Mitte projiziert).
			hexagon = _target_corners.duplicate()
			hexagon.append(_target_corners[0])
		else:
			for corner in range(7):
				var angle := TAU * float(corner) / 6.0 - PI * 0.5
				hexagon.append(_target_point + Vector2(cos(angle), sin(angle)) * TARGET_HEX * 0.5)
		_drawing.draw_polyline(hexagon, UiTokens.INK, 7.0, true)
		_drawing.draw_polyline(hexagon, UiTokens.AMBER, 3.0, true)
		_drawing.draw_circle(_target_point, 4.0, UiTokens.INK)
		_drawing.draw_circle(_target_point, 2.5, UiTokens.AMBER)
		if not _eta_label.is_empty():
			var size := _chip_size(_eta_label)
			_draw_chip(_drawing, Rect2(_target_point + Vector2(_target_half_width() + UiTokens.SPACE_8, -size.y * 0.5), size), _eta_label)
	for mark in _down_marks:
		var mark_size := _chip_size(String(mark.text))
		_draw_chip(_drawing, Rect2(Vector2(mark.point) + Vector2(-mark_size.x * 0.5, -56.0), mark_size), String(mark.text))


## Halbe Breite der Zielmarke rechts der Mitte (gekippte Feldecken oder flache 40-px-Marke), für das Ankunftsschild.
func _target_half_width() -> float:
	var half := TARGET_HEX * 0.5
	for corner in _target_corners:
		half = maxf(half, corner.x - _target_point.x)
	return half


## Für Prüfer: Text des Schildes an der Zielmarke.
func eta_label() -> String:
	return _eta_label


## Randpfeile: 24-px-Strichzeichen „richtung", zur Richtung gedreht, mit Schild (Name · Entfernung). Eigene Fläche über den
## Karten (z_index 8); die Lage weicht den Karten am Rand aus (_place_edge_arrow).
func _draw_edge_arrows() -> void:
	var icon: Texture2D = ICONS.get_icon("richtung")
	for arrow in _arrows:
		if not arrow.has("arrow_rect"):
			continue
		var rect: Rect2 = arrow.arrow_rect
		var direction: Vector2 = arrow.direction
		_edges.draw_circle(rect.get_center(), ARROW_ICON * 0.5 + 4.0, Color(UiTokens.INK, 0.85))
		if icon != null:
			_edges.draw_set_transform(rect.get_center(), direction.angle(), Vector2.ONE)
			_edges.draw_texture_rect(icon, Rect2(-Vector2(ARROW_ICON, ARROW_ICON) * 0.5, Vector2(ARROW_ICON, ARROW_ICON)), false, Color(arrow.color))
			_edges.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_draw_chip(_edges, arrow.chip_rect, String(arrow.text))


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
	_place_toasts()
	var now: float = Time.get_ticks_msec() / 1000.0
	for toast in _toasts.get_children():
		var until: float = float(_toast_until.get(toast.get_instance_id(), 0.0))
		if until > 0.0 and now >= until and (toast as Control).visible and not bool(toast.get_meta("o10_closing", false)):
			_close_toast(toast as Control)
	if not _controller.has_method("get_tactical_event_log_entries_since"):
		return
	if _controller.has_method("get_tactical_event_log_revision"):
		var revision: int = int(_controller.call("get_tactical_event_log_revision"))
		if revision == _last_toast_event_revision: return
	# HU2: ab der zuletzt gelesenen Revision lesen statt nur die 8 neuesten (auch nach ausgeblendeter Oberfläche).
	var delta: Dictionary = Dictionary(_controller.call("get_tactical_event_log_entries_since", _last_toast_event_revision))
	if delta.is_empty():
		return
	_last_toast_event_revision = int(delta.get("revision", _last_toast_event_revision))
	var entries: Array = Array(delta.get("entries", []))
	# Gesehene IDs nur, solange sie im Protokoll stehen: gekürzte entfernen, beim Rückfall (reset) auf den Bestand kürzen.
	if bool(delta.get("reset", false)):
		var current: Dictionary = {}
		for entry_variant in entries:
			current[String(Dictionary(entry_variant).get("event_id", ""))] = true
		for event_id in _seen_events.keys():
			if not current.has(event_id):
				_seen_events.erase(event_id)
	else:
		for event_id in Array(delta.get("removed_ids", [])):
			_seen_events.erase(String(event_id))
	var fresh: Array = []
	for entry_variant in entries:
		var entry := Dictionary(entry_variant)
		var event_id := String(entry.get("event_id", ""))
		if event_id.is_empty() or _seen_events.has(event_id):
			continue
		_seen_events[event_id] = true
		if _events_primed:
			fresh.append(entry)
	_events_primed = true
	while _seen_events.size() > SEEN_EVENTS_MAX:
		_seen_events.erase(_seen_events.keys()[0])
	# Zeitliche Reihenfolge wie im Protokoll (created_msec, dann event_id).
	fresh.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_time: int = int(a.get("created_msec", 0))
		var b_time: int = int(b.get("created_msec", 0))
		if a_time == b_time:
			return String(a.get("event_id", "")) < String(b.get("event_id", ""))
		return a_time < b_time)
	var candidates: Array = []
	var others := 0
	var infos := 0
	for entry in fresh:
		var tier := tier_for_severity(String(entry.get("severity", "")))
		var text := String(entry.get("short_text", "")).strip_edges()
		if text.is_empty():
			text = String(entry.get("detail_text", "")).strip_edges()
		if tier.is_empty() or text.is_empty():
			continue
		candidates.append([text, tier])
		if tier != TIER_DANGER:
			others += 1
		if tier == TIER_INFO:
			infos += 1
	# Nachholen: alle Gefahr-Meldungen, von den übrigen höchstens TOAST_MAX (der Rest steht im Protokoll). Stufe vor Alter:
	# zuerst die ältesten Infos überspringen, erst dann die ältesten Wichtig-Meldungen; sonst bleibt die zeitliche Reihenfolge.
	var excess: int = maxi(others - TOAST_MAX, 0)
	var skip_infos: int = mini(excess, infos)
	var skip_important: int = excess - skip_infos
	for item in candidates:
		if item[1] == TIER_INFO and skip_infos > 0:
			skip_infos -= 1
			continue
		if item[1] == TIER_IMPORTANT and skip_important > 0:
			skip_important -= 1
			continue
		show_toast(String(item[0]), String(item[1]))


## Blendet eine Meldung ein (auch für Prüfer und Aufnahmen). Gibt die Meldungskarte zurück; null, wenn keine Karte gleicher
## oder niedrigerer Stufe Platz macht (Info/Wichtig entfallen und stehen im Protokoll, Gefahr wartet auf einen freien Platz).
func show_toast(text: String, tier: String) -> Control:
	if tier == TIER_DANGER:
		# Gleicher Text als sichtbare, nicht schließende Gefahr-Karte: keine zweite Karte, Laufzeit beginnt neu.
		for toast in _toasts.get_children():
			if String(toast.get_meta("o10_tier", "")) != TIER_DANGER or bool(toast.get_meta("o10_closing", false)):
				continue
			var shown := toast.find_child("Text", true, false) as Label
			if shown != null and shown.text == text:
				_toast_until[toast.get_instance_id()] = Time.get_ticks_msec() / 1000.0 + TOAST_DANGER_SECONDS
				return toast as Control
		# Gleicher Text wartet nur einmal: der vorhandene Eintrag rückt an die jüngste Stelle.
		_pending_dangers.erase(text)
	# HU1: Bei vollem Stapel zuerst schließende Karten, dann die älteste Info, dann die älteste Wichtig-Karte verdrängen; Gefahr nie.
	# Stufe vor Alter: eine Meldung verdrängt nur Karten gleicher oder niedrigerer Stufe (Info also keine Wichtig-Karte).
	while _toasts.get_child_count() >= TOAST_MAX:
		var victim := _toast_to_evict(tier)
		if victim == null:
			break
		_toasts.remove_child(victim)
		_toast_until.erase(victim.get_instance_id())
		# Eine schließende Karte gibt ihr eigener Zeitgeber frei (_close_toast).
		if not bool(victim.get_meta("o10_closing", false)):
			victim.queue_free()
	var danger := tier == TIER_DANGER
	if _toasts.get_child_count() >= TOAST_MAX:
		if danger:
			_pending_dangers.append(text)
			if _pending_dangers.size() > TOAST_DANGER_PENDING_MAX:
				_pending_dangers.pop_front()
			_update_danger_counter()
		return null
	var card := PanelContainer.new()
	card.name = "Meldung_%s" % tier
	card.set_meta("o10_tier", tier)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Runde 2, drei klar getrennte Stufen: Gefahr = Rand RED 2 px + rotes Warnzeichen, Text TEXT (nicht rot auf rot);
	# Wichtig = Rand LINE, Text TEXT 16; Info = ohne Rand, Text TEXT_MUTED 14.
	var margin := Vector4(UiTokens.SPACE_12, UiTokens.SPACE_8, UiTokens.SPACE_8 if danger else UiTokens.SPACE_12, UiTokens.SPACE_8)
	var box: StyleBoxFlat
	if danger:
		# Runde 4: Fläche Color(RED, 0.12) auf SURFACE_1 (deckend gemischt), Rand RED 2 px – klar dominant.
		box = STYLE.tile_box(UiTokens.SURFACE_1.lerp(UiTokens.RED, 0.12), UiTokens.RED, 2, Vector4(UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12))
	elif tier == TIER_IMPORTANT:
		# Runde 3: Rand TEXT, damit sich „Wichtig" sichtbar von „Info" abhebt.
		box = STYLE.tile_box(UiTokens.SURFACE_1, UiTokens.TEXT, 1, margin)
	else:
		# Info: deckende Fläche SURFACE_1 ohne Rand, Text TEXT_MUTED.
		box = STYLE.box(UiTokens.SURFACE_1, UiTokens.SURFACE_1, 0, Vector4(UiTokens.SPACE_12, UiTokens.SPACE_4, UiTokens.SPACE_12, UiTokens.SPACE_4))
	card.add_theme_stylebox_override("panel", box)
	if danger:
		card.custom_minimum_size = Vector2(TOAST_WIDTH, TOAST_DANGER_HEIGHT)
	else:
		# Info und Wichtig schmaler, rechtsbündig unter der Gefahr.
		card.custom_minimum_size = Vector2(TOAST_SMALL_WIDTH, 0)
		card.size_flags_horizontal = Control.SIZE_SHRINK_END
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_12 if danger else UiTokens.SPACE_8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	if danger:
		var icon: TextureRect = ICONS.icon_rect("warnung", 32, UiTokens.RED)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
	var color: Color = UiTokens.TEXT_MUTED if tier == TIER_INFO else UiTokens.TEXT
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	if danger:
		# Runde 4: Titel FONT_20 über dem Satz (FONT_16).
		var title: Label = STYLE.label("Gefahr", UiTokens.FONT_20, UiTokens.RED, true)
		title.name = "Titel"
		column.add_child(title)
	var label: Label = STYLE.label(text, UiTokens.FONT_14 if tier == TIER_INFO else UiTokens.FONT_16, color, false)
	label.name = "Text"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = 2
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(label)
	var seconds: float = TOAST_INFO_SECONDS
	if tier == TIER_IMPORTANT:
		seconds = TOAST_IMPORTANT_SECONDS
	elif danger:
		seconds = TOAST_DANGER_SECONDS
		# Runde 3: kein „×" – bestätigt wird mit „Verstanden" oder per Klick auf die Meldung selbst.
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.tooltip_text = "Klick bestätigt die Meldung"
		card.gui_input.connect(func(event: InputEvent) -> void:
			var mouse := event as InputEventMouseButton
			if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
				_close_toast(card))
		var close := Button.new()
		close.name = "Bestaetigen"
		close.text = "Verstanden"
		close.tooltip_text = "Meldung bestätigen"
		close.custom_minimum_size = Vector2(0, UiTokens.H_COMPACT)
		STYLE.style_button(close, UiTokens.SURFACE_2, UiTokens.LINE, Vector4(UiTokens.SPACE_8, 0, UiTokens.SPACE_8, 0))
		close.add_theme_font_size_override("font_size", UiTokens.FONT_14)
		close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		close.pressed.connect(func() -> void: _close_toast(card))
		row.add_child(close)
	_toasts.add_child(card)
	_toast_until[card.get_instance_id()] = Time.get_ticks_msec() / 1000.0 + seconds
	# Nur Deckkraft: die Lage gehört dem Stapel (VBoxContainer); eine Lage-Bewegung würde neue Karten übereinanderlegen.
	UiMotion.fade_in(card)
	if danger:
		_update_danger_counter()
	return card


## HU1: Verdrängungsreihenfolge – schließende Karte, älteste Info, älteste Wichtig (nur für Wichtig oder Gefahr).
## Gefahr-Karten nie (null).
func _toast_to_evict(incoming_tier: String) -> Control:
	var order: Array = ["closing", TIER_INFO]
	if incoming_tier != TIER_INFO:
		order.append(TIER_IMPORTANT)
	for wanted in order:
		for toast in _toasts.get_children():
			var closing: bool = bool(toast.get_meta("o10_closing", false))
			if (wanted == "closing" and closing) or (not closing and String(toast.get_meta("o10_tier", "")) == wanted):
				return toast as Control
	return null


## HU1: Die jüngste sichtbare Gefahr-Karte nennt im Titel die Zahl der wartenden Gefahr-Meldungen.
func _update_danger_counter() -> void:
	var newest: Label = null
	for toast in _toasts.get_children():
		if String(toast.get_meta("o10_tier", "")) != TIER_DANGER or bool(toast.get_meta("o10_closing", false)):
			continue
		var title := toast.find_child("Titel", true, false) as Label
		if title != null:
			title.text = "Gefahr"
			newest = title
	if newest != null and not _pending_dangers.is_empty():
		newest.text = "Gefahr · +%d weitere" % _pending_dangers.size()


func _close_toast(card: Control) -> void:
	if card == null or not is_instance_valid(card):
		return
	card.set_meta("o10_closing", true)
	_toast_until.erase(card.get_instance_id())
	UiMotion.disappear(card)
	get_tree().create_timer(UiTokens.T_150, true, false, true).timeout.connect(func() -> void:
		if is_instance_valid(card):
			card.queue_free())
	# HU1: Die jüngste wartende Gefahr-Meldung rückt auf den frei gewordenen Platz (jüngste Lage zuerst).
	if not _pending_dangers.is_empty():
		show_toast(_pending_dangers.pop_back(), TIER_DANGER)
	_update_danger_counter()
