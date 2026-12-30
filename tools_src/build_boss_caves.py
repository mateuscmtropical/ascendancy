"""Builds the caves of boss_caves.py: art/dungeons/caves/<name>.glb (the skin, with its collision) and <name>_floor.tres
(where creatures walk). Needs numpy, scipy and scikit-image; not Blender.

Usage: python3 tools_src/build_boss_caves.py [mine ...]
"""

import sys
from pathlib import Path

from boss_caves import CAVES
from cave_mesh import Cave, floor_map, mounts, split, write_floor, write_glb

OUTPUT_DIR = Path(__file__).resolve().parent.parent / "art" / "dungeons" / "caves"
PIECE_SIZE = 26.0

if __name__ == "__main__":
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    for name in sys.argv[1:] or CAVES:
        cave = Cave(CAVES[name], CAVES[name]["seed"])
        skin = cave.skin()
        pieces = split(skin, PIECE_SIZE)
        write_glb(str(OUTPUT_DIR / f"{name}.glb"), pieces)
        write_floor(str(OUTPUT_DIR / f"{name}_floor.tres"), floor_map(cave), mounts(cave))
        size = (OUTPUT_DIR / f"{name}.glb").stat().st_size // 1024
        print(f"BUILT {name} {len(skin[3])} triangles, {len(pieces)} pieces, {size} KB")
