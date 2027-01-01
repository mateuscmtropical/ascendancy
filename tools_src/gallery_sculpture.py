"""What stands on the pedestals of the long gallery (build_dungeon_kit_gallery.py): the creatures and the armours of this
very game, held in one instant of a clip of theirs and cast in one stuff, with what they have in their hands.

A shape is (points, faces, hollow), as in dungeon_remains.py, in Blender's axes: its front to -Y, its feet on z = 0.
"""

from pathlib import Path

import numpy as np

from build_dungeon_kit_hearth import spun
from build_dungeon_kit_sworn import moulded
from clip_sheet import GRIPS, ROOT, Glb, posed
from stone_figures import STANDING, WEAPONS, joined, moved, severed, welded

CREATURES = ROOT / "art/creatures"
ARMOR_MOVES = ROOT / "art/animations/armor_moves.glb"
# how a staff lies in the hand: upright, and not as a blade does (LivingArmorModel)
STAFF_HOLD = np.array([[0.0, 0.0, 1.0], [0.0, 1.0, 0.0], [-1.0, 0.0, 0.0]])
CELL = 0.016  # of the net that a cast is made coarser with: nobody counts its rivets
FOOT = [(0.16, -0.05), (0.16, 0.10), (0.13, 0.14), (0.10, 0.16), (0.05, 0.19), (0.02, 0.24), (0.0, 0.27)]
HEAD = [(0.0, 0.0), (0.03, 0.02), (0.06, 0.06), (0.11, 0.08), (0.13, 0.10), (0.13, 0.16), (0.11, 0.18)]


def cast(body: Path, library: Path | None, clip: str, seconds: float, arms: dict = {}, left_out: tuple = (), cell: float = CELL) -> tuple:
    """A creature in that instant of its clip, or as it was modelled, without one. arms: {hand: (weapon, how it is held)}; left_out: materials nobody casts."""
    source = Glb(body)
    tracks = (source if library == body else Glb(library)).clip(clip)[0] if library else {}
    world = posed(source, tracks, seconds)
    shapes = []

    for node in (node for node in source.nodes if "mesh" in node):
        for piece in source.json["meshes"][node["mesh"]]["primitives"]:
            if source.json["materials"][piece["material"]]["name"] not in left_out:
                shapes.append(_skinned(source, piece, node["skin"], world))

    for hand, (weapon, hold) in arms.items():
        shapes.append(_held(WEAPONS / f"{weapon}.glb", world[source.by_name[hand]], GRIPS[hand][0] if hold is None else hold, GRIPS[hand][1]))

    points, faces, hollow = moved(coarser(joined(shapes), cell), STANDING, (0.0, 0.0, 0.0))

    return points - (0.0, 0.0, points[:, 2].min()), faces, hollow


def _skinned(source: Glb, piece: dict, skin: int, world: list) -> tuple:
    held = {key: source.read(piece["attributes"][key]) for key in ("POSITION", "NORMAL", "JOINTS_0", "WEIGHTS_0")}
    kept, faces = welded(held["POSITION"], held["NORMAL"], source.read(piece["indices"])[:, 0].astype(int).reshape(-1, 3))
    joints = source.json["skins"][skin]
    inverse = source.read(joints["inverseBindMatrices"]).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1)
    carried = np.stack([world[joint] for joint in joints["joints"]]) @ inverse
    mixed = (carried[held["JOINTS_0"][kept].astype(int)] * held["WEIGHTS_0"][kept].astype(float)[..., None, None]).sum(1)

    return np.einsum("nij,nj->ni", mixed[:, :3, :3], held["POSITION"][kept].astype(float)) + mixed[:, :3, 3], faces, np.zeros(len(kept))


