"""What the great slimes build (features/wilds/almostead.gd): houses that are only the look of a house, poured from
themselves, with a true door stuck on the front and the last meals still inside; a well that is a pool of rust under a
fallen shackle of the chain; a table laid for nobody; washing that is pelts. They swallowed people once and kept the
shape. Front looks along -y (the game's +z), z = 0 is the ground. Each returns its glows. Numbers are Claude's."""

import math

import numpy as np

from haven_house import srgb
from haven_mesh import Mesh, noise, unit
from wayside_works import BONE, BONE_DARK, CHAR, IRON, PALE, ROCK, RUST, TIMBER, boulder, circle, limb, weeds

GEL, GEL_DEEP, GEL_PALE = srgb("5FBF4A"), srgb("2F7F3C"), srgb("A9DE6B")
OLD_WOOD, GREY_WOOD, PAINT = srgb("6E5138"), srgb("8D8272"), srgb("4B6E7C")
BOAR_HIDE, WOLF_HIDE = srgb("6A4A35"), srgb("7D8087")
CREAM, WINE = srgb("E6DAC0"), srgb("84343F")
STEEL = srgb("9A9FA3")


BRIGHT_BONE = np.minimum(np.asarray(BONE) * 1.22, 1.0)


def poured(mesh: Mesh, rows: list, seed: float, lobes: float = 0.05, tone=GEL) -> None:
    """A body of jelly through (z, half x, half y, squareness, shift x) rows: a wall that remembers being poured."""
    sides = 49 if mesh.detail else 21
    turns = circle(sides)
    fine = []

    for low, high in zip(rows, rows[1:]):
        for share in np.linspace(0.0, 1.0, 5 if mesh.detail else 3)[:-1]:
            fine.append([a + (b - a) * share for a, b in zip(low, high)])

    fine.append(list(rows[-1]))
    grid = []

    for z, wide, deep, square, shift in fine:
        ring = []

        for turn in turns:
            c, s = math.cos(turn), math.sin(turn)
            swell = 1.0 + lobes * (math.sin(turn * 5.0 + seed) * 0.6 + math.sin(turn * 9.0 - seed * 2.0 + z * 1.3) * 0.4)
            x = math.copysign(abs(c) ** (2.0 / square), c) * wide * swell
            y = math.copysign(abs(s) ** (2.0 / square), s) * deep * swell
            ring.append((x + shift, y, max(z + 0.05 * math.sin(turn * 3.0 + z * 2.0 + seed) * min(z, 1.0), 0.0)))

        grid.append(ring)

    grid = np.array(grid)
    share = np.clip(grid[..., 2] / max(rows[-1][0], 0.1), 0.0, 1.0)[..., None]
    run = noise(grid.reshape(-1, 3) * np.array([1.0, 1.0, 0.25]), 1.4, int(seed * 7) + 1).reshape(*grid.shape[:2], 1)
    color = np.asarray(GEL_DEEP) * (1.0 - share) + np.asarray(tone) * share
    mesh.sheet("gel", grid, (color * (0.8 + 0.4 * run)).reshape(-1, 3))


def puddle(mesh: Mesh, x: float, y: float, reach: float, rise: float, seed: float, squash: float = 1.0) -> None:
    mesh.place(x, y, 0.0, seed * 40.0)
    poured(mesh, [(0.0, reach, reach * squash, 2.0, 0.0), (rise * 0.55, reach * 0.94, reach * squash * 0.94, 2.0, 0.0), (rise * 0.92, reach * 0.8, reach * squash * 0.8, 2.0, 0.0), (rise, reach * 0.4, reach * squash * 0.4, 2.0, 0.0), (rise, 0.001, 0.001, 2.0, 0.0)], seed, 0.12)
    mesh.place(0.0, 0.0, 0.0)


