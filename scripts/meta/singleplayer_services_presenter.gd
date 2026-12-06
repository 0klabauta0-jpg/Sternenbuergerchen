extends PanelContainer
## Compact read-only service view; transactions are committed by the bound owner.

const SHIP_VISUALS: GDScript = preload("res://scripts/terrain/frontier_ship_visuals.gd")
## Rahmen (Paket O12): Terminal-Baustein mit Kopf, Inhaltsbereich und Fusszeile; Knopf-, Text- und Kartenstil kommen von dort.
const TERMINAL: GDScript = preload("res://scripts/ui/shell/ui_terminal_panel.gd")
const MENU_ICONS=preload("res://scripts/ui/menu_equipment_icons.gd")
const RESEARCH = preload("res://scripts/mission/campaign_research_catalog.gd")
const CREDIT_TEXT = preload("res://scripts/core/credit_text.gd")
const SUPPLY_STATE = preload("res://scripts/core/singleplayer_supply_state.gd")
const OFFER_ID := "medictool_supply"
const DEBOUNCE_SECONDS := 0.35
## Nur im eigenstaendigen Terminal (Ortsbesuch, set_standalone(true)): der Spieler hat "Schliessen" gedrueckt oder Esc.
signal close_requested

var _snapshot_provider: Callable
var _command_handler: Callable
var _selected_craft_id: String = ""
var _snapshot: Dictionary = {}
var _pending: Dictionary = {}
var _sequence: int = 0
## Sitzungskennzeichen: Zeit plus Zufallszahl, einmal je Programmlauf (wie _request_session im Adapter). Der Zaehler
## beginnt nach jedem Neustart wieder bei 1 und die Instanz-Id kann sich wiederholen; ohne Kennzeichen faende die
## Versorgung den GESPEICHERTEN Beleg mit gleicher Id und meldete den neuen Kauf als Wiederholung (nichts gebaut).
var _request_session: String = "%d-%d" % [int(Time.get_unix_time_from_system() * 1000.0), randi()]
var _built: bool = false
var _credits: Label
var _items: Label
var _craft_selector: OptionButton
var _fuel: Label
var _tool_buttons: Dictionary={}
var _buy: Button
var _amount: SpinBox
var _repair: Button
var _cargo_load: Button
var _cargo_unload: Button
var _refuel: Button
var _refuel_full: Button  # Paket F: "Volltanken" (Befehl refuel mit fill; Menge rechnet die Versorgung)
var _return: Button
var _feedback: Label
var _availability_feedback:=false
## Rueckfrage vor einem Rueckzug ("Zur Heimatbasis" mit offenen Auftragsschritten): bis dahin (Echtzeit-Millisekunden) heisst der Knopf "Rückzug?".
## Die Regel selbst (4 s, fruehestens nach 0,4 s, welche Schritte offen sind) liegt beim Missions-Controller; hier steht nur die Anzeige.
const RETREAT_ASK_MSEC := 4000
var _return_asked_until_msec: int = 0

var _sell: Button
## Handel H2: Benit aus der Warenboerse. _market_buttons: Ware -> Kaufknopf; _sell_extra: weitere Verkaufsknoepfe (der erste Verkaufsknopf ist _sell).
var _market_buttons: Dictionary = {}
var _sell_extra: Array = []
## Dauerauftraege (H3, Fracht): Behaelter fuer die Knoepfe "Fracht uebernehmen" / "Fracht abliefern" (je Frachtauftrag des Snapshots einer, beim ersten Auftauchen gebaut)
## und der eine Knopf "Auftrag aufgeben (kein Lohn)". Die Zeilen kommen aus campaign.standing_orders; Zahlen und Namen stehen nicht im Code.
const INVENTORY = preload("res://scripts/mission/inventory_transfer_contract.gd")
const STANDING_CRATE := "cargo_crate"
const STANDING_MISSING_TEXT := "Fracht unvollständig – alle Kisten müssen im gelandeten Schiff liegen."
var _standing_box: VBoxContainer
var _standing_buttons: Dictionary = {}
var _standing_abandon: Button
var _standing_note: Label
const MARKET_ITEMS: Array = ["a_benit", "b_benit", "c_benit", "food", "medical_supplies", "bandage", "luxury_goods", "stim", "heilkraeuter", "duenger", "aufputschmittel"]
const MARKET_SELL_ORDER: Array = ["b_benit", "c_benit", "a_benit", "food", "medical_supplies", "bandage", "luxury_goods", "stim", "heilkraeuter", "duenger", "aufputschmittel"]
const MARKET_NAMES: Dictionary = {"a_benit": "A-Benit", "b_benit": "B-Benit", "c_benit": "C-Benit", "food": "Nahrung", "medical_supplies": "Medizinische Güter", "bandage": "Verbandsmaterial", "luxury_goods": "Genussmittel", "stim": "Stims", "heilkraeuter": "Heilkräuter", "duenger": "Dünger", "aufputschmittel": "Aufputschmittel"}
## Gueter-Dreieck: die drei kleinen Aussenposten handeln nur mit Heilkraeutern, Duenger und Aufputschmitteln (Daten: post_goods).
const POST_IDS: Array = ["muellers_farm", "shady_lab", "templanon"]
var _post_note: Label
var _campaign_buttons: Dictionary = {}
## Gewaehlte Karte (Werkstatt, Datenterminal, Bauen) und die EINE Hauptaktion in der Fusszeile; Grund der Sperre als Text daneben.
const ACTION_VERBS: Dictionary = {"campaign_fabricate": "Herstellen", "campaign_research": "Entwickeln", "campaign_upload": "Hochladen",
	"campaign_build_pad": "Bauen", "campaign_build_housing": "Bauen", "campaign_recruit": "Aufnehmen", "campaign_load_crate": "Übernehmen"}
const CARD_MIN_HEIGHT: float = 260.0
## Ortsbesuch-Terminal: Breite und obere Kante (unter der Kopfzeile).
const TERMINAL_WIDTH: float = 560.0
const TERMINAL_TOP: float = 56.0
var _selected_key: String = ""
var _card_style_signature: String = ""
var _footer_action: Button
var _lock_note: Label
## Usability M1 (A7): zuletzt von selbst vorgewaehltes Schiff (nur einmal je Schiff, danach gilt die Wahl des Spielers).
var _auto_selected_craft: String = ""
var _fuel_lock_reason: String = ""
var _section: String = "all"
var _heading: Label
var _section_note: Label
var _eyebrow:Label
var _cards:GridContainer
var _ship_panel:PanelContainer
var _ship_image:TextureRect
var _modular_builder: Control
var _terminal: PanelContainer
## Reiter des Schiffsabschnitts: Tanken | Haendler | Frachtaufzug. Je Reiter ein Behaelter; nicht gewaehlte sind nur visible = false
## (alle Knoten bleiben im Baum). Ohne Wahl des Spielers gilt der Haendler, wenn er etwas zeigt, sonst Tanken.
const TAB_FUEL: String = "fuel"
const TAB_TRADE: String = "trade"
const TAB_LIFT: String = "lift"
var _tab_fuel: VBoxContainer
var _tab_trade: VBoxContainer
var _tab_lift: VBoxContainer
var _tab_user_choice: String = ""
var _fuel_row: HBoxContainer
var _fuel_bar: ProgressBar
var _sec_buy: Label
var _sec_sell: Label
var _sec_cargo: Label
## Haendlerzeilen: Knopf-Instanz-Id -> {box, name, price, stock, reason}; die Knoepfe der Tabelle behalten ihre Knotennamen.
var _trade_rows: Dictionary = {}
## Sperrgrund ueber der Kartenliste, wenn alle gesperrten Karten denselben haben (einmal statt je Karte).
var _lock_summary: Label

## Eigenstaendiges Terminal (Ortsbesuch): eigener Schliessen-Knopf, Esc schliesst, Einblenden ueber UiMotion. Im Fenster des
## Rahmens (RRR-Service, Werkstatt, Datenterminal, Bauen) bleibt es aus: dort schliesst das Fenster.
func set_standalone(enabled: bool) -> void:
	_build()
	_terminal.call("set_standalone", enabled)
	_set_outer_margin(0 if enabled else STRIP_PAD)

## Terminal im Streifen: SPACE_16 Abstand zum Streifenrand (der Streifen hat selbst 12 px Innenabstand, hier kommen STRIP_PAD dazu),
## nicht buendig. Eigenstaendig liegt das Terminal ohne Rand um sich.
const STRIP_PAD: int = UiTokens.SPACE_4
func _set_outer_margin(pixels: int) -> void:
	var frame := StyleBoxEmpty.new()
	frame.set_content_margin_all(pixels)
	add_theme_stylebox_override("panel", frame)

## Von aussen waehlbar (Aufnahme, Pruefer): Reiter und Karte.
func select_tab(id: String) -> void:
	_build()
	_tab_user_choice = id
	_terminal.call("select_tab", id)

func select_card(key: String) -> void:
	_selected_key = key
	_sync_selection()
	_terminal.call("refresh_footer")

var _refit_pending: bool = false

func _on_content_changed() -> void:
	if _refit_pending: return
	_refit_pending = true
	_refit.call_deferred()

func _refit() -> void:
	_refit_pending = false
	if _terminal == null: return
	if bool(_terminal.call("is_standalone")): fit_to_viewport()
	else: _fit_terminal()

## Das Terminal so hoch wie sein Inhalt (Fusszeile direkt darunter), hoechstens so hoch wie dieser Block.
func _layout_terminal() -> void:
	if _terminal == null: return
	var host: Control = _terminal.get_parent() as Control
	_terminal.position = Vector2.ZERO
	_terminal.size = Vector2(host.size.x, 0.0)  # Hoehe klemmt auf das Minimum des Terminals (so hoch wie der Inhalt)

func _fit_terminal() -> void:
	if _terminal == null or bool(_terminal.call("is_standalone")): return
	_terminal.call("fit_to_height", size.y - STRIP_PAD * 2.0)
	_layout_terminal()

func configure(snapshot_provider: Callable, command_handler: Callable) -> void:
	_snapshot_provider = snapshot_provider
	_command_handler = command_handler
	if _modular_builder != null: _modular_builder.call("configure", command_handler)
	if is_node_ready():
		refresh()

func _ready() -> void:
	_build()
	set_process(false)
	refresh()

