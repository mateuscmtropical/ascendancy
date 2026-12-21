"""The soldiers' road posts (models of build_outlaw_camp.py): a low, thick fort of rubble stone like the colonial forts
of the coast, whitewashed parapets with round merlons over a stone cordon, bastions with a sentry box on the point, an
arched gate of dressed stone under the crest, cannons, the flag and the barrier on the road. The taken post is the same
fort after the bandits: the gate broken in, a sentry box fallen, a stretch of wall knocked down and their rag on the
pole. Front of every model toward -Y (Godot +Z, the outside of the wall), origin at its foot."""

import math

from mathutils import Matrix, Vector

from build_town_houses import srgb
from outlaw_camp_goods import BONE, BROWN_WOOD, DARK_WOOD, GREY_WOOD, IRON, at, ragged_banner, ring, skull, tilted
from outlaw_camp_gear import SIDES
from outlaw_camp_kit import Model, hex_mix
from outlaw_fort import plank_wall

# Alturas do muro: passarela, topo do parapeito, cordão de pedra e fundo do alicerce (que segura o muro em chão torto);
# frente e fundo do muro. Números do Claude, dono não escolheu.
WALK, PARAPET, CORDON, FOOT = 3.55, 4.35, 3.3, -3.0
OUTER, INNER, BATTER = -1.6, 1.5, 0.32
LIME, GRIME, STONE, MOSS, DRESSED, SOOT = (srgb(value) for value in ("F2EEE4", "9A938A", "C9C2B6", "7E8C62", "E8DCC4", "2E2A27"))
ROYAL, GOLD, RAG = (srgb(value) for value in ("2F4D8A", "E2B43C", "3B2A26"))
STUB = 6.5  # o baluarte toma 6.5 m de cada muro a partir do canto
SQRT_HALF = math.sqrt(0.5)


def lime(scorch: Vector = None, reach: float = 3.5):
    """Whitewash greyed by rain under the merlons; `scorch`: where a fire blackened it."""
    def tint(point: Vector, _normal: Vector) -> tuple:
        streak = 0.5 + 0.5 * math.sin(point.x * 2.3 + point.y * 1.7)
        color = hex_mix(LIME, GRIME, min(0.45, 0.1 + 0.25 * max(0.0, 1.0 - abs(point.z - CORDON) / 1.4) * streak))

        return hex_mix(color, SOOT, 0.85 * max(0.0, 1.0 - (point - scorch).length / reach)) if scorch else color

    return tint


def rubble_tint(point: Vector, _normal: Vector) -> tuple:
    """Grey stone with moss climbing from the ground."""
    return hex_mix(STONE, MOSS, max(0.0, 1.0 - point.z / 1.1) * (0.35 + 0.2 * math.sin(point.x * 1.3 + point.y)))


def merlons(m: Model, start, end, inward, gaps: tuple = (), low: float = CORDON, top: float = PARAPET, tint=None, keep=None) -> None:
    """Whitewashed parapet with round-topped merlons from start to end (x, y), `inward` toward the walk; `gaps`: shares
    of the length where an embrasure opens; `keep(share)` false drops the merlon there (broken parapet)."""
    first, last, side = Vector((*start, 0.0)), Vector((*end, 0.0)), Vector((*inward, 0.0)).normalized()
    along = last - first
    length = along.length
    along.normalize()
    cuts = sorted([(share * length - 0.45, share * length + 0.45) for share in gaps])
    spans = [(low_end, high_end) for low_end, high_end in zip([0.0] + [cut[1] for cut in cuts], [cut[0] for cut in cuts] + [length]) if high_end - low_end > 0.3]
    profile = ((0.0, top - 0.12), (0.12, top - 0.03), (0.35, top), (0.58, top - 0.03), (0.7, top - 0.12), (0.7, low), (0.0, low))

    for low_end, high_end in spans:
        if keep and not keep((low_end + high_end) * 0.5 / length):
            continue

        m.hull("plaster", [first + along * reach + side * depth + Vector((0.0, 0.0, height)) for reach in (low_end, high_end) for depth, height in profile], tint or lime())

    for low_end, high_end in cuts:
        m.hull("plaster", [first + along * reach + side * depth + Vector((0.0, 0.0, height)) for reach in (low_end, high_end) for depth in (0.0, 0.7) for height in (low, low + 0.5)], tint or lime())


