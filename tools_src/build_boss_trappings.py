"""What the bosses of floor 1 wear over the body of their species, so that none reads as a bigger common creature:
art/bosses/trappings_<boss>.glb. Every piece is made here, in the space of the creature's resting skeleton, and is
named "<bone>__<piece>": BossTrappings (features/floor) hangs it on that bone.

  goblin_king   iron crown with red stones, fur mantle and torn cape, spiked pauldrons, butcher's cleaver, shield boss
  mine_foreman  miner's helmet with a burning lamp, mine-prop pickaxe, basket of glowing ore
  alpha_wolf    ice grown along the back, the mane and the tail
  elder_boar    riveted plates strapped to the back, broken spears still in it, capped tusks
  mire_slime    what it swallowed and did not finish: a crown, swords, a skull, ribs, a barrel hoop
  sunken_guard  (on the hero's skeleton, under stone-dyed iron) coral crest, barnacled pauldrons, kelp, glowing
                eyes, and a trident head for the spear ("weapon__": hung on the weapon's blade tip, built along +Z)
  bandit_captain (on the hero's skeleton, over the long coat) tricorn hat with a plume, eye patch, bandolier,
                sash, one steel pauldron

Usage:
  blender -b --factory-startup -P tools_src/build_boss_trappings.py [-- goblin_king ...]
"""

import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ART_DIR = Path(__file__).resolve().parent.parent / "art"
OUT_DIR = ART_DIR / "bosses"
FRONT = Vector((0.0, -1.0, 0.0))  # the creatures look to -Y in Blender, +Z in Godot

# name: (colour, metallic, roughness, glow)
MATERIALS = {
    "iron": ("4A4B50", 0.85, 0.5, 0.0),
    "iron_dark": ("2B2B30", 0.8, 0.6, 0.0),
    "edge": ("A9AEB6", 0.95, 0.3, 0.0),
    "rust": ("6B3D26", 0.45, 0.8, 0.0),
    "brass": ("B5862F", 0.95, 0.32, 0.0),
    "leather": ("4B2E1C", 0.0, 0.8, 0.0),
    "wood": ("6E4A2B", 0.0, 0.85, 0.0),
    "wood_pale": ("A37B4B", 0.0, 0.85, 0.0),
    "bone": ("D8CBA8", 0.0, 0.65, 0.0),
    "fur": ("3A2A1F", 0.0, 0.95, 0.0),
    "fur_pale": ("6A4E37", 0.0, 0.95, 0.0),
    "cloth": ("7A1620", 0.0, 0.9, 0.0),
    "cloth_dark": ("4A0F18", 0.0, 0.9, 0.0),
    "ruby": ("D01226", 0.2, 0.15, 1.2),
    "lamp": ("FFC45A", 0.0, 0.4, 6.0),
    "ore": ("3FD0FF", 0.1, 0.2, 2.2),
    "stone": ("5C5A58", 0.0, 0.9, 0.0),
    "stone_sea": ("4E6659", 0.0, 0.95, 0.0),
    "coral": ("D9735A", 0.0, 0.8, 0.0),
    "coral_pale": ("E8B79A", 0.0, 0.8, 0.0),
    "kelp": ("2E4A2A", 0.0, 0.85, 0.0),
    "shell": ("C9C2B0", 0.0, 0.6, 0.0),
    "sea_glow": ("5CF2FF", 0.0, 0.3, 5.0),
    "felt": ("1C1A1E", 0.0, 0.95, 0.0),
    "plume": ("B3162A", 0.0, 0.9, 0.0),
    "sash": ("8C1E1E", 0.0, 0.9, 0.0),
    "ice": ("BFEAFF", 0.1, 0.12, 0.35),
    "ice_deep": ("5FB6E8", 0.1, 0.15, 0.6),
}


