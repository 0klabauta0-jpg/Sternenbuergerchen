extends SceneTree
## Grafik S1 (28.11.2026): Staub fuer die Tripo-Modelle. Kopflos, rechnend (kein Fenster, kein Bild).
## Geprueft: Shader laedt (spatial, Emission nicht vom Staub beruehrt), Helfer ersetzt Material auf einem Test-Netz mit
## Albedo-Textur, durchsichtige Flaeche und Flaeche ohne Textur bleiben, Emission (Farbe + Textur + Energie) und
## ORM/Normal werden uebernommen, Cache liefert dasselbe Material fuer zwei Instanzen, enabled:false ersetzt nichts,
## Bodenhoehe aus dem Modell, Daten (dust-Block, Staerken, Zuordnung der Requisiten), Meter-Umrechnung gegen die Spielfigur,
## echte GLBs der Requisiten.
## Abschlusszeile: FRONTIER_MODEL_DUST passed=%d failed=%d
const DUST: GDScript = preload("res://scripts/terrain/frontier_model_dust.gd")
const PROFILE: GDScript = preload("res://scripts/terrain/frontier_art_profile.gd")
const VIEW: GDScript = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const SHADER_PATH := "res://shaders/terrain/frontier_model_dust.gdshader"
const FIELD_SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
const STRUCT_JSON := "res://data/visual/structure_model_overrides.json"
const OUTPOST_JSON := "res://data/visual/outpost_structure_models.json"
const MAPPING_JSON := "res://data/terrain_3d_asset_mapping.json"
const PROPS := [
	"frachtcontainer_20261128/frachtcontainer_01", "paket01_requisiten_20261128/fass_01", "paket01_requisiten_20261128/kistenstapel_01",
	"paket01_requisiten_20261128/flutlichtmast_01", "paket01_requisiten_20261128/funkmast_01", "paket01_requisiten_20261128/drucktank_01",
	"paket01_requisiten_20261128/barriere_01", "paket01_requisiten_20261128/schrotthaufen_01", "paket01_requisiten_20261128/generator_01",
]
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("PASS: " if ok else "FAIL: ", label)


func _texture(color: Color) -> ImageTexture:
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


func _box_arrays() -> Array:
	return BoxMesh.new().get_mesh_arrays()


func _json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return Dictionary(parsed) if parsed is Dictionary else {}


func _opts() -> Dictionary:
	return {"dust_color": Color(0.7, 0.45, 0.3), "units_per_meter": 0.2908, "foot_strength": 1.0, "top_strength": 1.0, "foot_height_m": 0.6, "dust_strength": 1.0, "brightness": 1.0}


