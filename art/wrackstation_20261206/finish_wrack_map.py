"""Wrackstation map finish, run by art/polisar_r09_20261114/build_candidate.py in SB_WRACKSTATION mode.

Receives the tiles and walkable graph from the shared Polisa tile rule (init_globals) and writes the
candidate map, layout_wrack_compiled.json (facts read by the visual and the landing contract) and
offline checks. tools/build_wrackstation.py adopts the candidate as maps/wrackstation.json.
"""
import hashlib
import json
import math
from collections import deque

ART = ROOT / "art/wrackstation_20261206"
D = [(1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)]
polisa = json.loads((ROOT / "maps/polisa_station.json").read_text(encoding="utf-8-sig"))
markers = {}
anchors = {}
for mid, p in L["markers"].items():
    g = nearest(world(p), walk)
    x, z = plane(g)
    markers[mid] = {"x": (x - z) * 64, "y": (x + z) * 32, "marker_type_id": L["marker_types"].get(mid, "objective_point"),
                    "name": L["marker_names"].get(mid, mid), "placement_context": "editor_only", "symbol": "circle"}
    anchors[mid] = {"local_plane": p, "world_plane": [x, z], "grid": g, "snap_distance": math.dist((x, z), world(p))}
camera = L["standard_camera"]
fx, fz = [L["origin_plane"][i] + camera["focus_local"][i] for i in range(2)]
markers["station_camera_focus"] = {"x": (fx - fz) * 64, "y": (fx + fz) * 32, "marker_type_id": "objective_point", "name": "Stationsübersicht",
                                   "placement_context": "editor_only", "symbol": "circle"}
facts_path = "res://art/wrackstation_20261206/layout_wrack_compiled.json"
data = {
    "map_name": "Wrackstation / Trümmergürtel",
    "grid_topology": "hex_axial_v1",
    "grid_size": {"x": L["grid_size"][0], "y": L["grid_size"][1]},
    "grid_origin": polisa["grid_origin"],
    "tile_size": polisa["tile_size"],
    "terrain_visual_theme_id": polisa["terrain_visual_theme_id"],
    "mission_slot_count": 4,
    "markers": markers,
    "tiles": tiles,
    "patrol_paths": {},
    "enemy_team_configs": {},
    "place_presentation": {
        "orbital_station": True,
        "field_craft_scale": True,
        "station_layout_facts": facts_path,
        "initial_camera_size": camera["size"],
        "props": [{"path": "res://scenes/terrain/wrackstation_visual.tscn", "center": L["origin_plane"], "scale": 1.0}],
        "structures": [],
        "pads": [],
        "station_camera_max_size": 360,
        "station_initial_camera": {"focus_marker": "station_camera_focus", "yaw_degrees": camera["yaw"], "pitch_degrees": camera["pitch"], "size": camera["size"]},
        "space_bounds_plane": L["space_bounds"],
    },
    "place_world": {"id": "wrackstation", "kind": "orbital_station", "version": 1, "layout_revision": L["revision"],
                    "space_bounds_plane": L["space_bounds"], "station_origin_plane": L["origin_plane"]},
    "tactical_grid_rules": "hex_tactical_v1",
}
path = OUT / "wrackstation_candidate.json"
path.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")

derived = {k: L[k] for k in ["schema", "revision", "display_name", "source_layout", "source_layout_sha256", "origin_plane", "space_bounds",
                             "standard_camera", "station_camera", "decks", "walls", "rooms", "pads", "blocked_zones", "pad_aliases",
                             "engineering", "passages", "administration", "fitout", "network_modules", "interiors"]}
derived["shop_modules"] = {k: {kk: vv for kk, vv in v.items() if kk not in ("blocked_cells", "atlas")} for k, v in L["shop_modules"].items()}
derived["layout_sha256"] = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
derived["marker_anchors"] = {k: {"world_plane": v["world_plane"], "grid": list(v["grid"])} for k, v in anchors.items()}
(ART / "layout_wrack_compiled.json").write_text(json.dumps(derived, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")

# Offline checks of the authored graph (not live navigation or landing acceptance).
pads = L["pads"]
envelopes = []
for pad in pads:
    er = rect(world(pad["center"]), pad["reserve_envelope"])
    entries = [g for g in allgrids if inside(plane(g), er)]
    envelopes.append({"id": pad["id"], "clear_cells": len(entries), "clear": bool(entries) and all(g in walk for g in entries)})
holes = [z for z in L["blocked_zones"] if z["kind"] == "missing_plates"]
checks = {
    "single_walkable_component": walk == seen,
    "two_cutlass_decks": len(pads) == 2 and all(p["class"] in ("M", "L") for p in pads),
    "cutlass_decks_fit_field_body": all(p["size"][0] >= 12.07834 * .88 + .6 and p["size"][1] >= 16 * .88 + .65 for p in pads),
    "pad_envelopes_clear": all(e["clear"] for e in envelopes),
    "pads_connected": all(nearest(world(p["center"]), walk) in seen for p in pads),
    "markers_reachable": all(tuple(a["grid"]) in seen for a in anchors.values()),
    "markers_snap_close": all(a["snap_distance"] < 2.5 for a in anchors.values()),
    "interiors_reachable": all(nearest(world(r["anchor"]), walk) in seen and math.dist(plane(nearest(world(r["anchor"]), walk)), world(r["anchor"])) < 1.5 for r in L["interiors"]),
    "missing_plates_blocked": len(holes) >= 2 and not any(inside(plane(g), wr(z["rect"])) for z in holes for g in walk),
    "about_a_third_of_polisa": 0.25 <= len(walk) / 3415 <= 0.45,
}
report = {"checks": checks, "tile_count": len(tiles), "walkable": len(walk), "reachable": len(seen), "blocked": len(allgrids - walk),
          "pad_envelopes": envelopes, "marker_anchors": {k: {"grid": list(v["grid"]), "snap_distance": round(v["snap_distance"], 3)} for k, v in anchors.items()},
          "layout_sha256": derived["layout_sha256"], "map_sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
          "scope": "offline authoring graph; not live navigation or landing acceptance"}
(OUT / "offline_checks.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8", newline="\n")
print(json.dumps({k: report[k] for k in ["checks", "tile_count", "walkable", "reachable", "blocked", "pad_envelopes"]}, indent=1))
if not all(checks.values()):
    print(json.dumps(report["marker_anchors"], indent=1))
assert all(checks.values()), "Wrackstation authoring checks failed"
