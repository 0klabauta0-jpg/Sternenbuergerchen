extends RefCounted
## Steuerung der Kampagnen-Hinweispfeile. Reine Anzeige: liest nur `facts` und die Oberflaeche,
## schreibt nie Spielwahrheit und speichert nichts.
##
## Block C (Spielfluss 30.11.): die Liste ist eine SCHRITTKETTE. Es gilt immer genau ein Hinweis: der erste (nach "order"),
## dessen show_when gilt und dessen done_when nicht gilt. Ist der Schritt getan, springt der Pfeil zum naechsten, auch ueber
## Bildschirme hinweg (Basis, Sternkarte, Orbit, Einsatz). Ohne sichtbares Ziel steht nur die Hinweiskarte (Text ohne Pfeil).
##
## Hinweisliste (data/campaign_hint_arrows.json):
##   {"version": 2, "hints": [{"id", "text", "target": <Ziel oder Liste von Zielen, darf leer sein>,
##     "show_when": ["stage:0", ...], "done_when": [...], "order": 10,
##     "chain": "Mission 1"     (Ueberzeile der Karte: "Mission 1 · Schritt 3/19"; Zaehlung nach order innerhalb der Kette)
##     "explain": "..."         (Erklaersatz unter dem Text, z. B. Sternkarte/Orbit/Dauerauftrag; {freight.origin} usw. werden gefuellt)
##     "dismissable": true      (Karte mit "Verstanden"; danach bleibt der Hinweis fuer diese Sitzung aus, nichts wird gespeichert)
##     "once": true             (einmal erledigt = fuer diese Sitzung erledigt, z. B. "Trupp waehlen" im Einsatz)
##     "wait": true             (Warteschritt ohne Handlung, z. B. "Trupp steigt ein"; Proben zaehlen ihn nicht als fehlendes Ziel)
##     "wait_text": "..."       (Text, solange kein Ziel sichtbar ist, z. B. waehrend der Landung "Bitte warten")}]}
## Platzhalter: {fuel.missing} = Treibstoff bis zum vollen Tank des gewaehlten Schiffs.
## Ein Ziel ist {"node": "<Knotenname>"} oder {"node": "<Knotenname>", "within": "<Elternname>"}.
## Bei einer Liste gewinnt das ERSTE Ziel, das gerade sichtbar ist (Wegweiser: zuerst das eigentliche Ziel,
## danach die Schaltflaeche, die dorthin fuehrt). Ein Ziel kann zusaetzlich "text" (eigener Text statt dem
## des Hinweises) und "require" ({"<Eigenschaft>": <Wert>} am gefundenen Steuerelement) tragen; gilt nur,
## wenn alle Eigenschaften passen (z. B. {"selected": 0}: Auswahlfeld, in dem noch nichts gewaehlt ist).
## Ein Knotenname mit * ist ein Muster (find_child), z. B. "FireteamMiniCard_*" = erste Truppkarte im Einsatz.
## Bedingungswoerter (feste Liste, Unbekanntes ist falsch und warnt einmal). Reine Anzeige-Fakten:
##   stage:<n>      facts["stage"] == n
##   view:<name>    facts["view"] == name oder facts["views"] enthaelt name
##   fact:<key>     facts[key] ist der Bool true (Einsatz: in_mission, m_landed, m_team_selected, m_waypoints, m_moving,
##                  m_planning, m_ship_ready; Einfuehrung: outpost_recruited usw.)
##   not:<wort>     Gegenteil eines anderen Worts
## Spielstand-Woerter lesen NUR die Schnappschuesse facts["runtime"] (Laufzeit des Einzelspielers) und
## facts["operations"] (Basisansicht) und schreiben nichts:
##   weapon_carried          irgendeine Person traegt eine Waffe (Waffe 1 oder 2)
##   pistol_in_store         im Basislager liegt mindestens eine Pistole
##   job_open:<id>           Auftrag ist annehmbar (offered/failed), also noch nicht angenommen
##   job_taken:<id>          Auftrag ist angenommen oder laeuft (accepted/active)
##   job_closed:<id>         Auftrag ist weder annehmbar noch angenommen (erledigt)
##   job_status:<id>:<s>     Auftragsstatus ist genau s (z. B. pending_upload)
##   stage_above:<n>         Einfuehrungsstufe ist groesser als n
##   fuel_full               Tank des gewaehlten Schiffs ist voll
##   crew_boarded            Trupp und Pilot des gewaehlten Schiffs sind wirklich an Bord
##   boarding_underway       Trupp ist dem Schiff zugeteilt, aber noch nicht vollstaendig an Bord
##   launch_ready            Abflug ist moeglich (kein Sperrgrund)
##   craft_away              das gewaehlte Schiff ist unterwegs/im Einsatz
##   team_ready              ein Trupp hat mindestens eine Person
##   pilot_set               das gewaehlte Schiff hat einen Piloten
##   space_phase:<p>         Phase der Raumreise (grounded, orbit, quantum, approach, surface, ...)
##   orbit_of:<ort>          das Schiff ist im Orbit des Orts (Phase orbit/approach/surface)
##   mission_step:<schritt>  der Einsatz meldet den Schritt als erledigt (facts["mission_steps"])
##   standing_active:<art>   ein Dauerauftrag dieser Art (freight, mining, ...) laeuft
## Optional oberste Liste "retire_when": [Woerter] (nur stage_above/job_closed): gelten alle, kann nie wieder ein
## Hinweis offen sein; die Karte baut dann keine Fakten mehr (is_retired).
## Zielnamen: `find_child(name, true, false)` nimmt den ERSTEN Treffer unter der Suchwurzel. Ein Name
## muss dort also eindeutig sein. Ist er es nicht (z. B. InventorySlot_weapon_1 gibt es im Ausruestungspanel UND im Charakterblatt),
## sagt "within" den Elternknoten, unter dem gesucht wird (selbst eindeutig, z. B. PersonnelInventory).
## Gefundene Ziele werden gemerkt; ein fehlendes Ziel wird hoechstens alle target_research_msec neu gesucht (der Einsatzbaum ist gross).

