extends VBoxContainer
## Wiederverwendbarer Baustein: das gewaehlte Schiff mit Bild, Pilot-/Turmschuetzenplatz, Passagierplaetzen und Fracht.
## Der Pilot-Auswahlkasten wird vom Aufrufer in `pilot_host` gehaengt (Befehl `pilot` bleibt beim Aufrufer).
## Leere Plaetze sind grau schraffiert (Ablegefelder), belegte zeigen den Namen. Befehle sendet der Aufrufer ueber die Signale.
## Paket O8: die Plaetze liegen auf dem Schiffsumriss (`ShipOutline`, Draufsicht aus dem Modell, fehlt er, bleibt das Raster), drei
## Bereitschafts-Lampen (`ReadinessLamps`) zeigen Sprit, Besatzung und Abflug aus dem Zustand (der Aufrufer liefert `lamps`),
## freie Plaetze pulsieren, solange eine passende Person oder ein Trupp gezogen wird (UiMotion.pulse_start), und ein neu
## besetzter Platz rastet ein (UiMotion.settle).
const INVENTORY_PANEL: GDScript = preload("res://scripts/ui/components/personnel_inventory_panel.gd")
const DRAG_SURFACE: GDScript = preload("res://scripts/meta/operations_drag_surface.gd")
const TACTICAL_UI_THEME: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const CYAN := UiTokens.TEAL
const CREAM := UiTokens.TEXT
const MUTED := UiTokens.TEXT_MUTED
const GOLD := UiTokens.AMBER
const PORTRAITS: GDScript = preload("res://scripts/meta/portrait_identity_catalog.gd")
## Feste Farbpalette fuer den Trupp-Streifen am rechten Rand der Passagierplaetze (je Trupp eine Farbe).
const TEAM_COLORS: Array[Color] = [UiTokens.MAP_TEAM_1, UiTokens.MAP_TEAM_2, UiTokens.MAP_TEAM_3, UiTokens.MAP_TEAM_4, UiTokens.MAP_TEAM_5, UiTokens.MAP_TEAM_6]
## Platzaufteilung je Schiffsmodell: Turmschuetzenplaetze. Alle anderen Modelle: keiner. Passagiere = Kapazitaet - Pilot - Turmschuetze.
const SEAT_CONTRACT = preload("res://scripts/mission/ship_seat_layout_contract.gd")
const GUNNER_SEATS := SEAT_CONTRACT.GUNNER_SEATS
const MAX_PASSENGERS := SEAT_CONTRACT.MAX_PASSENGERS
## Draufsicht je Schiffsmodell (weiss auf durchsichtig, gebacken von scripts/tools/ship_outline_bake.gd). Fehlt sie, bleibt das Raster.
const OUTLINES := {
	"cutlass": "res://Assets/curated/ui_umrisse_20261130/cutlass_01.png",
	"buccaneer": "res://Assets/curated/ui_umrisse_20261130/buccaneer_01.png",
}
## Lampen-Zustaende: bereit (GREEN, gefuellt), fehlt etwas (TEXT_MUTED, Ring), gesperrt (RED, gefuellt mit Kreuz). Amber bleibt dem Handeln.
## Kompakte Platzkarten: Porträt 40, Name darunter.
const SEAT_WIDTH := 164.0
const SEAT_HEIGHT := 80.0
const PORTRAIT := 32.0
const MARK_NAME := "Mark_"
## Das Deck fuellt die Spalte (Mindesthoehe); der Umriss wird im Deck eingepasst (Seitenverhaeltnis, zentriert) und ist so breit, dass
## alle Plaetze im Umriss-Rechteck liegen (460 hoch: Umriss rund 350 breit, das Platzgitter 2 x 164 + 6 = 334).
const DECK_MIN_HEIGHT := 460.0
const LAMP_READY := "ready"
const LAMP_MISSING := "missing"
const LAMP_BLOCKED := "blocked"
signal pilot_dropped(unit_id: String)
signal fireteam_dropped(fireteam_id: String)
signal pilot_cleared
signal unboard_requested(fireteam_id: String)
## Einzelperson auf einen Platz gezogen: seat = "passenger" oder "gunner". Der Aufrufer entscheidet und meldet Ablehnungen ueber show_message.
signal person_dropped(unit_id: String, seat: String)
var pilot_validator: Callable = Callable()
## Callable(fireteam_id) -> String: leer = Trupp passt, sonst die Ablehnungsmeldung.
var fireteam_check: Callable = Callable()
var pilot_host: VBoxContainer
## O8: Aufnahmeplaetze fuer den Aufrufer: Kopf (Flugdeck-/Schiffswahl) oben, Aktionen (Kraefte, Knoepfe) unter dem Deck.
var header_host: VBoxContainer
var primary_host: VBoxContainer
var actions_host: VBoxContainer
var _preview: TextureRect
var _name: Label
var _status: Label
var _pilot_slot: Label
var _pilot_card: Pulse
var _pilot_portrait: TextureRect
var _pilot_info: Label
var _pilot_hatch: Control
var _pilot_clear: Button
var _pilot_box: PanelContainer
var _troops: GridContainer
var _gunner_box: PanelContainer
var _gunner_label: Label
var _gunner_hatch: Control
var _gunner_portrait: TextureRect
var _pilot_dot: ColorRect
var _gunner_dot: ColorRect
var _gunner_info: Label
var _message: Label
var _cargo_title: Label
var _cargo: Label
var _labels: Dictionary = {}
var _signature: String = ""
var _passenger_slots: int = 0
var _craft_name: String = ""
var _outline: TextureRect
var _deck: PanelContainer
var _lamps_row: VBoxContainer
var _ammo_notice: Label
var _boarding_strip: VBoxContainer
var _boarding_text: Label
var _boarding_bar: ProgressBar
var _boarding_ratio_seen: float = -1.0
var _contour: TextureRect
var _lamps: Dictionary = {}
var _mark_layer: Control
var _marks: Dictionary = {}
var _free_marks: Dictionary = {}
## Personen, die beim letzten Stand auf einem Platz sassen (fuer das Einrasten neu besetzter Plaetze).
var _seated_known: Dictionary = {}
var _snap_armed: bool = false

## D1: Einsteigefortschritt aus dem Schnappschuss-Eintrag eines Schiffs (nur Zaehlen, keine eigenen Regeln):
## {visible, total, aboard, walking, ratio, text}. Gezaehlt werden der Pilot (falls zugewiesen) und die Trupp-Personen ohne Doppelzaehlung.
## `walking` = Personen, die zum Schiff gehen oder schon am Schiff auf die Gruppe warten (payload_boarding / pilot_boarding).
static func boarding_summary(craft: Dictionary) -> Dictionary:
	var total: int = 0
	var aboard: int = 0
	var walking: int = 0
	var seen: Dictionary = {}
	var pilot_id: String = String(craft.get("pilot_id", ""))
	if not pilot_id.is_empty():
		seen[pilot_id] = true
		total += 1
		if bool(craft.get("pilot_aboard", false)):
			aboard += 1
		elif String(craft.get("pilot_boarding", "")) in ["walking", "arrived"]:
			walking += 1
	var ids: Array = Array(craft.get("payload_unit_ids", []))
	var flags: Array = Array(craft.get("payload_aboard", []))
	var states: Array = Array(craft.get("payload_boarding", []))
	for index in ids.size():
		var id: String = String(ids[index])
		if seen.has(id):
			continue
		seen[id] = true
		total += 1
		if index < flags.size() and bool(flags[index]):
			aboard += 1
		elif index < states.size() and String(states[index]) in ["walking", "arrived"]:
			walking += 1
	var text: String = ""
	if total > 0:
		if bool(craft.get("busy", false)):
			text = "Im Flug · %d an Bord" % aboard
		elif aboard >= total:
			text = "Alle %d an Bord" % total
		elif walking > 0:
			text = "Einsteigen: %d von %d an Bord · %d %s zum Schiff" % [aboard, total, walking, "geht" if walking == 1 else "gehen"]
		else:
			text = "Einsteigen: %d von %d an Bord" % [aboard, total]
	return {"visible": total > 0, "total": total, "aboard": aboard, "walking": walking,
		"ratio": float(aboard) / float(total) if total > 0 else 0.0, "text": text}

