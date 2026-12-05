extends "res://scripts/tests/air_cas_role_verifier.gd"
## Luftraum-Probe (A4-Luftraum): Der lokale Luftraum "atmosphere:<Ort>" kannte frueher nur Offsetzellen 0..511 x 0..255 (space_area_grid.gd).
## Die regionalen Karten (512x256, u. a. Satelliten-Karte) liegen aber um den Ursprung herum, ein grosser Teil mit negativem Offset.
## Teil 1: Kartenausdehnung und Anteil im Luftraum (Zahlen; Kartenordner per `-- --maps=<Ordner>` waehlbar, Vorgabe res://maps).
## Teil 2: Luftrollen an Orten der Satelliten-Karte (Pad im Positiven, Plateau Nr. 19, Satellit (-86,6), Wrack (111,-40)): Start von Hand,
##         Angriffsbefehl im Schweben, CAS-Kreisen mit Feuer, Ankunft im Kreisen. Erwartung: gleiches Ergebnis wie im Positiven.
## Ausgabe: LUFTRAUM_SATELLIT passed=N failed=M
const AREA = preload("res://scripts/core/space_area_grid.gd")
const MAPS := [
	"satellite_crash_site.json", "trade_outpost.json", "fortified_outpost.json", "windbruch_outpost.json",
	"Ground_Mission02_128x128.json", "station_outpost_192x192.json", "homebase_frontier_exploration.json", "schaukasten_gelaende.json",
]
## Landezone-Zelle (Zelle, nicht Offset) und Kennung. (7,11) ist das Bodenfeld am frueheren Landemarker; seit 05.12.2026 liegt der
## Marker spawn_alpha am Landefeld 01. Diese Stelle liest _teil2 zusaetzlich aus der Karte (Eintrag "Landefeld laut Marker").
const SITES := [
	{"id":"Kontrolle (10,10)", "lz":Vector2i(10, 10)},
	{"id":"Boden am frueheren Marker (7,11)", "lz":Vector2i(7, 11)},
	{"id":"Plateau 19 (-32,22)", "lz":Vector2i(-32, 22)},
	{"id":"Satellit (-86,6)", "lz":Vector2i(-86, 6)},
	{"id":"Wrack (111,-40)", "lz":Vector2i(111, -40)},
]


