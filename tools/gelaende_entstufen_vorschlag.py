"""Paket N2.1 (Gelaende als Landschaft): Entstufen als Vorschlag. Rechnet einen Vorschlag, schreibt die Repo-Karte NICHT.

Aufruf:
  python -I tools/gelaende_entstufen_vorschlag.py <karte.json> <ausgabe-ordner> [--keine-kopie]
Schreibt in <ausgabe-ordner>:
  satellite_crash_site_entstuft.json   Kopie der Karte mit den vorgeschlagenen Hoehen (Format wie das Original)
  aenderungen.csv                      je geaendertes Feld: q,r,von,nach,streifen,art (gehoben/gesenkt)
  streifen.csv                         je Streifen: Nummer, Felder, von, nach, Art, Gruende
  aufgaenge.csv                        je Rampe (Aufgang): Rampenfeld, Richtung, unteres/oberes Ende, Hochflaeche vorher/nachher
  zahlen.json                          alle Zahlen des Berichts
  hoehenbild_vorher_nachher.png        ganze Karte, links vorher, rechts nachher, geaenderte Felder markiert
  aufgaenge.png                        kurzes Bild der Aufgaenge (vorher/nachher)

Regeln (Auftrag N2.1):
- Kandidaten: Lauf gleich hoher Felder laengs einer der drei Hexachsen, kuerzer als 3 Felder, an beiden Enden eine
  gesperrte Hoehenkante, eine Seite hoeher, die andere tiefer (eine Stufe mitten in einer Treppe). Rampenfelder sind keine Kandidaten.
- Streifen = zusammenhaengende Kandidaten gleicher Hoehe. Ein Streifen wird als Ganzes gehoben (auf die naechste nicht-kandidatische
  Hoehe darueber, "Hochflaeche") oder gesenkt (auf die naechste darunter, "Boden"), je nachdem, welche naeher liegt (gleich: heben).
- Geschuetzt (nie geaendert, und ein Streifen mit einem geschuetzten Feld bleibt ganz unberuehrt): Gebaeude, Pads, Strassen, Pfade,
  Bruecken, feste Rampen (Rampenfeld und seine beiden Anschlussfelder), Auftragsmarken, Startpunkte, Vorkommen, Haendler, Kisten/Requisiten, Furche.
- Erreichbarkeit wird hier nur vorgeprueft (gleiche Regel wie TerrainTileData.allows_step); die verbindliche Pruefung macht
  scripts/tests/gelaende_n2_entstufen_probe.gd mit der Spiel-Wegsuche (TerrainRegistry) an der Kartenkopie.
"""
import csv
import json
import math
import os
import sys
from collections import deque

import numpy as np

ROW = 0.8660254037844386
DIRS = [(1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)]   # wie HexGrid.DIRECTIONS (q, r)
AXES = [0, 1, 2]                                              # Achsen: Richtung d und d+3
MAX_LEVEL = 16
BREITE_MAX = 3                                               # Laeufe kuerzer als 3 Felder
WAND_MIN = 3.0                                               # Ziel: Waende von mindestens 3 Stufen
KARTE_NAME = "satellite_crash_site"


def plane(q, r):
    return q + 0.5 * r, ROW * r


def cell_of_plane(x, z):
    """HexGrid.plane_to_axial + round_axial."""
    r = z / ROW
    q = x - 0.5 * r
    cx, cz = q, r
    cy = -cx - cz
    rx, ry, rz = round(cx), round(cy), round(cz)
    ex, ey, ez = abs(rx - cx), abs(ry - cy), abs(rz - cz)
    if ex > ey and ex > ez:
        rx = -ry - rz
    elif ey > ez:
        ry = -rx - rz
    else:
        rz = -rx - ry
    return int(rx), int(rz)


