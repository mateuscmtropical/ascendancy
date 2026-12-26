"""Build what stands beside the roads: art/wayside/<piece>.gltf, <piece>_far.gltf and plan.json (lamps and smoke, in
its own axes). features/road/waysides.gd says what goes with each, world/floors/floor1_waysides.json where.

    blender -b --factory-startup -P tools_src/build_waysides.py [-- piece ...]"""

import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import haven_mesh  # noqa: E402

haven_mesh.OUTPUT_DIR = haven_mesh.PROJECT_DIR / "art" / "wayside"

# the roads' own cloth, iron and lantern glass (build_road.py)
haven_mesh.MATERIALS["cloth"] = ("M_westfold_sack", "westfold_sack", False, False, True)
haven_mesh.MATERIALS["iron"] = ("M_westfold_forged", "westfold_forged", False, False, True)
haven_mesh.MATERIALS["lantern"] = ("M_road_lantern", "road_lantern", False, False, False)

import bridge_works  # noqa: E402
import field_works  # noqa: E402
import roadside_works  # noqa: E402
import stretch_works  # noqa: E402
import wayside_works  # noqa: E402

PIECES = {**wayside_works.PIECES, **roadside_works.PIECES, **field_works.PIECES, **bridge_works.PIECES, **stretch_works.PIECES}


def build(name: str) -> tuple:
    started, reports, found = time.time(), [], {}

    for detail in (True, False):
        mesh = haven_mesh.Mesh(name if detail else f"{name}_far", detail)
        found |= {kind: spots for kind, spots in PIECES[name](mesh).items() if spots}

        if not detail:
            mesh.solids, mesh.grounds = [], []

        reports.append(mesh.finish())

    kept = {kind: [[round(float(value), 2) for value in (spot[0], spot[2], -spot[1])] for spot in spots] for kind, spots in found.items()}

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
