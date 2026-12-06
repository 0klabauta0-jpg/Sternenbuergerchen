extends Tree
## Navigation and expansion only. Commands and selected IDs remain with owners.
const DISPLAY = preload("res://scripts/mission/campaign_display_catalog.gd")
const INSPECT: Texture2D = preload("res://Assets/curated/smart_mobile_icons/inspect.svg")
const ORBIT_MAP: Texture2D = preload("res://Assets/curated/smart_mobile_icons/orbit_map.svg")
const WORLD_MAPS = preload("res://scripts/ui/world_map_catalog.gd")
signal body_focused(body_id: String)
signal location_requested(location_id: String)
## Usability M1 (A5): ferner Ort (Schiff steht in einem anderen Orbit): ein Klick setzt den Kurs in seinen Orbit (wie der Doppelklick auf der Karte).
signal course_requested(location_id: String)
signal location_inspection_requested(location_id: String)
signal orbit_inspection_requested(body_id: String, orbit_id: String)
## I4: Doppelklick auf eine Welt (Koerper) oder Karte: Karte zoomt dorthin. kind "body" (id = Koerper) oder "map" (id = Einstiegsort).
signal zoom_requested(kind: String, id: String)
const DOUBLE_CLICK_WINDOW_MSEC := 250
var _items: Dictionary = {}
var _signature := ""
var _projected_selection := ""
var _syncing := false
var _double_click_msec := -10000
var rebuild_count := 0
var orbit_marker_count := 0

func _ready() -> void:
	name = "SystemNavigationTree"
	hide_root = false
	allow_reselect = true
	focus_mode = Control.FOCUS_ALL
	select_mode = Tree.SELECT_ROW
	# Vier Ebenen (Koerper > Welt > Karte > Ort) bleiben in der schmalen Spalte lesbar.
	add_theme_constant_override("item_margin", 10)
	item_selected.connect(_on_selected)
	item_mouse_selected.connect(_on_mouse_selected)
	button_clicked.connect(_on_inspect_button)
	item_activated.connect(_inspect_selected)
	gui_input.connect(_note_double_click)

## Das Signal gui_input kommt vor dem eigenen Tree-Verhalten: so weiss item_activated, ob es ein Mausdoppelklick war (zoomen) oder Enter (Ansicht).
func _note_double_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		_double_click_msec = Time.get_ticks_msec()

func _on_mouse_selected(_position: Vector2, button: int) -> void:
	if _syncing or button != MOUSE_BUTTON_LEFT: return
	var item := get_selected()
	if item == null or Dictionary(item.get_metadata(0)).get("kind") == "location": return
	# Only a row click reveals children. Native keyboard/fold-arrow changes also
	# emit item_selected; expanding there would immediately undo every collapse.
	_syncing = true
	item.collapsed = false
	_syncing = false

