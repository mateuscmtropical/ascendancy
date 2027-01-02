"""Knights of stone for the dungeon kits (build_dungeon_kit_sworn.py): the very armour that walks the keep
(art/creatures/living_armor/), put in a pose by armor_body.py and then worn, broken and shaded like something a mason
left there; and the weapons of the game (art/weapons/) as they are, for the racks and the walls.

A shape here is (points, faces, hollow), as in dungeon_remains.py, so Remains shades it with whatever stands near it.
Poses are made in the axes of the body (+Z ahead, +X its left, +Y up) and handed over in Blender's (-Y ahead, +Z up).
"""

import numpy as np

from armor_body import Sources, faced, fist, held, turn_of
from clip_poses import about, carried, times
from clip_sheet import ROOT, Glb, matrix
from dungeon_bones import unit
from dungeon_remains import Remains, noise, ways_of

ARMOUR = ROOT / "art/creatures/living_armor/living_armor_warrior.glb"
WEAPONS = ROOT / "art/weapons"
STANDING = np.array([[1.0, 0.0, 0.0], [0.0, 0.0, -1.0], [0.0, 1.0, 0.0]])  # body to Blender, on its feet
LYING = np.eye(3)  # on its back, the head to +Y
CAPTAINS = "espada_do_capitao"
GRIP = (-0.07, 0.07)  # of that sword, along its blade
NOT_CARVED = ("M_ArmorEyes",)
CLOTH = "M_ArmorCloth"
NECK = 1.535  # how high the rim of the helm is on a knight who stands
HELM_SLOTS = {"M_ArmorPlate": "M_ArmorPlate", "M_ArmorRim": "M_ArmorRim", "M_ArmorVoid": "dark", CLOTH: "cloth"}


def welded(points: np.ndarray, normals: np.ndarray, faces: np.ndarray) -> tuple:
    """(which vertex each kept one was, faces): one vertex where the surface goes on smooth, two where it has an edge."""
    key = np.round(np.hstack([points * 4000.0, normals * 6.0])).astype(int)
    _, kept, where = np.unique(key, axis=0, return_index=True, return_inverse=True)
    faces = where.reshape(-1)[faces]
    faces = faces[(faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 2] != faces[:, 0])]

    return kept, faces


def without_studs(points: np.ndarray, faces: np.ndarray, size: float = 0.022, above_: float = 1.55) -> np.ndarray:
    """No rivets on the helm: a mason would not carve them, and from near they stand off it."""
    _, place = np.unique(np.round(points * 2000.0).astype(int), axis=0, return_inverse=True)
    place = place.reshape(-1)
    corners = place[faces]
    label = np.arange(place.max() + 1)

    while True:
        least = label[corners].min(1)
        found = label.copy()
        np.minimum.at(found, corners.reshape(-1), np.repeat(least, 3))
        if (found == label).all():
            break
        label = found

    low, high = np.full((len(label), 3), 9.0), np.full((len(label), 3), -9.0)
    np.minimum.at(low, label[place], points)
    np.maximum.at(high, label[place], points)
    stud = ((high - low).max(1) < size) & (low[:, 1] > above_)

    return faces[~stud[label[corners[:, 0]]]]


class Armour:
    """The mesh of the warrior, ready to be put in any pose."""

    def __init__(self) -> None:
        self.sources = Sources()
        self.body = Glb(ARMOUR)
        skin = self.body.json["skins"][0]
        self.joints = [self.body.nodes[joint]["name"] for joint in skin["joints"]]
        self.inverse = self.body.read(skin["inverseBindMatrices"]).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1)
        self.parts = []

        for piece in self.body.json["meshes"][0]["primitives"]:
            name = self.body.json["materials"][piece["material"]]["name"]
            held_ = {key: self.body.read(index) for key, index in piece["attributes"].items()}
            kept, faces = welded(held_["POSITION"], held_["NORMAL"], self.body.read(piece["indices"])[:, 0].astype(int).reshape(-1, 3))
            if name not in NOT_CARVED:
                points = held_["POSITION"][kept].astype(float)
                self.parts.append((name, points, held_["JOINTS_0"][kept].astype(int), held_["WEIGHTS_0"][kept].astype(float), without_studs(points, faces)))

    def cloth(self) -> dict:
        """Which vertices of the cloth are of the cloak, of the tabard and of the plume: masks over shapes()[CLOTH]."""
        points = next(points for name, points, *_ in self.parts if name == CLOTH)
        plume = points[:, 1] > 1.62

        return {"plume": plume, "cloak": ~plume & (points[:, 2] < -0.12), "tabard": ~plume & (points[:, 2] > 0.06) & (points[:, 1] < 1.05)}

    def shapes(self, pose, axes: np.ndarray) -> dict:
        """material: (points, faces, hollow) of the armour in that pose."""
        places, turns = pose.world()
        world = np.stack([matrix(places[pose.rig.at[name]], turns[pose.rig.at[name]], np.ones(3)) for name in self.joints])
        carried = world @ self.inverse
        found = {}

        for name, points, bones, weights, faces in self.parts:
            mixed = (carried[bones] * weights[..., None, None]).sum(1)
            placed = np.einsum("nij,nj->ni", mixed[:, :3, :3], points) + mixed[:, :3, 3]
            found[name] = (placed @ axes.T, faces, np.zeros(len(points)))

        return found


