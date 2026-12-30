"""One thing to see on every stretch of road where the walk between the towns found nobody and nothing for hundreds of
metres (features/road/waysides.gd): a wall of lanterns, a cart scale, a quintain, a runaway millstone, a harp of chain
wire, a ladder for the second floor, the swords of those who broke their oath, a house under a boat, a semaphore, a fence
of boots, a village oven and a siege ram the flowers took. There is one of each on the floor.

Front looks along -y (the game's +z), z = 0 is the ground. Shapes and numbers are Claude's, the owner chose none."""

import math

import numpy as np

from bridge_works import OAK, RAGS, ROPE, SLABS, SOLDIER, cloth
from haven_house import UP, srgb
from haven_mesh import Mesh, unit
from road_goods import lantern, sack
from roadside_works import GREY, pole
from wayside_works import BARK, BLUE, BONE, CHAR, CREAM, CUT, IRON, LEAVES, MOSS, OCHRE, OLD_THATCH, PAINT, PALE, ROCK, RUST, SOIL, THATCH, TIMBER, WALL, WINE, boulder, candle, circle, limb, weeds, wheel

GLASS = [srgb(tone) for tone in ("FFC46B", "FFB04A", "FFD98A", "FF9A4D")]
LIME, CLAY = srgb("E4DAC2"), srgb("B4764C")
STEEL = srgb("A7ACB3")
PETALS = [srgb("D9534A"), srgb("F0E7D2"), srgb("5B7FC0"), srgb("E6B93F")]


def jar(mesh: Mesh, x: float, y: float, z: float, number: int, big: float = 1.0) -> None:
    """A small standing light: a jar, a tin roof, a name on a rag."""
    tall = (0.2 + 0.05 * (number % 3)) * big
    mesh.lathe("iron", (x, y, z), [(0.001, 0.0), (0.075 * big, 0.0), (0.075 * big, 0.03)], 8, IRON * 0.9)
    mesh.lathe("lantern", (x, y, z + 0.03), [(0.055 * big, 0.0), (0.068 * big, tall * 0.5), (0.05 * big, tall)], 8, GLASS[number % 4])
    mesh.lathe("iron", (x, y, z + 0.03 + tall), [(0.085 * big, 0.0), (0.04 * big, 0.05), (0.0, 0.07)], 8, (IRON, RUST, WINE * 0.8)[number % 3], smooth=False)

    if mesh.detail and number % 2:
        cloth(mesh, (x, y - 0.075 * big, z + 0.1), 0.05, 0.13, CREAM if number % 4 == 1 else WINE, phase=number)


def lamp_wall(mesh: Mesh) -> dict:
    """Three steps of stone in a half ring. Everyone who goes up to the Anchor leaves a light; some come back for it."""
    steps = 15 if mesh.detail else 6

    for tier, (radius, top) in enumerate(((2.35, 0.42), (2.85, 0.88), (3.35, 1.4))):
        for index in range(steps):
            turn = math.radians(196.0 + 148.0 * (index + 0.5) / steps) + math.pi
            along = np.array([-math.sin(turn), math.cos(turn), 0.0])
            out = np.array([math.cos(turn), math.sin(turn), 0.0])
            wide = math.radians(148.0) * radius / steps

            for course in range(tier + 1 if mesh.detail else 1):
                tall = top / (tier + 1 if mesh.detail else 1)
                mesh.block("stone", out * radius + UP * (tall * (course + 0.5) - 0.04), (wide * 1.02, 0.52, tall + 0.03), mesh.tone(WALL[(index * 3 + course + tier) % 4], 0.08), 0.05, [along, out, UP])

    for turn in np.linspace(22.0, 158.0, 8):  # collision, piece by piece
        out = np.array([math.cos(math.radians(turn)), math.sin(math.radians(turn)), 0.0])
        side = np.array([-out[1], out[0], 0.0])
        mesh.solid([out * reach + side * w + UP * z for reach, z in ((2.1, 0.0), (2.1, 0.42), (3.0, 1.4), (3.6, 1.4), (3.6, 0.0)) for w in (-0.45, 0.45)])

    number = 0

    for radius, top in ((2.3, 0.4), (2.8, 0.86), (3.3, 1.38)):
        count = int(radius * 5.2) if mesh.detail else 4

        for index in range(count):
            turn = math.radians(20.0 + 140.0 * (index + 0.5) / count)
            number += 1

            if number % 7 == 3:  # taken back
                continue

            away = radius + 0.09 * math.sin(number * 2.3)
            jar(mesh, away * math.cos(turn), away * math.sin(turn), top, number, 0.85 + 0.35 * abs(math.sin(number * 1.9)))

    pole(mesh, [(0.0, 3.75, -0.3), (0.03, 3.72, 2.0), (0.0, 3.7, 3.5)], 0.11, mesh.tone(OAK), 9)
    mesh.beam((-1.15, 3.66, 3.2), (1.15, 3.66, 3.28), 0.09, 0.11, mesh.tone(OAK))
    lamps = [(0.0, 2.2, 0.95), (-2.0, 1.6, 0.95), (2.0, 1.6, 0.95)]

    for x, drop in ((-0.95, 0.35), (0.0, 0.15), (0.95, 0.42)):
        mesh.tube("iron", [(x, 3.62, 3.2), (x, 3.62, 3.2 - drop)], 0.012, IRON, 4)
        lantern(mesh, (x, 3.62, 3.2 - drop), 1.7)
        lamps.append((x, 3.45, 2.65 - drop))

    for x, y in ((-0.7, 1.4), (-0.4, 1.7), (0.6, 1.55), (0.95, 1.3), (0.2, 1.75)):  # the poor man's candle
        candle(mesh, x, y, 0.0, 0.12 + 0.05 * abs(math.sin(x * 9.0)))

    weeds(mesh, [(-3.4, 1.0), (3.5, 1.1), (-2.6, 2.9), (2.5, 3.1), (0.6, 4.0)], 13)

    return {"lamps": lamps[:4]}


