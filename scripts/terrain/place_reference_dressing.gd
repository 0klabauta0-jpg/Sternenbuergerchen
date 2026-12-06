extends RefCounted
## Reuses the existing reviewed closed exterior family. Cold visual build only.
const SHELL = preload("res://scripts/terrain/frontier_closed_buildings.gd")
const PAD = preload("res://scripts/terrain/frontier_outpost_pad.gd")
const ROUNDED_ROOF = preload("res://scripts/terrain/frontier_rounded_roof.gd")
const PLACE_SCALE = preload("res://scripts/terrain/place_model_scale.gd")
const REFERENCE_ROOFS = preload("res://scripts/terrain/frontier_reference_roofs.gd")
## Grafikpass R2 (user decision 14.11.2026): landing pads are low raised
## objects again, not ground paint. Visual height only; the view lifts grid
## lines, units and craft on the covered cells by the same amount. Terrain
## height, walkability and landing rules are unchanged.
const PAD_DECK_TOP := 0.12
## N3 (29.11.2026): Tripo-Modelle auf den Einsatzkarten. Eintraege mit "dust": true bekommen den Staub-Shader (Grafik S1,
## Kontext "props" bzw. "outpost" fuer Gebaeude); Staubfarbe wie in der Einsatzansicht (Art-Profil, Bodenton).
## Gebaeude mit model_scale / model_rotation_y_deg: Modell skaliert und gedreht, Schild steht dann frei vor der Front (+Z).
## Optional "vertical_scale" preserves an authored horizontal span while calibrating clearance.
## Requisiten duerfen "tilt_degrees": [x, z] haben (schraeg liegendes Wrack). Nur Darstellung, Felder unveraendert.
const DUST = preload("res://scripts/terrain/frontier_model_dust.gd")
const ART_PROFILE = preload("res://scripts/terrain/frontier_art_profile.gd")
static func _apply_dust(model: Node3D, spec: Dictionary, context: String) -> void:
	if not bool(spec.get("dust", false)): return
	var block: Dictionary=DUST.load_block()
	if not DUST.is_enabled(block): return
	var opts: Dictionary=DUST.options_for(block,context,DUST.dust_color_for(ART_PROFILE.new()),spec)
	if spec.has("dust_base_y_model"): opts["ground_y_model"]=float(spec.get("dust_base_y_model",0.0))
	DUST.apply_to_model(model,opts)
## Begehbare Gebaeude (data/visual/gebaeude_innenraum.json): Dach-Knoten an die Schaltstelle gebaeude_dach.gd haengen.
const INNENRAUM = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const DACH = preload("res://scripts/terrain/gebaeude_dach.gd")
static func _register_roof(root: Node3D, holder: Array, path: String, index: int, center: Array, scale_factor: float, rotation_deg: float, model: Node3D) -> void:
	var entry: Dictionary=INNENRAUM.entry_for_model(path)
	if entry.is_empty(): return
	# Innenboden auf Gelaendehoehe: Figuren stehen im Gebaeude auf Standhoehe des Feldes (nicht im Boden versunken)
	if bool(entry.get("interior",false)): model.position.y-=float(entry.get("floor_local_m",0.0))*scale_factor
	if holder.is_empty():
		var ctrl: Node=DACH.new(); ctrl.name="GebaeudeDach"; root.add_child(ctrl); holder.append(ctrl)
	holder[0].call("add_building",{"id":"%s_%d"%[String(entry.get("id","")),index],"entry":entry,"center":Vector2(float(center[0]),float(center[1])),"scale":scale_factor,"rotation_deg":rotation_deg},model)
## Absturz Anflug 06.12.2026: Ein Modell, das nicht laedt (z. B. fehlende Texturen in der .pck), liefert null. Die Release-exe
## stuerzt bei instantiate() auf null ab (0xc0000005), die Editorversion meldet nur. Darum hier pruefen, melden und ueberspringen.
static func _instance_or_null(path: String) -> Node3D:
	var scene := load(path) as PackedScene
	var node: Node3D = scene.instantiate() as Node3D if scene != null else null
	if node == null: push_error("Ortsausstattung: Modell nicht ladbar, uebersprungen: " + path)
	return node