def skeleton(mesh: Mesh, at, turn: float, is_wolf: bool, rise: float = 0.0, scale: float = 1.0) -> None:
    """What is left of a boar or of a wolf, lying on its side or hanging in the jelly."""
    long, back = (0.72, 0.52) if is_wolf else (0.62, 0.6)
    mesh.place(at[0], at[1], at[2], turn)
    s = scale
    spine = [((x * s, 0.0, (back + 0.1 * math.sin(x * 2.4) + rise * x) * s), 0.045 * s) for x in np.linspace(-long, long, 9 if mesh.detail else 4)]
    limb(mesh, "plaster", spine, BRIGHT_BONE, 7)

    for index in range(7 if mesh.detail else 3):
        x = -0.32 + index * (0.13 if mesh.detail else 0.3)

        for side in (-1.0, 1.0):
            hoop = [((x * s, side * s * 0.24 * math.sin(share * 2.6), (back - 0.02 - 0.36 * (1.0 - math.cos(share * 2.6)) * 0.5 + rise * x) * s), 0.02 * s) for share in np.linspace(0.0, 1.0, 6 if mesh.detail else 4)]
            limb(mesh, "plaster", hoop, BRIGHT_BONE, 5)

    head = np.array([(long + 0.22), 0.0, back + 0.02 + rise * long]) * s
    snout = 0.34 if is_wolf else 0.42
    limb(mesh, "plaster", [(head - (0.12 * s, 0, -0.04 * s), 0.1 * s), (head, 0.14 * s), (head + np.array([snout * 0.5, 0, -0.08]) * s, 0.09 * s), (head + np.array([snout, 0, -0.13]) * s, 0.055 * s)], BRIGHT_BONE, 10)

    for side in (-1.0, 1.0):
        limb(mesh, "plaster", [(head + np.array([0.06, side * 0.08, 0.03]) * s, 0.045 * s), (head + np.array([0.08, side * 0.125, 0.03]) * s, 0.04 * s)], CHAR, 6)

        if not is_wolf:  # tusks
            limb(mesh, "plaster", [(head + np.array([0.3, side * 0.06, -0.12]) * s, 0.03 * s), (head + np.array([0.36, side * 0.14, -0.04]) * s, 0.024 * s), (head + np.array([0.33, side * 0.16, 0.08]) * s, 0.006 * s)], BONE * 1.1, 6)

        for x, bend in ((-long * 0.8, 0.12), (long * 0.6, -0.1)):
            hip = np.array([x, side * 0.1, back - 0.06 + rise * x])
            limb(mesh, "plaster", [(hip * s, 0.04 * s), ((hip + (bend, side * 0.06, -0.24)) * s, 0.026 * s), ((hip + (-bend * 0.4, side * 0.08, -0.5)) * s, 0.02 * s)], BONE_DARK * 1.15, 6)

    mesh.place(0.0, 0.0, 0.0)


def door(mesh: Mesh, at, lean: float, tone, tall: float = 1.95) -> None:
    """Somebody's front door, hinges and all, with nothing it belongs to."""
    up = unit((lean, 0.09, 1.0))
    along = unit(np.cross((0.0, -1.0, 0.0), up)) * -1.0
    axes = np.array([up, along, np.cross(up, along)])
    foot = np.asarray(at, dtype=float)

    for index in range(4):
        spot = foot + along * (-0.36 + 0.24 * index) + up * tall * 0.5
        mesh.block("wood", spot, (tall, 0.225, 0.07), mesh.tone(tone, 0.1), 0.012, axes)

    for z in (0.35, tall - 0.4):
        mesh.block("iron", foot + up * z - (0.0, 0.05, 0.0), (0.09, 0.8, 0.03), IRON, 0.01, axes)

    for side in (-1.0, 1.0):
        mesh.block("wood", foot + along * side * 0.56 + up * tall * 0.5, (tall + 0.12, 0.15, 0.17), mesh.tone(OLD_WOOD, 0.1), 0.02, axes)

    mesh.block("wood", foot + up * (tall + 0.09), (0.17, 1.42, 0.2), mesh.tone(OLD_WOOD, 0.1), 0.02, axes)
    mesh.lathe("iron", foot + along * 0.27 + up * tall * 0.48 - (0.0, 0.1, 0.0), [(0.001, -0.045), (0.045, 0.0), (0.001, 0.045)], 8, RUST)


def window(mesh: Mesh, x: float, y: float, z: float, tilt: float) -> None:
    """A window frame pressed into the jelly, with no room behind it."""
    side, up = np.array([math.cos(tilt), 0.0, math.sin(tilt)]), np.array([-math.sin(tilt), 0.0, math.cos(tilt)])
    middle = np.array([x, y, z])

    for sign in (-1.0, 1.0):
        mesh.beam(middle + side * 0.36 * sign - up * 0.42, middle + side * 0.36 * sign + up * 0.42, 0.09, 0.1, mesh.tone(GREY_WOOD), (0, 1, 0))
        mesh.beam(middle - side * 0.42 + up * 0.4 * sign, middle + side * 0.42 + up * 0.4 * sign, 0.09, 0.1, mesh.tone(GREY_WOOD), (0, 1, 0))

    mesh.beam(middle - up * 0.4, middle + up * 0.4, 0.05, 0.05, mesh.tone(GREY_WOOD), (0, 1, 0))
    mesh.beam(middle - side * 0.36, middle + side * 0.36, 0.05, 0.05, mesh.tone(GREY_WOOD), (0, 1, 0))


def lost_lantern(mesh: Mesh, x: float, y: float, z: float) -> None:
    mesh.lathe("iron", (x, y, z), [(0.001, 0.0), (0.13, 0.0), (0.13, 0.04), (0.1, 0.05)], 8, IRON)
    mesh.lathe("lantern", (x, y, z + 0.05), [(0.09, 0.0), (0.105, 0.1), (0.09, 0.22)], 8, srgb("FFC46B"))
    mesh.lathe("iron", (x, y, z + 0.27), [(0.12, 0.0), (0.05, 0.09), (0.001, 0.11)], 8, IRON)


