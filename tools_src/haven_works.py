"""The old works of Glasshaven: the city wall with its gate, the dry aqueduct in two tiers, the sluice keeper's cistern,
the glass workshop under the wall and the fountain. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_house as h
import haven_plan as plan
from haven_buildings import fill_holes, four_walls, half_timber, mesh_corner
from haven_ground import BULWARK, Outside
from haven_house import GREENS, IRON, PALE_TIMBER, PLASTER, SHUTTER, STONE, TILES, TIMBER, UP, Wall, srgb
from haven_mesh import Mesh, unit

RAMPART = [srgb(tone) for tone in ("C6B99F", "B5A98F", "D2C6AC", "A79C86", "BDAE90")]
OLD = [srgb(tone) for tone in ("A8A79A", "969588", "B9B5A5", "89897F", "A39C8A")]
WINE, OCHRE = srgb("7E2F3E"), srgb("D9A441")
SEA_GLASS = [srgb(tone) for tone in ("4FB6B0", "3E8FC0", "7CCB8E", "E0A03C", "D8604E", "9A6FC4")]
WALL_HIGH = 9.0
WALL_HALF = 1.2
SPAN = 52.5  # the new wall runs this far each side of the gate, under towers at TOWER
TOWER = 47.0


def drum(mesh: Mesh, x: float, y: float, radius: float, low: float, high: float, sides: int = 14, colors=RAMPART, course: float = 0.42, openings: dict = None, turn: float = 0.0) -> list:
    """Round tower of coursed stone; openings: number of the face -> its openings. Returns the faces."""
    chord = 2 * radius * math.tan(math.pi / sides)
    faces = []

    for side in range(sides):
        angle = math.tau * side / sides + turn
        out = np.array([math.cos(angle), math.sin(angle), 0.0])
        along = np.cross(UP, out)
        origin = np.array([x, y, 0.0]) + out * radius - along * chord * 0.5
        face = Wall(mesh, origin, along, chord, high, (openings or {}).get(side, ()), low)
        face.stones(colors, course, (0.45, 0.9), 0.055, joints=(side + 40, (side + 1) % sides + 40))
        faces.append(face)

    return faces


def ring_course(mesh: Mesh, x: float, y: float, radius: float, z: float, tall: float, deep: float, sides: int = 14, color=STONE[2]) -> None:
    """A moulded band round a tower."""
    for side in range(sides * (2 if mesh.detail else 1)):
        count = sides * (2 if mesh.detail else 1)
        angle = math.tau * (side + 0.5) / count
        out = np.array([math.cos(angle), math.sin(angle), 0.0])
        mesh.block("stone", np.array([x, y, z]) + out * radius, (2 * (radius + deep / 2) * math.tan(math.pi / count), deep, tall), mesh.tone(color, 0.07), 0.04, [np.cross(UP, out), out, UP])


def merlons(mesh: Mesh, start, end, z: float, thick: float = 0.5, wide: float = 1.0, gap: float = 0.75, tall: float = 0.95) -> None:
    start, end = np.array([*start, z]), np.array([*end, z])
    length = np.linalg.norm(end - start)
    along = (end - start) / length
    count = max(1, round((length + gap) / (wide + gap)))
    axes = [along, np.cross(UP, along), UP]
    mesh.block("stone", (start + end) * 0.5 + UP * 0.22, (length, thick, 0.45), RAMPART[0], 0.04, axes)

    for number in range(count):
        middle = start + along * length * (number + 0.5) / count + UP * (0.44 + tall * 0.5)
        mesh.block("stone", middle, (wide * mesh.random.uniform(0.94, 1.05), thick, tall * mesh.random.uniform(0.94, 1.04)), mesh.tone(mesh.random.choice(RAMPART), 0.08), 0.06, axes)
        mesh.block("stone", middle + UP * (tall * 0.5 + 0.05), (wide + 0.12, thick + 0.12, 0.1), mesh.tone(STONE[2], 0.06), 0.03, axes)


def banner(mesh: Mesh, top, across, out, wide: float, long: float) -> None:
    """Wine cloth with an ochre link, swallow-tailed."""
    top, across, out = np.asarray(top, dtype=float), unit(across), unit(out)
    rows = 10
    grid = np.array([[top + across * wide * (u - 0.5) - UP * long * v + out * (0.1 + 0.07 * math.sin(v * 7 + u * 2.0) * v) for u in np.linspace(0, 1, 5)] for v in np.linspace(0, 1, rows + 1)])
    grid[-1, 2] += UP * wide * 0.4
    mesh.sheet("cloth", grid, WINE, both=True)
    mesh.beam(top - across * wide * 0.62 + out * 0.1, top + across * wide * 0.62 + out * 0.1, 0.07, 0.07, TIMBER, bevel=0.02)
    middle = top - UP * long * 0.42 + out * 0.24

    for lift in (0.0, -wide * 0.62):
        ring = [middle + across * wide * 0.24 * math.cos(angle) + UP * (lift + wide * 0.4 * math.sin(angle)) for angle in np.linspace(0, math.tau, 15)]
        mesh.tube("cloth", ring, wide * 0.055, OCHRE, 5)


def city_wall(mesh: Mesh) -> dict:
    """The south wall of the city: a gate between two drums, a wall walk, a square tower at each end."""
    lamps = []

    for side in (-1.0, 1.0):
        first, last = sorted((side * 9.6, side * SPAN))

        for face, along in ((-WALL_HALF, (1, 0, 0)), (WALL_HALF, (-1, 0, 0))):
            origin = (first if along[0] > 0 else last, face, 0.0)
            Wall(mesh, origin, along, last - first, WALL_HIGH, bottom=-0.8).stones(RAMPART, 0.46, (0.55, 1.25), 0.06)

        mesh.polygon("paving", [(first, -WALL_HALF, WALL_HIGH), (last, -WALL_HALF, WALL_HIGH), (last, WALL_HALF, WALL_HIGH), (first, WALL_HALF, WALL_HIGH)], RAMPART[3])
        merlons(mesh, (first, -WALL_HALF + 0.2), (last, -WALL_HALF + 0.2), WALL_HIGH)
        mesh.block("stone", ((first + last) * 0.5, -WALL_HALF - 0.05, WALL_HIGH - 0.25), (last - first, 0.35, 0.28), mesh.tone(STONE[2]), 0.06)
        Wall(mesh, (first, -WALL_HALF - 0.32, 0.0), (1, 0, 0), last - first, 1.05, bottom=-0.8).stones(BULWARK, 0.52, (0.8, 1.5), 0.07)
        mesh.block("stone", ((first + last) * 0.5, -WALL_HALF - 0.17, 1.1), (last - first, 0.4, 0.16), RAMPART[2], 0.06)
        mesh.solid_box((first, -WALL_HALF, -0.8), (last, WALL_HALF, WALL_HIGH + 1.2))
        _end_tower(mesh, side * TOWER)
        lamps += _gate_drum(mesh, side)

        if mesh.detail:
            for spot in np.arange(first + 2, last - 1, 7.5):
                face = Wall(mesh, (spot, -WALL_HALF, 0.0), (1, 0, 0), 3.0, WALL_HIGH, bottom=-0.5)
                h.vine(mesh, face, 1.5, -0.4, mesh.random.uniform(3.0, 7.0), 1.7, 150)

    _gate(mesh)

    return {"lamps": lamps}


def _end_tower(mesh: Mesh, x: float) -> None:
    half, high = 3.4, 14.0
    slit = lambda: [{"at": half, "z": 6.0, "w": 0.35, "h": 1.5}, {"at": half, "z": 10.6, "w": 0.35, "h": 1.5}]  # noqa: E731

    for wall in four_walls(mesh, (x - half, -half), (x + half, half), 0.0, [high] * 4, [slit(), slit(), slit(), slit()], -0.8):
        wall.stones(RAMPART, 0.46, (0.55, 1.2), 0.06)

        for opening in wall.openings:
            wall.reveal(opening, 0.6, "stone", RAMPART[3] * 0.4)

    mesh.block("stone", (x, 0, 9.4), (half * 2 + 0.3, half * 2 + 0.3, 0.3), mesh.tone(STONE[2]), 0.07)
    mesh.block("stone", (x, 0, high + 0.12), (half * 2 + 0.9, half * 2 + 0.9, 0.4), mesh.tone(STONE[2]), 0.1)

    for (ax, ay), (bx, by) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        reach = half + 0.15
        merlons(mesh, (x + ax * reach, ay * reach), (x + bx * reach, by * reach), high + 0.3)

    mesh.solid_box((x - half, -half, -0.8), (x + half, half, high + 1.4))


def _gate_drum(mesh: Mesh, side: float) -> list:
    x, radius = side * 7.3, 2.9
    drum(mesh, x, 0.0, radius, -0.8, 13.2)
    ring_course(mesh, x, 0.0, radius + 0.05, 0.3, 1.3, 0.4, color=RAMPART[3])
    ring_course(mesh, x, 0.0, radius + 0.08, 8.9, 0.3, 0.35)
    ring_course(mesh, x, 0.0, radius + 0.2, 12.9, 0.5, 0.6)

    if mesh.detail:
        for step in range(28):
            angle = math.tau * step / 28
            out = np.array([math.cos(angle), math.sin(angle), 0.0])
            mesh.block("wood", np.array([x, 0, 12.45]) + out * (radius + 0.25), (0.5, 0.16, 0.22), mesh.tone(TIMBER), 0.02, [out, np.cross(UP, out), UP])

    h.cone_roof(mesh, (x, 0.0, 13.15), radius + 0.75, 5.4, TILES["teal"], 14, 0.3)
    banner(mesh, (x, -radius - 0.05, 8.3), (1, 0, 0), (0, -1, 0), 1.5, 4.4)
    mesh.solid([(x + (radius + 0.1) * math.cos(angle), (radius + 0.1) * math.sin(angle), z) for angle in np.linspace(0, math.tau, 12, endpoint=False) for z in (-0.8, 13.0)])
    lamps = []

    for front in (-1.0, 1.0):
        face = Wall(mesh, (side * 3.4 - front * -0.5, front * 2.55, 0.0), (-front, 0, 0), 1.0, 6.0)
        lamps.append(h.bracket_lamp(mesh, face, 0.5, 3.6))

    return lamps


def _gate(mesh: Mesh) -> None:
    """The passage: a round-headed arch, a raised grille, and a timbered guard room over it."""
    half, deep, top = 5.2, 2.5, 8.2
    arch = {"at": half, "z": -0.8, "w": 5.8, "h": 4.0, "arch": 2.5}

    for y, along in ((-deep, (1, 0, 0)), (deep, (-1, 0, 0))):
        face = Wall(mesh, (-half if along[0] > 0 else half, y, 0.0), along, half * 2, top, [arch], -0.8)
        face.stones(RAMPART, 0.42, (0.5, 1.0), 0.06)
        face.head(face.openings[0], [STONE[2], STONE[0]], 0.62, 0.16)
        _soffit(mesh, face, face.openings[0], deep, RAMPART)

    for x in np.arange(-2.6, 2.61, 0.52):
        tall = 3.2 + 2.5 * math.sqrt(max(0.0, 1 - (x / 2.9) ** 2))
        mesh.block("iron", (x, -0.6, tall - 0.55), (0.09, 0.09, 1.5), IRON, 0.015)

    for z in (4.2, 4.75):
        mesh.block("iron", (0, -0.6, z), (5.0, 0.06, 0.09), IRON, 0.012)

    mesh.block("stone", (0, 0, top + 0.1), (half * 2, deep * 2 + 0.5, 0.35), mesh.tone(STONE[2]), 0.08)
    low, high = top + 0.28, 2.6
    holes = [{"at": share * 6.4, "z": 0.75, "w": 0.9, "h": 1.15} for share in (0.2, 0.5, 0.8)]
    walls = four_walls(mesh, (-3.2 - 1.0, -deep - 0.25), (4.2, deep + 0.25), low, [high] * 4, [[{**hole, "at": hole["at"] + 1.0} for hole in holes], [], [{**hole, "at": hole["at"] + 1.0} for hole in holes], []])

    for number, wall in enumerate(walls):
        wall.plane("plaster", PLASTER["white"])
        fill_holes(wall, SHUTTER["red"] if number % 2 == 0 else None, (), 0.1, False, PLASTER["white"])
        half_timber(wall, 0.0, high, [0.1, 1.05, 2.35, 3.55, 4.85, 6.05, 7.35, 8.3] if number % 2 == 0 else [0.1, 1.9, 3.6, 5.4], 0.7, "cross")

    h.gable_roof(mesh, (0, 0), (1, 0), 8.4, deep * 2 + 0.5, low + high, 3.4, TILES["clay"], 0.5, 0.1, 0.1)
    mesh.solid_box((-half, -deep, 5.4), (half, deep, 12.0))
    shield = np.array([0.0, -deep - 0.16, 7.35])
    ring = [shield + np.array([0.42 * math.cos(angle), 0.0, 0.42 * math.sin(angle)]) for angle in np.linspace(0, math.tau, 17)]
    mesh.tube("cloth", ring, 0.09, OCHRE, 6)
    mesh.lathe("color_glass", shield, [(0.0, -0.3), (0.21, -0.21), (0.3, 0.0), (0.21, 0.21), (0.0, 0.3)], 12, SEA_GLASS[0])


def _soffit(mesh: Mesh, face: Wall, arch: dict, depth: float, colors: list) -> None:
    """The underside of an arch as rows of stones, and its two upright sides."""
    points = face.outline(arch)
    rows = max(1, round(depth / 0.62)) if mesh.detail else 1

    for first, second in zip(points, points[1:]):
        length = math.dist(first, second)
        parts = max(1, round(length / 0.5)) if mesh.detail else 1

        for part in range(parts):
            ends = [tuple(np.array(first) + (np.array(second) - np.array(first)) * share) for share in (part / parts, (part + 1) / parts)]

            for row in range(rows):
                near, far = -depth * row / rows, -depth * (row + 1) / rows
                corners = [face.at(*ends[0], near), face.at(*ends[0], far), face.at(*ends[1], far), face.at(*ends[1], near)]
                normal = unit(np.cross(corners[1] - corners[0], corners[3] - corners[0]))
                mesh.stud("stone", corners, normal, 0.03, 0.02, mesh.tone(mesh.random.choice(colors) * 0.94, 0.1))


# ---------- the aqueduct ----------

HEAD = np.array([*plan.AQUEDUCT[0], 0.0])
WAY = unit(np.array([*plan.AQUEDUCT[1], 0.0]) - HEAD)
SIDE = np.cross(WAY, UP)  # to the right of who walks away from the cistern
PIERS = [8.4, 17.9, 29.5, 39.2, 48.9, 58.9, 68.7, 78.6, 88.3]
OUTER = 1.55  # half of its width
PIER = 0.95  # half of a pier along the line
SPRING, DECK = 15.2, 18.7
LOW_SPRING, LOW_DECK = 8.4, 11.7
RUINS = [(106.0, 13.0), (116.5, 9.5), (128.0, 5.0)]
BREAK = 94.6


def on_line(along: float, across: float, z: float) -> np.ndarray:
    return HEAD + WAY * along + SIDE * across + UP * z


def aqueduct(mesh: Mesh, outside: Outside) -> dict:
    """Two tiers of arches where the hill is low, one where it is high, a channel one can walk, a broken end past the wall."""
    grounds = [min(outside.at(*on_line(pier + a, b, 0)[:2]) for a in (-1.2, 1.2) for b in (-1.8, 1.8)) for pier in PIERS]
    has_low = [ground < 6.5 for ground in grounds]

    for pier, ground, low in zip(PIERS, grounds, has_low):
        _pier(mesh, pier, ground - 0.8, LOW_DECK if low else SPRING)

        if low:
            _pier(mesh, pier, LOW_DECK, SPRING, 0.88)

    spans = [(3.6, PIERS[0] - PIER)] + [(first + PIER, second - PIER) for first, second in zip(PIERS, PIERS[1:])]

    for number, (first, second) in enumerate(spans):
        _arch(mesh, first, second, SPRING, DECK, 3.0)

        if number > 0 and has_low[number - 1] and has_low[number] and not _crosses_street((first + second) * 0.5):
            _arch(mesh, first, second, LOW_SPRING, LOW_DECK, 2.6)
            mesh.solid(_box_on_line(first, second, LOW_DECK - 0.7, LOW_DECK))

    _broken_end(mesh)
    channel(mesh, 1.9, BREAK, GAP_SIDE)

    for along, high in RUINS:
        _ruin(mesh, along, outside, high)

    return {}


def _crosses_street(along: float) -> bool:
    x, y, _z = on_line(along, 0.0, 0.0)

    return float(plan.street_at(x, y)[0][0]) < plan.EDGE + 1.0


def _box_on_line(first: float, second: float, low: float, high: float, half: float = OUTER) -> list:
    return [on_line(along, across, z) for along in (first, second) for across in (-half, half) for z in (low, high)]


def _pier(mesh: Mesh, along: float, low: float, high: float, scale: float = 1.0) -> None:
    half, wide = PIER * scale, OUTER * (1.12 if low < LOW_DECK - 1 else 1.0)
    corners = [((-half, -wide), (1, 0)), ((half, -wide), (0, 1)), ((half, wide), (-1, 0)), ((-half, wide), (0, -1))]

    for (a, b), (da, db) in corners:
        length = half * 2 if da else wide * 2
        origin, along_wall = on_line(along + a, -b, 0.0), WAY * da - SIDE * db
        Wall(mesh, origin, along_wall, length, high, bottom=low).stones(OLD, 0.46, (0.5, 1.0), 0.06)

    mesh.block("stone", on_line(along, 0, high + 0.02), (half * 2 + 0.36, wide * 2 + 0.36, 0.3), mesh.tone(OLD[2], 0.06), 0.06, [WAY, -SIDE, UP])
    mesh.solid(_box_on_line(along - half, along + half, low, high + 0.2, wide))


def _arch(mesh: Mesh, first: float, second: float, spring: float, deck: float, rise: float, steps: int = 8) -> None:
    """The two faces between piers, from the spring of the arch to the deck, and its underside."""
    clear, back = second - first, PIER
    rise = min(rise, clear * 0.5)

    for side in (-1.0, 1.0):
        origin = on_line(first - back if side > 0 else second + back, side * OUTER, spring + 0.15)
        face = Wall(mesh, origin, WAY * side, clear + back * 2, deck - spring - 0.15, [{"at": back + clear * 0.5, "z": -0.01, "w": clear, "h": 0.02, "arch": rise, "steps": steps}], 0.0)
        face.stones(OLD, 0.4, (0.5, 1.0), 0.05)
        face.head(face.openings[0], [OLD[2], OLD[0]], 0.55, 0.12)
        _soffit(mesh, face, {**face.openings[0]}, OUTER, OLD)

    middle = (first + second) * 0.5
    mesh.block("stone", on_line(middle, 0, deck + 0.1), (clear + back * 2 + 0.02, OUTER * 2 + 0.4, 0.3), mesh.tone(OLD[2], 0.05), 0.07, [WAY, -SIDE, UP])


def channel(mesh: Mesh, start: float, end: float, gap_side: float = 0.0, tufts: int = 170, vines: int = 9) -> None:
    """Dry bed between two low walls; grass has taken it. gap_side: the side left open at GAP for the bridge."""
    bed = plan.CHANNEL

    for side in (-1.0, 1.0):
        for away, turn in ((OUTER, 1.0), (OUTER - 0.42, -1.0)):
            origin = on_line(start if side * turn > 0 else end, side * away, 0.0)
            holes = [{"at": (GAP - start) if side * turn > 0 else (end - GAP), "z": bed - 0.02, "w": 1.5, "h": 3.0}] if side == gap_side else []
            Wall(mesh, origin, WAY * side * turn, end - start, bed + 0.95, holes, DECK + 0.2 if turn > 0 else bed - 0.05).stones(OLD, 0.36, (0.5, 1.1), 0.045)

        spans = [(start, end)] if side != gap_side else [(start, GAP - 0.75), (GAP + 0.75, end)]

        for first, last in spans:
            count = round((last - first) / 1.1) if mesh.detail else 1
            mesh.solid([on_line(along, side * across, z) for along in (first, last) for across in (OUTER - 0.45, OUTER) for z in (DECK, bed + 1.05)])

            for step in range(count):
                spots = [on_line(first + (last - first) * (step + part) / count, side * (OUTER - 0.21), bed + 1.0) for part in (0.01, 0.99)]
                mesh.beam(*spots, 0.6, 0.15, mesh.tone(OLD[2], 0.08), key="stone", bevel=0.045)

    for along in (GAP - 0.93, GAP + 0.93) if gap_side else ():
        mesh.block("stone", on_line(along, gap_side * (OUTER - 0.21), bed + 0.5), (0.4, 0.56, 1.3), mesh.tone(OLD[2], 0.06), 0.06, [WAY, -SIDE, UP])

    grid = np.array([[on_line(along, across, bed) for across in (OUTER - 0.4, 0.0, 0.4 - OUTER)] for along in np.linspace(start, end, max(2, round((end - start) / 1.5) + 1))])
    mesh.sheet("paving", grid, OLD[3] * 0.8, flip=bool(np.cross(grid[0, 1] - grid[0, 0], grid[1, 0] - grid[0, 0])[2] < 0))
    points, count = grid.reshape(-1, 3), len(grid)
    mesh.ground("Bed", points, [triangle for row in range(count - 1) for part in range(2) for triangle in ((row * 3 + part, row * 3 + part + 1, row * 3 + part + 4), (row * 3 + part, row * 3 + part + 4, row * 3 + part + 3))])

    for along in np.linspace(start, end, max(2, round((end - start) / 0.9) + 1))[:-1] if mesh.detail else ():
        split = mesh.random.uniform(-0.3, 0.3)

        for first, second in ((OUTER - 0.44, split), (split, 0.44 - OUTER)):
            corners = [on_line(spot, across, bed) for spot, across in ((along + 0.02, first - 0.02), (along + 0.02, second + 0.02), (along + 0.88, second + 0.02), (along + 0.88, first - 0.02))]
            corners = corners if np.cross(corners[1] - corners[0], corners[3] - corners[0])[2] > 0 else corners[::-1]
            mesh.stud("paving", corners, UP, mesh.random.uniform(0.02, 0.05), 0.025, mesh.tone(mesh.random.choice(OLD), 0.12))

    for _ in range(tufts if mesh.detail else 0):
        size = mesh.random.uniform(0.1, 0.26)
        side = mesh.random.choice((-1, 1)) * mesh.random.uniform(0.55, 1.05)
        mesh.leaves(on_line(mesh.random.uniform(start + 0.4, end - 0.4), side, bed + size * 0.4), (size, size, size), 14, GREENS, 0.17, 1.4)

    for _ in range(vines):
        along, side = mesh.random.uniform(start + 2, end - 2), mesh.random.choice((-1.0, 1.0))
        face = Wall(mesh, on_line(along - 1.5 * side, side * (OUTER + 0.05), bed - 5.0), WAY * side, 3.0, 6.1)
        h.vine(mesh, face, 1.5, mesh.random.uniform(0.5, 2.5), 6.2, 1.9, 200)


GAP = 51.5  # where the tower house's bridge comes in
GAP_SIDE = 1.0


def _broken_end(mesh: Mesh, first: float = PIERS[-1] + PIER, last: float = BREAK) -> None:
    """Half an arch hanging over the fields, its stones torn in steps."""

    for step in range(11):
        along = first + (last - first) * step / 11 + 0.27
        share = step / 11
        under = SPRING + 0.4 + 3.0 * math.sqrt(1.0 - (1.0 - share) ** 2) * 0.93
        half = OUTER * (1.0 if step < 8 else 0.93)

        for part in range(3):
            low, high = under + (plan.CHANNEL - 0.1 - under) * part / 3, under + (plan.CHANNEL - 0.1 - under) * (part + 1) / 3
            shift = mesh.random.uniform(-0.06, 0.06)
            mesh.block("stone", on_line(along + shift, 0.0, (low + high) * 0.5), ((last - first) / 11 + 0.1, half * 2, high - low), mesh.tone(mesh.random.choice(OLD), 0.1), 0.05, [WAY, -SIDE, UP])

    mesh.solid(_box_on_line(first, last, plan.CHANNEL - 1.0, plan.CHANNEL - 0.05))


def _ruin(mesh: Mesh, along: float, outside: Outside, high: float) -> None:
    """A pier of the lost stretch, broken off at `high`, with its fallen stones."""
    _pier(mesh, along, -0.8, high)
    ground = 0.0

    for _ in range(9 if mesh.detail else 3):
        size = np.array([mesh.random.uniform(0.6, 1.5), mesh.random.uniform(0.5, 1.0), mesh.random.uniform(0.4, 0.8)])
        angle, tilt = mesh.random.uniform(0, math.tau), mesh.random.uniform(-0.3, 0.3)
        spot = on_line(along + mesh.random.uniform(-4.5, 4.5), mesh.random.choice((-1, 1)) * mesh.random.uniform(2.0, 4.0), ground + size[2] * 0.25)
        axis = unit((math.cos(angle), math.sin(angle), tilt))
        across = unit(np.cross(UP, axis))
        mesh.block("stone", spot, size, mesh.tone(mesh.random.choice(OLD), 0.1), 0.09, [axis, across, np.cross(axis, across)])

    for step in range(5):
        spot = on_line(along + mesh.random.uniform(-0.6, 0.6), mesh.random.uniform(-1.0, 1.0), high + 0.25 + 0.2 * step * mesh.random.random())
        mesh.block("stone", spot, (0.9, 0.8, 0.5), mesh.tone(mesh.random.choice(OLD), 0.1), 0.08)

    face = Wall(mesh, on_line(along - 1.0, OUTER * 1.12 + 0.03, 0.0), WAY, 2.0, high)
    h.vine(mesh, face, 1.0, -0.2, high * 0.8, 1.5, 260)


# ---------- the cistern ----------

ROOM = plan.CHANNEL
EXIT = 9  # the face over the hay cart


def cistern(mesh: Mesh) -> dict:
    """Round tank at the head of the aqueduct. Over the water, the sluice keeper's room: the way in is the channel, the
    way out a hatch above a cart of hay."""
    x, y = plan.AQUEDUCT[0]
    sides, radius = 14, 3.9
    heading = math.atan2(WAY[1], WAY[0]) % math.tau
    way_in = round(heading / math.tau * sides) % sides
    turn = heading - math.tau * way_in / sides
    windows = {side: [{"at": 0.89, "z": ROOM + 1.0, "w": 0.75, "h": 0.8, "arch": 0.37}] for side in (1, 4, 7)}
    windows[way_in] = [{"at": 0.89, "z": ROOM, "w": 1.25, "h": 1.75, "arch": 0.6, "kind": "way"}]
    windows[EXIT] = [{"at": 0.89, "z": ROOM + 0.02, "w": 1.25, "h": 1.75, "arch": 0.6, "kind": "way"}]
    faces = drum(mesh, x, y, radius, plan.SQUARE[2] - 0.6, ROOM + 3.1, sides, OLD, 0.42, windows, turn)

    for face in faces:
        for opening in face.openings:
            face.surround(opening, [STONE[2], STONE[0]], 0.18, 0.08)
            face.reveal(opening, 0.45, "stone", OLD[0])

            if opening.get("kind") != "way":
                face.window(opening, 0.25)

    ring_course(mesh, x, y, radius + 0.06, plan.SQUARE[2] + 0.35, 0.8, 0.4, sides, OLD[3])
    ring_course(mesh, x, y, radius + 0.1, ROOM - 0.35, 0.35, 0.45, sides)
    ring_course(mesh, x, y, radius + 0.12, ROOM + 3.0, 0.35, 0.5, sides)
    h.cone_roof(mesh, (x, y, ROOM + 3.1), radius + 0.65, 4.6, TILES["teal"], sides, 0.35)
    _keeper_room(mesh, x, y, radius, sides, (way_in, EXIT), turn)
    spout = faces[8]
    mesh.lathe("stone", spout.at(0.89, plan.SQUARE[2] + 0.0, 0.75), [(0.95, 0.0), (1.0, 0.55), (0.82, 0.6), (0.78, 0.25), (0.0, 0.2)], 14, STONE[0])
    mesh.block("stone", spout.at(0.89, plan.SQUARE[2] + 1.55, 0.16), (0.5, 0.34, 0.5), STONE[2], 0.08, [spout.along, -spout.out, UP])
    h.vine(mesh, faces[13], 0.9, plan.SQUARE[2] - 0.3, ROOM + 1.0, 1.8, 330)
    h.vine(mesh, faces[5], 0.9, plan.SQUARE[2] - 0.3, ROOM - 1.0, 1.8, 260)

    return {}


def _keeper_room(mesh: Mesh, x: float, y: float, radius: float, sides: int, doors: tuple, turn: float) -> None:
    """Inside: boards, a made bed, a table under the window, the sluice wheel."""
    inner = radius - 0.45
    chord = 2 * inner * math.tan(math.pi / sides)

    for side in range(sides):
        angle = math.tau * side / sides + turn
        out = np.array([math.cos(angle), math.sin(angle), 0.0])
        along = np.cross(UP, -out)
        hole = [{"at": chord * 0.5, "z": 0.0, "w": 1.25, "h": 1.75, "arch": 0.6}] if side in doors else ([{"at": chord * 0.5, "z": 1.0, "w": 0.75, "h": 0.8, "arch": 0.37}] if side in (1, 4, 7) else [])
        wall = Wall(mesh, np.array([x, y, ROOM]) + out * inner - along * chord * 0.5, along, chord, 3.0, hole)
        wall.plane("plaster", PLASTER["cream"])
        wall.frame([0.0], [0.12, 2.85], size=0.14)

        if side not in doors:
            thick = [np.array([x, y, z]) + out * reach + along * part for z in (ROOM - 0.6, ROOM + 3.0) for reach in (inner, radius) for part in (-chord * 0.55, chord * 0.55)]
            mesh.solid(thick)

    ring = [(x + inner * 1.12 * math.cos(math.tau * (side + 0.5) / sides + turn), y + inner * 1.12 * math.sin(math.tau * (side + 0.5) / sides + turn), ROOM + 0.005) for side in range(sides)]
    mesh.polygon("wood", ring, PALE_TIMBER * 0.8, uv=[(point[0] / 1.6, 0.8 + 0.1 * (point[1] % 1)) for point in ring])
    mesh.ground("WoodFloor", ring, [[0, step, step + 1] for step in range(1, sides - 1)])
    mesh.solid([(px, py, z) for px, py, _z in ring for z in (plan.SQUARE[2] - 0.5, ROOM - 0.04)])
    mesh.polygon("wood", [(px, py, ROOM + 2.98) for px, py, _z in ring[::-1]], TIMBER * 0.8)

    for board in np.arange(-inner + 0.2, inner - 0.1, 0.3) if mesh.detail else ():
        reach = math.sqrt(max(0.0, inner * inner - board * board)) - 0.03
        mesh.block("wood", (x, y + board, ROOM + 0.01), (reach * 2, 0.285, 0.05), mesh.tone(PALE_TIMBER, 0.12), 0.01)

    if not mesh.detail:
        return

    bed = np.array([x + 0.6, y + 2.45, ROOM])
    mesh.block("wood", bed + UP * 0.25, (2.0, 0.95, 0.24), TIMBER, 0.04)
    mesh.block("cloth", bed + UP * 0.44, (1.9, 0.86, 0.2), srgb("EFE6D2"), 0.08)
    mesh.block("cloth", bed + UP * 0.5 + np.array([-0.35, 0, 0]), (1.25, 0.94, 0.17), srgb("4E7F8C"), 0.07)
    mesh.block("cloth", bed + UP * 0.6 + np.array([0.7, 0, 0]), (0.36, 0.6, 0.14), srgb("F6F0E2"), 0.06)
    mesh.block("wood", bed + UP * 0.45 + np.array([1.02, 0, 0]), (0.08, 0.95, 0.9), TIMBER, 0.03)
    table = np.array([x + 2.55, y + 0.9, ROOM])
    mesh.block("wood", table + UP * 0.74, (0.7, 1.15, 0.06), PALE_TIMBER, 0.02)

    for a in (-0.28, 0.28):
        for b in (-0.5, 0.5):
            mesh.block("wood", table + np.array([a, b, 0.36]), (0.07, 0.07, 0.72), TIMBER, 0.015)

    mesh.block("cloth", table + np.array([0, 0.1, 0.79]), (0.3, 0.42, 0.05), srgb("8A3B2E"), 0.012)
    mesh.block("cloth", table + np.array([0, 0.1, 0.82]), (0.27, 0.38, 0.02), srgb("F1E6CB"), 0.005)
    mesh.lathe("color_glass", table + np.array([0.05, -0.32, 0.77]), [(0.0, 0.0), (0.09, 0.01), (0.1, 0.14), (0.035, 0.2), (0.035, 0.3)], 10, SEA_GLASS[1])


# ---------- the glass workshop ----------

def workshop(mesh: Mesh) -> dict:
    """Open shed under the wall: a domed furnace, a bench, shelves of floats and flasks. Local: front (open side) at y = 0
    facing -y, the wall behind it."""
    wide, deep, high = 9.0, 5.2, 3.0
    posts = [-4.4, -1.5, 1.5, 4.4]
    back = Wall(mesh, (-wide / 2, deep - 0.02, 0.0), (1, 0, 0), wide, 5.2, bottom=-0.2)
    back.plane("plaster", PLASTER["sage"] * 0.9)
    back.frame([0.1, 3.0, 6.0, 8.9], [2.6, 5.0])

    for x in posts:
        mesh.beam((x, 0.2, -0.2), (x, 0.2, high), 0.24, 0.24, mesh.tone(TIMBER), (0, 1, 0), bevel=0.04)
        mesh.block("stone", (x, 0.2, 0.1), (0.46, 0.46, 0.5), mesh.tone(STONE[1]), 0.05)

        for way in (-1, 1):
            if abs(x + way * 0.9) < wide / 2:
                mesh.beam((x, 0.2, high - 0.85), (x + way * 0.75, 0.2, high - 0.06), 0.13, 0.13, mesh.tone(TIMBER), (0, 1, 0), bevel=0.02)

        mesh.beam((x, 0.0, high + 0.05), (x, deep, 4.95), 0.18, 0.2, mesh.tone(TIMBER), bevel=0.03)

    mesh.beam((-wide / 2 - 0.2, 0.2, high), (wide / 2 + 0.2, 0.2, high), 0.24, 0.26, mesh.tone(TIMBER), bevel=0.04)
    slope = h.Slope((0, -0.75, high - 0.12), (1, 0, 0), (0, deep + 0.7, 2.45), math.hypot(deep + 0.7, 2.45), lambda share: -wide / 2 - 0.4, lambda share: wide / 2 + 0.4, 0.05, 0.08)
    slope.deck(mesh, np.mean(TILES["honey"], axis=0) * (0.45 if mesh.detail else 0.95), TIMBER)
    slope.tiles(mesh, TILES["honey"])
    slope.edge(mesh, slope.left, TIMBER)
    slope.edge(mesh, slope.right, TIMBER)
    smoke = _furnace(mesh, 2.7, 3.2, deep)
    shelves = [(-3.0, 1.25), (-3.0, 1.85), (-3.0, 2.45), (-0.2, 1.65), (-0.2, 2.25)]

    for x, z in shelves:
        mesh.block("wood", (x, deep - 0.28, z), (2.5, 0.42, 0.06), mesh.tone(PALE_TIMBER), 0.015)

        for spot in np.linspace(-1.05, 1.05, 6 if mesh.detail else 2):
            glassware(mesh, (x + spot, deep - 0.28, z + 0.03))

    for x in np.linspace(-4.0, 4.0, 7):
        hanging_float(mesh, (x + mesh.random.uniform(-0.2, 0.2), -0.05, high - 0.13), mesh.random.uniform(0.3, 0.65), mesh.random.uniform(0.13, 0.21))

    mesh.block("wood", (-2.4, 1.7, 0.85), (2.3, 0.8, 0.09), mesh.tone(PALE_TIMBER), 0.025)

    for a in (-3.4, -1.4):
        for b in (1.4, 2.0):
            mesh.block("wood", (a, b, 0.4), (0.1, 0.1, 0.82), TIMBER, 0.02)

    for spot in (-3.1, -2.6, -2.0, -1.6):
        glassware(mesh, (spot, 1.7, 0.9))

    mesh.solid_box((-3.6, 1.3, 0.0), (-1.2, 2.1, 0.95))
    mesh.solid_box((-wide / 2, deep - 0.5, 0.0), (wide / 2, deep, 3.0))

    for x in posts:
        mesh.solid_box((x - 0.18, 0.02, 0.0), (x + 0.18, 0.38, high))

    return {"smoke": [smoke], "fires": [mesh.world((2.7, 1.7, 1.0))]}


def _furnace(mesh: Mesh, x: float, y: float, deep: float) -> np.ndarray:
    """Beehive of brick with a glowing mouth."""
    profile = [(1.35, 0.0), (1.4, 0.7), (1.3, 1.25), (1.0, 1.75), (0.55, 2.05), (0.4, 2.15)]
    count = 16

    if mesh.detail:
        for (low_radius, low), (high_radius, high) in zip(profile, profile[1:]):
            rows = max(1, round(math.hypot(high_radius - low_radius, high - low) / 0.2))

            for row in range(rows):
                radii = [low_radius + (high_radius - low_radius) * (row + part) / rows for part in (0, 1)]
                heights = [low + (high - low) * (row + part) / rows for part in (0, 1)]

                for step in range(count):
                    angles = [math.tau * (step + 0.5 * (row % 2) + part) / count for part in (0.03, 0.97)]
                    corners = [(x + radius * math.cos(angle), y + radius * math.sin(angle), z) for radius, angle, z in ((radii[0], angles[0], heights[0] + 0.01), (radii[0], angles[1], heights[0] + 0.01), (radii[1], angles[1], heights[1] - 0.01), (radii[1], angles[0], heights[1] - 0.01))]
                    is_mouth = math.sin((angles[0] + angles[1]) * 0.5) < -0.9 and 0.65 < heights[0] < 1.3

                    if not is_mouth:
                        mesh.stud("stone", corners, unit(np.cross(np.subtract(corners[1], corners[0]), np.subtract(corners[3], corners[0]))), 0.03, 0.02, mesh.tone(srgb("B8705A"), 0.16))

    mesh.lathe("ember", (x, y, 0.0), [(radius - 0.06, z) for radius, z in profile], 16, srgb("FF9A3C"))
    mesh.block("stone", (x, y - 1.35, 0.62), (0.95, 0.35, 0.12), STONE[2], 0.03)
    chimney_top = h.chimney(mesh, x, y + 0.2, 2.0, 7.4, (0.85, 0.85))
    mesh.solid([(x + 1.4 * math.cos(angle), y + 1.4 * math.sin(angle), z) for angle in np.linspace(0, math.tau, 10, endpoint=False) for z in (0.0, 2.0)])

    return chimney_top


def glassware(mesh: Mesh, spot) -> None:
    """A bottle, a flask, a bowl or a float, in one of the town's colours."""
    color = mesh.tone(mesh.random.choice(SEA_GLASS), 0.12)
    size = mesh.random.uniform(0.85, 1.25)
    shapes = [
        [(0.0, 0.0), (0.09, 0.01), (0.1, 0.2), (0.03, 0.29), (0.03, 0.4)],
        [(0.0, 0.0), (0.12, 0.03), (0.15, 0.13), (0.1, 0.23), (0.03, 0.29), (0.045, 0.38)],
        [(0.0, 0.0), (0.05, 0.01), (0.03, 0.08), (0.14, 0.18), (0.17, 0.27)],
        [(0.0, 0.0), (0.1, 0.05), (0.14, 0.14), (0.1, 0.23), (0.0, 0.28)],
    ]
    mesh.lathe("color_glass", spot, [(radius * size, z * size) for radius, z in mesh.random.choice(shapes)], 10 if mesh.detail else 5, color)


