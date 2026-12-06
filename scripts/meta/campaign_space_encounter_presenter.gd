extends PanelContainer
## Read-only combat projection; inputs go to the campaign runtime adapter.
## Weltraum P2: mehrere Kontakte aus der Begegnungsliste, je Kontakt Name, Lage und Rumpf. Piraten tragen die Lackierung.
const SHIP_VISUALS = preload("res://scripts/terrain/frontier_ship_visuals.gd")
const LIVERY = preload("res://scripts/mission/ship_livery_catalog.gd")
const MODEL_ASSETS := {"cutlass": "cutlass_01", "buccaneer": "buccaneer_01"}
const MAX_VISUALS := 7
const SHIP_VIEW_LENGTH := 12.0
const SHIP_VIEW_SPACING := 15.0
var _runtime: Node
var _heading: Label
var _status: Label
var _contact_list: VBoxContainer
var _contact_rows: Dictionary = {}
var _contact_key := ""
var _attack: Button
var _rescue: Button
var _retreat: Button
var _clock:=0.0
var _visuals: Array[Node3D]=[]
var _scene: Node3D
var _camera: Camera3D
var _visual_key := ""
func configure(runtime: Node) -> void:
	_runtime=runtime
	position=Vector2(24,120); custom_minimum_size=Vector2(460,340)
	var box:=VBoxContainer.new(); box.add_theme_constant_override("separation",6); add_child(box)
	_heading=Label.new(); _heading.text="Notruf im Orbit"; _heading.add_theme_font_size_override("font_size",UiTokens.FONT_16); box.add_child(_heading)
	_status=Label.new(); _status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; _status.custom_minimum_size=Vector2(450,0); box.add_child(_status)
	_contact_list=VBoxContainer.new(); _contact_list.add_theme_constant_override("separation",3); box.add_child(_contact_list)
	var container:=SubViewportContainer.new(); container.custom_minimum_size=Vector2(450,170); container.stretch=true; box.add_child(container)
	var viewport:=SubViewport.new(); viewport.size=Vector2i(450,170); viewport.own_world_3d=true; viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE; container.add_child(viewport)
	_scene=Node3D.new(); viewport.add_child(_scene)
	_camera=Camera3D.new(); _camera.position=Vector3(0,20,30); _camera.look_at_from_position(_camera.position,Vector3.ZERO); _camera.projection=Camera3D.PROJECTION_ORTHOGONAL; _camera.size=45; _scene.add_child(_camera)
	var light:=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-45,-30,0); light.light_energy=2; _scene.add_child(light)
	_attack=_button(box,"Feindlichen Pallasch angreifen","campaign_space_engage")
	_rescue=_button(box,"Sturmvogel bergen / Pilot kontaktieren","campaign_space_rescue")
	_retreat=_button(box,"Gefecht abbrechen","campaign_space_retreat")
	refresh()
func _button(box:Node,text:String,operation:String) -> Button:
	var button:=Button.new(); button.text=text; button.custom_minimum_size.y=36
	button.pressed.connect(func(): _runtime.call("request_operation",operation,{}); refresh())
	box.add_child(button); return button
func _process(delta:float) -> void:
	_clock+=delta
	if _clock<0.15:return
	_clock=0; refresh()