func _build() -> void:
	if _built:
		return
	_built = true
	_set_outer_margin(STRIP_PAD)
	_terminal = TERMINAL.new()
	_terminal.name = "ServiceTerminal"
	# Oben ausgerichtet und so hoch wie der Inhalt (kein Loch zwischen Werten und Hauptaktion); laengerer Inhalt scrollt.
	# Das Terminal liegt in einer Huelle ohne eigene Mindesthoehe und wird hier von Hand ausgelegt (oben, volle Breite, Hoehe = sein
	# Minimum): so waechst dieser Block nie wegen des Inhalts, sondern der Inhalt scrollt, wenn der Platz endet.
	var terminal_host := Control.new()
	terminal_host.name = "TerminalHost"
	terminal_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	terminal_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	terminal_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(terminal_host)
	terminal_host.add_child(_terminal)
	# Ohne Anker (ein Anker mit erzwungenem Minimum verschiebt die Abstaende): Lage und Breite folgen der Huelle von Hand.
	terminal_host.resized.connect(_layout_terminal)
	resized.connect(_fit_terminal)
	_terminal.connect("content_changed", _on_content_changed)
	_terminal.connect("close_requested", func() -> void: close_requested.emit())
	var content: VBoxContainer = _terminal.call("content")
	# Kopf des Terminals: Titel und Unterzeile sind die bisherige Ueberschrift und Kennzeile; die Kredite stehen rechts im Kopf.
	_heading = _terminal.call("title_label")
	_heading.text = "Versorgung"
	_eyebrow = _terminal.call("subtitle_label")
	_eyebrow.text = "SC-06  /  TRANSPORT"
	_section_note = _label("", UiTokens.FONT_16)
	content.add_child(_section_note)
	_lock_summary = _label("", UiTokens.FONT_16)
	_lock_summary.name = "TerminalLockSummary"
	_lock_summary.visible = false
	content.add_child(_lock_summary)
	_credits = _label("Credits: —", UiTokens.FONT_16)
	TERMINAL.style_label(_credits, UiTokens.FONT_16, false, true)
	_credits.autowrap_mode = TextServer.AUTOWRAP_OFF
	_credits.name = "SupplyCredits"
	_terminal.call("set_status_node", _credits)
	_ship_panel=PanelContainer.new();_ship_panel.name="ShipServiceCard";TERMINAL.style_card(_ship_panel);content.add_child(_ship_panel)
	var ship_row:=HBoxContainer.new();ship_row.add_theme_constant_override("separation",22);_ship_panel.add_child(ship_row)
	_ship_image=TextureRect.new();_ship_image.custom_minimum_size=Vector2(210,180);_ship_image.size_flags_vertical=Control.SIZE_SHRINK_BEGIN;_ship_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;_ship_image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;ship_row.add_child(_ship_image)
	var ship_content:=VBoxContainer.new();ship_content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;ship_content.add_theme_constant_override("separation",10);ship_row.add_child(ship_content)
	_items = _label("Bestand: —", 14)
	ship_content.add_child(_items)
	_craft_selector = OptionButton.new()
	_craft_selector.name = "ServiceCraftSelector"
	_craft_selector.fit_to_longest_item = false
	TERMINAL.style_field(_craft_selector)
	ship_content.add_child(_craft_selector)
	_craft_selector.item_selected.connect(func(index: int): set_selected_craft(String(_craft_selector.get_item_metadata(index))))
	_fuel = _label("Treibstoff: —", 16)
	ship_content.add_child(_fuel)
	_buy = _button("Sanitätswerkzeug kaufen", "BuySupply")
	ship_content.add_child(_buy)
	_buy.pressed.connect(func(): _submit("buy"))
	for id in ["mining_tool_supply", "salvage_tool_supply", "backpack_supply"]:
		var tool:=_button("",id); ship_content.add_child(tool); _tool_buttons[id]=tool
		tool.pressed.connect(func(): _submit("buy",id))

	_sell = _button("Rohstoff aus Schiffsfracht verkaufen", "SellBenit")
	ship_content.add_child(_sell)
	_sell.pressed.connect(_submit_sell.bind(0))
	for extra_index in range(MARKET_ITEMS.size() - 1):
		var extra: Button = _button("Rohstoff verkaufen", "SellBenit%d" % (extra_index + 2))
		ship_content.add_child(extra)
		extra.pressed.connect(_submit_sell.bind(extra_index + 1))
		_sell_extra.append(extra)
	_post_note = _label("", 15)
	_post_note.name = "PostTradeNote"
	_post_note.visible = false
	ship_content.add_child(_post_note)
	for market_item: String in MARKET_ITEMS:
		var market_button: Button = _button("%s kaufen" % MARKET_NAMES[market_item], "BuyMarket_" + market_item)
		ship_content.add_child(market_button)
		market_button.pressed.connect(_submit_market.bind(market_item))
		_market_buttons[market_item] = market_button
	_standing_box = VBoxContainer.new()
	_standing_box.name = "StandingOrders"
	_standing_box.add_theme_constant_override("separation", 10)
	ship_content.add_child(_standing_box)
	_standing_abandon = _button("Auftrag aufgeben (kein Lohn)", "StandingAbandon")
	_standing_abandon.visible = false
	_standing_box.add_child(_standing_abandon)
	_standing_abandon.pressed.connect(_submit_standing_abandon)
	_standing_note = _label("", 14)
	_standing_note.name = "StandingNote"
	_standing_note.visible = false
	_standing_box.add_child(_standing_note)
	var fuel_row := HBoxContainer.new()
	ship_content.add_child(fuel_row)
	var amount_label: Label = _label("Tankmenge", 14)
	amount_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	amount_label.custom_minimum_size.x = 80.0
	fuel_row.add_child(amount_label)
	_amount = SpinBox.new()
	_amount.name = "RefuelAmount"
	_amount.min_value = 1.0
	_amount.max_value = 100.0
	_amount.step = 1.0
	_amount.value = 10.0
	TERMINAL.style_field(_amount.get_line_edit(), true)
	_amount.custom_minimum_size.x = 110
	_amount.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	fuel_row.add_child(_amount)
	_amount.value_changed.connect(func(_value: float): refresh())
	_refuel = _button("Auftanken", "RefuelCraft")
	TERMINAL.style_button(_refuel,true)
	_refuel.autowrap_mode = TextServer.AUTOWRAP_OFF
	_refuel.pressed.connect(func(): _submit("refuel"))
	_repair=_button("Reparaturservice", "RepairCraft");ship_content.add_child(_repair)
	_repair.pressed.connect(func():_ground_request("repair",{}))
	_cargo_load=_button("Fracht ins Schiff laden", "LoadGroundCargo");ship_content.add_child(_cargo_load)
	_cargo_unload=_button("Fracht aus dem Schiff entladen", "UnloadGroundCargo");ship_content.add_child(_cargo_unload)
	_cargo_load.pressed.connect(func():_ground_cargo_request(true))
	_cargo_unload.pressed.connect(func():_ground_cargo_request(false))
	_return = _button("Zur Heimatbasis", "ServiceReturnHomebase")
	# Zur Heimatbasis steht in der Fusszeile des Terminals (die Aktion des ganzen Geraets, nicht eines Abschnitts).
	# Fusszeile: Sperrgrund als Text (links, fuellt), dann Zur Heimatbasis, dann die EINE amberfarbene Hauptaktion
	# (Auftanken im Schiffsabschnitt; Herstellen/Entwickeln/Hochladen/Bauen fuer die gewaehlte Karte).
	var footer_row: HBoxContainer = _terminal.call("footer")
	footer_row.alignment = BoxContainer.ALIGNMENT_END  # Hauptaktion rechts unten
	_lock_note = _label("", UiTokens.FONT_14)
	TERMINAL.style_hint(_lock_note)
	_lock_note.name = "TerminalLockNote"
	_lock_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lock_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Usability M1 (A2): eine feste Zeile; langer Text endet mit "…" (ganz im Tooltip), damit die Fusszeile nicht waechst und der Knopf stehen bleibt.
	_fix_one_line(_lock_note)
	_lock_note.visible = false
	footer_row.add_child(_lock_note)
	footer_row.add_child(_return)
	_return.size_flags_horizontal = Control.SIZE_SHRINK_END
	# Ohne Umbruch: ein umbrechender Knopf mit schmalster Breite wuerde die Fusszeile hunderte Pixel hoch machen.
	_return.autowrap_mode = TextServer.AUTOWRAP_OFF
	footer_row.add_child(_refuel)
	_refuel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_footer_action = Button.new()
	_footer_action.name = "TerminalAction"
	_footer_action.size_flags_horizontal = Control.SIZE_SHRINK_END
	_footer_action.visible = false
	TERMINAL.style_button(_footer_action, true)
	_footer_action.pressed.connect(func() -> void: _submit_campaign(_selected_key))
	footer_row.add_child(_footer_action)
	ship_content.move_child(_craft_selector,0);ship_content.move_child(_fuel,1);ship_content.move_child(fuel_row,2)
	ship_content.move_child(_repair,3)
	_arrange_terminal(ship_content, fuel_row)
	_return.pressed.connect(func(): _submit("return_homebase"))
	_modular_builder = load("res://scripts/ui/modular_base_builder.gd").new()
	content.add_child(_modular_builder)
	_modular_builder.call("configure", _command_handler)
	_cards=GridContainer.new();_cards.name="ServiceActionCards";_cards.add_theme_constant_override("h_separation",14);_cards.add_theme_constant_override("v_separation",14);content.add_child(_cards)
	var campaign_actions: Array = [
		["campaign_upload","Missionsdaten hochladen",{}],
		["campaign_recruit","Person am Handelsposten aufnehmen",{"kind":"outpost"}],
		["campaign_load_crate","Geborgene C-Benit-Kiste übernehmen",{}],
		["campaign_build_pad","Zweites Landepad bauen · 100 Credits",{}],
		["campaign_build_housing","Unterkunft mit zwei Betten bauen · 500 Credits",{}],
		["campaign_fabricate","Hand-Mining-Tool herstellen",{"blueprint_id":"mining_tool"}],
		["campaign_fabricate","Bergungswerkzeug herstellen",{"blueprint_id":"salvage_tool"}],
		["campaign_fabricate","Rucksack aus Bergungsgut herstellen",{"blueprint_id":"backpack_recycling"}],
		["campaign_fabricate","Sturmgewehr herstellen",{"blueprint_id":"assault_rifle"}],
		["campaign_fabricate","Leichte Rüstung herstellen",{"blueprint_id":"light_armor"}],
		["campaign_fabricate","Mittlere Rüstung herstellen",{"blueprint_id":"medium_armor"}],
		["campaign_fabricate","Schwere Rüstung herstellen",{"blueprint_id":"heavy_armor"}]]
	# Munition (M3): Namen aus ammo_rules.json, Stueckzahl aus dem Rezept ("Magazin leicht × 4").
	var ammo_names: Dictionary = Dictionary(load("res://scripts/core/ammo_rules.gd").load_rules().get("ammo_items", {}))
	for recipe_id: String in ["ammo_light", "ammo_rifle", "ammo_rail", "ammo_rocket"]:
		var ammo_recipe: Dictionary = load("res://scripts/core/singleplayer_supply_state.gd").get_campaign_recipe(recipe_id)
		if ammo_recipe.is_empty(): continue
		var ammo_count: int = load("res://scripts/core/singleplayer_supply_state.gd").recipe_output_count(ammo_recipe)
		var ammo_title: String = String(ammo_names.get(String(ammo_recipe.item), String(ammo_recipe.item)))
		campaign_actions.append(["campaign_fabricate", "%s × %d herstellen" % [ammo_title, ammo_count] if ammo_count > 1 else ammo_title + " herstellen", {"blueprint_id": recipe_id}])
	for id: String in RESEARCH.definitions().get("nodes", {}):
		var node: Dictionary = RESEARCH.definitions().nodes[id]
		campaign_actions.append(["campaign_research", node.title, {"research_id": id}])
	for action in campaign_actions:
		var key := String(action[0])+String(Dictionary(action[2]).get("blueprint_id",Dictionary(action[2]).get("research_id","")))
		var button := _button(String(action[1]),key)
		button.visible = false
		var card:=PanelContainer.new();card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;TERMINAL.style_card(card);_cards.add_child(card)
		# Karte waehlbar (Klick); gleiche Mindesthoehe, damit eine Zeile gleich hohe Karten hat.
		card.custom_minimum_size.y = CARD_MIN_HEIGHT
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(_on_card_input.bind(key))
		var body:=VBoxContainer.new();body.add_theme_constant_override("separation",8);card.add_child(body)
		var title_text:String=String(action[1]).trim_suffix(" herstellen")
		if String(action[0])=="campaign_upload":title_text="Missionsdaten"
		if String(action[0])=="campaign_build_pad":title_text="Zweites Landepad"
		var title_row:=HBoxContainer.new();title_row.add_theme_constant_override("separation",UiTokens.SPACE_8);body.add_child(title_row)
		var title_label:=_label(title_text,20)
		title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		title_row.add_child(title_label)
		# Gesperrt: nur ein kleines Schloss-Strichzeichen an der Karte (der Grund steht einmal oben und in der Fusszeile).
		var lock_icon:TextureRect=TERMINAL.icon_rect("typ_schloss",UiTokens.SPACE_16,0.7)
		lock_icon.visible=false
		title_row.add_child(lock_icon)
		var icon:=TextureRect.new();icon.custom_minimum_size=Vector2(80,80);icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;body.add_child(icon)
		var blueprint:String=String(Dictionary(action[2]).get("blueprint_id",""))
		icon.name = "CardPicture"
		# Werkstatt (RRR_WERKSTATT_BILDER_2026_12_06): Renderbild des Gegenstands, ungetoent. Ohne Modell und in den uebrigen
		# Abschnitten bleibt das ruhige Strichzeichen des Gegenstandstyps in TERMINAL_TEXT (Platzhalter, kein grauer Chip).
		var render_path: String = workshop_icon_path(String(action[0]), blueprint if not blueprint.is_empty() else String(Dictionary(action[2]).get("research_id", "")))
		if not render_path.is_empty() and ResourceLoader.exists(render_path):
			icon.texture = load(render_path)
			icon.modulate = Color.WHITE
			icon.set_meta("workshop_render", render_path)
		else:
			icon.texture = TERMINAL.icon(_card_line_icon(String(action[0]), blueprint))
			icon.modulate = UiTokens.TERMINAL_TEXT
		if not blueprint.is_empty():body.add_child(_label(get_blueprint_details(blueprint),14))
		if String(action[0]) == "campaign_research":
			var node: Dictionary = RESEARCH.definitions().nodes[String(action[2].research_id)]
			body.add_child(_label("Einmalige Entwicklung: %d Credits\n%s" % [int(node.cost), String(node.description)], 14))
		var state:=_label("",15);state.custom_minimum_size.y=42;body.add_child(state)
		# Der Knopf der Karte bleibt als Knoten (Pruefer, Befehlsweg), ist aber nicht zu sehen: Handeln tut der Hauptknopf der Fusszeile
		# fuer die gewaehlte Karte. Huelle ohne Hoehe, Knopf durchsichtig und ohne Mausfang.
		var action_holder := Control.new()
		action_holder.clip_contents = true
		action_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(action_holder)
		action_holder.add_child(button)
		button.size_flags_horizontal=Control.SIZE_FILL;button.autowrap_mode=TextServer.AUTOWRAP_OFF
		TERMINAL.style_button(button)
		button.modulate.a = 0.0
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if String(action[0])=="campaign_fabricate":button.text="Herstellen"
		if String(action[0])=="campaign_research":button.text="Entwickeln"
		_campaign_buttons[key] = {"button":button,"operation":action[0],"payload":action[2],"card":card,"state_label":state,"title_label":title_label,"lock_icon":lock_icon}
		button.pressed.connect(_submit_campaign.bind(key))
	# Meldezeile des Terminals ("Versorgung bereit", Ergebnisse): Statuszeile rechts im Kopf (Knoten bleibt ServiceFeedback).
	_feedback = _label("", UiTokens.FONT_14)
	TERMINAL.style_hint(_feedback)
	_feedback.name = "ServiceFeedback"
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_feedback.custom_minimum_size.x = 120.0
	# Usability M1 (A2): Meldezeile ohne Umbruch mitten im Wort und ohne wachsende Kopfzeile.
	_fix_one_line(_feedback)
	_feedback.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_terminal.call("set_status_node", _feedback)
	resized.connect(_layout_cards)
	_layout_cards()

