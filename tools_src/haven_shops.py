"""Shop fronts of Glasshaven's avenues: a wooden counter bay with its wares on two shelves, a striped awning, a hanging
sign and goods on the pavement. The game stands one against the ground floor of a house (world/wilds_haven_plan.gd).

The origin is the middle of the counter: the wall is at y = BACK, the street toward -y, z up."""

import math

import numpy as np

from haven_house import PALE_TIMBER, SHUTTER, UP, Wall
from haven_mesh import Mesh, smooth_step, srgb, unit

BACK = 0.3
PANE = 0.17  # clear of the stone frame of the window behind
LEFT, RIGHT = -1.2, 1.5
MIDDLE, WIDE = (LEFT + RIGHT) * 0.5, RIGHT - LEFT
SILL, HEAD = 0.78, 2.06
UPPER_SHELF = 1.42
SIGN_AT = -1.42
AWNING_TOP, AWNING_DROP, AWNING_REACH = 2.68, 0.44, 1.25
BOARD = 0.2
PLANKS = (0.81, 0.96)  # of the wood sheet: whole boards, clear of the strip of end grain below them
CREAM = srgb("E8DBBE")
IRON = srgb("3A3735")
STEEL = srgb("C9CED4")
GOLD = srgb("D9AE52")
CREST = srgb("5A3823")


def _wood(mesh: Mesh, center, size: tuple, color, bevel: float = 0.015, axes=None) -> None:
    """A piece of joinery: grain along its longest side, wide pieces made of boards side by side."""
    axes = np.eye(3) if axes is None else np.asarray(axes, dtype=float)
    order = sorted(range(3), key=lambda side: -size[side])
    long, wide, thick = (size[side] for side in order)
    turn = axes[order]
    boards = max(1, round(wide / BOARD))
    center = np.asarray(center, dtype=float)

    for number in range(boards):
        middle = center + turn[1] * wide * ((number + 0.5) / boards - 0.5)
        tint = color * mesh.random.uniform(0.92, 1.08) if boards > 1 else color
        mesh.block("wood", middle, (long, wide / boards - (0.004 if boards > 1 else 0.0), thick), tint, bevel, turn, band=PLANKS)


def _bay(mesh: Mesh, paint) -> None:
    """Panelled front on a stone foot, turned posts, shelves, a cornice on brackets, and a leaded pane behind the wares
    that lights up at night like every window."""
    trim = paint * 0.62
    mesh.block("stone", (MIDDLE, 0.0, 0.06), (WIDE + 0.06, 0.62, 0.14), mesh.tone(srgb("BFAE90"), 0.06), 0.025)
    _wood(mesh, (MIDDLE, 0.02, SILL * 0.5 + 0.05), (WIDE, 0.5, SILL - 0.1), mesh.tone(paint, 0.05), 0.015)

    for number in range(4):
        x, across, high = LEFT + WIDE * (number + 0.5) / 4, WIDE / 4 - 0.1, SILL - 0.24
        middle = np.array([x, -0.245, 0.14 + high * 0.5])

        for side in (-1, 1):
            _wood(mesh, middle + (side * (across - 0.05) * 0.5, 0.0, 0.0), (0.05, 0.05, high), mesh.tone(trim, 0.05), 0.012)
            _wood(mesh, middle + (0.0, 0.0, side * (high - 0.05) * 0.5), (across, 0.05, 0.05), mesh.tone(trim, 0.05), 0.012)

        # A raised lozenge in the middle of each panel.
        _wood(mesh, middle + (0.0, 0.008, 0.0), (0.2, 0.04, 0.2), mesh.tone(paint * 1.3, 0.05), 0.02, [unit((1, 0, 1)), (0, 1, 0), unit((-1, 0, 1))])

    _wood(mesh, (MIDDLE, -0.04, SILL + 0.03), (WIDE + 0.12, 0.66, 0.06), mesh.tone(PALE_TIMBER, 0.06), 0.022)
    _wood(mesh, (MIDDLE, -0.02, SILL - 0.025), (WIDE + 0.04, 0.6, 0.045), mesh.tone(trim, 0.05), 0.018)
    _wood(mesh, (MIDDLE, 0.03, UPPER_SHELF), (WIDE - 0.1, 0.26, 0.04), mesh.tone(PALE_TIMBER, 0.06), 0.01)
    mesh.block("glass", (MIDDLE, PANE, (SILL + HEAD) * 0.5), (WIDE - 0.1, 0.02, HEAD - SILL), srgb("F2D9A0"), 0.004)

    for number in range(1, 9):
        x = LEFT + WIDE * number / 9
        mesh.block("wood", (x, PANE - 0.014, (SILL + HEAD) * 0.5), (0.022, 0.02, HEAD - SILL), trim, 0.004, dark=True)

    for number in range(1, 5):
        mesh.block("wood", (MIDDLE, PANE - 0.014, SILL + (HEAD - SILL) * number / 5), (WIDE - 0.1, 0.02, 0.022), trim, 0.004, dark=True)

    for x in (LEFT + 0.06, RIGHT - 0.06):
        _wood(mesh, (x, 0.12, (SILL + HEAD) * 0.5), (0.09, 0.36, HEAD - SILL), mesh.tone(paint, 0.05), 0.012)
        post = [(0.055, 0.0), (0.055, 0.1), (0.034, 0.14), (0.05, 0.4), (0.036, 0.78), (0.055, 0.84), (0.055, HEAD - SILL - 0.06)]
        mesh.lathe("wood", (x, -0.24, SILL + 0.06), post, 10, mesh.tone(paint * 1.25, 0.05))

    _wood(mesh, (MIDDLE, -0.01, HEAD + 0.09), (WIDE + 0.08, 0.62, 0.2), mesh.tone(paint, 0.05), 0.02)
    _wood(mesh, (MIDDLE, -0.03, HEAD + 0.21), (WIDE + 0.22, 0.72, 0.06), mesh.tone(PALE_TIMBER, 0.06), 0.022)
    _wood(mesh, (MIDDLE, -0.02, HEAD - 0.01), (WIDE + 0.12, 0.66, 0.035), mesh.tone(trim, 0.05), 0.014)

    for number in range(6):
        x = LEFT + 0.12 + (WIDE - 0.24) * number / 5
        _wood(mesh, (x, -0.335, HEAD + 0.13), (0.07, 0.06, 0.13), mesh.tone(PALE_TIMBER, 0.05), 0.018)


