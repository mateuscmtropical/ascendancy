"""What lines the roads, span by span: rail fences, dry stone walls, posts with a chain hung between them, lamp posts,
milestones, banners, ricks and the ruined arches a road goes through. Built by build_waysides.py into art/wayside.
A span runs 3 m along +x from its first post; the last post of a run is a model of its own (_end). Its front, the side
of the road, is -y. Laid out by features/road/roadside_runs.gd; numbers and shapes are Claude's."""

import math

import numpy as np

from haven_mesh import Mesh, unit
from wayside_works import BARK, CREAM, IRON, LEAVES, MOSS, OCHRE, OLD_THATCH, PALE, ROCK, RUST, THATCH, TIMBER, UP, WALL, WINE, boulder, circle, lantern, limb, weeds

SPAN = 3.0
GREY = np.clip(TIMBER * 0.7 + np.array([0.5, 0.49, 0.46]), 0.0, 1.0)  # wood left out in the rain


def post(mesh: Mesh, x: float = 0.0, tall: float = 1.22, lean: float = 0.0) -> None:
    """Split oak, pointed so that the rain runs off."""
    mesh.beam((x, 0.0, -0.45), (x + lean, 0.0, tall), 0.13, 0.14, mesh.tone(GREY, 0.1), (0, 1, 0), bevel=0.03)
    mesh.lathe("wood", (x + lean, 0.0, tall - 0.01), [(0.088, 0.0), (0.0, 0.1)], 4, GREY * 0.9, smooth=False)


def pole(mesh: Mesh, spots: list, radius: float, tone, sides: int = 8) -> None:
    """A round stick through the spots, all of it cut from the same board of the wood sheet, and its two ends."""
    mesh.tube("wood", spots, radius, tone, sides if mesh.detail else 5)

    for end, before in ((spots[0], spots[1]), (spots[-1], spots[-2])):
        out = unit(np.asarray(end, dtype=float) - np.asarray(before, dtype=float))
        side = unit(np.cross(out, (0.0, 1.0, 0.0) if abs(out[1]) < 0.8 else (1.0, 0.0, 0.0)))
        other = np.cross(out, side)
        mesh.polygon("wood", [np.asarray(end) + (side * math.cos(turn) + other * math.sin(turn)) * radius for turn in circle(7)[:-1]], np.asarray(tone) * 1.15, [(0.5 + 0.02 * math.cos(turn), 0.6 + 0.02 * math.sin(turn)) for turn in circle(7)[:-1]])


def rail_end(mesh: Mesh) -> dict:
    post(mesh, 0.0, 1.22, -0.03)
    weeds(mesh, [(0.05, -0.12)], 9, 0.3)

    return {}


def rail(mesh: Mesh) -> dict:
    """Two split rails let into the post, a third laid on top; not one of them straight."""
    post(mesh, 0.0, 1.22, 0.02)

    for index, (left, right) in enumerate(((0.36, 0.42), (0.7, 0.66), (1.05, 1.07))):
        sag = -0.035 - 0.015 * index
        spots = [(-0.12, 0.03 - 0.03 * index, left), (0.9, 0.05 * math.sin(index * 2.0), (left * 2 + right) / 3 + sag), (2.1, 0.04 * math.cos(index * 3.0), (left + right * 2) / 3 + sag), (3.12, 0.03 - 0.03 * index, right)]
        pole(mesh, spots, 0.055, mesh.tone(GREY, 0.12))

    weeds(mesh, [(0.05, -0.1), (1.7, 0.05)], 10, 0.3)

    return {}


def rail_worn(mesh: Mesh) -> dict:
    """The top rail is gone, one hangs by an end, the post leans."""
    post(mesh, 0.0, 1.08, 0.16)
    pole(mesh, [(-0.1, 0.0, 0.4), (1.4, 0.05, 0.33), (3.1, 0.0, 0.41)], 0.06, mesh.tone(GREY, 0.12))
    pole(mesh, [(0.05, -0.05, 0.78), (1.0, -0.12, 0.42), (2.0, -0.25, 0.06)], 0.058, mesh.tone(GREY, 0.14))
    pole(mesh, [(1.0, -0.55, 0.04), (2.4, -0.42, 0.05), (2.9, -0.5, 0.04)], 0.056, mesh.tone(GREY * 0.85, 0.1))
    weeds(mesh, [(0.05, -0.1), (1.4, -0.3), (2.3, 0.1)], 13, 0.36)

    return {}


