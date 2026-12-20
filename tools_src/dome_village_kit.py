"""Textures, materials and small carpentry shared by build_dome_village.py: board-and-batten walls, shingles,
windows with shutters, lambrequins (the cut-out wooden fringe under an eave), lathes.

Coordinates as in build_town_houses.py: u across the facade, d into the lot, z up; street toward -d."""

import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_town_houses import TEXTURE_DIR, WHITE, Builder, frame_at, load_image, map_uvs, srgb, textured_material  # noqa: E402

TEXTURE_SIZE = 512
BOARDS = 6  # tábuas por repetição da textura (2 m): 33 cm cada
SHINGLE_ROWS = 10
SHINGLE_COLUMNS = 12
BOARD_TILE = ("world", 2.0)
SHINGLE_TILE = ("world", 2.4)
ROOF_TILE = ("world", 1.5)
LEAF_PATH = TEXTURE_DIR.parent.parent / "nature" / "Leaf_Pine_C.png"
CROP_PATH = TEXTURE_DIR / "T_FarmCrops_BaseColor.png"
BARK_PATH = TEXTURE_DIR.parent.parent / "nature" / "Bark_NormalTree.png"


# ---------- textures ----------

def smooth_noise(generator, columns: int, rows: int):
    """Tileable value noise of TEXTURE_SIZE², 0..1, with `columns` x `rows` cells."""
    grid = generator.random((rows, columns))
    axis_v = numpy.arange(TEXTURE_SIZE) / TEXTURE_SIZE * rows
    axis_u = numpy.arange(TEXTURE_SIZE) / TEXTURE_SIZE * columns
    v0, u0 = axis_v.astype(int), axis_u.astype(int)
    fv, fu = axis_v - v0, axis_u - u0
    fv, fu = (fv * fv * (3 - 2 * fv))[:, None], (fu * fu * (3 - 2 * fu))[None, :]
    corner = lambda dv, du: grid[numpy.ix_((v0 + dv) % rows, (u0 + du) % columns)]  # noqa: E731

    return (corner(0, 0) * (1 - fu) + corner(0, 1) * fu) * (1 - fv) + (corner(1, 0) * (1 - fu) + corner(1, 1) * fu) * fv


def save_texture(name: str, rgb, is_color: bool) -> Path:
    path = TEXTURE_DIR / f"{name}.png"
    rgba = numpy.concatenate([numpy.clip(rgb, 0.0, 1.0), numpy.ones((TEXTURE_SIZE, TEXTURE_SIZE, 1))], axis=-1)
    image = bpy.data.images.new(name, TEXTURE_SIZE, TEXTURE_SIZE, alpha=False)

    image.colorspace_settings.name = "sRGB" if is_color else "Non-Color"
    image.pixels.foreach_set(rgba.astype(numpy.float32).ravel())
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()

    return path


def normal_from_height(height, strength: float):
    """Tangent-space normal map (OpenGL, +Y up) of a tileable height field."""
    slope_u = (numpy.roll(height, -1, axis=1) - numpy.roll(height, 1, axis=1)) * strength
    slope_v = (numpy.roll(height, -1, axis=0) - numpy.roll(height, 1, axis=0)) * strength
    normal = numpy.stack([-slope_u, -slope_v, numpy.ones_like(height)], axis=-1)

    return normal / numpy.linalg.norm(normal, axis=-1, keepdims=True) * 0.5 + 0.5


def board_wall_maps() -> tuple:
    """Vertical boards with a batten over each joint, near white so that the vertex colour paints them."""
    generator = numpy.random.default_rng(5)
    across = numpy.arange(TEXTURE_SIZE) / TEXTURE_SIZE * BOARDS
    board = across.astype(int)
    inside = across - board
    from_joint = numpy.minimum(inside, 1.0 - inside)
    batten = 1.0 - numpy.clip((from_joint - 0.09) / 0.025, 0.0, 1.0)
    shade = numpy.clip((from_joint - 0.09) / 0.07, 0.0, 1.0)
    board_value = generator.uniform(-0.05, 0.05, BOARDS)[board]
    grain = smooth_noise(generator, 96, 3) * 0.6 + smooth_noise(generator, 200, 6) * 0.4
    wear = smooth_noise(generator, 18, 5)
    value = 0.86 + numpy.where(batten > 0.5, 0.06, board_value)[None, :] + (grain - 0.5) * 0.14
    value = value - ((1.0 - shade) * (1.0 - batten))[None, :] * 0.3 - numpy.clip(wear - 0.72, 0.0, 1.0) * 0.5
    height = batten[None, :] * 1.0 + grain * 0.16

    return numpy.repeat(value[..., None], 3, axis=-1), normal_from_height(height, 1.4)


