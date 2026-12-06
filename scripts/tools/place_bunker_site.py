"""Bunker P1 (06.12.2026): schneidet einen Klippenbunker in eine Einsatzkarte. Entwurf: docs/dev/bunker_entwurf.md.

Die Karte kennt je Feld nur eine Hoehe. Darum werden die Bunkerfelder (innen, Wand, Tuer) aus dem Plateau auf die Stufe des
Vorplatzes geschnitten (Wandfelder behalten ihre Hoehe) und in der Karte gesperrt ("bunker_solid"); gebaeude_innenraum.gd oeffnet den Innenraum zur Laufzeit
(wie bei Lager und Home-Pod). Ein Ring Plateaufelder um den Bunker wird als Deckrand gesperrt ("bunker_deck_rim"), damit
niemand neben oder auf der ausblendbaren Felsdecke steht. Dazu kommt das Bunkermodell als Requisit (Szene in Metern, field_metres).

Die Felder rechnet cells() genau wie scripts/terrain/gebaeude_innenraum.gd (klassischer Modus, Feldmitte im gedrehten
Rechteck); bunker_klippe_verifier.gd vergleicht beides. Das Werkzeug verweigert eine unerwartete Ausgangslage und ist
nicht doppelt anwendbar. Aufruf aus dem Projektstamm:
    python -I scripts/tools/place_bunker_site.py maps/windbruch_outpost.json
"""
import json
import math
import re
import sys
from pathlib import Path

S3 = math.sqrt(3.0)
DIRS = [(1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)]
CONFIG = Path("data/visual/gebaeude_innenraum.json")
MODEL = "res://scenes/terrain/bunker/bunker_klippe_v1.tscn"
HEIGHT_STEP_KEY = "regional_height_step"
FIELD_SCALE = Path("scripts/terrain/field_asset_scale.gd")

# Je Karte genau eine Stelle: Tuerfeld in der Klippe und Vorplatzfeld davor (Klippensuche im Entwurf, Abschnitt 4).
SITES = {
    "windbruch_outpost": {"id": "bunker_01", "door": (61, 21), "apron": (60, 22), "apron_level": 0, "deck_level": 4,
        # Altes Kulissenmodell (Feldausstattung, place_field_fixtures.py): zwei Bunkertueren rund 9 Felder auseinander
        # verwirren (Dirigent, 06.12.2026). Requisit raus, seine Sperrfelder frei wie clear() der Feldausstattung.
        # Masse in Modellmetern (Godot x/z, gemessen in Blender), Rand 0,39 wie place_body().
        "remove_props": [{"path": "res://Assets/curated/windbruch_kit_20261114/wb_bunker_entrance.glb",
                          "limits_m": (-1.45, 1.45, -1.15, 1.464), "margin": 0.39, "cover": 75}]},
}


def units_per_meter():
    """Weltfaktor eines Meter-Requisits (field_metres): LEGACY_UNITS_PER_METER x FACTOR aus field_asset_scale.gd."""
    text = FIELD_SCALE.read_text(encoding="utf-8")
    legacy = float(re.search(r"const LEGACY_UNITS_PER_METER := ([0-9.]+)", text).group(1))
    factor = float(re.search(r"const FACTOR := ([0-9.]+)", text).group(1))
    return legacy * factor


def plane(g):
    return (g[0] + 0.5 * g[1], 0.5 * S3 * g[1])


def entry():
    for item in json.loads(CONFIG.read_text(encoding="utf-8"))["entries"]:
        if item.get("model") == MODEL:
            return item
    raise ValueError("kein Eintrag fuer " + MODEL + " in " + str(CONFIG))


def placement(site):
    door, apron = plane(site["door"]), plane(site["apron"])
    n = (apron[0] - door[0], apron[1] - door[1])
    length = math.hypot(*n)
    n = (n[0] / length, n[1] / length)
    # Vorderkante des Grundrisses knapp vor der Mitte des Klippenfeldes: das Klippenfeld wird Tuer, der Vorplatz bleibt frei.
    center = (round(door[0] + n[0] * 0.1, 4), round(door[1] + n[1] * 0.1, 4))
    return center, round(math.degrees(math.atan2(n[0], n[1])), 4)