def _awning(mesh: Mesh, color) -> None:
    """Heavy cloth sagging between its poles, a scalloped valance with a braid, worn paler along the top."""
    stripes, across = 9, 4
    x0, x1 = LEFT - 0.1, RIGHT + 0.1
    low, front = AWNING_TOP - AWNING_DROP, BACK - 0.02 - AWNING_REACH

    for stripe in range(stripes):
        tint = color if stripe % 2 == 0 else CREAM
        shares = (stripe + np.linspace(0, 1, across + 1)) / stripes
        rows, tones = [], []

        for v in np.linspace(0, 1, 7):
            sag = 0.05 * math.sin(math.pi * v)
            rows.append([(x0 + (x1 - x0) * u, BACK - 0.02 - AWNING_REACH * v, AWNING_TOP - AWNING_DROP * v - sag * (0.75 + 0.5 * math.sin(math.pi * u))) for u in shares])
            tones.append([tint * (1.06 - 0.16 * v)] * (across + 1))

        mesh.sheet("fabric", np.array(rows), np.array(tones), flip=True, both=True)
        rows, tones = [], []

        for v in np.linspace(0, 1, 6):
            rows.append([(x0 + (x1 - x0) * u, front - 0.012 * math.sin(v * 5.0 + stripe), low - v * (0.13 + 0.13 * math.sqrt(max(0.0, 1.0 - (2.0 * part - 1.0) ** 2)))) for u, part in zip(shares, np.linspace(0, 1, across + 1))])
            tones.append([tint * (0.95 if v < 0.75 else 0.5)] * (across + 1))

        mesh.sheet("fabric", np.array(rows), np.array(tones), flip=True, both=True)

    mesh.tube("wood", [(x0 - 0.04, front + 0.035, low - 0.04), (x1 + 0.04, front + 0.035, low - 0.04)], 0.026, PALE_TIMBER, 8)

    for x in (LEFT, RIGHT):
        arm = [(x, BACK - 0.02 - (AWNING_REACH - 0.05) * v, HEAD + 0.12 + (low - HEAD - 0.15) * v - 0.1 * math.sin(math.pi * v)) for v in np.linspace(0, 1, 7)]
        mesh.tube("wood", arm, 0.018, IRON, 6)


def _sign(mesh: Mesh, draw) -> None:
    """Wrought arm with a curl, a board with a rim, the trade on both faces."""
    wall = Wall(mesh, (SIGN_AT, BACK, 0.0), (1.0, 0.0, 0.0), 1.0, 3.0)
    z = 2.7
    mesh.block("wood", wall.at(0, z - 0.16, 0.012), (0.09, 0.024, 0.5), IRON, 0.01, dark=True)
    mesh.tube("wood", [wall.at(0, z, 0.0), wall.at(0, z, 1.14)], 0.02, IRON, 8)
    curl = [wall.at(0, z - 0.36 + 0.34 * math.sin(angle), 0.02 + 0.44 * (1 - math.cos(angle))) for angle in np.linspace(0, math.pi / 2, 8)]
    mesh.tube("wood", curl, 0.013, IRON, 6)
    knot = [wall.at(0, z - 0.1 + 0.075 * math.cos(turn) * (1 - turn / 9), 0.2 + 0.075 * math.sin(turn) * (1 - turn / 9)) for turn in np.linspace(0, 7.5, 16)]
    mesh.tube("wood", knot, 0.01, IRON, 5)
    middle = wall.at(0, z - 0.54, 0.7)
    turn = [wall.out, UP, np.cross(wall.out, UP)]

    for away in (0.42, 0.98):
        mesh.tube("wood", [wall.at(0, z, away), wall.at(0, z - 0.2, away)], 0.008, IRON, 5)

    _wood(mesh, middle, (0.72, 0.6, 0.045), mesh.tone(srgb("E2CDA2"), 0.04), 0.012, turn)

    for side in (-1, 1):
        _wood(mesh, middle + UP * side * 0.32, (0.84, 0.06, 0.08), mesh.tone(CREST, 0.08), 0.02, turn)
        _wood(mesh, middle + wall.out * side * 0.39, (0.06, 0.66, 0.08), mesh.tone(CREST, 0.08), 0.02, turn)
        draw(mesh, middle + wall.along * side * 0.035, wall.out * side, wall.along * side)


