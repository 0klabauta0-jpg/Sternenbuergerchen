extends SceneTree
## Paket 5 (Funk): Truppführer-Funk und Sätze der Mitglieder lassen sich getrennt auf Aus / Minimiert / An stellen, der Funk im
## Meldungsfenster auch. Dazu der Knopf an jeder Fireteam-Karte (An -> Minimiert -> Aus je Trupp, nur für diese Sitzung).
## Geprüft: Einstellungsdatei (speichern, neu laden, fehlender Schlüssel = An), Einstellungsbildschirm (deutsche Namen, Anwenden),
## Wirkung jeder Stufe (An: Satz sichtbar; Minimiert: nur Symbol, beim Darüberfahren der Satz; Aus: nichts), Vorrang des Knopfs,
## Meldungsfenster-Wahl, Lage und Klickfläche des Knopfs bei 1280x720 und 1920x1080 (echte Mausereignisse), nichts überdeckt.

const MISSION_SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const SETTINGS: GDScript = preload("res://scripts/ui/comic_bubble_settings.gd")
const FUNK_UI: GDScript = preload("res://scripts/ui/funk_schalter_ui.gd")
const MENU_SCENE_PATH: String = "res://scenes/ui/main_menu.tscn"
const TEST_CFG: String = "user://funk_schalter_20261128.cfg"
const TEST_CFG_MENU: String = "user://funk_schalter_20261128_menu.cfg"
const TEST_CFG_LEER: String = "user://funk_schalter_20261128_leer.cfg"
const MINI_CARDS_PATH: String = "TacticalUI/FireteamMiniPanel/MiniMargin/MiniVBox/MiniCardsScroll/MiniCardsVBox"
const BAND_PFAD: String = "TacticalUI/BottomDock/BottomMargin/BottomRow/FireteamPanel/A5TeamPortraits"
const PANEL_PFAD: String = "TacticalUI/BottomDock/BottomMargin/BottomRow/FireteamPanel"
const ENGLISCH: PackedStringArray = ["on", "off", "minimized", "minimal", "normal", "debug", "radio", "switch", "squad", "team", "funk off", "mute"]

var _passed: int = 0
var _failed: int = 0
var _klicks: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== Funk-Schalter (Funk Paket 5) ===")
	_pruefe_einstellungen()
	await _pruefe_einstellungsbildschirm()
	await _pruefe_mission(Vector2i(1280, 720))
	await _pruefe_mission(Vector2i(1920, 1080))
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------- Einstellungsdatei

func _pruefe_einstellungen() -> void:
	var standard: Dictionary = SETTINGS.call("get_default_settings")
	_assert(String(standard.get("funk_truppfuehrer", "")) == "an" and String(standard.get("funk_mitglieder", "")) == "an" and bool(standard.get("funk_meldungsfenster", false)), "Standard: alles An")
	var kaputt: Dictionary = SETTINGS.call("normalize_settings", {"funk_truppfuehrer": "quatsch", "funk_mitglieder": 7, "funk_meldungsfenster": 0})
	_assert(String(kaputt.get("funk_truppfuehrer", "")) == "an" and String(kaputt.get("funk_mitglieder", "")) == "an", "ungültige Stufen werden zu An")
	_assert(String(SETTINGS.call("next_funk_level", "an")) == "minimiert" and String(SETTINGS.call("next_funk_level", "minimiert")) == "aus" and String(SETTINGS.call("next_funk_level", "aus")) == "an", "Knopf schaltet An -> Minimiert -> Aus -> An")
	_assert(String(SETTINGS.call("funk_level_label", "an")) == "An" and String(SETTINGS.call("funk_level_label", "minimiert")) == "Minimiert" and String(SETTINGS.call("funk_level_label", "aus")) == "Aus", "deutsche Namen der Stufen")
	# Alte Stufen bleiben für Prüfer erhalten.
	_assert(SETTINGS.VALID_MODES.has("minimal") and SETTINGS.VALID_MODES.has("debug"), "alte Stufen minimal/debug bleiben intern erhalten")
	# Speichern und neu laden (Wegwerf-APPDATA).
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	var wahl: Dictionary = SETTINGS.call("get_default_settings")
	wahl["funk_truppfuehrer"] = "minimiert"
	wahl["funk_mitglieder"] = "aus"
	wahl["funk_meldungsfenster"] = false
	_assert(int(SETTINGS.call("save_settings", wahl, TEST_CFG)) == OK, "Einstellungen werden gespeichert")
	var geladen: Dictionary = SETTINGS.call("load_settings", TEST_CFG)
	_assert(String(geladen.get("funk_truppfuehrer", "")) == "minimiert" and String(geladen.get("funk_mitglieder", "")) == "aus" and not bool(geladen.get("funk_meldungsfenster", true)), "nach dem Neuladen gilt dieselbe Wahl")
	var datei := ConfigFile.new()
	_assert(datei.load(TEST_CFG) == OK and datei.has_section_key("comic_bubbles", "funk_truppfuehrer") and datei.has_section_key("comic_bubbles", "funk_mitglieder") and datei.has_section_key("comic_bubbles", "funk_meldungsfenster"), "neue Schlüssel stehen im Abschnitt comic_bubbles")
	var schnappschuss: Dictionary = SETTINGS.call("build_snapshot", geladen)
	_assert(String(schnappschuss.get("funk_truppfuehrer", "")) == "minimiert" and String(schnappschuss.get("funk_mitglieder", "")) == "aus", "Schnappschuss nennt die Wahl")
	# Fehlender Schlüssel: gilt An.
	var alt := ConfigFile.new()
	alt.set_value("comic_bubbles", "mode", "normal")
	alt.save(TEST_CFG_LEER)
	var ohne: Dictionary = SETTINGS.call("load_settings", TEST_CFG_LEER)
	_assert(String(ohne.get("funk_truppfuehrer", "")) == "an" and String(ohne.get("funk_mitglieder", "")) == "an" and bool(ohne.get("funk_meldungsfenster", false)), "fehlender Schlüssel in der Datei: An")
	for pfad in [TEST_CFG, TEST_CFG_LEER]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(pfad))


# ---------------------------------------------------------------- Einstellungsbildschirm

