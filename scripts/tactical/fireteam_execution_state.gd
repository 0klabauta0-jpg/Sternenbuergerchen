extends RefCounted
## MCA-G11 (Missionscontroller-Aufteilung, 01.12.2026): Owner fuer den Ausfuehrungszustand der Trupps.
## Zweck: einzige Quelle dafuer, was ein Trupp gerade ausfuehrt (je fireteam_id hoechstens ein Eintrag je Art):
## - `phase_by_fireteam`            laufender Wegpunkt des Plans (oder Host-Vorgabe im Netz),
## - `ad_hoc_by_fireteam`           laufender Sofortbefehl,
## - `ad_hoc_resume_by_fireteam`    wohin der Trupp nach Sofortbefehl oder Unterdrueckung in den Plan zurueckkehrt,
## - `area_defense_by_fireteam`     laufende Gebietsverteidigung,
## - `area_attack_by_fireteam`      laufender Gebietsangriff,
## - `suppression_by_fireteam`      Unterdrueckungsstufe und Zeitgeber,
## - `suppression_interrupt_pending_by_fireteam`  Plan wurde durch Unterdrueckung unterbrochen (Rueckkehr vorgemerkt).
## Schreiben nur ueber die Commands unten. Die oeffentlichen Felder sind zum Lesen (typisiert, ohne Getter im Tickpfad).
## Der Tick des Controllers holt einen Eintrag, rechnet darauf und legt ihn mit set_* wieder ab; das Rechnen am
## geholten Eintrag ist Arbeit am Owner-Zustand innerhalb eines Ticks, keine zweite Quelle.
## Grenze: Der Owner kennt weder Controller noch Nodes und reiht keine Befehle ein; Bewegung und Kampf gehoeren
## FireteamMovementController, CombatLoop und SimulationRoot. Plaene: MissionOrderPlanStore (G10).
## Lebenszeit: genau eine Controller-/Ortsinstanz. Kein Save (wie bisher nicht gespeichert); Netz unveraendert.
## Task: docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_G6_G11_2026_12_01.md

var phase_by_fireteam: Dictionary = {}
var ad_hoc_by_fireteam: Dictionary = {}
var ad_hoc_resume_by_fireteam: Dictionary = {}
var area_defense_by_fireteam: Dictionary = {}
var area_attack_by_fireteam: Dictionary = {}
var suppression_by_fireteam: Dictionary = {}
var suppression_interrupt_pending_by_fireteam: Dictionary = {}


# --- Planwegpunkt ---

func set_phase(fireteam_id: Variant, execution: Dictionary) -> void:
	phase_by_fireteam[fireteam_id] = execution


func clear_phase(fireteam_id: Variant) -> void:
	phase_by_fireteam.erase(fireteam_id)


# --- Sofortbefehl und Rueckkehr in den Plan ---

func set_ad_hoc(fireteam_id: Variant, execution: Dictionary) -> void:
	ad_hoc_by_fireteam[fireteam_id] = execution


func clear_ad_hoc(fireteam_id: Variant) -> void:
	ad_hoc_by_fireteam.erase(fireteam_id)


func set_ad_hoc_resume(fireteam_id: Variant, resume_state: Dictionary) -> void:
	ad_hoc_resume_by_fireteam[fireteam_id] = resume_state


func clear_ad_hoc_resume(fireteam_id: Variant) -> void:
	ad_hoc_resume_by_fireteam.erase(fireteam_id)


# --- Gebietsbefehle ---

func set_area_defense(fireteam_id: Variant, execution: Dictionary) -> void:
	area_defense_by_fireteam[fireteam_id] = execution


func clear_area_defense(fireteam_id: Variant) -> void:
	area_defense_by_fireteam.erase(fireteam_id)


func set_area_attack(fireteam_id: Variant, execution: Dictionary) -> void:
	area_attack_by_fireteam[fireteam_id] = execution


func clear_area_attack(fireteam_id: Variant) -> void:
	area_attack_by_fireteam.erase(fireteam_id)


# --- Unterdrueckung ---

func set_suppression(fireteam_id: Variant, suppression: Dictionary) -> void:
	suppression_by_fireteam[fireteam_id] = suppression