# ---------- what time does to it ----------


def sway(points: np.ndarray, size: float) -> np.ndarray:
    """A soft push to one side and the other, the same for every vertex of a place."""
    return np.stack([noise(points[:, [1, 2, 0]] + 3.1, size), noise(points[:, [2, 0, 1]] - 1.7, size), noise(points + 7.3, size)], 1) - 0.5


def worn(shape: tuple, deep: float = 0.004) -> tuple:
    """Centuries of damp: no edge is where the mason left it."""
    points, faces, hollow = shape

    return points + sway(points, 0.05) * deep * 2.0 + sway(points, 0.016) * deep, faces, hollow


def past_the_break(points: np.ndarray, way: np.ndarray, far: float, rough: float, grain: float) -> np.ndarray:
    """How far each point is beyond a rough break across a unit way, `far` along it."""
    along = points @ way

    return along - far - (noise(points - np.outer(along, way), grain) - 0.5) * 2.0 * rough


def broken(shape: tuple, way, far: float, rough: float = 0.012, grain: float = 0.03, least: float = 1e-6) -> tuple:
    """A solid struck off past a plane across `way`: what was beyond is pressed onto the break, and so closes it; what
    would be smaller than `least` (square metres) there is left out."""
    points, faces, hollow = shape
    faces, over = np.asarray(faces), past_the_break(points, way := unit(way), far, rough, grain)
    points = points - np.outer(np.maximum(over, 0.0), way)
    corners = points[faces]
    wide = np.linalg.norm(np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]), axis=1) / 2.0

    return points, faces[(over[faces] <= 0.0).any(1) | (wide > least)], np.maximum(hollow, np.where(over > 0.0, 0.2, 0.0))


def severed(shape: tuple, way, far: float, rough: float = 0.012, grain: float = 0.03) -> tuple:
    """The same of a shell: what was beyond is gone, and the hole is for a scar to close."""
    points, faces, hollow = shape
    faces, over = np.asarray(faces), past_the_break(points, way := unit(way), far, rough, grain)

    return points - np.outer(np.maximum(over, 0.0), way), faces[(over[faces] <= 0.0).any(1)], hollow


def scar(wide: float, tall: float, seed: int, chips: int = 16, deep: float = 0.02, lip: float = 0.05) -> tuple:
    """Where stone was struck off: flakes at odds with one another, seen from -Y, in a round of half `wide` by half `tall`;
    its rim goes `lip` back into what it closes."""
    random = np.random.default_rng(seed)
    spots = np.sqrt(random.uniform(0.02, 1.0, chips))[:, None] * np.stack([np.cos(way := random.uniform(0, 2 * np.pi, chips)), np.sin(way)], 1)
    tilts, offs = random.normal(0.0, deep * 1.3, (chips, 2)), random.uniform(-deep, deep, chips) * 0.5
    rings, sides = np.array([0.0, 0.16, 0.32, 0.48, 0.64, 0.80, 0.93, 1.0, 1.02]), 26
    points = []

    for share in rings:
        turn = 2.0 * np.pi * (np.arange(sides) + 0.5 * (len(points) % 2)) / sides
        flat = share * np.stack([np.cos(turn), np.sin(turn)], 1) + random.normal(0.0, 0.022 if 0.0 < share < 1.0 else 0.0, (sides, 2))
        near = np.linalg.norm(flat[:, None] - spots[None], axis=2).argmin(1)
        back = offs[near] + ((flat - spots[near]) * tilts[near]).sum(1) + deep * 1.2 * (1.0 - share**2)
        back = back if share < 1.01 else np.full(sides, lip)
        points.append(np.stack([flat[:, 0] * wide, back, flat[:, 1] * tall], 1))

    faces = [[r * sides + i, r * sides + (i + 1) % sides, (r + 1) * sides + (i + 1) % sides, (r + 1) * sides + i] for r in range(len(rings) - 1) for i in range(sides)]
    points = np.concatenate(points)

    return points, [half for a, b, c, d in faces for half in ((a, c, b), (a, d, c))], np.full(len(points), 0.12)