def cordon(m: Model, start, end, outward, height: float = CORDON) -> None:
    """The round moulding of dressed stone that runs under the parapet."""
    out = Vector((*outward, 0.0)).normalized() * 0.04
    m.tube("ashlar", [Vector((*start, height)) + out, Vector((*end, height)) + out], [0.13, 0.13], 8, DRESSED)


def wall(m: Model) -> None:
    """Eight metres of rampart: battered rubble stone, cordon, white parapet with one embrasure, a walk on top."""
    m.hull("stone", [(x, y, z) for x in (-4.02, 4.02) for y, z in ((OUTER, FOOT), (OUTER, 0.0), (OUTER + BATTER, WALK), (INNER, WALK), (INNER, FOOT))], rubble_tint)
    cordon(m, (-4.02, OUTER + BATTER * CORDON / WALK), (4.02, OUTER + BATTER * CORDON / WALK), (0.0, -1.0))
    merlons(m, (-4.02, OUTER + BATTER), (4.02, OUTER + BATTER), (0.0, 1.0), (0.5,))
    m.box("ashlar", (0.0, INNER - 0.16, WALK + 0.09), (8.04, 0.32, 0.18), DRESSED)
    m.box("ashlar", (2.6, OUTER - 0.05, CORDON - 0.35), (0.22, 0.6, 0.18), DRESSED)


def wall_breach(m: Model) -> None:
    """The same rampart knocked down in the middle to a heap of stone, the parapet gone above it."""
    steps = ((-4.02, -1.9, WALK), (-1.9, -0.8, 2.4), (-0.8, 0.9, 1.0), (0.9, 1.8, 2.1), (1.8, 4.02, WALK))

    for left, right, top in steps:
        rough = [top + m.random.uniform(-0.25, 0.1) * (top < WALK) for _ in range(4)]
        m.hull("stone", [(x, y, z) for x, high in ((left, rough[0]), (right, rough[1])) for y, z in ((OUTER, FOOT), (OUTER, 0.0), (OUTER + BATTER * high / WALK, high), (INNER, high), (INNER, FOOT))], rubble_tint)

    for left, right in ((-4.02, -2.1), (2.0, 4.02)):
        cordon(m, (left, OUTER + BATTER * CORDON / WALK), (right, OUTER + BATTER * CORDON / WALK), (0.0, -1.0))
        merlons(m, (left, OUTER + BATTER), (right, OUTER + BATTER), (0.0, 1.0), tint=lime(Vector((0.0, OUTER, 2.0)), 3.2))

    for _stone in range(22):
        side = m.random.choice(SIDES)
        spot = (m.random.uniform(-2.6, 2.6), side * m.random.uniform(1.7, 4.2) - 0.05, 0.0)
        size = m.random.uniform(0.25, 0.7)
        m.blob("stone", (spot[0], spot[1], size * 0.3), (size, size * m.random.uniform(0.7, 1.1), size * 0.6), rubble_tint, 0.25, 1, m.random.uniform(0.0, 90.0))

    for _chunk in range(6):
        m.blob("plaster", (m.random.uniform(-2.0, 2.0), m.random.uniform(-3.6, -1.9), 0.12), (0.35, 0.22, 0.14), lime(), 0.3, 1, m.random.uniform(0.0, 90.0))

    m.hull("stone", [(x, y, z) for x in (-2.4, 2.4) for y, z in ((-4.4, 0.0), (OUTER - 0.4, 1.0), (INNER + 0.4, 0.9), (4.0, 0.0))], rubble_tint)

    for low, high in (((-4.02, OUTER, 0.0), (-1.9, INNER, PARAPET)), ((1.8, OUTER, 0.0), (4.02, INNER, PARAPET)), ((-1.9, OUTER, 0.0), (1.8, INNER, 1.0))):
        m.box_collider(low, high)


