## Weltpause (Task docs/tasks/MANUELLE_PAUSE_2026_12_01.md, Vertrag docs/dev/world_pause_contract.md).
## Autoload "WorldPause": einziger Besitzer des Pausenzustands und einzige Stelle, die SceneTree.paused schaltet.
## Gruende: die manuelle Pause des Spielers und Systemhalte (Pleite, Szenenladen). Der Baum steht, solange einer gilt.
## UI sendet nur request_toggle()/request_set_paused() und liest get_state() bzw. pause_state_changed.
## Mehrspieler: nur der Host schaltet; Clients erhalten den Stand per zuverlaessigem RPC, ihre Anfragen lehnt der Host ab.
extends Node

signal pause_state_changed(state: Dictionary)
signal pause_request_rejected(reason: String)

const ACTION_TOGGLE := "world_pause_toggle"
## Knoten, deren Anwesenheit eine Spielwelt anzeigt (Meta-Ebene, MP-Weltlauf). Ohne sie gibt es keine manuelle Pause.
const GROUP_CONTEXT := "world_pause_context"
## Darstellungs-/Eingabeknoten: laufen in der manuellen Pause weiter (Planen, Menues, Kamera).
const GROUP_PRESENTATION := "world_pause_presentation"
## Weltknoten unter Darstellungsknoten: bleiben in der Pause stehen, auch wenn ihr Elternknoten weiterlaeuft.
const GROUP_WORLD := "world_pause_world"
const HOLD_BANKRUPTCY := "bankruptcy"
const HOLD_SCENE_LOADING := "scene_loading"
const REASON_HOST_ONLY := "host_only"
const REASON_NO_WORLD := "no_world"
const REASON_SYSTEM_HOLD := "system_hold"
const INDICATOR_SCRIPT := preload("res://scripts/ui/world_pause_indicator.gd")

var _manual: bool = false
var _paused_by_name: String = ""
var _paused_by_peer: int = 0
var _holds: Dictionary = {}
var _revision: int = 0
var _halted_since_msec: int = -1
var _halted_total_msec: int = 0
var _local_player_name: String = ""
var _rejected_client_requests: int = 0
var _sent_client_requests: int = 0
var _last_reject_reason: String = ""
## Je angepasstem Knoten: Ref, vorheriger und gesetzter process_mode (Rueckgabe nur, wenn niemand ihn inzwischen geaendert hat).
var _adjusted_nodes: Array = []
var _indicator: Node = null
## Haelt die manuelle Pause den Baum gerade an? Auf Clients ohne Spielwelt nicht (Review KE3), dort bleibt nur der Host-Stand.
var _manual_applied: bool = false
## Nur Verifier: zweite Instanz in einem eigenen Mehrspielerbereich desselben Prozesses, die den gemeinsamen Baum nicht anhalten darf.
var drives_scene_tree: bool = true


## Wanduhr ohne angehaltene Zeit. Statt Time.get_ticks_msec() fuer Spielfristen auf der Wanduhr (Autosave, Missionsuhr).
static func world_now_msec(tree: SceneTree) -> int:
	var pause: Node = tree.root.get_node_or_null("WorldPause") if tree != null and tree.root != null else null
	return int(pause.call("world_ticks_msec")) if pause != null else Time.get_ticks_msec()


## Systemhalt setzen/loesen, mit Rueckfall auf SceneTree.paused, falls der Autoload fehlt (Skripttests ohne Autoloads).
static func set_hold(tree: SceneTree, reason: String, active: bool) -> void:
	if tree == null:
		return
	var pause: Node = tree.root.get_node_or_null("WorldPause") if tree.root != null else null
	if pause != null:
		pause.call("set_system_hold", reason, active)
	else:
		tree.paused = active


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_input_action()
	multiplayer.peer_connected.connect(_on_peer_connected)
	_indicator = INDICATOR_SCRIPT.new()
	_indicator.name = "WorldPauseIndicator"
	add_child(_indicator)


func _process(_delta: float) -> void:
	if not _manual or not drives_scene_tree:
		return
	var world: bool = has_world_context()
	if _is_network_client():
		# Review KE3: Der Client behaelt den Stand des Hosts (Ladebild, Szenenwechsel) und haelt seinen Baum erst an,
		# wenn die Spielwelt da ist; ohne Spielwelt laufen seine Menues weiter. Nur der Host beendet die Pause.
		if world != _manual_applied:
			_apply_tree_state()
	elif not world:
		# Keine Spielwelt mehr (Hauptmenue, Lobby): eine manuelle Pause darf Menues nie eingefroren zuruecklassen.
		_set_manual(false, 0, "")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if not event.is_action_pressed(ACTION_TOGGLE):
		return
	if not has_world_context():
		return
	request_toggle("key")
	get_viewport().set_input_as_handled()


