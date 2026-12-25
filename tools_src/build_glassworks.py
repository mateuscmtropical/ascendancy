"""Build what is Glasshaven's own on its square: art/glassworks/<piece>.gltf, <piece>_far.gltf and plan.json (lamps,
smoke, benches of each piece, in its own axes). features/town/glassworks.gd puts them in the city.

    blender -b --factory-startup -P tools_src/build_glassworks.py [-- piece ...]"""

import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import haven_mesh  # noqa: E402

haven_mesh.OUTPUT_DIR = haven_mesh.PROJECT_DIR / "art" / "glassworks"

import glassworks_cone  # noqa: E402
import glassworks_square  # noqa: E402

PIECES = {**glassworks_cone.PIECES, **glassworks_square.PIECES}
JOINED = ("wall_tower", "city_gate")  # one draw for all its copies


def build(name: str) -> tuple:
    started, reports, found = time.time(), [], {}

    for detail in (True,) if name in JOINED else (True, False):
        mesh = haven_mesh.Mesh(name if detail else f"{name}_far", detail, 0.0, name in JOINED)
        found = {**(PIECES[name](mesh) or {}), **found}

        if not detail:
            mesh.solids, mesh.grounds = [], []

        reports.append(mesh.finish())

    kept = {kind: [[round(float(value), 2) for value in (spot[0], spot[2], -spot[1])] for spot in spots] for kind, spots in found.items() if len(spots)}

    return reports, kept, time.time() - started


def main() -> None:
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    for name in names or PIECES:
        reports, kept, seconds = build(name)
        path = haven_mesh.OUTPUT_DIR / "plan.json"
        document = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
        document[name] = kept
        path.write_text(json.dumps(dict(sorted(document.items())), separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
        print(f"BUILT {name}: near {reports[0]} far {reports[-1]['triangles']} in {seconds:.0f} s", flush=True)


if __name__ == "__main__":
    main()