def cart_scale(mesh: Mesh) -> dict:
    """The road pays by weight: a beam as long as a cart, stones on one side, whoever argues on the other."""
    for side in (-1.0, 1.0):
        mesh.beam((side * 0.95, 0.55, -0.4), (side * 0.12, 0.0, 3.75), 0.2, 0.2, mesh.tone(OAK), (0, 1, 0))
        mesh.beam((side * 0.95, -0.55, -0.4), (side * 0.12, 0.0, 3.75), 0.2, 0.2, mesh.tone(OAK), (0, 1, 0))
        mesh.beam((side * 0.72, -0.45, 1.2), (side * 0.72, 0.45, 1.2), 0.1, 0.12, mesh.tone(PALE), (0, 0, 1))
        mesh.solid([(side * x, y, z) for x, y, z in ((1.05, 0.65, 0.0), (1.05, -0.65, 0.0), (0.6, 0.65, 0.0), (0.6, -0.65, 0.0), (0.1, 0.12, 3.6), (0.1, -0.12, 3.6), (0.3, 0.1, 3.6), (0.3, -0.1, 3.6))])

    mesh.lathe("iron", (0.0, 0.0, 3.62), [(0.0, 0.0), (0.2, 0.02), (0.2, 0.2), (0.0, 0.24)], 12, IRON)
    lean = math.radians(7.5)
    left, right = [np.array([side * 2.75 * math.cos(lean), 0.0, 3.62 + side * 2.75 * math.sin(lean)]) for side in (-1.0, 1.0)]
    mesh.beam(left, right, 0.2, 0.34, mesh.tone(PALE * 1.05), bevel=0.05)

    for share in np.linspace(0.08, 0.92, 15) if mesh.detail else ():
        mesh.block("iron", left + (right - left) * share - (0, 0.108, 0), (0.03, 0.012, 0.16 if abs(share - 0.5) > 0.02 else 0.3), IRON * 1.2, 0.002)

    mesh.beam((0.0, -0.14, 3.75), (-0.1, -0.14, 2.95), 0.05, 0.03, WINE, key="iron")
    mesh.sheet("iron", np.array([[(reach * math.sin(turn), -0.17, 3.62 - reach * math.cos(turn)) for turn in np.linspace(-0.5, 0.5, 9)] for reach in (0.75, 0.88)]), CREAM, both=True)

    for end, half in ((left, 1.0), (right, 1.15)):
        floor = 0.35 if end is left else 1.0

        for a, b in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
            mesh.tube("iron", [end - UP * 0.1, (end + np.array([a * half * 0.5, b * 0.4, 0.0]) + UP * (floor + 0.4)) * 0.5, np.array([end[0] + a * half, b * 0.75, floor])], 0.022, IRON, 5)

        for board in range(6 if mesh.detail else 1):
            deep = 1.6 / (6 if mesh.detail else 1)
            mesh.block("wood", (end[0], -0.8 + deep * (board + 0.5), floor - 0.05), (half * 2.1, deep - 0.015, 0.09), mesh.tone(PALE, 0.08), 0.012)

        mesh.solid_box((end[0] - half, -0.8, floor - 0.1), (end[0] + half, 0.8, floor))

    for index, (x, y, z, big) in enumerate(((-3.2, 0.1, 0.35, 0.42), (-2.35, 0.2, 0.35, 0.5), (-2.8, -0.35, 0.35, 0.34), (-2.75, 0.15, 0.72, 0.36))):  # weights, each with its iron ring
        mesh.lathe("stone", (x, y, z), [(0.0, 0.0), (big, 0.0), (big * 1.02, big * 0.6), (big * 0.7, big * 0.75), (0.0, big * 0.75)], 14 if mesh.detail else 8, mesh.tone(ROCK[index % 4], 0.06))
        mesh.tube("iron", [(x + 0.1 * math.cos(turn), y, z + big * 0.75 + 0.07 + 0.1 * math.sin(turn)) for turn in circle(11)], 0.018, IRON, 5)

    sack(mesh, (2.3, 0.2, 1.36), (0.7, 0.55, 0.72), CREAM * 0.8)
    sack(mesh, (3.0, 0.3, 1.33), (0.65, 0.5, 0.66), CREAM * 0.72)
    mesh.block("wood", (2.75, -0.35, 1.24), (0.7, 0.5, 0.48), mesh.tone(TIMBER * 1.2), 0.02)

    for x in (-0.55, 0.55):  # the clerk's desk
        mesh.beam((x, -2.3, 0.0), (x, -2.2, 0.95), 0.08, 0.08, mesh.tone(OAK), (1, 0, 0))
        mesh.beam((x, -1.75, 0.0), (x, -1.8, 1.05), 0.08, 0.08, mesh.tone(OAK), (1, 0, 0))

    slope = unit(np.array([0.0, 0.5, 0.12]))
    mesh.block("wood", (0.0, -2.03, 1.02), (1.35, 0.66, 0.05), mesh.tone(PALE), 0.012, [(1, 0, 0), slope, np.cross((1, 0, 0), slope)])
    mesh.block("ware", (-0.12, -2.05, 1.065), (0.52, 0.36, 0.05), CREAM, 0.01, [(1, 0, 0), slope, np.cross((1, 0, 0), slope)])
    mesh.lathe("ware", (0.45, -1.95, 1.06), [(0.05, 0.0), (0.06, 0.05), (0.02, 0.08)], 8, BLUE * 0.7)
    mesh.solid_box((-0.68, -2.36, 0.0), (0.68, -1.7, 1.05))
    weeds(mesh, [(-1.2, 0.9), (1.3, 0.8), (-3.9, 0.6), (3.8, -0.9)], 12)

    return {}


def straw_knight(mesh: Mesh, x: float, y: float, turn: float, tone, helm: bool) -> None:
    mesh.place(x, y, 0.0, turn)
    pole(mesh, [(0.0, 0.0, -0.3), (0.0, 0.0, 1.9)], 0.06, mesh.tone(TIMBER))
    pole(mesh, [(-0.62, 0.0, 1.42), (0.62, 0.0, 1.45)], 0.045, mesh.tone(PALE))
    mesh.lathe("straw", (0.0, 0.0, 0.72), [(0.0, 0.0), (0.24, 0.03), (0.27, 0.35), (0.31, 0.68), (0.2, 0.85), (0.08, 0.92)], 13 if mesh.detail else 7, mesh.tone(THATCH, 0.1))

    for z in (0.85, 1.12, 1.4):
        mesh.lathe("cloth", (0.0, 0.0, z), [(0.29, 0.0), (0.315, 0.03), (0.29, 0.06)], 11, ROPE)

    cloth(mesh, (0.0, -0.31, 1.48), 0.42, 0.75, tone, phase=x)
    mesh.lathe("straw", (0.0, 0.0, 1.62), [(0.08, 0.0), (0.15, 0.1), (0.14, 0.24), (0.0, 0.32)], 11, THATCH * 1.05)

    if helm:
        mesh.lathe("steel", (0.0, 0.0, 1.8), [(0.27, -0.02), (0.18, 0.02), (0.165, 0.12), (0.09, 0.2), (0.0, 0.22)], 14 if mesh.detail else 7, STEEL)

    mesh.solid_box((-0.3, -0.3, 0.0), (0.3, 0.3, 1.95))
    mesh.place(0.0, 0.0, 0.0)


