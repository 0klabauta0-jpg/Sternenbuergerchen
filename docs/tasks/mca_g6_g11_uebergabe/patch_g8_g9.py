# -*- coding: utf-8 -*-
import sys, os, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from patchlib import Src, TOK
s = Src(sys.argv[1])

# ---------------- G8 ----------------
s.rep_block(['var _polisa_service_return_gate: Callable'], '''
## MCA-G8: Abflug-Pruefungen des Metaflusses, Rueckfrage vor dem Rueckzug und die letzte Ablehnung des Rueckkehr-Schritts
## besitzt MissionDepartureState (eine Instanz je Controller/Ortsinstanz). Der Controller ruft die Pruefungen auf,
## setzt Karten/Meldungen und fliegt ab. Die Feldnamen bleiben nur als lesende Weiterleiter (eingefrorene Oberflaeche).
const MISSION_DEPARTURE_STATE = preload("res://scripts/mission/mission_departure_state.gd")
var _departure: MISSION_DEPARTURE_STATE = MISSION_DEPARTURE_STATE.new()
var _polisa_service_return_gate: Callable:
	get:
		return _departure.get_polisa_service_return_gate()
''', tag='g8 decl polisa gate')
s.rep_block(['_polisa_service_return_gate = gate'], ['_departure.set_polisa_service_return_gate(gate)'], tag='g8 set polisa gate')
s.rep_block(['var _campaign_departure_gate: Callable'], '''
var _campaign_departure_gate: Callable:
	get:
		return _departure.get_campaign_departure_gate()
''', tag='g8 decl departure gate')
s.rep_block(['_campaign_departure_gate = gate'], ['_departure.set_campaign_departure_gate(gate)'], tag='g8 set departure gate')
s.rep_block(['var _retreat_armed_until: Dictionary = {}', 'var _retreat_armed_text: Dictionary = {}'], '''
var _retreat_armed_until: Dictionary:
	get:
		return _departure.get("_retreat_armed_until")
var _retreat_armed_text: Dictionary:
	get:
		return _departure.get("_retreat_armed_text")
''', tag='g8 decl armed')
s.rep_block(['const RETREAT_ARM_MSEC: int = 4000', 'const RETREAT_ARM_MIN_GAP_MSEC: int = 400'],
            ['const RETREAT_ARM_MSEC: int = MISSION_DEPARTURE_STATE.RETREAT_ARM_MSEC', 'const RETREAT_ARM_MIN_GAP_MSEC: int = MISSION_DEPARTURE_STATE.RETREAT_ARM_MIN_GAP_MSEC'], tag='g8 consts')
