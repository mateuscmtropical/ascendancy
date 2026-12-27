"""The great works on the Long Arches: the beacon where the line parts in two, the tower where the water fell to the low
line, the stone bridge of the Watch Road over the gorge, the basin of the spring; and the plain shapes of the bays seen
from kilometres. z = 0 is the floor of the channel (of the road, for the bridge). Numbers are Claude's, the owner chose
none."""

import math

import numpy as np
from mathutils import Vector
from mathutils.geometry import tessellate_polygon

import haven_house as h
import haven_plan as plan
import haven_works as works
from haven_house import GREENS, UP, Wall
from haven_mesh import Mesh, srgb, unit
from haven_ruins import BAY, TOP, from_pier, rubble

DRUM, WALK, REACH = 4.4, 6.05, 7.6  # wall, outer edge of the stair, outer edge of the gallery
CLIMB = 0.4  # metres up for each along the middle of the stair
SIDES = 20
SPAN, ROAD_HALF = 16.0, 3.9  # of the road bridge
RUST = srgb("6B5B4E")
WINE, OCHRE = srgb("7E2F3C"), srgb("D9A441")


def spot_on(radius: float, degrees: float, z: float) -> np.ndarray:
    angle = math.radians(degrees)

    return np.array([radius * math.cos(angle), radius * math.sin(angle), z])


def frame_at(degrees: float) -> list:
    """Out, along (against the clock) and up at this side of the tower."""
    out = spot_on(1.0, degrees, 0.0)

    return [out, np.cross(UP, out), UP]


def is_between(degrees: float, arcs: list) -> bool:
    return any((degrees - first) % 360.0 < (last - first) for first, last in arcs)


def gallery(mesh: Mesh, z: float, doors: list, holes: list) -> None:
    """A stone walk round the tower on corbels. doors: arcs with no parapet; holes: arcs where the stair comes through."""
    parts = 36

    for part in range(parts):
        first, last = 360.0 * part / parts, 360.0 * (part + 1) / parts
        middle = (first + last) * 0.5
        rings = [(WALK, REACH)] if is_between(middle, holes) else [(DRUM - 0.1, WALK), (WALK, REACH)]

        for low, high in rings:
            size = (high - low - 0.03, math.radians(last - first) * (low + high) * 0.5 - 0.02, 0.5)
            mesh.block("paving", spot_on((low + high) * 0.5, middle, z - 0.25 + mesh.random.uniform(-0.02, 0.015)), size, mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.04, frame_at(middle))
            corners = [spot_on(radius, degrees, z) for radius, degrees in ((low, first), (high, first), (high, last), (low, last))]
            mesh.ground("Stone", corners, [(0, 1, 2), (0, 2, 3)])

        if part % 3 == 0:
            for step, (reach, drop) in enumerate(((REACH - 0.5, 0.75), (REACH - 1.4, 1.35), (REACH - 2.3, 2.1))):
                mesh.block("stone", spot_on((DRUM + reach) * 0.5 - 0.2, first, z - drop), (reach - DRUM + 0.4, 0.62 - 0.05 * step, 0.66), mesh.tone(works.OLD[1], 0.08), 0.07, frame_at(first))

        if not is_between(middle, doors):
            tall = 0.95 if part % 2 else 0.62
            mesh.block("stone", spot_on(REACH - 0.24, middle, z + tall * 0.5), (0.44, math.radians(10.0) * REACH - 0.03, tall), mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.05, frame_at(middle))
            mesh.solid([spot_on(radius, degrees, height) for radius in (REACH - 0.46, REACH) for degrees in (first, last) for height in (z - 0.3, z + 1.0)])


