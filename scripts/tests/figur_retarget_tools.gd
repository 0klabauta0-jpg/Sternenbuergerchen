extends RefCounted
## Gemeinsame Hilfen fuer Probe und Pruefer der Testfigur (Paket F1, 28.11.2026). Nur Test, kein Spielcode.

const SOLDAT_PATH := "res://art/figuren_test_20261128/soldat_test_01.glb"
const UAL1_PATH := "res://art/figuren_test_20261128/animationen/UAL1.glb"
const UAL2_PATH := "res://art/figuren_test_20261128/animationen/UAL2.glb"
const KENNEY_MODEL_PATH := "res://Assets/used/npc/animated_characters/models/characterMedium.fbx"
const KENNEY_SKIN_PATH := "res://Assets/used/npc/animated_characters/skins/astroMaleA.png"
const KENNEY_ANIM_DIR := "res://Assets/used/npc/animated_characters/animations/"
const MECHANIC_PATH := "res://Assets/curated/frontier_illustrated_20261101/citizens_pass02/mechanic.glb"
const BUILDING_PATH := "res://art/tripo_models_20261124/aussenposten_muellers_farm_01.glb"

## Spielfigur 1,8 m = 0,5235 Welteinheiten; 0,2908 Einheiten je Meter (data/visual/outpost_structure_models.json).
const UNITS_PER_METER := 0.2908
const HUMAN_HEIGHT_M := 1.8
const TARGET_HEIGHT_UNITS := 0.5235
## Spiel: data/npc_unit_visual_mapping.json, team_alpha (Kenney characterMedium).
const KENNEY_GAME_SCALE := 0.22

## Die 17 Kenney-Clips (Assets/used/npc/animated_characters/animations/*.fbx).
const KENNEY_CLIPS: PackedStringArray = [
	"attack", "crouch", "crouchIdle", "crouchWalk", "death", "idle", "interactGround", "interactStanding",
	"jump", "kick", "punch", "racingIdle", "racingLeft", "racingRight", "run", "shoot", "walk",
]

## Spiel-Clip -> Bibliotheks-Clip ("ual1/" oder "ual2/" + Clipname). Leer = kein Gegenstueck.
const CLIP_MAP := {
	"attack": "ual1/Punch_Jab",
	"crouch": "ual1/Crouch_Enter",
	"crouchIdle": "ual1/Crouch_Idle",
	"crouchWalk": "ual1/Crouch_Fwd",
	"death": "ual1/Death01",
	"idle": "ual1/Idle",
	"interactGround": "ual1/PickUp_Kneeling",
	"interactStanding": "ual1/Interact",
	"jump": "ual1/Jump",
	"kick": "ual1/Kick",
	"punch": "ual1/Punch_Cross",
	"racingIdle": "ual1/Driving",
	"racingLeft": "",
	"racingRight": "",
	"run": "ual1/Jog_Fwd",
	"shoot": "ual1/Pistol_Shoot",
	"walk": "ual1/Walk",
}

## Knochennamen, nach denen das Spiel Kopf- und Handanker sucht (data/npc_unit_visual_mapping.json, sockets).
const HEAD_BONE_NAMES: PackedStringArray = ["Head", "head", "mixamorig:Head", "Armature/Skeleton3D:Head"]
const RIGHT_HAND_BONE_NAMES: PackedStringArray = ["RightHand", "right_hand", "rightHand", "mixamorig:RightHand", "Armature/Skeleton3D:RightHand"]
const PROFILE_CORE_BONES: PackedStringArray = ["Hips", "Spine", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]


static func first_skeleton(node: Node) -> Skeleton3D:
	var found: Array = node.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


static func find_bone_by_names(sk: Skeleton3D, names: PackedStringArray) -> String:
	if sk == null:
		return ""
	for n in names:
		if sk.find_bone(n) >= 0:
			return n
	return ""


## Haut-Vertices (CPU-Skinning) im Skelettraum; 4 oder 8 Einfluesse je Vertex.
static func skin_vertices(mi: MeshInstance3D, sk: Skeleton3D) -> PackedVector3Array:
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / maxi(verts.size(), 1)
	var skin: Skin = mi.skin
	var bone_of_bind: Array = []
	for b in skin.get_bind_count():
		var bi: int = skin.get_bind_bone(b)
		if bi < 0:
			bi = sk.find_bone(skin.get_bind_name(b))
		bone_of_bind.append(bi)
	var out := PackedVector3Array()
	out.resize(verts.size())
	for i in verts.size():
		var p := Vector3.ZERO
		for k in per:
			var w: float = weights[i * per + k]
			if w <= 0.0:
				continue
			var bind_idx: int = bones[i * per + k]
			var bi: int = bone_of_bind[bind_idx]
			if bi < 0:
				continue
			var xf: Transform3D = sk.get_bone_global_pose(bi) * skin.get_bind_pose(bind_idx)
			p += w * (xf * verts[i])
		out[i] = p
	return out


