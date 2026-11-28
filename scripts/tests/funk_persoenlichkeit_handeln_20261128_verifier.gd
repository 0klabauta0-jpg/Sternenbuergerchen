extends SceneTree
## Paket 4 (Funk): Persoenlichkeit im Handeln.
## Prueft: Werte stehen in data/comms/persoenlichkeit_wirkung.json (10 bis 20 %), Truppwert (Fuehrer zur Haelfte), Rueckzugsschwelle
## im echten Gefechtstreiber (Draufgaenger haelt laenger aus als Vorsichtig), Deckungssuche (Vorsichtig frueher), Vorruecktempo,
## Moral und Frust, Funkguete, Gegner (fester Typ aus der Kennung), Gleichlauf (zweimal gerechnet = gleich) und den Rueckzugs-Satz
## des Truppfuehrers (Anlass rueckzug) einmal je Rueckzug.

const MISSION_SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const EFFECTS: GDScript = preload("res://scripts/meta/personality_effects.gd")
const PERSONALITY_CATALOG: GDScript = preload("res://scripts/meta/personality_catalog.gd")
const DRIVER = preload("res://scripts/tests/mission_combat_loop_driver.gd")
const MOVEMENT_CONTROLLER: GDScript = preload("res://scripts/tactical/fireteam_movement_controller.gd")
const BEHAVIOR_RESOLVER: GDScript = preload("res://scripts/tactical/fireteam_behavior_resolver.gd")
const PROGRESSION_RESOLVER: GDScript = preload("res://scripts/meta/mission_progression_resolver.gd")
const BREAKOUT_RESOLVER: GDScript = preload("res://scripts/tactical/tactical_breakout_resolver.gd")
const FUNK_SAETZE: GDScript = preload("res://scripts/tactical/funk_saetze.gd")
const TEST_UNIT_SCRIPT: GDScript = preload("res://scripts/npc/test_unit.gd")
const WIRKUNG_PFAD: String = "res://data/comms/persoenlichkeit_wirkung.json"
const TYPEN: PackedStringArray = ["profi", "draufgaenger", "vorsichtig", "spassvogel", "brummbaer"]

var _passed: int = 0
var _failed: int = 0


## Einheit fuer den Gefechtstreiber: nur das, was Unterdrueckung und Persoenlichkeit lesen.
class Kamerad extends Node2D:
	var unit_id: String = ""
	var team_id: String = "team_alpha"
	var fireteam_id: String = "ft1"
	var personality: String = ""
	var leadership: float = 0.5
	var vital: String = "fit"
	func get_unit_id() -> String: return unit_id
	func get_team_id() -> String: return team_id
	func get_fireteam_id() -> String: return fireteam_id
	func get_personality() -> String: return personality
	func get_vital_state() -> String: return vital
	func get_leadership_skill() -> float: return leadership
	func get_trait_ids() -> PackedStringArray: return PackedStringArray()
	func get_character_profile_bundle() -> Dictionary: return {"behavior_axes": {"contact_stability": 0.5}}


## Ohne eigene Verarbeitung; der Test treibt die Schritte selbst.
class RuhigerTreiber extends DRIVER:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)


## Einheit fuer Moral und Frust (Fuehrer, Mitglieder mit Fortschritt).
class Mitglied extends RefCounted:
	var unit_id: String = ""
	var personality: String = ""
	var progression: Dictionary = {"morale": 0.5, "frustration": 0.2}
	var vital: String = "fit"
	func get_unit_id() -> String: return unit_id
	func get_personality() -> String: return personality
	func get_vital_state() -> String: return vital


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== Persoenlichkeit im Handeln (Funk Paket 4) ===")
	_pruefe_datei()
	_pruefe_truppwert()
	_pruefe_rueckzugsschwelle_im_treiber()
	_pruefe_gegner()
	_pruefe_deckung()
	_pruefe_vorruecktempo()
	_pruefe_moral_und_frust()
	_pruefe_funkguete()
	_pruefe_gleichlauf()
	_pruefe_rueckzugssatz_ohne_einsatz()
	await _pruefe_rueckzugssatz_im_einsatz()
	_pruefe_verdrahtung()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------- Datei

func _pruefe_datei() -> void:
	EFFECTS.call("clear_cache")
	var datei: Dictionary = _lies_json(WIRKUNG_PFAD)
	_assert(not datei.is_empty(), "persoenlichkeit_wirkung.json ist lesbar")
	var typen: Dictionary = Dictionary(datei.get("typen", {}))
	_assert(Array(typen.keys()) == Array(TYPEN), "genau die fuenf Typen in der Reihenfolge der Persoenlichkeitsdatei")
	_assert(is_equal_approx(float(EFFECTS.call("leader_share")), 0.5), "Truppfuehrer zaehlt zur Haelfte (aus der Datei)")
	# Alle Staerken liegen bei 10 bis 20 % (Zuschlag: 0,05 Moral).
	var im_rahmen: bool = true
	var schluessel_gesamt: int = 0
	for typ in typen.keys():
		for schluessel in Dictionary(typen[typ]).keys():
			schluessel_gesamt += 1
			var wert: float = float(Dictionary(typen[typ])[schluessel])
			if schluessel == "moral_bonus":
				im_rahmen = im_rahmen and wert > 0.0 and wert <= 0.10
			else:
				var abstand: float = absf(wert - 1.0)
				if abstand < 0.0999 or abstand > 0.2001:
					im_rahmen = false
					print("INFO ausserhalb 10-20 %%: %s.%s = %s" % [typ, schluessel, str(wert)])
	_assert(im_rahmen and schluessel_gesamt >= 11, "alle %d Staerken liegen zwischen 10 und 20 %% (Moral-Zuschlag bis 0,10)" % schluessel_gesamt)
	# Vorgaben aus dem Auftrag, aus der Datei gelesen.
	_assert(is_equal_approx(float(EFFECTS.call("factor", "profi", "funkguete")), 1.10), "profi: Funkguete +10 %")
	_assert(float(EFFECTS.call("factor", "draufgaenger", "vorruecken_tempo")) > 1.1 and float(EFFECTS.call("factor", "vorsichtig", "vorruecken_tempo")) < 1.0, "Draufgaenger schneller, Vorsichtig langsamer beim Vorruecken")
	_assert(float(EFFECTS.call("factor", "draufgaenger", "rueckzug_schwelle")) > 1.0 and float(EFFECTS.call("factor", "vorsichtig", "rueckzug_schwelle")) < 1.0, "Draufgaenger Rueckzug spaeter, Vorsichtig frueher")
	_assert(float(EFFECTS.call("factor", "vorsichtig", "deckung_frueh")) > 1.0 and float(EFFECTS.call("factor", "draufgaenger", "deckung_frueh")) < 1.0, "Vorsichtig sucht frueher Deckung, Draufgaenger spaeter")
	_assert(float(EFFECTS.call("additive", "spassvogel", "moral_bonus")) > 0.0 and float(EFFECTS.call("factor", "spassvogel", "frust_anstieg")) < 1.0, "Spassvogel: Moral hoeher, Frust langsamer")
	_assert(float(EFFECTS.call("factor", "brummbaer", "frust_anstieg")) > 1.0 and float(EFFECTS.call("factor", "brummbaer", "beschuss_moral")) < 1.0, "Brummbaer: Frust schneller, Moral unter Beschuss langsamer")
	# Leer oder unbekannt bleibt neutral.
	_assert(is_equal_approx(float(EFFECTS.call("factor", "", "funkguete")), 1.0) and is_equal_approx(float(EFFECTS.call("factor", "unbekannt", "vorruecken_tempo")), 1.0) and is_equal_approx(float(EFFECTS.call("additive", "", "moral_bonus")), 0.0), "leere oder unbekannte Persoenlichkeit bleibt neutral")


