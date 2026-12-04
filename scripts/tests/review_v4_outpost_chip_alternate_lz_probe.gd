extends "res://scripts/tests/review_v4_outpost_chip_natural_probe.gd"
## Normal map click on the authored objective marker, not a placed/moved actor.
## The default landing marker is on a disconnected terrain component.
func _landing_target(map) -> Vector2:
 return map.get_marker_position("objective_point")
