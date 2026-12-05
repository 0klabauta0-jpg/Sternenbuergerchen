extends RefCounted
## Pure offer projection. Ownership, payment and admission are separate commands.
const SETUP = preload("res://scripts/meta/skirmish_start_configuration.gd")
const POINTS = preload("res://scripts/meta/skirmish_points_catalog.gd")

static func build_offers(batch_id: String, recruiter: Dictionary, occupied_portraits: Dictionary) -> Array:
	if batch_id.strip_edges().is_empty() or String(recruiter.get("unit_id", "")).is_empty(): return []
	var skills: Dictionary = recruiter.get("skill_values", {})
	var communication: Dictionary = recruiter.get("communication_values", {})
	var leadership := clampf(float(skills.get("leadership", recruiter.get("skill_leadership", 0.0))), 0.0, 1.0)
	var speech := clampf(float(communication.get("speech_quality", recruiter.get("speech_quality", 0.0))), 0.0, 1.0)
	if not is_finite(leadership) or not is_finite(speech): return []
	var aptitude := (leadership + speech) * 0.5
	var used := occupied_portraits.duplicate()
	var offers: Array = []
	var setup = SETUP.new()
	for index in range(4):
		var hash_value := (batch_id + ":" + str(index)).sha256_text()
		var roll := float(hash_value.substr(0, 4).hex_to_int()) / 65535.0
		var score := clampf(0.18 + 0.42 * aptitude + 0.4 * roll, 0.0, 1.0)
		var experience := "veteran" if score >= 0.72 else ("trained" if score >= 0.42 else "junior")
		var roles := ["operator", "medic", "engineer", "pilot"] if aptitude >= 0.35 else ["operator", "operator", "medic", "operator"]
		var role: String = roles[index]
		var id := "polisa_recruit_" + (batch_id + ":" + str(index)).sha256_text().substr(0, 16)
		var configuration := {"role":role, "experience":experience, "armor":"suit", "weapon":"pistol"}
		var profile: Dictionary = setup.build_points_person(configuration, id, used)
		profile.player_profile_id = "campaign"
		used[String(profile.get("portrait_id", ""))] = true
		var quality: float = float(POINTS.EXPERIENCE[experience].value)
		offers.append({"id":id, "profile":profile, "role":String(POINTS.ROLES[role].label), "experience":String(POINTS.EXPERIENCE[experience].label), "quality":quality, "price":200 + int(POINTS.EXPERIENCE[experience].cost) * 3 + int(POINTS.ROLES[role].cost) * 2})
	return offers

## SP7: Rollen und Erfahrungsstufen fuer Rekruten ohne Anwerber (Nebenauftraege): Bodenrollen, Rekrutenniveau.
const CAMPAIGN_RECRUIT_ROLES: Array = ["operator", "medic", "engineer"]
const CAMPAIGN_RECRUIT_EXPERIENCE: Array = ["junior", "trained"]
const CAMPAIGN_RECRUIT_SPREAD := 0.12

## SP7: Eine eigene Person ueber denselben Profilweg wie das Polisa-Anwerben (build_points_person: Rolle, Werte, Persoenlichkeit, Portrait).
## Alles folgt aus seed (Kampagnenkennung) und unit_id; gleiche Eingaben ergeben dieselbe Person. fixed_role (Rolle aus POINTS.ROLES)
## und display_name gelten, wenn der Auftrag sie festlegt. Die Faehigkeitswerte streuen je Person um den Wert der Erfahrungsstufe.
## Ausruestung: leichte Ruestung, Pistole, als Zweitausruestung nur das rollentypische Werkzeug des Polisa-Wegs (Sanitaet: medictool).
## Reine Berechnung: aufgenommen und gespeichert wird die Person ueber register_campaign_recruit (Kader der Meta-Szene).
static func build_campaign_recruit(seed: String, unit_id: String, display_name: String, occupied_portraits: Dictionary, fixed_role: String = "") -> Dictionary:
	if seed.strip_edges().is_empty() or unit_id.strip_edges().is_empty(): return {}
	var key := seed.strip_edges() + ":" + unit_id.strip_edges()
	var hash_value := key.sha256_text()
	var role: String = fixed_role if POINTS.ROLES.has(fixed_role) else String(CAMPAIGN_RECRUIT_ROLES[hash_value.substr(0, 6).hex_to_int() % CAMPAIGN_RECRUIT_ROLES.size()])
	var experience := String(CAMPAIGN_RECRUIT_EXPERIENCE[hash_value.substr(6, 6).hex_to_int() % CAMPAIGN_RECRUIT_EXPERIENCE.size()])
	var profile: Dictionary = SETUP.new().build_points_person({"role":role, "experience":experience, "armor":"light", "weapon":"pistol"}, "campaign_recruit_" + hash_value.substr(12, 16), occupied_portraits, display_name)
	profile.unit_id = unit_id.strip_edges()
	profile.player_profile_id = "campaign"
	var values: Dictionary = profile.skill_values
	for skill: String in values.keys():
		var roll := float(("%s:%s" % [key, skill]).sha256_text().substr(0, 4).hex_to_int()) / 65535.0
		values[skill] = snappedf(clampf(float(values[skill]) + (roll - 0.5) * CAMPAIGN_RECRUIT_SPREAD, 0.0, 1.0), 0.01)
		profile["skill_" + skill] = values[skill]
		profile[skill] = values[skill]
	return profile