## Sitzaufteilung aus dem Schnappschuss-Eintrag eines Schiffs: {gunner, passengers}.
static func seat_layout(craft: Dictionary) -> Dictionary:
	return SEAT_CONTRACT.layout(craft)

func _init() -> void:
	name = "ShipDetail"
	add_theme_constant_override("separation", 8)
	_labels = INVENTORY_PANEL.get_script_constant_map().get("LABELS", {})
	# Kopf: der Aufrufer haengt hier Flugdeck- und Schiffswahl ein (Dropdowns).
	header_host = VBoxContainer.new()
	header_host.name = "ShipHeader"
	header_host.add_theme_constant_override("separation", UiTokens.SPACE_8)
	add_child(header_host)
	_preview = TextureRect.new()
	_preview.name = "CraftPreview"
	_preview.custom_minimum_size = Vector2(0, 96)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# O8: das Schiff zeigt die 3D-Vorschau rechts und der Umriss im Deck; kein drittes Schiffsbild im Kopf (Knoten bleibt).
	_preview.visible = false
	add_child(_preview)
	_name = _label("Kein Schiff", UiTokens.FONT_20, CREAM)
	_name.name = "CraftName"
	_name.visible = false  # O8: der Name steht im Auswahlfeld im Kopf; keine doppelte Anzeige (Knoten bleibt)
	add_child(_name)
	_status = _label("", UiTokens.FONT_16, CYAN)
	_status.name = "CraftStatus"
	add_child(_status)
	# Drei Bereitschafts-Lampen (Sprit, Besatzung, Abflug); sie erscheinen, sobald der Aufrufer `lamps` liefert.
	_lamps_row = VBoxContainer.new()
	_lamps_row.name = "ReadinessLamps"
	_lamps_row.add_theme_constant_override("separation", UiTokens.SPACE_4)
	_lamps_row.visible = false
	add_child(_lamps_row)
	for lamp_def: Array in [["fuel", "Sprit"], ["crew", "Besatzung"], ["launch", "Abflug"]]:
		var lamp := Lamp.new(String(lamp_def[0]), String(lamp_def[1]))
		_lamps[String(lamp_def[0])] = lamp
		_lamps_row.add_child(lamp)
	# E6: Hinweis vor dem Abheben; er sperrt nichts, die Ueberschrift folgt weiter allein der Abfluglampe.
	_ammo_notice = _label("", UiTokens.FONT_14, UiTokens.TEXT)
	_ammo_notice.name = "AmmoNotice"
	_ammo_notice.visible = false
	add_child(_ammo_notice)
	# D1: Einsteigen sichtbar: "Einsteigen: 2 von 4 an Bord" mit Balken, aus dem Zustand des Schnappschusses (nichts gerechnet ausser Zaehlen).
	_boarding_strip = VBoxContainer.new()
	_boarding_strip.name = "BoardingProgress"
	_boarding_strip.add_theme_constant_override("separation", UiTokens.SPACE_4)
	_boarding_strip.visible = false
	add_child(_boarding_strip)
	_boarding_text = _label("", UiTokens.FONT_16, CREAM)
	_boarding_text.name = "BoardingText"
	_boarding_strip.add_child(_boarding_text)
	_boarding_bar = ProgressBar.new()
	_boarding_bar.name = "BoardingBar"
	_boarding_bar.custom_minimum_size.y = UiTokens.SPACE_8
	_boarding_bar.show_percentage = false
	_boarding_bar.min_value = 0.0
	_boarding_bar.max_value = 1.0
	_boarding_bar.step = 0.001
	_boarding_bar.add_theme_stylebox_override("background", TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_2, UiTokens.LINE, 1, Vector4.ZERO, UiTokens.RADIUS_CHIP))
	_boarding_bar.add_theme_stylebox_override("fill", TACTICAL_UI_THEME.new_box(UiTokens.AMBER, UiTokens.AMBER, 0, Vector4.ZERO, UiTokens.RADIUS_CHIP))
	_boarding_strip.add_child(_boarding_bar)
	# Hauptaktion (Abheben) und ihr Grund stehen gleich unter den Lampen: so bleibt sie ohne Scrollen erreichbar.
	primary_host = VBoxContainer.new()
	primary_host.name = "ShipPrimaryAction"
	primary_host.add_theme_constant_override("separation", UiTokens.SPACE_4)
	add_child(primary_host)
	# Ein auf das Schiffsdetail gezogener Trupp geht wie bei der Schiffskarte an Bord.
	set_drag_forwarding(Callable(), _can_drop_fireteam, _drop_fireteam)
	# Plaetze auf dem Schiffsumriss: Deck = ruhige Flaeche, darauf der Umriss (Nase oben) und die Plaetze.
	_deck = PanelContainer.new()
	_deck.name = "SeatDeck"
	_deck.add_theme_stylebox_override("panel", TACTICAL_UI_THEME.new_box(UiTokens.INK, UiTokens.INK, 0))
	add_child(_deck)
	_outline = TextureRect.new()
	_outline.name = "ShipOutline"
	_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# Der Umriss wird mit Seitenverhaeltnis eingepasst (zentriert, so gross wie das Deck zulaesst); das Deck waechst mit der Breite mit.
	_outline.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Fuellung LINE mit Deckkraft 0,25, darueber eine Kontur von 1 px in TEXT_MUTED (Deckkraft 0,5).
	_outline.self_modulate = Color(UiTokens.LINE, 0.25)
	_outline.visible = false
	_deck.add_child(_outline)
	_contour = TextureRect.new()
	_contour.name = "ShipContour"
	_contour.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_contour.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_contour.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_contour.self_modulate = Color(UiTokens.TEXT_MUTED, 0.7)
	_contour.visible = false
	_deck.add_child(_contour)
	_deck.custom_minimum_size.y = DECK_MIN_HEIGHT
	_deck.resized.connect(_fit_deck)
	# Der Umriss fuellt das ganze Deck; die Plaetze sitzen mit Rand darauf (oben die Nase, unten das Heck bleiben frei).
	var deck_margin := MarginContainer.new()
	deck_margin.name = "SeatDeckMargin"
	deck_margin.add_theme_constant_override("margin_left", UiTokens.SPACE_8)
	deck_margin.add_theme_constant_override("margin_right", UiTokens.SPACE_8)
	deck_margin.add_theme_constant_override("margin_top", UiTokens.SPACE_12)
	deck_margin.add_theme_constant_override("margin_bottom", UiTokens.SPACE_8)
	_deck.add_child(deck_margin)
	var deck_body := VBoxContainer.new()
	deck_body.name = "SeatDeckBody"
	deck_body.add_theme_constant_override("separation", UiTokens.SPACE_8)
	deck_margin.add_child(deck_body)
	# Ebene fuer die Raender der Plaetze (ueber den Plaetzen, faengt keine Klicks).
	_mark_layer = Control.new()
	_mark_layer.name = "MarkLayer"
	_mark_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck.add_child(_mark_layer)
	_deck.resized.connect(_sync_marks)
	deck_body.alignment = BoxContainer.ALIGNMENT_CENTER
	# Pilot- und Turmschuetzenplatz untereinander statt nebeneinander: der Pilot bekommt die volle Breite (Name und Rolle/Status ohne Abschneiden).
	var row := VBoxContainer.new()
	row.name = "SeatRow"
	row.add_theme_constant_override("separation", 6)
	deck_body.add_child(row)
	_pilot_box = DRAG_SURFACE.new()
	_pilot_box.name = "PilotSlot"
	# Der Pilot sitzt an der Nase: schmaler Platz in der Mitte des Decks.
	_pilot_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pilot_box.custom_minimum_size = Vector2(SEAT_WIDTH * 1.6, SEAT_HEIGHT)
	_pilot_box.set_meta("guide_short", true)
	_pilot_box.set("accepted_type", "homebase_unit_card")
	_pilot_box.set("drop_validator", func(payload: Dictionary) -> bool: return _pilot_payload_ok(payload))
	_pilot_box.connect("payload_dropped", func(payload: Dictionary): _handle_pilot_drop(payload))
	_pilot_box.tooltip_text = "Person hierher ziehen: wird Pilot dieses Schiffs"
	row.add_child(_pilot_box)
	_pilot_hatch = Hatch.new()
	_pilot_box.add_child(_pilot_hatch)
	var pilot_inner := VBoxContainer.new()
	pilot_inner.add_theme_constant_override("separation", 2)
	_pilot_box.add_child(pilot_inner)
	var pilot_line := HBoxContainer.new()
	pilot_inner.add_child(pilot_line)
	# Pilotkarte wie die Minikarte unter Personal: Portraet, Name, Rolle/Status. Pulsiert, solange der Pilot nicht an Bord ist.
	_pilot_card = Pulse.new()
	_pilot_card.name = "PilotCard"
	_pilot_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pilot_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pilot_card.add_theme_constant_override("separation", 2)
	pilot_line.add_child(_pilot_card)
	_pilot_portrait = _portrait(Vector2(PORTRAIT, PORTRAIT))
	_pilot_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pilot_portrait.name = "PilotPortrait"
	_pilot_portrait.visible = false
	_pilot_card.add_child(_pilot_portrait)
	var pilot_text := VBoxContainer.new()
	pilot_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pilot_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pilot_text.add_theme_constant_override("separation", 0)
	_pilot_card.add_child(pilot_text)
	_pilot_slot = _label("Pilot", UiTokens.FONT_16, MUTED)
	_pilot_slot.name = "PilotName"
	_pilot_slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pilot_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pilot_name_row := HBoxContainer.new()
	pilot_name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pilot_name_row.add_theme_constant_override("separation", 4)
	pilot_name_row.add_child(_pilot_slot)
	_pilot_dot = _team_dot("PilotTeamDot")
	pilot_name_row.add_child(_pilot_dot)
	pilot_text.add_child(pilot_name_row)
	_pilot_info = _compact_label("", UiTokens.FONT_16, CYAN)
	_pilot_info.name = "PilotInfo"
	_pilot_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pilot_info.visible = false
	_pilot_info.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_pilot_info.resized.connect(func(): _refit_parts(_pilot_info))
	pilot_text.add_child(_pilot_info)
	_pilot_clear = _clear_button("PilotClear", "Pilot entfernen")
	_pilot_clear.pressed.connect(func(): pilot_cleared.emit())
	pilot_line.add_child(_pilot_clear)
	_hover_only(_pilot_clear, _pilot_box)
	pilot_host = VBoxContainer.new()
	pilot_host.name = "PilotHost"
	pilot_inner.add_child(pilot_host)
	_gunner_box = DRAG_SURFACE.new()
	_gunner_box.name = "GunnerSlot"
	_gunner_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_gunner_box.custom_minimum_size = Vector2(SEAT_WIDTH * 1.6, SEAT_HEIGHT)
	_gunner_box.set_meta("guide_short", true)
	# Turmschuetzenplatz: belegbar (Person sitzt dort und zaehlt als an Bord); eine Schusslogik gibt es dazu noch nicht.
	_gunner_box.set("accepted_type", "homebase_unit_card")
	_gunner_box.set("drop_validator", func(payload: Dictionary) -> bool: return _person_payload_ok(payload))
	_gunner_box.connect("payload_dropped", func(payload: Dictionary): _handle_person_drop(payload, "gunner"))
	_gunner_box.tooltip_text = "Person hierher ziehen: sitzt als Turmschütze (noch ohne Schusslogik)"
	_gunner_box.add_theme_stylebox_override("panel", _empty_box())
	_gunner_hatch = Hatch.new()
	_gunner_box.add_child(_gunner_hatch)
	# Turmschuetze wie die anderen Karten: Portraet, Name, Rolle/Status (leer: nur "Turmschuetze").
	var gunner_card := VBoxContainer.new()
	gunner_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gunner_card.alignment = BoxContainer.ALIGNMENT_CENTER
	gunner_card.add_theme_constant_override("separation", 2)
	_gunner_box.add_child(gunner_card)
	_gunner_portrait = _portrait(Vector2(PORTRAIT, PORTRAIT))
	_gunner_portrait.name = "GunnerPortrait"
	_gunner_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_gunner_portrait.visible = false
	gunner_card.add_child(_gunner_portrait)
	_gunner_label = _label("Turmschütze", UiTokens.FONT_16, MUTED)
	_gunner_label.name = "GunnerName"
	_gunner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gunner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gunner_name_row := HBoxContainer.new()
	gunner_name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gunner_name_row.add_theme_constant_override("separation", 4)
	gunner_name_row.add_child(_gunner_label)
	_gunner_dot = _team_dot("GunnerTeamDot")
	gunner_name_row.add_child(_gunner_dot)
	gunner_card.add_child(gunner_name_row)
	_gunner_info = _compact_label("", UiTokens.FONT_16, CYAN)
	_gunner_info.name = "GunnerInfo"
	_gunner_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gunner_info.visible = false
	gunner_card.add_child(_gunner_info)
	row.add_child(_gunner_box)
	# Aktionen (Kraefte-Balken, Knoepfe) unter dem Deck; der Aufrufer haengt sie hier ein.
	actions_host = VBoxContainer.new()
	actions_host.name = "ShipActions"
	actions_host.add_theme_constant_override("separation", UiTokens.SPACE_8)
	var cabin_title := _label("Passagierplätze", UiTokens.FONT_14, MUTED)
	cabin_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cabin_title.visible = false  # spart Hoehe: die Plaetze sind durch ihre Beschriftung ("Passagier") erklaert
	deck_body.add_child(cabin_title)
	_troops = GridContainer.new()
	_troops.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_troops.name = "TroopSlots"
	_troops.columns = 2
	_troops.add_theme_constant_override("h_separation", 6)
	_troops.add_theme_constant_override("v_separation", 4)
	deck_body.add_child(_troops)
	add_child(actions_host)
	# Meldung "passt nicht": RED ab 16 px (Amber bleibt dem Handeln).
	_message = _label("", UiTokens.FONT_16, UiTokens.RED)
	_message.name = "SeatMessage"
	_message.visible = false
	add_child(_message)
	_cargo_title = _label("Fracht", UiTokens.FONT_16, MUTED)
	add_child(_cargo_title)
	var cargo_box := PanelContainer.new()
	cargo_box.name = "Cargo"
	# O8: reiner Text ohne Eingabe-Linie (Fracht ist Anzeige, kein Feld).
	cargo_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(cargo_box)
	_cargo = _label("Leer", UiTokens.FONT_16, CREAM)
	cargo_box.add_child(_cargo)

