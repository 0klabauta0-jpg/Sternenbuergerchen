extends "res://scripts/tests/playtest_bedienfaelle_landing_base.gd"
## Playtest 01.12.2026, Vorrang 1 (Fall 1 in docs/tasks/PLAYTEST_BEDIENFAELLE_2026_12_04.md):
## "Nach dem Laden der Einsatzkarte steht das eigene Schiff zunaechst mitten auf der Karte; beim Start des
## Landeanflugs verschwindet es dort und erscheint am Kartenrand."
## Messende Probe ueber den echten Kampagnenweg (Basis -> Orbit -> Quantum -> Anflug -> Einsatzkarte -> LZ -> Absetzen,
## wie mission_dropship_reland_probe). Je Bild werden Lage und Sichtbarkeit des 3D-Schiffsknotens in der Hauptansicht
## protokolliert (Weltlage in der Ebene der Karte, Knoten im 3D-Raum), vom Laden der Einsatzkarte bis zur Landung.
## Pruefungen:
##  A) Solange das Schiff vor dem Anflug sichtbar ist, liegt es nicht im Inneren der Karte (Abstand zum Kartenrand
##     hoechstens EDGE_BAND des kleineren Kartenmasses oder ausserhalb).
##  B) Kein sichtbarer Sprung: Zwischen zwei Bildern (auch ueber kurzes Ausblenden <= HIDE_GAP_FRAMES hinweg) bewegt
##     sich das sichtbare Schiff in der Ebene hoechstens um MAX_STEP_WORLD.
## Schreibt Kampagnenstaende nur in ein Wegwerfprofil (review2_isolated_user_guard).
## Schlusszeile: SCHIFF_ANFLUG_SPRUNG passed=N failed=M

## Breite des Randbands als Anteil des kleineren Kartenmasses: ein Schiff darin gilt als "am Kartenrand".
const EDGE_BAND: float = 0.08
## Zulaessige Ortsaenderung je Bild in Welteinheiten (Ebene). Reiseflug DROP_SHIP_SPEED 1200/s bei time_scale 4 und
## einem Bild von bis zu 1/10 s ergibt 480; Reserve fuer einzelne lange Bilder headless: 900. Der gemeldete Sprung
## (Kartenmitte -> Rand) betraegt auf satellite_crash_site mehrere tausend Einheiten.
const MAX_STEP_WORLD: float = 900.0
const HIDE_GAP_FRAMES: int = 30

var _samples: Array = []
var _sampling: bool = false
var _drop_pressed_frame: int = -1
var _frame: int = 0
var _map_bounds: Rect2 = Rect2()

func _sample() -> void:
	if not _sampling or not is_instance_valid(_flow):
		return
	var mission: Node = _flow.get("_active_mission")
	if mission == null or not is_instance_valid(mission):
		return
	_frame += 1
	var controller: Node = mission.get_node_or_null("TacticalController")
	var view: Node = mission.get_node_or_null("Primary3DView")
	if controller == null or view == null:
		return
	if _map_bounds.size.x <= 1.0:
		_map_bounds = Rect2(controller.call("_get_map_world_bounds"))
	var payload: Dictionary = Dictionary(view.get("_drop_payload"))
	var nodes: Dictionary = Dictionary(view.get("_dropship_visual_nodes_by_id"))
	var entry_world := Vector2.INF
	var entry_visible := false
	var state := ""
	for entry_variant in Array(payload.get("dropship_visuals", [])):
		var entry: Dictionary = Dictionary(entry_variant)
		var craft: String = String(entry.get("craft_id", ""))
		if craft != _craft_id and craft != "mission_drop_sequence":
			continue
		entry_visible = bool(entry.get("dropship_visible", false))
		entry_world = Vector2(entry.get("dropship_position", Vector2.INF))
		state = String(entry.get("state", ""))
		break
	var node_visible := false
	var node_pos := Vector3.INF
	for key in nodes.keys():
		var node: Variant = nodes[key]
		if node == null or not is_instance_valid(node):
			continue
		if not String(key).contains(_craft_id) and String(key) != _craft_id and nodes.size() > 1:
			continue
		node_visible = (node as Node3D).is_visible_in_tree()
		node_pos = (node as Node3D).global_position
		break
	var card: Dictionary = controller.call("_find_mission_dropship_card_entry", _craft_id)
	_samples.append({
		"frame": _frame,
		"after_drop": _drop_pressed_frame >= 0,
		"visible": node_visible and entry_visible,
		"world": entry_world,
		"node": node_pos,
		"state": state,
		"card_state": String(card.get("state", "")),
		"phase": String(controller.get("_drop_sequence_phase")),
	})

