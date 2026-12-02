extends "res://scripts/tests/mca_r2c_dropship_cards_verifier.gd"
## R06: transport fixture without 3D scene, to distinguish checkpoint results from visual asset failures.

func _run() -> void:
	_checkpoint_section()
	print("REVIEW_R06_CHECKPOINT passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)