## Schiffsabschnitt im Terminal: drei Behaelter (Reiter Tanken | Haendler | Frachtaufzug), Werte als Zeile Bezeichnung links / Wert rechts,
## Haendlerliste als Tabelle (Name, Preis, Bestand, kleiner Knopf), Tankmenge mit eigenen Minus-/Plus-Knoepfen. Die bestehenden Knoten
## (und ihre Namen) werden nur umgehaengt.
func _arrange_terminal(ship_content: VBoxContainer, fuel_row: HBoxContainer) -> void:
	_ship_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_ship_image.modulate = Color(UiTokens.TERMINAL_TEXT, 0.9)  # Schiffsbild in Terminalfarbe getoent (Terminal bleibt einfarbig)
	ship_content.add_theme_constant_override("separation", UiTokens.SPACE_12)
	_tab_fuel = _tab_box("TabFuel", UiTokens.SPACE_12)
	_tab_trade = _tab_box("TabTrade", UiTokens.SPACE_8)
	_tab_lift = _tab_box("TabLift", UiTokens.SPACE_12)
	for tab: VBoxContainer in [_tab_fuel, _tab_trade, _tab_lift]:
		ship_content.add_child(tab)
	_terminal.connect("tab_changed", _on_tab_changed)
	# Reiter Tanken: Zustand (Wert + Balken), Tankmenge, Reparatur
	ship_content.remove_child(_fuel)
	_fuel.queue_free()
	_fuel_row = TERMINAL.value_row("Treibstoff", "—")
	_fuel = TERMINAL.row_value(_fuel_row)
	_tab_fuel.add_child(_fuel_row)
	_fuel_bar = ProgressBar.new()
	_fuel_bar.name = "FuelBar"
	_fuel_bar.max_value = 100.0
	TERMINAL.style_bar(_fuel_bar)
	_tab_fuel.add_child(_fuel_bar)
	fuel_row.reparent(_tab_fuel)
	fuel_row.add_theme_constant_override("separation", UiTokens.SPACE_8)
	var amount_label: Label = fuel_row.get_child(0) as Label
	TERMINAL.style_label(amount_label, UiTokens.FONT_16, true)
	amount_label.custom_minimum_size.x = 0.0
	amount_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amount_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Minus | Zahl | Plus als eine Gruppe: gemeinsamer Rand, gleiche Hoehe H_NORMAL; die Standardpfeile des Zahlenfelds sind weg.
	var stepper_frame := PanelContainer.new()
	stepper_frame.name = "RefuelAmountGroup"
	TERMINAL.style_group_frame(stepper_frame)
	stepper_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var stepper_line := HBoxContainer.new()
	stepper_line.add_theme_constant_override("separation", 0)
	stepper_frame.add_child(stepper_line)
	fuel_row.add_child(stepper_frame)
	stepper_line.add_child(_stepper_button("minus", "RefuelAmountMinus", -1.0))
	_amount.reparent(stepper_line)
	stepper_line.add_child(_stepper_button("plus", "RefuelAmountPlus", 1.0))
	_amount.add_theme_icon_override("updown", TERMINAL.blank_icon())
	_amount.custom_minimum_size = Vector2(64.0, UiTokens.H_NORMAL - 2.0)
	_amount.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_amount.size_flags_vertical = Control.SIZE_FILL
	_amount.get_line_edit().alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Paket F: ein Klick bis zum vollen Tank; Nebenknopf (die amberfarbene Hauptaktion bleibt "Auftanken" in der Fusszeile).
	_refuel_full = _button("Volltanken", "RefuelFull")
	TERMINAL.style_button(_refuel_full, false)
	_refuel_full.autowrap_mode = TextServer.AUTOWRAP_OFF
	_refuel_full.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_refuel_full.pressed.connect(func(): _submit("refuel_full"))
	_tab_fuel.add_child(_refuel_full)
	_repair.reparent(_tab_fuel)
	# Reiter Haendler: Kaufen | Verkaufen | Fracht
	ship_content.remove_child(_items)
	_items.queue_free()
	var items_row: HBoxContainer = TERMINAL.value_row("Sanitätswerkzeug im Bestand", "—")
	_items = TERMINAL.row_value(items_row)
	_sec_buy = TERMINAL.section_label("Kaufen")
	_sec_sell = TERMINAL.section_label("Verkaufen")
	_sec_cargo = TERMINAL.section_label("Fracht")
	# Abschnittskopf mit SPACE_16 Luft nach oben (Schrift unten in einer hoeheren Zeile)
	for section_head: Label in [_sec_buy, _sec_sell, _sec_cargo]:
		section_head.custom_minimum_size.y = 20.0 + UiTokens.SPACE_16
		section_head.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_tab_trade.add_child(_sec_buy)
	_tab_trade.add_child(items_row)
	_post_note.reparent(_tab_trade)
	TERMINAL.style_hint(_post_note)
	_post_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trade_row(_buy, _tab_trade)
	for tool_button: Button in _tool_buttons.values():
		_trade_row(tool_button, _tab_trade)
	for market_button: Button in _market_buttons.values():
		_trade_row(market_button, _tab_trade)
	_tab_trade.add_child(_sec_sell)
	_trade_row(_sell, _tab_trade)
	for sell_button: Button in _sell_extra:
		_trade_row(sell_button, _tab_trade)
	_tab_trade.add_child(_sec_cargo)
	_standing_box.reparent(_tab_trade)
	# Reiter Frachtaufzug
	_cargo_load.reparent(_tab_lift)
	_cargo_unload.reparent(_tab_lift)

func _tab_box(box_name: String, separation: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = box_name
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", separation)
	return box

## Kleiner quadratischer Knopf mit Zeichen (minus/plus) fuer die Tankmenge.
func _stepper_button(icon_id: String, node_name: String, direction: float) -> Button:
	var button := Button.new()
	button.name = node_name
	button.tooltip_text = "Weniger" if direction < 0.0 else "Mehr"
	TERMINAL.style_button_flat(button)
	button.custom_minimum_size = Vector2(UiTokens.H_NORMAL, UiTokens.H_NORMAL - 2.0)
	button.icon = TERMINAL.icon(icon_id)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", 16)
	for color_name: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(color_name, UiTokens.TERMINAL_TEXT)
	button.add_theme_color_override("icon_disabled_color", Color(UiTokens.TERMINAL_TEXT, 0.55))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void: _amount.value = clampf(_amount.value + direction * _amount.step, _amount.min_value, _amount.max_value))
	return button

## Tabellenzeile fuer einen Kauf-/Verkaufsknopf: Name links, Preis, Bestand, rechts der kleine Knopf; darunter der Sperrgrund.
func _trade_row(button: Button, container: VBoxContainer) -> void:
	var box := VBoxContainer.new()
	box.name = "Row_" + String(button.name)
	box.add_theme_constant_override("separation", 0)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", UiTokens.SPACE_8)
	line.custom_minimum_size.y = UiTokens.H_NORMAL  # einheitliche Zeilenhoehe
	box.add_child(line)
	var item_name: Label = _label("", UiTokens.FONT_16)
	item_name.autowrap_mode = TextServer.AUTOWRAP_OFF
	item_name.clip_text = true
	item_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(item_name)
	var price: Label = _label("", UiTokens.FONT_16)
	price.autowrap_mode = TextServer.AUTOWRAP_OFF
	price.custom_minimum_size.x = 64.0
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(price)
	var stock: Label = _label("", UiTokens.FONT_14)
	TERMINAL.style_hint(stock)
	stock.autowrap_mode = TextServer.AUTOWRAP_OFF
	stock.custom_minimum_size.x = 96.0
	stock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(stock)
	button.reparent(line)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.custom_minimum_size = Vector2(96.0, UiTokens.H_COMPACT)
	var reason: Label = _label("", UiTokens.FONT_14)
	TERMINAL.style_hint(reason)
	reason.visible = false
	box.add_child(reason)
	container.add_child(box)
	_trade_rows[button.get_instance_id()] = {"button": button, "box": box, "name": item_name, "price": price, "stock": stock, "reason": reason}

## Text einer Haendlerzeile setzen (Name, Preis, Bestand) und den Knopf beschriften. Ohne Namen bleibt die Zeile weg
## (interne Kennungen werden nie gezeigt).
func _row_set(button: Button, item_name: String, price_text: String, stock_text: String, verb: String) -> void:
	button.text = verb
	var entry: Dictionary = _trade_rows.get(button.get_instance_id(), {})
	if entry.is_empty():
		return
	(entry.name as Label).text = item_name
	(entry.price as Label).text = price_text
	(entry.stock as Label).text = stock_text

func _sync_trade_rows() -> void:
	for entry: Dictionary in _trade_rows.values():
		var button: Button = entry.button
		var shown: bool = button.visible and not (entry.name as Label).text.is_empty()
		(entry.box as Control).visible = shown
		var dim: float = 0.9 if button.disabled else 1.0
		for part: String in ["name", "price", "stock"]:
			(entry[part] as Control).modulate.a = dim
		var reason_text: String = button.tooltip_text if button.disabled else ""
		(entry.reason as Label).text = reason_text
		(entry.reason as Label).visible = shown and not reason_text.is_empty()

func _on_tab_changed(id: String) -> void:
	_apply_tab_visibility()
	if _tab_syncing:
		return
	# Wahl des Spielers: merken und Kopf (Name des Geraets) neu setzen.
	_tab_user_choice = id
	_apply_section()

var _tab_syncing: bool = false

func _apply_tab_visibility() -> void:
	var tab: String = String(_terminal.call("current_tab"))
	_tab_fuel.visible = tab == TAB_FUEL
	_tab_trade.visible = tab == TAB_TRADE
	_tab_lift.visible = tab == TAB_LIFT

## Reiterzeile und Gewaehlter Reiter: Haendler und Frachtaufzug erscheinen nur, wenn sie etwas zeigen. Ohne Wahl des Spielers gilt
## der Haendler (wenn vorhanden), sonst Tanken.
func _sync_tabs(ship: bool, trade_shown: bool) -> void:
	var items: Array = [[TAB_FUEL, "Tanken"]]
	if ship and trade_shown:
		items.append([TAB_TRADE, "Händler"])
	if ship and _cargo_load.visible:
		items.append([TAB_LIFT, "Frachtaufzug"])
	var ids: Array[String] = []
	for item: Array in items:
		ids.append(String(item[0]))
	_tab_syncing = true
	_terminal.call("set_tabs", items)
	var wanted: String = _tab_user_choice if ids.has(_tab_user_choice) else (TAB_TRADE if ids.has(TAB_TRADE) else TAB_FUEL)
	_terminal.call("select_tab", wanted)
	_tab_syncing = false
	_apply_tab_visibility()

