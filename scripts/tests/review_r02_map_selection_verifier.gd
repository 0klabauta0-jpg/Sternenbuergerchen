extends SceneTree

const SESSION = preload("res://scripts/multiplayer/multiplayer_session.gd")
const WORLD = preload("res://scripts/multiplayer/multiplayer_world_runtime.gd")
const MAPS = preload("res://scripts/mission/productive_ground_maps.gd")
const MANIFEST = preload("res://scripts/multiplayer/multiplayer_map_manifest.gd")
const GM := "res://maps/Ground_Mission01_32x32.json"
const SAT := "res://maps/satellite_crash_site.json"
const EXTRA := "res://maps/editor_e4_testkarte.json"
const COLLISION := "res://maps/Ground_Mission02_128x128_legacy_theme_fixture.json"
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	for pair in [[SAT, GM], [GM, SAT]]:
		var offered: String = pair[0]
		var selected: String = pair[1]
		var session := SESSION.new()
		root.add_child(session)
		session.set_lobby_player_setup({"map_path": selected})
		var manifest: Dictionary = MANIFEST.build_manifest_for_map(offered, "", "Host", true)
		session.call("_apply_incoming_host_map_manifest", manifest)
		var transfer: Dictionary = session.get_session_snapshot().map_transfer
		_check(transfer.get("state") == "known" and transfer.get("local_path") == offered and transfer.get("can_start_client", false), "Abweichende Vorauswahl erkennt angebotene lokale Karte " + offered.get_file())
		var reads: int = MANIFEST.file_read_count
		var loads: int = MANIFEST.terrain_load_count
		session.call("_apply_incoming_host_map_manifest", manifest)
		_check(MANIFEST.file_read_count == reads and MANIFEST.terrain_load_count == loads, "Gleiches Angebot liest nicht erneut " + offered.get_file())
		var wrong := manifest.duplicate(true)
		wrong.map_hash = "a".repeat(64)
		session.call("_apply_incoming_host_map_manifest", wrong)
		_check(not bool(Dictionary(session.get_session_snapshot().map_transfer).get("can_start_client", false)), "Falscher Hash bleibt gesperrt " + offered.get_file())
		var bad_reads: int = MANIFEST.file_read_count
		var bad_loads: int = MANIFEST.terrain_load_count
		session.call("_apply_incoming_host_map_manifest", wrong)
		_check(MANIFEST.file_read_count == bad_reads and MANIFEST.terrain_load_count == bad_loads, "Gleiches falsches Angebot loest keine erneute Vollpruefung aus")
		var absent := manifest.duplicate(true)
		absent.map_id = "nicht_installierte_karte"
		session.call("_apply_incoming_host_map_manifest", absent)
		_check(not bool(Dictionary(session.get_session_snapshot().map_transfer).get("can_start_client", false)), "Nicht installierte Identitaet bleibt gesperrt " + offered.get_file())
		session.free()
	var extra_session := SESSION.new()
	root.add_child(extra_session)
	extra_session.set_lobby_player_setup({"map_path":GM})
	var extra_manifest: Dictionary = MANIFEST.build_manifest_for_map(EXTRA, "", "Host", true)
	var extra_before: int = MAPS.additional_map_read_count
	extra_session.call("_apply_incoming_host_map_manifest", extra_manifest)
	var extra_transfer: Dictionary = extra_session.get_session_snapshot().map_transfer
	_check(extra_transfer.get("state") == "known" and extra_transfer.get("local_path") == EXTRA and extra_transfer.get("can_start_client", false), "Installierte Zusatzkarte bei anderer Vorauswahl erkannt")
	_check(MAPS.additional_map_read_count == extra_before + 1, "Bekannter lokaler Dateiname oeffnet nur die passende Zusatzkarte")
	var extra_reads: int = MAPS.additional_map_read_count
	extra_session.call("_apply_incoming_host_map_manifest", extra_manifest)
	_check(MAPS.additional_map_read_count == extra_reads, "Unveraendertes Zusatzkartenangebot startet keinen neuen Scan")
	var collision: Dictionary = MANIFEST.build_manifest_for_map(COLLISION, "", "Host", true)
	var product: Dictionary = MANIFEST.build_manifest_for_map("res://maps/Ground_Mission02_128x128.json", "", "Host", true)
	_check(collision.map_id == product.map_id and collision.map_hash != product.map_hash, "Fixture: gleiche Karten-ID und unterschiedliche Inhalte")
	extra_session.call("_apply_incoming_host_map_manifest", collision)
	var collision_transfer: Dictionary = extra_session.get_session_snapshot().map_transfer
	_check(collision_transfer.get("state") == "known" and collision_transfer.get("local_path") == COLLISION, "ID-Kollision anhand frischem Hash der Zusatzkarte aufgeloest")
	var collision_reads: int = MAPS.additional_map_read_count
	extra_session.call("_apply_incoming_host_map_manifest", collision)
	_check(MAPS.additional_map_read_count == collision_reads, "Unveraenderte ID-Kollision startet keinen neuen Scan")
	extra_session.free()
	var host := Node.new()
	root.add_child(host)
	var world := WORLD.new()
	host.add_child(world)
	var session := SESSION.new()
	host.add_child(session)
	var before_reads: int = MAPS.additional_map_read_count
	world.configure(session, host)
	_check(world.get("_known_map_paths") == MAPS.PLAYABLE, "Startindex enthaelt nur explizite Spielkarten ohne Zusatzkartensuche")
	_check(MAPS.additional_map_read_count == before_reads, "Startindex oeffnet keine zusaetzlichen Karten-JSONs")
	world.configure(session, host)
	_check(MAPS.additional_map_read_count == before_reads, "Wiederholte Konfiguration oeffnet keine zusaetzlichen Karten-JSONs")
	_check(MAPS.is_additional_playable_path("res://maps/editor_e4_testkarte.json"), "Kompatible Zusatzkarte ist auf ausdrueckliche Anforderung erreichbar")
	_check(MAPS.additional_map_read_count == before_reads + 1, "Nur die explizit angeforderte Zusatzkarte wird geoeffnet")
	_check(not MAPS.is_additional_playable_path("res://maps/../project.godot"), "Zusatzkartensuche nimmt keine Pfade ausserhalb des Kartenordners")
	_check(MAPS.additional_map_read_count == before_reads + 1, "Ungueltiger Pfad oeffnet keine zusaetzliche Karte")
	host.free()
	print("REVIEW_R02_MAP_SELECTION passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
