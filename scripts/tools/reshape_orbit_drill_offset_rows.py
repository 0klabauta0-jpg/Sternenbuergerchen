"""Stellt distress_orbit und fireteam_command_drill_24x24 auf versetzte Hex-Zeilen (odd-r) um.

Task KARTE_ORBIT_DRILL_RECHTECK_2026_12_05. Nutzt den kartenunabhaengigen Zeilenversatz aus
reshape_homebase_offset_rows.py (keine Kopie). Beide Karten sind 24 x 24 mit q 0..23 je Zeile;
col_min = middle_row_col_min(0, 0, 24) = 6, die Zeile r = 12 behaelt ihren q-Bereich.
Im abgeschnittenen Dreieck liegt bei beiden Karten nur leerer Boden; die neuen Randfelder
bekommen denselben Grundboden (ground_flat, begehbar, Hoehe 0), den beide Generatoren als Basis legen.
Einmal ausfuehren; ein zweiter Aufruf erkennt das Layout und tut nichts.
"""
from pathlib import Path
import copy
import importlib.util
import json

ROOT = Path(__file__).resolve().parents[2]

_spec = importlib.util.spec_from_file_location("offset_rows", ROOT / "scripts/tools/reshape_homebase_offset_rows.py")
offset_rows = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(offset_rows)

ROW_MIN, ROWS, COLS = 0, 24, 24
COL_MIN = offset_rows.middle_row_col_min(0, ROW_MIN, ROWS)  # 6
PLAIN = {"type_id": "ground_flat", "walkable": True, "blocks_los": False, "cover_value": 0, "height_level": 0,
         "object_height": 0, "surface_type": "ground", "edge_type": "none"}
REASON = "KARTE_ORBIT_DRILL_RECHTECK_2026_12_05: Parallelogramm -> versetzte Zeilen, Bestandsfelder unveraendert"


def plain_fill(template_keys):
    def fill(q, r):
        tile = {"grid_position": {"x": q, "y": r}}
        tile.update(copy.deepcopy(PLAIN))
        return {key: tile[key] for key in template_keys} if template_keys else tile
    return fill


def reshape(name, indent):
    path = ROOT / "maps" / (name + ".json")
    data = offset_rows.load_json(path)
    if offset_rows.is_offset_layout(data):
        print(name, "bereits versetzte Zeilen")
        return
    template_keys = list(data["tiles"][0].keys())  # Schluesselreihenfolge der Datei beibehalten
    tiles, stats = offset_rows.reshape_rows(data["tiles"], COL_MIN, ROW_MIN, COLS, ROWS, plain_fill(template_keys))
    data["tiles"] = tiles
    offset_rows.mark_offset_layout(data, COL_MIN, ROW_MIN, COLS, ROWS)
    data["place_world"]["reshape"] = REASON
    if indent:
        path.write_text(json.dumps(data, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8", newline="\n")
    else:
        offset_rows.save_json(path, data)
    print(name, stats)


def main():
    reshape("distress_orbit", False)
    reshape("fireteam_command_drill_24x24", True)


if __name__ == "__main__":
    main()
