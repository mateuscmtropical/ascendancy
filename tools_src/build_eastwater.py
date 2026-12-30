"""Build Eastwater: art/eastwater/<piece>.gltf and <piece>_far.gltf, houses and landmarks no other place has.
world/wilds_water_parts.gd lists the houses; features/town/eastwater_well.gd puts the well house in the square.

    blender -b --factory-startup -P tools_src/build_eastwater.py [-- piece ...]"""

import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import haven_mesh  # noqa: E402

haven_mesh.OUTPUT_DIR = haven_mesh.PROJECT_DIR / "art" / "eastwater"

import eastwater_homes  # noqa: E402
import eastwater_works  # noqa: E402

PIECES = {**eastwater_homes.PIECES, **eastwater_works.PIECES}


def main() -> None:
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    for name in names or PIECES:
        started, reports = time.time(), []

        for detail in (True, False):
            mesh = haven_mesh.Mesh(name if detail else f"{name}_far", detail)
            PIECES[name](mesh)

            if not detail:
                mesh.solids, mesh.grounds = [], []

            reports.append(mesh.finish())

        print(f"BUILT {name}: near {reports[0]} far {reports[1]['triangles']} in {time.time() - started:.0f} s", flush=True)


if __name__ == "__main__":
    main()
