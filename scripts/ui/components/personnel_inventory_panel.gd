extends VBoxContainer
## Shared reference inventory. IDs/selection are presentation state only.
signal operation_requested(operation: String, payload: Dictionary)
const SURFACE = preload("res://scripts/meta/operations_drag_surface.gd")
const ITEMS = preload("res://scripts/mission/inventory_transfer_contract.gd")
const SKIN=preload("res://scripts/ui/base_management_skin.gd")
const MENU_ICONS=preload("res://scripts/ui/menu_equipment_icons.gd")
const BADGES=preload("res://scripts/meta/npc_rank_badge_resolver.gd")
const COPY=preload("res://scripts/meta/character_sheet_copy.gd")
const PORTRAITS=preload("res://scripts/meta/portrait_identity_catalog.gd")
const HATCH = preload("res://scripts/ui/components/hatched_slot_background.gd")
const THEME = preload("res://scripts/ui/tactical_ui_theme.gd")
const IDLE_HINT_DRAG := "Gegenstand ziehen · mit Umschalt nur 1 Stück"
const FAR_SHIP_HINT := "Schiffsfracht nur in der Nähe des Schiffs erreichbar."
const PORTRAIT_SIZE := Vector2(112, 140)
const MODEL_HEIGHT := 500.0
## Abstand zwischen der Zeile "Hauptrolle + Eignung" und dem oberen Rand der Figurenvorschau.
const ROLE_LINE_GAP := 6.0
# PC density, user decision 14.11.2026 (home base P6): body slots and storage tiles.
const SLOT_HEIGHT := 60.0
const SLOT_WIDTH_WIDE := 240.0
const SLOT_WIDTH_NARROW := 216.0
const BAG_MIN_HEIGHT := 200.0
const SLOT_ICON := Vector2(48, 48)
const STORAGE_TILE_SIZE := Vector2(110, 64)
const STORAGE_TILE_ICON := 28
const STORAGE_TILE_PADDING := Vector2(6, 4)
const LABELS := {"suit":"Anzug","armor_light":"Leichte Rüstung","armor_medium":"Mittlere Rüstung","armor_heavy":"Schwere Rüstung","rifle":"Sturmgewehr","smg":"Maschinenpistole","sniper":"Scharfschützengewehr","rail_gun":"Railgun","rocket_launcher":"Raketenwerfer","medictool":"Sanitätsgerät","ore":"Erz","salvage":"Bergungsgut","pistol":"Pistole","a_benit":"A-Benit","b_benit":"B-Benit","c_benit":"C-Benit","satellite_chip":"Satellitenchip","outpost_chip":"Außenpostenchip","c_benit_crate":"C-Benit-Kiste","mining_tool":"Hand-Mining-Tool","salvage_tool":"Bergungswerkzeug","backpack":"Rucksack","ammo_light":"Magazin leicht","ammo_rifle":"Magazin Gewehr","ammo_rail":"Schienenladung","ammo_rocket":"Rakete","none":"Leer","cargo_crate":"Frachtkiste","food":"Nahrung","medical_supplies":"Medizinische Güter","bandage":"Verbandsmaterial","luxury_goods":"Genussmittel","stim":"Stims","heilkraeuter":"Heilkräuter","duenger":"Dünger","aufputschmittel":"Aufputschmittel"}
var _rest: CheckButton
var _signature := ""
var _unit_id := ""
var _craft_id := ""
var _selection: Dictionary = {}
var _slots: Control
var _body_preview:Control
var _body_frame:Panel
var _containers: HFlowContainer
var _selected: Label
var _amount: SpinBox
var _target: OptionButton
var _slot_target: OptionButton
var _transfer: Button
var _equip: Button
var _remove_backpack: Button
var _remove_armor: Button
var _bodies: Dictionary = {}
var _rest_row:HBoxContainer
var _identity:HBoxContainer
var _identity_portrait:TextureRect
var _identity_name:Label
var _main_role:Label
var _secondary_role:Label
var _condition:Label
var _readiness:Label
var _badges:HBoxContainer
var _role_line:HFlowContainer
var _identity_signature:String=""
var _bag_preview:PanelContainer
var _bag_grid:GridContainer
var _bag_heading: Label
var _personal_storage: Dictionary = {}
var _accessible:Array=[]
var _equipment_allowed := true
## Paket O7: Lager-Teil (Kaesten, Auswahlzeile, Verschieben, Anlegen) kann als eigener Block in die Lager-Spalte wandern.
var _transfer_row: HFlowContainer
var _equip_row: HFlowContainer
## Ausserhalb des Baums gehaltene alte Zeilen (nur Heimatbasis, siehe detach_storage); freigegeben mit dem Panel.
var _offscreen_rows: Array[Control] = []
var _storage_area: VBoxContainer
var _storage_width := 0.0
var _storage_height := 0.0
## Raster-Kacheln der Lager-Spalte: "<behaelter>|<gegenstand>" -> Kachel (fuer die Auswahl-Markierung).
var _raster_tiles: Dictionary = {}
const RASTER_COLUMNS := 5
const RASTER_MIN_CELL := 64.0
const RASTER_MAX_CELL := 120.0
## Feste Hoehen in der Lager-Spalte ausser den Rastern: zwei Kopfzeilen, Hinweiszeile, Abstaende (die Leiste entfiel am 06.12.).
const RASTER_FIXED_HEIGHT := 140.0
const STORAGE_GRID_GAP := 6

## Gesetzt von der Heimatbasis-Spalte: unter 820 Breite steht der Block für Rüstungsfach und Rucksack unter den Fächern statt rechts neben der Figur.
var bag_below_when_narrow := false

static func get_preferred_character_column_width(viewport_width: float) -> float:
	if viewport_width >= 1500:
		return 850
	return clampf(viewport_width * 0.52, 360, 660)

