extends Control
const SKIN = preload("res://scripts/ui/base_management_skin.gd")
const MENU_ICONS = preload("res://scripts/ui/menu_equipment_icons.gd")
const CARGO_LIFT_FEEDBACK = preload("res://scripts/ui/polisa_cargo_lift_feedback.gd")
const CAMPAIGN_HELP = preload("res://scripts/ui/campaign_context_help.gd")
const CREDIT_TEXT = preload("res://scripts/core/credit_text.gd")
const RECRUIT_VIEW = preload("res://scripts/ui/polisa_recruitment_view.gd")
const SHIP_VISUALS = preload("res://scripts/terrain/frontier_ship_visuals.gd")
const SUPPLY_STATE = preload("res://scripts/core/singleplayer_supply_state.gd")
## Read-only station projection. All purchases and equipment use runtime commands.
var _adapter: Node
var _snapshot: Dictionary = {}
var _page := "explore"
var _delivery_mode := "homebase"
var _crew_source := ""
var _crew_pilot := ""
var _crew_take_team := true
var _person := ""
var _signature := ""
var _content: VBoxContainer
var _status: Label
## D9: letzter Zustand des Datenterminals; aendert er sich, ist die alte Vorgangsmeldung ("… geht zum Datenterminal") ueberholt.
var _terminal_state_key: String = ""
var _refuel_button: Button
var _refuel_full_button: Button  # Paket F: "Volltanken"
var _cancel_shuttle: Button
var _fuel_label: Label
var _craft_picker: OptionButton
var _credits: Label
var _catalog: Dictionary = {}
var _armor_images: Dictionary = {}
var _cargo_lift: Control
var _campaign_help: Control
var _cargo_source := "station:polisa:lift"
var _cargo_target := ""
## Usability M1 (A7): Anzeigenamen der Schiffe wie im Versorgungsterminal der Basis (neu gelesen, wenn sich die Schiffsliste am Ort aendert).
var _craft_names: Dictionary = {}
var _craft_names_signature := ""
## Genau ein Schiff am Ort: einmal je Schiff vorwaehlen (danach bleibt die Wahl des Spielers).
var _auto_selected_craft := ""
## UI-Baukasten (Paket 2b): Menue und Laden in der Panzerplatte; neu gebaute Karten kleidet UiKit.watch nach, solange sichtbar.
const KIT_ENABLED: bool = true
var _kit_roots: Array[Control] = []

func configure(adapter: Node) -> void:
	_adapter = adapter
	_catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/polisa_station.json"))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_campaign_help = CAMPAIGN_HELP.new()
	_campaign_help.name = "CampaignContextHelp"
	_campaign_help.z_index = 100
	add_child(_campaign_help)
	var panel := PanelContainer.new()
	panel.name = "Menu"
	panel.position = Vector2(10, 76)
	panel.custom_minimum_size = Vector2(268, 0)
	SKIN.panel(panel, true)
	add_child(panel)
	var menu := VBoxContainer.new()
	panel.add_child(menu)
	_label(menu, "POLISA / Landestation")
	_credits = _label(menu, "")
	_craft_picker = OptionButton.new()
	menu.add_child(_craft_picker)
	_craft_picker.item_selected.connect(func(index: int):
		var craft_id := String(_craft_picker.get_item_metadata(index))
		var result: Dictionary = _adapter.call("request_operation", "select_location_view_craft", {"location_id":"polisa", "craft_id":craft_id})
		_status.text = String(result.get("message", "Schiff ausgewählt" if result.get("ok", false) else "Auswahl nicht verfügbar"))
		refresh(_adapter.call("get_polisa_snapshot")))
	for category: Dictionary in _catalog.get("categories", []):
		var category_button := _button(menu, String(category.name), _select_page.bind(String(category.id)))
		category_button.name = "PolisaCategory_" + String(category.id)
		_campaign_help.call("bind_target", category_button, _campaign_help.call("category_help_id", String(category.id)))
	_button(menu, "Frachttransfer", _select_page.bind("cargo_transfer"))
	_fuel_label = _label(menu, "")
	_refuel_button = _button(menu, "Tanken", _request_refuel)
	_campaign_help.call("bind_target", _refuel_button, "polisa.fuel")
	_refuel_full_button = _button(menu, "Volltanken", _request_refuel_full)
	_refuel_full_button.name = "RefuelFull"
	_button(menu, "Rückflug vorbereiten", _request.bind("return_homebase", {}))
	_cancel_shuttle = _button(menu, "Shuttlefahrt abbrechen", _request.bind("station_shuttle_cancel", {}))
	_status = _label(menu, "")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cargo_lift = CARGO_LIFT_FEEDBACK.new()
	menu.add_child(_cargo_lift)
	var shop := PanelContainer.new()
	shop.name = "Shop"
	shop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SKIN.panel(shop)
	shop.offset_left = 298
	shop.offset_top = 76
	shop.offset_right = -16
	shop.offset_bottom = -110
	add_child(shop)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shop.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	_setup_kit([panel, shop])