def bastion_outline() -> dict:
    """Corner of the fort, its point toward -Y and the two walls leaving it at 45 degrees: ground outline (tip, shoulder,
    flank on the wall's outer face, inner face, inner corner) and the same pulled in by the batter at the walk."""
    along = Vector((SQRT_HALF, SQRT_HALF))
    out = Vector((SQRT_HALF, -SQRT_HALF))
    points = {"tip": Vector((0.0, -10.5)), "shoulder": Vector((7.2, -3.6)), "flank": along * STUB - out * OUTER, "inner": along * STUB - out * INNER}

    return {**points, "corner": Vector((0.0, INNER / SQRT_HALF)), "tip_top": Vector((0.0, -10.05)), "shoulder_top": Vector((6.9, -3.48)), "flank_top": points["flank"] - out * BATTER}


def mirror(point: Vector, side: float) -> Vector:
    return Vector((point.x * side, point.y))


def bastion(m: Model, ruined: bool = False) -> None:
    """Pointed bastion of rubble stone with cordon and white merlons, a domed sentry box on the point (fallen when
    `ruined`: a heap of stone and its dome on the grass below)."""
    shape = bastion_outline()
    scorch = Vector((0.0, -9.5, 3.6)) if ruined else None
    ground = [mirror(shape[name], side) for side in SIDES for name in ("tip", "shoulder", "flank")]
    walk = [mirror(shape[name], side) for side in SIDES for name in ("tip_top", "shoulder_top", "flank_top")]
    m.hull("stone", [(p.x, p.y, z) for p in ground for z in (FOOT, 0.0)] + [(p.x, p.y, WALK) for p in walk], rubble_tint)

    for side in SIDES:
        stub = [mirror(shape[name], side) for name in ("flank", "inner")] + [shape["corner"], Vector((0.0, shape["flank"].y))]
        m.hull("stone", [(p.x, p.y, z) for p in stub for z in (FOOT, WALK)], rubble_tint)
        m.collider([(p.x, p.y, z) for p in stub for z in (0.0, WALK)])

    edges = [(walk[3], walk[4]), (walk[4], walk[5]), (walk[0], walk[1]), (walk[1], walk[2])]

    for index, (start, end) in enumerate(edges):
        inward = Vector((0.0, -6.0)) - (start + end) * 0.5
        normal = (end - start).orthogonal().normalized()
        normal = normal if normal.dot(inward) > 0.0 else -normal
        at_tip = index % 2 == 0
        first = start + (end - start) * (0.12 if at_tip else 0.0)
        keep = (lambda share: share > 0.5) if ruined and index == 0 else None
        cordon(m, start - normal * BATTER * 0.1, end - normal * BATTER * 0.1, -normal)
        merlons(m, first, end, normal, (0.55,) if at_tip else (0.5,), tint=lime(scorch), keep=keep)

    m.collider([(p.x, p.y, z) for p in ground for z in (0.0,)] + [(p.x, p.y, PARAPET) for p in walk])

    if ruined:
        fallen_box(m, shape["tip"])
    else:
        sentry_box(m, shape["tip_top"] + Vector((0.0, 0.55)))


def sentry_box(m: Model, spot: Vector) -> None:
    """Round sentry box hanging over the point on a stone bracket, slits to the field and a dome."""
    corbel = ((0.22, CORDON - 1.1), (0.55, CORDON - 0.5), (0.95, WALK + 0.06))
    body = ((0.9, WALK), (0.9, WALK + 2.3), (1.0, WALK + 2.32), (1.02, WALK + 2.48), (0.94, WALK + 2.5), (0.84, WALK + 2.95), (0.55, WALK + 3.3), (0.12, WALK + 3.48), (0.01, WALK + 3.5))
    m.lathe("ashlar", (spot.x, spot.y, 0.0), corbel, 12, DRESSED)
    m.lathe("plaster", (spot.x, spot.y, 0.0), body, 12, lime())
    m.blob("ashlar", (spot.x, spot.y, WALK + 3.62), (0.12, 0.12, 0.16), DRESSED, 0.0, 1)

    for turn in (-50.0, 0.0, 50.0):
        with at(m, spot.x, spot.y, WALK + 1.25, turn):
            m.box("wood", (0.0, -0.88, 0.0), (0.09, 0.08, 0.6), SOOT)

    m.box("wood", (spot.x, spot.y + 0.86, WALK + 0.95), (0.62, 0.08, 1.8), DARK_WOOD)
    m.collider([(spot.x + x, spot.y + y, z) for x in (-0.9, 0.9) for y in (-0.9, 0.9) for z in (WALK, WALK + 2.5)])


