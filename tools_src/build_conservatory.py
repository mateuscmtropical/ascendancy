"""Build the Great Glasshouse of Glasshaven: art/conservatory/<piece>.gltf, <piece>_far.gltf and plan.json (lamps and
plants of each piece, in its own axes). features/town/great_glasshouse.gd puts them in the city.

    blender -b --factory-startup -P tools_src/build_conservatory.py [-- piece ...]"""

import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import haven_mesh  # noqa: E402

haven_mesh.OUTPUT_DIR = haven_mesh.PROJECT_DIR / "art" / "conservatory"
haven_mesh.MATERIALS["pane"] = ("M_haven_pane", "haven_pane", True, False, False)
haven_mesh.GLOWING = (*haven_mesh.GLOWING, "pane")

import conservatory_garden  # noqa: E402
import conservatory_hall  # noqa: E402
import conservatory_tower  # noqa: E402

PIECES = {**conservatory_hall.PIECES, **conservatory_garden.PIECES, **conservatory_tower.PIECES}
HUNG = ("clock_hour", "clock_minute")  # no ground under them: no dirt at the foot


def build(name: str) -> tuple:
    started, reports, found = time.time(), [], {}

    for detail in (True, False):
        mesh = haven_mesh.Mesh(name if detail else f"{name}_far", detail, -100.0 if name in HUNG else 0.0)
        found = PIECES[name](mesh) or found

        if not detail:
            mesh.solids, mesh.grounds = [], []

        reports.append(mesh.finish())

    kept = {kind: [[round(float(value), 2) for value in (spot[0], spot[2], -spot[1])] for spot in spots] for kind, spots in found.items() if spots}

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
