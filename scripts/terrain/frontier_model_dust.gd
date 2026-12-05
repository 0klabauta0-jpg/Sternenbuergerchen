extends RefCounted
## Grafik S1 (28.11.): Staub fuer die Tripo-Modelle. Ersetzt je Flaeche (surface override) das Material eines
## Modells durch ein ShaderMaterial mit shaders/terrain/frontier_model_dust.gdshader, das das Originalmaterial
## (Albedo, Normal, ORM, Emission) uebernimmt. Je Ursprungsmaterial + Parametersatz entsteht EIN gemeinsames Material.
## Unveraendert bleiben: durchsichtige Materialien, Materialien ohne Albedo-Textur, Materialien mit cull_front,
## und alles, was der Shader nicht sauber abbilden kann (getrennte Rauheits-/Metall-Texturen).
## Daten: Block "dust" in data/visual/structure_model_overrides.json. Schalter-Uebersteuerung (nur Aufnahmen):
## Umgebungsvariable SB_DUST_OVERRIDE=0|1. Nur Darstellung, keine Spiellogik.

const SHADER: Shader = preload("res://shaders/terrain/frontier_model_dust.gdshader")
const ART_PROFILE: GDScript = preload("res://scripts/terrain/frontier_art_profile.gd")
const FIELD_SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
## Welteinheiten je Meter der Modell-Rahmen (nur aus field_asset_scale.gd). Einsatz rechnet hier noch im Altmass
## (Bestand vor dem Umzug: Aussenposten stehen per Karte bei 1,1632; Fussstaub-Hoehe dort offen, Restplan Teil 2).
const HOME_UNITS_PER_METER: float = FIELD_SCALE.HOME_UNITS_PER_METER
const MISSION_UNITS_PER_METER: float = FIELD_SCALE.LEGACY_UNITS_PER_METER
const CONFIG_PATH: String = "res://data/visual/structure_model_overrides.json"
const ENV_OVERRIDE: String = "SB_DUST_OVERRIDE"
const DEFAULTS: Dictionary = {
	"enabled": true,
	"foot_strength": 1.0,
	"top_strength": 1.0,
	"foot_height_m": 0.6,
	"units_per_meter_home": HOME_UNITS_PER_METER,
	"units_per_meter_mission": MISSION_UNITS_PER_METER,
	"strength_home": 1.0,
	"strength_outpost": 1.0,
	"strength_props": 1.0,
}

static var _double_sided_shader: Shader
static var _cache: Dictionary = {}  # Schluessel -> {"source": Material, "material": ShaderMaterial}
static var _created_count: int = 0
static var _block_cache: Dictionary = {}


