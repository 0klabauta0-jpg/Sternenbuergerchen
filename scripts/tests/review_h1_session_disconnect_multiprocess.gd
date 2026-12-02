extends SceneTree
## Three separate ENet processes exercise host loss and ordered disconnects.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SESSION=preload("res://scripts/multiplayer/multiplayer_session.gd")
const MANIFEST=preload("res://scripts/multiplayer/multiplayer_map_manifest.gd")
const MAP="res://maps/fireteam_command_drill_24x24.json"
var checks:=0
var failures:=0
var ipc: String
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok: failures+=1
	print("PASS: " if ok else "FAIL: ",label)
	return ok
func until(p: Callable, seconds: float=240.0) -> bool:
	var end:=Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<end:
		if p.call(): return true
		await create_timer(0.05).timeout
	return bool(p.call())
func path(name: String) -> String: return ipc.path_join(name+".json")
func write_marker(name: String, data: Dictionary) -> void:
	var f:=FileAccess.open(path(name),FileAccess.WRITE)
	if f!=null: f.store_string(JSON.stringify(data)); f.close()
func read_marker(name: String) -> Dictionary:
	var v: Variant=JSON.parse_string(FileAccess.get_file_as_string(path(name)))
	return v if v is Dictionary else {}
func run() -> void:
	if not GUARD.verdict_from_environment().get("ok",false): quit(2); return
	var role:=OS.get_environment("H1_MULTI_ROLE")
	ipc=GUARD.normalize_path(OS.get_environment("H1_MULTI_IPC"))
	var temp:=GUARD.normalize_path(GUARD.system_temp_dir())
	var port:=int(OS.get_environment("H1_MULTI_PORT"))
	if OS.get_environment("H1_MULTI_SESSION_ONLY")!="1": quit(2); return
	if role not in ["host","ally","bravo"] or not ipc.to_lower().begins_with((temp+"/sb_h1_").to_lower()) or port<1024 or port>65535: quit(2); return
	var session=SESSION.new(); session.name="Session"; root.add_child(session)
	var explicitly_closed:=false
	var disconnect_events: Array[String]=[]
	session.session_disconnected.connect(func(message: String): disconnect_events.append(message); print("H1_MULTI_EVENT ",role," session_disconnected ",Time.get_unix_time_from_system()," ",message))
	session.set_lobby_player_setup({"player_name":role,"team_slot":"team_bravo" if role=="bravo" else "team_alpha","team_play_mode":"coop_versus","map_path":MAP,"max_players":8})
	if role=="host":
		if not session.start_host(port): quit(1); return
		write_marker("host_listening",{})
		if not await until(func(): return session.get_session_snapshot().connected_count==3): check(false,"three separate processes join"); quit(1); return
		session.set_host_map_manifest(MANIFEST.build_manifest_for_map(MAP))
		session.set_local_ready(true)
		if not await until(func(): return session.can_start_mission()) or not session.request_start_mission(): check(false,"host starts actual session"); quit(1); return
		if OS.get_environment("H1_MULTI_SESSION_ONLY")=="1":
			write_marker("session_only_ready",{})
			await create_timer(10.0).timeout
			check(session.get_session_snapshot().connected_count==3,"three separate sessions remain connected without home creation")
			if OS.get_environment("H1_MULTI_STOP_ORDER")=="clients_first":
				write_marker("stop_ally",{})
				check(await until(func(): return FileAccess.file_exists(path("ally_clean")),30.0),"ally disconnects while host is alive")
				write_marker("stop_bravo",{})
				check(await until(func(): return FileAccess.file_exists(path("bravo_clean")),30.0),"bravo disconnects while host is alive")
				write_marker("host_done",{"ok":failures==0})
			else:
				write_marker("host_closing",{})
				print("H1_MULTI_EVENT host disconnect ",Time.get_unix_time_from_system())
				session.disconnect_session()
				explicitly_closed=true
				await create_timer(5.0).timeout
				write_marker("host_done",{"ok":true})
	else:
		if not await until(func(): return FileAccess.file_exists(path("host_listening"))): quit(1); return
		if not session.join_session("127.0.0.1",port): quit(1); return
		if not await until(func(): return session.get_session_snapshot().connection_state=="joined" and session.get_session_snapshot().map_transfer.get("can_start_client",false)):
			check(false,"client joins and receives map"); quit(1); return
		session.set_local_ready(true)
		if not await until(func(): return session.get_session_snapshot().mission_started): check(false,"client receives session start"); quit(1); return
		if OS.get_environment("H1_MULTI_SESSION_ONLY")=="1":
			check(await until(func(): return FileAccess.file_exists(path("session_only_ready")),120.0),"host enters session-only wait")
			if OS.get_environment("H1_MULTI_STOP_ORDER")=="clients_first":
				check(await until(func(): return FileAccess.file_exists(path("stop_"+role)),60.0),"host requests ordered client disconnect")
				print("H1_MULTI_EVENT ",role," disconnect ",Time.get_unix_time_from_system())
				session.disconnect_session(); await process_frame
				explicitly_closed=true
				write_marker(role+"_clean",{})
			else:
				check(await until(func(): return FileAccess.file_exists(path("host_closing")),60.0),"host begins disconnect")
				check(await until(func(): return FileAccess.file_exists(path("host_done")),30.0),"client survives host disconnect")
				check(disconnect_events.size()==1 and session.get_session_snapshot().connection_state=="idle","host loss emits exactly one disconnect and returns to idle")
				# An old queued signal may never tear down a newly issued peer.
				check(session.join_session("127.0.0.1",port),"first replacement peer is created")
				session.call("_handle_disconnect","stale signal")
				session.call("_handle_disconnect","duplicate stale signal")
				check(session.join_session("127.0.0.1",port),"second replacement peer is created")
				var replacement: MultiplayerPeer=session.multiplayer.multiplayer_peer
				await process_frame
				check(session.multiplayer.multiplayer_peer==replacement and disconnect_events.size()==1,"old and duplicate callbacks preserve the new peer")
				session.disconnect_session(); await process_frame
				explicitly_closed=true
	if not explicitly_closed: session.disconnect_session()
	session.queue_free(); await process_frame
	print("H1_MULTIPROCESS_",role," checks=",checks," failures=",failures)
	quit(1 if failures else 0)
