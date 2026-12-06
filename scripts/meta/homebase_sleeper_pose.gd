extends RefCounted
## Liegepose einer schlafenden Figur im Bett der Heimatbasis (nur Sicht, keine Wahrheit).
## Eine Quelle fuer die Basisansicht, ihren Verifier und die Bildbelege.
## Rueckgabe: {"position": Vector3, "rotation": Vector3} fuer den Figurknoten (Drehpunkt an den Fuessen).
##
## Matratzenbetten (visual_kind "pod_bed", Betten im Wohnmodul): sleep_plane ist die Matratzenmitte, rotation_y die
## Richtung zum Kopfende (Kopf zeigt nach Ry(rotation_y) * -z), surface_y die Matratzenoberkante. Die Figur liegt wie
## bisher auf der Ruecken-/Brustseite ihrer Ruhehaltung (Drehung um die Figur-z-Achse; die Ruhehaltung ist eine seitlich
## gestellte Schuetzenhaltung, Fuesse und Haende vorn/hinten entlang z, deshalb liegen die Beine quer zum Bett flach).
## Neu (Task BASIS_SCHLAEFER_WEGE_2026_12_06): mittig in der Laenge, also der Drehpunkt an den Fuessen eine halbe
## Figurlaenge vor der Mitte Richtung Fussende, statt in der Bettmitte (dort ragte der Kopf durch Kopfteil und Wand);
## Hoehe aus der gestellten Figur (unterste Koerperseite) statt aus einer festen Zahl.

const BASE_NAV := preload("res://scripts/meta/base_interior_navigation.gd")
## Rueckfall, wenn die Figur keine Masse liefert: aktuelle Tripo-Figur (0,608 lang, Liegeseite 0,12 neben der Mitte).
const DEFAULT_FIGURE_DIMS := {"height": 0.608, "down": 0.12}
## Haut ueber dem Knochen auf der Liegeseite (Knochen liegen im Koerper).
const SKIN := 0.02


## Masse einer Figur im eigenen Rahmen (ungedreht, Drehpunkt an den Fuessen): Laenge aus dem Netz, Abstand der Liegeseite
## (Figur -x, nach der Drehung unten) aus den gestellten Knochen plus Haut. Leer, wenn Netz oder Skelett fehlen.
static func figure_dims(figure: Node3D) -> Dictionary:
	var inverse := figure.global_transform.affine_inverse()
	var height := 0.0
	for node in figure.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		height = maxf(height, ((inverse * mesh.global_transform) * mesh.get_aabb()).end.y)
	var skeletons: Array = figure.find_children("*", "Skeleton3D", true, false)
	if height <= 0.0 or skeletons.is_empty():
		return {}
	var skeleton := skeletons[0] as Skeleton3D
	var lowest := INF
	for bone in skeleton.get_bone_count():
		lowest = minf(lowest, (inverse * (skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin)).x)
	if not is_finite(lowest):
		return {}
	return {"height": height, "down": maxf(0.0, -lowest) + SKIN}


## Richtung zum Kopfende in der Ebene (x/z) fuer ein Bett mit rotation_y.
static func head_direction(bed: Dictionary) -> Vector3:
	return Vector3(0, 0, -1).rotated(Vector3.UP, float(bed.get("rotation_y", 0.0)))


static func pose(bed: Dictionary, dims: Dictionary = DEFAULT_FIGURE_DIMS) -> Dictionary:
	var plane: Array = Array(bed.get("sleep_plane", [0.0, 0.0]))
	var center := Vector3(float(plane[0]), 0.0, float(plane[1]))
	var yaw: float = float(bed.get("rotation_y", 0.0))
	var kind: String = String(bed.get("visual_kind", ""))
	if kind == "pod_bed":
		var height: float = float(dims.get("height", DEFAULT_FIGURE_DIMS.height))
		var feet := center - head_direction(bed) * height * 0.5
		feet.y = float(bed.get("surface_y", 0.38)) + float(dims.get("down", DEFAULT_FIGURE_DIMS.down))
		# Figur-y (Kopf) zeigt nach der Drehung um z (+90 Grad) auf -x, danach mit Ry(yaw - 90 Grad) auf head_direction.
		return {"position": feet, "rotation": Vector3(0.0, yaw - PI * 0.5, PI * 0.5)}
	var position_3d := center + Vector3.UP * float(bed.get("sleep_y", 0.4))
	var field_bunk: bool = kind == "field_bunk"
	if field_bunk:
		position_3d += Vector3(0, 0, BASE_NAV.BUNK_SLEEP_PIVOT).rotated(Vector3.UP, yaw)
	elif kind == "modular_bed":
		# The authored sleeper's pivot is at the bed's foot end, not its
		# geometric centre. Preserve the original habitat's 0.36 m offset.
		position_3d += Vector3(0, 0, 0.36).rotated(Vector3.UP, float(int(bed.get("room_rotation", 0))) * PI * 0.5)
	var rotation := Vector3(-PI * 0.5 if field_bunk else 0.0, yaw, 0.0 if field_bunk else PI * 0.5)
	return {"position": position_3d, "rotation": rotation}