func refresh() -> void:
	if not is_instance_valid(_runtime):
		hide()
		return
	var state:Dictionary=_runtime.call("get_space_encounter_snapshot")
	visible=not state.is_empty() and not bool(state.get("resolved", false))
	if not visible:return
	if _heading != null: _heading.text = String(state.get("title", "")) if not String(state.get("title", "")).is_empty() else "Notruf im Orbit"
	var contacts: Array = state.get("contacts", [])
	_sync_contact_rows(contacts)
	_sync_visuals(contacts)
	if String(state.get("phase", "")) in ["aborted", "defeat", "victory"]:
		_status.text = "Begegnung beendet · Rückkehr in den Orbit läuft"
		_status.tooltip_text = "Eine verzögerte Rückkehr wird automatisch erneut versucht."
		_attack.disabled = true; _rescue.disabled = true; _retreat.disabled = true
		return
	if state.phase == "entering":
		var feedback: Dictionary = _runtime.call("get_campaign_entry_feedback") if _runtime.has_method("get_campaign_entry_feedback") else {}
		_status.text = "Kampfbereich wird vorbereitet" if feedback.is_empty() or feedback.get("ok", false) else "Kampfbereich noch nicht bereit · Abbruch möglich"
		_status.tooltip_text = ""
		_attack.disabled = true; _rescue.disabled = true; _retreat.disabled = false
		return
	var has_neutral := false
	var alive := 0
	var lines: Array[String] = []
	for contact: Dictionary in contacts:
		if contact.get("role") == "neutral": has_neutral = true
		elif float(contact.get("hull", 0.0)) > 0.0: alive += 1
		lines.append("%s · %s · Hülle %d" % [String(contact.get("display_name", "")), _role_text(contact), int(contact.get("hull", 0.0))])
	if contacts.is_empty():
		lines.append("Pallasch · FEINDLICH · Hülle %d" % int(state.get("cutlass_hull", 0.0)))
		lines.append("Sturmvogel · NEUTRAL · Hülle %d" % int(state.get("buccaneer_hull", 0.0)))
		has_neutral = true
	lines.append("Eigenes Schiff · Hülle %d" % int(state.get("player_hull", 0.0)))
	var situation := "Feind zerstört. Pilot kontaktieren." if state.phase=="rescue_ready" else ("Feuergefecht läuft · %d Feinde aktiv" % alive if bool(state.engaging) and alive > 1 else ("Feuergefecht läuft." if bool(state.engaging) else ("Der Sturmvogel braucht Hilfe!" if has_neutral else "Piraten im Gebiet · %d Feinde" % alive)))
	lines.append(situation)
	# Mit Zeilenliste steht der Rumpf dort mit Balken; der Text bleibt fuer die kurze Lage und Bildschirmleser.
	_status.text = "\n".join(lines) if _contact_list == null else situation
	_status.tooltip_text = "\n".join(lines)
	_attack.text = "Feindlichen Pallasch angreifen" if String(state.get("tier_id", "notruf")) == "notruf" else "Piraten angreifen"
	_attack.disabled=state.phase!="combat" or bool(state.engaging)
	_rescue.visible = has_neutral
	_rescue.disabled=state.phase!="rescue_ready"
	_retreat.disabled=false
	for index in _visuals.size():
		_visuals[index].position.y=sin(float(state.get("seconds", 0.0))*0.5+index*2)*0.8
func _role_text(contact: Dictionary, short := false) -> String:
	if contact.get("role") == "neutral": return "NEUTRAL"
	if float(contact.get("hull", 0.0)) <= 0.0: return "ZERSTÖRT"
	if String(contact.get("faction", "")) != LIVERY.PIRATE_FACTION: return "FEINDLICH"
	return "PIRAT" if short else "PIRAT · FEINDLICH"
## Zeilen nur neu bauen, wenn sich die Kontaktkennungen aendern; sonst nur Werte setzen.
func _sync_contact_rows(contacts: Array) -> void:
	if _contact_list == null: return
	var ids: Array = []
	for contact: Dictionary in contacts: ids.append(String(contact.get("id", "")))
	var key := ",".join(PackedStringArray(ids))
	if key != _contact_key:
		_contact_key = key
		_contact_rows.clear()
		for child in _contact_list.get_children(): child.queue_free()
		for contact: Dictionary in contacts: _contact_rows[String(contact.id)] = _make_row(contact)
		_contact_rows["__player"] = _make_row({"id":"__player", "display_name":"Eigenes Schiff", "role":"player"})
	for contact: Dictionary in contacts: _update_row(_contact_rows.get(String(contact.id)), contact)
	var state: Dictionary = _runtime.call("get_space_encounter_snapshot")
	_update_row(_contact_rows.get("__player"), {"display_name":"Eigenes Schiff", "role":"player", "hull":float(state.get("player_hull", 0.0)), "hull_max":maxf(1.0, float(state.get("player_hull_max", 240.0)))})