const SETTINGS: GDScript = preload("res://scripts/ui/game_settings_contract.gd")
const DEFAULT_PATH: String = "res://data/campaign_hint_arrows.json"

## Erklaerkarten mit "Verstanden" und einmalige Schritte: nur fuer diese Sitzung (nichts im Spielstand).
static var _dismissed: Dictionary = {}
static var _passed_once: Dictionary = {}
## Merker (nur diese Sitzung): Das Schiff mit den Missionsdaten stand nach dem Einsatz an der Heimatbasis (Wort chip_home_seen).
## Danach gehen die Daten von dort nach Polisa; vorher gilt noch der Rueckflug zur Basis.
static var _chip_home_seen: bool = false

## Nur fuer Tests: anderer Einstellungspfad / anderer Abstand der Neu-Lesung / der Neu-Suche fehlender Ziele.
var settings_path: String = SETTINGS.CONFIG_PATH
var poll_interval_msec: int = 2000
var target_research_msec: int = 500

var _hints: Array = []
var _chains: Dictionary = {}
var _retire_when: Array = []
var _loaded: bool = false
var _arrow: Control = null
var _enabled: bool = true
var _mode: String = "compact"
var _last_poll_msec: int = -1000000
var _active_id: String = ""
var _active_text: String = ""
var _active_target: Control = null
var _warned: Dictionary = {}
var _target_cache: Dictionary = {}
var _target_miss_msec: Dictionary = {}


func attach_arrow(arrow: Control) -> void:
	_arrow = arrow
	if arrow != null and arrow.has_signal("dismiss_requested") and not arrow.is_connected("dismiss_requested", dismiss_active):
		arrow.connect("dismiss_requested", dismiss_active)


