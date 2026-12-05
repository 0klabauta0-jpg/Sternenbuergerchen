extends RefCounted
## MCA-G6/G7 (Missionscontroller-Aufteilung, 01.12.2026): Owner fuer die Missionsschiff-Karten und die Anflugentscheidung.
##
## Besitzregel (eine Quelle je Angabe):
## - `cards` ist die Kartenliste aller Schiffe (eine Karte je craft_id, Reihenfolge = Anzeige- und LZ-Nummer).
##   Fuer NICHT ausgewaehlte Schiffe ist die Karte die einzige Quelle.
## - Fuer das AUSGEWAEHLTE Schiff (`craft_id`) fuehrt der Owner den Stand in drei benannten Teilen:
##     Identitaet   source, display_name, title_text, texture_path, pilot_*
##     Flugstand    state, status_line, progress, eta_seconds, passenger_count, return_requested
##     Naechster Flug (Anflugentscheidung, G7)   has_lz, lz_position, requested, staged,
##                                               approach_index, approach_style, approach_path, arrival_mode
##   Die Karte des ausgewaehlten Schiffs in `cards` ist der zuletzt abgelegte Stand dieser Teile. Lesen laeuft ueber die
##   Kartenprojektion des Controllers (`_get_mission_dropship_card_entries`), die Flugstand und laufende Absetzfolge
##   darueberlegt. Waehrend einer laufenden Absetzfolge zeigt die Karte den LAUFENDEN Flug (LZ, Winkel, angefordert),
##   der Teil "Naechster Flug" haelt die Wahl fuer den FOLGENDEN Flug. Beides ist deshalb kein Duplikat.
## - Schiffsuebergreifend: Abklingzeit bis zum naechsten Ruf, Merker "Live-Start verbraucht".
##
## Schreiben nur ueber die Commands unten; die oeffentlichen Felder sind zum Lesen (typisiert, ohne Getter im Tickpfad).
## Grenze: Der Owner kennt weder Controller noch Nodes, die Absetzfolge (MissionDropSequenceState) oder die
## Transportplanung (MissionTransportState). Die Kartenprojektion braucht alle drei und bleibt am Controller.
## Lebenszeit: genau eine Controller-/Ortsinstanz. Checkpoint: Feldnamen und Kartenform unveraendert (Transport-Checkpoint
## liest/setzt ueber die Kompatibilitaets-Properties des Controllers). Netz: Kartenform des Dropship-Snapshots unveraendert.
## Task: docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_G6_G11_2026_12_01.md, Belege: ..._BESITZBELEGE_R2C_2026_12_01.md

const AIR_DEFENSE_PLAN = preload("res://scripts/mission/air_defense_approach_plan.gd")

# --- Kartenliste und Auswahl ---
var cards: Array = []
var craft_id: String = ""

# --- Ausgewaehltes Schiff: Identitaet ---
var source: String = ""
var display_name: String = ""
var title_text: String = ""
var texture_path: String = ""
var pilot_text: String = ""
var pilot_unit_id: String = ""
var pilot_display_name: String = ""
var pilot_portrait_path: String = ""

# --- Ausgewaehltes Schiff: Flugstand ---
var state: String = ""
var status_line: String = ""
var progress: float = 0.0
var eta_seconds: int = 0
var passenger_count: int = 0
var return_requested: bool = false

# --- Ausgewaehltes Schiff: naechster Flug (Anflugentscheidung) ---
var has_lz: bool = false
var lz_position: Vector2 = Vector2.ZERO
var requested: bool = false
var staged: bool = false
var approach_index: int = 0
var approach_style: String = "normal"   # Werte und Standard: AIR_DEFENSE_PLAN
var approach_path: String = "normal"    # steil / normal / tief
var arrival_mode: String = "land"       # land / circle

# --- Schiffsuebergreifend ---
var cooldown_remaining: float = 0.0
var live_drop_bootstrap_consumed: bool = false


# ============================ Kartenliste ============================

## Liste ersetzen (ohne Kopie; der Aufrufer uebergibt die bereits bereinigte Liste).
func replace_cards(next_cards: Array) -> void:
	cards = next_cards


## Karte eines Schiffs aus der Liste nehmen (Schiff ausgemustert oder Transfer storniert).
func remove_card(target_craft_id: String) -> void:
	cards = cards.filter(func(card): return String(Dictionary(card).get("craft_id", "")) != target_craft_id)


## Ortsbesuch abgeschlossen: die bestehenden Karten-Dictionaries in-place aktualisieren.
## Keine Kopie und kein vorzeitiger Abbruch: bestehende Referenzen und etwaige doppelte IDs verhalten sich unveraendert.
func retire_location_card(target_craft_id: String) -> void:
	for card: Dictionary in cards:
		if String(card.get("craft_id", "")) == target_craft_id:
			card.state = "ready"
			card.has_lz_position = false
			card.drop_ship_requested = false
			card.embarked_unit_ids = []
			card.boarded_fireteam_ids = []
			card.queued_fireteam_ids = []