def cells(item, center, rotation_deg, wall_inset, wall_outset, scale):
    """Spiegel von gebaeude_innenraum.cells() (klassischer Modus), Grundriss in Metern x Weltfaktor scale."""
    a = math.radians(rotation_deg)
    x0, x1, z0, z1 = (v * scale for v in item["footprint_local_m"])

    def to_local(p):
        d = (p[0] - center[0], p[1] - center[1])
        return (d[0] * math.cos(a) - d[1] * math.sin(a), d[0] * math.sin(a) + d[1] * math.cos(a))

    def to_plane(local):
        return (center[0] + local[0] * math.cos(a) + local[1] * math.sin(a), center[1] - local[0] * math.sin(a) + local[1] * math.cos(a))

    def inside(local, grow):
        return x0 - grow <= local[0] < x1 + grow and z0 - grow <= local[1] < z1 + grow

    def axial(p):
        r = 2.0 * p[1] / S3
        q = p[0] - 0.5 * r
        y = -q - r
        rq, ry, rr = round(q), round(y), round(r)
        dq, dy, dr = abs(rq - q), abs(ry - y), abs(rr - r)
        if dq > dy and dq > dr:
            rq = -ry - rr
        elif dy > dr:
            ry = -rq - rr
        else:
            rr = -rq - ry
        return (rq, rr)

    anchor = axial(center)
    inner, wall = [], []
    for q in range(anchor[0] - 12, anchor[0] + 13):
        for r in range(anchor[1] - 12, anchor[1] + 13):
            local = to_local(plane((q, r)))
            if inside(local, -wall_inset):
                inner.append((q, r))
            elif inside(local, wall_outset):
                wall.append((q, r))
    door_local = [v * scale for v in item["door_local_m"]]
    normal_local = item["door_normal_local"]
    dp = to_plane(door_local)
    tip = to_plane((door_local[0] + normal_local[0], door_local[1] + normal_local[1]))
    dn = (tip[0] - dp[0], tip[1] - dp[1])
    length = math.hypot(*dn)
    dn = (dn[0] / length, dn[1] / length)
    door = []
    step = -12
    while step <= 9:
        t = step / 10.0
        g = axial((dp[0] + dn[0] * t, dp[1] + dn[1] * t))
        if g in wall and g not in door:
            door.append(g)
        step += 1
    wall = [g for g in wall if g not in door]
    return sorted(inner), sorted(wall), door