func _initialize() -> void:
	_teil1()
	_teil2()
	print("LUFTRAUM_SATELLIT passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)


func _teil1() -> void:
	var dir := "res://maps"
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with("--maps="): dir = String(arg).substr(7)
	var area := {"coordinate_frame":"local", "space_area_id":"atmosphere:probe"}
	for name: String in MAPS:
		var f := FileAccess.open(dir + "/" + name, FileAccess.READ)
		if f == null:
			print("INFO %s: nicht gefunden in %s" % [name, dir]); continue
		var d: Variant = JSON.parse_string(f.get_as_text())
		if typeof(d) != TYPE_DICTIONARY: continue
		var omn := Vector2i(1 << 30, 1 << 30); var omx := Vector2i(-(1 << 30), -(1 << 30))
		var inside := 0; var total := 0
		for t in Array(d.get("tiles", [])):
			var gp: Variant = t.get("grid_position", t)
			var c := Vector2i(int(gp.get("x", 0)), int(gp.get("y", 0)))
			total += 1
			var o := GRID.to_offset(c)
			omn = Vector2i(mini(omn.x, o.x), mini(omn.y, o.y)); omx = Vector2i(maxi(omx.x, o.x), maxi(omx.y, o.y))
			if AREA.contains(c, area): inside += 1
		print("INFO %s Felder=%d Offset x %d..%d y %d..%d im Luftraum=%d ausserhalb=%d (%.0f %%)" % [name, total, omn.x, omx.x, omn.y, omx.y, inside, total - inside, 100.0 * float(total - inside) / maxf(float(total), 1.0)])
		if name == "satellite_crash_site.json":
			_check(inside == total, "Teil 1: jedes Feld der Satelliten-Karte liegt im lokalen Luftraum (%d von %d)" % [inside, total])
		if name == "Ground_Mission02_128x128.json":
			_check(inside == total, "Teil 1: Kontrolle GM02 liegt vollstaendig im Luftraum")
	var strategic := {"coordinate_frame":"strategic", "space_area_id":""}
	_check(not AREA.contains(Vector2i(-300, 0), strategic) and not AREA.contains(Vector2i(0, 600), strategic), "Teil 1: das strategische Raster bleibt begrenzt")
	_check(AREA.contains(Vector2i(-200, -100), area) and not AREA.contains(Vector2i(5000, 0), area) and not AREA.contains(Vector2i(0, -5000), area), "Teil 1: der Luftraum hat weiterhin eine aeussere Schranke")
	var orbit :={"coordinate_frame":"local", "space_area_id":"orbit_approach:probe"}
	_check(not AREA.contains(Vector2i(-300, 0), orbit) and not AREA.contains(Vector2i(0, 300), orbit) and AREA.contains(Vector2i(100, 100), orbit), "Teil 1: die Bahn-Anflugkarte bleibt 512x256 ab Offset 0")


func _teil2() -> void:
	var sites: Array = SITES.duplicate()
	sites.insert(2, _marker_site())
	for site: Dictionary in sites:
		var lz: Vector2i = site.lz
		var shift: Vector2i = lz - Vector2i(10, 10)
		var tag := "[%s Offset %s] " % [site.id, str(GRID.to_offset(lz))]
		print("--- Teil 2 ", tag)
		# a) Start von Hand
		var env: Dictionary = _build({"foe":lz + Vector2i(3, 0)}, ["foe"], {}, "cutlass", shift)
		var takeoff: Dictionary = env.mission_root.request_air_support_takeoff("ship")
		_check(bool(takeoff.get("ok", false)), tag + "Start von Hand: " + str(takeoff))
		if bool(takeoff.get("ok", false)):
			env.transport.parked["ship"] = false
			# b) Angriffsbefehl im Schweben (Luftschlag auf ein Bodenziel) wie Fall 13
			var ordered: Dictionary = env.mission_root.request_air_support_attack_order({"craft_id":"ship", "target_unit_id":"foe", "request_id":"lr:atk"})
			_check(bool(ordered.get("ok", false)), tag + "Angriffsbefehl auf das Bodenziel: " + str(ordered))
			_tick(env, 20.0)
			_check(env.shots.size() >= 1, tag + "Schuss im Schweben faellt (%d)" % env.shots.size())
		env.flow.free()
		# c) Kreisen mit CAS
		var env2: Dictionary = _build({"foe":lz + Vector2i(3, 0)}, ["foe"], {}, "cutlass", shift)
		var circle: Dictionary = env2.mission_root.request_air_support_circle({"craft_id":"ship", "center_hex":lz, "role":"cas", "request_id":"lr:cas"})
		_check(bool(circle.get("ok", false)), tag + "CAS-Kreisen angenommen: " + str(circle))
		if bool(circle.get("ok", false)):
			_tick(env2, 20.0)
			_check(String(_sortie(env2).get("role_target_id", "")) == "foe" and env2.shots.size() >= 1, tag + "CAS waehlt das Ziel und schiesst (Ziel '%s', Schuesse %d)" % [_target(env2), env2.shots.size()])
		env2.flow.free()
		# d) Ankunft im Kreisen ueber der Landezone
		var env3: Dictionary = _build({}, [], {}, "cutlass", shift)
		var pos: Vector2 = env3.transport.landed_position["ship"]
		var arrival: Dictionary = env3.mission_root.request_air_support_arrival("ship", pos)
		_check(bool(arrival.get("ok", false)), tag + "Ankunft im Kreisen: " + str(arrival))
		env3.flow.free()


## Landefeld laut Marker spawn_alpha der Satelliten-Karte (aus der Karte gelesen, nicht fest eingetragen).
func _marker_site() -> Dictionary:
	var map = TERRAIN_MAP.load_from_file("res://maps/satellite_crash_site.json")
	var registry: Node = TERRAIN.new()
	var size: Dictionary = map.get_tile_size()
	registry.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
	var cell: Vector2i = registry.world_to_grid(map.get_marker_position("spawn_alpha"))
	registry.free()
	return {"id":"Landefeld laut Marker %s" % str(cell), "lz":cell}
