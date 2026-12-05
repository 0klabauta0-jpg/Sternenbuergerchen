extends SceneTree
## Kindprozess fuer save_lock_orphan_takeover_verifier.gd: haelt eine echte Speichersperre und wartet,
## bis der Elternprozess ihn abschiesst (Absturzersatz) oder eine Datei "release" anlegt.
## Aufruf: -- <modus> <ordnername unter user://campaigns/>. Nur im Wegwerfprofil.

const LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const ROSTER = preload("res://scripts/meta/player_roster_store.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")

var _base := ""
var _mode := ""

func _init() -> void:
	call_deferred("_run")

func _signal_ready() -> void:
	var ready := FileAccess.open(_base.path_join("ready-" + _mode), FileAccess.WRITE)
	ready.store_string(str(OS.get_process_id()))
	ready.close()

## Haelt synchron fest (innerhalb eines Schreibvorgangs), bis "release" erscheint oder 90 s vergehen.
func _hold_blocking() -> void:
	var deadline := Time.get_ticks_msec() + 90000
	while not FileAccess.file_exists(_base.path_join("release")) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(50)

func _partial_write(file: FileAccess, data: PackedByteArray) -> bool:
	file.store_buffer(data.slice(0, 3))
	file.flush()
	_signal_ready()
	_hold_blocking()
	return false

func _moved_exchange(_temporary: String, absolute: String, backup: String) -> Dictionary:
	# Wie ReplaceFileW kurz vor dem Absturz: altes Ziel liegt schon unter dem Sicherungsnamen.
	DirAccess.rename_absolute(absolute, backup)
	_signal_ready()
	_hold_blocking()
	return {"ok": false, "backup_retained": true, "target_present": false}

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not GUARD.verdict_from_environment().ok or args.size() != 2 or not args[1].begins_with("save_lock_"):
		quit(2)
		return
	_mode = args[0]
	_base = "user://campaigns/" + args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_base))
	match _mode:
		"campaign":
			var lease: Dictionary = LOCK.acquire([_base.path_join("active.json")])
			if not lease.get("ok", false):
				quit(3)
				return
			_signal_ready()
			_hold_blocking()
		"roster":
			var lock: Dictionary = ROSTER._acquire_roster_lock(_base.path_join("roster_v1.json"))
			if not lock.get("ok", false):
				quit(3)
				return
			_signal_ready()
			_hold_blocking()
		"atomic_partial", "atomic_partial_first":
			ATOMIC.write_bytes(_base.path_join("save.json"), "replacement-from-child".to_utf8_buffer(), _partial_write)
		"atomic_moved":
			ATOMIC.write_bytes(_base.path_join("save.json"), "replacement-from-child".to_utf8_buffer(), Callable(), _moved_exchange)
		"sweep":
			var lease: Dictionary = LOCK.acquire([_base.path_join("checkpoint.json")])
			if not lease.get("ok", false):
				quit(3)
				return
			ATOMIC.write_bytes(_base.path_join("checkpoint.json"), "replacement-from-child".to_utf8_buffer(), Callable(), _moved_exchange)
		"race":
			# Alle Wettlaeufer warten auf dieselbe Startdatei und greifen dann gleichzeitig zu.
			var go_deadline := Time.get_ticks_msec() + 90000
			while not FileAccess.file_exists(_base.path_join("go")) and Time.get_ticks_msec() < go_deadline:
				OS.delay_msec(2)
			var lease: Dictionary = LOCK.acquire([_base.path_join("active.json")])
			var won: bool = bool(lease.get("ok", false))
			var result := FileAccess.open(_base.path_join("result-%d" % OS.get_process_id()), FileAccess.WRITE)
			result.store_string("won" if won else "lost:" + str(lease.get("reason", "")))
			result.close()
			if won:
				OS.delay_msec(4000)
				LOCK.release(lease)
			quit(0)
			return
		_:
			quit(2)
			return
	quit(0)
