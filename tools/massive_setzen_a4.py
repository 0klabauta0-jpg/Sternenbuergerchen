"""Paket A4 Schritt 3: Einmal-Werkzeug. Schreibt die Terrassen-Massive in maps/satellite_crash_site.json (NUR `tiles`).

Aufruf:  python -I tools/massive_setzen_a4.py [--trocken]
 1. Kopie der Karte nach C:\\dev\\SternenBuergerchen-builds\\gelaende-2026-11-29\\a4\\satellite_crash_site.vorher.json (nur wenn noch keine da ist).
 2. Hochflaechen = zusammenhaengende Felder ab Stufe 1. Nr. 1 (21 180 Felder, Aufgang W) und Nr. 5 (3 448 Felder, Aufgang N) bleiben bespielbar
    mit Aufgang, ebenso die reinen Stufe-1-Flaechen (Nr. 19, 21-23). Alle anderen werden Terrassen-Massive (Nr. 2-4, 6-18, 20): Stufen
    8 -> 9, 6 -> 6, 4 -> 4, 2 -> 1 (Sockel), Zwischenstufen 1 -> 1, 3 -> 4, 5 -> 6 (tools/massif_terrassen.py STUFEN_ABBILDUNG); je Terrasse
    Wandkrone, Randfeld, Oberseite, zum Boden Halde. Rampen im Massiv (Nr. 3, Aufgang O) entfallen.
 3. Pruefung mit den Wegregeln (Abbild von terrain_tile_data.gd): vom Landepad aus ist nachher alles erreichbar, was vorher erreichbar war, ausser
    der Oberseite von Nr. 3; Marker, Patrouillenpunkte, Pads und Gebaeude liegen nicht auf veraenderten Massivfeldern.
 4. Schreiben: nur `tiles` ersetzt, UTF-8 ohne BOM, kompakt wie die Vorlage; Vergleich aller anderen Schluessel mit der Kopie.
"""
import json
import math
import os
import shutil
import sys
from collections import Counter, deque

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import massif_terrassen  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KARTE = os.path.join(ROOT, "maps", "satellite_crash_site.json")
SICHERUNG = r"C:\dev\SternenBuergerchen-builds\gelaende-2026-11-29\a4\satellite_crash_site.vorher.json"
DIRS = [(1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)]
SQ3 = math.sqrt(3.0)
# Hochflaechen, die bespielbar bleiben (Nr. nach Groesse, Entwurf E): 1 = 21 180 Felder (Aufgang W), 5 = 3 448 Felder (Aufgang N)
BLEIBEN_GROESSEN = {21180, 3448}


def lade():
    with open(KARTE, encoding="utf-8") as f:
        return json.load(f)


def endpunkt(f, nachbar):
    if not f.get("walkable", True):
        return None
    rd = f.get("ramp_direction", -1)
    h = f.get("height_level", 0)
    if rd == -1:
        return float(h)
    q, r = f["grid_position"]["x"], f["grid_position"]["y"]
    d = (nachbar[0] - q, nachbar[1] - r)
    auf = DIRS[rd]
    if d == auf:
        return float(h + 1)
    if d == (-auf[0], -auf[1]):
        return float(h)
    return float(h) + 0.5


def erreichbar(felder, start):
    gesehen = {start}
    schlange = deque([start])
    while schlange:
        c = schlange.popleft()
        for d in DIRS:
            n = (c[0] + d[0], c[1] + d[1])
            if n in gesehen or n not in felder:
                continue
            a, b = endpunkt(felder[c], n), endpunkt(felder[n], c)
            if a is not None and b is not None and abs(a - b) < 1e-9:
                gesehen.add(n)
                schlange.append(n)
    return gesehen


def welt_zu_feld(karte, x, y):
    ox, oy = karte["grid_origin"]["x"], karte["grid_origin"]["y"]
    hw, hh = karte["tile_size"]["half_width"], karte["tile_size"]["half_height"]
    px, py = (x - ox) / hw, (y - oy) / hh
    plane_x, plane_y = (px + py) / 2.0, (py - px) / 2.0
    r = 2.0 * plane_y / SQ3
    q = plane_x - 0.5 * r
    cx, cz = q, r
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


def hochflaechen(felder):
    gesehen = set()
    comps = []
    for c in sorted(felder):
        if c in gesehen or felder[c].get("height_level", 0) < 1:
            continue
        comp = [c]
        gesehen.add(c)
        schlange = deque([c])
        while schlange:
            x = schlange.popleft()
            for d in DIRS:
                n = (x[0] + d[0], x[1] + d[1])
                if n in felder and n not in gesehen and felder[n].get("height_level", 0) >= 1:
                    gesehen.add(n)
                    comp.append(n)
                    schlange.append(n)
        comps.append(comp)
    comps.sort(key=len, reverse=True)
    return comps