func configure(hints: Array) -> void:
	_hints = []
	for entry: Variant in hints:
		if entry is Dictionary:
			var hint: Dictionary = entry
			if String(hint.get("id", "")).is_empty() or (_target_list(hint.get("target")).is_empty() and String(hint.get("text", "")).is_empty()):
				push_warning("campaign_hint_arrows: Hinweis ohne id oder ohne Ziel und Text uebersprungen")
				continue
			_hints.append(hint)
	_hints.sort_custom(_order_less)
	_chains = {}
	for hint: Dictionary in _hints:
		var chain: String = String(hint.get("chain", ""))
		if chain.is_empty():
			continue
		if not _chains.has(chain):
			_chains[chain] = []
		(_chains[chain] as Array).append(String(hint.get("id", "")))
	_target_cache = {}
	_target_miss_msec = {}
	_loaded = true
	_hide()


## Laedt die Liste einmal (ohne vorheriges `configure`). Danach billig.
func ensure_loaded() -> void:
	_ensure_loaded()


func has_hints() -> bool:
	_ensure_loaded()
	return not _hints.is_empty()


func get_hints() -> Array:
	_ensure_loaded()
	return _hints.duplicate(true)


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled:
		_hide()


func is_enabled() -> bool:
	return _enabled


## Modus der Kontext-Hilfe ("off", "compact", "expanded"); setzt auch die Neu-Lesung zurueck.
func set_help_mode(mode: String) -> void:
	_mode = SETTINGS.normalize_contextual_help_mode(mode)
	_last_poll_msec = Time.get_ticks_msec()
	if _mode == "off":
		_hide()


func get_help_mode() -> String:
	return _mode


func get_active_hint_id() -> String:
	return _active_id


## Text des aktiven Schritts (Pfeil- bzw. Kartentext); leer ohne aktiven Hinweis.
func get_active_text() -> String:
	return _active_text


## Steuerelement, auf das der Pfeil gerade zeigt (null: nur Karte oder nichts).
func get_active_target() -> Control:
	return _active_target if _active_target != null and is_instance_valid(_active_target) else null


## Kette, Nummer und Anzahl des aktiven Schritts: {"chain", "index" (1-basiert), "count", "wait", "card_only"}.
func get_active_step() -> Dictionary:
	if _active_id.is_empty():
		return {}
	var hint: Dictionary = _hint_by_id(_active_id)
	var chain: String = String(hint.get("chain", ""))
	var ids: Array = _chains.get(chain, [])
	return {"chain": chain, "index": ids.find(_active_id) + 1, "count": ids.size(), "wait": bool(hint.get("wait", false)), "card_only": get_active_target() == null}


## "Verstanden" auf einer Erklaerkarte: dieser Hinweis bleibt fuer diese Sitzung aus.
func dismiss_active() -> void:
	if _active_id.is_empty():
		return
	_dismissed[_active_id] = true
	_hide()


## Nur fuer Tests: Sitzungsgedaechtnis ("Verstanden", einmalige Schritte) leeren.
static func reset_session_memory() -> void:
	_dismissed = {}
	_passed_once = {}
	_chip_home_seen = false