## Name des Geraets im Kopf: gewaehlter Reiter und Ort.
func _device_title(trade_context: Dictionary) -> String:
	match _section:
		"build": return "Bauterminal · Heimatbasis"
		"workshop": return "Werkstatt · Heimatbasis"
		"data": return "Datenterminal · Heimatbasis"
	var location: String = String(trade_context.get("location_id", ""))
	var place: String = String(load("res://scripts/mission/campaign_display_catalog.gd").LOCATION_NAMES.get(location, ""))
	var tab: String = String(_terminal.call("current_tab"))
	if tab == TAB_TRADE:
		return "Händler · " + place if not place.is_empty() else "Händler"
	if tab == TAB_LIFT:
		return "Frachtaufzug · Landepad"
	if location == "homebase" or location.is_empty():
		var pad_digits: String = ""
		for craft: Dictionary in _snapshot.get("crafts", []):
			if String(craft.get("craft_id", "")) == _selected_craft_id:
				for letter: String in String(craft.get("landing_pad_id", "")):
					if letter >= "0" and letter <= "9": pad_digits += letter
		return "RRR-Service · Landepad " + pad_digits if not pad_digits.is_empty() else "RRR-Service · Landepad"
	return "Tankstelle · " + place if not place.is_empty() else "Tankstelle"

## Werkstatt-Renderbilder je Bauplan bzw. Entwicklung (RRR_WERKSTATT_BILDER_2026_12_06). Ablage wie die Lager-Symbole: PNG neben
## dem Modell, aus dem es gerendert wurde (Munition nutzt dasselbe Magazin-Symbol wie das Lager).
const WORKSHOP_RENDERS: Dictionary = {
	"assault_rifle": "res://art/waffen_tripo_20261128/icon_waffe_gewehr.png",
	"light_armor": "res://art/figuren_soldat_20261128/icon_ruestung_light.png",
	"medium_armor": "res://art/figuren_soldat_20261128/icon_ruestung_medium.png",
	"heavy_armor": "res://art/figuren_soldat_20261128/icon_ruestung_heavy.png",
	"research_medium": "res://art/figuren_soldat_20261128/icon_ruestung_medium.png",
	"research_heavy": "res://art/figuren_soldat_20261128/icon_ruestung_heavy.png",
	"ammo_light": "res://Assets/curated/versorgung_kit_20261124/icon_magazine.png",
	"ammo_rifle": "res://Assets/curated/versorgung_kit_20261124/icon_magazine.png",
	"ammo_rail": "res://Assets/curated/versorgung_kit_20261124/icon_magazine.png",
	"ammo_rocket": "res://Assets/curated/versorgung_kit_20261124/icon_magazine.png",
	# Vorlaeufig (Nutzerwahl 06.12.2026): Kenney-Pistole (Render aus weapon_gun.glb), bis Werkzeuge eigene Modelle haben.
	"mining_tool": "res://Assets/kenney_space-kit/Models/GLTF format/icon_weapon_gun.png",
	"salvage_tool": "res://Assets/kenney_space-kit/Models/GLTF format/icon_weapon_gun.png",
}
## Werkstatt-Eintraege ohne 3D-Modell: sie zeigen ausdruecklich das Strichzeichen als Platzhalter, bis ein Modell da ist.
const WORKSHOP_RENDER_PLACEHOLDERS: Array[String] = ["backpack_recycling", "workshop_research",
	"research_industry", "research_recycling"]


## Renderbild fuer einen Werkstatt-Eintrag (Herstellen oder Entwickeln); leer = Platzhalter oder anderer Abschnitt.
static func workshop_icon_path(operation: String, id: String) -> String:
	if operation not in ["campaign_fabricate", "campaign_research"]:
		return ""
	return String(WORKSHOP_RENDERS.get(id, ""))


## Strichzeichen des Gegenstandstyps fuer Karten ohne Bild.
func _card_line_icon(operation: String, blueprint: String) -> String:
	if operation == "campaign_research": return "typ_forschung"
	if operation == "campaign_upload": return "typ_chip"
	if operation in ["campaign_build_pad", "campaign_build_housing"]: return "typ_bau"
	if operation == "campaign_recruit": return "personnel"
	if operation == "campaign_load_crate": return "inventory"
	if blueprint.ends_with("_armor"): return "typ_ruestung"
	if blueprint.begins_with("ammo_"): return "typ_magazin"
	if blueprint == "backpack_recycling": return "typ_rucksack"
	if blueprint == "assault_rifle": return "typ_waffe"
	return "typ_werkzeug"

func _on_card_input(event: InputEvent, key: String) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_selected_key = key
		_sync_selection()
		_terminal.call("refresh_footer")

## Gewaehlte Karte (Rand amber) und Fusszeile: im Schiffsabschnitt gilt Auftanken, in Werkstatt/Daten/Bauen die Aktion der gewaehlten
## Karte (Herstellen, Entwickeln, Hochladen, Bauen). Gesperrt: der Grund steht als Text "Gesperrt: ..." statt eines toten Knopfs.
func _sync_selection() -> void:
	var card_section: bool = _section in ["build", "workshop", "data"]
	# Im Schiffsabschnitt (Tanken, Haendler, Frachtaufzug) stehen keine Bau-/Werkstattkarten; die Knoten bleiben im Baum.
	_cards.visible = card_section
	var first_key: String = ""
	var first_enabled: String = ""
	var enabled_keys: String = ""
	var selected_ok: bool = false
	for key: String in _campaign_buttons:
		if (_campaign_buttons[key].card as Control).visible:
			if first_key.is_empty(): first_key = key
			if not (_campaign_buttons[key].button as Button).disabled:
				enabled_keys += key + ","
				if first_enabled.is_empty(): first_enabled = key
			if key == _selected_key: selected_ok = true
	# Ohne Wahl gilt die erste herstellbare Karte; gibt es keine, ist nichts vorgewaehlt (keine Scheinauswahl).
	if not selected_ok: _selected_key = first_enabled
	var signature: String = "%s|%s|%s" % [_section if card_section else "", _selected_key, enabled_keys]
	if signature != _card_style_signature:
		_card_style_signature = signature
		for key: String in _campaign_buttons:
			var styled: Dictionary = _campaign_buttons[key]
			TERMINAL.style_card(styled.card, card_section and key == _selected_key, card_section and not (styled.button as Button).disabled)
		# UI-Baukasten: im Pilotfenster die neu gesetzten Kartenstile wieder in Panzerplatte kleiden (nur bei Stilwechsel).
		UiKit.refresh_if_active(_cards)
	# Gesperrte Karten: Schloss-Zeichen an der Karte; haben alle gesperrten denselben Grund, steht er einmal oben.
	var reasons: Dictionary = {}
	var locked_count: int = 0
	for key: String in _campaign_buttons:
		var candidate: Dictionary = _campaign_buttons[key]
		if (candidate.card as Control).visible and (candidate.button as Button).disabled:
			locked_count += 1
			var reason_key: String = String(candidate.state_label.text).trim_prefix("Gesperrt · ")
			reasons[reason_key] = int(reasons.get(reason_key, 0)) + 1
	# Haeufigster Grund (mindestens zweimal): steht einmal oben statt an jeder Karte.
	var common_reason: String = ""
	var common_count: int = 1
	for reason_key: String in reasons:
		if int(reasons[reason_key]) > common_count:
			common_count = int(reasons[reason_key])
			common_reason = reason_key
	_lock_summary.text = "Gesperrt: " + common_reason if not common_reason.is_empty() else ""
	# Der Sperrgrund steht nur noch einmal: in der Fusszeile neben dem gesperrten Knopf (oben entfaellt er).
	_lock_summary.visible = false
	for key: String in _campaign_buttons:
		var shown_entry: Dictionary = _campaign_buttons[key]
		var is_locked: bool = (shown_entry.button as Button).disabled
		(shown_entry.lock_icon as Control).visible = is_locked
		var own_reason: String = String(shown_entry.state_label.text).trim_prefix("Gesperrt · ")
		(shown_entry.state_label as Control).visible = not (is_locked and card_section and own_reason == common_reason)
	var chosen: Dictionary = _campaign_buttons.get(_selected_key, _campaign_buttons.get(first_key, {}))
	_footer_action.visible = card_section and not chosen.is_empty()
	var lock_reason: String = ""
	if _footer_action.visible:
		var chosen_button: Button = chosen.button
		_footer_action.text = String(ACTION_VERBS.get(String(chosen.operation), "Ausführen"))
		_footer_action.disabled = chosen_button.disabled or not _pending.is_empty() or _selected_key.is_empty()
		if chosen_button.disabled:
			lock_reason = String(chosen.state_label.text).trim_prefix("Gesperrt · ")
			if lock_reason.is_empty(): lock_reason = chosen_button.tooltip_text
	elif _section in ["all", "ship"] and _refuel.visible and _refuel.disabled:
		lock_reason = _fuel_lock_reason
		# Das Auswahlfeld sagt "Serviceschiff auswählen" schon; der Sperrgrund ist dann kurz, die Meldezeile oben entfaellt.
		if lock_reason == "Serviceschiff auswählen": lock_reason = "erst ein Schiff wählen"
	if _feedback.text == "Serviceschiff auswählen": _feedback.visible = false
	_lock_note.text = "Gesperrt: " + lock_reason if not lock_reason.is_empty() else ""
	_lock_note.visible = not lock_reason.is_empty()

func _layout_cards()->void:
	if _cards==null:return
	_cards.columns=(3 if size.x>=720 else (2 if size.x>=500 else 1)) if _section=="workshop" else 1
	_ship_image.visible=size.x>=650 and _ship_image.texture!=null

