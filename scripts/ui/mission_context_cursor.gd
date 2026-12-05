extends CanvasLayer
## Read-only hover and mission feedback. Clicks submit existing local commands.
const ACTIONS=preload("res://scripts/mission/world_context_action_contract.gd")
const TACTICAL_UI_THEME: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
var _controller: Node
var _view: Node
var _hint: Label
var _target: Dictionary={}
var _elapsed := 0.0
var _owns_cursor := false
var _objective_panel: PanelContainer
var _objective_text: Label
var _objective_progress: ProgressBar
var _objective_action: Button
## Zusatz Paket D (05.12.2026): Auftragskarte steht rechts unter den Karten der rechten Spalte und lässt sich an der Kopfleiste
## verschieben. Die gezogene Position gilt für die ganze Sitzung (auch im nächsten Einsatz) und wird ins Fenster geklemmt.
static var objective_user_position: Vector2 = Vector2.INF
const OBJECTIVE_WIDTH := 350.0
const OBJECTIVE_MARGIN := 16.0
const OBJECTIVE_RIGHT_PANELS := ["../TacticalUI/MissionDropshipPanel", "../TacticalUI/MissionIdentityPanel"]
var _objective_drag_offset := Vector2.INF
func _ready() -> void:
	_controller=get_parent()
	_view=_controller.get_node_or_null("../Primary3DView")
	layer=110
	_hint=Label.new(); _hint.name="WorldContextHint"; _hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override("font_size",16)
	# O10 Runde 2: Hinweis und Auftragskarte im Rahmenstil (Fläche SURFACE_1, Rand LINE, Schrift TEXT, FONT_16).
	var style: StyleBoxFlat = TACTICAL_UI_THEME.new_shadow_box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_12, UiTokens.SPACE_8, UiTokens.SPACE_12, UiTokens.SPACE_8), UiTokens.RADIUS, 8, 2, 0.35)
	_hint.add_theme_stylebox_override("normal",style); _hint.add_theme_color_override("font_color", UiTokens.TEXT); add_child(_hint); _hint.hide()
	_objective_panel=PanelContainer.new(); _objective_panel.name="SatelliteDataFeedback"
	_objective_panel.add_theme_stylebox_override("panel",style)
	add_child(_objective_panel)
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation", UiTokens.SPACE_8);_objective_panel.add_child(column)
	var handle:=Label.new();handle.name="ObjectiveDragHandle";handle.text="⠿  Auftrag";handle.mouse_filter=Control.MOUSE_FILTER_STOP;handle.mouse_default_cursor_shape=Control.CURSOR_MOVE;handle.tooltip_text="Zum Verschieben ziehen"
	handle.add_theme_font_size_override("font_size",UiTokens.FONT_16);handle.add_theme_font_override("font", UiTokens.font_heading());handle.add_theme_color_override("font_color", UiTokens.TEXT_MUTED);handle.gui_input.connect(_on_objective_handle_input);column.add_child(handle)
	_objective_text=Label.new();_objective_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;_objective_text.custom_minimum_size.x=330;_objective_text.add_theme_font_size_override("font_size",UiTokens.FONT_16);_objective_text.add_theme_font_override("font", UiTokens.font_body());_objective_text.add_theme_color_override("font_color", UiTokens.TEXT);column.add_child(_objective_text)
	_objective_progress=ProgressBar.new();_objective_progress.custom_minimum_size.y=8;_objective_progress.show_percentage=false;_objective_progress.add_theme_stylebox_override("background", TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_2, UiTokens.SURFACE_2, 0, Vector4.ZERO, UiTokens.RADIUS_CHIP));_objective_progress.add_theme_stylebox_override("fill", TACTICAL_UI_THEME.new_box(UiTokens.TEAL, UiTokens.TEAL, 0, Vector4.ZERO, UiTokens.RADIUS_CHIP));column.add_child(_objective_progress)
	_objective_action=Button.new();_objective_action.text="Daten sichern vorbereiten";_objective_action.custom_minimum_size.y=UiTokens.H_NORMAL;_objective_action.action_mode=BaseButton.ACTION_MODE_BUTTON_PRESS;UiShellStyle.style_button(_objective_action, UiTokens.SURFACE_2, UiTokens.LINE);column.add_child(_objective_action)
	_objective_action.pressed.connect(func(): queue_interaction("satellite_data"))
	_objective_panel.hide()
