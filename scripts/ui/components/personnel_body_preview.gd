extends SubViewportContainer
## Read-only model projection using the same visual resolver as the tactical map.
const VISUALS = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const PERSONNEL_MODELS = preload("res://scripts/terrain/personnel_model_catalog.gd")
const PERSONNEL_GRIP = preload("res://scripts/terrain/personnel_weapon_grip.gd")
var _view:SubViewport
var _scene:Node3D
var _camera:Camera3D
var _model:Node3D
var _signature:String=""
## Die Standardvorschau zeigt ein Standbild der Idle-Animation. "a_pose" und "rest" dienen der Diagnose.
var pose_mode := "idle"
## Winkel der Oberarme vom Koerper weg nach unten (Grad): A-Pose.
const ARM_DROP_DEG:=45.0
# Corrections fitted to the skinned soles in the display A-pose, including
# shin deformation. The inputs are in skeleton rest space (left, right).
const TRIPO_SOLE_NORMALS := {
	"suit": [Vector3(-0.055358, -0.918161, 0.392321), Vector3(0.045127, -0.919911, 0.389522)],
	"light": [Vector3(-0.066611, -0.913257, 0.401901), Vector3(0.053361, -0.914946, 0.400033)],
	"medium": [Vector3(-0.223769, -0.914457, 0.337189), Vector3(0.247558, -0.899596, 0.359780)],
	"heavy": [Vector3(-0.110660, -0.840967, 0.529650), Vector3(0.086925, -0.852169, 0.515997)],
}
# Effective left and right sole normals and model lift for the sampled idle frame.
const IDLE_SAMPLE_PHASE := 0.25
const TRIPO_IDLE_SOLES := {
	"suit": [Vector3(-0.008358, -0.929661, 0.368321), Vector3(-0.016873, -0.947091, 0.320522), 0.047040],
	"light": [Vector3(-0.025611, -0.927115, 0.373901), Vector3(-0.011639, -0.945974, 0.324033), 0.052001],
	"medium": [Vector3(-0.170769, -0.920218, 0.352189), Vector3(0.141558, -0.943765, 0.298780), 0.048431],
	"heavy": [Vector3(-0.000660, -0.867951, 0.496650), Vector3(-0.074075, -0.931547, 0.355997), 0.040320],
}
## Zusatzdrehung um die Hochachse (Grad) gegenueber "Gesicht zur Kamera"; per Probe auf 0 = frontal geprueft.
var face_offset_deg:=0.0
## Verdrehung der Arme um ihre Laengsachse (Grad), spiegelgleich; Kamera-Neigung von oben (Grad, 0 = waagerecht; nur Diagnose).
var arm_roll_deg:=0.0
## Neigung Fussgelenk -> Zehengelenk für die ältere Modellfamilie (nur Diagnose).
var foot_toe_rise:=-0.3
var cam_pitch_deg:=0.0

func _ready()->void:
	name="PersonnelBodyPreview"
	custom_minimum_size=Vector2(180,300)
	stretch=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	_view=SubViewport.new();_view.size=Vector2i(320,480);_view.own_world_3d=true;_view.transparent_bg=true
	_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(_view)
	_scene=Node3D.new();_view.add_child(_scene)
	_camera=Camera3D.new();_camera.projection=Camera3D.PROJECTION_ORTHOGONAL;_scene.add_child(_camera)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-30,-25,0);light.light_energy=1.4;_scene.add_child(light)
	var environment:=WorldEnvironment.new();var settings:=Environment.new()
	settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;settings.ambient_light_color=Color.WHITE;settings.ambient_light_energy=.7
	environment.environment=settings;_scene.add_child(environment)
	resized.connect(_render_once)
	visibility_changed.connect(_render_once)

