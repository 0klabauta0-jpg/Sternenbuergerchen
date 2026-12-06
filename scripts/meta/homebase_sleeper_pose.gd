extends RefCounted
## Liegepose einer schlafenden Figur im Bett der Heimatbasis (nur Sicht, keine Wahrheit).
## Eine Quelle fuer die Basisansicht, ihren Verifier und die Bildbelege.
## Rueckgabe: {"position": Vector3, "rotation": Vector3} fuer den Figurknoten (Drehpunkt an den Fuessen).

const BASE_NAV := preload("res://scripts/meta/base_interior_navigation.gd")


static func pose(bed: Dictionary) -> Dictionary:
	var plane: Array = Array(bed.get("sleep_plane", [0.0, 0.0]))
	var position_3d := Vector3(float(plane[0]), 0.0, float(plane[1])) + Vector3.UP * float(bed.get("sleep_y", 0.4))
	var yaw: float = float(bed.get("rotation_y", 0.0))
	var kind: String = String(bed.get("visual_kind", ""))
	var field_bunk: bool = kind == "field_bunk"
	if field_bunk:
		position_3d += Vector3(0, 0, BASE_NAV.BUNK_SLEEP_PIVOT).rotated(Vector3.UP, yaw)
	elif kind == "modular_bed":
		# The authored sleeper's pivot is at the bed's foot end, not its
		# geometric centre. Preserve the original habitat's 0.36 m offset.
		position_3d += Vector3(0, 0, 0.36).rotated(Vector3.UP, float(int(bed.get("room_rotation", 0))) * PI * 0.5)
	var rotation := Vector3(-PI * 0.5 if field_bunk else 0.0, yaw, 0.0 if field_bunk else PI * 0.5)
	return {"position": position_3d, "rotation": rotation}
