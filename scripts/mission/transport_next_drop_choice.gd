extends RefCounted
## MCA-E2 (Missionscontroller-Aufteilung, 30.11.2026): Entscheidung je Schiff ueber die NAECHSTE Absetzung
## ("Pilot bleibt an Bord" ja/nein). Fehlt ein Eintrag, gilt DEFAULT_STAYS_ABOARD (seit 28.11., Paket I).
## Bewusst getrennt von der aktuellen Besatzung (_embarked_unit_ids/_deployed_unit_ids bleiben beim Transport).
## Lebenszeit: genau eine Controller-/Ortsinstanz; Datei-Continue stellt den Stand ueber den Transport-Checkpoint
## (OPTIONAL_FIELDS "_pilot_stays_aboard_by_craft") wieder her. Rein lokal, wird im Mehrspieler nicht repliziert.
## Owner-Grenze: kein Node, keine Signale, keine Kartenpruefung (macht der Controller vor toggle()).
## Task: docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md

const DEFAULT_STAYS_ABOARD := true

var _stays_aboard_by_craft: Dictionary = {}


## Kippt die Wahl und liefert den neuen Wert "bleibt an Bord". craft_id wird wie bisher vom Aufrufer normalisiert.
func toggle(craft_id: String) -> bool:
	var stays_aboard: bool = not bool(_stays_aboard_by_craft.get(craft_id, DEFAULT_STAYS_ABOARD))
	_stays_aboard_by_craft[craft_id] = stays_aboard
	return stays_aboard


func set_choice(craft_id: String, stays_aboard: bool) -> void:
	_stays_aboard_by_craft[craft_id] = stays_aboard


## Wie frueher in _is_pilot_kept_aboard: Schluessel ohne strip_edges.
func stays_aboard(craft_id: String) -> bool:
	return bool(_stays_aboard_by_craft.get(craft_id, DEFAULT_STAYS_ABOARD))


## Wie frueher _is_pilot_disembark_selected: Schluessel mit strip_edges.
func disembark_selected(craft_id: String) -> bool:
	return not bool(_stays_aboard_by_craft.get(craft_id.strip_edges(), DEFAULT_STAYS_ABOARD))


## Ersetzt den ganzen Stand (Checkpoint-Restore, Kompatibilitaets-Setter). Nur String-Schluessel mit bool-Wert.
func replace_all(values: Dictionary) -> void:
	var result: Dictionary = {}
	for craft in values:
		if craft is String and values[craft] is bool:
			result[craft] = values[craft]
	_stays_aboard_by_craft = result


func export_all() -> Dictionary:
	return _stays_aboard_by_craft.duplicate(true)


func forget(craft_id: String) -> void:
	_stays_aboard_by_craft.erase(craft_id)


func reset() -> void:
	_stays_aboard_by_craft.clear()