# ---------------------------------------------------------------- Truppwert

func _pruefe_truppwert() -> void:
	# Fuehrer Draufgaenger (1,15) mit drei Vorsichtigen (0,85): 0,5*1,15 + 0,5*0,85 = 1,00.
	var gemischt: Array = [
		{"personality": "draufgaenger", "is_leader": true},
		{"personality": "vorsichtig", "is_leader": false},
		{"personality": "vorsichtig", "is_leader": false},
		{"personality": "vorsichtig", "is_leader": false},
	]
	var gewichte: Array = EFFECTS.call("squad_weights", gemischt)
	_assert(is_equal_approx(float(gewichte[0]), 0.5) and is_equal_approx(float(gewichte[1]), 1.0 / 6.0) and is_equal_approx(float(gewichte[3]), 1.0 / 6.0), "Gewichte: Fuehrer 0,5, die drei anderen je 1/6")
	var summe: float = 0.0
	for gewicht in gewichte:
		summe += float(gewicht)
	_assert(is_equal_approx(summe, 1.0), "Gewichte ergeben 1")
	_assert(is_equal_approx(float(EFFECTS.call("squad_value_from_entries", gemischt, "rueckzug_schwelle", false)), 1.0), "Truppwert: Fuehrer zur Haelfte (0,5*1,15 + 0,5*0,85 = 1,00)")
	# Fuehrer zaehlt mehr als die Menge: Draufgaenger-Fuehrer mit drei Neutralen liegt ueber 1,0 (0,5*1,15 + 0,5*1,0 = 1,075).
	var mit_neutralen: Array = [
		{"personality": "draufgaenger", "is_leader": true},
		{"personality": "", "is_leader": false}, {"personality": "", "is_leader": false}, {"personality": "", "is_leader": false},
	]
	_assert(is_equal_approx(float(EFFECTS.call("squad_value_from_entries", mit_neutralen, "rueckzug_schwelle", false)), 1.075), "Truppwert: Draufgaenger-Fuehrer, drei Neutrale = 1,075")
	# Der Fuehrer zaehlt mehr als sein Kopfanteil: Vorsichtiger Fuehrer mit drei Draufgaengern = 1,00 (halb/halb),
	# bei gleichem Gewicht aller waere es 1,075.
	var vorsichtig_fuehrt: Array = [
		{"personality": "vorsichtig", "is_leader": true},
		{"personality": "draufgaenger", "is_leader": false},
		{"personality": "draufgaenger", "is_leader": false},
		{"personality": "draufgaenger", "is_leader": false},
	]
	var ohne_fuehrer: Array = []
	for eintrag in vorsichtig_fuehrt:
		ohne_fuehrer.append({"personality": String(eintrag["personality"]), "is_leader": false})
	var wert_a: float = float(EFFECTS.call("squad_value_from_entries", vorsichtig_fuehrt, "rueckzug_schwelle", false))
	var wert_b: float = float(EFFECTS.call("squad_value_from_entries", ohne_fuehrer, "rueckzug_schwelle", false))
	_assert(is_equal_approx(wert_a, 1.0) and is_equal_approx(wert_b, 1.075) and wert_a < wert_b, "Truppwert: der Fuehrer zieht zur Haelfte (%s) statt zu einem Viertel (%s)" % [str(wert_a), str(wert_b)])
	# Nur der Fuehrer lebt: er zaehlt ganz. Ohne Fuehrer: alle gleich. Additiv: Spassvogel-Fuehrer, drei Neutrale = 0,025.
	_assert(is_equal_approx(float(EFFECTS.call("squad_value_from_entries", [{"personality": "vorsichtig", "is_leader": true}], "rueckzug_schwelle", false)), 0.85), "Nur der Fuehrer da: zaehlt ganz")
	_assert(is_equal_approx(float(EFFECTS.call("squad_value_from_entries", [{"personality": "vorsichtig", "is_leader": false}, {"personality": "draufgaenger", "is_leader": false}], "rueckzug_schwelle", false)), 1.0), "Ohne Fuehrer teilen alle gleich")
	var spass: Array = [{"personality": "spassvogel", "is_leader": true}, {"personality": "", "is_leader": false}, {"personality": "", "is_leader": false}, {"personality": "", "is_leader": false}]
	_assert(is_equal_approx(float(EFFECTS.call("squad_value_from_entries", spass, "moral_bonus", true)), 0.025), "Moral-Zuschlag: Spassvogel-Fuehrer, drei Neutrale = 0,025")
	# Lebende Mitglieder: ein Gefallener zaehlt nicht mit.
	var fuehrer := Mitglied.new()
	fuehrer.unit_id = "tw_1"
	fuehrer.personality = "draufgaenger"
	var lebt := Mitglied.new()
	lebt.unit_id = "tw_2"
	lebt.personality = "vorsichtig"
	var tot := Mitglied.new()
	tot.unit_id = "tw_3"
	tot.personality = "draufgaenger"
	tot.vital = "dead"
	var mit_toten: float = float(EFFECTS.call("squad_value", [fuehrer, lebt, tot], fuehrer, "rueckzug_schwelle", false))
	var ohne_toten: float = float(EFFECTS.call("squad_value", [fuehrer, lebt], fuehrer, "rueckzug_schwelle", false))
	_assert(is_equal_approx(mit_toten, ohne_toten) and is_equal_approx(ohne_toten, 1.0), "Gefallene zaehlen nicht (Fuehrer 1,15 und ein Lebender 0,85 = 1,00)")
	fuehrer.vital = "dead"
	_assert(is_equal_approx(float(EFFECTS.call("squad_value", [fuehrer, lebt, tot], fuehrer, "rueckzug_schwelle", false)), 0.85), "Fuehrer gefallen: die uebrigen Lebenden zaehlen")


