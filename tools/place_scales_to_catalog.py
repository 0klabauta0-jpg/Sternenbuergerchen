"""Kartenskalen der Ortsausstattung in den Katalog ziehen (Restplan Modellgroessen Teil 2, 05.12.2026).

Vertrag docs/dev/model_scale_contract.md: ein Modell hat seine Groesse genau einmal (Katalog), die Karte setzt 1.
Dieser Schritt schreibt in place_presentation einer Karte
  - props[].scale / structures[].model_scale (fertiger Weltfaktor) um in "field_metres": true plus Platzierungsfaktor
    relativ zum Katalogmass (entfaellt bei 1). Weltfaktor danach = Faktor x metres_per_unit x UNITS_PER_METER
    (scripts/terrain/place_model_scale.gd, data/visual/place_model_metres.json); sichtbar gleich.
  - outpost_field_sites.<id>.scale entfernt, wenn er dem Katalog outpost_structure_models.json entspricht.
Werte 1,0 (Rohmodell), Szenen (.tscn) und Faktoren ausserhalb 0,25-2,5 bleiben als Altbestand stehen und werden gemeldet.
Nur der Teilbaum place_presentation wird neu geschrieben; der Rest der Datei bleibt bytegleich. Idempotent.

Aufruf:  python tools/place_scales_to_catalog.py maps/<karte>.json [...]
Die Kartengeneratoren rufen migrate_file() als letzten In-place-Schritt auf.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PLACE_CATALOG = ROOT / "data" / "visual" / "place_model_metres.json"
SHIP_CATALOG = ROOT / "data" / "frontier_ship_visual_catalog.json"
OUTPOST_CATALOG = ROOT / "data" / "visual" / "outpost_structure_models.json"
FIELD_SCALE = ROOT / "scripts" / "terrain" / "field_asset_scale.gd"
FACTOR_RANGE = (0.25, 2.5)


def units_per_meter() -> float:
    """UNITS_PER_METER aus field_asset_scale.gd (keine zweite Zahl im Werkzeug)."""
    text = FIELD_SCALE.read_text(encoding="utf-8")
    legacy = float(re.search(r"const LEGACY_UNITS_PER_METER := ([0-9.]+)", text).group(1))
    factor = float(re.search(r"const FACTOR := ([0-9.]+)", text).group(1))
    return legacy * factor


def metres_table() -> dict:
    table = {}
    for ship in json.loads(SHIP_CATALOG.read_text(encoding="utf-8")).get("ships", {}).values():
        if "model_path" in ship and "metres_per_unit" in ship:
            table[ship["model_path"]] = float(ship["metres_per_unit"])
    for path, entry in json.loads(PLACE_CATALOG.read_text(encoding="utf-8")).get("models", {}).items():
        table[path] = float(entry.get("metres_per_unit", 1.0))
    return table


def outpost_world_scales(upm: float) -> dict:
    result = {}
    for entry in json.loads(OUTPOST_CATALOG.read_text(encoding="utf-8")).get("entries", []):
        for part in [entry] + list(entry.get("extras", [])):
            if "metres_per_unit" in part:
                result[part["id"]] = float(part["metres_per_unit"]) * upm
    return result


def _convert(spec: dict, key: str, path_key: str, upm: float, metres: dict, kept: list) -> bool:
    if spec.get("field_metres") or key not in spec:
        return False
    path = str(spec.get(path_key, ""))
    value = float(spec[key])
    if value == 1.0 or not path.endswith((".glb", ".gltf", ".scn")):
        kept.append((path, value))
        return False
    factor = value / (metres.get(path, 1.0) * upm)
    if not FACTOR_RANGE[0] <= factor <= FACTOR_RANGE[1]:
        kept.append((path, value))
        return False
    spec["field_metres"] = True
    if abs(factor - 1.0) < 1e-4:
        del spec[key]
    else:
        spec[key] = round(factor, 6)
    return True


def migrate_presentation(presentation: dict) -> dict:
    upm = units_per_meter()
    metres = metres_table()
    kept: list = []
    props = sum(_convert(p, "scale", "path", upm, metres, kept) for p in presentation.get("props", []))
    structures = sum(_convert(s, "model_scale", "model", upm, metres, kept) for s in presentation.get("structures", []))
    sites_removed = 0
    catalog_sites = outpost_world_scales(upm)
    sites = presentation.get("outpost_field_sites")
    if isinstance(sites, dict):
        for site_id in list(sites):
            site = sites[site_id]
            if "scale" in site and site_id in catalog_sites and abs(float(site["scale"]) - catalog_sites[site_id]) < 1e-3:
                del site["scale"]
                sites_removed += 1
            if not site:
                del sites[site_id]
        if not sites:
            del presentation["outpost_field_sites"]
    return {"props": props, "structures": structures, "outpost_sites": sites_removed, "kept": kept}


def migrate_file(path: Path) -> dict:
    text = path.read_text(encoding="utf-8")
    key = '"place_presentation":'
    start = text.index(key) + len(key)
    presentation, end = json.JSONDecoder().raw_decode(text, start)
    report = migrate_presentation(presentation)
    updated = text[:start] + json.dumps(presentation, ensure_ascii=False, separators=(",", ":")) + text[end:]
    if updated != text:
        path.write_text(updated, encoding="utf-8", newline="\n")
    return report


def main(args: list) -> None:
    for name in args:
        report = migrate_file(ROOT / name)
        kept = sorted({"%s=%s" % (Path(p).name, v) for p, v in report["kept"]})
        print(name, "props", report["props"], "structures", report["structures"], "outpost_sites", report["outpost_sites"],
              "Altbestand", kept)


if __name__ == "__main__":
    main(sys.argv[1:])
