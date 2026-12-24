"""Build Westfold: art/westfold/<piece>.gltf, <piece>_far.gltf and plan.json (lamps and chimneys of each piece, in its own
axes). Every piece has its origin on the ground, front toward -y; world/westfold_site.gd says where each one stands.

    blender -b --factory-startup -P tools_src/build_westfold.py [-- piece ...]"""

import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import haven_mesh  # noqa: E402

haven_mesh.OUTPUT_DIR = haven_mesh.PROJECT_DIR / "art" / "westfold"
# here cloth and small ironwork have their own weave and rust (bake_westfold_looks.py)
haven_mesh.MATERIALS["cloth"] = ("M_westfold_sack", "westfold_sack", False, False, True)
haven_mesh.MATERIALS["iron"] = ("M_westfold_forged", "westfold_forged", False, False, True)

import haven_homes as homes  # noqa: E402
import westfold_farm as farm  # noqa: E402
import westfold_link as link  # noqa: E402
import westfold_mill as mill  # noqa: E402
import westfold_mite as mite  # noqa: E402

PIECES = {
    "link": link.link,
    "link_stair": link.stair,
    "shard": link.shard,
    "mill": mill.mill,
    "sails": mill.sails,
    "basket": mill.basket,
    "cottage": farm.cottage,
    "barn": farm.barn,
    "rick": farm.rick,
    "granary": farm.granary,
    "fence": farm.fence,
    "crow_post": farm.crow_post,
    "threshing_floor": farm.threshing_floor,
    "cart": lambda mesh: homes.hay_cart(mesh) or {},
    "mite_head": mite.head,
    "mite_plate": mite.plate,
    "mite_tail": mite.tail,
    "lamp": lambda mesh: {"lamps": [homes.lamp_post(mesh, 0.0, 0.0, 0.0, -90.0)]},
}
HUNG = ("sails", "basket", "mite_head", "mite_plate", "mite_tail")  # no ground under them: no dirt at the foot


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
    path = haven_mesh.OUTPUT_DIR / "plan.json"
    document = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}

    for name in names or PIECES:
        reports, document[name], seconds = build(name)
        print(f"BUILT {name}: near {reports[0]} far {reports[1]['triangles']} in {seconds:.0f} s", flush=True)

    path.write_text(json.dumps(document, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