def shingle_maps() -> tuple:
    """Rows of hand-split shingles, each with its own value, darker under the butt of the row above."""
    generator = numpy.random.default_rng(9)
    up = numpy.arange(TEXTURE_SIZE) / TEXTURE_SIZE * SHINGLE_ROWS
    row = up.astype(int)
    rise = up - row
    across = numpy.arange(TEXTURE_SIZE)[None, :] / TEXTURE_SIZE * SHINGLE_COLUMNS + (row % 2)[:, None] * 0.5
    column = across.astype(int) % SHINGLE_COLUMNS
    inside = across - across.astype(int)
    gap = numpy.clip((numpy.minimum(inside, 1.0 - inside) - 0.03) / 0.04, 0.0, 1.0)
    tone = generator.uniform(-0.13, 0.11, (SHINGLE_ROWS, SHINGLE_COLUMNS))[row[:, None], column]
    grain = smooth_noise(generator, 128, 8)
    under = numpy.clip((1.0 - rise) / 0.22, 0.0, 1.0)[:, None]
    butt = numpy.clip(rise / 0.07, 0.0, 1.0)[:, None]
    value = (0.8 + tone + (grain - 0.5) * 0.18) * (0.62 + 0.38 * under) * (0.6 + 0.4 * gap) * (0.75 + 0.25 * butt)
    height = (1.0 - rise)[:, None] * 0.9 * gap + tone + grain * 0.1

    return numpy.repeat(value[..., None], 3, axis=-1), normal_from_height(height, 2.2)


def card_material(name: str, path: Path):
    """Plant card, cut out by alpha and seen from both sides."""
    material = textured_material(name, path, None, 0.95)
    nodes, links = material.node_tree.nodes, material.node_tree.links
    image_node = next(node for node in nodes if node.type == "TEX_IMAGE")
    cut = nodes.new("ShaderNodeMath")

    cut.operation = "GREATER_THAN"
    cut.inputs[1].default_value = 0.5
    links.new(image_node.outputs["Alpha"], cut.inputs[0])
    links.new(cut.outputs[0], nodes["Principled BSDF"].inputs["Alpha"])
    material.use_backface_culling = False

    return material


class WoodBuilder(Builder):
    """Town Builder plus the two loose faces this village needs."""

    def cell(self, corners: list, tint: tuple):
        """One polygon given by its corners (the painted cells of the egg); repeated corners are dropped."""
        cell_bmesh = bmesh.new()
        points = [corner for index, corner in enumerate(corners) if (Vector(corner) - Vector(corners[index - 1])).length > 1e-4]
        cell_bmesh.faces.new([cell_bmesh.verts.new(point) for point in points])

        return self._link(cell_bmesh, "paint", tint, None, Matrix.Identity(4), recalc_normals=False)

    def leaf_card(self, root, out, size: float, tint: tuple):
        """Leaf card growing from `root` along `out`, lit as part of a ball: its normals point outward."""
        across = out.cross(Vector((0.0, 0.0, 1.0))).normalized() * size * 0.5

        return self.card(root, across, out * size, (0.1, 0.03, 0.9, 0.97), "leaf", tint, out + Vector((0.0, 0.0, 0.8)))

    def card(self, root, across, rise, cut: tuple, material_key: str, tint: tuple, normal):
        """Plant card standing on `root`: half width `across`, height `rise`, `cut` = (u, v, u, v) of its picture."""
        points = [root - across, root + across, root + across + rise, root - across + rise]
        card_bmesh = bmesh.new()
        card = card_bmesh.faces.new([card_bmesh.verts.new(point) for point in points])
        uv_layer = card_bmesh.loops.layers.uv.verify()

        for loop, uv in zip(card.loops, ((cut[0], cut[1]), (cut[2], cut[1]), (cut[2], cut[3]), (cut[0], cut[3]))):
            loop[uv_layer].uv = uv

        piece = self._link(card_bmesh, material_key, tint, ("keep",), Matrix.Identity(4), recalc_normals=False)
        piece.data.normals_split_custom_set([normal.normalized()] * 4)

        return piece


