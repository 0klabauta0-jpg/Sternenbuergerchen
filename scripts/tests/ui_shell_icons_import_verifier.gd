extends SceneTree
## UI-Icons im Build (06.12.2026): Jede SVG unter Assets/curated/ui_icons/ hat ihre .import-Datei,
## und UiShellIcons.get_icon liefert für jede eine Textur. Ohne .import in git fehlen die Zeichen in der exe.

const DIR := "res://Assets/curated/ui_icons/"

var _passed := 0
var _failed := 0


func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", text)
	else:
		_failed += 1
		print("FAIL: ", text)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ids: Array[String] = []
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".svg"):
			ids.append(file.get_basename())
	ids.sort()
	_check(ids.size() >= 65, "Bestand: %d SVG-Zeichen gefunden (mindestens 65)" % ids.size())
	var missing_import: PackedStringArray = []
	var missing_texture: PackedStringArray = []
	for id in ids:
		if not FileAccess.file_exists(DIR + id + ".svg.import"):
			missing_import.append(id)
		if UiShellIcons.get_icon(id) == null:
			missing_texture.append(id)
	_check(missing_import.is_empty(), "jede SVG hat ihre .import-Datei (fehlend: %s)" % ", ".join(missing_import))
	_check(missing_texture.is_empty(), "UiShellIcons.get_icon liefert für alle %d Zeichen eine Textur (null: %s)" % [ids.size(), ", ".join(missing_texture)])
	var listed_missing: PackedStringArray = []
	for id in UiShellIcons.all_ids():
		if not ids.has(id):
			listed_missing.append(id)
	_check(listed_missing.is_empty(), "alle in UiShellIcons gelisteten Kennungen haben eine Datei (fehlend: %s)" % ", ".join(listed_missing))
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
