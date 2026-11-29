extends SceneTree
const MENU = preload("res://scenes/ui/main_menu.tscn")
const CATALOG = preload("res://scripts/assets/background_image_catalog.gd")
const IMAGE := "res://Assets/curated/main_menu/hauptmenue_vor_dem_aufbruch_20261129.png"
const IMAGE_SHA := "8efb4598089adfc215173d7059f75d3b6bd10eb124725849e67e6e0015615c50"
var passed := 0
var failed := 0
func _initialize() -> void:
 call_deferred("run")
func run() -> void:
 var menu = MENU.instantiate()
 var entry: Dictionary = CATALOG.get_entry("main_menu_shell")
 var shown_path: String = String(menu.call("get_background_path"))
 var rotation_item: Dictionary = {}
 for item in CATALOG.get_rotation("main_menu_shell"):
  if String(Dictionary(item).get("res_path", "")) == shown_path:
   rotation_item = Dictionary(item)
 check(not rotation_item.is_empty(), "Real main-menu API shows an image from the catalog rotation")
 check(String(entry.get("origin", "")) == "bjoern_2026_11_29_main_menu", "Hauptmenü-Bild ist als Björn-Quelle vom 29.11. gekennzeichnet")
 check(FileAccess.get_sha256(shown_path) == String(rotation_item.get("sha256", "x")), "Shown artwork bytes match the catalog hash")
 check(FileAccess.get_sha256(IMAGE) == IMAGE_SHA, "Original title artwork bytes are unchanged")
 var texture = ResourceLoader.load(shown_path) as Texture2D
 check(texture != null and texture.get_width() == int(rotation_item.get("width", 0)) and texture.get_height() == int(rotation_item.get("height", 0)), "Hauptmenü-Bild lädt mit den im Katalog eingetragenen Maßen (1672 x 941)")
 var routes: Dictionary = menu.call("get_route_snapshot")
 check(String(routes.get("singleplayer", "")) == "res://scenes/meta/meta_layer_test.tscn", "Singleplayer retains the real authoritative Meta route")
 check(menu.get_node_or_null("MenuRail/MenuMargin/MenuVBox/MenuButtons/SingleplayerButton") is Button, "Real Singleplayer callback/control remains")
 menu.free()
 print("MENU_RESTORE_RESULT %d passed, %d failed" % [passed, failed])
 if failed == 0: print("PLAYTEST_MENU_RESTORE_ALL_PASS")
 quit(1 if failed else 0)
func check(ok: bool, message: String) -> void:
 if ok:
  passed += 1
  print("PASS: ", message)
 else:
  failed += 1
  push_error("FAIL: " + message)