func update_actor(actor:Node,loadout:Dictionary,identity:Dictionary={})->void:
	var portrait_path := String(identity.get("portrait_path", ""))
	if portrait_path.is_empty() and String(identity.get("portrait_id", "")).is_empty() and actor != null and actor.has_method("get_portrait_path"):
		portrait_path = String(actor.call("get_portrait_path"))
	var signature:=str(actor.get_instance_id() if actor!=null else 0)+JSON.stringify([loadout,identity.get("portrait_id",""),portrait_path,pose_mode])
	if signature==_signature:return
	_signature=signature
	if is_instance_valid(_model):_model.free()
	_model=null
	if actor==null:
		set_meta("preview_unit_id", "")
		set_meta("preview_uses_existing_model", false)
		set_meta("preview_pose", "")
		set_meta("preview_a_pose", false)
		_render_once()
		return
	var resolver:Node=VISUALS.new()
	# Waffe aus Primaer (leer = keine), nicht aus Rolle/Archetyp wie auf der Einsatzkarte.
	var primary:=String(loadout.get("weapon_1","")).strip_edges().to_lower()
	resolver.set("preview_weapon_override","none" if primary.is_empty() else primary)
	_model=resolver.call("_create_unit_proxy",actor,identity)
	_scene.add_child(_model)
	# Kein Teamscheiben-Zylinder in der Vorschau (von der Seite ein roter Balken unter den Fuessen).
	for child:Node in _model.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is CylinderMesh:child.free()
	_harden_fallback(_model)
	var player:=_model.find_child("UnitVisualAnimationPlayer",true,false) as AnimationPlayer
	_model.rotation_degrees.y=0.0
	var idle_sampled := pose_mode == "idle" and _sample_idle(player)
	if not idle_sampled and player != null:
		player.stop()
	var facing:=Vector3.ZERO
	var sole_normals: Array = []
	var idle_soles: Array = []
	var long_weapon := false
	var grip: Dictionary = _model.get_meta("unit_weapon_grip_profile", {})
	if _model.get_meta("unit_model_family", "") == PERSONNEL_MODELS.FAMILY:
		var armor: String = _model.get_meta("unit_model_armor_id", "")
		sole_normals = TRIPO_SOLE_NORMALS.get(armor, [])
		idle_soles = TRIPO_IDLE_SOLES.get(armor, [])
		long_weapon = primary == "rail_gun" or primary == "sniper"
	for sk:Node in _model.find_children("*","Skeleton3D",true,false):
		var skeleton:=sk as Skeleton3D
		var forward := _idle_forward(skeleton) if idle_sampled else _apply_a_pose(skeleton, sole_normals)
		if idle_sampled and not idle_soles.is_empty():
			_align_authored_foot(skeleton, "Left", forward, idle_soles[0])
			_align_authored_foot(skeleton, "Right", forward, idle_soles[1])
		if not idle_sampled and pose_mode != "rest" and not grip.is_empty():
			PERSONNEL_GRIP.apply_preview(skeleton, grip)
		if idle_sampled:
			# Lift the long barrel with the forearm, so the wrist and weapon stay together.
			if long_weapon and not forward.is_zero_approx():
				_rotate_bone(skeleton, "RightLowerArm", Vector3.UP.cross(forward), -35.0)
			for socket in skeleton.get_children():
				if socket is BoneAttachment3D:
					socket.on_skeleton_update()
		if facing==Vector3.ZERO and forward!=Vector3.ZERO:facing=skeleton.global_transform.basis*forward
	if idle_sampled:
		if not idle_soles.is_empty():
			_model.position.y += idle_soles[2]
		var weapon := resolver.call("_find_unit_blaster_visual_node", _model) as Node3D
		var socket := weapon.get_parent() as BoneAttachment3D if weapon != null else null
		if not long_weapon and socket != null and socket.bone_name == &"RightHand":
			resolver.call("_update_unit_weapon_aim_pose", _model, {}, "ready")
	# Die anatomische Hüftfront wird zur Kamera (+Z) ausgerichtet.
	if facing!=Vector3.ZERO:_model.rotation.y=-atan2(facing.x,facing.z)+deg_to_rad(face_offset_deg)
	else:_model.rotation_degrees.y=90.0+face_offset_deg
	set_meta("preview_pose", "idle" if idle_sampled else ("rest" if pose_mode == "rest" else "a_pose"))
	set_meta("preview_a_pose", not idle_sampled and pose_mode != "rest")
	resolver.free()
	_model.process_mode=Node.PROCESS_MODE_DISABLED
	var boxes:Array[AABB]=[]
	_collect_bounds(_model,boxes)
	if boxes.is_empty():return
	var bounds:AABB=boxes[0]
	for box:AABB in boxes:bounds=bounds.merge(box)
	var center:=bounds.get_center()
	var cam_dist:=maxf(bounds.size.y*2,2)
	if is_zero_approx(cam_pitch_deg):_camera.position=center+Vector3(0,bounds.size.y*.06,cam_dist)
	else:_camera.position=center+Vector3(0,sin(deg_to_rad(cam_pitch_deg)),cos(deg_to_rad(cam_pitch_deg)))*cam_dist
	_camera.look_at(center)
	_camera.size=maxf(bounds.size.y*1.16,bounds.size.x*1.8)
	set_meta("preview_unit_id",String(actor.call("get_unit_id")))
	set_meta("preview_uses_existing_model",bool(_model.get_meta("uses_kenney_model",false)))
	_render_once()

