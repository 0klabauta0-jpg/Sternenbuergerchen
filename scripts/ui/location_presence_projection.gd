extends RefCounted
## Lage eigener Kraefte je geladenem Ort (EINSATZ_RUECKWEG_STERNKARTE_2026_12_05). Reine Leseprojektion ueber den
## Einzelspieler-Snapshot: location_runtimes (Ortsregister des Ablaufs, Trupps vom Controller der Instanz, Schiffsorte),
## campaign.jobs (Auftragsstatus), crafts (Schiffsnamen) und space_wings (Schiffsgruppen am SimulationRoot). Speichert nichts.
## Ergebnis: location_id -> {location_id, place_name, running, active, job_id, job_title, fireteams, craft_ids, ships, groups,
##   line, plate, details}
## "running" (Einsatz laeuft) gilt nur, solange campaign.jobs[job_id].status == "active" ist - dasselbe Statuskriterium wie
## meta_layer_flow._campaign_location_visit_idle. Die job_id der Ortsidentitaet bleibt nach Abbruch oder Erfolg stehen und
## allein ergibt keine Lage. Ein Ort ohne Trupps, ohne Schiffe und ohne laufenden Auftrag hat keine Lage.
## Einzelgruppen "solo:" zaehlen als Schiff, nicht als Schiffsgruppe.

const DISPLAY = preload("res://scripts/mission/campaign_display_catalog.gd")
const RUNNING_HEAD := "Einsatz läuft"
const PRESENT_HEAD := "Kräfte vor Ort"
## Bis zu so vielen Trupps steht ihr Name in der Plakette, darueber die Anzahl.
const PLATE_TEAM_NAMES := 3
## Geschuetztes Leerzeichen: Angaben wie "1 Trupp" brechen in Labels nicht auseinander.
const NBSP := " "