func _ready() -> void:
	add_theme_constant_override("separation",10)
	_slots=Control.new();_slots.name="EquipmentBody";_slots.custom_minimum_size=Vector2(360,508);add_child(_slots)
	_body_frame=Panel.new();_body_frame.mouse_filter=Control.MOUSE_FILTER_IGNORE;_body_frame.show_behind_parent=true;SKIN.panel(_body_frame,true);_slots.add_child(_body_frame)
	_body_preview=preload("res://scripts/ui/components/personnel_body_preview.gd").new();_slots.add_child(_body_preview)
	_build_identity()
	_bag_preview=SURFACE.new();_bag_preview.name="CarriedBackpack";SKIN.panel(_bag_preview,true);_slots.add_child(_bag_preview)
	var bag_body:=VBoxContainer.new();_bag_preview.add_child(bag_body)
	_bag_heading = Label.new()
	_bag_heading.name = "CarriedStorageHeading"
	SKIN.label(_bag_heading, 15)
	bag_body.add_child(_bag_heading)
	var bag_scroll:=ScrollContainer.new();bag_scroll.custom_minimum_size.y=110;bag_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;bag_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;bag_scroll.mouse_filter=Control.MOUSE_FILTER_PASS;bag_body.add_child(bag_scroll)
	_bag_grid=GridContainer.new();_bag_grid.columns=2;bag_scroll.add_child(_bag_grid)
	_bag_preview.payload_dropped.connect(_drop_to_personal)
	_slots.draw.connect(_draw_equipment_guides)
	_slots.resized.connect(_layout_body_slots)
	_containers=HFlowContainer.new(); add_child(_containers)
	_containers.add_theme_constant_override("h_separation",12)
	_selected=Label.new(); _selected.text="Gegenstand anklicken oder ziehen"; add_child(_selected)
	SKIN.label(_selected,15,true)
	_selected.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var row:=HFlowContainer.new(); add_child(row); _transfer_row=row; row.name="TransferRow"
	_amount=SpinBox.new(); _amount.min_value=1; _amount.max_value=200; _amount.value=1; row.add_child(_amount)
	_target=OptionButton.new(); row.add_child(_target)
	_transfer=Button.new(); _transfer.text="Verschieben →"; row.add_child(_transfer)
	SKIN.button(_transfer)
	_transfer.pressed.connect(func(): _move(String(_selection.get("source_container_id","")),String(_selection.get("item_id","")),String(_target.get_item_metadata(_target.selected)),int(_amount.value)) if _target.selected>=0 else null)
	var equipment_row:=HFlowContainer.new(); add_child(equipment_row); _equip_row=equipment_row; equipment_row.name="EquipRow"
	_slot_target=OptionButton.new(); equipment_row.add_child(_slot_target)
	for spec in [["armor","Rüstung"],["weapon_1","Primär"],["weapon_2","Sekundär"],["backpack","Rucksack"]]:
		_slot_target.add_item(spec[1]); _slot_target.set_item_metadata(_slot_target.item_count-1,spec[0])
	_equip=Button.new(); _equip.text="Anlegen"; equipment_row.add_child(_equip)
	SKIN.button(_equip,true)
	_equip.pressed.connect(func(): _wear(_selection,String(_slot_target.get_item_metadata(_slot_target.selected))))
	var help := preload("res://scripts/ui/campaign_context_help.gd").new()
	help.top_level = true
	# Review HU3: am Panel selbst, nicht an _slots (der Neuaufbau gibt die Kinder von _slots frei).
	add_child(help)
	help.bind_target(_equip, "campaign.equip")
	help.bind_target(_transfer, "campaign.transfer")
	_remove_backpack = Button.new()
	_remove_backpack.name = "UnequipBackpack"
	_remove_backpack.text = "Rucksack ablegen"
	_remove_backpack.tooltip_text = "Leeren Rucksack in den ausgewählten Container legen."
	_remove_backpack.hide()
	SKIN.button(_remove_backpack)
	equipment_row.add_child(_remove_backpack)
	_remove_backpack.pressed.connect(func():
		if _target.selected >= 0:
			_wear({"source_container_id": _target.get_item_metadata(_target.selected), "item_id": "none"}, "backpack"))
	_remove_armor = Button.new()
	_remove_armor.name = "UnequipArmor"
	_remove_armor.text = "Rüstung ablegen"
	_remove_armor.tooltip_text = "Rüstung in den ausgewählten Container legen; der Anzug bleibt getragen."
	_remove_armor.hide()
	SKIN.button(_remove_armor)
	equipment_row.add_child(_remove_armor)
	_remove_armor.pressed.connect(func():
		if _target.selected >= 0:
			_wear({"source_container_id": _target.get_item_metadata(_target.selected), "item_id": "suit"}, "armor"))

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for row: Control in _offscreen_rows:
			if is_instance_valid(row):
				row.free()


