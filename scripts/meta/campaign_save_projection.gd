extends RefCounted
## Read-only projection shared by entry and exit UI. Files are read only when
## requested; no timers, cached gameplay state, writes or fallback load actions.
const DISPLAY = preload("res://scripts/mission/campaign_display_catalog.gd")
const HOME = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const ACTIVE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")

static func inspect_saved(loaded_home: Variant = null) -> Dictionary:
	var home: Dictionary = HOME.load_checkpoint() if loaded_home == null else loaded_home
	var metadata := {"home_time":FileAccess.get_modified_time(HOME.DEFAULT_PATH) if FileAccess.file_exists(HOME.DEFAULT_PATH) else 0, "active_time":0, "active_present":FileAccess.file_exists(ACTIVE.DEFAULT_PATH), "active_retired":false}
	var active: Dictionary = {}
	if home.get("ok", false) and metadata.active_present:
		metadata.active_retired = FileAccess.get_sha256(ACTIVE.DEFAULT_PATH) == String(home.payload.get("retired_active_checkpoint_sha256", ""))
		if not metadata.active_retired:
			var bootstrap = load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
			active = ACTIVE.load_checkpoint(bootstrap.validate)
			metadata.active_time = FileAccess.get_modified_time(ACTIVE.DEFAULT_PATH)
	var projection := project(home, active, metadata)
	return {"projection":projection, "home":home, "active":active}


## Read-only V4 solo scope: never infer a V4 overview from Introduction files.
## A pending loss is conservative until the guarded owner has resolved it.
static func inspect_v4_saved() -> Dictionary:
	var slot = load("res://scripts/meta/campaign_v4_solo_slot.gd")
	var home_version:String = ATOMIC.file_version(slot.HOME_PATH)
	var active_version:String = ATOMIC.file_version(slot.ACTIVE_PATH)
	var loss_version:String = ATOMIC.file_version(slot.LOSS_PATH)
	var home:Dictionary = HOME.load_checkpoint_bound(slot.HOME_PATH)
	if home.get("ok",false) and home.get("candidate",{}).get("version")!=4:
		home = {"ok":false,"reason":"invalid_home_binding"}
	var present:bool = active_version!="missing"
	var metadata := {"home_time":FileAccess.get_modified_time(slot.HOME_PATH) if FileAccess.file_exists(slot.HOME_PATH) else 0, "active_time":0, "active_present":present, "active_retired":false}
	var active:Dictionary = {}
	if home.get("ok",false) and present:
		var digest := FileAccess.get_sha256(slot.ACTIVE_PATH)
		var retired := String(home.payload.get("retired_active_checkpoint_sha256",""))
		metadata.active_retired = _matches_retired_digest(digest,retired)
		if not metadata.active_retired:
			var bootstrap = load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
			active = ACTIVE._load_checkpoint_internal(Callable(bootstrap,"validate_v4"),slot.ACTIVE_PATH,true)
			# V4's guarded slot does not silently fall back to Home for a
			# foreign Active artifact; its exact bytes must remain protected.
			if not active.get("ok",false) and active.get("reason","")=="active_home_mismatch":
				active = {"ok":false,"reason":"active_checkpoint_invalid"}
			metadata.active_time = FileAccess.get_modified_time(slot.ACTIVE_PATH)
	var projected:Dictionary = project(home,active,metadata)
	if loss_version!="missing":
		projected.continue_available = false
		projected.home_available = false
		projected.kind = "none"
		projected.blocked_reason = "pending_total_loss_unapplied"
		projected.summary = "Fortsetzen wartet auf die gesicherte Verarbeitung des ausstehenden Verlusts."
	if ATOMIC.file_version(slot.HOME_PATH)!=home_version or ATOMIC.file_version(slot.ACTIVE_PATH)!=active_version or ATOMIC.file_version(slot.LOSS_PATH)!=loss_version:
		projected.continue_available = false
		projected.home_available = false
		projected.kind = "none"
		projected.blocked_reason = "checkpoint_changed"
		projected.summary = "Der Spielstand wurde während der Prüfung geändert. Bitte erneut prüfen."
	return {"projection":projected,"home":home,"active":active}


static func _matches_retired_digest(digest:String,retired:String)->bool:
	return digest.length()==64 and retired.length()==64 and digest==retired

