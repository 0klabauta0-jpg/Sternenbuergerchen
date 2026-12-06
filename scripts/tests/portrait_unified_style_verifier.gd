extends SceneTree
## Porträts aus einem Guss (docs/tasks/PORTRAETS_EINHEITLICH_2026_12_06.md).
## Prüft: keine Referenz auf entfernte Porträtquellen, alle Katalogporträts ladbar und im einheitlichen Satz,
## Anja/Tomas mit neuen Bildern, Rekruten-Angebote ohne Doppel und mit neuen Rekrutenporträts.
## Start: godot_console.exe --headless --path . -s res://scripts/tests/portrait_unified_style_verifier.gd

const CATALOG := preload("res://scripts/meta/portrait_identity_catalog.gd")
const PRESETS := preload("res://scripts/npc/unit_roster_presets.gd")
const OFFERS := preload("res://scripts/meta/polisa_recruit_offers.gd")
const STALE := ["Assets/Char/", "crew_l_drawn", "char_portrait_045", "char_portrait_046", "char_portrait_047", "char_portrait_048"]
const SCAN_ROOTS := ["res://scripts", "res://data", "res://scenes", "res://Assets/curated/portraits"]
const SCAN_FILES := ["res://project.godot", "res://export_presets.cfg"]
const SCAN_EXT := ["gd", "json", "tscn", "tres", "cfg", "godot"]
## Historische Prüfsonden, die vom Export ausgeschlossen sind (data/export_runtime_package_contract.json: scripts/tests/altlasten_*)
## und dieser Verifier selbst (nennt die Suchmuster).
const SKIP_PREFIX := ["res://scripts/tests/altlasten_", "res://scripts/tests/portrait_unified_style_verifier.gd"]
const SHEETS := ["crew_a", "crew_b", "crew_c", "crew_d", "crew_e", "crew_f", "crew_g", "crew_h", "crew_i", "crew_j", "crew_k", "crew_m", "crew_n", "crew_o"]

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> bool:
	if condition:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)
	return condition


func _scan(path: String, hits: Array) -> void:
	for skip: String in SKIP_PREFIX:
		if path.begins_with(skip):
			return
	if DirAccess.dir_exists_absolute(path):
		if path.get_file().begins_with("."):
			return
		for dir_name in DirAccess.get_directories_at(path):
			_scan(path.path_join(dir_name), hits)
		for file_name in DirAccess.get_files_at(path):
			_scan(path.path_join(file_name), hits)
		return
	if not SCAN_EXT.has(path.get_extension()):
		return
	var text := FileAccess.get_file_as_string(path)
	for needle: String in STALE:
		if text.contains(needle):
			hits.append("%s -> %s" % [path, needle])


func _run() -> void:
	var hits: Array = []
	for root_path: String in SCAN_ROOTS:
		_scan(root_path, hits)
	for file_path: String in SCAN_FILES:
		_scan(file_path, hits)
	for hit in hits:
		print("  offen: ", hit)
	_check(hits.is_empty(), "keine Referenz auf Assets/Char, crew_l_drawn oder IDs 045-048 (%d Treffer)" % hits.size())
	_check(not DirAccess.dir_exists_absolute("res://Assets/Char"), "Altordner Assets/Char ist entfernt")
	_check(not FileAccess.file_exists("res://Assets/curated/portraits/frontier_20261105/sheets/crew_l_drawn_20261111.png"), "gezeichneter Bogen crew_l ist entfernt")

	var catalog: Dictionary = CATALOG.load_catalog()
	var entries: Array = catalog.entries
	_check(Array(catalog.diagnostics).is_empty(), "Katalog ohne Diagnosen %s" % [catalog.diagnostics])
	_check(Dictionary(catalog.entries_by_legacy_path).is_empty(), "Katalog führt keine Altpfad-Aliasse mehr")
	var foreign: Array = []
	var unloadable: Array = []
	for entry: Dictionary in entries:
		var sheet := String(entry.sheet_path).get_file().get_basename()
		if not SHEETS.has(sheet):
			foreign.append(entry.id)
		if not (load(String(entry.path)) is Texture2D):
			unloadable.append(entry.id)
	_check(foreign.is_empty(), "alle Katalogporträts stammen aus den Bögen crew_a-k und crew_m-o %s" % [foreign])
	_check(unloadable.is_empty(), "alle %d Katalogporträts laden als Texture2D %s" % [entries.size(), unloadable])
	_check(int(catalog.candidate_count) >= 50, "mindestens 50 Rekrutierungskandidaten (%d)" % int(catalog.candidate_count))

	var roster: Array = PRESETS.FRIENDLY_ROSTER
	var anja: Dictionary = roster[0]
	_check(String(anja.display_name) == "Anja Voss" and String(anja.portrait_id) == "char_portrait_049", "Anja Voss trägt das neue Porträt 049")
	var tomas: Dictionary = {}
	var preset_ids := {}
	var preset_missing: Array = []
	for unit: Dictionary in roster:
		if String(unit.display_name) == "Tomas Ibarra":
			tomas = unit
		var pid := String(unit.get("portrait_id", ""))
		if pid.is_empty() or CATALOG.load_texture(pid, String(unit.get("portrait_path", ""))) == null:
			preset_missing.append(unit.display_name)
		preset_ids[pid] = int(preset_ids.get(pid, 0)) + 1
	_check(String(tomas.get("portrait_id", "")) == "char_portrait_050", "Tomas Ibarra trägt das neue Pilotenporträt 050")
	_check(preset_missing.is_empty(), "alle Stammfiguren haben ladbare Porträts %s" % [preset_missing])
	_check(preset_ids.size() == roster.size(), "Stammfiguren teilen kein Porträt (%d IDs für %d Figuren)" % [preset_ids.size(), roster.size()])
	var campaign: Array = load("res://scripts/meta/campaign_start_configuration.gd").new().call("_initial_roster")
	_check(String(campaign[0].portrait_id) == "char_portrait_049" and String(campaign[1].portrait_id) == "char_portrait_050", "neue Kampagne: Anja 049, Pilot 050")
	_check(String(anja.get("callsign", "")) == "RotWolf" and String(campaign[0].get("callsign", "")) == "RotWolf", "Anja Voss trägt den Rufnamen RotWolf (Nutzerwahl 06.12.2026)")

	var recruiter := {"unit_id": "recruiter", "skill_values": {"leadership": 0.6}, "communication_values": {"speech_quality": 0.6}}
	var used := {"char_portrait_049": true, "char_portrait_050": true}
	var seen := {}
	var duplicates: Array = []
	var new_recruits := 0
	var total := 0
	for batch in range(6):
		for offer: Dictionary in OFFERS.build_offers("verifier-%d" % batch, recruiter, used):
			var pid := String(Dictionary(offer.profile).portrait_id)
			total += 1
			if seen.has(pid):
				duplicates.append(pid)
			seen[pid] = true
			used[pid] = true
			if int(pid.right(3)) >= 51 and int(pid.right(3)) <= 60:
				new_recruits += 1
			if CATALOG.load_texture(pid, String(Dictionary(offer.profile).portrait_path)) == null:
				duplicates.append("unloadable:" + pid)
	_check(duplicates.is_empty(), "6 Angebotsrunden (%d Personen) ohne doppeltes oder fehlendes Porträt %s" % [total, duplicates])
	_check(new_recruits >= 8, "neue Rekrutenporträts 051-060 erscheinen in den Angeboten (%d)" % new_recruits)
	_check(not seen.has("char_portrait_049") and not seen.has("char_portrait_050"), "Anja- und Pilotenporträt erscheinen nicht bei Rekruten")
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
