"""Recover the approved 2026-12-02 terrain and crop it for the Aschental map.

Run from any folder with the author's lab checkout and numpy, scipy and numba.
Only generated files in the selected output and scratch directories are written.
The native exporter in this folder repacks this mesh using the lab materials.
"""
import argparse
import contextlib
import hashlib
import io
import json
from pathlib import Path
import struct

import numpy as np


AUTHOR_SHA = "a0ba66c2b1e0c495ac952303f6f1cec82108cbdbd4f0f760417fad6c5c8d17b8"
TERRAIN_SHA = "32bf02f848dbebb32247df372af79fbe42e7d08d826b1a0ca6650dfb7e0f660c"
HEIGHT_SHA = "2e0d5f21317357a53fee01312035be6d623b93fd5804db479402fbcac7c1d82d"
PREVIOUS_SHA = "249773ebe97d030f767bf32a5b1d44fd7da8850c4a53a2fb289f7f61d2d01e34"
REFERENCE_PNG_SHA = "4d816a637192814fee17d17662394cca86cfd817701f6a705f0b6b2d24c53cdf"
FABLE_FILES = ("gelaende_pumpstation_umland.glb", "gelaende_pumpstation_bruch.glb")
BOUNDS = (-120.0, -74.0, 260.0, 179.0)
# Bounds follow the outside corners of the first/last registered hex rows,
# not the restricted exact-mesh window. No detail or navigation data added.
APRON_BOUNDS = {
    "north": (-155.0, -153.0, 310.0, 74.55),
    "south": (-155.0, 112.42, 310.0, 40.58),
}
N = 1641
STEP = 0.25
ORIGIN = -205.0
STATION_ANCHOR = (-4.75, -2.869752422706632)
WORLD_UNITS_PER_METRE = 1.1632


def sha(data):
    return hashlib.sha256(data).hexdigest()


def check(data, expected, label):
    actual = sha(data)
    if actual != expected:
        raise ValueError(f"{label} SHA-256 {actual}, expected {expected}")
    return data


def recover(lab):
    script = lab / "Stilbild/Terrainbau.py"
    source = script.read_bytes()
    if sha(source) != AUTHOR_SHA:
        # The 19:32 pigment follow-up changed the southern sand mask. The
        # 19:31 reference used the exact author script before this one block.
        first = source.index(b"\n# At the two southern ends of broken beds")
        after = source.index(b'\nwith (out/"Terrainfelder.bin").open', first)
        source = source[:first] + source[after:]
    check(source, AUTHOR_SHA, script)
    check((lab / "Weitblick/Terrainfelder.bin").read_bytes(), PREVIOUS_SHA, "Weitblick mesh")
    check((lab / "bilder/Stilbild-Zoom2.png").read_bytes(), REFERENCE_PNG_SHA, "approved render")

    mesh, heights = io.BytesIO(), io.BytesIO()
    run = source.decode("utf-8").replace(
        'with (out/"Terrainfelder.bin").open("wb") as fd:', "with keep_open(mesh) as fd:",
    ).replace('h.tofile(out/"Terrainhoehen.bin")', 'heights.write(h.astype("<f4").tobytes())')
    exec(compile(run, str(script), "exec"), {
        "__file__": str(script), "__name__": "approved_terrain_recovery",
        "mesh": mesh, "heights": heights, "keep_open": contextlib.nullcontext,
    })
    return (
        check(mesh.getvalue(), TERRAIN_SHA, "recovered terrain"),
        check(heights.getvalue(), HEIGHT_SHA, "recovered height raster"),
    )


def clip_polygon(poly, component, bound, keep_high):
    result = []
    previous = poly[-1]
    prev_inside = (previous[component] >= bound if keep_high else previous[component] <= bound)
    for vertex in poly:
        inside = (vertex[component] >= bound if keep_high else vertex[component] <= bound)
        if inside != prev_inside:
            t = (bound - previous[component]) / (vertex[component] - previous[component])
            cross = previous + (vertex - previous) * t
            cross[component] = bound
            result.append(cross)
        if inside:
            result.append(vertex)
        previous, prev_inside = vertex, inside
    return result