def above(shape: tuple, high: float) -> tuple:
    """Without what the ground hides."""
    points, faces, hollow = shape
    faces = np.asarray(faces)

    return points, faces[(points[faces][:, :, 2] > high).any(1)], hollow


# ---------- poses ----------


def kneeling(sources: Sources) -> tuple:
    """On the right knee, both hands on the grip of a sword planted before him, the head bowed. Returns (pose, where the
    middle of the sword's grip is)."""
    rig = sources.rig
    pose = rig.rest.copy()
    hip, knee = 0.49, 0.082
    pose.shift((0.0, hip - pose.place("thigh_r")[1], 0.0))
    pose.bend("pelvis", (1, 0, 0), 0.10)
    faced(pose, 0.0, 0.24)
    thigh, calf = (float(np.linalg.norm(rig.places[rig.at[name]])) for name in ("calf_r", "foot_r"))
    _leg_down(pose, thigh, calf, knee)
    ball = np.array((0.165, rig.rest_world[0][rig.at["ball_l"]][1], 0.475))
    flat = times(about((0, 1, 0), 0.12), rig.rest_world[1][rig.at["foot_l"]])
    _foot(pose, "l", ball, flat, np.array((0.25, 0.1, 1.0)))
    grip = np.array((0.0, 0.865, 0.43))
    fist(sources, pose)
    held(pose, "r", grip + (0.0, 0.055, 0.0), np.array((-0.9, -0.55, -0.1)), turn_of((0.05, 1.0, 0.12), (0.80, 0.0, 0.60)))
    held(pose, "l", grip + (0.0, -0.052, 0.004), np.array((0.9, -0.60, -0.1)), turn_of((-0.05, 1.0, 0.12), (-0.80, 0.0, 0.60)))
    _look_down(pose, 0.52)

    return pose, grip


def _leg_down(pose, thigh: float, calf: float, knee: float) -> None:
    """The right knee on the ground, the toes tucked under."""
    hip = pose.place("thigh_r")
    down = hip[1] - knee
    there = hip + (-0.035, -down, np.sqrt(max(thigh**2 - down**2 - 0.035**2, 0.0)))
    rise = 0.172 - knee
    ankle = there + (0.0, rise, -np.sqrt(calf**2 - rise**2))
    pose.reach(("thigh_r", "calf_r", "foot_r"), ankle, there - (hip + ankle) / 2.0)
    rest = pose.rig.rest_world[1]
    pose.lay("foot_r", times(about((1, 0, 0), 1.02), rest[pose.rig.at["foot_r"]]))
    pose.lay("ball_r", times(about((1, 0, 0), 0.10), rest[pose.rig.at["ball_r"]]))


def _foot(pose, side: str, ball: np.ndarray, turn: np.ndarray, knee: np.ndarray) -> None:
    ankle = ball - carried(turn, pose.rig.places[pose.rig.at[f"ball_{side}"]])
    pose.reach((f"thigh_{side}", f"calf_{side}", f"foot_{side}"), ankle, knee)
    pose.lay(f"foot_{side}", turn)


def _look_down(pose, angle: float) -> None:
    rest = pose.rig.rest_world[1]

    for bone, share in (("neck_01", 0.55), ("Head", 1.0)):
        pose.lay(bone, times(about((1, 0, 0), angle * share), rest[pose.rig.at[bone]]))


