"""The mill that turns inside the broken link of Westfold: a tapering tower on a stone foot, a teal cap, a gallery with a
stair round the back, four sails with a basket on each tip. Axes as in westfold_link.py. Numbers are Claude's."""

import math

import numpy as np

import haven_homes as homes
import haven_house as h
from haven_buildings import fill_holes, four_walls
from haven_house import IRON, PALE_TIMBER, PLASTER, SHUTTER, STONE, TILES, TIMBER, UP, Wall, srgb
from haven_mesh import Mesh, unit
from haven_works import ring_course
from westfold_link import rail

AT = (2.0, 6.25)  # middle of the tower
SIDES = 14
FOOT = 5.3
HIGH = 26.0  # where the cap sits
STONE_HIGH = 6.2
GALLERY = 14.2
GALLERY_OUT = 5.85
STAIR_OUT = 6.55  # middle of the flights: the last one climbs past the gallery, so a head must clear its edge
LANDING = 1.45  # side of a landing
HUB = (2.0, 0.65, 29.0)
SAIL = 12.2  # hub to the pin of a basket
PIN = -1.25  # the basket hangs this far before the sails
DROP = 2.6  # pin to the floor of the basket
CREAM = srgb("F0E2C2")
RED = srgb("C4483A")


def width_at(z: float) -> float:
    """Share of the foot's radius at the height z: a skirt, then a straight taper."""
    return 1.0 - 0.33 * z / HIGH - 0.05 * min(1.0, max(z, 0.0) / 3.0)


def radius_at(z: float) -> float:
    return FOOT * width_at(z)


def tower(mesh: Mesh) -> list:
    """Drawn as a cylinder, then drawn in: every stone and window follows the taper."""
    plain = Mesh(mesh.name, mesh.detail, mesh.base)
    plain.random = mesh.random
    chord = 2 * FOOT * math.tan(math.pi / SIDES)
    lamps = []

    for side in range(SIDES):
        angle = math.tau * side / SIDES - math.pi / 2
        out = np.array([math.cos(angle), math.sin(angle), 0.0])
        along = np.cross(UP, out)
        origin = out * FOOT - along * chord * 0.5
        low = [{"at": chord * 0.5, "z": 0.0, "w": 1.35, "h": 1.8, "arch": 0.6, "kind": "door"}] if side == 0 else []
        high = {0: [(9.4, "window"), (GALLERY + 0.02, "door"), (20.0, "window")], 5: [(8.6, "window"), (18.4, "window")], 9: [(11.6, "window"), (20.8, "window")], 12: [(8.8, "window"), (18.8, "window")], 2: [(10.8, "window"), (21.4, "window")]}.get(side, [])
        holes = [{"at": chord * 0.5, "z": z, "w": 1.1 if kind == "door" else 0.95, "h": 1.95 if kind == "door" else 1.35, "arch": 0.25, "kind": kind} for z, kind in high]
        foot = Wall(plain, origin, along, chord, STONE_HIGH, low, -2.0)
        foot.stones(STONE, 0.42, (0.45, 0.9), 0.055, joints=(side + 40, (side + 1) % SIDES + 40))
        shaft = Wall(plain, origin, along, chord, HIGH, holes, STONE_HIGH)
        shaft.plane("plaster", CREAM * plain.random.uniform(0.94, 1.0))
        fill_holes(shaft, None, (), 0.12, False, CREAM)

        for wall in (foot, shaft):
            for opening in wall.openings:
                wall.surround(opening)

                if opening["kind"] == "door":
                    wall.reveal(opening, 0.24, "stone", STONE[1])
                    wall.door(opening, SHUTTER["blue"])

        for _ in range(3 if plain.detail else 0):
            z, u = plain.random.uniform(STONE_HIGH + 0.4, HIGH - 1.5), plain.random.uniform(0.2, chord - 1.1)

            if all(not hole["z"] - 0.9 < z < hole["z"] + 2.6 for hole in holes):  # where the lime has fallen
                for row in range(plain.random.randint(2, 4)):
                    spot = u + plain.random.uniform(-0.2, 0.3)
                    corners = [shaft.at(spot, z + row * 0.27, 0.0), shaft.at(spot + 0.5, z + row * 0.27, 0.0), shaft.at(spot + 0.5, z + row * 0.27 + 0.24, 0.0), shaft.at(spot, z + row * 0.27 + 0.24, 0.0)]
                    plain.stud("stone", corners, out, 0.045, 0.03, plain.tone(plain.random.choice(STONE)))

    for z, tall, deep in ((STONE_HIGH, 0.42, 0.3), (HIGH - 0.35, 0.7, 0.34)):
        ring_course(plain, 0.0, 0.0, FOOT, z, tall, deep, SIDES)

    for key, layer in plain.layers.items():
        points = np.concatenate(layer["points"])
        share = np.array([width_at(z) for z in points[:, 2]])
        points[:, :2] *= share[:, None]
        points[:, :2] += AT
        mesh.add(key, points, np.concatenate(layer["normals"]), np.concatenate(layer["triangles"]), np.concatenate(layer["colors"]), np.concatenate(layer["uvs"]))

    cuts = (-2.0, 3.0, 14.0, HIGH)

    for low, high in zip(cuts, cuts[1:]):
        mesh.solid([(AT[0] + radius_at(z) * 1.02 * math.cos(a), AT[1] + radius_at(z) * 1.02 * math.sin(a), z) for z in (low, high) for a in np.linspace(0, math.tau, SIDES, endpoint=False)])

    for z, spot in ((2.9, 1.15), (GALLERY + 2.4, 0.95)):
        lamps.append(h.bracket_lamp(mesh, Wall(mesh, (AT[0] - 2.0, AT[1] - radius_at(z), 0.0), (1, 0, 0), 4.0, 30.0), 2.0 + spot, z))

    return lamps


