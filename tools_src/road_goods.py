"""What the people of the roads carry, sit on and lose (floor 1, features/road): pack saddle, backpacks, staffs, the camp,
the merchant's wagon whole and burnt, the bandits' toll and the splinter of the chain. Drawn with haven_mesh, like the
towns. Axes: x east, y north, z up; front toward -y (Godot's +z). Sizes and colours are Claude's, the owner chose none."""

import math

import numpy as np

from haven_mesh import Mesh, noise, smooth_step, srgb, unit

UP = np.array([0.0, 0.0, 1.0])
TIMBER, PALE, OLD = srgb("7A5638"), srgb("A97B4E"), srgb("5E4632")
CHAR, ASH = srgb("1C1815"), srgb("6E6862")
ROPE, IRON = srgb("CDB07A"), srgb("4B4A52")
CANVAS, PATCH = srgb("E6D6B0"), srgb("C98F4E")
WINE, OCHRE, TEAL, LEATHER = srgb("7E2F3E"), srgb("D9A441"), srgb("3F7F82"), srgb("7B4A2C")
BLUE, MOSS = srgb("4C6E9A"), srgb("6B7F45")
FLAME = srgb("FFC46B")


def sack(mesh: Mesh, center, size, color, tied: bool = True, sag: float = 0.0) -> None:
    """A full sack: a lumpy bag with creases, gathered at the neck."""
    center, size = np.asarray(center, dtype=float), np.asarray(size, dtype=float) * 0.5
    phase = mesh.random.uniform(0, 6)
    rows = []

    for step in np.linspace(0.0, 1.0, 9):
        swell = math.sin(math.pi * (0.1 + 0.8 * step)) ** 0.55 * (1.0 + sag * (0.5 - step))
        height = (step * 2.0 - 1.0) * size[2]
        rows.append([center + (math.cos(turn) * size[0] * swell * (1.0 + 0.05 * math.sin(turn * 5 + phase + step * 3)), math.sin(turn) * size[1] * swell * (1.0 + 0.06 * math.cos(turn * 4 - phase)), height) for turn in np.linspace(0, math.tau, 15)])

    mesh.sheet("cloth", np.array(rows), color)
    foot = np.array(rows[0])
    mesh.polygon("cloth", foot[:-1][::-1], color * 0.8)

    if tied:
        top = center + UP * size[2]
        mesh.lathe("cloth", top - UP * 0.02, [(size[0] * 0.55, 0.0), (0.035, 0.05), (0.07, 0.12), (0.03, 0.13)], 9, color * 0.92)
        mesh.lathe("cloth", top + UP * 0.03, [(0.045, -0.015), (0.055, 0.0), (0.045, 0.015)], 8, ROPE)
    else:
        mesh.polygon("cloth", np.array(rows[-1])[:-1], color * 0.8)


def roll(mesh: Mesh, center, along, radius: float, color, straps=LEATHER) -> None:
    """A blanket rolled up: the spiral shows at both ends and two straps hold it."""
    center, along = np.asarray(center, dtype=float), np.asarray(along, dtype=float)
    side = unit(np.cross(along, UP) if abs(unit(along)[2]) < 0.9 else np.array([1.0, 0.0, 0.0]))
    other = unit(np.cross(side, along))
    ring = lambda share, grown, turns=17: [center + along * share + (side * math.cos(turn) + other * math.sin(turn)) * radius * grown * (1.0 + 0.03 * math.sin(turn * 3 + share * 9)) for turn in np.linspace(0, math.tau, turns)]  # noqa: E731
    mesh.sheet("cloth", np.array([ring(share, grown) for share, grown in ((-0.5, 0.9), (-0.47, 1.0), (-0.2, 0.97), (0.2, 0.97), (0.47, 1.0), (0.5, 0.9))]), color, both=True)

    for end in (-0.5, 0.5):
        spiral = [center + along * (end * 1.01) + (side * math.cos(turn) + other * math.sin(turn)) * radius * 0.9 * turn / 18.0 for turn in np.linspace(1.0, 18.0, 40)]
        mesh.tube("cloth", spiral, radius * 0.11, color * 0.82, 4)
        mesh.polygon("cloth", ring(end * 0.985, 0.9)[:-1][:: 1 if end > 0 else -1], color * 0.6)

    for share in (-0.26, 0.26):
        mesh.sheet("cloth", np.array([[point + along * wide for point in ring(share, 1.06)] for wide in (-0.022, 0.022)]) if np.linalg.norm(along) < 1.01 else np.array([[point + unit(along) * wide for point in ring(share, 1.06)] for wide in (-0.022, 0.022)]), straps, both=True)


def crate(mesh: Mesh, center, size, turn: float = 0.0, color=PALE) -> None:
    """Slatted box with battens, seen inside through the gaps."""
    center, size = np.asarray(center, dtype=float), np.asarray(size, dtype=float)
    frame = mesh.frame.copy()
    angle = math.radians(turn)
    local = np.eye(4)
    local[:2, :2] = [[math.cos(angle), -math.sin(angle)], [math.sin(angle), math.cos(angle)]]
    local[:3, 3] = center
    mesh.frame = frame @ local
    wide, deep, high = size

    mesh.block("wood", (0, 0, 0.02), (wide * 0.96, deep * 0.96, 0.03), color * 0.6, 0.004)

    for row in range(3):
        z = high * (0.17 + 0.33 * row)

        for side in (-1, 1):
            mesh.block("wood", (0, side * deep * 0.5, z), (wide, 0.022, high * 0.28), mesh.tone(color), 0.006)
            mesh.block("wood", (side * wide * 0.5, 0, z), (deep, 0.022, high * 0.28), mesh.tone(color), 0.006, axes=[(0, 1, 0), (-1, 0, 0), (0, 0, 1)])

    for x in (-1, 1):
        for y in (-1, 1):
            mesh.block("wood", (x * wide * 0.47, y * deep * 0.53, high * 0.5), (high, 0.05, 0.03), mesh.tone(color * 0.8), 0.006, axes=[(0, 0, 1), (1, 0, 0), (0, 1, 0)])

    mesh.frame = frame


def barrel(mesh: Mesh, center, radius: float, high: float, color=TIMBER) -> None:
    center = np.asarray(center, dtype=float)
    profile = [(radius * 0.8, 0.0), (radius * 0.95, high * 0.25), (radius, high * 0.5), (radius * 0.95, high * 0.75), (radius * 0.8, high)]

    for stave in range(14):
        turns = np.linspace(math.tau * stave / 14, math.tau * (stave + 0.93) / 14, 3)
        mesh.sheet("wood", np.array([[center + (math.cos(turn) * wide, math.sin(turn) * wide, z) for turn in turns] for wide, z in profile]), mesh.tone(color, 0.18))

    mesh.lathe("wood", center, [(0.001, high * 0.94), (radius * 0.8, high * 0.94)], 14, color * 0.8)

    for z in (0.12, 0.36, 0.64, 0.88):
        wide = radius * (0.8 + 0.2 * math.sin(math.pi * z)) * 1.025
        mesh.lathe("iron", center + UP * high * z, [(wide, -0.022), (wide + 0.006, 0.0), (wide, 0.022)], 16, IRON)