func _setup_kit(roots: Array[Control]) -> void:
	if not KIT_ENABLED: return
	_kit_roots = roots
	for root: Control in roots:
		root.set_meta(UiKit.META_ROLE, "plate")
	_apply_kit()
	visibility_changed.connect(_apply_kit)

## Kit an Menue und Laden; Nachkleiden nur, solange die Station sichtbar ist (sonst kein Verteiler an node_added).
func _apply_kit() -> void:
	for root: Control in _kit_roots:
		UiKit.apply(root, true)
		if is_inside_tree() and is_visible_in_tree(): UiKit.watch(root)
		else: UiKit.unwatch(root)

func _exit_tree() -> void:
	for root: Control in _kit_roots: UiKit.unwatch(root)

func refresh(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	_clear_status_on_terminal_change(snapshot)
	var dispatch: Dictionary = snapshot.get("service_dispatch", {})
	_cancel_shuttle.visible = String(dispatch.get("phase", "")) in ["pilot_pending", "walk_pending", "approaching"] and String(dispatch.get("source_craft_id", "")) == String(snapshot.get("craft_id", ""))
	_connect_globe()
	_craft_picker.clear()
	_craft_picker.add_item("Serviceschiff auswählen")
	_craft_picker.set_item_metadata(0, "")
	for craft: Dictionary in snapshot.get("local_crafts", []):
		_craft_picker.add_item(craft_display_name(String(craft.craft_id), String(craft.get("name", craft.craft_id))))
		_craft_picker.set_item_metadata(_craft_picker.item_count - 1, String(craft.craft_id))
		if String(craft.craft_id) == String(snapshot.get("craft_id", "")): _craft_picker.select(_craft_picker.item_count - 1)
	_craft_picker.disabled = _craft_picker.item_count < 2
	_auto_select_single_craft(snapshot)
	_credits.text = CREDIT_TEXT.format(int(snapshot.get("credits", 0)), " Credits")
	var quote := refuel_quote(snapshot)
	var shown_craft := String(snapshot.get("craft_id", ""))
	if shown_craft.is_empty():
		# Usability M1 (A7): ohne gewaehltes Schiff kein Scheintank "0.00 / 100.00".
		_fuel_label.text = "Schiff: –\nTank: –"
	else:
		_fuel_label.text = "Schiff: %s\nTank: %.0f / %.0f" % [craft_display_name(shown_craft, String(snapshot.get("craft_name", shown_craft))), float(snapshot.get("fuel", 0.0)), float(snapshot.get("fuel_capacity", 0.0))]
	_refuel_button.text = "Tanken / +%.2f / %d Credits" % [float(quote.amount), int(quote.cost)] if quote.amount > 0.0 else String(quote.reason)
	_refuel_button.disabled = not quote.allowed
	_refuel_button.tooltip_text = String(quote.reason)
	var full_quote := full_refuel_quote(snapshot)
	_refuel_full_button.disabled = not full_quote.allowed
	_refuel_full_button.tooltip_text = String(full_quote.reason) if not full_quote.allowed else "%s Treibstoff für %d Credits" % [SUPPLY_STATE._fuel_text(float(full_quote.amount)), int(full_quote.cost)]
	var signature := JSON.stringify([_page, _person, _delivery_mode, _crew_source, _crew_pilot, _crew_take_team, snapshot])
	if signature == _signature: return
	_signature = signature
	var shop: PanelContainer = get_node("Shop")
	shop.visible = _page != "explore"
	# Keep the gangway and the walking crew visible while using ground services.
	var compact := _page in ["administration", "medical"]
	shop.anchor_right = 0.0 if compact else 1.0
	shop.anchor_bottom = 0.0 if compact else 1.0
	shop.offset_right = 726 if compact else -16
	shop.offset_bottom = 412 if _page == "medical" else (283 if compact else -110)
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	if _page == "explore": return
	_label(_content, "POLISA / " + _category_title(_page))
	if not snapshot.get("service_ready", false):
		_label(_content, "Serviceschiff auswählen" if snapshot.get("selection_required", false) else "In Polisa landen, um die Station über dieses Menü zu nutzen.")
		return
	if _page == "recruitment":
		_show_recruitment()
		return
	if _page == "cargo_transfer":
		_show_cargo_transfer(snapshot)
		return
	if _page == "ship_equipment":
		_show_warp_equipment(snapshot)
		return
	if _page == "administration":
		_show_administration(snapshot)
		return
	if _page == "medical":
		_show_medical(snapshot)
		return
	_label(_content, "Schiffslager: %s / %d Einheiten" % [String(snapshot.get("craft_name", snapshot.get("craft_id", "-"))), _cargo_total()])
	if _page == "ships":
		_label(_content, "Ein freies Heimatpad wird reserviert.")
		var delivery := OptionButton.new()
		delivery.add_item("Zur Heimatbasis liefern")
		delivery.add_item("Hier auf Polisa übernehmen (unbemannt)")
		delivery.set_item_disabled(1, not bool(snapshot.get("local_pickup_available", false)))
		delivery.select(1 if _delivery_mode == "local" else 0)
		_content.add_child(delivery)
		delivery.item_selected.connect(func(index: int): _delivery_mode = "local" if index == 1 else "homebase"; _signature = ""; refresh(_snapshot))
		if _delivery_mode == "local": _label(_content, "Unbemannt · Pilot und Besatzung noch zuweisen")
		if not snapshot.get("local_pickup_available", false): _label(_content, String(snapshot.get("local_pickup_reason", "Lokale Ausgabe noch nicht verfügbar")))
		if snapshot.get("campaign_mode", false):
			_button(_content, "Heimatpad %d bauen / 200 Credits" % (int(snapshot.get("home_pad_count", 2)) + 1), _request.bind("station_build_home_pad", {}), int(snapshot.get("home_pad_count", 2)) >= 6)
	if _page == "ships": _show_crew_handoff(snapshot)
	if _page in ["infantry", "armor"]:
		_label(_content, "Kaufziel: gelandetes Schiffslager")
		var people := OptionButton.new()
		_content.add_child(people)
		for person: Dictionary in snapshot.get("people", []):
			people.add_item(String(person.name))
			people.set_item_metadata(people.item_count - 1, String(person.unit_id))
			if _person.is_empty(): _person = String(person.unit_id)
			if _person == String(person.unit_id): people.select(people.item_count - 1)
		people.visible = people.item_count > 0
		if people.item_count == 0: _label(_content, "Zum Ausrüsten muss eine Person auf der Station sein.")
		people.item_selected.connect(func(index: int): _person = String(people.get_item_metadata(index)); _signature = ""; refresh(_snapshot))
	var products := HFlowContainer.new()
	products.name = "Products"
	products.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	products.add_theme_constant_override("h_separation", 12)
	products.add_theme_constant_override("v_separation", 12)
	_content.add_child(products)
	for offer_id: String in snapshot.get("offers", {}):
		var offer: Dictionary = snapshot.offers[offer_id]
		if String(offer.get("category", "")) != _page: continue
		var card := PanelContainer.new()
		card.name = "Product_" + offer_id
		card.custom_minimum_size.x = 236
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		SKIN.panel(card, true)
		card.set_meta(UiKit.META_ROLE, "card")
		products.add_child(card)
		var details := VBoxContainer.new()
		details.custom_minimum_size.x = 216
		details.add_theme_constant_override("separation", 8)
		card.add_child(details)
		var icon := TextureRect.new()
		var item := String(offer.item_id)
		var armor_image := _armor_illustration(item)
		icon.custom_minimum_size = Vector2(0, 236 if armor_image != null else 64)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = armor_image if armor_image != null else MENU_ICONS.get_icon(item)
		icon.tooltip_text = "Rüstung / 2D-Illustration" if armor_image != null else ""
		icon.visible = icon.texture != null
		details.add_child(icon)
		var unlimited := bool(offer.get("unlimited", false))
		var stock := 1000000 if unlimited else int(Dictionary(snapshot.get("stock", {})).get(offer_id, 0))
		var title := _label(details, String(offer.get("name", offer.item_id)).replace("Ruestung", "Rüstung"))
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		SKIN.label(title, 18)
		_label(details, "%d Credits" % int(offer.unit_price))
		_label(details, ("Unbegrenzt / Schiffslager %d" % _cargo(item)) if unlimited else ("Bestand %d / Schiffslager %d" % [stock, _cargo(item)]))
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 8)
		details.add_child(actions)
		var locked: bool = snapshot.get("require_blueprints", false) and not String(offer.get("required_blueprint", "")).is_empty() and not Array(snapshot.get("blueprints", [])).has(String(offer.required_blueprint))
		var ship := String(offer.get("kind", "")) == "ship"
		var buy_payload := {"craft_id":String(snapshot.get("craft_id", "")),"offer_id":offer_id,"quantity":1}
		if ship: buy_payload["delivery_mode"] = _delivery_mode
		var buy := _button(actions, "Erwerbserlaubnis fehlt" if locked else ("Auf Polisa übernehmen" if ship and _delivery_mode == "local" else "Kaufen"), _request.bind("station_buy_ship" if ship else "buy", buy_payload), locked or stock < 1 or int(snapshot.get("credits", 0)) < int(offer.unit_price) or (ship and (String(snapshot.get("free_home_pad", "")).is_empty() or (_delivery_mode == "local" and not bool(snapshot.get("local_pickup_available", false))))))
		buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _page in ["infantry", "armor"] and not item.begins_with("ammo_"):
			var slot := "armor" if item.begins_with("armor_") else ("backpack" if item == "backpack" else "weapon_1")
			var equip := _button(actions, "Ausrüsten", _request.bind("inventory_equip", {"craft_id":String(snapshot.get("craft_id", "")),"unit_id":_person,"item_id":item,"slot":slot,"source_container_id":"craft:" + String(snapshot.get("craft_id", ""))}), not _can_equip(item))
			equip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _page == "commodities":
		_label(_content, "Verkauf aus dem Schiffslager · je 1")
		for item: String in snapshot.get("buy_orders", {}):
			var price := int(snapshot.buy_orders[item])
			_button(_content, "%s / Lager %d / 1 verkaufen für %d Credits" % [item, _cargo(item), price], _request.bind("sell", {"craft_id":String(_snapshot.get("craft_id", "")),"item_id":item,"quantity":1}), _cargo(item) < 1)