def hanging_float(mesh: Mesh, top, drop: float, radius: float) -> None:
    """Glass float in its net, on a cord."""
    top = np.asarray(top, dtype=float)
    middle = top - UP * (drop + radius)
    mesh.tube("cloth", [top, middle + UP * radius], 0.012, srgb("B79A62"), 4)
    mesh.lathe("color_glass", middle, [(radius * math.sin(angle), -radius * math.cos(angle)) for angle in np.linspace(0, math.pi, 8)], 12 if mesh.detail else 6, mesh.tone(mesh.random.choice(SEA_GLASS), 0.1))

    if mesh.detail:
        for turn in (0.0, math.pi / 2):
            ring = [middle + np.array([math.cos(turn) * math.sin(angle), math.sin(turn) * math.sin(angle), math.cos(angle)]) * radius * 1.03 for angle in np.linspace(0, math.tau, 13)]
            mesh.tube("cloth", ring, 0.01, srgb("B79A62"), 4)


# ---------- the fountain ----------

def fountain(mesh: Mesh) -> dict:
    """A globe of blown glass held by three chains over a round basin. Water is the game's own sheet at `water`."""
    x, y, z = plan.SQUARE
    sides = 16

    for side in range(sides):
        angles = [math.tau * (side + part) / sides for part in (0.01, 0.99)]
        middle = math.tau * (side + 0.5) / sides
        out = np.array([math.cos(middle), math.sin(middle), 0.0])
        axes = [np.cross(UP, out), out, UP]
        chord = 2 * 2.6 * math.tan(math.pi / sides)
        mesh.block("stone", np.array([x, y, z + 0.32]) + out * 2.42, (chord - 0.02, 0.36, 0.72), mesh.tone(mesh.random.choice(STONE), 0.08), 0.05, axes)
        mesh.block("stone", np.array([x, y, z + 0.73]) + out * 2.42, (chord + 0.05, 0.56, 0.14), mesh.tone(STONE[2], 0.05), 0.045, axes)
        del angles

    mesh.lathe("stone", (x, y, z), [(2.3, 0.12), (0.0, 0.1)], 16, OLD[3] * 0.7)
    mesh.lathe("stone", (x, y, z), [(0.85, 0.1), (0.8, 0.5), (0.45, 0.62), (0.36, 1.2), (0.5, 1.35), (1.15, 1.6), (1.2, 1.72), (1.02, 1.72), (0.4, 1.5), (0.0, 1.5)], 18, STONE[0])
    globe = np.array([x, y, z + 3.1])

    for turn in range(3):
        angle = math.tau * turn / 3 + 0.4
        out = np.array([math.cos(angle), math.sin(angle), 0.0])
        spots = [np.array([x, y, z + 1.4]) + out * reach + UP * lift for reach, lift in ((0.55, 0.0), (1.12, 0.8), (1.28, 1.75), (0.95, 2.65), (0.25, 3.1))]

        for first, second in zip(spots, spots[1:]):
            count = 3 if mesh.detail else 1

            for step in range(count):
                ends = [first + (second - first) * (step + part) / count for part in (0, 1)]
                _link(mesh, *ends, out, step % 2 == 0)

    mesh.lathe("color_glass", globe, [(0.78 * math.sin(angle), -0.78 * math.cos(angle)) for angle in np.linspace(0, math.pi, 12)], 20, srgb("63C2C4"))
    mesh.solid([(x + 2.7 * math.cos(angle), y + 2.7 * math.sin(angle), z + lift) for angle in np.linspace(0, math.tau, 12, endpoint=False) for lift in (0.0, 0.8)])
    mesh.solid([(x + 0.9 * math.cos(angle), y + 0.9 * math.sin(angle), z + lift) for angle in np.linspace(0, math.tau, 8, endpoint=False) for lift in (0.0, 4.2)])

    return {"water": [np.array([x, y, z + 0.6])], "lamps": [globe]}


def _link(mesh: Mesh, start, end, out, is_flat: bool) -> None:
    """One link of the chain, longer than wide."""
    middle, along = (start + end) * 0.5, unit(end - start)
    across = unit(np.cross(along, out)) if is_flat else unit(np.cross(along, np.cross(along, out)))
    half = np.linalg.norm(end - start) * 0.62
    ring = [middle + along * half * math.cos(angle) + across * half * 0.55 * math.sin(angle) for angle in np.linspace(0, math.tau, 11 if mesh.detail else 6)]
    mesh.tube("iron", ring, 0.055, srgb("6B5B4E"), 6)
