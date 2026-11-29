extends SceneTree
## Erzeugt die Team-Masken der vier Tripo-Soldaten (Paket Figuren-Umstellung, 28.11.2026), kopflos.
## Befund: Das Orange der Tripo-Texturen sitzt meist an Stiefeln, Knien und Kopf, kaum an den Schultern
## (personnel_model_catalog_verifier, STRIPE-Zeilen). Ein reines Farbton-Fenster wuerde also Stiefel umfaerben.
## Darum eine erzeugte Maske je Stufe (Rotkanal = Teamfarbe):
##   1. Oberseite von Schulter und Oberarm: Dreiecke, deren staerkster Knochen LeftShoulder/RightShoulder/
##      LeftUpperArm/RightUpperArm ist und deren Normale in der Ruhepose nach oben zeigt (n.y > NORMAL_UP_MIN)
##      - genau die Flaeche, die man von schraeg oben sieht ("Schulterstreifen").
##   2. dazu orange Texel (Farbton-Fenster wie der Shader) auf Dreiecken von Schulter/Oberarm/Brust.
## Ausgabe: art/figuren_soldat_20261128/soldat_<stufe>_01_team_maske.png (MASK_SIZE x MASK_SIZE, 1 Pixel geweitet).
## Start: godot_console.exe --headless --path . -s scripts/tests/figur_soldat_mask_probe.gd
## SB_MASK_DRY=1: nur zaehlen, nichts schreiben.

