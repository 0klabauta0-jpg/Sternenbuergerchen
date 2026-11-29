"""Paket A1 (Schaukasten): baut maps/schaukasten_gelaende.json aus einer festen Beschreibung.

Aufruf:  python -I tools/schaukasten_karte_bauen.py [--skizze <png>]
Schreibt maps/schaukasten_gelaende.json (neben tools/) und prueft die Regeln (Erreichbarkeit nach terrain_tile_data.gd).

Rahmen: Bildraum (u, w) bei Kamera-Gierung 45 Grad: u = nach rechts, w = zur Kamera (nach unten im Bild).
  u = (x - z) / sqrt(2),  w = (x + z) / sqrt(2)   mit  x = q + r/2,  z = r * sqrt(3)/2   (Ebene der Sechsecke)
Die Karte ist ein Rechteck u 0..48, w 0..36 im Bildraum (etwa 48 x 36 Felder, ca. 2000 Sechsfelder).

Inhalt (Auftrag A1):
  1 Massiv   u  2..14, w 21..29 (12 x 8), Stufe 4, nicht begehbar, Sichtsperre
  2 Hoehe    u 34..43, w 10..16 ( 9 x 6), Stufe 2, begehbar, Aufgang ueber Rampenfelder von vorn (Mitte u ~ 38,5)
  3 Boden    flach, ein Pfad (Sand) und ein Stueck Strasse
  4 Furche   Sandband mit Brocken in drei Groessen (klein, mittel, gross) und einem Brockenfeld
  5 Gebaeude Lager und Werkstatt (E4-Katalog), kleines Landepad, ein Frachtcontainer
  6 Figuren  setzt die Aufnahmeprobe (nicht die Karte)
  7 Landmarken am Rand: Tafelberg, Felsturm, Felsbogen
"""
import json
import math
import os
import sys
from collections import deque

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KARTE = os.path.join(ROOT, "maps", "schaukasten_gelaende.json")
KATALOG = os.path.join(ROOT, "data", "terrain_tile_catalog.json")
GEBAEUDE_KATALOG = os.path.join(ROOT, "data", "frontier_building_visual_catalog.json")

SQ3 = math.sqrt(3.0)
S2 = math.sqrt(2.0)
DIRS = [(1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)]
SCHRITT = 0.75
U_MAX, W_MAX = 48.0, 36.0
# Umland: Zoom 120 zeigt 213 x 207 Felder, der Kern nur 48 x 36. Damit die Uebersicht nicht leer ist und die Ranken bei Zoom 34
# nicht an Leere grenzen, liegt um den Kern flacher Boden mit je zwei grossen Bloecken (nicht begehbar) je Kernrechteck-Kopie.
UMLAND_U = (-88.0, 136.0)
UMLAND_W = (-90.0, 126.0)

# Bildraum-Rechtecke (u0, u1, w0, w1)
MASSIV = (2.0, 14.0, 21.0, 29.0)
HOEHE = (34.0, 43.0, 10.0, 16.0)
HOEHE_AUFGANG_U = 38.5
HOEHE_AUFGANG_BREITE = 1          # Felder links/rechts der Mitte -> 3 breit
GEBAEUDE_ASSET = "basis_lager_werkstatt_01"
GEBAEUDE_MITTE = (28.0, 14.5)
GEBAEUDE_DREHUNG = 45.0           # lange Seite waagerecht im Bild
PAD_MITTE = (21.5, 17.5)
PAD_GROESSE = (4.6, 3.8)
CONTAINER = (31.0, 18.0)
# Pfad (Sand) und Strasse als Linienzuege im Bildraum, Breite in Feldern
PFAD = ([(21.5, 20.0), (19.0, 25.0), (17.0, 30.0), (16.0, 35.5)], 1.1)
STRASSE = ([(24.0, 17.2), (27.0, 18.4), (31.5, 19.4)], 0.9)
FURCHE = ([(12.0, 9.5), (17.0, 8.0), (22.0, 9.5), (27.0, 8.0)], 2.4)
# Brocken in der Furche: (u, w, katalog_id)
BROCKEN = [
    (13.2, 10.8, "felsen_brocken_klein_01"), (15.0, 7.2, "felsen_brocken_klein_01"), (18.6, 9.4, "felsen_brocken_klein_01"),
    (21.4, 7.0, "felsen_brocken_klein_01"), (25.0, 10.2, "felsen_brocken_klein_01"),
    (14.2, 8.8, "felsen_brocken_mittel_01"), (19.8, 10.6, "felsen_brocken_mittel_01"), (24.0, 7.4, "felsen_brocken_mittel_01"),
    (16.4, 10.6, "felsen_brocken_gross_01"), (22.6, 9.0, "felsen_brocken_gross_01"),
    (27.6, 9.6, "felsen_brockenfeld_01"),
]
LANDMARKEN = [
    (5.0, 5.5, "felsen_tafelberg_01"),
    (36.5, 4.0, "felsen_felsbogen_01"),
    (45.0, 11.0, "felsen_felsturm_01"),
]