func _pruefe_einstellungsbildschirm() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG_MENU))
	var packed := ResourceLoader.load(MENU_SCENE_PATH) as PackedScene
	_assert(packed != null, "Hauptmenü lädt")
	if packed == null:
		return
	var menu: Node = packed.instantiate()
	root.add_child(menu)
	await process_frame
	menu.call("set_settings_path_for_tests", TEST_CFG_MENU)
	await process_frame
	menu.call("open_settings_panel")
	await process_frame
	var ftl := menu.find_child("FunkFtlOptionButton", true, false) as OptionButton
	var mitglied := menu.find_child("FunkMemberOptionButton", true, false) as OptionButton
	var fenster := menu.find_child("FunkLogOptionButton", true, false) as OptionButton
	_assert(ftl != null and mitglied != null and fenster != null, "Einstellungsbildschirm hat die drei Funk-Wahlen")
	if ftl == null or mitglied == null or fenster == null:
		menu.queue_free()
		await process_frame
		return
	var ftl_name := menu.find_child("FunkFtlLabel", true, false) as Label
	var mitglied_name := menu.find_child("FunkMemberLabel", true, false) as Label
	var fenster_name := menu.find_child("FunkLogLabel", true, false) as Label
	_assert(ftl_name != null and ftl_name.text == "Truppführer-Funk", "Wahl heißt „Truppführer-Funk“")
	_assert(mitglied_name != null and mitglied_name.text == "Sätze der Mitglieder", "Wahl heißt „Sätze der Mitglieder“")
	_assert(fenster_name != null and fenster_name.text == "Funk im Meldungsfenster", "Wahl heißt „Funk im Meldungsfenster“")
	_assert(_texte(ftl) == ["Aus", "Minimiert", "An"] and _texte(mitglied) == ["Aus", "Minimiert", "An"], "Stufen heißen Aus, Minimiert, An (%s | %s)" % [str(_texte(ftl)), str(_texte(mitglied))])
	_assert(_texte(fenster) == ["An", "Aus"], "Meldungsfenster: An, Aus (%s)" % str(_texte(fenster)))
	_assert(ftl.get_item_text(ftl.selected) == "An" and mitglied.get_item_text(mitglied.selected) == "An" and fenster.get_item_text(fenster.selected) == "An", "ohne Datei steht überall An")
	for steuerung in [ftl, mitglied, fenster]:
		for index in range((steuerung as OptionButton).item_count):
			_assert(not _enthaelt_englisch((steuerung as OptionButton).get_item_text(index)), "Eintrag '%s' ist deutsch" % (steuerung as OptionButton).get_item_text(index))
	# Wahl treffen und anwenden.
	ftl.select(1)
	ftl.item_selected.emit(1)
	mitglied.select(0)
	mitglied.item_selected.emit(0)
	fenster.select(1)
	fenster.item_selected.emit(1)
	_assert(int(menu.call("apply_settings")) == OK, "Anwenden speichert")
	var gespeichert: Dictionary = SETTINGS.call("load_settings", TEST_CFG_MENU)
	_assert(String(gespeichert.get("funk_truppfuehrer", "")) == "minimiert" and String(gespeichert.get("funk_mitglieder", "")) == "aus" and not bool(gespeichert.get("funk_meldungsfenster", true)), "gespeicherte Datei hat die Wahl (%s/%s/%s)" % [str(gespeichert.get("funk_truppfuehrer", "")), str(gespeichert.get("funk_mitglieder", "")), str(gespeichert.get("funk_meldungsfenster", ""))])
	menu.queue_free()
	await process_frame
	# Neues Menü liest die Datei wieder.
	var menu2: Node = packed.instantiate()
	root.add_child(menu2)
	await process_frame
	menu2.call("set_settings_path_for_tests", TEST_CFG_MENU)
	await process_frame
	menu2.call("open_settings_panel")
	await process_frame
	var ftl2 := menu2.find_child("FunkFtlOptionButton", true, false) as OptionButton
	var mitglied2 := menu2.find_child("FunkMemberOptionButton", true, false) as OptionButton
	var fenster2 := menu2.find_child("FunkLogOptionButton", true, false) as OptionButton
	_assert(ftl2 != null and ftl2.get_item_text(ftl2.selected) == "Minimiert", "nach dem Neustart zeigt der Truppführer-Funk 'Minimiert'")
	_assert(mitglied2 != null and mitglied2.get_item_text(mitglied2.selected) == "Aus", "nach dem Neustart zeigen die Sätze der Mitglieder 'Aus'")
	_assert(fenster2 != null and fenster2.get_item_text(fenster2.selected) == "Aus", "nach dem Neustart steht der Funk im Meldungsfenster auf 'Aus'")
	# Zurück auf Standard über Entwurf (Test-Zugang) und anwenden.
	menu2.call("set_draft_funk_setting", "funk_truppfuehrer", "an")
	menu2.call("set_draft_funk_setting", "funk_mitglieder", "an")
	menu2.call("set_draft_funk_setting", "funk_meldungsfenster", "an")
	menu2.call("apply_settings")
	var zurueck: Dictionary = SETTINGS.call("load_settings", TEST_CFG_MENU)
	_assert(String(zurueck.get("funk_truppfuehrer", "")) == "an" and String(zurueck.get("funk_mitglieder", "")) == "an" and bool(zurueck.get("funk_meldungsfenster", false)), "wieder auf An gestellt und gespeichert")
	menu2.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG_MENU))


func _texte(option: OptionButton) -> Array:
	var result: Array = []
	for index in range(option.item_count):
		result.append(option.get_item_text(index))
	return result


# ---------------------------------------------------------------- Einsatz