def fallen_box(m: Model, tip: Vector) -> None:
    """What is left of the sentry box: the broken bracket, a heap of stone and lime under the point and its dome."""
    m.lathe("ashlar", (tip.x, tip.y + 0.6, 0.0), ((0.22, CORDON - 1.1), (0.55, CORDON - 0.5), (0.7, CORDON - 0.2)), 10, hex_mix(DRESSED, SOOT, 0.3))

    for _stone in range(16):
        spot = tip + Vector((m.random.uniform(-2.6, 2.6), m.random.uniform(-2.8, 0.4)))
        size = m.random.uniform(0.25, 0.65)
        key = m.random.choice(("stone", "stone", "plaster"))
        m.blob(key, (spot.x, spot.y, size * 0.25), (size, size * 0.8, size * 0.55), rubble_tint if key == "stone" else lime(), 0.25, 1, m.random.uniform(0.0, 90.0))

    with at(m, tip.x + 1.6, tip.y - 2.6, 0.55, 35.0, tilted(118.0, "X")):
        m.lathe("plaster", (0.0, 0.0, 0.0), ((0.94, 0.0), (0.84, 0.45), (0.55, 0.8), (0.12, 0.98), (0.01, 1.0)), 12, lime(Vector((0.0, 0.0, 0.5)), 1.4))


def gate(m: Model, broken: bool = False) -> None:
    """Gate of the post in the line of the wall: whitewashed block 12 m wide, round arch framed in dressed stone,
    pilasters, cornice, a curved pediment with the crest, merlons and two lanterns. The doors stand open inward; when
    `broken` one lies smashed on the road, the other hangs from one hinge, soot over the arch and the ram left behind."""
    half, back, front, top, radius, spring = 6.0, 2.0, -2.2, 6.4, 2.0, 3.2
    tint = lime(Vector((0.0, front, 4.2)), 4.0) if broken else lime()

    for side in SIDES:
        m.box("plaster", (side * (half + radius) * 0.5, (front + back) * 0.5, (FOOT + top) * 0.5), (half - radius, back - front, top - FOOT), tint)
        m.box("ashlar", (side * (radius + 0.45), front - 0.12, 2.8), (0.5, 0.24, 5.6), DRESSED)
        m.box_collider((side * radius, front, 0.0), (side * half, back, top))
        merlons(m, (side * half, front), (side * 3.1, front), (0.0, 1.0), low=top, top=top + 0.95, tint=tint)

    for step in range(10):
        low, high = (math.pi * share / 10.0 for share in (step, step + 1))
        arch = [(radius * math.cos(angle), spring + radius * math.sin(angle)) for angle in (low, high)]
        m.hull("plaster", [(x, y, z) for x, z in arch + [(arch[0][0], top), (arch[1][0], top)] for y in (front, back)], tint)

    m.tube("ashlar", [(radius * 1.08 * math.cos(math.pi * step / 12.0), front - 0.1, spring + radius * 1.08 * math.sin(math.pi * step / 12.0)) for step in range(13)], [0.2] * 13, 6, DRESSED)
    m.box("ashlar", (0.0, front - 0.18, spring + radius + 0.2), (0.5, 0.3, 0.6), DRESSED)
    m.box("ashlar", (0.0, (front + back) * 0.5, top + 0.12), (half * 2.0 + 0.4, back - front + 0.4, 0.25), DRESSED)
    m.box("paving", (0.0, (front + back) * 0.5, 0.05), (radius * 2.0, back - front, 0.1), STONE)
    m.box_collider((-radius, front, spring + radius * 0.7), (radius, back, top))
    pediment(m, front, top)

    for side in SIDES:
        lantern(m, side * 3.1, front - 0.3, 3.5, lit=not broken or side > 0.0)

    if not broken:
        for side in SIDES:
            with at(m, side * (radius - 0.08), 0.9, 0.0, 90.0 * side):
                door_leaf(m, side)

        return

    with at(m, -0.6, front - 2.6, 0.14, 28.0, tilted(-87.0, "X")):
        door_leaf(m, 1.0, (2, 5))

    with at(m, radius - 0.08, 0.9, 0.0, 128.0, tilted(8.0, "Y")):
        door_leaf(m, 1.0)

    for _split in range(7):
        x, y = m.random.uniform(-2.6, 2.6), front - m.random.uniform(0.6, 5.0)
        m.plank((x, y, 0.05), (x + m.random.uniform(-1.2, 1.2), y + m.random.uniform(-0.6, 0.6), 0.07), 0.24, 0.07, m.tone(DARK_WOOD, 0.2))

    m.log((-3.4, front - 6.4, 0.3), (2.4, front - 5.1, 0.34), 0.3, GREY_WOOD, 0.9, 10, 0.0, 0.01)

    for x in (-1.6, 0.6):
        m.rope(ring((x, front - 5.9 + x * 0.22, 0.32), 0.33, 9, "X"), 0.035)