def plane(q, r):
    return (q + 0.5 * r, 0.5 * SQ3 * r)


def uw(q, r):
    x, z = plane(q, r)
    return ((x - z) / S2, (x + z) / S2)


def uw_to_cell(u, w):
    x = (u + w) / S2
    z = (w - u) / S2
    r = 2.0 * z / SQ3
    return round_axial(x - 0.5 * r, r)


def round_axial(qf, rf):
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


def in_rect(u, w, rect):
    return rect[0] <= u < rect[1] and rect[2] <= w < rect[3]


def dist_polyline(p, pts):
    best = 1e9
    for a, b in zip(pts, pts[1:]):
        ax, ay = a
        bx, by = b
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - ay) * dy) / (dx * dx + dy * dy)))
        best = min(best, math.hypot(p[0] - (ax + t * dx), p[1] - (ay + t * dy)))
    return best


def zufall(q, r, salz):
    h = (q * 73856093) ^ (r * 19349663) ^ (salz * 83492791)
    h = (h * 2654435761) & 0xFFFFFFFF
    return (h >> 8) / float(1 << 24)


def neues_feld(q, r):
    return {
        "grid_position": {"x": q, "y": r}, "type_id": "ground_flat", "height_level": 0, "surface_type": "ground",
        "edge_type": "cliff", "ramp_direction": -1, "walkable": True, "blocks_los": False, "cover_value": 0,
    }


def kompakt(f):
    """Umland-Feld ohne die Vorgabewerte (der Lader setzt sie selbst: begehbar, Stufe 0, Boden, Kante cliff)."""
    e = {"grid_position": f["grid_position"], "type_id": f["type_id"]}
    for k, v in (("height_level", 0), ("surface_type", "ground"), ("walkable", True), ("blocks_los", False), ("cover_value", 0)):
        if f[k] != v:
            e[k] = f[k]
    return e


def lade_katalog():
    with open(KATALOG, encoding="utf-8") as f:
        daten = json.load(f)
    return {t["type_id"]: t for t in daten["tile_types"]}


# ------------------------------------------------------------------ Regeln (Abbild von terrain_tile_data.gd)

def endpunkt(feld, nachbar):
    if not feld["walkable"]:
        return None
    rd = feld["ramp_direction"]
    if rd == -1:
        return float(feld["height_level"])
    q, r = feld["grid_position"]["x"], feld["grid_position"]["y"]
    d = (nachbar[0] - q, nachbar[1] - r)
    auf = DIRS[rd]
    if d == auf:
        return float(feld["height_level"] + 1)
    if d == (-auf[0], -auf[1]):
        return float(feld["height_level"])
    return float(feld["height_level"]) + 0.5


def schritt_erlaubt(felder, a, b):
    fa, fb = felder.get(a), felder.get(b)
    if fa is None or fb is None:
        return False
    ea, eb = endpunkt(fa, b), endpunkt(fb, a)
    return ea is not None and eb is not None and abs(ea - eb) < 1e-9


def erreichbar(felder, start):
    gesehen = {start}
    schlange = deque([start])
    while schlange:
        c = schlange.popleft()
        for d in DIRS:
            n = (c[0] + d[0], c[1] + d[1])
            if n not in gesehen and schritt_erlaubt(felder, c, n):
                gesehen.add(n)
                schlange.append(n)
    return gesehen


# ------------------------------------------------------------------ Gebaeude (Abbild von building_layout_authoring.gd)