func refresh(search_root: Node, facts: Dictionary) -> void:
	_ensure_loaded()
	if _hints.is_empty():
		_hide()
		return
	_poll_settings()
	if not _enabled or _mode == "off" or search_root == null or not is_instance_valid(search_root) or _arrow == null or not is_instance_valid(_arrow):
		_hide()
		return
	_note_chip_home(facts)
	var chosen: Dictionary = {}
	for hint: Dictionary in _hints:
		var id: String = String(hint.get("id", ""))
		if _dismissed.has(id) or _passed_once.has(id):
			continue
		if not _all_hold(hint.get("show_when", []), facts):
			continue
		if _any_holds(hint.get("done_when", []), facts):
			if bool(hint.get("once", false)):
				_passed_once[id] = true
			continue
		chosen = hint
		break
	if chosen.is_empty():
		_hide()
		return
	# Erstes sichtbares Ziel der Liste gewinnt (Wegweiser-Kette); keins sichtbar: nur die Karte.
	var rect: Rect2 = Rect2()
	var target_control: Control = null
	var text: String = _fill(String(chosen.get("text", "")), facts)
	for target_info: Dictionary in _target_list(chosen.get("target")):
		var control: Control = _find_target_cached(search_root, target_info)
		if control == null or not control.is_visible_in_tree() or not _requirements_met(control, target_info.get("require", {})):
			continue
		var candidate: Rect2 = control.get_global_rect()
		if candidate.size.x <= 0.0 or candidate.size.y <= 0.0:
			continue
		rect = candidate
		target_control = control
		text = _fill(String(target_info.get("text", text)), facts)
		break
	# Usability M1 (B3): kein Ziel sichtbar (Knopf gesperrt, z. B. waehrend der Landung): Wartetext statt des schon erledigten Satzes.
	if target_control == null and chosen.has("wait_text"):
		text = _fill(String(chosen.get("wait_text", text)), facts)
	_active_id = String(chosen.get("id", ""))
	_active_text = text
	_active_target = target_control
	if _arrow.has_method("set_card"):
		_arrow.call("set_card", _overline(chosen), _fill(String(chosen.get("explain", "")), facts), bool(chosen.get("dismissable", false)))
	if target_control != null:
		_arrow.call("show_at", rect, text)
		if bool(_arrow.call("is_showing")):
			return
		# Pfeil bewusst unterdrueckt (Eckwinkel am Leisteneintrag neben einem offenen Fenster): das Ziel bleibt gueltig. Ohne diese
		# Ausnahme fiel der Hinweis hier auf die reine Karte zurueck, verlor sein Ziel, der Eckwinkel ging weg, die Unterdrueckung
		# endete und im naechsten Takt kam alles wieder: Eckwinkel und Pfeil blinkten alle 50 ms (RRR_WERKSTATT_BILDER_2026_12_06).
		if bool(_arrow.get("suppress_pointer")) and _arrow.has_method("get_target_rect") and (_arrow.call("get_target_rect") as Rect2).has_area():
			return
		# Kein Platz fuer einen Pfeil, der das Ziel frei laesst: dann wenigstens die Karte.
		_active_target = null
	if _arrow.has_method("show_card"):
		_arrow.call("show_card", text)
	elif bool(_arrow.call("is_showing")):
		_arrow.call("hide_arrow")


func _overline(hint: Dictionary) -> String:
	var chain: String = String(hint.get("chain", ""))
	if chain.is_empty():
		return ""
	var ids: Array = _chains.get(chain, [])
	return "%s · Schritt %d/%d" % [chain, ids.find(String(hint.get("id", ""))) + 1, ids.size()]


## Platzhalter {art.feld} aus facts["standing_places"] (z. B. {freight.origin}); fehlt der Wert: "dem Startort"/"dem Zielort".
func _fill(text: String, facts: Dictionary) -> String:
	if not text.contains("{"):
		return text
	# Usability M1 (A1): {fuel.missing} = Treibstoff bis zum vollen Tank des gewaehlten Schiffs (ganze Einheiten, aufgerundet).
	if text.contains("{fuel.missing}"):
		text = text.replace("{fuel.missing}", str(_fuel_missing(facts)))
	var places: Dictionary = _dict(facts.get("standing_places"))
	for kind: Variant in places:
		var entry: Dictionary = _dict(places[kind])
		for field: Variant in entry:
			text = text.replace("{%s.%s}" % [String(kind), String(field)], String(entry[field]))
	var regex := RegEx.new()
	regex.compile("\\{[a-z_]+\\.(origin|destination)\\}")
	for found: RegExMatch in regex.search_all(text):
		text = text.replace(found.get_string(), "dem Startort" if found.get_string(1) == "origin" else "dem Zielort")
	return text


func _hint_by_id(id: String) -> Dictionary:
	for hint: Dictionary in _hints:
		if String(hint.get("id", "")) == id:
			return hint
	return {}


## "require": {"<Eigenschaft>": <Wert>} am gefundenen Steuerelement (z. B. {"selected": 0} fuer ein Auswahlfeld ohne Wahl).
func _requirements_met(control: Control, require: Variant) -> bool:
	if not require is Dictionary:
		return true
	for key: Variant in (require as Dictionary):
		if control.get(String(key)) != (require as Dictionary)[key]:
			return false
	return true