def stones(mesh: Mesh, start: float, end: float, heights, moss: float = 0.18) -> None:
    """Courses of field stone between two places along the wall, as high as `heights(x)` says there."""
    courses = 5 if mesh.detail else 2
    tall = 1.0 / courses

    for course in range(courses):
        x = start

        while x < end - 0.06:
            long = mesh.random.uniform(0.3, 0.62) * (1.0 if mesh.detail else 2.1)
            long = end - x if end - x - long < 0.2 else long
            middle = x + long * 0.5
            x += long

            if (course + 0.55) * tall > heights(middle):
                continue

            deep = 0.52 - 0.13 * course / courses
            tilt = mesh.random.uniform(-0.05, 0.05)
            tone = mesh.tone(ROCK[mesh.random.randrange(4)] if mesh.random.random() < 0.6 else WALL[mesh.random.randrange(4)], 0.13) * 1.22
            green = moss * (1.4 if course == courses - 1 else 0.6) * mesh.random.random()
            center = (middle, mesh.random.uniform(-0.03, 0.03), tall * (course + 0.5) - 0.02)
            mesh.block("stone", center, (long * 0.98, deep, tall * 1.03), tone * (1.0 - green) + MOSS * green, 0.045, [(math.cos(tilt), 0, math.sin(tilt)), (0, 1, 0), (-math.sin(tilt), 0, math.cos(tilt))])


def cope(mesh: Mesh, start: float, end: float, heights) -> None:
    """The flat stones set on edge along the top."""
    count = int((end - start) / (0.2 if mesh.detail else 0.75))

    for index in range(count):
        x = start + (end - start) * (index + 0.5) / count

        if heights(x) < 0.97:
            continue

        lean = 0.22 + mesh.random.uniform(-0.1, 0.1)
        size = (0.13 if mesh.detail else 0.6, mesh.random.uniform(0.34, 0.44), mesh.random.uniform(0.2, 0.32))
        mesh.block("stone", (x, 0.0, 1.0 + size[2] * 0.42), size, mesh.tone(ROCK[index % 4], 0.13) * 1.25, 0.04, [(math.cos(lean), 0, math.sin(lean)), (0, 1, 0), (-math.sin(lean), 0, math.cos(lean))])


def drystone(mesh: Mesh) -> dict:
    stones(mesh, 0.0, SPAN, lambda x: 1.1)
    cope(mesh, 0.0, SPAN, lambda x: 1.1)
    weeds(mesh, [(0.7, -0.32), (2.2, -0.3), (1.6, 0.32)], 10, 0.26)

    return {}


def drystone_worn(mesh: Mesh) -> dict:
    """Something leaned on it once: the top lies in the grass."""
    heights = lambda x: 1.1 - 0.85 * math.exp(-((x - 1.55) / 0.72) ** 2)  # noqa: E731
    stones(mesh, 0.0, SPAN, heights, 0.35)
    cope(mesh, 0.0, SPAN, heights)

    for index in range(8 if mesh.detail else 3):
        size = 0.26 + 0.13 * math.sin(index * 2.3)
        boulder(mesh, (0.9 + 0.2 * index, -0.5 - 0.3 * abs(math.sin(index * 1.7)), size * 0.25), (size * 1.3, size, size * 0.8), mesh.tone(ROCK[index % 4], 0.12), 0.4, index)

    weeds(mesh, [(1.2, -0.6), (1.7, 0.1), (2.3, -0.5), (0.4, 0.3)], 13, 0.34)

    return {}