## D9: Die Statuszeile haelt die letzte Vorgangsmeldung. Wechselt der Terminalzustand (unterwegs -> am Terminal), leeren,
## damit sie nicht dem AdminTerminalStatus darueber widerspricht.
func _clear_status_on_terminal_change(snapshot: Dictionary) -> void:
	var access: Dictionary = snapshot.get("administration_terminal", {})
	var key := "%s|%s|%s" % [str(access.get("ready", false)), str(access.get("can_walk", false)), String(access.get("message", ""))]
	if key != _terminal_state_key and not _terminal_state_key.is_empty() and _status != null:
		_status.text = ""
	_terminal_state_key = key


## Verwaltung (Wunsch 01.12.2026): hier, nicht mehr im Datenterminal der Heimatbasis, laedt man Missionsdaten hoch.
func _show_administration(snapshot: Dictionary) -> void:
	_label(_content, "Datenterminal · Missionsdaten hochladen").name = "AdminHeading"
	var access: Dictionary = snapshot.get("administration_terminal", {})
	var ready := bool(access.get("ready", false))
	var access_text := String(access.get("message", "Datenterminal nicht verfügbar."))
	if not access.get("legacy", false):
		var access_status := _label(_content, access_text)
		access_status.name = "AdminTerminalStatus"
		access_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var walk := _button(_content, "Zum Datenterminal gehen", _request.bind("station_walk_to_terminal", {}), not bool(access.get("can_walk", false)))
		walk.name = "AdminWalkToTerminal"
		walk.tooltip_text = access_text
	var rows: Array = snapshot.get("uploads", [])
	if rows.is_empty():
		var empty := _label(_content, "Keine Missionsdaten zum Hochladen.")
		empty.name = "AdminEmpty"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	for row: Dictionary in rows:
		var upload := _button(_content, "Hochladen · " + String(row.title), _request.bind("campaign_upload", {"job_id": String(row.job_id)}), not bool(row.chip_here) or not ready)
		upload.name = "AdminUpload_" + String(row.job_id)
		if not bool(row.chip_here):
			upload.tooltip_text = "Der Datenträger muss im Schiffslager oder bei einer Person des gewählten Schiffs liegen."
		elif not ready:
			upload.tooltip_text = access_text