func refresh(snapshot: Dictionary = {}) -> void:
	if not _built:
		return
	var incoming: Dictionary = snapshot
	if incoming.is_empty() and _snapshot_provider.is_valid():
		incoming = _snapshot_provider.call()
	_snapshot = Dictionary(incoming.get("singleplayer", incoming)).duplicate(true)
	var supply: Dictionary = Dictionary(_snapshot.get("supply", {}))
	_release_acknowledged(int(supply.get("revision", -1)))
	var view: Dictionary = _snapshot.get("location_view", {})
	var place := String(view.get("location_id", ""))
	var crafts: Array = Array(_snapshot.get("crafts", [])).filter(func(craft: Dictionary): return not place.is_empty() and String(craft.get("location_id", "")) == place)
	_selected_craft_id = String(view.get("craft_id", ""))
	var ids: Array[String] = []
	for craft: Dictionary in crafts:
		ids.append(String(craft.get("craft_id", craft.get("id", ""))))
	if not ids.has(_selected_craft_id):
		_selected_craft_id = ""
	var labels: Array[String] = []
	for craft: Dictionary in crafts:
		labels.append(SHIP_VISUALS.get_ui_display_name(craft))
	var signature: String = JSON.stringify([ids, labels])
	if String(_craft_selector.get_meta("craft_signature", "")) != signature:
		_craft_selector.clear()
		_craft_selector.add_item("Serviceschiff auswählen")
		_craft_selector.set_item_metadata(0, "")
		for index in range(ids.size()):
			_craft_selector.add_item(labels[index])
			_craft_selector.set_item_metadata(_craft_selector.item_count - 1, ids[index])
		_craft_selector.set_meta("craft_signature", signature)
	if ids.has(_selected_craft_id):
		_craft_selector.select(ids.find(_selected_craft_id) + 1)
	else:
		_craft_selector.select(0)
	_craft_selector.disabled = ids.is_empty() or not _pending.is_empty()
	# Usability M1 (A7): genau ein Schiff am Ort und keins gewaehlt: einmal je Schiff vorwaehlen (derselbe Befehl wie das Auswahlfeld).
	# Nur im sichtbaren Terminal: ein verdecktes zweites Terminal (Basis und Ortsbesuch teilen die Ansichtswahl) waehlt nie nach.
	if ids.size() == 1 and _selected_craft_id.is_empty() and _pending.is_empty() and _auto_selected_craft != ids[0] and _command_handler.is_valid() and is_visible_in_tree():
		_auto_selected_craft = ids[0]
		set_selected_craft.call_deferred(ids[0])
	_refresh_campaign_actions(supply)
	_credits.text = "Credits: " + CREDIT_TEXT.format(int(supply.get("credits", 0))) if not supply.is_empty() else "Credits: —"
	var quantities: Dictionary = Dictionary(supply.get("item_quantities", {}))
	_items.text = "%d" % int(quantities.get("medictool", 0)) if not supply.is_empty() else "—"
	var fuel_values: Dictionary = Dictionary(supply.get("fuel_by_craft_id", {}))
	var has_fuel: bool = fuel_values.has(_selected_craft_id)
	var fuel: float = float(fuel_values.get(_selected_craft_id, 0.0))
	var capacity: float = float(supply.get("fuel_capacity", 0.0))
	_fuel.text = "%s / %s" % [str(fuel), str(capacity)] if has_fuel else "Schiff nicht registriert"
	_fuel_bar.max_value = maxf(capacity, 1.0)
	_fuel_bar.value = fuel if has_fuel else 0.0
	var contexts: Dictionary = Dictionary(_snapshot.get("service_contexts_by_craft_id", {}))
	var context: Dictionary = Dictionary(contexts.get(_selected_craft_id, {}))
	var location: String = String(context.get("location_id", ""))
	var available: bool = not context.is_empty() and not bool(context.get("craft_busy", true)) and _command_handler.is_valid()
	var local_service:bool=location!="trade_outpost" or bool(context.get("ground_service_verified",false))
	_repair.disabled=not available or not bool(context.get("ground_service_verified",false)) or not Array(context.get("services",[])).has("repair")
	_repair.tooltip_text="Reparatur läuft nur am freigegebenen lokalen Servicepad"
	var lift:=String(context.get("cargo_lift_container_id",""))
	_cargo_load.visible=location=="trade_outpost";_cargo_unload.visible=_cargo_load.visible
	_cargo_load.disabled=not available or lift.is_empty() or not local_service or not Array(context.get("services",[])).has("cargo")
	_cargo_unload.disabled=_cargo_load.disabled
	var unavailable_reason: String = "Versorgung erst nach Landung am passenden Versorgungsort"
	if _selected_craft_id.is_empty():
		unavailable_reason = "Serviceschiff auswählen"
	elif not _command_handler.is_valid():
		unavailable_reason = "Versorgung noch nicht verbunden"
	# Handel (Nachbesserung W2): An der Absturzstelle gilt der Handel nur, wenn das gelandete Schiff nah am Haendler steht; sonst sagt der Text, was zu tun ist.
	var trade_reason: String = unavailable_reason
	if location == "satellite_crash" and available and not Array(context.get("services", [])).has("trade"):
		trade_reason = "Schiff in Sichtweite des Händlers landen, aber nicht direkt neben ihm – Handel erst dort"
	var offer: Dictionary = Dictionary(Dictionary(supply.get("offers", {})).get(OFFER_ID, {}))
	var price: int = int(offer.get("unit_price", 0))
	var stock: int = int(Dictionary(supply.get("stock_by_offer_id", {})).get(OFFER_ID, 0))
	_row_set(_buy, "Sanitätswerkzeug", "%d Credits" % price, "%d verfügbar" % stock, "Kaufen")
	var buy_reason: String = ""
	if not available or not local_service or not Array(context.get("services",[])).has("trade"):
		buy_reason = unavailable_reason
	elif offer.is_empty() or not Array(offer.get("location_ids", [])).has(location):
		buy_reason = "Kauf nur am Handelsaußenposten"
	elif stock <= 0:
		buy_reason = "Angebot ausverkauft"
	elif int(supply.get("credits", 0)) < price:
		buy_reason = "Credits reichen für den Kauf nicht"
	_buy.disabled = not buy_reason.is_empty() or _pending.has("buy")
	_buy.tooltip_text = buy_reason if not buy_reason.is_empty() else "Ein Sanitätswerkzeug kaufen"
	for id in _tool_buttons:
		var tool_offer: Dictionary=Dictionary(supply.get("offers",{})).get(id,{})
		var tool_stock:=int(Dictionary(supply.get("stock_by_offer_id",{})).get(id,0))
		var tool_price:=int(tool_offer.get("unit_price",0))
		var button: Button=_tool_buttons[id]
		# Anzeigename nur aus den Angebotsdaten; ohne Namen bleibt die Zeile weg (nie eine interne Kennung zeigen).
		_row_set(button, String(tool_offer.get("name","")), "%d Credits" % tool_price, "%d verfügbar" % tool_stock, "Kaufen")
		button.disabled=not available or not local_service or not Array(context.get("services",[])).has("trade") or not Array(tool_offer.get("location_ids",[])).has(location) or tool_stock<1 or int(supply.get("credits",0))<tool_price or _pending.has("buy")
		if id == "mining_tool_supply" and String(_snapshot.get("mode","")) == "campaign" and not Array(supply.get("blueprints",[])).has("mining_tool"): button.disabled = true
		button.tooltip_text = ("Kauf wird im lokalen Frachtaufzug bereitgestellt" if not lift.is_empty() else "Kauf wird in dieses Schiff geliefert") if not button.disabled else "Schiff muss am Handelsservice sein. Credits und Bestand erforderlich."
		if id == "backpack_supply" and not button.disabled:
			button.tooltip_text = "Wird im Frachtaufzug bereitgestellt; anschließend ins Schiff laden." if not lift.is_empty() else "Wird in die Schiffsfracht geliefert. An der Heimatbasis anlegen."

	var cargo: Dictionary = Dictionary(Dictionary(supply.get("inventory",{})).get("craft:"+_selected_craft_id,{})).get("items",{}).duplicate()
	var stored:Dictionary=Dictionary(Dictionary(supply.get("inventory",{})).get(lift,{})).get("items",{})
	for item in stored:cargo[item]=int(cargo.get(item,0))+int(stored[item])
	# Handel H2: Verkaufsknoepfe und Kaufknoepfe der Warenboerse kommen aus den Daten (supply.market), nichts steht fest im Text.
	var market_here: Dictionary = Dictionary(Dictionary(supply.get("market", {})).get(location, {}))
	var trade_ready: bool = available and local_service and Array(context.get("services",[])).has("trade")
	var bought_items: Array = []
	for sell_item: String in MARKET_SELL_ORDER:
		# Handelsgueter (nicht Benit): der Verkaufsknopf erscheint nur, wenn davon mindestens ein Stueck im Schiff oder Frachtaufzug liegt.
		if _market_buy_price(supply, location, sell_item) > 0 and (sell_item.ends_with("_benit") or int(cargo.get(sell_item, 0)) > 0): bought_items.append(sell_item)
	var sell_buttons: Array = [_sell] + _sell_extra
	for slot in range(sell_buttons.size()):
		var sell_button: Button = sell_buttons[slot]
		var slot_item: String = String(bought_items[slot]) if slot < bought_items.size() else ""
		sell_button.set_meta("item", slot_item)
		sell_button.visible = not slot_item.is_empty() and (location in ["satellite_crash","trade_outpost","relay_ridge"] or location in POST_IDS)
		if slot_item.is_empty(): continue
		var sell_price: int = _market_buy_price(supply, location, slot_item)
		_row_set(sell_button, String(MARKET_NAMES.get(slot_item, "")), "%d Credits" % sell_price, "im Schiff: %d" % int(cargo.get(slot_item, 0)), "Verkaufen")
		sell_button.disabled = not trade_ready or int(cargo.get(slot_item,0)) < 1
		sell_button.tooltip_text = "Verkauf aus lokaler Schiffsfracht oder dem Frachtaufzug" if not sell_button.disabled else ("Keine %s im Schiff oder Frachtaufzug" % MARKET_NAMES.get(slot_item, slot_item) if trade_ready else trade_reason)
		# Gueter-Dreieck: der Haendler nimmt je Heimlandung nur eine feste Menge ab; die Zahl steht am Knopf.
		var demand_entry: Dictionary = Dictionary(market_here.get(slot_item, {}))
		if demand_entry.has("buy_limit"):
			var demand: int = int(demand_entry.get("demand", 0))
			((_trade_rows[sell_button.get_instance_id()] as Dictionary).stock as Label).text = "nimmt noch %d" % demand
			if demand <= 0:
				sell_button.disabled = true
				sell_button.tooltip_text = "Der Händler nimmt davon nichts mehr ab – nach der Heimlandung wieder"
	for market_item: String in MARKET_ITEMS:
		var market_button: Button = _market_buttons[market_item]
		var market_entry: Dictionary = Dictionary(market_here.get(market_item, {}))
		market_button.visible = market_entry.has("sell_price") and (location in ["satellite_crash","trade_outpost","relay_ridge"] or location in POST_IDS) and _post_allows(supply, location, market_item)
		if not market_button.visible: continue
		var market_price: int = int(market_entry.sell_price)
		var market_stock: int = int(market_entry.get("stock", 0))
		_row_set(market_button, String(MARKET_NAMES.get(market_item, "")), "%d Credits" % market_price, "%d verfügbar" % market_stock, "Kaufen")
		var market_reason: String = ""
		if not trade_ready: market_reason = trade_reason
		elif market_stock <= 0: market_reason = "Ausverkauft – füllt sich nach der Heimlandung wieder auf"
		elif int(supply.get("credits", 0)) < market_price: market_reason = "Credits reichen für den Kauf nicht"
		market_button.disabled = not market_reason.is_empty() or _pending.has("buy")
		market_button.tooltip_text = market_reason if not market_reason.is_empty() else ("Wird im Frachtaufzug bereitgestellt; anschließend ins Schiff laden." if not lift.is_empty() else "Wird in die Schiffsfracht geliefert.")
	# Gueter-Dreieck: ein kurzer Satz je Ort (Daten: post_goods.text) und kein Ausruestungsangebot an den drei kleinen Aussenposten.
	var post_text: String = String(Dictionary(Dictionary(supply.get("post_goods", {})).get(location, {})).get("text", ""))
	if _post_note != null:
		_post_note.text = post_text
		_post_note.visible = location in POST_IDS and not post_text.is_empty() and _section != "build"
	if location in POST_IDS:
		for post_control in [_buy, _items]+_tool_buttons.values(): post_control.visible = false
	_refresh_standing(supply, location, trade_ready, trade_reason)
	var amount: float = _amount.value
	var cost: float = amount * float(supply.get("fuel_price_per_unit", 0.0))
	_refuel.text = "+%s Treibstoff · %s Credits" % [str(amount), str(cost)]
	var fuel_reason: String = ""
	if not available or not local_service or not Array(context.get("services",[])).has("refuel"):
		fuel_reason = unavailable_reason
	elif not location in ["homebase", "trade_outpost", "satellite_crash"]:
		fuel_reason = "An diesem Ort gibt es keine Tankstelle"
	elif not has_fuel:
		fuel_reason = "Schiff hat keinen registrierten Treibstofftank"
	elif capacity - fuel <= 0.001:
		fuel_reason = "Tank ist voll."
	elif amount > capacity - fuel:
		fuel_reason = "Höchstens %d bis zum vollen Tank" % int(floor(capacity - fuel + 0.001))
	elif cost > float(supply.get("credits", 0)):
		fuel_reason = "Credits reichen für diese Tankmenge nicht"
	_refuel.disabled = not fuel_reason.is_empty() or _pending.has("refuel") or _pending.has("refuel_full")
	# Paket F: Volltanken-Vorschau aus derselben Rechnung, mit der die Versorgung bucht.
	var full_reason: String = ""
	var full_quote: Dictionary = SUPPLY_STATE.full_refuel_quote(fuel, capacity, float(supply.get("fuel_price_per_unit", 0.0)), int(supply.get("credits", 0)))
	if not available or not local_service or not Array(context.get("services",[])).has("refuel"):
		full_reason = unavailable_reason
	elif not location in ["homebase", "trade_outpost", "satellite_crash"]:
		full_reason = "An diesem Ort gibt es keine Tankstelle"
	elif not has_fuel:
		full_reason = "Schiff hat keinen registrierten Treibstofftank"
	else:
		full_reason = String(full_quote.reason)
	_refuel_full.disabled = not full_reason.is_empty() or _pending.has("refuel") or _pending.has("refuel_full")
	if not full_reason.is_empty():
		_refuel_full.tooltip_text = full_reason
	else:
		_refuel_full.tooltip_text = "%s Treibstoff für %d Credits" % [SUPPLY_STATE._fuel_text(float(full_quote.amount)), int(full_quote.cost)]
		if bool(full_quote.limited): _refuel_full.tooltip_text += " (mehr bezahlen die Credits nicht)"
	_refuel.tooltip_text = fuel_reason if not fuel_reason.is_empty() else "Bestätigten Schiffstank auffüllen"
	_fuel_lock_reason = fuel_reason
	_amount.editable = not _pending.has("refuel") and not _pending.has("refuel_full")
	var craft: Dictionary = {}
	for entry: Dictionary in crafts:
		if String(entry.get("craft_id", entry.get("id", ""))) == _selected_craft_id:
			craft = entry
	_return.visible = not craft.is_empty() and String(craft.get("location_id", "homebase")) != "homebase"
	var space: Dictionary = _snapshot.get("space_travel", {})
	_return.text = "Zum Ortsorbit abheben" if String(space.get("phase", "")) == "surface" and String(space.get("craft_id", "")) == _selected_craft_id else "Zur Heimatbasis"
	if Time.get_ticks_msec() < _return_asked_until_msec:
		_return.text = "Rückzug?"
	_return.disabled = bool(craft.get("busy", true)) or not available or _pending.has("return_homebase")
	_return.tooltip_text = "Rückflug erst nach bestätigter Landung am Versorgungsort" if _return.disabled else "Rückflug für dieses Schiff anfordern"
	if not available:
		_feedback.text = unavailable_reason; _availability_feedback=true
	elif not buy_reason.is_empty() and not fuel_reason.is_empty():
		_feedback.text = buy_reason + " · " + fuel_reason; _availability_feedback=true
	elif _availability_feedback:
		_feedback.text = "Versorgung bereit"; _availability_feedback=false

	_apply_section()