# --- Lesesicht -------------------------------------------------------------------------------------------------------

func is_manually_paused() -> bool:
	return _manual


## Steht die Welt (manuelle Pause oder Systemhalt)?
func is_world_halted() -> bool:
	return _manual_takes_effect() or not _holds.is_empty()


## Die manuelle Pause wirkt, ausser auf einem Client, der gerade keine Spielwelt hat (Review KE3).
func _manual_takes_effect() -> bool:
	return _manual and (not _is_network_client() or has_world_context())


func has_world_context() -> bool:
	return is_inside_tree() and get_tree().get_first_node_in_group(GROUP_CONTEXT) != null


## Darf dieser Rechner pausieren? Im MP nur der Host.
func can_local_toggle() -> bool:
	return not _is_network_client()


func world_ticks_msec() -> int:
	var now: int = Time.get_ticks_msec()
	var halted: int = _halted_total_msec
	if _halted_since_msec >= 0:
		halted += now - _halted_since_msec
	return now - halted


func get_state() -> Dictionary:
	return {
		"paused": _manual,
		"halted": is_world_halted(),
		"holds": _holds.keys(),
		"paused_by_name": _paused_by_name,
		"paused_by_peer": _paused_by_peer,
		"revision": _revision,
		"can_toggle": can_local_toggle(),
		"is_network_client": _is_network_client(),
		"has_world_context": has_world_context(),
	}


func get_debug_snapshot() -> Dictionary:
	var state: Dictionary = get_state()
	state["halted_total_msec"] = _halted_total_msec
	state["adjusted_node_count"] = _adjusted_nodes.size()
	state["rejected_client_requests"] = _rejected_client_requests
	state["sent_client_requests"] = _sent_client_requests
	state["last_reject_reason"] = _last_reject_reason
	return state


# --- Befehle ---------------------------------------------------------------------------------------------------------

func set_local_player_name(player_name: String) -> void:
	_local_player_name = player_name.strip_edges()


func request_toggle(source: String = "") -> Dictionary:
	return request_set_paused(not _manual, source)


func request_set_paused(paused: bool, _source: String = "") -> Dictionary:
	if _is_network_client():
		# Der Host entscheidet und lehnt ab; der Client bekommt sofort dieselbe Antwort angezeigt.
		_sent_client_requests += 1
		rpc_id(1, "_request_pause_from_peer", paused)
		return _reject(REASON_HOST_ONLY)
	if paused == _manual:
		return {"ok": true, "changed": false, "state": get_state()}
	if paused and not _holds.is_empty():
		return _reject(REASON_SYSTEM_HOLD)
	if paused and not has_world_context():
		return _reject(REASON_NO_WORLD)
	_set_manual(paused, multiplayer.get_unique_id() if _has_network_peer() else 0, _local_display_name() if paused else "")
	return {"ok": true, "changed": true, "state": get_state()}


func set_system_hold(reason: String, active: bool) -> void:
	if reason.is_empty() or active == _holds.has(reason):
		return
	if active:
		_holds[reason] = true
	else:
		_holds.erase(reason)
	_revision += 1
	_apply_tree_state()
	pause_state_changed.emit(get_state())


# --- Mehrspieler -----------------------------------------------------------------------------------------------------