func show_message(text: String) -> void:
	_message.text = text
	_message.visible = not text.is_empty()

## Umriss des Schiffsmodells hinter den Plaetzen; ohne Bild bleibt das Raster (Deck ohne Umriss).
func _update_outline(model_id: String) -> void:
	var path: String = String(OUTLINES.get(model_id, ""))
	if String(_outline.get_meta("rendered_path", "__unset")) != path:
		_outline.texture = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
		_outline.set_meta("rendered_path", path)
		var contour_path: String = path.replace(".png", "_kontur.png")
		_contour.texture = load(contour_path) as Texture2D if not path.is_empty() and ResourceLoader.exists(contour_path) else null
	_outline.visible = _outline.texture != null
	_contour.visible = _contour.texture != null and _outline.visible
	_fit_deck.call_deferred()

## Das Deck ist mindestens so hoch wie der Umriss bei voller Deckbreite (Seitenverhaeltnis): so fuellt der Umriss die Breite
## und die Plaetze liegen in Nase und Kabine.
func _fit_deck() -> void:
	if _outline == null or _outline.texture == null or _deck.size.x <= 0.0:
		return
	# Korrekturrunde 3: kein Mindestwachstum mehr nach der Breite; das Deck richtet sich nach dem Inhalt, damit es ohne Scrollen ganz sichtbar ist.
	if not is_equal_approx(_deck.custom_minimum_size.y, DECK_MIN_HEIGHT):
		_deck.custom_minimum_size.y = DECK_MIN_HEIGHT