## Der Spieler betrachtet die Karte, bevor er die Landezone setzt. Nach dem geerbten Warten auf "waiting" verweilt die
## Probe deshalb DWELL_FRAMES Bilder auf der geladenen Karte, bevor der LZ-Klick folgt.
const DWELL_FRAMES: int = 180

func _wait(predicate: Callable, milliseconds: int, label: String) -> bool:
	var ok: bool = await super._wait(predicate, milliseconds, label)
	if ok and label.ends_with("actual outbound transit reaches waiting craft"):
		for i in DWELL_FRAMES:
			await process_frame
			if i == DWELL_FRAMES - 60 and DisplayServer.get_name() != "headless":
				# Fuer das Belegbild die Kamera auf die Lage richten, an der der alte Ersatzeintrag das Schiff zeigte.
				var mission: Node = _flow.get("_active_mission")
				var controller: Node = mission.get_node("TacticalController")
				mission.get_node("Primary3DView").call("focus_world_position", Vector2(controller.call("_get_drop_staging_position")))
			if i == DWELL_FRAMES - 30:
				_save_evidence("vor_anflug")
	return ok

## Belegbild nur ohne --headless: Aufruf mit "-- --beleg=<ordner>"; das Bild zeigt die Karte vor dem LZ-Klick.
func _save_evidence(tag: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--beleg="):
			var image: Image = root.get_texture().get_image()
			var path := arg.trim_prefix("--beleg=").path_join("schiff_%s_%dx%d.png" % [tag, image.get_width(), image.get_height()])
			print("PROBE_BELEG ", path, " ", image.save_png(path))

func _landing_target(map) -> Vector2:
	var target: Vector2 = super._landing_target(map)
	# _landing_target wird direkt vor LZ-Klick und "Absetzen" gefragt; danach beginnt der Anflug.
	_drop_pressed_frame = _frame
	return target

func _run() -> void:
	if not await _prepare_campaign():
		await _end(); return
	process_frame.connect(_sample)
	_sampling = true
	var landed: bool = await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json")
	_sampling = false
	process_frame.disconnect(_sample)
	_check(landed, "Echter Anflug und Landung auf satellite_crash_site")
	_evaluate()
	await _end()

func _evaluate() -> void:
	print("PROBE_MAP_BOUNDS ", _map_bounds, " samples=", _samples.size(), " drop_frame=", _drop_pressed_frame)
	var band: float = minf(_map_bounds.size.x, _map_bounds.size.y) * EDGE_BAND
	var inner: Rect2 = _map_bounds.grow(-band)
	var pre_visible := 0
	var pre_inside := 0
	var first_inside: Dictionary = {}
	var max_step := 0.0
	var max_step_at: Dictionary = {}
	var last_visible: Dictionary = {}
	var last_state_key := ""
	for sample: Dictionary in _samples:
		var key := "%s/%s/%s/%s" % [str(sample.visible), sample.state, sample.card_state, sample.phase]
		if key != last_state_key:
			print("PROBE_STATE frame=%d after_drop=%s visible=%s world=%s state=%s card=%s phase=%s" % [sample.frame, str(sample.after_drop), str(sample.visible), str(sample.world), sample.state, sample.card_state, sample.phase])
			last_state_key = key
		if not bool(sample.visible) or not Vector2(sample.world).is_finite():
			continue
		if not bool(sample.after_drop):
			pre_visible += 1
			if inner.has_point(Vector2(sample.world)):
				pre_inside += 1
				if first_inside.is_empty(): first_inside = sample
		if not last_visible.is_empty() and int(sample.frame) - int(last_visible.frame) <= HIDE_GAP_FRAMES:
			var step: float = Vector2(sample.world).distance_to(Vector2(last_visible.world))
			if step > max_step:
				max_step = step
				max_step_at = {"from": last_visible, "to": sample}
		last_visible = sample
	print("PROBE_PRE visible_frames=%d inside_frames=%d first_inside=%s" % [pre_visible, pre_inside, str(first_inside)])
	print("PROBE_MAX_STEP %.1f at %s" % [max_step, str(max_step_at)])
	_check(_samples.size() > 30 and _drop_pressed_frame > 0, "Probe hat Bilder vor und nach dem Anflugstart (%d Bilder, Anflug ab Bild %d)" % [_samples.size(), _drop_pressed_frame])
	_check(pre_inside == 0, "A: vor dem Anflug steht kein sichtbares Schiff im Karteninneren (%d von %d sichtbaren Bildern innen, Randband %.0f)" % [pre_inside, pre_visible, band])
	_check(max_step <= MAX_STEP_WORLD, "B: kein sichtbarer Sprung des Schiffs (groesster Schritt %.0f, Grenze %.0f)" % [max_step, MAX_STEP_WORLD])

func _end() -> void:
	print("SCHIFF_ANFLUG_SPRUNG passed=%d failed=%d" % [_passed, _failed])
	await _finish()