func _process(delta: float) -> void:
	_elapsed+=delta
	if _elapsed<.1: return
	_elapsed=0.0
	update_objective_feedback()
	refresh_at(get_viewport().get_mouse_position())
func refresh_at(pointer: Vector2) -> Dictionary:
	_target={}
	if not is_instance_valid(_view): _view=_controller.get_node_or_null("../Primary3DView")
	if not bool(_controller.get("_tactical_ui_visible")) or _view==null or not _controller.call("_can_edit_planning") or _controller.get("preview_mode") or _controller.get("_selected_fireteam_ids").is_empty() or _controller.get("_is_lz_placement_armed") or _controller.get("_is_target_placement_armed") or _controller.call("_is_pointer_over_control",pointer):
		_clear(); return {}
	var candidates: Array=[]
	for card: Dictionary in _controller.call("_get_mission_dropship_card_entries"):
		var id:=String(card.get("craft_id",""))
		if not _controller.call("_is_parked_campaign_dropship",id): continue
		var position: Vector2=_controller.call("_campaign_landed_craft_position",id)
		if position.is_finite(): candidates.append({"id":id,"kind":"ship","label":"Einsteigen","screen_position":_view.call("world_to_screen_position",position)})
	var snapshot: Dictionary=_controller.call("get_mission_interaction_runtime_use_state_snapshot")
	for entry: Dictionary in Array(snapshot.get("interactions",[])):
		if not entry.get("has_marker_position",false): continue
		var blocked:=bool(entry.get("blocked",false))
		candidates.append({"id":String(entry.interaction_id),"kind":"interaction","label":ACTIONS.interaction_label(entry),"entry":entry,"blocked":blocked,"complete":bool(entry.get("complete",false)),"screen_position":_view.call("world_to_screen_position",entry.marker_position)})
	_target=ACTIONS.choose(pointer,candidates)
	if _target.is_empty(): _clear(); return {}
	var blocked:=bool(_target.get("blocked",false))
	_hint.text=String(_target.label)+(" · gesperrt" if blocked else (" · Rechtsklick" if _target.kind=="ship" else " · Linksklick"))
	if bool(_target.get("complete",false)): _hint.text="Daten gesichert · zur Basis zurückbringen" if String(_target.id)=="satellite_data" else "Aktion abgeschlossen"
	elif blocked: _hint.text+="\nAktion derzeit nicht verfügbar"
	elif _target.kind=="interaction" and not bool(_target.entry.get("can_use_now",false)): _hint.text=String(_target.label)+": annähern, dann Linksklick → dann GO"
	elif _target.kind=="interaction": _hint.text+=" → dann GO"
	_hint.position=pointer+Vector2(18,22); _hint.show()
	Input.set_default_cursor_shape(Input.CURSOR_FORBIDDEN if blocked else Input.CURSOR_POINTING_HAND); _owns_cursor=true
	return _target.duplicate(true)
func activate_at(pointer: Vector2) -> Dictionary:
	var target:=refresh_at(pointer)
	if target.is_empty(): return {"handled":false}
	if target.get("complete",false): return {"handled":true,"ok":true,"reason":"already_complete"}
	if target.get("blocked",false): return {"handled":true,"ok":false,"reason":"interaction_blocked"}
	if target.kind=="ship":
		_controller.call("select_mission_dropship_craft",String(target.id))
		var result: Dictionary=_controller.call("request_campaign_extraction",String(target.id))
		_hint.text=String(result.get("message","Einsteigen beauftragt")); return {"handled":true,"ok":bool(result.get("ok",false))}
	return queue_interaction(String(target.id))

func queue_interaction(id: String) -> Dictionary:
	var result:Dictionary=_controller.call("create_selected_mission_interaction_use_intent",id,true)
	if result.get("accepted",false) and not bool(_controller.get("_planning_enabled")):
		_controller.call("execute_selected_fireteam_orders")
	update_objective_feedback()
	return {"handled":true,"ok":bool(result.get("accepted",false)),"reason":String(result.get("blocked_reason",""))}