def drystone_end(mesh: Mesh) -> dict:
    """The wall ends in a pillar of bigger stones."""
    for course in range(4 if mesh.detail else 2):
        tall = 1.24 / (4 if mesh.detail else 2)
        mesh.block("stone", (0.02 * math.sin(course * 2.0), 0.0, tall * (course + 0.5) - 0.04), (0.56 - 0.02 * course, 0.6 - 0.02 * course, tall * 1.02), mesh.tone(ROCK[course % 4], 0.1), 0.05)

    mesh.block("stone", (0.0, 0.0, 1.26), (0.66, 0.68, 0.12), mesh.tone(ROCK[2], 0.05) * 0.85 + MOSS * 0.15, 0.04)
    weeds(mesh, [(0.0, -0.4), (0.3, 0.3)], 10, 0.28)

    return {}


def bollard(mesh: Mesh) -> None:
    """A squat stone post with a ring of iron through it and the mark of the Chain."""
    mesh.lathe("stone", (0.0, 0.0, -0.3), [(0.25, 0.0), (0.24, 0.4), (0.2, 0.95), (0.21, 1.08), (0.17, 1.2), (0.0, 1.27)], 8 if mesh.detail else 6, mesh.tone(ROCK[1], 0.06), smooth=False)
    mesh.lathe("iron", (0.0, 0.0, 0.62), [(0.225, 0.0), (0.24, 0.02), (0.235, 0.07), (0.215, 0.09)], 10 if mesh.detail else 6, IRON * 0.8 + RUST * 0.2)


def chain_end(mesh: Mesh) -> dict:
    bollard(mesh)
    weeds(mesh, [(0.12, -0.24)], 9, 0.28)

    return {}


def chain(mesh: Mesh) -> dict:
    """The road that goes to the Anchor is railed with iron: links as long as a forearm hung from stone to stone."""
    bollard(mesh)
    hang = lambda share: np.array([0.21 + share * (SPAN - 0.42), 0.0, 0.66 - 0.34 * (1.0 - (2.0 * share - 1.0) ** 2)])  # noqa: E731

    if not mesh.detail:
        mesh.tube("iron", [hang(share) for share in np.linspace(0.0, 1.0, 6)], 0.04, IRON * 0.7 + RUST * 0.3, 4)

        return {}

    count = 15

    for index in range(count):
        middle, along = hang((index + 0.5) / count), unit(hang((index + 1.0) / count) - hang(index / count))
        side = np.array([0.0, 1.0, 0.0]) if index % 2 else unit(np.cross(along, (0.0, 1.0, 0.0)))
        ring = [middle + along * 0.115 * math.cos(turn) + side * 0.055 * math.sin(turn) for turn in circle(11)]
        mesh.tube("iron", ring, 0.02, mesh.tone(IRON * 0.62 + RUST * 0.38, 0.12), 5)

    weeds(mesh, [(0.1, -0.24), (1.7, 0.0)], 9, 0.28)

    return {}


# ---------- one by one ----------


def road_lamp(mesh: Mesh) -> dict:
    """A crook of iron on a stone foot, with a lantern on its hook: the road by night."""
    mesh.block("stone", (0.0, 0.0, 0.12), (0.52, 0.52, 0.5), mesh.tone(ROCK[2], 0.05), 0.07)
    mesh.block("stone", (0.0, 0.0, 0.44), (0.38, 0.38, 0.2), mesh.tone(ROCK[0], 0.05), 0.05)
    crook = [(0.0, 0.0, 0.4), (0.0, 0.0, 1.6), (0.0, 0.0, 2.75)]
    crook += [(0.0, -0.36 + 0.36 * math.cos(turn), 2.75 + 0.42 * math.sin(turn)) for turn in np.linspace(0.25, math.pi, 9 if mesh.detail else 5)]
    mesh.tube("iron", crook, 0.042, IRON * 0.75, 8 if mesh.detail else 5)

    for z in (0.62, 1.55, 2.5):
        mesh.lathe("iron", (0.0, 0.0, z), [(0.045, 0.0), (0.07, 0.03), (0.045, 0.06)], 8, IRON * 0.85)

    if mesh.detail:
        curl = [(0.0, -0.09 - 0.17 * share * math.cos(share * 7.0), 2.38 + 0.2 * share * math.sin(share * 7.0) + 0.05) for share in np.linspace(1.0, 0.15, 14)]
        mesh.tube("iron", curl, 0.018, IRON * 0.75, 5)

    lantern(mesh, (0.0, -0.72, 2.7))
    mesh.solid_box((-0.24, -0.24, 0.0), (0.24, 0.24, 2.6))
    weeds(mesh, [(0.2, -0.26), (-0.26, 0.2)], 11, 0.3)

    return {"lamps": [(0.0, -0.72, 2.35)]}


