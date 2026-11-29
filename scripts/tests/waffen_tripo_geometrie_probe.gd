extends SceneTree
## Vermessung der sechs Tripo-Waffen (art/waffen_tripo_20261128, Paket Tripo-Waffen 28.11.2026), kopflos.
## Roh: Laengsachse Z (Laenge 1,0), Unterkante y = 0, Mitte x = 0. Welches Z-Ende die Muendung ist, wird aus der
## Geometrie bestimmt (gleiche Rechnung wie personnel_model_catalog_verifier, Abschnitt W):
##   - Muendung = Ende mit dem kleineren Querschnitt (schmales Laufende) in den aeussersten 6 % der Laenge;
##   - Griff = tiefste Punkte (untere 12 % der Hoehe), deren Z-Mittel muss auf der Gegenseite der Muendung liegen;
##   - Raketenrohr (beide Enden gleich dick): vorn = Ende mit mehr Gelb (Warnband) in der Textur.
## Ausgabe je Waffe: WAFFE_GEO name=.. groesse=.. muendung_z=+1|-1 muendung=[x,y,z] griff_fraction=[..] ...
## Start: godot_console.exe --headless --path . -s scripts/tests/waffen_tripo_geometrie_probe.gd

const TOOL := preload("res://scripts/tests/waffen_tripo_geometrie.gd")
const NAMES: PackedStringArray = ["waffe_gewehr_01", "waffe_kompakt_01", "waffe_sani_01", "waffe_schwer_01", "waffe_sniper_01", "waffe_rakete_01"]


func _init() -> void:
	for n in NAMES:
		var path := "res://art/waffen_tripo_20261128/%s.glb" % n
		var info := TOOL.analyse(path)
		if info.is_empty():
			print("WAFFE_GEO name=%s FEHLT" % n)
			continue
		print("WAFFE_GEO name=%s groesse=%s dreiecke=%d muendung_z=%+d grund=%s quer_minus=%.3f quer_plus=%.3f gelb_minus=%d gelb_plus=%d griff_z=%.3f griff_gegenueber=%s muendung=%s muendung_netz_lokal=%s netz=%s griff_fraction=%s" % [
			n, str(info.size), int(info.triangles), int(info.muzzle_sign), String(info.reason), float(info.cross_minus), float(info.cross_plus),
			int(info.yellow_minus), int(info.yellow_plus), float(info.grip_z), str(info.grip_opposite), str(info.muzzle_point), str(info.muzzle_mesh_local), String(info.primary_mesh_path), str(info.grip_fraction)])
	quit()
