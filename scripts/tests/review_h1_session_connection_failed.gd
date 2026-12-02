extends SceneTree
## Failed connections and a peer already cleared before the remote callback.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SESSION=preload("res://scripts/multiplayer/multiplayer_session.gd")
var checks:=0
var failures:=0
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS: " if ok else "FAIL: ",label)
func run() -> void:
	if not GUARD.verdict_from_environment().get("ok",false): quit(2); return
	var session=SESSION.new(); root.add_child(session)
	var events: Array[String]=[]
	session.session_disconnected.connect(func(message: String): events.append(message))
	# Reserve and close a local UDP port before connecting; no server is running.
	var port:=int(OS.get_environment("H1_CLOSED_PORT"))
	if port<1024 or port>65535: quit(2); return
	check(session.join_session("127.0.0.1",port),"closed-port connection begins")
	var end:=Time.get_ticks_msec()+60000
	while events.is_empty() and Time.get_ticks_msec()<end: await create_timer(0.05).timeout
	check(events.size()==1 and session.get_session_snapshot().connection_state=="idle","real connection failure emits one event and resets")
	check(session.join_session("127.0.0.1",port),"replacement connection begins")
	# Simulate an owner that already removed the peer before both signals.
	session.multiplayer.multiplayer_peer=null
	session.call("_on_connection_failed")
	session.call("_on_server_disconnected")
	await process_frame
	await process_frame
	check(events.size()==2 and session.get_session_snapshot().connection_state=="idle","already-cleared peer resets once despite duplicate signals")
	check(session.join_session("127.0.0.1",port),"third connection begins")
	session.multiplayer.multiplayer_peer=null
	session.call("_on_connection_failed")
	check(session.join_session("127.0.0.1",port),"new peer replaces cleared peer before callback")
	var replacement: MultiplayerPeer=session.multiplayer.multiplayer_peer
	await process_frame
	await process_frame
	check(session.multiplayer.multiplayer_peer==replacement and events.size()==2,"queued null-peer signal cannot close replacement")
	session.disconnect_session(); session.queue_free(); await process_frame
	print("H1_CONNECTION_FAILED checks=",checks," failures=",failures)
	quit(1 if failures else 0)
