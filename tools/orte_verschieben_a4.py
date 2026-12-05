"""Paket A4 Schritt 3b (Bjoern 13:50, Freigabe 14:1x): Orte auseinander. Einmal-Werkzeug fuer maps/satellite_crash_site.json.

Aufruf:  python -I tools/orte_verschieben_a4.py [--trocken]
Landeplatz, Aussenposten und Haendler bleiben. Die Satellit-Gruppe (Absturzstelle mit Furche, Trümmern, Marken, Gegnerstart und Patrouille)
und die Wrack-Gruppe (Frachter-Wrack mit gesperrten Rumpffeldern) werden als STARRE Verschiebung um einen ganzzahligen Achsenvektor an
die vorgeschlagenen Plaetze gesetzt (Satellit -> um (-85,4), Wrack -> um (112,-27), je nach Gelaende leicht verschoben).
Verschoben werden: Felder (Oberflaeche, Objekt, Sperre), Marken objective_point / satellite_data / spawn_bravo, Patrouillenpunkte,
Requisiten der Gruppe (place_presentation.props) und furrow_plane. Der alte Platz wird glatter Boden. Pfad vom Haendler zum alten Wrack
(Sandfelder) wird zu Boden. data/singleplayer/location_resources.json (freighter_wreck_01) wird NICHT hier geschrieben: der Wert steht in der Ausgabe.
Kopie vorher: C:\\dev\\SternenBuergerchen-builds\\gelaende-2026-11-29\\a4\\satellite_crash_site.vorher_3b.json
"""
import json
import math
import os
import shutil
import sys
from collections import deque

KARTE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "maps", "satellite_crash_site.json")
SICHERUNG = r"C:\dev\SternenBuergerchen-builds\gelaende-2026-11-29\a4\satellite_crash_site.vorher_3b.json"
BILDER = r"C:\dev\SternenBuergerchen-builds\gelaende-2026-11-29\a4\orte"
DIRS = [(1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)]
SQ3 = math.sqrt(3.0)
S2 = math.sqrt(2.0)
PAD = (25, -22)  # Landefeld 01 (Marker spawn_alpha) seit 05.12.2026; vorher (7, 11), siehe docs/tasks/ASCHENTAL_SPAWN_ALPHA_LANDBAR_2026_12_05.md
# Vorschlag (Bjoern bestaetigt): Mittelpunkte der Gruppen nach der Verschiebung (Achsenfeld)
SAT_ALT, SAT_ZIEL = (18, 38), (-85, 4)        # Marke objective_point / satellite_data
WRACK_ALT, WRACK_ZIEL = (31, 15), (112, -27)  # Ressource freighter_wreck_01
SPIRALE = 40                                 # so weit darf der Platz gegen den Vorschlag wandern


def plane(c):
    return (c[0] + 0.5 * c[1], 0.5 * SQ3 * c[1])


def rund(qf, rf):
    cx, cz = qf, rf
    cy = -cx - cz
    rx, ry, rz = round(cx), round(cy), round(cz)
    dx, dy, dz = abs(rx - cx), abs(ry - cy), abs(rz - cz)
    if dx > dy and dx > dz:
        rx = -ry - rz
    elif dy > dz:
        ry = -rx - rz
    else:
        rz = -rx - ry
    return (int(rx), int(rz))


def plane_zu_feld(x, z):
    r = 2.0 * z / SQ3
    return rund(x - 0.5 * r, r)


def welt_zu_feld(k, x, y):
    ox, oy = k["grid_origin"]["x"], k["grid_origin"]["y"]
    hw, hh = k["tile_size"]["half_width"], k["tile_size"]["half_height"]
    px, py = (x - ox) / hw, (y - oy) / hh
    return plane_zu_feld((px + py) / 2.0, (py - px) / 2.0)


def hexd(a, b):
    dq, dr = a[0] - b[0], a[1] - b[1]
    return max(abs(dq), abs(dr), abs(dq + dr))


def pdist(a, b):
    pa, pb = plane(a), plane(b)
    return math.hypot(pa[0] - pb[0], pa[1] - pb[1])


def strecke_abstand(p, a, b):
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - az) * dz) / (dx * dx + dz * dz)))
    return math.hypot(p[0] - (ax + t * dx), p[1] - (az + t * dz))