## Lampen aus den Eintraegen {id, state, reason, tip} des Aufrufers; ohne Eintraege bleibt die Zeile weg.
## Rueckgabe: Gesamtzustand fuer die Zeile "Bereit" / "Nicht bereit" ({ready, text}); leer ohne Lampen.
## Gesamtzustand = Abflug frei: Ein nicht voller Tank, mit dem der Abflug erlaubt ist, macht das Schiff nicht "Nicht bereit".
func _update_lamps(entries: Array) -> Dictionary:
	_lamps_row.visible = not entries.is_empty()
	var first_reason := ""
	var all_ready := not entries.is_empty()
	var state_of_launch := ""
	for entry_variant in entries:
		var entry: Dictionary = Dictionary(entry_variant)
		var lamp: Lamp = _lamps.get(String(entry.get("id", ""))) as Lamp
		var state: String = String(entry.get("state", LAMP_MISSING))
		if String(entry.get("id", "")) == "launch":
			state_of_launch = state
		if lamp != null:
			lamp.set_state(state, String(entry.get("tip", "")), String(entry.get("reason", "")))
		if state != LAMP_READY:
			all_ready = false
			if first_reason.is_empty():
				first_reason = "%s %s" % [lamp.caption_text() if lamp != null else "", String(entry.get("reason", ""))]
	if entries.is_empty():
		return {}
	if state_of_launch == LAMP_READY:
		all_ready = true
	# Kopfzeile nur "Bereit" / "Nicht bereit"; die Gruende zeigen die Lampen darunter.
	return {"ready": all_ready, "text": "Bereit" if all_ready else "Nicht bereit", "first_reason": first_reason.strip_edges()}

## D1: Zeile und Balken "Einsteigen" nachziehen. Der Balken fuellt sich weich (UiMotion.fill_to, mit "Bewegungen reduzieren" sofort);
## Amber solange jemand fehlt, Gruen wenn alle an Bord sind. Ohne Personen am Schiff bleibt der Streifen weg.
func _update_boarding(craft: Dictionary) -> void:
	var summary: Dictionary = boarding_summary(craft)
	_boarding_strip.visible = bool(summary.visible)
	# Die alte Kraefte-Zeile mit duennem Balken (Knoten "FlightdeckReadiness" des Aufrufers) ersetzt dieser Streifen, solange er da ist.
	var legacy: Control = primary_host.get_node_or_null("FlightdeckReadiness") as Control
	if legacy != null:
		legacy.visible = not _boarding_strip.visible
	_boarding_text.text = String(summary.text)
	var done: bool = int(summary.total) > 0 and int(summary.aboard) >= int(summary.total)
	_boarding_text.add_theme_color_override("font_color", UiTokens.GREEN if done else CREAM)
	var fill: StyleBoxFlat = _boarding_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		fill.bg_color = UiTokens.GREEN if done else UiTokens.AMBER
		fill.border_color = fill.bg_color
	var ratio: float = float(summary.ratio)
	_boarding_bar.set_meta("ratio", ratio)
	_boarding_bar.tooltip_text = String(summary.text)
	if not is_equal_approx(ratio, _boarding_ratio_seen):
		_boarding_ratio_seen = ratio
		UiMotion.fill_to(_boarding_bar, ratio)

## Aktueller Einsteigefortschritt als Zahl/Text fuer Pruefer und Aufnahmen: {visible, total, aboard, walking, ratio, text}.
func boarding_state() -> Dictionary:
	var result: Dictionary = {"visible": _boarding_strip.visible, "text": _boarding_text.text, "ratio": float(_boarding_bar.get_meta("ratio", 0.0)), "bar_value": _boarding_bar.value}
	return result

## Zustand einer Lampe: "ready" / "missing" / "blocked"(leer, wenn es die Lampe nicht gibt). Fuer Pruefer und Aufnahmen.
func lamp_state(lamp_id: String) -> String:
	var lamp: Lamp = _lamps.get(lamp_id) as Lamp
	return lamp.state if lamp != null else ""

## Freie Plaetze (mit Schraffur), die gerade eine Person oder einen Trupp annehmen. Ohne Zieh-Daten: alle freien Plaetze.
func _free_seats(data: Variant = null) -> Array[Control]:
	var seats: Array[Control] = []
	var candidates: Array = [_pilot_box, _gunner_box]
	candidates.append_array(_troops.get_children())
	for candidate in candidates:
		var seat := candidate as Control
		if seat == null or not seat.visible or not seat.has_method("accepts_payload"):
			continue
		var hatch: Control = seat.find_child("Hatch", true, false) as Control
		if hatch == null or not hatch.visible:
			continue
		if data != null and not bool(seat.call("accepts_payload", data)):
			continue
		seats.append(seat)
	return seats

## Pulsieren (UiMotion.pulse_start): solange etwas gezogen wird, das auf einen freien Platz passt; sonst Ruhe.
## Mit "Bewegungen reduzieren" bleibt jeder Platz ruhig stehen (pulse_start tut dann nichts).
func _pulse_free_seats(on: bool) -> void:
	var drag_data: Variant = null
	if on:
		var viewport: Viewport = get_viewport()
		drag_data = viewport.gui_get_drag_data() if viewport != null and viewport.gui_is_dragging() else null
	var candidates: Array = [_pilot_box, _gunner_box]
	candidates.append_array(_troops.get_children())
	for candidate in candidates:
		var seat := candidate as Control
		if seat != null and bool(seat.get_meta("pulsing", false)):
			UiMotion.pulse_stop(seat)
			seat.set_meta("pulsing", false)
			_set_mark(seat, false)
	if not on or drag_data == null:
		return
	# Alle passenden freien Plaetze zugleich: Deckkraft pulsiert, dazu ein gestrichelter Amber-Rand (nimmt an).
	for seat: Control in _free_seats(drag_data):
		UiMotion.pulse_start(seat)
		seat.set_meta("pulsing", true)
		_set_mark(seat, true)

## Amber-Rand eines annehmenden Platzes (gestrichelt 2 px = "passt hierher", durchgezogen mit Haken = eingerastet).
## Die Raender liegen auf einer eigenen Ebene ueber dem Deck, nicht im Platz: so pulsiert der Rand nicht mit dem Platz mit und bleibt voll AMBER.
func _set_mark(seat: Control, on: bool, color: Color = UiTokens.AMBER, solid: bool = false) -> Control:
	return _mark_for(_marks, seat, on, color, solid, 2.0, solid)

## Gestrichelter LINE-Rand an freien Plaetzen (Ablageziele).
func _set_free_mark(seat: Control, on: bool) -> void:
	_mark_for(_free_marks, seat, on and seat != null, UiTokens.LINE, false, 1.5, false)

## Der Amber-Rand des Platzes (null, wenn keiner da ist). Fuer Pruefer.
func mark_of(seat: Control) -> Control:
	var mark: Control = _marks.get(seat.get_instance_id()) as Control
	return mark if mark != null and is_instance_valid(mark) else null

## Der gestrichelte LINE-Rand eines freien Platzes (null, wenn der Platz belegt ist). Fuer Pruefer.
func free_mark_of(seat: Control) -> Control:
	var mark: Control = _free_marks.get(seat.get_instance_id()) as Control
	return mark if mark != null and is_instance_valid(mark) else null