## Fehlerzeichen der Einsatzkarte (pinker Block, Lesbarkeits-Kapsel, Warnpfeiler) gehoeren nicht in die Vorschau.
## Ohne ladbares Modell steht dort eine ruhige Figur-Silhouette in gedecktem Grau; der Grund bleibt als Meta lesbar.
const FALLBACK_MARKER_PREFIXES: PackedStringArray = ["MissingAsset_", "UnitBodyReadabilityCore", "ModelErrorMarker"]
const FALLBACK_COLOR := Color(0.30, 0.34, 0.38)

func _harden_fallback(model: Node3D) -> void:
	var has_body := bool(model.get_meta("uses_kenney_model", false))
	for child: Node in model.get_children():
		for prefix: String in FALLBACK_MARKER_PREFIXES:
			if String(child.name).begins_with(prefix):
				model.remove_child(child)
				child.free()
				break
	set_meta("preview_fallback", not has_body)
	if has_body:
		return
	push_warning("Figurenvorschau ohne Modell: %s" % String(model.get_meta("unit_model_error_reason", "kein ladbares Modell")))
	var silhouette := MeshInstance3D.new()
	silhouette.name = "PreviewFallbackSilhouette"
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.22
	capsule.height = 1.8
	silhouette.mesh = capsule
	silhouette.position.y = 0.9
	var material := StandardMaterial3D.new()
	material.albedo_color = FALLBACK_COLOR
	material.roughness = 0.9
	silhouette.material_override = material
	model.add_child(silhouette)

func _sample_idle(player: AnimationPlayer) -> bool:
	if player == null or not player.has_animation("idle"):
		return false
	player.play("idle", 0.0)
	player.advance(0.0)
	player.seek(player.current_animation_length * IDLE_SAMPLE_PHASE, true)
	player.pause()
	return true

func _idle_forward(skeleton: Skeleton3D) -> Vector3:
	skeleton.force_update_all_bone_transforms()
	var left := skeleton.find_bone("LeftUpperLeg")
	var right := skeleton.find_bone("RightUpperLeg")
	if left < 0 or right < 0:
		return Vector3.ZERO
	var lateral := skeleton.get_bone_global_pose(left).origin - skeleton.get_bone_global_pose(right).origin
	return lateral.cross(Vector3.UP).normalized()

## Rest-Pose herstellen und (ausser im Diagnosemodus) Arme/Beine/Rumpf gerade ausrichten.
## Gibt die Blickrichtung der Figur im Skelettraum zurueck (Vector3.ZERO, wenn Knochen fehlen).
func _apply_a_pose(sk: Skeleton3D, sole_normals: Array) -> Vector3:
	if sk==null:return Vector3.ZERO
	sk.reset_bone_poses()
	var left_leg:=sk.find_bone("LeftUpperLeg");var right_leg:=sk.find_bone("RightUpperLeg")
	if left_leg<0 or right_leg<0:return Vector3.ZERO
	# Links der Figur aus den Hueftgelenken (waagerecht), Blick = links x oben.
	var left:=sk.get_bone_global_pose(left_leg).origin-sk.get_bone_global_pose(right_leg).origin
	left.y=0.0;left=left.normalized()
	var forward:=left.cross(Vector3.UP).normalized()
	if pose_mode=="rest":
		sk.force_update_all_bone_transforms();return forward
	# Erst der Rumpf von unten nach oben (dreht alles darueber mit), danach Schultern, Arme, Beine, Fuesse.
	_aim_bone(sk,"Hips","Spine",Vector3.UP)
	_aim_bone(sk,"Spine","Chest",Vector3.UP)
	_aim_bone(sk,"Chest","UpperChest",Vector3.UP)
	_aim_bone(sk,"UpperChest","Neck",Vector3.UP)
	_aim_bone(sk,"Neck","Head",Vector3.UP)
	var drop:=deg_to_rad(ARM_DROP_DEG)
	for side:String in ["Left","Right"]:
		var sx:=1.0 if side=="Left" else -1.0
		var arm_dir:=left*sx*cos(drop)+Vector3.DOWN*sin(drop)
		# Schluesselbein waagerecht zur Seite (spiegelgleich), dann Arm-Kette.
		_aim_bone(sk,side+"Shoulder",side+"UpperArm",left*sx)
		for pair:Array in [["UpperArm","LowerArm"],["LowerArm","Hand"]]:
			_aim_bone(sk,side+pair[0],side+pair[1],arm_dir)
			_rotate_bone(sk,side+pair[0],arm_dir,arm_roll_deg*sx)
		_aim_bone(sk,side+"UpperLeg",side+"LowerLeg",Vector3.DOWN)
		_aim_bone(sk,side+"LowerLeg",side+"Foot",Vector3.DOWN)
		if not sole_normals.is_empty():
			_align_authored_foot(sk, side, forward, sole_normals[0 if side == "Left" else 1])
		else:
			var rise:float=foot_toe_rise
			_aim_bone(sk,side+"Foot",side+"Toes",forward*sqrt(maxf(1.0-rise*rise,0.0))+Vector3.UP*rise)
	sk.force_update_all_bone_transforms()
	return forward