def huelle(katalog_eintrag, mitte, drehung, massstab=1.0):
    lo, hi = katalog_eintrag["min"], katalog_eintrag["max"]
    w = -math.radians(drehung)
    xa = (math.cos(w), math.sin(w))
    ya = (-math.sin(w), math.cos(w))
    punkte = []
    for px, pz in ((lo[0], lo[2]), (hi[0], lo[2]), (hi[0], hi[2]), (lo[0], hi[2])):
        px, pz = px * massstab, pz * massstab
        punkte.append((xa[0] * px + ya[0] * pz + mitte[0], xa[1] * px + ya[1] * pz + mitte[1]))
    return punkte


def beschneide(poly, clip):
    """Sutherland-Hodgman: poly (beliebig, konvex) gegen konvexes clip (gegen den Uhrzeigersinn)."""
    def innen(p, a, b):
        return (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]) >= -1e-12

    def schnitt(p1, p2, a, b):
        x1, y1, x2, y2 = p1[0], p1[1], p2[0], p2[1]
        x3, y3, x4, y4 = a[0], a[1], b[0], b[1]
        den = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
        t = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / den
        return (x1 + t * (x2 - x1), y1 + t * (y2 - y1))

    ausgabe = list(poly)
    for i in range(len(clip)):
        a, b = clip[i], clip[(i + 1) % len(clip)]
        eingabe, ausgabe = ausgabe, []
        if not eingabe:
            break
        s = eingabe[-1]
        for e in eingabe:
            if innen(e, a, b):
                if not innen(s, a, b):
                    ausgabe.append(schnitt(s, e, a, b))
                ausgabe.append(e)
            elif innen(s, a, b):
                ausgabe.append(schnitt(s, e, a, b))
            s = e
    return ausgabe


def flaeche(poly):
    s = 0.0
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        s += a[0] * b[1] - a[1] * b[0]
    return abs(s) * 0.5


def hex_ecken(mitte, radius=0.5773502691896258):
    return [(mitte[0] + math.cos(math.radians(30 + 60 * i)) * radius, mitte[1] + math.sin(math.radians(30 + 60 * i)) * radius)
            for i in range(6)]


def grundflaeche(poly):
    """Felder, deren Sechseck die Huelle schneidet (Flaeche > 1e-6), wie footprint() im Editor."""
    xs = [p[0] for p in poly]
    zs = [p[1] for p in poly]
    # Achsen in Felder umrechnen (grob), dann etwas Rand
    qs = []
    for x, z in ((min(xs), min(zs)), (max(xs), max(zs)), (min(xs), max(zs)), (max(xs), min(zs))):
        r = 2.0 * z / SQ3
        qs.append((x - 0.5 * r, r))
    q0, q1 = math.floor(min(a for a, _ in qs)) - 1, math.ceil(max(a for a, _ in qs)) + 2
    r0, r1 = math.floor(min(b for _, b in qs)) - 1, math.ceil(max(b for _, b in qs)) + 2
    ergebnis = []
    for q in range(q0, q1 + 1):
        for r in range(r0, r1 + 1):
            ecken = hex_ecken(plane(q, r))
            if flaeche(beschneide(poly, ecken)) > 1e-6:
                ergebnis.append((q, r))
    return ergebnis


# ------------------------------------------------------------------ Bau