def door_leaf(m: Model, side: float, missing: tuple = ()) -> None:
    """One leaf of the gate, 2 m wide and 3.5 m tall, from the hinge at the origin along +X (side -1 along -X): planks,
    battens and iron studs; `missing`: planks torn off."""
    for step in range(7):
        if step in missing:
            continue

        x = side * (0.15 + step * 0.28)
        m.plank((x, 0.0, 0.04), (x, 0.0, 3.5 - m.random.uniform(0.0, 0.08)), 0.28, 0.1, m.tone(DARK_WOOD, 0.14), (0.0, 1.0, 0.0))

    for height in (0.5, 1.8, 3.1):
        m.plank((side * 0.05, -0.1, height), (side * 1.95, -0.1, height), 0.2, 0.06, BROWN_WOOD, (0.0, 1.0, 0.0))
        m.box("iron", (side * 0.18, -0.12, height), (0.36, 0.05, 0.12), IRON)

        for stud in range(5):
            m.box("iron", (side * (0.4 + stud * 0.35), -0.14, height), (0.07, 0.05, 0.07), IRON)


def pediment(m: Model, front: float, top: float) -> None:
    """Curved pediment over the arch with the crest: a blue shield, a gold band and a little crown, all in stone."""
    curve = [(x, top + 0.25 + 1.3 * math.cos(x / 3.0 * math.pi * 0.5)) for x in (-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0)]
    m.hull("plaster", [(x, y, z) for x, z in curve + [(-3.0, top + 0.2), (3.0, top + 0.2)] for y in (front + 0.1, front + 1.0)], lime())
    m.tube("ashlar", [(x, front + 0.05, z + 0.08) for x, z in curve], [0.11] * len(curve), 6, DRESSED)
    shield = ((-0.45, 0.55), (0.45, 0.55), (0.45, 0.0), (0.25, -0.35), (0.0, -0.5), (-0.25, -0.35), (-0.45, 0.0))
    base = top + 0.95
    m.hull("ashlar", [(x * 1.18, y, base + z * 1.18) for x, z in shield for y in (front - 0.05, front + 0.1)], DRESSED)
    m.hull("plaster", [(x, front - 0.1, base + z) for x, z in shield] + [(0.0, front, base)], ROYAL)
    m.box("plaster", (0.0, front - 0.12, base + 0.12), (0.92, 0.04, 0.16), GOLD)

    for x in (-0.3, 0.0, 0.3):
        m.box("ashlar", (x, front - 0.02, base + 0.78 + 0.08 * (x == 0.0)), (0.14, 0.14, 0.28 + 0.16 * (x == 0.0)), GOLD)


def lantern(m: Model, x: float, y: float, z: float, lit: bool = True) -> None:
    """Iron lantern on a bracket off the wall; unlit and hanging askew when not `lit`."""
    m.log((x, y + 0.3, z + 0.5), (x, y - 0.25, z + 0.5), 0.03, IRON, 1.0, 5, bend=0.0)

    with at(m, x, y - 0.25, z, 0.0 if lit else 20.0, None if lit else tilted(24.0, "Y")):
        m.box("ember" if lit else "iron", (0.0, 0.0, 0.0), (0.2, 0.2, 0.32), srgb("FFC070") if lit else SOOT)
        m.box("iron", (0.0, 0.0, 0.2), (0.3, 0.3, 0.07), IRON)
        m.box("iron", (0.0, 0.0, -0.19), (0.26, 0.26, 0.06), IRON)


