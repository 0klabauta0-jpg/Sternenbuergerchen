extends RefCounted
## Lage eigener Kraefte je geladenem Ort (EINSATZ_RUECKWEG_STERNKARTE_2026_12_05). Reine Leseprojektion ueber den
## Einzelspieler-Snapshot: location_runtimes (Ortsregister des Ablaufs, Trupps vom Controller der Instanz, Schiffsorte),
## crafts (Schiffsnamen) und space_wings (Schiffsgruppen am SimulationRoot). Speichert nichts.
## Ergebnis: location_id -> {location_id, place_name, running, active, job_id, job_title, fireteams, craft_ids, ships, groups, line, details}
## Ein Ort ohne Trupps, Schiffe und Auftrag hat keine Lage. Einzelgruppen "solo:" zaehlen als Schiff, nicht als Schiffsgruppe.

const DISPLAY = preload("res://scripts/mission/campaign_display_catalog.gd")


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
		if fireteams.is_empty() and craft_ids.is_empty() and job_id.is_empty():
			continue
		var ships: Array = []
		var groups: Array = []
		for craft_id: String in craft_ids:
			ships.append(String(craft_names.get(craft_id, craft_id)))
			for wing_id: Variant in wings:
				var wing: Dictionary = Dictionary(wings[wing_id])
				if craft_id in Array(wing.get("craft_ids", [])) and not String(wing.get("name", wing_id)).begins_with("solo:") and not groups.has(String(wing.get("name", wing_id))):
					groups.append(String(wing.get("name", wing_id)))
		var running := not job_id.is_empty()
		var parts: PackedStringArray = ["Einsatz läuft" if running else "Ortsbesuch"]
		if not fireteams.is_empty(): parts.append("%d %s" % [fireteams.size(), "Trupp" if fireteams.size() == 1 else "Trupps"])
		if not ships.is_empty(): parts.append("%d %s" % [ships.size(), "Schiff" if ships.size() == 1 else "Schiffe"])
		if not groups.is_empty(): parts.append("%d %s" % [groups.size(), "Schiffsgruppe" if groups.size() == 1 else "Schiffsgruppen"])
		var team_texts: PackedStringArray = []
		for team: Dictionary in fireteams:
			var count := int(team.get("member_count", 0))
			team_texts.append("%s (%d)" % [String(team.get("label", team.get("fireteam_id", ""))), count] if count > 0 else String(team.get("label", team.get("fireteam_id", ""))))
		var details: PackedStringArray = []
		var job_title := String(Dictionary(jobs.get(job_id, {})).get("title", "")) if running else ""
		if not job_title.is_empty(): details.append("Auftrag: " + job_title)
		if not team_texts.is_empty(): details.append("Trupps: " + ", ".join(team_texts))
		if not ships.is_empty(): details.append("Schiffe: " + ", ".join(PackedStringArray(ships)))
		if not groups.is_empty(): details.append("Schiffsgruppen: " + ", ".join(PackedStringArray(groups)))
		result[location_id] = {"location_id": location_id, "place_name": DISPLAY.location_name(location_id, Dictionary(locations.get(location_id, {}))),
			"running": running, "active": bool(entry.get("active", false)), "job_id": job_id, "job_title": job_title,
			"fireteams": fireteams, "craft_ids": craft_ids, "ships": ships, "groups": groups,
			"line": " · ".join(parts), "details": "\n".join(details)}
	return result


## Ziel des Basisknopfs "Zum Einsatz": der zuletzt gefuehrte Einsatz, sonst der erste Ort mit Lage (leer = kein Einsatz).
static func return_target(presence: Dictionary) -> Dictionary:
	var first: Dictionary = {}
	for location_id: Variant in presence:
		var entry: Dictionary = presence[location_id]
		if bool(entry.get("active", false)): return entry
		if first.is_empty(): first = entry
	return first


## Schiffsname wie in der Sternkarte (Dropship heisst im Spiel Entermesser).
static func craft_title(craft: Dictionary) -> String:
	var shown := String(craft.get("display_name", craft.get("craft_id", "Schiff")))
	if String(craft.get("craft_type", "dropship")) == "dropship" and shown.begins_with("Dropship"): shown = "Entermesser" + shown.trim_prefix("Dropship")
	return shown