def quintain(mesh: Mesh) -> dict:
    """The arm turns when it is struck: a shield to hit, a sack that hits back, and a wooden horse for those who may not
    have a real one yet."""
    pole(mesh, [(0.0, 0.0, -0.5), (0.0, 0.0, 2.45)], 0.15, mesh.tone(OAK), 11)

    for turn in (0.4, 1.97, 3.54, 5.11):
        mesh.beam((0.95 * math.cos(turn), 0.95 * math.sin(turn), -0.05), (0.1 * math.cos(turn), 0.1 * math.sin(turn), 0.95), 0.12, 0.12, mesh.tone(PALE), (0, 0, 1))

    arm = unit(np.array([1.0, 0.35, 0.0]))
    mesh.lathe("iron", (0.0, 0.0, 2.38), [(0.17, 0.0), (0.2, 0.03), (0.2, 0.14), (0.0, 0.18)], 12, IRON)
    mesh.beam(-arm * 1.7 + UP * 2.6, arm * 1.55 + UP * 2.6, 0.16, 0.18, mesh.tone(PALE * 1.05))
    side = np.cross(arm, UP)
    mesh.tube("cloth", [arm * 1.45 + UP * 2.5, arm * 1.47 + UP * 1.95], 0.022, ROPE, 5)
    sack(mesh, arm * 1.47 + UP * 1.6, (0.46, 0.46, 0.68), RUST * 0.9 + CREAM * 0.15)
    rows = [[-arm * 1.6 + side * (0.12 + bulge) + arm * reach * wide * math.cos(turn) + UP * (2.0 + reach * tall * math.sin(turn)) for turn in circle(17)] for reach, bulge, wide, tall in ((1.0, 0.0, 0.42, 0.55), (0.85, 0.05, 0.42, 0.55), (0.001, 0.12, 0.42, 0.55))]
    tones = np.array([[WINE if (at // 4) % 2 else CREAM for at in range(17)] for _ in rows]).reshape(-1, 3)
    mesh.sheet("ware", np.array(rows), tones, both=True)
    mesh.beam(-arm * 1.6 + UP * 2.5, -arm * 1.6 + UP * 1.6, 0.09, 0.07, mesh.tone(TIMBER), arm)
    mesh.solid_box((-0.17, -0.17, 0.0), (0.17, 0.17, 2.6))

    for x, turn, tone, helm in ((-4.2, 12.0, SOLDIER, True), (-3.1, -4.0, WINE, False), (-2.0, 6.0, SOLDIER, True)):
        straw_knight(mesh, x, 2.1 + 0.2 * math.sin(x), turn, tone, helm)

    mesh.place(3.3, 0.9, 0.0, 24.0)  # the horse: a barrel, a neck of planks, four small wheels

    for x in (-0.62, 0.62):
        for y in (-0.36, 0.36):
            wheel(mesh, (x, y * 1.25, 0.24), 0.22, PALE)
            mesh.beam((x, y, 0.2), (x * 0.85, y * 0.6, 1.0), 0.1, 0.1, mesh.tone(OAK), (1, 0, 0))

        mesh.beam((x, -0.5, 0.24), (x, 0.5, 0.24), 0.08, 0.08, mesh.tone(OAK))

    grid = np.array([[(x, reach * math.cos(turn), 1.12 + reach * math.sin(turn)) for turn in circle(15)] for x, reach in ((-0.8, 0.02), (-0.8, 0.27), (-0.4, 0.33), (0.0, 0.35), (0.4, 0.33), (0.8, 0.27), (0.8, 0.02))])
    mesh.sheet("wood", grid, OAK * 0.9, both=True, uv_scale=2.0)

    for x in (-0.55, 0.0, 0.55):
        mesh.tube("iron", [(x, (0.36 - 0.05 * abs(x)) * math.cos(turn), 1.12 + (0.36 - 0.05 * abs(x)) * math.sin(turn)) for turn in circle(15)], 0.018, IRON, 4)

    mesh.beam((0.62, 0.0, 1.25), (1.08, 0.0, 1.95), 0.16, 0.36, mesh.tone(PALE), (0, 1, 0))
    mesh.beam((0.98, 0.0, 1.92), (1.5, 0.0, 1.72), 0.15, 0.26, mesh.tone(PALE), (0, 0, 1))
    mesh.block("ware", (1.13, -0.085, 1.92), (0.05, 0.02, 0.05), CHAR, 0.008)
    mesh.block("ware", (1.13, 0.085, 1.92), (0.05, 0.02, 0.05), CHAR, 0.008)

    for step in range(9 if mesh.detail else 3):  # a mane of rope, a tail of rags
        share = step / 8.0
        cloth(mesh, (0.55 + 0.45 * share, 0.0, 1.5 + 0.62 * share), 0.07, 0.3, ROPE * (0.8 + 0.3 * (step % 2)), (0.55, 0.83, 0.0), phase=step)

    cloth(mesh, (-0.82, 0.0, 1.3), 0.16, 0.75, WINE, (0.0, 1.0, 0.0), 0.3)
    cloth(mesh, (0.0, -0.3, 1.46), 0.8, 0.5, SOLDIER, phase=1.0)
    mesh.solid_box((-0.85, -0.45, 0.0), (0.95, 0.45, 1.5))
    mesh.place(0.0, 0.0, 0.0)

    for index, x in enumerate((-0.45, -0.15, 0.15, 0.45)):  # lances against a rack
        mesh.tube("wood", [(x + 1.2, 2.55, 0.0), (x * 0.7 + 1.2, 3.05, 2.9)], 0.028, mesh.tone((PALE, WINE, PALE, BLUE)[index]), 6)

    mesh.beam((0.5, 2.98, 1.9), (1.9, 2.98, 1.9), 0.09, 0.09, mesh.tone(OAK))

    for x in (0.55, 1.85):
        mesh.beam((x, 2.98, -0.3), (x, 2.98, 1.95), 0.11, 0.11, mesh.tone(OAK), (1, 0, 0))

    mesh.solid_box((0.5, 2.85, 0.0), (1.9, 3.1, 1.95))
    weeds(mesh, [(-4.6, 2.5), (2.2, 3.0), (-2.6, 2.7), (0.5, 0.6)], 12)

    return {}


def lost_millstone(mesh: Mesh) -> dict:
    """It left the quarry on a cart and got here without one: the stone stands, what is left of the cart is under it."""
    axis, up = unit(np.array([0.16, -1.0, 0.2])), unit(np.array([0.05, 0.2, 1.0]))
    along = unit(np.cross(axis, up))
    up = np.cross(along, axis)
    middle, radius = np.array([0.0, 0.0, 1.52]), 1.8
    sides = 41 if mesh.detail else 17
    rows = []

    for reach, off in ((0.24, 0.27), (0.24, -0.27)):
        rows.append([middle + axis * off + (along * math.cos(turn) + up * math.sin(turn)) * reach for turn in circle(sides)])

    face = [[middle + axis * off + (along * math.cos(turn) + up * math.sin(turn)) * reach * (1.0 + 0.008 * math.sin(turn * 9.0)) for turn in circle(sides)] for reach, off in ((0.24, 0.27), (0.6, 0.29), (radius * 0.96, 0.29), (radius, 0.25), (radius, -0.25), (radius * 0.96, -0.29), (0.6, -0.29), (0.24, -0.27))]
    tones = np.array([[ROCK[2] * (0.98 + 0.06 * math.sin(turn * 7.0 + index)) for turn in circle(sides)] for index in range(len(face))]).reshape(-1, 3)
    mesh.sheet("stone", np.array(face), tones, both=True)
    mesh.sheet("stone", np.array(rows), ROCK[3] * 0.55, both=True)

    for index in range(18 if mesh.detail else 0):  # the furrows that grind
        turn = math.tau * index / 18.0
        way = along * math.cos(turn) + up * math.sin(turn)
        slant = along * math.cos(turn + 0.4) + up * math.sin(turn + 0.4)

        for side in (-1.0, 1.0):
            mesh.beam(middle + axis * side * 0.293 + way * 0.62, middle + axis * side * 0.293 + slant * 1.62, 0.05, 0.015, ROCK[3] * 0.5, axis, "stone", 0.003)

    mesh.solid([middle + axis * off + (along * math.cos(turn) + up * math.sin(turn)) * radius for turn in circle(15)[:-1] for off in (-0.29, 0.29)])

    for index in range(7):  # planks it went through
        turn = index * 0.9 + 0.3
        spot = np.array([1.5 * math.cos(turn) + 0.4, 1.0 * math.sin(turn), 0.12 + 0.05 * (index % 3)])
        way = unit(np.array([math.cos(index * 2.1), math.sin(index * 2.1), 0.28 * math.sin(index * 1.3)]))
        mesh.beam(spot - way * 0.75, spot + way * 0.75, 0.24, 0.05, mesh.tone(PALE * 0.9, 0.1))

    mesh.beam((1.1, -1.25, 0.32), (2.3, 1.2, 0.72), 0.13, 0.13, mesh.tone(OAK))
    mesh.place(2.55, 1.35, 0.0, 64.0)
    wheel(mesh, (0.0, 0.0, 0.66), 0.62, OAK)
    mesh.place(-1.9, -0.9, 0.0, 20.0)
    mesh.tube("wood", [(0.62 * math.cos(a), 0.62 * math.sin(a), 0.07) for a in circle(17)[:-4]], 0.055, mesh.tone(OAK), 6)
    mesh.place(0.0, 0.0, 0.0)

    for x, y in ((-1.05, -0.45), (0.95, -0.5)):  # wedges, and hope
        mesh.beam((x * 1.35, y, 0.05), (x * 0.8, y * 0.6, 0.3), 0.2, 0.2, mesh.tone(CUT))

    mesh.tube("cloth", [middle + up * 1.8, middle + up * 1.2 + (-1.2, 0.5, 0.0), (-2.7, 1.5, 0.05), (-3.1, 1.2, 0.03), (-2.8, 0.9, 0.03)], 0.03, ROPE, 6)

    for index in range(9 if mesh.detail else 3):
        turn = index * 2.4
        boulder(mesh, (0.9 * math.cos(turn) - 0.2, 0.75 * math.sin(turn), 0.0), (0.5, 0.4, 0.3), SOIL * (0.95 + 0.1 * math.sin(index)), 0.3, index)

    weeds(mesh, [(-1.6, 0.8), (1.9, -0.8), (-0.4, 1.1), (3.0, 1.9)], 12)

    return {}


def chain_harp(mesh: Mesh) -> dict:
    """Two ribs of something large, strung with wire drawn out of a link. The wind plays; he only listens."""
    crown = np.array([0.0, 0.0, 4.75])

    for side in (-1.0, 1.0):
        spots = [((side * (1.75 * math.sin(math.pi * (0.18 + 0.82 * share)) ** 0.8), 0.12 * math.sin(share * 5.0), -0.5 + 5.25 * share), 0.21 - 0.12 * share) for share in np.linspace(0.0, 1.0, 13 if mesh.detail else 6)]
        limb(mesh, "ware", spots, BONE * (1.0 if side < 0 else 0.94), 11, 0.25)
        mesh.solid([(side * x + a, b, z) for x, z in ((0.95, 0.0), (1.7, 1.4), (1.75, 2.4)) for a in (-0.18, 0.18) for b in (-0.18, 0.18)])

    for z in (0.55, 0.62, 4.45, 4.55):
        wide = 0.14 if z > 1.0 else 0.0

        for turn in ((0.0,) if z > 1.0 else ()):
            mesh.lathe("cloth", (turn, 0.0, z), [(wide, 0.0), (wide + 0.03, 0.04), (wide, 0.08)], 10, ROPE)

    low = [np.array([x, 0.0, 0.62 + 0.03 * math.sin(x * 4.0)]) for x in np.linspace(-1.32, 1.32, 11 if mesh.detail else 5)]
    pole(mesh, [(-1.5, 0.0, 0.6), (0.0, 0.0, 0.55), (1.5, 0.0, 0.62)], 0.085, mesh.tone(OAK), 9)

    for index, foot in enumerate(low):
        high = 0.7 + 4.0 * math.sqrt(max(0.05, 1.0 - (foot[0] / 1.62) ** 2))
        mesh.tube("iron", [foot, (foot[0] * 0.97, 0.0, (foot[2] + high) * 0.5), (foot[0] * 0.9, 0.0, high)], 0.012, STEEL * (0.8 + 0.2 * (index % 2)), 4)
        mesh.lathe("iron", foot - UP * 0.3, [(0.0, 0.0), (0.05, 0.05), (0.04, 0.16), (0.0, 0.22)], 7, RUST)

    for index in range(4):
        cloth(mesh, crown + (0.12 * (index - 1.5), -0.06, -0.15), 0.07, 0.7 + 0.2 * math.sin(index * 2.0), (WINE, CREAM, BLUE, OCHRE)[index], phase=index * 1.7)

    for index in range(8):
        turn = math.tau * index / 8.0
        boulder(mesh, (1.35 * math.cos(turn) * 1.25, 0.55 * math.sin(turn), 0.0), (0.6, 0.5, 0.42), mesh.tone(ROCK[index % 4]), 0.5, index)

    mesh.lathe("wood", (1.0, -2.1, 0.0), [(0.0, 0.0), (0.24, 0.0), (0.22, 0.2), (0.25, 0.42), (0.0, 0.43)], 11, mesh.tone(BARK * 1.4))
    mesh.solid_box((0.78, -2.32, 0.0), (1.22, -1.88, 0.42))
    weeds(mesh, [(-1.9, -0.4), (1.9, 0.5), (0.2, 0.7), (1.4, -2.2)], 13, 0.4)

    return {}


def sky_ladder(mesh: Mesh) -> dict:
    """Somebody wants to see the second floor and will not wait for the boss to fall: ladder on ladder, tied with whatever
    there was. Forty rungs short, he says."""
    joints = [np.array(spot) for spot in ((0.0, 0.0, -0.2), (0.35, 0.1, 3.6), (-0.15, 0.35, 7.0), (0.25, 0.2, 10.0), (0.05, 0.45, 12.6))]

    for part, (low, high) in enumerate(zip(joints[:-1], joints[1:])):
        way = unit(high - low)
        across = unit(np.cross(way, (0.15 * math.sin(part * 2.0), 1.0, 0.0)))
        half = 0.42 - 0.06 * part
        tone = (OAK, PALE, GREY * 1.1, CUT)[part]

        for side in (-1.0, 1.0):
            pole(mesh, [low + across * side * half - way * 0.35, (low + high) * 0.5 + across * side * half * 0.97 + np.array([0.0, 0.05, 0.0]), high + across * side * half * 0.92 + way * 0.35], 0.055 - 0.006 * part, mesh.tone(tone), 8)

        count = int(np.linalg.norm(high - low) / 0.36)

        for rung in range(count if mesh.detail else count // 3):
            share = (rung + 0.6) / (count if mesh.detail else count // 3)
            tilt = 0.05 * math.sin(rung * 2.7 + part)

            if (rung + part * 3) % 11 == 7:
                continue

            spot = low + (high - low) * share
            mesh.tube("wood", [spot - across * (half + 0.08) + UP * tilt, spot + across * (half + 0.08) - UP * tilt], 0.026, mesh.tone(PALE if rung % 5 else CUT), 6)

        for coil in range(6 if mesh.detail else 2):  # the lashing at each joint
            for side in (-1.0, 1.0):
                spot = high + across * side * half * 0.95 + way * (0.07 * coil - 0.2)
                mesh.tube("cloth", [spot + (0.085 * math.cos(turn), 0.085 * math.sin(turn), 0.01 * turn) for turn in circle(9)], 0.017, ROPE if (part + coil) % 3 else WINE, 4)

    for index, turn in enumerate((0.5, 2.6, 4.6)):  # guys
        foot = np.array([3.9 * math.cos(turn), 3.6 * math.sin(turn) + 0.2, 0.0])

        for joint in (1, 2 + index % 2):
            mesh.tube("cloth", [joints[joint], (joints[joint] + foot) * 0.5 - UP * 0.25, foot + UP * 0.12], 0.02, ROPE, 5)

        pole(mesh, [foot - UP * 0.4, foot + (0.0, 0.0, 0.4)], 0.07, mesh.tone(OAK), 7)

    top = joints[-1] + UP * 0.3
    pole(mesh, [top - UP * 0.4, top + UP * 1.5], 0.03, mesh.tone(PALE), 6)
    cloth(mesh, top + (0.5, 0.0, 1.45), 0.95, 0.6, WINE, phase=0.7)
    mesh.block("wood", joints[2] + (0.0, -0.32, 0.1), (1.3, 0.62, 0.06), mesh.tone(PALE), 0.012)  # where he eats
    lantern(mesh, joints[2] + (0.55, -0.55, 0.02), 1.2)
    mesh.solid([(x, y, z) for x, y, z in ((-0.45, -0.12, 0.0), (0.45, -0.12, 0.0), (-0.45, 0.18, 0.0), (0.45, 0.18, 0.0), (-0.1, 0.0, 3.6), (0.8, 0.0, 3.6), (-0.1, 0.25, 3.6), (0.8, 0.25, 3.6))])

    for index in range(14 if mesh.detail else 4):  # rungs to come
        mesh.tube("wood", [(-2.4, -0.6 + 0.09 * (index % 5), 0.05 + 0.08 * (index // 5)), (-1.4, -0.55 + 0.09 * (index % 5), 0.05 + 0.08 * (index // 5))], 0.034, mesh.tone(CUT, 0.1), 6)

    mesh.block("wood", (1.75, -0.7, 0.42), (1.3, 0.45, 0.08), mesh.tone(PALE), 0.015)  # the bench where the next one is made

    for x in (1.25, 2.25):
        for y in (-0.88, -0.52):
            mesh.beam((x, y, 0.0), (x, y, 0.4), 0.07, 0.07, mesh.tone(OAK), (1, 0, 0))

    pole(mesh, [(1.2, -0.75, 0.52), (2.6, -0.62, 0.53)], 0.05, mesh.tone(CUT), 7)
    mesh.solid_box((1.1, -0.95, 0.0), (2.4, -0.45, 0.5))
    mesh.solid_box((-2.45, -0.65, 0.0), (-1.35, -0.1, 0.28))
    weeds(mesh, [(-0.7, 0.4), (0.8, 0.5), (-2.8, 0.2)], 12)

    return {"lamps": [tuple(joints[2] + (0.55, -0.55, -0.4))]}


def sword(mesh: Mesh, x: float, y: float, turn: float, lean: float, number: int) -> None:
    """Driven in point first and left: blade, guard, grip, rust in what the rain reaches."""
    way = unit(np.array([math.sin(lean) * math.cos(turn), math.sin(lean) * math.sin(turn), math.cos(lean)]))
    across = unit(np.cross(way, (math.sin(turn * 1.7), math.cos(turn * 1.7), 0.0)))
    foot = np.array([x, y, 0.0])
    long = 0.82 + 0.14 * math.sin(number * 2.3)
    rust = 0.45 + 0.4 * abs(math.sin(number * 1.1))
    mesh.beam(foot - way * 0.2, foot + way * long, 0.07, 0.016, STEEL * (1.0 - rust) + RUST * rust, np.cross(across, way), "steel", 0.006)
    mesh.beam(foot + way * long - across * 0.15, foot + way * long + across * 0.15, 0.04, 0.045, (OCHRE * 0.8, IRON, RUST)[number % 3], way, "iron", 0.01)
    mesh.tube("cloth", [foot + way * long, foot + way * (long + 0.2)], 0.02, (TIMBER, WINE * 0.7, SOLDIER)[number % 3], 6)
    mesh.lathe("iron", foot + way * (long + 0.19), [(0.0, 0.0), (0.035, 0.025), (0.0, 0.055)], 7, IRON * 1.1)

    if number % 5 == 2:
        mesh.lathe("steel", foot + way * (long + 0.12), [(0.19, -0.02), (0.15, 0.06), (0.14, 0.17), (0.07, 0.25), (0.0, 0.27)], 13 if mesh.detail else 7, STEEL * (1.1 - rust * 0.5))
    elif number % 5 == 4 and mesh.detail:
        cloth(mesh, foot + way * (long - 0.02) + across * 0.13, 0.07, 0.5, (WINE, SOLDIER, CREAM)[number % 3], phase=number)


def sword_row(mesh: Mesh) -> dict:
    """Where they stopped being knights: one after another put his sword in the ground and went home by the field."""
    number = 0

    for ring, (radius, count) in enumerate(((2.3, 11), (3.4, 15), (4.5, 17))):
        for index in range(count if mesh.detail else count // 2):
            turn = math.radians(8.0 + 164.0 * (index + 0.5 * (ring % 2)) / (count if mesh.detail else count // 2))
            number += 1
            sword(mesh, radius * math.cos(turn) + 0.16 * math.sin(number * 3.1), radius * 0.8 * math.sin(turn) + 0.16 * math.cos(number * 2.3) - 0.4, number * 1.9, 0.1 + 0.16 * abs(math.sin(number * 1.3)), number)

    mesh.block("stone", (0.0, 0.75, 0.5), (1.5, 0.75, 1.3), mesh.tone(SLABS[2], 0.05), 0.12, [(0.99, 0.05, 0.02), (-0.05, 0.99, 0.0), (-0.02, 0.0, 0.99)])
    mesh.solid_box((-0.75, 0.38, 0.0), (0.75, 1.12, 1.15))

    for side, gap in ((-1.0, 0.35), (1.0, 0.35)):  # a link, cut through
        ring_ = [(side * 0.06 + 0.24 * math.cos(turn) * side, 0.35, 0.72 + 0.3 * math.sin(turn)) for turn in np.linspace(-math.pi * 0.5 + gap, math.pi * 0.5 - gap, 11)]
        mesh.tube("iron", ring_, 0.04, RUST * 0.7 + IRON * 0.4, 6)

    pole(mesh, [(1.9, 1.7, -0.3), (2.05, 1.75, 1.6), (2.3, 1.85, 3.3)], 0.055, mesh.tone(OAK), 7)
    mesh.beam((1.75, 1.8, 3.05), (2.85, 1.9, 3.2), 0.05, 0.06, mesh.tone(OAK))
    cloth(mesh, (2.32, 1.82, 3.08), 0.95, 1.9, SOLDIER * 1.1, (1.0, 0.08, 0.0), 0.5, 0.4)

    for index, (x, y) in enumerate(((-2.6, -0.5), (1.2, -0.7), (3.1, 0.2))):  # shields in the grass
        lift = np.array([[(x + reach * math.cos(turn), y + reach * math.sin(turn) * 0.9, 0.05 + 0.22 * (0.5 + 0.5 * math.sin(turn)) + bulge) for turn in circle(15)] for reach, bulge in ((0.42, 0.0), (0.3, 0.05), (0.001, 0.09))])
        mesh.sheet("ware", lift, (WINE, SOLDIER, CREAM * 0.8)[index] * 0.85, both=True)

    for index in range(16 if mesh.detail else 0):  # poppies came
        turn = index * 2.4
        mesh.leaves((3.6 * math.cos(turn) * (0.4 + 0.6 * (index * 0.37 % 1.0)), 1.1 + 1.7 * math.sin(turn), 0.24), (0.16, 0.16, 0.05), 9, [PETALS[0], PETALS[0] * 0.85], 0.08, 0.1)

    weeds(mesh, [(-0.9, 0.5), (0.9, 0.6), (-3.2, 1.8), (3.6, 1.4), (0.3, 2.6), (-1.8, 2.4)], 13)

    return {}


def boat_house(mesh: Mesh) -> dict:
    """He is sure the lake will come this far one day, so he lives in the boat already; until then it is upside down."""
    long, half, wall = 6.4, 1.75, 1.25
    stations = np.linspace(-1.0, 1.0, 25 if mesh.detail else 9)
    ribs = np.linspace(0.0, math.pi, 15 if mesh.detail else 7)
    beam_at = lambda s: half * (1.0 - abs(s) ** 2.6) ** 0.72 if abs(s) < 1.0 else 0.0  # noqa: E731
    keel_at = lambda s: 1.5 + 0.25 * s * s  # noqa: E731
    rows, tones = [], []

    for s in stations:
        row = []

        for index, turn in enumerate(ribs):
            lap = 0.03 * (index % 2) if mesh.detail else 0.0
            row.append((s * long * 0.5, -(beam_at(s) + 0.13 + lap) * math.cos(turn), wall + 0.12 * s * s + (keel_at(s) + lap) * math.sin(turn) ** 0.85))
            band = PAINT if index in (0, 1, len(ribs) - 1, len(ribs) - 2) else (CREAM * 0.95 if index in (2, len(ribs) - 3) else TIMBER * 1.35)
            tones.append(band * (0.92 + 0.1 * math.sin(s * 14.0 + index * 2.0)))

        rows.append(row)

    mesh.sheet("wood", np.array(rows), np.array(tones), both=True, uv_scale=5.0)
    pole(mesh, [(-long * 0.53, 0.0, wall + 1.62), (-long * 0.3, 0.0, wall + 1.6), (0.0, 0.0, wall + 1.56), (long * 0.3, 0.0, wall + 1.6), (long * 0.53, 0.0, wall + 1.62)], 0.09, mesh.tone(TIMBER * 1.1), 8)

    for index in range(26 if mesh.detail else 8):  # the wall it rests on
        for course in range(3 if mesh.detail else 1):
            tall = (wall + 0.1) / (3 if mesh.detail else 1)
            s = -0.96 + 1.92 * (index + 0.5 * (course % 2)) / (25 if mesh.detail else 7)

            for side in (-1.0, 1.0):
                if side < 0 and abs(s * long * 0.5 - 0.5) < 0.62 or abs(s) > 0.985:
                    continue

                ahead = (beam_at(min(s + 0.03, 0.99)) - beam_at(max(s - 0.03, -0.99))) / (0.06 * long * 0.5)
                along = unit(np.array([1.0, side * ahead, 0.0]))
                mesh.block("stone", (s * long * 0.5, side * beam_at(s) * 0.93, tall * (course + 0.5) - 0.05), (0.33 if mesh.detail else 1.0, 0.34, tall - 0.01), mesh.tone(WALL[(index + course * 2) % 4], 0.08), 0.05, [along, np.cross(UP, along), UP])

    mesh.block("wood", (0.5, -half - 0.02, 0.8), (1.55, 0.86, 0.07), mesh.tone(PAINT, 0.05), 0.012, [UP, (1, 0, 0), (0, 1, 0)])
    mesh.tube("iron", [(0.8 + 0.05 * math.cos(turn), -half - 0.09, 0.85 + 0.05 * math.sin(turn)) for turn in circle(9)], 0.012, IRON, 4)

    for x in (0.02, 0.98):
        mesh.beam((x, -half - 0.02, 0.0), (x, -half - 0.02, 1.65), 0.1, 0.13, mesh.tone(OAK), (1, 0, 0))

    mesh.beam((-0.1, -half - 0.05, 1.66), (1.1, -half - 0.05, 1.66), 0.16, 0.12, mesh.tone(OAK))
    mesh.lathe("lantern", (-1.45, -half * 0.93, wall + 0.55), [(0.0, 0.0), (0.2, 0.0), (0.2, 0.02), (0.0, 0.02)], 12, GLASS[0])
    mesh.tube("wood", [(-1.45 + 0.23 * math.cos(turn), -half * 0.99 - 0.02 - 0.0, wall + 0.55 + 0.23 * math.sin(turn)) for turn in circle(15)], 0.045, CREAM, 6)  # a round window
    mesh.sheet("lantern", np.array([[(-1.45 + reach * math.cos(turn), -half * 0.985, wall + 0.55 + reach * math.sin(turn)) for turn in circle(15)] for reach in (0.001, 0.22)]), GLASS[2], both=True)
    mesh.tube("iron", [(1.9, 0.25, wall + 1.2), (1.9, 0.25, wall + 2.35)], 0.1, IRON, 9)
    mesh.lathe("iron", (1.9, 0.25, wall + 2.42), [(0.2, 0.0), (0.02, 0.13)], 9, RUST)
    mesh.solid([(s * long * 0.5, side * beam_at(s) * 1.02, z) for s in (-0.93, -0.6, 0.0, 0.6, 0.93) for side in (-1.0, 1.0) for z in (0.0, wall + 0.4)] + [(x, 0.0, wall + 1.6) for x in (-2.9, 2.9)])

    # what is left of the fishing: oars, a rack with a net, an anchor for when it is needed
    for x in (3.5, 5.7):
        pole(mesh, [(x, -0.9, -0.3), (x, -0.9, 1.9)], 0.06, mesh.tone(GREY), 7)

    pole(mesh, [(3.3, -0.9, 1.82), (5.9, -0.9, 1.84)], 0.045, mesh.tone(GREY), 7)

    for index in range(14 if mesh.detail else 4):
        share = (index + 0.5) / (14 if mesh.detail else 4)
        x = 3.5 + 2.2 * share
        mesh.tube("cloth", [(x, -0.92, 1.84), (x + 0.12, -1.02, 1.1), (x - 0.1, -1.1 - 0.2 * math.sin(index), 0.5 + 0.12 * math.sin(index * 1.9))], 0.009, OLD_THATCH, 3)
        mesh.tube("cloth", [(x + 0.1, -0.92, 1.84), (x - 0.14, -1.0, 1.15), (x + 0.12, -1.1, 0.55)], 0.009, OLD_THATCH, 3)

    for index in range(5):
        mesh.lathe("wood", (3.7 + 0.45 * index, -1.1, 0.5 + 0.1 * math.sin(index * 2.0)), [(0.0, -0.05), (0.06, 0.0), (0.0, 0.05)], 7, WINE)

    for lean in (0.0, 0.35):
        mesh.beam((-3.9 - lean, -0.7 + lean, 0.0), (-3.2 - lean * 0.5, 0.0, 2.7), 0.05, 0.05, mesh.tone(PALE), (0, 1, 0))
        mesh.beam((-3.95 - lean, -0.75 + lean, -0.05), (-3.8 - lean, -0.62 + lean, 0.62), 0.17, 0.035, mesh.tone(CUT), (0, 1, 0))

    mesh.tube("iron", [(-2.2, -2.5, 0.08), (-1.5, -2.35, 0.22)], 0.045, IRON, 6)
    mesh.tube("iron", [(-2.45, -2.05, 0.2), (-2.35, -2.45, 0.06), (-2.15, -2.75, 0.06), (-1.85, -3.0, 0.2)], 0.045, RUST, 6)
    lantern(mesh, (-0.35, -half - 0.35, 1.72), 1.3)
    mesh.beam((-0.35, -half + 0.1, 1.76), (-0.35, -half - 0.42, 1.76), 0.04, 0.05, IRON, key="iron")
    weeds(mesh, [(-3.2, 0.9), (3.1, 0.9), (-1.0, 2.0), (1.4, 2.0), (-2.3, -1.7), (3.4, -1.1)], 14, 0.4)

    return {"lamps": [(-0.35, -half - 0.4, 1.35)], "smoke": [(1.9, 0.25, wall + 2.6)]}


def semaphore(mesh: Mesh) -> dict:
    """The watch talks to the next hill with two arms of wood. Tonight it says what it says every night."""
    pole(mesh, [(0.0, 0.3, -0.6), (0.0, 0.3, 3.5), (0.0, 0.3, 8.2)], 0.17, mesh.tone(OAK), 11)

    for x in (-1.15, 1.15):
        for y in (-0.75, 1.35):
            mesh.beam((x * 1.18, y * 1.1, -0.3), (x, y, 2.55), 0.16, 0.16, mesh.tone(OAK), (1, 0, 0))

        mesh.beam((x * 1.15, -0.8, 0.5), (x, 1.3, 2.3), 0.08, 0.12, mesh.tone(PALE), (1, 0, 0))

    for index in range(10 if mesh.detail else 1):
        wide = 2.7 / (10 if mesh.detail else 1)
        mesh.block("wood", (-1.35 + wide * (index + 0.5), 0.3, 2.62), (2.5, wide - 0.015, 0.08), mesh.tone(PALE, 0.09), 0.012, [(0, 1, 0), (-1, 0, 0), (0, 0, 1)])

    mesh.solid_box((-1.35, -0.95, 2.52), (1.35, 1.55, 2.66))
    mesh.solid_box((-1.35, -0.95, 0.0), (1.35, 1.55, 0.9))

    for (ax, ay), (bx, by) in (((-1.3, -0.9), (-1.3, 1.5)), ((-1.3, 1.5), (1.3, 1.5)), ((1.3, 1.5), (1.3, -0.9)), ((-1.3, -0.9), (0.3, -0.9))):
        for z in (3.1, 3.55):
            mesh.beam((ax, ay, z), (bx, by, z), 0.06, 0.08, mesh.tone(PALE))

        for x, y in ((ax, ay), (bx, by)):
            mesh.beam((x, y, 2.6), (x, y, 3.6), 0.09, 0.09, mesh.tone(OAK), (1, 0, 0))

    for side in (0.52, 1.12):
        pole(mesh, [(side, -2.0, -0.1), (side, -0.95, 3.4)], 0.045, mesh.tone(PALE), 7)

    for rung in range(9):
        share = (rung + 0.7) / 10.0
        mesh.tube("wood", [(0.5, -2.0 + 1.05 * share, -0.1 + 3.5 * share), (1.14, -2.0 + 1.05 * share, -0.1 + 3.5 * share)], 0.026, mesh.tone(PALE), 6)

    hub = np.array([0.0, 0.05, 7.6])

    for side, turn, disc in ((-1.0, math.radians(148.0), WINE), (1.0, math.radians(38.0), OCHRE)):
        way = np.array([math.cos(turn), 0.0, math.sin(turn)])
        up = np.cross(way, (0.0, 1.0, 0.0))
        mesh.beam(hub - way * 0.5, hub + way * 1.9, 0.07, 0.3, mesh.tone(CREAM, 0.03), up)

        for step in (0.6, 1.2):
            mesh.beam(hub + way * step, hub + way * (step + 0.28), 0.085, 0.31, disc, up)

        middle = hub + way * 2.25
        mesh.sheet("ware", np.array([[middle + (way * math.cos(a) + up * math.sin(a)) * reach + np.array([0.0, face, 0.0]) for a in circle(17)] for reach, face in ((0.001, -0.04), (0.4, -0.04), (0.4, 0.04), (0.001, 0.04))]), disc, both=True)
        mesh.tube("cloth", [hub - way * 0.45, np.array([side * 0.3, 0.0, 5.2]), np.array([side * 0.35, -0.1, 3.2])], 0.012, ROPE, 4)
        mesh.lathe("iron", hub - way * 0.55 - UP * 0.09, [(0.0, 0.0), (0.12, 0.03), (0.12, 0.15), (0.0, 0.18)], 9, IRON)

    mesh.lathe("iron", hub + (0.0, -0.08, -0.12), [(0.0, 0.0), (0.12, 0.02), (0.12, 0.22), (0.0, 0.24)], 10, IRON * 1.1)
    lantern(mesh, (0.0, -0.12, 7.0), 2.2)
    mesh.block("ware", (-0.85, -0.96, 1.75), (0.9, 0.04, 0.7), CREAM, 0.012)

    for index in range(12 if mesh.detail else 0):  # the code, for whoever forgets it
        x, z, turn = -1.18 + 0.22 * (index % 4), 1.96 - 0.2 * (index // 4), index * 0.7
        mesh.tube("ware", [(x, -0.985, z), (x, -0.985, z + 0.07)], 0.007, CHAR, 4)
        mesh.tube("ware", [(x - 0.07 * math.cos(turn), -0.985, z + 0.07 - 0.03 * math.sin(turn)), (x, -0.985, z + 0.07), (x + 0.07 * math.cos(turn * 1.7), -0.985, z + 0.07 + 0.05 * math.sin(turn * 1.7))], 0.009, WINE, 4)

    weeds(mesh, [(-1.5, -0.9), (1.6, 1.4), (-1.4, 1.6), (1.5, -1.9)], 13)

    return {"lamps": [(0.0, -0.3, 6.2)]}


def boot(mesh: Mesh, foot, way, size: float, tone) -> None:
    """Upside down on its stake: the shaft hangs, the sole looks at the sky."""
    foot, way = np.asarray(foot, dtype=float), unit(np.asarray(way, dtype=float))
    limb(mesh, "cloth", [(tuple(foot - UP * 0.4 * size), 0.105 * size), (tuple(foot - UP * 0.18 * size), 0.095 * size), (tuple(foot + UP * 0.02 * size), 0.09 * size)], tone, 10)
    limb(mesh, "cloth", [(tuple(foot - way * 0.05 * size + UP * 0.0), 0.085 * size), (tuple(foot + way * 0.12 * size + UP * 0.03 * size), 0.075 * size), (tuple(foot + way * 0.26 * size + UP * 0.045 * size), 0.055 * size)], tone * 1.05, 9)
    side = np.cross(UP, way)
    mesh.block("wood", foot + way * 0.1 * size + UP * 0.1 * size, (0.38 * size, 0.15 * size, 0.035 * size), CHAR * 1.6, 0.012, [way, side, UP])


def boot_fence(mesh: Mesh) -> dict:
    """The mire keeps one of each pair. The other one goes on the fence, in case it changes its mind."""
    for index in range(13):
        x = -3.6 + 0.6 * index
        y = 0.35 * math.sin(index * 0.9)
        tall = 1.05 + 0.18 * math.sin(index * 2.1)
        pole(mesh, [(x, y, -0.4), (x + 0.05 * math.sin(index * 3.0), y, tall)], 0.045, mesh.tone(GREY, 0.12), 7)
        turn = index * 2.4
        size = (1.0, 0.72, 1.15, 0.6, 0.95, 1.3, 0.8)[index % 7]

        if index != 8:
            boot(mesh, (x, y, tall + 0.03), (math.cos(turn), math.sin(turn), 0.0), size, mesh.tone((TIMBER, CHAR * 1.7, RUST * 0.8, PAINT * 0.8, BARK * 1.2, WINE * 0.8)[index % 6], 0.08))

    pole(mesh, [(-3.8, 0.0, 0.55), (-1.8, 0.33, 0.52), (0.0, -0.1, 0.56), (2.0, 0.3, 0.5), (3.8, -0.1, 0.55)], 0.035, mesh.tone(GREY), 6)
    mesh.solid_box((-3.7, -0.35, 0.0), (3.7, 0.4, 1.1))

    grid = np.array([[(1.2 + reach * 1.5 * math.cos(turn) * (1.0 + 0.1 * math.sin(turn * 3.0)), -1.75 + reach * 0.85 * math.sin(turn) * (1.0 + 0.1 * math.cos(turn * 4.0)), 0.07 - 0.05 * reach) for turn in circle(19)] for reach in (0.001, 0.5, 0.85, 1.0)])
    mesh.sheet("steel", grid, SOIL * 0.62, both=True)  # the wet that took the last one
    limb(mesh, "cloth", [((1.3, -1.7, 0.02), 0.1), ((1.32, -1.72, 0.2), 0.105), ((1.36, -1.72, 0.34), 0.11)], RUST * 0.75, 10)

    for index in range(4):
        mesh.beam((-0.9 + 0.02 * index, -2.35 + 0.29 * index, 0.05), (3.1 - 0.1 * index, -2.5 + 0.3 * index + 0.05 * math.sin(index * 2.0), 0.08), 0.25, 0.05, mesh.tone(GREY * 1.05, 0.1))

    pole(mesh, [(-2.9, -1.3, -0.3), (-2.85, -1.3, 1.55)], 0.05, mesh.tone(OAK), 7)
    mesh.block("wood", (-2.85, -1.37, 1.35), (0.95, 0.05, 0.42), mesh.tone(PALE), 0.015, [(0.99, 0.0, 0.08), (0.0, 1.0, 0.0), (-0.08, 0.0, 0.99)])
    mesh.solid_box((-2.95, -1.4, 0.0), (-2.75, -1.2, 1.5))
    weeds(mesh, [(-3.3, 0.5), (-1.2, 0.5), (0.6, 0.6), (2.6, 0.6), (-0.4, -1.5), (2.9, -1.3)], 15, 0.46)

    return {}


def bread_oven(mesh: Mesh) -> dict:
    """The oven of the houses outside the wall: everybody's dough, everybody's wood, one woman's word."""
    mesh.lathe("stone", (0.0, 0.7, 0.0), [(1.5, -0.2), (1.46, 0.75), (1.52, 0.8), (1.5, 0.92), (0.0, 0.93)], 25 if mesh.detail else 11, ROCK[1])
    dome = [(1.32 * math.cos(turn), 1.18 * math.sin(turn)) for turn in np.linspace(0.0, math.pi * 0.5, 11 if mesh.detail else 5)]
    mesh.lathe("plaster", (0.0, 0.7, 0.92), dome, 27 if mesh.detail else 11, LIME)

    for index in range(9 if mesh.detail else 5):  # the arch of the mouth
        turn = math.pi * (index + 0.5) / (9 if mesh.detail else 5)
        around = np.array([-math.sin(turn), 0.0, math.cos(turn)])
        out = np.array([math.cos(turn), 0.0, math.sin(turn)])
        mesh.block("stone", np.array([0.0, -0.62, 1.0]) + out * 0.5, (0.18, 0.3, 0.2), mesh.tone(CLAY, 0.08), 0.02, [around, (0, 1, 0), np.cross(around, (0, 1, 0))])

    mesh.sheet("ember", np.array([[(reach * math.cos(turn), -0.5, 1.0 + reach * math.sin(turn)) for turn in np.linspace(0.0, math.pi, 11)] for reach in (0.001, 0.4)]), srgb("FF7A2E"), both=True)
    mesh.block("stone", (0.0, -0.95, 0.9), (1.3, 0.5, 0.1), mesh.tone(ROCK[2]), 0.02)
    mesh.block("plaster", (0.0, 0.05, 2.15), (0.5, 0.5, 1.1), LIME * 0.96, 0.04)
    mesh.block("stone", (0.0, 0.05, 2.72), (0.62, 0.62, 0.1), mesh.tone(CLAY), 0.02)
    mesh.solid([(1.5 * math.cos(turn), 0.7 + 1.5 * math.sin(turn), z) for turn in circle(13)[:-1] for z in (0.0, 0.95)] + [(0.7 * math.cos(turn), 0.7 + 0.7 * math.sin(turn), 2.05) for turn in circle(9)[:-1]])

    for index in range(6 if mesh.detail else 2):  # split wood in the arch under it
        mesh.tube("wood", [(-0.3 + 0.13 * index, -0.95, 0.08 + 0.1 * (index % 2)), (-0.28 + 0.13 * index, -0.45, 0.08 + 0.1 * (index % 2))], 0.055, mesh.tone(CUT, 0.1), 6)

    mesh.place(2.9, -0.1, 0.0, -14.0)  # the table and what came out

    for x in (-0.95, 0.95):
        for y in (-0.35, 0.35):
            mesh.beam((x, y, 0.0), (x * 0.95, y * 0.9, 0.8), 0.09, 0.09, mesh.tone(OAK), (1, 0, 0))

    for board in range(4):
        mesh.block("wood", (0.0, -0.36 + 0.24 * board, 0.84), (2.25, 0.23, 0.06), mesh.tone(PALE, 0.07), 0.012)

    for index in range(11 if mesh.detail else 4):
        x, y = -0.92 + 0.19 * index, 0.22 * math.sin(index * 2.2)
        limb(mesh, "ware", [((x, y - 0.12, 0.92), 0.05), ((x, y, 0.935), 0.085), ((x, y + 0.12, 0.92), 0.05)], mesh.tone((srgb("C98B45"), srgb("B8742F"), srgb("D9A25C"))[index % 3], 0.06), 9)

    cloth(mesh, (0.1, -0.5, 0.88), 1.5, 0.34, CREAM, phase=0.5)
    mesh.solid_box((-1.1, -0.5, 0.0), (1.1, 0.5, 0.9))
    mesh.place(0.0, 0.0, 0.0)

    for x, y in ((-3.3, -0.4), (-3.3, 1.6), (-1.75, 1.75)):  # the queue has a roof
        pole(mesh, [(x, y, -0.3), (x, y, 2.45 + 0.1 * y)], 0.065, mesh.tone(OAK), 7)

    pole(mesh, [(-1.85, -0.5, -0.3), (-1.85, -0.5, 2.4)], 0.065, mesh.tone(OAK), 7)
    grid = np.array([[(x, y, 2.4 + 0.12 * y - 0.13 * math.sin((x + 3.4) / 1.65 * math.pi) * math.sin((y + 0.6) / 2.4 * math.pi)) for y in np.linspace(-0.7, 1.95, 9)] for x in np.linspace(-3.5, -1.65, 13)])
    mesh.sheet("cloth", grid, np.array([[WINE if (index // 2) % 2 else CREAM for _ in range(9)] for index in range(13)]).reshape(-1, 3), both=True)
    mesh.block("wood", (-2.6, 1.2, 0.45), (1.5, 0.36, 0.07), mesh.tone(PALE), 0.014)

    for x in (-3.2, -2.0):
        mesh.block("wood", (x, 1.2, 0.21), (0.08, 0.3, 0.42), mesh.tone(OAK), 0.012)

    mesh.solid_box((-3.35, 1.0, 0.0), (-1.85, 1.4, 0.48))
    mesh.tube("wood", [(-1.35, -0.7, 0.0), (-1.2, -0.45, 1.9)], 0.022, PALE, 6)
    mesh.block("wood", (-1.18, -0.42, 2.05), (0.4, 0.3, 0.025), mesh.tone(PALE), 0.008, [unit(np.array([0.1, 0.15, 1.0])), (1, 0, 0), unit(np.array([0.0, 1.0, -0.15]))])
    sack(mesh, (2.0, 1.5, 0.36), (0.6, 0.5, 0.72), CREAM * 0.92)
    sack(mesh, (2.65, 1.45, 0.33), (0.55, 0.5, 0.66), CREAM * 0.86)
    weeds(mesh, [(-1.6, 1.5), (1.6, 1.7), (-3.5, 1.9), (3.9, 0.5)], 12)

    return {"smoke": [(0.0, 0.05, 2.95)], "lamps": [(0.0, -0.95, 1.2)]}


def old_ram(mesh: Mesh) -> dict:
    """They brought it up to the wall of the castle and the order never came. Flowers did."""
    for x in (-2.3, -0.75, 0.8, 2.35):
        for side in (-1.0, 1.0):
            mesh.beam((x, side * 1.35, 0.55), (x, side * 0.95, 2.35), 0.17, 0.17, mesh.tone(OAK * 0.92), (1, 0, 0))
            mesh.beam((x, side * 0.95, 2.3), (x, 0.0, 3.05), 0.15, 0.15, mesh.tone(OAK * 0.92), (1, 0, 0))

        mesh.beam((x, -1.45, 0.55), (x, 1.45, 0.55), 0.18, 0.2, mesh.tone(OAK * 0.9))

    for side in (-1.0, 1.0):
        mesh.beam((-3.0, side * 1.35, 0.55), (3.0, side * 1.35, 0.55), 0.2, 0.22, mesh.tone(OAK * 0.88))
        mesh.beam((-2.7, side * 0.95, 2.35), (2.7, side * 0.95, 2.35), 0.16, 0.16, mesh.tone(OAK * 0.88))

        for x, sunk in ((-2.1, 0.0), (2.1, -0.16 if side > 0 else 0.0)):
            wheel(mesh, (x, side * 1.62, 0.52 + sunk), 0.56, OAK)

        for row in range(4 if mesh.detail else 1):  # hides and shields nailed on for a roof
            for column in range(7 if mesh.detail else 1):
                if (row * 5 + column * 3 + int(side)) % 9 == 4:
                    continue

                share = (row + 0.5) / (4 if mesh.detail else 1)
                spot = np.array([-2.55 + 0.85 * column if mesh.detail else 0.0, side * (0.08 + 1.35 * share), 3.16 - 1.02 * share + 0.02 * (column % 2)])
                slope = unit(np.array([0.0, side * 1.35, -1.02]))
                mesh.block("cloth" if (row + column) % 3 else "wood", spot, (0.92 if mesh.detail else 5.8, 0.5 if mesh.detail else 1.7, 0.05), mesh.tone((RUST * 0.75, TIMBER * 1.1, SOLDIER * 0.95, BARK * 1.3)[(row + column * 2) % 4], 0.1), 0.02, [(1, 0, 0), slope, np.cross((1, 0, 0), slope)])

    mesh.beam((-2.9, 0.0, 3.08), (2.9, 0.0, 3.08), 0.16, 0.16, mesh.tone(OAK))
    trunk = [((-3.4, 0.0, 1.42), 0.3), ((-1.0, 0.0, 1.38), 0.34), ((1.5, 0.0, 1.32), 0.35), ((3.5, 0.0, 1.25), 0.33)]
    limb(mesh, "wood", trunk, BARK * 1.35, 13, 0.5)
    limb(mesh, "iron", [((3.4, 0.0, 1.25), 0.38), ((3.8, 0.0, 1.25), 0.4), ((4.1, 0.0, 1.22), 0.3), ((4.35, 0.0, 1.16), 0.13)], IRON * 1.1, 13)  # a boar of iron

    for side in (-1.0, 1.0):
        limb(mesh, "iron", [((4.05, side * 0.2, 1.08), 0.06), ((4.4, side * 0.34, 1.2), 0.05), ((4.5, side * 0.33, 1.45), 0.015)], STEEL, 7)
        limb(mesh, "iron", [((3.65, side * 0.24, 1.6), 0.09), ((3.55, side * 0.32, 1.78), 0.07), ((3.5, side * 0.35, 1.9), 0.02)], IRON, 7)
        mesh.block("ember", (4.02, side * 0.27, 1.38), (0.06, 0.05, 0.05), RUST * 0.6, 0.01)

    for x in (-1.9, 0.1, 2.1):
        for side in (-1.0, 1.0):
            mesh.tube("iron", [(x, side * 0.08, 3.0), (x, side * 0.33, 1.9), (x, side * 0.34, 1.4), (x, 0.0, 1.0)], 0.028, RUST, 5)

    mesh.solid_box((-3.1, -1.7, 0.0), (3.1, 1.7, 1.75))
    mesh.solid([(x, y, z) for x in (-2.8, 2.8) for y, z in ((-1.4, 2.0), (1.4, 2.0), (0.0, 3.2))])
    mesh.solid_box((3.0, -0.4, 0.8), (4.4, 0.4, 1.65))

    for index in range(26 if mesh.detail else 8):  # what grew in it since
        turn = index * 2.4
        x, y = 2.8 * math.cos(turn), 1.55 * math.sin(turn * 1.3)
        mesh.leaves((x, y, 0.25), (0.3, 0.3, 0.32), 13, LEAVES, 0.13, 1.0)
        mesh.leaves((x + 0.1, y - 0.1, 0.62), (0.2, 0.2, 0.08), 8, [PETALS[index % 4]], 0.08, 0.1)

    for x in (-2.2, 0.5, 1.7):
        mesh.leaves((x, 0.35, 3.1), (0.5, 0.35, 0.16), 40, LEAVES, 0.12)

    mesh.lathe("straw", (-0.6, 0.0, 1.7), [(0.0, 0.0), (0.2, 0.02), (0.24, 0.12), (0.17, 0.09), (0.0, 0.05)], 13, OLD_THATCH)  # a nest on the log

    for index in range(3):
        mesh.lathe("ware", (-0.66 + 0.07 * index, 0.05 * math.sin(index * 3.0), 1.76), [(0.0, 0.0), (0.032, 0.03), (0.0, 0.075)], 7, srgb("9CC4C0"))

    boulder(mesh, (-3.6, -2.2, 0.1), (0.9, 0.7, 0.75), mesh.tone(ROCK[0]), 0.5, 4)
    mesh.solid_box((-4.0, -2.5, 0.0), (-3.2, -1.9, 0.45))

    return {}


PIECES = {name: piece for name, piece in globals().items() if name in ("lamp_wall", "cart_scale", "quintain", "lost_millstone", "chain_harp", "sky_ladder", "sword_row", "boat_house", "semaphore", "boot_fence", "bread_oven", "old_ram")}
