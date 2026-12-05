extends SceneTree
## Review 04.12., Mehrspieler: MP1 (Hostname loest keine Kartenpruefung aus), MP2 (Kandidaten mit fremder Kartenkennung
## werden nicht gehasht, Negativergebnis gemerkt), MP6 (frisch geschriebene Datei wird nicht aus dem Sekunden-Cache bedient).
## Task: docs/tasks/MEHRSPIELER_MP_C1_2026_12_05.md
const SESSION = preload("res://scripts/multiplayer/multiplayer_session.gd")
const MANIFEST = preload("res://scripts/multiplayer/multiplayer_map_manifest.gd")
const GM := "res://maps/Ground_Mission01_32x32.json"
const SAT := "res://maps/satellite_crash_site.json"
const COPY := "user://mp6_same_second_copy.json"
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	# MP1: Der Host tippt seinen Namen; das Angebot aendert sich nur im Feld author.
	MANIFEST.clear_identity_cache()
	var session := SESSION.new()
	root.add_child(session)
	session.set_lobby_player_setup({"map_path": GM})
	var offer: Dictionary = MANIFEST.build_manifest_for_map(GM, "", "H", true)
	session.call("_apply_incoming_host_map_manifest", offer)
	_check(String(Dictionary(session.get_session_snapshot().map_transfer).get("state", "")) == "known", "MP1 Ausgangslage: Karte bekannt")
	var reads: int = MANIFEST.file_read_count
	for name in ["Ho", "Hos", "Host", "Host1"]:
		var renamed := offer.duplicate(true)
		renamed.author = name
		session.call("_apply_incoming_host_map_manifest", renamed)
	_check(MANIFEST.file_read_count == reads, "MP1 Namensaenderung des Hosts liest die Karte nicht erneut")
	var snap: Dictionary = session.get_session_snapshot()
	_check(String(Dictionary(snap.map_transfer).get("state", "")) == "known" and bool(Dictionary(snap.map_transfer).get("can_start_client", false)), "MP1 Karte bleibt bekannt und startbar")
	var last := offer.duplicate(true)
	last.author = "Host1"
	_check(not bool(session.call("_is_stale_client_map_manifest", last)), "MP1 neues Angebot gilt als aktuell (Autor uebernommen)")
	var changed := offer.duplicate(true)
	changed.map_hash = "b".repeat(64)
	session.call("_apply_incoming_host_map_manifest", changed)
	_check(not bool(Dictionary(session.get_session_snapshot().map_transfer).get("can_start_client", false)), "MP1 geaenderter Hash wird weiter geprueft und gesperrt")
	session.free()

	# MP2: Kandidat mit fremder Kennung wird nicht frisch gehasht; Negativergebnis bleibt gemerkt.
	MANIFEST.clear_identity_cache()
	MANIFEST.build_manifest_for_map(SAT)
	var gm_offer: Dictionary = MANIFEST.build_manifest_for_map(GM, "", "", true)
	var loads: int = MANIFEST.terrain_load_count
	var known: Dictionary = MANIFEST.check_local_map(gm_offer, [SAT, GM])
	_check(String(known.get("state", "")) == "known" and String(known.get("local_path", "")) == GM, "MP2 passende Karte wird erkannt")
	_check(MANIFEST.terrain_load_count == loads + 1, "MP2 nur der Kandidat mit gleicher Kennung wird frisch gehasht (%d)" % (MANIFEST.terrain_load_count - loads))
	var other := gm_offer.duplicate(true)
	other.map_hash = "c".repeat(64)
	var first: Dictionary = MANIFEST.check_local_map(other, [SAT, GM])
	var after_first: int = MANIFEST.terrain_load_count
	var second: Dictionary = MANIFEST.check_local_map(other, [SAT, GM])
	_check(String(first.get("state", "")) == "hash_mismatch" and String(second.get("state", "")) == "hash_mismatch", "MP2 abweichende Version bleibt hash_mismatch")
	_check(MANIFEST.terrain_load_count == after_first, "MP2 zweiter Abgleich derselben Abweichung liest nichts erneut")
	var again: Dictionary = MANIFEST.check_local_map(gm_offer, [GM])
	_check(String(again.get("state", "")) == "known", "MP2 Negativergebnis gilt nur fuer den abweichenden Hash")

	# MP6: Zwei Schreibvorgaenge gleicher Groesse in derselben Sekunde.
	var text: String = FileAccess.get_file_as_string(GM)
	# Ein Leerraumzeichen gegen ein anderes tauschen: gleiche Byte-Laenge, gueltiges JSON, anderer Hash.
	var ws: int = text.find(",")
	var swapped: String = text.substr(0, ws + 1) + " " + text.substr(ws + 1)
	text = text.substr(0, ws + 1) + "\n" + text.substr(ws + 1)
	while fmod(Time.get_unix_time_from_system(), 1.0) > 0.3:
		OS.delay_msec(20)
	_write(COPY, text)
	var hash_a: String = String(MANIFEST.build_manifest_for_map(COPY).get("map_hash", ""))
	_write(COPY, swapped)
	var same_second: bool = FileAccess.get_size(COPY) == text.to_utf8_buffer().size()
	var hash_b: String = String(MANIFEST.build_manifest_for_map(COPY).get("map_hash", ""))
	_check(same_second and hash_a != swapped.sha256_text(), "MP6 Testaufbau: gleiche Groesse, anderer Inhalt")
	_check(hash_b == swapped.sha256_text(), "MP6 zweites Speichern in derselben Sekunde liefert den neuen Hash")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(COPY))

	print("=== MP_MAP_IDENTITY_20261205: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)

func _write(path: String, value: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(value)
	file.close()
