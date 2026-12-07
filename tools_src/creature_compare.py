"""Two built creatures side by side for the owner to choose: the one in the game above, the proposal below.

    blender -b --factory-startup -P tools_src/creature_compare.py -- wolf wolf_grey

Writes `docs/review/creatures/<current>/proposta_vs_atual.jpg` (left, front, three quarters, back; 50 cm ruler
on the straight views), both at the same scale.
"""

import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import creature_pipeline as pipeline  # noqa: E402

VIEWS = ("left", "front", "quarter", "back")
SPAN = 1.9


def load(species: str) -> list:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(pipeline.ROOT / f"art/creatures/{species}/{species}.glb"))

    return [scene_object for scene_object in bpy.data.objects if scene_object not in before and scene_object.type == "MESH"]


def compare(current: str, proposal: str) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shown = [load(current), load(proposal)]
    camera = pipeline.review_camera()
    tiles = []

    bpy.context.scene.display.shading.light = "STUDIO"

    for meshes in shown:
        pipeline.show_only(meshes)
        tiles += [pipeline.render_tile(camera, view, Vector((0, 0, SPAN * 0.4)), SPAN, 480, 0.0 if view == "quarter" else 0.5, []) for view in VIEWS]

    for tile in tiles:  # the studio light is dim on a dark coat
        tile[..., :3] = (tile[..., :3] * 1.7).clip(0.0, 1.0)

    pipeline.join_sheet(tiles, pipeline.ROOT / f"docs/review/creatures/{current}/proposta_vs_atual.jpg", len(VIEWS))


if __name__ == "__main__":
    compare(*sys.argv[sys.argv.index("--") + 1:][:2])
