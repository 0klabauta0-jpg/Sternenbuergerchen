extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const PATH="user://campaigns/guard_crash_fixture/checkpoint.json"
const READY="user://campaigns/guard_crash_fixture/ready"
func _initialize()->void: call_deferred("_run")
func _run()->void:
	if not GUARD.verdict_from_environment().get("ok",false): quit(2); return
	if OS.get_cmdline_user_args().has("child"):
		var held:Dictionary=LOCK.acquire_guarded([PATH])
		if not held.get("ok",false): quit(1); return
		var file:=FileAccess.open(READY,FileAccess.WRITE)
		if file==null: quit(1); return
		file.store_string("ready"); file.close()
		while true: await create_timer(1).timeout
	var pid:=OS.create_process(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","res://scripts/tests/review_v1_guard_crash_verifier.gd","--","child"])
	var until:=Time.get_ticks_msec()+20000
	while pid>0 and OS.is_process_running(pid) and not FileAccess.file_exists(READY) and Time.get_ticks_msec()<until: await create_timer(0.05).timeout
	var ok:bool=pid>0 and OS.is_process_running(pid) and FileAccess.file_exists(READY)
	if pid>0 and OS.is_process_running(pid): OS.kill(pid)
	until=Time.get_ticks_msec()+10000
	while pid>0 and OS.is_process_running(pid) and Time.get_ticks_msec()<until: await create_timer(0.05).timeout
	ok=ok and not OS.is_process_running(pid)
	var lock_dir:=ProjectSettings.globalize_path(PATH).simplify_path().get_base_dir().path_join(".campaign-checkpoint.lock")
	# SP2/KE2 (docs/dev/save_lock_contract.md): Die Sperre des abgestuerzten Halters liegt noch (samt Lease-Marke),
	# wird aber ohne Handrettung vom naechsten Sperrversuch uebernommen.
	ok=ok and FileAccess.file_exists(lock_dir.path_join(".lease"))
	# Windows schliesst die Griffe eines getoeteten Prozesses erst kurz nach dessen Ende (gemessen rund 13 ms, siehe
	# docs/dev/save_lock_contract.md); so lange wirkt die Sperre noch gehalten. Darum hoechstens eine Sekunde lang erneut versuchen.
	var retry:Dictionary=LOCK.acquire_guarded([PATH]) if ok else {"ok":false}
	var retry_until:=Time.get_ticks_msec()+1000
	while ok and not retry.get("ok",false) and Time.get_ticks_msec()<retry_until:
		await create_timer(0.02).timeout
		retry=LOCK.acquire_guarded([PATH])
	ok=ok and retry.get("ok",false)
	if retry.get("ok",false): ok=LOCK.release_guarded(retry.handle) and ok
	ok=ok and not DirAccess.dir_exists_absolute(lock_dir)
	print("V1_GUARD_CRASH_RECOVERY ","PASS" if ok else "FAIL")
	quit(0 if ok else 1)
