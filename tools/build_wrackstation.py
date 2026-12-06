"""Rebuild maps/wrackstation.json (Weltraum P4) with the Polisa tile rule; see art/wrackstation_20261206/."""
from pathlib import Path
import os
import runpy
import shutil

ROOT = Path(__file__).resolve().parents[1]


def main():
    runpy.run_path(str(ROOT / "art/wrackstation_20261206/author_wrack_layout.py"), run_name="__main__")
    os.environ["SB_WRACKSTATION"] = "1"
    try:
        runpy.run_path(str(ROOT / "art/polisar_r09_20261114/build_candidate.py"), run_name="__main__")
    except SystemExit as stop:
        if stop.code not in (0, None):
            raise
    finally:
        os.environ.pop("SB_WRACKSTATION", None)
    runpy.run_path(str(ROOT / "art/wrackstation_20261206/build_wrack_assembly.py"), run_name="__main__")
    candidate = ROOT / "output/native_glut_maps/wrackstation_20261206/wrackstation_candidate.json"
    shutil.copyfile(candidate, ROOT / "maps/wrackstation.json")


if __name__ == "__main__":
    main()