def at_rest(sources: Sources) -> tuple:
    """A knight on his own tomb: as if he stood, both hands on the sword that lies along him. Returns (pose, middle of
    the grip)."""
    rig = sources.rig
    pose = rig.rest.copy()
    rest = rig.rest_world[1]

    for side, out in (("l", 1.0), ("r", -1.0)):
        hip = pose.place(f"thigh_{side}")
        turn = times(about((0, 1, 0), 0.30 * out), times(about((1, 0, 0), 0.35), rest[rig.at[f"foot_{side}"]]))
        pose.reach((f"thigh_{side}", f"calf_{side}", f"foot_{side}"), np.array((0.105 * out, 0.088, hip[2] + 0.01)), np.array((0.35 * out, 0.0, 1.0)))
        pose.lay(f"foot_{side}", turn)

    grip = np.array((0.0, 1.16, 0.235))
    fist(sources, pose)
    held(pose, "r", grip + (0.0, 0.052, 0.0), np.array((-0.9, -0.5, -0.25)), turn_of((0.02, 1.0, 0.0), (0.97, 0.0, -0.22)))
    held(pose, "l", grip + (0.0, -0.052, 0.004), np.array((0.9, -0.5, -0.25)), turn_of((-0.02, 1.0, 0.0), (-0.97, 0.0, -0.22)))
    _look_down(pose, 0.42)

    return pose, grip


# ---------- the weapons of the game ----------


class Arms:
    """Models of art/weapons/ as they are: points, faces, drawing and colour of each material."""

    _known = {}

    @classmethod
    def of(cls, name: str) -> list:
        """[(material, points, faces, uv, colours)]; the blade runs along +Y from the hand at the origin."""
        if name not in cls._known:
            cls._known[name] = cls._read(Glb(WEAPONS / f"{name}.glb"))

        return cls._known[name]

    @staticmethod
    def _read(source: Glb) -> list:
        found = []

        for piece in (one for mesh in source.json["meshes"] for one in mesh["primitives"]):
            held_ = {key: source.read(index) for key, index in piece["attributes"].items()}
            faces = source.read(piece["indices"])[:, 0].astype(int).reshape(-1, 3)
            kept, faces_ = welded(np.hstack([held_["POSITION"], held_["TEXCOORD_0"] * 0.1]), held_["NORMAL"], faces)
            colours = held_["COLOR_0"][kept][:, :3].astype(float) if "COLOR_0" in held_ else np.ones((len(kept), 3))
            found.append((source.json["materials"][piece["material"]]["name"], held_["POSITION"][kept].astype(float), faces_, held_["TEXCOORD_0"][kept].astype(float), colours))

        return found


def helm() -> list:
    """The helm of the knights who walk the keep, in parts like those of Arms.of(): its rim about the origin, its crown to
    +Y, looking to +Z. Nobody is in it, so its eyes are out; the plume is the part in "cloth"."""
    source = Glb(ARMOUR)
    head = [source.nodes[joint]["name"] for joint in source.json["skins"][0]["joints"]].index("Head")
    found = []

    for piece in source.json["meshes"][0]["primitives"]:
        slot = HELM_SLOTS.get(source.json["materials"][piece["material"]]["name"])
        if slot is None:
            continue
        held_ = {key: source.read(index) for key, index in piece["attributes"].items()}
        faces = source.read(piece["indices"])[:, 0].astype(int).reshape(-1, 3)
        of_head = (held_["WEIGHTS_0"] * (held_["JOINTS_0"] == head)).sum(1) > 0.5
        faces = faces[of_head[faces].all(1)]
        used = np.unique(faces)
        places, drawing = held_["POSITION"][used].astype(float), held_["TEXCOORD_0"][used].astype(float)
        kept, faces = welded(np.hstack([places, drawing * 0.1]), held_["NORMAL"][used], np.searchsorted(used, faces))
        colours = held_["COLOR_0"][used][kept][:, :3].astype(float)
        found.append((slot, places[kept] - (0.0, NECK, 0.0), faces, drawing[kept], colours))

    return found


def stone_sword(long_grip: float = 2.0) -> tuple:
    """The captain's sword, all of one stuff, its grip made for two hands; the blade along +Y from the middle of it."""
    parts, points, faces = Arms.of(CAPTAINS), [], []

    for _, places, sides, _, _ in parts:
        places = places.copy()
        low, high = GRIP
        places[:, 1] += np.clip(places[:, 1], low, high) * (long_grip - 1.0)
        faces.append(sides + sum(len(one) for one in points))
        points.append(places)

    points = np.concatenate(points)

    return points, np.concatenate(faces), np.zeros(len(points))


# ---------- into a piece ----------


