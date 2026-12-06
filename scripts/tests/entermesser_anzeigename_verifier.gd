extends SceneTree
## Nutzer 06.12.2026: "Die Cutlass darf nicht Cutlass heissen. Entermesser heisst die." (das Entermesser, Neutrum)
## Kein Text, den der Spieler sieht, enthaelt "Cutlass". Interne Kennungen ("cutlass", "cutlass_01", "hostile_cutlass",
## "enemy_cutlass_destroyed", "ship:cutlass") bleiben klein geschrieben und unveraendert.
## Geprueft werden:
##  - alle JSON-Daten unter data/ (ausser data/reference: datierte Fremdreferenzen, nicht angezeigt) und maps/,
##  - Zeichenkettenliterale in scripts/ (ausser scripts/tests), Kommentare zaehlen nicht,
##  - Texte in Szenen (scenes/), der Kapitelgenerator und das Spielerhandbuch,
##  - Grammatik: kein "eine Entermesser" und kein "feindliche Entermesser" ohne "das" (Neutrum: ein feindliches, das feindliche).
const SIM_ROOT = preload("res://scripts/core/simulation_root.gd")
const SKIRMISH_POINTS = preload("res://scripts/meta/skirmish_points_catalog.gd")
var passed := 0
var failed := 0
var _string_literal := RegEx.new()
var _bad_grammar := RegEx.new()


func _init() -> void:
	_string_literal.compile("\"(?:[^\"\\\\]|\\\\.)*\"")
	# Nach "das"/"dem" ist die schwache Form richtig ("das feindliche Entermesser"), sonst die starke ("ein feindliches Entermesser").
	_bad_grammar.compile("(?i)(?<!das )(?<!dem )\\b(eine|einer|feindliche|zurückgekehrte|neutrale) Entermesser\\b")
	_run()


func _check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print(("PASS: " if value else "FAIL: ") + label)


func _files(dir_path: String, extensions: Array, skip: Array, result: Array) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null: return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		var path := dir_path.path_join(entry)
		if dir.current_is_dir():
			if not entry.begins_with(".") and path not in skip: _files(path, extensions, skip, result)
		elif entry.get_extension() in extensions:
			result.append(path)
		entry = dir.get_next()
	dir.list_dir_end()


## Fundstellen "Cutlass" (gross geschrieben = Anzeigetext) und falsche Artikel in einer Textdatei.
func _scan_text(path: String, only_literals: bool, hits: Array, grammar: Array) -> void:
	var lines := FileAccess.get_file_as_string(path).split("\n")
	for index in lines.size():
		var line: String = lines[index]
		var pieces: Array = []
		if only_literals:
			if line.strip_edges().begins_with("#"): continue
			for found: RegExMatch in _string_literal.search_all(line): pieces.append(found.get_string())
		else:
			pieces.append(line)
		for piece: String in pieces:
			if piece.contains("Cutlass"): hits.append("%s:%d %s" % [path, index + 1, piece.strip_edges().left(140)])
			if _bad_grammar.search(piece) != null: grammar.append("%s:%d %s" % [path, index + 1, piece.strip_edges().left(140)])


func _run() -> void:
	var hits: Array = []
	var grammar: Array = []
	var json_files: Array = []
	_files("res://data", ["json"], ["res://data/reference"], json_files)
	_files("res://maps", ["json"], [], json_files)
	_check(json_files.size() > 50, "JSON-Daten gefunden (%d Dateien)" % json_files.size())
	for path: String in json_files: _scan_text(path, false, hits, grammar)
	var scripts: Array = []
	_files("res://scripts", ["gd"], ["res://scripts/tests"], scripts)
	_check(scripts.size() > 200, "Skripte gefunden (%d Dateien)" % scripts.size())
	for path: String in scripts: _scan_text(path, true, hits, grammar)
	var scenes: Array = []
	_files("res://scenes", ["tscn"], [], scenes)
	for path: String in scenes: _scan_text(path, false, hits, grammar)
	_scan_text("res://scripts/tools/build_campaign_chapter_one.py", true, hits, grammar)
	_scan_text("res://docs/handbook/handbuch.html", false, hits, grammar)
	for hit: String in hits.slice(0, 20): print("INFO Fundstelle ", hit)
	_check(hits.is_empty(), "Kein angezeigter Text enthaelt \"Cutlass\" (%d Fundstellen)" % hits.size())
	for hit: String in grammar.slice(0, 20): print("INFO Grammatik ", hit)
	_check(grammar.is_empty(), "\"das Entermesser\" (Neutrum): keine Form wie \"eine/feindliche Entermesser\" (%d Fundstellen)" % grammar.size())

	# Anzeige an den Stellen, die der Spieler zuerst sieht.
	var rescue: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mission_scenarios/buccaneer_rescue.json"))
	var rescue_text := JSON.stringify(rescue)
	_check(rescue_text.contains("Feindliches Entermesser besiegen"), "Auftrag 5: Ziel heisst \"Feindliches Entermesser besiegen\"")
	_check(rescue_text.contains("\"enemy_cutlass_destroyed\"") and rescue_text.contains("\"cutlass_contact\"") and rescue_text.contains("\"hostile_cutlass\""), "Auftrag 5: Schritt-, Marker- und Schiffskennungen unveraendert")
	var briefings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/job_briefings.json"))
	_check(Array(Dictionary(briefings.get("buccaneer_rescue", {})).get("objectives", [])).has("Feindliches Entermesser besiegen"), "Auftragsbriefing nennt das Entermesser")
	var offers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/trade_offers.json"))
	var offer: Dictionary = _find_offer(offers, "polisa_ship_cutlass")
	_check(String(offer.get("name", "")) == "Entermesser" and String(offer.get("item_id", "")) == "ship:cutlass" and String(offer.get("model_id", "")) == "cutlass",
		"Handel: Angebot heisst \"Entermesser\", Kennungen ship:cutlass/cutlass bleiben (%s)" % offer.get("name", ""))
	var entry: Dictionary = SKIRMISH_POINTS.SHIPS.get("cutlass", {})
	_check(String(entry.get("name", "")) == "Entermesser" and String(entry.get("label", "")).begins_with("Entermesser"), "Gefecht-Punktebudget: Schiff heisst \"Entermesser\" (%s)" % entry.get("label", ""))
	var starts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/skirmish/prepared_starts.json"))
	var starts_text := JSON.stringify(starts)
	_check(starts_text.contains("\"name\":\"Entermesser\"") and starts_text.contains("\"model_id\":\"cutlass\""), "Gefecht-Start: Schiffsname \"Entermesser\", model_id cutlass bleibt")
	_check(String(SIM_ROOT.AIR_HOSTILE_DISPLAY_NAMES.get("cutlass", "")) == "Entermesser", "Funk: feindlicher Flieger cutlass heisst \"Entermesser\" (\"Piraten-Entermesser abgeschossen.\")")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/frontier_ship_visual_catalog.json"))
	_check(JSON.stringify(catalog).contains("\"display_name\":\"Entermesser\"") and JSON.stringify(catalog).contains("\"cutlass_01\""), "Schiffskatalog: Anzeigename Entermesser, Kennung cutlass_01 bleibt")
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 and passed > 0 else 1)


func _find_offer(node: Variant, offer_id: String) -> Dictionary:
	if node is Dictionary:
		if String(Dictionary(node).get("id", "")) == offer_id: return node
		for value: Variant in Dictionary(node).values():
			var found := _find_offer(value, offer_id)
			if not found.is_empty(): return found
	elif node is Array:
		for value: Variant in node:
			var found := _find_offer(value, offer_id)
			if not found.is_empty(): return found
	return {}