def bucket(mesh: Mesh, x: float, y: float, z: float, tone=PALE) -> None:
    mesh.lathe("wood", (x, y, z), [(0.001, 0.0), (0.13, 0.0), (0.17, 0.3), (0.15, 0.3), (0.12, 0.05), (0.001, 0.05)], 12, tone)
    mesh.lathe("iron", (x, y, z + 0.2), [(0.158, 0.0), (0.168, 0.03)], 12, IRON)


def boots(mesh: Mesh, x: float, y: float, z: float) -> None:
    for side in (-0.12, 0.12):
        limb(mesh, "cloth", [((x + side, y, z + 0.36), 0.085), ((x + side, y, z + 0.1), 0.075), ((x + side, y - 0.08, z + 0.06), 0.07), ((x + side, y - 0.22, z + 0.05), 0.055)], CHAR * 2.2, 8)


# ---------- the houses that are not ----------


def house_gable(mesh: Mesh) -> dict:
    """The look of a cottage: gables, a ridge that sags, a chimney nothing burns under, a boar in the front room."""
    poured(mesh, [(0.0, 3.05, 2.55, 2.4, 0.0), (0.12, 2.75, 2.3, 2.6, 0.0), (0.45, 2.35, 1.92, 4.0, 0.0), (1.3, 2.2, 1.8, 5.0, 0.03), (2.15, 2.24, 1.86, 5.0, 0.05), (2.38, 2.42, 2.05, 4.6, 0.06), (2.62, 2.32, 1.82, 4.0, 0.08), (3.35, 2.05, 0.98, 3.4, 0.13), (3.8, 1.75, 0.4, 2.8, 0.16), (3.95, 1.45, 0.14, 2.2, 0.16), (3.98, 0.5, 0.03, 2.0, 0.16)], 1.3, 0.035)
    mesh.place(1.05, 0.25, 3.0)
    poured(mesh, [(0.0, 0.42, 0.4, 4.0, 0.0), (0.7, 0.36, 0.34, 4.0, 0.05), (1.25, 0.34, 0.32, 4.0, 0.1), (1.35, 0.44, 0.42, 4.0, 0.12), (1.55, 0.42, 0.4, 3.5, 0.13), (1.64, 0.2, 0.2, 2.0, 0.14), (1.65, 0.01, 0.01, 2.0, 0.14)], 2.7, 0.05)
    mesh.place(0.0, 0.0, 0.0)
    door(mesh, (-0.55, -1.94, 0.02), 0.07, PAINT)
    window(mesh, 1.15, -1.9, 1.4, 0.13)
    skeleton(mesh, (-0.1, 0.0, 2.05), 12.0, False, 0.16, 1.35)
    boots(mesh, 0.45, -0.6, 0.55)
    bucket(mesh, 0.5, 0.3, 1.45)
    lost_lantern(mesh, -1.55, -0.4, 1.35)
    mesh.solid_box((-2.2, -1.95, 0.0), (2.25, 1.85, 2.5))
    mesh.solid_box((-1.8, -0.7, 2.5), (1.95, 0.7, 3.8))

    return {"glows": [(-1.55, -0.4, 1.5)]}


def house_tall(mesh: Mesh) -> dict:
    """Two floors as somebody remembers them, leaning; a cartwheel stands for the round window; a wolf upstairs."""
    poured(mesh, [(0.0, 2.35, 2.3, 2.3, 0.0), (0.14, 2.05, 2.0, 2.6, 0.0), (0.5, 1.62, 1.56, 4.0, 0.0), (1.7, 1.5, 1.45, 5.0, 0.06), (2.3, 1.56, 1.52, 5.0, 0.1), (2.5, 1.82, 1.76, 4.6, 0.13), (2.8, 1.78, 1.72, 4.4, 0.16), (4.0, 1.7, 1.62, 4.4, 0.3), (4.35, 1.95, 1.8, 4.0, 0.36), (4.6, 1.7, 1.55, 3.6, 0.4), (5.5, 0.85, 0.75, 2.8, 0.55), (6.1, 0.3, 0.28, 2.2, 0.72), (6.35, 0.04, 0.04, 2.0, 0.8)], 4.1, 0.04)
    door(mesh, (0.1, -1.62, 0.02), -0.05, WINE, 1.85)
    middle = np.array([0.24, -1.83, 3.35])

    for index in range(16 if mesh.detail else 8):  # the wheel
        turn, after = math.tau * index / (16 if mesh.detail else 8), math.tau * (index + 1) / (16 if mesh.detail else 8)
        mesh.beam(middle + (0.62 * math.cos(turn), 0, 0.62 * math.sin(turn)), middle + (0.62 * math.cos(after), 0, 0.62 * math.sin(after)), 0.08, 0.1, mesh.tone(OLD_WOOD), (0, 1, 0), bevel=0.01)

    for index in range(8):
        turn = math.tau * index / 8.0 + 0.2
        mesh.beam(middle, middle + (0.6 * math.cos(turn), 0, 0.6 * math.sin(turn)), 0.05, 0.05, mesh.tone(OLD_WOOD), (0, 1, 0), bevel=0.01)

    window(mesh, 0.95, -1.5, 1.35, -0.16)
    skeleton(mesh, (0.2, 0.0, 3.62), 8.0, True, -0.1, 1.1)
    lost_lantern(mesh, 0.5, -0.2, 1.1)
    bucket(mesh, -0.6, 0.4, 0.5, TIMBER)
    mesh.solid_box((-1.6, -1.65, 0.0), (1.7, 1.6, 4.4))

    return {"glows": [(0.5, -0.1, 1.4), (0.3, 0.0, 3.6)]}