def milestone(mesh: Mesh) -> dict:
    """A rounded slab with a link cut in it and a notch for every league to the Anchor."""
    outline = [(-0.27, -0.3), (0.27, -0.3)] + [(0.27 * math.cos(turn), 0.82 + 0.25 * math.sin(turn)) for turn in np.linspace(0.0, math.pi, 13 if mesh.detail else 6)]
    front, back = [np.array([(x * grow, y, z) for x, z in outline]) for y, grow in ((-0.11, 0.96), (0.11, 1.0))]
    tone = mesh.tone(ROCK[2], 0.04)
    mesh.polygon("stone", front, tone)
    mesh.polygon("stone", back[::-1], tone * 0.9)

    for index in range(len(outline)):
        after = (index + 1) % len(outline)
        mesh.polygon("stone", [front[index], back[index], back[after], front[after]], tone * 0.94)

    if mesh.detail:
        for flip in (-1.0, 1.0):
            ring = [(0.1 * math.cos(turn), -0.118, 0.72 + flip * 0.085 + 0.12 * math.sin(turn)) for turn in circle(17)]
            mesh.tube("iron", ring, 0.017, RUST * 0.8 + IRON * 0.2, 5)

        for notch in range(5):
            mesh.block("stone", (-0.14 + 0.07 * notch, -0.112, 0.4), (0.022, 0.012, 0.13), ROCK[3] * 0.5, 0.002)

    boulder(mesh, (0.36, -0.05, 0.02), (0.4, 0.34, 0.26), mesh.tone(ROCK[1]), 0.5, 3)
    boulder(mesh, (-0.36, 0.08, 0.0), (0.3, 0.3, 0.2), mesh.tone(ROCK[3]), 0.5, 5)
    mesh.solid_box((-0.27, -0.12, 0.0), (0.27, 0.12, 1.05))
    weeds(mesh, [(-0.3, -0.2), (0.15, -0.22), (0.3, 0.2)], 12, 0.32)

    return {}


def streamer(mesh: Mesh, left: float, wide: float, top: float, long: float, has_link: bool) -> None:
    """A cloth that ends in two tongues, wine with an ochre hem; on the long ones two links of the Chain, sewn on both
    faces."""

    def spot(across: float, down: float, off: float = 0.0) -> np.ndarray:
        fork = 0.5 * (1.0 - abs(2.0 * across - 1.0)) * max(0.0, down * 8.0 - 7.0)
        swing = 0.13 * math.sin(down * 6.0 + across * 2.0) * down + 0.05 * math.sin(across * 7.0 + down * 3.0)

        return np.array([left + wide * across + 0.06 * down * math.sin(down * 4.0), -0.05 + swing + off, top - long * down + fork])

    downs, acrosses = np.linspace(0.0, 1.0, 25 if mesh.detail else 9), (0.0, 0.1, 0.11, 0.3, 0.5, 0.7, 0.89, 0.9, 1.0) if mesh.detail else (0.0, 0.5, 1.0)
    grid = np.array([[spot(across, down) for across in acrosses] for down in downs])
    tones = np.array([[OCHRE if mesh.detail and abs(across - 0.5) > 0.395 else WINE * (1.15 - 0.3 * down) for across in acrosses] for down in downs])
    mesh.sheet("cloth", grid, tones.reshape(-1, 3), both=True, flip=True)

    for middle in (0.3, 0.42) if has_link and mesh.detail else ():
        for face in (-0.012, 0.012):
            ring = [[spot(0.5 + reach * math.cos(turn), middle + reach * 1.5 * wide / long * math.sin(turn), face) for turn in circle(25)] for reach in (0.13, 0.21)]
            mesh.sheet("cloth", np.array(ring), OCHRE, both=True, flip=True)


