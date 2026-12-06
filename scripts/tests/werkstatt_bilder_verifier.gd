extends SceneTree
## RRR_WERKSTATT_BILDER_2026_12_06: jeder Werkstatt-Eintrag (Herstellen, Entwickeln) zeigt ein gueltiges Renderbild oder steht
## ausdruecklich auf der Platzhalterliste (dann ruhiges Strichzeichen in TERMINAL_TEXT). Renderbilder sind ungetoent, haben einen
## durchsichtigen Grund und keine pinken oder weissen Flaechen (fehlende Textur, Importfehler).
## Echter Bildschirm, echter Kampagnenstand, kopflos; Werkstatt ueber den Leisteneintrag geoeffnet.
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print(("PASS: " if value else "FAIL: ") + label)


## Anteil pinker (Magenta, Godot-Fehlertextur) und flach weisser, deckender Pixel; Anteil durchsichtiger Pixel.
func _pixel_stats(texture: Texture2D) -> Dictionary:
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		return {"ok": false}
	if image.is_compressed():
		image.decompress()
	var pink := 0
	var white := 0
	var clear := 0
	var total := 0
	var step: int = maxi(1, image.get_width() / 64)
	var x_min: int = image.get_width()
	var x_max: int = -1
	for y in range(0, image.get_height(), step):
		for x in range(0, image.get_width(), step):
			var c: Color = image.get_pixel(x, y)
			total += 1
			if c.a < 0.05:
				clear += 1
				continue
			x_min = mini(x_min, x)
			x_max = maxi(x_max, x)
			if c.r > 0.85 and c.b > 0.85 and c.g < 0.35:
				pink += 1
			if c.r > 0.96 and c.g > 0.96 and c.b > 0.96 and c.a > 0.95:
				white += 1
	return {"ok": true, "pink": float(pink) / total, "white": float(white) / total, "clear": float(clear) / total, "size": image.get_size(),
		"span": float(maxi(0, x_max - x_min)) / float(image.get_width())}


func _run() -> void:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	for i in 4:
		await process_frame
	flow.set("_current_meta_view", "homebase")
	var screen: Node = flow.get_node("HomebaseScreen")
	var presenter: Node = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	for i in 6:
		await process_frame
	var workshop: Button = presenter.find_child("BaseAction_workshop", true, false) as Button
	workshop.pressed.emit()
	for i in 6:
		await process_frame
	var services: Control = presenter.get("_services_view")
	_check(String((presenter.get("_shell_drawer") as Control).call("current_id")) == "workshop", "Werkstatt ist offen")
	var constants: Dictionary = (services.get_script() as Script).get_script_constant_map()
	var renders: Dictionary = constants.get("WORKSHOP_RENDERS", {})
	var placeholders: Array = constants.get("WORKSHOP_RENDER_PLACEHOLDERS", [])
	var seen := 0
	var rendered: Array = []
	var spans: Dictionary = {}
	var placeholder_ids: Array = []
	for key: String in (services.get("_campaign_buttons") as Dictionary):
		var entry: Dictionary = services.get("_campaign_buttons")[key]
		var operation: String = String(entry.operation)
		if operation not in ["campaign_fabricate", "campaign_research"]:
			continue
		seen += 1
		var payload: Dictionary = entry.payload
		var id: String = String(payload.get("blueprint_id", payload.get("research_id", "")))
		var title: String = (entry.title_label as Label).text
		var picture: TextureRect = (entry.card as Control).find_child("CardPicture", true, false) as TextureRect
		_check(picture != null and picture.texture != null, "%s (%s): Karte hat ein Bild" % [title, id])
		if picture == null or picture.texture == null:
			continue
		_check(renders.has(id) != placeholders.has(id), "%s (%s): genau eines von Renderbild oder Platzhalterliste" % [title, id])
		if renders.has(id):
			rendered.append(id)
			var path: String = String(renders[id])
			_check(ResourceLoader.exists(path) and String(picture.get_meta("workshop_render", "")) == path, "%s: Renderbild %s geladen" % [title, path.get_file()])
			_check(picture.modulate == Color.WHITE, "%s: Renderbild ungetoent" % title)
			var stats: Dictionary = _pixel_stats(picture.texture)
			_check(bool(stats.ok) and (stats.size as Vector2i).x >= 128, "%s: Bild lesbar, mindestens 128 px (%s)" % [title, str(stats.get("size", "-"))])
			if bool(stats.ok):
				spans[id] = float(stats.span)
				_check(float(stats.pink) < 0.002, "%s: keine pinken Flaechen (%.3f)" % [title, float(stats.pink)])
				_check(float(stats.white) < 0.05, "%s: keine weissen Flaechen (%.3f)" % [title, float(stats.white)])
				_check(float(stats.clear) > 0.15, "%s: durchsichtiger Grund wie die Lager-Symbole (%.2f)" % [title, float(stats.clear)])
		else:
			placeholder_ids.append(id)
			# UI_BAUKASTEN_2026_12_06: im Panzerplatte-Pilot ist die ruhige Farbe die gedaempfte Kitschrift statt Terminalgruen.
			var calm: Color = Color(UiKit.TEXT_MUTED, UiTokens.TERMINAL_TEXT.a) if UiKit.is_active(picture) else UiTokens.TERMINAL_TEXT
			_check(picture.modulate == calm, "%s: Platzhalter als ruhiges Strichzeichen (TERMINAL_TEXT, im Kit gedaempfte Kitschrift)" % title)
	_check(seen >= 10, "Werkstatt-Eintraege gefunden (%d)" % seen)
	for id: String in ["assault_rifle", "light_armor", "medium_armor"]:
		_check(rendered.has(id), "Renderbild vorhanden fuer %s" % id)
	# Nutzerwahl 06.12.2026: Werkzeuge zeigen vorlaeufig die Kenney-Pistole, nur der Rucksack bleibt Platzhalter.
	for id: String in ["mining_tool", "salvage_tool"]:
		_check(rendered.has(id) and String(renders.get(id, "")).ends_with("kenney_space-kit/Models/GLTF format/icon_weapon_gun.png"), "Vorlaeufiges Kenney-Pistolenbild fuer %s" % id)
	_check(placeholder_ids.has("backpack_recycling"), "Rucksack bleibt Platzhalter")
	# Massstab: Die Pistole ist sichtbar kleiner als das Sturmgewehr, glaubhaft etwa ein Drittel seiner Laenge (Render-Massstab 0.35).
	var rifle_span: float = float(spans.get("assault_rifle", 0.0))
	for id: String in ["mining_tool", "salvage_tool"]:
		var ratio: float = float(spans.get(id, 0.0)) / rifle_span if rifle_span > 0.0 else 0.0
		_check(ratio >= 0.25 and ratio <= 0.5, "Pistole bei %s im Pistolenmassstab: %.2f der Gewehrbreite (erwartet 0.25 bis 0.5)" % [id, ratio])
	print("WERKSTATT_RENDER: ", rendered)
	print("WERKSTATT_PLATZHALTER: ", placeholder_ids)
	flow.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 and passed > 0 else 1)