# ---------------------------------------------------------------- Rueckzugsschwelle im echten Treiber

## Baut einen Trupp (Fuehrer + Mitglieder) im Treiber und laesst je Schritt einen Treffer einschlagen. Gibt die Zahl der Schritte
## bis "Festgenagelt" (Stufe 3) zurueck, -1 wenn nie erreicht, dazu den Wert je Schritt.
func _schritte_bis_festgenagelt(typen: Array, fuehrer_index: int = 0, team: String = "team_alpha", schluessel: String = "own:ft1", beschuss_je_schritt: int = 1) -> Dictionary:
	var treiber := RuhigerTreiber.new()
	root.add_child(treiber)
	var mitglieder: Array = []
	for index in range(typen.size()):
		var einheit := Kamerad.new()
		einheit.unit_id = "trupp_%s_%d" % [schluessel.replace(":", "_"), index]
		einheit.team_id = team
		einheit.personality = String(typen[index])
		einheit.leadership = 0.9 if index == fuehrer_index else 0.4
		root.add_child(einheit)
		mitglieder.append(einheit)
	var ergebnis: Dictionary = {"schritte": -1, "werte": [], "stufen": []}
	var tracker = treiber.call("get_suppression_tracker")
	for schritt in range(1, 41):
		for _schuss in range(beschuss_je_schritt):
			tracker.call("note_shot", schluessel, 18.0, true)
		treiber.call("_step_suppression_group", schluessel, mitglieder)
		var stufe: int = int(treiber.call("get_suppression_level", schluessel))
		ergebnis["werte"].append(snappedf(float(tracker.call("value_of", schluessel)), 0.0001))
		ergebnis["stufen"].append(stufe)
		if stufe >= 3 and int(ergebnis["schritte"]) < 0:
			ergebnis["schritte"] = schritt
			break
	for einheit in mitglieder:
		einheit.free()
	treiber.free()
	return ergebnis


func _pruefe_rueckzugsschwelle_im_treiber() -> void:
	var neutral: Dictionary = _schritte_bis_festgenagelt(["", "", "", ""])
	var draufgaenger: Dictionary = _schritte_bis_festgenagelt(["draufgaenger", "draufgaenger", "draufgaenger", "draufgaenger"])
	var vorsichtig: Dictionary = _schritte_bis_festgenagelt(["vorsichtig", "vorsichtig", "vorsichtig", "vorsichtig"])
	var brummbaer: Dictionary = _schritte_bis_festgenagelt(["brummbaer", "brummbaer", "brummbaer", "brummbaer"])
	var s_neutral: int = int(neutral["schritte"])
	var s_dauf: int = int(draufgaenger["schritte"])
	var s_vors: int = int(vorsichtig["schritte"])
	var s_brumm: int = int(brummbaer["schritte"])
	print("INFO Schritte bis Festgenagelt bei gleichem Beschuss (ein Treffer je halbe Sekunde): neutral %d, Draufgaenger %d, Vorsichtig %d, Brummbaer %d" % [s_neutral, s_dauf, s_vors, s_brumm])
	print("INFO Rueckzugszeitpunkt in Spielsekunden (30 Ticks je Schritt, 60 Ticks je Sekunde): neutral %.1f, Draufgaenger %.1f, Vorsichtig %.1f" % [float(s_neutral) * 0.5, float(s_dauf) * 0.5, float(s_vors) * 0.5])
	_assert(s_neutral > 0 and s_dauf > 0 and s_vors > 0 and s_brumm > 0, "alle Trupps werden bei gleichem Beschuss irgendwann festgenagelt")
	_assert(s_dauf > s_neutral and s_neutral > s_vors, "Draufgaenger-Trupp haelt laenger aus (%d Schritte) als neutral (%d) und Vorsichtig (%d)" % [s_dauf, s_neutral, s_vors])
	_assert(s_dauf >= s_vors + 2, "der Unterschied ist spuerbar (mindestens zwei Schritte = eine Sekunde)")
	_assert(s_brumm > s_neutral, "Brummbaer-Trupp: Moral faellt unter Beschuss langsamer (%d gegen %d Schritte)" % [s_brumm, s_neutral])
	# Der Fuehrer zaehlt zur Haelfte: bei drei neutralen Mitgliedern entscheidet seine Persoenlichkeit die Richtung.
	var dauf_fuehrt: Dictionary = _schritte_bis_festgenagelt(["draufgaenger", "", "", ""], 0)
	var vors_fuehrt: Dictionary = _schritte_bis_festgenagelt(["vorsichtig", "", "", ""], 0, "team_alpha", "own:ft2")
	print("INFO gemischte Trupps (drei Neutrale): Draufgaenger fuehrt %d Schritte, Vorsichtiger fuehrt %d Schritte" % [int(dauf_fuehrt["schritte"]), int(vors_fuehrt["schritte"])])
	_assert(int(dauf_fuehrt["schritte"]) > int(vors_fuehrt["schritte"]) and int(vors_fuehrt["schritte"]) < int(neutral["schritte"]) and int(dauf_fuehrt["schritte"]) >= int(neutral["schritte"]), "Fuehrer zaehlt zur Haelfte: Draufgaenger-Fuehrer haelt laenger aus (%d) als Vorsichtiger Fuehrer (%d), der Vorsichtige schon frueher als neutral (%d)" % [int(dauf_fuehrt["schritte"]), int(vors_fuehrt["schritte"]), int(neutral["schritte"])])
	# Die Schwelle selbst aus den echten Regeln: die Faktoren verschieben die Stufenschwelle um 15 %.
	var regeln: Dictionary = load("res://scripts/tactical/suppression_math.gd").call("load_rules")
	var math: GDScript = load("res://scripts/tactical/suppression_math.gd")
	var basis: float = float(math.call("level_threshold", regeln, 3, 0.5, 1.0))
	var hoch: float = float(math.call("level_threshold", regeln, 3, 0.5, float(EFFECTS.call("factor", "draufgaenger", "rueckzug_schwelle"))))
	var tief: float = float(math.call("level_threshold", regeln, 3, 0.5, float(EFFECTS.call("factor", "vorsichtig", "rueckzug_schwelle"))))
	print("INFO Schwelle Stufe 3 (Festgenagelt): neutral %.2f, Draufgaenger %.2f, Vorsichtig %.2f" % [basis, hoch, tief])
	_assert(hoch > basis and tief < basis and absf(hoch / basis - 1.15) < 0.001 and absf(tief / basis - 0.85) < 0.001, "Schwelle liegt bei +15 % (Draufgaenger) und -15 % (Vorsichtig)")