def cap(mesh: Mesh) -> None:
    """The turning head: plank walls, a half-hipped roof in teal, the brake wheel's shaft out of the front."""
    x, y = AT
    half, front, back = 3.15, 3.7, 3.7
    rise = 3.6
    walls = four_walls(mesh, (x - half, y - front), (x + half, y + back), HIGH, [homes.gable_top(half * 2, 1.5, rise, 0.45), 1.5, homes.gable_top(half * 2, 1.5, rise, 0.45), 1.5], [[], [], [{"at": half, "z": 1.0, "w": 0.9, "h": 1.1}], []])

    for number, wall in enumerate(walls):
        wall.plane("plaster", TIMBER * 1.15)
        fill_holes(wall, None, (), 0.1, False, TIMBER)
        count = round(wall.length / 0.34)

        for board in range(count if mesh.detail else 0):
            u = wall.length * (board + 0.5) / count

            if not wall.openings or abs(u - half) > 0.6:
                mesh.beam(wall.at(u, 0.0, 0.03), wall.at(u, wall.top_at(u) - 0.1, 0.03), wall.length / count - 0.02, 0.06, mesh.tone(PALE_TIMBER, 0.16), wall.out, bevel=0.012)

    mesh.block("wood", (x, y, HIGH - 0.02), (half * 2 + 0.7, front + back + 0.7, 0.34), TIMBER, 0.05)
    h.gable_roof(mesh, (x, y), (0, 1), front + back, half * 2, HIGH + 1.5, rise, TILES["teal"], 0.55, 0.5, 0.14, 0.45)
    mesh.solid([(x + a * 3.6, y + b * 4.0, z) for a in (-1, 1) for b in (-1, 1) for z in (HIGH, HIGH + 1.6)] + [(x, y + b * 3.0, HIGH + 5.3) for b in (-1, 1)])
    # the shaft, its iron collar and the tail poles that turn the cap
    mesh.lathe("iron", (x, y - front + 0.1, HUB[2]), [(0.0, 0.0)] * 2, 4, IRON)
    mesh.beam((x, y - front + 0.4, HUB[2]), (x, HUB[1] + 0.3, HUB[2]), 0.62, 0.62, mesh.tone(TIMBER), bevel=0.14)
    mesh.block("wood", (x, y - front - 0.14, HUB[2]), (1.7, 0.3, 1.1), TIMBER, 0.08)

    for side in (-1, 1):
        mesh.beam((x + side * 3.4, y + 1.0, HIGH + 1.2), (x + side * 0.5, y + 9.0, GALLERY + 1.4), 0.2, 0.22, mesh.tone(TIMBER))

    mesh.beam((x, y + back, HIGH + 1.4), (x, y + 9.2, GALLERY + 1.0), 0.24, 0.26, mesh.tone(TIMBER))


