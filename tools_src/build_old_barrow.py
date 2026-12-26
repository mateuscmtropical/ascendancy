"""Old Barrow, the hill that walks: a glyptodon the size of a small hill, with a fair lashed to her back.

Run: blender --background --python tools_src/build_old_barrow.py [-- --preview <folder>] [--only shell,head]
Writes one glTF per rigid part into art/old_barrow/; features/barrow/barrow_body.gd hangs them on her joints and
moves them. Everything is made here (no source mesh): bodies are blended distance fields, the shell is a dome cut in
bony plates, the fair is planks, logs and rope from the camp kit.

Game axes, metres: she walks towards +z; y = 0 is the ground under her when she stands."""

import json
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import barrow_kit as kit  # noqa: E402
import outlaw_camp_kit as camp  # noqa: E402
from barrow_kit import Part, ball, blend, bone, carve, join, mix, step, wobble  # noqa: E402
from barrow_wares import wares  # noqa: E402
from build_town_houses import srgb  # noqa: E402

HALF_WIDTH, FRONT, REAR = 12.0, 16.0, 17.0
RIM, RISE = 6.2, 10.4
PLATE = 1.75
DECK_Y = 17.0
DECK_HALF = (5.6, 7.0)
LANDING_Y = 13.2
LANDING = (-3.0, 6.6, -14.0, -12.0)
TAIL_TOP = (9.3, -19.0)
WOOD = [srgb(tone) for tone in ("D9B48A", "C49C70", "E6C69C")]
ROPE = srgb("B99B66")
# Plant of the floor (WildsFlora.Kind) -> how many, sizes, room it needs and how mossy the spot must be. Trees first.
GREENS = {
    "BROADLEAF_SLIM": (4, (0.34, 0.46), 5.0, 0.55),
    "BUSH": (26, (0.7, 1.25), 1.1, 0.45),
    "FLOWER_BUSH": (16, (0.7, 1.15), 1.1, 0.5),
    "FLOWER_TALL": (20, (0.3, 0.45), 0.5, 0.5),
    "FLOWER_SMALL": (44, (0.32, 0.52), 0.4, 0.45),
    "GRASS_WISPY": (110, (0.6, 1.05), 0.2, 0.42),
}
WOODY = ("BROADLEAF_SLIM", "BUSH", "FLOWER_BUSH")


# ---------- shell ----------

def rim_at(angle: float) -> float:
    """The rim arches over the neck and over the root of the tail."""
    turn = (angle + math.pi) % math.tau - math.pi

    return RIM + 2.6 * math.exp(-((turn / 0.26) ** 2)) + 3.4 * math.exp(-(((abs(turn) - math.pi) / 0.2) ** 2))


def dome(angle: float, share: float) -> tuple:
    """Point of the shell: angle 0 = ahead, share 0 at the crown .. 1 at the rim. Steep ahead, a long slope behind."""
    ahead, aside = math.cos(angle), math.sin(angle)
    reach = FRONT if ahead > 0.0 else REAR
    behind = step(0.15, -0.75, ahead)
    profile = mixed((1.0 - share ** 2.8) ** 0.62, (1.0 - share ** 2.0) ** 0.8, behind)
    rim = rim_at(angle)

    return (HALF_WIDTH * share * aside, rim + (RIM + RISE - rim) * profile, reach * share * ahead)


def mixed(first: float, second: float, share: float) -> float:
    return first + (second - first) * share


def shell_y(x: float, z: float) -> float:
    share = min(0.99, math.hypot(x / HALF_WIDTH, z / (FRONT if z > 0.0 else REAR)))

    return dome(math.atan2(x / HALF_WIDTH, z / (FRONT if z > 0.0 else REAR)), share)[1]


def carved_under_stairs(x: float, y: float, z: float) -> float:
    """Smoothly depress the shell beneath the upper back stairs and landing so it never pokes through."""
    feather = 0.9
    stair_dist = math.hypot(max(abs(x) - 1.25, 0.0), max(-12.1 - z, z - (-6.7), 0.0))

    if stair_dist < feather:
        share = max(0.0, min(1.0, (z - (-6.75)) / (-11.9 - (-6.75))))
        ceil_y = mixed(DECK_Y - 0.1, LANDING_Y, share) - 0.24
        y = mixed(y, min(y, ceil_y), 1.0 - step(0.0, feather, stair_dist))

    land_feather = 0.5 if z > -11.85 and x > 1.3 else feather
    land_dist = math.hypot(max(-3.15 - x, x - 6.75, 0.0), max(-14.15 - z, z - (-11.85), 0.0))

    if land_dist < land_feather:
        y = mixed(y, min(y, LANDING_Y - 0.22), 1.0 - step(0.0, land_feather, land_dist))

    return y