def barrow_pole(mesh: Mesh) -> dict:
    """The road of the Old Barrow is told by its poles: a bent trunk with her hump carved on top, a bell and a streamer,
    so that whoever waits hears which way the wind brings her."""
    pole(mesh, [(0.0, 0.0, -0.4), (0.06, 0.0, 1.8), (-0.05, -0.03, 4.0), (0.0, 0.0, 6.4)], 0.15, mesh.tone(GREY), 10)
    hump = [((-0.62, 0.0, 6.35), 0.09), ((-0.32, 0.0, 6.58), 0.21), ((0.08, 0.0, 6.72), 0.29), ((0.48, 0.0, 6.52), 0.18), ((0.8, 0.0, 6.3), 0.08)]
    limb(mesh, "plaster", hump, PALE * 0.95, 11, 0.9)
    mesh.beam((0.0, -0.02, 5.8), (0.0, -0.95, 6.0), 0.09, 0.1, TIMBER, (1, 0, 0))
    mesh.lathe("iron", (0.0, -0.84, 5.4), [(0.19, 0.0), (0.165, 0.07), (0.115, 0.22), (0.1, 0.31), (0.0, 0.38)], 10, OCHRE * 0.8)
    mesh.tube("iron", [(0.0, -0.84, 5.74), (0.0, -0.84, 5.96)], 0.016, IRON, 5)
    mesh.beam((-0.12, 0.05, 5.72), (1.12, 0.05, 5.72), 0.07, 0.07, TIMBER)
    streamer(mesh, 0.18, 0.86, 5.7, 3.1, False)

    for z, tone in ((1.1, WINE), (1.5, CREAM), (1.9, WINE)):
        mesh.lathe("cloth", (0.05, 0.0, z), [(0.158, 0.0), (0.165, 0.2), (0.158, 0.4)], 10, tone)

    for index in range(5):
        turn = math.tau * index / 5.0
        boulder(mesh, (0.27 * math.cos(turn), 0.27 * math.sin(turn), 0.03), (0.34, 0.3, 0.32), mesh.tone(ROCK[index % 4]), 0.4, index)

    mesh.solid_box((-0.15, -0.15, 0.0), (0.15, 0.15, 5.0))
    weeds(mesh, [(0.3, -0.3), (-0.3, 0.2)], 12, 0.36)

    return {}


def road_banner(mesh: Mesh) -> dict:
    """A long wine cloth with a link on it, on a pole as tall as a house: one is seen from the next."""
    pole(mesh, [(0.0, 0.0, -0.4), (0.02, 0.0, 3.0), (0.0, 0.0, 7.3)], 0.1, mesh.tone(GREY * 0.9))
    mesh.lathe("iron", (0.0, 0.0, 7.25), [(0.07, 0.0), (0.09, 0.05), (0.04, 0.12), (0.06, 0.2), (0.0, 0.5)], 8, IRON)
    mesh.beam((-0.12, -0.05, 6.95), (1.25, -0.05, 6.95), 0.06, 0.07, TIMBER)
    streamer(mesh, 0.14, 1.02, 6.9, 4.1, True)

    for index in range(4):
        turn = math.tau * index / 4.0 + 0.4
        boulder(mesh, (0.24 * math.cos(turn), 0.24 * math.sin(turn), 0.03), (0.34, 0.3, 0.3), mesh.tone(ROCK[index]), 0.4, index)

    mesh.solid_box((-0.12, -0.12, 0.0), (0.12, 0.12, 5.0))
    weeds(mesh, [(0.3, -0.3), (-0.3, 0.2)], 12, 0.34)

    return {}