def house_low(mesh: Mesh) -> dict:
    """A long low byre that slumped: a barrel for a chimney, a sword and a helm nobody came back for."""
    poured(mesh, [(0.0, 3.5, 2.2, 2.4, 0.0), (0.12, 3.15, 1.95, 2.6, 0.0), (0.4, 2.7, 1.6, 4.0, 0.0), (1.1, 2.5, 1.5, 4.6, 0.0), (1.6, 2.56, 1.6, 4.4, -0.03), (1.8, 2.7, 1.72, 4.0, -0.05), (2.05, 2.5, 1.4, 3.6, -0.06), (2.5, 2.1, 0.75, 3.0, -0.1), (2.72, 1.6, 0.28, 2.4, -0.15), (2.78, 0.6, 0.05, 2.0, -0.2)], 6.2, 0.045)
    door(mesh, (0.9, -1.62, 0.02), 0.12, GREY_WOOD, 1.6)
    window(mesh, -0.6, -1.6, 1.05, -0.1)
    window(mesh, -1.55, -1.52, 0.98, 0.2)
    mesh.lathe("wood", (-1.2, 0.1, 2.35), [(0.24, 0.0), (0.31, 0.35), (0.25, 0.72), (0.2, 0.72), (0.2, 0.6), (0.001, 0.6)], 14, TIMBER)

    for z in (2.48, 2.92):
        mesh.lathe("iron", (-1.2, 0.1, z), [(0.283, 0.0), (0.295, 0.05)], 14, IRON)

    limb(mesh, "iron", [((-1.0, 0.0, 0.85), 0.2), ((-1.0, 0.0, 1.0), 0.2), ((-1.0, 0.0, 1.14), 0.12)], STEEL, 12)
    mesh.block("iron", (0.1, 0.05, 1.25), (1.0, 0.075, 0.02), STEEL, 0.006, [(0.92, 0.1, 0.38), (-0.1, 0.99, 0.0), (-0.38, 0.0, 0.92)])
    mesh.block("iron", (-0.4, 0.0, 1.05), (0.05, 0.3, 0.05), RUST, 0.01)
    skeleton(mesh, (0.2, 0.0, 1.3), 10.0, False, 0.05, 1.05)
    mesh.solid_box((-2.55, -1.6, 0.0), (2.55, 1.5, 2.0))

    return {"glows": [(-0.4, 0.0, 1.2)]}


# ---------- the well, the table, the washing ----------