def cannon(m: Model) -> None:
    """Iron cannon on a wooden truck carriage, muzzle to -Y, and a pile of balls beside it."""
    profile = ((0.001, -0.3), (0.09, -0.27), (0.11, -0.18), (0.05, -0.1), (0.25, -0.02), (0.27, 0.12), (0.25, 0.3), (0.28, 0.33), (0.25, 0.38), (0.22, 0.95),
               (0.25, 0.98), (0.21, 1.02), (0.19, 1.85), (0.23, 1.9), (0.2, 2.12), (0.24, 2.18), (0.24, 2.3), (0.12, 2.3), (0.11, 2.1))
    m.lathe("iron", (0.0, 0.62, 0.86), profile, 12, IRON, Matrix.Rotation(math.radians(85.0), 4, "X"))

    for side in SIDES:
        m.hull("wood", [(side * x, y, z) for x in (0.2, 0.34) for y, z in ((-0.95, 0.3), (-0.95, 0.78), (0.0, 0.86), (0.2, 0.66), (0.95, 0.5), (0.95, 0.3))], BROWN_WOOD)
        m.box("iron", (side * 0.28, -0.08, 0.88), (0.18, 0.2, 0.06), IRON)

        for y in (-0.75, 0.7):
            m.lathe("wood", (side * 0.45, y, 0.26), ((0.001, -0.06), (0.26, -0.06), (0.26, 0.06), (0.001, 0.06)), 10, DARK_WOOD, Matrix.Rotation(math.radians(90.0), 4, "Y"))

    for y in (-0.75, 0.7):
        m.log((-0.52, y, 0.26), (0.52, y, 0.26), 0.06, IRON, 1.0, 6, bend=0.0)

    m.box("wood", (0.0, 0.62, 0.55), (0.32, 0.5, 0.14), DARK_WOOD)

    for x, y, z in ((0.0, 0.0, 0.0), (0.25, 0.0, 0.0), (0.12, 0.22, 0.0), (0.12, 0.08, 0.2), (0.37, 0.22, 0.0), (0.37, -0.02, 0.0)):
        m.blob("iron", (0.85 + x, 0.55 + y, 0.12 + z), (0.12, 0.12, 0.12), m.tone(IRON, 0.08), 0.0, 1)


def flag_field(point: Vector, _normal: Vector) -> tuple:
    """Blue field, gold border, white lozenge: the colours of the soldiers."""
    u, v = (point.x - 0.12) / 2.8, (12.1 - point.z) / 1.8
    color = GOLD if min(u, 1.0 - u, v, 1.0 - v) < 0.07 else ROYAL

    return LIME if abs(u - 0.5) * 1.5 + abs(v - 0.5) < 0.2 else color


def flag(m: Model, bandit: bool = False) -> None:
    """Flagpole on a stone plinth with the soldiers' flag; when `bandit` the pole leans, the soldiers' flag lies torn at
    its foot and the bandits' rag hangs on top with a skull lashed to the pole."""
    m.box("ashlar", (0.0, 0.0, 0.3), (1.6, 1.6, 0.6), DRESSED)
    m.box("ashlar", (0.0, 0.0, 0.75), (1.0, 1.0, 0.3), DRESSED)
    m.box_collider((-0.8, -0.8, 0.0), (0.8, 0.8, 0.9))
    tip = Vector((0.55, 0.25, 12.4)) if bandit else Vector((0.0, 0.0, 12.6))
    m.log((0.0, 0.0, 0.9), tip, 0.11, LIME if not bandit else hex_mix(LIME, SOOT, 0.35), 0.55, 8, bend=0.0)
    m.blob("iron", tip + Vector((0.0, 0.0, 0.1)), (0.13, 0.13, 0.16), GOLD, 0.0, 1)

    if bandit:
        ragged_banner(m, tip + Vector((0.08, 0.0, -0.4)), 2.2, 2.1, RAG)
        skull(m, tip.x * 0.7, tip.y * 0.7 - 0.14, 8.6, 0.9)
        skull(m, 0.2, -0.5, 0.92, 0.8)
        m.sheet("hide", lambda u, v: (-1.4 + u * 1.9, -1.1 + v * 1.2 + 0.08 * math.sin(u * 7.0), 0.03 + 0.05 * math.sin(v * 5.0 + u * 3.0)), 7, 5, ROYAL, 0.02)
        return

    m.rope([(0.12, 0.0, 1.3), (0.12, 0.0, 12.3)], 0.012)
    m.sheet("hide", lambda u, v: (0.12 + 2.8 * u, 0.2 * math.sin(u * math.pi * 1.6 + v * 0.5) * u, 12.1 - 1.8 * v - 0.12 * u * v), 12, 6, flag_field, 0.03)