## Der "dust"-Block mit Vorgaben aufgefuellt.
static func load_block() -> Dictionary:
	if not _block_cache.is_empty():
		return _block_cache.duplicate()
	var block: Dictionary = DEFAULTS.duplicate()
	if FileAccess.file_exists(CONFIG_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
		if parsed is Dictionary and Dictionary(parsed).get("dust", null) is Dictionary:
			block.merge(Dictionary(Dictionary(parsed).get("dust", {})), true)
	_block_cache = block
	return block.duplicate()


## Wie apply_to_model, aber nur bei eingeschaltetem Schalter (block leer = Daten laden). Aus: nichts ersetzt, leeres Ergebnis.
static func apply_if_enabled(model: Node, opts: Dictionary, block: Dictionary = {}) -> Dictionary:
	if not is_enabled(block):
		return {"replaced": 0, "skipped": 0}
	return apply_to_model(model, opts)


## Schalter: Umgebungsvariable SB_DUST_OVERRIDE (0/1) schlaegt die JSON. Ohne Variable gilt "enabled".
static func is_enabled(block: Dictionary = {}) -> bool:
	var env: String = OS.get_environment(ENV_OVERRIDE).strip_edges()
	if env == "0":
		return false
	if env == "1":
		return true
	if block.is_empty():
		block = load_block()
	return bool(block.get("enabled", true))


## Staubfarbe aus dem Art-Profil (Bodenton, Richtung Sediment aufgehellt).
static func dust_color_for(profile: Object) -> Color:
	if profile != null and profile.has_method("dust_color"):
		return profile.call("dust_color")
	return Color(0.70, 0.45, 0.31)


static func home_dust_color() -> Color:
	var profile: Object = ART_PROFILE.new()
	profile.set("homebase_palette", true)
	return dust_color_for(profile)


## Standardwerte fuer einen Aufruf von apply_to_model. context: "home", "outpost" oder "props".
static func options_for(block: Dictionary, context: String, dust_color: Color, entry: Dictionary = {}) -> Dictionary:
	var is_home: bool = context == "home"
	var strength_key: String = "strength_home" if is_home else ("strength_props" if context == "props" else "strength_outpost")
	return {
		"dust_color": dust_color,
		"units_per_meter": float(block.get("units_per_meter_home" if is_home else "units_per_meter_mission", MISSION_UNITS_PER_METER)),
		"foot_strength": float(block.get("foot_strength", 1.0)),
		"top_strength": float(block.get("top_strength", 1.0)),
		"foot_height_m": float(block.get("foot_height_m", 0.6)),
		"dust_strength": float(entry.get("dust_strength", block.get(strength_key, 1.0))),
		"brightness": 1.0,
	}


## Ersetzt die Materialien aller Netze unter model (auch model selbst). opts:
##   dust_color, units_per_meter, foot_strength, top_strength, foot_height_m, dust_strength, brightness (alle Pflicht-
##   oder Vorgabewerte wie in options_for) und freiwillig
##   ground_y_model: Bodenhoehe in Modell-Einheiten im Rahmen des Modellwurzelknotens (inkl. dessen eigener Transform);
##     fehlt sie, gilt die tiefste Stelle aller Netze des Modells.
## Rueckgabe: {"replaced": Flaechen ersetzt, "skipped": Flaechen unveraendert}.
static func apply_to_model(model: Node, opts: Dictionary) -> Dictionary:
	var result := {"replaced": 0, "skipped": 0}
	if model == null:
		return result
	var meshes: Array = []
	if model is MeshInstance3D:
		meshes.append(model)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		meshes.append(node)
	var frames: Dictionary = {}  # MeshInstance3D -> Transform3D relativ zum Elternrahmen des Wurzelknotens
	var low: float = INF
	for mesh_node in meshes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var rel: Transform3D = _relative_transform(mesh_instance, model)
		frames[mesh_instance] = rel
		var box: AABB = rel * mesh_instance.mesh.get_aabb()
		low = minf(low, box.position.y)
	var ground_y: float = float(opts["ground_y_model"]) if opts.has("ground_y_model") else low
	for mesh_node in meshes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null or not frames.has(mesh_instance):
			continue
		var rel: Transform3D = frames[mesh_instance]
		var y_scale: float = rel.basis.y.y
		var base: float = (ground_y - rel.origin.y) / y_scale if absf(y_scale) > 0.000001 else 0.0
		for surface in mesh_instance.mesh.get_surface_count():
			var source: Material = mesh_instance.get_active_material(surface)
			var dust_material: ShaderMaterial = material_for(source, opts, base)
			if dust_material == null:
				result["skipped"] += 1
				continue
			mesh_instance.set_surface_override_material(surface, dust_material)
			result["replaced"] += 1
	return result


## Gemeinsames Staubmaterial zu einem Ursprungsmaterial, oder null, wenn es unveraendert bleiben soll.
static func material_for(source: Material, opts: Dictionary, base_y: float) -> ShaderMaterial:
	var standard := source as BaseMaterial3D
	if standard == null:
		return null
	if standard.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or standard.albedo_texture == null:
		return null
	if standard.cull_mode == BaseMaterial3D.CULL_FRONT:
		return null
	var double_sided: bool = standard.cull_mode == BaseMaterial3D.CULL_DISABLED
	var rough_tex: Texture2D = standard.roughness_texture
	var metal_tex: Texture2D = standard.metallic_texture
	var ao_tex: Texture2D = standard.ao_texture if standard.ao_enabled else null
	var orm_tex: Texture2D = rough_tex
	for tex in [metal_tex, ao_tex]:
		if tex == null:
			continue
		if orm_tex == null:
			orm_tex = tex
		elif tex != orm_tex:
			return null  # getrennte Texturen fuer Rauheit/Metall/AO: nicht abbildbar, Material bleibt
	var key := "%s|%d|%.4f|%s|%.5f|%.4f|%.4f|%.3f|%.4f|%.4f" % ["2" if double_sided else "1", source.get_instance_id(), base_y, Color(opts.get("dust_color", Color.WHITE)).to_html(), float(opts.get("units_per_meter", MISSION_UNITS_PER_METER)), float(opts.get("foot_strength", 1.0)), float(opts.get("top_strength", 1.0)), float(opts.get("foot_height_m", 0.6)), float(opts.get("dust_strength", 1.0)), float(opts.get("brightness", 1.0))]
	if _cache.has(key):
		var cached: Dictionary = _cache[key]
		if cached.get("source", null) == source:
			return cached["material"] as ShaderMaterial
	var material := ShaderMaterial.new()
	material.shader = _double_sided_variant() if double_sided else SHADER
	material.set_shader_parameter("albedo_tex", standard.albedo_texture)
	material.set_shader_parameter("albedo_color", standard.albedo_color)
	material.set_shader_parameter("brightness", float(opts.get("brightness", 1.0)))
	material.set_shader_parameter("uv1_scale", standard.uv1_scale)
	material.set_shader_parameter("uv1_offset", standard.uv1_offset)
	if standard.normal_enabled and standard.normal_texture != null:
		material.set_shader_parameter("use_normal", true)
		material.set_shader_parameter("normal_tex", standard.normal_texture)
		material.set_shader_parameter("normal_scale", standard.normal_scale)
	if orm_tex != null:
		material.set_shader_parameter("use_orm", true)
		material.set_shader_parameter("orm_tex", orm_tex)
		material.set_shader_parameter("use_rough_tex", rough_tex != null)
		material.set_shader_parameter("use_metal_tex", metal_tex != null)
		material.set_shader_parameter("roughness_mask", _channel_mask(int(standard.roughness_texture_channel)))
		material.set_shader_parameter("metallic_mask", _channel_mask(int(standard.metallic_texture_channel)))
		material.set_shader_parameter("use_ao", ao_tex != null)
		material.set_shader_parameter("ao_mask", _channel_mask(int(standard.ao_texture_channel)))
	material.set_shader_parameter("roughness_value", standard.roughness)
	material.set_shader_parameter("metallic_value", standard.metallic)
	material.set_shader_parameter("specular_value", standard.metallic_specular)
	if standard.emission_enabled:
		material.set_shader_parameter("use_emission", true)
		material.set_shader_parameter("emission_color", standard.emission)
		material.set_shader_parameter("emission_energy", standard.emission_energy_multiplier)
		if standard.emission_texture != null:
			material.set_shader_parameter("use_emission_tex", true)
			material.set_shader_parameter("emission_tex", standard.emission_texture)
	material.set_shader_parameter("dust_color", Color(opts.get("dust_color", Color(0.70, 0.45, 0.31))))
	material.set_shader_parameter("units_per_meter", float(opts.get("units_per_meter", MISSION_UNITS_PER_METER)))
	material.set_shader_parameter("foot_height_m", float(opts.get("foot_height_m", 0.6)))
	material.set_shader_parameter("foot_strength", float(opts.get("foot_strength", 1.0)))
	material.set_shader_parameter("top_strength", float(opts.get("top_strength", 1.0)))
	material.set_shader_parameter("dust_strength", float(opts.get("dust_strength", 1.0)))
	material.set_shader_parameter("ground_base_model", base_y)
	_cache[key] = {"source": source, "material": material}
	_created_count += 1
	return material


## Kurzer Grund, warum ein Material unveraendert bleibt (Diagnose fuer den Pruefer).
static func describe_material(source: Material) -> String:
	var standard := source as BaseMaterial3D
	if standard == null:
		return "kein BaseMaterial3D (%s)" % (source.get_class() if source != null else "null")
	return "transparency=%d albedo_tex=%s cull=%d rough_tex=%s metal_tex=%s ao_on=%s ao_tex=%s same_rm=%s same_ra=%s" % [int(standard.transparency), str(standard.albedo_texture != null), int(standard.cull_mode), str(standard.roughness_texture != null), str(standard.metallic_texture != null), str(standard.ao_enabled), str(standard.ao_texture != null), str(standard.roughness_texture == standard.metallic_texture), str(standard.roughness_texture == standard.ao_texture)]


## Anzahl der bisher erzeugten gemeinsamen Staubmaterialien (Pruefer).
static func created_count() -> int:
	return _created_count


static func clear_cache() -> void:
	_block_cache.clear()
	_cache.clear()
	_created_count = 0


static func is_dust_material(material: Material) -> bool:
	return material is ShaderMaterial and ((material as ShaderMaterial).shader == SHADER or (material as ShaderMaterial).shader == _double_sided_shader)


## Doppelseitige Originale (die Tripo-GLBs sind meist cull_disabled): derselbe Shader mit render_mode cull_disabled.
static func _double_sided_variant() -> Shader:
	if _double_sided_shader == null:
		_double_sided_shader = Shader.new()
		_double_sided_shader.code = SHADER.code.replace("render_mode diffuse_burley", "render_mode cull_disabled, diffuse_burley")
	return _double_sided_shader


## Kanal-Maske zu BaseMaterial3D.TextureChannel (Rot, Gruen, Blau, Alpha, Grau).
static func _channel_mask(channel: int) -> Vector4:
	match channel:
		0:
			return Vector4(1, 0, 0, 0)
		1:
			return Vector4(0, 1, 0, 0)
		2:
			return Vector4(0, 0, 1, 0)
		3:
			return Vector4(0, 0, 0, 1)
	return Vector4(1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0, 0.0)


static func _relative_transform(node: Node3D, model: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var current: Node = node
	while current != null:
		if current is Node3D:
			t = (current as Node3D).transform * t
		if current == model:
			break
		current = current.get_parent()
	return t