func update_objective_feedback() -> void:
	if _objective_panel==null:return
	# Nicht bei jeder Aktualisierung hide()/show(): das Verstecken bricht einen gedrueckten Knopf ab.
	if not bool(_controller.get("_tactical_ui_visible")) or bool(_controller.get("_character_overlay_open")):
		_hide_objective_panel();return
	var satellite:Dictionary={}
	for entry:Dictionary in _controller.call("get_mission_interaction_runtime_use_state_snapshot").get("interactions",[]):
		if String(entry.get("interaction_id",""))=="satellite_data":satellite=entry;break
	if satellite.is_empty():
		_hide_objective_panel();return
	if not _objective_panel.visible: _objective_panel.show()
	place_objective_panel()
	var complete:bool=bool(satellite.get("complete",false)) or String(satellite.get("runtime_use_status",""))=="complete"
	var progress:float=float(satellite.get("progress",0))
	var status:=String(satellite.get("runtime_use_status",""))
	var selected_active:bool=false
	for id in _controller.get("_selected_fireteam_ids"):
		selected_active=selected_active or bool(_controller.call("_is_fireteam_runtime_active",String(id)))
	_objective_progress.value=progress*100
	_objective_progress.visible=not complete
	_objective_action.visible=not complete and status!="in_progress"
	_objective_action.disabled=_controller.get("_selected_fireteam_ids").is_empty() or bool(satellite.get("blocked",false)) or status=="in_progress" or not selected_active or not bool(_controller.call("_can_issue_local_commands"))
	if complete:
		_objective_text.text="Daten gesichert\nZum Schiff zurück und einsteigen – es hebt dann ab. Danach von der Basis nach Polisa: Verwaltung → Hochladen."
	elif status=="in_progress":
		_objective_text.text="Daten werden gesichert · %d %%\nTrupp in Reichweite lassen."%roundi(progress*100)
	elif not selected_active:
		_objective_text.text="Satellitendaten bergen\nTrupp landen lassen und auswählen."
	elif status=="interrupted":
		_objective_text.text="Datenaufnahme unterbrochen\nTrupp in Reichweite bringen und erneut vorbereiten."
	elif bool(satellite.get("blocked",false)):
		_objective_text.text="Datenaufnahme gesperrt\nVorherigen Auftragsschritt abschließen."
	else:
		var intent:Dictionary=_controller.get("_last_mission_interaction_use_intent_snapshot")
		var waypoint:Variant=_controller.call("_get_waypoint_from_ref",intent) if intent.get("accepted",false) else null
		if waypoint!=null and String(intent.get("interaction_id",""))=="satellite_data" and String(waypoint.status) in ["pending","active"]:
			_objective_text.text="Datenaufnahme vorbereitet · GO drücken (Taste G)." if String(waypoint.status)=="pending" else "Trupp nähert sich / Datenaufnahme läuft."
		else:
			_objective_text.text="Daten sichern: annähern, dann Linksklick auf den Marker.\nVom begehbaren Nachbarfeld bedienen. Nicht auf das Wrack laufen."

## Standardplatz rechts unter Dropship- und Auftragskarte, sonst die gezogene Position; immer ganz im Fenster und unter der Kopfzeile.
func place_objective_panel() -> void:
	if _objective_panel==null: return
	var view_size:=get_viewport().get_visible_rect().size
	_objective_panel.size=Vector2(OBJECTIVE_WIDTH,_objective_panel.get_combined_minimum_size().y)
	var top:=float(UiShellHeader.HEIGHT)+OBJECTIVE_MARGIN*0.5
	var target:=objective_user_position
	if not target.is_finite():
		var column:=Rect2(view_size.x-OBJECTIVE_WIDTH-OBJECTIVE_MARGIN,0.0,OBJECTIVE_WIDTH,view_size.y)
		var below:=top
		for path in OBJECTIVE_RIGHT_PANELS:
			var panel:=_controller.get_node_or_null(path) as Control
			if panel==null or not panel.is_visible_in_tree(): continue
			var rect:=panel.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,panel.size)
			if rect.intersects(column): below=maxf(below,rect.end.y+OBJECTIVE_MARGIN*0.75)
		target=Vector2(column.position.x,below)
	_objective_panel.position=Vector2(clampf(target.x,0.0,maxf(view_size.x-_objective_panel.size.x,0.0)),clampf(target.y,top,maxf(view_size.y-_objective_panel.size.y,top)))