func _make_row(contact: Dictionary) -> Dictionary:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation",8)
	var swatch := ColorRect.new(); swatch.custom_minimum_size = Vector2(10, 18); row.add_child(swatch)
	var name_label := Label.new(); name_label.custom_minimum_size = Vector2(220, 0); name_label.clip_text = true; name_label.add_theme_font_size_override("font_size", UiTokens.FONT_14); row.add_child(name_label)
	var bar := ProgressBar.new(); bar.custom_minimum_size = Vector2(130, 16); bar.show_percentage = false; bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(bar)
	var fill := StyleBoxFlat.new(); fill.set_corner_radius_all(3); bar.add_theme_stylebox_override("fill", fill)
	var value := Label.new(); value.custom_minimum_size = Vector2(70, 0); value.add_theme_font_size_override("font_size", UiTokens.FONT_14); row.add_child(value)
	_contact_list.add_child(row)
	return {"row":row, "swatch":swatch, "name":name_label, "bar":bar, "fill":fill, "value":value}
func _update_row(row: Variant, contact: Dictionary) -> void:
	if not row is Dictionary: return
	var hull := float(contact.get("hull", 0.0))
	var hull_max := maxf(1.0, float(contact.get("hull_max", hull)))
	var role := String(contact.get("role", ""))
	var color: Color = UiTokens.TEAL if role == "player" else (UiTokens.AMBER if role == "neutral" else LIVERY.marker_color(String(contact.get("faction", "")), UiTokens.RED))
	row.swatch.color = color if hull > 0.0 else UiTokens.TEXT_DISABLED
	row.fill.bg_color = row.swatch.color
	row.name.text = String(contact.get("display_name", "")) if role == "player" else "%s · %s" % [String(contact.get("display_name", "")), _role_text(contact, true)]
	row.name.add_theme_color_override("font_color", UiTokens.TEXT if hull > 0.0 else UiTokens.TEXT_DISABLED)
	row.bar.max_value = hull_max
	row.bar.value = hull
	row.value.text = "Rumpf %d" % int(hull)
## 3D-Ansicht: je Kontakt ein Modell (hoechstens MAX_VISUALS), Feinde links, Neutrale rechts; Piraten lackiert.
func _sync_visuals(contacts: Array) -> void:
	if _scene == null: return
	var specs: Array = []
	for contact: Dictionary in contacts:
		if specs.size() >= MAX_VISUALS: break
		specs.append([String(contact.get("model", "")), String(contact.get("role", "")), String(contact.get("faction", ""))])
	if contacts.is_empty(): specs = [["cutlass", "hostile", "hostile"], ["buccaneer", "neutral", "neutral"]]
	var key := var_to_str(specs)
	if key == _visual_key: return
	_visual_key = key
	for ship in _visuals: ship.queue_free()
	_visuals.clear()
	# Raster: hoechstens vier je Reihe, Feinde zuerst; jedes Modell auf SHIP_VIEW_LENGTH Einheiten Laenge.
	var columns := mini(specs.size(), 4)
	var rows := int(ceil(float(specs.size()) / 4.0))
	for index in specs.size():
		var spec: Array = specs[index]
		var ship := Node3D.new(); _scene.add_child(ship)
		var column := index % 4
		var row := index / 4
		var in_row := mini(columns, specs.size() - row * 4)
		ship.position.x = (float(column) - float(in_row - 1) * 0.5) * SHIP_VIEW_SPACING
		ship.position.z = (float(row) - float(rows - 1) * 0.5) * SHIP_VIEW_SPACING * 0.8
		var asset := String(MODEL_ASSETS.get(spec[0], ""))
		var visual: Dictionary = SHIP_VISUALS.get_ship(asset) if not asset.is_empty() else {}
		var path := String(visual.get("model_path", ""))
		var packed: Resource = load(path) if not path.is_empty() and ResourceLoader.exists(path) else null
		if packed is PackedScene:
			var model: Node3D = packed.instantiate()
			ship.add_child(model)
			var bounds_size: Variant = visual.get("bounds_size")
			if bounds_size is Array and bounds_size.size() == 3: model.scale = Vector3.ONE * SHIP_VIEW_LENGTH / maxf(0.001, maxf(float(bounds_size[0]), float(bounds_size[2])))
			LIVERY.apply(model, LIVERY.livery_for(spec[2], spec[0]), visual.get("bounds_min"), visual.get("bounds_size"))
		_visuals.append(ship)
	if _camera != null: _camera.size = 26.0 if rows <= 1 else 38.0
