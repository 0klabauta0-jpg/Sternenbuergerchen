extends Node3D
## Editor E4: kleines Landepad als Palette-Objekt. Dieselbe Pad-Darstellung wie die Außenposten und die Heimatbasis
## (frontier_outpost_pad.gd, Maße und Deckhöhe aus data/visual/outpost_structure_models.json, extras kind "pad"):
## flaches Deck, begehbar, keine Sichtsperre. Die Szene steht in der Mitte des Feldes, Unterkante auf der Feldhöhe.
const PAD_SCRIPT: GDScript = preload("res://scripts/terrain/frontier_outpost_pad.gd")
const SIZE: Vector2 = Vector2(3.4, 4.2)
const DECK_TOP: float = 0.03
const DESIGNATION: String = "PAD 01"


func _init() -> void:
	var pad: Node3D = PAD_SCRIPT.new()
	pad.call("build", Vector2.ZERO, SIZE, DESIGNATION)
	pad.scale.y = DECK_TOP / float(PAD_SCRIPT.DECK_HEIGHT)
	pad.position.y = -0.02
	pad.call("use_raised_deck_shadows")
	pad.name = "Pad"
	add_child(pad)