def rick(mesh: Mesh) -> dict:
    """Hay built round a pole, with a cap tied down against the wind."""
    profile = [(1.15, 0.0), (1.42, 0.35), (1.5, 0.95), (1.36, 1.6), (0.95, 2.25), (0.45, 2.75), (0.08, 3.0)]
    rows = []

    for index, (radius, z) in enumerate(profile if mesh.detail else profile[::2]):
        rows.append([((radius + 0.06 * math.sin(turn * 9.0 + index * 2.0) + 0.04 * math.sin(turn * 17.0 - index)) * math.cos(turn), (radius + 0.05 * math.cos(turn * 7.0 + index)) * math.sin(turn), z) for turn in circle(33 if mesh.detail else 11)])

    grid = np.array(rows)
    wave = 0.5 + 0.5 * np.sin(np.arange(grid.shape[1]) * 2.9)[None, :, None] * np.cos(np.arange(grid.shape[0]) * 2.0)[:, None, None]
    mesh.sheet("straw", grid, ((THATCH * 1.08) * (0.84 + 0.2 * wave)).reshape(-1, 3), uv_scale=3.0)
    pole(mesh, [(0.0, 0.0, 2.6), (0.05, 0.0, 3.5)], 0.05, TIMBER)

    for index in range(4 if mesh.detail else 0):
        turn = math.tau * index / 4.0 + 0.3
        rope = [(radius * 1.05 * math.cos(turn), radius * 1.05 * math.sin(turn), z + 0.03) for radius, z in profile[:0:-1][:5]]
        mesh.tube("wood", rope, 0.02, OLD_THATCH * 0.8, 5)
        boulder(mesh, (rope[-1][0] * 1.06, rope[-1][1] * 1.06, rope[-1][2] - 0.1), (0.2, 0.2, 0.24), ROCK[index], 0.0, index)

    if mesh.detail:  # what fell round it, and the fork left in it
        for index in range(26):
            turn, away = index * 2.4, 1.3 + 0.5 * (index % 5) / 5.0
            foot = np.array([away * math.cos(turn), away * math.sin(turn), 0.04])
            mesh.beam(foot, foot + (0.3 * math.cos(turn + 1.0), 0.3 * math.sin(turn + 1.0), 0.05), 0.02, 0.012, THATCH, key="wood", bevel=0.002)

        pole(mesh, [(0.9, -1.9, 0.9), (0.75, -1.1, 1.35)], 0.022, PALE)

    mesh.solid([(radius * math.cos(turn), radius * math.sin(turn), z) for radius, z in ((1.3, 0.0), (1.4, 0.9), (0.9, 2.2)) for turn in circle(9)[:-1]])

    return {}