class Karte:
    """Karte als Felder auf einem Rechteck (q0.., r0..) mit Maske 'da'."""

    def __init__(self, daten):
        self.daten = daten
        tiles = daten["tiles"]
        n = len(tiles)
        q = np.empty(n, dtype=np.int32)
        r = np.empty(n, dtype=np.int32)
        for i, t in enumerate(tiles):
            q[i] = t["grid_position"]["x"]
            r[i] = t["grid_position"]["y"]
        self.q0 = int(q.min()) - 2
        self.r0 = int(r.min()) - 2
        self.w = int(q.max()) - self.q0 + 3
        self.h = int(r.max()) - self.r0 + 3
        shp = (self.h, self.w)
        self.da = np.zeros(shp, bool)
        self.H = np.zeros(shp, np.int16)
        self.walk = np.zeros(shp, bool)
        self.rd = np.full(shp, -1, np.int8)
        self.surf = np.zeros(shp, np.int8)       # 0 ground 1 road 2 sand 3 rock 4 water
        self.obj = np.zeros(shp, np.int8)        # 0 nichts 1 frontier_scene_solid 2 resource_wreck_solid 3 glut_sandstone_04 4 sonst
        self.idx = np.full(shp, -1, np.int32)    # Index in tiles
        surf_codes = {"ground": 0, "road": 1, "sand": 2, "rock": 3, "water": 4}
        obj_codes = {"": 0, "frontier_scene_solid": 1, "resource_wreck_solid": 2, "glut_sandstone_04": 3}
        for i, t in enumerate(tiles):
            y, x = int(r[i]) - self.r0, int(q[i]) - self.q0
            self.da[y, x] = True
            self.H[y, x] = int(t["height_level"])
            self.walk[y, x] = bool(t.get("walkable", True))
            self.rd[y, x] = int(t.get("ramp_direction", -1))
            self.surf[y, x] = surf_codes.get(t.get("surface_type", "ground"), 0)
            self.obj[y, x] = obj_codes.get(t.get("object_type_id", ""), 4)
            self.idx[y, x] = i
        self.explicit = daten.get("terrain_height_rules") == "explicit_hex_ramps_v1"
        self.step = float(daten.get("regional_height_step", 0.75))
        self.update_derived()

    # ---- abgeleitete Felder
    def update_derived(self):
        self.ramp = self.da & (self.rd >= 0) & (self.H < MAX_LEVEL)
        self.S = self.H.astype(np.float32) + np.where(self.ramp, 0.5, 0.0).astype(np.float32)

    def shift(self, a, d, fill):
        """Wert des Nachbarn in Richtung d fuer jedes Feld."""
        dq, dr = DIRS[d]
        out = np.full(a.shape, fill, dtype=a.dtype)
        h, w = a.shape
        ys = slice(max(0, -dr), min(h, h - dr))
        xs = slice(max(0, -dq), min(w, w - dq))
        yd = slice(max(0, dr), min(h, h + dr))
        xd = slice(max(0, dq), min(w, w + dq))
        out[ys, xs] = a[yd, xd]
        return out

    def endpoint(self, d, H=None, ramp=None):
        """Endpunkthoehe je Feld in Richtung d (INF wenn nicht begehbar), wie TerrainTileData._endpoint_height."""
        H = self.H if H is None else H
        ramp = self.ramp if ramp is None else ramp
        hf = H.astype(np.float32)
        e = hf.copy()
        e = np.where(ramp & (self.rd == d), hf + 1.0, e)
        e = np.where(ramp & (self.rd == (d + 3) % 6), hf, e)
        e = np.where(ramp & (self.rd != d) & (self.rd != (d + 3) % 6), hf + 0.5, e)
        e = np.where(self.walk & self.da, e, np.inf)
        return e

    def passable(self, d, H=None):
        """Kante Feld -> Nachbar in Richtung d begehbar (beide Felder da, Regel explicit_hex_ramps_v1)."""
        H = self.H if H is None else H
        ramp = self.da & (self.rd >= 0) & (H < MAX_LEVEL)
        a = self.endpoint(d, H, ramp)
        nb = self.shift(self.endpoint((d + 3) % 6, H, ramp), d, np.inf)
        ok = np.isfinite(a) & np.isfinite(nb) & (np.abs(a - nb) < 1e-4)
        return ok & self.shift(self.da, d, False) & self.da

    def stand(self, H=None):
        H = self.H if H is None else H
        ramp = self.da & (self.rd >= 0) & (H < MAX_LEVEL)
        return H.astype(np.float32) + np.where(ramp, 0.5, 0.0).astype(np.float32)

    def cells(self, mask):
        ys, xs = np.nonzero(mask)
        return [(int(x) + self.q0, int(y) + self.r0) for y, x in zip(ys, xs)]

    def at(self, q, r):
        return r - self.r0, q - self.q0


# ---------------------------------------------------------------- Kandidaten

def kandidaten(k, H=None):
    """Bool-Feld: Feld liegt in einem Lauf < 3 Felder entlang einer Achse zwischen zwei gesperrten Kanten,
    eine Seite hoeher, die andere tiefer. Rampenfelder zaehlen nicht (eigene Laeufe, aber ohnehin geschuetzt)."""
    H = k.H if H is None else H
    S = np.where(k.da, k.stand(H), np.nan)
    da = k.da
    cand = np.zeros(S.shape, bool)
    passable = [k.passable(d, H) for d in range(6)]
    for a in AXES:
        f, b = a, a + 3                      # vorwaerts, rueckwaerts
        s_f = k.shift(S, f, np.nan)
        s_b = k.shift(S, b, np.nan)
        s_ff = k.shift(s_f, f, np.nan)
        s_bb = k.shift(s_b, b, np.nan)
        same_f = np.isclose(s_f, S) & da
        same_b = np.isclose(s_b, S) & da
        # Laenge 1: weder vorwaerts noch rueckwaerts gleich. Ende vorwaerts = f-Nachbar, Ende rueckwaerts = b-Nachbar.
        l1 = ~same_f & ~same_b & ~np.isnan(s_f) & ~np.isnan(s_b)
        c1 = l1 & (((s_f > S) & (s_b < S)) | ((s_f < S) & (s_b > S))) & ~passable[f] & ~passable[b]
        # Laenge 2 (Feld ist hinteres Ende des Paares: Nachbar b ist gleich hoch, bb ist anders): Paar = (Feld, b-Nachbar)
        # Wir markieren beide Felder des Paares.
        # Paar (X, X+f): X hat kein Gleiches rueckwaerts, X+f hat kein Gleiches vorwaerts.
        # Fuer X: s_b != S, s_f == S, s_ff != S.
        pair_start = same_f & ~same_b & ~np.isnan(s_b) & ~np.isnan(s_ff) & ~np.isclose(s_ff, S)
        before = s_b
        after = s_ff
        ok = pair_start & (((before > S) & (after < S)) | ((before < S) & (after > S)))
        # Endkanten gesperrt: Kante (X, X+b) und Kante (X+f, X+2f)
        ok &= ~passable[b] & ~k.shift(passable[f], f, True)
        cand |= c1
        cand |= ok
        ok_f = k.shift(ok, b, False)         # das zweite Feld des Paares: Nachbar in -f-Richtung ist Paarstart
        cand |= ok_f
    return cand & da & ~k.ramp


def zusammenhang(k, mask, gleiche_hoehe=None):
    """Zusammenhangskomponenten (Hexnachbarschaft) von mask; optional nur gleiche Hoehe. Rueckgabe: Liste von Zellenlisten (y,x)."""
    S = k.S
    seen = np.zeros(mask.shape, bool)
    comps = []
    ys, xs = np.nonzero(mask)
    for y0, x0 in zip(ys, xs):
        if seen[y0, x0]:
            continue
        seen[y0, x0] = True
        comp = [(int(y0), int(x0))]
        dq_ = deque(comp)
        while dq_:
            y, x = dq_.popleft()
            for dq, dr in DIRS:
                yy, xx = y + dr, x + dq
                if mask[yy, xx] and not seen[yy, xx] and (gleiche_hoehe is None or abs(S[yy, xx] - S[y, x]) < 1e-4):
                    seen[yy, xx] = True
                    comp.append((yy, xx))
                    dq_.append((yy, xx))
        comps.append(comp)
    return comps


# ---------------------------------------------------------------- Schutz