def remove_set_pieces(data, tiles, site, scale):
    """Entfernt Kulissenrequisiten der Stelle und gibt genau ihre Sperrfelder frei (Pruefung: alle gesperrt, Deckung passt)."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from place_field_scale_regional_assets import grid_cells, SOLID
    props = data["place_presentation"]["props"]
    freed = []
    for item in site.get("remove_props", []):
        matches = [p for p in props if p.get("path") == item["path"]]
        if len(matches) != 1:
            raise ValueError("Kulissenrequisit %s nicht genau einmal (%d)" % (item["path"], len(matches)))
        spec = matches[0]
        x0, x1, z0, z1 = (v * scale for v in item["limits_m"])
        cells = grid_cells(spec["center"], (x0, x1, z0, z1), math.radians(spec.get("rotation_degrees", 0)), item["margin"])
        for g in sorted(cells):
            t = tiles.get(g)
            if t is None or t.get("object_type_id") != SOLID or t.get("cover_value") != item["cover"]:
                raise ValueError("Feld %s gehoert nicht zum Kulissenrequisit: %s" % (str(g), str(t)))
            t.pop("object_type_id", None)
            t.update(walkable=True, blocks_los=False, object_height=0, cover_value=0)
        props.remove(spec)
        freed += sorted(cells)
    return freed


def main(map_path):
    path = Path(map_path)
    data = json.loads(path.read_bytes())
    site = SITES.get(data.get("map_name"))
    if site is None:
        raise ValueError("keine Bunkerstelle fuer " + str(data.get("map_name")))
    props = data["place_presentation"]["props"]
    if any(p.get("bunker_site_id") == site["id"] for p in props):
        raise ValueError("Bunker %s ist schon eingetragen" % site["id"])
    config = json.loads(CONFIG.read_text(encoding="utf-8"))
    item = entry()
    center, rotation = placement(site)
    scale = units_per_meter()
    inner, wall, door = cells(item, center, rotation, float(config["wall_inset"]), float(config["wall_outset"]), scale)
    if site["door"] not in door or not inner:
        raise ValueError("Tuerfeld %s nicht getroffen (%s)" % (str(site["door"]), str(door)))
    tiles = {(t["grid_position"]["x"], t["grid_position"]["y"]): t for t in data["tiles"]}
    freed = remove_set_pieces(data, tiles, site, scale)
    carved = set(inner) | set(wall) | set(door)
    apron = tiles[site["apron"]]
    if apron.get("height_level", 0) != site["apron_level"] or not apron.get("walkable", True) or carved & {site["apron"]}:
        raise ValueError("Vorplatz nicht frei auf Stufe %d" % site["apron_level"])
    for g in carved:
        t = tiles.get(g)
        if t is None or t.get("object_type_id") or t.get("ramp_direction", -1) != -1 or t.get("surface_type") == "water":
            raise ValueError("Bunkerfeld %s nicht frei: %s" % (str(g), str(t)))
        if t.get("height_level", 0) not in (site["apron_level"], site["deck_level"]):
            raise ValueError("Bunkerfeld %s auf unerwarteter Stufe %s" % (str(g), str(t.get("height_level"))))
    for g in inner + door:
        if tiles[g].get("height_level", 0) != site["deck_level"]:
            raise ValueError("Innen-/Tuerfeld %s liegt nicht im Plateau" % str(g))
    rim = sorted({(g[0] + d[0], g[1] + d[1]) for g in carved for d in DIRS} - carved)
    rim = [g for g in rim if g in tiles and tiles[g].get("height_level", 0) > site["apron_level"]]
    for g in rim:
        t = tiles[g]
        if t.get("height_level", 0) != site["deck_level"] or t.get("object_type_id") or t.get("ramp_direction", -1) != -1:
            raise ValueError("Deckrandfeld %s nicht freies Plateau: %s" % (str(g), str(t)))
    # Nur Innen- und Tuerfelder kommen auf Vorplatzstufe. Die Wandfelder behalten ihre Hoehe (meist das Plateau): so sperren
    # sie auch die Sicht einer Figur auf dem Plateau in den Bunker (los_system: Feldhoehe + object_height >= Beobachterhoehe).
    for g in carved:
        tiles[g].update(walkable=False, blocks_los=True, cover_value=0, object_height=3, object_type_id="bunker_solid")
    for g in inner + door:
        tiles[g]["height_level"] = site["apron_level"]
    # Wandfelder auf dem Vorplatz (Fassadenfluegel neben der Tuer) auf Deckstufe: im Bild steht dort die volle Fassade,
    # sonst saehe eine Figur auf dem Plateau ueber die niedrige Wand (Stufe 0 + object_height 3) in den Raum.
    for g in wall:
        if tiles[g]["height_level"] == site["apron_level"]:
            tiles[g]["height_level"] = site["deck_level"]
    for g in rim:
        tiles[g].update(walkable=False, object_type_id="bunker_deck_rim")
    step = float(data.get(HEIGHT_STEP_KEY, 0.5))
    props.append({"asset": "bunker_klippe", "bunker_site_id": site["id"], "path": MODEL, "center": [center[0], center[1]],
        "rotation_degrees": rotation, "elevation": round(site["apron_level"] * step, 4), "field_metres": True})
    path.write_bytes((json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8"))
    print("Bunker %s: innen %d, Wand %d, Tuer %s, Deckrand %d, Mitte %s, Drehung %s, Kulisse frei %d" % (site["id"], len(inner), len(wall), str(door), len(rim), str(center), str(rotation), len(freed)))


if __name__ == "__main__":
    main(sys.argv[1])
