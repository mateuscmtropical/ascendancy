"""Build Holdfast: art/holdfast/<piece>.gltf, <piece>_far.gltf and plan.json (lamps, smoke, leaves and marks of each
piece, in its own axes). world/holdfast_ground.gd says where the place stands, features/town/holdfast.gd what goes there.

    blender -b --factory-startup -P tools_src/build_holdfast.py [-- piece ...]"""

import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import haven_mesh  # noqa: E402

haven_mesh.OUTPUT_DIR = haven_mesh.PROJECT_DIR / "art" / "holdfast"
haven_mesh.MATERIALS["iron"] = ("M_westfold_forged", "westfold_forged", False, False, True)
haven_mesh.MATERIALS["lantern"] = ("M_road_lantern", "road_lantern", False, False, False)
haven_mesh.MATERIALS["bark"] = ("M_holdfast_bark", "holdfast_bark", False, False, True)
haven_mesh.MATERIALS["crown"] = ("M_holdfast_leaf", "holdfast_leaf", True, False, False)
haven_mesh.MATERIALS["core"] = ("M_holdfast_core", "holdfast_core", False, False, False)

import holdfast_tree  # noqa: E402
import holdfast_village  # noqa: E402
import holdfast_ways  # noqa: E402

PIECES = {**holdfast_tree.PIECES, **holdfast_ways.PIECES, **holdfast_village.PIECES}


def build(name: str) -> tuple:
    started, reports, found = time.time(), [], {}

    for detail in (True, False):
        mesh = haven_mesh.Mesh(name if detail else f"{name}_far", detail, -100.0)
        found = {**(PIECES[name](mesh) or {}), **found}

        if not detail:
            mesh.solids, mesh.grounds = [], []

        reports.append(mesh.finish())

    # The fourth number of a spot (a size, a turn) stays as it is.
    kept = {kind: [[round(float(value), 2) for value in (spot[0], spot[2], -spot[1], *spot[3:])] for spot in spots] for kind, spots in found.items() if len(spots)}

    return reports, kept, time.time() - started


def main() -> None:
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    for name in names or PIECES:
        reports, kept, seconds = build(name)
        path = haven_mesh.OUTPUT_DIR / "plan.json"
        document = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
        document[name] = kept
        path.write_text(json.dumps(dict(sorted(document.items())), separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
        print(f"BUILT {name}: near {reports[0]} far {reports[1]['triangles']} in {seconds:.0f} s", flush=True)


if __name__ == "__main__":
    main()