s.rep_block(['var _retreat_armed_signature: Dictionary = {}'], '''
var _retreat_armed_signature: Dictionary:
	get:
		return _departure.get("_retreat_armed_signature")
''', tag='g8 decl signature')
s.rep_block('''
	if other_craft or Array(summary.get("open_names", [])).is_empty() or not Dictionary(summary.get("return_binding", {})).is_empty():
		_retreat_armed_until.erase(craft_id)
		_retreat_armed_text.erase(craft_id)
		_retreat_armed_signature.erase(craft_id)
		return true
	var now: int = Time.get_ticks_msec()
	var armed_until: int = int(_retreat_armed_until.get(craft_id, 0))
	var signature: String = CAMPAIGN_RETURN_PROMPT_SCRIPT.open_signature(Array(summary.get("open_step_ids", [])))
	# K5: Haben sich die offenen Schritte seit der Rueckfrage geaendert, ist es eine neue Rueckfrage mit der neuen Liste.
	if armed_until > now and String(_retreat_armed_signature.get(craft_id, signature)) != signature:
		armed_until = 0
	if armed_until <= now:
		var text: String = "Rückzug? Auftrag gilt als abgebrochen. Offen: %s. Noch einmal drücken = Rückzug." % ", ".join(PackedStringArray(summary.get("open_names", [])))
		_retreat_armed_until[craft_id] = now + RETREAT_ARM_MSEC
		_retreat_armed_text[craft_id] = text
		_retreat_armed_signature[craft_id] = signature
		_last_command_text = text
		_set_mission_dropship_card_feedback(craft_id, text)
		_refresh_mission_dropship_panel()
		get_tree().create_timer(float(RETREAT_ARM_MSEC) / 1000.0 + 0.05, true, false, true).timeout.connect(_on_retreat_arm_expired.bind(craft_id))
		return false
	if now - (armed_until - RETREAT_ARM_MSEC) < RETREAT_ARM_MIN_GAP_MSEC:
		return false
	_retreat_armed_until.erase(craft_id)
	_retreat_armed_text.erase(craft_id)
	_retreat_armed_signature.erase(craft_id)
	return true
''', '''
if other_craft or Array(summary.get("open_names", [])).is_empty() or not Dictionary(summary.get("return_binding", {})).is_empty():
	_departure.disarm_retreat(craft_id)
	return true
var signature: String = CAMPAIGN_RETURN_PROMPT_SCRIPT.open_signature(Array(summary.get("open_step_ids", [])))
var text: String = "Rückzug? Auftrag gilt als abgebrochen. Offen: %s. Noch einmal drücken = Rückzug." % ", ".join(PackedStringArray(summary.get("open_names", [])))
# K5: Haben sich die offenen Schritte seit der Rueckfrage geaendert, ist es eine neue Rueckfrage mit der neuen Liste (im Owner).
var press: int = _departure.press_retreat(craft_id, signature, text, Time.get_ticks_msec())
if press == MISSION_DEPARTURE_STATE.PRESS_ARMED:
	_last_command_text = text
	_set_mission_dropship_card_feedback(craft_id, text)
	_refresh_mission_dropship_panel()
	get_tree().create_timer(float(RETREAT_ARM_MSEC) / 1000.0 + 0.05, true, false, true).timeout.connect(_on_retreat_arm_expired.bind(craft_id))
	return false
return press == MISSION_DEPARTURE_STATE.PRESS_CONFIRMED
''', tag='g8 confirm press')
s.rep_block('''
	if int(_retreat_armed_until.get(craft_id, 0)) > Time.get_ticks_msec():
		return
	var own_text: String = String(_retreat_armed_text.get(craft_id, ""))
	_retreat_armed_until.erase(craft_id)
	_retreat_armed_text.erase(craft_id)
	_retreat_armed_signature.erase(craft_id)
	if own_text.is_empty():
		return
''', '''
var own_text: String = _departure.expire_retreat(craft_id, Time.get_ticks_msec())
if own_text.is_empty():
	return
''', tag='g8 expire')
s.rep_block(['return {"confirmed": confirmed, "message": "" if confirmed else String(_retreat_armed_text.get(normalized, "Rückzug? Auftrag gilt als abgebrochen."))}'],
            ['return {"confirmed": confirmed, "message": "" if confirmed else _departure.get_retreat_text(normalized)}'], tag='g8 confirmation msg')
s.rep_block(['return int(_retreat_armed_until.get(craft_id, 0)) > Time.get_ticks_msec()'], ['return _departure.is_retreat_armed(craft_id, Time.get_ticks_msec())'], tag='g8 is armed')
s.rep_block(['return "%s Zum Abfliegen erneut drücken." % String(_retreat_armed_text.get(craft_id, "Rückzug? Auftrag gilt als abgebrochen."))'],
            ['return "%s Zum Abfliegen erneut drücken." % _departure.get_retreat_text(craft_id)'], tag='g8 tooltip')