func _pruefe_gegner() -> void:
	# Gegner und Neutrale ohne Feld bekommen ihren festen Typ aus der Kennung, genau wie bei den Funksaetzen.
	var dauf_id: String = ""
	var vors_id: String = ""
	for nummer in range(1, 400):
		var kennung: String = "gegner_%d" % nummer
		var typ: String = String(PERSONALITY_CATALOG.call("from_id", kennung))
		if typ == "draufgaenger" and dauf_id.is_empty():
			dauf_id = kennung
		if typ == "vorsichtig" and vors_id.is_empty():
			vors_id = kennung
		if not dauf_id.is_empty() and not vors_id.is_empty():
			break
	_assert(not dauf_id.is_empty() and not vors_id.is_empty(), "Kennungen fuer Draufgaenger und Vorsichtig gefunden (%s, %s)" % [dauf_id, vors_id])
	var gegner_a := Kamerad.new()
	gegner_a.unit_id = dauf_id
	gegner_a.team_id = "team_rot"
	var gegner_b := Kamerad.new()
	gegner_b.unit_id = vors_id
	gegner_b.team_id = "team_rot"
	var eigener := Kamerad.new()
	eigener.unit_id = "eigener_ohne_feld"
	eigener.team_id = "team_alpha"
	_assert(String(EFFECTS.call("unit_personality", gegner_a, "team_alpha")) == "draufgaenger" and String(EFFECTS.call("unit_personality", gegner_b, "team_alpha")) == "vorsichtig", "Gegner ohne Feld: fester Typ aus der Kennung")
	_assert(String(EFFECTS.call("unit_personality", eigener, "team_alpha")).is_empty(), "eigene Person ohne Feld bleibt neutral")
	_assert(String(EFFECTS.call("unit_personality", gegner_a, "")).is_empty(), "ohne Angabe des eigenen Teams bleibt auch der Gegner neutral (kein Raten)")
	gegner_a.free()
	gegner_b.free()
	eigener.free()
	# Dieselbe Rechnung im Treiber, Gegnergruppe: Draufgaenger-Trupp haelt laenger aus als Vorsichtiger Trupp.
	var dauf_trupp: Dictionary = _schritte_bis_festgenagelt_gegner(dauf_id, "enemy:g_dauf")
	var vors_trupp: Dictionary = _schritte_bis_festgenagelt_gegner(vors_id, "enemy:g_vors")
	print("INFO Gegnergruppe: Draufgaenger %d Schritte, Vorsichtig %d Schritte" % [int(dauf_trupp["schritte"]), int(vors_trupp["schritte"])])
	_assert(int(dauf_trupp["schritte"]) > int(vors_trupp["schritte"]) and int(vors_trupp["schritte"]) > 0, "Gegner: Trupp mit Draufgaenger-Kennung haelt laenger aus als einer mit Vorsichtig-Kennung")


func _schritte_bis_festgenagelt_gegner(kennung: String, schluessel: String) -> Dictionary:
	var treiber := RuhigerTreiber.new()
	root.add_child(treiber)
	var gegner := Kamerad.new()
	gegner.unit_id = kennung
	gegner.team_id = "team_rot"
	gegner.fireteam_id = ""
	root.add_child(gegner)
	var tracker = treiber.call("get_suppression_tracker")
	var schritte: int = -1
	for schritt in range(1, 41):
		tracker.call("note_shot", schluessel, 18.0, true)
		treiber.call("_step_suppression_group", schluessel, [gegner])
		if int(treiber.call("get_suppression_level", schluessel)) >= 3:
			schritte = schritt
			break
	gegner.free()
	treiber.free()
	return {"schritte": schritte}


# ---------------------------------------------------------------- Deckung

func _pruefe_deckung() -> void:
	var steuerung = MOVEMENT_CONTROLLER.new()
	var vorsichtig = _einheit("deckung_vorsichtig", "vorsichtig")
	var draufgaenger = _einheit("deckung_draufgaenger", "draufgaenger")
	var ohne = _einheit("deckung_ohne", "")
	var werte: Dictionary = {}
	for haltung in ["cautious", "normal", "aggressive"]:
		var v: Dictionary = steuerung.call("resolve_contact_cover_thresholds", haltung, vorsichtig)
		var d: Dictionary = steuerung.call("resolve_contact_cover_thresholds", haltung, draufgaenger)
		var n: Dictionary = steuerung.call("resolve_contact_cover_thresholds", haltung, ohne)
		werte[haltung] = [v, d, n]
		_assert(float(v["sufficient_score"]) > float(n["sufficient_score"]) and float(n["sufficient_score"]) > float(d["sufficient_score"]), "Haltung %s: Vorsichtig verlangt bessere Deckung am Platz (%.1f) als neutral (%.1f) und Draufgaenger (%.1f)" % [haltung, float(v["sufficient_score"]), float(n["sufficient_score"]), float(d["sufficient_score"])])
		_assert(float(v["min_gain"]) < float(n["min_gain"]) and float(n["min_gain"]) < float(d["min_gain"]), "Haltung %s: Vorsichtig nimmt schon kleinen Gewinn mit (%.1f), Draufgaenger erst grossen (%.1f)" % [haltung, float(v["min_gain"]), float(d["min_gain"])])
	var normal_neutral: Dictionary = werte["normal"][2]
	_assert(is_equal_approx(float(normal_neutral["sufficient_score"]), 56.0) and is_equal_approx(float(normal_neutral["min_gain"]), 18.0), "ohne Persoenlichkeit bleiben die Schwellen wie bisher (56 und 18)")
	# Beispiel: Deckungswert 60 am Platz. Neutral reicht (>= 56), Vorsichtig sucht weiter (60 < 64,4), Draufgaenger bleibt.
	var cover_hier: float = 60.0
	_assert(cover_hier >= float(werte["normal"][2]["sufficient_score"]) and cover_hier < float(werte["normal"][0]["sufficient_score"]) and cover_hier >= float(werte["normal"][1]["sufficient_score"]), "Deckungswert 60 am Platz: Vorsichtig sucht frueher bessere Deckung, die anderen bleiben")
	steuerung = null
	vorsichtig.free()
	draufgaenger.free()
	ohne.free()
	# Gegner: Deckungsschwelle im Treiber (Deckungswert ab dem ein Gegner Deckung sucht).
	var treiber := RuhigerTreiber.new()
	root.add_child(treiber)
	var gegner_v := Kamerad.new()
	gegner_v.unit_id = "gegner_deckung_v"
	gegner_v.personality = "vorsichtig"
	gegner_v.team_id = "team_rot"
	var gegner_d := Kamerad.new()
	gegner_d.unit_id = "gegner_deckung_d"
	gegner_d.personality = "draufgaenger"
	gegner_d.team_id = "team_rot"
	var gegner_n := Kamerad.new()
	gegner_n.unit_id = "gegner_deckung_n"
	gegner_n.team_id = "team_alpha"
	var mindest_v: int = int(treiber.call("_enemy_limbo_cover_min_score_for", gegner_v))
	var mindest_d: int = int(treiber.call("_enemy_limbo_cover_min_score_for", gegner_d))
	var mindest_n: int = int(treiber.call("_enemy_limbo_cover_min_score_for", gegner_n))
	print("INFO Gegner suchen Deckung unter Deckungswert: Vorsichtig %d, neutral %d, Draufgaenger %d" % [mindest_v, mindest_n, mindest_d])
	_assert(mindest_v > mindest_n and mindest_n > mindest_d and mindest_n == 20, "Gegner: Vorsichtig sucht frueher Deckung (%d) als neutral (20) und Draufgaenger (%d)" % [mindest_v, mindest_d])
	gegner_v.free()
	gegner_d.free()
	gegner_n.free()
	treiber.free()