func _mark_for(book: Dictionary, seat: Control, on: bool, color: Color, solid: bool, width: float, with_check: bool) -> Control:
	var key: int = seat.get_instance_id()
	var mark: Control = book.get(key) as Control
	if mark != null and not is_instance_valid(mark):
		mark = null
		book.erase(key)
	if not on:
		if mark != null:
			book.erase(key)
			mark.get_parent().remove_child(mark)
			mark.queue_free()
		return null
	if mark == null:
		mark = Control.new()
		mark.name = "Mark_" + seat.name
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.set_meta("seat", seat)
		_mark_layer.add_child(mark)
		book[key] = mark
		mark.draw.connect(func() -> void:
			var mark_color := Color(mark.get_meta("mark_color", UiTokens.AMBER))
			var line_width: float = float(mark.get_meta("mark_width", 2.0))
			if bool(mark.get_meta("solid", false)):
				mark.draw_rect(Rect2(Vector2.ONE, mark.size - Vector2(2, 2)), mark_color, false, line_width)
			else:
				DRAG_SURFACE._draw_dashed_rect(mark, mark_color, line_width))
		if not seat.has_meta("marks_synced"):
			seat.set_meta("marks_synced", true)
			seat.item_rect_changed.connect(_sync_marks)
			seat.visibility_changed.connect(_sync_marks)
	mark.set_meta("mark_color", color)
	mark.set_meta("solid", solid)
	mark.set_meta("mark_width", width)
	if with_check and mark.get_node_or_null("Check") == null:
		# Eingerastet: durchgezogener Rand und ein 20-px-Haken in der eigenen Ecke oben rechts (nicht auf Text).
		var check := UiShellIcons.icon_rect("haken", 20, color)
		check.name = "Check"
		mark.add_child(check)
	_place_mark(mark, seat)
	return mark

func _place_mark(mark: Control, seat: Control) -> void:
	mark.visible = seat.is_visible_in_tree()
	if not seat.is_inside_tree() or not mark.is_inside_tree():
		return
	mark.global_position = seat.global_position
	mark.size = seat.size
	var check: Control = mark.get_node_or_null("Check") as Control
	if check != null:
		check.position = Vector2(maxf(mark.size.x - 26.0, 0.0), 4.0)
	mark.queue_redraw()

## Raender mit ihren Plaetzen abgleichen; Raender verschwundener Plaetze (neu gebaute Liste) werden entfernt.
func _sync_marks() -> void:
	for book: Dictionary in [_marks, _free_marks]:
		for key: Variant in book.keys():
			var mark: Control = book[key] as Control
			var seat: Control = mark.get_meta("seat") as Control if mark != null and is_instance_valid(mark) and is_instance_valid(mark.get_meta("seat", null)) else null
			if seat == null or not seat.is_inside_tree():
				book.erase(key)
				if mark != null and is_instance_valid(mark):
					mark.queue_free()
				continue
			_place_mark(mark, seat)

## Einrasten eines neu besetzten Platzes: erst eine Kleinigkeit angehoben, dann federnd zurueck (UiMotion.settle; reduziert: sofort).
func _snap_in(seat: Variant) -> void:
	if not is_inside_tree() or not is_instance_valid(seat) or not seat is Control:
		return
	await get_tree().process_frame
	if not is_instance_valid(seat) or not seat.is_inside_tree():
		return
	seat.scale = UiMotion.LIFT_SCALE
	UiMotion.settle(seat)
	# Der Amber-Rand verblasst beim Einrasten (reduziert: gar nicht erst gezeigt).
	if not UiMotion.is_reduced():
		var mark: Control = _set_mark(seat, true, UiTokens.AMBER, true)
		if mark != null:
			var fade: Tween = mark.create_tween()
			fade.tween_property(mark, "modulate:a", 0.0, UiTokens.T_300 * 2.0).from(1.0)
			fade.finished.connect(func() -> void: _set_mark(seat, false) if is_instance_valid(seat) else null)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_pulse_free_seats(true)
		# Die Ziehkarte steht rechts neben der Schiffsspalte (verdeckt keinen Platz): ihr linker Rand liegt hier.
		var anchor: float = get_global_rect().end.x + float(UiTokens.SPACE_8)
		var anchored: Array = [_pilot_box, _gunner_box]
		anchored.append_array(_troops.get_children())
		for seat_node: Variant in anchored:
			if seat_node is Control:
				(seat_node as Control).set_meta("card_anchor_x", anchor)
	elif what == NOTIFICATION_DRAG_END:
		_pulse_free_seats(false)

## craft: Eintrag aus dem Operations-Schnappschuss (optional `seat_team_ids`: Trupp je belegtem Platz);
## cargo: Behaelter `craft:<id>` ({items:{id:n}, capacity}) oder leer.
func update_craft(craft: Dictionary, cargo: Dictionary) -> void:
	var path: String = String(craft.get("texture_path", ""))
	if String(_preview.get_meta("rendered_path", "__unset")) != path:
		_preview.texture = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
		_preview.set_meta("rendered_path", path)
	_name.text = String(craft.get("name", "Kein Schiff"))
	var craft_changed: bool = _name.text != _craft_name
	if craft_changed:
		_craft_name = _name.text
		show_message("")
		_pulse_free_seats(false)
	_update_outline(String(craft.get("model_id", "")))
	var overall: Dictionary = _update_lamps(Array(craft.get("lamps", [])))
	var empty_compartments: int = int(craft.get("ammo_empty_compartments", 0))
	_ammo_notice.visible = empty_compartments > 0
	_ammo_notice.text = "Munition: %d %s leer" % [empty_compartments, "Fach" if empty_compartments == 1 else "Fächer"]
	if overall.is_empty():
		_status.text = String(craft.get("status", ""))
		_status.add_theme_color_override("font_color", CYAN)
	else:
		# "Bereit" steht nur hier, und nur wenn alle drei Lampen gruen sind.
		_status.text = String(overall.text)
		_status.add_theme_color_override("font_color", UiTokens.GREEN if bool(overall.ready) else UiTokens.TEXT_MUTED)
	_update_boarding(craft)
	var pilot: String = String(craft.get("pilot_name", ""))
	_pilot_slot.text = pilot if not pilot.is_empty() else "Pilot"
	_pilot_slot.add_theme_color_override("font_color", CREAM if not pilot.is_empty() else MUTED)
	_pilot_hatch.visible = pilot.is_empty()
	_set_free_mark(_pilot_box, pilot.is_empty())
	_pilot_clear.visible = not pilot.is_empty() and not bool(craft.get("busy", false))
	_pilot_box.add_theme_stylebox_override("panel", _filled_box() if not pilot.is_empty() else _empty_box())
	var pilot_unit: Dictionary = Dictionary(craft.get("pilot_unit", {}))
	_pilot_portrait.visible = not pilot.is_empty() and not pilot_unit.is_empty()
	_set_portrait(_pilot_portrait, pilot_unit)
	var pilot_info: String = _info_line(pilot_unit)
	_pilot_info.set_meta("fit_parts", PackedStringArray(Array(pilot_info.split(" · ", false))))
	_pilot_info.text = pilot_info
	_refit_parts(_pilot_info)
	_pilot_info.visible = not pilot.is_empty() and not pilot_info.is_empty()
	# Zugewiesen, aber noch nicht an Bord: gedimmt und pulsierend; sonst Vollfarbe.
	_pilot_card.waiting = not pilot.is_empty() and not bool(craft.get("pilot_aboard", true))
	var pilot_team: String = _team_of(craft, String(craft.get("pilot_id", "")))
	_pilot_dot.visible = not pilot.is_empty() and not pilot_team.is_empty()
	_pilot_dot.tooltip_text = "Trupp " + _team_name(pilot_team)
	var layout: Dictionary = seat_layout(craft)
	_gunner_box.visible = int(layout.gunner) > 0
	_update_gunner(craft)
	var slots: int = int(layout.passengers)
	_passenger_slots = slots
	# Pilot und Turmschuetze stehen nur auf ihrem eigenen Platz, nie zusaetzlich auf einem Passagierplatz (auch wenn sie zum Trupp an Bord gehoeren).
	var seats: Array = _seat_entries(craft, String(craft.get("pilot_id", "")), String(craft.get("gunner_id", "")))
	var signature: String = "%d|%s" % [slots, JSON.stringify(seats)]
	# Einrasten: wer seit dem letzten Stand neu auf einem Platz sitzt (gleiches Schiff), dessen Platz federt kurz ein.
	var seated_now: Dictionary = {}
	for seated_id: String in [String(craft.get("pilot_id", "")) if not pilot.is_empty() else "", String(craft.get("gunner_id", ""))]:
		if not seated_id.is_empty():
			seated_now[seated_id] = true
	for seat_entry in seats:
		if not String(Dictionary(seat_entry).get("id", "")).is_empty():
			seated_now[String(Dictionary(seat_entry).id)] = true
	var snap: bool = _snap_armed and not craft_changed
	var newly: Dictionary = {}
	for seated_id: String in seated_now:
		if not _seated_known.has(seated_id):
			newly[seated_id] = true
	_seated_known = seated_now
	_snap_armed = true
	if snap and not pilot.is_empty() and newly.has(String(craft.get("pilot_id", ""))):
		_snap_in.call_deferred(_pilot_box)
	if snap and newly.has(String(craft.get("gunner_id", ""))) and _gunner_box.visible:
		_snap_in.call_deferred(_gunner_box)
	if signature != _signature:
		_signature = signature
		for child in _troops.get_children():
			_troops.remove_child(child)
			child.queue_free()
		if slots == 0:
			var note := _label("Keine Passagierplätze", UiTokens.FONT_14, MUTED)
			note.name = "TroopNote"
			note.autowrap_mode = TextServer.AUTOWRAP_OFF
			note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_troops.add_child(note)
		var team_order: Array = []
		for seat in seats:
			var seat_team: String = String(Dictionary(seat).team)
			if not seat_team.is_empty() and not team_order.has(seat_team):
				team_order.append(seat_team)
		for index in slots:
			var entry: Dictionary = Dictionary(seats[index]) if index < seats.size() else {}
			var color_index: int = team_order.find(String(entry.get("team", ""))) if not entry.is_empty() else -1
			var seat_node: PanelContainer = _passenger_slot(index, entry, TEAM_COLORS[color_index % TEAM_COLORS.size()] if color_index >= 0 else Color(0, 0, 0, 0))
			_troops.add_child(seat_node)
			if snap and newly.has(String(entry.get("id", "x"))):
				_snap_in.call_deferred(seat_node)
	var items: Dictionary = Dictionary(cargo.get("items", {}))
	var lines: PackedStringArray = PackedStringArray()
	for item in items:
		lines.append("%s × %d" % [String(_labels.get(item, String(item).replace("_", " "))), int(items[item])])
	_cargo.text = "\n".join(lines) if not lines.is_empty() else "Leer"
	_sync_marks.call_deferred()