s.rep_block(['_return_step_refusal = ""'], ['_departure.clear_return_step_refusal()'], tag='g8 refusal clear')
s.sub(r'^(\t+)_return_step_refusal = (.+)$', r'\1_departure.set_return_step_refusal(\2)', expect=1, tag='g8 refusal set')
s.rep_block(['var _return_step_refusal: String = ""', 'var _campaign_departure_fuel_check: Callable'], '''
var _return_step_refusal: String:
	get:
		return _departure.get_return_step_refusal()
var _campaign_departure_fuel_check: Callable:
	get:
		return _departure.get_campaign_departure_fuel_check()
''', tag='g8 decl refusal/fuel')
s.rep_block(['_campaign_departure_fuel_check = check'], ['_departure.set_campaign_departure_fuel_check(check)'], tag='g8 set fuel check')
s.rep_block('''
	if not _campaign_departure_fuel_check.is_valid():
		return {}
	var block: Variant = _campaign_departure_fuel_check.call(craft_id)
''', '''
var fuel_check: Callable = _departure.get_campaign_departure_fuel_check()
if not fuel_check.is_valid():
	return {}
var block: Variant = fuel_check.call(craft_id)
''', tag='g8 fuel read')
s.rep_block('''
	if _campaign_departure_gate.is_valid():
		var gate_result: Variant = _campaign_departure_gate.call(normalized_craft_id)
''', '''
var departure_gate: Callable = _departure.get_campaign_departure_gate()
if departure_gate.is_valid():
	var gate_result: Variant = departure_gate.call(normalized_craft_id)
''', tag='g8 gate read')
s.rep_block(['if _polisa_service_return_gate.is_valid() and String(get_parent().get_meta("location_id", "")) == "polisa":'],
            ['var polisa_return_gate: Callable = _departure.get_polisa_service_return_gate()', 'if polisa_return_gate.is_valid() and String(get_parent().get_meta("location_id", "")) == "polisa":'], tag='g8 polisa read 1')
s.rep_block(['var result: Variant = _polisa_service_return_gate.call(normalized_craft_id)'], ['var result: Variant = polisa_return_gate.call(normalized_craft_id)'], tag='g8 polisa read 2')
s.sub(r'not ' + (TOK % '_return_step_refusal') + r'\.is_empty\(\)', '_departure.has_return_step_refusal()', expect=2, tag='g8 has refusal')
s.sub((TOK % '_return_step_refusal') + r'(?!:)', '_departure.get_return_step_refusal()', expect=2, tag='g8 refusal reads')

# ---------------- G9 ----------------
s.rep_block('''
var _detached_units: Dictionary = {}        # unit_id -> fireteam_id
var _pending_direct_moves: Dictionary = {}  # unit_id -> {"token": String, "target": Vector2}
var _direct_unit_action_events: Array = []
var _direct_command_sequence: int = 0
var _direct_poll_remaining: float = 0.0
''', '''
## MCA-G9: Herausgeloeste Personen, laufende Einzelwege, Befehlsfolge, Abfragetakt und Aktionsprotokoll besitzt
## MissionDirectUnitOrders (eine Instanz je Controller/Ortsinstanz). Der Controller prueft, sendet ueber
## FireteamMovementController/SimulationRoot und meldet. Die Auswahl (_selected_unit_id) bleibt Eingabe am Szeneneinstieg.
## Die Feldnamen bleiben nur als lesende Weiterleiter (eingefrorene Oberflaeche).
const MISSION_DIRECT_UNIT_ORDERS = preload("res://scripts/mission/mission_direct_unit_orders.gd")
var _direct_orders: MISSION_DIRECT_UNIT_ORDERS = MISSION_DIRECT_UNIT_ORDERS.new()
var _detached_units: Dictionary:
	get:
		return _direct_orders.get("_detached_units")
var _pending_direct_moves: Dictionary:
	get:
		return _direct_orders.get("_pending_direct_moves")
var _direct_unit_action_events: Array:
	get:
		return _direct_orders.get("_direct_unit_action_events")
var _direct_command_sequence: int:
	get:
		return _direct_orders.get("_direct_command_sequence")
var _direct_poll_remaining: float:
	get:
		return _direct_orders.get("_direct_poll_remaining")
''', tag='g9 decl')
s.rep_block(['return _detached_units.has(unit_id)'], ['return _direct_orders.is_detached(unit_id)'], tag='g9 is detached')
s.rep_block(['return _direct_unit_action_events.duplicate(true)'], ['return _direct_orders.action_events_copy()'], tag='g9 events copy')
s.rep_block('''
	_direct_command_sequence += 1
	var token: String = "direct_control:%s:%d" % [unit_id, _direct_command_sequence]
''', ['var token: String = _direct_orders.next_token(unit_id)'], tag='g9 token')
s.rep_block('''
	_pending_direct_moves.erase(unit_id)
	_detached_units[unit_id] = String(unit.call("get_fireteam_id")).strip_edges().to_lower()
	_fireteam_movement_controller.call("set_unit_excluded", unit_id, true)
	if action == "move":
		_pending_direct_moves[unit_id] = {"token": token, "target": target_position}
	else:
''', '''
_direct_orders.begin_order(unit_id, String(unit.call("get_fireteam_id")).strip_edges().to_lower(), token, target_position, action == "move")
_fireteam_movement_controller.call("set_unit_excluded", unit_id, true)
if action != "move":
''', tag='g9 begin order')
s.rep_block(['_direct_unit_action_events.append({"unit_id": unit_id, "action": action, "success": success, "details": details.duplicate(true)})'],
            ['_direct_orders.record_action(unit_id, action, success, details)'], tag='g9 record')
