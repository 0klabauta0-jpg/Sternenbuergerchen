extends RefCounted
## Tripo-Soldaten als Kampf-Figuren (Paket Figuren-Umstellung, 28.11.2026). Nur Darstellung: Simulation,
## Speicherstand und data/npc_unit_visual_mapping.json bleiben unveraendert.
## Daten: data/visual/personnel_tripo_soldiers.json. Je Ruestungsstufe (suit/light/medium/heavy) eine ganze Figur,
## Skelett %GeneralSkeleton (Humanoid-Profil), Animationen aus den Quaternius-Bibliotheken (AnimationLibrary).
## Einzige Andockstelle in der Einsatzansicht: TerrainMap3DView._get_unit_visual_entry -> resolve_entry().
##
## Rueckfall auf den heutigen Kenney-Weg (Eintrag bleibt dann unveraendert):
##  1. Daten: tripo_soldiers_enabled = false.
##  2. Gueltigkeitspruefung einmal je Sitzung: fehlt eine Bibliothek, ein Pflicht-Clip oder jedes Modell,
##     ist is_enabled() false, eine Warnung "Tripo-Figuren aus: <Grund>" und last_disable_reason.
##  3. Je Stufe fehlendes Modell -> fallback_armor_id, fehlt auch das -> Kenney (Meta unit_model_fallback_reason).
##  4. override_enabled (-1 Daten, 0 aus, 1 an; fuer Pruefer) und Umgebungsvariable SB_FIGUREN_MODELL=kenney|tripo.
const CONFIG_PATH: String = "res://data/visual/personnel_tripo_soldiers.json"
const FAMILY: String = "tripo_soldier"
const FIELD_SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
## Uebergang fuer terrain_map_3d_view.gd (Altmass x FACTOR, Restplan Schritt 3); neue Leser nutzen metres_per_unit.
const FIELD_SCALE_FACTOR := FIELD_SCALE.FACTOR
const ARMOR_IDS: PackedStringArray = ["suit", "light", "medium", "heavy"]
const DEFAULT_SHADER_PATH: String = "res://shaders/personnel_tripo_team.gdshader"
const MATERIAL_CACHE_LIMIT: int = 8

static var override_enabled: int = -1
## Gewehr-Weiche fuer Pruefer: -1 Daten (rifle_clips_enabled), 0 aus, 1 an.
static var rifle_override: int = -1
static var last_disable_reason: String = ""
static var _config: Dictionary = {}
static var _config_loaded: bool = false
static var _validated: bool = false
static var _valid: bool = false
static var _env_mode: String = ""
static var _env_read: bool = false
static var _libraries: Dictionary = {}
static var _materials: Dictionary = {}
static var _shader: Shader = null


