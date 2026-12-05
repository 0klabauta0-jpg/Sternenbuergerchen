extends RefCounted
## MCA-R2b (Missionscontroller-Aufteilung, 01.12.2026): Owner der Absetzfolge (Flug/Landung/Ausstieg/Rueckflug).
## Zweck: einzige Quelle fuer die eine aktive Sequenz (typisierte Einzelfelder, Tick-Hotpath) und die parallelen
## Sequenzen je Schiff (Dicts in der Form von capture()). Lebenszeit: eine Controller-/Ortsinstanz; die aktive
## Sequenz lebt von start()/begin_unloading() bis clear(), parallele vom Parken bis forget_parallel().
## Grenze: Praesenz (wer an Bord/am Boden) gehoert MissionTransportState, Karten/LZ-Auswahl (G6) dem Controller.
## Kein Node, keine Signale, keine Effekte, keine Hex-Aufrufe (Hex-Abbruch beim Loeschen bleibt Controller).
## Tickrechnung (Position, Timer, Anzeige-Interpolation) schreibt der Controller ueber eine lokal geholte, typisierte
## Referenz direkt in die Felder; alle anderen Zustandswechsel laufen ueber die Commands unten.
## Checkpointformat unveraendert: transport_checkpoint liest capture() (ueber _capture_active_drop_sequence) und
## setzt "_drop_sequence_"+key ueber die Kompatibilitaets-Properties des Controllers.
## Task: docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md, Belege: ..._BESITZBELEGE_R2B_2026_12_01.md

const AIR_DEFENSE_PLAN = preload("res://scripts/mission/air_defense_approach_plan.gd")
const PHASE_INBOUND := "inbound"
const PHASE_LANDED := "landed"
const PHASE_UNLOADING := "unloading"
const PHASE_COMPLETE := "complete"
const PHASE_OUTBOUND := "outbound"
const FALLBACK_CRAFT_ID := "mission_drop_sequence"

# --- aktive Sequenz (Namen = Controllerfelder ohne Praefix "_drop_sequence_") ---
var phase: String = ""
var units: Array = []
var unit_index: int = 0
var hex_admission: Dictionary = {}
var timer: float = 0.0
var position: Vector2 = Vector2.ZERO
var prev_position: Vector2 = Vector2.ZERO
var tick_position: Vector2 = Vector2.INF
var step_limit: float = 0.0
var last_presented: Vector2 = Vector2.INF
var fireteam_name: String = "ALL"
var visual_only: bool = false
var circle_reason: String = ""
var circle_note: String = ""
var arrival_mode: String = "land"
var craft_id: String = ""
var display_name: String = ""
var lz_position: Vector2 = Vector2.ZERO
var approach_angle: String = "NW"
var embarked_unit_ids: Dictionary = {}

# --- parallele Sequenzen: craft_id -> Dict (Form wie capture()) ---
var parallel_by_craft: Dictionary = {}


# --- Lebenszyklus der aktiven Sequenz ---

## Kontext vor dem Start (wie _prepare_drop_sequence_context). Leere craft_id faellt auf FALLBACK_CRAFT_ID.
func prepare(raw_craft_id: String, new_display_name: String, new_lz_position: Vector2, new_approach_angle: String, new_arrival_mode: String, new_embarked_unit_ids: Dictionary) -> void:
	craft_id = raw_craft_id.strip_edges()
	if craft_id.is_empty():
		craft_id = FALLBACK_CRAFT_ID
	display_name = new_display_name
	lz_position = new_lz_position
	approach_angle = new_approach_angle
	arrival_mode = new_arrival_mode
	embarked_unit_ids = new_embarked_unit_ids


## Start des Anflugs (Phase INBOUND, Timer 0, erste Einheit).
func start(new_units: Array, new_fireteam_name: String, new_embarked_unit_ids: Dictionary, staging_position: Vector2) -> void:
	units = new_units
	fireteam_name = new_fireteam_name
	unit_index = 0
	timer = 0.0
	phase = PHASE_INBOUND
	visual_only = false
	embarked_unit_ids = new_embarked_unit_ids
	position = staging_position


## Gelandetes Schiff beginnt mit dem Ausstieg (Hex-Kampagne).
func begin_unloading(new_units: Array, new_embarked_unit_ids: Dictionary) -> void:
	units = new_units
	unit_index = 0
	embarked_unit_ids = new_embarked_unit_ids
	hex_admission = {}
	phase = PHASE_UNLOADING
	timer = 0.0
	visual_only = false


## Phasenwechsel; der Phasentimer beginnt neu.
func set_phase(new_phase: String) -> void:
	phase = new_phase
	timer = 0.0


func set_position(new_position: Vector2) -> void:
	position = new_position


## Landung aus dem Luftweg an anderer Stelle: das Schiff der aktiven oder geparkten Sequenz steht jetzt dort.
## Aktiv: Position, LZ und Vorposition springen, Tick- und Anzeigeposition werden ungueltig. Geparkt: position/lz_position.
## Gibt false zurueck, wenn das Schiff keine Sequenz hat.
func relocate_ship(target_craft_id: String, new_position: Vector2) -> bool:
	if is_active_for_craft(target_craft_id):
		position = new_position
		lz_position = new_position
		prev_position = new_position
		tick_position = Vector2.INF
		last_presented = Vector2.INF
		return true
	if parallel_by_craft.has(target_craft_id):
		var sequence: Dictionary = parallel_by_craft[target_craft_id]
		sequence["position"] = new_position
		sequence["lz_position"] = new_position
		return true
	return false