## Gespeicherte Karte eines Schiffs (Referenz, nur lesen). Leer, wenn es keine gibt.
func find_stored_card(target_craft_id: String) -> Dictionary:
	if target_craft_id.is_empty():
		return {}
	for card_variant in cards:
		if card_variant is Dictionary and String(Dictionary(card_variant).get("craft_id", "")).strip_edges() == target_craft_id:
			return card_variant
	return {}


# ============================ Auswahl ============================

func set_craft_id(value: String) -> void:
	craft_id = value


## Auswahl aufheben, weil das ausgewaehlte Schiff ausgemustert wurde: kein Schiff, Flugstand "ready", keine LZ.
func clear_selection_after_retire() -> void:
	craft_id = ""
	source = ""
	display_name = ""
	title_text = ""
	texture_path = ""
	pilot_text = ""
	pilot_unit_id = ""
	pilot_display_name = ""
	pilot_portrait_path = ""
	state = "ready"
	has_lz = false
	requested = false
	passenger_count = 0


## Identitaet und Flugstand aus einer Karte laden (Auswahlwechsel, Host-Snapshot, Planung).
func load_identity_and_status_from_card(card: Dictionary) -> void:
	craft_id = String(card.get("craft_id", "")).strip_edges()
	display_name = String(card.get("display_name", "Dropship")).strip_edges()
	title_text = String(card.get("title_text", display_name)).strip_edges()
	texture_path = String(card.get("texture_path", "")).strip_edges()
	state = String(card.get("state", "")).strip_edges().to_lower()
	pilot_text = String(card.get("pilot_text", "")).strip_edges()
	status_line = String(card.get("status_line", "")).strip_edges()
	progress = clampf(float(card.get("progress", 0.0)), 0.0, 100.0)
	eta_seconds = maxi(int(card.get("eta_seconds", 0)), 0)
	pilot_unit_id = String(card.get("pilot_unit_id", "")).strip_edges()
	pilot_display_name = String(card.get("pilot_display_name", "")).strip_edges()
	pilot_portrait_path = String(card.get("pilot_portrait_path", "")).strip_edges()
	passenger_count = maxi(int(card.get("passenger_count", 0)), 0)


## Teil "naechster Flug" aus einer Karte laden. Traegt die Karte einen Wert nicht, bleibt der bisherige Stand stehen,
## solange es nur ein Schiff gibt; bei mehreren Schiffen (several_cards) gilt dann der Standard, damit die Wahl des
## vorher ausgewaehlten Schiffs nicht auf dieses uebergeht. angle_index: Index des Kartenwinkels oder -1 (unbekannt);
## default_angle_index: Index des Standardwinkels (NW).
func load_next_flight_from_card(card: Dictionary, several_cards: bool, angle_index: int, default_angle_index: int, card_lz_position: Vector2) -> void:
	if card.has("approach_angle"):
		if angle_index >= 0:
			approach_index = angle_index
	elif several_cards:
		approach_index = default_angle_index
	if card.has("approach_style"):
		approach_style = AIR_DEFENSE_PLAN.sanitize_style(String(card.get("approach_style", "")))
	elif several_cards:
		approach_style = AIR_DEFENSE_PLAN.DEFAULT_APPROACH_STYLE
	if card.has("approach_path"):
		approach_path = AIR_DEFENSE_PLAN.sanitize_path(String(card.get("approach_path", "")))
	elif several_cards:
		approach_path = AIR_DEFENSE_PLAN.DEFAULT_APPROACH_PATH
	if card.has("arrival_mode"):
		arrival_mode = AIR_DEFENSE_PLAN.sanitize_arrival_mode(String(card.get("arrival_mode", "")))
	elif several_cards:
		arrival_mode = AIR_DEFENSE_PLAN.DEFAULT_ARRIVAL_MODE
	if card.has("has_lz_position"):
		has_lz = bool(card.get("has_lz_position", false))
		lz_position = card_lz_position
	elif several_cards:
		has_lz = false
		lz_position = Vector2.ZERO
	if card.has("drop_ship_requested"):
		requested = bool(card.get("drop_ship_requested", false))
	elif several_cards:
		requested = false
	if card.has("drop_ship_staged"):
		staged = bool(card.get("drop_ship_staged", false))
	elif several_cards:
		staged = false