def gallery(mesh: Mesh) -> list:
    """The deck all round, on struts; open before the baskets, joined to the stair at the front right corner."""
    x, y = AT
    inner = radius_at(GALLERY) - 0.1
    sides = 8 * (2 if mesh.detail else 1)
    middle = np.array([x, y, GALLERY])
    edge = lambda angle, radius: middle + np.array([math.cos(angle), math.sin(angle), 0.0]) * radius  # noqa: E731
    turn = math.pi / 8
    corner = GALLERY_OUT / math.cos(math.pi / 8)

    for side in range(8):
        first, second = math.tau * side / 8 + turn, math.tau * (side + 1) / 8 + turn
        a, b, c, d = edge(first, inner), edge(first, corner), edge(second, corner), edge(second, inner)
        mesh.ground("WoodFloor", np.array([a, b, c, d]), [[0, 1, 2], [0, 2, 3]])
        boards = 12 if mesh.detail else 1
        out = unit((b + c) * 0.5 - middle)
        along = np.cross(UP, out)

        for board in range(boards):
            low, high = board / boards, (board + 1) / boards
            ring = [a + (b - a) * low, a + (b - a) * high, d + (c - d) * high, d + (c - d) * low]
            lift = UP * mesh.random.uniform(-0.012, 0.006)
            mesh.polygon("wood", [spot + lift for spot in ring], mesh.tone(PALE_TIMBER, 0.15), [(0.0, 0.76), (0.0, 0.94), (2.4, 0.94), (2.4, 0.76)])

        mesh.polygon("wood", [spot - UP * 0.12 for spot in (a, d, c, b)], TIMBER * 0.75)
        mesh.beam(b - UP * 0.16, c - UP * 0.16, 0.16, 0.26, mesh.tone(TIMBER))
        foot = edge(first, radius_at(GALLERY - 3.4) - 0.05) - UP * 3.4
        mesh.beam(foot, b - UP * 0.2, 0.18, 0.2, mesh.tone(TIMBER), out)
        mesh.beam(a - UP * 0.2, b - UP * 0.2, 0.16, 0.22, mesh.tone(TIMBER))

        if side == 5:  # the front: a gate as wide as a basket
            for start, end in ((b, (b + c) * 0.5 - along * 1.25), ((b + c) * 0.5 + along * 1.25, c)):
                rail(mesh, start, end)
        elif side != 6:
            rail(mesh, b, c)

    # to the stair's last landing: square to the gallery there, and here it takes the side of the landing
    # that faces the tower, so neither rail crosses the end of the last flight
    inside = STAIR_OUT - LANDING * 0.5
    outward = unit((1.0, -1.0, 0.0))
    across = np.cross(UP, outward)
    start = middle + outward * (GALLERY_OUT - 0.2)
    left = (start + across * 0.85, middle + np.array([inside, -inside - 0.05, 0.0]))
    right = (start - across * 0.85, middle + np.array([inside, -inside - LANDING + 0.05, 0.0]))
    count = 9 if mesh.detail else 1

    for board in range(count):
        near, far = ([side[0] + (side[1] - side[0]) * (board + part) / count for side in (left, right)] for part in (0, 1))
        spots = [near[0], near[1], far[1] - outward * 0.012, far[0] - outward * 0.012]
        mesh.polygon("wood", [spot + UP * mesh.random.uniform(-0.012, 0.004) for spot in spots], mesh.tone(PALE_TIMBER, 0.13), [(0.0, 0.76), (0.0, 0.94), (1.6, 0.94), (1.6, 0.76)])

    ring = [left[0], left[1], right[1], right[0]]
    mesh.polygon("wood", [spot - UP * 0.1 for spot in ring], TIMBER * 0.75)
    mesh.ground("WoodFloor", np.array(ring), [[0, 1, 2], [0, 2, 3]])

    for near, far in (left, right):
        along = unit(far - near)
        mesh.beam(near - UP * 0.2, far - UP * 0.2, 0.14, 0.2, mesh.tone(TIMBER))
        rail(mesh, near + along * 0.5, far - along * 0.35)

    return []