## `target` darf ein Ziel oder eine Liste von Zielen sein; ergibt immer eine Liste gueltiger Ziele.
func _target_list(raw: Variant) -> Array:
	var result: Array = []
	var entries: Array = []
	if raw is Dictionary:
		entries.append(raw)
	elif raw is Array:
		entries = raw
	for entry: Variant in entries:
		if entry is Dictionary and not String((entry as Dictionary).get("node", "")).is_empty():
			result.append(entry)
	return result


func _find_target_cached(search_root: Node, target_info: Dictionary) -> Control:
	var key: String = String(target_info.get("within", "")) + "/" + String(target_info.get("node", ""))
	var cached: Variant = _target_cache.get(key)
	var cached_ok: bool = cached != null and is_instance_valid(cached) and (cached as Node).is_inside_tree() and search_root.is_ancestor_of(cached as Node)
	if cached_ok and (cached as Control).is_visible_in_tree():
		return cached as Control
	# Runde 2: ein gemerktes, aber unsichtbares Ziel kann einen sichtbaren Namensvetter haben (z. B. zweite Sternkarte): neu suchen.
	if not cached_ok:
		_target_cache.erase(key)
	var now: int = Time.get_ticks_msec()
	if target_research_msec > 0 and now - int(_target_miss_msec.get(key, -1000000)) < target_research_msec:
		return cached as Control if cached_ok else null
	var control: Control = _find_target(search_root, target_info)
	if control != null:
		_target_cache[key] = control
	if control == null or not control.is_visible_in_tree():
		_target_miss_msec[key] = now
	else:
		_target_miss_msec.erase(key)
	return control


func _find_target(search_root: Node, target_info: Dictionary) -> Control:
	var scope: Node = search_root
	var within: String = String(target_info.get("within", ""))
	if not within.is_empty():
		scope = search_root.find_child(within, true, false)
	if scope == null:
		return null
	var node_name: String = String(target_info.get("node", ""))
	var first: Control = scope.find_child(node_name, true, false) as Control
	if first == null or first.is_visible_in_tree():
		return first
	# Erster Treffer unsichtbar: den ersten SICHTBAREN gleichen Namens nehmen (sonst den ersten).
	for found: Node in scope.find_children(node_name, "Control", true, false):
		if (found as Control).is_visible_in_tree():
			return found as Control
	return first


func _hide() -> void:
	_active_id = ""
	_active_text = ""
	_active_target = null
	if _arrow != null and is_instance_valid(_arrow):
		var has_content: bool = bool(_arrow.call("has_content")) if _arrow.has_method("has_content") else bool(_arrow.call("is_showing"))
		if has_content:
			_arrow.call("hide_arrow")


func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_hints = []
	if not FileAccess.file_exists(DEFAULT_PATH):
		push_warning("campaign_hint_arrows: %s fehlt" % DEFAULT_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFAULT_PATH))
	if parsed is Dictionary:
		var data: Dictionary = parsed
		var list: Variant = data.get("hints", [])
		if list is Array:
			configure(list)
		set_retire_when(data.get("retire_when", []))


## Woerter (alle muessen gelten), nach denen kein Hinweis je wieder offen sein kann ("retire_when" der Datei).
func set_retire_when(words: Variant) -> void:
	_retire_when = []
	if words is Array:
		for word: Variant in words:
			_retire_when.append(String(word))


## Gilt nur mit leichten Fakten (stage, runtime). Eine leere Liste heisst: nie fertig.
func is_retired(facts: Dictionary) -> bool:
	_ensure_loaded()
	if _retire_when.is_empty():
		return false
	for word: String in _retire_when:
		if not _holds(word, facts):
			return false
	return true


func _poll_settings() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_poll_msec < poll_interval_msec:
		return
	_last_poll_msec = now
	var loaded: Dictionary = SETTINGS.load_settings(settings_path)
	_mode = SETTINGS.normalize_contextual_help_mode(String(loaded.get("contextual_help_mode", "compact")))


func _order_less(a: Dictionary, b: Dictionary) -> bool:
	return int(a.get("order", 0)) < int(b.get("order", 0))


func _all_hold(words: Variant, facts: Dictionary) -> bool:
	if not words is Array:
		return true
	for word: Variant in words:
		if not _holds(String(word), facts):
			return false
	return true


