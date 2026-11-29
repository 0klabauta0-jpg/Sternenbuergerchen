extends "res://scripts/tests/campaign_first_sortie_player_path_probe.gd"
## Nur Messung (Figuren-Umstellung, 28.11.2026): laeuft die Pflicht-Endprobe unveraendert und schreibt alle 3 s eine
## Zeile MONITOR mit Bildzeit, Prozesszeit, Knoten/Objekten, Kampf-Figuren (Tripo/Kenney) und dem Fortschritt der
## Oberflaechen-Vorbereitung (Kartenteile). Zweck: Ursache von "TIMEOUT satellite_recovery actual mission instance
## exists" (reason preparation_timeout, 180-s-Grenze in meta_layer_flow.gd) eingrenzen.
## Start kopflos wie nachlauf.ps1 (frisches APPDATA, POLISA_TEST_PROFILE, SB_REVIEW2_USER_DIR), optional
## SB_FIGUREN_MODELL=kenney|tripo:
##   godot_console.exe --headless --path . -s scripts/tests/figur_endprobe_monitor_probe.gd

var _mon_last_usec := 0
var _mon_frames := 0
var _mon_max_ms := 0.0
var _mon_prev_usec := 0
const MON_VIEW_SCRIPT := preload("res://scripts/terrain/terrain_map_3d_view.gd")


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if _mon_prev_usec > 0:
		_mon_max_ms = maxf(_mon_max_ms, float(now - _mon_prev_usec) / 1000.0)
	_mon_prev_usec = now
	_mon_frames += 1
	if _mon_last_usec == 0:
		_mon_last_usec = now
	if now - _mon_last_usec >= 3000000:
		var views := 0
		var proxies := 0
		var tripo := 0
		var prefill := ""
		for n in root.find_children("*", "", true, false):
			if n.get_script() == MON_VIEW_SCRIPT:
				views += 1
				var snap: Dictionary = n.call("get_terrain_resource_preparation_snapshot")
				if String(snap.get("status", "")) == "preparing_resources":
					prefill = "%d/%d" % [int(snap.get("prepared_chunks", 0)), int(snap.get("expected_chunks", 0))]
			elif n is Node3D and n.has_meta("unit_model_scale"):
				proxies += 1
				if String(n.get_meta("unit_model_family", "")) == "tripo_soldier":
					tripo += 1
		print("MONITOR t=%.0fs bilder=%d ms_je_bild=%.1f max_ms=%.0f proc_ms=%.1f phys_ms=%.1f knoten=%d objekte=%d views=%d figuren=%d tripo=%d prefill=%s modus=%s" % [
			float(Time.get_ticks_msec()) / 1000.0, _mon_frames, 3000.0 / maxf(float(_mon_frames), 1.0), _mon_max_ms,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			get_node_count(), int(Performance.get_monitor(Performance.OBJECT_COUNT)), views, proxies, tripo, prefill,
			OS.get_environment("SB_FIGUREN_MODELL")])
		_mon_frames = 0
		_mon_max_ms = 0.0
		_mon_last_usec = now
	return false