def _held(path: Path, hand: np.ndarray, hold: np.ndarray, palm: np.ndarray) -> tuple:
    """A weapon in the fist, its grip where the palm closes."""
    source = Glb(path)
    world = posed(source, {}, 0.0)
    grip = next((world[index][:3, 3] for index, node in enumerate(source.nodes) if "grip" in node.get("name", "").lower()), np.zeros(3))
    shapes = []

    for index, node in enumerate(source.nodes):
        for piece in source.json["meshes"][node["mesh"]]["primitives"] if "mesh" in node else ():
            places, ways = (source.read(piece["attributes"][key]).astype(float) for key in ("POSITION", "NORMAL"))
            kept, faces = welded(places, ways, source.read(piece["indices"])[:, 0].astype(int).reshape(-1, 3))
            there = places[kept] @ world[index][:3, :3].T + world[index][:3, 3]
            shapes.append((((there - grip) @ hold.T + palm) @ hand[:3, :3].T + hand[:3, 3], faces, np.zeros(len(kept))))

    return joined(shapes)


def coarser(shape: tuple, cell: float) -> tuple:
    """All that falls in one cell of a net is one vertex: the same figure with a fraction of its faces."""
    points, faces, hollow = shape
    _, where = np.unique(np.floor(points / cell).astype(int), axis=0, return_inverse=True)
    where = where.reshape(-1)
    count = np.bincount(where)
    merged = np.stack([np.bincount(where, points[:, axis]) / count for axis in range(3)], 1)
    faces = where[np.asarray(faces)]
    faces = faces[(faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 2] != faces[:, 0])]
    # the same triangle twice is one, whatever corner it starts from
    first = faces.argmin(1)
    faces = np.unique(np.stack([np.take_along_axis(faces, ((first + step) % 3)[:, None], 1)[:, 0] for step in range(3)], 1), axis=0)

    return merged, faces, np.bincount(where, hollow) / count


def bust(role: str) -> tuple:
    """One of the armours from the breast up, its arms cut at the shoulder, on a turned foot: what a sculptor sells."""
    points, faces, hollow = cast(CREATURES / f"living_armor/living_armor_{role}.glb", None, "", 0.0, {}, ("M_ArmorEyes",), 0.010)
    # without what hangs on its back
    faces = np.asarray(faces)
    faces = faces[(points[faces][:, :, 1] < 0.17).all(1)]
    shape = points - (0.0, 0.0, points[:, 2].max() - 0.84), faces, hollow
    for way, far in (((0.0, 0.0, -1.0), -0.26), ((0.93, 0.0, -0.37), 0.094), ((-0.93, 0.0, -0.37), 0.094)):
        shape = severed(shape, way, far, 0.002, 0.05)
    within = _round([(0.02, 0.235), (0.105, 0.245), (0.140, 0.29), (0.148, 0.37), (0.120, 0.45), (0.050, 0.50)], (1.22, 0.78))
    foot = _round([(0.122, 0.0), (0.125, 0.025), (0.108, 0.042), (0.066, 0.055), (0.052, 0.085), (0.058, 0.13), (0.085, 0.18), (0.118, 0.225), (0.130, 0.255)], (1.0, 1.0))

    return joined([shape, within, foot])


def _round(profile: list, wide: tuple) -> tuple:
    points, faces, _ = spun([(max(radius, 0.001), height) for radius, height in profile], 20)

    return points * (*wide, 1.0), faces, np.zeros(len(points))


def standing_on(shape: tuple, size: float, place: tuple, turn: float = 0.0) -> tuple:
    """Grown, turned (degrees, to its left) and put there, its middle over the middle of what it stands on."""
    points, faces, hollow = shape
    middle = np.append((points[:, :2].min(0) + points[:, :2].max(0)) / 2.0, 0.0)
    angle = np.radians(turn)
    about = np.array([[np.cos(angle), -np.sin(angle), 0.0], [np.sin(angle), np.cos(angle), 0.0], [0.0, 0.0, 1.0]])

    return moved((points - middle, faces, hollow), about, place, size)


def pedestal(half: tuple, tall: float, steps: tuple = (4, 4)) -> tuple:
    """A moulded block, its foot and its head wider than it."""
    return moulded(half, [(out, high) for out, high in FOOT] + [(out, tall - HEAD[-1][1] + high) for out, high in HEAD], steps)
