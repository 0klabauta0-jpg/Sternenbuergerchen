class_name ShipSpeechRules
extends RefCounted
## D4 (Spielfluss 01.12.2026): Welche kurze Meldung spricht ein Schiff beim Wechsel seines Zustands? Reine Regel, keine Szene.
## Ein Zustand ist {state: String (Karte: waiting, inbound, to_mission, landed, unloading, complete, outbound, departed, to_fob ...),
## airborne: bool (Luftweg-Flug), returning: String (nicht leer = Rueckflug zur Landezone laeuft), deep: bool (Anflug in der letzten Haelfte)}.

const LANDED_STATES: PackedStringArray = ["landed", "unloading", "complete"]
const APPROACH_STATES: PackedStringArray = ["inbound", "to_mission"]
const DEPARTURE_STATES: PackedStringArray = ["outbound", "departed"]
## Ab diesem Fortschritt (Prozent) gilt der Anflug als tief.
const DEEP_PROGRESS_PERCENT: float = 50.0

const TEXT_APPROACH: String = "Starte Anflug"
const TEXT_DEEP: String = "Anflug tief"
const TEXT_LANDED: String = "Gelandet"
const TEXT_TAKEOFF: String = "Hebe ab"
const TEXT_RETURN: String = "Kehre zur Landezone zurück"


## Zustand aus Kartenzustand und Flugdaten bilden (die Controller-Seite ruft das je Schiff).
static func make_state(card_state: String, progress_percent: float, airborne: bool, returning: String) -> Dictionary:
	var state: String = card_state.strip_edges().to_lower()
	return {
		"state": state,
		"airborne": airborne,
		"returning": returning,
		"deep": APPROACH_STATES.has(state) and progress_percent >= DEEP_PROGRESS_PERCENT,
	}


## Meldung fuer den Wechsel von `previous` nach `current`; leer, wenn nichts zu melden ist. Die erste Beobachtung (previous leer) meldet nichts.
static func message(previous: Dictionary, current: Dictionary) -> String:
	if previous.is_empty() or current.is_empty():
		return ""
	var was_air: bool = bool(previous.get("airborne", false))
	var is_air: bool = bool(current.get("airborne", false))
	var was_state: String = String(previous.get("state", ""))
	var is_state: String = String(current.get("state", ""))
	if is_air and not was_air:
		return TEXT_TAKEOFF
	if is_air and String(previous.get("returning", "")).is_empty() and not String(current.get("returning", "")).is_empty():
		return TEXT_RETURN
	if was_air and not is_air:
		return TEXT_LANDED
	if is_state != was_state:
		if DEPARTURE_STATES.has(is_state) and not DEPARTURE_STATES.has(was_state):
			return TEXT_TAKEOFF
		if LANDED_STATES.has(is_state) and not LANDED_STATES.has(was_state) and not DEPARTURE_STATES.has(was_state):
			return TEXT_LANDED
		if APPROACH_STATES.has(is_state) and not APPROACH_STATES.has(was_state) and not LANDED_STATES.has(was_state):
			return TEXT_APPROACH
	if bool(current.get("deep", false)) and not bool(previous.get("deep", false)):
		return TEXT_DEEP
	return ""