func _show_medical(snapshot: Dictionary) -> void:
	var clinic: Dictionary = snapshot.get("medical_clinic", {})
	var patients: Array = clinic.get("patients", [])
	var message := String(clinic.get("message", ""))
	var status := _label(_content, message)
	status.name = "MedicalClinicStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.visible = not message.is_empty()
	if patients.is_empty():
		var empty := _label(_content, "Krankenstation nicht verfügbar." if clinic.is_empty() else "Keine verwundete Besatzung für dieses Schiff.")
		empty.name = "MedicalEmpty"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.visible = message.is_empty()
		return
	for patient: Dictionary in patients:
		_show_medical_patient(patient, String(snapshot.get("craft_id", "")))

func _show_medical_patient(patient: Dictionary, craft_id: String) -> void:
	var unit_id := String(patient.unit_id)
	_content.add_child(HSeparator.new())
	var title := _label(_content, "%s · %d/%d LP" % [String(patient.name), int(patient.health), int(patient.max_health)])
	title.name = "MedicalPatient_" + unit_id
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var message := String(patient.get("message", ""))
	if not message.is_empty():
		var condition := _label(_content, message)
		condition.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := HBoxContainer.new()
	_content.add_child(actions)
	var payload := {"craft_id": craft_id, "unit_id": unit_id}
	var walk := _button(actions, "Zur Krankenstation gehen", _request.bind("station_walk_to_clinic", payload), not bool(patient.get("can_walk", false)))
	walk.name = "MedicalWalk_" + unit_id
	walk.tooltip_text = message
	var treat := _button(actions, "Behandeln", _request.bind("station_treat_crew", payload), not bool(patient.get("can_treat", false)))
	treat.name = "MedicalTreat_" + unit_id
	treat.tooltip_text = message

