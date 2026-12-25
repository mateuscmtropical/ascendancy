"""Build the small secrets of the floor: art/secrets/<piece>.gltf and <piece>_far.gltf (secret_stones.py draws them).

    blender -b --factory-startup -P tools_src/build_secrets.py [-- piece ...]"""

import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import haven_mesh  # noqa: E402

haven_mesh.OUTPUT_DIR = haven_mesh.PROJECT_DIR / "art" / "secrets"

import secret_stones  # noqa: E402


def main() -> None:
    for name in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else secret_stones.PIECES:
        started, reports = time.time(), []

        for detail in (True, False):
            mesh = haven_mesh.Mesh(name if detail else f"{name}_far", detail, -100.0)
            secret_stones.PIECES[name](mesh)

            if not detail:
                mesh.solids, mesh.grounds = [], []

            reports.append(mesh.finish())

        print(f"BUILT {name}: near {reports[0]} far {reports[1]['triangles']} in {time.time() - started:.0f} s", flush=True)


if __name__ == "__main__":
    main()