# ---------------------------------------------------------------- Vorruecktempo

func _pruefe_vorruecktempo() -> void:
	var dauf = _einheit("tempo_dauf", "draufgaenger")
	var vors = _einheit("tempo_vors", "vorsichtig")
	var neutral = _einheit("tempo_neutral", "")
	var marsch: Dictionary = {"command_type": "move_to_position", "target_position": Vector2(100.0, 0.0)}
	var angriff: Dictionary = {"command_type": "engage_area"}
	var deckung: Dictionary = {"command_type": "seek_cover"}
	var rueckzug: Dictionary = {"command_type": "move_to_position", "source_command_type": "retreat"}
	var deckungslauf: Dictionary = {"command_type": "move_to_position", "contact_cover_decision": "take_cover"}
	var f_dauf: float = float(EFFECTS.call("advance_speed_factor", dauf, marsch))
	var f_vors: float = float(EFFECTS.call("advance_speed_factor", vors, marsch))
	var f_neutral: float = float(EFFECTS.call("advance_speed_factor", neutral, marsch))
	print("INFO Vorruecktempo (Marschbefehl): Draufgaenger %.2f, neutral %.2f, Vorsichtig %.2f" % [f_dauf, f_neutral, f_vors])
	_assert(f_dauf > f_neutral and f_neutral > f_vors and is_equal_approx(f_neutral, 1.0), "Vorruecktempo: Draufgaenger schneller (%.2f), Vorsichtig langsamer (%.2f), neutral 1,00" % [f_dauf, f_vors])
	_assert(is_equal_approx(f_dauf, 1.15) and is_equal_approx(f_vors, 0.90), "Draufgaenger +15 %, Vorsichtig -10 % (aus der Datei)")
	_assert(float(EFFECTS.call("advance_speed_factor", dauf, angriff)) > 1.1, "auch beim Angriffsbefehl")
	_assert(is_equal_approx(float(EFFECTS.call("advance_speed_factor", dauf, deckung)), 1.0) and is_equal_approx(float(EFFECTS.call("advance_speed_factor", vors, rueckzug)), 1.0) and is_equal_approx(float(EFFECTS.call("advance_speed_factor", dauf, deckungslauf)), 1.0), "Deckung und Rueckzug zaehlen nie als Vorruecken")
	# Im echten Treiber (so ruft ihn SimulationRoot beim Tempo): derselbe Wert, ueber 1,0 erlaubt.
	var treiber := RuhigerTreiber.new()
	root.add_child(treiber)
	var t_dauf: float = float(treiber.call("get_suppression_move_factor", dauf, marsch))
	var t_vors: float = float(treiber.call("get_suppression_move_factor", vors, marsch))
	_assert(is_equal_approx(t_dauf, 1.15) and is_equal_approx(t_vors, 0.90), "Treiber liefert das Tempo fuer SimulationRoot (%.2f / %.2f)" % [t_dauf, t_vors])
	# Mit Unterdrueckung Stufe 1 (Tempo 0,8): Draufgaenger bleibt schneller als Vorsichtig.
	var tracker = treiber.call("get_suppression_tracker")
	tracker.call("set_state", "own:ft1", 1.5, 1)
	var u_dauf: float = float(treiber.call("get_suppression_move_factor", dauf, deckung))
	_assert(u_dauf <= 1.0, "bei Deckungsbefehl gibt es keinen Tempo-Zuschlag (%.2f)" % u_dauf)
	treiber.free()
	dauf.free()
	vors.free()
	neutral.free()


# ---------------------------------------------------------------- Moral und Frust

