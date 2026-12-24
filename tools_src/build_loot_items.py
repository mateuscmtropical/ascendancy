"""Items the hero carries in the bag: what the beasts leave, food, remedies and the timber of the wild. The bag draws each one on
a card (features/inventory/item_icons.gd) from the front, a little from above and from its left.

Each model is about 0.3 m at its longest, centred on the origin, and comes out as art/items/<name>.glb with its textures and
material (prop_forge.py). The makers live in loot_food.py, loot_flasks.py, loot_hides.py and loot_finds.py.

Usage:
  blender -b --factory-startup --python-exit-code 1 -P tools_src/build_loot_items.py [-- item item ...]
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from loot_flasks import FLASKS  # noqa: E402
from loot_food import FOOD  # noqa: E402
from prop_forge import run  # noqa: E402

if __name__ == "__main__":
    run({**FOOD, **FLASKS})