func _pruefe_mission(fenster: Vector2i) -> void:
	var v := "%dx%d: " % [fenster.x, fenster.y]
	root.size = fenster
	var mission: Node = MISSION_SCENE.instantiate()
	root.add_child(mission)
	for _frame in range(14):
		await process_frame
	var controller: Node = mission.get_node("TacticalController")
	var primary_view: Node = mission.get_node("Primary3DView")
	# Keine Verzögerung zwischen Blasen, damit jede Meldung ankommt.
	var gate_settings: Dictionary = Dictionary(controller.call("get_comic_bubble_settings_snapshot"))
	controller.call("set_comic_bubble_settings", {"command_feedback_cooldown_msec": 0, "status_feedback_cooldown_msec": 0, "thought_feedback_cooldown_msec": 0, "max_active_bubbles_total": 8, "mode": "normal"})
	controller.call("_set_selected_fireteams", PackedStringArray(), false)
	for _frame in range(8):
		await process_frame

	# ---- Knöpfe an den Karten
	var karten: Dictionary = _karten(mission)
	_assert(karten.size() >= 2, v + "mindestens zwei Fireteam-Karten (%d)" % karten.size())
	if karten.size() < 2:
		mission.queue_free()
		await process_frame
		return
	var ids: Array = karten.keys()
	ids.sort()
	var team_a: String = String(ids[0])
	var team_b: String = String(ids[1])
	for team in ids:
		var karte: Control = karten[team]
		var knopf := _knopf_der_karte(karte)
		_assert(knopf != null and knopf.visible, v + "Karte %s hat einen Funk-Knopf" % team)
		if knopf == null:
			continue
		var k_rect: Rect2 = karte.get_global_rect()
		var b_rect: Rect2 = knopf.get_global_rect()
		_assert(knopf.mouse_filter == Control.MOUSE_FILTER_STOP, v + "Knopf %s fängt Klicks ab" % team)
		_assert(b_rect.size.is_equal_approx(_soll_groesse(knopf)), v + "Knopf %s hat die Größe %s (%s)" % [team, str(_soll_groesse(knopf)), str(b_rect.size)])
		_assert(k_rect.encloses(b_rect), v + "Knopf %s liegt ganz auf seiner Karte" % team)
		_assert(b_rect.position.x > k_rect.position.x + k_rect.size.x * 0.5, v + "Knopf %s sitzt rechts in der Kopfzeile" % team)
		_assert(b_rect.size.x <= 80.0 and b_rect.size.y <= 28.0, v + "Knopf %s ist klein" % team)
		_assert(_klickflaeche_gleich_sichtbar(knopf), v + "Knopf %s: Klickfläche = ganzer sichtbarer Knopf (Kasten ohne Rand, volle Größe)" % team)
		# Er überdeckt nichts: keine andere sichtbare Steuerung der Karte schneidet ihn.
		var ueberdeckt: PackedStringArray = PackedStringArray()
		for anderer in _alle_steuerungen(karte):
			var c := anderer as Control
			if c == knopf or c == null or not c.is_visible_in_tree() or c.get_global_rect().size.x <= 0.0:
				continue
			if not (c is BaseButton or c is LineEdit):
				continue
			if c.get_global_rect().intersects(b_rect) and not c.is_ancestor_of(knopf) and not knopf.is_ancestor_of(c):
				ueberdeckt.append(str(c.get_path()))
		_assert(ueberdeckt.is_empty(), v + "Knopf %s überdeckt keine andere Steuerung der Karte (%s)" % [team, ", ".join(ueberdeckt)])
		var titel := karte.find_child("TitleEdit", true, false) as Control
		_assert(titel != null and titel.size.x >= 60.0, v + "Kartentitel %s bleibt lesbar breit (%.0f)" % [team, titel.size.x if titel != null else 0.0])
	# Karten bleiben gleich groß, auch nach dem Umschalten.
	var groesse_a: Vector2 = (karten[team_a] as Control).size

	# ---- Knopf schaltet zyklisch (echte Mausklicks), ohne die Auswahl zu ändern
	var auswahl_vorher: PackedStringArray = controller.call("get_selected_fireteam_ids")
	var knopf_a := _knopf_der_karte(karten[team_a])
	var mitte_a: Vector2 = knopf_a.get_global_rect().get_center()
	await _klick(mitte_a)
	_assert(String(controller.call("get_funk_team_override", team_a)) == "minimiert" and knopf_a.text == "Funk mini", v + "erster Klick: Minimiert (%s / '%s')" % [String(controller.call("get_funk_team_override", team_a)), knopf_a.text])
	await _klick(mitte_a)
	_assert(String(controller.call("get_funk_team_override", team_a)) == "aus" and knopf_a.text == "Funk aus", v + "zweiter Klick: Aus ('%s')" % knopf_a.text)
	await _klick(mitte_a)
	_assert(String(controller.call("get_funk_team_override", team_a)) == "an" and knopf_a.text == "Funk an", v + "dritter Klick: wieder An ('%s')" % knopf_a.text)
	_assert((controller.call("get_selected_fireteam_ids") as PackedStringArray) == auswahl_vorher, v + "Klicks auf den Knopf ändern die Kartenauswahl nicht")
	_assert(String(controller.call("get_funk_team_override", team_b)) == "", v + "der andere Trupp bleibt unberührt")
	_assert(knopf_a.tooltip_text.contains("Funk dieses Trupps") and knopf_a.tooltip_text.contains("Truppführer") and not _enthaelt_englisch(knopf_a.tooltip_text), v + "Tooltip ist deutsch ('%s')" % knopf_a.tooltip_text.replace("\n", " / "))
	# Jede Ecke des sichtbaren Knopfs ist klickbar (2 px innen), 3 px außerhalb nicht.
	var rect_a: Rect2 = knopf_a.get_global_rect()
	var ecken_ok: int = 0
	for ecke in [rect_a.position + Vector2(2, 2), Vector2(rect_a.end.x - 2, rect_a.position.y + 2), Vector2(rect_a.position.x + 2, rect_a.end.y - 2), rect_a.end - Vector2(2, 2)]:
		var stufe_vorher: String = String(controller.call("get_funk_level_for_fireteam", team_a, "truppfuehrer"))
		await _klick(ecke)
		var stufe_nachher: String = String(controller.call("get_funk_level_for_fireteam", team_a, "truppfuehrer"))
		if stufe_nachher == String(SETTINGS.call("next_funk_level", stufe_vorher)):
			ecken_ok += 1
	_assert(ecken_ok == 4, v + "alle vier Ecken des sichtbaren Knopfs lösen aus (%d von 4)" % ecken_ok)
	controller.call("clear_funk_team_overrides")
	await process_frame
	_assert((karten[team_a] as Control).size.is_equal_approx(groesse_a), v + "Karte %s ändert ihre Größe durch den Knopf nicht" % team_a)

	# ---- Klick auf die Karte neben dem Knopf wählt weiter den Trupp
	var neben_a: Vector2 = Vector2(rect_a.position.x - 3.0, rect_a.get_center().y)
	var karte_b: Control = karten[team_b]
	var knopf_b := _knopf_der_karte(karte_b)
	var klick_b: Vector2 = Vector2(karte_b.get_global_rect().position.x + 24.0, knopf_b.get_global_rect().end.y + 10.0)
	await _klick(klick_b)
	for _frame in range(4):
		await process_frame
	var gewaehlt: PackedStringArray = controller.call("get_selected_fireteam_ids")
	_assert(gewaehlt.has(team_b), v + "Klick auf die Karte %s daneben wählt den Trupp weiterhin (%s)" % [team_b, ",".join(gewaehlt)])
	_assert(String(controller.call("get_funk_team_override", team_b)) == "", v + "dieser Klick hat den Knopf nicht ausgelöst")
	controller.call("_set_selected_fireteams", PackedStringArray(), false)
	for _frame in range(6):
		await process_frame
	karten = _karten(mission)
	_assert(_nach_dem_knopf_ist_neben_frei(karten, team_a, neben_a), v + "3 px links neben dem Knopf liegt nicht mehr der Knopf (Karte, nicht Knopf)")

	# ---- Truppführer-Blase: An / Minimiert / Aus
	var fuehrer_a = controller.call("_resolve_fireteam_leader_for_behavior", team_a)
	var fuehrer_b = controller.call("_resolve_fireteam_leader_for_behavior", team_b)
	controller.call("clear_funk_team_overrides")
	_blase(controller, team_a, fuehrer_a, "accepted")
	for _frame in range(3):
		await process_frame
	_assert(_blasen_von(controller, team_a).size() == 1 and not String(Dictionary(_blasen_von(controller, team_a)[0]).get("text", "")).is_empty(), v + "An: die Truppführer-Blase von %s steht mit Satz" % team_a)
	_assert(_anzahl_gezeichnet(primary_view, team_a) >= 1, v + "An: die Blase wird an der Karte gezeichnet")
	var symbol_a := _symbol_der_karte(karten[team_a])
	_assert(symbol_a == null or not symbol_a.visible, v + "An: kein Symbol an der Karte")
	# Minimiert (nur dieser Trupp, per Knopf-Vorrang)
	controller.call("set_funk_team_level", team_a, "minimiert")
	_blase(controller, team_a, fuehrer_a, "accepted")
	for _frame in range(4):
		await process_frame
	var satz_a: String = String(Dictionary(Dictionary(controller.call("get_funk_notes_snapshot")).get("ftl:%s" % team_a, {})).get("text", ""))
	_assert(_blasen_von(controller, team_a).is_empty() and _anzahl_gezeichnet(primary_view, team_a) == 0, v + "Minimiert: keine Blase, nur Symbol")
	symbol_a = _symbol_der_karte(karten[team_a])
	_assert(symbol_a != null and symbol_a.visible and symbol_a.text == "…", v + "Minimiert: kleine Sprechblase (…) an der Karte bei neuer Meldung ('%s')" % (symbol_a.text if symbol_a != null else "-"))
	_assert(not satz_a.is_empty(), v + "Minimiert: der Satz ist hinter dem Symbol gemerkt ('%s')" % satz_a)
	if symbol_a != null and symbol_a.visible:
		var s_rect: Rect2 = symbol_a.get_global_rect()
		var kopf_rect: Rect2 = (karten[team_a] as Control).get_global_rect()
		_assert(kopf_rect.encloses(s_rect) and s_rect.size.x <= 20.0 and s_rect.size.y <= 20.0, v + "Symbol ist klein und liegt auf der Karte (%s)" % str(s_rect.size))
		_assert(not s_rect.intersects(_knopf_der_karte(karten[team_a]).get_global_rect()), v + "Symbol überdeckt den Knopf nicht")
		# Darüberfahren zeigt den Satz.
		await _bewege(s_rect.get_center())
		for _frame in range(4):
			await process_frame
		var gezeigt: Array = _blasen_von(controller, team_a)
		_assert(gezeigt.size() == 1 and String(Dictionary(gezeigt[0]).get("text", "")) == satz_a, v + "Darüberfahren zeigt den Satz '%s'" % satz_a)
		_assert(_anzahl_gezeichnet(primary_view, team_a) >= 1, v + "der Satz wird an der Karte gezeichnet")
		await _bewege(Vector2(2, 2))
	# Nach dem Zeigen verschwindet der Satz wieder.
	controller.call("reveal_funk_note", "ftl:%s" % team_a, Time.get_ticks_msec() - 6000)
	for _frame in range(4):
		await process_frame
	_assert(_blasen_von(controller, team_a).is_empty(), v + "nach ein paar Sekunden ist der Satz wieder weg, das Symbol bleibt")
	# Wichtige Meldung: Ausrufezeichen.
	_blase(controller, team_a, fuehrer_a, "contact")
	for _frame in range(4):
		await process_frame
	symbol_a = _symbol_der_karte(karten[team_a])
	_assert(symbol_a != null and symbol_a.visible and symbol_a.text == "!", v + "Minimiert: Ausrufezeichen bei wichtiger Meldung ('%s')" % (symbol_a.text if symbol_a != null else "-"))
	# Ein Klick auf das Symbol zeigt ebenfalls den Satz, ohne die Karte zu wählen.
	if symbol_a != null and symbol_a.visible:
		var vor_klick: PackedStringArray = controller.call("get_selected_fireteam_ids")
		await _klick(symbol_a.get_global_rect().get_center())
		for _frame in range(3):
			await process_frame
		_assert(_blasen_von(controller, team_a).size() == 1, v + "Klick auf das Symbol zeigt den Satz")
		controller.call("reveal_funk_note", "ftl:%s" % team_a, Time.get_ticks_msec() - 6000)
		for _frame in range(3):
			await process_frame
		var nach_klick: PackedStringArray = controller.call("get_selected_fireteam_ids")
		_assert(nach_klick.size() >= vor_klick.size(), v + "Symbol-Klick ändert die Auswahl nicht unerwartet")
		controller.call("_set_selected_fireteams", PackedStringArray(), false)
	# Aus
	controller.call("set_funk_team_level", team_a, "aus")
	_blase(controller, team_a, fuehrer_a, "accepted")
	_blase(controller, team_a, fuehrer_a, "contact")
	for _frame in range(4):
		await process_frame
	symbol_a = _symbol_der_karte(karten[team_a])
	_assert(_blasen_von(controller, team_a).is_empty() and _anzahl_gezeichnet(primary_view, team_a) == 0, v + "Aus: keine Blase")
	_assert(symbol_a == null or not symbol_a.visible, v + "Aus: auch kein Symbol")
	_assert(not Dictionary(controller.call("get_funk_notes_snapshot")).has("ftl:%s" % team_a), v + "Aus: nichts gemerkt")
	# Vorrang: Trupp B (ohne Knopf) folgt der allgemeinen Einstellung, Trupp A dem Knopf.
	_blase(controller, team_b, fuehrer_b, "accepted")
	for _frame in range(3):
		await process_frame
	_assert(_blasen_von(controller, team_b).size() == 1, v + "Trupp %s (Standard An) spricht weiter, obwohl %s auf Aus steht" % [team_b, team_a])
	_set_allgemein(controller, {"funk_truppfuehrer": "aus"})
	_blase(controller, team_b, fuehrer_b, "contact")
	controller.call("set_funk_team_level", team_a, "an")
	_blase(controller, team_a, fuehrer_a, "accepted")
	for _frame in range(4):
		await process_frame
	_assert(_blasen_von(controller, team_b).is_empty(), v + "allgemein Aus: Trupp %s zeigt keine Blase" % team_b)
	_assert(_blasen_von(controller, team_a).size() == 1, v + "der Knopf von %s (An) hat Vorrang vor der allgemeinen Einstellung Aus" % team_a)
	# Allgemein Minimiert
	controller.call("clear_funk_team_overrides")
	_set_allgemein(controller, {"funk_truppfuehrer": "minimiert"})
	_blase(controller, team_b, fuehrer_b, "contact")
	for _frame in range(4):
		await process_frame
	var symbol_b := _symbol_der_karte(karten[team_b])
	_assert(_blasen_von(controller, team_b).is_empty() and symbol_b != null and symbol_b.visible and symbol_b.text == "!", v + "allgemein Minimiert: nur Symbol (!) an der Karte")
	_set_allgemein(controller, {"funk_truppfuehrer": "an"})
	controller.call("clear_funk_team_overrides")
	for _frame in range(3):
		await process_frame
	symbol_b = _symbol_der_karte(karten[team_b])
	_assert(symbol_b == null or not symbol_b.visible, v + "zurück auf An: Symbol weg")

	# ---- Sätze der Mitglieder im Band
	controller.call("_set_selected_fireteams", PackedStringArray([team_a]), false)
	for _frame in range(8):
		await process_frame
	var reihe := mission.get_node_or_null(BAND_PFAD) as Control
	_assert(reihe != null, v + "Band ist da")
	var einheiten: Array = controller.call("_get_units_for_fireteam", team_a)
	var fuehrer_unit = null
	var mitglieder: Array = []
	for einheit in einheiten:
		if einheit == null or not einheit.has_method("get_unit_id"):
			continue
		if bool(controller.call("_is_unit_current_fireteam_lead", einheit)):
			fuehrer_unit = einheit
		else:
			mitglieder.append(einheit)
	_assert(fuehrer_unit != null and mitglieder.size() >= 2, v + "Trupp %s hat Führer und mindestens zwei Mitglieder" % team_a)
	if reihe == null or mitglieder.size() < 2:
		mission.queue_free()
		await process_frame
		return
	var zeilen: RefCounted = controller.call("get_funk_band_lines")
	var m1 = mitglieder[0]
	var m2 = mitglieder[1]
	var m1_id: String = String(m1.call("get_unit_id"))
	var m2_id: String = String(m2.call("get_unit_id"))
	# An
	zeilen.call("reset")
	controller.call("clear_funk_team_overrides")
	_set_allgemein(controller, {"funk_mitglieder": "an"})
	var t0: int = Time.get_ticks_msec()
	var satz_an: Dictionary = controller.call("report_member_funk_event", m1, "nachladen", {}, t0)
	var gezeigt_an: Array = controller.call("apply_funk_band_visuals", t0 + 100, false)
	_assert(not satz_an.is_empty() and _zeigt(gezeigt_an, m1_id), v + "Mitglieder An: der Satz steht am Bild")
	_assert(_zeile_sichtbar(reihe, m1_id) and not _symbol_im_band(reihe, m1_id), v + "Mitglieder An: Zeile sichtbar, kein Symbol")
	# Minimiert
	zeilen.call("reset")
	_set_allgemein(controller, {"funk_mitglieder": "minimiert"})
	var t1: int = Time.get_ticks_msec() + 20000
	var satz_neu: Dictionary = controller.call("report_member_funk_event", m1, "nachladen", {}, t1)
	var satz_wichtig: Dictionary = controller.call("report_member_funk_event", m2, "liegt", {}, t1 + 100)
	var gezeigt_min: Array = controller.call("apply_funk_band_visuals", t1 + 200, false)
	_assert(not satz_neu.is_empty() and not satz_wichtig.is_empty(), v + "Mitglieder Minimiert: beide Sätze entstehen")
	_assert(gezeigt_min.is_empty() and not _zeile_sichtbar(reihe, m1_id) and not _zeile_sichtbar(reihe, m2_id), v + "Mitglieder Minimiert: keine Zeile im Band")
	var sym1 := _symbol_im_band(reihe, m1_id)
	var sym2 := _symbol_im_band(reihe, m2_id)
	_assert(sym1 != null and sym1.visible and sym1.text == "…", v + "neuer Satz: kleine Sprechblase am Bild ('%s')" % (sym1.text if sym1 != null else "-"))
	_assert(sym2 != null and sym2.visible and sym2.text == "!", v + "wichtiger Satz (liegt): Ausrufezeichen am Bild ('%s')" % (sym2.text if sym2 != null else "-"))
	if sym1 != null and sym1.visible:
		var bild1: Control = _bild(reihe, m1_id)
		_assert(bild1.get_global_rect().encloses(sym1.get_global_rect()) and sym1.size.x <= 20.0, v + "Symbol sitzt klein auf dem Bild (%s)" % str(sym1.get_global_rect()))
		var fuehrer_bild: Control = _bild(reihe, String(fuehrer_unit.call("get_unit_id")))
		_assert(fuehrer_bild == null or _symbol_im_band(reihe, String(fuehrer_unit.call("get_unit_id"))) == null or not _symbol_im_band(reihe, String(fuehrer_unit.call("get_unit_id"))).visible, v + "am Bild des Truppführers kein Mitglieder-Symbol")
		await _bewege(sym1.get_global_rect().get_center())
		for _frame in range(4):
			await process_frame
		var notiz: Dictionary = Dictionary(Dictionary(controller.call("get_funk_notes_snapshot")).get("mem:%s" % m1_id, {}))
		var am_bild: Array = controller.call("apply_funk_band_visuals", Time.get_ticks_msec(), false)
		_assert(_zeigt(am_bild, m1_id) and _zeile_sichtbar(reihe, m1_id) and _zeilentext(reihe, m1_id) == String(notiz.get("text", "x")), v + "Darüberfahren zeigt den Satz am Bild ('%s')" % _zeilentext(reihe, m1_id))
		await _bewege(Vector2(2, 2))
	controller.call("reveal_funk_note", "mem:%s" % m1_id, Time.get_ticks_msec() - 6000)
	controller.call("apply_funk_band_visuals", Time.get_ticks_msec(), false)
	_assert(not _zeile_sichtbar(reihe, m1_id), v + "nach ein paar Sekunden ist der Satz wieder weg")
	# Truppführer-Blase bleibt davon unberührt (getrennte Wahl): Truppführer An.
	controller.call("clear_funk_team_overrides")
	_blase(controller, team_a, fuehrer_a, "accepted")
	for _frame in range(3):
		await process_frame
	_assert(_blasen_von(controller, team_a).size() == 1, v + "getrennt: Truppführer-Funk An, Mitglieder Minimiert -> Blase steht")
	# Aus
	zeilen.call("reset")
	_set_allgemein(controller, {"funk_mitglieder": "aus"})
	var t2: int = Time.get_ticks_msec() + 40000
	var satz_aus: Dictionary = controller.call("report_member_funk_event", m1, "liegt", {}, t2)
	var gezeigt_aus: Array = controller.call("apply_funk_band_visuals", t2 + 100, false)
	_assert(not satz_aus.is_empty(), v + "Mitglieder Aus: der Satz wird weiter verarbeitet (Meldungsfenster getrennt)")
	_assert(gezeigt_aus.is_empty() and not _zeile_sichtbar(reihe, m1_id), v + "Mitglieder Aus: nichts im Band")
	var sym_aus := _symbol_im_band(reihe, m1_id)
	_assert(sym_aus == null or not sym_aus.visible, v + "Mitglieder Aus: auch kein Symbol")
	# Truppführer-Funk getrennt: Truppführer Aus, Mitglieder An.
	_set_allgemein(controller, {"funk_mitglieder": "an", "funk_truppfuehrer": "aus"})
	zeilen.call("reset")
	var t3: int = Time.get_ticks_msec() + 60000
	controller.call("report_member_funk_event", m2, "nachladen", {}, t3)
	var gezeigt_getrennt: Array = controller.call("apply_funk_band_visuals", t3 + 100, false)
	_blase(controller, team_a, fuehrer_a, "accepted")
	for _frame in range(3):
		await process_frame
	_assert(_zeigt(gezeigt_getrennt, m2_id) and _blasen_von(controller, team_a).is_empty(), v + "getrennt: Mitglieder An zeigen Sätze, Truppführer Aus zeigt keine Blase")
	_set_allgemein(controller, {"funk_truppfuehrer": "an", "funk_mitglieder": "an"})

	# ---- Knopf am Band für den ausgewählten Trupp
	var panel := mission.get_node_or_null(PANEL_PFAD) as Control
	var band_knopf := panel.get_node_or_null("A5FunkSwitch") as Button if panel != null else null
	_assert(band_knopf != null and band_knopf.is_visible_in_tree(), v + "Band hat den Funk-Knopf des ausgewählten Trupps")
	if band_knopf != null and band_knopf.is_visible_in_tree():
		var bb: Rect2 = band_knopf.get_global_rect()
		var p_rect: Rect2 = panel.get_global_rect()
		_assert(p_rect.encloses(bb) and bb.size.is_equal_approx(_soll_groesse(band_knopf)), v + "Band-Knopf liegt auf der Truppkarte und hat Größe %s (%s, %s)" % [str(_soll_groesse(band_knopf)), str(bb), str(p_rect)])
		_assert(_klickflaeche_gleich_sichtbar(band_knopf), v + "Band-Knopf: Klickfläche = ganzer sichtbarer Knopf")
		var ueberdeckt_band: PackedStringArray = PackedStringArray()
		for steuerung in _alle_steuerungen(mission.get_node("TacticalUI")):
			var c2 := steuerung as Control
			if c2 == band_knopf or c2 == null or not c2.is_visible_in_tree() or c2.get_global_rect().size.x <= 0.0 or not (c2 is BaseButton or c2 is LineEdit):
				continue
			if c2.get_global_rect().intersects(bb) and not c2.is_ancestor_of(band_knopf) and not band_knopf.is_ancestor_of(c2):
				ueberdeckt_band.append(str(c2.get_path()))
		_assert(ueberdeckt_band.is_empty(), v + "Band-Knopf überdeckt nichts und wird nicht überdeckt (%s)" % ", ".join(ueberdeckt_band))
		_assert(band_knopf.text == "Funk an", v + "Band-Knopf zeigt An ('%s')" % band_knopf.text)
		var auswahl_band: PackedStringArray = controller.call("get_selected_fireteam_ids")
		await _klick(bb.get_center())
		_assert(String(controller.call("get_funk_team_override", team_a)) == "minimiert" and band_knopf.text == "Funk mini", v + "Klick am Band: Minimiert ('%s')" % band_knopf.text)
		await _klick(bb.get_center())
		await _klick(bb.get_center())
		_assert(String(controller.call("get_funk_team_override", team_a)) == "an" and band_knopf.text == "Funk an", v + "nach drei Klicks wieder An")
		_assert((controller.call("get_selected_fireteam_ids") as PackedStringArray) == auswahl_band, v + "Band-Knopf ändert die Auswahl nicht")
		# Andere Knöpfe der Truppkarte sind weiter bedienbar: „Details“ öffnet seine Übersicht.
		var details := panel.get_node_or_null("A5DetailsButton") as Button
		_assert(details != null and details.is_visible_in_tree() and not details.get_global_rect().intersects(bb), v + "„Details“ bleibt frei und ohne Überlappung")
	# Knopf des Bands nach Wechsel der Auswahl
	controller.call("set_funk_team_level", team_a, "aus")
	controller.call("_set_selected_fireteams", PackedStringArray([team_b]), false)
	for _frame in range(6):
		await process_frame
	if band_knopf != null:
		_assert(band_knopf.text == "Funk an", v + "Band-Knopf zeigt den Stand des neu gewählten Trupps (%s: '%s')" % [team_b, band_knopf.text])
	controller.call("clear_funk_team_overrides")

	# ---- Meldungsfenster
	controller.call("_set_selected_fireteams", PackedStringArray([team_a]), false)
	for _frame in range(6):
		await process_frame
	zeilen.call("reset")
	_set_allgemein(controller, {"funk_meldungsfenster": true})
	var t4: int = Time.get_ticks_msec() + 80000
	var mit_fenster: Dictionary = controller.call("report_member_funk_event", m1, "liegt", {}, t4)
	var im_fenster: bool = _im_meldungsfenster(controller, mit_fenster)
	_assert(not mit_fenster.is_empty() and im_fenster, v + "Meldungsfenster An: wichtiger Satz steht im Fenster")
	zeilen.call("reset")
	_set_allgemein(controller, {"funk_meldungsfenster": false})
	var t5: int = Time.get_ticks_msec() + 100000
	var ohne_fenster: Dictionary = controller.call("report_member_funk_event", m2, "kamerad_faellt", {"kamerad": "Jonas"}, t5)
	for _frame in range(3):
		await process_frame
	_assert(not ohne_fenster.is_empty() and not _im_meldungsfenster(controller, ohne_fenster), v + "Meldungsfenster Aus: wichtiger Satz steht nicht im Fenster")
	var weiter_im_band: Array = controller.call("apply_funk_band_visuals", t5 + 100, false)
	_assert(_zeigt(weiter_im_band, m2_id), v + "Meldungsfenster Aus: Satz bleibt im Band (getrennte Wahl)")
	_set_allgemein(controller, {"funk_meldungsfenster": true})

	# ---- Nichts überdeckt bei sichtbaren Symbolen (alle Stufen Minimiert)
	zeilen.call("reset")
	controller.call("set_funk_team_level", team_a, "minimiert")
	var t6: int = Time.get_ticks_msec() + 120000
	controller.call("report_member_funk_event", m1, "liegt", {}, t6)
	controller.call("report_member_funk_event", m2, "nachladen", {}, t6 + 50)
	_blase(controller, team_a, fuehrer_a, "contact")
	for _frame in range(4):
		await process_frame
	var symbole: Array = []
	for symbol_variant in _alle_symbole(mission.get_node("TacticalUI")):
		var symbol_control := symbol_variant as Control
		if symbol_control != null and symbol_control.is_visible_in_tree():
			symbole.append(symbol_control)
	_assert(symbole.size() >= 2, v + "Symbole sind zu sehen (%d)" % symbole.size())
	var verdeckt: PackedStringArray = PackedStringArray()
	for symbol_variant in symbole:
		var symbol_control2 := symbol_variant as Control
		var s2: Rect2 = symbol_control2.get_global_rect()
		for knopf_variant in _alle_steuerungen(mission.get_node("TacticalUI")):
			var kc := knopf_variant as Button
			if kc == null or not kc.is_visible_in_tree() or kc.get_global_rect().size.x <= 0.0:
				continue
			if kc.get_global_rect().intersects(s2) and not kc.is_ancestor_of(symbol_control2):
				verdeckt.append("%s -> %s" % [str(symbol_control2.get_path()), str(kc.get_path())])
	_assert(verdeckt.is_empty(), v + "kein Symbol überdeckt einen Knopf (%s)" % "; ".join(verdeckt))
	controller.call("clear_funk_team_overrides")
	controller.call("set_comic_bubble_settings", gate_settings)

	mission.queue_free()
	await process_frame