const CAT := preload("res://scripts/terrain/personnel_model_catalog.gd")
const MASK_SIZE := 512
const NORMAL_UP_MIN := 0.35
const TOP_BONES: PackedStringArray = ["LeftShoulder", "RightShoulder", "LeftUpperArm", "RightUpperArm"]
const ORANGE_BONES: PackedStringArray = ["LeftShoulder", "RightShoulder", "LeftUpperArm", "RightUpperArm", "UpperChest", "Chest"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var dry := OS.get_environment("SB_MASK_DRY") == "1"
	var data := CAT.load_config()
	var settings: Dictionary = Dictionary(data.get("team_material", {}))
	for armor_id in CAT.ARMOR_IDS:
		var path := String(Dictionary(Dictionary(data.get("models", {})).get(armor_id, {})).get("path", ""))
		var scene := load(path) as PackedScene
		if scene == null:
			print("MASKE_FEHLT %s" % armor_id)
			continue
		var model: Node3D = scene.instantiate()
		var mi: MeshInstance3D = null
		for n in model.find_children("*", "MeshInstance3D", true, false):
			mi = n
			break
		var material := mi.get_active_material(0) as BaseMaterial3D if mi != null else null
		if mi == null or material == null or material.albedo_texture == null or mi.skin == null:
			print("MASKE_FEHLT %s (kein Netz/Material/Skin)" % armor_id)
			model.free()
			continue
		var albedo := Image.load_from_file(ProjectSettings.globalize_path(material.albedo_texture.resource_path))
		albedo.convert(Image.FORMAT_RGBA8)
		var mask := Image.create(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_L8)
		mask.fill(Color.BLACK)
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var per: int = bones.size() / maxi(verts.size(), 1)
		var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
		# Ruhepose im Skelettraum (Bindung * Ruhe), damit "oben" auch bei gedrehten Rohachsen stimmt.
		var rest_pos := PackedVector3Array()
		rest_pos.resize(verts.size())
		var dominant := PackedStringArray()
		dominant.resize(verts.size())
		for i in verts.size():
			var p := Vector3.ZERO
			var best := -1
			var best_w := -1.0
			for k in per:
				var wgt: float = weights[i * per + k]
				var bind: int = bones[i * per + k]
				if wgt > best_w:
					best_w = wgt
					best = bind
				if wgt <= 0.0:
					continue
				var bi := sk.find_bone(String(mi.skin.get_bind_name(bind)))
				if bi < 0:
					bi = mi.skin.get_bind_bone(bind)
				if bi < 0:
					continue
				p += wgt * ((sk.get_bone_global_rest(bi) * mi.skin.get_bind_pose(bind)) * verts[i])
			rest_pos[i] = p
			dominant[i] = String(mi.skin.get_bind_name(best)) if best >= 0 else ""
		var top_tris := 0
		var orange_texels := 0
		for t in range(0, indices.size(), 3):
			var a := indices[t]
			var b := indices[t + 1]
			var c := indices[t + 2]
			var n := (rest_pos[b] - rest_pos[a]).cross(rest_pos[c] - rest_pos[a])
			if n.length() < 1e-9:
				continue
			n = n.normalized()
			var bone_votes := {}
			for v in [a, b, c]:
				bone_votes[dominant[v]] = int(bone_votes.get(dominant[v], 0)) + 1
			var bone := ""
			var votes := 0
			for key in bone_votes.keys():
				if int(bone_votes[key]) > votes:
					votes = int(bone_votes[key])
					bone = String(key)
			var full := TOP_BONES.has(bone) and absf(n.y) > NORMAL_UP_MIN and _outward_up(n, rest_pos[a], sk)
			var orange_only := not full and ORANGE_BONES.has(bone)
			if not full and not orange_only:
				continue
			if full:
				top_tris += 1
			orange_texels += _raster(mask, albedo, uvs[a], uvs[b], uvs[c], full, settings)
		_dilate(mask)
		var on := 0
		for y in MASK_SIZE:
			for x in MASK_SIZE:
				if mask.get_pixel(x, y).r > 0.5:
					on += 1
		var fraction := float(on) / float(MASK_SIZE * MASK_SIZE)
		var out := path.get_basename() + "_team_maske.png"
		print("MASKE armor=%s dreiecke_oben=%d orange_texel=%d anteil=%.4f datei=%s%s" % [armor_id, top_tris, orange_texels, fraction, out, " (DRY)" if dry else ""])
		if not dry:
			var err := mask.save_png(ProjectSettings.globalize_path(out))
			print("MASKE_GESPEICHERT %s err=%d" % [out, err])
		model.free()
	quit()


## Normale zeigt nach oben (Oberseite) - in der Ruhepose liegen die Arme waagrecht.
func _outward_up(n: Vector3, _p: Vector3, _sk: Skeleton3D) -> bool:
	return n.y > NORMAL_UP_MIN


func _raster(mask: Image, albedo: Image, ua: Vector2, ub: Vector2, uc: Vector2, full: bool, settings: Dictionary) -> int:
	var s := float(MASK_SIZE)
	var pa := Vector2(fposmod(ua.x, 1.0), fposmod(ua.y, 1.0)) * s
	var pb := Vector2(fposmod(ub.x, 1.0), fposmod(ub.y, 1.0)) * s
	var pc := Vector2(fposmod(uc.x, 1.0), fposmod(uc.y, 1.0)) * s
	var min_x := clampi(int(floor(minf(pa.x, minf(pb.x, pc.x)))), 0, MASK_SIZE - 1)
	var max_x := clampi(int(ceil(maxf(pa.x, maxf(pb.x, pc.x)))), 0, MASK_SIZE - 1)
	var min_y := clampi(int(floor(minf(pa.y, minf(pb.y, pc.y)))), 0, MASK_SIZE - 1)
	var max_y := clampi(int(ceil(maxf(pa.y, maxf(pb.y, pc.y)))), 0, MASK_SIZE - 1)
	if max_x - min_x > MASK_SIZE / 2 or max_y - min_y > MASK_SIZE / 2:
		return 0  # UV-Naht ueber den Rand: auslassen
	var area := (pb - pa).cross(pc - pa)
	if absf(area) < 1e-6:
		return 0
	var count := 0
	var aw := albedo.get_width()
	var ah := albedo.get_height()
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var w0 := (pb - p).cross(pc - p) / area
			var w1 := (pc - p).cross(pa - p) / area
			var w2 := 1.0 - w0 - w1
			if w0 < -0.02 or w1 < -0.02 or w2 < -0.02:
				continue
			if not full:
				var col := albedo.get_pixel(clampi(int(p.x / s * aw), 0, aw - 1), clampi(int(p.y / s * ah), 0, ah - 1))
				if not (col.s >= float(settings.get("stripe_sat_min", 0.45)) and col.v >= float(settings.get("stripe_val_min", 0.2)) \
						and col.h >= float(settings.get("stripe_hue_min", 0.03)) and col.h <= float(settings.get("stripe_hue_max", 0.12))):
					continue
				count += 1
			mask.set_pixel(x, y, Color.WHITE)
	return count


func _dilate(mask: Image) -> void:
	var copy := mask.duplicate() as Image
	for y in MASK_SIZE:
		for x in MASK_SIZE:
			if copy.get_pixel(x, y).r > 0.5:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < MASK_SIZE and q.y < MASK_SIZE and copy.get_pixel(q.x, q.y).r > 0.5:
					mask.set_pixel(x, y, Color.WHITE)
					break
