"""Build the villages of the great slimes: art/almostead/<piece>.gltf, <piece>_far.gltf and plan.json (glows, in the axes
of each piece). features/wilds/almostead.gd says where each stands.

    blender -b --factory-startup -P tools_src/build_almosteads.py [-- piece ...]"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import haven_mesh  # noqa: E402

haven_mesh.OUTPUT_DIR = haven_mesh.PROJECT_DIR / "art" / "almostead"
haven_mesh.MATERIALS["cloth"] = ("M_westfold_sack", "westfold_sack", False, False, True)
haven_mesh.MATERIALS["iron"] = ("M_westfold_forged", "westfold_forged", False, False, True)
haven_mesh.MATERIALS["gel"] = ("M_almostead_gel", "almostead_gel", False, False, False)
haven_mesh.GLOWING = (*haven_mesh.GLOWING, "gel")

import almostead_works  # noqa: E402
import build_waysides  # noqa: E402

# build_waysides points the output at its own folder when it loads
haven_mesh.OUTPUT_DIR = haven_mesh.PROJECT_DIR / "art" / "almostead"
haven_mesh.MATERIALS["lantern"] = ("M_road_lantern", "road_lantern", False, False, False)
build_waysides.PIECES = almostead_works.PIECES

if __name__ == "__main__":
    build_waysides.main()