def _spots(mesh: Mesh, count: int, z: float, y: float) -> list:
    """Even places along a shelf, a little off."""
    step = (WIDE - 0.4) / count

    return [np.array([LEFT + 0.2 + step * (index + 0.5) + mesh.random.uniform(-0.03, 0.03), y + mesh.random.uniform(-0.02, 0.02), z]) for index in range(count)]


def _flat(turn: float) -> list:
    along = np.array([math.cos(turn), math.sin(turn), 0.0])

    return [along, np.cross(UP, along), UP]


def _loft(mesh: Mesh, key: str, center, axes, long: float, wide: float, high: float, tint, shape, rows: int = 12, sides: int = 11) -> None:
    """A soft body laid along axes[0]; shape(u from -1 to 1) scales the section; tint(u, turn) is its colour."""
    along, across, up = (np.asarray(axis, dtype=float) for axis in axes)
    grid, tones = [], []

    for u in np.linspace(-1, 1, rows):
        size = shape(u)
        ring = [(center + along * u * long * 0.5 + across * math.cos(angle) * wide * 0.5 * size + up * (max(math.sin(angle), -0.55) * 0.65 + 0.36) * high * size, tint(u, angle)) for angle in np.linspace(0, math.tau, sides)]
        grid.append([spot for spot, _tone in ring])
        tones.append([tone for _spot, tone in ring])

    mesh.sheet(key, np.array(grid), np.clip(np.array(tones), 0.0, 1.0), flip=np.linalg.det([along, across, up]) < 0.0)


def _loaf(mesh: Mesh, center, axes, long: float, wide: float, high: float, cuts: int) -> None:
    crust, crumb = mesh.tone(srgb("B8702C"), 0.1), srgb("F0D29A")

    def tint(u: float, angle: float):
        top = max(0.0, math.sin(angle))
        slash = max(0.0, math.cos((u + 0.18 * math.cos(angle)) * math.pi * cuts)) ** 6 * smooth_step(0.35, 0.8, top) * smooth_step(1.0, 0.8, abs(u))

        return crust * (0.75 + 0.45 * top) * (1.0 - slash) + crumb * slash

    _loft(mesh, "ware", center, axes, long, wide, high, tint, lambda u: max(0.05, (1.0 - abs(u) ** 3.2)) ** 0.5, 6 + cuts * 5)


def _cob(mesh: Mesh, center, radius: float) -> None:
    """Round loaf with a cross cut in the crust and flour on top."""
    crust, crumb = mesh.tone(srgb("A9632A"), 0.1), srgb("F3DDB0")
    turn = mesh.random.uniform(0, 1.5)
    grid, tones = [], []

    for v in np.linspace(0, 1, 8):
        away, high = math.sin(v * 1.75), math.cos(v * 1.75) + 0.18
        grid.append([center + np.array([math.cos(angle) * away * radius, math.sin(angle) * away * radius, max(0.0, high) * radius * 0.72]) for angle in np.linspace(0, math.tau, 17)])
        cross = [max(0.0, abs(math.cos(2.0 * (angle + turn)))) ** 14 * smooth_step(0.75, 0.3, v) if v > 0 else 0.7 for angle in np.linspace(0, math.tau, 17)]
        tones.append([crust * (1.15 - 0.4 * v) * (1.0 - part) + crumb * part for part in cross])

    mesh.sheet("ware", np.array(grid), np.array(tones), both=True)


def _fruit(mesh: Mesh, center, radius: float, color, kind: str = "apple") -> None:
    """Apple with its dimple and stalk, pear with its neck, or a plain round one."""
    profiles = {
        "apple": [(0.02, 0.06), (0.75, 0.2), (1.0, 0.85), (0.72, 1.5), (0.3, 1.62), (0.02, 1.42)],
        "pear": [(0.05, 0.0), (0.9, 0.35), (0.95, 0.85), (0.5, 1.5), (0.32, 2.0), (0.02, 2.2)],
        "round": [(0.05, 0.0), (0.72, 0.3), (1.0, 1.0), (0.72, 1.7), (0.05, 2.0)],
    }
    profile = [(away * radius, high * radius) for away, high in profiles[kind]]
    mesh.lathe("ware", center, profile, 8, mesh.tone(color, 0.16, 0.05))

    if kind != "round":
        top = center + UP * profile[-1][1]
        mesh.beam(top - UP * 0.005, top + np.array([0.012, 0.006, radius * 0.5]), 0.01, 0.01, CREST, (1.0, 0.0, 0.0), bevel=0.002)