def boden_dict(c):
    return {"grid_position": {"x": c[0], "y": c[1]}, "type_id": "ground_flat", "height_level": 0, "surface_type": "ground",
            "edge_type": "cliff", "ramp_direction": -1, "walkable": True, "blocks_los": False, "cover_value": 0}


def ist_boden(t):
    return (t is not None and t.get("height_level", 0) == 0 and t.get("walkable", True) and not t.get("blocks_los", False)
            and not t.get("object_type_id") and t.get("surface_type", "ground") in ("ground", "sand") and t.get("ramp_direction", -1) < 0)


def main(argv):
    trocken = "--trocken" in argv
    with open(KARTE, encoding="utf-8") as f:
        k = json.load(f)
    if not trocken and not os.path.exists(SICHERUNG):
        shutil.copyfile(KARTE, SICHERUNG)
        print("Kopie:", SICHERUNG)
    felder = {(t["grid_position"]["x"], t["grid_position"]["y"]): t for t in k["tiles"]}
    vorher = {c: json.loads(json.dumps(t)) for c, t in felder.items()}
    pp = k["place_presentation"]
    furche = [tuple(p) for p in k["place_world"]["dressing"]["furrow_plane"]]

    # ---- Gruppen (Quellfelder)
    sat_mitte = plane(SAT_ALT)
    sat_rumpf = None
    for p in pp["props"]:
        if p["asset"] == "sat_wreck":
            sat_rumpf = tuple(p["center"])
    sat_cells = set()
    for c, t in felder.items():
        if not ist_boden(t) and t.get("object_type_id") != "frontier_scene_solid":
            continue
        p = plane(c)
        if strecke_abstand(p, furche[0], furche[1]) <= 3.0 or math.hypot(p[0] - sat_rumpf[0], p[1] - sat_rumpf[1]) <= 7.0:
            sat_cells.add(c)
    wrack_solid = {c for c, t in felder.items() if t.get("object_type_id") == "resource_wreck_solid"}
    wrack_cells = set()
    for c, t in felder.items():
        if not (ist_boden(t) or t.get("object_type_id") == "resource_wreck_solid"):
            continue
        if any(hexd(c, s) <= 4 for s in wrack_solid if abs(c[0] - s[0]) <= 4 and abs(c[1] - s[1]) <= 4):
            wrack_cells.add(c)
    print("Quellfelder: Satellit %d, Wrack %d (davon gesperrte Rumpffelder %d)" % (len(sat_cells), len(wrack_cells), len(wrack_solid)))
    assert not (sat_cells & wrack_cells)
    # Pfad vom Haendler zum alten Wrack (Sandfelder, Generator: trade post -> freighter wreck)
    pfad = [(33.4, -5.4), (37.0, 3.0), (38.6, 11.6)]
    pfad_cells = {c for c, t in felder.items() if ist_boden(t) and t.get("surface_type") == "sand" and c not in wrack_cells
                  and min(strecke_abstand(plane(c), pfad[i], pfad[i + 1]) for i in range(len(pfad) - 1)) <= 1.2}
    print("Pfad Haendler -> altes Wrack (Sandfelder zu Boden):", len(pfad_cells))

    # ---- Ground-Erreichbarkeit (nur Bodenhoehe) vom Landepad
    def erreichbar_boden(felder_):
        dist = {PAD: 0}
        q = deque([PAD])
        while q:
            c = q.popleft()
            for d in DIRS:
                n = (c[0] + d[0], c[1] + d[1])
                t = felder_.get(n)
                if n in dist or t is None:
                    continue
                if ist_boden(t) or (t.get("walkable", True) and t.get("height_level", 0) == 0 and t.get("ramp_direction", -1) < 0):
                    dist[n] = dist[c] + 1
                    q.append(n)
        return dist
    dist_vorher = erreichbar_boden(felder)

    # ---- Ziel suchen: ganzer Fussabdruck + Rand 2 auf freiem, vom Pad erreichbarem Boden (Hoehe 0, kein Massiv)
    quellen = sat_cells | wrack_cells | pfad_cells

    def erweitert(cells, rand):
        """Fussabdruck samt Rand von `rand` Feldern (Hexabstand), damit gesperrte Rumpffelder keinen Gang abriegeln koennen."""
        aus = set(cells)
        front = set(cells)
        for _ in range(rand):
            neu = set()
            for c in front:
                for d in DIRS:
                    n = (c[0] + d[0], c[1] + d[1])
                    if n not in aus:
                        aus.add(n)
                        neu.add(n)
            front = neu
        return aus

    def frei(vec, cells, rand):
        for c in erweitert(cells, rand):
            n = (c[0] + vec[0], c[1] + vec[1])
            t = felder.get(n)
            if t is None:
                return False
            if n in quellen:
                continue
            if not ist_boden(t) or n not in dist_vorher:
                return False
        return True

    def suche(alt, ziel, cells, name, rand):
        basis = (ziel[0] - alt[0], ziel[1] - alt[1])
        for r in range(SPIRALE + 1):
            for dq in range(-r, r + 1):
                for dr in range(max(-r, -dq - r), min(r, -dq + r) + 1):
                    if max(abs(dq), abs(dr), abs(dq + dr)) != r:
                        continue
                    vec = (basis[0] + dq, basis[1] + dr)
                    if frei(vec, cells, rand):
                        neu = (alt[0] + vec[0], alt[1] + vec[1])
                        print("%s: Vektor %s -> Mitte %s (Vorschlag %s, Abweichung %d Felder), Weg vom Pad %d Felder" % (name, vec, neu, ziel, r, dist_vorher[neu]))
                        return vec
        raise SystemExit("%s: kein freier Platz im Umkreis %d des Vorschlags" % (name, SPIRALE))

    vec_sat = suche(SAT_ALT, SAT_ZIEL, sat_cells, "Satellit", 5)
    vec_wrack = suche(WRACK_ALT, WRACK_ZIEL, wrack_cells, "Wrack", 6)

    # ---- Anwenden
    def plane_vec(v):
        return (v[0] + 0.5 * v[1], 0.5 * SQ3 * v[1])

    def welt_vec(v):
        px, pz = plane_vec(v)
        return ((px - pz) * k["tile_size"]["half_width"], (px + pz) * k["tile_size"]["half_height"])

    def verschiebe(cells, vec):
        kopien = {c: json.loads(json.dumps(felder[c])) for c in cells}
        for c in cells:
            felder[c].clear()
            felder[c].update(boden_dict(c))
        for c, t in kopien.items():
            n = (c[0] + vec[0], c[1] + vec[1])
            t["grid_position"] = {"x": n[0], "y": n[1]}
            felder[n].clear()
            felder[n].update(t)

    verschiebe(sat_cells, vec_sat)
    verschiebe(wrack_cells, vec_wrack)
    for c in pfad_cells:
        felder[c].clear()
        felder[c].update(boden_dict(c))
    # Marken und Patrouille
    wv_sat = welt_vec(vec_sat)
    for name in ("objective_point", "satellite_data"):
        k["markers"][name]["x"] += wv_sat[0]
        k["markers"][name]["y"] += wv_sat[1]
    # Gegnerstart spawn_bravo und Patrouille wreck_looter_route: gleiche Lage zum Satelliten wie vorher (Offsets vom Satelliten, 22 Felder lang),
    # aber in die Richtung gedreht (60-Grad-Schritte), in der die ganze Strecke freier, vom Pad erreichbarer Boden ist.
    dist_jetzt = erreichbar_boden(felder)
    sat_neu_c = (SAT_ALT[0] + vec_sat[0], SAT_ALT[1] + vec_sat[1])
    alt_route = [welt_zu_feld(k, p["x"], p["y"]) for p in k["patrol_paths"]["wreck_looter_route"]]
    offsets = [(c[0] - SAT_ALT[0], c[1] - SAT_ALT[1]) for c in alt_route]
    gewaehlt = None
    for drehung in range(6):
        cand = []
        for o in offsets:
            q, r = o
            for _ in range(drehung):
                q, r = -r, q + r
            cand.append((sat_neu_c[0] + q, sat_neu_c[1] + r))
        if all(c in dist_jetzt and ist_boden(felder.get(c)) for c in cand):
            gewaehlt = cand
            break
    assert gewaehlt is not None, "keine freie Richtung fuer Gegnerstart und Patrouille"
    print("Gegnerstart/Patrouille: Drehung %d x 60 Grad, Start %s" % (drehung, gewaehlt[0]))

    def feld_zu_welt(c):
        px, pz = plane(c)
        return (k["grid_origin"]["x"] + (px - pz) * k["tile_size"]["half_width"], k["grid_origin"]["y"] + (px + pz) * k["tile_size"]["half_height"])
    sx, sy = feld_zu_welt(gewaehlt[0])
    k["markers"]["spawn_bravo"]["x"], k["markers"]["spawn_bravo"]["y"] = sx, sy
    for p, c in zip(k["patrol_paths"]["wreck_looter_route"], gewaehlt):
        p["x"], p["y"] = feld_zu_welt(c)
    # Requisiten
    pv_sat, pv_wrack = plane_vec(vec_sat), plane_vec(vec_wrack)
    n_sat = n_wrack = 0
    for p in pp["props"]:
        c = plane_zu_feld(p["center"][0], p["center"][1])
        a = p["asset"]
        gruppe = None
        if a in ("sat_wreck", "furrow_stone", "solar_fragment"):
            gruppe = "sat"
        elif a in ("freighter_hull", "wreck_wing", "wreck_engine"):
            gruppe = "wrack"
        elif a == "debris":
            ds, dw = hexd(c, SAT_ALT), hexd(c, WRACK_ALT)
            gruppe = "sat" if ds <= 30 and ds < dw else ("wrack" if dw <= 14 else None)
        if gruppe == "sat":
            p["center"] = [p["center"][0] + pv_sat[0], p["center"][1] + pv_sat[1]]
            n_sat += 1
        elif gruppe == "wrack":
            p["center"] = [p["center"][0] + pv_wrack[0], p["center"][1] + pv_wrack[1]]
            n_wrack += 1
    k["place_world"]["dressing"]["furrow_plane"] = [[furche[0][0] + pv_sat[0], furche[0][1] + pv_sat[1]], [furche[1][0] + pv_sat[0], furche[1][1] + pv_sat[1]]]
    print("Requisiten verschoben: Satellit %d, Wrack %d; furrow_plane neu %s" % (n_sat, n_wrack, k["place_world"]["dressing"]["furrow_plane"]))
    wrack_neu = (WRACK_ALT[0] + vec_wrack[0], WRACK_ALT[1] + vec_wrack[1])
    sat_neu = (SAT_ALT[0] + vec_sat[0], SAT_ALT[1] + vec_sat[1])
    print("location_resources.json freighter_wreck_01: grid [%d, %d] -> [%d, %d]" % (WRACK_ALT[0], WRACK_ALT[1], wrack_neu[0], wrack_neu[1]))
    print("marker objective_point/satellite_data jetzt auf Feld", welt_zu_feld(k, k["markers"]["objective_point"]["x"], k["markers"]["objective_point"]["y"]), "Soll", sat_neu)

    # ---- Pruefung
    dist_nachher = erreichbar_boden(felder)
    ziele = {"Satellit": sat_neu, "Wrack": wrack_neu}
    for name, c in ziele.items():
        assert c in dist_nachher, "%s nicht vom Pad erreichbar %s" % (name, c)
        print("%s: Weg vom Pad %d Felder = rund %.0f s (0,9 s je Feld)" % (name, dist_nachher[c], dist_nachher[c] * 0.894))
    for name in ("objective_point", "satellite_data", "spawn_bravo", "trade_service", "ship_return", "spawn_alpha"):
        m = k["markers"][name]
        c = welt_zu_feld(k, m["x"], m["y"])
        assert c in dist_nachher, "Marke %s (%s) nicht vom Pad erreichbar" % (name, c)
    for name, pfad_ in k["patrol_paths"].items():
        for p in pfad_:
            c = welt_zu_feld(k, p["x"], p["y"])
            assert c in dist_nachher, "Patrouillenpunkt %s nicht erreichbar" % (c,)
    ziel_cells = {(c[0] + vec_sat[0], c[1] + vec_sat[1]) for c in sat_cells} | {(c[0] + vec_wrack[0], c[1] + vec_wrack[1]) for c in wrack_cells}
    verloren = set(dist_vorher) - set(dist_nachher) - quellen - ziel_cells
    if verloren:
        xs = sorted(verloren)
        wneu = (WRACK_ALT[0] + vec_wrack[0], WRACK_ALT[1] + vec_wrack[1])
        print("  nahe neuem Satelliten (<=40): %d, nahe neuem Wrack (<=40): %d, nahe altem Satelliten: %d, nahe altem Wrack: %d" % (
            sum(1 for c in xs if hexd(c, sat_neu_c) <= 40), sum(1 for c in xs if hexd(c, wneu) <= 40),
            sum(1 for c in xs if hexd(c, SAT_ALT) <= 40), sum(1 for c in xs if hexd(c, WRACK_ALT) <= 40)))
        print("  Beispiele:", xs[:6], xs[len(xs) // 2:len(xs) // 2 + 4], xs[-4:])
        print("Boden verloren: %d Felder, z. B. %s ... %s, naechstes Ziel Satellit %d / Wrack %d Felder entfernt" % (
            len(verloren), xs[0], xs[-1], hexd(xs[0], sat_neu_c), hexd(xs[0], (WRACK_ALT[0] + vec_wrack[0], WRACK_ALT[1] + vec_wrack[1]))))
    assert not verloren, "Boden verloren: %d" % len(verloren)
    geaendert = {c for c in felder if felder[c] != vorher[c]}
    print("veraenderte Felder:", len(geaendert))
    k["tiles"] = [felder[(t["grid_position"]["x"], t["grid_position"]["y"])] if False else t for t in k["tiles"]]
    os.makedirs(BILDER, exist_ok=True)
    bild(felder, vorher, k, {"Satellit": (SAT_ALT, sat_neu), "Wrack": (WRACK_ALT, wrack_neu)}, os.path.join(BILDER, "karte_vorher_nachher.png"))
    if trocken:
        print("--trocken: nichts geschrieben")
        return 0
    # tiles stehen als dieselben Dict-Objekte in k["tiles"]; Reihenfolge bleibt
    with open(KARTE, "w", encoding="utf-8", newline="\n") as f:
        json.dump(k, f, ensure_ascii=False, separators=(",", ":"))
        f.write("\n")
    print("geschrieben:", KARTE)
    return 0


def bild(felder, vorher, k, orte, pfad):
    from PIL import Image, ImageDraw, ImageFont
    pts = [((plane(c)[0] - plane(c)[1]) / S2, (plane(c)[0] + plane(c)[1]) / S2) for c in felder]
    umin, umax = min(p[0] for p in pts), max(p[0] for p in pts)
    wmin, wmax = min(p[1] for p in pts), max(p[1] for p in pts)
    sc = 1.6
    W, H = int((umax - umin) * sc) + 40, int((wmax - wmin) * sc) + 40
    img = Image.new("RGB", (W, H), (30, 30, 30))
    px = img.load()

    def P(c):
        x, z = plane(c)
        return (int(((x - z) / S2 - umin) * sc) + 20, int(((x + z) / S2 - wmin) * sc) + 20)
    for c, t in felder.items():
        l = t.get("height_level", 0)
        if t.get("object_type_id") == "resource_wreck_solid" or t.get("object_type_id") == "frontier_scene_solid":
            col = (30, 30, 30)
        elif l == 0:
            col = (225, 150, 90) if t.get("surface_type") == "sand" else (196, 120, 70)
        elif not t.get("walkable", True) and t.get("blocks_los"):
            col = (110, 45, 30)
        elif l == 1:
            col = (222, 170, 110)
        else:
            col = (236, 196, 140)
        x, y = P(c)
        for dx in range(2):
            for dy in range(2):
                px[x + dx, y + dy] = col
    d = ImageDraw.Draw(img)
    try:
        f = ImageFont.truetype("arial.ttf", 18)
    except Exception:
        f = ImageFont.load_default()
    for name, (alt, neu) in orte.items():
        for c, col, txt in ((alt, (255, 255, 255), name + " alt"), (neu, (0, 255, 255), name + " neu")):
            x, y = P(c)
            d.ellipse((x - 8, y - 8, x + 8, y + 8), outline=col, width=3)
            d.text((x + 11, y - 10), txt, fill=col, font=f)
    x, y = P(PAD)
    d.ellipse((x - 8, y - 8, x + 8, y + 8), outline=(255, 255, 0), width=3)
    d.text((x + 11, y - 10), "Landeplatz / Aussenposten", fill=(255, 255, 0), font=f)
    d.text((20, 8), "Satelliten-Karte von oben: weiss = alter Platz, tuerkis = neuer Platz (Gruppen wandern starr)", fill=(255, 255, 255), font=f)
    img.save(pfad)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
