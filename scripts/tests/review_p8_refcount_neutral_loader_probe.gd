extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const DIR = "res://Assets/curated/felsen_20261129/"
const FILES = ["felsturm_01.glb","felsturm_02.glb","brockenfeld_01.glb","brocken_gross_01.glb","felsbogen_01.glb","tafelberg_01.glb","felsmassiv_01.glb"]
func _init() -> void: call_deferred("run")
func run() -> void:
 if not GUARD.verdict_from_environment().get("ok",false): quit(2); return
 var scenes := []
 for name in FILES:
  var path: String = DIR + name
  if ResourceLoader.load_threaded_request(path) != OK: print("NEUTRAL_FAIL request ",path); quit(1); return
  var scene = ResourceLoader.load_threaded_get(path)
  if scene == null: print("NEUTRAL_FAIL get ",path); quit(1); return
  scenes.append(scene)
 print("NEUTRAL_LOAD ",scenes.size())
 scenes.clear()
 await process_frame
 quit()