func set_section(section: String) -> void:
	_section = section if section in ["all","build","workshop","data","ship"] else "all"
	refresh()

func _apply_section() -> void:
	var ship := _section in ["all", "ship"]
	_ship_panel.visible=ship
	_eyebrow.text={"all":"SC-06  /  VERSORGUNG","ship":"SC-06  /  TRANSPORT","build":"BAU-02  /  INFRASTRUKTUR","workshop":"WB-03  /  FERTIGUNG","data":"DT-05  /  INFORMATION"}.get(_section,"")
	_heading.text = {"all":"Versorgung", "build":"Basis · Bauen", "workshop":"Werkstatt · Entwicklung & Fertigung", "data":"Datenterminal · Hochladen", "ship":"Schiff · Versorgung"}.get(_section,"Versorgung")
	_section_note.text = {"all":"", "build":"Baue Räume und Gänge aneinander; Betten werden einzeln im Schlafraum aufgestellt.", "workshop":"Baupläne durch Aufträge freischalten, Schutztechnik einmal entwickeln und anschließend jedes Stück separat fertigen. Fertige Ausrüstung liegt im Basislager.", "data":"Geborgene Missionsdaten nach der Landung hier hochladen. Erst dadurch wird der Auftrag abgeschlossen.", "ship":"Schiff auswählen und Treibstoff ergänzen. Besatzung und Fracht im Flugdeck verwalten."}.get(_section, "")
	_section_note.visible = not _section_note.text.is_empty()
	if _modular_builder != null:
		_modular_builder.visible = _section == "build" and String(_snapshot.get("mode", "")) == "campaign"
		if _modular_builder.visible: _modular_builder.call("refresh", _snapshot)
	for control in [_craft_selector,_fuel,_buy,_sell,_repair,_cargo_load,_cargo_unload,_amount.get_parent(),_refuel,_refuel_full,_return]+_tool_buttons.values():
		control.visible = ship
	var trade_context:Dictionary=Dictionary(_snapshot.get("service_contexts_by_craft_id",{})).get(_selected_craft_id,{})
	var trading:bool=String(trade_context.get("location_id","")) in ["trade_outpost","satellite_crash","relay_ridge"]+POST_IDS
	_cargo_load.visible=ship and String(trade_context.get("location_id",""))=="trade_outpost"
	_cargo_unload.visible=_cargo_load.visible
	var at_post:bool=String(trade_context.get("location_id","")) in POST_IDS
	for control in [_buy,_sell]+_tool_buttons.values():control.visible=ship and trading and not (at_post and control != _sell)
	if _post_note != null and not (ship and at_post): _post_note.visible = false
	# Handel H2: die Knoepfe der Warenboerse zeigt refresh() je nach Daten; hier werden sie nur ausgeblendet, wenn kein Handelsort offen ist.
	for control in _sell_extra+_market_buttons.values():
		if not (ship and trading): control.visible = false
	_tool_buttons["backpack_supply"].visible = ship and String(trade_context.get("location_id", "")) == "trade_outpost" and String(_snapshot.get("mode", "")) == "campaign"
	_items.visible = ship and trading and not at_post
	_standing_box.visible = ship
	_refuel.size_flags_horizontal=Control.SIZE_SHRINK_END
	_return.visible = false
	if ship:
		for craft:Dictionary in _snapshot.get("crafts",[]):
			if String(craft.get("craft_id","")) == _selected_craft_id:
				_return.visible = String(craft.get("location_id","homebase")) != "homebase"

	for action:Dictionary in _campaign_buttons.values():
		var button:Button=action.button
		if _section == "all": continue
		var wanted:bool=(_section=="build" and String(action.operation) in ["campaign_build_pad", "campaign_build_housing"]) or (_section=="workshop" and (String(action.operation)=="campaign_fabricate" or (String(action.operation)=="campaign_research" and String(_snapshot.get("mode",""))=="campaign"))) or (_section=="data" and String(action.operation)=="campaign_upload")
		if not wanted:
			button.hide()
			continue
		var available:bool=button.visible
		# Playtest 06.12.2026: Das zweite Landepad erscheint erst, wenn die Geschichte es freigibt; vorher keine gesperrte
		# Karte mit Missionsnamen (wuerde die Handlung vorwegnehmen).
		if not available and String(action.operation)=="campaign_build_pad":
			button.hide()
			continue
		button.show()
		if not available:
			button.disabled=true
			button.tooltip_text={"workshop":"Passende Erwerbserlaubnis zuerst in den Kampagnenaufträgen freischalten.","data":"Keine geborgenen Missionsdaten zum Hochladen vorhanden."}.get(_section,"")
	if _section == "data":
		var has_data:bool=false
		for job:Dictionary in _snapshot.get("campaign",{}).get("jobs",{}).values():
			has_data=has_data or String(job.get("status",""))=="pending_upload"
		var upload_blocker:String=String(_snapshot.get("home_services",{}).get("upload_blocker",""))
		has_data=has_data or not Array(_snapshot.get("home_services",{}).get("upload_job_ids",[])).is_empty() or not upload_blocker.is_empty()
		if not has_data:
			_section_note.text="Keine geborgenen Missionsdaten vorhanden. Erst am Einsatzort sichern, zum Schiff zurückbringen und heimkehren."
			var jobs:Dictionary=_snapshot.get("campaign",{}).get("jobs",{})
			for id:String in ["satellite_recovery","outpost_chip_recovery"]:
				var job:Dictionary=jobs.get(id,{})
				if String(job.get("status",""))=="failed":
					_section_note.text="Auftrag fehlgeschlagen: %s. Kein freigegebener Upload vorhanden. Im Smart Mobile den Auftrag erneut annehmen und die Daten am Einsatzort bergen; anschließend zum Schiff zurückbringen und heimkehren."%String(job.get("title",id))
					break
				if String(job.get("status",""))=="completed":
					_section_note.text="%s: Daten bereits hochgeladen und Belohnung erhalten. Keine weiteren Missionsdaten zum Hochladen vorhanden."%String(job.get("title",id))
			var chip_note:String=String(_snapshot.get("home_services",{}).get("chip_note",""))
			if not chip_note.is_empty():
				_section_note.text=chip_note
		elif _campaign_buttons.campaign_upload.button.disabled:
			_section_note.text=upload_blocker if not upload_blocker.is_empty() else "Missionsdaten geborgen. Zuerst wieder an der Heimatbasis landen."
		else:
			_section_note.text="Missionsdaten vorhanden. Mit dem Button unten hochladen."
	_feedback.visible = ship or (not _availability_feedback and _feedback.text != "Versorgung bereit")
	for action:Dictionary in _campaign_buttons.values():
		action.card.visible=action.button.visible
		var free_recipe:bool=String(action.operation)=="campaign_fabricate" and load("res://scripts/core/singleplayer_supply_state.gd").is_free_recipe(String(action.payload.blueprint_id))
		action.state_label.text=String(action.button.tooltip_text) if action.button.disabled else (("Ohne Erwerbserlaubnis verfügbar" if free_recipe else "Erwerbserlaubnis freigeschaltet") if String(action.operation)=="campaign_fabricate" else "Aktion verfügbar")
		if action.button.disabled and action.state_label.text.is_empty():action.state_label.text="Derzeit nicht verfügbar"
		if String(action.operation)=="campaign_fabricate" and action.button.disabled:action.state_label.text="Gesperrt · Erwerbserlaubnis fehlt" if not (free_recipe or Array(_snapshot.get("supply",{}).get("blueprints",[])).has(String(action.payload.blueprint_id))) else String(action.button.tooltip_text)
		if String(action.operation)=="campaign_build_housing":
			var offer:Dictionary=_snapshot.get("housing_offer",{})
			var built_beds:int=int(_snapshot.get("supply", {}).get("campaign_beds", 2))
			if bool(offer.get("container",false)):
				var supply_script:GDScript=load("res://scripts/core/singleplayer_supply_state.gd")
				var title:String="Wohncontainer mit vier Betten – %d Credits" % int(supply_script.CONTAINER_HOUSING_COST)
				action.title_label.text="Wohncontainer mit vier Betten"
				action.button.text=title
				# Vorhandene Alt-Gebaeude haben nur zwei Betten; nur die freien Stellplaetze bringen je vier dazu.
				var placed:Array=Array(_snapshot.get("supply", {}).get("campaign_housing_beds", [])).slice(0,int(offer.get("sites",0)))
				var max_beds:int=2+int(supply_script.CONTAINER_HOUSING_BEDS)*maxi(0,int(offer.get("sites",0))-placed.size())
				for placed_beds in placed:max_beds+=int(placed_beds)
				action.state_label.text="Gebaut: %d / %d Betten" % [built_beds,max_beds]
				var blocker:String=_housing_container_blocker(offer)
				if action.button.disabled and not blocker.is_empty():
					action.state_label.text+="\n"+blocker
					action.button.tooltip_text=blocker
			else:
				action.state_label.text="Gebaut: %d / 20 Betten" % built_beds
	for craft:Dictionary in _snapshot.get("crafts",[]):
		if String(craft.get("craft_id",""))==_selected_craft_id:_ship_image.texture=SHIP_VISUALS.get_ui_preview_texture(craft)
	# Abschnittsueberschriften nur, wenn der Abschnitt etwas zeigt; die Fusszeile nur, wenn eine Aktion in ihr sichtbar ist.
	var trade_shown: bool = false
	for trade_control: Control in [_buy, _items, _sell, _post_note] + _tool_buttons.values() + _sell_extra + _market_buttons.values():
		if trade_control != null and trade_control.visible: trade_shown = true
	_sync_trade_rows()
	var buy_shown: bool = false
	var sell_shown: bool = false
	for entry: Dictionary in _trade_rows.values():
		if (entry.box as Control).visible:
			if (entry.button as Button) == _sell or _sell_extra.has(entry.button): sell_shown = true
			else: buy_shown = true
	var cargo_shown: bool = _standing_abandon.visible
	for standing_button: Button in _standing_buttons.values():
		if standing_button.visible: cargo_shown = true
	(_items.get_parent() as Control).visible = _items.visible
	_sec_buy.visible = buy_shown
	_sec_sell.visible = sell_shown
	_sec_cargo.visible = cargo_shown
	_sync_tabs(ship, trade_shown)
	var device_title: String = _device_title(trade_context)
	_heading.text = device_title
	if bool(_terminal.call("is_standalone")):
		_heading.visible = true
	else:
		# Im Streifen traegt der Streifenkopf schon "RRR-Service"/"Werkstatt": das Terminal zeigt nur die Kennzeile
		# ("Landepad 01", "Heimatbasis"), nicht noch einmal den Geraetenamen.
		var parts: PackedStringArray = device_title.split(" · ", true, 1)
		_heading.visible = false
		_eyebrow.text = parts[1] if parts.size() > 1 else device_title
	# Kredite stehen schon in der Kopfzeile des Spiels: im Terminal weder eigenstaendig noch eingebettet doppelt (Knoten bleibt).
	_credits.visible = false
	_sync_selection()
	_terminal.call("refresh_footer")
	_layout_cards()
	_refit()

