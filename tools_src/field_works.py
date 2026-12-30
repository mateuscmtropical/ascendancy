"""What is found in the ploughed land round the towns of floor 1 (features/road/field_finds.gd): the painted beehouse of
Spirewick and its straw hives, a plough that stopped on a link of the chain, a stone that measures the rain, scarecrows
with something in their pockets, a helm on a sword, a hollow hayrick, a grave for a cow, a pot of savings. The beehouse
follows the ones that stand in the hills of central Europe, with a picture on the front of every hive.

Front looks along -y (the game's +z), z = 0 is the ground. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

from haven_house import UP, srgb
from haven_mesh import Mesh, unit
from road_goods import sack
from roadside_works import pole
from wayside_works import BLUE, BONE, CREAM, IRON, MOSS, OCHRE, OLD_THATCH, PAINT, PALE, ROCK, RUST, SOIL, THATCH, TIMBER, WALL, WINE, boulder, circle, headstone, weeds

BOARD = [srgb(tone) for tone in ("8A6A4A", "7B5D40", "987754", "6E5239")]
SHINGLE = [srgb(tone) for tone in ("7C7468", "8A8172", "6A635A", "958A78")]
FRONTS = [srgb(tone) for tone in ("D9A441", "4C7E9A", "B8503E", "6F9468", "E2D3AC", "8A6FA8", "C97B5A", "3F7F78")]
LAVENDER = [srgb("8E7FB5"), srgb("9C8CC4"), srgb("7FA07A")]
SOLDIER = srgb("2F4E78")
STRAW = [srgb("D8B768"), srgb("C9A455"), srgb("E2C67E")]


# ---------- the bees ----------

def picture(mesh: Mesh, at: np.ndarray, number: int) -> None:
    """One hive front: a painted board, a small picture on it and the slot they go in by."""
    wide, tall = 0.44, 0.27
    ground = FRONTS[number % len(FRONTS)]
    mesh.block("ware", at, (wide, 0.045, tall), mesh.tone(ground, 0.07), 0.01)

    if not mesh.detail:
        return

    face = at + np.array([0.0, -0.026, 0.0])
    ink = CREAM if number % 3 else srgb("3B3230")
    kind = (number * 5 + number // 9) % 6

    def dab(x: float, z: float, w: float, t: float, tone, turn: float = 0.0) -> None:
        along = np.array([math.cos(turn), 0.0, math.sin(turn)])
        mesh.block("ware", face + np.array([x, 0.0, z + 0.02]), (w, 0.012, t), tone, 0.004, [along, (0.0, 1.0, 0.0), np.cross(along, (0.0, 1.0, 0.0))])

    if kind == 0:  # the Spire, lit
        dab(0.0, -0.01, 0.07, 0.15, ink)
        dab(0.0, 0.085, 0.03, 0.045, OCHRE, 0.6)
    elif kind == 1:  # a bee
        dab(0.0, 0.0, 0.13, 0.07, OCHRE)
        dab(0.0, 0.0, 0.025, 0.075, srgb("3B3230"))
        dab(-0.04, 0.055, 0.075, 0.035, CREAM, 0.6)
        dab(0.04, 0.055, 0.075, 0.035, CREAM, -0.6)
    elif kind == 2:  # a link
        for step in range(8):
            turn = math.tau * step / 8
            dab(0.09 * math.cos(turn), 0.062 * math.sin(turn), 0.06, 0.02, ink, turn + math.pi / 2)
    elif kind == 3:  # a wolf that listens to a bell
        dab(-0.06, -0.03, 0.12, 0.045, ink)
        dab(-0.12, 0.02, 0.045, 0.06, ink, 0.5)
        dab(0.1, 0.03, 0.07, 0.07, OCHRE)
    elif kind == 4:  # a hill with legs
        dab(0.0, 0.01, 0.2, 0.06, ink)
        dab(0.0, 0.055, 0.1, 0.04, ink)
        dab(-0.07, -0.05, 0.025, 0.06, ink)
        dab(0.07, -0.05, 0.025, 0.06, ink)
    else:  # flowers
        for x in (-0.12, -0.04, 0.04, 0.12):
            dab(x, -0.03, 0.012, 0.09, srgb("5F7A3A"))
            dab(x, 0.04, 0.04, 0.05, WINE if x * 25 % 2 < 1 else CREAM)

    mesh.block("ware", at + np.array([0.0, -0.03, -tall * 0.5 + 0.025]), (0.2, 0.05, 0.022), srgb("2B2320"), 0.004)
    mesh.block("wood", at + np.array([0.0, -0.06, -tall * 0.5 + 0.004]), (0.26, 0.09, 0.015), mesh.tone(PALE), 0.004)


def beehouse(mesh: Mesh) -> dict:
    """5.4 wide, 2.2 deep, on stone feet: three rows of hives look out to the front, the keeper works from behind."""
    wide, front, back, floor, eave = 5.0, -0.8, 1.0, 0.5, 2.55

    for x in (-2.3, 0.0, 2.3):
        for y in (front + 0.15, back - 0.15):
            boulder(mesh, (x, y, 0.12), (0.55, 0.5, 0.75), WALL[int(abs(x)) % 4], 0.3, int(x * 3 + y * 7))

    mesh.block("wood", (0.0, 0.1, floor - 0.06), (wide + 0.2, back - front + 0.2, 0.14), BOARD[3], 0.02)

    for x in (-wide * 0.5, -0.86, 0.86, wide * 0.5):
        for y in (front, back):
            mesh.beam((x, y, floor), (x, y, eave), 0.13, 0.13, mesh.tone(TIMBER), (0, 1, 0))

    number = 0

    for row in range(3):
        z = floor + 0.32 + row * 0.42
        mesh.block("wood", (0.0, front + 0.02, z - 0.19), (wide, 0.34, 0.05), mesh.tone(BOARD[1]), 0.01)

        for column in range(9):
            picture(mesh, np.array([-2.0 + column * 0.5, front, z]), number)
            number += 1

    for side in (-1.0, 1.0):  # boarded ends
        for step in range(7 if mesh.detail else 1):
            deep = (back - front) / (7 if mesh.detail else 1)
            y = front + deep * (step + 0.5)
            mesh.block("wood", (side * wide * 0.5, y, (floor + eave) * 0.5), (eave - floor, deep - 0.012, 0.05), mesh.tone(BOARD[step % 4]), 0.008, [UP, (0, 1, 0), (-1, 0, 0)])

    for step in range(18 if mesh.detail else 1):  # the back, with the keeper's door
        w = wide / (18 if mesh.detail else 1)
        x = -wide * 0.5 + w * (step + 0.5)
        mesh.block("wood", (x, back, (floor + eave) * 0.5), (eave - floor, w - 0.012, 0.05), mesh.tone(PAINT if 7 <= step <= 9 else BOARD[step % 4], 0.08), 0.008, [UP, (1, 0, 0), (0, 1, 0)])

    mesh.block("wood", (0.0, front - 0.02, eave - 0.2), (wide, 0.06, 0.62), mesh.tone(BOARD[2]), 0.012)

    if mesh.detail:
        for x in np.linspace(-2.2, 2.2, 9):  # lavender tied up to dry
            mesh.leaves((x, front - 0.12, eave - 0.42), (0.09, 0.07, 0.2), 26, LAVENDER, 0.07)
            mesh.block("fabric", (x, front - 0.1, eave - 0.24), (0.07, 0.07, 0.03), CREAM, 0.008)

    ridge = np.array([0.0, 0.1, eave + 1.05])

    for side in (-1.0, 1.0):
        low = np.array([0.0, 0.1 + side * 1.45, eave - 0.12])
        slope = unit(low - ridge)
        out = np.array([0.0, -slope[2] * side, slope[1] * side])
        length = float(np.linalg.norm(low - ridge))
        mesh.block("wood", (ridge + low) * 0.5, (length, wide + 0.7, 0.05), BOARD[3] * 0.7, 0.01, [slope, (1, 0, 0), np.cross(slope, (1, 0, 0))])
        courses = 7 if mesh.detail else 1

        for course in range(courses):
            x = -wide * 0.5 - 0.4 - 0.08 * (course % 2)

            while x < wide * 0.5 + 0.35:
                w = mesh.random.uniform(0.15, 0.27) if mesh.detail else wide + 0.8
                mesh.block("wood", ridge + slope * length * (course + 0.6) / courses + (x + w * 0.5, 0, 0) + out * (0.045 + 0.012 * (course % 2)), (length / courses * 1.45, w - 0.01, 0.03), mesh.tone(mesh.random.choice(SHINGLE), 0.12), 0.005, [slope, (1, 0, 0), np.cross(slope, (1, 0, 0))])
                x += w

    mesh.beam((-wide * 0.5 - 0.4, 0.1, eave + 1.13), (wide * 0.5 + 0.4, 0.1, eave + 1.13), 0.16, 0.1, mesh.tone(TIMBER))

    for side in (-1.0, 1.0):  # the gables
        x = side * wide * 0.5
        mesh.polygon("wood", [(x, front, eave), (x, back, eave), (x, 0.1, eave + 1.0)] if side > 0 else [(x, back, eave), (x, front, eave), (x, 0.1, eave + 1.0)], BOARD[2])

    weeds(mesh, [(-2.9, -0.9), (2.8, -0.7), (-1.4, -1.2), (1.2, -1.25)], 12)
    mesh.solid_box((-wide * 0.5 - 0.1, front - 0.15, 0.0), (wide * 0.5 + 0.1, back + 0.1, eave))

    return {}


def skep(mesh: Mesh, x: float, y: float, z: float, size: float) -> None:
    tint = STRAW[int(abs(x * 7 + y * 3)) % 3]

    if not mesh.detail:
        mesh.lathe("straw", (x, y, z), [(0.27 * size, 0.0), (0.27 * size, 0.2 * size), (0.18 * size, 0.42 * size), (0.0, 0.54 * size)], 8, tint)

        return

    for ring in range(11):
        reach = 0.28 * size * math.sqrt(max(0.02, 1.0 - (ring / 11) ** 2.3))
        mesh.tube("straw", [(x + math.cos(turn) * reach, y + math.sin(turn) * reach, z + 0.03 + 0.5 * size * ring / 11) for turn in circle(17)], 0.029 * size, mesh.tone(tint, 0.08), 5)

    mesh.lathe("straw", (x, y, z + 0.5 * size), [(0.07, -0.02), (0.03, 0.05), (0.0, 0.08)], 8, tint)
    mesh.block("ware", (x, y - 0.28 * size, z + 0.05), (0.1, 0.06, 0.05), srgb("2B2320"), 0.008)


def skep_bench(mesh: Mesh) -> dict:
    """Five straw hives in a row on a plank, each under its own hat of thatch."""
    for x in (-1.6, 0.0, 1.6):
        for y in (-0.22, 0.22):
            pole(mesh, [(x, y, -0.2), (x, y, 0.5)], 0.06, TIMBER)

    mesh.block("wood", (0.0, 0.0, 0.53), (3.9, 0.66, 0.07), mesh.tone(BOARD[2]), 0.02)

    for index in range(5):
        x, size = -1.5 + index * 0.75, 1.0 + 0.08 * ((index * 3) % 4 - 1.5)
        skep(mesh, x, 0.0, 0.57, size)
        top = 0.57 + 0.32 * size
        mesh.lathe("straw", (x, 0.0, top), [(0.4 * size, 0.0), (0.22 * size, 0.22), (0.05, 0.42), (0.02, 0.56)], 14 if mesh.detail else 7, mesh.tone(OLD_THATCH, 0.12))

        if mesh.detail:
            mesh.tube("wood", [(x + 0.07 * math.cos(turn), 0.07 * math.sin(turn), top + 0.42) for turn in circle(9)], 0.012, THATCH * 0.7, 4)

    weeds(mesh, [(-1.9, -0.6), (-0.6, -0.55), (0.7, -0.62), (1.9, -0.5)], 11, 0.38)
    mesh.solid_box((-1.95, -0.35, 0.0), (1.95, 0.35, 1.15))

    return {}


# ---------- iron in the furrow ----------

def plough(mesh: Mesh) -> dict:
    """A swing plough, its nose down. The origin is under the share."""
    beam = [(0.0, 0.55, 0.42), (0.0, -0.5, 0.62), (0.0, -1.5, 0.72)]
    pole(mesh, beam, 0.075, TIMBER)

    for side in (-1.0, 1.0):  # the stilts one holds it by
        pole(mesh, [(side * 0.08, 0.1, 0.2), (side * 0.2, 0.95, 0.72), (side * 0.27, 1.55, 1.02), (side * 0.27, 1.75, 1.0)], 0.04, PALE)

    mesh.beam((-0.2, 0.95, 0.7), (0.2, 0.95, 0.7), 0.05, 0.05, mesh.tone(TIMBER))
    mesh.beam((0.0, 0.45, 0.06), (0.0, 0.3, 0.55), 0.1, 0.08, mesh.tone(TIMBER), (1, 0, 0))
    mesh.block("wood", (0.0, 0.35, 0.06), (0.12, 0.9, 0.12), mesh.tone(TIMBER), 0.03)
    share = np.array([[(-0.02, -0.52, -0.06), (0.0, -0.1, 0.02), (0.02, 0.3, 0.05)], [(0.07, -0.42, 0.0), (0.15, 0.0, 0.18), (0.22, 0.45, 0.24)], [(0.03, -0.3, 0.12), (0.12, 0.05, 0.36), (0.3, 0.55, 0.46)]])
    mesh.sheet("iron", share, np.array([IRON * 1.25, IRON * 1.25, IRON, IRON * 1.1, IRON, RUST, IRON, RUST, RUST * 0.8]), both=True)
    mesh.beam((0.0, -0.62, 0.66), (0.0, -0.72, 0.05), 0.02, 0.09, IRON, (1, 0, 0), "iron", 0.004)  # the coulter
    mesh.tube("iron", [(0.0, -1.5, 0.72), (0.0, -1.62, 0.66), (0.0, -1.6, 0.56), (0.0, -1.5, 0.6)], 0.02, IRON, 5)

    return {}


def clod(mesh: Mesh, at, size: float, seed: int) -> None:
    """A broken lump of ploughed earth, flat at the foot."""
    rings, sides = (5, 8) if mesh.detail else (4, 6)
    rows = []

    for ring in range(rings):
        step = math.pi * 0.5 * ring / (rings - 1)
        rows.append([[math.cos(step) * math.cos(turn), math.cos(step) * math.sin(turn), math.sin(step)] for turn in circle(sides)])

    ball = np.array(rows)
    bump = 1.0 + 0.24 * np.sin(ball[..., 0] * 5.0 + seed * 1.9) * np.cos(ball[..., 1] * 4.0 - seed) + 0.12 * np.sin(ball[..., 2] * 9.0 + seed * 2.7 + ball[..., 0] * 6.0)
    turn = seed * 1.3
    spin = np.array([[math.cos(turn), math.sin(turn), 0.0], [-math.sin(turn), math.cos(turn), 0.0], [0.0, 0.0, 1.0]])
    grid = np.array(at) + (ball * bump[..., None] * (size * 0.6, size * 0.42, size * 0.5)) @ spin
    mesh.sheet("stone", grid, SOIL * (0.8 + 0.09 * (seed % 5)) * (1.0 + 0.12 * ball[..., 2:]).reshape(-1, 1))


def field_link(mesh: Mesh) -> dict:
    """A small link of the Chain, no bigger than a cart wheel, three parts of it still in the ground, and the earth the
    plough threw up."""
    around, across = (33, 13) if mesh.detail else (13, 7)
    rows = []

    for turn in circle(around):
        out = np.array([math.cos(turn), 0.0, math.sin(turn)])
        middle = np.array([0.62 * math.cos(turn), 0.12 * math.sin(turn * 2.0), 0.3 + 0.86 * math.sin(turn)])
        wear = 0.13 + 0.008 * math.sin(turn * 7.0) + 0.006 * math.sin(turn * 13.0 + 1.0)
        rows.append([middle + wear * (out * math.cos(side) + np.array([0.0, 1.0, 0.0]) * math.sin(side)) for side in circle(across)])

    mesh.sheet("link", np.array(rows), srgb("8E8A92"), both=True)

    for index in range(46 if mesh.detail else 10):  # clods, big ones by the link and crumbs further out
        turn = index * 2.4
        away = 0.35 + 0.95 * math.sqrt(index / 46.0 if mesh.detail else index / 10.0)
        size = (0.34 if index % 5 else 0.5) * (1.15 - 0.55 * away)
        clod(mesh, (away * 1.1 * math.cos(turn), away * 0.75 * math.sin(turn), 0.01), size, index)

    for index in range(60 if mesh.detail else 12):  # the furrow it was cutting
        share = index / (60.0 if mesh.detail else 12.0)
        side = 1.0 if index % 2 else -1.0
        clod(mesh, (side * (0.27 + 0.05 * math.sin(index * 3.1)), 0.7 + 3.7 * share, 0.0), 0.3 + 0.09 * math.sin(index * 1.7), index + 50)

    mesh.solid([(x, y, z) for x in (-0.75, 0.75) for y in (-0.3, 0.3) for z in (0.0, 1.2)])

    return {}


# ---------- figures ----------

def figure(mesh: Mesh, coat, hem, arms: float = 0.0) -> None:
    """A scarecrow: a pole, a cross beam, a coat full of straw and a sack for a head."""
    pole(mesh, [(0.0, 0.08, -0.3), (0.03, 0.05, 1.2), (0.0, 0.0, 2.0)], 0.055, TIMBER)
    pole(mesh, [(-0.95, 0.02, 1.58 + arms), (0.0, 0.0, 1.62), (0.95, 0.02, 1.58 - arms)], 0.045, PALE)
    rings = [(0.36, 0.62), (0.3, 0.95), (0.21, 1.2), (0.26, 1.45), (0.24, 1.66), (0.1, 1.76)]
    sides = 19 if mesh.detail else 9
    grid = np.array([[(radius * (1.0 + 0.09 * math.sin(turn * 5.0 + z * 4.0)) * math.cos(turn), radius * 0.72 * (1.0 + 0.09 * math.cos(turn * 4.0)) * math.sin(turn), z + (0.05 * math.sin(turn * 6.0) if index == 0 else 0.0)) for turn in circle(sides)] for index, (radius, z) in enumerate(rings)])
    tones = np.array([hem if index == 0 else coat * (0.92 + 0.12 * math.sin(turn * 5.0)) for index in range(len(rings)) for turn in circle(sides)])
    mesh.sheet("fabric", grid, tones, both=True)

    for side in (-1.0, 1.0):
        way = np.array([side, 0.02, -arms * side * 0.9 - 0.04])
        for index, (near, far, wide) in enumerate(((0.16, 0.5, 0.13), (0.48, 0.8, 0.12))):
            start, end = np.array([0.0, 0.0, 1.6]) + way * near, np.array([0.0, 0.0, 1.6]) + way * far
            mesh.tube("fabric", [start, (start + end) * 0.5 - UP * 0.02, end], wide, coat * (1.0 - 0.06 * index), 10 if mesh.detail else 6)

        for step in range(9 if mesh.detail else 0):
            hand = np.array([0.0, 0.0, 1.6]) + way * 0.8
            mesh.beam(hand, hand + way * 0.16 + np.array([0.0, 0.1 * math.sin(step * 2.3), 0.1 * math.cos(step * 1.7)]), 0.016, 0.01, STRAW[step % 3], key="wood", bevel=0.002)

    sack(mesh, (0.0, 0.0, 1.95), (0.34, 0.32, 0.4), srgb("C9B58C"))

    if mesh.detail:
        for x in (-0.07, 0.07):
            mesh.block("ware", (x, -0.165, 1.99), (0.05, 0.02, 0.05), srgb("2B2320"), 0.008, [unit(np.array([1.0, 0.0, 0.8 if x < 0 else -0.8])), (0, 1, 0), unit(np.array([-0.8 if x < 0 else 0.8, 0.0, 1.0]))])

        for step in range(5):
            mesh.block("ware", (-0.07 + step * 0.035, -0.17, 1.885 + 0.012 * abs(step - 2)), (0.022, 0.02, 0.03), srgb("2B2320"), 0.004)

        for step in range(26):
            turn = step * 2.4
            foot = np.array([0.33 * math.cos(turn), 0.24 * math.sin(turn), 0.62])
            mesh.beam(foot, foot + np.array([0.08 * math.cos(turn), 0.08 * math.sin(turn), -0.2]), 0.016, 0.01, STRAW[step % 3], key="wood", bevel=0.002)

    mesh.solid([(x, y, z) for x in (-0.25, 0.25) for y in (-0.2, 0.2) for z in (0.0, 2.2)])


def coat_crow(mesh: Mesh) -> dict:
    """In a sergeant's coat, gold at the hem and three stripes on the sleeve, with a kettle for a helm."""
    figure(mesh, SOLDIER, OCHRE, 0.06)
    mesh.lathe("steel", (0.0, 0.0, 2.1), [(0.3, 0.0), (0.21, 0.03), (0.2, 0.14), (0.12, 0.22), (0.0, 0.25)], 16 if mesh.detail else 8, srgb("A7ACB3"))

    if mesh.detail:
        for step in range(3):
            mesh.block("fabric", (0.42 + step * 0.07, -0.125, 1.575 - step * 0.004), (0.028, 0.03, 0.2), OCHRE, 0.006)

        for step in range(4):
            mesh.lathe("iron", (0.0, -0.17 - 0.02 * (step % 2), 1.6 - step * 0.17), [(0.0, -0.02), (0.024, 0.0), (0.0, 0.02)], 7, OCHRE)

        mesh.beam((0.24, -0.1, 1.1), (0.34, -0.1, 0.5), 0.03, 0.05, PALE, (0, 1, 0))

    return {}


