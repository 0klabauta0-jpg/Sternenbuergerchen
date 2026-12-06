extends SceneTree
## Nutzer 06.12.2026: "Sturmvogel ist auch ein netter Begriff fuer die Buccaneer." Die Buccaneer heisst im Spiel
## "Sturmvogel" (der Sturmvogel, maskulin; des Sturmvogels, einen feindlichen Sturmvogel; Mehrzahl Sturmvoegel).
## Kein Text, den der Spieler sieht, enthaelt "Buccaneer". Interne Kennungen ("buccaneer", "buccaneer_01",
## "buccaneer_rescue", "campaign_buccaneer_01", "rescue_buccaneer", "ship:buccaneer") bleiben unveraendert.
## Geprueft werden wie beim Pallasch (entermesser_anzeigename_verifier): JSON-Daten (ohne data/reference), maps/,
## Zeichenkettenliterale in scripts/ (ohne Tests und Kommentare), Szenen, Kapitelgenerator und Spielerhandbuch.
const SIM_ROOT = preload("res://scripts/core/simulation_root.gd")
const SKIRMISH_POINTS = preload("res://scripts/meta/skirmish_points_catalog.gd")
const NAME := "Sturmvogel"
var passed := 0
var failed := 0
var _string_literal := RegEx.new()
var _bad_article := RegEx.new()
var _bad_adjective := RegEx.new()


func _init() -> void:
	_string_literal.compile("\"(?:[^\"\\\\]|\\\\.)*\"")
	# Maskulin: kein "die/das/eine Sturmvogel" (Bindestrich-Woerter wie "die Sturmvogel-Rettung" ausgenommen).
	_bad_article.compile("(?i)\\b(die|das|eine|einer|eigener) Sturmvogel\\b(?!-)")
	# Ohne "der" davor braucht das Adjektiv die starke bzw. gebeugte Form: "ein neutraler", "den neutralen Sturmvogel".
	_bad_adjective.compile("(?i)(?<!der )\\b(neutrale|feindliche|bedrängte) Sturmvogel\\b(?!-)")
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
			if piece.contains("Buccaneer"): hits.append("%s:%d %s" % [path, index + 1, piece.strip_edges().left(140)])
			if _bad_article.search(piece) != null or _bad_adjective.search(piece) != null:
				grammar.append("%s:%d %s" % [path, index + 1, piece.strip_edges().left(140)])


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
	_check(hits.is_empty(), "Kein angezeigter Text enthaelt \"Buccaneer\" (%d Fundstellen)" % hits.size())
	for hit: String in grammar.slice(0, 20): print("INFO Grammatik ", hit)
	_check(grammar.is_empty(), "\"der Sturmvogel\" (maskulin): keine Form wie \"die/eine neutrale Sturmvogel\" (%d Fundstellen)" % grammar.size())

	# Anzeige an den Stellen, die der Spieler zuerst sieht.
	var rescue: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mission_scenarios/buccaneer_rescue.json"))
	var rescue_text := JSON.stringify(rescue)
	_check(rescue_text.contains("Sturmvogel im Weltraum retten") and rescue_text.contains("Neutralen Sturmvogel retten"), "Auftrag 5: Titel und Ziel nennen den Sturmvogel")
	_check(rescue_text.contains("\"buccaneer_rescue\"") and rescue_text.contains("\"rescue_buccaneer\""), "Auftrag 5: Kennungen buccaneer_rescue/rescue_buccaneer unveraendert")
	var briefings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/job_briefings.json"))
	_check(Array(Dictionary(briefings.get("buccaneer_rescue", {})).get("objectives", [])).has("Neutralen Sturmvogel retten"), "Auftragsbriefing nennt den Sturmvogel")
	var offers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/trade_offers.json"))
	var offer: Dictionary = _find_offer(offers, "polisa_ship_buccaneer")
	_check(String(offer.get("name", "")) == NAME and String(offer.get("item_id", "")) == "ship:buccaneer" and String(offer.get("model_id", "")) == "buccaneer",
		"Handel: Angebot heisst \"Sturmvogel\", Kennungen ship:buccaneer/buccaneer bleiben (%s)" % offer.get("name", ""))
	var entry: Dictionary = SKIRMISH_POINTS.SHIPS.get("buccaneer", {})
	_check(String(entry.get("name", "")) == NAME and String(entry.get("label", "")).begins_with(NAME), "Gefecht-Punktebudget: Schiff heisst \"Sturmvogel\" (%s)" % entry.get("label", ""))
	var starts_text := FileAccess.get_file_as_string("res://data/skirmish/prepared_starts.json")
	_check(starts_text.contains("\"name\": \"Sturmvogel 1\"") and starts_text.contains("\"model_id\": \"buccaneer\""), "Gefecht-Start: \"Sturmvogel 1\", model_id buccaneer bleibt")
	_check(String(SIM_ROOT.AIR_HOSTILE_DISPLAY_NAMES.get("buccaneer", "")) == NAME, "Funk: feindlicher Flieger buccaneer heisst \"Sturmvogel\" (\"Piraten-Sturmvogel abgeschossen.\")")
	var adapter_text := FileAccess.get_file_as_string("res://scripts/meta/singleplayer_runtime_adapter.gd")
	_check(adapter_text.contains("\"craft_id\":\"campaign_buccaneer_01\",\"display_name\":\"Sturmvogel\""), "Kampagne: geretteter Pilot bringt den \"Sturmvogel\" mit, Kennung campaign_buccaneer_01 bleibt")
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