func _run() -> void:
	DUST.clear_cache()
	var env_override: String = OS.get_environment("SB_DUST_OVERRIDE")
	# ---- Shader ----
	var shader := load(SHADER_PATH) as Shader
	check(shader != null and shader.get_mode() == Shader.MODE_SPATIAL, "Shader laedt, shader_type spatial")
	var code: String = shader.code if shader != null else ""
	check(code.contains("MODEL_MATRIX") and code.contains("ground_base_model") and code.contains("units_per_meter"), "Shader liest Modellmatrix (Bodenhoehe) und Meter-Umrechnung")
	var emission_lines := 0
	var emission_dust := 0
	for line in code.split("\n"):
		var stripped: String = String(line).strip_edges()
		if stripped.begins_with("//"):
			continue
		if stripped.contains("EMISSION"):
			emission_lines += 1
			if stripped.contains("dust"):
				emission_dust += 1
	check(emission_lines >= 1 and emission_dust == 0, "Emission im Shader gesetzt (%d Zeilen), kein Staub darin (%d)" % [emission_lines, emission_dust])
	check(code.contains("ALBEDO = mix(") and code.contains("ROUGHNESS = clamp(mix(rough, 0.95, dust)") and code.contains("METALLIC = clamp(mix(metal, 0.0, dust)"), "Staub mischt Albedo, Rauheit -> 0,95, Metall -> 0")
	# ---- Testmaterialien ----
	var albedo := _texture(Color(0.5, 0.6, 0.7))
	var normal := _texture(Color(0.5, 0.5, 1.0))
	var orm := _texture(Color(1.0, 0.5, 0.0))
	var glow := _texture(Color(1.0, 0.9, 0.5))
	var opaque := StandardMaterial3D.new()
	opaque.albedo_texture = albedo
	opaque.albedo_color = Color(0.9, 0.8, 0.7)
	opaque.normal_enabled = true
	opaque.normal_texture = normal
	opaque.normal_scale = 1.3
	opaque.roughness_texture = orm
	opaque.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	opaque.metallic_texture = orm
	opaque.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	opaque.roughness = 0.9
	opaque.metallic = 0.8
	opaque.emission_enabled = true
	opaque.emission = Color(1.0, 0.7, 0.2)
	opaque.emission_energy_multiplier = 2.5
	opaque.emission_texture = glow
	var glass := StandardMaterial3D.new()
	glass.albedo_texture = albedo
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(0.4, 0.4, 0.4)
	var mesh := ArrayMesh.new()
	for material in [opaque, glass, plain]:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _box_arrays())
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	var model := Node3D.new()
	var inst_a := MeshInstance3D.new()
	inst_a.mesh = mesh
	inst_a.position = Vector3(0.0, 3.0, 0.0)
	inst_a.scale = Vector3.ONE * 2.0
	model.add_child(inst_a)
	var inst_b := MeshInstance3D.new()
	inst_b.mesh = mesh
	inst_b.position = Vector3(0.0, 3.0, 0.0)
	inst_b.scale = Vector3.ONE * 2.0
	model.add_child(inst_b)
	root.add_child(model)
	var result: Dictionary = DUST.apply_to_model(model, _opts())
	check(int(result["replaced"]) == 2 and int(result["skipped"]) == 4, "zwei Netze x (1 ersetzt, 2 unveraendert): ersetzt %d, unveraendert %d" % [int(result["replaced"]), int(result["skipped"])])
	var dust_a := inst_a.get_surface_override_material(0) as ShaderMaterial
	check(dust_a != null and dust_a.shader == shader and DUST.is_dust_material(dust_a), "Flaeche mit Albedo-Textur traegt das Staub-Material")
	check(inst_a.get_surface_override_material(1) == null, "durchsichtige Flaeche bleibt unveraendert")
	check(inst_a.get_surface_override_material(2) == null, "Material ohne Albedo-Textur bleibt unveraendert")
	if dust_a != null:
		check(dust_a.get_shader_parameter("albedo_tex") == albedo and Color(dust_a.get_shader_parameter("albedo_color")).is_equal_approx(opaque.albedo_color), "Albedo-Textur und Grundfarbe uebernommen")
		check(bool(dust_a.get_shader_parameter("use_normal")) and dust_a.get_shader_parameter("normal_tex") == normal and is_equal_approx(float(dust_a.get_shader_parameter("normal_scale")), 1.3), "Normal-Textur und Staerke uebernommen")
		check(bool(dust_a.get_shader_parameter("use_orm")) and dust_a.get_shader_parameter("orm_tex") == orm and bool(dust_a.get_shader_parameter("use_rough_tex")) and bool(dust_a.get_shader_parameter("use_metal_tex")), "ORM-Textur uebernommen (Rauheit, Metall)")
		check(Vector4(dust_a.get_shader_parameter("roughness_mask")) == Vector4(0, 1, 0, 0) and Vector4(dust_a.get_shader_parameter("metallic_mask")) == Vector4(0, 0, 1, 0), "Kanaele Gruen = Rauheit, Blau = Metall")
		check(is_equal_approx(float(dust_a.get_shader_parameter("roughness_value")), 0.9) and is_equal_approx(float(dust_a.get_shader_parameter("metallic_value")), 0.8), "Rauheits- und Metallwerte uebernommen")
		check(bool(dust_a.get_shader_parameter("use_emission")) and Color(dust_a.get_shader_parameter("emission_color")).is_equal_approx(opaque.emission) and is_equal_approx(float(dust_a.get_shader_parameter("emission_energy")), 2.5), "Emission (Farbe + Energie) uebernommen")
		check(bool(dust_a.get_shader_parameter("use_emission_tex")) and dust_a.get_shader_parameter("emission_tex") == glow, "Emissions-Textur uebernommen")
		check(is_equal_approx(float(dust_a.get_shader_parameter("units_per_meter")), 0.2908) and is_equal_approx(float(dust_a.get_shader_parameter("foot_height_m")), 0.6), "Meter-Umrechnung und Fusshoehe gesetzt")
		# Bodenhoehe: Netz y 3, Skala 2, Box -0,5..0,5 -> tiefster Punkt y 2 -> im Netzraum -0,5
		check(is_equal_approx(float(dust_a.get_shader_parameter("ground_base_model")), -0.5), "Bodenhoehe aus der tiefsten Stelle des Modells: %.3f (erwartet -0,5)" % float(dust_a.get_shader_parameter("ground_base_model")))
	check(inst_b.get_surface_override_material(0) == inst_a.get_surface_override_material(0), "Cache: zwei Instanzen teilen EIN Material")
	check(DUST.created_count() == 1, "genau ein Material erzeugt (%d)" % DUST.created_count())
	# Helligkeit als Uniform
	var bright_opts := _opts()
	bright_opts["brightness"] = 0.9
	var model2 := Node3D.new()
	var inst_c := MeshInstance3D.new()
	inst_c.mesh = mesh
	model2.add_child(inst_c)
	root.add_child(model2)
	DUST.apply_to_model(model2, bright_opts)
	var dust_c := inst_c.get_surface_override_material(0) as ShaderMaterial
	check(dust_c != null and is_equal_approx(float(dust_c.get_shader_parameter("brightness")), 0.9) and dust_c != dust_a, "Helligkeit als Uniform, eigener Parametersatz = eigenes Material")
	# ground_y_model ueberstimmt
	var model3 := Node3D.new()
	var inst_d := MeshInstance3D.new()
	inst_d.mesh = mesh
	model3.add_child(inst_d)
	root.add_child(model3)
	var ground_opts := _opts()
	ground_opts["ground_y_model"] = -0.25
	DUST.apply_to_model(model3, ground_opts)
	var dust_d := inst_d.get_surface_override_material(0) as ShaderMaterial
	check(dust_d != null and is_equal_approx(float(dust_d.get_shader_parameter("ground_base_model")), -0.25), "ground_y_model (dust_base_y_model) ueberstimmt die Bodenhoehe")
	# enabled:false
	var model4 := Node3D.new()
	var inst_e := MeshInstance3D.new()
	inst_e.mesh = mesh
	model4.add_child(inst_e)
	root.add_child(model4)
	if env_override == "":
		check(not DUST.is_enabled({"enabled": false}) and DUST.is_enabled({"enabled": true}), "Schalter: enabled false/true aus dem Block")
		var off: Dictionary = DUST.apply_if_enabled(model4, _opts(), {"enabled": false})
		check(int(off["replaced"]) == 0 and inst_e.get_surface_override_material(0) == null, "enabled:false ersetzt nichts")
	else:
		print("INFO SB_DUST_OVERRIDE=%s gesetzt: Schalter-Pruefungen ohne Umgebungsvariable uebersprungen" % env_override)
	# ---- Daten ----
	var block: Dictionary = DUST.load_block()
	var struct_cfg: Dictionary = _json(STRUCT_JSON)
	var json_block: Dictionary = Dictionary(struct_cfg.get("dust", {}))
	for key in ["enabled", "foot_strength", "top_strength", "foot_height_m"]:
		check(json_block.has(key), "dust-Block hat %s" % key)
	check(float(block.get("foot_height_m", 0.0)) > 0.0, "Fusshoehe %.2f m" % float(block.get("foot_height_m", 0.0)))
	check(is_equal_approx(float(DUST.options_for(block, "home", Color.WHITE)["dust_strength"]), 1.0), "Heimatbasis-Staerke 1,0 (Bjoern 28.11.)")
	check(is_equal_approx(float(DUST.options_for(block, "outpost", Color.WHITE)["dust_strength"]), 1.0), "Aussenposten-Staerke 1,0")
	check(is_equal_approx(float(DUST.options_for(block, "outpost", Color.WHITE, {"dust_strength": 1.2})["dust_strength"]), 1.2), "Eintrag dust_strength 1,2 ueberstimmt")
	var shady: float = -1.0
	var outposts: Dictionary = _json(OUTPOST_JSON)
	for entry in Array(outposts.get("entries", [])):
		if String(Dictionary(entry).get("id", "")) == "shady_lab":
			shady = float(Dictionary(entry).get("dust_strength", -1.0))
	check(is_equal_approx(shady, 1.2), "Shady Lab hat dust_strength 1,2 in den Daten")
	var mapping: Dictionary = Dictionary(_json(MAPPING_JSON).get("models", {}))
	var marked := 0
	for type_id in mapping.keys():
		if String(type_id).begins_with("aussenposten_") and bool(Dictionary(mapping[type_id]).get("dust", false)):
			marked += 1
	check(marked == 9, "neun Requisiten der Paket-01-Zuordnung tragen dust:true (%d)" % marked)
	# ---- Art-Profil ----
	var mission_profile = PROFILE.new()
	var home_profile = PROFILE.new()
	home_profile.homebase_palette = true
	var mission_dust: Color = DUST.dust_color_for(mission_profile)
	var home_dust: Color = DUST.dust_color_for(home_profile)
	check(mission_dust != home_dust and mission_dust.is_equal_approx(mission_profile.surface_color("ground").lerp(PROFILE.DUST_SEDIMENT, PROFILE.DUST_SEDIMENT_MIX)), "Staubfarbe vom Art-Profil (Karte %s, Heimatbasis %s)" % [mission_dust.to_html(false), home_dust.to_html(false)])
	check(DUST.home_dust_color().is_equal_approx(home_dust), "Heimatbasis-Staubfarbe = Profil mit homebase_palette")
	# ---- Meter-Umrechnung gegen die Spielfigur ----
	var figure_scene := load("res://Assets/kenney_space-kit/Models/GLTF format/astronautA.glb") as PackedScene
	if figure_scene != null:
		var figure := figure_scene.instantiate() as Node3D
		root.add_child(figure)
		var low := INF
		var high := -INF
		for n in figure.find_children("*", "MeshInstance3D", true, false):
			var m := n as MeshInstance3D
			var a: AABB = m.global_transform * m.get_aabb()
			low = minf(low, a.position.y)
			high = maxf(high, a.end.y)
		figure.queue_free()
		var figure_units: float = (high - low) * VIEW.UNIT_MODEL_SCALE
		var per_meter: float = figure_units / 1.8
		print("INFO Einsatzkarten: Figur %.4f Einheiten = 1,8 m -> %.4f Einheiten je Meter (Daten %.4f)" % [figure_units, per_meter, float(block.get("units_per_meter_mission", 0.0))])
		# astronautA misst im Altmass; die Einsatzansicht stellt Figuren um FIELD_SCALE.FACTOR groesser dar.
		check(absf(per_meter - float(block.get("units_per_meter_mission", 0.0)) / FIELD_SCALE.FACTOR) <= 0.004, "units_per_meter_mission passt zur Spielfigur der Einsatzkarte (Feldfaktor)")
	else:
		check(false, "Spielfigur astronautA laedt")
	var lager_scale: float = 0.0
	for entry in Array(struct_cfg.get("entries", [])):
		if String(Dictionary(entry).get("id", "")) == "lager_werkstatt":
			lager_scale = float(Dictionary(entry).get("scale", 0.0))
	check(absf(lager_scale - float(block.get("units_per_meter_home", 0.0))) <= 0.004, "units_per_meter_home %.4f passt zum Faktor der Heimatbasis-Modelle in Metern (%.4f)" % [float(block.get("units_per_meter_home", 0.0)), lager_scale])
	# ---- echte GLBs ----
	var total_replaced := 0
	for prop in PROPS:
		var path := "res://Assets/curated/%s.glb" % prop
		var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
		if scene == null:
			check(false, "GLB laedt: %s" % path)
			continue
		var node := scene.instantiate() as Node3D
		root.add_child(node)
		var real: Dictionary = DUST.apply_to_model(node, _opts())
		total_replaced += int(real["replaced"])
		for n in node.find_children("*", "MeshInstance3D", true, false):
			var m := n as MeshInstance3D
			for surface in m.mesh.get_surface_count():
				if not DUST.is_dust_material(m.get_surface_override_material(surface)):
					print("INFO %s Flaeche %d unveraendert: %s" % [prop, surface, DUST.describe_material(m.get_active_material(surface))])
		check(int(real["replaced"]) >= 1, "%s: Staub-Material auf %d Flaeche(n), %d unveraendert" % [prop, int(real["replaced"]), int(real["skipped"])])
		node.queue_free()
	print("INFO Staub-Materialien insgesamt erzeugt: %d fuer %d Flaechen" % [DUST.created_count(), total_replaced])
	print("FRONTIER_MODEL_DUST passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