def lantern(mesh: Mesh, top, big: float = 1.0) -> None:
    """A tin lantern hanging from `top`: glass that the night lights, a hat with a ring."""
    top = np.asarray(top, dtype=float)
    grown = lambda profile: [(wide * big, high * big) for wide, high in profile]  # noqa: E731
    mesh.tube("iron", [top, top - UP * 0.07 * big], 0.008, IRON, 4)
    mesh.lathe("iron", top - UP * 0.17 * big, grown([(0.095, 0.0), (0.05, 0.055), (0.03, 0.09), (0.012, 0.1)]), 8, IRON, smooth=False)
    mesh.lathe("lantern", top - UP * 0.36 * big, grown([(0.05, 0.0), (0.066, 0.05), (0.066, 0.14), (0.052, 0.19)]), 8, FLAME)
    mesh.lathe("iron", top - UP * 0.4 * big, grown([(0.001, 0.0), (0.075, 0.0), (0.075, 0.03), (0.05, 0.045)]), 8, IRON, smooth=False)

    for turn in np.linspace(0, math.tau, 4, endpoint=False):
        out = np.array([math.cos(turn), math.sin(turn), 0.0]) * 0.074 * big
        mesh.tube("iron", [top + out - UP * 0.37 * big, top + out * 1.05 - UP * 0.26 * big, top + out - UP * 0.17 * big], 0.006 * big, IRON, 4)


# the rope that hugs the load of the mule, seen from behind
LASHING = [(0.36, 0.72), (0.74, 0.84), (0.77, 1.1), (0.66, 1.36), (0.38, 1.54), (0.0, 1.7), (-0.36, 1.57), (-0.66, 1.47), (-0.76, 1.05), (-0.755, 0.62), (-0.4, 0.58)]


def saddle(mesh: Mesh) -> None:
    """The load of a pack mule, in the space of the horse model: blanket, wooden forks, a crate and sacks a side, a roll on
    top and the cooking pot that swings behind."""
    drape = np.array([[(0.37 * math.sin(turn) * 1.04, y, 0.95 + 0.38 * math.cos(turn) + 0.012 * math.sin(y * 30)) for turn in np.linspace(-1.9, 1.9, 15)] for y in np.linspace(-0.42, 0.4, 7)])
    tones = np.repeat(np.array([WINE, WINE, OCHRE, WINE, OCHRE, WINE, WINE]), 15, axis=0)
    mesh.sheet("cloth", drape, tones, both=True)

    for y in (-0.24, 0.24):
        for side in (-1, 1):
            mesh.beam((side * 0.3, y, 1.05), (-side * 0.07, y, 1.5), 0.05, 0.045, mesh.tone(TIMBER), up=(0, 1, 0), bevel=0.01)

    for side in (-1, 1):
        mesh.beam((side * 0.31, -0.36, 1.1), (side * 0.31, 0.36, 1.1), 0.035, 0.09, mesh.tone(TIMBER), bevel=0.01)

    crate(mesh, (-0.56, -0.02, 0.8), (0.36, 0.62, 0.4))
    sack(mesh, (-0.55, -0.12, 1.3), (0.34, 0.36, 0.34), srgb("CDB78A"))
    sack(mesh, (-0.53, 0.2, 1.27), (0.3, 0.28, 0.28), srgb("B99B66"))
    sack(mesh, (0.55, -0.17, 1.0), (0.38, 0.34, 0.6), srgb("D8C59A"), sag=0.3)
    sack(mesh, (0.55, 0.2, 0.98), (0.36, 0.34, 0.54), srgb("BFA673"), sag=0.3)
    roll(mesh, (0.0, -0.02, 1.55), (0.0, 0.92, 0.0), 0.13, TEAL)
    roll(mesh, (0.24, 0.02, 1.43), (0.0, 0.8, 0.0), 0.1, OCHRE)
    roll(mesh, (-0.24, -0.02, 1.45), (0.0, 0.84, 0.0), 0.1, CANVAS)

    for y in (-0.3, 0.05, 0.32):
        mesh.tube("cloth", [(x, y + 0.03 * math.sin(3 * x), z) for x, z in LASHING], 0.013, ROPE, 5)

    mesh.tube("cloth", [(0.36, 0.0, 0.95), (0.27, 0.0, 0.7), (0.0, 0.0, 0.6), (-0.27, 0.0, 0.7), (-0.36, 0.0, 0.95)], 0.022, LEATHER, 5)
    mesh.lathe("iron", (0.3, 0.52, 0.94), [(0.001, 0.0), (0.09, 0.01), (0.13, 0.08), (0.125, 0.17), (0.135, 0.18)], 12, CHAR)
    mesh.tube("iron", [(0.17, 0.52, 1.11), (0.2, 0.52, 1.23), (0.3, 0.5, 1.27), (0.4, 0.52, 1.23), (0.43, 0.52, 1.11)], 0.009, IRON, 4)
    lantern(mesh, (-0.34, 0.5, 1.36))
    mesh.beam((-0.34, 0.24, 1.38), (-0.34, 0.54, 1.38), 0.025, 0.025, OLD, bevel=0.005)


def mule_ears(mesh: Mesh) -> None:
    """Long ears and a stiff mane, what makes a mule of the horse; origin between the horse's own ears."""
    for side in (-1, 1):
        rows = []

        for step in np.linspace(0.0, 1.0, 7):
            wide = 0.052 * math.sin(math.pi * (0.22 + 0.74 * step)) ** 0.8
            spot = np.array([side * (0.055 + 0.085 * step), 0.03 * step * step, 0.26 * step])
            rows.append([spot + (math.cos(turn) * wide, -math.sin(turn) * wide * 0.55, 0.0) for turn in np.linspace(-0.6, math.pi + 0.6, 7)])

        mesh.sheet("cloth", np.array(rows), srgb("6E5F52"), both=True)


def _pack_frame(mesh: Mesh, high: float) -> None:
    """Origin at the shoulder blades, the back of the wearer toward -y."""
    for side in (-1, 1):
        mesh.beam((side * 0.13, 0.05, -high * 0.62), (side * 0.12, 0.04, high * 0.5), 0.03, 0.025, mesh.tone(PALE), bevel=0.006)
        mesh.tube("cloth", [(side * 0.12, 0.03, 0.12), (side * 0.13, -0.09, 0.17), (side * 0.15, -0.23, 0.08), (side * 0.17, -0.2, -0.1), (side * 0.14, 0.02, -0.24)], 0.017, LEATHER, 5)

    for z in (-0.5, 0.0, 0.42):
        mesh.beam((-0.15, 0.06, high * z), (0.15, 0.06, high * z), 0.025, 0.025, mesh.tone(PALE), bevel=0.006)