def colour(code: str) -> tuple:
    """sRGB hex to the linear values the glTF wants."""
    channels = [int(code[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]

    return (*[c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels], 1.0)


def material(name: str) -> bpy.types.Material:
    found = bpy.data.materials.get(name)

    if found:
        return found

    code, metallic, roughness, glow = MATERIALS[name]
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    shader = made.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = colour(code)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness

    if glow > 0.0:
        shader.inputs["Emission Color"].default_value = colour(code)
        shader.inputs["Emission Strength"].default_value = glow

    return made


class Piece:
    """One object hung on one bone, gathered from simple solids of several materials."""

    def __init__(self, bone: str, name: str):
        self.mesh = bmesh.new()
        self.label = f"{bone}__{name}"
        self.slots: list = []

    def _slot(self, name: str) -> int:
        if name not in self.slots:
            self.slots.append(name)

        return self.slots.index(name)

    def _take(self, verts: list, place: Matrix, name: str, smooth: bool) -> None:
        slot = self._slot(name)
        bmesh.ops.transform(self.mesh, matrix=place, verts=verts)

        for face in {face for vert in verts for face in vert.link_faces}:
            face.material_index = slot
            face.smooth = smooth

    def cone(self, base: Vector, tip: Vector, wide: float, thin: float, name: str, sides: int = 6, flat: float = 1.0,
             smooth: bool = False) -> None:
        """From base to tip; flat squashes it across (a blade, a tuft)."""
        base, tip = Vector(base), Vector(tip)
        along = tip - base
        made = bmesh.ops.create_cone(
            self.mesh, cap_ends=True, segments=sides, radius1=wide, radius2=max(thin, 0.0005), depth=along.length
        )["verts"]
        turn = along.to_track_quat("Z", "Y").to_matrix().to_4x4()
        self._take(made, Matrix.Translation(base + along * 0.5) @ turn @ Matrix.Scale(flat, 4, (0, 1, 0)), name, smooth)

    def ball(self, centre: Vector, radii: tuple, name: str, turn: Matrix = Matrix(), detail: int = 2) -> None:
        made = bmesh.ops.create_icosphere(self.mesh, subdivisions=detail, radius=1.0)["verts"]
        self._take(made, Matrix.Translation(centre) @ turn.to_4x4() @ Matrix.Diagonal((*radii, 1.0)), name, detail > 1)

    def box(self, centre: Vector, size: tuple, name: str, turn: Matrix = Matrix(), bevel: float = 0.006) -> None:
        made = bmesh.ops.create_cube(self.mesh, size=1.0)["verts"]
        bmesh.ops.transform(self.mesh, matrix=Matrix.Diagonal((*size, 1.0)), verts=made)

        if bevel > 0.0:
            edges = list({edge for vert in made for edge in vert.link_edges})
            made = list({
                vert for face in bmesh.ops.bevel(
                    self.mesh, geom=edges, offset=bevel, segments=1, affect="EDGES", profile=0.5
                )["faces"] for vert in face.verts
            })

        self._take(made, Matrix.Translation(centre) @ turn.to_4x4(), name, False)

    def band(self, centre: Vector, radii: tuple, low: float, high: float, thick: float, name: str,
             turn: Matrix = Matrix(), arc: tuple = (0.0, math.tau), sides: int = 24, flare: float = 0.0) -> None:
        """A hoop (or part of one) of section thick by high - low; flare opens its top edge."""
        is_whole = arc[1] - arc[0] >= math.tau - 0.001
        count = sides if is_whole else sides + 1
        rings = []

        for out, z, wide in ((0, low, 0.0), (1, low, 0.0), (1, high, flare), (0, high, flare)):
            rings.append([
                self.mesh.verts.new((
                    (radii[0] + thick * out + wide) * math.cos(arc[0] + (arc[1] - arc[0]) * i / sides),
                    (radii[1] + thick * out + wide) * math.sin(arc[0] + (arc[1] - arc[0]) * i / sides),
                    z,
                )) for i in range(count)
            ])

        for side in range(4):
            here, after = rings[side], rings[(side + 1) % 4]

            for i in range(sides):
                j = (i + 1) % count
                self.mesh.faces.new((here[i], here[j], after[j], after[i]))

        if not is_whole:
            self.mesh.faces.new([ring[0] for ring in rings])
            self.mesh.faces.new([ring[-1] for ring in reversed(rings)])

        self._take([vert for ring in rings for vert in ring], Matrix.Translation(centre) @ turn.to_4x4(), name, False)

    def sheet(self, rows: list, name: str, thick: float = 0.006) -> None:
        """A cloth through rows of points, given a thickness."""
        grid = [[self.mesh.verts.new(point) for point in row] for row in rows]
        faces = [
            self.mesh.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))
            for r in range(len(rows) - 1) for c in range(len(rows[0]) - 1)
        ]
        bmesh.ops.recalc_face_normals(self.mesh, faces=faces)
        made = bmesh.ops.solidify(self.mesh, geom=faces, thickness=thick)["geom"]
        verts = [item for item in made if isinstance(item, bmesh.types.BMVert)] + [v for row in grid for v in row]
        self._take(list(set(verts)), Matrix(), name, True)

    def slab(self, outline: list, thick: float, name: str, keel: float = 1.0) -> None:
        """A flat plate standing on the YZ plane, outlined by (y, z) points; the lowest ones thin to keel."""
        lowest = min(z for _, z in outline)
        sides = [
            [self.mesh.verts.new((x * (keel if z < lowest + 0.07 else 1.0), y, z)) for y, z in outline]
            for x in (-thick / 2, thick / 2)
        ]
        self.mesh.faces.new(sides[0])
        self.mesh.faces.new(list(reversed(sides[1])))

        for i in range(len(outline)):
            j = (i + 1) % len(outline)
            self.mesh.faces.new((sides[0][i], sides[0][j], sides[1][j], sides[1][i]))

        self._take([vert for side in sides for vert in side], Matrix(), name, False)

    def finish(self, place: Matrix = Matrix()) -> None:
        bmesh.ops.transform(self.mesh, matrix=place, verts=self.mesh.verts)
        bmesh.ops.recalc_face_normals(self.mesh, faces=self.mesh.faces)
        mesh = bpy.data.meshes.new(self.label)
        self.mesh.to_mesh(mesh)
        self.mesh.free()

        for name in self.slots:
            mesh.materials.append(material(name))

        bpy.context.scene.collection.objects.link(bpy.data.objects.new(self.label, mesh))


def turned(x: float = 0.0, y: float = 0.0, z: float = 0.0) -> Matrix:
    """Degrees round X, then Y, then Z."""
    return (
        Matrix.Rotation(math.radians(z), 3, "Z")
        @ Matrix.Rotation(math.radians(y), 3, "Y")
        @ Matrix.Rotation(math.radians(x), 3, "X")
    )