## Anflugwahl nach dem Laden eines Checkpoints aus der GESPEICHERTEN Karte des ausgewaehlten Schiffs uebernehmen.
## Fehlt ein Wert (aelterer Stand oder keine Karte), gilt der Standard. angle_index: Index des Kartenwinkels (>= 0).
func load_approach_choice_from_stored_card(card: Dictionary, angle_index: int) -> void:
	approach_index = maxi(angle_index, 0)
	approach_style = AIR_DEFENSE_PLAN.sanitize_style(String(card.get("approach_style", AIR_DEFENSE_PLAN.DEFAULT_APPROACH_STYLE)))
	approach_path = AIR_DEFENSE_PLAN.sanitize_path(String(card.get("approach_path", AIR_DEFENSE_PLAN.DEFAULT_APPROACH_PATH)))
	arrival_mode = AIR_DEFENSE_PLAN.sanitize_arrival_mode(String(card.get("arrival_mode", AIR_DEFENSE_PLAN.DEFAULT_ARRIVAL_MODE)))


## Planungsstand des Metaflusses uebernehmen (Schluessel wie in get_planning_state; nur vorhandene Schluessel wirken).
## angle_index: Index von planning.approach_angle oder -1, wenn der Winkel unbekannt ist.
func apply_planning_next_flight(planning: Dictionary, angle_index: int) -> void:
	if planning.has("approach_angle") and angle_index != -1:
		approach_index = angle_index
	if planning.has("approach_style"):
		approach_style = AIR_DEFENSE_PLAN.sanitize_style(String(planning.get("approach_style", "")))
	if planning.has("approach_path"):
		approach_path = AIR_DEFENSE_PLAN.sanitize_path(String(planning.get("approach_path", "")))
	if planning.has("arrival_mode"):
		arrival_mode = AIR_DEFENSE_PLAN.sanitize_arrival_mode(String(planning.get("arrival_mode", "")))
	if planning.has("has_lz_position"):
		has_lz = bool(planning.get("has_lz_position", false))
	if planning.has("lz_position"):
		var next_position = planning.get("lz_position", Vector2.ZERO)
		if typeof(next_position) == TYPE_VECTOR2:
			lz_position = next_position
	if planning.has("drop_ship_requested"):
		requested = bool(planning.get("drop_ship_requested", false))
	if planning.has("drop_ship_staged"):
		staged = bool(planning.get("drop_ship_staged", false))


## Identitaet und Flugstand des ausgewaehlten Schiffs aus dem Planungsstand bzw. Transport-Delta des Metaflusses
## (Schluessel mission_drop_*; nur vorhandene Schluessel wirken).
func apply_planning_identity_and_status(planning: Dictionary) -> void:
	if planning.has("mission_drop_craft_id"):
		craft_id = String(planning.get("mission_drop_craft_id", "")).strip_edges()
	if planning.has("mission_drop_source"):
		source = String(planning.get("mission_drop_source", "")).strip_edges().to_lower()
	if planning.has("mission_drop_display_name"):
		display_name = String(planning.get("mission_drop_display_name", "")).strip_edges()
	if planning.has("mission_drop_title_text"):
		title_text = String(planning.get("mission_drop_title_text", "")).strip_edges()
	if planning.has("mission_drop_texture_path"):
		texture_path = String(planning.get("mission_drop_texture_path", "")).strip_edges()
	if planning.has("mission_drop_state"):
		state = String(planning.get("mission_drop_state", "")).strip_edges().to_lower()
	if planning.has("mission_drop_pilot_text"):
		pilot_text = String(planning.get("mission_drop_pilot_text", "")).strip_edges()
	if planning.has("mission_drop_status_line"):
		status_line = String(planning.get("mission_drop_status_line", "")).strip_edges()
	if planning.has("mission_drop_progress"):
		progress = clampf(float(planning.get("mission_drop_progress", 0.0)), 0.0, 100.0)
	if planning.has("mission_drop_eta_seconds"):
		eta_seconds = maxi(int(planning.get("mission_drop_eta_seconds", 0)), 0)
	if planning.has("mission_drop_pilot_unit_id"):
		pilot_unit_id = String(planning.get("mission_drop_pilot_unit_id", "")).strip_edges()
	if planning.has("mission_drop_pilot_display_name"):
		pilot_display_name = String(planning.get("mission_drop_pilot_display_name", "")).strip_edges()
	if planning.has("mission_drop_pilot_portrait_path"):
		pilot_portrait_path = String(planning.get("mission_drop_pilot_portrait_path", "")).strip_edges()
	if planning.has("mission_drop_passenger_count"):
		passenger_count = maxi(int(planning.get("mission_drop_passenger_count", 0)), 0)
	if planning.has("mission_drop_return_requested"):
		return_requested = bool(planning.get("mission_drop_return_requested", false))


# ============================ Identitaet ============================

func set_pilot(unit_id: String, pilot_name: String, portrait_path: String, text: String) -> void:
	pilot_unit_id = unit_id
	pilot_display_name = pilot_name
	pilot_portrait_path = portrait_path
	pilot_text = text