static func refuel_quote(snapshot: Dictionary) -> Dictionary:
	var capacity := float(snapshot.get("fuel_capacity", 0.0))
	var fuel := float(snapshot.get("fuel", 0.0))
	var price := float(snapshot.get("fuel_price_per_unit", 0.0))
	var amount := minf(10.0, maxf(0.0, capacity - fuel))
	var cost := int(ceil(amount * price))
	var reason := ""
	if not bool(snapshot.get("service_ready", false)): reason = "Serviceschiff auswählen" if snapshot.get("selection_required", false) else "Zuerst in Polisa landen"
	elif not bool(snapshot.get("fuel_registered", false)) or String(snapshot.get("craft_id", "")).is_empty(): reason = "Kein registriertes Schiff am Tankservice"
	elif capacity <= 0.0 or price <= 0.0: reason = "Tankservice nicht verfügbar"
	elif amount <= 0.0: reason = "Tank voll"
	elif int(snapshot.get("credits", 0)) < cost: reason = "Credits reichen nicht"
	return {"amount":amount,"cost":cost,"allowed":reason.is_empty(),"reason":reason}

## Paket F: Volltanken-Vorschau aus der Rechnung der Versorgung (die Buchung macht der Befehl refuel mit fill).
static func full_refuel_quote(snapshot: Dictionary) -> Dictionary:
	var quote: Dictionary = SUPPLY_STATE.full_refuel_quote(float(snapshot.get("fuel", 0.0)), float(snapshot.get("fuel_capacity", 0.0)), float(snapshot.get("fuel_price_per_unit", 0.0)), int(snapshot.get("credits", 0)))
	var reason := String(quote.reason)
	if not bool(snapshot.get("service_ready", false)): reason = "Serviceschiff auswählen" if snapshot.get("selection_required", false) else "Zuerst in Polisa landen"
	elif not bool(snapshot.get("fuel_registered", false)) or String(snapshot.get("craft_id", "")).is_empty(): reason = "Kein registriertes Schiff am Tankservice"
	return {"amount": float(quote.amount), "cost": int(quote.cost), "limited": bool(quote.limited), "allowed": reason.is_empty(), "reason": reason}

func _request_refuel_full() -> void:
	if not full_refuel_quote(_snapshot).allowed: return
	_request("refuel", {"fill": true})

func _armor_illustration(item: String) -> Texture2D:
	if item not in ["armor_light", "armor_medium", "armor_heavy"]: return null
	if _armor_images.has(item): return _armor_images[item]
	var path := "res://Assets/curated/ui/polisa_armor/%s_turnaround.png" % item.trim_prefix("armor_")
	if not ResourceLoader.exists(path): return null
	var atlas := AtlasTexture.new()
	atlas.atlas = load(path)
	# Original target sheets remain intact. Display only the complete front figure,
	# including helmet/boots, without neighbouring views or turnaround labels.
	atlas.region = Rect2(55, 20, 395, 790)
	atlas.filter_clip = true
	_armor_images[item] = atlas
	return atlas

func _cargo_total() -> int:
	var items: Dictionary = Dictionary(Dictionary(_snapshot.get("inventory", {})).get("craft:" + String(_snapshot.get("craft_id", "")), {})).get("items", {})
	var total := 0
	for quantity: Variant in items.values(): total += int(quantity)
	return total

func _request_refuel() -> void:
	# Re-read the projection at click time; the Supply owner still validates/commits.
	if not is_instance_valid(_adapter) or not _adapter.has_method("get_polisa_snapshot") or not _adapter.has_method("request_operation"):
		_status.text = "Tankservice nicht verfügbar"
		_refuel_button.disabled = true
		return
	var expected_craft := String(_snapshot.get("craft_id", ""))
	var projection: Variant = _adapter.call("get_polisa_snapshot")
	if not projection is Dictionary:
		_status.text = "Tankservice nicht verfügbar"
		_refuel_button.disabled = true
		return
	var current: Dictionary = projection
	refresh(current)
	if String(current.get("craft_id", "")) != expected_craft:
		_status.text = "Schiffsauswahl geändert; Tankmenge erneut prüfen"
		return
	var quote := refuel_quote(current)
	if not quote.allowed:
		_status.text = String(quote.reason)
		return
	_request("refuel", {"amount":float(quote.amount)})

func _cargo(item: String) -> int:
	return int(Dictionary(Dictionary(_snapshot.get("inventory", {})).get("craft:" + String(_snapshot.get("craft_id", "")), {})).get("items", {}).get(item, 0))

func _can_equip(item: String) -> bool:
	for person: Dictionary in _snapshot.get("people", []):
		if person.unit_id == _person: return bool(person.equipment_allowed) and _cargo(item) > 0
	return false

## Aktuelle Stationsseite ("explore", "administration", ...); nur lesen (Fuehrungskette).
func get_page() -> String:
	return _page