def backpack(mesh: Mesh) -> None:
    """The peddler's: a tall frame with drawers, a roll on top, a pan and a little flag."""
    _pack_frame(mesh, 0.7)
    mesh.block("wood", (0, 0.2, -0.02), (0.36, 0.24, 0.56), mesh.tone(TIMBER), 0.015)

    for row in range(3):
        mesh.block("wood", (0, 0.325, -0.2 + 0.18 * row), (0.3, 0.02, 0.145), mesh.tone(PALE), 0.012)
        mesh.lathe("iron", (0, 0.345, -0.2 + 0.18 * row), [(0.001, -0.018), (0.018, 0.0), (0.001, 0.018)], 6, OCHRE)

    roll(mesh, (0, 0.18, 0.36), (0.52, 0, 0), 0.1, WINE)
    mesh.tube("wood", [(0.17, 0.12, 0.2), (0.18, 0.13, 0.95)], 0.012, PALE, 5)
    mesh.sheet("cloth", np.array([[(0.18 + 0.0 * u, 0.14 + 0.34 * u, 0.93 - 0.2 * v + 0.07 * u * (1 - 2 * v) + 0.02 * math.sin(u * 7)) for u in np.linspace(0, 1, 6)] for v in np.linspace(0, 1, 4)]), OCHRE, both=True)
    mesh.lathe("iron", (-0.2, 0.22, -0.12), [(0.001, -0.02), (0.11, -0.01), (0.13, 0.03)], 12, CHAR, squash=0.35)
    lantern(mesh, (-0.21, 0.3, 0.18))


def bundle(mesh: Mesh) -> None:
    """The pilgrim's: a soft sack on two straps, a roll under it, a cup and herbs."""
    _pack_frame(mesh, 0.5)
    sack(mesh, (0, 0.2, 0.02), (0.38, 0.3, 0.46), MOSS, sag=0.35)
    roll(mesh, (0, 0.19, -0.3), (0.5, 0, 0), 0.085, CANVAS)
    mesh.lathe("wood", (0.17, 0.32, -0.08), [(0.03, 0.0), (0.042, 0.07), (0.036, 0.07), (0.024, 0.01)], 8, PALE)
    mesh.leaves((-0.15, 0.31, 0.02), (0.05, 0.05, 0.11), 26, [srgb("8FA653"), srgb("B7A2C9")], 0.07, 0.8)


def staff(mesh: Mesh) -> None:
    """Origin where the hand holds it, 1.15 m over the ground."""
    path = [(0.012 * math.sin(step * 5.0), 0.01 * math.cos(step * 7.0), z) for step, z in enumerate(np.linspace(-1.13, 0.5, 9))]
    mesh.tube("wood", path, 0.021, TIMBER, 7)
    mesh.tube("wood", [(0.0, 0.0, 0.5), (0.02, 0.0, 0.58), (0.075, 0.0, 0.62), (0.11, 0.0, 0.57)], 0.02, TIMBER, 6)
    mesh.lathe("iron", (path[0][0], path[0][1], -1.15), [(0.012, 0.0), (0.026, 0.05), (0.024, 0.1)], 7, IRON)

    for z in (0.1, 0.02, -0.06):
        mesh.lathe("cloth", (0.0, 0.0, z), [(0.024, -0.03), (0.029, 0.0), (0.024, 0.03)], 7, LEATHER)


def lantern_pole(mesh: Mesh) -> None:
    """The crowd's: a light pole with a crook, a tin lantern and two ribbons. Origin at the hand, held upright."""
    path = [(0, 0, -0.75), (0, 0, 0.75), (0, -0.04, 0.95), (0, -0.16, 1.06), (0, -0.3, 1.03)]
    mesh.tube("wood", path, 0.016, PALE, 6)
    lantern(mesh, (0, -0.3, 1.02), 1.8)

    for color, out in ((WINE, 0.03), (OCHRE, -0.03)):
        mesh.sheet("cloth", np.array([[(out + 0.025 * u, 0.02 + 0.05 * math.sin(v * 6 + out * 40), 0.88 - 0.42 * v) for u in (0.0, 1.0)] for v in np.linspace(0, 1, 7)]), color, both=True)


def paper_lantern(mesh: Mesh) -> None:
    """A ribbed paper globe on a short stick, for the children and the old; origin at the hand."""
    mesh.tube("wood", [(0, 0.1, -0.05), (0, -0.28, 0.12), (0, -0.42, 0.14)], 0.011, PALE, 5)
    mesh.tube("cloth", [(0, -0.42, 0.14), (0, -0.42, 0.06)], 0.005, ROPE, 4)
    mesh.lathe("lantern", (0, -0.42, -0.2), [(0.05, 0.0), (0.105, 0.045), (0.125, 0.12), (0.105, 0.195), (0.05, 0.24)], 12, srgb("FF9A4D"))

    for z in (0.02, 0.07, 0.12, 0.17, 0.22):
        wide = 0.127 * math.sin(math.pi * (0.13 + 0.74 * z / 0.24)) ** 0.75
        mesh.lathe("wood", (0, -0.42, -0.2 + z), [(wide, -0.004), (wide + 0.004, 0.0), (wide, 0.004)], 12, WINE)


def log_seat(mesh: Mesh) -> None:
    """Half a trunk to sit on, top at 0.44 m, along x."""
    turns, along = np.linspace(0, math.tau, 41), np.linspace(-0.85, 0.85, 15)
    furrow = np.array([[abs(math.sin(turn * 10 + 0.9 * math.sin(x * 4 + turn))) for turn in turns] for x in along])
    wide = 1 + 0.05 * np.sin(turns * 3 + 1)[None, :] + 0.05 * np.sin(along * 3)[:, None] + 0.12 * (furrow - 0.6)
    grid = np.stack([np.repeat(along[:, None], 41, 1), 0.21 * np.cos(turns) * wide, 0.23 + 0.225 * np.sin(turns) * wide], axis=2)
    worn = smooth_step(0.405, 0.43, grid[:, :, 2].reshape(-1))[:, None]
    grid[:, :, 2] = np.minimum(grid[:, :, 2], 0.44)
    bark = OLD * (0.45 + 0.75 * furrow.reshape(-1))[:, None]
    bark = bark + (MOSS - bark) * (smooth_step(0.5, 0.72, noise(grid.reshape(-1, 3), 3.0, 4)) * 0.75)[:, None]
    mesh.sheet("wood", grid, bark + (PALE * 0.85 - bark) * worn, both=True)

    for end, x in ((0, -0.85), (-1, 0.85)):
        middle = np.array([x + 0.012 * math.copysign(1, x), 0.0, 0.225])
        shares = (0.02, 0.18, 0.22, 0.42, 0.46, 0.66, 0.7, 0.88, 0.92, 1.0)
        rings = np.array([middle + (grid[end] - middle) * share for share in shares])
        tones = np.repeat(np.array([PALE * (0.62 if index % 2 else 1.0) for index in range(9)] + [OLD * 0.6]), 41, axis=0)
        mesh.sheet("wood", rings, tones, both=True)

    for x, lean, long in ((-0.42, 0.5, 0.17), (0.33, 2.5, 0.13), (0.58, 0.15, 0.1)):
        out = np.array([0.25, math.cos(lean), math.sin(lean)])
        root = np.array([x, 0.0, 0.23]) + out * 0.17
        mesh.tube("wood", [root, root + out * (long * 0.6), root + out * long], 0.036, OLD * 0.8, 7)
        mesh.tube("wood", [root + out * (long - 0.01), root + out * long, root + out * (long + 0.006)], 0.031, PALE, 7)