s.rep_block('''
	if _pending_direct_moves.has(unit_id):
		var pending: Dictionary = _pending_direct_moves[unit_id]
		_pending_direct_moves.erase(unit_id)
		_emit_direct_unit_action(unit_id, "move", false, {"target": pending.target, "reason": reason})
	_detached_units.erase(unit_id)
''', '''
var pending: Dictionary = _direct_orders.take_pending_move(unit_id)
if not pending.is_empty():
	_emit_direct_unit_action(unit_id, "move", false, {"target": pending.target, "reason": reason})
_direct_orders.rejoin(unit_id)
''', tag='g9 end control')
s.rep_block('''
	if _detached_units.is_empty():
		return
	for unit_id in _detached_units.keys():
		if _detached_units[unit_id] == fireteam_id:
''', '''
if not _direct_orders.has_detached():
	return
for unit_id in _direct_orders.detached_unit_ids():
	if _direct_orders.detached_fireteam_id(unit_id) == fireteam_id:
''', tag='g9 rejoin')
s.rep_block('''
	if _detached_units.is_empty() and _pending_direct_moves.is_empty() and _selected_unit_id.is_empty():
		return
	_direct_poll_remaining -= delta
	if _direct_poll_remaining > 0.0:
		return
	_direct_poll_remaining = DIRECT_POLL_SECONDS
''', '''
if _direct_orders.is_idle() and _selected_unit_id.is_empty():
	return
if not _direct_orders.poll_due(delta, DIRECT_POLL_SECONDS):
	return
''', tag='g9 poll')
s.rep_block('''
	for unit_id in _pending_direct_moves.keys():
		var unit := _direct_unit_by_id(String(unit_id))
		if _is_direct_control_possible(unit) and _direct_move_arrived(unit, simulation_root, _pending_direct_moves[unit_id]):
			var pending: Dictionary = _pending_direct_moves[unit_id]
			_pending_direct_moves.erase(unit_id)
			_emit_direct_unit_action(String(unit_id), "move", true, {"target": pending.target})
	for unit_id in _detached_units.keys():
''', '''
for unit_id in _direct_orders.pending_unit_ids():
	var unit := _direct_unit_by_id(String(unit_id))
	if _is_direct_control_possible(unit) and _direct_move_arrived(unit, simulation_root, _direct_orders.get_pending_move(unit_id)):
		var pending: Dictionary = _direct_orders.take_pending_move(unit_id)
		_emit_direct_unit_action(String(unit_id), "move", true, {"target": pending.target})
for unit_id in _direct_orders.detached_unit_ids():
''', tag='g9 advance')

# ---------------- Pruefung: kein Feldname mehr ausser den Property-Deklarationen ----------------
rest = []
for name in ['_polisa_service_return_gate', '_campaign_departure_gate', '_campaign_departure_fuel_check', '_retreat_armed_until',
             '_retreat_armed_text', '_retreat_armed_signature', '_return_step_refusal', '_detached_units', '_pending_direct_moves',
             '_direct_unit_action_events', '_direct_command_sequence', '_direct_poll_remaining']:
    for ln, text in s.count(TOK % name):
        if re.match(r'var %s: \w+:$' % name, text):
            continue
        rest.append((name, ln, text))
for r in rest:
    print('REST', r)
for l in s.log:
    print(l)
s.save(sys.argv[2])
if rest:
    sys.exit(2)