def shell() -> None:
    model = Part("shell")
    model.reach, model.floor = 5.0, 0.36
    around, down = 336, 82
    shares = [math.sin(math.pi / 2.0 * (index + 1) / down) ** 0.92 for index in range(down)]
    surface = [dome(math.tau * step_at / 150, share) for share in shares[::2] for step_at in range(150)]
    bosses = [dome(math.tau * (index + 0.5) / 48, 0.985) for index in range(48)]
    plates = kit.Plates(surface, PLATE, 7, bosses)
    points, faces, marks = [], [], []

    def lay(point: tuple, out: Vector, is_under: bool = False) -> None:
        number, on_plate, near = plates.at(point)
        is_boss = number < plates.fixed
        lift = 0.3 * on_plate + 0.16 * math.exp(-((near / 0.4) ** 2)) - 0.09 * math.exp(-(((near - 0.52) / 0.12) ** 2))
        lift += (0.8 * max(0.0, 1.0 - near / 1.05) ** 1.4) if is_boss else 0.0
        # The crown is worn flat under the fair.
        lift *= 0.0 if is_under else 0.35 + 0.65 * step(0.0, 0.35, (RIM + RISE - point[1]) / RISE)
        lift += 0.16 * wobble(point, 0.35, 3.0) + 0.05 * wobble(point, 1.7, 9.0)
        moved = np.array(point) + np.array(out) * lift
        if not is_under:
            moved[1] = carved_under_stairs(moved[0], moved[1], moved[2])
        points.append(tuple(moved))
        marks.append((number, on_plate, near, is_boss, is_under))

    def normal_at(angle: float, share: float) -> Vector:
        here = Vector(dome(angle, share))
        low, high = max(share - 0.01, 0.001), min(share + 0.01, 0.999)
        slope = Vector(dome(angle, high)) - Vector(dome(angle, low))
        turn = Vector(dome(angle + 0.02, share)) - here
        out = turn.cross(slope).normalized()

        return out if out.y >= -0.01 else -out

    lay((0.0, RIM + RISE, 0.0), Vector((0.0, 1.0, 0.0)))

    for share in shares:
        for index in range(around):
            angle = math.tau * index / around
            lay(dome(angle, share), normal_at(angle, min(share, 0.995)))

    # The lip rolls under and closes towards the belly.
    for scale, drop in ((1.004, -0.45), (0.98, -0.8), (0.9, -0.55), (0.72, 0.2)):
        for index in range(around):
            x, y, z = dome(math.tau * index / around, 1.0)
            lay((x * scale, y + drop, z * scale), Vector((0.0, -1.0, 0.0)), True)

    rings = down + 4
    faces += [[0, 1 + index, 1 + (index + 1) % around] for index in range(around)]
    faces += [
        [1 + ring * around + index, 1 + (ring + 1) * around + index, 1 + (ring + 1) * around + (index + 1) % around, 1 + ring * around + (index + 1) % around]
        for ring in range(rings - 1) for index in range(around)
    ]
    lookup = kit.KDTree(len(points))

    for index, point in enumerate(points):
        lookup.insert(blend(point), index)

    lookup.balance()

    def tint(point, normal) -> tuple:
        number, on_plate, near, is_boss, is_under = marks[lookup.find(point)[1]]
        height = (point[2] - RIM) / RISE
        tone = mix(kit.BONE[number % 4], kit.BONE[(number + 1) % 4], plates.tones[number])
        tone = mix(tone, kit.BONE[2], 0.6 * math.exp(-((near / 0.42) ** 2)))
        tone = mix(kit.GROOVE, tone, 0.12 + 0.88 * on_plate)
        # Moss runs down from the crown by the grooves and lies on whatever looks up.
        wet = wetness(point, on_plate)
        moss = mix(kit.MOSS[1], kit.MOSS[0], 0.5 + wobble(point, 0.45, 8.0))
        moss = mix(moss, kit.MOSS[2], max(0.0, wobble(point, 0.9, 12.0)))
        tone = mix(tone, moss, step(0.4, 0.62, wet) * step(-0.25, 0.2, normal[2]))
        tone = mix(tone, kit.MUD, 0.85 * step(0.13, -0.05, height + 0.09 * wobble(point, 0.6, 1.0)))

        return mix(tone, kit.GROOVE, 0.6) if is_under else tone

    model.body("shell", points, faces, tint)
    plant(points, faces, plates)
    print("SHELL", len(plates.seeds), "plates", model.finish(), "triangles")


def wetness(point: tuple, on_plate: float) -> float:
    """Where moss holds (Blender axes), about 0 on the bare rim to 1.4 at the crown: down the grooves first."""
    height = (point[2] - RIM) / RISE

    return height * 1.05 + 0.3 + 0.5 * wobble(point, 0.16, 5.0) + 0.3 * wobble(point, 0.7, 2.0) - 0.26 * on_plate


def is_built(x: float, z: float) -> bool:
    """Under the deck, the stairs, the landing or the perch: nothing grows there."""
    is_deck = (abs(x) / (DECK_HALF[0] + 0.3)) ** 2.6 + (abs(z) / (DECK_HALF[1] + 0.3)) ** 2.6 < 1.0
    is_stair = z < -5.0 and abs(x) < 1.7
    is_landing = LANDING[0] - 0.5 < x < LANDING[1] + 0.5 and -15.2 < z < LANDING[3] + 0.6

    return is_deck or is_stair or is_landing or (abs(x) < 2.6 and 6.0 < z < 12.4)