static func load_config() -> Dictionary:
	if not FileAccess.file_exists(CONFIG_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	return Dictionary(parsed) if parsed is Dictionary else {}


static func _data() -> Dictionary:
	if not _config_loaded:
		_config = load_config()
		_config_loaded = true
	return _config


static func field_pose_calibration(armor_id: String) -> Dictionary:
	var data := _data()
	return {
		"sole_height_m": data.get("field_sole_height_m", {}).get(armor_id, {}),
		"crouch_leg_rotations": data.get("field_crouch_leg_rotations", {}).get(armor_id, {}),
		"crouch_hip_offset": data.get("field_crouch_hip_offset", {}).get(armor_id, []),
		"blend_support_vertices": data.get("field_blend_support_vertices", {}).get(armor_id, []),
	}


## Nur fuer Pruefer: Zwischenspeicher leeren (Daten neu lesen, Gueltigkeit neu pruefen).
static func reset_cache() -> void:
	_config = {}
	_config_loaded = false
	_validated = false
	_valid = false
	last_disable_reason = ""
	_env_read = false
	_env_mode = ""


static func environment_mode() -> String:
	if not _env_read:
		_env_mode = OS.get_environment("SB_FIGUREN_MODELL").strip_edges().to_lower()
		_env_read = true
	return _env_mode


## true: Kampf-Figuren werden Tripo-Soldaten. false: heutiger Kenney-Weg, Eintraege bleiben unveraendert.
static func is_enabled() -> bool:
	if override_enabled == 0:
		return false
	if override_enabled != 1:
		var env := environment_mode()
		if env == "kenney":
			return false
		if env != "tripo" and not bool(_data().get("tripo_soldiers_enabled", false)):
			return false
	return _validate()


static func mode_label() -> String:
	return "tripo" if is_enabled() else "kenney"


static func _validate() -> bool:
	if _validated:
		return _valid
	_validated = true
	_valid = false
	var reason := _find_disable_reason()
	if reason.is_empty():
		_valid = true
		last_disable_reason = ""
	else:
		last_disable_reason = reason
		# model_scale_contract.md: kein stiller Rueckfall auf alte Figuren im regulaeren Spielweg.
		push_error("Tripo-Figuren aus, alte Figuren als Rueckfall: %s" % reason)
	return _valid


static func _find_disable_reason() -> String:
	var data := _data()
	if data.is_empty():
		return "Daten fehlen (%s)" % CONFIG_PATH
	var any_model := false
	for armor_id in ARMOR_IDS:
		if _model_available(armor_id):
			any_model = true
	if not any_model:
		return "kein Figurenmodell vorhanden"
	var libraries: Dictionary = Dictionary(data.get("animation_libraries", {}))
	if libraries.is_empty():
		return "keine Animationsbibliothek eingetragen"
	for key in libraries.keys():
		if _get_library(String(key)) == null:
			return "Bibliothek %s laedt nicht (%s)" % [String(key), String(libraries[key])]
	var clips: Dictionary = Dictionary(data.get("clips", {}))
	for clip_name in Array(data.get("required_clips", ["idle", "walk", "run", "death", "shoot", "crouchIdle", "crouchWalk"])):
		var ref := String(clips.get(String(clip_name), ""))
		if ref.is_empty():
			return "Pflicht-Clip %s nicht eingetragen" % String(clip_name)
		if not _library_has_clip(ref):
			return "Pflicht-Clip %s fehlt (%s)" % [String(clip_name), ref]
	for clip_name in clips.keys():
		if is_library_clip_ref(String(clips[clip_name])) and not _library_has_clip(String(clips[clip_name])):
			return "Clip %s fehlt (%s)" % [String(clip_name), String(clips[clip_name])]
	return ""


static func _model_available(armor_id: String) -> bool:
	var model: Dictionary = Dictionary(Dictionary(_data().get("models", {})).get(armor_id, {}))
	var path := String(model.get("path", "")).strip_edges()
	return not path.is_empty() and ResourceLoader.exists(path) and float(model.get("metres_per_unit", 0.0)) > 0.0


## Stufe, deren Modell wirklich gezeigt wird ("" = keins, dann Kenney).
static func resolve_model_armor_id(armor_id: String) -> String:
	var wanted := armor_id.strip_edges().to_lower()
	if ARMOR_IDS.has(wanted) and _model_available(wanted):
		return wanted
	var fallback := String(_data().get("fallback_armor_id", "medium")).strip_edges().to_lower()
	if _model_available(fallback):
		return fallback
	return ""


## Baut aus dem Kenney-Eintrag (data/npc_unit_visual_mapping.json, schon mit Archetyp/Ausruestung aufgeloest)
## den Tripo-Eintrag. previous_blaster_attachment: der bisher aufgeloeste Anbau (fuer texture_path).
## Rueckfall: Eintrag unveraendert (bei fehlendem Modell mit unit_model_fallback_reason).
static func resolve_entry(entry: Dictionary, armor_id: String, friendly: bool, previous_blaster_attachment: Dictionary = {}) -> Dictionary:
	if entry.is_empty():
		return entry
	var data := _data()
	var prefix := String(data.get("applies_to_model_prefix", "")).strip_edges()
	if not prefix.is_empty() and not String(entry.get("model_path", "")).begins_with(prefix):
		return entry
	var model_armor := resolve_model_armor_id(armor_id)
	if model_armor.is_empty():
		var kept := entry.duplicate(true)
		kept["unit_model_fallback_reason"] = "tripo_model_missing:%s" % armor_id
		return kept
	var model: Dictionary = Dictionary(Dictionary(data.get("models", {})).get(model_armor, {}))
	var result := entry.duplicate(true)
	result["model_path"] = String(model.get("path", ""))
	# Katalogmass in Metern je Modelleinheit (Vertrag model_scale_contract). "scale" ist das Altmass fuer die
	# Einsatzansicht, die selbst noch mit FACTOR multipliziert; gleiche sichtbare Groesse wie vorher.
	result["metres_per_unit"] = float(model.get("metres_per_unit", 0.0))
	result["scale"] = FIELD_SCALE.legacy_scale(float(result.metres_per_unit))
	result["rotation_degrees_y"] = float(data.get("rotation_degrees_y", 270.0))
	result["model_family"] = FAMILY
	result["model_armor_id"] = model_armor
	result["requested_armor_id"] = armor_id
	if model_armor != armor_id.strip_edges().to_lower():
		result["unit_model_fallback_reason"] = "armor_model_missing:%s" % armor_id
	result.erase("skin_path")
	result.erase("alternate_skin_paths")
	result["helmet_path"] = ""
	result.erase("helmet_attachment")
	result["sockets"] = _merge(Dictionary(data.get("sockets", {})), Dictionary(model.get("sockets", {})))
	if result.has("blaster_path") and not bool(result.get("weapon_visual_disabled", false)):
		_apply_loadout_model(result)
		result["blaster_attachment"] = _resolve_blaster_attachment(result, model, previous_blaster_attachment)
	result["animation_clip_map"] = Dictionary(data.get("clips", {})).duplicate(true)
	result["sanitize_heading_tracks"] = bool(data.get("sanitize_heading_tracks", false))
	result["animation_reference_speed"] = Dictionary(data.get("animation_reference_speed", {})).duplicate(true)
	result["aim_pose_bone_offsets_degrees"] = _merge(Dictionary(data.get("aim_pose_bone_offsets_degrees", {})), Dictionary(model.get("aim_pose_bone_offsets_degrees", {})))
	_apply_rifle_clips(result, model)
	result["team_material"] = Dictionary(data.get("team_material", {})).duplicate(true)
	result["team_friendly"] = friendly
	return result


## Eintrag fuer eine Figur ohne Kenney-Vorlage (3D-Basis, Paket D5): dieselbe Aufloesung wie im Einsatz, mit einem
## Platzhalter-Eintrag unter applies_to_model_prefix. Leer, wenn Tripo-Figuren aus sind oder das Modell fehlt.
static func figure_entry(armor_id: String, friendly: bool) -> Dictionary:
	if not is_enabled():
		return {}
	var prefix := String(_data().get("applies_to_model_prefix", "")).strip_edges()
	var result := resolve_entry({"model_path": prefix + "base_figure.glb", "visual_id": "base_figure"}, armor_id, friendly)
	return result if String(result.get("model_family", "")) == FAMILY else {}


## Gewehr-Weiche: fuer Gewehr-Ausruestungen (rifle_loadouts) eigene Clips (rifle_clips) statt der Pistolenhaltung,
## Gewehr- und Pistolenclips verwenden ihre jeweils vermessenen Armversätze.
## Nur bei verfügbaren Gewehrclips wechselt der Katalog zur Gewehrhaltung.
static func _apply_rifle_clips(entry: Dictionary, model: Dictionary) -> void:
	var data := _data()
	var enabled := bool(data.get("rifle_clips_enabled", false)) if rifle_override < 0 else rifle_override == 1
	var loadout := String(entry.get("resolved_visual_loadout_id", entry.get("visual_loadout_id", ""))).strip_edges().to_lower()
	if not enabled or not Array(data.get("rifle_loadouts", [])).has(loadout) or bool(entry.get("weapon_visual_disabled", false)):
		return
	var rifle_clips: Dictionary = Dictionary(data.get("rifle_clips", {}))
	if rifle_clips.is_empty():
		return
	for ref in rifle_clips.values():
		if not _library_has_clip(String(ref)):
			return
	var clip_map: Dictionary = Dictionary(entry.get("animation_clip_map", {}))
	for clip_name in rifle_clips.keys():
		clip_map[clip_name] = String(rifle_clips[clip_name])
	entry["animation_clip_map"] = clip_map
	entry["aim_pose_bone_offsets_degrees"] = Dictionary(model.get("rifle_aim_pose_bone_offsets_degrees", {})).duplicate(true)
	entry["rifle_clips_active"] = true


## Waffenmodell je Ausruestung fuer die Tripo-Figuren (loadout_models): in echter Laenge wirkt das Kenney-Modell
## blaster-a (eigentlich eine Pistole, Hoehe/Laenge 0,57) als Gewehr wie eine Kiste. Die Muendung gehoert zum
## Modell: ohne eigene Angabe wird die alte entfernt.
static func _apply_loadout_model(entry: Dictionary) -> void:
	var loadout := String(entry.get("resolved_visual_loadout_id", entry.get("visual_loadout_id", ""))).strip_edges().to_lower()
	var override: Dictionary = Dictionary(Dictionary(_data().get("loadout_models", {})).get(loadout, {}))
	var path := String(override.get("blaster_path", "")).strip_edges()
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	entry["blaster_path"] = path
	# Tripo-Waffen bringen ihr eigenes PBR-Material mit (keine Kenney-Farbtafel) und ihren eigenen Griffpunkt.
	entry["blaster_keep_material"] = bool(override.get("keep_material", false))
	if override.has("grip_fraction"):
		entry["blaster_grip_fraction"] = override["grip_fraction"]
	else:
		entry.erase("blaster_grip_fraction")
	if override.has("muzzle_mesh_local_position"):
		entry["muzzle_mesh_local_position"] = override["muzzle_mesh_local_position"]
		entry["muzzle_provenance"] = String(override.get("muzzle_provenance", ""))
	else:
		entry.erase("muzzle_mesh_local_position")
		entry.erase("muzzle_provenance")


static func _resolve_blaster_attachment(entry: Dictionary, model: Dictionary, previous: Dictionary) -> Dictionary:
	var data := _data()
	var loadout := String(entry.get("resolved_visual_loadout_id", entry.get("visual_loadout_id", ""))).strip_edges().to_lower()
	var on_back := Array(data.get("back_attachment_loadouts", [])).has(loadout)
	var attachment: Dictionary = Dictionary(data.get("back_attachment" if on_back else "blaster_attachment", {})).duplicate(true)
	attachment = _merge(attachment, Dictionary(model.get("back_attachment" if on_back else "blaster_attachment", {})))
	var per_loadout: Dictionary = Dictionary(Dictionary(data.get("loadout_attachments", {})).get(loadout, {}))
	attachment = _merge(attachment, per_loadout)
	if entry.has("blaster_grip_fraction") and not on_back:
		attachment["grip_fraction"] = entry["blaster_grip_fraction"]
	var texture_path := String(previous.get("texture_path", "")).strip_edges()
	if bool(entry.get("blaster_keep_material", false)):
		attachment["texture_path"] = ""
	elif not texture_path.is_empty() and not attachment.has("texture_path"):
		attachment["texture_path"] = texture_path
	var lengths: Dictionary = Dictionary(data.get("weapon_length_m", {}))
	attachment["length_m"] = float(lengths.get(loadout, data.get("default_weapon_length_m", 0.85)))
	attachment["units_per_meter"] = FIELD_SCALE.LEGACY_UNITS_PER_METER
	attachment.erase("inherit_defaults")
	return attachment


static func _merge(base: Dictionary, override: Dictionary) -> Dictionary:
	var result := base.duplicate(true)
	for key in override.keys():
		if override[key] is Dictionary and result.get(key, null) is Dictionary:
			result[key] = _merge(Dictionary(result[key]), Dictionary(override[key]))
		else:
			result[key] = override[key]
	return result


# ------------------------------------------------------------------ Animation

## "ual1/Walk" = Clip Walk aus der Bibliothek ual1 (nicht res://...).
static func is_library_clip_ref(ref: String) -> bool:
	return not ref.begins_with("res://") and ref.find("/") > 0


## Bibliotheken aus animation_libraries (Pflicht, gueltigkeitsgeprueft) und rifle_animation_libraries (Gewehr-Clips,
## freiwillig: fehlen sie, bleibt nur die Gewehr-Weiche aus).
static func _get_library(key: String) -> AnimationLibrary:
	if not _libraries.has(key):
		var path := String(Dictionary(_data().get("animation_libraries", {})).get(key, Dictionary(_data().get("rifle_animation_libraries", {})).get(key, "")))
		_libraries[key] = (load(path) as AnimationLibrary) if not path.is_empty() and ResourceLoader.exists(path) else null
	return _libraries[key]


## "lib/*" = erster Clip der Bibliothek (Tripo-Bewegungen tragen den ganzen Prompt als Clipnamen).
static func _resolve_clip_name(lib: AnimationLibrary, clip: String) -> String:
	if lib == null:
		return ""
	if clip == "*":
		var names := lib.get_animation_list()
		return String(names[0]) if names.size() > 0 else ""
	return clip if lib.has_animation(clip) else ""


static func _library_has_clip(ref: String) -> bool:
	if not is_library_clip_ref(ref):
		return false
	var lib := _get_library(ref.get_slice("/", 0))
	return not _resolve_clip_name(lib, ref.get_slice("/", 1)).is_empty()


## Liefert den Bibliotheks-Clip (geteilt; der Aufrufer dupliziert ihn wie bisher je Figur).
static func load_library_clip(ref: String) -> Animation:
	if not is_library_clip_ref(ref):
		return null
	var lib := _get_library(ref.get_slice("/", 0))
	var clip := _resolve_clip_name(lib, ref.get_slice("/", 1))
	if clip.is_empty():
		return null
	var animation := lib.get_animation(clip)
	animation.set_meta("source_animation_name", ref)
	return animation


# ------------------------------------------------------------------ Material

static func _hex_color(value: Variant, fallback: Color) -> Color:
	var text := String(value).strip_edges()
	if text.is_empty() or not Color.html_is_valid(text):
		return fallback
	return Color.html(text)


static func _get_shader(path: String) -> Shader:
	if _shader == null or _shader.resource_path != path:
		_shader = (load(path) as Shader) if ResourceLoader.exists(path) else null
	return _shader


## Legt das Team-Material auf alle Netze der Figur. false: kein Ausgangsmaterial mit Basisfarbe gefunden
## oder Team-Material aus -> Originalmaterial bleibt (Teamscheibe erkennt Freund/Feind weiterhin).
static func apply_team_material(model_instance: Node3D, entry: Dictionary, friendly: bool) -> bool:
	if model_instance == null:
		return false
	var settings: Dictionary = Dictionary(entry.get("team_material", {}))
	if settings.is_empty() or not bool(settings.get("enabled", true)):
		return false
	var shader := _get_shader(String(settings.get("shader_path", DEFAULT_SHADER_PATH)))
	if shader == null:
		return false
	var applied := 0
	for node in model_instance.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
			continue
		var source := mesh_instance.get_active_material(0) as BaseMaterial3D
		if source == null or source.albedo_texture == null:
			continue
		var key := "%s|%s|%s|%d" % [String(entry.get("model_path", "")), "friend" if friendly else "enemy", String(mesh_instance.name), source.get_instance_id()]
		if not _materials.has(key):
			if _materials.size() >= MATERIAL_CACHE_LIMIT * 4:
				_materials.clear()
			_materials[key] = _build_team_material(shader, source, settings, friendly, String(entry.get("model_armor_id", "")))
		mesh_instance.material_override = _materials[key]
		applied += 1
	if applied > 0:
		model_instance.set_meta("unit_team_material", "friend" if friendly else "enemy")
	return applied > 0


static func _build_team_material(shader: Shader, source: BaseMaterial3D, settings: Dictionary, friendly: bool, armor_id: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("albedo_texture", source.albedo_texture)
	material.set_shader_parameter("albedo_color", source.albedo_color)
	var normal_texture: Texture2D = source.normal_texture if source.normal_enabled else null
	material.set_shader_parameter("use_normal_texture", normal_texture != null)
	if normal_texture != null:
		material.set_shader_parameter("normal_texture", normal_texture)
	var metal_rough: Texture2D = source.roughness_texture if source.roughness_texture != null else source.metallic_texture
	material.set_shader_parameter("use_metal_rough_texture", metal_rough != null)
	if metal_rough != null:
		material.set_shader_parameter("metal_rough_texture", metal_rough)
	material.set_shader_parameter("metallic_scale", source.metallic)
	material.set_shader_parameter("roughness_scale", source.roughness)
	material.set_shader_parameter("team_color", _hex_color(settings.get("friendly_color" if friendly else "enemy_color", ""), Color(0.5, 0.88, 0.86) if friendly else Color(1.0, 0.42, 0.12)))
	material.set_shader_parameter("body_tint", _hex_color(settings.get("friendly_body_tint" if friendly else "enemy_body_tint", ""), Color.WHITE))
	material.set_shader_parameter("body_tint_strength", float(settings.get("friendly_body_tint_strength" if friendly else "enemy_body_tint_strength", 0.0)))
	for key in ["stripe_hue_min", "stripe_hue_max", "stripe_sat_min", "stripe_val_min", "rim_strength", "stripe_glow"]:
		if settings.has(key):
			material.set_shader_parameter(key, float(settings[key]))
	var masks: Dictionary = Dictionary(settings.get("mask_textures", {}))
	var mask_path := String(masks.get(armor_id, "")).strip_edges()
	var mask: Texture2D = (load(mask_path) as Texture2D) if not mask_path.is_empty() and ResourceLoader.exists(mask_path) else null
	material.set_shader_parameter("use_mask_texture", mask != null)
	if mask != null:
		material.set_shader_parameter("team_mask_texture", mask)
	material.set_meta("team_friendly", friendly)
	return material