def aufweiten(k, mask, n):
    """Alle Felder mit Hexabstand <= n zu einem Feld der Maske."""
    out = mask.copy()
    cur = mask.copy()
    for _ in range(n):
        nxt = cur.copy()
        for d in range(6):
            nxt |= k.shift(cur, d, False)
        out |= nxt
        cur = nxt
    return out & k.da


def marker_zelle(daten, m):
    o = daten["grid_origin"]
    a = (float(m["x"]) - float(o["x"])) / 64.0
    b = (float(m["y"]) - float(o["y"])) / 32.0
    return cell_of_plane((a + b) * 0.5, (b - a) * 0.5)


def kreis(k, x, z, radius):
    """Felder, deren Mitte hoechstens radius (Felder) vom Punkt (x, z) der Ebene liegt."""
    q0, r0 = cell_of_plane(x, z)
    reach = int(math.ceil(radius)) + 2
    m = np.zeros(k.da.shape, bool)
    for dq in range(-reach, reach + 1):
        for dr in range(-reach, reach + 1):
            q, r = q0 + dq, r0 + dr
            px, pz = plane(q, r)
            if math.hypot(px - x, pz - z) <= radius:
                y, xx = k.at(q, r)
                if 0 <= y < k.h and 0 <= xx < k.w:
                    m[y, xx] = True
    return m & k.da


def abstand_strecke(px, pz, a, b):
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz)))
    return math.hypot(px - (ax + t * dx), pz - (az + t * dz))


def schutzmasken(k, daten, ressourcen):
    """Rueckgabe: dict Name -> Bool-Feld (Felder, die nie geaendert werden duerfen)."""
    m = {}
    # Gebaeude (Feldmarke frontier_scene_solid = Gebaeude und Requisitenfuesse), Wrack
    m["gebaeude"] = aufweiten(k, k.da & (k.obj == 1), 1)
    m["wrack"] = aufweiten(k, k.da & (k.obj == 2), 1)
    # Pads
    pad = np.zeros(k.da.shape, bool)
    for p in daten["place_presentation"].get("pads", []):
        cx, cz = p["center"]
        sx, sz = p["size"]
        for q, r in k.cells(k.da):
            x, z = plane(q, r)
            if abs(x - cx) < sx * 0.5 + 0.3 and abs(z - cz) < sz * 0.5 + 0.3:
                y, xx = k.at(q, r)
                pad[y, xx] = True
    m["pad"] = aufweiten(k, pad, 1)
    # Strassen, Bruecken (keine Bruecken auf dieser Karte, trotzdem geprueft)
    m["strasse"] = aufweiten(k, k.da & (k.surf == 1), 1)
    m["bruecke"] = aufweiten(k, k.da & (k.obj == 4), 1)
    # Pfade und Furche: Sand. Im Kern der Ausstattung mit Rand 1, sonst (trockener Fluss) nur die Felder selbst.
    sand = k.da & (k.surf == 2)
    ausstattung = daten["place_presentation"].get("cliff_detail_bounds", [-22.0, -28.0, 72.0, 48.0])
    kern = np.zeros(k.da.shape, bool)
    for q, r in k.cells(sand):
        x, z = plane(q, r)
        if ausstattung[0] < x < ausstattung[2] and ausstattung[1] < z < ausstattung[3]:
            y, xx = k.at(q, r)
            kern[y, xx] = True
    m["pfade_kern"] = aufweiten(k, kern, 1)
    m["sand_sonst"] = sand
    furche = daten.get("place_world", {}).get("dressing", {}).get("furrow_plane")
    fm = np.zeros(k.da.shape, bool)
    if furche:
        a, b = tuple(furche[0]), tuple(furche[1])
        for q, r in k.cells(k.da):
            x, z = plane(q, r)
            if abs(x - (a[0] + b[0]) / 2) > 25 or abs(z - (a[1] + b[1]) / 2) > 20:
                continue
            if abstand_strecke(x, z, a, b) <= 3.0:
                y, xx = k.at(q, r)
                fm[y, xx] = True
        for sx, sz, rad in [(2.6, 19.6, 1.5), (-3.0, 17.4, 1.1), (-7.4, 15.8, 0.8)]:
            fm |= kreis(k, sx, sz, rad + 1.0)
    m["furche"] = fm
    # Requisiten (Kisten, Container, Berme ...): Kreis um die Mitte
    req = np.zeros(k.da.shape, bool)
    for p in daten["place_presentation"].get("props", []):
        sc = float(p.get("scale", 1.0))
        req |= kreis(k, p["center"][0], p["center"][1], 1.6 * sc + 0.6)
    m["requisiten"] = req
    # Auftragsmarken, Startpunkte, Haendler: Marker mit Ring 2
    mk = np.zeros(k.da.shape, bool)
    for rec in daten.get("markers", {}).values():
        q, r = marker_zelle(daten, rec)
        y, xx = k.at(q, r)
        if 0 <= y < k.h and 0 <= xx < k.w:
            mk[y, xx] = True
    m["marken"] = aufweiten(k, mk, 2)
    # Vorkommen: Ring 2
    vk = np.zeros(k.da.shape, bool)
    for rec in ressourcen.values():
        if isinstance(rec, dict) and "grid" in rec:
            y, xx = k.at(int(rec["grid"][0]), int(rec["grid"][1]))
            vk[y, xx] = True
    m["vorkommen"] = aufweiten(k, vk, 2)
    # Patrouillenpunkte: Ring 1
    pt = np.zeros(k.da.shape, bool)
    for route in daten.get("patrol_paths", {}).values():
        for wp in route:
            q, r = marker_zelle(daten, wp)
            y, xx = k.at(q, r)
            if 0 <= y < k.h and 0 <= xx < k.w:
                pt[y, xx] = True
    m["patrouille"] = aufweiten(k, pt, 1)
    # Feste Rampen: Rampenfeld und beide Anschlussfelder (Nachbarn in Richtung d und d+3)
    rp = k.ramp.copy()
    for d in range(6):
        sel = k.ramp & (k.rd == d)
        rp |= k.shift(sel, d, False)               # Feld, dessen d-Nachbar ein Rampenfeld mit Richtung d ist (unteres Ende)
        rp |= k.shift(sel, (d + 3) % 6, False)     # Feld, dessen (d+3)-Nachbar ein Rampenfeld mit Richtung d ist (oberes Ende)
    m["rampe"] = rp & k.da
    return m