def barrier(m: Model, broken: bool = False) -> None:
    """Barrier on the road before the post, as on the road posts of the old frontier: a pole painted in red and white
    bands on a pivot with a stone counterweight, a fork to rest on and a sentry hut of boards under tiles with a lantern.
    When `broken` the pole lies snapped in two on the road."""
    band = lambda point, _normal: srgb("B83228") if int((point.x + 6.0) / 0.55) % 2 else LIME  # noqa: E731
    m.log((2.8, 0.0, -0.1), (2.8, 0.0, 1.25), 0.12, GREY_WOOD, 0.9, 8)
    m.log((-2.9, 0.0, -0.1), (-2.9, 0.0, 0.95), 0.08, GREY_WOOD, 0.9, 7)
    m.log((-2.9, -0.14, 0.95), (-2.9, -0.2, 1.25), 0.04, GREY_WOOD, 0.9, 5)
    m.log((-2.9, 0.14, 0.95), (-2.9, 0.2, 1.25), 0.04, GREY_WOOD, 0.9, 5)

    if broken:
        m.tube("wood", [(2.6, 0.2, 0.08), (0.4, 0.9, 0.09)], [0.075, 0.07], 8, band)
        m.tube("wood", [(-0.2, 0.4, 0.08), (-2.8, -0.6, 0.09)], [0.07, 0.065], 8, band)
        m.box("stone", (2.95, 0.6, 0.18), (0.5, 0.4, 0.36), STONE, 30.0)
    else:
        m.tube("wood", [(3.4, 0.0, 1.28), (-3.1, 0.0, 1.12)], [0.08, 0.06], 8, band)
        m.box("stone", (3.35, 0.0, 1.28), (0.5, 0.4, 0.36), STONE)

    with at(m, 4.6, 0.6, 0.0):
        for start, end, gaps in (((-0.8, -0.8), (0.8, -0.8), ((0.3, 0.7),)), ((0.8, -0.8), (0.8, 0.8), ()), ((0.8, 0.8), (-0.8, 0.8), ()), ((-0.8, 0.8), (-0.8, -0.8), ((0.35, 0.65),))):
            plank_wall(m, start, end, 0.0, 2.2, BROWN_WOOD, 0.3, gaps)

        for side in SIDES:
            m.sheet("tiles", lambda u, v, side=side: ((u * 2.0 - 1.0) * 1.15, side * 1.15 * v, 2.95 - 0.75 * v), 4, 3, srgb("D98A62"), 0.05)

        m.box("wood", (0.0, 0.0, 2.25), (1.7, 1.7, 0.1), DARK_WOOD)
        lantern(m, 0.0, -0.55, 1.75, not broken)
        m.box_collider((-0.85, -0.85, 0.0), (0.85, 0.85, 2.4))


MODELS = {
    "post_wall": wall,
    "post_wall_breach": wall_breach,
    "post_bastion": bastion,
    "post_bastion_ruin": lambda m: bastion(m, True),
    "post_gate": gate,
    "post_gate_broken": lambda m: gate(m, True),
    "post_cannon": cannon,
    "post_flag": flag,
    "post_flag_bandit": lambda m: flag(m, True),
    "post_barrier": barrier,
    "post_barrier_broken": lambda m: barrier(m, True),
}
