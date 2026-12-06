"""Goblin of floor 1: `art/creatures/goblin/goblin.glb` from the raw Tripo model. See `creature_pipeline.py`."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import creature_pipeline as pipeline  # noqa: E402

CONFIG = {
    "species": "goblin",
}

if __name__ == "__main__":
    pipeline.build(CONFIG)