def well(mesh: Mesh) -> dict:
    """A shackle of the chain fell here and rusts; the wet it stands in woke up. They ring it with stones, as wells are."""
    poured(mesh, [(0.0, 5.2, 4.5, 2.0, 0.0), (0.16, 5.0, 4.3, 2.0, 0.0), (0.3, 4.5, 3.8, 2.0, 0.0), (0.36, 2.5, 2.1, 2.0, 0.0), (0.38, 0.01, 0.01, 2.0, 0.0)], 0.7, 0.05, GEL_PALE)
    lean, sway = math.radians(33.0), math.radians(14.0)
    path = []

    for turn in circle(43 if mesh.detail else 19):
        c, s = math.cos(turn), math.sin(turn)
        x, z = math.copysign(abs(c) ** 0.74, c) * 2.5, math.copysign(abs(s) ** 0.86, s) * 4.4
        x, z = x * math.cos(sway) + z * math.sin(sway), z * math.cos(sway) - x * math.sin(sway)
        path.append((x, z * math.sin(lean) + 0.5, z * math.cos(lean) + 1.9))

    path = np.array(path)
    sides = 14 if mesh.detail else 7
    ahead = np.gradient(path, axis=0)
    ahead[0] = ahead[-1] = path[1] - path[-2]
    rows = []

    for spot, along in zip(path, ahead):
        along = unit(along)
        side = unit(np.cross(along, (0.0, 1.0, 0.2)))
        other = np.cross(along, side)
        rows.append([spot + (side * math.cos(turn) + other * math.sin(turn)) * 0.58 * (1.0 + 0.1 * math.cos(turn * 4.0)) for turn in circle(sides + 1)])

    grid = np.array(rows)
    rust = np.clip(0.75 - grid[..., 2] * 0.07 + 0.5 * np.sin(grid[..., 0] * 2.3 + grid[..., 2]) * np.sin(grid[..., 2] * 2.9 - grid[..., 1] * 2.0), 0.0, 1.0)[..., None]
    mesh.sheet("link", grid, (IRON * (1.0 - rust) + RUST * rust).reshape(-1, 3), flip=True, both=True)

    for index in (6, 12, 17, 31, 36) if mesh.detail else ():  # what climbs the iron runs back down
        spot = path[index % len(path)]

        if spot[2] > 1.2:
            hang = 0.5 + 0.35 * (index % 4)
            poured_string(mesh, spot + (0.0, -0.4, -0.35), hang, 0.13, index)

    for step in range(19):
        turn = math.tau * step / 19.0 + 0.1
        boulder(mesh, (5.45 * math.cos(turn), 4.75 * math.sin(turn), 0.12), (1.15 + 0.3 * math.sin(step * 1.7), 0.85, 0.75 + 0.25 * math.cos(step * 2.9)), mesh.tone(ROCK[step % 4], 0.08), 0.3, step)

    # the roof wells have, on two boughs, over nothing
    for side in (-1.0, 1.0):
        limb(mesh, "wood", [((side * 1.5, -4.9, 0.0), 0.12), ((side * 1.42, -4.85, 1.3), 0.1), ((side * 1.25, -4.9, 2.5), 0.08)], OLD_WOOD, 8)
        mesh.block("wood", (side * 0.75, -4.85, 2.75), (1.9, 1.3, 0.07), mesh.tone(GREY_WOOD), 0.015, [(0.86, 0.0, -0.5 * side), (0.0, 1.0, 0.0), (0.5 * side, 0.0, 0.86)])

    mesh.beam((-1.5, -4.88, 1.5), (1.45, -4.88, 1.42), 0.12, 0.12, OLD_WOOD)
    bucket(mesh, 0.1, -4.88, 0.72)
    mesh.tube("cloth", [(0.1, -4.88, 1.46), (0.1, -4.88, 1.0)], 0.018, PALE)
    skeleton(mesh, (-2.2, -1.6, -0.1), 60.0, True, 0.0, 1.05)
    hoop = [(5.1 * math.cos(turn), 4.4 * math.sin(turn)) for turn in circle(13)[:-1]]
    mesh.solid([(x, y, z) for x, y in hoop for z in (-0.4, 0.42)])
    mesh.solid([tuple(spot + (0.0, 0.0, 0.0)) for spot in path[2:9]] + [tuple(spot + (0.5, 0.5, 0.0)) for spot in path[2:9]])

    return {"glows": [(0.0, 0.0, 1.3), (-2.6, -1.8, 0.9)]}


def poured_string(mesh: Mesh, spot, hang: float, thick: float, seed: int) -> None:
    mesh.place(float(spot[0]), float(spot[1]), float(spot[2]) - hang)
    poured_drop = [(0.0, 0.02, 0.02, 2.0, 0.0), (0.1, thick, thick, 2.0, 0.0), (0.3, thick * 0.55, thick * 0.55, 2.0, 0.0), (hang, thick * 0.8, thick * 0.8, 2.0, 0.0), (hang + 0.25, thick * 1.8, thick * 1.8, 2.0, 0.0)]
    poured(mesh, poured_drop, seed, 0.05, GEL_PALE)
    mesh.place(0.0, 0.0, 0.0)


def table(mesh: Mesh) -> dict:
    """Laid for six as they saw it through a window: stones on the plates, a skull for the roast, jelly for the legs."""
    for index in range(4):
        mesh.block("wood", (0.05 * math.sin(index * 2.0), -0.48 + index * 0.32, 0.84), (3.1, 0.3, 0.07), mesh.tone(PALE, 0.12), 0.012)

    for x, y in ((-1.25, -0.4), (1.25, -0.4), (-1.25, 0.4), (1.25, 0.4)):
        mesh.place(x, y, 0.0)
        poured(mesh, [(0.0, 0.34, 0.34, 2.0, 0.0), (0.1, 0.24, 0.24, 2.0, 0.0), (0.5, 0.13, 0.13, 2.0, 0.0), (0.82, 0.2, 0.2, 2.0, 0.0)], x + y, 0.08)

    mesh.place(0.0, 0.0, 0.0)

    for index in range(6):
        x, y = -1.0 + (index % 3) * 1.0, -0.36 if index < 3 else 0.36
        mesh.lathe("ware", (x, y, 0.875), [(0.001, 0.0), (0.12, 0.0), (0.16, 0.03), (0.13, 0.03), (0.001, 0.015)], 14, CREAM)
        boulder(mesh, (x, y, 0.93), (0.15, 0.12, 0.09), ROCK[index % 4], 0.0, index)

        if mesh.detail:
            limb(mesh, "plaster", [((x + 0.24, y - 0.08, 0.89), 0.018), ((x + 0.24, y + 0.1, 0.89), 0.012)], BONE, 6)

        mesh.place(x, math.copysign(1.15, y), 0.0)
        poured(mesh, [(0.0, 0.36, 0.36, 2.0, 0.0), (0.08, 0.3, 0.3, 2.2, 0.0), (0.4, 0.23, 0.23, 2.6, 0.0), (0.48, 0.3, 0.3, 2.4, 0.0), (0.56, 0.24, 0.24, 2.0, 0.0), (0.58, 0.01, 0.01, 2.0, 0.0)], index * 1.3, 0.07)
        mesh.place(0.0, 0.0, 0.0)

    limb(mesh, "plaster", [((-0.24, 0.02, 0.98), 0.1), ((0.0, 0.0, 1.02), 0.15), ((0.2, 0.0, 0.97), 0.1), ((0.42, 0.0, 0.93), 0.06)], BONE, 12)

    for side in (-1.0, 1.0):
        limb(mesh, "plaster", [((0.04, side * 0.1, 1.05), 0.04), ((0.06, side * 0.14, 1.05), 0.036)], CHAR, 6)
        limb(mesh, "plaster", [((0.3, side * 0.06, 0.94), 0.03), ((0.38, side * 0.15, 1.02), 0.024), ((0.34, side * 0.17, 1.16), 0.006)], BONE * 1.1, 6)

    mesh.solid_box((-1.55, -0.62, 0.0), (1.55, 0.62, 0.9))

    return {}