## Parallele Listen des Schnappschusses zu Plaetzen zusammengefuehrt: {id, name, team, unit, aboard}.
## Eintraege der Pilotperson entfallen (sie steht nur im Pilotplatz); ohne `payload_unit_ids` ist kein Abgleich moeglich.
func _seat_entries(craft: Dictionary, pilot_id: String, gunner_id: String = "") -> Array:
	var names: Array = Array(craft.get("payload_names", []))
	var ids: Array = Array(craft.get("payload_unit_ids", []))
	var teams: Array = Array(craft.get("seat_team_ids", []))
	var units: Array = Array(craft.get("seat_units", []))
	var aboard: Array = Array(craft.get("payload_aboard", []))
	var entries: Array = []
	for index in names.size():
		var id: String = String(ids[index]) if index < ids.size() else ""
		if (not pilot_id.is_empty() and id == pilot_id) or (not gunner_id.is_empty() and id == gunner_id):
			continue
		entries.append({"id": id, "name": String(names[index]), "team": String(teams[index]) if index < teams.size() else "",
			"unit": Dictionary(units[index]) if index < units.size() and typeof(units[index]) == TYPE_DICTIONARY else {},
			"aboard": bool(aboard[index]) if index < aboard.size() else true})
	return entries

func _passenger_slot(index: int, entry: Dictionary, team_color: Color) -> PanelContainer:
	var slot: PanelContainer = DRAG_SURFACE.new()
	slot.name = "TroopSlot_%d" % index
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.set("accepted_type", "fob_fireteam_card")
	slot.set("accept_any", true)
	slot.set("drop_validator", func(payload: Dictionary) -> bool: return _passenger_payload_ok(payload))
	slot.connect("payload_dropped", func(payload: Dictionary): _handle_drop(payload))
	var occupant: String = String(entry.get("name", ""))
	var unit_id: String = String(entry.get("id", ""))
	var team_id: String = String(entry.get("team", ""))
	var unit: Dictionary = Dictionary(entry.get("unit", {}))
	var filled: bool = not occupant.is_empty()
	slot.tooltip_text = ("Besetzt: %s · auf den Pilotplatz ziehen, um Pilot zu werden" % occupant) if filled else "Frei: ganzen Trupp oder eine einzelne Person hierher ziehen"
	slot.add_theme_stylebox_override("panel", _filled_box() if filled else _empty_box())
	if filled and not unit_id.is_empty():
		# Belegter Platz ist ziehbar wie eine Person in der Personal-Spalte (z. B. auf den Pilotplatz).
		slot.set("drag_payload", {"type": "homebase_unit_card", "unit_id": unit_id, "label": occupant, "source_context": "seat"})
	var hatch := Hatch.new()
	hatch.visible = not filled
	slot.add_child(hatch)
	# Freie Plaetze sind Ablageziele: gestrichelter LINE-Rand (auf der Rand-Ebene des Decks).
	_set_free_mark(slot, not filled)
	slot.custom_minimum_size = Vector2(SEAT_WIDTH, SEAT_HEIGHT)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	slot.add_child(line)
	var card := Pulse.new()
	card.name = "SeatCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_constant_override("separation", 2)
	line.add_child(card)
	if filled and not unit.is_empty():
		var portrait: TextureRect = _portrait(Vector2(PORTRAIT, PORTRAIT))
		portrait.name = "SeatPortrait"
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_set_portrait(portrait, unit)
		card.add_child(portrait)
	var text_box := VBoxContainer.new()
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 0)
	text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(text_box)
	var text := _compact_label(occupant if filled else "Passagier", UiTokens.FONT_16, CREAM if filled else MUTED)
	text.name = "SeatName"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_theme_constant_override("separation", 4)
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_child(text)
	text_box.add_child(name_row)
	var status_text: String = String(unit.get("status", ""))
	if filled and not unit.is_empty() and status_text.is_empty():
		status_text = "An Bord" if bool(entry.aboard) else "Nicht an Bord"
	if filled and not status_text.is_empty():
		# Rolle des Platzes vor dem Zustand: "Passagier · An Bord".
		var status := _compact_label("Passagier · " + status_text, UiTokens.FONT_16, CYAN)
		status.name = "SeatStatus"
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text_box.add_child(status)
	card.waiting = filled and not bool(entry.get("aboard", true))
	# Ecke oben rechts: Schliessen-Zeichen (Trupp absetzen); oben links ein kleiner Teal-Punkt, wenn der Platz zu einem Trupp gehoert.
	var corner := Control.new()
	corner.name = "SeatCorner"
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(corner)
	if filled and not team_id.is_empty():
		var clear := _clear_button("SeatClear_%d" % index, "Ganzen Trupp absetzen")
		clear.visible = true
		clear.pressed.connect(func(): unboard_requested.emit(team_id))
		corner.add_child(clear)
		clear.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		clear.offset_left = -28.0
		clear.offset_bottom = 28.0
		_hover_only(clear, slot)
	if filled and team_color.a > 0.0:
		# Die Truppfarbe bleibt als Merker (team_color); gezeigt wird ein 8-px-Teal-Punkt rechts neben dem Namen (nur bei Trupp).
		var stripe := ColorRect.new()
		stripe.name = "TeamStripe"
		stripe.color = CYAN
		stripe.custom_minimum_size = Vector2(8, 8)
		stripe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.tooltip_text = "Trupp " + _team_name(team_id)
		slot.set_meta("team_id", team_id)
		slot.set_meta("team_color", team_color)
		stripe.set_meta("team_color", team_color)
		name_row.add_child(stripe)
	slot.set_meta("guide_short", true)
	return slot

