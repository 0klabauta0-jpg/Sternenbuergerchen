extends SceneTree
## Speichert das Panzerplatte-Theme (UiKit.build_theme) als Assets/curated/ui_kit/panzerplatte/panzerplatte_theme.tres.
## Aufruf aus dem Projektstamm, nachdem die SVGs importiert sind:
##   godot --headless --path . -s res://scripts/tools/build_ui_kit_theme.gd
## Danach den Verifier ui_kit_panzerplatte_verifier.gd laufen lassen.

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var kit: GDScript = load("res://scripts/ui/kit/ui_kit.gd")
	var theme: Theme = kit.call("build_theme")
	var path: String = String(kit.get("THEME_PATH"))
	var error: int = ResourceSaver.save(theme, path)
	print("UI-Kit-Theme gespeichert: ", path, " Fehler=", error)
	quit(0 if error == OK else 1)