func _pruefe_moral_und_frust() -> void:
	# Im Einsatz: Spassvogel-Trupp hat hoehere Moral als ein Profi-Trupp (sonst gleich).
	var spass_trupp: Array = []
	var profi_trupp: Array = []
	for index in range(4):
		var s := Mitglied.new()
		s.unit_id = "moral_s_%d" % index
		s.personality = "spassvogel"
		spass_trupp.append(s)
		var p := Mitglied.new()
		p.unit_id = "moral_p_%d" % index
		p.personality = "profi"
		profi_trupp.append(p)
	var kontext_spass: Dictionary = BEHAVIOR_RESOLVER.call("_build_team_tactical_context", spass_trupp, spass_trupp[0], "blue", {})
	var kontext_profi: Dictionary = BEHAVIOR_RESOLVER.call("_build_team_tactical_context", profi_trupp, profi_trupp[0], "blue", {})
	var m_spass: float = float(kontext_spass.get("morale", 0.0))
	var m_profi: float = float(kontext_profi.get("morale", 0.0))
	print("INFO Moral im Trupp (Einsatz): Spassvogel %.3f, Profi %.3f" % [m_spass, m_profi])
	_assert(is_equal_approx(m_profi, 0.5) and is_equal_approx(m_spass, 0.55), "Moral im Trupp: Spassvogel 0,55 gegen Profi 0,50 (+0,05)")
	# Nach dem Einsatz: Frust und Moral aendern sich je nach Persoenlichkeit.
	var ergebnisse: Dictionary = {}
	for typ in TYPEN:
		var einheit: Dictionary = {"unit_id": "fort_%s" % typ, "display_name": typ, "personality": typ, "progression": {"morale": 0.5, "frustration": 0.2}, "skill_values": {}}
		var antwort: Dictionary = PROGRESSION_RESOLVER.call("_apply_deployed_unit_progression", einheit, {"success": false}, {"downed": true}, {}, "blue", {})
		var update: Dictionary = Dictionary(antwort.get("update", antwort))
		var morale_delta: float = float(update.get("morale_delta", antwort.get("morale_delta", 0.0)))
		var frust_delta: float = float(update.get("frustration_delta", antwort.get("frustration_delta", 0.0)))
		ergebnisse[typ] = {"moral": morale_delta, "frust": frust_delta}
	print("INFO Einsatzende bei Niederlage und Ausfall (Moral/Frust-Aenderung): %s" % str(ergebnisse))
	var neutral_antwort: Dictionary = PROGRESSION_RESOLVER.call("_apply_deployed_unit_progression", {"unit_id": "fort_ohne", "display_name": "ohne", "progression": {"morale": 0.5, "frustration": 0.2}, "skill_values": {}}, {"success": false}, {"downed": true}, {}, "blue", {})
	var neutral_update: Dictionary = Dictionary(neutral_antwort.get("update", neutral_antwort))
	var n_frust: float = float(neutral_update.get("frustration_delta", neutral_antwort.get("frustration_delta", 0.0)))
	var n_moral: float = float(neutral_update.get("morale_delta", neutral_antwort.get("morale_delta", 0.0)))
	_assert(n_frust > 0.0 and n_moral < 0.0, "Ausgangslage: Frust steigt und Moral faellt (%.3f / %.3f)" % [n_frust, n_moral])
	_assert(float(ergebnisse["brummbaer"]["frust"]) > n_frust and float(ergebnisse["spassvogel"]["frust"]) < n_frust, "Frust steigt beim Brummbaer schneller (%.3f) und beim Spassvogel langsamer (%.3f) als neutral (%.3f)" % [float(ergebnisse["brummbaer"]["frust"]), float(ergebnisse["spassvogel"]["frust"]), n_frust])
	_assert(float(ergebnisse["brummbaer"]["moral"]) > n_moral, "Brummbaer: Moral faellt langsamer (%.3f gegen %.3f)" % [float(ergebnisse["brummbaer"]["moral"]), n_moral])
	_assert(is_equal_approx(float(ergebnisse["profi"]["frust"]), n_frust) and is_equal_approx(float(ergebnisse["profi"]["moral"]), n_moral), "Profi bleibt ohne Frust- und Moral-Wirkung")
	# Sinkt der Frust (Erfolg), gilt der Faktor nicht (nur der Anstieg).
	_assert(is_equal_approx(float(EFFECTS.call("scale_frustration_delta", "brummbaer", -0.02)), -0.02) and is_equal_approx(float(EFFECTS.call("scale_morale_delta", "brummbaer", 0.02)), 0.02), "Faktoren wirken nur auf Anstieg (Frust) und Abfall (Moral)")


# ---------------------------------------------------------------- Funkguete

func _pruefe_funkguete() -> void:
	var fuehrer_daten: Dictionary = {
		"unit_id": "funk_1", "fireteam_id": "blue",
		"skill_values": {"leadership": 0.5, "discipline": 0.5, "awareness": 0.5, "recognition": 0.5},
		"communication_values": {"speech_quality": 0.5}, "behavior_axes": {}, "progression": {},
	}
	var profi_daten: Dictionary = fuehrer_daten.duplicate(true)
	profi_daten["personality"] = "profi"
	var brumm_daten: Dictionary = fuehrer_daten.duplicate(true)
	brumm_daten["personality"] = "brummbaer"
	var s_profi: Dictionary = BEHAVIOR_RESOLVER.call("build_leader_tactical_skill_snapshot", profi_daten, {})
	var s_brumm: Dictionary = BEHAVIOR_RESOLVER.call("build_leader_tactical_skill_snapshot", brumm_daten, {})
	var s_ohne: Dictionary = BEHAVIOR_RESOLVER.call("build_leader_tactical_skill_snapshot", fuehrer_daten, {})
	var klar_profi: float = float(s_profi["communication_clarity"])
	var klar_ohne: float = float(s_ohne["communication_clarity"])
	print("INFO Funkguete des Fuehrers: Profi %.3f, ohne %.3f, Brummbaer %.3f" % [klar_profi, klar_ohne, float(s_brumm["communication_clarity"])])
	_assert(klar_profi > klar_ohne, "Profi funkt klarer als ohne Persoenlichkeit")
	_assert(absf(klar_profi / klar_ohne - 1.10) < 0.01 or klar_profi >= 0.99, "Funkguete-Wirkung +10 %% (%.3f gegen %.3f)" % [klar_profi, klar_ohne])
	_assert(is_equal_approx(float(s_brumm["communication_clarity"]), klar_ohne), "Brummbaer: keine Funkguete-Wirkung")
	_assert(float(s_profi["discipline"]) > float(s_ohne["discipline"]), "Profi haelt Befehle genauer (Disziplin %.3f gegen %.3f)" % [float(s_profi["discipline"]), float(s_ohne["discipline"])])


# ---------------------------------------------------------------- Gleichlauf

