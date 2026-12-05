class_name UiShellCashCalendar
extends RefCounted
## Kasse und Terminleiste der Kopfzeile (Paket O11): reine Textbausteine aus dem Spielzustand, kein Zustand, keine Regel.
## Eingabe ist der Zweig "singleplayer" des Operations-Schnappschusses (supply, campaign, emergency_tanker, crafts).
## Es wird nur gezeigt, was die Daten schon haben. Fehlendes steht als Luecke in "gaps" (Kasse) bzw. fehlt in der Liste (Termine).
##
## cash(sp)      -> {"available": bool, "rows": [{"label", "value", "tone"}], "gaps": [String]}
##                  tone: "normal" | "warn" | "good" | "muted".
## upcoming(sp)  -> [{"text", "rest", "seconds", "landings"}], zuerst nach Sekunden, dann nach Heimlandungen sortiert.

const CREDIT_TEXT: GDScript = preload("res://scripts/core/credit_text.gd")

const GAP_LEDGER: String = "Einnahmen und Ausgaben werden noch nicht mitgeschrieben."


static func cash(sp: Dictionary) -> Dictionary:
	var supply: Dictionary = Dictionary(sp.get("supply", {}))
	var result: Dictionary = {"available": false, "rows": [], "gaps": []}
	if not supply.has("credits"):
		return result
	var credits: int = int(supply.credits)
	var rows: Array = []
	rows.append({"label": "Stand", "value": CREDIT_TEXT.format(credits, " Credits"), "tone": "warn" if credits < 0 else "normal"})
	var debt: Dictionary = Dictionary(supply.get("debt", {}))
	var owed: int = maxi(0, -credits)
	rows.append({"label": "Schulden", "value": "%d Credits" % owed, "tone": "warn" if owed > 0 else "muted"})
	if not debt.is_empty():
		var limit: int = int(debt.get("debt_limit", 0))
		rows.append({"label": "Kreditrahmen", "value": "%d Credits" % limit, "tone": "normal"})
		rows.append({"label": "Noch frei", "value": "%d Credits" % maxi(0, limit - owed), "tone": "normal"})
		rows.append({"label": "Zinsen", "value": CREDIT_TEXT.interest_rule_text(float(debt.get("interest_rate", 0.0)), float(debt.get("interest_period_seconds", 0.0))), "tone": "muted"})
	result["available"] = true
	result["rows"] = rows
	result["gaps"] = [GAP_LEDGER]
	return result


static func upcoming(sp: Dictionary) -> Array:
	var entries: Array = []
	var campaign: Dictionary = Dictionary(sp.get("campaign", {}))
	var jobs: Dictionary = Dictionary(campaign.get("jobs", {}))
	var availability: Dictionary = Dictionary(campaign.get("job_availability", {}))
	for id: Variant in jobs:
		var job: Dictionary = Dictionary(jobs[id])
		if not bool(job.get("side", false)):
			continue
		var entry: Dictionary = Dictionary(availability.get(id, {}))
		var title: String = String(job.get("title", id))
		if bool(entry.get("waiting", false)):
			var wait: int = maxi(1, int(entry.get("wait_landings", 1)))
			entries.append({"text": "%s wieder verfügbar" % title, "rest": landings_text(wait), "seconds": -1, "landings": wait})
		elif String(job.get("status", "")) == "offered" and bool(entry.get("visible", false)) and int(entry.get("landings_left", -1)) >= 0:
			var left: int = int(entry.landings_left)
			entries.append({"text": "%s: Angebot endet" % title, "rest": landings_text(left), "seconds": -1, "landings": left})
	for order_variant: Variant in Array(campaign.get("standing_orders", [])):
		var order: Dictionary = Dictionary(order_variant)
		var remaining: int = int(order.get("lock_remaining_seconds", 0))
		if String(order.get("status", "")) == "locked" and remaining > 0:
			entries.append({"text": "%s wieder verfügbar" % String(order.get("title", order.get("id", ""))), "rest": clock_text(remaining), "seconds": remaining, "landings": -1})
	var tanker: Dictionary = Dictionary(Dictionary(sp.get("emergency_tanker", {})).get("orders", {}))
	for craft_id: Variant in tanker:
		var order_view: Dictionary = Dictionary(tanker[craft_id])
		var eta: int = ceili(float(order_view.get("eta_seconds", 0.0)))
		if eta > 0:
			entries.append({"text": "Nottanker für %s" % _craft_name(sp, String(craft_id)), "rest": clock_text(eta), "seconds": eta, "landings": -1})
	var supply: Dictionary = Dictionary(sp.get("supply", {}))
	if int(supply.get("credits", 0)) < 0 and not Dictionary(supply.get("debt", {})).is_empty():
		var debt: Dictionary = Dictionary(supply.debt)
		entries.append({"text": "Zinsen auf Schulden", "rest": "alle %s" % _period_text(float(debt.get("interest_period_seconds", 0.0))), "seconds": 1000000, "landings": -1})
	entries.sort_custom(_before)
	return entries


static func landings_text(count: int) -> String:
	return "in %d Heimlandung%s" % [count, "" if count == 1 else "en"]


static func clock_text(seconds: int) -> String:
	return "in %d:%02d" % [seconds / 60, seconds % 60]


static func _period_text(seconds: float) -> String:
	var minutes: float = seconds / 60.0
	if seconds >= 120.0 and is_equal_approx(minutes, floorf(minutes)):
		return "%d Minuten" % int(minutes)
	return "%d Sekunden" % int(ceil(seconds))


static func _craft_name(sp: Dictionary, craft_id: String) -> String:
	for craft: Variant in Array(sp.get("crafts", [])):
		if String(Dictionary(craft).get("craft_id", "")) == craft_id:
			return String(Dictionary(craft).get("display_name", craft_id))
	return craft_id


## Sekunden zuerst (kleinste zuerst), dann Heimlandungen (kleinste zuerst).
static func _before(a: Dictionary, b: Dictionary) -> bool:
	var a_timed: bool = int(a.seconds) >= 0
	var b_timed: bool = int(b.seconds) >= 0
	if a_timed != b_timed:
		return a_timed
	if a_timed:
		return int(a.seconds) < int(b.seconds)
	return int(a.landings) < int(b.landings)