## Welt-Grenzen der Figur (Haut in der aktuellen Pose). Der Knoten muss im Baum stehen.
static func world_bounds(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var sk := first_skeleton(root)
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh == null:
			continue
		var pts := PackedVector3Array()
		var xf: Transform3D
		if mi.skin != null and sk != null:
			pts = skin_vertices(mi, sk)
			xf = sk.global_transform
		else:
			var a := mi.get_aabb()
			for c in 8:
				pts.append(a.get_endpoint(c))
			xf = mi.global_transform
		for p in pts:
			var wp: Vector3 = xf * p
			if first:
				result = AABB(wp, Vector3.ZERO)
				first = false
			else:
				result = result.expand(wp)
	return result


static func mesh_stats(root: Node) -> Dictionary:
	var tris := 0
	var verts := 0
	var surfaces := 0
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			surfaces += 1
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			verts += v.size()
			var idx = arr[Mesh.ARRAY_INDEX]
			tris += (idx.size() if idx != null else v.size()) / 3
	var sk := first_skeleton(root)
	return {"tris": tris, "verts": verts, "surfaces": surfaces, "bones": sk.get_bone_count() if sk != null else 0}


## Vorwaertsrichtung (XZ, Welt) aus Fersen->Zehen. Der Knoten muss im Baum stehen.
static func forward_xz(root: Node3D) -> Vector3:
	var sk := first_skeleton(root)
	if sk == null:
		return Vector3(0, 0, 1)
	var acc := Vector3.ZERO
	for side in ["Left", "Right"]:
		var foot := sk.find_bone(side + "Foot")
		var toes := sk.find_bone(side + "Toes")
		if foot >= 0 and toes >= 0:
			var d: Vector3 = (sk.global_transform * sk.get_bone_global_pose(toes)).origin - (sk.global_transform * sk.get_bone_global_pose(foot)).origin
			acc += Vector3(d.x, 0.0, d.z)
	if acc.length() < 0.00001:
		return Vector3(0, 0, 1)
	return acc.normalized()


## Kantenstreckung (Pose gegen Ruheform), nur Statistik.
static func stretch_stats(mi: MeshInstance3D, rest_v: PackedVector3Array, pose_v: PackedVector3Array) -> Dictionary:
	var idx: PackedInt32Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var ratios: Array = []
	var i := 0
	while i + 2 < idx.size():
		for e in [[idx[i], idx[i + 1]], [idx[i + 1], idx[i + 2]]]:
			var lr: float = rest_v[e[0]].distance_to(rest_v[e[1]])
			if lr > 0.0005:
				ratios.append(pose_v[e[0]].distance_to(pose_v[e[1]]) / lr)
		i += 3
	ratios.sort()
	var n := ratios.size()
	if n == 0:
		return {"edges": 0, "p50": 0.0, "p99": 0.0, "max": 0.0}
	return {"edges": n, "p50": ratios[n / 2], "p99": ratios[int(n * 0.99)], "max": ratios[n - 1]}


## Mischt beide UAL-Bibliotheken zu einem AnimationPlayer: Clip-IDs "ual1/Name", "ual2/Name".
static func make_library_player(lib1: AnimationLibrary, lib2: AnimationLibrary) -> AnimationPlayer:
	var pl := AnimationPlayer.new()
	pl.name = "BibliothekSpieler"
	pl.add_animation_library("ual1", lib1)
	pl.add_animation_library("ual2", lib2)
	return pl


## Horizontale Hueftbewegung eines Bibliotheksclips (Einheiten der Bibliothek, Quaternius-Meter).
static func hips_motion(anim: Animation) -> Dictionary:
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		var path := String(anim.track_get_path(t))
		if not path.ends_with(":Hips"):
			continue
		var p0: Vector3 = anim.position_track_interpolate(t, 0.0)
		var p1: Vector3 = anim.position_track_interpolate(t, anim.length)
		var mn := Vector2(INF, INF)
		var mx := Vector2(-INF, -INF)
		for k in anim.track_get_key_count(t):
			var v: Vector3 = anim.track_get_key_value(t, k)
			mn = Vector2(minf(mn.x, v.x), minf(mn.y, v.z))
			mx = Vector2(maxf(mx.x, v.x), maxf(mx.y, v.z))
		return {"found": true, "dxz": Vector2(p1.x - p0.x, p1.z - p0.z).length(), "span": (mx - mn).length(), "y0": p0.y}
	return {"found": false, "dxz": 0.0, "span": 0.0, "y0": 0.0}