func refresh(campaign: Dictionary, travel: Dictionary) -> void:
	var bodies: Dictionary = travel.get("bodies", {})
	var locations: Dictionary = campaign.get("locations", {})
	var available: Dictionary = campaign.get("location_availability", {})
	var topology: Array = []
	for id: String in bodies:
		topology.append([id, bodies[id].get("parent_id", ""), DISPLAY.body_name(id, bodies[id])])
	var visible_locations := {}
	var location_names := {}
	# Verborgene Orte (location_availability.hidden, z. B. der Notruf vor der Annahme) stehen nicht im Baum.
	var listed: Array = []
	for id: String in locations:
		if not bool(Dictionary(available.get(id, {})).get("hidden", false)): listed.append(id)
	for id: String in listed: location_names[id] = DISPLAY.location_name(id, locations[id])
	# I2: Karten (Welten) aus world_maps.json; Orte ohne Eintrag (eigene Kataloge) haengen wie frueher direkt am Koerper.
	var entries: Array = WORLD_MAPS.entries_for(listed, location_names)
	for id: String in listed:
		var orbit_id := String(Dictionary(travel.get("location_orbits", {})).get(id, ""))
		var body_id := String(Dictionary(Dictionary(travel.get("orbits", {})).get(orbit_id, {})).get("body_id", ""))
		for key: String in bodies:
			if String(bodies[key].get("surface_location_id", "")) == id: body_id = key; break
		visible_locations[id] = {"body_id":body_id, "orbit_id":orbit_id}
	for entry: Dictionary in entries:
		var entry_id := String(entry.entry)
		var map_body := WORLD_MAPS.body_of_entry(entry, travel)
		for id: String in entry.locations:
			var place := String(Dictionary(entry.place_names).get(id, location_names[id]))
			topology.append(["location:" + id, map_body, place, "map:" + String(entry.id) + ":" + String(entry.name)])
	var orbits: Dictionary = travel.get("orbits", {})
	for id: String in orbits:
		var markers: Array = []
		for marker: Dictionary in Array(orbits[id].get("markers", [])): markers.append(String(marker.get("id", "")))
		topology.append(["orbit:" + id, String(orbits[id].get("body_id", "")), markers])
	var signature := JSON.stringify(topology)
	_syncing = true
	if signature != _signature:
		_signature = signature
		var collapsed := {}
		var focused := get_selected()
		var focus_key := ""
		if focused != null:
			var data: Dictionary = focused.get_metadata(0)
			focus_key = String(data.get("kind", "body")) + ":" + String(data.get("id", ""))
			if data.get("kind") == "system": focus_key = "body:sun"
		for key: String in _items: collapsed[key] = _items[key].collapsed
		clear()
		_items.clear()
		orbit_marker_count = 0
		rebuild_count += 1
		var system := create_item()
		system.set_text(0, DISPLAY.SYSTEM_NAME + "  /  SYSTEM")
		system.set_metadata(0, {"kind":"system", "id":"sun"})
		_items["body:sun"] = system
		for id: String in bodies: _create_body(id, bodies, system, 0)
		for orbit_id: String in orbits:
			var orbit: Dictionary = orbits[orbit_id]
			var body_id := String(orbit.get("body_id", ""))
			if not _items.has("body:" + body_id): continue
			var body_item: TreeItem = _items["body:" + body_id]
			var metadata: Dictionary = body_item.get_metadata(0)
			var inspections: Array = metadata.get("inspections", [])
			if not inspections.is_empty(): continue
			var caption := DISPLAY.body_name(body_id, bodies.get(body_id, {})) + " · OM ansehen · keine Reise"
			body_item.add_button(0, ORBIT_MAP, 0, false, caption, caption)
			inspections.append({"body_id":body_id, "orbit_id":orbit_id})
			orbit_marker_count += 1
			metadata["inspections"] = inspections
			body_item.set_metadata(0, metadata)
		for entry: Dictionary in entries:
			var entry_id := String(entry.entry)
			var parent: TreeItem = _items.get("body:" + WORLD_MAPS.body_of_entry(entry, travel), system)
			if not bool(entry.implicit) and not bool(entry.flat):
				# Karte (Welt): Zeile mit Auge; ein Klick waehlt den Einstiegsort, Doppelklick zoomt, das Auge zeigt die Ansicht.
				var map_item := create_item(parent)
				map_item.set_text(0, String(entry.name))
				map_item.set_metadata(0, {"kind":"map", "id":String(entry.id), "entry":entry_id, "locations":entry.locations})
				var map_caption := String(entry.name) + " ansehen · nur bekannte Bereiche · keine Reise"
				map_item.add_button(0, INSPECT, 0, false, map_caption, map_caption)
				_items["map:" + String(entry.id)] = map_item
				parent = map_item
			for id: String in entry.locations:
				var place := String(Dictionary(entry.place_names).get(id, location_names[id]))
				var item := create_item(parent)
				item.set_text(0, place)
				item.set_metadata(0, {"kind":"location", "id":id, "place":place})
				var caption := place + " ansehen · nur bekannte Bereiche · keine Reise"
				item.add_button(0, INSPECT, 0, false, caption, caption)
				_items["location:" + id] = item
		for key: String in collapsed:
			if _items.has(key): _items[key].collapsed = bool(collapsed[key])
		if _items.has(focus_key): _items[focus_key].select(0)
	var phase := String(travel.get("phase", "grounded"))
	for id: String in visible_locations:
		var item: TreeItem = _items["location:" + id]
		var available_here: Dictionary = available.get(id, {})
		var can_select: bool = bool(available_here.get("ok", false)) and (phase == "grounded" or (phase == "orbit" and String(travel.get("orbit_id", "")) == String(visible_locations[id].orbit_id)))
		var metadata: Dictionary = item.get_metadata(0)
		metadata["can_select_destination"] = can_select
		var can_course: bool = course_allowed(available_here, phase, String(travel.get("orbit_id", "")), String(visible_locations[id].orbit_id))
		metadata["can_set_course"] = can_course
		item.set_metadata(0, metadata)
		# Every location is keyboard-inspectable; only the owner permits a route.
		item.set_selectable(0, true)
		item.set_custom_color(0, UiTokens.TEXT if can_select or can_course else UiTokens.TEXT_DISABLED)
		var reason := String(available_here.get("message", "Zuerst den zugehörigen Orbit erreichen"))
		var action_text := " · Ziel wählen, ohne abzufliegen" if can_select else (" · Klick: Kurs in den Orbit setzen" if can_course else " · Nur ansehen: " + reason)
		item.set_tooltip_text(0, String(metadata.get("place", DISPLAY.location_name(id, locations[id]))) + action_text + " · Auge / Enter: Ansicht")
	for entry: Dictionary in entries:
		if bool(entry.implicit) or bool(entry.flat): continue
		var map_item: TreeItem = _items["map:" + String(entry.id)]
		var entry_data: Dictionary = Dictionary(_items["location:" + String(entry.entry)].get_metadata(0))
		var map_data: Dictionary = map_item.get_metadata(0)
		map_data["can_select_destination"] = bool(entry_data.get("can_select_destination", false))
		map_data["can_set_course"] = bool(entry_data.get("can_set_course", false))
		map_item.set_metadata(0, map_data)
		map_item.set_selectable(0, true)
		map_item.set_custom_color(0, UiTokens.TEXT if bool(map_data.can_select_destination) or bool(map_data.can_set_course) else UiTokens.TEXT_DISABLED)
		map_item.set_tooltip_text(0, String(entry.name) + " · Karte" + (" · Ziel wählen, ohne abzufliegen" if bool(map_data.can_select_destination) else " · Nur ansehen") + " · Doppelklick: hinzoomen · Auge: Ansicht")
	var selected := String(campaign.get("selected_location_id", ""))
	var current: TreeItem = get_selected()
	if current == null or selected != _projected_selection:
		_projected_selection = selected
		if _items.has("location:" + selected):
			var item: TreeItem = _items["location:" + selected]
			var parent := item.get_parent()
			while parent != null: parent.collapsed = false; parent = parent.get_parent()
			item.select(0)
		else: deselect_all()
	_syncing = false

