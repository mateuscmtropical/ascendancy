"""The living armours' own arms: art/weapons/besta.glb (the archer's crossbow) and cajado.glb (the mage's staff).

Both are held by the main hand like every weapon (grip_main at the origin, WeaponHands.MAIN_GRIP_BASIS), but not along
the blade's +Y: in the aiming clip (ual1 Pistol_*) the weapon's +X looks ahead, so the crossbow's stock runs along +X;
in the standing clips +X looks down, so the staff runs along X, its head at -X. Ours, no third-party parts. Sizes are
the Claude's. Usage: blender -b --factory-startup -P tools_src/build_armor_arms.py (or python, with the bpy wheel).
"""

import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_masonry import Piece  # noqa: E402

OUT = Path(__file__).resolve().parent.parent / "art" / "weapons"
LOOKS = {"wood": ((0.09, 0.055, 0.035), 0.0, 0.8), "iron": ((0.12, 0.125, 0.14), 0.85, 0.45), "gold": ((0.3, 0.19, 0.06), 0.8, 0.4), "crystal": ((0.2, 0.5, 0.85), 0.0, 0.2)}


def godot(x: float, y: float, z: float) -> tuple:
    """A point given in the weapon's own axes in the game (Y up) to Blender's."""
    return (x, -z, y)


def crossbow(piece: Piece) -> None:
    beam = lambda slot, a, b, wide, deep: piece.beam(slot, godot(*a), godot(*b), wide, deep, 1.0, 0.006)
    beam("wood", (-0.34, 0.03, 0.0), (0.5, 0.09, 0.0), 0.055, 0.07)
    beam("wood", (-0.34, -0.02, 0.0), (-0.2, 0.04, 0.0), 0.05, 0.11)
    beam("wood", (0.0, 0.05, 0.0), (-0.03, -0.09, 0.0), 0.04, 0.045)
    beam("iron", (0.03, 0.115, 0.0), (0.5, 0.135, 0.0), 0.03, 0.012)
    beam("iron", (0.46, 0.09, 0.0), (0.56, 0.1, 0.0), 0.09, 0.1)

    for side in (-1, 1):
        beam("iron", (0.5, 0.1, side * 0.02), (0.44, 0.1, side * 0.24), 0.045, 0.03)
        beam("iron", (0.44, 0.1, side * 0.23), (0.3, 0.1, side * 0.42), 0.035, 0.024)
        beam("wood", (0.31, 0.105, side * 0.41), (0.05, 0.13, 0.0), 0.008, 0.008)

    beam("gold", (0.06, 0.14, 0.0), (0.58, 0.15, 0.0), 0.014, 0.014)


def staff(piece: Piece) -> None:
    beam = lambda slot, a, b, wide: piece.beam(slot, godot(*a), godot(*b), wide, wide, 1.0, 0.008)
    beam("wood", (0.86, 0.0, 0.0), (-0.92, 0.0, 0.0), 0.042)
    beam("iron", (0.9, 0.0, 0.0), (0.78, 0.0, 0.0), 0.055)
    beam("iron", (-0.8, 0.0, 0.0), (-0.94, 0.0, 0.0), 0.06)

    # A cage of four bent irons round the crystal.
    for turn in range(4):
        y, z = 0.1 * math.cos(turn * math.pi / 2.0), 0.1 * math.sin(turn * math.pi / 2.0)
        beam("iron", (-0.92, 0.0, 0.0), (-1.03, y, z), 0.022)
        beam("iron", (-1.03, y, z), (-1.18, y * 0.7, z * 0.7), 0.02)
        beam("gold", (-1.18, y * 0.7, z * 0.7), (-1.27, y * 0.1, z * 0.1), 0.016)

    piece.lathe("crystal", [(0.0, 0.98), (0.055, 1.06), (0.045, 1.13), (0.0, 1.21)], 6, frame=lying())


def lying():
    """The lathe turns round Blender's Z; the staff's head points to -X."""
    from mathutils import Matrix

    return Matrix.Rotation(-math.pi / 2.0, 4, "Y")


def build(name: str, shape) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}
    piece = Piece(name)
    shape(piece)

    for slot in piece.slots:
        color, metal, rough = LOOKS[slot]
        slots[slot] = bpy.data.materials.new(f"M_Arms_{slot}")
        slots[slot].use_nodes = True
        shader = next(node for node in slots[slot].node_tree.nodes if node.type == "BSDF_PRINCIPLED")
        shader.inputs["Base Color"].default_value = (*color, 1.0)
        shader.inputs["Metallic"].default_value = metal
        shader.inputs["Roughness"].default_value = rough

        if slot == "crystal":
            shader.inputs["Emission Color"].default_value = (*color, 1.0)
            shader.inputs["Emission Strength"].default_value = 1.6

    piece.finish(slots, 0.0)
    grip = bpy.data.objects.new("grip_main", None)
    bpy.context.scene.collection.objects.link(grip)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True, export_materials="EXPORT", export_vertex_color="NONE")


build("besta", crossbow)
build("cajado", staff)