## Usability M1 (A7): derselbe Schiffsname wie im Versorgungsterminal (frontier_ship_visuals, z. B. "Dropship 1 · Pallasch").
func craft_display_name(craft_id: String, fallback: String) -> String:
	var local_ids: Array = Array(_snapshot.get("local_crafts", [])).map(func(craft: Dictionary) -> String: return String(craft.get("craft_id", "")))
	var signature := JSON.stringify(local_ids)
	if signature != _craft_names_signature:
		_craft_names_signature = signature
		_craft_names = {}
		var runtime: Variant = _adapter.call("get_snapshot") if _adapter != null and is_instance_valid(_adapter) and _adapter.has_method("get_snapshot") else {}
		if runtime is Dictionary:
			for craft: Variant in Array((runtime as Dictionary).get("crafts", [])):
				if craft is Dictionary:
					_craft_names[String((craft as Dictionary).get("craft_id", (craft as Dictionary).get("id", "")))] = SHIP_VISUALS.get_ui_display_name(craft)
	var name_text := String(_craft_names.get(craft_id, ""))
	if name_text.is_empty():
		name_text = SHIP_VISUALS.get_ui_display_name({"craft_id":craft_id, "display_name":fallback}, "dropship")
	return name_text if not name_text.is_empty() else fallback


## Usability M1 (A7): Genau ein Schiff am Ort und keins gewaehlt: einmal vorwaehlen (ueber denselben Befehl wie das Auswahlfeld).
func _auto_select_single_craft(snapshot: Dictionary) -> void:
	var local_crafts: Array = snapshot.get("local_crafts", [])
	if local_crafts.size() != 1 or not String(snapshot.get("craft_id", "")).is_empty() or _adapter == null or not is_instance_valid(_adapter) or (is_inside_tree() and not is_visible_in_tree()):
		return
	var only_id := String(Dictionary(local_crafts[0]).get("craft_id", ""))
	if only_id.is_empty() or _auto_selected_craft == only_id:
		return
	_auto_selected_craft = only_id
	_apply_auto_selection.call_deferred(only_id)


func _apply_auto_selection(craft_id: String) -> void:
	if _adapter == null or not is_instance_valid(_adapter):
		return
	var result: Variant = _adapter.call("request_operation", "select_location_view_craft", {"location_id":"polisa", "craft_id":craft_id})
	if result is Dictionary and bool((result as Dictionary).get("ok", false)) and is_inside_tree():
		refresh(_adapter.call("get_polisa_snapshot"))


func _select_page(page: String) -> void:
	_page = page
	_signature = ""
	refresh(_snapshot)

func _show_cargo_transfer(snapshot:Dictionary)->void:
	var craft:=String(snapshot.get("craft_id",""))
	if _cargo_target.is_empty():_cargo_target="craft:"+craft
	var containers:Array=[{"id":"station:polisa:lift","name":"Frachtaufzug"}]
	for item:Dictionary in snapshot.get("local_crafts",[]):
		containers.append({"id":"craft:"+String(item.craft_id),"name":String(item.get("name",item.craft_id))})
	var inventory:Dictionary=snapshot.get("inventory",{})
	for key in ["source","target"]:
		var selector:=OptionButton.new()
		_content.add_child(_label_control("Von" if key=="source" else "Nach"))
		_content.add_child(selector)
		var chosen:=_cargo_source if key=="source" else _cargo_target
		for item:Dictionary in containers:
			var stored:Dictionary=inventory.get(item.id,{})
			selector.add_item("%s (%d/%d)"%[item.name,_container_count(stored),int(stored.get("capacity",0))])
			selector.set_item_metadata(selector.item_count-1,item.id)
			if item.id==chosen:selector.select(selector.item_count-1)
		selector.item_selected.connect(func(index:int):
			if key=="source":_cargo_source=String(selector.get_item_metadata(index))
			else:_cargo_target=String(selector.get_item_metadata(index)))
	var job:Dictionary=snapshot.get("cargo_transfer",{})
	var phase:=String(job.get("phase","idle"))
	var phases:Dictionary={"idle":"Bereit","active":"Transport läuft","blocked":"Angehalten","complete":"Abgeschlossen","cancelled":"Abgebrochen"}
	_label(_content,"%s · %d / %d"%[String(phases.get(phase,phase)),int(job.get("completed",0)),int(job.get("total",0))])
	if phase=="blocked":
		var reasons:Dictionary={"container_full":"Ziel ist voll","insufficient_items":"Ware an der Quelle fehlt","cargo_ship_unavailable":"Schiff ist nicht mehr auf der Station","cargo_context_unavailable":"Transportweg nicht verfügbar"}
		_label(_content,"Grund: "+String(reasons.get(String(job.get("reason","")),"Transportweg oder Ware nicht mehr verfügbar")))
	_button(_content,"Alles automatisch transportieren",func():_request("cargo_transfer_all",{"source_container_id":_cargo_source,"destination_container_id":_cargo_target}),phase in ["active","blocked"])
	_button(_content,"Frachtauftrag abbrechen",func():_request("cargo_transfer_cancel",{}),phase not in ["active","blocked"])