# ---------------------------------------------------------------- Hilfen

func _set_allgemein(controller: Node, werte: Dictionary) -> void:
	var einstellungen: Dictionary = Dictionary(controller.call("get_comic_bubble_settings_snapshot"))
	einstellungen.merge({"command_feedback_cooldown_msec": 0, "status_feedback_cooldown_msec": 0, "max_active_bubbles_total": 8}, true)
	einstellungen.merge(werte, true)
	controller.call("set_comic_bubble_settings", einstellungen)


func _blase(controller: Node, team: String, fuehrer, zustand: String) -> void:
	controller.call("record_fireteamleader_feedback_bubble_for_unit", "move", zustand, fuehrer, team, zustand)
	controller.call("_refresh_order_visuals")


func _blasen_von(controller: Node, team: String) -> Array:
	var result: Array = []
	for blase_variant in Array(controller.call("get_fireteamleader_feedback_bubble_snapshot")):
		if String(Dictionary(blase_variant).get("fireteam_id", "")) == team:
			result.append(blase_variant)
	return result


func _anzahl_gezeichnet(primary_view: Node, team: String) -> int:
	var anzahl: int = 0
	for eintrag_variant in Array(Dictionary(primary_view.call("get_render_snapshot")).get("feedback_bubble_entries", [])):
		if String(Dictionary(eintrag_variant).get("fireteam_id", "")) == team:
			anzahl += 1
	return anzahl