func _on_objective_handle_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index==MOUSE_BUTTON_LEFT:
		var button:=event as InputEventMouseButton
		_objective_drag_offset=button.global_position-_objective_panel.position if button.pressed else Vector2.INF
		_objective_panel.get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _objective_drag_offset.is_finite():
		objective_user_position=(event as InputEventMouseMotion).global_position-_objective_drag_offset
		place_objective_panel()
		objective_user_position=_objective_panel.position
		_objective_panel.get_viewport().set_input_as_handled()

func _hide_objective_panel() -> void:
	if _objective_panel!=null and _objective_panel.visible: _objective_panel.hide()
const MARKER_DRAG_THRESHOLD := 10.0
var _marker_press_active := false
var _marker_press_position := Vector2.ZERO
## Einheit hat Vorrang; erledigte/gesperrte Marker und fehlende Auswahl verbrauchen keinen Linksklick.
static func marker_consumes_left_click(has_selection: bool, unit_under_pointer: bool, target: Dictionary) -> bool:
	if not has_selection or unit_under_pointer or target.is_empty(): return false
	if String(target.get("kind",""))!="interaction": return false
	return not bool(target.get("complete",false)) and not bool(target.get("blocked",false))
func _left_press_hits_active_marker(position: Vector2) -> bool:
	var has_selection:bool=not _controller.get("_selected_fireteam_ids").is_empty()
	var unit_hit:bool=has_selection and _controller.call("_find_selectable_unit_at_screen_position",position)!=null
	return marker_consumes_left_click(has_selection,unit_hit,refresh_at(position) if has_selection and not unit_hit else {})
func _activate_left_click(position: Vector2) -> void:
	var target:=refresh_at(position)
	if target.is_empty() or String(target.get("kind",""))!="interaction": return
	var entry:Dictionary=target.get("entry",{})
	# Steht ein gewaehlter Trupp schon in Reichweite: sofort starten (wie Klick + GO), sonst nur vormerken.
	if bool(entry.get("can_use_now",false)) and String(entry.get("runtime_use_status",""))=="usable":
		var result:Dictionary=_controller.call("create_selected_mission_interaction_use_intent",String(target.id),true)
		if result.get("accepted",false):
			_controller.call("execute_selected_fireteam_orders")
			update_objective_feedback()
			return
	activate_at(position)
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _marker_press_active:
		var motion:=event as InputEventMouseMotion
		if motion.position.distance_to(_marker_press_position)>=MARKER_DRAG_THRESHOLD:
			# Auswahlrahmen beginnt auf dem Marker: an die normale Auswahl uebergeben.
			_marker_press_active=false
			_controller.call("_begin_selection_interaction",_marker_press_position,false)
		return
	if not (event is InputEventMouseButton): return
	var button_event:=event as InputEventMouseButton
	if button_event.button_index==MOUSE_BUTTON_LEFT and not button_event.pressed:
		if _marker_press_active:
			_marker_press_active=false
			if button_event.position.distance_to(_marker_press_position)>=MARKER_DRAG_THRESHOLD:
				_controller.call("_begin_selection_interaction",_marker_press_position,false)
				return
			_activate_left_click(_marker_press_position)
			get_viewport().set_input_as_handled()
		return
	if not button_event.pressed or button_event.shift_pressed: return
	if button_event.button_index==MOUSE_BUTTON_LEFT:
		# Aktiver Auftragsmarker: Linksklick (ohne Ziehen) loest die Aktion beim Loslassen aus.
		if _left_press_hits_active_marker(button_event.position):
			_marker_press_active=true; _marker_press_position=button_event.position
			get_viewport().set_input_as_handled()
	elif button_event.button_index==MOUSE_BUTTON_RIGHT:
		# Nur das eigene Schiff (Einsteigen) bleibt am Rechtsklick; sonst gilt der normale Bewegungsbefehl.
		var target:=refresh_at(button_event.position)
		if target.is_empty() or String(target.get("kind",""))!="ship": return
		if activate_at(button_event.position).get("handled",false): get_viewport().set_input_as_handled()
func _clear() -> void:
	if _objective_panel!=null and not bool(_controller.get("_tactical_ui_visible")):_hide_objective_panel()
	if _hint!=null: _hint.hide()
	if _owns_cursor: Input.set_default_cursor_shape(Input.CURSOR_ARROW); _owns_cursor=false
func _exit_tree() -> void: _clear()
