extends RefCounted
## MCA-G9 (Missionscontroller-Aufteilung, 01.12.2026): Owner fuer direkte Einzelbefehle an eine Person.
## Zweck: einzige Quelle fuer "diese Person ist aus dem Truppbefehl herausgeloest" (unit_id -> fireteam_id), den
## laufenden Einzelweg je Person (Token und Ziel), die Befehlsfolge (Token-Zaehler), den Abfragetakt und das Protokoll
## der abgeschlossenen Einzelaktionen.
## Grenze: Der Owner reiht keine Befehle ein und kennt weder Controller noch Nodes. Die Bewegung selbst gehoert
## FireteamMovementController/SimulationRoot; der Controller prueft, sendet, setzt den Ausschluss aus dem Truppbefehl
## (set_unit_excluded) und meldet ueber das Signal direct_unit_action_resolved.
## Die Auswahl der einzelnen Person (_selected_unit_id) ist Eingabe/Praesentation und bleibt am Szeneneinstieg (G12).
## Lebenszeit: genau eine Controller-/Ortsinstanz. Kein Save, kein Netz (Einzelsteuerung gibt es nur lokal).
## Task: docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_G6_G11_2026_12_01.md

var _detached_units: Dictionary = {}        # unit_id -> fireteam_id
var _pending_direct_moves: Dictionary = {}  # unit_id -> {"token": String, "target": Vector2}
var _direct_unit_action_events: Array = []
var _direct_command_sequence: int = 0
var _direct_poll_remaining: float = 0.0


# --- Befehl beginnen / beenden ---

## Naechstes Befehlstoken fuer diese Person (zaehlt die Befehlsfolge hoch).
func next_token(unit_id: String) -> String:
	_direct_command_sequence += 1
	return "direct_control:%s:%d" % [unit_id, _direct_command_sequence]


## Ein angenommener Einzelbefehl: Person ist herausgeloest; ein frueherer Einzelweg entfaellt ohne Meldung.
## Nur ein Bewegungsbefehl (is_move) wird bis zur Ankunft verfolgt.
func begin_order(unit_id: String, fireteam_id: String, token: String, target: Vector2, is_move: bool) -> void:
	_pending_direct_moves.erase(unit_id)
	_detached_units[unit_id] = fireteam_id
	if is_move:
		_pending_direct_moves[unit_id] = {"token": token, "target": target}


## Laufenden Einzelweg entnehmen (Ankunft oder Abbruch). Leer, wenn keiner laeuft.
func take_pending_move(unit_id: String) -> Dictionary:
	if not _pending_direct_moves.has(unit_id):
		return {}
	var pending: Dictionary = _pending_direct_moves[unit_id]
	_pending_direct_moves.erase(unit_id)
	return pending


## Person gehoert wieder zum Truppbefehl.
func rejoin(unit_id: String) -> void:
	_detached_units.erase(unit_id)


func record_action(unit_id: String, action: String, success: bool, details: Dictionary) -> void:
	_direct_unit_action_events.append({"unit_id": unit_id, "action": action, "success": success, "details": details.duplicate(true)})


## Abfragetakt: true, wenn jetzt geprueft werden soll (und stellt den Takt neu).
func poll_due(delta: float, interval: float) -> bool:
	_direct_poll_remaining -= delta
	if _direct_poll_remaining > 0.0:
		return false
	_direct_poll_remaining = interval
	return true


## MC8: Ungenutzt im Spielcode (Stand 05.12.2026, nur Pruefer rufen es auf); bewusst nicht geloescht.
func reset() -> void:
	_detached_units.clear()
	_pending_direct_moves.clear()
	_direct_unit_action_events.clear()
	_direct_command_sequence = 0
	_direct_poll_remaining = 0.0


# --- Lesen ---

func is_detached(unit_id: String) -> bool:
	return _detached_units.has(unit_id)


func has_detached() -> bool:
	return not _detached_units.is_empty()


## Nichts herausgeloest und kein Einzelweg unterwegs.
func is_idle() -> bool:
	return _detached_units.is_empty() and _pending_direct_moves.is_empty()


func detached_unit_ids() -> Array:
	return _detached_units.keys()


func detached_fireteam_id(unit_id: String) -> String:
	return String(_detached_units.get(unit_id, ""))


func pending_unit_ids() -> Array:
	return _pending_direct_moves.keys()


func has_pending_move(unit_id: String) -> bool:
	return _pending_direct_moves.has(unit_id)


## Laufender Einzelweg (Referenz, nur lesen). Leer, wenn keiner laeuft.
func get_pending_move(unit_id: String) -> Dictionary:
	return _pending_direct_moves.get(unit_id, {})


func action_events_copy() -> Array:
	return _direct_unit_action_events.duplicate(true)


func debug_snapshot() -> Dictionary:
	return {
		"detached_units": _detached_units.duplicate(),
		"pending_direct_moves": _pending_direct_moves.duplicate(true),
		"direct_unit_action_events": _direct_unit_action_events.duplicate(true),
		"direct_command_sequence": _direct_command_sequence,
		"direct_poll_remaining": _direct_poll_remaining,
	}