def main(argv):
    trocken = "--trocken" in argv
    karte = lade()
    tiles = karte["tiles"]
    felder = {(t["grid_position"]["x"], t["grid_position"]["y"]): t for t in tiles}
    if not trocken and not os.path.exists(SICHERUNG):
        os.makedirs(os.path.dirname(SICHERUNG), exist_ok=True)
        shutil.copyfile(KARTE, SICHERUNG)
        print("Kopie:", SICHERUNG)
    vorher = {c: dict(f) for c, f in felder.items()}
    pad = tuple(karte["singleplayer_site"]["landing_pads"][0]["grid"])
    erreicht_vorher = erreichbar(vorher, pad)
    comps = hochflaechen(felder)
    umgesetzt = []
    nr3 = None
    for nr, comp in enumerate(comps, start=1):
        stufen_alt = Counter(felder[c].get("height_level", 0) for c in comp)
        if len(comp) in BLEIBEN_GROESSEN or set(stufen_alt) == {1}:
            print("bleibt  Nr %2d %6d Felder %s" % (nr, len(comp), dict(sorted(stufen_alt.items()))))
            continue
        if any(felder[c].get("ramp_direction", -1) >= 0 for c in comp):
            nr3 = (nr, set(comp))
        stufen = {c: massif_terrassen.neue_stufe(felder[c].get("height_level", 0)) for c in comp}
        erg = massif_terrassen.terrassen_schreiben(felder, stufen)
        terr = Counter()
        for t in erg["terrassen"]:
            terr[(t["stufe"], "Kulisse" if t["kulisse"] else ("Sockel" if t["sockel"] else "Terrasse"))] += 1
        umgesetzt.append((nr, comp))
        print("Massiv  Nr %2d %6d Felder %s -> %s" % (nr, len(comp), dict(sorted(stufen_alt.items())), dict(sorted(terr.items()))))
    # Rampen am Aufgang O von Nr. 3 entfallen (auch die Rampenfelder auf Bodenhoehe neben dem Massiv)
    assert nr3 is not None, "Massiv mit Rampen (Nr. 3) nicht gefunden"
    entfernt = 0
    for c, f in felder.items():
        if f.get("ramp_direction", -1) >= 0 and (c in nr3[1] or any((c[0] + d[0], c[1] + d[1]) in nr3[1] for d in DIRS)):
            f["ramp_direction"] = -1
            if f.get("edge_type") == "slope":
                f["edge_type"] = "cliff"
            entfernt += 1
    print("Rampenfelder am Massiv Nr. %d entfernt (soweit nicht ohnehin ueberschrieben): %d" % (nr3[0], entfernt))
    # --- Pruefung
    nachher = felder
    erreicht_nachher = erreichbar(nachher, pad)
    verloren = erreicht_vorher - erreicht_nachher
    neu = erreicht_nachher - erreicht_vorher
    print("erreichbar vorher %d, nachher %d, verloren %d, neu %d" % (len(erreicht_vorher), len(erreicht_nachher), len(verloren), len(neu)))
    assert not neu, "neue erreichbare Felder: %d" % len(neu)
    ausser_nr3 = [c for c in verloren if c not in nr3[1]]
    assert not ausser_nr3, "verlorene Felder ausserhalb Nr. 3: %d, z. B. %s" % (len(ausser_nr3), ausser_nr3[:5])
    boden_vorher = {c for c in erreicht_vorher if vorher[c].get("height_level", 0) == 0}
    assert boden_vorher <= erreicht_nachher, "Boden nicht mehr erreichbar: %d" % len(boden_vorher - erreicht_nachher)
    veraendert = {c for c in felder if felder[c] != vorher[c]}
    punkte = {}
    for name, m in karte["markers"].items():
        punkte["marker " + name] = welt_zu_feld(karte, m["x"], m["y"])
    for name, pfad in karte["patrol_paths"].items():
        for i, p in enumerate(pfad):
            punkte["patrouille %s %d" % (name, i)] = welt_zu_feld(karte, p["x"], p["y"])
    for p in karte["singleplayer_site"].get("landing_pads", []):
        punkte["landepad " + p["id"]] = tuple(p["grid"])
    for name, c in punkte.items():
        assert c in nachher, "%s ausserhalb der Karte %s" % (name, c)
        assert c not in veraendert, "%s liegt auf einem veraenderten Feld %s" % (name, c)
        assert c in erreicht_nachher or c not in erreicht_vorher, "%s nicht mehr erreichbar %s" % (name, c)
    print("Marker/Patrouille/Pads: %d Punkte, keiner auf einem veraenderten Feld, alle vorher Erreichbaren weiter erreichbar" % len(punkte))
    # Gebaeude/Props/Pads aus place_presentation: Mittelpunkte in Welt-Ebene (x, z) -> Feld
    anzahl = 0
    for liste in ("pads", "structures", "props", "ground_services"):
        for eintrag in karte["place_presentation"].get(liste, []):
            if not isinstance(eintrag, dict) or "center" not in eintrag:
                continue
            plane_x, plane_z = eintrag["center"][0], eintrag["center"][1]
            r = 2.0 * plane_z / SQ3
            cell = massif_terrassen_runde(plane_x - 0.5 * r, r)
            assert cell not in veraendert, "%s %s liegt auf einem veraenderten Feld %s" % (liste, eintrag.get("id", eintrag.get("asset", "")), cell)
            anzahl += 1
    print("Pads/Gebaeude/Requisiten der Praesentation geprueft:", anzahl)
    zaehler = Counter()
    for c in veraendert:
        f = felder[c]
        zaehler["begehbar" if f.get("walkable", True) else "gesperrt"] += 1
    print("veraenderte Felder: %d (%s)" % (len(veraendert), dict(zaehler)))
    if trocken:
        print("--trocken: nichts geschrieben")
        return 0
    with open(SICHERUNG, encoding="utf-8") as f:
        vorlage = json.load(f)
    karte2 = dict(karte)
    karte2["tiles"] = tiles
    for k in vorlage:
        if k != "tiles":
            assert vorlage[k] == karte2[k], "Schluessel ausserhalb von tiles veraendert: " + k
    assert [t["grid_position"] for t in tiles] == [t["grid_position"] for t in vorlage["tiles"]], "Feldreihenfolge veraendert"
    with open(KARTE, "w", encoding="utf-8", newline="\n") as f:
        json.dump(karte2, f, ensure_ascii=False, separators=(",", ":"))
        f.write("\n")
    print("geschrieben:", KARTE)
    return 0


def massif_terrassen_runde(qf, rf):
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


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