def make_builder(name: str) -> Builder:
    """A town Builder with the wooden materials of this village added."""
    b = WoodBuilder(name)

    for key, maps in {"BoardWall": board_wall_maps, "WoodShingles": shingle_maps}.items():
        color, normal = maps()
        paths = save_texture(f"T_{key}_BaseColor", color, True), save_texture(f"T_{key}_Normal", normal, False)
        b.materials[key] = textured_material(f"M_{key}", paths[0], paths[1], 0.9)

    b.materials["bark"] = textured_material("M_TallBark", BARK_PATH, None, 0.95)
    b.materials["leaf"] = card_material("M_TuftLeaf", LEAF_PATH)
    b.materials["crop"] = card_material("M_WheatCard", CROP_PATH)
    b.materials["blade"] = card_material("M_WheatBlade", CROP_PATH)

    for material in b.materials.values():
        material.use_backface_culling = material.name not in ("M_TuftLeaf", "M_WheatCard", "M_WheatBlade")

    return b


# ---------- carpentry ----------

def boards(piece, sideways: bool = False):
    """Board texture on a wall piece; sideways lays the boards flat (log wall)."""
    piece["uv"] = json.dumps(BOARD_TILE)

    if sideways:
        map_uvs(piece)

        for item in piece.data.uv_layers[0].data:
            item.uv = (item.uv[1], item.uv[0])

        piece["uv"] = '["keep"]'

    return piece


def wall(b: Builder, minimum: tuple, maximum: tuple, tint: tuple, frame: Matrix = None, sideways: bool = False):
    return boards(b.box(minimum, maximum, "BoardWall", tint, frame), sideways)


def lathe(b: Builder, profile: list, sides: int, material_key: str, tint: tuple, center: tuple = (0.0, 0.0), turn: float = None, smooth: bool = False, uv: tuple = None):
    """Surface of revolution around the vertical through `center`; profile is [(radius, z)] from the bottom up."""
    turn = math.pi / sides if turn is None else turn
    lathe_bmesh = bmesh.new()
    rings = [
        [lathe_bmesh.verts.new((center[0] + radius * math.sin(turn + math.tau * side / sides), center[1] - radius * math.cos(turn + math.tau * side / sides), z)) for side in range(sides)]
        for radius, z in profile
    ]

    for low, high in zip(rings, rings[1:]):
        for side in range(sides):
            lathe_bmesh.faces.new([low[side], low[(side + 1) % sides], high[(side + 1) % sides], high[side]])

    lathe_bmesh.faces.new(rings[-1])
    piece = b._link(lathe_bmesh, material_key, tint, uv, Matrix.Identity(4))

    for polygon in piece.data.polygons:
        polygon.use_smooth = smooth

    return piece


def fringe_profile(start: tuple, end: tuple, drop: float, tooth: float = 0.36) -> list:
    """Closed (u, z) outline of a lambrequin hanging under the line start -> end (start on the left)."""
    length = end[0] - start[0]
    count = max(1, round(length / tooth))
    shape = ((0.0, 0.42), (0.14, 0.5), (0.3, 0.86), (0.5, 1.0), (0.7, 0.86), (0.86, 0.5))
    line = lambda share: start[1] + (end[1] - start[1]) * share  # noqa: E731
    lower = [((index + across) / count, depth) for index in range(count) for across, depth in shape] + [(1.0, shape[0][1])]

    return [(start[0] + share * length, line(share) - drop * depth) for share, depth in lower] + [end, start]


def fringe(b: Builder, start: tuple, end: tuple, depth: float, tint: tuple, drop: float = 0.3, frame: Matrix = None) -> None:
    """A lambrequin seen from both sides, in the facade plane at d = depth."""
    profile = fringe_profile(start, end, drop)

    b.pane(profile, depth, "paint", tint, frame, facing=-1)
    b.pane(profile, depth + 0.012, "paint", tint, frame, facing=1)


def window(b: Builder, u: float, bottom: float, width: float, height: float, colors: dict, frame: Matrix = None, shutters: bool = True, flowers: bool = False, front: float = 0.0) -> None:
    """White-barred sash window on a wall whose face is d = front: frame, glass, bars, sill, plank shutters."""
    half, top = width / 2.0, bottom + height
    trim = colors["trim"]

    b.box((u - half - 0.11, front - 0.06, bottom - 0.1), (u + half + 0.11, front, top + 0.12), "paint", trim, frame)
    b.box((u - half, front - 0.08, bottom), (u + half, front - 0.05, top), "glass", WHITE, frame)

    for share in (-0.5, 0.0, 0.5):
        b.box((u + share * width * 0.66 - 0.02, front - 0.1, bottom), (u + share * width * 0.66 + 0.02, front - 0.08, top), "paint", WHITE, frame)

    for share in (0.25, 0.5, 0.75):
        b.box((u - half, front - 0.1, bottom + height * share - 0.02), (u + half, front - 0.08, bottom + height * share + 0.02), "paint", WHITE, frame)

    b.box((u - half - 0.18, front - 0.16, bottom - 0.16), (u + half + 0.18, front, bottom - 0.07), "paint", trim, frame)

    for side in (-1, 1) if shutters else ():
        middle = u + side * (half + 0.13 + width * 0.25)
        boards(b.box((middle - width * 0.25, front - 0.1, bottom - 0.04), (middle + width * 0.25, front - 0.03, top + 0.04), "BoardWall", colors["shutter"], frame))
        b.box((middle - width * 0.22, front - 0.13, bottom + height * 0.16), (middle + width * 0.22, front - 0.1, bottom + height * 0.26), "paint", colors["shutter"], frame)
        b.box((middle - width * 0.22, front - 0.13, bottom + height * 0.74), (middle + width * 0.22, front - 0.1, bottom + height * 0.84), "paint", colors["shutter"], frame)

    if flowers:
        flower_box(b, u, bottom - 0.16, width + 0.2, frame, front)