## Kreisen abgelehnt: das Schiff landet; Grund und Satz bleiben fuer Karte/Diagnose.
func refuse_circle(reason: String, note: String) -> void:
	arrival_mode = AIR_DEFENSE_PLAN.ARRIVAL_LAND
	circle_reason = reason
	circle_note = note


func clear_circle_note() -> void:
	circle_note = ""


## Naechste Einheit; liefert den bisherigen Index (Ausstiegsplatz).
func advance_unit_index() -> int:
	var previous := unit_index
	unit_index += 1
	return previous


## Ergebnis eines Hex-Ausstiegsschritts uebernehmen.
func apply_hex_progress(new_unit_index: int, new_embarked_unit_ids: Dictionary, new_hex_admission: Dictionary) -> void:
	unit_index = new_unit_index
	embarked_unit_ids = new_embarked_unit_ids
	hex_admission = new_hex_admission


func add_embarked(unit_id: String) -> void:
	embarked_unit_ids[unit_id] = true


func remove_embarked(unit_id: String) -> void:
	embarked_unit_ids.erase(unit_id)


func set_units(new_units: Array) -> void:
	units = new_units


func add_unit(actor: Variant) -> void:
	if not units.has(actor):
		units.append(actor)


func remove_unit(actor: Variant) -> void:
	units.erase(actor)


## G5d: Stand vor dem Tick merken / nach dem Tick fuer die Anzeige-Interpolation festhalten.
func mark_tick_start() -> void:
	prev_position = position


func mark_tick_end(new_step_limit: float) -> void:
	tick_position = position
	step_limit = new_step_limit


## Aktive Sequenz loeschen (wie _clear_drop_sequence_context ohne Hex-Abbruch). embarked wird IN PLACE geleert.
## Position, Anzeige-Interpolation und Kreis-Diagnose ausser Satz/Grund bleiben wie bisher unberuehrt.
func clear() -> void:
	hex_admission = {}
	phase = ""
	units = []
	unit_index = 0
	timer = 0.0
	fireteam_name = "ALL"
	visual_only = false
	arrival_mode = AIR_DEFENSE_PLAN.ARRIVAL_LAND
	circle_note = ""
	circle_reason = ""
	craft_id = ""
	display_name = ""
	lz_position = Vector2.ZERO
	approach_angle = "NW"
	embarked_unit_ids.clear()


# --- Lesen aktive Sequenz ---

func is_active() -> bool:
	return phase == PHASE_INBOUND or phase == PHASE_LANDED or phase == PHASE_UNLOADING or phase == PHASE_COMPLETE or phase == PHASE_OUTBOUND


func is_active_for_craft(other_craft_id: String) -> bool:
	var normalized := other_craft_id.strip_edges()
	return is_active() and not normalized.is_empty() and normalized == craft_id.strip_edges()


## Wie _capture_active_drop_sequence; card_feedback_text liefert der Controller (Kartenwissen).
func capture(card_feedback_text: String) -> Dictionary:
	return {
		"phase": phase,
		"units": units.duplicate(),
		"unit_index": unit_index,
		"hex_admission": hex_admission.duplicate(true),
		"timer": timer,
		"position": position,
		"fireteam_name": fireteam_name,
		"visual_only": visual_only,
		"arrival_mode": arrival_mode,
		"craft_id": craft_id,
		"display_name": display_name,
		"lz_position": lz_position,
		"approach_angle": approach_angle,
		"embarked_unit_ids": embarked_unit_ids.duplicate(true),
		"card_feedback_text": card_feedback_text,
	}


# --- parallele Sequenzen ---

func set_parallel(target_craft_id: String, sequence: Dictionary) -> void:
	parallel_by_craft[target_craft_id] = sequence


func forget_parallel(target_craft_id: Variant) -> void:
	parallel_by_craft.erase(target_craft_id)


func has_parallel(target_craft_id: String) -> bool:
	return parallel_by_craft.has(target_craft_id)


## Referenz (wie bisher _parallel_drop_sequences_by_craft.get(id, {})).
func get_parallel(target_craft_id: String) -> Dictionary:
	return parallel_by_craft.get(target_craft_id, {})


## Ein Feld einer geparkten Sequenz ersetzen (units, embarked_unit_ids ...). Fehlt die Sequenz, Fehler wie bisher.
func set_parallel_field(target_craft_id: String, key: String, value: Variant) -> void:
	parallel_by_craft[target_craft_id][key] = value


func add_parallel_embarked(target_craft_id: String, unit_id: String) -> void:
	parallel_by_craft[target_craft_id]["embarked_unit_ids"][unit_id] = true


## Wie bisher Dictionary(seq.get("embarked_unit_ids", {})).erase(id): ohne Eintrag wirkungslos.
func remove_parallel_embarked(target_craft_id: String, unit_id: String) -> void:
	Dictionary(parallel_by_craft[target_craft_id].get("embarked_unit_ids", {})).erase(unit_id)


func replace_parallel(values: Dictionary) -> void:
	parallel_by_craft = values


## MC8: Ungenutzt im Spielcode (Stand 05.12.2026, nur Pruefer rufen es auf); bewusst nicht geloescht.
func reset() -> void:
	clear()
	embarked_unit_ids = {}
	position = Vector2.ZERO
	prev_position = Vector2.ZERO
	tick_position = Vector2.INF
	step_limit = 0.0
	last_presented = Vector2.INF
	parallel_by_craft = {}