def schutz_summe(masken):
    s = None
    for v in masken.values():
        s = v.copy() if s is None else (s | v)
    return s


# ---------------------------------------------------------------- Bewertung

def kanten_statistik(k, H):
    """Hoehenkanten (jede einmal): Zaehler nach Stufenunterschied und begehbar/gesperrt."""
    S = np.where(k.da, k.stand(H), np.nan)
    stat = {}
    for d in (0, 1, 5):
        nb = k.shift(S, d, np.nan)
        diff = np.abs(S - nb)
        ok = ~np.isnan(diff) & (diff > 1e-4)
        pas = k.passable(d, H)
        for delta, p in zip(diff[ok], pas[ok]):
            key = (round(float(delta) * 2) / 2.0, bool(p))
            stat[key] = stat.get(key, 0) + 1
    return stat


def waende(stat):
    """Zusammenfassung gesperrter Kanten: gesamt, unter eine Stufe (Rampenseiten), eine, zwei, mindestens drei Stufen."""
    g = {"gesperrt": 0, "unter_eins": 0, "eine": 0, "zwei": 0, "drei_plus": 0}
    for (delta, p), n in stat.items():
        if p:
            continue
        g["gesperrt"] += n
        if delta < 1.0:
            g["unter_eins"] += n
        elif delta < 2.0:
            g["eine"] += n
        elif delta < 3.0:
            g["zwei"] += n
        else:
            g["drei_plus"] += n
    return g


def erreichbar(k, H, start):
    """Erreichbare Felder (Bool-Feld) per Breitensuche auf begehbaren Kanten (Regel wie TerrainTileData.allows_step)."""
    pas = [k.passable(d, H) for d in range(6)]
    seen = np.zeros(k.da.shape, bool)
    y0, x0 = k.at(*start)
    seen[y0, x0] = True
    dq = deque([(y0, x0)])
    while dq:
        y, x = dq.popleft()
        for d in range(6):
            if pas[d][y, x]:
                yy, xx = y + DIRS[d][1], x + DIRS[d][0]
                if not seen[yy, xx]:
                    seen[yy, xx] = True
                    dq.append((yy, xx))
    return seen


def flaechen(k, H):
    """Flaechen = Zusammenhang begehbarer Nicht-Rampenfelder ueber begehbare Kanten.
    Rueckgabe: Etikettenfeld (-1 = keins), Anzahl, Hoehe je Flaeche, Groesse je Flaeche."""
    ramp = k.da & (k.rd >= 0) & (H < MAX_LEVEL)
    basis = k.da & k.walk & ~ramp
    pas = [k.passable(d, H) & basis & k.shift(basis, d, False) for d in range(6)]
    lab = np.full(k.da.shape, -1, np.int32)
    hoehe, groesse = [], []
    ys, xs = np.nonzero(basis)
    n = 0
    for y0, x0 in zip(ys, xs):
        if lab[y0, x0] >= 0:
            continue
        lab[y0, x0] = n
        dq = deque([(y0, x0)])
        cnt = 0
        while dq:
            y, x = dq.popleft()
            cnt += 1
            for d in range(6):
                if pas[d][y, x]:
                    yy, xx = y + DIRS[d][1], x + DIRS[d][0]
                    if lab[yy, xx] < 0:
                        lab[yy, xx] = n
                        dq.append((yy, xx))
        hoehe.append(int(H[y0, x0]))
        groesse.append(cnt)
        n += 1
    return lab, n, hoehe, groesse


def aufgaenge(k, H):
    """Liste der Rampen (Aufgaenge) mit unterem/oberem Ende und ob beide Enden begehbar anschliessen."""
    ramp = k.da & (k.rd >= 0) & (H < MAX_LEVEL)
    lab, n, hoehe, groesse = flaechen(k, H)
    pas = [k.passable(d, H) for d in range(6)]
    out = []
    for q, r in k.cells(ramp):
        y, x = k.at(q, r)
        d = int(k.rd[y, x])
        uy, ux = y + DIRS[d][1], x + DIRS[d][0]
        ly, lx = y - DIRS[d][1], x - DIRS[d][0]
        out.append({"q": q, "r": r, "richtung": d, "stufe": int(H[y, x]),
                    "unten": (lx + k.q0, ly + k.r0), "oben": (ux + k.q0, uy + k.r0),
                    "unten_ok": bool(pas[(d + 3) % 6][y, x]), "oben_ok": bool(pas[d][y, x]),
                    "flaeche_unten": int(lab[ly, lx]), "flaeche_oben": int(lab[uy, ux])})
    return out, lab, n, hoehe, groesse


# ---------------------------------------------------------------- Vorschlag

def baender_bilden(k, cand):
    """Baender = zusammenhaengende Kandidaten gleicher Hoehe. Rueckgabe: Etikettenfeld, Liste der Zellenlisten (y, x)."""
    comps = zusammenhang(k, cand, gleiche_hoehe=True)
    lab = np.full(cand.shape, -1, np.int32)
    for i, c in enumerate(comps):
        for y, x in c:
            lab[y, x] = i
    return lab, comps