func set_suppression_interrupt_pending(fireteam_id: Variant, pending: bool) -> void:
	suppression_interrupt_pending_by_fireteam[fireteam_id] = pending


func clear_suppression_interrupt_pending(fireteam_id: Variant) -> void:
	suppression_interrupt_pending_by_fireteam.erase(fireteam_id)


## Unterdrueckung aller Trupps verwerfen (Neuaufbau beim Missionsstart).
func clear_suppression() -> void:
	suppression_by_fireteam.clear()
	suppression_interrupt_pending_by_fireteam.clear()


# --- Zusammengesetzte Zustandswechsel ---

## Der laufende Plan eines Trupps wird unterbrochen (Sofortbefehl oder Unterdrueckung): Planwegpunkt und Gebietsbefehle enden.
func interrupt_plan(fireteam_id: Variant) -> void:
	phase_by_fireteam.erase(fireteam_id)
	area_defense_by_fireteam.erase(fireteam_id)
	area_attack_by_fireteam.erase(fireteam_id)


## Sofortbefehl beendet, Trupp kehrt in den Plan zurueck.
func end_ad_hoc(fireteam_id: Variant) -> void:
	ad_hoc_by_fireteam.erase(fireteam_id)
	ad_hoc_resume_by_fireteam.erase(fireteam_id)


## Alles Laufende eines Trupps verwerfen (nach dem Absetzen; die Unterdrueckungsstufe bleibt).
func clear_fireteam(fireteam_id: Variant) -> void:
	phase_by_fireteam.erase(fireteam_id)
	ad_hoc_by_fireteam.erase(fireteam_id)
	ad_hoc_resume_by_fireteam.erase(fireteam_id)
	area_defense_by_fireteam.erase(fireteam_id)
	area_attack_by_fireteam.erase(fireteam_id)
	suppression_interrupt_pending_by_fireteam.erase(fireteam_id)


## Laufende Befehle aller Trupps verwerfen (Planabgleich ohne laufende Ausfuehrung). Unterdrueckung bleibt stehen.
func clear_orders() -> void:
	phase_by_fireteam.clear()
	ad_hoc_by_fireteam.clear()
	ad_hoc_resume_by_fireteam.clear()
	area_defense_by_fireteam.clear()
	area_attack_by_fireteam.clear()


## Start einer Phase (GO): laufende Befehle aller Trupps und vorgemerkte Rueckkehr nach Unterdrueckung verwerfen.
func clear_orders_for_phase_start() -> void:
	clear_orders()
	suppression_interrupt_pending_by_fireteam.clear()


# --- Ersetzen ganzer Tabellen (ohne Kopie; Altverifier ueber die Properties des Controllers) ---

func replace_table(table_name: String, value: Dictionary) -> void:
	match table_name:
		"phase": phase_by_fireteam = value
		"ad_hoc": ad_hoc_by_fireteam = value
		"ad_hoc_resume": ad_hoc_resume_by_fireteam = value
		"area_defense": area_defense_by_fireteam = value
		"area_attack": area_attack_by_fireteam = value
		"suppression": suppression_by_fireteam = value
		"suppression_interrupt_pending": suppression_interrupt_pending_by_fireteam = value
		_: push_error("FireteamExecutionState.replace_table: unbekannte Tabelle %s" % table_name)


# --- Lesen ---

## Kein Trupp fuehrt einen Planwegpunkt oder Sofortbefehl aus.
func has_no_plan_or_ad_hoc() -> bool:
	return phase_by_fireteam.is_empty() and ad_hoc_by_fireteam.is_empty()


func debug_snapshot() -> Dictionary:
	return {
		"phase": phase_by_fireteam.keys(),
		"ad_hoc": ad_hoc_by_fireteam.keys(),
		"ad_hoc_resume": ad_hoc_resume_by_fireteam.keys(),
		"area_defense": area_defense_by_fireteam.keys(),
		"area_attack": area_attack_by_fireteam.keys(),
		"suppression": suppression_by_fireteam.keys(),
		"suppression_interrupt_pending": suppression_interrupt_pending_by_fireteam.duplicate(),
	}
