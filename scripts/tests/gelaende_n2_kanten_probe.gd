extends SceneTree
## Paket N2.0 (Gelaende, Kanten klaeren): nur lesen. satellite_crash_site (oder SB_N2_KARTE=<Kartenname>).
## Kopflos: godot_console.exe --headless --path . -s res://scripts/tests/gelaende_n2_kanten_probe.gd
## Schreibt nach SB_N2_OUT (Vorgabe C:/dev/SternenBuergerchen-builds/gelaende-2026-11-29/n2/daten):
##   kanten_<karte>.csv  je Feld: q,r,stand,hoehenstufe,walk,flat,pad,sand,unwalk,rampe,explicit,objekt,hdiff_bits,wand_bits
##   kantenliste_<karte>.csv  je Hoehenkante: q,r,d,stand_a,stand_b,delta,begehbar,grund,fels_mitte,fels_a,fels_b
##   fels_<karte>.png + fels_<karte>.txt  Bild "Fels" der Landschaft (2 Punkte je Feld) und seine Begrenzung
## Ausgabe: Kantentabelle, Fels-Werte je Art, Zahl schmaler Zwischenstufen (Vorbereitung N2.1).
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")


func _init() -> void:
	create_timer(1500.0).timeout.connect(func() -> void:
		print("N2_KANTEN_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _out_dir() -> String:
	var d := OS.get_environment("SB_N2_OUT").strip_edges()
	if d == "":
		d = "C:/dev/SternenBuergerchen-builds/gelaende-2026-11-29/n2/daten"
	DirAccess.make_dir_recursive_absolute(d)
	return d


func _delta_key(a: float, b: float) -> String:
	return "%.1f" % (snappedf(absf(a - b), 0.5))


func _run() -> void:
	var name := OS.get_environment("SB_N2_KARTE").strip_edges()
	if name == "":
		name = "satellite_crash_site"
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file("res://maps/%s.json" % name)
	if map == null:
		print("N2_KANTEN_FAIL map")
		quit(1)
		return
	var tiles: Array = Array(map.get_tiles())
	var step: float = float(map.get_regional_height_step())
	var field = FIELD.new()
	field.configure(tiles, step, 1.0, {}, String(map.get_map_name()))
	var out := _out_dir()
	print("INFO karte=%s felder=%d hoehenschritt=%.2f hoehenkanten=%d gesperrt=%d bake_ms=%.0f" % [name, tiles.size(), step,
		field.height_edge_count, field.wall_edge_count, field.bake_msec])
	var by_cell := {}
	for t in tiles:
		by_cell[Vector2i(t.grid_position)] = t
	var explicit_n := 0
	for t in tiles:
		if bool(t.explicit_hex_ramps):
			explicit_n += 1
	print("INFO explicit_hex_ramps felder=%d von %d, rampenfelder=%d" % [explicit_n, tiles.size(), _count_ramps(tiles)])
	# --- Felder-CSV
	var f := FileAccess.open("%s/kanten_%s.csv" % [out, name], FileAccess.WRITE)
	f.store_line("q,r,stand,stufe,walk,flat,pad,sand,unwalk,rampe,explicit,objekt,hdiff,wand")
	for t in tiles:
		var c: Vector2i = t.grid_position
		var i: int = field._index(c.x, c.y)
		var fl: int = field._flags[i]
		var ramp := -1
		if TILE.is_explicit_ramp(t):
			ramp = int(t.ramp_direction)
		f.store_line("%d,%d,%.1f,%d,%d,%d,%d,%d,%d,%d,%d,%s,%d,%d" % [c.x, c.y, TILE.stand_height(t), int(t.height_level),
			1 if (fl & FIELD.F_WALK) != 0 else 0, 1 if (fl & FIELD.F_FLAT) != 0 else 0, 1 if (fl & FIELD.F_PAD) != 0 else 0,
			1 if (fl & FIELD.F_SAND) != 0 else 0, 1 if (fl & FIELD.F_UNWALK) != 0 else 0, ramp, 1 if bool(t.explicit_hex_ramps) else 0,
			String(t.object_type_id), int(field._hdiff[i]), int(field._wall[i])])
	f.close()
	# --- Kanten
	var table := {}          # "delta|begehbar" -> Anzahl
	var reasons := {}        # "delta|grund" -> Anzahl
	var fels_stat := {}      # "begehbar|delta" -> [n, summe, min, max, n_ueber_0.7, n_unter_0.3]
	var el := FileAccess.open("%s/kantenliste_%s.csv" % [out, name], FileAccess.WRITE)
	el.store_line("q,r,d,stand_a,stand_b,delta,begehbar,grund,fels_mitte,fels_a,fels_b")
	var mismatch := 0
	var total_pairs := 0
	var border_edges := 0
	var plain_one_step_blocked := 0
	for t in tiles:
		var c: Vector2i = t.grid_position
		for d in [0, 1, 5]:
			var o = by_cell.get(c + HEX.DIRECTIONS[d])
			if o == null:
				border_edges += 1
				continue
			total_pairs += 1
			var sa: float = TILE.stand_height(t)
			var sb: float = TILE.stand_height(o)
			if is_equal_approx(sa, sb):
				continue
			var pass_rule: bool = TILE.allows_step(t, o)
			if pass_rule != field.edge_passable(c, d):
				mismatch += 1
			var key := _delta_key(sa, sb)
			var bk := "%s|%s" % [key, "begehbar" if pass_rule else "gesperrt"]
			table[bk] = int(table.get(bk, 0)) + 1
			var reason := "begehbar"
			if not pass_rule:
				if not bool(t.walkable) or not bool(o.walkable):
					reason = "ein Feld nicht begehbar"
				elif bool(t.explicit_hex_ramps) and bool(o.explicit_hex_ramps):
					reason = "beide begehbar, aber ohne Rampe (Endpunkthoehen ungleich)"
					if absi(int(t.height_level) - int(o.height_level)) == 1:
						plain_one_step_blocked += 1
				else:
					reason = "sonstiges"
			var rk := "%s|%s" % [key, reason]
			reasons[rk] = int(reasons.get(rk, 0)) + 1
			var pa: Vector2 = HEX.axial_to_plane(Vector2(c))
			var pb: Vector2 = HEX.axial_to_plane(Vector2(c + HEX.DIRECTIONS[d]))
			var mid := (pa + pb) * 0.5
			var fm: float = field.fels_at(mid.x, mid.y)
			var fa: float = field.fels_at(mid.x + (pa.x - mid.x) * 0.5, mid.y + (pa.y - mid.y) * 0.5)
			var fb: float = field.fels_at(mid.x + (pb.x - mid.x) * 0.5, mid.y + (pb.y - mid.y) * 0.5)
			el.store_line("%d,%d,%d,%.1f,%.1f,%s,%d,%s,%.3f,%.3f,%.3f" % [c.x, c.y, d, sa, sb, key, 1 if pass_rule else 0, reason, fm, fa, fb])
			var fk := "%s|%s" % ["begehbar" if pass_rule else "gesperrt", key]
			var st: Array = fels_stat.get(fk, [0, 0.0, 9.0, -9.0, 0, 0])
			st[0] += 1
			st[1] += fm
			st[2] = minf(st[2], fm)
			st[3] = maxf(st[3], fm)
			if fm >= 0.7:
				st[4] += 1
			if fm < 0.3:
				st[5] += 1
			fels_stat[fk] = st
	el.close()
	print("INFO nachbarpaare=%d kartenrand_kanten=%d abweichung_zu_allows_step=%d" % [total_pairs, border_edges, mismatch])
	print("TABELLE delta_stufen (stand-Differenz, 1,0 = eine Stufe = %.2f Einheiten; 0,5 = Rampenhalbschritt)" % step)
	var keys: Array = table.keys()
	keys.sort()
	for k in keys:
		print("TABELLE ", k, " = ", table[k])
	var rkeys: Array = reasons.keys()
	rkeys.sort()
	for k in rkeys:
		print("GRUND ", k, " = ", reasons[k])
	print("INFO begehbar_nach_Einfachregel_aber_gesperrt (beide Felder begehbar, Hoehenstufe +-1, keine Rampe) = ", plain_one_step_blocked)
	var fkeys: Array = fels_stat.keys()
	fkeys.sort()
	for k in fkeys:
		var st: Array = fels_stat[k]
		print("FELS ", k, " n=", st[0], " mittel=%.3f min=%.3f max=%.3f anzahl>=0.7=%d anzahl<0.3=%d" % [float(st[1]) / float(st[0]), st[2], st[3], st[4], st[5]])
	_narrow_steps(tiles, by_cell, field)
	_fels_image(tiles, field, out, name)
	print("N2_KANTEN_DONE")
	quit(0)


func _count_ramps(tiles: Array) -> int:
	var n := 0
	for t in tiles:
		if TILE.is_explicit_ramp(t):
			n += 1
	return n


## Schmale Zwischenstufen (Vorbereitung N2.1): Lauf gleich hoher Felder laengs einer der drei Hexachsen, kuerzer als 3 Felder,
## mit gesperrter Hoehenkante an beiden Enden, die eine Seite hoeher, die andere tiefer (eine Treppenstufe mitten drin).
func _narrow_steps(tiles: Array, by_cell: Dictionary, field) -> void:
	var cand_all := {}
	var cand_walk := {}
	var runs_all := 0
	var runs_walk := 0
	var width_hist := {}
	for t in tiles:
		var c: Vector2i = t.grid_position
		var s0: float = TILE.stand_height(t)
		for a in [0, 1, 5]:
			var dv: Vector2i = HEX.DIRECTIONS[a]
			var prev = by_cell.get(c - dv)
			if prev != null and is_equal_approx(TILE.stand_height(prev), s0):
				continue # nicht Laufanfang
			var run: Array = [c]
			var cur: Vector2i = c
			while true:
				var nx = by_cell.get(cur + dv)
				if nx == null or not is_equal_approx(TILE.stand_height(nx), s0):
					break
				cur += dv
				run.append(cur)
				if run.size() > 3:
					break
			if run.size() >= 3:
				continue
			var before = by_cell.get(c - dv)
			var after = by_cell.get(cur + dv)
			if before == null or after == null:
				continue
			var sb: float = TILE.stand_height(before)
			var sa: float = TILE.stand_height(after)
			if not ((sb > s0 and sa < s0) or (sb < s0 and sa > s0)):
				continue
			if TILE.allows_step(before, by_cell[c]) or TILE.allows_step(by_cell[cur], after):
				continue
			runs_all += 1
			var all_walk := true
			for cc in run:
				cand_all[cc] = true
				if not bool(by_cell[cc].walkable):
					all_walk = false
			if all_walk:
				runs_walk += 1
				for cc in run:
					cand_walk[cc] = true
			var wkey := "%d" % run.size()
			width_hist[wkey] = int(width_hist.get(wkey, 0)) + 1
	print("N2_1 schmale Zwischenstufen: Laeufe=%d (davon nur begehbare Felder %d), Felder=%d (begehbar %d), Breite-Verteilung=%s" % [
		runs_all, runs_walk, cand_all.size(), cand_walk.size(), str(width_hist)])
	for which in [["alle", cand_all], ["begehbar", cand_walk]]:
		var set_cells: Dictionary = which[1]
		var seen := {}
		var comps := 0
		var biggest := 0
		for c in set_cells.keys():
			if seen.has(c):
				continue
			comps += 1
			var stack: Array = [c]
			seen[c] = true
			var size := 0
			while not stack.is_empty():
				var cur: Vector2i = stack.pop_back()
				size += 1
				for dv in HEX.DIRECTIONS:
					var n: Vector2i = cur + dv
					if set_cells.has(n) and not seen.has(n):
						seen[n] = true
						stack.append(n)
			biggest = maxi(biggest, size)
		print("N2_1 zusammenhaengende Streifen (%s): %d, groesster = %d Felder" % [which[0], comps, biggest])


func _fels_image(tiles: Array, field, out: String, name: String) -> void:
	var lo := Vector2(1.0e9, 1.0e9)
	var hi := Vector2(-1.0e9, -1.0e9)
	for t in tiles:
		var p: Vector2 = HEX.axial_to_plane(Vector2(t.grid_position))
		lo = lo.min(p)
		hi = hi.max(p)
	lo -= Vector2(1.0, 1.0)
	hi += Vector2(1.0, 1.0)
	var ppf := 2.0
	var w := int(ceil((hi.x - lo.x) * ppf))
	var h := int(ceil((hi.y - lo.y) * ppf))
	var data := PackedByteArray()
	data.resize(w * h)
	var t0 := Time.get_ticks_msec()
	for y in h:
		for x in w:
			var px := lo.x + (float(x) + 0.5) / ppf
			var pz := lo.y + (float(y) + 0.5) / ppf
			var v: float = field.fels_at(px, pz)
			data[y * w + x] = int(clampf(v, 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(w, h, false, Image.FORMAT_L8, data)
	img.save_png("%s/fels_%s.png" % [out, name])
	var meta := FileAccess.open("%s/fels_%s.txt" % [out, name], FileAccess.WRITE)
	meta.store_line("%f,%f,%f,%f,%f,%d,%d" % [lo.x, lo.y, hi.x, hi.y, ppf, w, h])
	meta.close()
	print("INFO fels_bild %dx%d plane lo=%s hi=%s in %d ms" % [w, h, str(lo), str(hi), Time.get_ticks_msec() - t0])
