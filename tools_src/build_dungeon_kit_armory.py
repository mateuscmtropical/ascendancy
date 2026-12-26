"""Modular pieces of the living armours' vault (the knight's dungeon, boss_2): art/dungeons/armory_kit.glb.

Same rules as build_dungeon_kit.py (one node per piece, slots by name, origin on the ground at its middle, -Y is Godot
+Z); the game joins this file to the castle kit (DungeonKit). Only what the castle kit lacks: the forge (anvil, hearth
with live coals, a heap of ore and ingots), the wall bay with a niche where an armour stands like a statue (the
alcoves of Anor Londo and Lothric's halls), and the stone bridge over the lava (a 4 m deck and the pier under it).
Measures in metres are the Claude's; the bridge deck is thin (0.45 m) so the hero fits under it on the ring below.

Usage (Colab, ferramentas/colab/blender.sh, no packs):
  blender -b --factory-startup -P tools_src/build_dungeon_kit_armory.py [-- no-preview]

Without no-preview it also renders the pieces in a row (Cycles, CPU, flat colours by slot) into
docs/review/armaduras/armory_kit.png, not committed.
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_masonry import PROJECT_DIR, SINK, Piece, arched_wall, export_kit  # noqa: E402

STOREY = 3.2
NICHE_WALL_TOP = 6.4
NICHE = (2.0, 2.3, 0.75)  # width, spring of the arch, depth
WALL_HALF = 0.6
DECK = 0.45
PIER_TOP = 6.4


def anvil(piece: Piece) -> None:
    """An iron anvil on a stump, a hammer leaning on it."""
    piece.lathe("wood", [(0.34, 0.0), (0.36, 0.05), (0.33, 0.55), (0.0, 0.56)], 12, shade=0.7)
    piece.block("iron", (0, 0, 0.62), (0.34, 0.24, 0.12), chamfer=0.02)
    piece.block("iron", (0, 0, 0.72), (0.2, 0.14, 0.1), chamfer=0.02)
    piece.block("iron", (0, 0, 0.84), (0.56, 0.22, 0.14), chamfer=0.02)
    piece.beam("iron", (0.28, 0, 0.84), (0.5, 0, 0.86), 0.1, 0.08, chamfer=0.03)
    piece.beam("wood", (-0.3, -0.3, 0.0), (-0.24, -0.2, 0.62), 0.04)
    piece.block("iron", (-0.24, -0.2, 0.66), (0.18, 0.08, 0.08), chamfer=0.015)
    piece.solid((-0.4, -0.36, 0), (0.55, 0.36, 0.92))


def forge_hearth(piece: Piece) -> None:
    """A stone hearth with a bed of live coals and a hood narrowing to a flue; the mouth faces -Y."""
    piece.span("ashlar", (-1.3, -0.8, SINK), (1.3, 0.8, 0.85), 0.05)
    piece.span("trim", (-1.4, -0.9, 0.85), (1.4, 0.9, 1.0), 0.04)
    piece.scatter("ember", 26, (0.9, 0.5), (0.1, 0.18), 0.06, (0, 0, 1.0))
    piece.prism("trim", [(-1.3, 2.0), (1.3, 2.0), (0.5, 3.4), (0.5, 4.6), (-0.5, 4.6), (-0.5, 3.4)], 0.2, 0.9)

    for side in (-1, 1):
        piece.span("ashlar", (side * 1.3 - 0.15, 0.2, 1.0), (side * 1.3 + 0.15, 0.9, 2.0), 0.03)

    piece.solid((-1.4, -0.9, 0), (1.4, 0.9, 1.05))
    piece.solid((-1.45, 0.2, 1.0), (1.45, 0.9, 4.6))


def ore_pile(piece: Piece) -> None:
    """A heap of raw ore and a stack of ingots beside it."""
    piece.scatter("rock", 34, (1.1, 0.8), (0.18, 0.36), 0.55, (-0.4, 0, 0))

    ingots = [(row, index, count) for row, count in enumerate((4, 3, 2)) for index in range(count)]

    for row, index, count in ingots:
        x = 0.9 + (index - (count - 1) / 2.0) * 0.2 + row * 0.02
        piece.block("iron", (x, 0.1 * (row % 2), 0.05 + row * 0.09), (0.18, 0.42, 0.08), (0, 0, 90 * (row % 2)), 0.015, 0.01)

    piece.solid((-1.4, -0.8, 0), (1.3, 0.8, 0.6))


def niche_wall(piece: Piece) -> None:
    """A 4 m bay of wall with a round-headed niche on its inner face (+Y), deep enough for an armour to stand in."""
    width, spring, depth = NICHE
    back = WALL_HALF - depth
    line = piece.ragged_line(-2.0, 2.0, lambda x: NICHE_WALL_TOP - 0.25 * abs(math.sin(x * 1.3)))
    opening = piece.arch_ring(width, spring, 0.5, back, WALL_HALF + 0.05, 0.3, count=7)

    piece.prism("ashlar", [(-2, SINK)] + line + [(2, SINK)], -WALL_HALF, back)
    arched_wall(piece, -2.0, 2.0, 0.0, line, opening, back, WALL_HALF, "ashlar")
    piece.span("trim", (-width / 2.0 - 0.1, back, -0.05), (width / 2.0 + 0.1, WALL_HALF + 0.08, 0.12), 0.03)
    piece.loose_top(line, WALL_HALF * 2.0, "ashlar")
    piece.solid((-2, -WALL_HALF, SINK), (2, back, NICHE_WALL_TOP))

    for left in (-2.0, width / 2.0):
        piece.solid((left, back, SINK), (left + 2.0 - width / 2.0, WALL_HALF, NICHE_WALL_TOP))

    piece.solid((-width / 2.0, back, spring + width / 2.0), (width / 2.0, WALL_HALF, NICHE_WALL_TOP))


def bridge_span(piece: Piece) -> None:
    """4 m of the stone bridge along X: a thin deck of slabs and low parapets with gaps where stones fell."""
    piece.span("flag", (-2.0, -2.0, -DECK), (2.0, 2.0, 0.0), 0.03)

    stones = [(side, index) for side in (-1, 1) for index in range(4) if piece.random.random() >= 0.2]

    for side, index in stones:
        piece.block("trim", (-1.5 + index, side * 1.82, 0.38), (0.96, 0.34, 0.76), chamfer=0.04, jitter=0.02)

    for side in (-1, 1):
        piece.solid((-2.0, side * 1.82 - 0.17, 0.0), (2.0, side * 1.82 + 0.17, 0.8))

    piece.solid((-2.0, -2.0, -DECK), (2.0, 2.0, 0.0))


def bridge_pier(piece: Piece) -> None:
    """The square pier under a joint of the bridge, from below the lava up to the deck."""
    piece.span("rubble", (-0.9, -1.6, SINK), (0.9, 1.6, PIER_TOP - DECK - 0.2), 0.05)
    piece.span("trim", (-1.05, -1.75, PIER_TOP - DECK - 0.4), (1.05, 1.75, PIER_TOP - DECK), 0.04)
    piece.solid((-1.05, -1.75, SINK), (1.05, 1.75, PIER_TOP - DECK))


PIECES = {
    "anvil": anvil,
    "forge_hearth": forge_hearth,
    "ore_pile": ore_pile,
    "niche_wall": niche_wall,
    "bridge_span": bridge_span,
    "bridge_pier": bridge_pier,
}


# ---------- conference render ----------

PREVIEW_COLORS = {  # flat stand-ins for the game's surfaces (DungeonSurfaces)
    "ashlar": (0.5, 0.38, 0.28), "rubble": (0.45, 0.36, 0.28), "trim": (0.62, 0.52, 0.38), "flag": (0.7, 0.62, 0.48),
    "rock": (0.3, 0.28, 0.26), "iron": (0.12, 0.11, 0.11), "wood": (0.35, 0.22, 0.12),
}
PREVIEW_GAP = 4.8


def preview() -> None:
    scene = bpy.context.scene
    shown = [obj for obj in scene.objects if obj.name in PIECES]

    for index, obj in enumerate(shown):
        obj.location.x = (index - (len(shown) - 1) / 2.0) * PREVIEW_GAP

    bpy.data.objects["niche_wall"].rotation_euler.z = math.pi  # its niche is on the inner face

    for material in bpy.data.materials:
        material.use_nodes = True
        shader = material.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = (*PREVIEW_COLORS.get(material.name, (0.5, 0.5, 0.5)), 1.0)

        if material.name == "ember":
            shader.inputs["Emission Color"].default_value = (1.0, 0.42, 0.1, 1.0)
            shader.inputs["Emission Strength"].default_value = 6.0

    for obj in [obj for obj in scene.objects if obj.parent is not None]:
        obj.hide_render = True

    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    spot = Vector((0.0, -26.0, 13.0))
    camera.location = spot
    camera.rotation_euler = (Vector((0.0, 0.0, 1.5)) - spot).to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = 30.0
    scene.collection.objects.link(camera)
    scene.camera = camera
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 4.0
    sun.rotation_euler = (0.9, 0.3, -0.6)
    scene.collection.objects.link(sun)
    scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.25, 0.27, 0.3, 1.0)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.render.resolution_x, scene.render.resolution_y = 1600, 700
    scene.render.filepath = str(PROJECT_DIR / "docs" / "review" / "armaduras" / "armory_kit.png")
    bpy.ops.render.render(write_still=True)
    print("RENDER armory_kit")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        piece = Piece(piece_name)
        build(piece)
        piece.finish(slots)

    export_kit("armory_kit.glb")

    if "no-preview" not in sys.argv:
        preview()
