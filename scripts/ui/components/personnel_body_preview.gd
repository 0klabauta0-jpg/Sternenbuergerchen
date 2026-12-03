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
## Haltung der Vorschau: "a_pose" = Knochen auf Rest, dann gerade A-Pose von vorn; "rest" = rohe Rest-Pose (nur zur Diagnose).
var pose_mode:="a_pose"
## Winkel der Oberarme vom Koerper weg nach unten (Grad): A-Pose.
const ARM_DROP_DEG:=45.0
# Measured from the skinned boot soles in the A-pose, expressed in skeleton
# rest coordinates. Each row is left then right.
const TRIPO_SOLE_NORMALS := {
	"suit": [Vector3(-0.40483, -0.83088, 0.38178), Vector3(-0.26388, -0.88637, 0.38041)],
	"light": [Vector3(-0.30026, -0.89420, 0.33205), Vector3(-0.34085, -0.84820, 0.40544)],
	"medium": [Vector3(-0.43307, -0.82170, 0.37047), Vector3(-0.06516, -0.93882, 0.33820)],
	"heavy": [Vector3(-0.47020, -0.73420, 0.48976), Vector3(-0.17422, -0.87684, 0.44810)],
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
	var signature:=str(actor.get_instance_id() if actor!=null else 0)+JSON.stringify([loadout,identity.get("portrait_id",""),portrait_path])
	if signature==_signature:return
	_signature=signature
	if is_instance_valid(_model):_model.free()
	_model=null
	if actor==null:
		set_meta("preview_unit_id", "")
		set_meta("preview_uses_existing_model", false)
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
	# Keine Animation: Knochen auf Rest, dann gerade A-Pose (pose_mode "rest" = rohe Rest-Pose zur Diagnose).
	var player:=_model.find_child("UnitVisualAnimationPlayer",true,false) as AnimationPlayer
	if player!=null:player.stop()
	_model.rotation_degrees.y=0.0
	var facing:=Vector3.ZERO
	var sole_normals: Array = []
	var grip: Dictionary = _model.get_meta("unit_weapon_grip_profile", {})
	if _model.get_meta("unit_model_family", "") == PERSONNEL_MODELS.FAMILY:
		sole_normals = TRIPO_SOLE_NORMALS.get(_model.get_meta("unit_model_armor_id", ""), [])
	for sk:Node in _model.find_children("*","Skeleton3D",true,false):
		var skeleton:=sk as Skeleton3D
		var forward:=_apply_a_pose(skeleton, sole_normals)
		if pose_mode == "a_pose" and not grip.is_empty():
			PERSONNEL_GRIP.apply_preview(skeleton, grip)
		if facing==Vector3.ZERO and forward!=Vector3.ZERO:facing=skeleton.global_transform.basis*forward
	# Die Rest-Pose der Tripo-Figuren steht nicht in Skelett-Z-Richtung: Blickrichtung aus den Hueften ableiten und zur Kamera (+Z) drehen.
	if facing!=Vector3.ZERO:_model.rotation.y=-atan2(facing.x,facing.z)+deg_to_rad(face_offset_deg)
	else:_model.rotation_degrees.y=90.0+face_offset_deg
	set_meta("preview_a_pose",pose_mode!="rest")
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

## Rest-Pose herstellen und (ausser im Diagnosemodus) Arme/Beine/Rumpf gerade ausrichten.
## Gibt die Blickrichtung der Figur im Skelettraum zurueck (Vector3.ZERO, wenn Knochen fehlen).
func _apply_a_pose(sk: Skeleton3D, sole_normals: Array) -> Vector3:
	if sk==null:return Vector3.ZERO
	sk.reset_bone_poses()
	var left_leg:=sk.find_bone("LeftUpperLeg");var right_leg:=sk.find_bone("RightUpperLeg")
	if left_leg<0 or right_leg<0:return Vector3.ZERO
	# Links der Figur aus den Hueftgelenken (waagerecht), Blick = links x oben. Die Rest-Pose ist keine saubere T-Pose:
	# Koerper blickt entlang der Armachse, die Arme zeigen nach vorn/hinten statt zur Seite.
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
			_roll_bone(sk,side+pair[0],arm_dir,arm_roll_deg*sx)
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

## Dreht `bone` um die Achse `axis` (Skelettraum) um `deg` Grad (Verdrehung der Gliedmasse), Kinder drehen mit.
func _roll_bone(sk:Skeleton3D,bone_name:String,axis:Vector3,deg:float)->void:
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
