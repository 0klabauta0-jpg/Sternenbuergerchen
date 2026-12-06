"""Wrackstation (Weltraum P4): authors layout_wrack.json from the active Polisa production layout.

The wreck is the western third of Polisa at the SAME layout coordinates (origin_plane [0, -70]).
Shop blocked cells, room blockers, corridor walls and assembly transforms therefore stay valid
without any conversion. New are: a broken open walkway (Steg) east of the western access with
missing deck plates, the docked Cutlass wreck, a drifting ring segment and marker anchors for
later enemies and loot (P5). Run before tools/build_wrackstation.py.
"""
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = Path(__file__).resolve().parent
SOURCE = ROOT / "art/polisar_r09_20261114/layout_tripo_clinic.json"

# Everything east of the broken end is gone; the walkway (Steg) ends at the docked wreck.
BROKEN_END_X = -13.5
STEG = [BROKEN_END_X, 21.0, 2.0, 27.4641]
KEEP_DECKS = ["concourse", "supplies", "administration_corridor", "administration", "Versorgungsteg"]
KEEP_PADS = {"polisa_pad_01": "wrack_pad_01", "polisa_pad_02": "wrack_pad_02"}


def inside_x(rect, limit=BROKEN_END_X):
    return (rect[0] + rect[2]) * 0.5 < limit