def ziele_bestimmen(k, lab, comps):
    """Je Band: Boden (naechste tiefere Hoehe, die kein Kandidat ist) und Hochflaeche (naechste hoehere), rekursiv ueber
    benachbarte Baender. Nachbarn, die Rampenfelder sind, zaehlen nicht (ihre Enden sind geschuetzt)."""
    n = len(comps)
    stufe = [float(k.S[c[0]]) for c in comps]
    oben_nb = [set() for _ in range(n)]     # (Band-Nr oder -1, Hoehe)
    unten_nb = [set() for _ in range(n)]
    for i, c in enumerate(comps):
        s = stufe[i]
        for y, x in c:
            for dq, dr in DIRS:
                yy, xx = y + dr, x + dq
                if not k.da[yy, xx] or k.ramp[yy, xx] or lab[yy, xx] == i:
                    continue
                sn = float(k.S[yy, xx])
                b = int(lab[yy, xx])
                if sn > s + 1e-4:
                    oben_nb[i].add((b, sn))
                elif sn < s - 1e-4:
                    unten_nb[i].add((b, sn))
    boden = [None] * n
    hoch = [None] * n
    for i in sorted(range(n), key=lambda j: stufe[j]):
        cands = [boden[b] if b >= 0 else h for b, h in unten_nb[i]]
        cands = [v for v in cands if v is not None]
        boden[i] = max(cands) if cands else None
    for i in sorted(range(n), key=lambda j: -stufe[j]):
        cands = [hoch[b] if b >= 0 else h for b, h in oben_nb[i]]
        cands = [v for v in cands if v is not None]
        hoch[i] = min(cands) if cands else None
    return stufe, boden, hoch


def entscheiden(stufe, boden, hoch):
    """'heben' (auf Hochflaeche), 'senken' (auf Boden) oder None. Naeher am Fuss -> senken; gleich weit -> heben."""
    if boden is None and hoch is None:
        return None
    if boden is None:
        return "heben"
    if hoch is None:
        return "senken"
    return "senken" if (stufe - boden) < (hoch - stufe) else "heben"


def vorschlag(k, schutz, ausschluss=frozenset(), cand=None, protokoll=None):
    """Rechnet H_neu. schutz: Bool-Feld geschuetzter Felder, ausschluss: Menge von Band-Schluesseln, die wegen Erreichbarkeit
    entfallen. Rueckgabe: H_neu, Liste der Streifen (dict)."""
    if cand is None:
        cand = kandidaten(k)
    lab0, comps0 = baender_bilden(k, cand)
    entfallen = {}
    behalten = np.zeros(cand.shape, bool)
    for i, c in enumerate(comps0):
        key = (c[0][1] + k.q0, c[0][0] + k.r0)
        grund = None
        gesch = [(y, x) for y, x in c if schutz[y, x]]
        if gesch:
            grund = "geschuetzt"
        elif key in ausschluss:
            grund = "erreichbarkeit"
        if grund:
            entfallen[i] = grund
        else:
            for y, x in c:
                behalten[y, x] = True
    # entfallene Baender sind feste Hoehen; die uebrigen werden neu etikettiert (ids aendern sich)
    lab, comps = baender_bilden(k, behalten)
    stufe, boden, hoch = ziele_bestimmen(k, lab, comps)
    H_neu = k.H.copy()
    streifen = []
    for i, c in enumerate(comps):
        art = entscheiden(stufe[i], boden[i], hoch[i])
        ziel = None
        if art == "heben":
            ziel = int(hoch[i])
        elif art == "senken":
            ziel = int(boden[i])
        key = (c[0][1] + k.q0, c[0][0] + k.r0)
        streifen.append({"nr": i, "key": key, "felder": [(x + k.q0, y + k.r0) for y, x in c], "von": int(stufe[i]),
                         "nach": ziel, "art": art, "boden": boden[i], "hoch": hoch[i]})
        if ziel is not None:
            for y, x in c:
                H_neu[y, x] = ziel
    return H_neu, streifen, entfallen, comps0


def erreichbar_mit_eltern(k, H, start):
    pas = [k.passable(d, H) for d in range(6)]
    seen = np.zeros(k.da.shape, bool)
    elt = np.full(k.da.shape + (2,), -1, np.int32)
    y0, x0 = k.at(*start)
    seen[y0, x0] = True
    dq = deque([(y0, x0)])
    while dq:
        y, x = dq.popleft()
        for d in range(6):
            if pas[d][y, x]:
                yy, xx = y + DIRS[d][1], x + DIRS[d][0]
                if not seen[yy, xx]:
                    seen[yy, xx] = True
                    elt[yy, xx] = (y, x)
                    dq.append((yy, xx))
    return seen, elt


def rampen_pruefen(k, H):
    """Jede Rampe hat zwei begehbare Enden (Rampe -> oben und Rampe -> unten begehbar, beide Enden begehbare Felder).
    Rueckgabe: Liste der Rampen, bei denen das nicht stimmt."""
    A, _, _, _, _ = aufgaenge(k, H)
    return [a for a in A if not (a["oben_ok"] and a["unten_ok"])]


def verantwortliche_baender(k, lost, elt, chg, zelle_band):
    """Fuer jedes verlorene Feld im alten Suchbaum rueckwaerts bis zum ersten geaenderten Feld: dessen Band ist schuld."""
    keys = set()
    ys, xs = np.nonzero(lost)
    for y, x in zip(ys, xs):
        cy, cx = int(y), int(x)
        for _ in range(100000):
            py, px = elt[cy, cx]
            if py < 0:
                break
            if chg[py, px]:
                keys.add(zelle_band[(int(px) + k.q0, int(py) + k.r0)])
                break
            cy, cx = int(py), int(px)
    return keys


def baender_schluessel(streifen):
    z = {}
    for s in streifen:
        for q, r in s["felder"]:
            z[(q, r)] = s["key"]
    return z


def blockiert_zahl(k, H):
    """Je Feld: Zahl gesperrter Hoehenkanten (ueber alle 6 Richtungen)."""
    S = np.where(k.da, k.stand(H), np.nan)
    n = np.zeros(k.da.shape, np.int32)
    for d in range(6):
        nb = k.shift(S, d, np.nan)
        dif = ~np.isnan(nb) & ~np.isnan(S) & (np.abs(S - nb) > 1e-4)
        n += (dif & ~k.passable(d, H)).astype(np.int32)
    return n