func update_snapshot(inventory: Dictionary, unit: Dictionary, craft_id: String, accessible: Array, equipment_allowed: bool=true, actor:Node=null) -> void:
	_update_identity(unit)
	_accessible=accessible
	_inventory_data=inventory
	var next_id := String(unit.get("id",""))
	var selected_source := String(_selection.get("source_container_id",""))
	var selected_item := String(_selection.get("item_id",""))
	var selected_stock: Dictionary = Dictionary(Dictionary(inventory.get(selected_source,{})).get("items",{}))
	if next_id != _unit_id or not accessible.has(selected_source) or int(selected_stock.get(selected_item,0)) <= 0:
		_selection.clear()
		if _selected != null: _selected.text = IDLE_HINT_DRAG if _storage_area != null else "Gegenstand anklicken oder ziehen"
	_unit_id=next_id; _craft_id=craft_id
	var signature:=JSON.stringify([inventory,unit.get("loadout",{}),unit.get("portrait_id",""),unit.get("portrait_path",""),_unit_id,craft_id,accessible,equipment_allowed,actor.get_instance_id() if actor!=null else 0])
	if signature==_signature: return
	_signature=signature
	for child in _slots.get_children():
		if child not in [_body_preview,_body_frame,_identity,_bag_preview]:
			_slots.remove_child(child);child.queue_free()
	for child in _containers.get_children():
		_containers.remove_child(child);child.queue_free()
	_target.clear(); _bodies.clear(); _raster_tiles.clear()
	var loadout: Dictionary=unit.get("loadout",{})
	var personal_id := "unit:" + _unit_id + ":backpack"
	_personal_storage = inventory.get(personal_id, {})
	var has_armor_slot := _personal_storage.has("armor_chip_capacity")
	var backpack_option := _slot_target.item_count - 1
	_slot_target.set_item_disabled(backpack_option, not has_armor_slot or not equipment_allowed)
	if _slot_target.selected == backpack_option and _slot_target.is_item_disabled(backpack_option):
		_slot_target.select(0)
	_remove_backpack.visible = has_armor_slot and equipment_allowed and int(_personal_storage.capacity) > 0
	_remove_backpack.disabled = not accessible.has(personal_id)
	_equipment_allowed = equipment_allowed
	_refresh_bag_preview()
	_body_preview.call("update_actor",actor,loadout,unit)
	for spec in [["armor","Rüstung"],["weapon_1","Primär"],["weapon_2","Sekundär"]]:
		var key: String=spec[0]
		var item: String=ITEMS.item_from_slot(key,String(loadout.get(key,"none")))
		var slot: PanelContainer=SURFACE.new(); slot.name="InventorySlot_"+key
		slot.add_theme_stylebox_override("panel",SKIN.box(SKIN.CARD,4))
		slot.accepted_type="inventory_item" if equipment_allowed else ""; slot.custom_minimum_size=Vector2(130,SLOT_HEIGHT); _slots.add_child(slot)
		var slot_body:=HBoxContainer.new(); slot_body.mouse_filter=Control.MOUSE_FILTER_IGNORE; slot.add_child(slot_body)
		var icon:=TextureRect.new(); icon.texture=_item_icon(item); icon.custom_minimum_size=SLOT_ICON; icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; icon.mouse_filter=Control.MOUSE_FILTER_IGNORE; slot_body.add_child(icon)
		var label:=Label.new(); label.text=spec[1]+"\n"+String(LABELS.get(item,item));label.custom_minimum_size.x=130;label.add_theme_font_size_override("font_size",16);label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; label.mouse_filter=Control.MOUSE_FILTER_IGNORE; slot_body.add_child(label)
		slot.payload_dropped.connect(func(data:Dictionary): _wear(data,key))
		slot.set_meta("slot_label", String(spec[1]))  # Grund-Marke beim ungueltigen Ziehen: "Passt nicht: Rüstung"
		if _storage_area!=null: slot.add_theme_stylebox_override("panel",THEME.new_box(UiTokens.SURFACE_3,UiTokens.LINE,1,Vector4(8,6,8,6)))
		# O7 Einrasten: das Fach zeigt RED, wenn der Gegenstand laut Gegenstandsvertrag nicht hineinpasst (Besitzer prueft weiter).
		slot.drop_validator=func(data:Dictionary)->bool: return ITEMS.compatible(String(data.get("item_id","")),key)
		# O7 Leeren per Ziehen: nur Faecher, die die Regel leeren kann (Ruestung -> Anzug, Sekundaer -> leer); Primaer wird nur getauscht.
		var removable: bool = equipment_allowed and ((key=="armor" and item!="suit") or (key=="weapon_2" and item!="none"))
		slot.drag_payload={"type":"equipped_item","slot":key,"item_id":item,"label":String(LABELS.get(item,item))} if removable else {}
		slot.mouse_default_cursor_shape=Control.CURSOR_DRAG if removable else Control.CURSOR_ARROW
		if removable: slot.tooltip_text="%s · in ein Lager ziehen zum Ablegen" % String(LABELS.get(item,item))
		elif key=="weapon_1" and equipment_allowed: slot.tooltip_text="Primärwaffe tauschen: eine andere Waffe hierher ziehen"
		# Der getragene Anzug ist belegt (Grundausstattung, zaehlt als Basisruestung): keine graue Schraffur wie bei einem leeren Fach,
		# das Fach bleibt aber Ablageziel fuer eine bessere Ruestung.
		if key=="armor" and item=="suit":
			slot.tooltip_text="Anzug · Grundausstattung. Eine Rüstung hierher ziehen, um sie zu ersetzen." if equipment_allowed else "Anzug · Grundausstattung"
		elif equipment_allowed and item=="none":
			_add_hatch(slot, label)
	_layout_body_slots()
	var personal_label := "Persönlicher Stauraum" if has_armor_slot else "Rucksack"
	for spec in [["base:homebase","Basislager"],["craft:"+craft_id,"Schiffsfracht"],[personal_id, personal_label]]:
		var id: String=spec[0]
		var data: Dictionary=inventory.get(id,{})
		var box: PanelContainer=SURFACE.new(); box.name="Inventory_"+id.validate_node_name(); box.accepted_type="inventory_item"; box.custom_minimum_size=Vector2(280 if id=="base:homebase" else 200,160); _containers.add_child(box)
		# O7: Kaesten nehmen auch ein aus einem Fach gezogenes Ausruestungsteil an (Ablegen in diesen Kasten).
		box.accept_any=true
		box.drop_validator=func(data:Dictionary)->bool: return _storage_accepts(data) and String(data.get("source_container_id",""))!=id
		if id == personal_id: box.payload_dropped.connect(_drop_to_personal)
		else: box.payload_dropped.connect(func(item:Dictionary): _unequip_to(item,id) if String(item.get("type",""))=="equipped_item" else _drop_to(item,id))
		# Lager-Spalte: mehr als halbe Breite -> je Zeile ein Kasten, der sich auf die volle Breite streckt.
		if _storage_area!=null: box.custom_minimum_size=Vector2(_storage_width*0.6,0); box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		SKIN.panel(box,true)
		var body:=VBoxContainer.new(); box.add_child(body); _bodies[id]=body
		var header := Label.new()
		header.text = _carried_storage_title(data) if id == personal_id else "%s · %d/%d" % [spec[1], ITEMS.used(data.get("items", {})), int(data.get("capacity", 0))]
		body.add_child(header)
		if id=="base:homebase":header.text=header.text.replace("Basislager","Basislager · frei");header.tooltip_text="Freier Lagerbestand. Getragene Gegenstände stehen ausschließlich an der Person und werden hier nicht mitgezählt."
		SKIN.label(header,15)
		var allowed: bool=accessible.has(id)
		# M6b (B4): im Einsatz bleibt die Schiffsfracht auch ausser Reichweite sichtbar, mit dem Hinweis statt des Bestands.
		var far_ship: bool = not equipment_allowed and not allowed and craft_id != "" and id == "craft:" + craft_id
		# O7: ohne gewaehlte Person bleibt das Lager sichtbar (nur lesen), statt leer zu wirken.
		var nobody: bool = _unit_id.is_empty() and _storage_area != null
		if not equipment_allowed and id!="unit:"+_unit_id+":backpack" and not allowed and not far_ship and not nobody:box.hide()
		if nobody and id=="unit::backpack": box.hide()
		if not allowed:
			var locked:=Label.new(); locked.text=FAR_SHIP_HINT if far_ship else ("Zum Ziehen erst links eine Person wählen" if nobody else "Hier nicht erreichbar"); locked.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; body.add_child(locked)
			if far_ship: data={"items":{}}  # statt der Schiffsfracht nur der Hinweis
		else:
			_target.add_item(spec[1]); _target.set_item_metadata(_target.item_count-1,id)
		if _storage_area!=null:
			# Korrektur 1: Lager als Raster gleich grosser quadratischer Faecher, Kopfzeile mit Belegung.
			box.add_theme_stylebox_override("panel",THEME.new_box(Color(UiTokens.INK,0.0),Color(UiTokens.INK,0.0),0))
			if id!=personal_id: header.text="%s · %d / %d" % [spec[1], ITEMS.used(data.get("items", {})), int(data.get("capacity", 0))]
			header.add_theme_font_override("font",UiTokens.font_heading())
			header.add_theme_font_size_override("font_size",UiTokens.FONT_16)
			header.autowrap_mode=TextServer.AUTOWRAP_OFF
			for child in body.get_children():
				if child is Label and child!=header: child.add_theme_font_size_override("font_size",UiTokens.FONT_14)
			if id!=personal_id:
				# Korrektur 2: Kopfzeile mit Zeichen, Name links und Zaehler rechts ("26 / 200"); die alte Zeile bleibt als Text fuer Pruefer.
				header.visible=false
				var head:=HBoxContainer.new(); head.name="RasterHeader"; head.add_theme_constant_override("separation",UiTokens.SPACE_8); body.add_child(head); body.move_child(head,0)
				head.add_child(UiShellIcons.icon_rect("inventory" if id=="base:homebase" else "mission",20,UiTokens.TEXT_MUTED))
				var head_name:=Label.new(); head_name.text=String(spec[1]); head_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				head_name.add_theme_font_override("font",UiTokens.font_heading()); head_name.add_theme_font_size_override("font_size",UiTokens.FONT_16); head.add_child(head_name)
				var head_count:=Label.new(); head_count.name="RasterCount"; head_count.text="%d / %d" % [ITEMS.used(data.get("items", {})), int(data.get("capacity", 0))]
				head_count.add_theme_font_override("font",UiTokens.font_heading()); head_count.add_theme_font_size_override("font_size",UiTokens.FONT_16); head_count.add_theme_color_override("font_color",UiTokens.TEXT); head.add_child(head_count)
			if not far_ship and id!=personal_id: _build_raster(body,box,id,String(spec[1]),Dictionary(data.get("items",{})),allowed)
			continue
		var grid:=GridContainer.new(); grid.columns=2; body.add_child(grid)
		for item in Dictionary(data.get("items",{})):
			var source: PanelContainer=SURFACE.new(); source.drag_payload={"type":"inventory_item","source_container_id":id,"item_id":item,"label":String(LABELS.get(item,item))} if allowed else {}; grid.add_child(source)
			var button:=Button.new(); button.text="%s\n× %d" % [String(LABELS.get(item,item)).replace("Maschinenpistole","Maschinen-\npistole").replace("Sanitätsgerät","Sanitäts-\ngerät").replace("Scharfschützengewehr","Scharfschützen-\ngewehr").replace("Bergungswerkzeug","Bergungs-\nwerkzeug"),int(data.items[item])]; button.icon=_item_icon(String(item)); button.expand_icon=true; button.add_theme_constant_override("icon_max_width",42); button.custom_minimum_size=STORAGE_TILE_SIZE; button.autowrap_mode=TextServer.AUTOWRAP_WORD; button.disabled=not allowed; source.add_child(button); source.forward_drag_from(button)
			SKIN.button(button);button.custom_minimum_size.y=STORAGE_TILE_SIZE.y;button.add_theme_font_size_override("font_size",14);button.add_theme_constant_override("icon_max_width",STORAGE_TILE_ICON);button.text=button.text.replace(" Rüstung","\nRüstung")
			if not id.begins_with("unit:"): _compact_tile(button)
			if id.begins_with("unit:"):
				button.name="BackpackItem_"+String(item)+"_List";button.text="" if button.icon != null else String(LABELS.get(item,item));button.custom_minimum_size=Vector2(64,64);button.add_theme_constant_override("icon_max_width",52);button.tooltip_text="%s × %d"%[String(LABELS.get(item,item)),int(data.items[item])]
			button.pressed.connect(func(): _selection={"source_container_id":id,"item_id":item}; _selected.text=String(LABELS.get(item,item))+" · "+String(spec[1]))
		if Dictionary(data.get("items",{})).is_empty() and not far_ship:
			if allowed and equipment_allowed: _add_hatch(box)
			var empty:=Label.new(); empty.text="Leer · Gegenstand hierher ziehen"; empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; body.add_child(empty)
	_transfer.disabled=accessible.is_empty(); _equip.disabled=accessible.is_empty() or not equipment_allowed
	_remove_armor.visible = equipment_allowed and String(loadout.get("armor", "suit")) != "suit"
	_remove_armor.disabled = accessible.is_empty()
	_layout_body_slots()