static func build(parent: Node3D, presentation: Dictionary) -> Dictionary:
	var root:=Node3D.new(); root.name="PlaceReferenceDressing"; parent.add_child(root)
	var blockers: Array=[]
	var restored_station := presentation.has("aschental_reference")
	var reference_roofs := restored_station or bool(presentation.get("frontier_reference_style", false))
	var roof_holder: Array=[]
	var index:=-1
	for spec: Dictionary in Array(presentation.get("structures",[])):
		index+=1
		var center: Array=spec.get("center",[0,0])
		var dimensions: Array=spec.get("size",[4,1.5,3])
		var size:=Vector3(float(dimensions[0]),float(dimensions[1]),float(dimensions[2]))
		var elevation := float(spec.get("terrain_height_level", 0)) * float(presentation.get("height_step", 0.5))
		var bounds:=AABB(Vector3(float(center[0])-size.x*.5,elevation,float(center[1])-size.z*.5),size)
		# Optional own exterior model (14.11.2026, Freihafen kit): same footprint, front towards +Z.
		var model_path:=String(spec.get("model",""))
		if model_path!="" and ResourceLoader.exists(model_path) and (spec.has("model_scale") or spec.has("model_rotation_y_deg") or bool(spec.get("field_metres",false))):
			var model_scale: float=PLACE_SCALE.world_scale(spec,"model_scale","model")
			var placed: Node3D=_instance_or_null(model_path)
			if placed==null: continue
			placed.name=String(spec.get("id","Building")); root.add_child(placed)
			placed.position=Vector3(float(center[0]),elevation,float(center[1]))
			placed.rotation_degrees.y=float(spec.get("model_rotation_y_deg",0.0))
			placed.scale=Vector3.ONE*model_scale
			_apply_dust(placed,spec,"outpost")
			if not reference_roofs or not REFERENCE_ROOFS.fit_building(placed, model_path):
				_add_rounded_roof(placed, spec.get("rounded_roof", []))
			_register_roof(root,roof_holder,model_path,index,center,model_scale,float(spec.get("model_rotation_y_deg",0.0)),placed)
			var front:=Label3D.new(); front.name="ExteriorIdentification_"+placed.name; front.text=String(spec.get("name",""))
			front.font_size=48; front.pixel_size=size.x*0.00040; front.outline_size=0; front.modulate=Color("3a4a4c")
			# Schild an der echten Front des Modells (+Z-Kante der Huelle), Hoehe 0,9 x Modellhoehe ueber dem Gelaende
			var placed_box: AABB=mesh_bounds(placed,root)
			front.position=Vector3(float(center[0]),elevation+float(spec.get("sign_height",maxf(placed_box.end.y-elevation,0.3)*0.9)),placed_box.end.z+0.02); root.add_child(front)
			blockers.append(placed_box)
			continue
		if model_path!="" and ResourceLoader.exists(model_path):
			var model: Node3D=_instance_or_null(model_path)
			if model==null: continue
			model.name=String(spec.get("id","Building")); root.add_child(model)
			model.position=Vector3(float(center[0]),elevation,float(center[1]))
			var sign:=Label3D.new(); sign.name="ExteriorIdentification"; sign.text=String(spec.get("name",""))
			sign.font_size=48; sign.pixel_size=size.x*0.00040; sign.outline_size=0; sign.modulate=Color("3a4a4c")
			sign.position=Vector3(0.0,float(spec.get("sign_height",size.y*0.9)),size.z*0.5+0.02); model.add_child(sign)
			blockers.append(mesh_bounds(model,root))
			continue
		var shell: Node3D=SHELL.new(); shell.name=String(spec.get("id","Building")); root.add_child(shell)
		shell.call("build",bounds,bool(spec.get("hall",false)))
		var label: Label3D=shell.get_node_or_null("ExteriorIdentification")
		if label!=null: label.text=String(spec.get("name",""))
		blockers.append(mesh_bounds(shell,root))
	for spec: Dictionary in Array(presentation.get("props",[])):
		index+=1
		var path:=String(spec.get("path",""))
		if not ResourceLoader.exists(path): continue
		var prop: Node3D=_instance_or_null(path)
		if prop==null: continue
		root.add_child(prop)
		var position: Array=spec.get("center",[0,0])
		prop.position=Vector3(float(position[0]),float(spec.get("elevation",0.0)),float(position[1]))
		# Katalogmass (field_metres) oder Altbestand der Karte: place_model_scale.gd (model_scale_contract.md).
		var scale_factor: float = PLACE_SCALE.world_scale(spec)
		prop.scale = Vector3(scale_factor, scale_factor * float(spec.get("vertical_scale", 1.0)), scale_factor)
		var site_id := String(spec.get("resource_site_id", ""))
		if not site_id.is_empty():
			prop.name = "ResourceVisual_" + site_id
		prop.rotation_degrees.y=float(spec.get("rotation_degrees",0.0))
		var tilt: Array=spec.get("tilt_degrees",[])
		if tilt.size()==2:
			prop.rotation_degrees.x=float(tilt[0]); prop.rotation_degrees.z=float(tilt[1])
		_apply_dust(prop,spec,"props")
		if restored_station and String(spec.get("asset", "")) == "aschental_pumpstation":
			REFERENCE_ROOFS.fit_station(prop)
		elif not reference_roofs or not REFERENCE_ROOFS.fit_building(prop, path):
			_add_rounded_roof(prop, spec.get("rounded_roof", []))
		_register_roof(root,roof_holder,path,index,position,scale_factor,float(spec.get("rotation_degrees",0.0)),prop)
		_register_prop_roofs(root, roof_holder, spec, prop, index)
		blockers.append(mesh_bounds(prop,root))
		if String(spec.get("asset", "")) == "sat_wreck" or not site_id.is_empty():
			# Playtest 06.12.2026 (Punkt 14): ueber dem Satellitenwrack eine hohe Rauchsaeule, damit man das Ziel ohne Dauerbeschriftung von weit findet.
			load("res://scripts/terrain/wreck_smoke.gd").attach_to(prop, root, "column" if String(spec.get("asset", "")) == "sat_wreck" else "grey")
	for spec: Dictionary in Array(presentation.get("pads",[])):
		var pad: Node3D=PAD.new(); root.add_child(pad)
		var center: Array=spec.get("center",[0,0]); var size: Array=spec.get("size",[5,4])
		pad.call("build",Vector2(float(center[0]),float(center[1])),Vector2(float(size[0]),float(size[1])),String(spec.get("name","PAD")))
		pad.scale.y=PAD_DECK_TOP/PAD.DECK_HEIGHT; pad.position.y=float(spec.get("elevation", 0.0))
		pad.call("use_raised_deck_shadows")
	for spec: Dictionary in presentation.get("cargo_lifts",[]):
		var lift=load("res://scripts/terrain/polisa_cargo_lift_visual.gd").new()
		lift.name=String(spec.get("id","CargoLift"));root.add_child(lift)
		var center:Array=spec.get("center",[0,0])
		lift.position=Vector3(float(center[0]),0.0,float(center[1]))
		lift.call("set_stationary_state",{}, {})
	return {"root":root,"blockers":blockers,"dach":roof_holder[0] if not roof_holder.is_empty() else null}