def lauf(k, daten, ressourcen, log=print, sauber=True):
    """Gesamter Ablauf: Schutz, Vorschlag, Erreichbarkeitsschleife. Rueckgabe: dict mit allen Ergebnissen."""
    masken = schutzmasken(k, daten, ressourcen)
    sch = schutz_summe(masken)
    cand = kandidaten(k)
    land = marker_zelle(daten, daten["markers"]["spawn_alpha"])
    e_alt, elt_alt = erreichbar_mit_eltern(k, k.H, land)
    ausschluss = set()
    kerb_all = set()
    for runde in range(80):
        H_neu, streifen, entfallen, comps0 = vorschlag(k, sch, ausschluss, cand)
        chg = (H_neu != k.H) & k.da
        e_neu = erreichbar(k, H_neu, land)
        lost = e_alt & ~e_neu & ~chg
        # Rampen: Enden unveraendert und begehbar
        schlecht = rampen_pruefen(k, H_neu)
        kerben = set()
        if sauber:
            # Band nur behalten, wenn es die gesperrten Kanten rund um das Band nicht vermehrt (sonst Kerben an den Enden)
            dn = blockiert_zahl(k, H_neu) - blockiert_zahl(k, k.H)
            zb0 = baender_schluessel(streifen)
            summe = {}
            for s_ in streifen:
                if s_["nach"] is None:
                    continue
                summe[s_["key"]] = sum(int(dn[y, x]) for q, r in s_["felder"] for y, x in [k.at(q, r)])
            kerben = {key for key, v in summe.items() if v > 0 and key not in ausschluss}
        if not lost.any() and not schlecht and not kerben:
            log("Schleife: %d Runden, %d Baender wegen Erreichbarkeit entfallen" % (runde + 1, len(ausschluss)))
            break
        zb = baender_schluessel(streifen)
        keys = verantwortliche_baender(k, lost, elt_alt, chg, zb)
        for a in schlecht:
            for c in (a["oben"], a["unten"]):
                if c in zb:
                    keys.add(zb[c])
        keys |= kerben
        kerb_all |= kerben
        if not keys or keys <= ausschluss:
            raise SystemExit("Erreichbarkeit nicht loesbar: verloren=%d, schlechte Rampen=%d" % (int(lost.sum()), len(schlecht)))
        log("Runde %d: verloren %d, Baender entfallen +%d" % (runde, int(lost.sum()), len(keys - ausschluss)))
        ausschluss |= keys
    return {"masken": masken, "schutz": sch, "cand": cand, "land": land, "e_alt": e_alt, "e_neu": e_neu, "H_neu": H_neu,
            "streifen": streifen, "entfallen": entfallen, "comps0": comps0, "ausschluss": ausschluss, "kerben": kerb_all, "chg": chg}


# ---------------------------------------------------------------- Bilder und Ausgabe

FARBEN = [(40, 70, 40), (75, 110, 55), (115, 140, 65), (160, 160, 75), (190, 145, 85), (200, 120, 95), (205, 140, 140),
          (225, 185, 180), (245, 240, 235)]


def bild_hoehe(k, H, oben, unten, markiert, s=5):
    """Ganze Karte von oben (Ebene), s Pixel je Feld. Waende: schwarz (>= 3 Stufen), dunkelgrau (2), hellgrau (1).
    oben/unten: Bool-Felder der gehobenen/gesenkten Felder (rot/blau), markiert: Bool-Feld Kandidaten (orange)."""
    xs, zs = [], []
    for q, r in k.cells(k.da)[::50]:
        x, z = plane(q, r)
        xs.append(x)
        zs.append(z)
    lox, loz = min(xs) - 2, min(zs) - 2
    hix, hiz = max(xs) + 2, max(zs) + 2
    w, h = int((hix - lox) * s), int((hiz - loz) * s)
    px = lox + (np.arange(w) + 0.5) / s
    pz = loz + (np.arange(h) + 0.5) / s
    X, Z = np.meshgrid(px, pz)
    r_ = Z / ROW
    q_ = X - 0.5 * r_
    cy = -q_ - r_
    rx, ry, rz = np.rint(q_), np.rint(cy), np.rint(r_)
    ex, ey, ez = np.abs(rx - q_), np.abs(ry - cy), np.abs(rz - r_)
    fx = (ex > ey) & (ex > ez)
    fy = ~fx & (ey > ez)
    rx = np.where(fx, -ry - rz, rx)
    rz = np.where(~fx & ~fy, -rx - ry, rz)
    yi = (rz - k.r0).astype(int)
    xi = (rx - k.q0).astype(int)
    ok = (yi >= 0) & (yi < k.h) & (xi >= 0) & (xi < k.w)
    yi = np.clip(yi, 0, k.h - 1)
    xi = np.clip(xi, 0, k.w - 1)
    ok &= k.da[yi, xi]
    Hl = np.where(ok, H[yi, xi], 0).astype(int)
    pal = np.array(FARBEN + [FARBEN[-1]] * 12, np.uint8)
    img = pal[np.clip(Hl, 0, 16)].astype(np.int32)
    img[~ok] = (20, 20, 20)
    ramp = ok & k.ramp[yi, xi]
    img[ramp] = (0, 230, 230)
    for mask, farbe in ((markiert, (255, 150, 0)), (unten, (40, 110, 255)), (oben, (255, 30, 30))):
        sel = ok & mask[yi, xi]
        img[sel] = farbe
    St = np.where(ok, np.where(k.ramp[yi, xi], Hl + 0.5, Hl), -1.0)
    ids = yi * k.w + xi
    for sh in ((0, 1), (1, 0)):
        a = St[: h - sh[0], : w - sh[1]]
        b = St[sh[0]:, sh[1]:]
        ia = ids[: h - sh[0], : w - sh[1]]
        ib = ids[sh[0]:, sh[1]:]
        dif = np.abs(a - b)
        gr = (ia != ib) & (a >= 0) & (b >= 0) & (dif > 0.01)
        sub = img[: h - sh[0], : w - sh[1]]
        for lo, hi, farbe in ((2.99, 99, (0, 0, 0)), (1.99, 2.99, (70, 70, 70)), (0.99, 1.99, (150, 150, 150))):
            sel = gr & (dif >= lo) & (dif < hi)
            sub[sel] = farbe
    return np.clip(img, 0, 255).astype(np.uint8), (lox, loz, s)