def turned_to_blade() -> Matrix:
    way = (Vector((-0.24, -0.7, 0.75)) - Vector((-0.5, -0.1, 0.53))).normalized()
    across = way.cross(Vector((0.0, 0.0, 1.0))).normalized()
    up = across.cross(way)

    return Matrix((across, -way, up)).transposed().to_4x4()


def tufts(piece: Piece, spots: list, length: tuple, wide: float, names: tuple, dice: random.Random) -> None:
    """Locks of fur: (root, direction) pairs."""
    for root, way in spots:
        way = Vector(way).normalized()
        shake = Vector((dice.uniform(-0.2, 0.2), dice.uniform(-0.2, 0.2), dice.uniform(-0.15, 0.1)))
        tip = Vector(root) + (way + shake).normalized() * dice.uniform(*length)
        piece.cone(root, tip, wide * dice.uniform(0.8, 1.25), 0.002, dice.choice(names), 5, 0.6)


def body_of(creature: str) -> BVHTree:
    """The creature's resting skin, to fit plates over it."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(ART_DIR / "creatures" / creature / f"{creature}.glb"))
    brought = [item for item in bpy.data.objects if item not in before]
    rig = next(item for item in brought if item.type == "ARMATURE")
    rig.animation_data_clear()

    for bone in rig.pose.bones:
        bone.matrix_basis.identity()

    bpy.context.view_layer.update()
    skin = next(item for item in brought if item.type == "MESH" and item.find_armature())
    tree = BVHTree.FromObject(skin, bpy.context.evaluated_depsgraph_get())

    for item in brought:
        bpy.data.objects.remove(item)

    return tree


# The way the goblin's blade points out of its hand (build_goblin.CONFIG "rigid"); weapons are made along -Y.
GOBLIN_GRIP = Vector((-0.485, -0.085, 0.535))
GOBLIN_WEAPON = Matrix.Translation(GOBLIN_GRIP) @ turned_to_blade()
GOBLIN_SHIELD = Matrix.Translation((0.225, -0.42, 0.64)) @ Matrix.Rotation(math.atan2(0.41, 0.91), 4, "Z")


def goblin_king() -> None:
    dice = random.Random(7)
    head = Vector((0.0595, -0.256, 1.072))  # the skull is off the body's middle and looks 5 degrees to its left
    tilt = turned(x=6.0, z=5.0)
    crown = Piece("head", "crown")
    crown.band(head, (0.104, 0.112), -0.018, 0.026, 0.013, "iron", tilt, flare=0.006)
    crown.band(head, (0.111, 0.119), -0.022, -0.010, 0.012, "brass", tilt)

    for i in range(9):
        around = math.tau * i / 9 - math.pi / 2
        way = Vector((math.cos(around), math.sin(around), 0.0))
        tall = 0.125 if i % 3 == 0 else 0.075
        root = head + tilt @ Vector((way.x * 0.113, way.y * 0.121, 0.018))
        tip = head + tilt @ Vector((way.x * 0.150, way.y * 0.160, tall))
        crown.cone(root, tip, 0.026, 0.002, "iron", 4, 0.45)

        if i % 3 == 0:
            crown.ball(head + tilt @ Vector((way.x * 0.128, way.y * 0.136, 0.004)), (0.017, 0.017, 0.02), "ruby",
                       detail=1)

    crown.finish()

    mantle = Piece("chest", "mantle")
    mantle.band((0.0, -0.045, 0.835), (0.165, 0.135), 0.0, 0.05, 0.02, "leather", turned(x=22.0), flare=-0.03)
    spots = []

    for row, (wide, deep, high) in enumerate(((0.155, 0.125, 0.9), (0.185, 0.155, 0.865), (0.205, 0.17, 0.82))):
        for i in range(22):
            around = math.tau * (i + row * 0.5) / 22
            x, y = math.cos(around), math.sin(around)

            if y > -0.75:  # open at the throat
                spots.append(((x * wide, -0.03 + y * deep, high + y * 0.045), (x, y, -0.75)))

    tufts(mantle, spots, (0.085, 0.135), 0.030, ("fur", "fur", "fur_pale"), dice)

    for side in (-1, 1):  # the chain that shuts it
        for i in range(5):
            share = i / 5
            mantle.ball((side * 0.085 * (1 - share), -0.185 - 0.012 * share, 0.83 - 0.05 * math.sin(share * 1.6)),
                        (0.012, 0.009, 0.014), "brass", detail=1)

    mantle.ball((0.0, -0.205, 0.775), (0.026, 0.014, 0.026), "ruby", detail=1)
    mantle.finish()

    cape = Piece("chest", "cape")
    rows = []

    for r in range(9):
        down = r / 8
        rows.append([
            Vector((
                (c / 10 - 0.5) * (0.30 + 0.22 * down),
                0.115 + 0.13 * down - 0.10 * (abs(c / 10 - 0.5) * 2) ** 2 + 0.014 * math.sin(c * 1.9 + r * 0.5),
                0.86 - 0.62 * down - (0.07 * ((c * 37 + 11) % 5) / 4 if r == 8 else 0.0),
            )) for c in range(11)
        ])

    cape.sheet(rows, "cloth")
    cape.finish()

    for side, bone in ((1, "arm.L"), (-1, "arm.R")):
        shoulder = Piece(bone, "pauldron")
        centre = Vector((side * 0.185, -0.075, 0.878))
        lean = turned(y=side * 30.0)

        for layer in range(3):
            drop = centre + Vector((side * 0.028 * layer, 0.0, -0.036 * layer))
            shoulder.ball(drop, (0.098 - 0.006 * layer, 0.112 - 0.006 * layer, 0.055), "iron" if layer % 2 == 0 else "iron_dark",
                          lean, 2)

        for angle in (-38, 0, 38):
            way = lean @ turned(x=angle) @ Vector((0.0, 0.0, 1.0))
            shoulder.cone(centre + way * 0.035, centre + way * 0.135, 0.02, 0.001, "bone", 6)

        shoulder.finish()

    cleaver = Piece("hand.R", "cleaver")
    cleaver.cone((0, 0.12, 0), (0, -0.13, 0), 0.022, 0.022, "leather", 8)
    cleaver.ball((0, 0.14, 0), (0.032, 0.032, 0.032), "iron_dark", detail=1)
    cleaver.box((0, -0.14, 0.02), (0.05, 0.03, 0.17), "brass", Matrix(), 0.006)
    # a butcher's blade: thick back, the belly sagging to the tip, a bite out of the back
    cleaver.slab([(-0.15, -0.045), (-0.62, -0.085), (-0.73, -0.02), (-0.74, 0.115), (-0.60, 0.125), (-0.57, 0.095),
                  (-0.53, 0.12), (-0.15, 0.085)], 0.034, "iron")
    cleaver.slab([(-0.16, -0.085), (-0.60, -0.145), (-0.74, -0.075), (-0.76, 0.02), (-0.725, 0.02), (-0.60, -0.07),
                  (-0.16, -0.035)], 0.026, "edge", 0.1)

    for y in (-0.24, -0.38, -0.50):
        cleaver.ball((0, y, 0.055), (0.024, 0.014, 0.014), "brass", detail=1)

    cleaver.finish(GOBLIN_WEAPON)

    shield = Piece("forearm.L", "shield")
    face = turned(x=90.0)  # the hoop's axis along Y: the shield is made looking to -Y and turned at the end
    shield.band((0, 0, 0), (0.235, 0.235), -0.045, 0.03, 0.028, "iron_dark", face, sides=28)
    shield.box((0, -0.035, 0), (0.05, 0.022, 0.50), "iron", Matrix(), 0.005)
    shield.box((0, -0.035, 0), (0.50, 0.022, 0.05), "iron", Matrix(), 0.005)
    shield.cone((0, -0.04, 0), (0, -0.21, 0), 0.066, 0.001, "edge", 8)

    for i in range(8):
        around = math.tau * (i + 0.5) / 8
        way = Vector((math.cos(around), 0.0, math.sin(around)))
        shield.cone(way * 0.255, way * 0.34 + Vector((0, -0.03, 0)), 0.024, 0.001, "bone", 6)

    shield.finish(GOBLIN_SHIELD)


def skull(piece: Piece, centre: Vector, size: float, turn: Matrix = Matrix()) -> None:
    """A small skull looking to the front."""
    centre = Vector(centre)
    piece.ball(centre, (size, size * 1.15, size), "bone", turn)
    piece.box(centre + turn @ Vector((0, -size * 0.75, -size * 0.75)), (size * 1.1, size * 0.8, size * 0.8), "bone", turn,
              size * 0.15)

    for side in (-1, 1):
        piece.ball(centre + turn @ Vector((side * size * 0.42, -size * 0.98, -size * 0.08)),
                   (size * 0.27, size * 0.2, size * 0.27), "iron_dark", turn, 1)


def mine_foreman() -> None:
    dice = random.Random(3)
    head = Vector((0.0, -0.24, 1.045))
    tilt = turned(x=10.0)
    helmet = Piece("head", "helmet")
    helmet.ball(head + Vector((0, 0.005, 0.03)), (0.132, 0.142, 0.118), "brass", tilt, 3)
    helmet.band(head, (0.128, 0.138), -0.012, 0.004, 0.055, "brass", tilt, flare=0.0)
    helmet.box(head + Vector((0, 0.012, 0.14)), (0.034, 0.15, 0.03), "iron_dark", tilt, 0.006)
    helmet.band(head, (0.132, 0.142), 0.006, 0.03, 0.006, "leather", tilt)
    lamp = head + Vector((0.0, -0.118, 0.075))
    helmet.cone(lamp, lamp + FRONT * 0.05, 0.038, 0.05, "iron", 10)
    helmet.cone(lamp + FRONT * 0.045, lamp + FRONT * 0.054, 0.042, 0.042, "lamp", 10)
    helmet.box(lamp + Vector((0, 0.0, 0.045)), (0.03, 0.04, 0.03), "iron_dark", Matrix(), 0.004)
    helmet.finish()

    pick = Piece("hand.R", "pickaxe")
    far = Vector((0.0, -0.66, 0.0))
    pick.cone((0, 0.20, 0), far, 0.030, 0.038, "wood", 7)

    for y in (0.05, 0.0, -0.05, -0.10):
        pick.cone((0, y, 0), (0, y - 0.035, 0), 0.037, 0.037, "leather", 8)

    pick.box(far, (0.085, 0.10, 0.12), "iron_dark", Matrix(), 0.012)

    for way in (-1, 1):
        last = far + Vector((0, 0, way * 0.05))

        for step in range(1, 6):
            share = step / 5
            here = far + Vector((0, 0.13 * share * share, way * (0.05 + 0.32 * share)))
            pick.cone(last, here + (here - last) * 0.08, 0.042 * (1.32 - share), 0.042 * max(1.12 - share, 0.04),
                      "iron" if step < 4 else "edge", 5)
            last = here

    pick.finish(GOBLIN_WEAPON)

    basket = Piece("chest", "basket")
    centre = Vector((0.0, 0.17, 0.80))
    lean = turned(x=-22.0)

    for level in range(5):
        basket.band(centre + lean @ Vector((0, 0, -0.15 + 0.065 * level)), (0.125 + 0.008 * level, 0.095 + 0.008 * level), 0.0,
                    0.066, 0.014, "wood_pale" if level % 2 else "wood", lean, sides=14)

    basket.cone(centre + lean @ Vector((0, 0, -0.16)), centre + lean @ Vector((0, 0, -0.14)), 0.12, 0.12, "wood", 12)

    for i in range(16):
        around = dice.uniform(0, math.tau)
        out = dice.uniform(0.0, 0.10)
        here = centre + lean @ Vector((math.cos(around) * out, math.sin(around) * out * 0.8, 0.12 + dice.uniform(0, 0.06)))

        if i % 2:
            basket.ball(here, (0.045, 0.04, 0.038), "stone", turned(dice.uniform(0, 90), 0, dice.uniform(0, 90)), 1)
        else:
            way = lean @ Vector((math.cos(around) * 0.6, math.sin(around) * 0.6, 1.0)).normalized()
            basket.cone(here, here + way * dice.uniform(0.07, 0.13), 0.024, 0.004, "ore", 5)

    for side in (-1, 1):  # the straps over the shoulders
        basket.band((side * 0.115, -0.02, 0.80), (0.13, 0.125), -0.016, 0.016, 0.012, "leather", turned(y=90.0),
                    (math.radians(50), math.radians(290)), 14)

    basket.finish()

    belt = Piece("hips", "belt")
    belt.band((0.0, 0.06, 0.545), (0.165, 0.15), 0.0, 0.035, 0.015, "leather", turned(x=14.0))
    belt.box((0.0, -0.11, 0.525), (0.06, 0.02, 0.05), "brass", turned(x=14.0))
    belt.cone((0.205, 0.04, 0.53), (0.21, 0.04, 0.40), 0.035, 0.035, "iron", 8)  # the spare lamp
    belt.cone((0.21, 0.04, 0.485), (0.21, 0.04, 0.435), 0.037, 0.037, "lamp", 8)
    belt.finish()


def crystals(piece: Piece, spots: list, dice: random.Random) -> None:
    """Ice grown in bunches: (root, direction, length) each with two lesser ones at its foot."""
    for root, way, tall in spots:
        way = Vector(way).normalized()
        piece.cone(Vector(root) - way * 0.04, Vector(root) + way * tall, 0.03 + tall * 0.11, 0.002, "ice", 5)

        for _ in range(2):
            lean = (way + Vector([dice.uniform(-0.55, 0.55) for _ in range(3)])).normalized()
            piece.cone(Vector(root) - lean * 0.03, Vector(root) + lean * tall * dice.uniform(0.4, 0.65), 0.026, 0.002,
                       "ice_deep", 5)


def alpha_wolf() -> None:
    dice = random.Random(11)
    # Uniform scale, forward offset and height offset in the new wolf's bind pose.
    fit = {"chest": (0.75, 0.15, 0.067), "spine": (0.77, 0.03, 0.004),
           "hips": (0.84, -0.035, 0.05), "neck": (0.78, 0.121, 0.208),
           "tail_end": (0.67, -0.289, -0.115)}

    for bone, spots in {
        "chest": [((0, -0.13, 0.80), (0, -0.1, 1), 0.24), ((0, 0.0, 0.84), (0, 0.35, 1), 0.30),
                  ((0.15, -0.06, 0.74), (0.75, 0.2, 0.8), 0.22), ((-0.15, -0.06, 0.74), (-0.75, 0.2, 0.8), 0.22),
                  ((0.19, -0.02, 0.62), (1, 0.4, 0.35), 0.16), ((-0.19, -0.02, 0.62), (-1, 0.4, 0.35), 0.16)],
        "spine": [((0, 0.12, 0.80), (0, 0.5, 1), 0.25), ((0.11, 0.10, 0.75), (0.6, 0.5, 0.9), 0.18),
                  ((-0.11, 0.10, 0.75), (-0.6, 0.5, 0.9), 0.18)],
        "hips": [((0, 0.25, 0.66), (0, 0.7, 1), 0.18), ((0.07, 0.30, 0.58), (0.4, 0.9, 0.8), 0.12),
                 ((-0.07, 0.30, 0.58), (-0.4, 0.9, 0.8), 0.12)],
        "neck": [((0.12, -0.22, 0.70), (0.8, -0.1, 0.9), 0.15), ((-0.12, -0.22, 0.70), (-0.8, -0.1, 0.9), 0.15),
                 ((0.0, -0.22, 0.73), (0, -0.2, 1), 0.16)],
        "tail_end": [((0, 0.46, 0.66), (0, 0.3, 1), 0.16), ((0, 0.48, 0.58), (0, 1, 0.5), 0.11)],
    }.items():
        piece = Piece(bone, "ice")
        crystals(piece, spots, dice)
        scale, forward, height = fit[bone]
        piece.finish(Matrix.Translation((0, -forward, height)) @ Matrix.Scale(scale, 4))


def elder_boar() -> None:
    dice = random.Random(5)

    skin = body_of("boar")
    angles = [math.radians(8 + 164 * i / 16) for i in range(17)]

    def reach(y: float, angle: float) -> float:
        """How far the hide is from the middle of the trunk, that way."""
        way = Vector((math.cos(angle), 0.0, math.sin(angle)))
        hit = skin.ray_cast(Vector((0.015, y, 0.55)) + way * 2.0, -way)

        return 2.0 - hit[3] if hit[0] else 0.2

    for bone, y in (("chest", -0.22), ("spine", 0.02), ("hips", 0.26)):
        plate = Piece(bone, "plate")

        for strip in (-1, 0, 1):
            middle = y + strip * 0.074
            lift = 0.016 + (0.012 if strip == 0 else 0.0)
            found = [max(reach(middle + step, angle) for step in (-0.04, 0.0, 0.04)) for angle in angles]
            far = [sum(found[max(i - 1, 0):i + 2]) / len(found[max(i - 1, 0):i + 2]) + lift for i in range(len(found))]
            rows = [
                [Vector((0.015 + math.cos(angle) * out, middle + side, 0.55 + math.sin(angle) * out))
                 for angle, out in zip(angles, far)] for side in (-0.043, 0.043)
            ]
            plate.sheet(rows, "rust" if strip == 0 else "iron", 0.014)

            for i in (1, 4, 8, 12, 15):
                way = Vector((math.cos(angles[i]), 0.0, math.sin(angles[i])))
                head = Vector((0.015, middle, 0.55)) + way * (far[i] + 0.004)

                if strip == 0 and i in (4, 8, 12):
                    plate.cone(head - way * 0.02, head + (way + Vector((0, 0.3, 0))) * 0.15, 0.036, 0.001, "iron_dark", 5)
                else:
                    plate.ball(head, (0.015, 0.015, 0.015), "edge", detail=1)

        plate.finish()

    spears = Piece("spine", "spears")

    for root, way, tall in (((0.14, 0.06, 0.80), (0.45, 0.45, 0.9), 0.42), ((-0.13, -0.05, 0.82), (-0.55, 0.3, 0.8), 0.34),
                            ((-0.06, 0.14, 0.84), (-0.1, 0.75, 0.75), 0.46)):
        way = Vector(way).normalized()
        tip = Vector(root) + way * tall
        spears.cone(Vector(root) - way * 0.06, tip, 0.013, 0.012, "wood_pale", 6)

        for _ in range(3):  # the splintered end
            spears.cone(tip - way * 0.01, tip + (way + Vector([dice.uniform(-0.3, 0.3) for _ in range(3)])) * 0.05, 0.006,
                        0.0005, "wood_pale", 4)

    spears.finish()

    face = Piece("head", "face")
    tilt = turned(x=38.0).to_3x3()
    middle, across, along, out = Vector((0.02, -0.565, 0.625)), tilt @ Vector((1, 0, 0)), tilt @ Vector((0, 1, 0)), \
        tilt @ Vector((0, 0, 1))

    def on_brow(u: float, v: float, lift: float) -> Vector:
        """The point of the forehead under (u, v) of the plate, lifted off the hide (the old flat plate floated)."""
        spot = middle + across * u + along * v
        hit = skin.ray_cast(spot + out * 0.3, -out)

        return (hit[0] if hit[0] else spot) + out * lift

    for half_width, lift, cloth in ((0.075, 0.012, "iron"), (0.018, 0.024, "rust")):
        rows = [[on_brow(u * half_width, v * 0.11, lift) for v in (-1, -0.6, -0.2, 0.2, 0.6, 1)] for u in (-1, -0.5, 0, 0.5, 1)]
        face.sheet(rows, cloth, 0.006)
    face.cone((0.02, -0.60, 0.63), (0.02, -0.74, 0.80), 0.032, 0.001, "iron_dark", 6)

    for side in (-1, 1):  # the second tusks, capped in iron
        last = Vector((0.02 + side * 0.055, -0.58, 0.41))

        for step, (out, ahead, up) in enumerate(((0.125, -0.66, 0.40), (0.175, -0.715, 0.45), (0.195, -0.735, 0.54),
                                                 (0.175, -0.72, 0.63))):
            here = Vector((0.02 + side * out, ahead, up))
            face.cone(last, here + (here - last) * 0.1, 0.036 - 0.007 * step, 0.030 - 0.0085 * step,
                      "bone" if step < 2 else "iron", 7, smooth=True)
            last = here

    face.finish()


def mire_slime() -> None:
    crown = Piece("head", "crown")
    centre = Vector((0.02, 0.0, 0.875))
    tilt = turned(x=-8.0, y=16.0)
    crown.band(centre, (0.092, 0.092), -0.02, 0.022, 0.01, "brass", tilt, sides=20)

    for i in range(7):
        around = math.tau * i / 7
        way = Vector((math.cos(around), math.sin(around), 0.0))
        crown.cone(centre + tilt @ (way * 0.098 + Vector((0, 0, 0.012))), centre + tilt @ (way * 0.108 + Vector((0, 0, 0.085))),
                   0.024, 0.003, "brass", 4, 0.4)
        crown.ball(centre + tilt @ (way * 0.108 + Vector((0, 0, 0.092))), (0.011, 0.011, 0.011), "ruby", detail=1)

    crown.finish()

    back = Piece("chest", "swords")

    for root, way, tall in (((0.10, 0.10, 0.66), (0.5, 0.75, 0.75), 0.34), ((-0.08, 0.11, 0.62), (-0.6, 0.8, 0.55), 0.30),
                            ((-0.12, 0.02, 0.74), (-0.6, 0.1, 1.0), 0.22)):
        way = Vector(way).normalized()
        root = Vector(root)
        across = way.cross(Vector((0, 1, 0.2))).normalized()
        guard = root + way * tall * 0.55
        back.cone(root - way * 0.05, guard, 0.026, 0.026, "rust", 4, 0.25)
        back.cone(guard - across * 0.07, guard + across * 0.07, 0.013, 0.013, "iron_dark", 6)
        back.cone(guard, root + way * tall, 0.013, 0.012, "leather", 6)
        back.ball(root + way * tall, (0.02, 0.02, 0.02), "brass", detail=1)

    back.finish()

    belly = Piece("spine", "bones")
    skull(belly, Vector((0.06, -0.125, 0.585)), 0.06, turned(y=-24.0, z=14.0))

    for i in range(4):  # ribs coming out of the side
        belly.band((-0.075, -0.06, 0.43 + 0.038 * i), (0.105, 0.085), -0.008, 0.008, 0.012, "bone", turned(y=18.0),
                   (math.radians(185), math.radians(292)), 8)

    belly.finish()

    hoop = Piece("hips", "hoop")
    hoop.band((0.0, -0.02, 0.36), (0.175, 0.15), -0.018, 0.018, 0.014, "rust", turned(x=7.0, y=-9.0), sides=26)
    hoop.box((0.12, -0.115, 0.40), (0.075, 0.02, 0.22), "wood", turned(y=-14.0, z=42.0), 0.005)
    hoop.finish()


def coral_branch(piece: Piece, root: Vector, way: Vector, length: float, dice: random.Random, depth: int = 0) -> None:
    """A branch of coral that forks twice, thinning."""
    way = Vector(way).normalized()
    tip = Vector(root) + way * length
    piece.cone(root, tip, 0.016 * (1.0 - depth * 0.3), 0.009 * (1.0 - depth * 0.3), "coral" if depth < 2 else "coral_pale", 6,
               smooth=True)

    if depth >= 2:
        piece.ball(tip, (0.012, 0.012, 0.012), "coral_pale", detail=1)
        return

    for side in (-1, 1):
        fork = (way + Vector((dice.uniform(-0.6, 0.6), dice.uniform(-0.6, 0.6), 0.2)) * 0.8 * side).normalized()
        coral_branch(piece, tip, fork, length * dice.uniform(0.55, 0.75), dice, depth + 1)


def barnacles(piece: Piece, centre: Vector, spread: Vector, count: int, dice: random.Random) -> None:
    for _ in range(count):
        spot = Vector(centre) + Vector([dice.uniform(-1, 1) * spread[i] for i in range(3)])
        size = dice.uniform(0.012, 0.024)
        piece.cone(spot, spot + (spot - Vector(centre)).normalized() * size * 1.1, size, size * 0.45, "shell", 7)


def sunken_guard() -> None:
    dice = random.Random(17)
    crest = Piece("Head", "crest")

    for angle, lean, length in ((0, 0.0, 0.16), (-28, -0.35, 0.12), (28, 0.35, 0.12), (180, 0.1, 0.1), (-70, -0.7, 0.09),
                                (70, 0.7, 0.09)):
        way = Vector((math.sin(math.radians(lean * 60)), 0.25 * math.cos(math.radians(angle)), 1.0))
        coral_branch(crest, Vector((lean * 0.12, 0.02, 1.86)), way, length, dice)

    barnacles(crest, Vector((0.0, 0.0, 1.80)), Vector((0.2, 0.2, 0.05)), 14, dice)

    for side in (-1, 1):  # eyes behind the visor
        crest.ball(Vector((side * 0.038, -0.205, 1.725)), (0.018, 0.008, 0.009), "sea_glow", detail=1)
        crest.cone(Vector((side * 0.20, 0.0, 1.80)), Vector((side * 0.31, 0.06, 1.90)), 0.05, 0.002, "stone_sea", 4, 0.25)

    crest.finish()

    for side, bone in ((1, "upperarm_l"), (-1, "upperarm_r")):
        shoulder = Piece(bone, "pauldron")
        centre = Vector((side * 0.235, 0.04, 1.53))
        lean = turned(y=side * 24.0)

        for layer in range(3):
            shoulder.ball(centre + Vector((side * 0.035 * layer, 0.0, -0.045 * layer)), (0.13 - 0.01 * layer, 0.13, 0.06),
                          "stone_sea", lean, 2)

        barnacles(shoulder, centre + Vector((0, 0, 0.03)), Vector((0.1, 0.1, 0.03)), 16, dice)
        coral_branch(shoulder, centre + Vector((side * 0.04, 0.03, 0.05)), Vector((side * 0.5, 0.2, 1.0)), 0.09, dice)
        shoulder.finish()

    kelp = Piece("spine_03", "kelp")

    for i in range(11):
        x = -0.2 + 0.4 * i / 10
        top = Vector((x, 0.13 if i % 2 else -0.15, 1.42 + 0.05 * math.cos(x * 6)))
        rows = []

        for step in range(7):
            share = step / 6
            sway = 0.03 * math.sin(share * 5 + i)
            rows.append([top + Vector((sway + w, (0.03 if i % 2 else -0.03) * share, -share * dice.uniform(0.35, 0.6)))
                         for w in (-0.018, 0.018)])

        kelp.sheet([list(row) for row in zip(*rows)], "kelp", 0.004)

    kelp.finish()

    trident = Piece("weapon", "trident")
    trident.cone((0, 0, -0.03), (0, 0, 0.32), 0.03, 0.002, "stone_sea", 4, 0.35)
    trident.box((0, 0, 0.0), (0.30, 0.04, 0.04), "stone_sea", Matrix(), 0.008)

    for side in (-1, 1):
        last = Vector((side * 0.14, 0, 0.0))
        trident.cone(last, last + Vector((side * 0.02, 0, 0.22)), 0.025, 0.002, "stone_sea", 4, 0.35)

    barnacles(trident, Vector((0, 0, 0.02)), Vector((0.12, 0.03, 0.03)), 8, dice)
    trident.finish()


def bandit_captain() -> None:
    dice = random.Random(23)
    hat = Piece("Head", "hat")
    crown = Vector((0.0, 0.01, 1.80))
    hat.ball(crown + Vector((0, 0, 0.035)), (0.11, 0.12, 0.075), "felt", turned(x=-6.0), 2)
    hat.band(crown, (0.115, 0.125), -0.02, 0.03, 0.006, "leather", turned(x=-6.0), sides=20)
    outline = []

    for i in range(36):  # the brim, turned up into three corners (a tricorn)
        around = math.tau * i / 36
        corner = abs(math.cos(1.5 * (around + math.pi / 2)))
        out = 0.19 + 0.04 * corner
        outline.append(crown + Vector((math.cos(around) * out, math.sin(around) * out, -0.018 + 0.09 * corner ** 2)))

    inner = [crown + Vector((math.cos(math.tau * i / 36) * 0.11, math.sin(math.tau * i / 36) * 0.12, -0.02)) for i in range(36)]
    hat.sheet([inner + inner[:1], outline + outline[:1]], "felt", 0.008)
    rows = []

    for step in range(8):  # the plume over the left corner, curling back
        share = step / 7
        spine = crown + Vector((0.12 + 0.04 * share, 0.02 + 0.22 * share, 0.06 + 0.16 * math.sin(share * 2.4)))
        rows.append([spine + Vector((w * (1.0 - share * 0.6), 0, 0)) for w in (-0.04, 0.0, 0.04)])

    hat.sheet([list(row) for row in zip(*rows)], "plume", 0.004)
    hat.finish()

    patch = Piece("Head", "patch")
    patch.ball(Vector((-0.032, -0.088, 1.70)), (0.024, 0.008, 0.02), "felt", turned(z=12.0), 1)
    patch.band(Vector((0.0, 0.01, 1.715)), (0.098, 0.112), -0.004, 0.004, 0.003, "felt", turned(x=-8.0, y=14.0), sides=20)
    patch.finish()

    chest = Piece("spine_03", "bandolier")
    chest.band(Vector((0.0, 0.01, 1.30)), (0.20, 0.155), -0.022, 0.022, 0.012, "leather", turned(y=38.0), sides=24)

    for i in range(5):
        share = i / 4
        spot = Vector((-0.12 + 0.24 * share, -0.17, 1.17 + 0.25 * share))
        chest.box(spot, (0.04, 0.03, 0.05), "leather", turned(y=38.0), 0.006)
        chest.cone(spot + Vector((0, -0.01, 0.025)), spot + Vector((0, -0.012, 0.09)), 0.008, 0.006, "edge", 6)

    chest.finish()

    sash = Piece("pelvis", "sash")
    sash.band(Vector((0.0, 0.02, 1.03)), (0.175, 0.15), -0.04, 0.04, 0.01, "sash", turned(x=4.0), sides=24)
    rows = [[Vector((0.14 + w, -0.10 - 0.02 * share, 1.0 - 0.32 * share)) for w in (-0.035, 0.035)] for share in
            (0.0, 0.33, 0.66, 1.0)]
    sash.sheet([list(row) for row in zip(*rows)], "sash", 0.004)
    sash.finish()

    shoulder = Piece("upperarm_l", "pauldron")
    centre = Vector((0.22, 0.04, 1.52))

    for layer in range(3):
        shoulder.ball(centre + Vector((0.03 * layer, 0.0, -0.04 * layer)), (0.11 - 0.008 * layer, 0.115, 0.05),
                      "iron" if layer % 2 == 0 else "brass", turned(y=26.0), 2)

    shoulder.finish()


BUILDERS = {
    "goblin_king": goblin_king,
    "mine_foreman": mine_foreman,
    "alpha_wolf": alpha_wolf,
    "elder_boar": elder_boar,
    "mire_slime": mire_slime,
    "sunken_guard": sunken_guard,
    "bandit_captain": bandit_captain,
}


def main() -> None:
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(BUILDERS)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    for name in wanted:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        BUILDERS[name]()
        path = OUT_DIR / f"trappings_{name}.glb"
        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_apply=True, export_animations=False)
        faces = sum(len(polygon.vertices) - 2 for mesh in bpy.data.meshes for polygon in mesh.polygons)
        print(f"BUILT {path.name}: {len(bpy.data.objects)} pieces, {faces} triangles, {path.stat().st_size // 1024} KB")


main()