def washing(mesh: Mesh) -> dict:
    """A washing line. What hangs on it is two boars, a wolf and one shirt."""
    for side in (-1.0, 1.0):
        limb(mesh, "wood", [((side * 2.6, 0.0, -0.1), 0.1), ((side * 2.55, 0.04, 1.2), 0.08), ((side * 2.42, 0.0, 2.35), 0.06)], OLD_WOOD, 8)
        mesh.solid_box((side * 2.5 - 0.15, -0.15, 0.0), (side * 2.5 + 0.15, 0.15, 2.3))

    line = [(x, 0.0, 2.2 - 0.22 * (1.0 - (x / 2.45) ** 2)) for x in np.linspace(-2.45, 2.45, 15)]
    mesh.tube("cloth", line, 0.016, PALE)

    for x, wide, tall, tone, legs in ((-1.55, 0.95, 1.15, BOAR_HIDE, 0.22), (-0.35, 0.85, 1.35, WOLF_HIDE, 0.3), (1.65, 1.0, 1.1, BOAR_HIDE * 0.85, 0.22)):
        grid = []
        cells = 15 if mesh.detail else 7

        for share in np.linspace(0.0, 1.0, cells):
            half = wide * 0.5 * (0.72 + 0.28 * math.sin(share * math.pi)) * (1.0 + legs * 1.6 * (math.exp(-((share - 0.16) / 0.07) ** 2) + math.exp(-((share - 0.82) / 0.08) ** 2)))
            half *= 0.35 if share > 0.97 else 1.0
            grid.append([(x + half * across, 0.05 * math.sin(across * 3.0 + share * 4.0) - 0.03, 2.2 - 0.22 * (1.0 - (x / 2.45) ** 2) - share * tall) for across in np.linspace(-1.0, 1.0, cells)])

        grid = np.array(grid)
        shade = 0.75 + 0.45 * noise(grid.reshape(-1, 3), 5.0, 3)
        mesh.sheet("cloth", grid, np.asarray(tone) * shade[:, None], both=True)

    shirt = np.array([[(0.72 + across * half, 0.03 * math.sin(across * 5.0 + z), z) for across in np.linspace(-1.0, 1.0, 7)] for z, half in ((2.02, 0.5), (1.82, 0.52), (1.74, 0.27), (1.4, 0.27), (1.15, 0.3))])
    mesh.sheet("fabric", shirt, CREAM, both=True)
    puddle(mesh, -0.35, 0.05, 0.5, 0.07, 1.0)
    puddle(mesh, 1.6, 0.0, 0.4, 0.06, 2.2)

    return {}


