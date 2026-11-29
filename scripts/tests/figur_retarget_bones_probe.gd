extends SceneTree
# Mess-Skript (kopflos): listet Knochen, Hoehe und Animationen der drei Testfigur-GLBs.
# Start: godot_console.exe --headless --path . -s scripts/tests/figur_retarget_bones_probe.gd
# Optional: SB_PROBE_RAW=1 liest die GLB-Rohdaten (ohne Import-Umbenennung) per GLTFDocument.

const PATHS := [
	"res://art/figuren_test_20261128/soldat_test_01.glb",
	"res://art/figuren_test_20261128/animationen/UAL1.glb",
	"res://art/figuren_test_20261128/animationen/UAL2.glb",
]
const VERGLEICH := [
	"res://Assets/used/npc/animated_characters/models/characterMedium.fbx",
	"res://Assets/curated/frontier_illustrated_20261101/citizens_pass02/mechanic.glb",
	"res://Assets/used/npc/animated_characters/animations/walk.fbx",
]


func _init() -> void:
	var raw := OS.get_environment("SB_PROBE_RAW") == "1"
	var liste: Array = PATHS.duplicate()
	if OS.get_environment("SB_PROBE_VERGLEICH") == "1":
		liste = VERGLEICH.duplicate()
	# SB_PROBE_PATHS="res://a.glb,res://b.glb": eigene Liste (z. B. die vier Ruestungs-Soldaten, Paket Figuren-Umstellung).
	var eigene := OS.get_environment("SB_PROBE_PATHS").strip_edges()
	if not eigene.is_empty():
		liste = Array(eigene.split(",", false))
	for path in liste:
		var root: Node = _load_raw(path) if raw else _load_imported(path)
		print("=== %s (%s) ===" % [path, "RAW" if raw else "IMPORT"])
		if root == null:
			print("LOAD_FAIL")
			continue
		var skeletons: Array = root.find_children("*", "Skeleton3D", true, false)
		for sk in skeletons:
			var s: Skeleton3D = sk
			print("SKELETON path=%s bones=%d" % [root.get_path_to(s), s.get_bone_count()])
			for i in s.get_bone_count():
				print("  BONE %d %s parent=%d rest_origin=%s" % [i, s.get_bone_name(i), s.get_bone_parent(i), str(s.get_bone_rest(i).origin)])
		var players: Array = root.find_children("*", "AnimationPlayer", true, false)
		for pl in players:
			var p: AnimationPlayer = pl
			print("ANIMPLAYER %s libs=%s" % [root.get_path_to(p), str(p.get_animation_library_list())])
			for lib_name in p.get_animation_library_list():
				var lib: AnimationLibrary = p.get_animation_library(lib_name)
				print("  LIB '%s' clips=%d" % [lib_name, lib.get_animation_list().size()])
				if OS.get_environment("SB_PROBE_CLIPS") == "1":
					for cn in lib.get_animation_list():
						var a: Animation = lib.get_animation(cn)
						print("    CLIP %s len=%.2f tracks=%d loop=%d" % [cn, a.length, a.get_track_count(), a.loop_mode])
		var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
		var aabb := AABB()
		var first := true
		for m in meshes:
			var mi: MeshInstance3D = m
			var b: AABB = mi.global_transform * mi.get_aabb()
			aabb = b if first else aabb.merge(b)
			first = false
		print("AABB %s" % str(aabb))
		root.free()
	quit()


func _load_imported(path: String) -> Node:
	var ps: PackedScene = load(path)
	if ps == null:
		return null
	return ps.instantiate()


func _load_raw(path: String) -> Node:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(path), state)
	if err != OK:
		return null
	return doc.generate_scene(state)