## Usability M1 (A5): Kurs setzen ist moeglich, wenn der Ort freigeschaltet ist und das Schiff im Orbit (oder gestoppt) woanders steht.
static func course_allowed(availability: Dictionary, phase: String, ship_orbit: String, location_orbit: String) -> bool:
	return bool(availability.get("ok", false)) and phase in ["orbit", "stopped"] and not location_orbit.is_empty() and location_orbit != ship_orbit

func _create_body(id: String, bodies: Dictionary, system: TreeItem, depth: int) -> TreeItem:
	if _items.has("body:" + id): return _items["body:" + id]
	if not bodies.has(id) or depth > bodies.size(): return system
	var body: Dictionary = bodies[id]
	var parent := _create_body(String(body.get("parent_id", "sun")), bodies, system, depth + 1)
	if String(body.get("kind", "")) == "station":
		# Freie Raumstation: keine eigene Ebene, ihre Karte/ihr Ort haengt am Planeten (Eldaron > Polisa).
		_items["body:" + id] = parent
		return parent
	var item := create_item(parent)
	item.set_text(0, DISPLAY.body_name(id, body))
	item.set_metadata(0, {"kind":"body", "id":id})
	item.set_tooltip_text(0, "Fokussieren und Orte aufklappen · Enter: Orbit ansehen · keine Reise")
	_items["body:" + id] = item
	return item

func focus_body(id: String) -> void:
	if not _items.has("body:" + id): return
	_syncing = true
	var item: TreeItem = _items["body:" + id]
	item.collapsed = false
	var parent := item.get_parent()
	while parent != null: parent.collapsed = false; parent = parent.get_parent()
	item.select(0)
	scroll_to_item(item)
	_syncing = false

func _on_selected() -> void:
	if _syncing: return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_button_id_at_position(get_local_mouse_position()) >= 0: return
	var item := get_selected()
	if item == null: return
	var data: Dictionary = item.get_metadata(0)
	if data.get("kind") == "location":
		if bool(data.get("can_select_destination", false)): location_requested.emit(String(data.id))
		elif bool(data.get("can_set_course", false)): course_requested.emit(String(data.id))
	elif data.get("kind") == "map":
		if bool(data.get("can_select_destination", false)): location_requested.emit(String(data.entry))
		elif bool(data.get("can_set_course", false)): course_requested.emit(String(data.entry))
	else:
		body_focused.emit(String(data.id))

func _on_inspect_button(item: TreeItem, _column: int, id: int, mouse_button: int) -> void:
	if mouse_button != MOUSE_BUTTON_LEFT or item == null: return
	var data: Dictionary = item.get_metadata(0)
	if data.get("kind") == "location":
		location_inspection_requested.emit(String(data.id))
		return
	if data.get("kind") == "map":
		location_inspection_requested.emit(String(data.entry))
		return
	var inspections: Array = data.get("inspections", [])
	if id < 0 or id >= inspections.size(): return
	var inspection: Dictionary = inspections[id]
	orbit_inspection_requested.emit(String(inspection.body_id), String(inspection.orbit_id))

func _inspect_selected() -> void:
	var item := get_selected()
	if item != null and Time.get_ticks_msec() - _double_click_msec <= DOUBLE_CLICK_WINDOW_MSEC:
		# I4: Mausdoppelklick auf Welt oder Karte zoomt dorthin (Enter bleibt die Ansicht).
		var data: Dictionary = item.get_metadata(0)
		if data.get("kind") == "map":
			zoom_requested.emit("map", String(data.entry))
			return
		if data.get("kind") == "body":
			zoom_requested.emit("body", String(data.id))
			return
	_on_inspect_button(item, 0, 0, MOUSE_BUTTON_LEFT)

## Pruefer: loest dasselbe aus wie ein Mausdoppelklick auf die Zeile (ohne echte Mausereignisse im Baum).
func activate_by_double_click(item: TreeItem) -> void:
	if item == null: return
	item.select(0)
	_double_click_msec = Time.get_ticks_msec()
	_inspect_selected()