def climb(mesh: Mesh, start: float, low: float, high: float) -> float:
    """A stair winding up the outside of the tower against the clock, from `start` degrees. Returns where it ends."""
    middle = (DRUM + WALK) * 0.5
    turn = math.degrees((high - low) / CLIMB / middle)
    count = round((high - low) / 0.24)

    for step in range(count):
        first, last = start + turn * step / count, start + turn * (step + 1) / count
        z = low + (high - low) * (step + 1) / count
        mid = (first + last) * 0.5
        size = (WALK - DRUM + 0.12, math.radians(last - first) * middle + 0.1, 0.34)
        mesh.block("paving", spot_on(middle, mid, z - 0.17), size, mesh.tone(mesh.random.choice(works.OLD), 0.12), 0.035, frame_at(mid))

        if step % 3 == 0:
            mesh.block("stone", spot_on(DRUM + 0.4, mid, z - 0.62), (1.0, 0.36, 0.62), mesh.tone(works.OLD[1], 0.08), 0.06, frame_at(mid))

        if step % 5 == 2 and mesh.detail:
            post = spot_on(WALK - 0.1, mid, z)
            mesh.beam(post, post + UP * 0.95, 0.09, 0.09, works.srgb("55483E"), (1, 0, 0), "iron", 0.015)

    if mesh.detail:
        rail = [spot_on(WALK - 0.1, start + turn * share, low + (high - low) * share + 0.98) for share in np.linspace(2.5 / count, 1.0 - 1.5 / count, count // 2)]
        mesh.tube("iron", rail, 0.035, RUST, 5)

    strip = [spot_on(radius, start + turn * share, low + (high - low) * share + 0.04) for share in np.linspace(0.0, 1.0, count // 3 + 1) for radius in (DRUM - 0.05, WALK)]
    mesh.ground("Stone", strip, [triangle for part in range(count // 3) for triangle in ((part * 2, part * 2 + 1, part * 2 + 3), (part * 2, part * 2 + 3, part * 2 + 2))])

    return start + turn


def shaft(mesh: Mesh, low: float, high: float, rings: tuple) -> list:
    faces = works.drum(mesh, 0.0, 0.0, DRUM, low, high, SIDES, works.OLD, 0.46)
    mesh.solid([spot_on(DRUM + 0.03, 360.0 * side / SIDES, z) for side in range(SIDES) for z in (low, high)])

    for z in rings:
        works.ring_course(mesh, 0.0, 0.0, DRUM + 0.02, z, 0.36, 0.2, SIDES, works.OLD[2])

    return faces


def floor_disc(mesh: Mesh, z: float, radius: float) -> None:
    for ring, (low, high) in enumerate(((0.0, radius * 0.36), (radius * 0.36, radius * 0.7), (radius * 0.7, radius))):
        parts = (6, 14, 24)[ring]

        for part in range(parts):
            first, last = 360.0 * part / parts, 360.0 * (part + 1) / parts
            corners = [spot_on(high, first, z), spot_on(high, last, z), spot_on(low, last, z), spot_on(low, first, z)][: 3 if ring == 0 else 4]
            mesh.stud("paving", corners, UP, 0.03, 0.03, mesh.tone(mesh.random.choice(works.OLD), 0.12))

    circle = [spot_on(radius, 360.0 * part / 24, z) for part in range(24)]
    mesh.ground("Stone", [np.array([0.0, 0.0, z]), *circle], [(0, part + 1, (part + 1) % 24 + 1) for part in range(24)])


def beacon(mesh: Mesh) -> dict:
    """Where the line parts: x points at the way south. The branch leaves 82 degrees with the clock, the city lies at 178."""
    crown = 15.0
    faces = shaft(mesh, -30.0, crown - 0.5, (-9.0, -3.2, 6.6, 12.4))
    gallery(mesh, 0.0, [(-17.0, 17.0), (161.0, 195.0), (261.0, 295.0)], [])
    end = climb(mesh, 24.0, 0.0, crown)
    parts = 30

    for part in range(parts):
        middle = 360.0 * (part + 0.5) / parts

        if not is_between(middle, [(end - 78.0, end)]):
            mesh.block("paving", spot_on((DRUM + WALK) * 0.5 - 0.2, middle, crown - 0.25), (WALK - DRUM + 0.4, math.radians(360.0 / parts) * 5.3, 0.5), mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.05, frame_at(middle))
            mesh.block("stone", spot_on(DRUM + 0.5, middle, crown - 0.75), (1.2, 0.5, 0.6), mesh.tone(works.OLD[1], 0.08), 0.06, frame_at(middle))
            corners = [spot_on(radius, 360.0 * number / parts, crown) for radius, number in ((DRUM - 0.3, part), (WALK, part), (WALK, part + 1), (DRUM - 0.3, part + 1))]
            mesh.ground("Stone", corners, [(0, 1, 2), (0, 2, 3)])

        if not is_between(middle, [(end - 80.0, end + 14.0)]):
            tall = 1.25 if part % 2 else 0.6
            mesh.block("stone", spot_on(WALK - 0.22, middle, crown + tall * 0.5), (0.44, math.radians(360.0 / parts) * WALK - 0.03, tall), mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.05, frame_at(middle))
            mesh.solid([spot_on(radius, degrees, z) for radius in (WALK - 0.45, WALK) for degrees in (middle - 6.0, middle + 6.0) for z in (crown, crown + 1.1)])

    floor_disc(mesh, crown, DRUM)
    pillars = [spot_on(2.7, degrees, crown) for degrees in (45.0, 135.0, 225.0, 315.0)]

    for foot in pillars:
        mesh.block("stone", foot + UP * 0.25, (0.95, 0.95, 0.5), mesh.tone(works.OLD[2], 0.06), 0.06)
        mesh.block("stone", foot + UP * 2.0, (0.64, 0.64, 3.2), mesh.tone(works.OLD[0], 0.06), 0.07)
        mesh.block("stone", foot + UP * 3.7, (0.92, 0.92, 0.34), mesh.tone(works.OLD[2], 0.06), 0.06)
        mesh.solid_box(foot - (0.4, 0.4, 0.0), foot + (0.4, 0.4, 3.8))

    works.ring_course(mesh, 0.0, 0.0, 3.5, crown + 3.9, 0.5, 0.35, 12, works.OLD[2])
    h.cone_roof(mesh, (0.0, 0.0, crown + 4.35), 4.1, 3.4, h.TILES["teal"], 16)
    mesh.lathe("iron", (0.0, 0.0, 0.0), [(0.55, crown), (0.3, crown + 0.35), (0.26, crown + 0.75), (1.0, crown + 1.05), (1.35, crown + 1.5), (1.22, crown + 1.5), (0.9, crown + 1.15), (0.0, crown + 1.0)], 14, RUST)
    mesh.solid_box((-0.9, -0.9, crown), (0.9, 0.9, crown + 1.4))

    for _ in range(26 if mesh.detail else 9):
        spot = spot_on(math.sqrt(mesh.random.random()) * 1.0, mesh.random.uniform(0, 360), crown + 1.3 + mesh.random.uniform(0.0, 0.25))
        mesh.block("ember" if mesh.random.random() < 0.7 else "iron", spot, (0.42, 0.24, 0.24), srgb("FF9A3C") if mesh.random.random() < 0.6 else srgb("E2561F"), 0.05, frame_at(mesh.random.uniform(0, 360)))

    for degrees in (-49.0, 228.0, 92.0):  # long flags of whoever kept the chain: wine, ochre, one link
        top, axes = spot_on(DRUM + 0.12, degrees, -3.4), frame_at(degrees)
        flag(mesh, top, axes[1], axes[0], 1.7, 6.5)

    h.vine(mesh, faces[11], 0.7, -26.0, -10.0, 2.6, 420)
    h.vine(mesh, faces[14], 0.7, -26.0, -6.0, 2.2, 420)

    return {"fires": [(0.0, 0.0, crown + 1.5)], "lamps": [spot_on(REACH - 0.5, 218.0, 2.2)]}


def flag(mesh: Mesh, top, across, out, wide: float, long: float) -> None:
    """Cloth with a border and a link of the chain, its foot cut in a tail."""
    rows = 9 if mesh.detail else 4
    grid = np.array([[top + across * wide * (part / 4 - 0.5) - UP * (long * row / rows - (0.5 * abs(part / 2 - 1) if row == rows else 0.0) + (0.5 if row == rows else 0.0)) + out * (0.06 + 0.09 * math.sin(row * 0.9 + part)) for part in range(5)] for row in range(rows + 1)])
    colors = np.array([[OCHRE if part in (0, 4) or row == 0 else WINE for part in range(5)] for row in range(rows + 1)])
    mesh.sheet("cloth", grid, colors, both=True)
    mesh.beam(top - across * (wide * 0.62) + out * 0.08 + UP * 0.05, top + across * (wide * 0.62) + out * 0.08 + UP * 0.05, 0.1, 0.1, works.srgb("5A4636"), out)

    if mesh.detail:
        ring = [top - UP * (long * 0.4) + across * 0.34 * math.cos(angle) + UP * 0.58 * math.sin(angle) + out * 0.2 for angle in np.linspace(0, math.tau, 19)]
        mesh.tube("cloth", ring, 0.075, OCHRE, 5)


FALL = 18.0  # from the high channel to the low one


def fall_tower(mesh: Mesh) -> dict:
    """The end of the high line: x is the way the walker comes, 180 the side they come from, the low line leaves at 6. The
    water shot out at -45 and fell to the basin on the low walk."""
    crown = 6.0
    faces = shaft(mesh, -42.0, crown - 0.4, (-30.0, -22.0, -10.5, 4.4))
    gallery(mesh, -FALL, [(-11.0, 23.0), (-79.0, -13.0)], [])
    end = climb(mesh, 32.0, -FALL, 0.0)
    gallery(mesh, 0.0, [(163.0, 197.0), (-53.0, -37.0)], [(end - 72.0, end)])
    climb(mesh, 206.0, 0.0, crown)
    floor_disc(mesh, crown, DRUM)
    parts = 9

    for part in range(parts):  # what is left of the crown: pillars, some still joined by an arch
        degrees = 60.0 + 260.0 * part / (parts - 1)
        tall = (4.6, 4.6, 2.0, 4.6, 4.6, 4.6, 1.2, 3.1, 0.8)[part]
        foot, axes = spot_on(DRUM - 0.5, degrees, crown), frame_at(degrees)
        mesh.block("stone", foot + UP * tall * 0.5, (0.8, 0.8, tall), mesh.tone(works.OLD[0], 0.1), 0.08, axes)
        mesh.solid([foot + axes[0] * a + axes[1] * b + UP * c for a in (-0.4, 0.4) for b in (-0.4, 0.4) for c in (0.0, tall)])

        if tall > 4.0:
            mesh.block("stone", foot + UP * (tall + 0.16), (1.05, 1.05, 0.34), mesh.tone(works.OLD[2], 0.06), 0.06, axes)

        if part in (0, 3, 4):
            for step in range(7):
                share = (step + 0.5) / 7
                angle = degrees + 260.0 / (parts - 1) * share
                mesh.block("stone", spot_on(DRUM - 0.5, angle, crown + 4.75 + 0.85 * math.sin(math.pi * share)), (0.75, 0.5, 0.62), mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.06, frame_at(angle))

    out, along, _up = frame_at(-45.0)

    for side in (-0.75, 0.75):
        mesh.beam(out * (DRUM - 0.2) + along * side + UP * 0.1, out * (REACH + 0.9) + along * side + UP * 0.1, 0.4, 0.9, mesh.tone(works.OLD[2], 0.06), key="stone", bevel=0.07)

    mesh.beam(out * (DRUM - 0.2) - UP * 0.36, out * (REACH + 1.15) - UP * 0.36, 1.9, 0.5, mesh.tone(works.OLD[1], 0.06), key="stone", bevel=0.09)
    mesh.block("iron", out * (DRUM + 0.06) + UP * 0.75, (0.14, 1.3, 1.3), RUST, 0.04, frame_at(-45.0))
    basin = out * (REACH + 1.0) - UP * FALL

    for step in range(16):
        degrees = -45.0 - 120.0 + 240.0 * step / 15
        spot = basin + spot_on(2.7, degrees, 0.18)
        mesh.block("stone", spot, (0.5, 0.86, 0.9), mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.06, frame_at(degrees))
        mesh.solid([spot + frame_at(degrees)[0] * a + frame_at(degrees)[1] * b + UP * c for a in (-0.25, 0.25) for b in (-0.45, 0.45) for c in (-0.9, 0.45)])

    mesh.lathe("stone", basin, [(0.5, -7.0), (1.0, -4.2), (2.1, -1.6), (2.95, -0.55), (2.95, -0.2), (0.0, -0.2)], 16, works.OLD[1])
    ring = [basin + spot_on(2.6, 360.0 * part / 16, -0.2) for part in range(16)]
    mesh.ground("Stone", [basin - UP * 0.2, *ring], [(0, part + 1, (part + 1) % 16 + 1) for part in range(16)])

    for degrees in (112.0, 246.0):
        flag(mesh, spot_on(DRUM + 0.12, degrees, -2.6), frame_at(degrees)[1], frame_at(degrees)[0], 1.7, 6.0)

    h.vine(mesh, faces[16], 0.7, -34.0, -19.0, 2.4, 420)
    h.vine(mesh, faces[4], 0.7, -38.0, -22.0, 2.6, 420)

    return {"lamps": [spot_on(DRUM + 0.4, 150.0, 2.4), spot_on(DRUM + 0.4, 18.0, 2.4 - FALL)], "water": [out * (REACH + 1.1) - UP * 0.1, basin]}


def toward(mesh: Mesh) -> None:
    """The bay that runs into a tower standing at x = BAY: whole below, its low walls end where the gallery begins."""
    with from_pier(mesh):
        works._arch(mesh, works.PIER, BAY - works.PIER, works.SPRING, works.DECK, 3.4)
        works.channel(mesh, 0.0, BAY - REACH + 0.2, tufts=8, vines=1)
        mesh.block("paving", works.on_line(BAY - 2.4, 0.0, TOP - 0.3), (REACH * 0.66, works.OUTER * 2 - 0.1, 0.5), mesh.tone(works.OLD[3], 0.05), 0.04)


def road_bay(mesh: Mesh) -> None:
    """One arch of the Watch Road's bridge, from the middle of a pier to the next; z = 0 is the road."""
    deck, spring, half = -0.95, -9.2, ROAD_HALF
    clear = SPAN - 2.6

    for side in (-1.0, 1.0):
        origin = np.array([0.0 if side > 0 else SPAN, -side * half, spring])
        face = Wall(mesh, origin, (side, 0.0, 0.0), SPAN, deck - spring + 0.1, [{"at": SPAN * 0.5, "z": -0.01, "w": clear, "h": 0.02, "arch": 6.2, "steps": 16}], 0.0)
        face.stones(works.OLD, 0.46, (0.55, 1.15), 0.06)
        face.head(face.openings[0], [works.OLD[2], works.OLD[0]], 0.7, 0.14)
        works._soffit(mesh, face, face.openings[0], half, works.OLD)
        count = 12 if mesh.detail else 1

        for step in range(count):
            first, second = SPAN * (step + 0.01) / count, SPAN * (step + 0.99) / count
            mesh.beam((first, -side * (half + 0.02), deck + 0.16), (second, -side * (half + 0.02), deck + 0.16), 0.5, 0.3, mesh.tone(works.OLD[2], 0.08), key="stone", bevel=0.06)
            mesh.beam((first, -side * (half - 0.22), 0.05), (second, -side * (half - 0.22), 0.05), 0.42, 1.7, mesh.tone(mesh.random.choice(works.OLD), 0.1), key="stone", bevel=0.06)
            mesh.beam((first, -side * (half - 0.22), 0.98), (second, -side * (half - 0.22), 0.98), 0.62, 0.2, mesh.tone(works.OLD[2], 0.08), key="stone", bevel=0.05)

        h.vine(mesh, face, SPAN * mesh.random.uniform(0.1, 0.3), 1.0, 8.0, 2.4, 260)

    rows, lanes = (18, 8) if mesh.detail else (1, 1)

    for row in range(rows):
        for lane in range(lanes):
            wide = (half * 2 - 0.9) / lanes
            shift = 0.5 * (row % 2) if lanes > 1 else 0.0
            middle = min(max(-half + 0.45 + wide * (lane + 0.5 + shift * 0.6), -half + 0.45 + wide * 0.4), half - 0.45 - wide * 0.4)
            mesh.block("paving", (SPAN * (row + 0.5) / rows, middle, -0.3 + mesh.random.uniform(-0.03, 0.02)), (SPAN / rows - 0.03, wide - 0.03, 0.6), mesh.tone(mesh.random.choice(works.OLD) * 0.95, 0.12), 0.05)


def road_pier(mesh: Mesh) -> None:
    """Of the same bridge: from the spring of the arches down past any bed, sharp against the stream on both sides."""
    low, top = -26.0, -9.1
    half, wide = 1.3, ROAD_HALF
    tip = wide + 1.9
    outline = [(-half, -wide), (0.0, -tip), (half, -wide), (half, wide), (0.0, tip), (-half, wide)]

    for first, second in zip(outline, [*outline[1:], outline[0]]):
        start, end = np.array([*first, 0.0]), np.array([*second, 0.0])
        Wall(mesh, start, end - start, float(np.linalg.norm(end - start)), top if abs(first[0]) == abs(second[0]) == half else top - 2.4, bottom=low).stones(works.OLD, 0.5, (0.55, 1.1), 0.06)

    for side in (-1.0, 1.0):
        mesh.polygon("stone", [np.array(point) for point in ((-half, side * wide, top), (0.0, side * tip, top - 2.4), (half, side * wide, top))][:: int(side) * -1], works.OLD[2])

        for edge in (-1.0, 1.0):
            mesh.polygon("stone", [np.array(point) for point in ((edge * half, side * wide, top), (0.0, side * tip, top - 2.4), (edge * half, side * wide, top - 2.4))][:: int(side * edge)], works.OLD[2])

    mesh.block("stone", (0.0, 0.0, top + 0.05), (half * 2 + 0.4, wide * 2 + 0.3, 0.4), mesh.tone(works.OLD[2], 0.05), 0.08)


def basin(mesh: Mesh) -> None:
    """The spring's pool on the floor of the clearing (z = 0): a round kerb, a link of the chain stood on end in it."""
    for step in range(22):
        degrees = 360.0 * (step + 0.5) / 22
        mesh.block("stone", spot_on(4.6, degrees, 0.2), (0.62, 1.28, 0.78), mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.07, frame_at(degrees))

    for step in range(11):
        degrees = 360.0 * (step + 0.5) / 11
        mesh.block("paving", spot_on(5.6, degrees, -0.12), (1.3, 3.0, 0.4), mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.07, frame_at(degrees))

    mesh.lathe("paving", (0.0, 0.0, 0.0), [(4.4, 0.1), (3.6, -0.9), (0.0, -1.1)][::-1], 18, works.OLD[3] * 0.8)
    path = [np.array([1.45 * math.cos(angle), 0.0, 1.7 + math.copysign(1.35, math.sin(angle)) + 1.55 * math.sin(angle)]) for angle in np.linspace(-0.12, math.tau + 0.12, 42)]
    mesh.tube("link", path, 0.42, works.srgb("7A6655"), 10)

    for step in range(14 if mesh.detail else 0):
        spot = spot_on(5.0 + mesh.random.uniform(-0.2, 1.0), mesh.random.uniform(0.0, 360.0), 0.2)
        size = mesh.random.uniform(0.25, 0.55)
        mesh.leaves(spot, (size, size, size), 22, GREENS, 0.2, 1.3)


# ---------- the plain shapes of far away ----------


def far_bay(mesh: Mesh, reach: float = BAY, spring: float = works.SPRING - TOP, rise: float = 3.4, deep: float = 34.0, top: float = 0.95) -> None:
    """A bay and its first pier in some 40 triangles."""
    color, half, pier = np.mean(works.OLD, axis=0) * 0.92, works.OUTER, works.PIER
    head = [(pier + (reach - 2 * pier) * (0.5 - 0.5 * math.cos(math.pi * step / 6)), spring + rise * math.sin(math.pi * step / 6)) for step in range(7)]

    for side in (-1.0, 1.0):
        y = -side * half

        for (first, low), (second, high) in zip(head, head[1:]):
            mesh.polygon("stone", [np.array(point) for point in ((first, y, low), (second, y, high), (second, y, top), (first, y, top))][:: int(side)], color)

        if deep:
            mesh.polygon("stone", [np.array(point) for point in ((-pier, y, -deep), (pier, y, -deep), (pier, y, top), (-pier, y, top))][:: int(side)], color)
            mesh.polygon("stone", [np.array(point) for point in ((side * pier, -half, -deep), (side * pier, half, -deep), (side * pier, half, spring + 0.3), (side * pier, -half, spring + 0.3))][:: int(side)], color * 0.85)

    for (first, low), (second, high) in zip(head, head[1:]):
        mesh.polygon("stone", [np.array(point) for point in ((first, -half, low), (first, half, low), (second, half, high), (second, -half, high))], color * 0.6)

    mesh.polygon("stone", [np.array(point) for point in ((-pier, -half, top), (reach, -half, top), (reach, half, top), (-pier, half, top))], color)


def _sky_arch_face(mesh: Mesh, head: list, y: float, top: float, side: int, color: np.ndarray) -> None:
    """Triangulate the concave arch face without adding a strip of quads."""
    outline = [(x, y, z) for x, z in head] + [(head[-1][0], y, top), (head[0][0], y, top)]
    if side < 0:
        outline = outline[::-1]

    verts = [Vector(v) for v in outline]
    faces = tessellate_polygon([verts])
    pts = np.asarray(outline, float)
    normal = np.array([0.0, -float(side), 0.0])
    tris = []

    for tri in faces:
        ids = list(tri)
        if not isinstance(ids[0], int):
            ids = [verts.index(i) for i in ids]

        a, b, c = pts[ids]
        if np.dot(np.cross(b - a, c - a), normal) < 0:
            ids = ids[::-1]

        tris.append(ids)

    assert len(tris) == len(pts) - 2
    mesh.add("stone", pts, np.tile(normal, (len(pts), 1)), tris, color)


def far_bay_dual(mesh: Mesh) -> None:
    """Two real storeys of the distant bay, within the original 46 triangles."""
    color, half, pier = np.mean(works.OLD, axis=0) * 0.92, works.OUTER, works.PIER

    def head(spring: float, rise: float, steps: int) -> list:
        return [
            (pier + (BAY - 2 * pier) * (0.5 - 0.5 * math.cos(math.pi * i / steps)), spring + rise * math.sin(math.pi * i / steps))
            for i in range(steps + 1)
        ]

    upper = head(works.SPRING - TOP, 3.4, 4)
    lower = head(works.LOW_SPRING - TOP, 2.8, 3)
    lower_top = works.LOW_DECK - TOP
    deep, top = 34.0, 0.95

    for side in (-1, 1):
        y = -side * half
        _sky_arch_face(mesh, upper, y, top, side, color)
        _sky_arch_face(mesh, lower, y, lower_top, side, color)
        mesh.polygon("stone", [np.array(q) for q in ((-pier, y, -deep), (pier, y, -deep), (pier, y, top), (-pier, y, top))][::side], color)
        mesh.polygon("stone", [np.array(q) for q in ((side * pier, -half, -deep), (side * pier, half, -deep), (side * pier, half, works.SPRING - TOP + 0.3), (side * pier, -half, works.SPRING - TOP + 0.3))][::side], color * 0.85)

    for curve in (upper, lower):
        for (first, low), (second, high) in zip(curve, curve[1:]):
            mesh.polygon("stone", [np.array(q) for q in ((first, -half, low), (first, half, low), (second, half, high), (second, -half, high))], color * 0.6)

    for z in (top, lower_top):
        mesh.polygon("stone", [np.array(q) for q in ((-pier, -half, z), (BAY, -half, z), (BAY, half, z), (-pier, half, z))], color)


def far_wall(mesh: Mesh) -> None:
    mesh.block("stone", (BAY * 0.5, 0.0, -3.0), (BAY, works.OUTER * 2 + 0.2, 7.9), np.mean(works.OLD, axis=0) * 0.92, 0.05)


# Seen from anywhere: the towers keep their own collision, so they are built like the city's houses.
TOWERS = {"arches_beacon": beacon, "arches_fall": fall_tower}
PIECES = {
    "arches_toward": toward,
    "arches_road_bay": road_bay,
    "arches_road_pier": road_pier,
    "arches_basin": basin,
}
FAR_SHAPES = {
    "arches_sky": far_bay,
    "arches_sky_dual": far_bay_dual,
    "arches_sky_wide": lambda mesh: far_bay(mesh, BAY * 2, -5.9, 4.3),
    "arches_sky_wall": far_wall,
}