static func _register_prop_roofs(root: Node3D, holder: Array, spec: Dictionary, prop: Node3D, index: int) -> void:
	for zone: Dictionary in spec.get("roof_zones", []):
		var bounds: Array = zone.get("bounds", [])
		if bounds.size() != 4:
			continue
		if holder.is_empty():
			var controller: Node = DACH.new()
			controller.name = "GebaeudeDach"
			root.add_child(controller)
			holder.append(controller)
		holder[0].add_building({
			"id": "%s_%d" % [zone.node, index],
			"entry": {"roof_node": zone.node, "footprint_local_m": bounds},
			"center": Vector2(prop.position.x, prop.position.z),
			"scale": prop.scale.x,
			"rotation_deg": prop.rotation_degrees.y,
		}, prop)


static func _add_rounded_roof(visual: Node3D, profile: Array) -> void:
	if profile.size() != 2:
		return
	var roof := visual.find_child("Dach", true, false) as Node3D
	if roof == null:
		return
	var bounds := mesh_bounds(roof, visual)
	var plan := Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
	ROUNDED_ROOF.add_cover(roof, visual, plan, float(profile[0]), float(profile[1]))


static func mesh_bounds(node: Node3D, root: Node3D) -> AABB:
	var bounds:=AABB(); var initialized:=false
	var stack: Array[Node]=[node]
	while not stack.is_empty():
		var current: Node=stack.pop_back()
		if current is MeshInstance3D and current.mesh!=null:
			var box: AABB=current.mesh.get_aabb()
			var transform: Transform3D=root.global_transform.affine_inverse()*current.global_transform
			for corner in range(8):
				var point: Vector3=transform*box.get_endpoint(corner)
				if not initialized: bounds=AABB(point,Vector3.ZERO); initialized=true
				else: bounds=bounds.expand(point)
		for child in current.get_children(): stack.append(child)
	return bounds