## Graue Schraffur (eigener Baustein, keine Mausereignisse) fuer ein leeres Fach, in das man etwas ziehen kann; Aufschrift ausgegraut.
func _add_hatch(target: Control, label: Label = null) -> void:
	# Leute und Material (Korrektur 3): statt Schraffur eine ruhige leere Flaeche wie ein leeres Lagerfach (Merker "o7_empty").
	if _storage_area != null:
		target.add_theme_stylebox_override("panel", THEME.new_box(Color(UiTokens.INK, 0.55), Color(UiTokens.INK, 0.0), 0, Vector4(8, 6, 8, 6)))
		target.set_meta("o7_empty", true)
		if label != null:
			label.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
		return
	var hatch: Control = HATCH.new()
	target.add_child(hatch)
	if label != null:
		# Leute und Material (Korrektur 2): Schrift auf der Schraffur hell genug (TEXT_MUTED statt der Schraffurfarbe).
		label.add_theme_color_override("font_color", UiTokens.TEXT_MUTED if _storage_area != null else HATCH.MUTED_TEXT)

func _compact_tile(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		if style == null: continue
		style.content_margin_left = STORAGE_TILE_PADDING.x; style.content_margin_right = STORAGE_TILE_PADDING.x
		style.content_margin_top = STORAGE_TILE_PADDING.y; style.content_margin_bottom = STORAGE_TILE_PADDING.y
		button.add_theme_stylebox_override(state, style)

func _layout_body_slots() -> void:
	if _identity == null or _bag_preview == null:
		return
	var width := maxf(_slots.size.x, 360)
	var wide := width >= 700
	var stacked := width < 500
	var left := 190.0 if stacked else 314.0
	var show_bag := width >= 820
	_identity.position = Vector2(12, 10)
	var header_width := width - 24 if stacked else minf(width - 24, 455.0)
	_identity.size = Vector2(header_width, 0)
	var slots_top := _identity.position.y + _identity.size.y + 12
	var model_top := slots_top if stacked else maxf(4.0, _identity.size.y - 92.0)
	# Punkt 4 (06.12.): die Figur beginnt erst unter der Zeile "Hauptrolle + Eignung", damit die Zeichen nicht in den Helm ragen.
	# Lage der Zeile im Kopfblock (ohne globale Rechtecke, die vor dem ersten Sortieren veraltet sein koennen).
	if not stacked and _role_line != null and _role_line.is_inside_tree():
		var role_bottom := _role_line.position.y + _role_line.size.y + (_role_line.get_parent() as Control).position.y
		model_top = maxf(model_top, _identity.position.y + minf(role_bottom, _identity.size.y) + ROLE_LINE_GAP)
	var model_space := width - left - (180 if show_bag else 12)
	var body_size := Vector2(minf(model_space, 370), MODEL_HEIGHT)
	_body_preview.custom_minimum_size = body_size
	_body_preview.position = Vector2(left + (model_space - body_size.x) * 0.5, model_top)
	_body_preview.size = body_size
	var bag_below := bag_below_when_narrow and not show_bag
	_bag_preview.visible = show_bag or bag_below
	_bag_preview.position = Vector2(width - 172, 148)
	_bag_preview.size = Vector2(164, 300)
	var bag_body:Node=_bodies.get("unit:"+_unit_id+":backpack")
	if bag_body!=null:(bag_body.get_parent() as Control).visible=not _bag_preview.visible
	var slot_y := slots_top
	for key:String in ["armor","weapon_1","weapon_2"]:
		var slot:=_slots.get_node_or_null("InventorySlot_"+key) as Control
		if slot==null:continue
		var icon:TextureRect=slot.get_child(0).get_child(0)
		icon.custom_minimum_size=SLOT_ICON
		var label:Label=slot.get_child(0).get_child(1)
		label.custom_minimum_size.x=130 if wide else 100;label.add_theme_font_size_override("font_size",16 if wide else 14)
		var slot_width := minf(left - 24, SLOT_WIDTH_WIDE if wide else SLOT_WIDTH_NARROW)
		slot.custom_minimum_size = Vector2(slot_width, SLOT_HEIGHT)
		slot.size = slot.custom_minimum_size
		slot.position = Vector2(12, slot_y)
		slot_y += slot.size.y + 4
	var height := maxf(model_top + MODEL_HEIGHT + 4, slot_y + 6)
	if bag_below:
		# Schmale Spalte: Rüstungs-/Munitionsfach und Rucksack stehen in der Fächerspalte direkt unter dem Sekundär-Fach,
		# so schmal wie die Fächer und neben der Figur; die Gesamthöhe wächst dadurch nicht.
		var bag_height := maxf(BAG_MIN_HEIGHT, model_top + MODEL_HEIGHT - slot_y)
		# Leute und Material (Korrektur 1): der Block ist nur so hoch wie sein Inhalt.
		if _storage_area != null:
			bag_height = _bag_preview.get_combined_minimum_size().y
		_bag_preview.position = Vector2(12, slot_y)
		_bag_preview.size = Vector2(minf(left - 24, SLOT_WIDTH_WIDE if wide else SLOT_WIDTH_NARROW), bag_height)
		height = maxf(height, slot_y + bag_height + 6)
	_slots.custom_minimum_size.y = height
	_body_frame.size = Vector2(width, height)
	_slots.queue_redraw()

func _build_identity() -> void:
	_identity = HBoxContainer.new()
	_identity.name = "SharedPersonnelIdentity"
	_identity.add_theme_constant_override("separation", 12)
	_slots.add_child(_identity)
	_identity.minimum_size_changed.connect(_layout_body_slots, CONNECT_DEFERRED)

	_identity_portrait = TextureRect.new()
	_identity_portrait.name = "IdentityPortrait"
	PORTRAITS.apply_texture_rect_contract(_identity_portrait, "character_sheet")
	_identity_portrait.custom_minimum_size = PORTRAIT_SIZE
	_identity_portrait.set_meta("portrait_target_size", PORTRAIT_SIZE)
	_identity_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_identity.add_child(_identity_portrait)

	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.add_theme_constant_override("separation", 3)
	_identity.add_child(facts)
	var name_line := HFlowContainer.new()
	name_line.name = "PersonnelNameLine"
	name_line.add_theme_constant_override("h_separation", 14)
	facts.add_child(name_line)
	_identity_name = _identity_label(name_line, "IdentityName", 22)
	_identity_name.autowrap_mode = TextServer.AUTOWRAP_OFF
	_identity_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rest_row=HBoxContainer.new();_rest_row.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN;_rest_row.add_theme_constant_override("separation",4);name_line.add_child(_rest_row)
	_rest=CheckButton.new(); _rest.name="AutomaticRest"; _rest.text="";_rest.custom_minimum_size=Vector2(48,28); _rest_row.add_child(_rest)
	var rest_label:=Label.new();rest_label.text="Automatisch ruhen";SKIN.label(rest_label,15);rest_label.autowrap_mode=TextServer.AUTOWRAP_OFF;_rest_row.add_child(rest_label)
	_rest.tooltip_text="Bei Leerlauf an der Basis ein Bett aufsuchen. Ausschalten, um die Person stehen zu lassen."
	_rest.toggled.connect(func(enabled:bool): operation_requested.emit("base_auto_rest",{"unit_id":_unit_id,"enabled":enabled}))
	# Playtest 06.12. (Punkt 4): Eignungszeichen direkt neben "Hauptrolle", nicht in der Statuszeile neben der Figur.
	# _layout_body_slots setzt die Figur unter diese Zeile, damit Zeichen und Helm sich nicht ueberschneiden.
	_role_line = HFlowContainer.new()
	_role_line.name = "PrimaryRoleLine"
	_role_line.add_theme_constant_override("h_separation", 10)
	facts.add_child(_role_line)
	_main_role = _identity_label(_role_line, "PrimaryRole", 15)
	_main_role.autowrap_mode = TextServer.AUTOWRAP_OFF
	_main_role.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_badges = HBoxContainer.new()
	_badges.name = "PersonnelBadges"
	_badges.add_theme_constant_override("separation", 5)
	_role_line.add_child(_badges)
	_secondary_role = _identity_label(facts, "SecondaryRole", 15)
	_condition = _identity_label(facts, "PersonnelCondition", 15)
	_condition.autowrap_mode = TextServer.AUTOWRAP_OFF
	_readiness = _identity_label(facts, "ReadinessStatus", 14)
	_readiness.add_theme_color_override("font_color", SKIN.CYAN)

func _identity_label(facts: Container, node_name: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	SKIN.label(label, font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	facts.add_child(label)
	return label

func _update_identity(unit: Dictionary) -> void:
	var main := COPY.text(String(unit.get("primary_role", unit.get("role", ""))))
	var secondary := COPY.text(String(unit.get("secondary_role", "")))
	var condition := COPY.text(String(unit.get("condition", "")))
	var status := COPY.text(String(unit.get("status", condition)))
	var signature := JSON.stringify([unit.get("name", ""), main, secondary, condition, status,
		unit.get("portrait_id", ""), unit.get("portrait_path", ""), unit.get("badges", [])])
	if signature == _identity_signature:
		return
	_identity_signature = signature
	_identity_portrait.texture = PORTRAITS.load_texture(String(unit.get("portrait_id", "")), String(unit.get("portrait_path", "")))
	_identity_name.text = String(unit.get("name", ""))
	_main_role.text = "Hauptrolle: " + (main if not main.is_empty() else "—")
	_secondary_role.text = "Nebenrolle: " + (secondary if not secondary.is_empty() else "—")
	_condition.text = "Status: " + status
	_condition.visible = not status.is_empty()
	# O7 Korrektur 3: Verwundung als RED-Marke auch an der Personenkarte.
	_condition.add_theme_color_override("font_color", UiTokens.RED if status.contains("erwundet") else SKIN.CREAM)
	_readiness.text = "Bereitschaft: " + condition
	_readiness.visible = not condition.is_empty() and condition != status
	for child in _badges.get_children():
		_badges.remove_child(child)
		child.queue_free()
	if not Array(unit.get("badges", [])).is_empty():
		# Die Symbole sind Eignungsabzeichen (Rolle, fuer die die Person taugt); die Beschriftung erklaert sie, Tooltip nennt Werte.
		var caption := Label.new()
		caption.name = "BadgesCaption"
		caption.text = "Eignung:"
		SKIN.label(caption, UiTokens.FONT_14, true)
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_PASS
		caption.tooltip_text = "Eignungsabzeichen: für welche Rollen die Person taugt. Mit der Maus auf ein Symbol zeigen für Einzelheiten."
		_badges.add_child(caption)
	for badge: Dictionary in unit.get("badges", []):
		var path := String(badge.get("path", ""))
		var texture := load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
		var indicator: Control
		if texture != null:
			var icon := TextureRect.new()
			icon.name = "RankBadge_" + String(badge.get("badge_key", badge.get("badge_id", "")))
			icon.texture = texture
			icon.custom_minimum_size = Vector2(23, 23)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			indicator = icon
		else:
			var label := Label.new()
			label.text = String(badge.get("label", ""))
			SKIN.label(label, 14)
			indicator = label
		indicator.mouse_filter = Control.MOUSE_FILTER_PASS
		indicator.tooltip_text = BADGES.format_badge_tooltip(badge)
		BADGES.apply_badge_help_metadata(indicator, badge)
		_badges.add_child(indicator)
	_badges.visible = _badges.get_child_count() > 0


func _carried_storage_title(data: Dictionary) -> String:
	var capacity := int(data.get("capacity", 0))
	var backpack := "Rucksack · %d/%d" % [ITEMS.backpack_slots_used(data), capacity]
	if not data.has("armor_chip_capacity"):
		return backpack
	var suit_capacity := int(data.armor_chip_capacity)
	var suit_used := ITEMS.compartment_used(data)
	return "Rüstungsfach (%d/%d)\n%s" % [suit_used, suit_capacity, backpack if capacity > 0 else "Kein Rucksack"]

func _refresh_bag_preview()->void:
	_bag_heading.text = _carried_storage_title(_personal_storage)
	var carried_items: Dictionary = _personal_storage.get("items", {})
	for child:Node in _bag_grid.get_children():_bag_grid.remove_child(child);child.queue_free()
	var id:String="unit:"+_unit_id+":backpack"
	var allowed:bool=_accessible.has(id)
	_bag_preview.accepted_type="inventory_item" if allowed else ""
	var old_hatch:=_bag_preview.get_node_or_null("Hatch")
	if old_hatch!=null:_bag_preview.remove_child(old_hatch);old_hatch.queue_free()
	if _storage_area!=null:
		# Korrektur 3: belegter Block als Flaeche SURFACE_3, leerer Block als ruhige Flaeche (setzt _add_hatch).
		if _bag_preview.has_meta("o7_empty"): _bag_preview.remove_meta("o7_empty")
		_bag_preview.add_theme_stylebox_override("panel",THEME.new_box(UiTokens.SURFACE_3,UiTokens.LINE,1,Vector4(10,8,10,8)))
	if allowed and carried_items.is_empty():_add_hatch(_bag_preview,_bag_heading)
	else:_bag_heading.remove_theme_color_override("font_color")
	# Punkt 5 (06.12.): Rucksack ablegen per Ziehen. Ein getragener, leerer Rucksack laesst sich als Ganzes in ein Lager ziehen
	# (derselbe Befehl wie der Knopf "Rucksack ablegen" im Detailfenster).
	var worn_empty_backpack: bool = _equipment_allowed and allowed and _personal_storage.has("armor_chip_capacity") and int(_personal_storage.get("capacity", 0)) > 0 and ITEMS.backpack_slots_used(_personal_storage) == 0
	_bag_preview.drag_payload = {"type": "equipped_item", "slot": "backpack", "item_id": "backpack", "label": String(LABELS.get("backpack", "Rucksack"))} if worn_empty_backpack else {}
	_bag_preview.mouse_default_cursor_shape = Control.CURSOR_DRAG if worn_empty_backpack else Control.CURSOR_ARROW
	_bag_preview.tooltip_text = "Rucksack · in ein Lager ziehen zum Ablegen" if worn_empty_backpack else ("Rucksack hierher ziehen zum Anlegen" if _equipment_allowed and allowed and _personal_storage.has("armor_chip_capacity") and int(_personal_storage.get("capacity", 0)) <= 0 else "")
	for item:String in carried_items:
		var source:PanelContainer=SURFACE.new();source.drag_payload={"type":"inventory_item","source_container_id":id,"item_id":item,"label":String(LABELS.get(item,item))} if allowed else {};_bag_grid.add_child(source)
		var button:=Button.new();button.name="BackpackItem_"+item;button.icon=_item_icon(item);button.expand_icon=true;button.custom_minimum_size=Vector2(62,64);button.add_theme_constant_override("icon_max_width",52);button.tooltip_text="%s × %d"%[String(LABELS.get(item,item)),int(carried_items[item])];source.add_child(button)
		if button.icon == null:
			button.text = String(LABELS.get(item, item))
		source.forward_drag_from(button)
		button.pressed.connect(func():_selection={"source_container_id":id,"item_id":item};_selected.text=String(LABELS.get(item,item)))
	if carried_items.is_empty():
		var empty:=Label.new();empty.text="Leer";SKIN.label(empty,14,true);empty.autowrap_mode=TextServer.AUTOWRAP_OFF;_bag_grid.add_child(empty)

func _draw_equipment_guides()->void:
	# Leute und Material (Korrektur 1): keine Verbindungslinien, die Faecher stehen links neben der Figur.
	if _body_preview==null or _storage_area!=null:return
	var target:Vector2=_body_preview.position+_body_preview.size*Vector2(.5,.44)
	for key:String in ["armor","weapon_1","weapon_2"]:
		var slot:=_slots.get_node_or_null("InventorySlot_"+key) as Control
		if slot==null:continue
		var end:Vector2=target if key=="armor" else target+Vector2(-30 if key=="weapon_1" else 30,100)
		_slots.draw_line(slot.position+Vector2(slot.size.x+3,slot.size.y*.5),end,Color(UiTokens.TEAL,.6),1,true)
		_slots.draw_circle(end,2,Color(UiTokens.TEAL,.8))

func update_rest_snapshot(person: Dictionary) -> void:
	_rest_row.visible=not person.is_empty()
	_rest.set_pressed_no_signal(bool(person.get("auto_rest_enabled",true)))

## M6b (B2): Ein Zug per Drag and Drop bewegt den ganzen Stapel, soweit im Ziel Platz ist; mit gedrueckter Umschalttaste genau 1 Stueck.
## Passt nichts, geht 1 Stueck als Anfrage hinaus, damit der Befehl mit seinem Ablehnungs-Hinweis antwortet (es bleibt alles, wo es ist).
var _inventory_data: Dictionary = {}
func _drop_to(data: Dictionary, target: String, one_only: bool = false) -> void:
	var source := String(data.get("source_container_id",""))
	var item := String(data.get("item_id",""))
	var amount := ITEMS.drag_amount(Dictionary(_inventory_data.get(source,{})),Dictionary(_inventory_data.get(target,{})),item,one_only or Input.is_key_pressed(KEY_SHIFT))
	_move(source,item,target,maxi(1,amount))
func _move(source: String, item: String, target: String, amount: int) -> void:
	operation_requested.emit("inventory_transfer",{"unit_id":_unit_id,"craft_id":_craft_id,"source_container_id":source,"destination_container_id":target,"item_id":item,"amount":amount})
## Paket O7 (Leute und Material): Lager-Teil als eigener Block fuer die Lager-Spalte. Die Knoten bleiben dieselben
## (_containers, _selected, _transfer, _equip), nur ihr Elternknoten wechselt; das Detailfenster ruft das nie auf.
func detach_storage() -> VBoxContainer:
	if _storage_area != null:
		return _storage_area
	_storage_area = VBoxContainer.new()
	_storage_area.name = "StorageArea"
	_storage_area.add_theme_constant_override("separation", UiTokens.SPACE_12)
	for node: Control in [_containers, _selected]:
		remove_child(node)
		_storage_area.add_child(node)
	_containers.add_theme_constant_override("v_separation", UiTokens.SPACE_16)
	_selected.add_theme_font_size_override("font_size", UiTokens.FONT_16)  # Korrektur 4: Hinweis 16
	# Playtest 06.12. (Punkt 5): keine Leiste "Menge / Ziel / Verschieben / Fach / Ausruesten" mehr. Alles geht per Ziehen:
	# Stapel verschieben (Umschalt = 1 Stueck), in Faecher ziehen, aus Faechern ins Lager ziehen, Rucksack auf den Stauraum
	# ziehen (anlegen) bzw. leeren Rucksack ins Lager ziehen (ablegen). Die alten Knoten bleiben fuer das Detailfenster
	# bestehen und sind hier nur ausgeblendet.
	# Die Heimatbasis schaltet _transfer_row/_equip_row je nach Auswahl ein; ohne Verweis bleiben sie hier dauerhaft aus.
	# Die Zeilen verlassen den Baum (Knoten bleiben fuer update_snapshot erhalten und werden mit dem Panel freigegeben).
	for row: Control in [_transfer_row, _equip_row]:
		remove_child(row)
		_offscreen_rows.append(row)
	_transfer_row = null
	_equip_row = null
	_selected.text = IDLE_HINT_DRAG
	# Korrektur 3: Ausruestungskarte ohne Rand (Flaeche SURFACE_2 reicht).
	_body_frame.add_theme_stylebox_override("panel", THEME.new_box(UiTokens.SURFACE_2, UiTokens.SURFACE_2, 0))
	_bag_heading.add_theme_font_size_override("font_size", UiTokens.FONT_14)
	_bag_heading.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	# Ruestungsfach/Rucksack-Block in der Mitte nur so hoch wie sein Inhalt (Korrektur 1).
	for scroll in _bag_preview.find_children("*", "ScrollContainer", true, false):
		(scroll as Control).custom_minimum_size.y = 64
	_signature = ""
	return _storage_area


## Groesse der Lager-Spalte (Inhalt): daraus Fachgroesse, Spalten und Reihen der Raster (ohne Scrollen).
func set_storage_size(width: float, height: float) -> void:
	if _storage_area == null or (is_equal_approx(width, _storage_width) and is_equal_approx(height, _storage_height)):
		return
	_storage_width = maxf(width, 160.0)
	_storage_height = maxf(height, 200.0)
	# Schmale Spalte (kleines Fenster): die Hinweiszeile entfaellt (die Auswahl zeigt die AMBER-Kachel).
	_selected.visible = _storage_width >= 420.0
	_signature = ""


## Raster: Spalten und Kantenlaenge der quadratischen Faecher aus der Breite (5 Spalten, bei schmaler Spalte weniger).
func raster_layout() -> Dictionary:
	var columns: int = RASTER_COLUMNS
	var cell: float = floorf((_storage_width - STORAGE_GRID_GAP * (columns - 1)) / float(columns))
	if cell < RASTER_MIN_CELL:
		columns = maxi(2, int(floor((_storage_width + STORAGE_GRID_GAP) / (RASTER_MIN_CELL + STORAGE_GRID_GAP))))
		cell = floorf((_storage_width - STORAGE_GRID_GAP * (columns - 1)) / float(columns))
	cell = minf(cell, RASTER_MAX_CELL)
	# Reihen nach der Hoehe (Korrektur 2): Basislager mindestens so viele wie belegt, etwa die Haelfte des freien Platzes;
	# die Schiffsfracht bekommt den ganzen Rest (so viele Faecher, wie Platz ist).
	var free: float = maxf(_storage_height - RASTER_FIXED_HEIGHT, 0.0)
	var per_row: float = cell + STORAGE_GRID_GAP
	var base_items: int = Dictionary(Dictionary(_inventory_data.get("base:homebase", {})).get("items", {})).size()
	var base_rows: int = maxi(maxi(1, ceili(float(base_items) / float(columns))), int(floor(free * 0.5 / per_row)))
	var other_rows: int = maxi(1, int(floor((free - base_rows * per_row) / per_row)))
	# Korrektur 4: eine leere Schiffsfracht hoechstens zwei Reihen (keine riesige dunkle Flaeche); belegt waechst sie mit.
	var ship_items: int = 0
	for key: Variant in _inventory_data:
		if String(key).begins_with("craft:"):
			ship_items = maxi(ship_items, Dictionary(Dictionary(_inventory_data[key]).get("items", {})).size())
	other_rows = mini(other_rows, maxi(2, ceili(float(ship_items) / float(columns))))
	return {"columns": columns, "cell": cell, "base_rows": base_rows, "other_rows": other_rows}


func _build_raster(body: VBoxContainer, box: Control, id: String, title: String, items: Dictionary, allowed: bool) -> void:
	var layout: Dictionary = raster_layout()
	var columns: int = int(layout.columns)
	var cell: float = float(layout.cell)
	var grid := GridContainer.new()
	grid.name = "StorageGrid"
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", STORAGE_GRID_GAP)
	grid.add_theme_constant_override("v_separation", STORAGE_GRID_GAP)
	body.add_child(grid)
	var rows: int = maxi(int(layout.base_rows if id == "base:homebase" else layout.other_rows), ceili(float(items.size()) / float(columns)))
	for item: String in items:
		grid.add_child(_raster_tile(box, id, title, item, int(items[item]), allowed, cell))
	for index in rows * columns - items.size():
		var empty: PanelContainer = SURFACE.new()
		empty.name = "EmptyCell_%d" % index
		empty.custom_minimum_size = Vector2(cell, cell)
		# Korrektur 3: leer deutlich dunkler als belegt (INK 55 %, ohne Rand).
		empty.add_theme_stylebox_override("panel", THEME.new_box(Color(UiTokens.INK, 0.55), Color(UiTokens.INK, 0.0), 0))
		_make_storage_target(empty, id)
		grid.add_child(empty)


## Ein Fach mit Gegenstand: Zeichen in der Mitte, Name klein oben links (FONT_14), Menge gross unten rechts (FONT_16, Ueberschrift).
func _raster_tile(box: Control, id: String, title: String, item: String, amount: int, allowed: bool, cell: float) -> PanelContainer:
	var tile: PanelContainer = SURFACE.new()
	tile.name = "StorageTile_" + item
	tile.custom_minimum_size = Vector2(cell, cell)
	tile.drag_payload = {"type": "inventory_item", "source_container_id": id, "item_id": item, "label": String(LABELS.get(item, item))} if allowed else {}
	_make_storage_target(tile, id)
	var button := Button.new()
	button.name = "TileButton"
	button.flat = true
	button.disabled = not allowed
	button.tooltip_text = "%s × %d · %s" % [String(LABELS.get(item, item)), amount, title]
	button.mouse_default_cursor_shape = Control.CURSOR_DRAG if allowed else Control.CURSOR_ARROW
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tile.add_child(button)
	tile.forward_drag_from(button)
	var icon := TextureRect.new()
	icon.texture = _item_icon(item)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Korrektur 3: Bild gross (60 % der Kachelbreite) oben mittig; Name ungekuerzt bis zu zwei Zeilen unten; Menge oben rechts.
	var with_name: bool = cell >= 96.0
	var edge: float = floorf(cell * 0.6)
	icon.set_anchors_preset(Control.PRESET_CENTER_TOP)
	icon.offset_left = -edge * 0.5
	icon.offset_right = edge * 0.5
	icon.offset_top = UiTokens.SPACE_4 if with_name else (cell - edge) * 0.5
	icon.offset_bottom = icon.offset_top + edge
	icon.modulate = Color(1, 1, 1, 1.0 if allowed else 0.5)
	button.add_child(icon)
	if with_name:
		var name_label := Label.new()
		name_label.name = "TileName"
		name_label.text = String(LABELS.get(item, item))
		name_label.add_theme_font_size_override("font_size", UiTokens.FONT_14)
		name_label.add_theme_color_override("font_color", UiTokens.TEXT)
		name_label.add_theme_constant_override("line_spacing", -2)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.max_lines_visible = 2
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		name_label.offset_left = 2
		name_label.offset_right = -2
		name_label.offset_top = -(cell - edge - UiTokens.SPACE_4 - 2)
		name_label.offset_bottom = -2
		button.add_child(name_label)
	var count := Label.new()
	count.name = "TileAmount"
	count.text = str(amount)
	count.add_theme_font_override("font", UiTokens.font_heading())
	count.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	count.add_theme_color_override("font_color", UiTokens.TEXT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	count.offset_left = -40
	count.offset_right = -UiTokens.SPACE_4
	count.offset_top = 0
	count.offset_bottom = 22
	button.add_child(count)
	var key: String = id + "|" + item
	_raster_tiles[key] = tile
	_style_raster_tile(tile, key == String(_selection.get("source_container_id", "")) + "|" + String(_selection.get("item_id", "")))
	button.pressed.connect(func() -> void:
		_selection = {"source_container_id": id, "item_id": item}
		_selected.text = String(LABELS.get(item, item)) + " · " + title
		for other: String in _raster_tiles:
			if is_instance_valid(_raster_tiles[other]):
				_style_raster_tile(_raster_tiles[other], other == key))
	return tile


func _style_raster_tile(tile: PanelContainer, selected: bool) -> void:
	# Belegt = SURFACE_3 mit Rand LINE (klickbar), gewaehlt = AMBER-Rand; leer = SURFACE_2 ohne Rand.
	tile.add_theme_stylebox_override("panel", THEME.new_box(UiTokens.SURFACE_3, UiTokens.AMBER if selected else UiTokens.LINE, 2 if selected else 1))


## Fach oder Kachel im Raster ist Ablageziel des Behaelters (wie der ganze Kasten): gleiche Pruefung, gleicher Befehl.
func _make_storage_target(cell: PanelContainer, id: String) -> void:
	cell.accept_any = true
	cell.drop_validator = func(data: Dictionary) -> bool: return _storage_accepts(data) and String(data.get("source_container_id", "")) != id
	cell.payload_dropped.connect(func(item: Dictionary) -> void: _unequip_to(item, id) if String(item.get("type", "")) == "equipped_item" else _drop_to(item, id))


func _storage_accepts(data: Dictionary) -> bool:
	match String(data.get("type", "")):
		"inventory_item":
			return not String(data.get("source_container_id", "")).is_empty() and not String(data.get("item_id", "")).is_empty()
		"equipped_item":
			return String(data.get("slot", "")) in ["armor", "weapon_2", "backpack"]
	return false


## Ablage auf den eigenen Stauraum (Block neben der Figur oder Kasten): ein Rucksack aus einem Lager wird angelegt
## (derselbe Befehl wie frueher "Fach Rucksack + Ausruesten"), alles andere wandert hinein.
func _drop_to_personal(data: Dictionary) -> void:
	var personal := "unit:" + _unit_id + ":backpack"
	if String(data.get("type", "")) != "inventory_item":
		return
	if String(data.get("item_id", "")) == "backpack" and String(data.get("source_container_id", "")) != personal and _personal_storage.has("armor_chip_capacity"):
		_wear(data, "backpack")
		return
	_drop_to(data, personal)


## Aus einem Fach in einen Kasten gezogen: derselbe Befehl wie "Ruestung ablegen" (Anzug) bzw. Sekundaer leeren (none).
func _unequip_to(data: Dictionary, container_id: String) -> void:
	var slot := String(data.get("slot", ""))
	_wear({"source_container_id": container_id, "item_id": "suit" if slot == "armor" else "none"}, slot)  # Rucksack: "none" wie "Rucksack ablegen"


func _wear(data: Dictionary, slot: String) -> void:
	operation_requested.emit("inventory_equip",{"unit_id":_unit_id,"craft_id":_craft_id,"source_container_id":String(data.get("source_container_id","")),"item_id":String(data.get("item_id","")),"slot":slot})


func _item_icon_path(item: String) -> String:
	const KIT := "res://Assets/curated/versorgung_kit_20261124/"
	if item in ["ammo_light","ammo_rifle","ammo_rail","ammo_rocket"]: return KIT+"icon_magazine.png"
	if item in ["cargo_crate","c_benit_crate","food","medical_supplies","bandage","luxury_goods","stim","heilkraeuter","duenger","aufputschmittel"]: return KIT+"icon_cargo_crate.png"
	return ""
func _item_icon(item: String) -> Texture2D:
	var own:=_item_icon_path(item)
	if not own.is_empty() and ResourceLoader.exists(own): return load(own)
	var illustrated:=MENU_ICONS.get_icon(item)
	if illustrated!=null:return illustrated
	if item in ["armor_light","armor_medium","armor_heavy"]: return load("res://Assets/curated/ui/campaign_inventory/"+item+".svg")
	if item.ends_with("_benit"): return load("res://Assets/curated/ui/campaign_inventory/benit.svg")
	if item.ends_with("_chip") or item.ends_with("_crate"): return load("res://Assets/curated/ui/campaign_inventory/chip.svg")
	var weapons=load("res://scripts/core/weapon_data.gd")
	var entry: Dictionary=Dictionary(weapons.WEAPON_CATALOG.get(item,{}))
	var path:=String(entry.get("preview_path",""))
	return load(path) if not path.is_empty() and ResourceLoader.exists(path) else null