def bedroll(mesh: Mesh) -> None:
    """Laid open for the night, head toward -y: straw mat, blanket with a fold, a sack for a pillow."""
    ripple = lambda x, y: 0.02 * math.sin(x * 9 + y * 4) + 0.015 * math.sin(y * 11)  # noqa: E731
    mesh.sheet("straw", np.array([[(x, y, 0.04 + 0.3 * ripple(x, y)) for x in np.linspace(-0.45, 0.45, 6)] for y in np.linspace(1.0, -1.0, 12)]), srgb("CDAF66"), both=True)
    grid = np.array([[(x * (1.0 + 0.05 * math.sin(y * 5)), y, 0.03 + 0.2 * math.cos(x * 1.55 / 0.5) ** 0.7 * (1.0 if y > -0.4 else 0.7) + ripple(x, y)) for x in np.linspace(-0.49, 0.49, 11)] for y in np.linspace(1.02, -0.45, 14)])
    tones = np.array([TEAL if row % 5 != 2 else OCHRE for row in range(14) for _ in range(11)])
    mesh.sheet("cloth", grid, tones, both=True)
    sack(mesh, (0, -0.78, 0.1), (0.56, 0.3, 0.18), CANVAS, tied=False)


def lean_to(mesh: Mesh) -> None:
    """A patched canvas on two poles, open to the fire (front, -y), roped to pegs, a trunk and a roll inside."""
    ridge, back = 1.75, 1.7

    for side in (-1, 1):
        mesh.tube("wood", [(side * 1.45, -0.35, 0.0), (side * 1.4, -0.3, ridge + 0.12)], 0.035, TIMBER, 7)
        mesh.tube("cloth", [(side * 1.4, -0.3, ridge), (side * 1.75, -1.25, 0.05)], 0.011, ROPE, 4)
        mesh.beam((side * 1.75, -1.25, -0.05), (side * 1.8, -1.32, 0.16), 0.035, 0.035, OLD, bevel=0.006)

    mesh.tube("wood", [(-1.6, -0.3, ridge + 0.03), (0.0, -0.3, ridge), (1.6, -0.3, ridge + 0.03)], 0.03, TIMBER, 7)
    grid = np.array([[(1.42 * (2 * u - 1) * (1 + 0.05 * v), -0.3 + (back + 0.3) * v, ridge * (1 - v) ** 1.0 - 0.13 * math.sin(math.pi * v) * (0.6 + 0.4 * math.sin(u * math.pi)) + 0.03 * math.sin(u * 14) * v + 0.03) for u in np.linspace(0, 1, 15)] for v in np.linspace(0, 1, 11)])
    flat = grid.reshape(-1, 3)
    tones = np.repeat(CANVAS[None], len(flat), axis=0) * (0.86 + 0.14 * noise(flat, 1.6, 2))[:, None]
    stripe = (np.arange(len(flat)) % 15 // 2) % 3 == 1
    tones[stripe] = tones[stripe] * 0.5 + WINE * 0.5
    mesh.sheet("cloth", grid, tones, both=True)

    for u, v, wide in ((0.25, 0.4, 0.34), (0.7, 0.62, 0.28)):
        spot = lambda a, b: np.array([1.42 * (2 * a - 1), -0.3 + (back + 0.3) * b, ridge * (1 - b) - 0.13 * math.sin(math.pi * b) * (0.6 + 0.4 * math.sin(a * math.pi)) + 0.055])  # noqa: E731
        mesh.sheet("cloth", np.array([[spot(u + wide * 0.35 * a, v + wide * 0.4 * b) for a in np.linspace(0, 1, 4)] for b in np.linspace(0, 1, 4)]), PATCH, both=True)

    mesh.block("wood", (0.95, 0.35, 0.2), (0.7, 0.42, 0.4), mesh.tone(TIMBER), 0.03)
    mesh.block("iron", (0.95, 0.135, 0.24), (0.08, 0.02, 0.1), IRON, 0.006)
    roll(mesh, (-0.9, 0.55, 0.13), (0.7, 0.1, 0), 0.12, BLUE)


def cook_fire(mesh: Mesh) -> None:
    """Ring of stones, crossed logs, a tripod with the pot over them. The flame is the game's."""
    for index, turn in enumerate(np.linspace(0, math.tau, 11, endpoint=False)):
        out = np.array([math.cos(turn), math.sin(turn), 0.0])
        size = mesh.random.uniform(0.2, 0.3)
        mesh.block("stone", out * 0.56 + UP * size * 0.28, (size, size * 0.8, size * 0.72), mesh.tone(srgb("8E8A84"), 0.2), 0.07, axes=[out, np.cross(UP, out), UP])

    for turn in (0.3, 1.35, 2.4):
        out = np.array([math.cos(turn), math.sin(turn), 0.0])
        mesh.tube("wood", [out * -0.42 + UP * 0.08, out * 0.05 + UP * 0.17, out * 0.44 + UP * 0.08], 0.05, CHAR, 7)

    mesh.lathe("ember", (0, 0, 0.03), [(0.34, 0.0), (0.22, 0.05), (0.001, 0.08)], 12, srgb("FF7A2A"))
    peak = np.array([0.0, 0.0, 1.5])

    for turn in (0.6, 0.6 + math.tau / 3, 0.6 + 2 * math.tau / 3):
        foot = np.array([math.cos(turn) * 0.78, math.sin(turn) * 0.78, 0.0])
        mesh.tube("wood", [foot, peak + unit(peak - foot) * 0.16], 0.026, TIMBER, 6)

    mesh.tube("iron", [peak, (0, 0, 0.93)], 0.009, IRON, 4)
    mesh.lathe("iron", (0, 0, 0.56), [(0.001, 0.0), (0.12, 0.02), (0.19, 0.12), (0.17, 0.26), (0.19, 0.285)], 14, CHAR)
    mesh.lathe("cloth", (0, 0, 0.56), [(0.001, 0.235), (0.172, 0.235)], 12, srgb("A8662F"))
    mesh.tube("iron", [(-0.18, 0, 0.83), (-0.12, 0, 0.95), (0, 0, 0.99), (0.12, 0, 0.95), (0.18, 0, 0.83)], 0.009, IRON, 4)


def wheel(mesh: Mesh, burnt: bool = False) -> None:
    """Spoked wheel round its own middle, axle along x: felloe, iron tyre, turned hub."""
    radius = 0.62
    wood, iron = (CHAR, ASH) if burnt else (TIMBER, IRON)
    turns = np.linspace(0, math.tau, 25)
    section = [(0.055, -0.13), (0.055, -0.02), (-0.055, -0.02), (-0.055, -0.13), (0.055, -0.13)]
    mesh.sheet("wood", np.array([[(x, math.cos(turn) * (radius + out), math.sin(turn) * (radius + out)) for x, out in section] for turn in turns]), wood, both=True)
    mesh.sheet("iron", np.array([[(x, math.cos(turn) * radius * out, math.sin(turn) * radius * out) for x, out in ((-0.06, 0.965), (-0.06, 1.0), (0.06, 1.0), (0.06, 0.965))] for turn in turns]), iron, both=True)

    for spoke in range(10):
        if burnt and spoke in (2, 3, 7):
            continue

        turn = math.tau * spoke / 10
        out = np.array([0.0, math.cos(turn), math.sin(turn)])
        mesh.beam(out * 0.07, out * 0.51, 0.045, 0.04, mesh.tone(wood if burnt else PALE), (1, 0, 0), bevel=0.008)

    for ring, x in ((0.085, -0.11), (0.115, 0.0), (0.085, 0.11)):
        mesh.sheet("wood", np.array([[(x + wide, math.cos(turn) * ring, math.sin(turn) * ring) for turn in np.linspace(0, math.tau, 11)] for wide in (-0.06, 0.06)]), wood * 0.9, both=True)

    for x in (-0.17, 0.17):
        face = [(x, math.cos(turn) * 0.085, math.sin(turn) * 0.085) for turn in np.linspace(0, math.tau, 10, endpoint=False)]
        mesh.polygon("iron", face if x > 0 else face[::-1], iron)


def _wagon_bed(mesh: Mesh, burnt: bool) -> None:
    """The box of the wagon: floor, sides of boards between posts, seat and shafts. Axles at y 0 (rear) and -1.9."""
    scorched = (CHAR * 1.7, srgb("3B2A20"), srgb("5B4331"), ASH * 0.62, CHAR * 2.6)
    tone = (lambda color: mesh.tone(mesh.random.choice(scorched), 0.25)) if burnt else (lambda color: mesh.tone(color, 0.16))

    for index in range(6):
        if not (burnt and index in (2, 4)):
            mesh.block("wood", (-0.62 + 0.248 * index, -0.95, 0.86), (3.3, 0.235, 0.05), tone(TIMBER), 0.01, axes=[(0, 1, 0), (-1, 0, 0), (0, 0, 1)])

    for side in (-1, 1):
        mesh.beam((side * 0.42, 0.75, 0.76), (side * 0.42, -2.6, 0.76), 0.1, 0.12, tone(OLD), bevel=0.015)

        for y in (0.68, -0.4, -1.5, -2.56):
            mesh.beam((side * 0.76, y, 0.78), (side * 0.86, y, 1.55 - (0.3 * mesh.random.random() if burnt else 0.0)), 0.07, 0.07, tone(OLD), up=(0, 1, 0), bevel=0.012)

        for row in range(3):
            if burnt and (row == 2 or (row == 1 and side > 0)):
                continue

            lean = 0.79 + 0.028 * row
            mesh.block("wood", (side * lean, -0.94, 0.99 + 0.2 * row), (3.3, 0.18, 0.03), tone(PALE if row != 1 else srgb("8C3B3B")), 0.008, axes=[(0, 1, 0), (-side * 0.12, 0, 0.993), unit((side * 0.993, 0, 0.12))])

    for y in (0.72, -2.6):
        for row in range(2):
            mesh.block("wood", (0, y, 0.99 + 0.2 * row), (1.6, 0.18, 0.03), tone(PALE), 0.008, axes=[(1, 0, 0), (0, 0, 1), (0, -1, 0)])

    for y in (0.0, -1.9):
        mesh.beam((-0.95, y, 0.62), (0.95, y, 0.62), 0.09, 0.1, tone(OLD), bevel=0.015)
        mesh.beam((-0.4, y, 0.69), (0.4, y, 0.69), 0.12, 0.08, tone(OLD), bevel=0.015)


def wagon(mesh: Mesh) -> None:
    """The carter's covered wagon: striped canvas on three hoops, a lantern, sacks and barrels to sell."""
    _wagon_bed(mesh, False)
    mesh.block("wood", (0, -2.35, 1.36), (1.55, 0.34, 0.06), mesh.tone(PALE), 0.015)
    mesh.beam((0, -2.55, 0.72), (0, -4.35, 0.8), 0.09, 0.09, mesh.tone(TIMBER), bevel=0.02)

    for side in (-1, 1):
        mesh.beam((side * 0.5, -2.5, 0.72), (side * 0.52, -4.7, 0.98), 0.065, 0.075, mesh.tone(TIMBER), bevel=0.015)

    arch = lambda y, turn, grown=1.0: (0.86 * math.sin(turn) * grown, y, 1.5 + 0.98 * max(0.0, math.cos(turn)) ** 0.8 * grown)  # noqa: E731

    for y in (0.66, -0.55, -1.75):
        mesh.tube("wood", [arch(y, turn) for turn in np.linspace(-1.57, 1.57, 15)], 0.025, OLD, 5)

    grid = np.array([[np.array(arch(y, turn, 1.03 - 0.035 * abs(math.sin(math.pi * (y - 0.66) / 1.2)))) for turn in np.linspace(-1.55, 1.55, 21)] for y in np.linspace(0.78, -1.9, 15)])
    tones = np.array([(WINE if (column // 3) % 2 else CANVAS) * (0.92 + 0.08 * math.sin(row * 1.7)) for row in range(15) for column in range(21)])
    mesh.sheet("cloth", grid, tones, both=True)
    barrel(mesh, (-0.42, 0.3, 0.89), 0.27, 0.72)
    crate(mesh, (0.36, 0.28, 0.89), (0.6, 0.55, 0.44), 5)
    sack(mesh, (0.35, 0.3, 1.52), (0.46, 0.42, 0.36), srgb("CDB78A"))
    sack(mesh, (-0.35, -0.5, 1.13), (0.5, 0.5, 0.48), srgb("D8C59A"))
    sack(mesh, (0.38, -0.62, 1.1), (0.5, 0.52, 0.42), MOSS)
    lantern(mesh, (0.0, -1.98, 2.42))
    mesh.tube("wood", [(0, -1.75, 2.46), (0, -2.02, 2.45)], 0.018, OLD, 5)
    mesh.solid_box((-0.95, -2.7, 0.3), (0.95, 0.8, 2.4))


def wagon_shop(mesh: Mesh) -> None:
    """What the saved carter sets up beside his wagon: a counter on trestles under an awning, his goods on it."""
    for side in (-1, 1):
        for y in (-0.25, 0.25):
            mesh.beam((side * 0.95, y, 0.0), (side * 0.82, 0.0, 0.88), 0.05, 0.05, mesh.tone(OLD), up=(0, 1, 0), bevel=0.01)

        mesh.tube("wood", [(side * 1.25, -0.55, 0.0), (side * 1.22, -0.52, 2.2)], 0.032, TIMBER, 7)
        mesh.tube("wood", [(side * 1.25, 0.75, 0.0), (side * 1.22, 0.75, 2.45)], 0.032, TIMBER, 7)

    for index in range(3):
        mesh.block("wood", (0, -0.24 + 0.24 * index, 0.9), (2.3, 0.23, 0.05), mesh.tone(PALE), 0.012)

    grid = np.array([[(1.36 * (2 * u - 1), 0.8 - 1.55 * v, 2.48 - 0.32 * v - 0.08 * math.sin(math.pi * v) + (0.0 if v < 0.95 else -0.14 - 0.05 * abs(math.sin(u * math.pi * 7)))) for u in np.linspace(0, 1, 29)] for v in (0, 0.2, 0.4, 0.6, 0.8, 0.93, 1.0)])
    tones = np.array([OCHRE if (column // 4) % 2 else CANVAS for _ in range(7) for column in range(29)])
    mesh.sheet("cloth", grid, tones, both=True)
    crate(mesh, (-0.78, 0.02, 0.925), (0.5, 0.42, 0.2), 6)

    for _ in range(16):
        spot = (-0.78 + mesh.random.uniform(-0.18, 0.18), 0.02 + mesh.random.uniform(-0.14, 0.14), 1.09 + mesh.random.uniform(0, 0.05))
        mesh.lathe("cloth", spot, [(0.001, -0.045), (0.04, -0.02), (0.046, 0.01), (0.03, 0.04), (0.001, 0.035)], 8, mesh.tone(srgb("C23B2E"), 0.2, 0.1))

    for index, (x, color) in enumerate(((-0.3, WINE), (-0.14, TEAL), (0.02, OCHRE), (0.17, MOSS))):
        mesh.lathe("glass" if False else "cloth", (x, 0.12, 0.925), [(0.001, 0.0), (0.05, 0.005), (0.06, 0.08), (0.024, 0.13), (0.024, 0.18), (0.032, 0.185)], 9, color)

    roll(mesh, (0.62, 0.12, 1.02), (0.55, 0.05, 0), 0.09, BLUE)
    roll(mesh, (0.62, -0.1, 1.0), (0.5, -0.03, 0), 0.075, WINE)
    lantern(mesh, (-1.22, -0.55, 2.12), 1.3)
    sack(mesh, (1.5, 0.3, 0.33), (0.55, 0.5, 0.62), srgb("CDB78A"))
    barrel(mesh, (-1.62, 0.25, 0.0), 0.28, 0.75)
    mesh.solid_box((-1.2, -0.4, 0.0), (1.2, 0.4, 1.0))


def wagon_spill(mesh: Mesh) -> None:
    """What rolled out of the wagon when it went over: sacks, a split one, a broken crate, apples, a wheel's worth of mud."""
    sack(mesh, (0.4, -0.2, 0.2), (0.75, 0.5, 0.42), srgb("CDB78A"), sag=0.5)
    sack(mesh, (1.4, 0.5, 0.18), (0.6, 0.55, 0.38), srgb("BFA673"), sag=0.4)
    crate(mesh, (-0.7, 0.5, 0.0), (0.6, 0.5, 0.42), 31)

    for turn, spot in ((14, (-1.35, -0.4)), (72, (-1.7, 0.1)), (128, (-1.1, -0.8))):
        angle = math.radians(turn)
        mesh.beam((spot[0], spot[1], 0.03), (spot[0] + math.cos(angle) * 0.6, spot[1] + math.sin(angle) * 0.6, 0.05), 0.14, 0.024, mesh.tone(PALE), bevel=0.005)

    for _ in range(26):
        spot = (-0.9 + mesh.random.gauss(0, 0.75), -0.35 + mesh.random.gauss(0, 0.5), 0.045)
        mesh.lathe("cloth", spot, [(0.001, -0.045), (0.04, -0.02), (0.046, 0.01), (0.03, 0.04), (0.001, 0.035)], 8, mesh.tone(srgb("C23B2E"), 0.2, 0.1))

    pile = np.array([[(1.4 + (0.55 + 0.35 * u) * math.cos(turn) * u * 1.5, 0.05 + 0.5 * math.sin(turn) * u, 0.02 + 0.13 * (1 - u) ** 1.5) for turn in np.linspace(0, math.tau, 13)] for u in np.linspace(0.02, 1, 5)])
    mesh.sheet("straw", pile, srgb("E8D6A0"), both=True)


def wagon_wreck(mesh: Mesh) -> None:
    """The same wagon, ignored: burnt down to its bones, one side on the ground."""
    tilt = np.eye(4)
    angle = 0.17
    tilt[:3, :3] = [[math.cos(angle), 0, math.sin(angle)], [0, 1, 0], [-math.sin(angle), 0, math.cos(angle)]]
    tilt[:3, 3] = (0.1, 0.9, -0.22)
    mesh.frame = tilt
    _wagon_bed(mesh, True)

    for y, share in ((0.66, 1.0), (-0.55, 0.55), (-1.75, 0.8)):
        mesh.tube("wood", [(0.86 * math.sin(turn), y + 0.05 * math.sin(turn * 4), 1.5 + 0.98 * max(0.0, math.cos(turn)) ** 0.8) for turn in np.linspace(-1.57, -1.57 + 3.14 * share, 13)], 0.024, CHAR, 5)

    rag = np.array([[(-0.86 * math.cos(u * 0.9), 0.6 - 0.75 * v + 0.05 * math.sin(u * 6), 1.55 + 0.75 * math.sin(u * 0.9) - 0.15 * v * math.sin(u * 9)) for u in np.linspace(0, 1, 9)] for v in np.linspace(0, 1, 5)])
    flat = rag.reshape(-1, 3)
    mesh.sheet("cloth", rag, CHAR + (CANVAS * 0.5 - CHAR) * smooth_step(0.4, 0.8, noise(flat, 3.0, 6))[:, None], both=True)
    mesh.frame = np.eye(4)
    ground = np.array([[(2.3 * u * math.cos(turn) * (1 + 0.12 * math.sin(turn * 5)), 3.0 * u * math.sin(turn) * (1 + 0.1 * math.cos(turn * 4)), 0.035 * (1 - u) + 0.012 - 0.09 * u ** 6) for turn in np.linspace(0, math.tau, 25)] for u in np.linspace(0.02, 1, 7)])
    flat = ground.reshape(-1, 3)
    mesh.sheet("straw", ground, CHAR * 1.3 + (ASH * 0.7 - CHAR) * smooth_step(0.35, 0.75, noise(flat, 2.2, 9))[:, None] * 0.7, both=True)

    for _ in range(16):
        spot = np.array([mesh.random.gauss(0, 1.0), mesh.random.gauss(0, 1.3), 0.05])
        way = unit([mesh.random.gauss(0, 1), mesh.random.gauss(0, 1), 0.12]) * mesh.random.uniform(0.25, 0.8)
        mesh.beam(spot, spot + way, 0.07, 0.04, mesh.tone(mesh.random.choice((CHAR * 1.8, srgb("4A3527"), ASH * 0.8)), 0.3), bevel=0.008)

    for _ in range(9):
        spot = (mesh.random.gauss(0, 0.6), mesh.random.gauss(-0.4, 0.9), 0.06)
        mesh.block("lantern", spot, (0.12, 0.07, 0.05), srgb("FF7A2E"), 0.012)

    mesh.solid_box((-1.0, -1.9, 0.0), (1.0, 1.6, 1.3))


def toll_posts(mesh: Mesh) -> None:
    """The bandits' bar, still half: two trunks sunk by the road with rags and a horned skull of wood, the pivot on the
    west one (x -3.6), the fork on the east one."""
    for side in (-1, 1):
        x = side * 3.6
        mesh.tube("wood", [(x, 0, -0.4), (x + 0.04 * side, 0.02, 1.2), (x, 0, 2.5)], 0.13, OLD, 9)
        mesh.lathe("cloth", (x, 0, 1.75), [(0.14, -0.06), (0.165, 0.0), (0.14, 0.06)], 9, ROPE)

        for turn in np.linspace(0, math.tau, 5, endpoint=False):
            foot = np.array([x + math.cos(turn) * 0.42, math.sin(turn) * 0.42, 0.0])
            mesh.block("stone", foot + UP * 0.09, (0.36, 0.3, 0.26), mesh.tone(srgb("8E8A84"), 0.2), 0.08, axes=[unit((math.cos(turn), math.sin(turn), 0.2)), (-math.sin(turn), math.cos(turn), 0), unit((-0.2 * math.cos(turn), -0.2 * math.sin(turn), 1))])

        rag = np.array([[(x + side * (0.1 + 0.55 * u), 0.05 * math.sin(u * 7 + v * 3), 2.35 - 0.95 * v * (1 - 0.25 * u) - 0.05 * abs(math.sin(u * 13)) * (v > 0.9)) for u in np.linspace(0, 1, 9)] for v in np.linspace(0, 1, 9)])
        mesh.sheet("cloth", rag, np.array([srgb("8E2B26") if row != 4 else srgb("2A2326") for row in range(9) for _ in range(9)]), both=True)
        mesh.beam((x, 0, 2.38), (x + side * 0.75, 0, 2.38), 0.05, 0.05, OLD, bevel=0.01)

    mesh.beam((3.45, -0.17, 1.0), (3.6, -0.17, 1.28), 0.07, 0.07, OLD, bevel=0.015)
    mesh.beam((3.75, -0.17, 1.0), (3.6, -0.17, 0.78), 0.07, 0.07, OLD, bevel=0.015)

    for side in (-1, 1):  # sharpened stakes close the verge
        for number in range(6):
            x = side * (4.35 + 0.55 * number)
            y = 0.25 * math.sin(number * 2.1)
            mesh.beam((x, y + 0.5, 0.0), (x, y - 0.62, 1.15), 0.09, 0.09, mesh.tone(OLD), up=(1, 0, 0), bevel=0.02)
            mesh.beam((x + 0.2, y - 0.5, 0.0), (x + 0.2, y + 0.55, 1.1), 0.09, 0.09, mesh.tone(OLD), up=(1, 0, 0), bevel=0.02)

        mesh.tube("wood", [(side * 4.1, 0, 0.53), (side * 7.4, 0, 0.55)], 0.06, OLD, 7)
        mesh.solid_box(sorted_low(side * 4.1, side * 7.4, -0.5, 0.5), sorted_high(side * 4.1, side * 7.4, 0.5, 1.1))
        mesh.solid_box((side * 3.6 - 0.2, -0.2, 0.0), (side * 3.6 + 0.2, 0.2, 2.5))


def sorted_low(first, second, y, _high):
    return (min(first, second), y, 0.0)


def sorted_high(first, second, y, high):
    return (max(first, second), y, high)


def toll_arm(mesh: Mesh) -> None:
    """The bar that rises: origin on the pivot, it lies along +x; a net of stones is the counterweight."""
    colors = [srgb("8E2B26"), CANVAS]

    for number in range(9):
        mesh.tube("wood", [(-0.1 + 0.86 * number, 0, 0), (0.76 + 0.86 * number, 0, 0)], 0.062 - 0.0025 * number, colors[number % 2], 8)

    mesh.tube("wood", [(-1.15, 0, 0), (-0.05, 0, 0)], 0.075, OLD, 8)
    sack(mesh, (-1.0, 0, -0.34), (0.44, 0.44, 0.5), srgb("8A7A5C"), sag=0.4)

    for number in range(6):
        x = 1.2 + 1.05 * number
        mesh.sheet("cloth", np.array([[(x + 0.09 * (u - 0.5) * (1 - v), 0.01 * math.sin(v * 9), -0.05 - (0.26 + 0.1 * (number % 2)) * v) for u in (0.0, 0.5, 1.0)] for v in np.linspace(0, 1, 4)]), colors[number % 2] * 0.9, both=True)


def toll_desk(mesh: Mesh) -> None:
    """Where one pays: a door on two barrels, the strongbox, scales, spilled coins and the lantern."""
    barrel(mesh, (-0.62, 0, 0.0), 0.3, 0.78)
    barrel(mesh, (0.62, 0, 0.0), 0.3, 0.78)

    for index in range(4):
        mesh.block("wood", (0, -0.3 + 0.2 * index, 0.82), (1.9, 0.19, 0.05), mesh.tone(srgb("4E6B5B") if index != 2 else TIMBER), 0.01)

    mesh.block("wood", (0.45, 0.05, 0.99), (0.56, 0.36, 0.28), mesh.tone(OLD), 0.02)

    for x in (0.25, 0.65):
        mesh.block("iron", (x, 0.05, 0.99), (0.05, 0.375, 0.295), IRON, 0.008)

    mesh.block("iron", (0.45, -0.14, 1.0), (0.09, 0.03, 0.11), OCHRE, 0.01)
    mesh.tube("iron", [(-0.35, 0.05, 0.85), (-0.35, 0.05, 1.27)], 0.014, OCHRE, 6)
    mesh.tube("iron", [(-0.57, 0.05, 1.22), (-0.35, 0.05, 1.26), (-0.13, 0.05, 1.21)], 0.01, OCHRE, 5)

    for x, z in ((-0.57, 1.02), (-0.13, 1.0)):
        mesh.lathe("iron", (x, 0.05, z), [(0.001, 0.0), (0.06, 0.01), (0.08, 0.035)], 10, OCHRE)

        for turn in (0.0, 2.1, 4.2):
            mesh.tube("iron", [(x + 0.07 * math.cos(turn), 0.05 + 0.07 * math.sin(turn), z + 0.03), (x, 0.05, 1.21)], 0.003, IRON, 3)

    for _ in range(22):
        spot = (mesh.random.uniform(-0.75, 0.1), mesh.random.uniform(-0.3, -0.08), 0.85 + mesh.random.uniform(0, 0.012))
        mesh.lathe("iron", spot, [(0.001, 0.0), (0.02, 0.0), (0.02, 0.006), (0.001, 0.007)], 8, srgb("E8B84A"))

    mesh.tube("wood", [(-0.95, 0.25, 0.0), (-0.95, 0.25, 1.9), (-0.95, -0.05, 1.95)], 0.025, OLD, 6)
    lantern(mesh, (-0.95, -0.04, 1.94))
    mesh.solid_box((-0.95, -0.4, 0.0), (0.95, 0.4, 0.9))


def splinter(mesh: Mesh) -> None:
    """A splinter of the great chain: a man-high fang of forged iron, scaled with rust, its break still white hot.
    Leans out of the ground, origin where it entered."""
    path = [np.array(spot) for spot in ((0.0, 0.1, -0.45), (0.03, 0.03, 0.15), (0.0, -0.08, 0.75), (-0.1, -0.28, 1.25), (-0.28, -0.52, 1.6))]
    sizes = [(0.42, 0.34), (0.46, 0.36), (0.4, 0.3), (0.3, 0.2), (0.1, 0.06)]
    dice = [mesh.random.uniform(-0.09, 0.09) for _ in range(5 * 9)]
    rows = [[spot + (math.cos(turn) * wide * (1 + dice[row * 9 + side % 8]), math.sin(turn) * deep * (1 + dice[row * 9 + (side * 3) % 8]), 0.0) for side, turn in enumerate(np.linspace(0, math.tau, 9))] for row, (spot, (wide, deep)) in enumerate(zip(path, sizes))]
    rows = [row[:-1] + [row[0]] for row in rows]
    steel, rust = srgb("5D6070"), srgb("A5562E")

    for row in range(4):
        for side in range(8):
            corners = [rows[row][side], rows[row][side + 1], rows[row + 1][side + 1], rows[row + 1][side]]
            share = 0.75 * smooth_step(0.4, 0.7, noise(np.array([np.mean(corners, axis=0)]), 2.4, 5))[0]
            mesh.polygon("link", corners, mesh.tone(steel + (rust - steel) * share, 0.16))

    for row in range(4):  # the seams glow: thin blades of light along three edges
        for side in (0, 3, 5):
            low, high = np.array(rows[row][side]), np.array(rows[row + 1][side])
            out = unit((low + high) * 0.5 - (path[row] + path[row + 1]) * 0.5)
            mesh.polygon("ember", [low + out * 0.012 - np.cross(out, UP) * 0.022, low + out * 0.012 + np.cross(out, UP) * 0.022, high + out * 0.012 + np.cross(out, UP) * 0.012, high + out * 0.012 - np.cross(out, UP) * 0.012], srgb("FFB45A"))

    mesh.polygon("ember", rows[4][:-1], srgb("FFE2A8"))
    mesh.solid_box((-0.4, -0.45, 0.0), (0.4, 0.4, 1.4))


def splinter_pit(mesh: Mesh) -> None:
    """The ground it struck: a lip of thrown earth, scorched inside, clods and stones around."""
    profile = ((0.0, -0.32), (0.35, -0.24), (0.8, 0.02), (1.15, 0.3), (1.45, 0.26), (1.95, 0.06), (2.6, -0.06))
    grid = np.array([[(far * math.cos(turn) * (1 + 0.09 * math.sin(turn * 5 + far)), far * math.sin(turn) * (1 + 0.09 * math.cos(turn * 3)), high * (1 + 0.35 * math.sin(turn * 7 + far * 2))) for turn in np.linspace(0, math.tau, 29)] for far, high in profile])
    flat = grid.reshape(-1, 3)
    far = np.linalg.norm(flat[:, :2], axis=1)
    earth = srgb("6A4C32") * (0.8 + 0.4 * noise(flat, 3.0, 3))[:, None]
    mesh.sheet("straw", grid, CHAR + (earth - CHAR) * smooth_step(0.7, 1.35, far)[:, None], flip=False, both=True)

    for _ in range(34):
        turn, away = mesh.random.uniform(0, math.tau), mesh.random.uniform(1.0, 3.4)
        size = mesh.random.uniform(0.08, 0.26) * (1.3 - away * 0.22)
        mesh.block("stone", (math.cos(turn) * away, math.sin(turn) * away, size * 0.3 + (0.2 if away < 1.6 else 0.0)), (size, size * 0.8, size * 0.7), mesh.tone(srgb("6A4C32") if mesh.random.random() < 0.7 else srgb("8E8A84"), 0.2), size * 0.25, axes=[unit((math.cos(turn), math.sin(turn), 0.3)), (-math.sin(turn), math.cos(turn), 0), unit((-0.3 * math.cos(turn), -0.3 * math.sin(turn), 1))])


PIECES = {
    "saddle": saddle,
    "mule_ears": mule_ears,
    "backpack": backpack,
    "bundle": bundle,
    "staff": staff,
    "lantern_pole": lantern_pole,
    "paper_lantern": paper_lantern,
    "log_seat": log_seat,
    "bedroll": bedroll,
    "lean_to": lean_to,
    "cook_fire": cook_fire,
    "wheel": wheel,
    "wheel_burnt": lambda mesh: wheel(mesh, True),
    "wagon": wagon,
    "wagon_shop": wagon_shop,
    "wagon_spill": wagon_spill,
    "wagon_wreck": wagon_wreck,
    "toll_posts": toll_posts,
    "toll_arm": toll_arm,
    "toll_desk": toll_desk,
    "splinter": splinter,
    "splinter_pit": splinter_pit,
}
# no ground under them: no dirt at the foot
HUNG = ("saddle", "mule_ears", "backpack", "bundle", "staff", "lantern_pole", "paper_lantern", "wheel", "wheel_burnt", "toll_arm")