static func project(snapshot: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var campaign: Dictionary = Dictionary(snapshot.get("campaign", {}))
	var locations: Dictionary = Dictionary(campaign.get("locations", {}))
	var jobs: Dictionary = Dictionary(campaign.get("jobs", {}))
	var craft_names: Dictionary = {}
	for craft_variant: Variant in Array(snapshot.get("crafts", [])):
		if craft_variant is Dictionary:
			var craft: Dictionary = craft_variant
			craft_names[String(craft.get("craft_id", ""))] = craft_title(craft)
	var wings: Dictionary = Dictionary(Dictionary(snapshot.get("space_wings", {})).get("wings", {}))
	for entry_variant: Variant in Array(snapshot.get("location_runtimes", [])):
		if not entry_variant is Dictionary:
			continue
		var entry: Dictionary = entry_variant
		var location_id := String(entry.get("location_id", ""))
		if location_id.is_empty() or location_id == "homebase":
			continue
		var fireteams: Array = []
		for team_variant: Variant in Array(entry.get("fireteams", [])):
			if team_variant is Dictionary: fireteams.append(Dictionary(team_variant).duplicate())
		var craft_ids: Array = []
		for craft_id: Variant in Array(entry.get("craft_ids", [])): craft_ids.append(String(craft_id))
		var job_id := String(entry.get("job_id", ""))
		var job: Dictionary = Dictionary(jobs.get(job_id, {})) if not job_id.is_empty() else {}
		var running := not job.is_empty() and String(job.get("status", "")) == "active"
		if fireteams.is_empty() and craft_ids.is_empty() and not running:
			continue
		var ships: Array = []
		var groups: Array = []
		for craft_id: String in craft_ids:
			ships.append(String(craft_names.get(craft_id, craft_id)))
			for wing_id: Variant in wings:
				var wing: Dictionary = Dictionary(wings[wing_id])
				var wing_name := String(wing.get("name", wing_id))
				if craft_id in Array(wing.get("craft_ids", [])) and not wing_name.begins_with("solo:") and not groups.has(wing_name):
					groups.append(wing_name)
		var team_names: Array = []
		for team: Dictionary in fireteams: team_names.append(String(team.get("label", team.get("fireteam_id", ""))))
		var team_texts: PackedStringArray = []
		for team: Dictionary in fireteams:
			var count := int(team.get("member_count", 0))
			var team_label := String(team.get("label", team.get("fireteam_id", "")))
			team_texts.append("%s (%d)" % [team_label, count] if count > 0 else team_label)
		var details: PackedStringArray = []
		var job_title := String(job.get("title", "")) if running else ""
		if not job_title.is_empty(): details.append("Auftrag: " + job_title)
		if not team_texts.is_empty(): details.append("Trupps: " + ", ".join(team_texts))
		if not ships.is_empty(): details.append("Schiffe: " + ", ".join(PackedStringArray(ships)))
		if not groups.is_empty(): details.append("Schiffsgruppen: " + ", ".join(PackedStringArray(groups)))
		result[location_id] = {"location_id": location_id, "place_name": DISPLAY.location_name(location_id, Dictionary(locations.get(location_id, {}))),
			"running": running, "active": bool(entry.get("active", false)), "job_id": job_id, "job_title": job_title,
			"fireteams": fireteams, "craft_ids": craft_ids, "ships": ships, "groups": groups,
			"line": status_line(running, team_names, ships.size(), groups.size(), false),
			"plate": status_line(running, team_names, ships.size(), groups.size(), true),
			"details": "\n".join(details)}
	return result


## Lagezeile: Kopf ("Einsatz läuft"/"Kräfte vor Ort"), Trupps, Schiffe, Schiffsgruppen. with_names: bis zu drei Trupps mit Namen.
static func status_line(running: bool, team_names: Array, ship_count: int, group_count: int, with_names: bool) -> String:
	var parts: PackedStringArray = [RUNNING_HEAD if running else PRESENT_HEAD]
	if not team_names.is_empty():
		if with_names and team_names.size() <= PLATE_TEAM_NAMES:
			parts.append(", ".join(PackedStringArray(team_names)))
		else:
			parts.append("%d %s" % [team_names.size(), "Trupp" if team_names.size() == 1 else "Trupps"])
	if ship_count > 0: parts.append("%d %s" % [ship_count, "Schiff" if ship_count == 1 else "Schiffe"])
	if group_count > 0: parts.append("%d %s" % [group_count, "Schiffsgruppe" if group_count == 1 else "Schiffsgruppen"])
	return " · ".join(parts)


## Lagezeile fuer Labels mit Umbruch: Leerzeichen innerhalb einer Angabe und vor "·" werden geschuetzt; umbrochen wird nur
## nach "·" ("Einsatz läuft ·" / "1 Trupp ·" / "1 Schiff").
static func wrap_safe(line: String) -> String:
	var parts: PackedStringArray = line.split(" · ")
	for index in parts.size(): parts[index] = parts[index].replace(" ", NBSP)
	return (NBSP + "· ").join(parts)


## Lage mehrerer Orte auf demselben Kartenmarker zusammengefasst: Kopf "Einsatz läuft", sobald einer laeuft; Trupps, Schiffe
## und Schiffsgruppen ueber alle Orte; Hinweis je Ort. Ein einzelner Ort bleibt unveraendert (plus location_ids).
static func merge(entries: Array) -> Dictionary:
	if entries.is_empty(): return {}
	var first: Dictionary = entries[0]
	if entries.size() == 1:
		return {"location_id": String(first.location_id), "location_ids": [String(first.location_id)], "line": String(first.line),
			"plate": String(first.plate), "running": bool(first.running), "details": String(first.details)}
	var running := false
	var team_names: Array = []
	var ships := 0
	var groups: Array = []
	var ids: Array = []
	var details: PackedStringArray = []
	for entry: Dictionary in entries:
		ids.append(String(entry.location_id))
		running = running or bool(entry.running)
		for team: Dictionary in Array(entry.fireteams): team_names.append(String(team.get("label", team.get("fireteam_id", ""))))
		ships += Array(entry.ships).size()
		for group: Variant in Array(entry.groups):
			if not groups.has(group): groups.append(group)
		details.append("%s · %s%s" % [String(entry.place_name), String(entry.line), ("\n" + String(entry.details)) if not String(entry.details).is_empty() else ""])
	return {"location_id": String(first.location_id), "location_ids": ids,
		"line": status_line(running, team_names, ships, groups.size(), false) + " · %d Orte" % ids.size(),
		"plate": status_line(running, team_names, ships, groups.size(), true) + " · %d Orte" % ids.size(),
		"running": running, "details": "\n".join(details)}


## Ziel des Basisknopfs: laufender Auftrag vor blosser Anwesenheit, darunter der zuletzt gefuehrte Ort zuerst, sonst die
## Registerreihenfolge (leer = keine Lage).
static func return_target(presence: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_rank := -1
	for location_id: Variant in presence:
		var entry: Dictionary = presence[location_id]
		var rank := (2 if bool(entry.get("running", false)) else 0) + (1 if bool(entry.get("active", false)) else 0)
		if rank > best_rank:
			best = entry
			best_rank = rank
	return best


## Schiffsname wie in der Sternkarte (Dropship heisst im Spiel Entermesser).
static func craft_title(craft: Dictionary) -> String:
	var shown := String(craft.get("display_name", craft.get("craft_id", "Schiff")))
	if String(craft.get("craft_type", "dropship")) == "dropship" and shown.begins_with("Dropship") and not shown.contains("Entermesser"): shown += " · Entermesser"  # A7: Rolle mit Nummer, dann Typ (wie frontier_ship_visuals)
	return shown
