extends SceneTree
## SP1 (Task SP1_KAMPAGNE_ERSETZEN_2026_12_04): echter Spielerweg über einem ungültigen Basisstand.
## Weg 1: Hauptmenü-Szene -> Knopf "Kampagne" -> "Neue Kampagne" -> Ersetzen-Dialog, echter OK-Knopf -> Szenenwechsel ->
##        meta_layer_flow._ready (configure mit echter Sperre, Startstand) -> Datei lädt, Archiv liegt daneben, Sperre ist weg.
## Weg 2: laufende Kampagne, Basisstand wird ungültig, Pleite über den regulären _process-Takt -> Pleite-Bildschirm,
##        Knopf "Neue Kampagne" zweimal (Bestätigung) -> echter Szenenwechsel -> wie oben.
## Kein direkter Aufruf der Store-Hilfsfunktionen. Ausgangslage je Weg: gültiges JSON in ungültigem Schema
## (Fixture main_639a49d65 ohne Pflichtfeld craft).
## Nur im Wegwerfprofil: APPDATA unter %TEMP%\sb_*, SB_REVIEW2_USER_DIR = daraus folgender user://-Ordner; sonst Abbruch
## vor jedem Schreiben. Optional SB_SP1_SHOT_DIR (nur ohne --headless): Bildbelege vom Dialog und von der Heimatbasis.

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const STORE = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const MENU_PATH := "res://scenes/ui/main_menu.tscn"
const FLOW_PATH := "res://scenes/meta/meta_layer_test.tscn"
const FIXTURE := "res://scripts/tests/fixtures/main_639a49d65_checkpoint.json"
const LOCK_DIR := "user://campaigns/introduction/.campaign-checkpoint.lock"
const SCREEN_NAME := "CampaignBankruptcyScreen"

var _passed := 0
var _failed := 0
var _shot_dir := ""

func _init() -> void:
	# Synchron vor dem ersten Bild: ohne bestätigte Isolation beendet der Wächter den Prozess, bevor etwas schreibt.
	var verdict: Dictionary = GUARD.verdict_from_environment()
	if not bool(verdict.get("ok", false)):
		print("SP1_MENUEWEG refused: needs a throwaway profile (SB_REVIEW2_USER_DIR), nothing written. Reason: %s" % str(verdict.get("reason", "")))
		GUARD.require_isolated_user_data()
		return
	_shot_dir = OS.get_environment("SB_SP1_SHOT_DIR") if DisplayServer.get_name() != "headless" else ""
	call_deferred("_run")

func _run() -> void:
	print("SP1_MENUEWEG display=", DisplayServer.get_name(), " user_data=", OS.get_user_data_dir())
	root.size = Vector2i(1280, 720)
	if not _check(not FileAccess.file_exists(STORE.DEFAULT_PATH), "wegwerfprofil_ohne_basisstand", STORE.DEFAULT_PATH):
		_finish()
		return
	var payload: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if not _check(payload is Dictionary and Dictionary(payload).has("craft"), "fixture_lesbar", FIXTURE):
		_finish()
		return
	await _menu_path(Dictionary(payload))
	if current_scene != null and current_scene.scene_file_path == FLOW_PATH:
		await _bankruptcy_path(Dictionary(payload))
	else:
		_check(false, "bankrott_weg_ausgelassen_weil_menueweg_nicht_in_der_kampagne_endete", current_scene)
	_finish()

## Schreibt gültiges JSON mit ungültigem Schema (ohne craft); credits_delta macht die Prüfsumme je Weg eindeutig.
func _write_schema_invalid(payload: Dictionary, credits_delta: int) -> PackedByteArray:
	var broken: Dictionary = payload.duplicate(true)
	broken.erase("craft")
	broken.supply.credits = int(broken.supply.credits) + credits_delta
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(STORE.DEFAULT_PATH.get_base_dir()))
	var file := FileAccess.open(STORE.DEFAULT_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(broken, "\t", true))
	file.close()
	return FileAccess.get_file_as_bytes(STORE.DEFAULT_PATH)