func _label_control(value:String)->Label:
	var label:=Label.new();label.text=value;SKIN.label(label,15);return label

func _container_count(container:Dictionary)->int:
	var total:=0
	for amount in Dictionary(container.get("items",{})).values():total+=int(amount)
	return total

func _request(operation: String, payload: Dictionary) -> void:
	var data := payload.duplicate(true)
	if not data.has("craft_id"): data["craft_id"] = String(_snapshot.get("craft_id", ""))
	data["service_location_id"] = "polisa"
	var result: Dictionary = _adapter.call("request_operation", operation, data)
	var message := String(result.get("message", "Vorgang abgeschlossen" if result.get("ok", false) else result.get("reason", "Nicht verfügbar")))
	if operation == "buy" and result.get("ok", false) and result.get("container_id") == "station:polisa:lift":
		message = "Ware liegt im Frachtaufzug. Unter Frachttransfer zum Schiff transportieren."
	_signature = ""
	refresh(_adapter.call("get_polisa_snapshot"))
	# D9: erst nach dem Auffrischen setzen; der eigene Vorgang darf seine Meldung nicht selbst wegraeumen.
	_status.text = message

func _label(parent: Node, value: String) -> Label:
	var label := Label.new()
	label.text = value
	SKIN.label(label, 15)
	parent.add_child(label)
	return label

func _button(parent: Node, value: String, action: Callable, disabled := false) -> Button:
	var button := Button.new()
	button.text = value
	SKIN.button(button)
	button.disabled = disabled
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _category_title(id: String) -> String:
	if id == "cargo_transfer": return "Frachttransfer"
	if id == "recruitment": return "Personal anwerben"
	for category: Dictionary in _catalog.get("categories", []):
		if String(category.id) == id: return String(category.name)
	return id

func _connect_globe() -> void:
	if not is_instance_valid(_adapter) or not _adapter.has_method("get_polisa_globe_controller"): return
	var controller: Node = _adapter.call("get_polisa_globe_controller")
	if controller == null or not controller.has_signal("polisa_globe_requested"): return
	var handler := Callable(self, "_on_globe_requested")
	if not controller.is_connected("polisa_globe_requested", handler): controller.connect("polisa_globe_requested", handler)

func _on_globe_requested(interaction: Dictionary) -> void:
	if not interaction.get("ok", false):
		_status.text = "Eine eigene Person muss am Globus stehen."
		return
	var result: Dictionary = _adapter.call("request_operation", "station_recruit_open", {"craft_id":String(_snapshot.get("craft_id", "")),"unit_id":String(interaction.get("unit_id", ""))})
	if not result.get("ok", false):
		_status.text = String(result.get("message", "Anwerbung nicht verfügbar"))
		return
	_page = "recruitment"
	_signature = ""
	refresh(_adapter.call("get_polisa_snapshot"))

func _show_recruitment() -> void:
	if not _adapter.has_method("get_polisa_recruitment_snapshot"): return
	var data: Dictionary = _adapter.call("get_polisa_recruitment_snapshot")
	if not data.get("capacity_available", false): _label(_content, "Bettenkapazität der Heimatbasis nicht verfügbar.")
	var view: VBoxContainer = RECRUIT_VIEW.new()
	_content.add_child(view)
	view.call("show_offers", Array(data.get("offers", [])), int(data.get("credits", 0)), int(data.get("beds", 0)), int(data.get("roster_size", 0)), bool(data.get("capacity_available", false)) and not bool(data.get("pending", false)))
	view.connect("hire_requested", _hire_recruit.bind(String(data.get("recruiter_id", ""))))

func _hire_recruit(offer_id: String, recruiter_id: String) -> void:
	_request("station_recruit_hire", {"offer_id":offer_id,"recruiter_id":recruiter_id})


