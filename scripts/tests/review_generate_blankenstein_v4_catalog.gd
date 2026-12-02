extends SceneTree
## Regenerates the candidate only; changing a published catalog requires migration.
const CATALOG=preload("res://scripts/mission/blankenstein_system_v4_catalog.gd")
func _init()->void:
 var legacy:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system.json"))
 var layout:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://docs/design/blankenstein_product_geometry_input_2026_12_02.json"))
 if not legacy is Dictionary or not layout is Dictionary:quit(1);return
 var result:Dictionary=CATALOG.build(legacy,layout)
 if not result.get("ok",false):printerr(result);quit(1);return
 var file:=FileAccess.open("res://data/singleplayer/star_system_v4.json",FileAccess.WRITE)
 if file==null:quit(1);return
 file.store_string(JSON.stringify(result.definition,"  ",true)+"\n")
 print("V4_GENERATED ",JSON.stringify(result.definition,"",true).sha256_text());quit(0)