func _any_holds(words: Variant, facts: Dictionary) -> bool:
	if not words is Array:
		return false
	for word: Variant in words:
		if _holds(String(word), facts):
			return true
	return false


func _holds(word: String, facts: Dictionary) -> bool:
	var split: int = word.find(":")
	var kind: String = word.substr(0, split) if split >= 0 else word
	var arg: String = word.substr(split + 1) if split >= 0 else ""
	match kind:
		"not":
			return not arg.is_empty() and not _holds(arg, facts)
		"stage":
			return arg.is_valid_int() and facts.has("stage") and int(facts["stage"]) == int(arg)
		"view":
			if String(facts.get("view", "")) == arg:
				return true
			var views: Variant = facts.get("views", [])
			return views is Array and (views as Array).has(arg)
		"fact":
			var value: Variant = facts.get(arg, false)
			return typeof(value) == TYPE_BOOL and bool(value)
		"weapon_carried":
			return _w_weapon_carried(facts)
		"pistol_in_store":
			return _w_pistol_in_store(facts)
		"job_open":
			return _job_status(facts, arg) in ["offered", "failed"]
		"job_taken":
			return _job_status(facts, arg) in ["accepted", "active"]
		"job_closed":
			return _job_status(facts, arg) not in ["offered", "failed", "accepted", "active"]
		"job_status":
			var cut: int = arg.rfind(":")
			return cut > 0 and _job_status(facts, arg.substr(0, cut)) == arg.substr(cut + 1)
		"stage_above":
			return arg.is_valid_int() and facts.has("stage") and int(facts["stage"]) > int(arg)
		"fuel_full":
			return _w_fuel_full(facts)
		"crew_boarded":
			return _w_crew_boarded(facts)
		"boarding_underway":
			return _w_boarding_underway(facts)
		"launch_ready":
			return _w_launch_ready(facts)
		"craft_away":
			return bool(_selected_craft(facts).get("busy", false))
		"chip_home_seen":
			return _chip_home_seen
		"team_ready":
			return _w_team_ready(facts)
		"pilot_set":
			return not String(_selected_craft(facts).get("pilot_id", "")).is_empty()
		"space_phase":
			return String(_space(facts).get("phase", "")) == arg
		"orbit_of":
			var space: Dictionary = _space(facts)
			var orbit: String = String(_dict(space.get("location_orbits")).get(arg, ""))
			return not orbit.is_empty() and String(space.get("orbit_id", "")) == orbit and String(space.get("phase", "")) in ["orbit", "approach", "surface"]
		"mission_step":
			var steps: Variant = facts.get("mission_steps", [])
			return steps is Array and (steps as Array).has(arg)
		"standing_active":
			return _w_standing_active(facts, arg)
	if not _warned.has(word):
		_warned[word] = true
		push_warning("campaign_hint_arrows: unbekanntes Bedingungswort '%s'" % word)
	return false


# --- Spielstand-Woerter: nur Lesen in den uebergebenen Schnappschuessen ---

## Ein Feld, das ein Dictionary sein soll, sonst ein leeres (kein Skriptfehler bei falschem Typ).
func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


func _runtime(facts: Dictionary) -> Dictionary:
	return _dict(facts.get("runtime"))


func _operations(facts: Dictionary) -> Dictionary:
	return _dict(facts.get("operations"))


func _space(facts: Dictionary) -> Dictionary:
	return _dict(_runtime(facts).get("space_travel"))


func _selected_craft(facts: Dictionary) -> Dictionary:
	return _dict(_operations(facts).get("selected_craft"))


func _w_weapon_carried(facts: Dictionary) -> bool:
	var roster: Variant = _operations(facts).get("roster", [])
	if not roster is Array:
		return false
	for unit: Variant in roster:
		if not unit is Dictionary:
			continue
		var loadout: Variant = (unit as Dictionary).get("loadout", {})
		if not loadout is Dictionary:
			continue
		for key: String in ["weapon_1", "weapon_2"]:
			if String((loadout as Dictionary).get(key, "none")) not in ["", "none"]:
				return true
	return false