static func get_blueprint_details(blueprint_id:String)->String:
	var recipe:Dictionary=load("res://scripts/core/singleplayer_supply_state.gd").get_campaign_recipe(blueprint_id)
	if recipe.is_empty():return ""
	var lines:PackedStringArray=PackedStringArray()
	if String(recipe.item)=="rifle":
		var weapons=load("res://scripts/core/weapon_data.gd")
		lines.append("Basisschaden: %d"%weapons.get_damage_per_hit("rifle"))
		lines.append("Reichweite: %d Felder"%weapons.get_effective_tile_range("rifle"))
	elif String(recipe.item)=="mining_tool":lines.append("Werkzeug zum Abbau\nmarkierter Vorkommen")
	elif String(recipe.item)=="salvage_tool":lines.append("Werkzeug zur Bergung\nmarkierter Wracks")
	elif String(recipe.item)=="backpack":lines.append("Rucksack für %d Inventarplätze" % int(load("res://scripts/mission/inventory_transfer_contract.gd").BACKPACK_CAPACITY))
	elif String(recipe.item) in ["armor_light", "armor_medium", "armor_heavy"]:
		lines.append("Rüstungsklasse: " + {"armor_light":"Leicht", "armor_medium":"Mittel", "armor_heavy":"Schwer"}[String(recipe.item)])
	var count:int=load("res://scripts/core/singleplayer_supply_state.gd").recipe_output_count(recipe)
	if count>1:lines.append("Ergebnis: %d × %s" % [count, String(Dictionary(load("res://scripts/core/ammo_rules.gd").load_rules().get("ammo_items", {})).get(String(recipe.item), String(recipe.item)))])
	lines.append("Herstellung: %d Credits"%int(recipe.cost))
	for item: String in recipe.get("inputs", {}):
		lines.append("Material: %d × %s aus dem Basislager" % [int(recipe.inputs[item]), RESEARCH.item_label(item)])
	return "\n".join(lines)

func set_selected_craft(craft_id: String) -> bool:
	if not _pending.is_empty():
		return false
	if craft_id.is_empty() and _command_handler.is_valid():
		var cleared: Dictionary = _command_handler.call("select_location_view_craft", {"location_id":String(Dictionary(_snapshot.get("location_view", {})).get("location_id", "")), "craft_id":""})
		refresh()
		return bool(cleared.get("ok", false))
	for craft: Dictionary in Array(_snapshot.get("crafts", [])):
		if String(craft.get("craft_id", craft.get("id", ""))) == craft_id:
			var place := String(Dictionary(_snapshot.get("location_view", {})).get("location_id", ""))
			if String(craft.get("location_id", "")) != place or place.is_empty() or not _command_handler.is_valid(): return false
			var result: Dictionary = _command_handler.call("select_location_view_craft", {"location_id":place, "craft_id":craft_id})
			if not bool(result.get("ok", false)): return false
			_feedback.text = ""
			refresh()
			return true
	return false

## Leer = Kauf moeglich, sonst der Grund als Text fuer den Spieler.
func _housing_container_blocker(offer: Dictionary) -> String:
	var supply: Dictionary = _snapshot.get("supply", {})
	var supply_script: GDScript = load("res://scripts/core/singleplayer_supply_state.gd")
	if int(supply.get("campaign_housing", 0)) >= int(offer.get("sites", 0)): return "Kein freier Stellplatz für einen weiteren Wohncontainer"
	if int(supply.get("credits", 0)) < int(supply_script.CONTAINER_HOUSING_COST): return "Ein Wohncontainer kostet %d Credits" % int(supply_script.CONTAINER_HOUSING_COST)
	return ""

func _refresh_campaign_actions(supply: Dictionary) -> void:
	var campaign: Dictionary = _snapshot.get("campaign",{})
	var jobs: Dictionary = campaign.get("jobs",{})
	var progress: Dictionary = campaign.get("progress",{})
	var home_services: Dictionary = _snapshot.get("home_services", {})
	var home := bool(home_services.get("workshop_available", false))
	var local_uploads: Array = home_services.get("upload_job_ids", [])
	var context: Dictionary = Dictionary(_snapshot.get("service_contexts_by_craft_id", {})).get(_selected_craft_id, {})
	var job_craft := String(Dictionary(jobs.get("outpost_recovery", {})).get("craft_id", ""))
	# LC2h H5: Ist das Auftragsschiff verloren (Verlustbeleg), genuegt "ein Schiff" der Flotte am richtigen Ort.
	var job_craft_lost: bool = not job_craft.is_empty() and Array(home_services.get("lost_craft_ids", [])).has(job_craft)
	var is_job_craft: bool = _selected_craft_id == job_craft or (job_craft_lost and not _selected_craft_id.is_empty())
	var at_outpost := String(context.get("location_id", "")) == "trade_outpost" and not _selected_craft_id.is_empty() and is_job_craft
	var has_chip := false
	for job: Dictionary in jobs.values(): has_chip = has_chip or String(job.get("status","")) == "pending_upload"
	has_chip = has_chip or not local_uploads.is_empty() or not String(home_services.get("upload_blocker", "")).is_empty()
	for key in _campaign_buttons:
		var action: Dictionary = _campaign_buttons[key]
		var button: Button = action.button
		var show := String(_snapshot.get("mode","")) == "campaign"
		var enabled := home
		match String(action.operation):
			"campaign_upload":
				show = has_chip
				enabled = not local_uploads.is_empty()
			"campaign_recruit":
				show = show and String(Dictionary(jobs.get("outpost_recovery",{})).get("status","")) in ["active","completed"] and not bool(progress.get("recruited_outpost",false))
				enabled = at_outpost
			"campaign_load_crate":
				show = show and String(Dictionary(jobs.get("outpost_recovery",{})).get("status","")) == "completed" and not bool(progress.get("crate_loaded",false))
				enabled = at_outpost or (String(context.get("location_id", "")) == "homebase" and is_job_craft)
			"campaign_build_pad":
				show = show and bool(progress.get("recruited_pilot",false)) and not bool(progress.get("second_pad_built",false))
				enabled = bool(home_services.get("all_at_home", false))
			"campaign_build_housing":
				var housing_offer:Dictionary=_snapshot.get("housing_offer",{})
				if bool(housing_offer.get("container",false)):
					enabled = _housing_container_blocker(housing_offer).is_empty()
				else:
					enabled = int(supply.get("credits", 0)) >= 500 and int(supply.get("campaign_housing", 0)) < 9
			"campaign_fabricate":
				show = Array(supply.get("blueprints",[])).has(String(action.payload.blueprint_id)) or load("res://scripts/core/singleplayer_supply_state.gd").is_free_recipe(String(action.payload.blueprint_id))
				var quote: Dictionary = supply.get("research", {}).get("fabrication", {}).get(String(action.payload.blueprint_id), {})
				enabled = home and bool(quote.get("ok", false))
			"campaign_research":
				var research: Dictionary = supply.get("research", {}).get("nodes", {}).get(String(action.payload.research_id), {})
				enabled = home and bool(research.get("available", false))
		button.visible = show
		button.disabled = not enabled or not _command_handler.is_valid()
		button.tooltip_text = "Lokaler Zugang oder Voraussetzung fehlt" if not enabled else ""
		if String(action.operation) == "campaign_research" and home:
			button.tooltip_text = String(supply.get("research", {}).get("nodes", {}).get(String(action.payload.research_id), {}).get("message", "Entwicklung derzeit nicht verfügbar"))
		if String(action.operation) == "campaign_fabricate" and home:
			button.tooltip_text = String(supply.get("research", {}).get("fabrication", {}).get(String(action.payload.blueprint_id), {}).get("message", "Herstellung derzeit nicht möglich")) if not enabled else ""

## Dauerauftraege (H3, Fracht): Knoepfe je Frachtauftrag. Uebernehmen steht am Startort, Abliefern am Zielort, Aufgeben ueberall, solange ein Auftrag laeuft.
## Gesperrte Knoepfe tragen ihren Grund als Hinweistext; der erste Grund steht zusaetzlich als Zeile darunter. Rechnet nur, wenn das Fenster aktualisiert wird.
func _refresh_standing(supply: Dictionary, location: String, trade_ready: bool, trade_reason: String) -> void:
	for button: Button in _standing_buttons.values(): button.visible = false
	_standing_abandon.visible = false
	var note := ""
	var entries: Array = Array(Dictionary(_snapshot.get("campaign", {})).get("standing_orders", []))
	var cargo: Dictionary = Dictionary(Dictionary(supply.get("inventory", {})).get("craft:" + _selected_craft_id, {}))
	var in_ship: int = int(Dictionary(cargo.get("items", {})).get(STANDING_CRATE, 0))
	for raw: Variant in entries:
		var entry: Dictionary = Dictionary(raw)
		if String(entry.get("kind", "")) != "freight" or _selected_craft_id.is_empty(): continue
		var id := String(entry.get("id", ""))
		var status := String(entry.get("status", ""))
		var crates: int = int(entry.get("crates", 0))
		var accept: Button = _standing_button("StandingAccept_", id, "standing_accept")
		var deliver: Button = _standing_button("StandingDeliver_", id, "standing_deliver")
		if status == "active":
			_standing_abandon.visible = true
			_standing_abandon.set_meta("order_id", id)
			_standing_abandon.disabled = not _command_handler.is_valid()
			_standing_abandon.tooltip_text = "Beendet den Auftrag ohne Lohn. Die Kisten werden entfernt, die Sperrzeit beginnt."
		if location == String(entry.get("origin", "")):
			var accept_reason := ""
			if not trade_ready: accept_reason = trade_reason
			elif status != "open": accept_reason = String(entry.get("message", ""))
			elif not INVENTORY.fits(cargo, STANDING_CRATE, crates): accept_reason = "Schiffsfracht ist voll – für %d Kisten ist kein Platz." % crates
			accept.visible = true
			accept.text = "Fracht übernehmen: " + String(entry.get("title", "")).trim_prefix("Fracht: ")
			accept.disabled = not accept_reason.is_empty()
			accept.tooltip_text = accept_reason if not accept_reason.is_empty() else "Die Kisten kommen ins Schiff. Lohn gibt es erst bei der Abgabe."
			if note.is_empty() and not accept_reason.is_empty() and status != "active": note = accept_reason
		if status == "active" and location == String(entry.get("destination", "")):
			var deliver_reason := ""
			if not trade_ready: deliver_reason = trade_reason
			elif in_ship < crates: deliver_reason = STANDING_MISSING_TEXT
			deliver.visible = true
			deliver.text = "Fracht abliefern · %d Credits" % int(entry.get("pay", 0))
			deliver.disabled = not deliver_reason.is_empty()
			deliver.tooltip_text = deliver_reason if not deliver_reason.is_empty() else "Die Kisten abgeben und den Lohn bekommen."
			if not deliver_reason.is_empty(): note = deliver_reason
	_standing_note.text = note
	_standing_note.visible = not note.is_empty()

## Der Knopf eines Auftrags (Praefix + Kennung ohne Doppelpunkte als Knotenname); wird beim ersten Bedarf gebaut und danach wiederverwendet.
func _standing_button(prefix: String, id: String, operation: String) -> Button:
	var key: String = prefix + id.replace(":", "_")
	if _standing_buttons.has(key): return _standing_buttons[key]
	var button: Button = _button("", key)
	button.visible = false
	_standing_box.add_child(button)
	_standing_box.move_child(_standing_abandon, -1)
	_standing_box.move_child(_standing_note, -1)
	button.pressed.connect(_submit_standing.bind(operation, id, key))
	_standing_buttons[key] = button
	return button