func _pruefe_gleichlauf() -> void:
	# Zweimal dasselbe rechnen, alles gleich: Werte, Schritte, Faktoren.
	var lauf_a: Dictionary = _schritte_bis_festgenagelt(["draufgaenger", "vorsichtig", "spassvogel", "brummbaer"], 0, "team_alpha", "own:ft_gleich_a")
	var lauf_b: Dictionary = _schritte_bis_festgenagelt(["draufgaenger", "vorsichtig", "spassvogel", "brummbaer"], 0, "team_alpha", "own:ft_gleich_a")
	_assert(lauf_a["schritte"] == lauf_b["schritte"] and lauf_a["werte"] == lauf_b["werte"] and lauf_a["stufen"] == lauf_b["stufen"], "gleiche Eingabe, gleiches Ergebnis: Schritt %d, %d Werte gleich" % [int(lauf_a["schritte"]), Array(lauf_a["werte"]).size()])
	EFFECTS.call("clear_cache")
	var f1: float = float(EFFECTS.call("squad_value_from_entries", [{"personality": "vorsichtig", "is_leader": true}, {"personality": "brummbaer", "is_leader": false}], "beschuss_moral", false))
	EFFECTS.call("clear_cache")
	var f2: float = float(EFFECTS.call("squad_value_from_entries", [{"personality": "vorsichtig", "is_leader": true}, {"personality": "brummbaer", "is_leader": false}], "beschuss_moral", false))
	_assert(f1 == f2, "Truppwert nach Neuladen der Datei gleich (%s)" % str(f1))
	# Feste Faktoren, kein Zufall: die Wirkungsdatei kennt kein Zufallsfeld, und das Hilfsskript nutzt keinen Zufallsgenerator.
	var quelle: String = FileAccess.get_file_as_string("res://scripts/meta/personality_effects.gd")
	_assert(not quelle.contains("randf") and not quelle.contains("randi") and not quelle.contains("RandomNumberGenerator") and not quelle.contains("randomize"), "personality_effects.gd benutzt keinen Zufall")
	# Gleich fuer eigene Leute und Gegner (eine Rechnung): Eintrag mit demselben Typ ergibt denselben Faktor.
	var eigener := Kamerad.new()
	eigener.unit_id = "gleich_e"
	eigener.personality = "draufgaenger"
	var gegner := Kamerad.new()
	gegner.unit_id = "gleich_g"
	gegner.team_id = "team_rot"
	gegner.personality = "draufgaenger"
	_assert(is_equal_approx(float(EFFECTS.call("unit_factor", eigener, "vorruecken_tempo", "team_alpha")), float(EFFECTS.call("unit_factor", gegner, "vorruecken_tempo", "team_alpha"))), "eigene Leute und Gegner mit demselben Typ: derselbe Faktor")
	eigener.free()
	gegner.free()


# ---------------------------------------------------------------- Rueckzugssatz (Auftraggeber: Auftrag Punkt 5)

func _fassungen_rueckzug(typ: String) -> Array:
	var ergebnis: Array = []
	for stufe in ["kurz", "genau"]:
		for fassung in Array(FUNK_SAETZE.call("variants", "rueckzug", typ, stufe)):
			ergebnis.append(String(fassung))
	return ergebnis


func _pruefe_rueckzugssatz_ohne_einsatz() -> void:
	for typ in TYPEN:
		for klarheit in [0.2, 0.9]:
			var bruch: Dictionary = {
				"breakout_id": "rz_%s_%s" % [typ, str(klarheit)], "event_id": "rz_ereignis_%s_%s" % [typ, str(klarheit)], "plan_id": "plan_rz", "fireteam_id": "blue", "phase": 1,
				"breakout_class": "hold_and_report", "trigger": "suppressed_pinned", "priority": 80, "communication_clarity": klarheit,
				"communication_event_type": "breakout_adaptation",
			}
			var optionen: Dictionary = {"now_msec": 1000, "copy_trigger_override": "retreat", "event_context_extra": {"personality": typ, "team": "Blau", "unit_id": "rz_fuehrer"}}
			var ereignis: Dictionary = BREAKOUT_RESOLVER.call("build_communication_event", bruch, optionen)
			var satz: String = String(ereignis.get("short_text", ""))
			_assert(not satz.is_empty() and _passt_auf_fassung(satz, _fassungen_rueckzug(typ)), "%s, Funkguete %s: Rueckzug-Satz aus funk_saetze.json: '%s'" % [typ, str(klarheit), satz])
			if klarheit == 0.2:
				var kurz: Array = Array(FUNK_SAETZE.call("variants", "rueckzug", typ, "kurz"))
				_assert(_passt_auf_fassung(satz, kurz), "%s: schlechte Funkguete = kurze Fassung" % typ)
	# Ohne Anlass-Setzung bleibt der Weg wie bisher (kein Rueckzug-Satz).
	var bruch_alt: Dictionary = {"breakout_id": "rz_alt", "event_id": "rz_alt_ereignis", "plan_id": "plan_rz", "fireteam_id": "blue", "phase": 1, "breakout_class": "hold_and_report", "trigger": "suppressed_pinned", "priority": 80, "communication_clarity": 0.9, "communication_event_type": "breakout_adaptation"}
	var ereignis_alt: Dictionary = BREAKOUT_RESOLVER.call("build_communication_event", bruch_alt, {"now_msec": 1000})
	_assert(String(ereignis_alt.get("map_label", "")) == "Festgenagelt", "ohne Auswahl bleibt der bisherige Weg (Kartenwort Festgenagelt: '%s')" % String(ereignis_alt.get("map_label", "")))
	var ereignis_rz: Dictionary = BREAKOUT_RESOLVER.call("build_communication_event", bruch_alt, {"now_msec": 1000, "copy_trigger_override": "retreat", "event_context_extra": {"personality": "vorsichtig"}})
	_assert(String(ereignis_rz.get("map_label", "")) == "Rückzug", "mit Rueckzug-Anlass: Kartenwort Rückzug ('%s')" % String(ereignis_rz.get("map_label", "")))
	var vorsichtig_saetze: Array = _fassungen_rueckzug("vorsichtig")
	print("INFO Rueckzug, Vorsichtig, genaue Fassung: '%s'" % String(ereignis_rz.get("short_text", "")))
	_assert(vorsichtig_saetze.size() >= 4 and _passt_auf_fassung(String(ereignis_rz.get("short_text", "")), vorsichtig_saetze), "Vorsichtig sagt einen Rueckzug-Satz (zwei kurze, zwei genaue Fassungen in der Datei)")