def stair(mesh: Mesh) -> None:
    """Three flights round the back, from the front left corner to the gallery."""
    x, y = AT
    reach = STAIR_OUT
    corners = [(-reach, -reach), (-reach, reach), (reach, reach), (reach, -reach)]
    kept = mesh.frame.copy()
    mesh.frame = kept @ np.array([[1, 0, 0, x], [0, 1, 0, y], [0, 0, 1, 0], [0, 0, 0, 1.0]])

    for flight in range(3):
        (ax, ay), (bx, by) = corners[flight], corners[flight + 1]
        way = unit((bx - ax, by - ay, 0.0))
        out = np.cross(UP, way)
        out = out if out @ np.array([ax + bx, ay + by, 0.0]) > 0 else -out
        low, high = GALLERY * flight / 3, GALLERY * (flight + 1) / 3
        homes._flight(mesh, np.array([ax, ay, low]) + way * 0.72, np.array([bx, by, high]) - way * 0.72, way, out, 1.25)
        homes._landing(mesh, np.array([bx, by, high]), (1, 2, 0)[flight], LANDING, FOOT)
        post = np.array([bx, by, 0.0]) + np.sign([bx, by, 0.0]) * 0.66
        mesh.beam((*post[:2], -1.6), (*post[:2], high), 0.2, 0.2, mesh.tone(TIMBER), out)

        for share in (0.35, 0.7):
            spot = np.array([ax, ay, 0.0]) + way * share * reach * 2 + out * 0.58
            mesh.beam((*spot[:2], -1.6), (*spot[:2], low + (high - low) * (share * reach * 2 - 0.72) / (reach * 2 - 1.44) - 0.1), 0.17, 0.17, mesh.tone(TIMBER), out)

    mesh.block("stone", (-reach, -reach + 0.2, -0.3), (1.8, 1.9, 0.62), STONE[2], 0.06)
    # the field lies a little lower here than the yard: a foot walks up onto the slab, and from it onto the flight
    sill, front, toe = -reach + LANDING * 0.5, -reach - 0.72, -reach - 1.5
    mesh.ground("Stone", np.array([(x, y, z) for y, z in ((toe, -0.36), (front, 0.01), (sill, 0.01)) for x in (-reach - 0.88, -reach + 0.88)]), [[0, 1, 3], [0, 3, 2], [2, 3, 5], [2, 5, 4]])
    mesh.frame = kept


def yard(mesh: Mesh) -> None:
    """What stands at the door: sacks of flour, a millstone leaning, a trough."""
    x, y = AT
    front = y - radius_at(0.5)

    for spot, turn in (((-1.9, -0.5), 0.2), ((-2.5, -0.7), -0.3), ((-2.2, -1.2), 0.7), ((1.9, -0.55), 0.1)):
        mesh.lathe("cloth", (x + spot[0], front + spot[1], -0.05), [(0.0, 0.0), (0.27, 0.03), (0.33, 0.24), (0.29, 0.52), (0.13, 0.7), (0.17, 0.8), (0.0, 0.8)], 10, mesh.tone(srgb("E6D7B2")), True, 0.8)

    lean = unit((0.0, 0.42, 1.0))
    turned = np.array([(1.0, 0.0, 0.0), lean, np.cross((1.0, 0.0, 0.0), lean)])
    kept = mesh.frame.copy()
    frame = np.eye(4)
    frame[:3, :3] = turned.T
    frame[:3, 3] = (x + 3.3, front + 0.1, 0.62)
    mesh.frame = kept @ frame
    mesh.lathe("stone", (0, 0, -0.13), [(0.12, 0.0), (0.72, 0.0), (0.75, 0.03), (0.75, 0.23), (0.72, 0.26), (0.12, 0.26), (0.12, 0.0)], 20, STONE[3], False)
    mesh.frame = kept


def mill(mesh: Mesh) -> dict:
    lamps = tower(mesh)
    cap(mesh)
    gallery(mesh)
    stair(mesh)

    if mesh.detail:
        yard(mesh)

    return {"lamps": lamps, "way": way_up()}


def way_up() -> list:
    """The middle of the path a walker takes: the three flights, the gallery, the gate before the baskets."""
    x, y = AT
    reach = STAIR_OUT
    corners = [(-reach, -reach), (-reach, reach), (reach, reach), (reach, -reach)]
    spots = [(x - reach, y - reach - 1.0, 0.0), (x - reach, y - reach + 0.4, 0.0)]

    for flight in range(3):
        (ax, ay), (bx, by) = corners[flight], corners[flight + 1]
        way = unit((bx - ax, by - ay, 0.0)) * 0.72
        low, high = GALLERY * flight / 3, GALLERY * (flight + 1) / 3
        spots += [(x + ax + way[0], y + ay + way[1], low), (x + bx - way[0], y + by - way[1], high), (x + bx, y + by, high)]

    spots.append((x + reach - LANDING * 0.5, y - reach, GALLERY))
    spots += [(x + 5.0 * math.cos(turn), y + 5.0 * math.sin(turn), GALLERY) for turn in np.radians((-45.0, -68.0, -90.0))]

    return spots