def kite_crow(mesh: Mesh) -> dict:
    """The one in the flax caught a kite: two colours, its tail round the arm."""
    figure(mesh, srgb("8A7A5E"), srgb("6E5F48"), -0.05)
    mesh.lathe("straw", (0.0, 0.0, 2.08), [(0.42, -0.02), (0.2, 0.05), (0.17, 0.2), (0.0, 0.24)], 16 if mesh.detail else 8, STRAW[0])
    middle, across, up = np.array([0.85, -0.12, 1.95]), unit(np.array([1.0, -0.2, 0.55])), unit(np.array([-0.5, -0.1, 1.0]))
    corners = [middle + up * 0.62, middle + across * 0.42, middle - up * 0.75, middle - across * 0.42]

    for index, tone in enumerate((WINE, OCHRE, WINE, OCHRE)):
        mesh.polygon("fabric", [middle - np.array([0, 0.05, 0]), corners[(index + 1) % 4], corners[index]], tone)
        mesh.polygon("fabric", [middle - np.array([0, 0.05, 0]), corners[index], corners[(index + 1) % 4]], tone * 0.85)

    mesh.beam(corners[0], corners[2], 0.018, 0.018, PALE)
    mesh.beam(corners[1], corners[3], 0.018, 0.018, PALE)

    if mesh.detail:
        tail = [corners[2] + np.array([-0.12 * step + 0.05 * math.sin(step * 2.0), -0.06, -0.13 * step + 0.04 * math.cos(step * 1.6)]) for step in range(9)]
        mesh.tube("fabric", tail, 0.008, CREAM, 4)

        for step in range(1, 9, 2):
            mesh.block("fabric", tail[step], (0.14, 0.02, 0.07), (WINE, OCHRE)[step // 2 % 2], 0.006)

    return {}


def helm_post(mesh: Mesh) -> dict:
    """A soldier's grave in the wheat he was guarding: a sword for a stone, his helm on it, poppies round the grip."""
    for index in range(16 if mesh.detail else 7):
        turn = index * math.tau / (16 if mesh.detail else 7)
        boulder(mesh, (0.62 * math.cos(turn), 0.25 + 1.05 * math.sin(turn), 0.05), (0.3, 0.3, 0.24), ROCK[index % 4], 0.3, index)

    boulder(mesh, (0.0, 0.25, -0.02), (1.05, 1.9, 0.34), SOIL, 0.55, 40)
    mesh.beam((0.0, -0.62, -0.2), (0.0, -0.62, 1.02), 0.075, 0.018, srgb("B9BEC6"), (0, 1, 0), "steel", 0.006)
    mesh.beam((-0.24, -0.62, 1.02), (0.24, -0.62, 1.02), 0.05, 0.05, IRON, key="iron")
    mesh.beam((0.0, -0.62, 1.02), (0.0, -0.62, 1.26), 0.045, 0.045, TIMBER, (0, 1, 0))
    mesh.lathe("steel", (0.0, -0.62, 1.12), [(0.2, 0.0), (0.19, 0.16), (0.15, 0.28), (0.07, 0.36), (0.0, 0.38)], 16 if mesh.detail else 8, srgb("9BA1A9"))
    mesh.lathe("steel", (0.0, -0.62, 1.12), [(0.215, 0.0), (0.215, 0.035), (0.19, 0.04)], 16 if mesh.detail else 8, srgb("7C828A"))

    if mesh.detail:
        mesh.block("steel", (0.0, -0.81, 1.22), (0.035, 0.03, 0.2), srgb("7C828A"), 0.008)
        mesh.leaves((0.0, -0.66, 0.98), (0.26, 0.12, 0.1), 60, [srgb("C43A2E"), srgb("D9503E"), srgb("5F7A3A")], 0.09)

    weeds(mesh, [(-0.5, 1.2), (0.55, 0.9), (0.4, -0.3)], 10)
    mesh.solid([(x, y, z) for x in (-0.2, 0.2) for y in (-0.8, -0.45) for z in (0.0, 1.4)])

    return {}


# ---------- stones, hay and savings ----------

def rain_stone(mesh: Mesh) -> dict:
    """A trough cut in one block and a tall slab over it, with a line for every year's rain: the lines go down."""
    boulder(mesh, (0.0, 0.3, 0.86), (1.3, 0.5, 2.3), WALL[2], 0.4, 3)
    mesh.block("stone", (0.0, 0.06, 1.02), (0.86, 0.1, 1.5), WALL[2] * 1.06, 0.03)

    if mesh.detail:
        for index, (z, wide) in enumerate(((1.62, 0.62), (1.5, 0.56), (1.42, 0.6), (1.28, 0.5), (1.2, 0.54), (1.02, 0.44), (0.88, 0.4), (0.7, 0.3), (0.52, 0.2))):
            mesh.block("ware", (-0.33 + wide * 0.5, 0.0, z), (wide, 0.014, 0.026), BLUE * (1.0 if index < 6 else 0.75), 0.004)
            mesh.block("ware", (0.37, 0.0, z), (0.035, 0.014, 0.05), WALL[3] * 0.6, 0.004)

    low, high = 0.0, 0.52

    for start, size in (((0.0, -0.98), (1.7, 0.18)), ((0.0, -0.2), (1.7, 0.18)), ((-0.78, -0.59), (0.18, 0.7)), ((0.78, -0.59), (0.18, 0.7))):
        mesh.block("stone", (start[0], start[1], (low + high) * 0.5), (size[0], size[1], high - low + 0.1), mesh.tone(WALL[0], 0.05), 0.05)

    mesh.block("stone", (0.0, -0.59, 0.1), (1.5, 0.7, 0.16), WALL[3] * 0.8, 0.02)
    mesh.block("ware", (0.0, -0.59, 0.2), (1.4, 0.62, 0.03), srgb("4F7F8C"), 0.004)
    weeds(mesh, [(-1.0, -0.8), (1.05, -0.3), (0.9, 0.5)], 12)
    mesh.solid_box((-0.88, -1.08, 0.0), (0.88, -0.12, 0.55))
    mesh.solid_box((-0.6, 0.02, 0.0), (0.6, 0.55, 1.9))

    return {}


def hollow_rick(mesh: Mesh) -> dict:
    """A rick somebody burrowed into: a round mouth to the front, a blanket and a lamp inside, room to go in and sit."""
    sides, rings = (40, 9) if mesh.detail else (18, 5)
    profile = [(1.75, 0.0), (1.98, 0.45), (2.0, 1.0), (1.86, 1.55), (1.55, 2.1), (1.1, 2.6), (0.62, 3.0), (0.2, 3.25), (0.05, 3.4)]
    profile = profile if mesh.detail else profile[::2]
    mouth = lambda turn, z: abs(math.atan2(math.sin(turn + math.pi / 2), math.cos(turn + math.pi / 2))) < (0.36 * math.sqrt(max(0.0, 1.0 - (z / 1.75) ** 4)) if z < 1.75 else -1.0)  # noqa: E731

    for shell, (share, tone) in enumerate(((1.0, 1.0), (0.78, 0.62))):
        steps = []

        for index, (radius, z) in enumerate(profile):
            steps.append([(share * (radius + 0.06 * math.sin(turn * 9.0 + index * 2.0)) * math.cos(turn), share * (radius + 0.05 * math.cos(turn * 7.0 + index)) * math.sin(turn), z * (1.0 if shell == 0 else 0.86)) for turn in np.linspace(0, math.tau, sides + 1)])

        for row in range(len(steps) - 1):
            for column in range(sides):
                turn = math.tau * (column + 0.5) / sides

                if mouth(turn, (profile[row][1] + profile[row + 1][1]) * 0.5):
                    continue

                corners = [steps[row][column], steps[row][column + 1], steps[row + 1][column + 1], steps[row + 1][column]]
                shade = tone * (0.93 + 0.07 * math.sin(column * 2.9 + row * 1.3))
                mesh.polygon("straw", corners if shell == 0 else corners[::-1], STRAW[0] * shade)

    for _ in range(1500 if mesh.detail else 0):  # straw hangs loose all over it
        row = mesh.random.uniform(0.3, len(profile) - 1.4)
        low, turn = int(row), mesh.random.uniform(0, math.tau)
        radius, z = (np.array(profile[low]) * (1.0 - row + low) + np.array(profile[low + 1]) * (row - low)).tolist()

        if mouth(turn, z) or abs(math.sin((turn + math.pi / 2) / 2.0)) < 0.24 and z < 1.75:
            continue

        out = np.array([math.cos(turn), math.sin(turn), 0.0])
        along = np.array([-math.sin(turn), math.cos(turn), 0.0])
        root = out * (radius + 0.02) + UP * z
        tip = root + out * mesh.random.uniform(0.03, 0.14) - UP * mesh.random.uniform(0.16, 0.42) + along * mesh.random.uniform(-0.12, 0.12)
        wide = along * mesh.random.uniform(0.012, 0.028)
        mesh.polygon("straw", [root - wide, root + wide, tip], mesh.tone(mesh.random.choice(STRAW), 0.16) * mesh.random.uniform(0.7, 1.1))
        mesh.polygon("straw", [root + wide, root - wide, tip], mesh.tone(mesh.random.choice(STRAW), 0.16) * 0.7)

    if mesh.detail:  # the thick lip of the mouth
        lip = [(0.72 * math.sin(turn), -1.86 + 0.1 * abs(math.cos(turn)), 0.05 + 1.62 * math.cos(turn)) for turn in np.linspace(-1.5, 1.5, 15)]
        mesh.tube("straw", lip, 0.17, STRAW[1], 9)

        for index in range(34):
            turn, away = index * 2.4, 1.95 + 0.5 * (index % 5) / 5.0
            foot = np.array([away * math.cos(turn), away * math.sin(turn), 0.04])
            mesh.beam(foot, foot + (0.3 * math.cos(turn + 1.0), 0.3 * math.sin(turn + 1.0), 0.05), 0.02, 0.012, THATCH, key="wood", bevel=0.002)

        mesh.block("fabric", (-0.55, 0.35, 0.06), (0.75, 1.5, 0.08), WINE, 0.03)
        mesh.block("fabric", (-0.55, 0.95, 0.14), (0.6, 0.35, 0.14), CREAM, 0.05)
        mesh.block("wood", (0.15, -0.6, 0.12), (0.4, 0.3, 0.24), PALE, 0.02)

    for index in range(7):  # the wall, open at the mouth
        turn = -math.pi / 2 + 0.62 + (math.tau - 1.24) * (index + 0.5) / 7
        middle = np.array([1.72 * math.cos(turn), 1.72 * math.sin(turn), 0.0])
        way = np.array([-math.sin(turn), math.cos(turn), 0.0])
        mesh.solid([middle + way * along + unit(middle) * deep + UP * z for along in (-0.72, 0.72) for deep in (-0.22, 0.2) for z in (0.0, 2.1)])

    mesh.solid([(1.5 * math.cos(turn), 1.5 * math.sin(turn), 2.05) for turn in circle(9)[:-1]] + [(0.0, 0.0, 3.2)])

    return {}


def cow_stone(mesh: Mesh) -> dict:
    """A grave as for a person, and a cow bell hung on it."""
    headstone(mesh, 0.0, 0.0, 0, 0.04)
    boulder(mesh, (0.0, 1.35, -0.05), (1.5, 2.5, 0.5), MOSS * 0.9, 0.7, 9)

    if mesh.detail:
        mesh.tube("wood", [(-0.32, -0.06, 0.86), (0.0, -0.16, 0.6), (0.32, -0.06, 0.86)], 0.014, srgb("6B4A30"), 5)
        mesh.leaves((0.0, -0.32, 0.1), (0.5, 0.2, 0.12), 70, [srgb("F2C24B"), BONE, srgb("5F7A3A")], 0.1)

    mesh.lathe("iron", (0.0, -0.19, 0.38), [(0.12, 0.0), (0.1, 0.1), (0.07, 0.19), (0.0, 0.22)], 12 if mesh.detail else 6, srgb("B08A4A"))
    weeds(mesh, [(-0.7, 0.2), (0.7, 0.5), (0.5, 2.3)], 10)

    return {}


def savings(mesh: Mesh) -> dict:
    """A clay pot with a cloth tied over its mouth."""
    mesh.lathe("tile", (0.0, 0.0, 0.0), [(0.14, 0.0), (0.27, 0.16), (0.3, 0.33), (0.2, 0.5), (0.17, 0.54)], 16 if mesh.detail else 8, srgb("B4643C"))
    mesh.lathe("fabric", (0.0, 0.0, 0.0), [(0.25, 0.47), (0.2, 0.53), (0.18, 0.58), (0.0, 0.6)], 16 if mesh.detail else 8, CREAM)
    mesh.tube("wood", [(0.2 * math.cos(turn), 0.2 * math.sin(turn), 0.53) for turn in circle(13)], 0.014, WINE, 5)

    return {}


def dug_earth(mesh: Mesh) -> dict:
    """Earth that was turned not long ago."""
    for index in range(38 if mesh.detail else 9):
        turn, away = index * 2.4, 0.8 * math.sqrt(index / (38.0 if mesh.detail else 9.0))
        clod(mesh, (away * math.cos(turn), away * math.sin(turn), 0.12 * (1.0 - away)), 0.42 - 0.2 * away, index)

    return {}


PIECES = {
    "beehouse": beehouse,
    "skep_bench": skep_bench,
    "plough": plough,
    "field_link": field_link,
    "coat_crow": coat_crow,
    "kite_crow": kite_crow,
    "helm_post": helm_post,
    "rain_stone": rain_stone,
    "hollow_rick": hollow_rick,
    "cow_stone": cow_stone,
    "savings": savings,
    "dug_earth": dug_earth,
}