def main():
    P = json.loads(SOURCE.read_text(encoding="utf-8"))
    decks = []
    for deck in P["decks"]:
        if deck["id"] not in KEEP_DECKS:
            continue
        deck = dict(deck)
        if deck["id"] == "concourse":
            deck["rect"] = [deck["rect"][0], deck["rect"][1], BROKEN_END_X, deck["rect"][3]]
        decks.append(deck)
    decks.append({"id": "wrack_steg", "rect": STEG, "kind": "bridge", "broken": True})
    pads = []
    for pad in P["pads"]:
        if pad["id"] in KEEP_PADS:
            pad = dict(pad, id=KEEP_PADS[pad["id"]], source_id=pad["id"])
            pads.append(pad)
    walls = [w for w in P["walls"] if inside_x(w["rect"])]
    # Missing deck plates: blocked like a technical zone, no deck tile in the visual.
    blocked = [dict(z) for z in P["blocked_zones"] if z["id"] in ("left_inner",)]
    blocked += [
        {"id": "loch_steg_west", "rect": [-9.5, 21.0, -5.6, 24.0], "height": 0, "kind": "missing_plates"},
        {"id": "loch_steg_ost", "rect": [-2.6, 24.6, 2.0, 27.4641], "height": 0, "kind": "missing_plates"},
    ]
    network_cells = []
    for q, r in P["network_blocked_cells"]:
        x = q + r / 2.0
        if x < BROKEN_END_X - 0.6:
            network_cells.append([q, r])
    shops = {"supplies": dict(P["shop_modules"]["supplies"], title="FRACHTRAUM")}
    rooms = [dict(r, title="FRACHTRAUM") for r in P["rooms"] if r["id"] == "supplies"]
    fitout = [f for f in P["fitout"] if inside_x([f["center"][0], 0, f["center"][0], 0])]
    passages = [p for p in P["passages"] if p["id"] in ("pad_access_0", "pad_access_1", "original_shop_supplies", "administration_corridor_entry", "supplies_link")]
    network_modules = [m for m in P["network_modules"] if m["center"][0] < BROKEN_END_X and m["center"][1] > 18 or m["id"] in ("administration_corridor", "Versorgungsteg")]
    markers = {
        "wrack_pad_01": [-34.5, 36.7141],
        "wrack_pad_02": [-20.5, 36.7141],
        "spawn_alpha": [-34.5, 36.7141],
        "ship_return": [-34.5, 36.7141],
        "objective_point": [-26.0, 24.2],
        "spawn_bravo": [-18.0, 24.2],
        "wrack_enemy_01": [-29.0, 9.0],
        "wrack_enemy_02": [-23.0, 13.0],
        "wrack_enemy_03": [-37.0, -30.0],
        "wrack_enemy_04": [-40.5, -26.5],
        "wrack_enemy_05": [-37.0, -6.0],
        "wrack_loot_fracht": [-26.0, 9.0],
        "wrack_loot_spind": [-33.5, -26.0],
        "wrack_loot_datenkern": [-37.0, -35.5],
        "wrack_loot_wrack": [0.5, 22.6],
    }
    marker_types = {"wrack_pad_01": "spawn_alpha", "wrack_pad_02": "spawn_alpha", "spawn_alpha": "spawn_alpha", "ship_return": "ship_return", "objective_point": "objective_point", "spawn_bravo": "spawn_bravo"}
    # Gegnerstarts werden im Szenario über die Kennung angesprochen (spawn_marker_id); der Katalog hat keinen Gegnertyp.
    marker_types.update({k: "custom" for k in markers if k.startswith("wrack_enemy_")})
    marker_types.update({k: "loot_cache" for k in markers if k.startswith("wrack_loot_")})
    marker_names = {"wrack_enemy_01": "Frachtraum West", "wrack_enemy_02": "Frachtraum Ost", "wrack_enemy_03": "Verwaltung Mitte",
                    "wrack_enemy_04": "Verwaltung Ecke", "wrack_enemy_05": "Verwaltungsgang", "wrack_loot_fracht": "Frachtraum durchsuchen",
                    "wrack_loot_spind": "Spind aufbrechen", "wrack_loot_datenkern": "Datenkern bergen", "wrack_loot_wrack": "Wrack durchsuchen"}
    layout = {
        "schema": "wrackstation_layout_v1",
        "revision": "wrackstation_p4_20261206",
        "display_name": "WRACKSTATION",
        "source_layout": "art/polisar_r09_20261114/layout_tripo_clinic.json",
        "source_layout_sha256": __import__("hashlib").sha256(SOURCE.read_bytes()).hexdigest(),
        "origin_plane": P["origin_plane"],
        "grid_size": P["grid_size"],
        "grid_offset_bounds": P["grid_offset_bounds"],
        "space_bounds": P["space_bounds"],
        "map_boundary_local_z": P["map_boundary_local_z"],
        "standard_camera": {"yaw": 24, "pitch": 50, "size": 66, "focus_local": [-22, 6]},
        "station_camera": {"yaw": 12, "pitch": 50, "size": 110, "focus_local": [-20, 4]},
        "sectors": P["sectors"],
        "decks": decks,
        "walls": walls,
        "rooms": rooms,
        "furniture": [],
        "pads": pads,
        "markers": markers,
        "marker_types": marker_types,
        "marker_names": marker_names,
        "reachability_marker": "objective_point",
        "blocked_zones": blocked,
        "technical_modules": [],
        "rear_decoration": [],
        "globe": {"centers": []},
        "pad_aliases": {"W_M1": "wrack_pad_01", "W_M2": "wrack_pad_02"},
        "pad_scale_source": P["pad_scale_source"],
        "engineering": {"broken_ring": {"source_ring_x": P["engineering"]["ring_x"][0], "center": [-58.0, 6.0], "height": -6.5,
                                         "radius": P["engineering"]["ring_radius"] * 0.62, "tilt_degrees": [64.0, 18.0, 27.0]},
                        "wreck": {"file": "res://Assets/curated/wrack_20261129/cutless_wrack_01.glb", "center": [10.5, 24.0], "yaw": 78.0, "length": 17.0}},
        "passages": passages,
        "administration": P["administration"],
        "fitout": fitout,
        "shop_modules": shops,
        "network_modules": network_modules,
        "network_blocked_cells": network_cells,
        "interiors": [{"id": "frachtraum", "title": "FRACHTRAUM", "anchor": [-26.0, 9.5]},
                      {"id": "verwaltung", "title": "VERWALTUNG", "anchor": [-37.0, -30.0]}],
    }
    out = ART / "layout_wrack.json"
    out.write_text(json.dumps(layout, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(f"layout_wrack.json: {len(decks)} decks, {len(pads)} pads, {len(walls)} walls, {len(network_cells)} wall cells")


if __name__ == "__main__":
    main()