def baue():
    katalog = lade_katalog()
    with open(GEBAEUDE_KATALOG, encoding="utf-8") as f:
        gebaeude_katalog = json.load(f)

    felder = {}
    kern = set()
    for r in range(-190, 180):
        for q in range(-200, 200):
            u, w = uw(q, r)
            if 0.0 <= u < U_MAX and 0.0 <= w < W_MAX:
                felder[(q, r)] = neues_feld(q, r)
                kern.add((q, r))
            elif UMLAND_U[0] <= u < UMLAND_U[1] and UMLAND_W[0] <= w < UMLAND_W[1]:
                felder[(q, r)] = neues_feld(q, r)

    # Furche und Pfad: Sand; Strasse
    for (q, r) in kern:
        f = felder[(q, r)]
        p = uw(q, r)
        if dist_polyline(p, FURCHE[0]) < FURCHE[1] * 0.5:
            f["surface_type"] = "sand"
        if dist_polyline(p, PFAD[0]) < PFAD[1] * 0.5:
            f["surface_type"] = "sand"
        if dist_polyline(p, STRASSE[0]) < STRASSE[1] * 0.5:
            f["surface_type"] = "road"

    # 1 Massiv: Stufe 4, nicht begehbar, Sichtsperre
    massiv_felder = []
    for (q, r) in kern:
        f = felder[(q, r)]
        u, w = uw(q, r)
        if in_rect(u, w, MASSIV):
            f.update({"height_level": 4, "surface_type": "rock", "walkable": False, "blocks_los": True, "cover_value": 55})
            massiv_felder.append((q, r))

    # 2 bespielbare Hoehe: Stufe 2, Aufgang ueber Rampenfelder (Aufwaertsrichtung 2 = im Bild nach oben)
    hoehe_felder = []
    for (q, r) in kern:
        f = felder[(q, r)]
        u, w = uw(q, r)
        if in_rect(u, w, HOEHE):
            f.update({"height_level": 2, "surface_type": "rock"})
            hoehe_felder.append((q, r))
    # Vorderste Reihe der Hoehe in der Aufgangsmitte suchen: Feld P (Stufe 2), darunter (q, r+1) Rampe B (Stufe 1),
    # (q, r+2) Absatz Stufe 1, (q, r+3) Rampe A (Stufe 0), (q, r+4) Boden.
    mitte = uw_to_cell(HOEHE_AUFGANG_U, HOEHE[3] - 0.7)
    spitze = mitte
    while (spitze[0], spitze[1] + 1) in felder and felder[(spitze[0], spitze[1] + 1)]["height_level"] == 2 \
            and in_rect(*uw(spitze[0], spitze[1] + 1), HOEHE):
        spitze = (spitze[0], spitze[1] + 1)
    aufgang = []
    for dq in range(-HOEHE_AUFGANG_BREITE, HOEHE_AUFGANG_BREITE + 1):
        q, r = spitze[0] + dq, spitze[1]
        felder[(q, r)].update({"height_level": 2, "surface_type": "ground"})                      # P (Stufe 2)
        felder[(q, r + 1)].update({"height_level": 1, "ramp_direction": 2, "edge_type": "slope", "surface_type": "ground"})   # Rampe B
        felder[(q, r + 2)].update({"height_level": 1, "surface_type": "ground"})                  # Absatz Stufe 1
        felder[(q, r + 3)].update({"height_level": 0, "ramp_direction": 2, "edge_type": "slope", "surface_type": "ground"})   # Rampe A
        aufgang += [(q, r), (q, r + 1), (q, r + 2), (q, r + 3)]

    # Gebaeude (props des Editors) mit reservierten Feldern
    asset = gebaeude_katalog[GEBAEUDE_ASSET]
    x, z = ((GEBAEUDE_MITTE[0] + GEBAEUDE_MITTE[1]) / S2, (GEBAEUDE_MITTE[1] - GEBAEUDE_MITTE[0]) / S2)
    prop = {"asset_id": GEBAEUDE_ASSET, "building_id": "building_1", "center": [x, z], "elevation": 0.0,
            "path": asset["model_path"], "rotation_degrees": GEBAEUDE_DREHUNG, "scale": 1.0}
    reserviert = [c for c in grundflaeche(huelle(asset, (x, z), GEBAEUDE_DREHUNG)) if c in felder]
    prop["reserved_grids"] = [[q, r] for q, r in sorted(reserviert)]
    hoehenklasse = min(3, math.ceil(float(asset["max"][1]) / 0.42))
    basis = {}
    for c in sorted(reserviert):
        f = felder[c]
        basis["%d,%d" % c] = {
            "blocks_los": f["blocks_los"], "cover_value": f["cover_value"], "edge_type": f["edge_type"],
            "explicit_hex_ramps": True, "height_level": f["height_level"], "object_height": 0,
            "object_rotation_degrees": 0.0, "object_scale": 1.0, "object_type_id": "", "ramp_direction": f["ramp_direction"],
            "regional_grade": True, "surface_type": f["surface_type"], "type_id": f["type_id"], "walkable": f["walkable"],
        }
        f.update({"object_type_id": "frontier_scene_solid", "walkable": False, "blocks_los": True, "cover_value": 80,
                  "object_height": hoehenklasse, "object_rotation_degrees": 0.0, "object_scale": 1.0})

    def setze_objekt(c, typ_id, salz):
        t = katalog[typ_id]
        f = felder[c]
        f.update({
            "object_type_id": typ_id, "surface_type": t.get("surface_type", "rock"), "walkable": bool(t["walkable"]),
            "blocks_los": bool(t["blocks_los"]), "cover_value": int(t["cover_value"]), "object_height": int(t["object_height"]),
            "object_rotation_degrees": int(zufall(c[0], c[1], salz) * 360.0),
            "object_scale": round(0.9 + 0.2 * zufall(c[0], c[1], salz + 1), 3),
        })

    objekte = []
    for u, w, typ in BROCKEN + LANDMARKEN:
        c = uw_to_cell(u, w)
        assert c in felder and felder[c]["height_level"] == 0
        assert "object_type_id" not in felder[c], "Feld doppelt belegt: %s %s" % (c, typ)
        setze_objekt(c, typ, 7)
        objekte.append((c, typ))
    cc = uw_to_cell(*CONTAINER)
    assert "object_type_id" not in felder[cc]
    setze_objekt(cc, "aussenposten_frachtcontainer_01", 3)
    felder[cc]["object_rotation_degrees"] = 45
    felder[cc]["object_scale"] = 1.0
    felder[cc]["surface_type"] = "ground"
    objekte.append((cc, "aussenposten_frachtcontainer_01"))

    # Umland: je Kopie des Kernrechtecks zwei grosse Plateaus (Stufe 3 bis 4, nicht begehbar, Sichtsperre), nie nahe am Kern.
    # A2 Runde 1: statt Rechtecken unregelmaessige, laengliche Plateaus wie im Zielbild: Vereinigung von drei bis vier
    # Ellipsen laengs einer leicht schraegen Achse, Groesse und Lage fest aus zufall().
    bloecke = []
    for i in range(-2, 3):
        for j in range(-3, 3):
            if i == 0 and j == 0:
                continue
            for k in range(2):
                z = [zufall(i * 7 + k, j * 5 + 1, 11 + n) for n in range(16)]
                cu = 48.0 * i + 12.0 + 24.0 * k + (z[0] - 0.5) * 6.0
                cw = 36.0 * j + 8.0 + 20.0 * z[1]
                hb, hd = 7.0 + 5.0 * z[2], 3.4 + 3.0 * z[3]
                rand = 1.45
                if cu + hb * rand > -2.0 and cu - hb * rand < U_MAX + 2.0 and cw + hd * rand > -2.0 and cw - hd * rand < W_MAX + 2.0:
                    continue
                achse = (z[5] - 0.5) * 0.9
                ca, sa = math.cos(achse), math.sin(achse)
                teile = []
                anzahl = 3 + int(2.0 * z[6])
                for m in range(anzahl):
                    t = -0.6 + 1.2 * m / max(anzahl - 1, 1) + (z[7 + m] - 0.5) * 0.25
                    du, dw = t * hb, (z[11 + m % 4] - 0.5) * hd * 0.7
                    teile.append((cu + du * ca - dw * sa, cw + du * sa + dw * ca,
                                  hb * (0.38 + 0.22 * z[(8 + m) % 16]), hd * (0.65 + 0.45 * z[(12 + m) % 16])))
                bloecke.append((teile, ca, sa, 3 + int(2.0 * z[4])))
    umland_bloecke = 0
    for (q, r), f in felder.items():
        if (q, r) in kern:
            continue
        u, w = uw(q, r)
        for teile, ca, sa, stufe in bloecke:
            drin = False
            for (eu, ew, rx, ry) in teile:
                a = (u - eu) * ca + (w - ew) * sa
                b = -(u - eu) * sa + (w - ew) * ca
                if (a / rx) ** 2 + (b / ry) ** 2 <= 1.0:
                    drin = True
                    break
            if drin:
                f.update({"height_level": stufe, "surface_type": "rock", "walkable": False, "blocks_los": True, "cover_value": 55})
                umland_bloecke += 1
                break

    # Erreichbarkeit pruefen: vom Pad zur Hoehe, kein Massiv betretbar, Aufgang begehbar
    pad_feld = uw_to_cell(*PAD_MITTE)
    ok = erreichbar(felder, pad_feld)
    oben = [c for c in hoehe_felder if felder[c]["walkable"] and felder[c]["height_level"] == 2]
    assert any(c in ok for c in oben), "Hoehe nicht erreichbar"
    assert not any(c in ok for c in massiv_felder), "Massiv erreichbar"
    for c in aufgang:
        assert c in ok, "Aufgang nicht begehbar: %s" % (c,)

    # Ausgabe, Felder wie die Satellitenkarte sortiert
    reihenfolge = sorted(felder, key=lambda c: (c[1], c[0]))
    qs = [c[0] for c in reihenfolge]
    rs = [c[1] for c in reihenfolge]
    karte = {
        "tactical_grid_rules": "hex_tactical_v1",
        "map_name": "schaukasten_gelaende",
        "grid_topology": "hex_axial_v1",
        "grid_size": {"x": max(qs) - min(qs) + 1, "y": max(rs) - min(rs) + 1},
        "grid_origin": {"x": 1536, "y": 64},
        "tile_size": {"half_width": 64, "half_height": 32},
        "terrain_visual_theme_id": "frontier_illustrated_v1",
        "mission_slot_count": 4,
        "markers": {},
        "patrol_paths": {},
        "enemy_team_configs": {},
        "regional_terrain_version": 3,
        "regional_height_step": SCHRITT,
        "terrain_height_rules": "explicit_hex_ramps_v1",
        "place_presentation": {
            "initial_camera_size": 34.0,
            "schaukasten": {
                "zweck": "Aussehen des Gelaendes (Paket A1), kein Einsatz, in keinem Menue",
                "rahmen": "Bildraum u/w bei Gierung 45 Grad, siehe tools/schaukasten_karte_bauen.py",
                "massiv": list(MASSIV), "hoehe": list(HOEHE), "aufgang_u": HOEHE_AUFGANG_U,
            },
            "building_authoring": {"base_tiles": basis, "next_id": 2, "schema_version": 1},
            "props": [prop],
            "pads": [{"id": "schaukasten_pad_01", "center": [round((PAD_MITTE[0] + PAD_MITTE[1]) / S2, 4), round((PAD_MITTE[1] - PAD_MITTE[0]) / S2, 4)],
                      "size": list(PAD_GROESSE), "name": "PAD 01"}],
        },
        "tiles": [felder[c] if c in kern else kompakt(felder[c]) for c in reihenfolge],
    }
    with open(KARTE, "w", encoding="utf-8", newline="\n") as f:
        json.dump(karte, f, ensure_ascii=False, separators=(",", ":"))
        f.write("\n")
    info = {
        "felder": len(felder), "massiv": len(massiv_felder), "hoehe": len(hoehe_felder), "aufgang": len(aufgang),
        "gebaeude_felder": len(reserviert), "objekte": len(objekte), "kern_felder": len(kern), "umland_blockfelder": umland_bloecke, "pad_feld": pad_feld, "spitze": spitze,
    }
    return felder, info