static func project(home: Dictionary, active: Dictionary, metadata: Dictionary, live: Dictionary = {}) -> Dictionary:
	var home_ok: bool = bool(home.get("ok", false))
	var active_required: bool = home_ok and bool(metadata.get("active_present", false)) and not bool(metadata.get("active_retired", false))
	var blocked: bool = active_required and not active.get("ok", false) and active.get("reason") != "active_home_mismatch"
	var active_ok: bool = active_required and bool(active.get("ok", false))
	var kind := "mission" if active_ok else ("home" if home_ok and not blocked else "none")
	var home_payload: Dictionary = home.get("payload", {})
	var identity: Dictionary = Dictionary(active.get("payload", {})).get("components", {}).get("identity", {}) if active_ok else {}
	var location_id := String(identity.get("location_id", "homebase"))
	var locations: Dictionary = Dictionary(home_payload.get("campaign", {})).get("locations", {})
	var place := DISPLAY.location_name(location_id, Dictionary(locations.get(location_id, {})))
	if location_id == "homebase": place += " (Heimatbasis)"
	var stamp := int(metadata.get("active_time" if active_ok else "home_time", 0))
	var reason := "active_checkpoint_invalid" if blocked else ("" if home_ok else String(home.get("reason", "checkpoint_missing")))
	var summary := "%s · %s\nGespeichert: %s" % ["Einsatzstand" if active_ok else "Stand an der Basis", place, time_text(stamp)]
	if blocked: summary = "Fortsetzen gesperrt: Einsatzstand ist nicht gültig.\nLetzter Stand an der Basis: Heimathafen (Heimatbasis) · %s\n„Stand an der Basis laden“ bietet eine ausdrückliche Wiederherstellung." % time_text(int(metadata.get("home_time", 0)))
	elif not home_ok: summary = "Noch kein gültiger Kampagnenstand vorhanden." if reason == "checkpoint_missing" else "Kampagnenstand kann nicht geladen werden. Vorhandene Dateien bleiben erhalten."
	return {"continue_available":home_ok and not blocked, "home_available":home_ok, "kind":kind, "location_id":location_id if kind != "none" else "", "location":place if kind != "none" else "", "saved_at_unix":stamp if kind != "none" else 0, "summary":summary, "blocked_reason":reason, "can_save":bool(live.get("can_save", false)), "save_blocked_reason":String(live.get("reason", "")), "save_blocked_text":blocked_text(String(live.get("reason", "")), String(live.get("detail", ""))), "has_unsaved_progress":bool(live.get("dirty", false))}

static func time_text(stamp: int) -> String:
	if stamp <= 0: return "Zeitpunkt unbekannt"
	var bias_minutes := int(Dictionary(Time.get_time_zone_from_system()).get("bias", 0))
	var local := Time.get_datetime_dict_from_unix_time(stamp + bias_minutes * 60)
	return "%02d.%02d.%04d %02d:%02d" % [int(local.day), int(local.month), int(local.year), int(local.hour), int(local.minute)]