func _karten(mission: Node) -> Dictionary:
	var result: Dictionary = {}
	var host := mission.get_node_or_null(MINI_CARDS_PATH) as VBoxContainer
	if host == null:
		return result
	for kind in host.get_children():
		var karte := kind as Control
		if karte == null or not karte.is_visible_in_tree():
			continue
		var team: String = String(karte.get_meta("fireteam_id", "")).strip_edges().to_lower()
		if not team.is_empty():
			result[team] = karte
	return result


func _knopf_der_karte(karte: Control) -> Button:
	return karte.find_child("A5FunkSwitch", true, false) as Button


func _symbol_der_karte(karte: Control) -> Label:
	return karte.find_child("A5FunkIcon", true, false) as Label


## Die Klickfläche eines Buttons ist sein Rechteck. Sie stimmt mit dem sichtbaren Kasten überein, wenn der Kasten das ganze Rechteck
## füllt: keine Randverlängerung, kein Aufsatz, voller Stil in jedem Zustand.
## O10 Runde 2 (30.11.2026): Der Einsatz-Rahmen zeigt den Funk-Knopf als Zeichen-Knopf 28 x 24 (Funk-Zeichen, Text unsichtbar);
## Logik, Text und Tooltip bleiben beim Funk-Paket. Ohne Rahmen (oder noch nicht umgestellt) gilt die alte Größe.
func _soll_groesse(knopf: Button) -> Vector2:
	if knopf != null and knopf.has_meta("o10_funk_icon_key"):
		return Vector2(MissionShellHud.ICON_BUTTON, 24.0)
	return FUNK_UI.SWITCH_SIZE