def guest(mesh: Mesh) -> dict:
    """A coat and a hat on two sticks, filled with jelly: the one they learned to stand from."""
    limb(mesh, "wood", [((0.0, 0.0, -0.1), 0.05), ((0.03, 0.0, 1.9), 0.04)], OLD_WOOD, 7)
    limb(mesh, "wood", [((-0.75, 0.0, 1.32), 0.035), ((0.75, 0.0, 1.46), 0.035)], OLD_WOOD, 7)
    poured(mesh, [(0.0, 0.5, 0.45, 2.0, 0.0), (0.1, 0.34, 0.3, 2.0, 0.0), (0.5, 0.2, 0.17, 2.0, 0.0), (1.3, 0.24, 0.16, 2.4, 0.02), (1.5, 0.12, 0.1, 2.0, 0.03), (1.62, 0.17, 0.16, 2.0, 0.03), (1.82, 0.16, 0.15, 2.0, 0.03), (1.92, 0.02, 0.02, 2.0, 0.03)], 3.3, 0.05)
    coat = np.array([[(0.03 + half * math.cos(turn), deep * math.sin(turn) - 0.01, z) for turn in np.linspace(-math.pi * 0.42, math.pi * 1.42, 15)] for z, half, deep in ((1.5, 0.16, 0.12), (1.42, 0.33, 0.2), (1.1, 0.3, 0.22), (0.8, 0.31, 0.24), (0.42, 0.4, 0.31))])
    mesh.sheet("cloth", coat, WINE * 0.8, both=True)

    for side in (-1.0, 1.0):
        limb(mesh, "cloth", [((side * 0.26, 0.0, 1.4 + side * 0.03), 0.1), ((side * 0.5, 0.0, 1.36 + side * 0.05), 0.09), ((side * 0.66, 0.0, 1.33 + side * 0.07), 0.105)], WINE * 0.75, 9)

    mesh.lathe("cloth", (0.05, 0.0, 1.84), [(0.36, -0.02), (0.34, 0.01), (0.16, 0.03), (0.15, 0.2), (0.09, 0.25), (0.001, 0.25)], 16, OLD_WOOD * 0.8)
    mesh.solid_box((-0.25, -0.2, 0.0), (0.3, 0.2, 1.9))

    return {}


def fence(mesh: Mesh) -> dict:
    """Two lengths of a fence that keeps nothing in: whatever stood upright, joined by jelly for rails."""
    posts = [(-2.0, 1.15, 0.05), (-0.95, 0.95, -0.1), (0.05, 1.25, 0.04), (1.1, 0.8, 0.14), (2.0, 1.1, -0.04)]

    for index, (x, tall, lean) in enumerate(posts):
        if index == 1:
            limb(mesh, "plaster", [((x, 0.0, -0.1), 0.07), ((x + 0.02, 0.0, 0.1), 0.05), ((x + lean, 0.0, tall - 0.1), 0.045), ((x + lean, 0.0, tall), 0.075)], BONE, 8)
        else:
            mesh.beam((x, 0.0, -0.1), (x + lean, 0.0, tall), 0.13, 0.09, mesh.tone(GREY_WOOD, 0.15), (0, 1, 0))

    for low, high in zip(posts, posts[1:]):
        for z in (0.35, 0.7):
            path = [((low[0] + (high[0] - low[0]) * share), 0.03, z - 0.1 * math.sin(share * math.pi) + 0.05 * math.sin(low[0] * 4.0)) for share in np.linspace(0.0, 1.0, 7)]
            limb(mesh, "gel", [(spot, 0.055 - 0.025 * math.sin(step / 6.0 * math.pi)) for step, spot in enumerate(path)], GEL, 7)

    mesh.solid_box((-2.1, -0.12, 0.0), (2.1, 0.12, 1.1))

    return {}


def signpost(mesh: Mesh) -> dict:
    """Their signpost: boards at the right height, and marks on them that are nearly letters."""
    limb(mesh, "wood", [((0.0, 0.0, -0.2), 0.09), ((0.05, 0.0, 1.3), 0.08), ((0.0, 0.0, 2.6), 0.06)], OLD_WOOD, 8)

    for index, (z, turn, way) in enumerate(((2.25, 0.12, 1.0), (1.8, -0.1, -1.0), (1.36, 0.05, 1.0))):
        side = np.array([math.cos(turn), 0.0, math.sin(turn)])
        middle = np.array([0.45 * way, -0.1, z])
        mesh.block("wood", middle, (1.2, 0.05, 0.3), mesh.tone(PALE, 0.1), 0.012, [side, (0, 1, 0), (-side[2], 0, side[0])])

        for mark in range(6 if mesh.detail else 0):
            at = middle + side * (-0.45 + mark * 0.18) - (0.0, 0.035, 0.0)
            bend = math.sin(mark * 2.3 + index * 1.9)
            limb(mesh, "gel", [(at + (0.0, 0.0, 0.08), 0.014), (at + (0.05 * bend, 0.0, 0.02), 0.018), (at + (-0.04 * bend, 0.0, -0.04), 0.016), (at + (0.05, 0.0, -0.08), 0.012)], GEL_DEEP, 5)

    puddle(mesh, 0.0, 0.0, 0.5, 0.12, 1.4)
    mesh.solid_box((-0.12, -0.12, 0.0), (0.12, 0.12, 2.5))

    return {}


# ---------- what they hunt, and who came to look ----------


