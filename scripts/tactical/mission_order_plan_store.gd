extends RefCounted
## MCA-G10 (Missionscontroller-Aufteilung, 01.12.2026): Owner fuer die Befehlsplaene eines Einsatzes.
## Zweck: einzige Quelle fuer
## - Wegpunktplaene je Trupp und Phase (`order_plans_by_key`, Schluessel "<fireteam>|<phase>"),
## - Gebietsbefehle (`area_orders_by_id`),
## - gemeinsame Plaene mehrerer Trupps (`multi_fireteam_plans_by_id`),
## - die drei Zaehler, aus denen der Controller neue Kennungen bildet.
## Schreiben (Eintragen, Entfernen, Leeren, Zaehler) nur ueber die Commands unten. Die oeffentlichen Felder sind zum
## Lesen und Durchlaufen. Die Plan- und Befehlsobjekte selbst (Wegpunktlisten, Status eines Wegpunkts) veraendert
## weiterhin die Planlogik des Controllers ueber die geholte Referenz; das ist Arbeit am Eintrag, keine zweite Quelle.
## Grenze: Der Owner kennt weder Controller noch Nodes und loest keine Befehle aus. Ausfuehrung: FireteamExecutionState.
## Lebenszeit: genau eine Controller-/Ortsinstanz. Save/Netz: die Planform in get_planning_state bleibt unveraendert.
## Der stabile Missions-Checkpoint speichert keine Plaene; er verlangt leere Tabellen und liest sie ueber die
## Kompatibilitaets-Properties des Controllers (_order_plans_by_key, _area_orders_by_id).
## Task: docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_G6_G11_2026_12_01.md

var order_plans_by_key: Dictionary = {}
var area_orders_by_id: Dictionary = {}
var multi_fireteam_plans_by_id: Dictionary = {}
var waypoint_sequence: int = 0
var area_order_sequence: int = 0
var multi_fireteam_plan_sequence: int = 0


# --- Wegpunktplaene ---

func put_order_plan(plan_key: Variant, plan: Variant) -> void:
	order_plans_by_key[plan_key] = plan


func remove_order_plan(plan_key: Variant) -> void:
	order_plans_by_key.erase(plan_key)


func clear_order_plans() -> void:
	order_plans_by_key.clear()


## Ganze Tabelle ersetzen (ohne Kopie; Checkpoint und Altverifier ueber die Property des Controllers).
func replace_order_plans(value: Dictionary) -> void:
	order_plans_by_key = value


## Naechste Wegpunktnummer (zaehlt hoch).
func next_waypoint_number() -> int:
	waypoint_sequence += 1
	return waypoint_sequence


func set_waypoint_sequence(value: int) -> void:
	waypoint_sequence = value


# --- Gebietsbefehle ---

func put_area_order(area_order_id: Variant, area_order: Variant) -> void:
	area_orders_by_id[area_order_id] = area_order


func remove_area_order(area_order_id: Variant) -> void:
	area_orders_by_id.erase(area_order_id)


func clear_area_orders() -> void:
	area_orders_by_id.clear()


func replace_area_orders(value: Dictionary) -> void:
	area_orders_by_id = value


func next_area_order_number() -> int:
	area_order_sequence += 1
	return area_order_sequence


func set_area_order_sequence(value: int) -> void:
	area_order_sequence = value


# --- Gemeinsame Plaene mehrerer Trupps ---

func put_multi_fireteam_plan(plan_id: Variant, plan: Variant) -> void:
	multi_fireteam_plans_by_id[plan_id] = plan


func remove_multi_fireteam_plan(plan_id: Variant) -> void:
	multi_fireteam_plans_by_id.erase(plan_id)


func clear_multi_fireteam_plans() -> void:
	multi_fireteam_plans_by_id.clear()


func replace_multi_fireteam_plans(value: Dictionary) -> void:
	multi_fireteam_plans_by_id = value


func next_multi_fireteam_plan_number() -> int:
	multi_fireteam_plan_sequence += 1
	return multi_fireteam_plan_sequence


func set_multi_fireteam_plan_sequence(value: int) -> void:
	multi_fireteam_plan_sequence = value


func debug_snapshot() -> Dictionary:
	return {
		"order_plan_keys": order_plans_by_key.keys(),
		"area_order_ids": area_orders_by_id.keys(),
		"multi_fireteam_plan_ids": multi_fireteam_plans_by_id.keys(),
		"waypoint_sequence": waypoint_sequence,
		"area_order_sequence": area_order_sequence,
		"multi_fireteam_plan_sequence": multi_fireteam_plan_sequence,
	}
