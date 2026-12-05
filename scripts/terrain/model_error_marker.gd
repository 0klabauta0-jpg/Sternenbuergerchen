extends RefCounted
## Fehlermarke fuer eine Einheit oder ein Objekt ohne ladbares Modell (docs/dev/model_scale_contract.md, Restplan
## Modellgroessen Schritt 5). Ersetzt die 2D-Notfallkarten astronautA/B und die Kapsel: statt einer alten Figur, die
## wie ein gueltiges Modell aussieht, steht ein auffaelliger Warnpfeiler in Personengroesse (1,8 m) mit Aufschrift.
## Nur Darstellung. Einhaengen in terrain_map_3d_view.gd ist offen (Teil 2, Datei gehoert gerade einer anderen Sitzung).
const FIELD_SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
const KIND := "model_error_marker"
const HEIGHT_M := 1.8
const COLOR := Color(0.95, 0.38, 0.08)


## reason: kurzer Grund fuer Log und Meta (z. B. "kein Modelleintrag: unit_7").
static func build(reason: String, units_per_meter: float = FIELD_SCALE.UNITS_PER_METER) -> Node3D:
	var height := HEIGHT_M * units_per_meter
	var root := Node3D.new()
	root.name = "ModelErrorMarker"
	root.set_meta("unit_body_visual_kind", KIND)
	root.set_meta("model_error_reason", reason)
	var pillar := MeshInstance3D.new()
	pillar.name = "Pillar"
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.45, 1.0, 0.45) * height
	pillar.mesh = mesh
	pillar.position.y = height * 0.5
	pillar.rotation_degrees.z = 180.0
	var material := StandardMaterial3D.new()
	material.albedo_color = COLOR
	material.emission_enabled = true
	material.emission = COLOR
	material.emission_energy_multiplier = 0.6
	pillar.material_override = material
	root.add_child(pillar)
	var label := Label3D.new()
	label.name = "Label"
	label.text = "Modell fehlt"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.004 * height
	label.modulate = COLOR
	label.outline_modulate = Color.BLACK
	label.position.y = height * 1.15
	root.add_child(label)
	push_warning("Fehlermarke statt Modell: %s" % reason)
	return root