## Anzeigename eines Trupps aus seiner Kennung ("ft_1" -> "FT1"); fehlt eine Kennung, bleibt der Text leer.
func _team_name(team_id: String) -> String:
	return team_id.replace("_", "").to_upper()

## Teal-Punkt (8 px) fuer Pilot und Turmschuetze, wenn sie zu einem Trupp gehoeren (Tooltip "Trupp <Name>").
func _team_dot(dot_name: String) -> ColorRect:
	var dot := ColorRect.new()
	dot.name = dot_name
	dot.color = CYAN
	dot.custom_minimum_size = Vector2(8, 8)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_PASS
	dot.visible = false
	return dot

func _team_of(craft: Dictionary, unit_id: String) -> String:
	var ids: Array = Array(craft.get("payload_unit_ids", []))
	var teams: Array = Array(craft.get("seat_team_ids", []))
	var index: int = ids.find(unit_id) if not unit_id.is_empty() else -1
	return String(teams[index]) if index >= 0 and index < teams.size() else ""

## Das Schliessen-Zeichen eines Platzes ist nur beim Ueberfahren des Platzes sichtbar (Deckkraft 0, sonst 1; der Knopf bleibt sichtbar/klickbar).
func _hover_only(button: Control, owner_slot: Control) -> void:
	button.modulate.a = 0.0
	var on_enter := func() -> void: button.modulate.a = 1.0
	var hide_if_outside := func() -> void:
		if not is_instance_valid(owner_slot) or not owner_slot.get_global_rect().has_point(owner_slot.get_global_mouse_position()):
			button.modulate.a = 0.0
	owner_slot.mouse_entered.connect(on_enter)
	button.mouse_entered.connect(on_enter)
	owner_slot.mouse_exited.connect(hide_if_outside)
	button.mouse_exited.connect(hide_if_outside)

## Pilotplatz: Personen aus dem Auswahlkasten (`pilot_validator`) oder von einem Passagierplatz (wird bei Nichteignung gemeldet statt still verworfen).
func _pilot_payload_ok(payload: Dictionary) -> bool:
	var id: String = String(payload.get("unit_id", "")).strip_edges()
	if id.is_empty():
		return false
	if String(payload.get("source_context", "")) == "seat":
		return true
	return pilot_validator.is_valid() and bool(pilot_validator.call(id))

func _handle_pilot_drop(payload: Dictionary) -> void:
	var id: String = String(payload.get("unit_id", "")).strip_edges()
	if id.is_empty():
		return
	if pilot_validator.is_valid() and bool(pilot_validator.call(id)):
		show_message("")
		pilot_dropped.emit(id)
		return
	var who: String = String(payload.get("label", "")).strip_edges()
	show_message("%s kann nicht Pilot werden." % (who if not who.is_empty() else "Diese Person"))