def crop_mesh(blob, bounds, dst):
    left, top, width, depth = bounds
    right, bottom = left + width, top + depth
    planes = [(0, left, True), (2, top, True), (0, right, False), (2, bottom, False)]
    stream = io.BytesIO(blob)
    stats = []
    with dst.open("wb") as out:
        for index in range(3):
            nverts, nindices = struct.unpack("<II", stream.read(8))
            arrays = [np.frombuffer(stream.read(nverts * n * 4), dtype="<f4").reshape(nverts, n)
                      for n in (3, 3, 4, 2)]
            vertices = np.concatenate(arrays, axis=1)
            faces = np.frombuffer(stream.read(nindices * 4), dtype="<i4").reshape(-1, 3)
            x, z = vertices[:, 0], vertices[:, 2]
            kept_vertices = (x >= left) & (x <= right) & (z >= top) & (z <= bottom)
            inside = np.all(kept_vertices[faces], axis=1)
            fx, fz = x[faces], z[faces]
            overlaps = ((fx.max(axis=1) >= left) & (fx.min(axis=1) <= right)
                        & (fz.max(axis=1) >= top) & (fz.min(axis=1) <= bottom))
            interior = faces[inside]
            ids, indexed = np.unique(interior, return_inverse=True)
            side_vertices, side_fans = [], []
            for face in faces[overlaps & ~inside]:
                poly = list(vertices[face].astype("f8"))
                for component, bound, keep_high in planes:
                    poly = clip_polygon(poly, component, bound, keep_high)
                    if len(poly) < 3:
                        break
                if len(poly) < 3:
                    continue
                start = len(ids) + len(side_vertices)
                side_vertices.extend(poly)
                for k in range(1, len(poly) - 1):
                    triangle = poly[0], poly[k], poly[k + 1]
                    area = np.cross(triangle[1][:3] - triangle[0][:3], triangle[2][:3] - triangle[0][:3])
                    if np.dot(area, area) > 1e-14:
                        side_fans.append((start, start + k, start + k + 1))
            output_vertices = vertices[ids]
            output_faces = indexed.reshape(-1, 3)
            if side_fans:
                output_vertices = np.vstack([output_vertices, np.array(side_vertices, dtype="<f4")])
                output_faces = np.vstack([output_faces, side_fans])
            out.write(struct.pack("<II", len(output_vertices), output_faces.size))
            for a, b in ((0, 3), (3, 6), (6, 10), (10, 12)):
                out.write(output_vertices[:, a:b].astype("<f4", copy=False).tobytes())
            out.write(output_faces.astype("<i4", copy=False).tobytes())
            stats.append({"part": index, "source_triangles": len(faces),
                          "interior_triangles_preserved": len(interior),
                          "triangles": len(output_faces), "vertices": len(output_vertices)})
        if stream.read():
            raise ValueError("Unexpected trailing bytes in archived terrain")
    return stats


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lab", required=True, type=Path)
    parser.add_argument("--scratch", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    args.scratch.mkdir(parents=True, exist_ok=True)
    args.output.mkdir(parents=True, exist_ok=True)
    mesh_data, heights = recover(args.lab.resolve())
    cropped = args.scratch / "aschental_terrain_cropped.bin"
    stats = crop_mesh(mesh_data, BOUNDS, cropped)
    apron = {}
    for edge, bounds in APRON_BOUNDS.items():
        mesh = args.scratch / f"aschental_apron_{edge}.bin"
        apron[edge] = {
            "bounds_xz_m": bounds,
            "surface_parts": crop_mesh(mesh_data, bounds, mesh),
            "crop_mesh_sha256": sha(mesh.read_bytes()),
        }
    (args.output / "heightmap.f32").write_bytes(heights)
    source_dir = args.lab.resolve().parent.parent / "Frontier-Fable-20261202/blender/export"
    facts = {
        "reference": "Stilbild-Zoom2.png",
        "reference_png_sha256": REFERENCE_PNG_SHA,
        "lab_author_script_sha256": AUTHOR_SHA,
        "recovered_mesh_sha256": TERRAIN_SHA,
        "recovered_mesh_bytes": len(mesh_data),
        "recovered_mesh_triangles": sum(part["source_triangles"] for part in stats),
        "recovered_predecessor_mesh_sha256": PREVIOUS_SHA,
        "fable_originals": {name: sha((source_dir / name).read_bytes()) for name in FABLE_FILES},
        "heightmap": {"path": "heightmap.f32", "resolution": [N, N], "origin_m": [ORIGIN, ORIGIN],
                      "spacing_m": STEP, "order": "little-endian float32; z rows, x columns",
                      "sha256": HEIGHT_SHA},
        "crop_xz_m": BOUNDS,
        "crop_mesh_sha256": sha(cropped.read_bytes()),
        "native_surface_parts": stats,
        "apron": {"path": "apron.scn", "navigation": False, "strips": apron},
        "production_anchor_xz": STATION_ANCHOR,
        "world_units_per_lab_metre": WORLD_UNITS_PER_METRE,
        "camera": {"focus_m": [-0.2, 0.3, 2.8], "position_m": [95.27843, 95.13006, 98.27843],
                   "orthographic_size_m": 108.940849304199, "keep_aspect": "height",
                   "resolution": [1920, 1080]},
    }
    (args.output / "provenance.json").write_text(json.dumps(facts, indent=2) + "\n", encoding="utf-8")
    print(f"Prepared {cropped}: {sum(part['triangles'] for part in stats):,} triangles in crop")


if __name__ == "__main__":
    main()