def moved(shape: tuple, turn: np.ndarray, place, size: float = 1.0) -> tuple:
    return np.asarray(shape[0]) * size @ np.asarray(turn).T + np.asarray(place, float), shape[1], shape[2]


def joined(shapes) -> tuple:
    points, faces, hollow = [], [], []

    for places, sides, deep in shapes:
        faces += [[int(index) + sum(map(len, points)) for index in side] for side in sides]
        points.append(np.asarray(places))
        hollow.append(np.asarray(deep))

    return np.concatenate(points), faces, np.concatenate(hollow)


def boxed(points: np.ndarray, side: list, metres: float) -> np.ndarray:
    """Where the corners of a face fall on a drawing of `metres`, seen along the axis the face looks to."""
    corners = points[side]
    way = np.abs(np.cross(corners[1] - corners[0], corners[2] - corners[0]))
    across, up = ((1, 2), (0, 2), (0, 1))[int(way.argmax())]

    return corners[:, [across, up]] / metres


class Carved(Remains):
    """Remains of stone: the drawing of the slot lies on every face, and what is hidden is darker."""

    METRES = 1.3
    DARKEST = 0.74

    def give(self, piece) -> None:
        known = [ways_of(points, [list(side) for side in faces]) for _, points, faces, _, _, _ in self.parts]
        crowd = self._crowd(np.concatenate([one[1] for one in known]), np.concatenate([one[2] for one in known]))

        for (slot, points, faces, hollow, tint, sharp), (ways, _, _) in zip(self.parts, known):
            closed = np.clip(crowd(points, ways) + 0.5 * hollow, 0.0, 1.0)
            hues = (1.0 - self.DARKEST * closed**0.9) * (0.86 + 0.26 * noise(points, 0.11)) * tint
            carve(piece, slot, points, faces, np.repeat(np.clip(hues, 0.0, 1.0)[:, None], 3, 1), not sharp, self.METRES)


def carve(piece, slot: str, points: np.ndarray, faces, hues: np.ndarray, smooth: bool, metres: float) -> None:
    verts = [piece.mesh.verts.new(tuple(float(one) for one in point)) for point in points]
    material = piece.slot(slot)

    for side in faces:
        face = piece.mesh.faces.new([verts[index] for index in side])
        face.material_index, face.smooth = material, smooth
        face.normal_update()
        for loop, index, spot in zip(face.loops, side, boxed(points, list(side), metres)):
            loop[piece.color] = (*(float(one) for one in hues[index]), 1.0)
            loop[piece.uv].uv = (float(spot[0]), float(spot[1]))


def lowest(name: str, turn: np.ndarray, size: float = 1.0, cut=None) -> float:
    """How high over its hand the lowest point of a weapon is, turned and cut like that."""
    shapes = [(points, faces, np.zeros(len(points))) for _, points, faces, _, _ in Arms.of(name)]
    placed = [moved(cut(shape) if cut else shape, turn, (0.0, 0.0, 0.0), size) for shape in shapes]

    return min(points[np.unique(faces)][:, 2].min() for points, faces, _ in placed if len(faces))


def hang(piece, name: str, turn: np.ndarray, place, size: float = 1.0, tint: float = 1.0, cut=None) -> None:
    """A weapon of the game in the piece, in its own materials. cut: what breaks it, a function of a shape."""
    lay(piece, Arms.of(name), turn, place, size, tint, cut)


def lay(piece, parts: list, turn: np.ndarray, place, size: float = 1.0, tint=1.0, cut=None) -> None:
    """Parts like those of Arms.of() and helm() in the piece. tint: how much of their colour is left, or a function that
    says so of the points where they are."""
    for material, points, faces, drawing, colours in parts:
        shape = (points, faces, np.zeros(len(points)))
        if cut is not None:
            shape = cut(shape)
        placed, faces, _ = moved(shape, turn, place, size)
        hues = np.clip(colours * (tint(placed) if callable(tint) else tint), 0.0, 1.0)
        verts = [piece.mesh.verts.new(tuple(float(one) for one in point)) for point in placed]
        slot = piece.slot(material)

        for side in faces:
            face = piece.mesh.faces.new([verts[index] for index in side])
            face.material_index, face.smooth = slot, True
            face.normal_update()
            for loop, index in zip(face.loops, side):
                loop[piece.color] = (*(float(one) for one in hues[index]), 1.0)
                loop[piece.uv].uv = (float(drawing[index][0]), 1.0 - float(drawing[index][1]))