def plant(points: list, faces: list, plates: "kit.Plates") -> None:
    """Real plants of the floor rooted on the moss: greens.json, one [x, y, z, normal, turn, size] per plant."""
    tree = kit.BVHTree.FromPolygons([blend(point) for point in points], faces)
    chance = random.Random(11)
    found = {name: [] for name in GREENS}

    for name, (count, sizes, gap, least) in GREENS.items():
        for _ in range(6000):
            if len(found[name]) == count:
                break

            angle, share = chance.uniform(0.0, math.tau), math.sqrt(chance.uniform(0.08, 0.93))
            x, _, z = dome(angle, share)
            hit, normal, _, _ = tree.ray_cast(blend((x, 40.0, z)), Vector((0.0, 0.0, -1.0)))

            if hit is None or is_built(x, z) or normal[2] < 0.3 or wetness(hit, plates.at((x, hit[2], z))[1]) < least:
                continue

            spot = (x, hit[2], z)

            if any(math.dist(spot, other[:3]) < gap + other[7] * 0.5 * (name in WOODY) for kind in WOODY for other in found[kind]):
                continue

            found[name].append([round(value, 3) for value in (*spot, normal[0], normal[2], -normal[1], chance.uniform(0.0, math.tau), chance.uniform(*sizes))])

    (kit.camp.OUTPUT_DIR / "greens.json").write_text(json.dumps(found, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
    print("GREENS", {name: len(spots) for name, spots in found.items()})


def belly() -> None:
    model = Part("belly")
    points, faces = kit.skin_of(
        lambda at: join(join(ball(at, (0, 6.6, 0), (8.6, 2.6, 13.6)), ball(at, (0, 6.7, 12.0), (4.6, 2.5, 4.6)), 2.0), ball(at, (0, 7.2, -13.6), (3.4, 2.2, 4.6)), 2.0),
        (-10, 3.0, -20), (10, 10.2, 18), 0.6,
    )
    model.body("skin", points, faces, kit.hide_tint(2.0, 0.0, True), 2600)
    print("BELLY", model.finish(), "triangles")


# ---------- head: origin at the neck joint ----------

def head() -> None:
    model = Part("head")
    model.reach = 1.6

    def field(at):
        near = at.copy()
        near[..., 0] = np.abs(near[..., 0])
        skull = join(ball(at, (0, 0.5, 1.1), (1.75, 1.6, 1.9)), ball(at, (0, -0.05, 3.1), (1.22, 1.12, 1.9)), 0.7)
        skull = join(skull, ball(at, (0, -0.2, 4.7), (1.08, 0.98, 0.75)), 0.5)
        skull = join(skull, ball(near, (1.22, -0.55, 1.75), (0.36, 0.85, 0.75)), 0.5)
        skull = join(skull, ball(near, (1.02, 1.0, 2.25), (0.6, 0.3, 0.85)), 0.25)
        skull = join(skull, bone(near, (1.45, 0.95, 0.5), (2.35, 1.35, 0.1), 0.42, 0.14), 0.25)
        skull = join(skull, bone(at, (0, 0.2, 0.4), (0, 0.1, -1.4), 1.6, 1.75), 0.5)
        skull = carve(skull, ball(near, (0.5, 0.18, 5.32), (0.24, 0.3, 0.34)), 0.12)
        skull = carve(skull, ball(near, (1.44, 0.52, 2.5), (0.36, 0.27, 0.46)), 0.14)
        # Bags under the eyes.
        skull = join(skull, bone(near, (1.24, 0.2, 2.1), (1.16, 0.18, 2.95), 0.13, 0.1), 0.12)

        return carve(skull, ball(at, (0, -1.35, 4.0), (0.85, 0.42, 1.9)), 0.18)

    points, faces = kit.skin_of(field, (-3.0, -2.6, -3.4), (3.0, 2.6, 6.0), 0.13)
    cap = [tuple(point) for point in points if point[1] > 0.9 and point[2] < 4.4 and abs(point[0]) < 1.5]
    plates = kit.Plates(cap, 0.62, 3)
    lifted = []

    for point in points:
        number, on_plate, near = plates.at(point)
        share = step(0.75, 1.15, point[1]) * step(1.55, 1.15, abs(point[0])) * step(4.6, 4.0, point[2])
        fold = 0.035 * math.sin(point[2] * 9.0 + 2.0 * point[1]) * step(1.2, -0.6, point[2])
        lifted.append(point * 1.0 + np.array((0.0, 0.13 * on_plate * share, 0.0)) + point / 3.0 * fold)

    hide = kit.hide_tint(6.0, -1e9, True)

    def tint(at, normal) -> tuple:
        point = (at[0], at[2], -at[1])
        number, on_plate, _near = plates.at(point)
        share = step(0.75, 1.15, point[1]) * step(1.55, 1.15, abs(point[0])) * step(4.6, 4.0, point[2])
        plate = mix(kit.GROOVE, kit.BONE[number % 4], 0.15 + 0.85 * on_plate)
        tone = mix(hide(at, normal), plate, share)
        moss = mix(kit.MOSS[1], kit.MOSS[2], 0.5 + wobble(point, 1.2, 3.0))
        tone = mix(tone, moss, 0.9 * step(0.05, 0.4, wobble(point, 0.7, 7.0) + 0.5 * share - 0.25) * step(0.3, 0.8, normal[2]))

        return mix(tone, srgb("5A4636"), 0.75 * step(4.75, 5.3, point[2]))

    model.body("skin", lifted, faces, tint, 6500)

    for side in (-1, 1):
        eye(model, side)

    beard(model)
    print("HEAD", model.finish(), "triangles")


EYE = (1.2, 0.52, 2.5)
EYE_RADIUS = 0.33


def eye(model: Part, side: int) -> None:
    """Amber eye looking out and a little ahead, with an upper lid that code can also close (lid.gltf)."""
    center, gaze = Vector((EYE[0] * side, EYE[1], EYE[2])), Vector((0.9 * side, -0.04, 0.44)).normalized()
    points, faces = globe(center, EYE_RADIUS, 36, 48)
    points = [tuple(center + (Vector((0.0, 0.0, 1.0)).rotation_difference(gaze) @ (Vector((point[0], point[2], point[1])) - Vector((center.x, center.z, center.y))))) for point in points]

    def tint(at, _normal) -> tuple:
        toward = (Vector((at[0], at[2], -at[1])) - center).normalized().dot(gaze)
        ray = 0.5 + 0.5 * wobble(Vector((at[0], at[1], at[2])) * 14.0, 1.0)
        tone = mix(srgb("6A4A35"), mix(srgb("B4691C"), srgb("E0A63C"), ray), step(0.5, 0.58, toward))
        tone = mix(tone, srgb("4A2A10"), 0.7 * step(0.7, 0.56, toward))

        return mix(tone, srgb("120A06"), step(0.86, 0.885, toward))

    model.body("eye", points, faces, tint)


def globe(center, radius: float, rows: int, sides: int, top_only: bool = False) -> tuple:
    span = math.pi * (0.56 if top_only else 1.0)
    points = [
        tuple(Vector(center) + radius * Vector((math.sin(span * row / rows) * math.cos(math.tau * index / sides), math.cos(span * row / rows), math.sin(span * row / rows) * math.sin(math.tau * index / sides))))
        for row in range(rows + 1) for index in range(sides)
    ]
    faces = [[row * sides + index, row * sides + (index + 1) % sides, (row + 1) * sides + (index + 1) % sides, (row + 1) * sides + index] for row in range(rows) for index in range(sides)]

    return points, faces


def beard(model: Part) -> None:
    """Moss hanging from the cheeks and the chin side, in tapered locks."""
    generator = model.random

    for index in range(110):
        side = generator.choice((-1, 1))
        root = Vector((side * generator.uniform(0.75, 1.3), generator.uniform(-1.25, -0.75), generator.uniform(-0.6, 3.2)))
        length, width = generator.uniform(0.5, 1.6), generator.uniform(0.05, 0.12)
        tone = mix(BEARD[0], BEARD[1], generator.random())
        lock(model, root, length, width, tone, generator.uniform(-0.3, 0.3))


BEARD = (srgb("3F5A28"), srgb("7D9142"))


def lock(model: Part, root: Vector, length: float, width: float, tone: tuple, lean: float) -> None:
    rows, points = 4, []

    for row in range(rows + 1):
        share = row / rows
        center = root + Vector((lean * share * share * 0.5, -length * share, 0.12 * math.sin(share * 3.0 + lean * 9.0)))
        half = width * (1.0 - share) ** 0.7
        points += [tuple(center + Vector((0.0, 0.0, half))), tuple(center + Vector((half * 0.7, 0.0, 0.0))), tuple(center - Vector((0.0, 0.0, half)))]

    faces = [[row * 3 + index, row * 3 + index + 1, row * 3 + index + 4, row * 3 + index + 3] for row in range(rows) for index in range(2)]
    model.body("moss", points, faces, lambda at, _normal: mix(tone, BEARD[0], step(root.y - 0.5 * length, root.y, at[2])))


def jaw() -> None:
    """Origin at the hinge, at (0, -0.75, 0.9) of the head."""
    model = Part("jaw")
    model.reach = 1.2
    points, faces = kit.skin_of(
        lambda at: join(join(ball(at, (0, -0.45, 1.5), (0.98, 0.42, 1.9)), ball(at, (0, -0.42, 3.0), (0.86, 0.4, 0.75)), 0.4), ball(at, (0, -0.35, 0.0), (1.2, 0.7, 0.9)), 0.5),
        (-1.8, -1.6, -1.4), (1.8, 0.8, 4.2), 0.13,
    )
    model.body("skin", points, faces, kit.hide_tint(9.0, -1e9, True), 1300)

    for index in range(60):
        lock(model, Vector((model.random.uniform(-0.75, 0.75), -0.72, model.random.uniform(0.0, 3.2))), model.random.uniform(0.4, 1.5), model.random.uniform(0.05, 0.11), mix(BEARD[0], BEARD[1], model.random.random()), model.random.uniform(-0.2, 0.2))

    print("JAW", model.finish(), "triangles")


def lid() -> None:
    """Origin at the middle of the eye; turned around x it closes."""
    model = Part("lid")
    points, faces = globe((0, 0, 0), EYE_RADIUS + 0.05, 9, 22, True)
    model.body("skin", points, faces, kit.hide_tint(6.0))
    print("LID", model.finish(), "triangles")


def neck() -> None:
    """One armoured band of the neck, origin at its middle; code lines three of them up to the head."""
    model = Part("neck")
    points, faces = kit.skin_of(lambda at: bone(at, (0, 0, -1.0), (0, -0.05, 1.0), 2.15, 1.95), (-2.6, -2.6, -3.4), (2.6, 2.6, 3.4), 0.24)
    model.body("skin", points, faces, kit.hide_tint(11.0, -1e9, True), 900)
    band(model, 2.12, 0.0, 1.1, 0.24, (-0.75 * math.pi, 0.75 * math.pi), 11)
    print("NECK", model.finish(), "triangles")


def band(model: Part, radius: float, middle: float, depth: float, thick: float, arc: tuple, plates: int, drop: float = 0.0) -> None:
    """A row of bony tiles across the back, overlapping towards the tail."""
    width = (arc[1] - arc[0]) / plates

    for index in range(plates):
        tone = model.tone(kit.BONE[model.random.randrange(4)], 0.12)
        start = arc[0] + width * (index + 0.04)
        points, sides = [], 6

        for z, lift in ((middle + depth * 0.5, 0.02), (middle + depth * 0.42, thick), (middle - depth * 0.35, thick * 1.35), (middle - depth * 0.5, thick * 0.9), (middle - depth * 0.5, -0.05)):
            for step_at in range(sides + 1):
                angle = start + width * 0.92 * step_at / sides
                bulge = lift + thick * 0.55 * math.sin(math.pi * step_at / sides) * (lift > 0.03)
                points.append(((radius + bulge) * math.sin(angle), (radius + bulge) * math.cos(angle) - drop, z))

        faces = [[row * (sides + 1) + at, row * (sides + 1) + at + 1, (row + 1) * (sides + 1) + at + 1, (row + 1) * (sides + 1) + at] for row in range(4) for at in range(sides)]
        faces += [[row * (sides + 1) + end for row in range(5)][:: 1 if end else -1] for end in (0, sides)]

        def tint(at, normal, tone=tone) -> tuple:
            moss = mix(kit.MOSS[1], kit.MOSS[0], 0.5 + wobble(at, 0.9, 4.0))

            return mix(mix(tone, kit.GROOVE, 0.25 + 0.4 * wobble(at, 1.1, 2.0)), moss, step(0.0, 0.35, wobble(at, 0.6, 6.0)) * step(0.4, 0.9, normal[2]))

        model.body("shell", points, faces, tint, 0, 35.0)


# ---------- legs and tail ----------

def leg_upper() -> None:
    """Origin at the hip; the knee is 4.6 m under it."""
    model = Part("leg_upper")
    points, faces = kit.skin_of(
        lambda at: join(bone(at, (0, 0.4, 0), (0, -4.5, 0), 2.35, 1.6), ball(at, (0, -4.3, 0.35), (1.62, 1.35, 1.55)), 0.5), (-3.2, -6.6, -3.2), (3.2, 3.2, 3.2), 0.28
    )
    model.body("skin", folded(points, 0.09, 2.3), faces, kit.hide_tint(14.0), 1500)
    print("LEG_UPPER", model.finish(), "triangles")


def folded(points, depth: float, pitch: float) -> list:
    """Horizontal skin folds, deeper where noise says."""
    found = []

    for point in points:
        way = np.array((point[0], 0.0, point[2]))
        fold = math.sin(point[1] * pitch * 2.0 + 1.6 * wobble(point, 0.5, 1.0)) * (0.6 + 0.6 * wobble(point, 0.4, 8.0))
        found.append(point + way / max(np.linalg.norm(way), 0.3) * fold * depth)

    return found


def leg_lower() -> None:
    """Origin at the knee; the ankle is 3.8 m under it."""
    model = Part("leg_lower")

    def field(at):
        return join(ball(at, (0, 0.0, 0.1), (1.6, 1.4, 1.55)), bone(at, (0, -0.4, 0), (0, -3.8, 0), 1.42, 1.28), 0.5)

    points, faces = kit.skin_of(field, (-2.4, -5.6, -2.4), (2.4, 2.0, 2.4), 0.2)
    model.body("skin", folded(points, 0.07, 2.8), faces, kit.hide_tint(17.0, -4.4), 1700)
    print("LEG_LOWER", model.finish(), "triangles")


def foot() -> None:
    """Origin at the ankle; the sole is 0.9 m under it, toes ahead. Always flat on the ground."""
    model = Part("foot")

    def field(at):
        pad = join(ball(at, (0, -0.05, 0), (1.42, 1.1, 1.42)), ball(at, (0, -0.4, 0.3), (1.78, 0.74, 1.9)), 0.5)

        return np.maximum(pad, -0.9 - at[..., 1])

    points, faces = kit.skin_of(field, (-2.4, -1.4, -2.4), (2.4, 1.8, 2.8), 0.17)
    model.body("skin", folded(points, 0.05, 3.4), faces, kit.hide_tint(17.0, -0.2), 1500)

    for index in range(4):
        angle = math.radians(-48.0 + 32.0 * index)
        nail = Vector((1.66 * math.sin(angle), -0.52, 0.35 + 1.8 * math.cos(angle)))
        points, faces = globe((0, 0, 0), 1.0, 7, 10)
        turned = [nail + Matrix.Rotation(angle, 3, "Y") @ Vector((point[0] * 0.36, point[1] * 0.42, point[2] * 0.3)) for point in points]
        model.body("shell", [tuple(point) for point in turned], faces, model.tone(srgb("D8C7A4"), 0.08))

    print("FOOT", model.finish(), "triangles")


def tail() -> None:
    """One ring, 2.2 m long, its top (where the planks lie) at y = 0 and its radius 1: code scales it down the tail."""
    model = Part("tail")
    points, faces = kit.skin_of(lambda at: bone(at, (0, -1.02, -0.9), (0, -1.0, 0.9), 0.84, 0.9), (-1.3, -2.3, -2.1), (1.3, 0.3, 2.1), 0.15)
    model.body("skin", points, faces, kit.hide_tint(20.0, -1e9, True), 500)
    band(model, 0.86, 0.45, 1.05, 0.1, (-math.pi * 0.8, math.pi * 0.8), 9, 1.0)
    band(model, 0.84, -0.6, 1.05, 0.1, (-math.pi * 0.8, math.pi * 0.8), 9, 1.0)
    print("TAIL", model.finish(), "triangles")


def tail_steps() -> None:
    """The boarding planks lashed over one ring; same origin, not scaled across."""
    model = Part("tail_steps")

    for index in range(4):
        z = -0.78 + 0.52 * index
        model.plank(blend((-0.95, 0.06, z)), blend((0.95, 0.06, z)), 0.36, 0.09, model.tone(WOOD[index % 3]), blend((0.0, 1.0, 0.0)))

    for side in (-0.8, 0.8):
        model.rope([blend((side, 0.1, z)) for z in (-1.1, 0.0, 1.1)], 0.045, ROPE)

    print("TAIL_STEPS", model.finish(), "triangles")


def tail_club() -> None:
    model = Part("tail_club")
    points, faces = kit.skin_of(lambda at: join(ball(at, (0, -0.75, -1.0), (0.95, 0.85, 1.5)), bone(at, (0, -0.7, 0.9), (0, -0.7, -0.4), 0.6, 0.7), 0.3), (-1.3, -1.9, -2.8), (1.3, 0.4, 1.8), 0.13)
    model.body("shell", points, faces, lambda at, _normal: mix(kit.BONE[1], kit.GROOVE, 0.3 + 0.5 * wobble(at, 0.9, 3.0)), 700)

    for index in range(14):
        angle, back = math.tau * (index % 7) / 7.0 + 0.4 * (index // 7), -0.7 - 0.8 * (index // 7)
        root = Vector((0.85 * math.sin(angle), -0.75 + 0.78 * math.cos(angle), back))
        out = Vector((math.sin(angle), math.cos(angle), -0.2)).normalized()
        model.tube("shell", [blend(root - out * 0.2), blend(root + out * 0.25), blend(root + out * 0.6)], [0.28, 0.2, 0.03], 7, model.tone(kit.BONE[2]))

    print("TAIL_CLUB", model.finish(), "triangles")


# ---------- the fair ----------

def rail(model: Part, line: list, height: float = 1.0) -> None:
    """Posts and two ropes along the points of `line` (game axes, on the floor)."""
    for point in line:
        foot = Vector(point)
        model.log(blend(foot - Vector((0.0, 0.25, 0.0))), blend(foot + Vector((0.0, height + 0.12, 0.0))), 0.075, model.tone(WOOD[1]), 0.85, 7)

    for level in (height * 0.52, height):
        for first, second in zip(line, line[1:]):
            first, second = Vector(first), Vector(second)
            path = [first.lerp(second, share) + Vector((0.0, level - 0.16 * math.sin(math.pi * share), 0.0)) for share in (0.0, 0.25, 0.5, 0.75, 1.0)]
            model.rope([blend(point) for point in path], 0.035, ROPE)


def floor_of(model: Part, low: tuple, high: tuple, y: float, inside=lambda x, z: True) -> None:
    """Planks across x between two corners (x, z), cut where `inside` says no."""
    z = low[1]

    while z < high[1]:
        width = model.random.uniform(0.34, 0.46)
        middle = z + width * 0.5
        spots = [low[0] + (high[0] - low[0]) * share / 60.0 for share in range(61)]
        kept = [x for x in spots if inside(x, middle)]
        runs = []

        for x in kept:
            if runs and x - runs[-1][1] < (high[0] - low[0]) / 60.0 * 1.5:
                runs[-1][1] = x
            else:
                runs.append([x, x])

        for start, end in runs:
            if end - start > 0.4:
                lift = model.random.uniform(-0.012, 0.012)
                model.plank(blend((start, y - 0.06 + lift, middle)), blend((end, y - 0.06 + lift, middle)), width * 0.94, 0.12, model.tone(WOOD[model.random.randrange(3)], 0.14), blend((0.0, 1.0, 0.0)))

        z += width


def flight(model: Part, top: tuple, foot: tuple, width: float) -> None:
    """Stairs from top (x, y, z) down to foot, with stringers and rails."""
    top, foot = Vector(top), Vector(foot)
    count = max(2, round((top.y - foot.y) / 0.24))
    aside = Vector((width * 0.5, 0.0, 0.0))

    for side in (-1, 1):
        model.plank(blend(top + aside * side - Vector((0.0, 0.2, 0.0))), blend(foot + aside * side - Vector((0.0, 0.2, 0.0))), 0.34, 0.12, model.tone(WOOD[1]), blend((1.0, 0.0, 0.0)))

    for index in range(count + 1):
        spot = top.lerp(foot, index / count)
        model.plank(blend(spot - aside), blend(spot + aside), 0.34, 0.09, model.tone(WOOD[index % 3]), blend((0.0, 1.0, 0.0)))

    for side in (-1, 1):
        rail(model, [tuple(top.lerp(foot, share) + aside * side) for share in (0.0, 0.34, 0.67, 1.0)])


def post_down(model: Part, x: float, y: float, z: float, radius: float = 0.16) -> None:
    """A post from the floor to the shell under it."""
    foot = shell_y(x, z) - 0.3

    if y - foot > 0.3:
        model.log(blend((x, foot, z)), blend((x, y - 0.1, z)), radius, model.tone(WOOD[1]), 0.9, 8)


def deck() -> None:
    model = Part("deck")
    half_x, half_z = DECK_HALF

    def on_deck(x: float, z: float) -> bool:
        is_trunk = math.hypot(x, z - 1.2) < 1.15

        return (abs(x) / half_x) ** 2.6 + (abs(z) / half_z) ** 2.6 < 1.0 and not is_trunk

    floor_of(model, (-half_x, -half_z), (half_x, half_z), DECK_Y, on_deck)
    edge = [(half_x * 0.97 * math.copysign(abs(math.sin(turn)) ** 0.77, math.sin(turn)), DECK_Y, half_z * 0.97 * math.copysign(abs(math.cos(turn)) ** 0.77, math.cos(turn))) for turn in (math.tau * index / 26 for index in range(27))]

    for point in edge[:-1]:
        post_down(model, point[0] * 0.96, DECK_Y, point[2] * 0.96)

    # Open at the back, for the stairs, and ahead, for the keeper's perch.
    rail(model, [point for point in edge[:13] if point[0] > 1.35 or abs(point[2]) < 6.0])
    rail(model, [point for point in edge[13:] if point[0] < -1.35 or abs(point[2]) < 6.0])

    low_x, high_x, low_z, high_z = LANDING
    flight(model, (0.0, DECK_Y - 0.1, -half_z + 0.25), (0.0, LANDING_Y, high_z + 0.1), 2.1)
    floor_of(model, (low_x, low_z), (high_x, high_z), LANDING_Y)

    for x in (low_x + 0.2, 0.0, 3.2, high_x - 0.2):
        for z in (low_z + 0.2, high_z - 0.2):
            post_down(model, x, LANDING_Y, z)

    rail(model, [(low_x, LANDING_Y, high_z), (low_x, LANDING_Y, low_z), (-1.3, LANDING_Y, low_z)])
    rail(model, [(1.3, LANDING_Y, low_z), (3.9, LANDING_Y, low_z)])
    # Open before the stone door in the shell (barrow_door.gd).
    rail(model, [(high_x, LANDING_Y, low_z), (high_x, LANDING_Y, high_z), (4.75, LANDING_Y, high_z)])
    rail(model, [(2.45, LANDING_Y, high_z), (1.3, LANDING_Y, high_z)])
    flight(model, (0.0, LANDING_Y - 0.1, low_z + 0.1), (0.0, TAIL_TOP[0] + 0.1, TAIL_TOP[1]), 2.1)

    # Perch of the keeper: two steps down, a rail, the bell.
    flight(model, (0.0, DECK_Y - 0.1, half_z - 0.25), (0.0, 16.0, 8.6), 1.7)
    floor_of(model, (-1.9, 8.5), (1.9, 11.3), 16.0)
    rail(model, [(-1.0, 16.0, 8.5), (-1.9, 16.0, 8.6), (-1.9, 16.0, 11.3), (0.0, 16.0, 11.5), (1.9, 16.0, 11.3), (1.9, 16.0, 8.6), (1.0, 16.0, 8.5)])

    for x in (-1.7, 1.7):
        for z in (8.8, 11.1):
            post_down(model, x, 16.0, z)

    crane(model)
    bunting(model)
    print("DECK", model.finish(), "triangles")


def crane(model: Part) -> None:
    """The arm of the basket lift behind the landing, and the plank bridge out to it."""
    x, z = 5.2, -13.4
    model.log(blend((x + 1.2, 10.4, z)), blend((x + 1.2, 18.4, z)), 0.2, WOOD[1], 0.85, 9)
    model.log(blend((x + 1.2, 17.8, z + 1.6)), blend((x, 17.5, -20.6)), 0.17, WOOD[0], 0.85, 9)
    model.log(blend((x + 1.2, 14.6, z)), blend((x + 0.5, 17.5, -17.4)), 0.12, WOOD[1], 0.9, 8)
    floor_of(model, (x - 0.65, -18.8), (x + 0.65, -14.0), LANDING_Y)

    for side in (-0.65, 0.65):
        model.log(blend((x + side, LANDING_Y - 0.2, -13.2)), blend((x + side, LANDING_Y - 0.2, -18.8)), 0.1, WOOD[1], 1.0, 7)
        rail(model, [(x + side, LANDING_Y, -14.1), (x + side, LANDING_Y, -16.4), (x + side, LANDING_Y, -18.7)])
        model.log(blend((x + side, LANDING_Y - 0.3, -18.4)), blend((x + side, 9.4, -14.6)), 0.09, WOOD[1], 1.0, 7)

    model.lathe("wood", blend((x, 17.3, -20.4)), [(0.05, -0.2), (0.24, -0.16), (0.16, 0.0), (0.24, 0.16), (0.05, 0.2)], 12, WOOD[2], Matrix.Rotation(math.pi / 2.0, 4, "Y"))


def bunting(model: Part) -> None:
    """Flags strung between the four masts of the deck, high enough to clear the third-person camera."""
    tones = [srgb(tone) for tone in ("C8452E", "E0A030", "3F7F8C", "EFE3C6", "7D9A3C")]
    masts = [(-4.3, 4.6), (4.3, 4.6), (4.3, -4.8), (-4.3, -4.8)]

    for x, z in masts:
        model.log(blend((x, DECK_Y - 0.2, z)), blend((x, DECK_Y + 5.7, z)), 0.1, model.tone(WOOD[0]), 0.8, 8)

    for index, (first, second) in enumerate(zip(masts, masts[1:] + masts[:1])):
        start, end = Vector((first[0], DECK_Y + 5.5, first[1])), Vector((second[0], DECK_Y + 5.5, second[1]))
        sag = [start.lerp(end, share / 12.0) - Vector((0.0, 1.0 * math.sin(math.pi * share / 12.0), 0.0)) for share in range(13)]
        model.rope([blend(point) for point in sag], 0.025, ROPE)

        for number in range(12):
            left, right = sag[number].lerp(sag[number + 1], 0.15), sag[number].lerp(sag[number + 1], 0.85)
            tip = (left + right) * 0.5 - Vector((0.0, 0.55, 0.0))
            model.body("cloth", [tuple(left), tuple(right), tuple(tip)], [[0, 1, 2]], tones[(number + index) % 5])


def basket() -> None:
    """Woven lift for three people: origin at the middle of its floor."""
    model = Part("basket")
    floor_of(model, (-1.05, -1.05), (1.05, 1.05), 0.0, lambda x, z: math.hypot(x, z) < 1.05)

    for ring in range(8):
        y, radius = 0.04 + 0.12 * ring, 1.06 + 0.03 * math.sin(ring * 2.0) + 0.012 * ring
        turns = [math.radians(40.0) + math.radians(280.0) * share / 26.0 for share in range(27)]
        path = [(radius * math.sin(turn), y, radius * math.cos(turn)) for turn in turns]
        model.rope([blend(point) for point in path], 0.062, model.tone(srgb("B98B4E"), 0.12))

    for index in range(9):
        turn = math.radians(40.0) + math.radians(280.0) * index / 8.0
        model.log(blend((1.08 * math.sin(turn), -0.05, 1.08 * math.cos(turn))), blend((1.14 * math.sin(turn), 1.02, 1.14 * math.cos(turn))), 0.05, WOOD[1], 1.0, 6)

    for turn in (60.0, 150.0, 210.0, 300.0):
        x, z = 1.12 * math.sin(math.radians(turn)), 1.12 * math.cos(math.radians(turn))
        model.rope([blend((x, 0.9, z)), blend((x * 0.5, 2.1, z * 0.5)), blend((0.0, 3.1, 0.0))], 0.035, ROPE)

    print("BASKET", model.finish(), "triangles")


def lantern() -> None:
    """Paper lantern: origin at the hook."""
    model = Part("lantern")
    profile = [(0.05, -0.62), (0.17, -0.58), (0.25, -0.42), (0.27, -0.3), (0.24, -0.17), (0.15, -0.06), (0.05, -0.02)]
    model.lathe("lantern", blend((0, 0, 0)), profile, 14, srgb("FFD9A0"))
    model.lathe("wood", blend((0, 0, 0)), [(0.18, -0.07), (0.2, -0.02), (0.06, 0.03)], 14, WOOD[1])
    model.lathe("wood", blend((0, 0, 0)), [(0.06, -0.68), (0.2, -0.62), (0.18, -0.57)], 14, WOOD[1])
    print("LANTERN", model.finish(), "triangles")


def bell() -> None:
    """The keeper's bell and its frame: origin at the foot."""
    model = Part("bell")

    for side in (-0.55, 0.55):
        model.log(blend((side, 0, 0)), blend((side * 0.9, 1.9, 0)), 0.08, WOOD[1], 0.9, 8)

    model.log(blend((-0.7, 1.85, 0)), blend((0.7, 1.85, 0)), 0.08, WOOD[0], 1.0, 8)
    model.lathe("iron", blend((0, 1.72, 0)), [(0.38, -0.72), (0.34, -0.62), (0.24, -0.35), (0.2, -0.12), (0.08, 0.0)], 18, srgb("B98A3A"))
    print("BELL", model.finish(), "triangles")


PARTS = (shell, belly, head, jaw, lid, neck, leg_upper, leg_lower, foot, tail, tail_steps, tail_club, deck, basket, lantern, bell, wares)


def main() -> None:
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = arguments[arguments.index("--only") + 1].split(",") if "--only" in arguments else None

    for part in PARTS:
        if only is None or part.__name__ in only:
            part()

    if "--preview" in arguments:
        import barrow_preview

        barrow_preview.render(Path(arguments[arguments.index("--preview") + 1]))


main()