def flower_box(b: Builder, u: float, top: float, width: float, frame: Matrix = None, front: float = 0.0) -> None:
    """Wooden box full of red geraniums under a window."""
    b.box((u - width / 2.0, front - 0.34, top - 0.26), (u + width / 2.0, front - 0.02, top - 0.02), "paint", srgb("7A4B2E"), frame)
    count = max(3, round(width / 0.3))

    for index in range(count):
        center = u - width / 2.0 + width * (index + 0.5) / count
        b.sphere((center, front - 0.18, top + 0.05), 0.17, "paint", srgb("3F7A35"), (1.0, 0.95, 0.8), frame, 6)
        b.sphere((center + 0.05 * (-1) ** index, front - 0.25, top + 0.17), 0.085, "paint", srgb(("D8342F", "E8607A")[index % 2]), WHITE, frame, 5)


def door(b: Builder, u: float, bottom: float, width: float, height: float, colors: dict, frame: Matrix = None, front: float = 0.0) -> None:
    """Two-leaf panelled door with a glazed transom."""
    half, top = width / 2.0, bottom + height

    b.box((u - half - 0.14, front - 0.07, bottom), (u + half + 0.14, front, top + 0.5), "paint", colors["trim"], frame)
    b.box((u - half, front - 0.09, top + 0.08), (u + half, front - 0.06, top + 0.38), "glass", WHITE, frame)
    b.box((u - half, front - 0.1, bottom), (u + half, front - 0.06, top), "paint", colors["door"], frame)

    for side in (-1, 1):
        b.box((u + side * half * 0.5 - half * 0.34, front - 0.13, bottom + 0.2), (u + side * half * 0.5 + half * 0.34, front - 0.1, bottom + height * 0.42), "paint", colors["shutter"], frame)
        b.box((u + side * half * 0.5 - half * 0.34, front - 0.13, bottom + height * 0.5), (u + side * half * 0.5 + half * 0.34, front - 0.1, top - 0.16), "paint", colors["shutter"], frame)

    b.box((u - 0.02, front - 0.14, bottom), (u + 0.02, front - 0.1, top), "paint", colors["trim"], frame)
    b.sphere((u + 0.12, front - 0.15, bottom + 1.0), 0.05, "metal", srgb("C9A24A"), WHITE, frame, 6)


def steps(b: Builder, u: float, width: float, top: float, front: float, count: int = 3) -> None:
    """Stone steps down from `top` toward the street, starting at d = front."""
    for index in range(count):
        height = top * (count - index) / (count + 1)
        b.box((u - width / 2.0, front - 0.32 * (index + 1), 0.0), (u + width / 2.0, front - 0.32 * index, height), "stone", srgb("B8AFA0"))


def valance(b: Builder, start: float, end: float, top: float, depth: float, tint: tuple) -> None:
    """Board with the corners cut in a curve, between two porch posts."""
    span = end - start
    curve = [(start, top - 0.62), (start + 0.1, top - 0.44), (start + 0.3, top - 0.3), (start + 0.55, top - 0.24)]
    profile = curve + [(start + end - u, z) for u, z in reversed(curve)] + [(end, top), (start, top)]

    if span > 1.2:
        b.pane(profile, depth, "paint", tint, facing=-1)
        b.pane(profile, depth + 0.05, "paint", tint, facing=1)


__all__ = ["BOARD_TILE", "ROOF_TILE", "SHINGLE_TILE", "WHITE", "boards", "door", "flower_box", "frame_at", "fringe", "lathe", "make_builder", "srgb", "steps", "valance", "wall", "window"]