# ============================ Flugstand ============================

func set_state(value: String) -> void:
	state = value


func set_progress(value: float) -> void:
	progress = value


func set_passenger_count(value: int) -> void:
	passenger_count = value


## Rueckflug angefordert: Anforderung und Bereitstellung enden, Flugstand = Rueckflugziel, Fortschritt von vorn.
func begin_return(return_state: String) -> void:
	requested = false
	staged = false
	state = return_state
	progress = 0.0
	eta_seconds = 0
	return_requested = true


## Schiff hebt nach dem Absetzen ab (Abflugphase der Absetzfolge).
func begin_outbound(return_state: String, passengers: int, next_progress: float) -> void:
	state = return_state
	passenger_count = passengers
	return_requested = false
	progress = next_progress


## Abflug beendet: Schiff ist weg; Anforderung und Bereitstellung enden.
func finish_return(return_state: String, next_progress: float) -> void:
	requested = false
	staged = false
	state = return_state
	progress = next_progress
	return_requested = false


## Besuch eines Ortsschiffs beendet (Schiff bleibt in der Liste): bereit, keine LZ, nicht angefordert, leer.
func reset_after_visit_retire() -> void:
	state = "ready"
	has_lz = false
	requested = false
	passenger_count = 0


# ============================ Naechster Flug (Anflugentscheidung) ============================

## Landezone setzen (Position und "gesetzt").
func set_lz(position: Vector2) -> void:
	lz_position = position
	has_lz = true


## Landezone verwerfen.
func clear_lz() -> void:
	has_lz = false
	lz_position = Vector2.ZERO


## Nur die Position nachfuehren (Startwert der Szene, Landung an anderer Stelle); "gesetzt" bleibt wie es ist.
func move_lz(position: Vector2) -> void:
	lz_position = position


func set_requested(value: bool) -> void:
	requested = value


func set_staged(value: bool) -> void:
	staged = value


## Anflug anfordern: Schiff bereitgestellt, kein Rueckflug mehr vorgemerkt.
func stage_for_drop() -> void:
	staged = true
	return_requested = false


## Bereitstellung und Anforderung nach Uebergabe der Absetzfolge an die Karte beenden.
func end_request() -> void:
	requested = false
	staged = false


func set_approach_index(value: int) -> void:
	approach_index = value


func set_approach_style(value: String) -> void:
	approach_style = value


func set_approach_path(value: String) -> void:
	approach_path = value


func set_arrival_mode(value: String) -> void:
	arrival_mode = value


# ============================ Schiffsuebergreifend ============================

func start_cooldown(seconds: float) -> void:
	cooldown_remaining = seconds


func advance_cooldown(delta: float) -> void:
	cooldown_remaining = maxf(cooldown_remaining - delta, 0.0)


func is_cooling_down() -> bool:
	return cooldown_remaining > 0.0


func set_live_drop_bootstrap_consumed(value: bool) -> void:
	live_drop_bootstrap_consumed = value


func debug_snapshot() -> Dictionary:
	return {
		"card_count": cards.size(),
		"craft_id": craft_id,
		"identity": {"source": source, "display_name": display_name, "title_text": title_text, "texture_path": texture_path, "pilot_text": pilot_text, "pilot_unit_id": pilot_unit_id, "pilot_display_name": pilot_display_name, "pilot_portrait_path": pilot_portrait_path},
		"status": {"state": state, "status_line": status_line, "progress": progress, "eta_seconds": eta_seconds, "passenger_count": passenger_count, "return_requested": return_requested},
		"next_flight": {"has_lz": has_lz, "lz_position": lz_position, "requested": requested, "staged": staged, "approach_index": approach_index, "approach_style": approach_style, "approach_path": approach_path, "arrival_mode": arrival_mode},
		"cooldown_remaining": cooldown_remaining,
		"live_drop_bootstrap_consumed": live_drop_bootstrap_consumed,
	}


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_source(value: String) -> void:
	source = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_display_name(value: String) -> void:
	display_name = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_title_text(value: String) -> void:
	title_text = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_texture_path(value: String) -> void:
	texture_path = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_pilot_text(value: String) -> void:
	pilot_text = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_pilot_unit_id(value: String) -> void:
	pilot_unit_id = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_pilot_display_name(value: String) -> void:
	pilot_display_name = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_pilot_portrait_path(value: String) -> void:
	pilot_portrait_path = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_status_line(value: String) -> void:
	status_line = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_eta_seconds(value: int) -> void:
	eta_seconds = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_return_requested(value: bool) -> void:
	return_requested = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_has_lz(value: bool) -> void:
	has_lz = value


## Checkpoint compatibility: preserve the supplied field value exactly.
func set_cooldown_remaining(value: float) -> void:
	cooldown_remaining = value