def skizze(felder, pfad):
    from PIL import Image, ImageDraw
    m = 14
    bild = Image.new("RGB", (int(U_MAX * m) + 20, int(W_MAX * m) + 20), (30, 30, 30))
    d = ImageDraw.Draw(bild)
    farben = {"ground": (200, 120, 70), "sand": (225, 170, 110), "road": (110, 110, 115), "rock": (170, 100, 80)}
    for (q, r), f in felder.items():
        u, w = uw(q, r)
        if not (0.0 <= u < U_MAX and 0.0 <= w < W_MAX):
            continue
        fa = farben.get(f["surface_type"], (200, 120, 70))
        h = f["height_level"]
        fa = tuple(min(255, int(c * (1 + 0.12 * h))) for c in fa)
        if not f["walkable"] and f.get("object_type_id", "") == "":
            fa = (110, 60, 50)
        x, y = 10 + u * m, 10 + w * m
        d.ellipse((x - m * 0.5, y - m * 0.5, x + m * 0.5, y + m * 0.5), fill=fa)
        if f["ramp_direction"] >= 0:
            d.line((x - 4, y + 4, x + 4, y - 4), fill=(255, 255, 0), width=2)
        if f.get("object_type_id"):
            d.rectangle((x - 3, y - 3, x + 3, y + 3), fill=(40, 200, 220) if f["object_type_id"] != "frontier_scene_solid" else (240, 240, 240))
    bild.save(pfad)


def main(argv):
    felder, info = baue()
    print("OK", json.dumps(info))
    if "--skizze" in argv:
        skizze(felder, argv[argv.index("--skizze") + 1])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