func _klickflaeche_gleich_sichtbar(knopf: Button) -> bool:
	for zustand in ["normal", "hover", "pressed"]:
		# UI-Baukasten 3c: Kitplatte (deckende Metallplatte ueber den ganzen Knopf) gilt wie ein deckender Kasten ohne Rand.
		var platte := knopf.get_theme_stylebox(zustand) as StyleBoxTexture
		if platte != null and platte.has_meta(UiKitHud.META_KIT):
			if platte.expand_margin_left != 0.0 or platte.expand_margin_right != 0.0 or platte.expand_margin_top != 0.0 or platte.expand_margin_bottom != 0.0:
				return false
			continue
		var kasten := knopf.get_theme_stylebox(zustand) as StyleBoxFlat
		if kasten == null:
			return false
		if kasten.expand_margin_left != 0.0 or kasten.expand_margin_right != 0.0 or kasten.expand_margin_top != 0.0 or kasten.expand_margin_bottom != 0.0:
			return false
		if kasten.bg_color.a < 0.5:
			return false
	return knopf.size.is_equal_approx(knopf.get_global_rect().size) and not knopf.clip_contents and knopf.size.x > 0.0


func _nach_dem_knopf_ist_neben_frei(karten: Dictionary, team: String, punkt: Vector2) -> bool:
	if not karten.has(team):
		return false
	var knopf := _knopf_der_karte(karten[team])
	return knopf != null and not knopf.get_global_rect().has_point(punkt)


