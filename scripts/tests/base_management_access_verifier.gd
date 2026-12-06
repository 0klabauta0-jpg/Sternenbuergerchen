extends SceneTree
var checks:=0
var failures:=0
func _init()->void:call_deferred("_run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL: ",label)
	else:print("PASS: ",label)
func _run()->void:
	root.size=Vector2i(1280,720)
	load("res://scripts/meta/game_start_contract.gd").request_start(self,"campaign","new")
	var flow:Node=load("res://scenes/meta/meta_layer_test.tscn").instantiate();root.add_child(flow);await process_frame
	var screen:Node=flow.get_node("HomebaseScreen")
	screen.request_operation("navigate",{"mode":"base"})
	var presenter:Node=screen.get("_operations_presenter")
	# O5b (Rahmen E1): die Unterpunkte stehen als Eintraege der Leiste (UiShellRail) unter Basis, immer offen, ohne Klappknopf.
	var rail:Control=presenter.get("_shell_rail")
	var sub_ids:Array=["build","workshop","inventory","data"]
	var rail_ids:Array=rail.call("entry_ids")
	var subs_ok:=rail_ids.find("base")>=0
	for index in sub_ids.size():
		subs_ok=subs_ok and rail_ids.find(sub_ids[index])==rail_ids.find("base")+1+index and String(rail.call("parent_of",sub_ids[index]))=="base"
	check(subs_ok,"base submenu is unfolded directly below Basis")
	for i in 12:await process_frame
	var bar_rect:=Rect2()
	for id:String in sub_ids:
		var entry:Button=rail.call("entry_button",id)
		if not entry.is_visible_in_tree():continue
		bar_rect=entry.get_global_rect() if not bar_rect.has_area() else bar_rect.merge(entry.get_global_rect())
	check(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(bar_rect),"expanded submenu stays within the 1280 viewport")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("C:/dev/SternenBuergerchen/output/compact_team_20261110/base_submenu.png")
	var motion:=InputEventMouseMotion.new()
	motion.position=Vector2(1100,300)
	root.push_input(motion)
	await create_timer(0.2).timeout
	check((rail.call("entry_button","build") as Button).is_visible_in_tree(),"leaving the navigation keeps the submenu open")
	check(presenter.find_child("ToggleSubmenu_base",true,false)==null,"E1: no fold toggle, the submenu is always open")
	var full_size:=true
	for id:String in sub_ids:
		if id=="inventory" or id=="data":continue  # 01.12.2026: Datenterminal ist weg (Verwaltung in Polisa). A2: Lager ist ein unsichtbares Ziel (der Weg steht unten); sichtbar ist "Leute & Material".
		var entry_rect:Rect2=(rail.call("entry_button",id) as Button).get_global_rect()
		full_size=full_size and entry_rect.size.x>=32 and entry_rect.size.y>=32
	check(full_size,"every submenu entry has a full-size click area")
	var actions:Dictionary={}
	for id:String in sub_ids:
		var entry:Button=rail.call("entry_button",id)
		actions[String(entry.get_meta("nav_label",""))]=entry
	check(actions.has("Bauen") and actions.has("Werkstatt") and actions.has("Datenterminal"),"base exposes build workshop and upload directly")
	var before:Dictionary=flow.get("_singleplayer_runtime").get("_supply").export_state()
	actions["Datenterminal"].pressed.emit()
	check((rail.call("entry_button","build") as Button).is_visible_in_tree(),"choosing a submenu entry keeps the submenu open")
	var services:Node=presenter.get("_services_view")
	check(services.is_visible_in_tree() and services.get("_section")=="data","actual data-terminal button opens canonical upload view")
	check(services.get("_campaign_buttons").campaign_upload.button.is_visible_in_tree(),"upload location stays discoverable without a chip")
	check(services.get("_campaign_buttons").campaign_upload.button.disabled,"empty data terminal cannot fake upload")
	check(services.get("_section_note").text.contains("Keine geborgenen"),"empty terminal explains missing data without requiring tooltip")
	var snapshot:Dictionary=services.get("_snapshot").duplicate(true)
	var display_snapshot:Dictionary=snapshot.duplicate(true)
	display_snapshot.campaign.jobs.satellite_recovery.status="failed"
	services.set("_snapshot",display_snapshot);services.call("_apply_section")
	check(services.get("_section_note").text.contains("fehlgeschlagen") and services.get("_section_note").text.contains("Smart Mobile"),"failed mission projection explains empty terminal and real retry route")
	services.set("_snapshot",snapshot);services.call("_apply_section")
	flow.call("_refresh_singleplayer_services")
	check(not flow.get("_singleplayer_services").visible,"full management page does not also show duplicate floating supply panel")
	flow.get("_campaign_tutorial").refresh()
	check(not flow.get("_campaign_tutorial").visible,"upload page keeps global tutorial clear of actual upload action")
	if DisplayServer.get_name()!="headless":
		for i in 12:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("C:/dev/SternenBuergerchen/output/flugdeck_20261110/datenterminal.png")
	presenter.call("_open_base_management","workshop")
	for action:Dictionary in services.get("_campaign_buttons").values():
		if String(action.operation)=="campaign_fabricate":check(action.button.visible and action.button.disabled,"locked blueprint visible and disabled")
	var rejected:Dictionary=screen.request_operation("campaign_fabricate",{"blueprint_id":"assault_rifle"})
	check(not rejected.get("ok",false) and String(rejected.get("reason",""))=="blueprint_locked","canonical request reaches owner blueprint gate")
	presenter.call("_open_base_management","build")
	# Playtest 06.12.2026: vor der Pilotenrettung keine Karte "Zweites Landepad" (kein Story-Vorgriff); Bauen bleibt abgelehnt.
	check(not services.get("_campaign_buttons").campaign_build_pad.button.visible,"unearned second pad stays hidden (no story spoiler)")
	presenter.call("_open_base_management","inventory")
	check(String(presenter.get("_mode"))=="squad" and presenter.get("_inventory_panel").is_visible_in_tree(),"warehouse route opens actual finite inventory and equipment")
	check(flow.get("_singleplayer_runtime").get("_supply").export_state()==before,"navigation and locked actions create no items or money")
	flow.queue_free();await process_frame
	print("BASE_MANAGEMENT checks=%d failures=%d"%[checks,failures]);quit(1 if failures else 0)