def _kill(mesh: Mesh, is_wolf: bool) -> dict:
    poured(mesh, [(0.0, 1.7, 1.25, 2.0, 0.0), (0.1, 1.5, 1.1, 2.0, 0.0), (0.4, 1.3, 0.85, 2.3, 0.0), (0.75, 1.05, 0.6, 2.3, 0.05), (0.95, 0.6, 0.32, 2.0, 0.08), (1.0, 0.01, 0.01, 2.0, 0.08)], 5.0 if is_wolf else 2.0, 0.09)
    skeleton(mesh, (0.0, 0.0, -0.02), 12.0, is_wolf, 0.0, 1.15)
    hide = WOLF_HIDE if is_wolf else BOAR_HIDE
    limb(mesh, "cloth", [((-0.75, 0.0, 0.3), 0.08), ((-0.45, 0.05, 0.36), 0.26), ((0.0, 0.06, 0.32), 0.22), ((0.25, 0.05, 0.25), 0.06)], hide, 12)
    puddle(mesh, 1.9, 0.7, 0.4, 0.08, 0.6)
    puddle(mesh, -1.7, -0.9, 0.3, 0.07, 1.9)
    mesh.solid_box((-1.1, -0.65, 0.0), (1.1, 0.65, 0.8))

    return {}


def kill_boar(mesh: Mesh) -> dict:
    """A boar a slime has nearly finished with."""
    return _kill(mesh, False)


def kill_wolf(mesh: Mesh) -> dict:
    """A wolf that hunted the wrong thing."""
    return _kill(mesh, True)


def warning(mesh: Mesh) -> dict:
    """People's own board on the way in, planks nailed across a trunk, a lantern hung on it."""
    limb(mesh, "wood", [((0.0, 0.0, -0.2), 0.13), ((0.0, 0.0, 1.9), 0.11)], OLD_WOOD, 9)

    for index in range(3):
        mesh.block("wood", (0.0, -0.14, 1.1 + index * 0.27), (1.7 - 0.12 * index, 0.05, 0.25), mesh.tone(PALE, 0.1), 0.012, [(0.999, 0.0, 0.03 * (index - 1)), (0, 1, 0), (-0.03 * (index - 1), 0, 0.999)])

    mesh.beam((0.0, 0.0, 1.85), (0.75, -0.05, 1.95), 0.07, 0.07, OLD_WOOD)
    mesh.tube("iron", [(0.68, -0.05, 1.92), (0.68, -0.05, 1.72)], 0.012, IRON)
    lost_lantern(mesh, 0.68, -0.05, 1.34)
    mesh.solid_box((-0.2, -0.2, 0.0), (0.2, 0.2, 2.0))
    weeds(mesh, [(0.2, 0.2), (-0.25, 0.1)])

    return {"glows": [(0.68, -0.05, 1.5)]}


def blind(mesh: Mesh) -> dict:
    """A watcher's hide: a screen of boughs with a slit in it, a stump to sit on, a book left open."""
    for index in range(17):
        x = -1.6 + index * 0.2
        y = -0.55 * (x / 1.6) ** 2 * -1.0
        lean = 0.12 * math.sin(index * 2.1)
        limb(mesh, "wood", [((x, y, -0.1), 0.045), ((x + lean, y + 0.05, 0.85 if 6 <= index <= 10 else 1.75 + 0.15 * math.sin(index * 1.7)), 0.03)], mesh.tone(OLD_WOOD, 0.15), 6)

    for z in (0.5, 1.45):
        mesh.beam((-1.6, 0.4, z), (0.0, -0.1, z), 0.06, 0.06, OLD_WOOD)
        mesh.beam((0.0, -0.1, z), (1.6, 0.4, z), 0.06, 0.06, OLD_WOOD)

    if mesh.detail:
        for index in range(9):
            mesh.leaves((-1.5 + index * 0.37, 0.3 * abs(index - 4) / 4.0 - 0.1, 0.5 + 0.9 * (index % 2)), (0.32, 0.14, 0.36), 26, [srgb("5F7A3A"), srgb("7C9148"), srgb("48622F")], 0.15, 0.4)

    mesh.lathe("wood", (0.0, 1.0, 0.0), [(0.3, 0.0), (0.25, 0.1), (0.24, 0.42), (0.001, 0.43)], 14, TIMBER)
    mesh.block("wood", (0.75, 0.75, 0.32), (0.7, 0.5, 0.06), PALE, 0.012)

    for x, y in ((0.5, 0.6), (1.0, 0.6), (0.5, 0.9), (1.0, 0.9)):
        mesh.beam((x, y, 0.0), (x, y, 0.3), 0.05, 0.05, OLD_WOOD)

    for side in (-1.0, 1.0):
        mesh.block("fabric", (0.75 + side * 0.12, 0.75, 0.375), (0.23, 0.32, 0.035), CREAM, 0.006, [(0.99, 0.0, 0.1 * side), (0, 1, 0), (-0.1 * side, 0, 0.99)])

    mesh.solid_box((-1.65, -0.2, 0.0), (1.65, 0.3, 1.6))

    return {}


PIECES = {
    "house_gable": house_gable,
    "house_tall": house_tall,
    "house_low": house_low,
    "well": well,
    "table": table,
    "washing": washing,
    "guest": guest,
    "fence": fence,
    "signpost": signpost,
    "kill_boar": kill_boar,
    "kill_wolf": kill_wolf,
    "warning": warning,
    "blind": blind,
}