## Speichern, erster Teil / 21.11. (S0): Jeder Ablehnungsgrund an der Basis hat einen eigenen Satz, der sagt, WARUM gerade nicht gespeichert wird
## und WANN es wieder geht. detail trennt Faelle desselben Grundes: bei away_from_checkpoint "flight" (Schiff im Flug) von "place" (Schiff an
## einem anderen Ort), bei base_checkpoint_aboard_context "home" (an der Basis) von "mission" (im Einsatz, der bisherige Satz).
## Fix-Runde 1 (W2): dieselben Saetze gelten fuer world_active (der Grund, den der Welt-Schutz im echten Flug und am Ort liefert), sobald
## "detail" den Zustand des Schiffs nennt; ohne detail bleibt es der alte Reise-Satz (mit Zeitpunkt).
const AWAY_TEXTS := {
	"flight": "Während der Reise kann noch nicht gespeichert werden. Es gilt der zuletzt gespeicherte Stand; nach der Landung an der Basis wird wieder gespeichert.",
	"place": "Ein Schiff steht noch an einem anderen Ort. Es gilt der zuletzt gespeicherte Stand; nach der Heimkehr zur Basis wird wieder gespeichert.",
	"": "Ein Schiff ist nicht an der Heimatbasis. Gespeichert wird, sobald alle Schiffe zu Hause sind.",
}
const BASE_TEXTS := {
	"checkpoint_clock_unsynced": "Speichern wartet auf den Spieltakt der Basis. Gleich noch einmal versuchen.",
	"checkpoint_pending_work": "Speichern wartet, bis laufende Befehle und Bewegungen abgeschlossen sind. Danach noch einmal versuchen.",
	"checkpoint_pending_selection": "Speichern wartet auf eine laufende Auswahl. Gleich noch einmal versuchen.",
	"checkpoint_pending_setup": "Speichern wartet auf die Aufstellung. Gleich noch einmal versuchen.",
	"checkpoint_pending_respawn": "Speichern wartet auf einen offenen Respawn. Danach erneut speichern.",
	"checkpoint_owner_unavailable": "Die Basiskarte ist gerade nicht erreichbar. Gleich noch einmal versuchen.",
	"ground_save_not_configured": "Die Basiskarte ist noch nicht eingerichtet. Gleich noch einmal versuchen.",
	"ground_save_terrain_revalidation_pending": "Die Basiskarte wird gerade neu bewertet. Gleich noch einmal versuchen.",
	"ground_save_pending_admission": "Eine Person wird gerade auf der Basiskarte aufgestellt. Gleich noch einmal versuchen.",
	"ground_save_topology_pending": "Die Wege der Basiskarte werden gerade berechnet. Gleich noch einmal versuchen.",
	"base_checkpoint_transport_pending": "Die Besatzung geht gerade an Bord. Danach erneut speichern.",
	"base_checkpoint_admission_pending": "Eine Person wird gerade in die Basis aufgenommen. Danach erneut speichern.",
	"movement_save_pending_stop": "Jemand bremst gerade noch ab. Gleich noch einmal versuchen.",
	"campaign_craft_count": "An der Basis ist kein Schiff eingetragen, deshalb kann nicht gespeichert werden.",
	"base_checkpoint_station_context": "Der Zustand einer Person passt gerade nicht zu ihrem Platz an der Basis. Gleich noch einmal versuchen.",
	"base_checkpoint_invalid_unit": "Eine Person an der Basis hat gerade keinen gültigen Zustand. Gleich noch einmal versuchen.",
	"base_checkpoint_ground_presence": "Eine Person ist an der Basis nicht auf der Karte zu finden. Gleich noch einmal versuchen.",
	"hex_checkpoint_api_unavailable": "Die Basiskarte kann gerade nicht gespeichert werden. Es gilt der zuletzt gespeicherte Stand.",
	"mission_identity_mismatch": "Dieser Ortsbesuch gehört zu keinem Auftrag und wird nicht als Einsatz gespeichert. Nach der Heimkehr zur Basis wird gespeichert.",
	"mission_scenario_mismatch": "Der Auftrag dieses Ortes läuft nicht mehr. Nach der Heimkehr zur Basis wird gespeichert.",
	"mission_crew_not_deployed": "Die Besatzung ist noch nicht ausgestiegen. Nach dem Aussteigen erneut speichern.",
	"launch_during_mission": "Gerade läuft ein Einsatz. Es gilt der zuletzt gespeicherte Stand; nach der Heimkehr zur Basis wird wieder gespeichert.",
}
const BASE_ABOARD_HOME_TEXT := "An der Basis kann gerade nicht gespeichert werden: Jemand an Bord gehört zu keinem Trupp. Kurz warten oder neu einteilen."
## Gruende, die vergehen, ohne dass der Spieler etwas tun muss: nur fuer sie merkt sich das Spiel einen Speicherwunsch.
const TRANSIENT_REASONS := [
	"away_from_checkpoint", "world_active", "preparation_in_progress", "cargo_transfer_active", "recruitment_pending", "shuttle_pending", "shuttle_active",
	"active_restore_pending", "checkpoint_pending_work", "checkpoint_clock_unsynced", "checkpoint_pending_setup", "checkpoint_pending_selection",
	"checkpoint_pending_respawn", "checkpoint_owner_unavailable", "ground_save_not_configured", "ground_save_terrain_revalidation_pending",
	"ground_save_pending_admission", "ground_save_topology_pending", "base_checkpoint_transport_pending", "base_checkpoint_admission_pending",
	"base_checkpoint_aboard_context", "movement_save_pending_stop", "checkpoint_recruit_presence_missing",
]
const PENDING_AWAY := {
	"flight": "Das Schiff ist unterwegs. Gespeichert wird, sobald es gelandet ist.",
	"place": "Ein Schiff steht noch an einem anderen Ort. Gespeichert wird nach der Heimkehr.",
	"": "Nicht alle Schiffe sind zu Hause. Gespeichert wird nach der Heimkehr.",
}
const PENDING_CAUSES := {
	"world_active": "Das Schiff ist auf Reise. Gespeichert wird nach der Landung.",
	"preparation_in_progress": "Besatzung oder Fracht werden noch vorbereitet. Gespeichert wird danach.",
	"cargo_transfer_active": "Der Frachttransfer läuft. Gespeichert wird danach.",
	"recruitment_pending": "Die Anwerbung läuft. Gespeichert wird danach.",
	"shuttle_pending": "Der Shuttletransport ist vorbereitet. Gespeichert wird danach.",
	"shuttle_active": "Der Shuttleflug läuft. Gespeichert wird nach dem Flug.",
	"active_restore_pending": "Der Einsatz wird noch geladen. Gespeichert wird danach.",
	"checkpoint_pending_work": "Befehle laufen noch. Gespeichert wird gleich.",
	"checkpoint_clock_unsynced": "Der Spieltakt der Basis wird abgeglichen. Gespeichert wird gleich.",
	"checkpoint_pending_setup": "Die Aufstellung läuft noch. Gespeichert wird gleich.",
	"checkpoint_pending_selection": "Eine Auswahl läuft noch. Gespeichert wird gleich.",
	"checkpoint_pending_respawn": "Ein Respawn läuft noch. Gespeichert wird danach.",
	"checkpoint_owner_unavailable": "Die Basiskarte wird noch aufgebaut. Gespeichert wird danach.",
	"base_checkpoint_transport_pending": "Die Besatzung geht an Bord. Gespeichert wird danach.",
	"base_checkpoint_admission_pending": "Eine Person wird in die Basis aufgenommen. Gespeichert wird danach.",
	"base_checkpoint_aboard_context": "Jemand an Bord gehört noch zu keinem Trupp. Gespeichert wird, sobald das geklärt ist.",
	"movement_save_pending_stop": "Jemand bremst noch ab. Gespeichert wird, sobald alle stehen.",
	"checkpoint_recruit_presence_missing": "Ein angeworbenes Mitglied fehlt noch in der Basis. Gespeichert wird, sobald es da ist.",
}

