"""Build the goods of the roads: art/road/<piece>.gltf (road_goods.py draws them, features/road uses them).

    blender -b --factory-startup -P tools_src/build_road.py [-- piece ...]"""

import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import haven_mesh  # noqa: E402

haven_mesh.OUTPUT_DIR = haven_mesh.PROJECT_DIR / "art" / "road"
# sackcloth and small ironwork with their own weave and rust (bake_westfold_looks.py)
haven_mesh.MATERIALS["cloth"] = ("M_westfold_sack", "westfold_sack", False, False, True)
haven_mesh.MATERIALS["iron"] = ("M_westfold_forged", "westfold_forged", False, False, True)
# deep amber: the village lantern_glass burns white this close to the eye
haven_mesh.MATERIALS["lantern"] = ("M_road_lantern", "road_lantern", False, False, False)

import road_goods  # noqa: E402


def main() -> None:
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    for name in names or road_goods.PIECES:
        started = time.time()
        mesh = haven_mesh.Mesh(name, True, -100.0 if name in road_goods.HUNG else 0.0)
        road_goods.PIECES[name](mesh)
        print(f"BUILT {name}: {mesh.finish()} in {time.time() - started:.1f} s", flush=True)


if __name__ == "__main__":
    main()