func _w_pistol_in_store(facts: Dictionary) -> bool:
	var inventory: Dictionary = _dict(_dict(_runtime(facts).get("supply")).get("inventory"))
	var items: Dictionary = _dict(_dict(inventory.get("base:homebase")).get("items"))
	return int(items.get("pistol", 0)) > 0


func _w_team_ready(facts: Dictionary) -> bool:
	var teams: Variant = _operations(facts).get("fireteams", [])
	if not teams is Array:
		return false
	for team: Variant in teams:
		if team is Dictionary and (team as Dictionary).get("members") is Array and not ((team as Dictionary).get("members") as Array).is_empty():
			return true
	return false


func _w_standing_active(facts: Dictionary, kind: String) -> bool:
	var orders: Variant = _dict(_runtime(facts).get("campaign")).get("standing_orders", [])
	if not orders is Array:
		return false
	for order: Variant in orders:
		if order is Dictionary and String((order as Dictionary).get("kind", "")) == kind and String((order as Dictionary).get("status", "")) == "active":
			return true
	return false


## Merkt, dass das Schiff mit den Missionsdaten (Auftrag wartet aufs Hochladen) nach dem Einsatz an der Basis stand; nach dem Hochladen zurueck.
func _note_chip_home(facts: Dictionary) -> void:
	if _job_status(facts, "satellite_recovery") != "pending_upload":
		_chip_home_seen = false
	elif not _selected_craft(facts).is_empty() and not bool(_selected_craft(facts).get("busy", false)):
		_chip_home_seen = true


func _job_status(facts: Dictionary, job_id: String) -> String:
	var jobs: Dictionary = _dict(_dict(_runtime(facts).get("campaign")).get("jobs"))
	return String(_dict(jobs.get(job_id)).get("status", ""))


func _w_fuel_full(facts: Dictionary) -> bool:
	var craft_id: String = String(_selected_craft(facts).get("id", ""))
	var supply: Dictionary = _dict(_runtime(facts).get("supply"))
	var fuel: Variant = _dict(supply.get("fuel_by_craft_id")).get(craft_id, null)
	if craft_id.is_empty() or fuel == null:
		return false
	return float(fuel) >= float(supply.get("fuel_capacity", 0.0)) - 0.001


## Fehlender Treibstoff bis zum vollen Tank des gewaehlten Schiffs (aufgerundet, nie negativ; ohne Angabe 0).
func _fuel_missing(facts: Dictionary) -> int:
	var craft_id: String = String(_selected_craft(facts).get("id", ""))
	var supply: Dictionary = _dict(_runtime(facts).get("supply"))
	var fuel: Variant = _dict(supply.get("fuel_by_craft_id")).get(craft_id, null)
	if craft_id.is_empty() or fuel == null:
		return 0
	return maxi(int(ceil(float(supply.get("fuel_capacity", 0.0)) - float(fuel) - 0.001)), 0)


func _w_crew_boarded(facts: Dictionary) -> bool:
	var craft: Dictionary = _selected_craft(facts)
	var passengers: int = int(craft.get("passenger_count", 0))
	return bool(craft.get("has_payload", false)) and bool(craft.get("pilot_aboard", false)) and passengers > 0 and int(craft.get("aboard_count", 0)) >= passengers


func _w_boarding_underway(facts: Dictionary) -> bool:
	return bool(_selected_craft(facts).get("has_payload", false)) and not _w_crew_boarded(facts)


## Wie das Flugdeck selbst: can_start der Basisansicht und, auf der Orbitroute, die Abflugpruefung der Laufzeit.
func _w_launch_ready(facts: Dictionary) -> bool:
	var craft: Dictionary = _selected_craft(facts)
	if not bool(craft.get("can_start", false)):
		return false
	var runtime: Dictionary = _runtime(facts)
	if bool(_dict(runtime.get("space_travel")).get("enabled", false)):
		var readiness: Dictionary = _dict(_dict(runtime.get("space_launch_readiness_by_craft_id")).get(String(craft.get("id", ""))))
		return bool(readiness.get("ok", false))
	return true