# ---------- what turns ----------

def sails(mesh: Mesh) -> dict:
    """Four sails about the hub (0, 0, 0), in the plane x-z: a stock each, a lattice, half the cloth set."""
    mesh.beam((0.0, 0.5, 0.0), (0.0, -0.55, 0.0), 0.95, 0.95, IRON * 1.5, key="iron", bevel=0.16)

    for number in range(4):
        angle = math.pi / 2 * number
        out = np.array([math.cos(angle), 0.0, math.sin(angle)])
        side = np.array([-math.sin(angle), 0.0, math.cos(angle)])
        front = np.array([0.0, -1.0, 0.0])
        at = lambda r, s, y=0.0: out * r + side * s + front * (y + 0.12 * s)  # noqa: E731,B023
        mesh.beam(at(0.0, 0.0), at(SAIL + 0.25, 0.0), 0.3, 0.34, mesh.tone(TIMBER), front, bevel=0.05)
        mesh.beam(at(2.2, 2.35), at(SAIL - 0.7, 2.35), 0.09, 0.1, mesh.tone(PALE_TIMBER), front, bevel=0.02)
        mesh.beam(at(2.2, 1.15), at(SAIL - 0.7, 1.15), 0.07, 0.08, mesh.tone(PALE_TIMBER), front, bevel=0.02)
        count = 14 if mesh.detail else 4

        for bar in range(count + 1):
            r = 2.2 + (SAIL - 2.9) * bar / count
            mesh.beam(at(r, -0.35), at(r, 2.45), 0.08, 0.07, mesh.tone(PALE_TIMBER), front, bevel=0.015)

        set_to = (0.66, 0.92, 0.5, 0.8)[number]
        columns = 12 if mesh.detail else 3

        for stripe, tone in enumerate((CREAM, RED, CREAM)):
            wide = 2.1 / 3
            grid = np.array([[at(2.3 + (SAIL - 3.1) * set_to * u, 0.2 + wide * (stripe + v), 0.1 + 0.16 * math.sin(math.pi * u) * (0.6 + 0.4 * math.sin(u * 9.0 + stripe))) for u in np.linspace(0, 1, columns)] for v in (0.0, 0.5, 1.0)])
            mesh.sheet("cloth", grid, tone, both=True)

        if set_to < 0.9 and mesh.detail:  # the rest is rolled on its bar
            r = 2.4 + (SAIL - 3.1) * set_to
            mesh.tube("cloth", [at(r, 0.1 + 2.3 * share, 0.18 + 0.03 * math.sin(share * 11)) for share in np.linspace(0, 1, 9)], 0.13, CREAM * 0.9, 7)

        mesh.beam(at(SAIL, 0.0) - front * 0.1, at(SAIL, 0.0) + front * -PIN, 0.14, 0.14, IRON * 1.6, key="iron", bevel=0.03)

    return {}


def basket(mesh: Mesh) -> dict:
    """Hangs from its pin (0, 0, 0): a floor of planks, a rail on the front, open to the gallery and to both sides."""
    half, floor = 0.95, -DROP
    count = 7

    for board in range(count):
        mesh.block("wood", (0.0, -half + 2 * half * (board + 0.5) / count, floor - 0.04), (2 * half, 2 * half / count - 0.015, 0.08), mesh.tone(PALE_TIMBER, 0.15), 0.014)

    for x in (-0.7, 0.7):
        mesh.beam((x, -half, floor - 0.15), (x, half, floor - 0.15), 0.14, 0.15, mesh.tone(TIMBER))

    for x, y in ((-half + 0.06, -half + 0.06), (half - 0.06, -half + 0.06), (-half + 0.06, half - 0.06), (half - 0.06, half - 0.06)):
        mesh.tube("cloth", [(x, y, floor), (x * 0.96, y * 0.96, floor + 1.5), (0.0, 0.0, -0.05)], 0.028, srgb("B79A62"), 5)

    for lift in (0.35, 0.65, 0.95):
        mesh.beam((-half, -half + 0.03, floor + lift), (half, -half + 0.03, floor + lift), 0.07, 0.11, mesh.tone(PALE_TIMBER), (0, -1, 0), bevel=0.015)

    mesh.lathe("iron", (0.0, 0.0, -0.12), [(0.0, 0.0), (0.12, 0.02), (0.15, 0.12), (0.12, 0.22), (0.0, 0.24)], 10, srgb("B08A3C"))

    return {}