# ---------- Weg 1: Hauptmenü ----------

func _menu_path(payload: Dictionary) -> void:
	var invalid_bytes := _write_schema_invalid(payload, 0)
	var invalid_sha := FileAccess.get_sha256(STORE.DEFAULT_PATH)
	var archive := _archive_for(invalid_sha)
	_check(STORE.load_checkpoint().get("reason") == "invalid_checkpoint", "menue_ausgangslage_schema_ungueltig", STORE.load_checkpoint().get("reason"))
	if root.has_meta("campaign_start_error"):
		root.remove_meta("campaign_start_error")
	if not _check(change_scene_to_file(MENU_PATH) == OK and await _wait_scene(MENU_PATH, null), "menue_szene_geladen", current_scene):
		return
	var menu: Node = current_scene
	await _frames(5)
	var campaign: Button = menu.find_child("CampaignButton", true, false)
	if not _check(campaign != null and campaign.is_visible_in_tree() and not campaign.disabled, "menue_knopf_kampagne_bedienbar", campaign):
		return
	campaign.pressed.emit()
	var new_button: Button = menu.get("_campaign_new_button")
	if not _check(new_button != null and new_button.is_visible_in_tree() and not new_button.disabled, "menue_knopf_neue_kampagne_bedienbar", new_button):
		return
	new_button.pressed.emit()
	var dialog: ConfirmationDialog = menu.get("_campaign_replace_dialog")
	_check(dialog != null and dialog.visible and current_scene == menu and dialog.title == "Kampagne ersetzen?", "menue_ersetzen_dialog_offen", dialog.title if dialog != null else null)
	_check(FileAccess.get_file_as_bytes(STORE.DEFAULT_PATH) == invalid_bytes and not FileAccess.file_exists(archive), "menue_dialog_aendert_noch_nichts", "")
	await _frames(20)
	await _shot("01_hauptmenue_ersetzen_dialog.png")
	dialog.get_ok_button().pressed.emit()
	if not _check(await _wait_scene(FLOW_PATH, menu), "menue_ok_fuehrt_in_die_kampagnenszene", current_scene.scene_file_path if current_scene != null else null):
		_check(false, "menue_startfehler", root.get_meta("campaign_start_error", ""))
		return
	await _frames(10)
	_check_started(current_scene, invalid_bytes, archive, "menue")
	await _settle_base(current_scene)
	await _shot("02_heimatbasis_nach_start.png")

# ---------- Weg 2: Pleite-Bildschirm ----------

func _bankruptcy_path(payload: Dictionary) -> void:
	var old_flow: Node = current_scene
	var runtime: Node = old_flow.get("_singleplayer_runtime")
	# Ausgangslage: der Basisstand ist (z. B. nach einem Formatwechsel) nicht mehr ladbar.
	var invalid_bytes := _write_schema_invalid(payload, -7)
	var invalid_sha := FileAccess.get_sha256(STORE.DEFAULT_PATH)
	var archive := _archive_for(invalid_sha)
	_check(STORE.load_checkpoint().get("reason") == "invalid_checkpoint", "pleite_ausgangslage_schema_ungueltig", STORE.load_checkpoint().get("reason"))
	# Pleite herbeiführen wie campaign_bankruptcy_verifier: Tanks leer, Konto unter dem Kreditrahmen.
	var tanks: Dictionary = runtime.get("_supply").get("_fuel_by_craft_id")
	for tank_id: String in tanks.keys(): tanks[tank_id] = 0.0
	runtime.call("charge_campaign_rescue_fee", int(runtime.call("get_campaign_credits")) + 1600)
	var screen: Node = null
	var deadline := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < deadline and screen == null:
		await process_frame
		screen = old_flow.get_node_or_null(SCREEN_NAME)
	if not _check(screen != null, "pleite_bildschirm_ueber_regulaeren_takt", int(runtime.call("get_campaign_credits"))):
		return
	_check(FileAccess.get_file_as_bytes(STORE.DEFAULT_PATH) == invalid_bytes and not FileAccess.file_exists(archive), "pleite_bildschirm_aendert_noch_nichts", "")
	var button: Button = screen.find_child("BankruptNewCampaign", true, false) as Button
	if not _check(button != null and not button.disabled, "pleite_knopf_neue_kampagne_bedienbar", button):
		return
	button.pressed.emit()
	_check(current_scene == old_flow and FileAccess.get_file_as_bytes(STORE.DEFAULT_PATH) == invalid_bytes, "pleite_erster_druck_nur_bestaetigung", "")
	button.pressed.emit()
	if not _check(await _wait_scene(FLOW_PATH, old_flow), "pleite_zweiter_druck_fuehrt_in_neue_kampagnenszene", current_scene):
		_check(false, "pleite_startfehler", root.get_meta("campaign_start_error", ""))
		return
	await _frames(10)
	_check_started(current_scene, invalid_bytes, archive, "pleite")
	var new_runtime: Node = current_scene.get("_singleplayer_runtime")
	_check(int(new_runtime.call("get_campaign_credits")) >= 0 and not bool(current_scene.call("is_campaign_bankrupt")), "pleite_neue_kampagne_ohne_schulden", int(new_runtime.call("get_campaign_credits")))