@rpc("any_peer", "reliable")
func _request_pause_from_peer(_paused: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0 or sender == multiplayer.get_unique_id():
		return
	_rejected_client_requests += 1
	_last_reject_reason = REASON_HOST_ONLY
	rpc_id(sender, "_receive_pause_rejected", REASON_HOST_ONLY)


@rpc("authority", "reliable")
func _receive_pause_state(state: Dictionary) -> void:
	if multiplayer.is_server():
		return
	var paused: bool = bool(state.get("paused", false))
	_set_manual(paused, int(state.get("paused_by_peer", 1)), String(state.get("paused_by_name", "")) if paused else "", false)


@rpc("authority", "reliable")
func _receive_pause_rejected(reason: String) -> void:
	_last_reject_reason = reason
	pause_request_rejected.emit(reason)


func _on_peer_connected(peer_id: int) -> void:
	if multiplayer.is_server() and _manual:
		rpc_id(peer_id, "_receive_pause_state", get_state())


# --- intern ----------------------------------------------------------------------------------------------------------

func _reject(reason: String) -> Dictionary:
	_last_reject_reason = reason
	pause_request_rejected.emit(reason)
	return {"ok": false, "changed": false, "reason": reason, "state": get_state()}


func _set_manual(paused: bool, by_peer: int, by_name: String, broadcast: bool = true) -> void:
	if paused == _manual and by_name == _paused_by_name:
		return
	_manual = paused
	_paused_by_peer = by_peer if paused else 0
	_paused_by_name = by_name if paused else ""
	_revision += 1
	_apply_tree_state()
	if broadcast and multiplayer.is_server() and _has_network_peer():
		rpc("_receive_pause_state", get_state())
	pause_state_changed.emit(get_state())


func _apply_tree_state() -> void:
	if not is_inside_tree():
		return
	if not drives_scene_tree:
		return
	var halted: bool = is_world_halted()
	var now: int = Time.get_ticks_msec()
	if halted and _halted_since_msec < 0:
		_halted_since_msec = now
	elif not halted and _halted_since_msec >= 0:
		_halted_total_msec += now - _halted_since_msec
		_halted_since_msec = -1
	_manual_applied = _manual_takes_effect()
	# Nur die manuelle Pause haelt Planen und Menues offen; Systemhalte stoppen wie bisher den ganzen Baum, auch waehrend
	# einer manuellen Pause (Review KE5): dann werden angehobene Knoten zurueckgesetzt und nach dem Halt neu angehoben.
	# Anheben vor dem Anhalten; ob ein Knoten ueberhaupt laeuft (nicht DISABLED), prueft _runs_while_unpaused().
	var lift_wanted: bool = _manual_applied and _holds.is_empty()
	if lift_wanted and _adjusted_nodes.is_empty():
		_lift_presentation_nodes()
	elif not lift_wanted and not _adjusted_nodes.is_empty():
		_restore_adjusted_nodes()
	get_tree().paused = halted


func _lift_presentation_nodes() -> void:
	var tree: SceneTree = get_tree()
	var presentation: Array = []
	for node_variant in tree.get_nodes_in_group(GROUP_PRESENTATION):
		var node := node_variant as Node
		if node == null:
			continue
		presentation.append(node)
		if node.has_method("get_world_pause_extra_presentation_nodes"):
			for extra_variant in Array(node.call("get_world_pause_extra_presentation_nodes")):
				if extra_variant is Node and not presentation.has(extra_variant):
					presentation.append(extra_variant)
	var world: Array = tree.get_nodes_in_group(GROUP_WORLD)
	# Erst pruefen, dann schalten: das Anheben eines Elternknotens darf die Pruefung der Kinder nicht veraendern.
	var lift: Array = []
	for node in presentation:
		if is_instance_valid(node) and node.is_inside_tree() and _runs_while_unpaused(node) and node.process_mode != Node.PROCESS_MODE_ALWAYS:
			lift.append(node)
	var hold: Array = []
	for node_variant in world:
		var node := node_variant as Node
		if node != null and node.is_inside_tree() and _runs_while_unpaused(node) and node.process_mode == Node.PROCESS_MODE_INHERIT:
			hold.append(node)
	for node in lift:
		_adjust(node, Node.PROCESS_MODE_ALWAYS)
	for node in hold:
		_adjust(node, Node.PROCESS_MODE_PAUSABLE)


## Wie can_process() bei laufendem Baum. Nach einem Systemhalt steht der Baum beim Wiederanheben schon (Review KE5).
static func _runs_while_unpaused(node: Node) -> bool:
	var current: Node = node
	while current != null:
		var mode: int = current.process_mode
		if mode == Node.PROCESS_MODE_DISABLED or mode == Node.PROCESS_MODE_WHEN_PAUSED:
			return false
		if mode != Node.PROCESS_MODE_INHERIT:
			return true
		current = current.get_parent()
	return true


func _adjust(node: Node, mode: int) -> void:
	_adjusted_nodes.append({"ref": weakref(node), "saved": node.process_mode, "applied": mode})
	node.process_mode = mode


func _restore_adjusted_nodes() -> void:
	for index in range(_adjusted_nodes.size() - 1, -1, -1):
		var entry: Dictionary = _adjusted_nodes[index]
		var node := (entry.ref as WeakRef).get_ref() as Node
		if node != null and is_instance_valid(node) and node.process_mode == int(entry.applied):
			node.process_mode = int(entry.saved)
	_adjusted_nodes.clear()


func _is_network_client() -> bool:
	return _has_network_peer() and not multiplayer.is_server()


func _has_network_peer() -> bool:
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		return false
	return peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _local_display_name() -> String:
	return _local_player_name if not _local_player_name.is_empty() else "Host" if _has_network_peer() else "Du"


func _ensure_input_action() -> void:
	if InputMap.has_action(ACTION_TOGGLE):
		return
	InputMap.add_action(ACTION_TOGGLE)
	for keycode in [KEY_P, KEY_PAUSE]:
		var key := InputEventKey.new()
		key.physical_keycode = keycode
		InputMap.action_add_event(ACTION_TOGGLE, key)
