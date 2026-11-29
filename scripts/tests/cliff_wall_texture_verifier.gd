extends SceneTree
## Paket K1 (Klippenwand-Textur): Regler im Shader, Profil setzt sie, Staerke 0 setzbar,
## keine zusaetzliche Textur (Review-Punkt 28: der Bodenshader liest schon 11 Texturen).
## Kopflos, rechnend. Shader-Uebersetzungsfehler zeigt die Ausgabe ("SHADER ERROR").

const PROFILE = preload("res://scripts/terrain/frontier_art_profile.gd")
const SHADER_PATH := "res://shaders/terrain/frontier_ground.gdshader"

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL " + label)
		print("FAIL ", label)


func _run() -> void:
	var shader := load(SHADER_PATH) as Shader
	check(shader != null, "Boden-Shader laedt")
	if shader != null:
		var names := {}
		var samplers := 0
		for entry in shader.get_shader_uniform_list():
			names[String(entry["name"])] = true
			if int(entry["type"]) == TYPE_OBJECT:
				samplers += 1
		check(names.has("cliff_texture_strength"), "Shader kennt cliff_texture_strength")
		check(names.has("cliff_tile_meters"), "Shader kennt cliff_tile_meters")
		check(samplers == 11, "Keine zusaetzliche Textur-Uniform: %d (erwartet 11)" % samplers)
		check(shader.code.contains("textureGrad(ground_tex_rock_canyon, cliff_uv_zy"), "Wandkachel nutzt vorhandene Kachel 04 (zy) mit eigenen Gradienten")
		check(shader.code.contains("textureGrad(ground_tex_rock_canyon, cliff_uv_xy"), "Wandkachel nutzt vorhandene Kachel 04 (xy) mit eigenen Gradienten")
		check(shader.code.contains("if (rock_strata && cliff_texture_strength > 0.0)"), "Staerke 0 lässt den Zweig aus")
	var profile = PROFILE.new()
	var rock = profile.material_for(Color("a56847"), true)
	var ground = profile.surface_material_for("ground")
	for material in [rock, ground]:
		var strength = material.get_shader_parameter("cliff_texture_strength")
		var meters = material.get_shader_parameter("cliff_tile_meters")
		check(strength != null and float(strength) > 0.0 and float(strength) <= 1.5, "Profil setzt cliff_texture_strength (%s)" % str(strength))
		check(meters != null and float(meters) >= 1.0 and float(meters) <= 8.0, "Profil setzt cliff_tile_meters (%s)" % str(meters))
	check(is_equal_approx(PROFILE.cliff_texture_strength(), PROFILE.CLIFF_TEXTURE_STRENGTH) or OS.get_environment("SB_CLIFF_TEX_OVERRIDE") != "", "Ohne Umgebungsvariable gilt das Profil")
	rock.set_shader_parameter("cliff_texture_strength", 0.0)
	check(is_zero_approx(float(rock.get_shader_parameter("cliff_texture_strength"))), "Staerke 0 ist setzbar")
	print("CLIFF_WALL_TEXTURE passed=%d failed=%d" % [checks - failures, failures])
	quit(1 if failures > 0 else 0)