## Level the actual boot sole and face it forward in skeleton space. Express
## the full result under the posed shin so the shin's twist does not leak in.
func _align_authored_foot(sk: Skeleton3D, side: String, forward: Vector3, sole_normal: Vector3) -> void:
	var foot := sk.find_bone(side + "Foot")
	var toes := sk.find_bone(side + "Toes")
	if foot < 0 or toes < 0 or forward.is_zero_approx(): return
	var rest := sk.get_bone_global_rest(foot)
	var level := Basis(Quaternion(sole_normal.normalized(), Vector3.DOWN))
	var heading := level * (sk.get_bone_global_rest(toes).origin - rest.origin)
	heading.y = 0.0
	if heading.is_zero_approx(): return
	var yaw := heading.normalized().signed_angle_to(forward, Vector3.UP)
	var target_basis := Basis(Vector3.UP, yaw) * level * rest.basis
	var parent := sk.get_bone_parent(foot)
	var parent_basis := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local_basis := (parent_basis.inverse() * target_basis).orthonormalized()
	sk.set_bone_pose_rotation(foot, local_basis.get_rotation_quaternion())

## Dreht den Knochen und seine Kinder um eine Achse im Skelettraum.
func _rotate_bone(sk:Skeleton3D,bone_name:String,axis:Vector3,deg:float)->void:
	var bone:=sk.find_bone(bone_name)
	if bone<0 or is_zero_approx(deg):return
	var global:=sk.get_bone_global_pose(bone)
	var parent:=sk.get_bone_parent(bone)
	var parent_basis:=sk.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
	var rolled:=Basis(axis.normalized(),deg_to_rad(deg))*global.basis
	sk.set_bone_pose_rotation(bone,(parent_basis.inverse()*rolled).orthonormalized().get_rotation_quaternion())

## Dreht `bone` so, dass die Richtung zu `child` im Skelettraum `target` zeigt (kuerzeste Drehung, Verdrehung bleibt).
func _aim_bone(sk:Skeleton3D,bone_name:String,child_name:String,target:Vector3)->void:
	var bone:=sk.find_bone(bone_name);var child:=sk.find_bone(child_name)
	if bone<0 or child<0:return
	var current:=(sk.get_bone_global_pose(child).origin-sk.get_bone_global_pose(bone).origin).normalized()
	var wanted:=target.normalized()
	if current.length_squared()<.5 or current.dot(wanted)>.99999:return
	var delta:=Basis(Quaternion(current,wanted))
	var global:=sk.get_bone_global_pose(bone)
	var parent:=sk.get_bone_parent(bone)
	var parent_basis:=sk.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(bone,(parent_basis.inverse()*delta*global.basis).orthonormalized().get_rotation_quaternion())

func _collect_bounds(node:Node,boxes:Array[AABB])->void:
	if node is MeshInstance3D and node.mesh!=null:
		boxes.append(node.global_transform*node.get_aabb())
	for child:Node in node.get_children():_collect_bounds(child,boxes)

func _render_once()->void:
	if _view!=null and is_visible_in_tree():_view.render_target_update_mode=SubViewport.UPDATE_ONCE