def road_arch(mesh: Mesh) -> dict:
    """What is left of a gate over the road: two piers, the arch between them broken at one shoulder, ivy on it. The road
    (6.4 m) goes through along y."""
    half, thick, spring = 4.5, 1.5, 4.6

    for side in (-1.0, 1.0):
        courses = 9 if mesh.detail else 3

        for course in range(courses):
            tall = spring / courses
            count = 3 if mesh.detail else 1

            for number in range(count):
                wide = 1.7 / count
                x = side * half - 0.85 + wide * (number + 0.5) + 0.02 * math.sin(course * 3.0 + number)
                mesh.block("stone", (x, 0.0, tall * (course + 0.5) - 0.1), (wide * 0.985, thick + 0.05 * math.sin(course * 2.0 + number * 5.0), tall * 1.01), mesh.tone(WALL[(course + number) % 4], 0.1), 0.05)

        mesh.block("stone", (side * half, 0.0, 0.1), (2.1, thick + 0.4, 0.6), mesh.tone(ROCK[1], 0.04), 0.08)
        mesh.block("stone", (side * half, 0.0, spring + 0.02), (2.0, thick + 0.32, 0.3), mesh.tone(ROCK[2], 0.04), 0.06)
        mesh.solid_box((side * half - 0.95, -0.85, -0.3), (side * half + 0.95, 0.85, spring + 0.2))

    stones_of_arch = 17
    inner, outer = half - 0.85, half - 0.05

    for index in range(stones_of_arch):
        if index in (11, 12):  # fallen: it lies beside the pier
            continue

        turn = math.pi * (index + 0.5) / stones_of_arch
        out, along = np.array([math.cos(turn), 0.0, math.sin(turn)]), np.array([-math.sin(turn), 0.0, math.cos(turn)])
        droop = 0.12 if index in (10, 13) else 0.0
        middle = np.array([0.0, 0.0, spring + 0.15 - droop]) + out * (inner + outer) * 0.5 * (1.0, 1.0, 0.92)
        mesh.block("stone", middle, ((inner + outer) * 0.5 * math.pi / stones_of_arch * 0.97, thick * 0.92, outer - inner), mesh.tone(WALL[index % 4], 0.12), 0.05, [along, np.array([0.0, 1.0, 0.0]), np.cross(along, (0.0, 1.0, 0.0))])

    for number in range(11 if mesh.detail else 4):  # the wall that stood on it, on the side that holds
        x = 4.9 - 0.52 * number
        top = 9.4 - 0.32 * number + 0.3 * math.sin(number * 2.0)
        low = spring + 0.3 + math.sqrt(max(outer**2 - x**2, 0.0)) * 0.92

        while low < top - 0.1:
            tall = min(0.5 if mesh.detail else 1.6, top - low)
            mesh.block("stone", (x if mesh.detail else 4.6 - 1.4 * number, 0.0, low + tall * 0.5), (0.53 if mesh.detail else 1.5, thick * 0.8, tall * 1.01), mesh.tone(WALL[number % 4], 0.12), 0.04)
            low += tall

    mesh.place(-6.5, -1.6, 0.25, 24.0)
    mesh.block("stone", (0.0, 0.0, 0.1), (1.25, 1.3, 0.8), mesh.tone(WALL[1]), 0.06)
    mesh.place(-7.4, 0.6, 0.1, -40.0)
    mesh.block("stone", (0.0, 0.0, 0.05), (1.2, 1.2, 0.8), mesh.tone(WALL[2]) * 0.85 + MOSS * 0.15, 0.06, [(0.95, 0, 0.3), (0, 1, 0), (-0.3, 0, 0.95)])
    mesh.place(0.0, 0.0, 0.0)
    mesh.solid_box((-7.9, -2.2, -0.2), (-5.7, 1.1, 0.8))

    for x, z, size in ((5.2, 2.2, 1.0), (5.3, 4.2, 1.2), (4.6, 6.4, 1.3), (3.4, 8.2, 1.1), (-5.1, 1.4, 0.9), (-4.9, 3.6, 0.7)):
        for face in (-1.0, 1.0):
            mesh.leaves((x, face * thick * 0.5, z), (size * 0.6, 0.22, size), 80, LEAVES, 0.2, 0.2)

    weeds(mesh, [(3.4, -1.0), (5.6, -1.0), (5.5, 0.9), (-5.6, -0.9), (-3.5, 0.9), (-7.0, -0.7)], 16, 0.42)

    return {}


def field_gate(mesh: Mesh) -> dict:
    """The way into the field, left open."""
    for x in (0.0, SPAN):
        mesh.beam((x, 0.0, -0.45), (x, 0.0, 1.5), 0.2, 0.2, mesh.tone(TIMBER, 0.06), (0, 1, 0), bevel=0.04)

    mesh.place(0.12, 0.0, 0.0, 62.0)

    for z in (0.25, 0.5, 0.76, 1.02, 1.24):
        mesh.beam((0.0, 0.0, z), (2.6, 0.0, z), 0.05, 0.1, mesh.tone(GREY, 0.08), UP)

    for x in (0.04, 1.3, 2.56):
        mesh.beam((x, -0.04, 0.15), (x, -0.04, 1.34), 0.05, 0.1, mesh.tone(GREY, 0.08), (1, 0, 0))

    mesh.beam((0.06, -0.06, 0.22), (2.52, -0.06, 1.24), 0.04, 0.09, mesh.tone(GREY, 0.08), UP)
    mesh.place(0.0, 0.0, 0.0)
    weeds(mesh, [(0.0, -0.2), (3.0, 0.2)], 11, 0.32)

    return {}


PIECES = {
    "rail": rail, "rail_worn": rail_worn, "rail_end": rail_end, "field_gate": field_gate,
    "drystone": drystone, "drystone_worn": drystone_worn, "drystone_end": drystone_end,
    "chain": chain, "chain_end": chain_end,
    "road_lamp": road_lamp, "milestone": milestone, "road_banner": road_banner, "barrow_pole": barrow_pole, "rick": rick, "road_arch": road_arch,
}