static func is_transient(reason: String) -> bool:
	return reason in TRANSIENT_REASONS

## Satz fuer die Rueckmeldung, wenn ein Speicherwunsch gemerkt wurde: "Speichern vorgemerkt: <Grund und Zeitpunkt>".
static func pending_text(reason: String, detail: String = "") -> String:
	var cause: String
	if reason == "away_from_checkpoint":
		cause = String(PENDING_AWAY.get(detail, PENDING_AWAY[""]))
	elif reason == "world_active" and (detail == "flight" or detail == "place"):
		cause = String(PENDING_AWAY[detail])
	elif reason.begins_with("ground_save_"):
		cause = "Die Basiskarte wird noch aufgebaut. Gespeichert wird danach."
	else:
		cause = String(PENDING_CAUSES.get(reason, "Der Zustand ändert sich gerade. Gespeichert wird, sobald es geht."))
	return "Speichern vorgemerkt: " + cause

static func blocked_text(reason: String, detail: String = "") -> String:
	if reason == "checkpoint_write_locked":
		# SPERREN_VERWAIST_UEBERNEHMEN_2026_12_05: detail traegt den Besitzer der Sperre, wenn die Sperre ihn kennt (save_lock.gd).
		if detail == "other_instance":
			return "Eine zweite laufende Spielinstanz verwendet den Spielstand gerade. Bitte die andere Instanz schließen."
		if detail == "own":
			return "Nach einem Speicherfehler bleibt der Spielstand in diesem Lauf gesperrt. Bitte das Spiel neu starten."
		return "Der Spielstand wird gerade verwendet oder ist nach einem Fehler gesperrt. Bitte später erneut versuchen."
	if reason in ["checkpoint_lock_marker_failed", "checkpoint_lock_release_failed", "checkpoint_lock_scope_invalid"]:
		return "Die Speichersperre konnte nicht sicher verwendet oder freigegeben werden. Bitte den Spielstand prüfen."
	if reason == "away_from_checkpoint":
		return String(AWAY_TEXTS.get(detail, AWAY_TEXTS[""]))
	# world_active ohne detail (Aufrufer ohne Schiffszustand) bleibt der Reise-Satz unten; mit detail flight/place gelten die Saetze von oben.
	if reason == "world_active" and (detail == "flight" or detail == "place"):
		return String(AWAY_TEXTS[detail])
	if reason == "base_checkpoint_aboard_context" and detail == "home":
		return BASE_ABOARD_HOME_TEXT
	# LC2h: Nach einem Abschuss nennt der Satz das Schiff beim Namen (detail "lost:<Name>|<Name>", vom Ablauf gesetzt).
	if reason == "mission_lifecycle_unsupported" and detail.begins_with("lost:") and detail.length() > 5:
		var lost_names: PackedStringArray = detail.substr(5).split("|")
		return "Im Einsatz kann gerade nicht gespeichert werden: %s %s abgestürzt. Es gilt der zuletzt gespeicherte Stand." % [" und ".join(lost_names), "sind" if lost_names.size() > 1 else "ist"]
	if BASE_TEXTS.has(reason):
		return String(BASE_TEXTS[reason])
	var messages := {"air_hostile_present":"Speichern geht gerade nicht: Ein feindlicher Flieger ist in der Luft.", "mission_planned_orders_unsupported":"Geplante Befehle zuerst ausführen oder entfernen.", "mission_movement_pending":"Bewegung abwarten: Gespeichert wird, sobald alle stehen.", "mission_lifecycle_busy":"Speichern wartet auf einen stabilen Einsatzstand.", "mission_combat_unsupported":"Während dieses Gefechts ist Speichern noch nicht verfügbar.", "away_from_checkpoint":"Während der Reise ist Speichern noch nicht verfügbar.", "world_active":"Während der Reise ist Speichern noch nicht verfügbar. Nach der Landung an der Basis wird wieder gespeichert.", "mission_travel_mismatch":"Während der Reise ist Speichern noch nicht verfügbar.", "shuttle_active":"Speichern wartet auf den Abschluss des Shuttleflugs.", "shuttle_pending":"Speichern wartet auf den Shuttletransport.", "cargo_transfer_active":"Speichern wartet auf den Frachttransfer.", "recruitment_pending":"Speichern wartet auf die Anwerbung.", "preparation_in_progress":"Speichern wartet auf die Vorbereitung von Besatzung oder Fracht.", "home_hex_checkpoint_unsupported":"Der aktuelle Heimatbasisstand ist im Einsatz nicht vollständig speicherbar.", "multiple_locations_unsupported":"Speichern mit mehreren aktiven Orten wird noch nicht unterstützt.", "active_restore_pending":"Der Einsatz wird noch geladen.", "campaign_unavailable":"Die Kampagne ist noch nicht bereit.", "campaign_bankrupt":"Pleite: Es wird nicht mehr gespeichert. Lade einen Spielstand oder beginne eine neue Kampagne.", "campaign_load_failed":"Die Kampagne konnte nicht geladen werden.",
		"mission_lifecycle_unsupported":"Im Einsatz kann gerade nicht gespeichert werden: Gegner, Verletzte, ein abgestürztes Schiff oder ein Auftragsschritt. Es gilt der zuletzt gespeicherte Stand.",
		"mission_enemy_unsupported":"Gefecht läuft – warten, bis alle Gegnerwellen eingetroffen sind. Der letzte Spielstand bleibt bis dahin erhalten.",
		# GEFECHTS_SAVE_FEUERPAUSE_2026_12_05: Mit Gegnern nur in einer Feuerpause speicherbar; eine alarmierte Streife traegt der Stand noch nicht.
		"mission_enemy_contact_unsupported":"Im Einsatz: Gefecht läuft – warten, bis die alarmierte Gegnerstreife erledigt oder nicht mehr alarmiert ist. Bis dahin gilt der zuletzt gespeicherte Stand.",
		"mission_fire_pause_required":"Im Einsatz erst in einer Feuerpause speicherbar: etwa 10 Sekunden ohne Schuss und ohne Sichtkontakt zu Gegnern. Es gilt der zuletzt gespeicherte Stand.",
		"mission_bleedout_pending":"Im Einsatz verblutet gerade eine Person; Speichern ist gleich danach wieder möglich. Es gilt der zuletzt gespeicherte Stand.",
		"home_ship_damage_unpersisted":"Der Rumpfschaden kann noch nicht gespeichert werden. Repariere das Schiff am lokalen Servicepad; bis dahin gilt der letzte Spielstand.",
		"home_ship_loss_unpersisted":"Der Zustand des zerstörten Schiffs kann noch nicht sicher gespeichert werden. Der letzte Spielstand bleibt erhalten.",
		"home_ship_systems_unavailable":"Der Schiffszustand kann gerade nicht sicher gespeichert werden. Der letzte Spielstand bleibt erhalten.",
		"v4_companion_pending":"Ein Einsatzstand muss zuerst sicher verarbeitet werden. Der letzte Spielstand bleibt erhalten.",
		"pending_total_loss_unapplied":"Ein ausstehender Verlust muss zuerst sicher verarbeitet werden. Der letzte Spielstand bleibt erhalten.",
		"pending_changed":"Der ausstehende Verluststand wurde verändert oder fehlt. Der letzte Spielstand bleibt erhalten.",
		# SP5 (Code-Review 04.12.): dauerhafte Gruende nennen die Handlung.
		"previous_checkpoint_invalid":"Der vorhandene Spielstand ist beschädigt und wird nicht überschrieben. Weiterspielen geht ohne Speichern, sonst eine neue Kampagne beginnen.",
		"pending_invalid":"Der ausstehende Verluststand ist unlesbar. Spiel neu starten und „Fortsetzen“ wählen; der letzte Spielstand bleibt erhalten.",
		"checkpoint_replace_failed":"Die Spielstanddatei ließ sich nicht ersetzen, vielleicht hält ein anderes Programm sie offen. Gleich noch einmal speichern.",
		"checkpoint_changed":"Der gespeicherte Stand wurde zwischenzeitlich geändert. Bitte erneut laden; die Datei bleibt erhalten.",
		"active_checkpoint_changed":"Der Einsatzstand wurde zwischenzeitlich geändert oder fehlt. Der letzte Spielstand bleibt erhalten.",
		"team_scope_required":"Dieser Teamstand kann hier nicht gespeichert werden. Der letzte Spielstand bleibt erhalten.",
		"mission_fleet_unsupported":"Mit mehr als einem Schiff kann im Einsatz noch nicht gespeichert werden. Es gilt der zuletzt gespeicherte Stand, etwa der von der Basis.",
		"home_personnel_unsupported":"Im Einsatz kann nur gespeichert werden, wenn der ganze Kader dabei ist. Es gilt der zuletzt gespeicherte Stand, etwa der von der Basis.",
		"home_checkpoint_mismatch":"Im Einsatz kann gerade nicht gespeichert werden: Der Kader hat sich seit dem Speichern an der Basis geändert. Nach der Rückkehr dort speichern.",
		"checkpoint_recruit_presence_missing":"Ein angeworbenes Mitglied fehlt noch in der Basis. Bitte später erneut speichern.",
		"base_checkpoint_aboard_context":"Im Einsatz kann gerade nicht gespeichert werden: Jemand an Bord gehört zu keinem Trupp. Es gilt der zuletzt gespeicherte Stand.",
		"runtime_unavailable":"Die Basis kann gerade nicht gespeichert werden. Kurz warten, bis Schiffe gelandet sind und alle stehen. Bleibt es so, hat jemand an Bord keinen Trupp."}
	if reason.is_empty(): return ""
	if messages.has(reason): return String(messages[reason])
	# Gruppen mit gemeinsamem Namensanfang (Personalstand der Basis, Bewegung, Basiskarte); bekannte Einzelgruende stehen oben.
	if reason.begins_with("base_checkpoint_"):
		return "Jemand an der Basis ist gerade mit Bett, Terminal oder einem Weg beschäftigt. Gleich noch einmal versuchen."
	if reason.begins_with("movement_save_"):
		return "Eine Person ist gerade in Bewegung. Gleich noch einmal versuchen."
	if reason.begins_with("ground_save_"):
		return "Die Basiskarte kann gerade nicht gespeichert werden. Gleich noch einmal versuchen."
	return "Dieser Zustand kann momentan nicht sicher gespeichert werden."

static func equivalent(left: Dictionary, right: Dictionary, full_precision: bool = false) -> bool:
	# Compare the persisted numeric domain, independent of whitespace and int/float
	# representation after JSON restore. Home and active stores deliberately use
	# different JSON precision; compare using the selected store's actual format.
	var a: Variant = JSON.parse_string(JSON.stringify(left, "", true, full_precision))
	var b: Variant = JSON.parse_string(JSON.stringify(right, "", true, full_precision))
	return a == b
