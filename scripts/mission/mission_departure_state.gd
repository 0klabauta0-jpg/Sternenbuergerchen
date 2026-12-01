extends RefCounted
## MCA-G8 (Missionscontroller-Aufteilung, 01.12.2026): Owner fuer Rueckzug und Abflug eines Missionsschiffs.
## Zweck: einzige Quelle fuer (a) die vom Metafluss gesetzten Abflug-Pruefungen (Callables), (b) die Rueckfrage vor einem
## Rueckzug je Schiff ("scharf" bis Zeitpunkt, Meldungstext, Signatur der offenen Schritte) und (c) die letzte Ablehnung
## beim Setzen des Rueckkehr-Schritts.
## Grenze: Der Owner kennt weder Controller noch Nodes und ruft die Pruefungen nicht selbst auf. Wer abfliegen darf,
## entscheidet weiter der Metafluss ueber die Callables; Karten, Meldungen, Timer und Befehle bleiben am Controller.
## Lebenszeit: genau eine Controller-/Ortsinstanz. Kein Save, kein Netz (wie bisher).
## Die Zeit kommt als Argument (Time.get_ticks_msec() des Aufrufers), damit der Ablauf ohne Uhr pruefbar ist.
## Task: docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_G6_G11_2026_12_01.md

const RETREAT_ARM_MSEC: int = 4000
const RETREAT_ARM_MIN_GAP_MSEC: int = 400
const RETREAT_DEFAULT_TEXT: String = "Rückzug? Auftrag gilt als abgebrochen."

## Ergebnis von press_retreat.
const PRESS_CONFIRMED: int = 0   # zweiter Druck nach der Mindestpause: abfliegen
const PRESS_ARMED: int = 1       # erster Druck (oder geaenderte Schrittliste): Rueckfrage laeuft
const PRESS_TOO_SOON: int = 2    # zweiter Druck vor der Mindestpause: nichts tun

var _polisa_service_return_gate: Callable
var _campaign_departure_gate: Callable
var _campaign_departure_fuel_check: Callable
var _retreat_armed_until: Dictionary = {}
var _retreat_armed_text: Dictionary = {}
var _retreat_armed_signature: Dictionary = {}
var _return_step_refusal: String = ""


# --- Abflug-Pruefungen des Metaflusses ---

func set_polisa_service_return_gate(gate: Callable) -> void:
	_polisa_service_return_gate = gate


func set_campaign_departure_gate(gate: Callable) -> void:
	_campaign_departure_gate = gate


func set_campaign_departure_fuel_check(check: Callable) -> void:
	_campaign_departure_fuel_check = check


func get_polisa_service_return_gate() -> Callable:
	return _polisa_service_return_gate


func get_campaign_departure_gate() -> Callable:
	return _campaign_departure_gate


func get_campaign_departure_fuel_check() -> Callable:
	return _campaign_departure_fuel_check


# --- Rueckfrage vor dem Rueckzug ---

## Rueckfrage fuer dieses Schiff verwerfen (keine Rueckfrage noetig, bestaetigt oder abgelaufen).
func disarm_retreat(craft_id: String) -> void:
	_retreat_armed_until.erase(craft_id)
	_retreat_armed_text.erase(craft_id)
	_retreat_armed_signature.erase(craft_id)


## Ein Druck auf "Rueckflug" mit offenen Auftragsschritten. signature beschreibt die offenen Schritte; hat sie sich seit
## der laufenden Rueckfrage geaendert, beginnt eine neue Rueckfrage. text ist die Meldung der (neuen) Rueckfrage.
func press_retreat(craft_id: String, signature: String, text: String, now_msec: int) -> int:
	var armed_until: int = int(_retreat_armed_until.get(craft_id, 0))
	if armed_until > now_msec and String(_retreat_armed_signature.get(craft_id, signature)) != signature:
		armed_until = 0
	if armed_until <= now_msec:
		_retreat_armed_until[craft_id] = now_msec + RETREAT_ARM_MSEC
		_retreat_armed_text[craft_id] = text
		_retreat_armed_signature[craft_id] = signature
		return PRESS_ARMED
	if now_msec - (armed_until - RETREAT_ARM_MSEC) < RETREAT_ARM_MIN_GAP_MSEC:
		return PRESS_TOO_SOON
	disarm_retreat(craft_id)
	return PRESS_CONFIRMED


## Ablauf der Rueckfrage. Liefert den eigenen Meldungstext, wenn sie jetzt abgelaufen ist und verworfen wurde;
## leer, wenn sie noch laeuft (inzwischen neu gestellt) oder keinen Text hatte.
func expire_retreat(craft_id: String, now_msec: int) -> String:
	if int(_retreat_armed_until.get(craft_id, 0)) > now_msec:
		return ""
	var own_text: String = String(_retreat_armed_text.get(craft_id, ""))
	disarm_retreat(craft_id)
	return own_text


func is_retreat_armed(craft_id: String, now_msec: int) -> bool:
	return int(_retreat_armed_until.get(craft_id, 0)) > now_msec


func get_retreat_text(craft_id: String) -> String:
	return String(_retreat_armed_text.get(craft_id, RETREAT_DEFAULT_TEXT))


# --- Ablehnung beim Setzen des Rueckkehr-Schritts ---

func clear_return_step_refusal() -> void:
	_return_step_refusal = ""


func set_return_step_refusal(text: String) -> void:
	_return_step_refusal = text


func get_return_step_refusal() -> String:
	return _return_step_refusal


func has_return_step_refusal() -> bool:
	return not _return_step_refusal.is_empty()


func debug_snapshot() -> Dictionary:
	return {
		"retreat_armed_until": _retreat_armed_until.duplicate(),
		"retreat_armed_text": _retreat_armed_text.duplicate(),
		"retreat_armed_signature": _retreat_armed_signature.duplicate(),
		"return_step_refusal": _return_step_refusal,
		"has_polisa_service_return_gate": _polisa_service_return_gate.is_valid(),
		"has_campaign_departure_gate": _campaign_departure_gate.is_valid(),
		"has_campaign_departure_fuel_check": _campaign_departure_fuel_check.is_valid(),
	}