func _alle_steuerungen(wurzel: Node) -> Array:
	var result: Array = []
	for kind in wurzel.get_children():
		if kind is Control:
			result.append(kind)
		result.append_array(_alle_steuerungen(kind))
	return result


func _alle_symbole(wurzel: Node) -> Array:
	var result: Array = []
	for kind in wurzel.get_children():
		if kind is Label and kind.name == "A5FunkIcon":
			result.append(kind)
		result.append_array(_alle_symbole(kind))
	return result


func _bild(reihe: Control, unit_id: String) -> Control:
	for kind in reihe.get_children():
		var bild := kind as Control
		if bild != null and bild.visible and String(bild.get_meta("funk_band_unit_id", "")) == unit_id:
			return bild
	return null


func _zeile_sichtbar(reihe: Control, unit_id: String) -> bool:
	var bild := _bild(reihe, unit_id)
	if bild == null:
		return false
	var etikett := bild.get_node_or_null("FunkLine") as Label
	return etikett != null and etikett.visible and not etikett.text.strip_edges().is_empty()


func _zeilentext(reihe: Control, unit_id: String) -> String:
	var bild := _bild(reihe, unit_id)
	if bild == null:
		return ""
	var etikett := bild.get_node_or_null("FunkLine") as Label
	return etikett.text if etikett != null else ""