def _basket(mesh: Mesh, center, radius: float, high: float) -> None:
    """Coils of straw one over the other, stitched together; a rolled rim."""
    sides, rows = 20, 14
    straw = srgb("C08F4E")
    grid, tones = [], []

    for row in range(rows + 1):
        v = row / rows
        wide = radius * (0.74 + 0.26 * math.sin(v * 1.7))
        ring = [((-1) ** row * 0.009, side) for side in range(sides + 1)]
        grid.append([center + np.array([math.cos(math.tau * side / sides) * (wide + bump), math.sin(math.tau * side / sides) * (wide + bump), v * high]) for bump, side in ring])
        tones.append([straw * (1.1 if bump > 0 else 0.55) * (0.82 if (side + row // 2) % 4 == 0 else 1.0) for bump, side in ring])

    mesh.sheet("ware", np.array(grid), np.array(tones), both=True)
    rim = [center + np.array([math.cos(angle) * radius * 1.0, math.sin(angle) * radius * 1.0, high]) for angle in np.linspace(0, math.tau, 17)]
    mesh.tube("ware", rim, 0.022, straw * 0.9, 6)
    mesh.lathe("ware", center + UP * high * 0.6, [(radius * 0.95, 0.0), (0.02, 0.02)], 12, straw * 0.35)


def _crate(mesh: Mesh, center, size: tuple, turn: float) -> None:
    """Slats on corner posts, straw showing between them."""
    axes = _flat(turn)
    wide, deep, high = size

    for side in (-1, 1):
        for row in range(3):
            z = high * (0.17 + 0.33 * row)
            _wood(mesh, center + axes[1] * side * deep * 0.5 + UP * z, (wide + 0.03, 0.018, high * 0.27), mesh.tone(PALE_TIMBER, 0.12), 0.005, axes)
            _wood(mesh, center + axes[0] * side * wide * 0.5 + UP * z, (0.018, deep, high * 0.27), mesh.tone(PALE_TIMBER, 0.12), 0.005, axes)

        for other in (-1, 1):
            _wood(mesh, center + axes[0] * side * (wide * 0.5 - 0.022) + axes[1] * other * (deep * 0.5 - 0.022) + UP * high * 0.5, (0.035, 0.035, high + 0.02), mesh.tone(CREST), 0.005, axes)

    mesh.block("ware", center + UP * high * 0.4, (wide - 0.03, deep - 0.03, high * 0.6), mesh.tone(srgb("B98F4A")), 0.01, axes)


def _heap(mesh: Mesh, center, reach: tuple, count: int, radius: float, color, kind: str) -> None:
    """Fruit packed in a box, the middle ones on top."""
    for index in range(count):
        turn, away = index * 2.4, math.sqrt((index + 0.3) / count)
        spot = center + np.array([math.cos(turn) * away * reach[0], math.sin(turn) * away * reach[1], 0.07 * (1.0 - away)])
        _fruit(mesh, spot, radius * mesh.random.uniform(0.9, 1.1), color, kind)


# ---------- the wares ----------

def bread(mesh: Mesh) -> None:
    for number, spot in enumerate(_spots(mesh, 6, SILL + 0.065, -0.12)):
        if number % 3 == 2:
            _cob(mesh, spot, 0.17)
        else:
            _loaf(mesh, spot, _flat(mesh.random.uniform(1.0, 1.35)), 0.42, 0.19, 0.15, 4)

    for number, spot in enumerate(_spots(mesh, 8, UPPER_SHELF + 0.02, 0.02)):
        if number % 2:
            _cob(mesh, spot, 0.115)
        else:
            _loaf(mesh, spot, _flat(mesh.random.uniform(-0.25, 0.25)), 0.27, 0.13, 0.12, 3)

    spot = np.array([1.12, -0.62, 0.0])
    _basket(mesh, spot, 0.24, 0.42)

    for number in range(7):
        lean = number * 0.9
        way = unit((0.2 * math.cos(lean), 0.2 * math.sin(lean), 1.0))
        out = unit(np.cross(way, (math.sin(lean), -math.cos(lean), 0.0)))
        low = spot + np.array([0.11 * math.cos(lean), 0.11 * math.sin(lean), 0.52])
        _loaf(mesh, low, [way, np.cross(out, way), out], 0.66, 0.085, 0.085, 6)


def fruit(mesh: Mesh) -> None:
    red, gold, green, plum, amber = (srgb(tone) for tone in ("B5382B", "D79B33", "8C9E3F", "5D3358", "CF6A2A"))

    for spot, tint, kind in zip(_spots(mesh, 4, SILL + 0.06, -0.09), (red, amber, green, plum), ("apple", "round", "pear", "round")):
        _crate(mesh, spot, (0.52, 0.34, 0.15), 0.0)
        _heap(mesh, spot + UP * 0.09, (0.2, 0.12), 11, 0.056, tint, kind)

    for number, spot in enumerate(_spots(mesh, 9, UPPER_SHELF + 0.02, 0.02)):
        _fruit(mesh, spot, 0.075, (gold, green, red)[number // 3], ("round", "pear", "apple")[number // 3])

    for number, (x, tint, kind) in enumerate(((-0.78, red, "apple"), (0.0, gold, "pear"), (1.04, amber, "round"))):
        spot = np.array([x, -0.67, 0.0])

        if number == 1:
            _basket(mesh, spot, 0.24, 0.32)
            _heap(mesh, spot + UP * 0.21, (0.15, 0.15), 11, 0.068, tint, kind)
        else:
            _crate(mesh, spot, (0.56, 0.42, 0.32), (number - 1) * 0.12)
            _heap(mesh, spot + UP * 0.22, (0.2, 0.14), 12, 0.07, tint, kind)


DYES = [srgb(tone) for tone in ("8C2F3A", "2F5570", "B98A34", "4C6A42", "5F4170", "D9C7A0")]


def _bolt(mesh: Mesh, center, along, long: float, radius: float, color) -> None:
    """A roll of cloth: folded layers at the ends, a loose flap down the front."""
    along = unit(along)
    side = unit(np.cross(UP, along))

    def spot(away: float, angle: float, u: float):
        return center + along * u * long * 0.5 + side * math.cos(angle) * away + UP * (math.sin(angle) * away + radius)

    angles = np.linspace(0, math.tau, 15)
    mesh.sheet("fabric", np.array([[spot(radius * (1.0 + 0.02 * math.sin(3 * angle)), angle, u) for angle in angles] for u in (-1.0, -0.3, 0.3, 1.0)]), color, flip=True, both=True)

    for end in (-1.0, 1.0):
        rings = np.linspace(1.0, 0.02, 7)
        grid = np.array([[spot(radius * ring, angle, end * (1.0 + 0.03 * (number % 2))) for angle in angles] for number, ring in enumerate(rings)])
        mesh.sheet("fabric", grid, np.array([[color * (0.55 if number % 2 else 1.1)] * len(angles) for number in range(len(rings))]), both=True)


def cloth(mesh: Mesh) -> None:
    for number, spot in enumerate(_spots(mesh, 9, SILL + 0.06, -0.1)):
        _bolt(mesh, spot, (0.0, 1.0, 0.0), 0.44, 0.115, DYES[number % 6])

        if number < 8:
            _bolt(mesh, spot + np.array([0.128, 0.0, 0.19]), (0.0, 1.0, 0.0), 0.42, 0.1, DYES[(number + 3) % 6])

    for number, spot in enumerate(_spots(mesh, 7, UPPER_SHELF + 0.02, 0.02)):
        for fold in range(4):
            tint = mesh.tone(DYES[(number + fold * 2) % 6], 0.06)
            mesh.block("fabric", spot + UP * (0.04 + fold * 0.075), (0.3 - 0.01 * fold, 0.22, 0.036), tint, 0.017)
            mesh.block("fabric", spot + UP * (0.075 + fold * 0.075), (0.3 - 0.01 * fold, 0.215, 0.034), tint * 0.85, 0.016)

    # Two lengths over the counter's edge, in folds down to the pavement, with a band at the hem.
    for x, tint, band in ((0.72, DYES[1], GOLD), (1.16, DYES[0], CREAM)):
        shares = np.linspace(-1, 1, 15)
        rows, tones = [], []

        for v in np.linspace(0, 1, 11):
            fold = 0.032 * smooth_step(0.05, 0.5, v)
            rows.append([(x + 0.19 * share * (1.0 + 0.08 * v), -0.39 - 0.03 * v + fold * math.cos(share * 11.0 + v), SILL + 0.075 - 0.68 * v) for share in shares])
            tones.append([(band if 0.82 < v < 0.95 else tint) * (1.0 + 0.25 * math.cos(share * 11.0 + v + math.pi) * smooth_step(0.05, 0.5, v)) for share in shares])

        mesh.sheet("fabric", np.array(rows), np.clip(np.array(tones), 0, 1), flip=True, both=True)


def flask(mesh: Mesh) -> None:
    colors = [srgb(tone) for tone in ("3FB6C9", "C9446A", "7CC24E", "E2B13C", "8A5BC2")]
    shapes = {
        "round": [(0.4, 0.0), (0.95, 0.35), (1.0, 0.75), (0.7, 1.2), (0.3, 1.5), (0.27, 2.2), (0.36, 2.28)],
        "cone": [(0.9, 0.0), (1.0, 0.12), (0.62, 0.95), (0.3, 1.5), (0.27, 2.1), (0.36, 2.18)],
        "tall": [(0.55, 0.0), (0.62, 0.1), (0.62, 1.7), (0.3, 2.1), (0.27, 2.6), (0.36, 2.68)],
    }

    for z, y, count, size in ((SILL + 0.06, -0.12, 9, 0.105), (UPPER_SHELF + 0.02, 0.02, 11, 0.085)):
        for number, spot in enumerate(_spots(mesh, count, z, y)):
            profile = [(away * size, high * size) for away, high in shapes[("round", "cone", "tall")[(number * 5 + count) % 3]]]
            mesh.lathe("color_glass", spot, profile, 12, colors[(number * 2 + count) % 5])
            top = spot + UP * profile[-1][1]
            mesh.lathe("wood", top - UP * 0.01, [(0.026, 0.0), (0.03, 0.035), (0.004, 0.04)], 8, PALE_TIMBER)
            neck = [top + np.array([math.cos(turn) * size * 0.32, math.sin(turn) * size * 0.32, -size * 0.35]) for turn in np.linspace(0, math.tau, 9)]
            mesh.tube("wood", neck, 0.005, CREST, 4)

    # The cauldron on its feet, a ladle in the brew.
    spot = np.array([1.08, -0.64, 0.05])
    mesh.lathe("steel", spot, [(0.05, 0.0), (0.22, 0.06), (0.31, 0.2), (0.3, 0.34), (0.25, 0.41), (0.29, 0.45), (0.27, 0.46), (0.23, 0.4)], 18, srgb("4A4B50"))
    mesh.lathe("color_glass", spot + UP * 0.385, [(0.245, 0.0), (0.15, 0.012), (0.02, 0.006)], 16, srgb("58C27D"))
    mesh.tube("steel", [spot + (0.06, 0.02, 0.38), spot + (0.18, 0.06, 0.62), spot + (0.24, 0.08, 0.66)], 0.013, STEEL * 0.6, 6)

    for turn in (0.5, 2.6, 4.7):
        mesh.beam(spot + (math.cos(turn) * 0.17, math.sin(turn) * 0.17, 0.06), spot + (math.cos(turn) * 0.23, math.sin(turn) * 0.23, -0.05), 0.04, 0.04, srgb("4A4B50"), (1.0, 0.0, 0.0), key="steel", bevel=0.01)


def _sword(mesh: Mesh, grip, axes, long: float) -> None:
    """Blade with a ridge and a point, a guard with knobs, a wound grip, a round pommel."""
    along, across, out = (np.asarray(axis, dtype=float) for axis in axes)

    for face in (1.0, -1.0):
        rows = [[grip + along * (0.09 + long * u) + across * side * 0.03 * wide + out * face * (0.009 if side == 0 else 0.0) * wide for side in (-1, 0, 1)] for u, wide in ((0.0, 1.0), (0.5, 0.9), (0.86, 0.8), (1.0, 0.04))]
        mesh.sheet("steel", np.array(rows), STEEL, flip=face < 0)

    mesh.block("steel", grip + along * 0.08, (0.022, 0.2, 0.026), GOLD, 0.008, [along, across, out])

    for side in (-1, 1):
        mesh.block("steel", grip + along * 0.08 + across * side * 0.1, (0.036, 0.034, 0.036), GOLD, 0.014, [along, across, out])

    for ring in range(6):
        mesh.block("ware", grip + along * (0.055 - ring * 0.024), (0.022, 0.032, 0.03), CREST * (1.2 if ring % 2 else 0.8), 0.009, [along, across, out])

    mesh.block("steel", grip - along * 0.09, (0.045, 0.045, 0.036), GOLD, 0.016, [along, across, out])


def _shield(mesh: Mesh, center, radius: float, field, bar) -> None:
    """Round, domed, painted in quarters, with an iron rim, a boss and rivets; it leans back a little."""
    out = unit((0.0, -1.0, 0.16))
    right = np.array([1.0, 0.0, 0.0])
    up = np.cross(out, right) * -1.0
    # Each quarter has its own edge corners, so the paint does not run from one to the next.
    angles = np.concatenate([np.linspace(quarter, quarter + 0.9999, 7) for quarter in range(4)]) * math.pi * 0.5
    rows, tones = [], []

    for v in np.linspace(0.02, 1, 6):
        rows.append([center + (right * math.cos(angle) + up * math.sin(angle)) * radius * v + out * 0.07 * (1.0 - v * v) for angle in angles])
        tones.append([field if int(angle / (math.pi / 2)) % 2 == 0 else bar for angle in angles])

    mesh.sheet("ware", np.array(rows), np.array(tones), both=True)
    mesh.tube("steel", [center + (right * math.cos(angle) + up * math.sin(angle)) * radius for angle in angles], 0.017, STEEL * 0.75, 6)
    dome = [[center + (right * math.cos(angle) + up * math.sin(angle)) * 0.06 * math.sin(v) + out * (0.055 + 0.055 * math.cos(v)) for angle in angles[::2]] for v in np.linspace(0.05, 1.55, 5)]
    mesh.sheet("steel", np.array(dome), GOLD, both=True)

    for angle in np.linspace(0, math.tau, 9)[:-1]:
        mesh.block("steel", center + (right * math.cos(angle) + up * math.sin(angle)) * radius * 0.86 + out * 0.026, (0.018, 0.018, 0.014), GOLD, 0.005)


def smith(mesh: Mesh) -> None:
    for number, spot in enumerate(_spots(mesh, 7, SILL + 0.085, -0.3)):
        axes = _flat(math.pi * 0.5 + mesh.random.uniform(-0.12, 0.12) - 0.25)
        _sword(mesh, spot, axes, (0.3, 0.38)[number % 2])

    for number, spot in enumerate(_spots(mesh, 5, UPPER_SHELF + 0.25, 0.06)):
        _shield(mesh, spot, 0.215, *((srgb("7A2A28"), CREAM), (srgb("2D4C6B"), GOLD * 0.8), (srgb("3F5A3A"), CREAM))[number % 3])

    # A barrel of spears and an anvil on its block.
    spot = np.array([1.14, -0.62, 0.0])
    mesh.lathe("wood", spot, [(0.18, 0.0), (0.225, 0.14), (0.235, 0.27), (0.215, 0.42), (0.185, 0.52), (0.16, 0.52), (0.155, 0.42), (0.02, 0.4)], 16, mesh.tone(srgb("8A6038")))

    for z, wide in ((0.09, 0.216), (0.42, 0.222)):
        mesh.lathe("steel", spot + UP * z, [(wide, 0.0), (wide + 0.007, 0.004), (wide + 0.007, 0.04), (wide, 0.044)], 16, IRON * 1.6)

    for number in range(6):
        lean = number * 1.05
        way = unit((0.13 * math.cos(lean), 0.13 * math.sin(lean), 1.0))
        low = spot + np.array([0.08 * math.cos(lean), 0.08 * math.sin(lean), 0.38])
        high = low + way * mesh.random.uniform(0.85, 1.05)
        mesh.tube("wood", [low, high], 0.015, mesh.tone(srgb("8A6A45")), 6)
        side = unit(np.cross(way, (0.0, 1.0, 0.0)))

        for face in (1.0, -1.0):
            out = np.cross(side, way) * face
            rows = [[high + way * 0.24 * u + side * edge * wide + (out * 0.008 if edge == 0 else 0.0) for edge in (-1, 0, 1)] for u, wide in ((0.0, 0.012), (0.25, 0.04), (0.6, 0.026), (1.0, 0.002))]
            mesh.sheet("steel", np.array(rows), STEEL, both=True)

    spot = np.array([-0.72, -0.66, 0.0])
    mesh.lathe("wood", spot, [(0.19, 0.0), (0.18, 0.2), (0.185, 0.36), (0.02, 0.365)], 14, mesh.tone(srgb("7A5838")))
    steel = STEEL * 0.42
    mesh.block("steel", spot + UP * 0.39, (0.3, 0.2, 0.06), steel, 0.015)
    mesh.block("steel", spot + UP * 0.46, (0.15, 0.12, 0.1), steel, 0.02)
    mesh.block("steel", spot + UP * 0.555, (0.36, 0.17, 0.1), steel * 1.25, 0.014)
    _loft(mesh, "steel", spot + np.array([-0.26, 0.0, 0.53]), _flat(0.0), 0.24, 0.13, 0.085, lambda _u, _angle: steel * 1.25, lambda u: 0.1 + 0.9 * ((u + 1) * 0.5) ** 0.7, 7, 9)
    _wood(mesh, spot + (0.05, -0.02, 0.625), (0.34, 0.025, 0.025), mesh.tone(PALE_TIMBER), 0.006, _flat(0.5))
    mesh.block("steel", spot + (-0.08, -0.095, 0.635), (0.055, 0.13, 0.055), steel * 1.5, 0.01, _flat(0.5))


def _book(mesh: Mesh, center, size: tuple, axes, color) -> None:
    """Boards, a rounded spine with gilt bands, and the paper set back between them. size: height of the book along
    axes[0], depth from spine to edge along axes[1], thickness along axes[2]; the spine is on the -axes[1] side."""
    tall, deep, thick = size
    along, across, over = (np.asarray(axis, dtype=float) for axis in axes)
    mesh.block("fabric", center + across * 0.004, (tall - 0.02, deep - 0.012, thick * 0.74), CREAM * 0.9, 0.003, axes)

    for side in (-1, 1):
        mesh.block("ware", center + over * side * (thick * 0.5 - 0.004), (tall, deep, 0.009), color, 0.003, axes)

    rows = [[center - across * (deep * 0.5 + 0.012 * math.cos(angle)) + over * math.sin(angle) * thick * 0.5 + along * u * tall * 0.5 for angle in np.linspace(-1.5, 1.5, 6)] for u in (-1.0, 1.0)]
    mesh.sheet("ware", np.array(rows), color * 0.9, both=True)

    for u in (-0.62, 0.62):
        mesh.block("steel", center - across * (deep * 0.5 + 0.011) + along * u * tall * 0.5, (0.014, 0.006, thick * 0.8), GOLD, 0.002, axes)


def books(mesh: Mesh) -> None:
    colors = [srgb(tone) for tone in ("6E2826", "27425C", "3C5531", "8A6528", "452E52", "6B4426")]

    for spot in _spots(mesh, 6, SILL + 0.06, -0.13):
        z = 0.0

        for _layer in range(mesh.random.randint(2, 4)):
            thick = mesh.random.uniform(0.045, 0.07)
            _book(mesh, spot + UP * (z + thick * 0.5), (0.3, 0.21, thick), _flat(mesh.random.uniform(-0.3, 0.3)), mesh.tone(mesh.random.choice(colors), 0.08))
            z += thick + 0.002

    x = LEFT + 0.17

    while x < RIGHT - 0.24:
        thick, tall = mesh.random.uniform(0.038, 0.07), mesh.random.uniform(0.25, 0.36)
        _book(mesh, np.array([x + thick * 0.5, 0.04, UPPER_SHELF + 0.022 + tall * 0.5]), (tall, 0.18, thick), [UP, (0.0, 1.0, 0.0), (1.0, 0.0, 0.0)], mesh.tone(mesh.random.choice(colors), 0.1))
        x += thick + 0.003

    # Scrolls in a basket, tied with ribbon.
    spot = np.array([1.08, -0.62, 0.0])
    _basket(mesh, spot, 0.22, 0.38)

    for number in range(9):
        lean = number * 2.4
        away = 0.15 * math.sqrt(number / 9)
        low = spot + np.array([math.cos(lean) * away, math.sin(lean) * away, 0.24])
        high = low + np.array([math.cos(lean) * 0.09, math.sin(lean) * 0.09, mesh.random.uniform(0.4, 0.55)])
        mesh.tube("fabric", [low, high], 0.028, mesh.tone(srgb("E6D6AE"), 0.08), 9)
        mesh.lathe("fabric", high - UP * 0.002, [(0.028, 0.0), (0.016, 0.002), (0.012, -0.01)], 9, srgb("A98F5E"))
        band = low + (high - low) * 0.72
        mesh.tube("fabric", [band - (high - low) * 0.03, band + (high - low) * 0.03], 0.031, colors[number % 6] * 1.4, 9)


# ---------- the signs ----------

def _paint_bread(mesh: Mesh, middle, across, out) -> None:
    turn = 0.55
    along = across * math.cos(turn) + UP * math.sin(turn)

    for spot in (-0.13, 0.03, 0.19):
        _loaf(mesh, middle + across * spot * 0.9 - out * 0.02, [along, np.cross(out, along), out], 0.44, 0.13, 0.06, 4)


def _paint_fruit(mesh: Mesh, middle, across, out) -> None:
    _loft(mesh, "ware", middle - UP * 0.05 - out * 0.02, [across, UP, out], 0.36, 0.36, 0.07, lambda u, angle: srgb("B5382B") * (1.0 + 0.25 * u), lambda u: max(0.05, 1.0 - u * u) ** 0.5, 11, 13)
    leaf = unit(across + UP * 0.7)
    _loft(mesh, "ware", middle + UP * 0.19 + across * 0.08 - out * 0.01, [leaf, np.cross(out, leaf), out], 0.2, 0.09, 0.05, lambda _u, _angle: srgb("5E8A36"), lambda u: max(0.03, 1.0 - u * u), 8, 9)
    mesh.beam(middle + UP * 0.1 + out * 0.01, middle + UP * 0.24 + out * 0.01, 0.022, 0.022, CREST, out, bevel=0.004)


def _paint_cloth(mesh: Mesh, middle, across, out) -> None:
    for spot, dye in ((-0.19, 1), (0.0, 5), (0.19, 0)):
        _loft(mesh, "fabric", middle + across * spot - out * 0.02, [UP, -across, out], 0.42, 0.15, 0.07, lambda _u, _angle, dye=dye: DYES[dye], lambda u: 1.0 if abs(u) < 0.95 else 0.6, 6, 9)

    needle = unit(across + UP * 1.1)
    mesh.beam(middle - needle * 0.24 + out * 0.055, middle + needle * 0.24 + out * 0.055, 0.016, 0.01, GOLD, out, key="steel", bevel=0.004)


def _paint_flask(mesh: Mesh, middle, across, out) -> None:
    turn = [across, UP, out]
    _loft(mesh, "color_glass", middle - UP * 0.08 - out * 0.02, turn, 0.32, 0.3, 0.08, lambda _u, _angle: srgb("3FB6C9"), lambda u: max(0.05, 1.0 - u * u) ** 0.5, 11, 13)
    mesh.block("color_glass", middle + UP * 0.12 + out * 0.01, (0.09, 0.18, 0.04), srgb("9ADBE4"), 0.015, turn)
    mesh.block("steel", middle + UP * 0.2 + out * 0.01, (0.14, 0.03, 0.05), GOLD, 0.01, turn)
    _wood(mesh, middle + UP * 0.24 + out * 0.01, (0.08, 0.06, 0.04), CREST, 0.01, turn)


def _paint_sword(mesh: Mesh, middle, across, out) -> None:
    for side in (-1, 1):
        along = unit(across * side + UP)
        _sword(mesh, middle - along * 0.15 + out * (0.02 + 0.012 * side), [along, np.cross(out, along), out], 0.3)


def _paint_book(mesh: Mesh, middle, across, out) -> None:
    for side in (-1, 1):
        mesh.block("ware", middle + across * side * 0.15, (0.3, 0.4, 0.02), srgb("6E2826"), 0.008, [across, UP, out])
        page = [[middle + across * side * (0.01 + 0.27 * u) + UP * high + out * (0.015 + 0.035 * math.sin(math.pi * u ** 0.6)) for u in np.linspace(0, 1, 7)] for high in (-0.17, 0.17)]
        mesh.sheet("fabric", np.array(page), CREAM, flip=True, both=True)

        for row in range(4):
            mesh.block("ware", middle + across * side * 0.13 + UP * (0.1 - 0.065 * row) + out * 0.05, (0.17, 0.012, 0.006), CREST, 0.002, [across, UP, out])


SHOPS = {
    "shop_bread": (bread, _paint_bread, SHUTTER["red"], srgb("A23F30")),
    "shop_fruit": (fruit, _paint_fruit, SHUTTER["green"], srgb("507A42")),
    "shop_cloth": (cloth, _paint_cloth, SHUTTER["plum"], srgb("6E4066")),
    "shop_flask": (flask, _paint_flask, SHUTTER["blue"], srgb("356F88")),
    "shop_smith": (smith, _paint_sword, srgb("4A4038"), srgb("6D6459")),
    "shop_books": (books, _paint_book, SHUTTER["ochre"], srgb("BD8A32")),
}


def _shop(mesh: Mesh, name: str) -> dict:
    wares, sign, paint, awning = SHOPS[name]
    _bay(mesh, np.asarray(paint))
    _awning(mesh, awning)
    _sign(mesh, sign)
    wares(mesh)

    return {}


PIECES = {name: (lambda mesh, name=name: _shop(mesh, name)) for name in SHOPS}