## Teile in einer Zeile ("Pilot · An Bord"), wenn sie passen; sonst jedes Teil in eigener Zeile (Umbruch nur an Teilgrenzen, nie nach "·").
func _refit_parts(label: Label) -> void:
	var parts: PackedStringArray = PackedStringArray(label.get_meta("fit_parts", PackedStringArray()))
	if parts.is_empty():
		return
	var joined: String = " · ".join(parts)
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	var fits: bool = label.size.x <= 0.0 or font.get_string_size(joined, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= label.size.x
	var wanted: String = joined if fits else "\n".join(parts)
	if label.text != wanted:
		label.text = wanted

func _info_line(unit: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for key in ["role", "status"]:
		# Jede Angabe nur einmal ("Pilot" als Rolle und im Status nicht doppelt); Daten bleiben unveraendert.
		for value in String(unit.get(key, "")).split(" · ", false):
			if not value.is_empty() and not parts.has(value):
				parts.append(value)
	return " · ".join(parts)

func _set_portrait(rect: TextureRect, unit: Dictionary) -> void:
	var path: String = PORTRAITS.resolve_path(String(unit.get("portrait_id", "")), String(unit.get("portrait_path", ""))) if not unit.is_empty() else ""
	if String(rect.get_meta("rendered_path", "__unset")) == path:
		return
	rect.texture = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
	rect.set_meta("rendered_path", path)

func _portrait(minimum: Vector2) -> TextureRect:
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = minimum
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return portrait

## Einzeilige, abgeschnittene Beschriftung (kein Umbruch, zwingt die Spalte nicht auf).
func _compact_label(value: String, size: int, color: Color) -> Label:
	var label := _label(value, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.custom_minimum_size.x = 0
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _passenger_payload_ok(payload: Dictionary) -> bool:
	match String(payload.get("type", "")):
		"fob_fireteam_card": return not String(payload.get("fireteam_id", "")).strip_edges().is_empty()
		"homebase_unit_card": return not String(payload.get("unit_id", "")).strip_edges().is_empty()
	return false

## Angenommenes Ablegen: passt es nicht, wird es mit sichtbarer Meldung verworfen; sonst geht der Befehl hinaus.
func _handle_drop(payload: Dictionary) -> void:
	if String(payload.get("type", "")) == "homebase_unit_card":
		_handle_person_drop(payload, "passenger")
		return
	var id: String = String(payload.get("fireteam_id", "")).strip_edges()
	var problem: String = String(fireteam_check.call(id)) if fireteam_check.is_valid() else "Einsteigen ist gerade nicht möglich."
	if not problem.is_empty():
		show_message(problem)
		return
	show_message("")
	fireteam_dropped.emit(id)

func _person_payload_ok(payload: Dictionary) -> bool:
	return not String(payload.get("unit_id", "")).strip_edges().is_empty()

## Einzelperson auf Passagier- oder Turmschuetzenplatz: der Befehl geht an den Aufrufer, der Ablehnungen ueber show_message meldet.
func _handle_person_drop(payload: Dictionary, seat: String) -> void:
	var id: String = String(payload.get("unit_id", "")).strip_edges()
	if id.is_empty():
		return
	show_message("")
	person_dropped.emit(id, seat)

## Turmschuetzenplatz: Name der besetzenden Person (Schnappschuss `gunner_id` in `payload_unit_ids`), sonst grau schraffiert.
func _update_gunner(craft: Dictionary) -> void:
	var gunner_id: String = String(craft.get("gunner_id", ""))
	var ids: Array = Array(craft.get("payload_unit_ids", []))
	var names: Array = Array(craft.get("payload_names", []))
	var index: int = ids.find(gunner_id) if not gunner_id.is_empty() else -1
	var occupant: String = String(names[index]) if index >= 0 and index < names.size() else ""
	var filled: bool = not occupant.is_empty()
	_gunner_label.text = occupant if filled else "Turmschütze"
	_gunner_label.add_theme_color_override("font_color", CREAM if filled else MUTED)
	_gunner_hatch.visible = not filled
	_set_free_mark(_gunner_box, not filled)
	var gunner_units: Array = Array(craft.get("seat_units", []))
	var gunner_unit: Dictionary = Dictionary(gunner_units[index]) if filled and index < gunner_units.size() and typeof(gunner_units[index]) == TYPE_DICTIONARY else {}
	_gunner_portrait.visible = filled and not gunner_unit.is_empty()
	_set_portrait(_gunner_portrait, gunner_unit)
	# Rolle des Platzes vor dem Zustand: "Turmschütze · An Bord".
	var gunner_status: String = String(gunner_unit.get("status", ""))
	if gunner_status.is_empty():
		gunner_status = "An Bord"
	_gunner_info.text = "Turmschütze · " + gunner_status
	_gunner_info.visible = filled
	var gunner_team: String = _team_of(craft, gunner_id)
	_gunner_dot.visible = filled and not gunner_team.is_empty()
	_gunner_dot.tooltip_text = "Trupp " + _team_name(gunner_team)
	_gunner_box.add_theme_stylebox_override("panel", _filled_box() if filled else _empty_box())
	var aboard: Array = Array(craft.get("payload_aboard", []))
	var is_aboard: bool = bool(aboard[index]) if index >= 0 and index < aboard.size() else true
	_gunner_box.tooltip_text = ("Turmschütze: %s · %s · auf einen Passagierplatz ziehen, um ihn dorthin zu setzen (noch ohne Schusslogik)" % [occupant, "an Bord" if is_aboard else "geht gerade an Bord"]) if filled else "Person hierher ziehen: sitzt als Turmschütze (noch ohne Schusslogik)"
	# Belegter Platz ist ziehbar wie ein Passagierplatz (z. B. auf den Pilotplatz).
	_gunner_box.set("drag_payload", {"type": "homebase_unit_card", "unit_id": gunner_id, "label": occupant, "source_context": "seat"} if filled else {})

func _can_drop_fireteam(_at: Vector2, data: Variant) -> bool:
	return _passenger_slots > 0 and typeof(data) == TYPE_DICTIONARY and _passenger_payload_ok(Dictionary(data))

func _drop_fireteam(at: Vector2, data: Variant) -> void:
	if _can_drop_fireteam(at, data):
		_handle_drop(Dictionary(data))

func _clear_button(node_name: String, tip: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.icon = UiShellIcons.get_icon("schliessen")
	button.add_theme_constant_override("icon_max_width", 16)
	button.flat = true
	button.add_theme_color_override("icon_normal_color", UiTokens.TEXT_MUTED)
	button.add_theme_color_override("icon_hover_color", UiTokens.TEXT)
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2(28, 28)
	button.visible = false
	return button

func _label(value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _box(background: Color, border: Color) -> StyleBoxFlat:
	return TACTICAL_UI_THEME.new_box(background, border, 1, Vector4(8, 5, 8, 5))

## Leerer Platz: ruhige, halbdurchsichtige Flaeche ohne Rand und ohne Schraffur (der Schiffsumriss scheint durch).
## Beim Ziehen zeigt ein gestrichelter Amber-Rand (PulseMark), welche Plaetze annehmen.
func _empty_box() -> StyleBoxFlat:
	# Deckend: keine Umrisslinie laeuft durch den Text der Karte.
	return TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_1, UiTokens.SURFACE_1, 0, Vector4(6, 3, 6, 3))

## Besetzter Platz: SURFACE_2 mit TEAL-Rand (eigene Kraft), leicht durchsichtig.
func _filled_box() -> StyleBoxFlat:
	return TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_2, UiTokens.TEAL, 1, Vector4(6, 3, 6, 3))

## Eine Bereitschafts-Lampe: Punkt (bereit = gefuellt GREEN, fehlt = Ring TEXT_MUTED, gesperrt = gefuellt RED mit Kreuz) und Name.
## Der Zustand steht auch im Meta "state" und als Tooltip, damit er nicht nur an der Farbe haengt.
class Lamp extends HBoxContainer:
	var state: String = "missing"
	var _dot: Control
	var _caption: Label
	var _reason: Label
	func _init(id: String, text: String) -> void:
		name = "Lamp_" + id
		add_theme_constant_override("separation", UiTokens.SPACE_4)
		mouse_filter = Control.MOUSE_FILTER_PASS
		_dot = Control.new()
		_dot.name = "LampDot"
		_dot.custom_minimum_size = Vector2(18, 18)
		_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dot.draw.connect(_draw_dot)
		add_child(_dot)
		_caption = Label.new()
		_caption.name = "LampName"
		_caption.text = text
		_caption.add_theme_font_size_override("font_size", UiTokens.FONT_16)
		_caption.add_theme_color_override("font_color", UiTokens.TEXT)
		_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caption.custom_minimum_size.x = 88.0
		add_child(_caption)
		# Kurzer Grund neben dem Namen ("45 / 60", "Pilot fehlt", "Bereit"); der volle Satz steht im Tooltip.
		_reason = Label.new()
		_reason.name = "LampReason"
		_reason.add_theme_font_size_override("font_size", UiTokens.FONT_16)
		_reason.add_theme_color_override("font_color", UiTokens.TEXT)
		_reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Voller Grund ohne Auslassungspunkte; zweizeilig erlaubt.
		_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_reason.custom_minimum_size.x = 120.0
		_reason.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_reason)
		set_meta("state", state)
	func caption_text() -> String:
		return _caption.text
	func set_state(new_state: String, tip: String, reason: String = "") -> void:
		state = new_state
		set_meta("state", new_state)
		tooltip_text = tip
		_reason.text = reason
		_reason.add_theme_color_override("font_color", UiTokens.TEXT)
		_dot.queue_redraw()
	func _draw_dot() -> void:
		var center: Vector2 = _dot.size * 0.5
		match state:
			"ready":
				_dot.draw_circle(center, 7.0, UiTokens.GREEN)
			"blocked":
				# Rotes Kreuz im Kreis (18 px)
				_dot.draw_circle(center, 9.0, UiTokens.RED)
				_dot.draw_line(center + Vector2(-4, -4), center + Vector2(4, 4), UiTokens.INK, 2.0)
				_dot.draw_line(center + Vector2(-4, 4), center + Vector2(4, -4), UiTokens.INK, 2.0)
			_:
				# Fehlt etwas: halb gefuellter Kreis (Halbmond, linke Haelfte gefuellt) in TEXT_MUTED
				var half := PackedVector2Array()
				for step in range(0, 25):
					var angle: float = PI * 0.5 + PI * float(step) / 24.0
					half.append(center + Vector2(cos(angle), sin(angle)) * 7.0)
				_dot.draw_colored_polygon(half, UiTokens.TEXT_MUTED)
				_dot.draw_arc(center, 7.0, 0.0, TAU, 32, UiTokens.TEXT_MUTED, 1.5)

## Karteninhalt eines Platzes. `waiting` = zugewiesen, aber noch nicht an Bord: ausgegraut und sanft pulsierend
## (Deckkraft WAIT_ALPHA_LOW <-> WAIT_ALPHA_HIGH, rund 1 s je Zyklus). Sonst Vollfarbe ohne Blinken.
class Pulse extends BoxContainer:
	const LOW := 0.35
	const HIGH := 0.7
	func _init() -> void:
		vertical = true
		alignment = BoxContainer.ALIGNMENT_CENTER
	var waiting: bool = false:
		set(value):
			var changed: bool = value != waiting
			waiting = value
			set_meta("waiting", value)
			if changed or (value and _tween == null and is_inside_tree()):
				_apply()
	var _tween: Tween
	func _enter_tree() -> void:
		_apply()
	func _exit_tree() -> void:
		_stop()
	func _stop() -> void:
		if _tween != null:
			_tween.kill()
			_tween = null
	func _apply() -> void:
		_stop()
		if not waiting:
			modulate.a = 1.0
			return
		modulate.a = LOW
		# "Bewegungen reduzieren": dauerhaft gedimmt statt pulsierend (Endzustand sofort).
		if UiMotion.is_reduced():
			return
		if is_inside_tree():
			_tween = create_tween().set_loops()
			_tween.tween_property(self, "modulate:a", HIGH, 0.5).set_trans(Tween.TRANS_SINE)
			_tween.tween_property(self, "modulate:a", LOW, 0.5).set_trans(Tween.TRANS_SINE)

## Dezente graue Schraffur fuer leere Ablegefelder (diagonale Linien, keine Bilddatei).
class Hatch extends Control:
	func _init() -> void:
		name = "Hatch"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
	## O8: Zustandsmerker "frei" (sichtbar = Platz frei). Gezeichnet wird nichts mehr: leere Plaetze sind eine ruhige Flaeche.
	func _draw() -> void:
		pass