func _submit_standing(operation: String, order_id: String, key: String) -> void:
	var button: Button = _standing_buttons.get(key)
	if button == null or not _command_handler.is_valid(): return
	if button.disabled:
		_feedback.text = button.tooltip_text
		return
	_send_standing(operation, order_id)

func _submit_standing_abandon() -> void:
	if _standing_abandon.disabled or not _standing_abandon.visible or not _command_handler.is_valid(): return
	_send_standing("standing_abandon", String(_standing_abandon.get_meta("order_id", "")))

## Jeder Klick bekommt eine eigene Anfragekennung mit der Sitzungskennung (wie campaign-service); dieselbe Kennung zweimal waere eine Wiederholung ohne neue Buchung.
func _send_standing(operation: String, order_id: String) -> void:
	if order_id.is_empty(): return
	var context: Dictionary = Dictionary(_snapshot.get("service_contexts_by_craft_id", {})).get(_selected_craft_id, {})
	_sequence += 1
	var payload: Dictionary = {"craft_id": _selected_craft_id, "order_id": order_id, "service_location_id": String(context.get("location_id", "")),
		"request_id": "%s:%d:%s:%d" % [operation.replace("_", "-"), get_instance_id(), _request_session, _sequence]}
	var result: Dictionary = _command_handler.call(operation, payload)
	_feedback.text = String(result.get("message", result.get("reason", "Aktion bestätigt")))
	_availability_feedback = false
	refresh()

func _submit_campaign(key: String) -> void:
	var action: Dictionary = _campaign_buttons.get(key,{})
	if action.is_empty() or action.button.disabled or not _command_handler.is_valid(): return
	var payload: Dictionary = Dictionary(action.payload).duplicate(true)
	payload["craft_id"] = _selected_craft_id
	_sequence += 1
	payload["request_id"] = "campaign-service:%d:%s:%d" % [get_instance_id(),_request_session,_sequence]
	var result: Dictionary = _command_handler.call(String(action.operation),payload)
	_feedback.text = String(result.get("message",result.get("reason","Aktion bestätigt")))
	refresh()

## Handel H2: Ankaufspreis des Haendlers am Ort aus den Daten (Warenboerse vor den Handelsdaten); 0 = kauft nicht. Gleiche Regel wie der Versorgungszustand.
func _post_allows(supply: Dictionary, location: String, item: String) -> bool:
	var post: Dictionary = Dictionary(Dictionary(supply.get("post_goods", {})).get(location, {}))
	return post.is_empty() or Array(post.get("goods", [])).has(item)

func _market_buy_price(supply: Dictionary, location: String, item: String) -> int:
	if not _post_allows(supply, location, item): return 0
	var entry: Dictionary = Dictionary(Dictionary(Dictionary(supply.get("market", {})).get(location, {})).get(item, {}))
	if entry.has("sell_price"): return 0
	if entry.has("buy_price"): return int(entry.buy_price)
	return int(Dictionary(Dictionary(supply.get("commodity_buy_orders", {})).get(location, {})).get(item, 0))

## Handel H2: Kauf eines Stuecks aus der Warenboerse am aktuellen Ort (Befehl buy, Angebotskennung market:<Ort>:<Ware>).
func _submit_market(item: String) -> void:
	var button: Button = _market_buttons.get(item)
	if button == null or not _command_handler.is_valid(): return
	if button.disabled:
		_feedback.text = button.tooltip_text
		return
	var context: Dictionary = Dictionary(_snapshot.get("service_contexts_by_craft_id",{})).get(_selected_craft_id,{})
	var location_id := String(context.get("location_id", ""))
	_sequence += 1
	var request_id: String = "services-market:%d:%s:%d" % [get_instance_id(), _request_session, _sequence]
	var payload: Dictionary = {"craft_id": _selected_craft_id, "request_id": request_id, "service_location_id": location_id, "offer_id": "market:%s:%s" % [location_id, item], "quantity": 1}
	var result: Dictionary = _command_handler.call("buy", payload)
	_feedback.text = _result_text(result, "Kauf bestätigt")
	refresh()

func _submit_sell(slot: int = 0) -> void:
	var sell_button: Button = _sell if slot <= 0 else _sell_extra[slot - 1]
	if sell_button.disabled or not _command_handler.is_valid(): return
	var context: Dictionary = Dictionary(_snapshot.get("service_contexts_by_craft_id",{})).get(_selected_craft_id,{})
	var item := String(sell_button.get_meta("item", ""))
	if item.is_empty(): return
	_sequence += 1
	var cargo:Dictionary=Dictionary(Dictionary(_snapshot.get("supply",{})).get("inventory",{})).get("craft:"+_selected_craft_id,{}).get("items",{})
	var source:="craft:"+_selected_craft_id if int(cargo.get(item,0))>0 else String(context.get("cargo_lift_container_id",""))
	var result: Dictionary = _command_handler.call("sell",{"source_container_id":source,"service_location_id":String(context.get("location_id", "")),"craft_id":_selected_craft_id,"item_id":item,"quantity":1,"request_id":"services-sell:%d:%s:%d" % [get_instance_id(),_request_session,_sequence]})
	_feedback.text = _result_text(result, "Verkauf bestätigt")
	refresh()

func _submit(operation: String, offer_id: String=OFFER_ID) -> void:
	if _pending.has(operation):
		return
	var button: Button = (_buy if offer_id==OFFER_ID else _tool_buttons[offer_id]) if operation == "buy" else (_refuel if operation == "refuel" else (_refuel_full if operation == "refuel_full" else _return))
	if button.disabled or not _command_handler.is_valid():
		_feedback.text = button.tooltip_text
		return
	_sequence += 1
	var request_id: String = "services:%d:%s:%d" % [get_instance_id(), _request_session, _sequence]
	var payload: Dictionary = {"craft_id": _selected_craft_id, "request_id": request_id, "service_location_id":String(Dictionary(Dictionary(_snapshot.get("service_contexts_by_craft_id", {})).get(_selected_craft_id, {})).get("location_id", ""))}
	if operation == "buy":
		payload["offer_id"] = offer_id
		payload["quantity"] = 1
	elif operation == "refuel":
		payload["amount"] = _amount.value
	elif operation == "refuel_full":
		payload["fill"] = true  # Paket F: Menge und Preis bestimmt die Versorgung
	elif operation == "return_homebase":
		# Der Spielerknopf fragt vor einem Rueckzug nach (der Befehl return_homebase selbst bleibt unveraendert).
		payload["ask_retreat"] = true
	var pending: Dictionary = {"request_id": request_id, "payload": payload.duplicate(true), "revision": int(Dictionary(_snapshot.get("supply", {})).get("revision", -1)), "elapsed": false}
	_pending[operation] = pending
	button.disabled = true
	var result: Dictionary = _command_handler.call("refuel" if operation == "refuel_full" else operation, payload)
	if operation == "return_homebase":
		if String(result.get("reason", "")) == "retreat_confirm_needed":
			# Nur nachgefragt: kein Befehl ist offen, der Knopf bleibt druckbar und heisst "Rückzug?" (Frist laeuft im Controller).
			_pending.erase(operation)
			if Time.get_ticks_msec() >= _return_asked_until_msec:
				_return_asked_until_msec = Time.get_ticks_msec() + RETREAT_ASK_MSEC
				get_tree().create_timer(float(RETREAT_ASK_MSEC) / 1000.0 + 0.1, true, false, true).timeout.connect(refresh)
			_feedback.text = String(result.get("message", "Rückzug? Auftrag gilt als abgebrochen."))
			_availability_feedback = false
			refresh()
			return
		_return_asked_until_msec = 0
	pending["result"] = result.duplicate(true)
	_feedback.text = _result_text(result, "Anfrage gesendet")
	_availability_feedback=false
	refresh()
	get_tree().create_timer(DEBOUNCE_SECONDS).timeout.connect(_acknowledgement_delay_elapsed.bind(operation, request_id), CONNECT_ONE_SHOT)

## Antwort der Versorgung als Rueckmeldung. Eine Wiederholung (replayed) ist kein neuer Kauf oder Verkauf.
func _result_text(result: Dictionary, fallback: String) -> String:
	if bool(result.get("replayed", false)): return "Bereits gebucht"
	return String(result.get("message", result.get("reason", fallback)))

func _acknowledgement_delay_elapsed(operation: String, request_id: String) -> void:
	if _pending.has(operation) and String(_pending[operation].request_id) == request_id:
		_pending[operation]["elapsed"] = true
		refresh()

func _release_acknowledged(revision: int) -> void:
	for operation: String in _pending.keys():
		var pending: Dictionary = _pending[operation]
		if not bool(pending.elapsed):
			continue
		var result: Dictionary = Dictionary(pending.get("result", {}))
		if not bool(result.get("ok", false)) or bool(result.get("replayed", false)) or revision > int(pending.revision) or operation == "return_homebase":
			_pending.erase(operation)

func get_presentation_snapshot() -> Dictionary:
	return {"selected_craft_id": _selected_craft_id, "pending_request_count": _pending.size(), "feedback": _feedback.text if _feedback != null else "", "ui_sets_gameplay_truth": false}

## Usability M1 (A2): Statuszeile mit fester Hoehe (eine Zeile, Auslassung statt Umbruch); der volle Text steht im Tooltip.
func _fix_one_line(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.custom_minimum_size.y = ceilf(label.get_line_height()) if label.get_line_height() > 0 else 20.0
	if not label.is_connected("draw", _sync_label_tooltip.bind(label)):
		label.draw.connect(_sync_label_tooltip.bind(label))


func _sync_label_tooltip(label: Label) -> void:
	if label.tooltip_text != label.text:
		label.tooltip_text = label.text


func _label(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	# Alte Groessen auf die Stufen der Stilquelle: bis 15 -> 14, 16-19 -> 16, ab 20 -> 20.
	var step: int = UiTokens.FONT_14 if font_size < 16 else (UiTokens.FONT_16 if font_size < 20 else UiTokens.FONT_20)
	TERMINAL.style_label(label, step)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _button(value: String, node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = value
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	TERMINAL.style_button(button)
	return button

func fit_to_viewport() -> void:
	# Wrapped labels can transiently report thousands of pixels before their
	# first layout. Refit after text updates instead of retaining that height.
	var viewport:=get_viewport_rect()
	if _terminal != null and bool(_terminal.call("is_standalone")):
		# Ortsbesuch-Terminal (O12): eigenes, breiteres Geraet in der Mitte; die rechte Spalte (Kampagnenkarte, Funk) bleibt frei.
		# Hoehe: so, dass Tanken, Haendler und Frachtaufzug ohne Scrollen sichtbar sind, aber das untere Band frei bleibt.
		var width: float = minf(TERMINAL_WIDTH, viewport.size.x - 32.0)
		var max_height: float = clampf(viewport.size.y - TERMINAL_TOP - 120.0, 360.0, 760.0)
		size = Vector2(width, max_height)
		position = Vector2(roundf((viewport.size.x - width) * 0.5), TERMINAL_TOP)
		# So hoch wie der Inhalt (Fusszeile direkt darunter), hoechstens max_height; laengerer Inhalt scrollt im Terminal.
		_terminal.call("fit_to_height", max_height)
		_layout_terminal()
		size.y = minf(max_height, float(_terminal.call("get_combined_minimum_size").y))
		return
	size=Vector2(330,0)
	position=Vector2(maxf(viewport.size.x-size.x-20,16),196)

func _ground_request(operation:String, payload:Dictionary)->void:
	if not _command_handler.is_valid():return
	_sequence+=1
	var context:Dictionary=Dictionary(_snapshot.get("service_contexts_by_craft_id",{})).get(_selected_craft_id,{})
	payload.merge({"craft_id":_selected_craft_id,"service_location_id":String(context.get("location_id","")),"request_id":"ground-service:%d:%s:%d"%[get_instance_id(),_request_session,_sequence]},true)
	var result:Dictionary=_command_handler.call(operation,payload)
	_feedback.text=_result_text(result,"")
	refresh()

func _ground_cargo_request(load_ship:bool)->void:
	var context:Dictionary=Dictionary(_snapshot.get("service_contexts_by_craft_id",{})).get(_selected_craft_id,{})
	var lift:=String(context.get("cargo_lift_container_id",""))
	_ground_request("cargo_transfer_all",{"source_container_id":lift if load_ship else "craft:"+_selected_craft_id,"destination_container_id":"craft:"+_selected_craft_id if load_ship else lift})