func _pruefe_rueckzugssatz_im_einsatz() -> void:
	root.size = Vector2i(1280, 720)
	var mission: Node = MISSION_SCENE.instantiate()
	root.add_child(mission)
	for _frame in range(14):
		await process_frame
	var controller: Node = mission.get_node("TacticalController")
	var blau = controller.call("_resolve_fireteam_leader_for_behavior", "blue")
	_assert(blau != null, "[Einsatz] Truppfuehrer blau ist da")
	if blau == null:
		mission.queue_free()
		return
	blau.set("personality", "vorsichtig")
	var optionen: Dictionary = controller.call("build_retreat_event_options", "blue")
	_assert(String(optionen.get("copy_trigger_override", "")) == "retreat" and String(Dictionary(optionen.get("event_context_extra", {})).get("personality", "")) == "vorsichtig", "[Einsatz] Rueckzug-Optionen nennen Anlass retreat und die Persoenlichkeit des Fuehrers")
	_assert(String(Dictionary(optionen.get("event_context_extra", {})).get("team", "")) == "Blau", "[Einsatz] Truppname deutsch (Blau)")
	# Die Stelle im Spielcode: Uebergang auf Stufe 3 unterbricht den Plan und sendet den Rueckzug einmal.
	var zaehler_vorher: int = _zaehle_rueckzugsblasen(controller)
	var execution: Dictionary = {"phase": 0, "waypoint_index": -1}
	controller.get("_phase_execution_by_fireteam")["blue"] = execution
	var plan_klasse: GDScript = load("res://scripts/command/fireteam_order_plan.gd")
	var plan = plan_klasse.new({"plan_id": "rueckzug_plan", "fireteam_id": "blue", "phase": 0})
	controller.get("_order_plans_by_key")[controller.call("_build_order_plan_key", "blue", 0)] = plan
	controller.call("_interrupt_plan_for_suppression", "blue")
	for _frame in range(6):
		await process_frame
	var blasen: Array = Array(controller.call("get_fireteamleader_feedback_bubble_snapshot"))
	var text_blau: String = ""
	var blasen_blau: int = 0
	for blase_variant in blasen:
		var blase: Dictionary = Dictionary(blase_variant)
		if String(blase.get("fireteam_id", "")) == "blue":
			text_blau = String(blase.get("text", ""))
			blasen_blau += 1
	print("INFO Einsatz, Vorsichtig, festgenagelt: Blase '%s' (%d Blase(n) an Blau)" % [text_blau, blasen_blau])
	_assert(blasen_blau <= 1, "[Einsatz] je Trupp hoechstens eine Blase")
	_assert(not text_blau.is_empty() and _passt_auf_fassung(text_blau, _fassungen_rueckzug("vorsichtig")), "[Einsatz] Truppfuehrer Vorsichtig sagt einen Rueckzug-Satz: '%s'" % text_blau)
	var zaehler_nachher: int = _zaehle_rueckzugsblasen(controller)
	_assert(zaehler_nachher == zaehler_vorher + 1, "[Einsatz] genau ein Rueckzug-Satz je Rueckzug (%d -> %d)" % [zaehler_vorher, zaehler_nachher])
	mission.queue_free()
	await process_frame


func _zaehle_rueckzugsblasen(controller: Node) -> int:
	var anzahl: int = 0
	for ereignis_variant in Array(controller.get("_tactical_communication_events")):
		var ereignis: Dictionary = Dictionary(ereignis_variant)
		if String(ereignis.get("map_label", "")) == "Rückzug":
			anzahl += 1
	return anzahl


# ---------------------------------------------------------------- Verdrahtung (Stellen im Spielcode)

func _pruefe_verdrahtung() -> void:
	var treiber: String = FileAccess.get_file_as_string("res://scripts/tests/mission_combat_loop_driver.gd")
	_assert(treiber.contains("squad_value(members, leader, \"rueckzug_schwelle\"") and treiber.contains("squad_value(members, leader, \"beschuss_moral\""), "Treiber: Rueckzugsschwelle und Moral unter Beschuss aus dem Truppwert")
	_assert(treiber.contains("advance_speed_factor(unit, cmd"), "Treiber: Vorruecktempo")
	var simulation: String = FileAccess.get_file_as_string("res://scripts/core/simulation_root.gd")
	_assert(simulation.contains("_movement_suppression_provider.call(unit, cmd)), 0.0, 2.0)"), "SimulationRoot: Tempo darf ueber 1,0 liegen (0 bis 2)")
	var steuerung: String = FileAccess.get_file_as_string("res://scripts/tactical/fireteam_movement_controller.gd")
	_assert(steuerung.contains("resolve_contact_cover_thresholds(tactical_stance, record.get(\"unit\""), "Bewegungssteuerung: Deckungssuche nutzt die Persoenlichkeit der Einheit")
	var sandkasten: String = FileAccess.get_file_as_string("res://scripts/tests/mission_tactical_sandbox_controller.gd")
	_assert(sandkasten.contains("build_retreat_event_options(fireteam_id)"), "Taktikcontroller: Uebergang auf Festgenagelt sendet den Rueckzug")


# ---------------------------------------------------------------- Hilfen

func _einheit(kennung: String, personality: String):
	var einheit = TEST_UNIT_SCRIPT.new()
	var konfig: Dictionary = {"unit_id": kennung, "display_name": kennung, "fireteam_id": "blue"}
	if not personality.is_empty():
		konfig["personality"] = personality
	einheit.call("apply_identity_config", konfig, false)
	return einheit


func _lies_json(pfad: String) -> Dictionary:
	if not FileAccess.file_exists(pfad):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(pfad))
	return Dictionary(parsed) if typeof(parsed) == TYPE_DICTIONARY else {}


func _passt_auf_fassung(satz: String, fassungen: Array) -> bool:
	var platzhalter := RegEx.new()
	platzhalter.compile("\\{[a-z]+\\}")
	for fassung_variant in fassungen:
		var fassung: String = String(fassung_variant)
		if fassung == satz:
			return true
		if not fassung.contains("{"):
			continue
		var regex_text: String = "^"
		var position: int = 0
		for treffer in platzhalter.search_all(fassung):
			regex_text += _regex_maskiert(fassung.substr(position, treffer.get_start() - position)) + ".*"
			position = treffer.get_end()
		regex_text += _regex_maskiert(fassung.substr(position)) + "$"
		var regex := RegEx.new()
		if regex.compile(regex_text) == OK and regex.search(satz) != null:
			return true
	return false


func _regex_maskiert(text: String) -> String:
	var ergebnis: String = text.replace("\\", "\\\\")
	for zeichen in [".", "+", "*", "?", "[", "]", "^", "$", "(", ")", "{", "}", "|"]:
		ergebnis = ergebnis.replace(zeichen, "\\" + zeichen)
	return ergebnis


func _assert(bedingung: bool, nachricht: String) -> void:
	if bedingung:
		_passed += 1
		print("PASS: %s" % nachricht)
		return
	_failed += 1
	print("FAIL: %s" % nachricht)