def schreibe(k, daten, R, aus, nur_zahlen=False):
    from PIL import Image, ImageDraw, ImageFont
    os.makedirs(aus, exist_ok=True)
    H0, H1, chg = k.H, R["H_neu"], R["chg"]
    heben = chg & (H1 > H0)
    senken = chg & (H1 < H0)
    st0, st1 = kanten_statistik(k, H0), kanten_statistik(k, H1)
    w0, w1 = waende(st0), waende(st1)
    notch = 0
    for d in (0, 1, 5):
        nb1 = k.shift(H1, d, -99)
        nb0 = k.shift(H0, d, -99)
        both = k.da & k.shift(k.da, d, False)
        notch += int((both & (H0 == nb0) & (H1 != nb1) & ~k.ramp).sum())
    e0, e1 = R["e_alt"], R["e_neu"]
    A0, lab0, n0, h0, g0 = aufgaenge(k, H0)
    A1, lab1, n1, h1, g1 = aufgaenge(k, H1)
    oben0 = {a["flaeche_oben"] for a in A0}
    oben1 = {a["flaeche_oben"] for a in A1}
    hoch0 = [f for f in oben0 if f >= 0 and h0[f] >= 1]
    hoch1 = [f for f in oben1 if f >= 0 and h1[f] >= 1]
    verloren_hf = 0
    for f in hoch0:
        zellen = (lab0 == f) & ~chg
        neue = set(np.unique(lab1[zellen]).tolist()) - {-1}
        if not (neue & oben1):
            verloren_hf += 1
    aktiv = [s for s in R["streifen"] if s["nach"] is not None]
    def hoch_ok(s):
        return s["boden"] is not None and s["hoch"] is not None and s["hoch"] - s["boden"] >= WAND_MIN
    hohe = [s for s in aktiv if hoch_ok(s)]
    nied = [s for s in aktiv if not hoch_ok(s)]
    gruende = {}
    for i, gr in R["entfallen"].items():
        gruende[gr] = gruende.get(gr, 0) + 1
    zahlen = {
        "kandidatenfelder": int(R["cand"].sum()), "baender_gesamt": len(R["comps0"]),
        "baender_geschuetzt_entfallen": gruende.get("geschuetzt", 0),
        "baender_erreichbarkeit_entfallen": len(R["ausschluss"] - R["kerben"]),
        "baender_kerben_entfallen": len(R["kerben"]),
        "streifen_geaendert": len(aktiv), "streifen_gehoben": sum(1 for s in aktiv if s["art"] == "heben"),
        "streifen_gesenkt": sum(1 for s in aktiv if s["art"] == "senken"),
        "felder_geaendert": int(chg.sum()), "felder_gehoben": int(heben.sum()), "felder_gesenkt": int(senken.sum()),
        "streifen_mit_wand_ab_3_stufen": len(hohe), "streifen_mit_wand_unter_3_stufen": len(nied),
        "waende_vorher": w0, "waende_nachher": w1, "neue_kanten_an_streifenenden": notch,
        "kandidaten_nachher": int(kandidaten(k, H1).sum()),
        "erreichbar_vorher": int(e0.sum()), "erreichbar_nachher": int(e1.sum()),
        "neu_erreichbar": int((e1 & ~e0).sum()), "verloren_ungeaenderte": int((e0 & ~e1 & ~chg).sum()),
        "verloren_geaenderte": int((e0 & ~e1 & chg).sum()),
        "aufgaenge_vorher": len(A0), "aufgaenge_nachher": len(A1),
        "aufgaenge_mit_zwei_begehbaren_enden_nachher": sum(1 for a in A1 if a["oben_ok"] and a["unten_ok"]),
        "flaechen_vorher": n0, "flaechen_nachher": n1,
        "hochflaechen_mit_aufgang_vorher": len(hoch0), "hochflaechen_mit_aufgang_nachher": len(hoch1),
        "hochflaechen_ohne_aufgang_danach": verloren_hf,
        "geschuetzt_felder": {n: int(v.sum()) for n, v in R["masken"].items()},
        "geschuetzt_kandidaten": {n: int((v & R["cand"]).sum()) for n, v in R["masken"].items()},
        "landeplatz": list(R["land"]),
    }
    with open(os.path.join(aus, "zahlen.json"), "w", encoding="utf-8") as f:
        json.dump(zahlen, f, indent=1, ensure_ascii=False)
    nr = {}
    for i, s in enumerate(R["streifen"]):
        for c in s["felder"]:
            nr[c] = i
    with open(os.path.join(aus, "aenderungen.csv"), "w", encoding="utf-8", newline="") as f:
        wr = csv.writer(f)
        wr.writerow(["q", "r", "von", "nach", "streifen", "art"])
        for q, r in k.cells(chg):
            y, x = k.at(q, r)
            wr.writerow([q, r, int(H0[y, x]), int(H1[y, x]), nr[(q, r)], "gehoben" if H1[y, x] > H0[y, x] else "gesenkt"])
    with open(os.path.join(aus, "streifen.csv"), "w", encoding="utf-8", newline="") as f:
        wr = csv.writer(f)
        wr.writerow(["nr", "felder", "von", "nach", "art", "boden", "hochflaeche", "wand_stufen_danach", "erstes_q", "erstes_r"])
        for i, s in enumerate(R["streifen"]):
            wh = (s["hoch"] - s["boden"]) if (s["hoch"] is not None and s["boden"] is not None) else ""
            wr.writerow([i, len(s["felder"]), s["von"], s["nach"] if s["nach"] is not None else "", s["art"] or "",
                         s["boden"] if s["boden"] is not None else "", s["hoch"] if s["hoch"] is not None else "", wh, s["key"][0], s["key"][1]])
    with open(os.path.join(aus, "aufgaenge.csv"), "w", encoding="utf-8", newline="") as f:
        wr = csv.writer(f)
        wr.writerow(["rampe_q", "rampe_r", "richtung", "stufe_unten", "unten_q", "unten_r", "oben_q", "oben_r",
                     "vorher_ok", "nachher_ok", "hochflaeche_groesse_vorher", "hochflaeche_groesse_nachher"])
        for a0, a1 in zip(A0, A1):
            wr.writerow([a0["q"], a0["r"], a0["richtung"], a0["stufe"], a0["unten"][0], a0["unten"][1], a0["oben"][0], a0["oben"][1],
                         int(a0["oben_ok"] and a0["unten_ok"]), int(a1["oben_ok"] and a1["unten_ok"]),
                         g0[a0["flaeche_oben"]] if a0["flaeche_oben"] >= 0 else "", g1[a1["flaeche_oben"]] if a1["flaeche_oben"] >= 0 else ""])
    with open(os.path.join(aus, "nicht_geloest.csv"), "w", encoding="utf-8", newline="") as f:
        wr = csv.writer(f)
        wr.writerow(["grund", "felder", "von", "erstes_q", "erstes_r", "boden", "hochflaeche"])
        for s in R["streifen"]:
            if s["nach"] is None:
                wr.writerow(["kein Ziel", len(s["felder"]), s["von"], s["key"][0], s["key"][1], s["boden"], s["hoch"]])
            elif not hoch_ok(s):
                wr.writerow(["Wand nur %s Stufen" % ((s["hoch"] - s["boden"]) if (s["hoch"] is not None and s["boden"] is not None) else "?"),
                             len(s["felder"]), s["von"], s["key"][0], s["key"][1], s["boden"], s["hoch"]])
        for i, c in enumerate(R["comps0"]):
            key = (c[0][1] + k.q0, c[0][0] + k.r0)
            if i in R["entfallen"]:
                grund = R["entfallen"][i]
                if key in R["kerben"]:
                    grund = "kerben (vermehrt Sperrkanten)"
                wr.writerow([grund, len(c), int(k.S[c[0]]), key[0], key[1], "", ""])
            elif key in R["ausschluss"]:
                wr.writerow(["kerben (vermehrt Sperrkanten)" if key in R["kerben"] else "erreichbarkeit", len(c), int(k.S[c[0]]), key[0], key[1], "", ""])
    if nur_zahlen:
        return zahlen
    s = 5
    a, geo = bild_hoehe(k, H0, np.zeros_like(chg), np.zeros_like(chg), R["cand"] & ~k.ramp, s)
    b, _ = bild_hoehe(k, H1, heben, senken, np.zeros_like(chg), s)
    gap, kopf = 20, 90
    out = Image.new("RGB", (a.shape[1] * 2 + gap, a.shape[0] + kopf), (15, 15, 15))
    out.paste(Image.fromarray(a), (0, kopf))
    out.paste(Image.fromarray(b), (a.shape[1] + gap, kopf))
    d = ImageDraw.Draw(out)
    f1 = ImageFont.load_default(size=26)
    d.text((10, 8), "VORHER: orange = Kandidaten. Waende: schwarz >= 3 Stufen, dunkelgrau 2, hellgrau 1. cyan = Rampe", fill=(255, 255, 255), font=f1)
    d.text((10, 44), "Waende >=3 Stufen: %d, 2 Stufen: %d, 1 Stufe: %d" % (w0["drei_plus"], w0["zwei"], w0["eine"]), fill=(255, 220, 160), font=f1)
    d.text((a.shape[1] + gap + 10, 8), "NACHHER: rot = gehoben (%d Felder), blau = gesenkt (%d Felder)" % (heben.sum(), senken.sum()), fill=(255, 255, 255), font=f1)
    d.text((a.shape[1] + gap + 10, 44), "Waende >=3 Stufen: %d, 2 Stufen: %d, 1 Stufe: %d" % (w1["drei_plus"], w1["zwei"], w1["eine"]), fill=(255, 220, 160), font=f1)
    out.save(os.path.join(aus, "hoehenbild_vorher_nachher.png"))
    base, geo = bild_hoehe(k, H1, np.zeros_like(chg), np.zeros_like(chg), np.zeros_like(chg), 3)
    im = Image.fromarray((base.astype(np.float32) * 0.45).astype(np.uint8))
    dd = ImageDraw.Draw(im)
    lox, loz, sc = geo
    for a0, a1 in zip(A0, A1):
        x, z = plane(a0["q"], a0["r"])
        cx, cy = (x - lox) * sc, (z - loz) * sc
        good = a1["oben_ok"] and a1["unten_ok"]
        dd.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], outline=(60, 255, 80) if good else (255, 40, 40), width=3)
    f2 = ImageFont.load_default(size=22)
    dd.rectangle([6, 6, 900, 70], fill=(0, 0, 0))
    dd.text((12, 10), "Aufgaenge (Rampen) nachher: %d von %d mit zwei begehbaren Enden (gruen = ok)" % (zahlen["aufgaenge_mit_zwei_begehbaren_enden_nachher"], len(A0)), fill=(255, 255, 255), font=f2)
    dd.text((12, 38), "Hochflaechen mit Aufgang: vorher %d, nachher %d; ohne Aufgang danach: %d" % (len(hoch0), len(hoch1), verloren_hf), fill=(255, 220, 160), font=f2)
    im.save(os.path.join(aus, "aufgaenge.png"))
    return zahlen


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    pfad, aus = args[0], args[1]
    with open(pfad, encoding="utf-8") as f:
        daten = json.load(f)
    wurzel = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    with open(os.path.join(wurzel, "data", "singleplayer", "location_resources.json"), encoding="utf-8") as f:
        ressourcen = json.load(f).get("satellite_crash", {})
    k = Karte(daten)
    R = lauf(k, daten, ressourcen, sauber="--literal" not in sys.argv)
    z = schreibe(k, daten, R, aus, nur_zahlen="--nur-zahlen" in sys.argv)
    if "--keine-kopie" not in sys.argv:
        neu = {}
        for q, r in k.cells(R["chg"]):
            y, x = k.at(q, r)
            neu[(q, r)] = int(R["H_neu"][y, x])
        for t in daten["tiles"]:
            c = (t["grid_position"]["x"], t["grid_position"]["y"])
            if c in neu:
                t["height_level"] = neu[c]
        ziel = os.path.join(aus, "%s_entstuft.json" % KARTE_NAME)
        with open(ziel, "w", encoding="utf-8", newline="") as f:
            f.write(json.dumps(daten, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(json.dumps(z, indent=1, ensure_ascii=False))


if __name__ == "__main__":
    main()

