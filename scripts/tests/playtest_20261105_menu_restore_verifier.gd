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
 check(String(menu.call("get_background_path")) == IMAGE, "Real main-menu API restores the user-selected original artwork")
 check(String(entry.get("origin", "")) == "bjoern_2026_11_29_main_menu", "Hauptmenü-Bild ist als Björn-Quelle vom 29.11. gekennzeichnet")
 check(FileAccess.get_sha256(IMAGE) == IMAGE_SHA, "Original title artwork bytes are unchanged")
 check(String(entry.get("sha256", "")) == IMAGE_SHA, "Active catalog pins the exact original image")
 var texture = ResourceLoader.load(IMAGE) as Texture2D
 check(texture != null and texture.get_width() == 1672 and texture.get_height() == 941, "Hauptmenü-Bild ist in den echten Maßen 1672 x 941 ladbar")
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