# ---------- gemeinsame Prüfungen ----------

func _check_started(flow: Node, invalid_bytes: PackedByteArray, archive: String, label: String) -> void:
	var start: RefCounted = flow.get("_campaign_start")
	_check(String(start.get("error_message")).is_empty() and not root.has_meta("campaign_start_error") and current_scene == flow, label + "_start_ohne_fehlermeldung", start.get("error_message"))
	_check(bool(flow.call("is_campaign_start")) and String(flow.get_meta("player_roster_source", "")) == "campaign_new", label + "_neue_kampagne_gestartet", flow.get_meta("player_roster_source", ""))
	var saved: Dictionary = Dictionary(flow.get_meta("campaign_checkpoint_result", {}))
	_check(bool(saved.get("ok", false)), label + "_startstand_geschrieben", saved)
	var loaded: Dictionary = STORE.load_checkpoint()
	_check(bool(loaded.get("ok", false)), label + "_basisstand_laedt_gueltig", loaded.get("reason", ""))
	_check(FileAccess.file_exists(archive) and FileAccess.get_file_as_bytes(archive) == invalid_bytes, label + "_archiv_bytegleich_daneben", archive.get_file())
	_check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(LOCK_DIR)) and not DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(STORE.DEFAULT_PATH)), label + "_sperrordner_wieder_weg", LOCK_DIR)

func _archive_for(sha: String) -> String:
	return STORE.DEFAULT_PATH.trim_suffix(".json") + ".retired-" + sha + ".json"

func _wait_scene(path: String, previous: Node) -> bool:
	var deadline: int = Time.get_ticks_msec() + 180000
	while Time.get_ticks_msec() < deadline:
		if current_scene != null and current_scene != previous and current_scene.scene_file_path == path and current_scene.is_node_ready():
			return true
		await process_frame
	return false

func _settle_base(flow: Node) -> void:
	var presenter: Node = flow.get_node("HomebaseScreen").get("_operations_presenter")
	var base_button: Button = presenter.find_child("Navigate_base", true, false) if presenter != null else null
	if base_button != null:
		base_button.pressed.emit()
	await _frames(60 if not _shot_dir.is_empty() else 5)

func _shot(file_name: String) -> void:
	if _shot_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image.get_size() != Vector2i(1280, 720):
		image.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	var target := _shot_dir.path_join(file_name)
	var error := image.save_png(target)
	print("SP1_MENUEWEG_BILD ", target, " ", image.get_size(), " error=", error)

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _check(value: bool, name: String, detail: Variant) -> bool:
	if value:
		_passed += 1
		print("PASS: " + name)
	else:
		_failed += 1
		print("FAIL: " + name + " " + str(detail))
	return value

func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 and _passed > 0 else 1)