func _show_warp_equipment(snapshot: Dictionary) -> void:
	var catalog = load("res://scripts/mission/ship_equipment_catalog.gd")
	var equipment: Dictionary = snapshot.get("equipment", {})
	var installed := String(Dictionary(equipment.get("slots", {})).get("quantum_drive", ""))
	_label(_content, "Warp-Antrieb / Qualität D → C → B → A")
	if installed.is_empty():
		_label(_content, "Für dieses Schiff ist noch kein austauschbarer Warp-Antrieb verfügbar.")
		return
	var drive: Dictionary = catalog.item(installed)
	_label(_content, "Eingebaut: %s / Klasse %s" % [String(drive.get("name", installed)), String(drive.get("quality", ""))])
	_label(_content, "Warp-Reisezeit: %.0f %% der Standardzeit" % (catalog.multiplier(installed)*100.0))
	var offer: Dictionary = snapshot.get("offers", {}).get("polisa_warp_hemera", {})
	if not offer.is_empty():
		_button(_content, "Hemera / Klasse A / 160 Credits kaufen · Bestand %d" % int(snapshot.get("stock", {}).get("polisa_warp_hemera", 0)), _request.bind("buy", {"craft_id":String(snapshot.get("craft_id", "")), "offer_id":"polisa_warp_hemera", "quantity":1}), int(snapshot.get("credits", 0)) < 160 or int(snapshot.get("stock", {}).get("polisa_warp_hemera", 0)) < 1)
	_label(_content, "Einbau separat · alter Antrieb zurück ins Schiffslager")
	for item_id: String in catalog.ITEMS:
		var item: Dictionary = catalog.item(item_id)
		var quantity := _cargo(item_id)
		_button(_content, "%s / Klasse %s einbauen · Schiffslager %d" % [String(item.name), String(item.quality), quantity], _request.bind("station_install_ship_component", {"craft_id":String(snapshot.get("craft_id", "")), "slot_id":"quantum_drive", "item_id":item_id, "source_container_id":"craft:"+String(snapshot.get("craft_id", "")), "expected_equipment_revision":int(equipment.get("revision", 0))}), quantity < 1 or installed == item_id)


func _show_crew_handoff(snapshot: Dictionary) -> void:
	var handoff: Dictionary = snapshot.get("crew_handoff", {})
	_label(_content, "Besatzung für %s" % String(snapshot.get("craft_name", "ausgewähltes Schiff")))
	for resident: Dictionary in snapshot.get("station_residents", []):
		var unit_id := String(resident.get("unit_id", ""))
		var claim := _button(_content, "%s für dieses Schiff übernehmen" % String(resident.get("name", unit_id)), _request.bind("station_claim_resident", {"craft_id":String(snapshot.get("craft_id", "")),"unit_id":unit_id}))
		claim.name = "ClaimResident_" + unit_id
	_button(_content, "Besatzung einsteigen lassen", _request.bind("station_board_crew", {"craft_id":String(snapshot.get("craft_id", ""))}))
	_label(_content, "Zielschiff oben auswählen")
	var sources: Array = handoff.get("sources", [])
	if sources.is_empty():
		_label(_content, String(handoff.get("message", "Keine andere lokale Besatzung verfügbar.")))
		return
	var source_choice := OptionButton.new()
	source_choice.add_item("Quellschiff auswählen")
	source_choice.set_item_metadata(0, "")
	_content.add_child(source_choice)
	var selected := {}
	for source: Dictionary in sources:
		source_choice.add_item(String(source.get("name", source.get("id", ""))))
		source_choice.set_item_metadata(source_choice.item_count-1, String(source.get("id", "")))
		if String(source.get("id", "")) == _crew_source:
			selected = source
			source_choice.select(source_choice.item_count-1)
	source_choice.item_selected.connect(func(index: int): _crew_source = String(source_choice.get_item_metadata(index)); _crew_pilot = ""; _signature = ""; refresh(_snapshot))
	if selected.is_empty(): return
	_button(_content, "Personen des Quellschiffs absetzen", _request.bind("station_deploy_crew", {"craft_id":_crew_source}))
	_label(_content, "Nach der Übergabe noch zum Zielschiff gehen und einsteigen.")
	var pilot_choice := OptionButton.new()
	pilot_choice.add_item("Piloten auswählen")
	pilot_choice.set_item_metadata(0, "")
	_content.add_child(pilot_choice)
	var pilot_present := false
	for person: Dictionary in selected.get("people", []):
		pilot_choice.add_item(String(person.get("name", person.get("unit_id", ""))))
		pilot_choice.set_item_metadata(pilot_choice.item_count-1, String(person.get("unit_id", "")))
		if String(person.get("unit_id", "")) == _crew_pilot:
			pilot_choice.select(pilot_choice.item_count-1)
			pilot_present = true
	pilot_choice.item_selected.connect(func(index: int): _crew_pilot = String(pilot_choice.get_item_metadata(index)); _signature = ""; refresh(_snapshot))
	var team := CheckBox.new()
	team.text = "Ganze Besatzung mitnehmen"
	team.button_pressed = _crew_take_team
	_content.add_child(team)
	team.toggled.connect(func(enabled: bool): _crew_take_team = enabled; _signature = ""; refresh(_snapshot))
	var units: Array = Array(selected.get("unit_ids", [])).duplicate() if _crew_take_team else [_crew_pilot]
	_button(_content, "Besatzung übernehmen", _request.bind("station_handoff_crew", {"craft_id":String(snapshot.get("craft_id", "")),"source_craft_id":_crew_source,"target_craft_id":String(snapshot.get("craft_id", "")),"unit_ids":units,"pilot_id":_crew_pilot}), not pilot_present or _crew_pilot.is_empty())
