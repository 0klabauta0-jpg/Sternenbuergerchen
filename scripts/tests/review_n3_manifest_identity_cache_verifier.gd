extends SceneTree
## N3: Unveraenderte Karten werden bei Lobbyaenderungen (Name, Team, Port) nicht neu
## gelesen/geparst. Wechsel von Karte oder Inhalt erzeugt den neuen Hash.
const MANIFEST = preload("res://scripts/multiplayer/multiplayer_map_manifest.gd")
const LOBBY_SCENE: PackedScene = preload("res://scenes/ui/multiplayer_lobby.tscn")
const MAP_A := "res://maps/Ground_Mission01_32x32.json"
const MAP_B := "res://maps/polisa_station.json"
const COPY := "user://n3_copy_map.json"
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	MANIFEST.clear_identity_cache()
	var base: int = MANIFEST.terrain_load_count
	var first: Dictionary = MANIFEST.build_manifest_for_map(MAP_A, "", "A")
	check(bool(first.valid) and MANIFEST.terrain_load_count == base + 1, "erste Erfassung laedt das Terrain genau einmal")
	for name in ["Al", "Ali", "Alic", "Alice"]:
		var m: Dictionary = MANIFEST.build_manifest_for_map(MAP_A, "", name)
		check(m.author == name and m.map_hash == first.map_hash and m.map_id == first.map_id, "Autor " + name + ": gleiche Kartenidentitaet")
	check(MANIFEST.terrain_load_count == base + 1, "mehrere Namenszeichen: null weitere Terrain-Ladevorgaenge")
	var second: Dictionary = MANIFEST.build_manifest_for_map(MAP_B, "", "Alice")
	check(MANIFEST.terrain_load_count == base + 2 and second.map_hash != first.map_hash, "Kartenwechsel: genau ein weiterer Ladevorgang, neuer Hash")
	MANIFEST.build_manifest_for_map(MAP_A, "", "Alice")
	check(MANIFEST.terrain_load_count == base + 2, "Rueckwechsel auf bekannte Karte: Cache")
	var fresh: Dictionary = MANIFEST.build_manifest_for_map(MAP_A, "", "Alice", true)
	check(MANIFEST.terrain_load_count == base + 3 and fresh.map_hash == first.map_hash, "force_fresh liest und hasht erneut (verbindliche Pruefung)")
	var carry: Dictionary = MANIFEST.check_local_map(first, [MAP_A])
	check(carry.state == "known" and MANIFEST.terrain_load_count == base + 4, "Clientabgleich hasht die lokale Datei frisch")
	# Inhaltlich veraenderte Kopie.
	var text: String = FileAccess.get_file_as_string(MAP_B)
	_write(COPY, text)
	var copy_a: Dictionary = MANIFEST.build_manifest_for_map(COPY, "", "x")
	OS.delay_msec(1100) # Aenderungszeit hat Sekundenaufloesung
	_write(COPY, text + "\n")
	var copy_b: Dictionary = MANIFEST.build_manifest_for_map(COPY, "", "x")
	check(copy_a.map_hash != copy_b.map_hash and copy_b.map_hash == FileAccess.get_file_as_string(COPY).sha256_text(), "veraenderte Testkopie: neuer Hash bei geaenderter Datei")
	_write(COPY, text + "\n\n")
	var copy_c: Dictionary = MANIFEST.build_manifest_for_map(COPY, "", "x", true)
	check(copy_c.map_hash != copy_b.map_hash, "force_fresh erkennt Inhaltsaenderung auch bei gleichem Zeitstempel")
	# Echte Lobby: Name, Team, Port.
	MANIFEST.clear_identity_cache()
	var lobby: Node = LOBBY_SCENE.instantiate()
	root.add_child(lobby)
	for _f in range(5): await process_frame
	var map_option: OptionButton = lobby.get("_map_option")
	var chosen := false
	for i in range(map_option.item_count):
		if String(map_option.get_item_metadata(i)) == MAP_A:
			map_option.select(i)
			chosen = true
	check(chosen, "Lobby bietet die Testkarte an")
	lobby.call("_on_lobby_setup_changed")
	var loads: int = MANIFEST.terrain_load_count
	check(loads > 0, "Lobby erfasst die Karte beim ersten Mal")
	var name_edit: LineEdit = lobby.get("_player_name_edit")
	for text_value in ["P", "Pl", "Pla", "Play", "Playe", "Player1"]:
		name_edit.text = text_value
		name_edit.text_changed.emit(text_value)
	var team: OptionButton = lobby.get("_player_team_option")
	if team != null and team.item_count > 1:
		team.select(1)
		team.item_selected.emit(1)
		team.select(0)
		team.item_selected.emit(0)
	var port: SpinBox = lobby.get("_host_port_spin")
	port.value = port.value + 1
	port.value_changed.emit(port.value)
	check(MANIFEST.terrain_load_count == loads, "Lobby: Name, Team und Port loesen null weitere Terrain-Ladevorgaenge aus")
	var snap: Dictionary = lobby.call("get_session_snapshot")
	check(String(Dictionary(snap.get("map_manifest", {})).get("map_hash", "")) == first.map_hash, "Sitzung haelt den Hash der gewaehlten Karte")
	for i in range(map_option.item_count):
		if String(map_option.get_item_metadata(i)) == MAP_B: map_option.select(i)
	map_option.item_selected.emit(map_option.selected)
	var snap2: Dictionary = lobby.call("get_session_snapshot")
	check(String(Dictionary(snap2.get("map_manifest", {})).get("map_hash", "")) == second.map_hash and MANIFEST.terrain_load_count == loads + 1, "Kartenwechsel in der Lobby: neuer Hash in der Sitzung, ein Ladevorgang")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(COPY))
	print("REVIEW_N3_MANIFEST_CACHE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