func _symbol_im_band(reihe: Control, unit_id: String) -> Label:
	var bild := _bild(reihe, unit_id)
	if bild == null:
		return null
	return bild.get_node_or_null("A5FunkIcon") as Label


func _zeigt(angezeigt: Array, unit_id: String) -> bool:
	for eintrag_variant in angezeigt:
		if String(Dictionary(eintrag_variant).get("unit_id", "")) == unit_id:
			return true
	return false


func _im_meldungsfenster(controller: Node, zeile: Dictionary) -> bool:
	var erwartet: String = "%s: %s" % [String(zeile.get("name", "?")), String(zeile.get("text", "x"))]
	for eintrag_variant in Array(controller.call("get_tactical_event_log_snapshot")):
		if String(Dictionary(eintrag_variant).get("short_text", "")) == erwartet:
			return true
	return false


func _enthaelt_englisch(text: String) -> bool:
	var klein: String = text.to_lower()
	for wort in ENGLISCH:
		var muster := RegEx.new()
		muster.compile("\\b%s\\b" % wort)
		if muster.search(klein) != null:
			return true
	return false


# ---------------------------------------------------------------- Maus

func _maus_ereignis(punkt: Vector2, gedrueckt: bool) -> InputEventMouseButton:
	var ereignis := InputEventMouseButton.new()
	ereignis.button_index = MOUSE_BUTTON_LEFT
	ereignis.pressed = gedrueckt
	ereignis.position = punkt
	ereignis.global_position = punkt
	ereignis.button_mask = MOUSE_BUTTON_MASK_LEFT if gedrueckt else 0
	return ereignis


func _bewege(punkt: Vector2) -> void:
	var bewegung := InputEventMouseMotion.new()
	bewegung.position = punkt
	bewegung.global_position = punkt
	root.push_input(bewegung, true)
	await process_frame
	await process_frame


func _klick(punkt: Vector2) -> void:
	await _bewege(punkt)
	root.push_input(_maus_ereignis(punkt, true), true)
	await process_frame
	root.push_input(_maus_ereignis(punkt, false), true)
	await process_frame
	await process_frame
	_klicks += 1


func _assert(bedingung: bool, nachricht: String) -> void:
	if bedingung:
		_passed += 1
		print("PASS: %s" % nachricht)
		return
	_failed += 1
	print("FAIL: %s" % nachricht)
