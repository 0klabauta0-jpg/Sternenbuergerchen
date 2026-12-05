"""Formt die Stationskarten vom axialen Parallelogramm auf versetzte Zeilen (odd-r) um.

Task KARTE_STATIONEN_RECHTECK_2026_12_05. Die Generatoren generate_station_outpost_*.gd erzeugen die heutigen
Karten nicht mehr (spaetere Migrationen fuer Lagerachsen, Ensembles, Natur, Pads, Gebaeude). Deshalb wird
umgeformt: Bestandsfelder bleiben bytegleich, neue Randfelder bekommen die Bodenregel des 64er-Generators auf
Hoehe 0 (alle Nahtfelder sind heute Natur auf Hoehe 0).

64x64:   col_min 16 (mittlere Zeile behaelt ihren Bereich), 64 Spalten.
192x192: col_min 16, 242 Spalten. Der Inhalt reicht in der Ebene von x 19 bis 254; 192 Spalten wuerden die
         Stationen 0_0 und 2_2 anschneiden. Alle axialen Koordinaten bleiben gleich.

Einmal ausfuehren; ein zweiter Aufruf erkennt das Layout und tut nichts.
"""
from pathlib import Path
import importlib.util
import json

ROOT = Path(__file__).resolve().parents[2]

_spec = importlib.util.spec_from_file_location("reshape_rows_lib", ROOT / "scripts/tools/reshape_homebase_offset_rows.py")
ROWS = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(ROWS)

MAPS = {
    "station_outpost_64x64": {"col_min": 16, "cols": 64},
    "station_outpost_192x192": {"col_min": 16, "cols": 242},
}
ROW_MIN = 0

GROUND = {"blocks_los": False, "cover_value": 0, "edge_type": "none", "height_level": 0, "object_height": 0,
          "surface_type": "ground", "type_id": "ground_flat", "walkable": True}
# Feldwerte wie die bestehenden blockierenden Naturobjekte der Stationskarten.
TREE = {"blocks_los": True, "cover_value": 65, "object_height": 3, "walkable": False}
ROCK = {"blocks_los": True, "cover_value": 55, "object_height": 2, "walkable": False}


def fill_tile(q, r):
    """Bodenregel aus generate_station_outpost_64x64.gd (_paint_base_terrain, _place_cover_and_nature) auf Hoehe 0."""
    tile = dict(GROUND)
    tile["grid_position"] = {"x": q, "y": r}
    if (q * 13 + r * 17) % 31 == 0:
        tile["type_id"] = "nature_ground_grass_patch"
    selector = (q * 29 + r * 37) % 67
    if selector in (0, 1):
        tile.update(TREE if selector == 0 else ROCK)
        tile["object_type_id"] = "nature_tree_blocker" if selector == 0 else "nature_rock_cover"
        tile["object_rotation_degrees"] = float((q * 90 + r * 45) % 360)
    return dict(sorted(tile.items()))


def save_godot_json(path, data):
    # Godot-Format der Karten: Tab-Einrueckung, Schlusszeilenumbruch (Rundlauf der Altdatei ist bytegleich).
    Path(path).write_text(json.dumps(data, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")


def reshape(name):
    path = ROOT / "maps" / (name + ".json")
    data = json.loads(path.read_text(encoding="utf-8"))
    if ROWS.is_offset_layout(data):
        print(name, "bereits versetzte Zeilen")
        return
    spec = MAPS[name]
    rows = int(data["grid_size"]["y"])
    tiles, stats = ROWS.reshape_rows(data["tiles"], spec["col_min"], ROW_MIN, spec["cols"], rows, fill_tile)
    # Reihenfolge der Altdatei (nach q, dann r) beibehalten, damit der Diff nur Zu- und Abgaenge zeigt.
    data["tiles"] = sorted(tiles, key=ROWS.tile_key)
    ROWS.mark_offset_layout(data, spec["col_min"], ROW_MIN, spec["cols"], rows)
    data["place_world"]["reshape"] = "KARTE_STATIONEN_RECHTECK_2026_12_05: Parallelogramm -> versetzte Zeilen, Bestandsfelder unveraendert"
    save_godot_json(path, data)
    print(name, stats)


if __name__ == "__main__":
    for map_name in MAPS:
        reshape(map_name)
