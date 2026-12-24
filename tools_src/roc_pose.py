"""How the Tower Roc is put together and how she moves: the bones, and a pose worked out from a few numbers (how folded the
wings are, where the beat is, how low she crouches). build_roc.py bakes the clips from here. Axes are Blender's: she looks
to -Y, up is Z, metres, feet at 0. Sizes and timings are Claude's, the owner chose none."""

import math

import numpy as np

vec = lambda *numbers: np.array(numbers, float)  # noqa: E731
UP = vec(0, 0, 1)
PRIMARIES, SECONDARIES, TERTIALS, TAILS = 10, 11, 5, 9

BODY, CHEST = vec(0, 0.5, 3.0), vec(0, -1.5, 3.45)
NECK = [vec(0, -1.5, 3.45), vec(0, -2.05, 4.1), vec(0, -2.5, 4.75), vec(0, -3.35, 4.98)]
JAW = vec(0, -2.86, 4.72)
CREST = vec(0, -2.35, 5.1)
TAIL = vec(0, 1.75, 2.95)
SHOULDER, ELBOW, WRIST, HAND = vec(0.8, -1.05, 3.75), vec(2.6, -0.55, 3.95), vec(4.95, -1.35, 3.95), vec(6.7, -0.85, 3.9)
HIP, KNEE, ANKLE, FOOT = vec(0.72, 0.35, 2.45), vec(0.86, -0.45, 1.62), vec(0.86, 0.42, 0.95), vec(0.86, 0.02, 0.16)

# where each wing segment and its feathers point when she closes them: along the flank, tips to the tail
FOLDED_ARM = [vec(0.2, 0.92, -0.3), vec(0.1, -0.98, 0.12), vec(0.02, 0.95, -0.3)]
FOLDED_FACE = [vec(0.9, -0.1, 0.4), vec(0.93, 0.0, 0.36), vec(0.95, 0.0, 0.3)]
TUCKED_LEG = [vec(0.1, 0.35, -0.55), vec(0.0, 0.92, -0.2), vec(0.0, 0.97, -0.1)]
REACHING_LEG = [vec(0.1, -0.75, -0.6), vec(0.0, -0.45, -0.9), vec(0.0, -0.7, -0.6)]
HANGING_LEG = [vec(0.05, -0.2, -0.95), vec(0.0, 0.3, -0.95), vec(0.0, 0.05, -1.0)]


def unit(way):
    return way / (np.linalg.norm(way) + 1e-9)


def turn(axis, angle):
    x, y, z = unit(np.asarray(axis, float))
    skew = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])

    return np.eye(3) + math.sin(angle) * skew + (1 - math.cos(angle)) * skew @ skew


def frame(way, face):
    """Columns: along, across, face."""
    along = unit(way)
    across = unit(np.cross(face, along))

    return np.column_stack([along, across, np.cross(along, across)])


def between(first, second, share):
    """From one direction to the other round the shortest way."""
    first, second = unit(first), unit(second)
    angle = math.acos(float(np.clip(first @ second, -1, 1)))

    if angle < 1e-4:
        return first

    axis = np.cross(first, second) if angle < math.pi - 1e-2 else UP

    return turn(axis, angle * share) @ first


def ease(share):
    share = min(max(share, 0.0), 1.0)

    return share * share * (3 - 2 * share)


def flight_feathers():
    """name, segment (0 upper arm, 1 forearm, 2 hand), root, way, length, width; on the +X side, wing open."""
    made = []

    for index in range(PRIMARIES):  # from the innermost to the longest ones at the tip
        share = index / (PRIMARIES - 1)
        angle = math.radians(94 - 86 * share**0.85)
        made.append((f"pri{index}", 2, WRIST + (HAND - WRIST) * (0.06 + 0.92 * share), vec(math.cos(angle), math.sin(angle), 0.02 + 0.05 * share), 2.7 + 1.15 * math.sin(math.pi * (0.2 + 0.62 * share)), 0.52 - 0.12 * share))

    for index in range(SECONDARIES):
        share = index / (SECONDARIES - 1)
        made.append((f"sec{index}", 1, ELBOW + (WRIST - ELBOW) * (0.02 + 0.94 * share), vec(0.1 * share, 1, 0.0), 2.45 + 0.25 * share, 0.5))

    for index in range(TERTIALS):
        share = index / (TERTIALS - 1)
        made.append((f"ter{index}", 0, SHOULDER + (ELBOW - SHOULDER) * (0.2 + 0.72 * share), vec(0.05, 1, -0.04), 2.0 + 0.35 * share, 0.52))

    return made


def tail_feathers():
    return [(f"tail{index}", (index / (TAILS - 1) * 2 - 1)) for index in range(TAILS)]


def bones():
    """name -> (parent, head, tail) at rest: wings open, legs under her."""
    made = {"body": (None, BODY, CHEST), "jaw": ("head", JAW, JAW + vec(0, -0.8, -0.12)), "crest": ("head", CREST, CREST + vec(0, 0.6, 0.3))}

    for index, name in enumerate(("neck1", "neck2", "head")):
        made[name] = (("body", "neck1", "neck2")[index], NECK[index], NECK[index + 1])

    for name, side in tail_feathers():
        made[name] = ("body", TAIL + vec(side * 0.28, 0, 0), TAIL + vec(side * 0.28, 0, 0) + tail_way(side, 0.5) * 2.6)

    for sign, tag in ((1, "_l"), (-1, "_r")):
        flip = vec(sign, 1, 1)

        for name, parent, head, end in (("arm1", "body", SHOULDER, ELBOW), ("arm2", "arm1", ELBOW, WRIST), ("arm3", "arm2", WRIST, HAND), ("leg1", "body", HIP, KNEE), ("leg2", "leg1", KNEE, ANKLE), ("leg3", "leg2", ANKLE, FOOT)):
            made[name + tag] = (parent if parent == "body" else parent + tag, head * flip, end * flip)

        for name, segment, root, way, long, _ in flight_feathers():
            made[name + tag] = (f"arm{segment + 1}{tag}", root * flip, (root + unit(way) * long) * flip)

        made["toes" + tag] = ("leg3" + tag, (FOOT + vec(0, -0.12, 0)) * flip, (FOOT + vec(0, -0.8, -0.08)) * flip)
        made["claw" + tag] = ("leg3" + tag, (FOOT + vec(0, 0.12, 0)) * flip, (FOOT + vec(0, 0.62, -0.08)) * flip)

    return made


def tail_way(side, fan):
    return unit(vec(math.sin(side * 0.75 * fan), math.cos(side * 0.75 * fan), -0.12))


STAND = dict(fold=1.0, beat=(0.0, 0.0, 0.0), sweep=0.0, twist=0.0, rise=0.0, forward=0.0, pitch=0.0, roll=0.0, neck=(0.0, 0.0, 0.0), yaw=0.0, tilt=0.0, jaw=0.0, crest=0.0, fan=0.12, tail=0.0, leg="stand", leg_share=1.0, grip=0.0, bend=0.0)


def pose(numbers: dict):
    """name -> (3x3 turn from the rest, in the model's axes); and where the body bone goes. Every bone but the body only
    turns, so its place follows from its parent."""
    now = {**STAND, **numbers}
    rest = bones()
    body = turn((0, 1, 0), now["roll"]) @ turn((1, 0, 0), -now["pitch"])
    place = BODY + vec(0, now["forward"], now["rise"])
    turns = {"body": body}

    # the neck lifts or drops link by link; the head keeps its own aim
    lean = body

    for index, name in enumerate(("neck1", "neck2", "head")):
        lean = lean @ turn(UP, now["yaw"] * (0.25, 0.3, 0.45)[index]) @ turn((1, 0, 0), now["neck"][index])
        turns[name] = lean @ turn((0, 1, 0), now["tilt"]) if name == "head" else lean

    turns["jaw"] = turns["head"] @ turn((1, 0, 0), now["jaw"])
    turns["crest"] = turns["head"] @ turn((1, 0, 0), -now["crest"])

    for name, side in tail_feathers():
        head = unit(rest[name][2] - rest[name][1])
        want = turn((1, 0, 0), now["tail"]) @ tail_way(side, now["fan"])
        turns[name] = body @ frame(want, UP) @ frame(head, UP).T

    for sign, tag in ((1, "_l"), (-1, "_r")):
        flip = vec(sign, 1, 1)
        fold = now["fold"]
        ends = [SHOULDER, ELBOW, WRIST, HAND]
        faces = []

        for segment in range(3):
            open_way = unit(ends[segment + 1] - ends[segment])
            # swept back a little when she cups or dives, then up or down with the beat
            way = between(turn(UP, now["sweep"] * (1.0, -0.35, 1.3)[segment]) @ open_way, FOLDED_ARM[segment], fold)
            face = unit(UP * (1 - fold) + FOLDED_FACE[segment] * fold)
            lift = turn((0, 1, 0), -now["beat"][segment]) @ turn((1, 0, 0), now["twist"] * (0.5, 0.8, 1.0)[segment])
            shaped = frame((lift @ way) * flip, (lift @ face) * flip) @ frame(open_way * flip, UP).T
            faces.append(shaped)
            turns[f"arm{segment + 1}{tag}"] = body @ shaped

        for name, segment, _, way, _, _ in flight_feathers():
            index = int(name[3:])
            spread = faces[segment] @ (unit(way) * flip)
            closed = {"pri": vec(0.02 + 0.012 * index, 0.95, -0.31 + 0.012 * index), "sec": vec(0.06, 0.9, -0.42 + 0.012 * index), "ter": vec(0.0, 0.93, -0.36)}[name[:3]] * flip
            face = faces[segment] @ UP
            side = {"pri": vec(0.96, 0.02, 0.28), "sec": vec(0.9, 0.02, 0.42), "ter": vec(0.62, 0.0, 0.78)}[name[:3]] * flip
            aim = between(spread, closed, fold)
            # the air bends the feathers against the stroke
            aim = unit(aim + face * now["bend"] * (0.35 if name[:3] == "pri" else 0.18) * (1 - fold))
            turns[name + tag] = body @ frame(aim, unit(face * (1 - fold) + side * fold)) @ frame(unit(way) * flip, UP).T

        turns.update(legs(now, body, place, flip, tag))

    return turns, place


def legs(now, body, place, flip, tag):
    rest_ways = [unit(KNEE - HIP), unit(ANKLE - KNEE), unit(FOOT - ANKLE)]
    hip = place + body @ (HIP * flip - BODY)
    ankle = ANKLE * flip
    upper, lower = np.linalg.norm(KNEE - HIP), np.linalg.norm(ANKLE - KNEE)
    away = ankle - hip
    far = min(np.linalg.norm(away), upper + lower - 0.02)
    # knee in front
    corner = math.acos(float(np.clip((upper**2 + far**2 - lower**2) / (2 * upper * far), -1, 1)))
    thigh = turn((1, 0, 0), -corner) @ unit(away)
    knee = hip + thigh * upper
    ways = [thigh, unit(ankle - knee), rest_ways[2] * flip]

    if now["leg"] != "stand":
        other = {"tuck": TUCKED_LEG, "reach": REACHING_LEG, "hang": HANGING_LEG}[now["leg"]]
        ways = [between(ways[index], body @ (unit(other[index]) * flip), now["leg_share"]) for index in range(3)]

    face = vec(1, 0, 0)
    made = {f"leg{index + 1}{tag}": frame(ways[index], face) @ frame(rest_ways[index] * flip, face).T for index in range(3)}
    made["toes" + tag] = made["leg3" + tag] @ turn((1, 0, 0), now["grip"] * 1.25)
    made["claw" + tag] = made["leg3" + tag] @ turn((1, 0, 0), -now["grip"] * 1.25)

    return made


# ---- the clips: seconds, whether it goes round, and the numbers at a moment ----------------------------------------


def beat_of(phase, wide=1.0, middle=0.12):
    """One stroke: down fast with the wing flat, up slower with the hand folding behind the arm."""
    skewed = phase + 0.09 * math.sin(math.tau * phase)
    wave = lambda late: math.cos(math.tau * (skewed - late))  # noqa: E731
    up = max(0.0, math.sin(math.tau * (skewed - 0.5)))

    return dict(beat=(middle + 0.62 * wide * wave(0.0), middle * 0.6 + 0.72 * wide * wave(0.05), middle * 0.3 + 0.86 * wide * wave(0.12)), fold=0.2 * up * wide, twist=0.24 * wide * math.sin(math.tau * skewed) * -1, bend=0.9 * wide * math.sin(math.tau * skewed), rise=-0.32 * wide * wave(0.02), pitch=0.05 * wide * wave(0.2), tail=0.1 * wide * wave(0.3))


def mix(first, second, share):
    share = ease(share)
    whole = {}

    for key in STAND:
        a, b = first.get(key, STAND[key]), second.get(key, STAND[key])

        if key == "leg":
            whole[key] = a if a != "stand" else b
        elif isinstance(a, tuple):
            whole[key] = tuple(x + (y - x) * share for x, y in zip(a, b))
        else:
            whole[key] = a + (b - a) * share

    if first.get("leg", "stand") == "stand" and second.get("leg", "stand") != "stand":
        whole["leg_share"] = second.get("leg_share", 1.0) * share
    elif second.get("leg", "stand") == "stand" and first.get("leg", "stand") != "stand":
        whole["leg_share"] = first.get("leg_share", 1.0) * (1 - share)

    return whole


def along(keys, moment):
    """keys: [second, numbers]; eased from one to the next."""
    for (start, first), (end, second) in zip(keys, keys[1:]):
        if moment <= end:
            return mix(first, second, (moment - start) / (end - start))

    return dict(keys[-1][1])


def snap(moment, looks):
    """A bird's head: still, then a quick turn. looks: [second, yaw, tilt]."""
    yaw, tilt = looks[0][1:]

    for second, next_yaw, next_tilt in looks[1:]:
        share = ease((moment - second) / 0.16)
        yaw, tilt = yaw + (next_yaw - yaw) * share, tilt + (next_tilt - tilt) * share

    return dict(yaw=yaw, tilt=tilt)


FLYING = dict(leg="tuck", leg_share=1.0, neck=(0.45, 0.25, -0.6), fold=0.0, fan=0.35, grip=0.55)


def perch(t):
    breath = math.sin(math.tau * t / 3)

    return {**snap(t, [(0, 0.0, 0.0), (1.1, 0.5, 0.0), (2.4, 0.42, 0.3), (3.6, -0.55, 0.0), (5.0, 0.0, 0.0)]), "rise": 0.03 * breath, "neck": (0.02 * breath, 0.0, -0.03 * breath), "pitch": 0.12, "crest": 0.04 * breath}


def sleep(t):
    breath = math.sin(math.tau * t / 5)

    return dict(rise=-1.02 + 0.05 * breath, neck=(0.5, 0.3, -0.1 + 0.03 * breath), yaw=1.9, pitch=0.02, fan=0.1)


def fly(t):
    return {**FLYING, **beat_of(t / 1.5)}


def glide(t):
    sway = math.sin(math.tau * t / 4)

    return {**FLYING, "beat": (0.16 + 0.03 * sway, 0.1 + 0.04 * sway, 0.2 + 0.05 * sway), "roll": 0.03 * sway, "fan": 0.55, "bend": 0.5, "twist": 0.02 * sway, "yaw": 0.16 * math.sin(math.tau * t / 4 + 1)}


def carry(t):
    return {**FLYING, **beat_of(t / 1.35, 1.12), "leg": "hang", "grip": 1.0, "neck": (0.35, 0.2, -0.2), "fan": 0.8}


def dive(t):
    shake = math.sin(math.tau * t * 5) * 0.02

    return {**FLYING, "fold": 0.42, "sweep": 0.5, "beat": (0.3 + shake, 0.2, 0.1 - shake), "pitch": -0.5, "fan": 0.1, "bend": 0.3}


def strike(t):
    return along([(0, dive(0)), (0.3, {**FLYING, "leg": "reach", "grip": -0.35, "beat": (0.85, 0.7, 0.6), "pitch": 0.55, "fan": 1.2, "bend": 0.8}), (0.45, {**FLYING, "leg": "reach", "grip": 1.1, "beat": (0.2, 0.1, 0.0), "pitch": 0.5, "fan": 1.3, "bend": 0.9}), (1.0, {**fly(0), "leg": "reach", "leg_share": 0.5, "grip": 1.1})], t)


def take_off(t):
    low = dict(rise=-0.85, pitch=-0.12, fold=0.55, beat=(0.5, 0.4, 0.3), neck=(0.2, 0.1, 0.0))
    high = dict(rise=-0.5, pitch=0.18, fold=0.0, beat=(0.95, 0.9, 0.85), fan=0.9, neck=(-0.1, 0.0, 0.0))
    push = dict(rise=0.55, pitch=0.4, fold=0.0, beat=(-0.55, -0.6, -0.65), bend=1.0, fan=1.2, leg="hang", leg_share=0.8, grip=0.3)

    return along([(0, perch(0)), (0.5, low), (0.85, high), (1.15, push), (1.6, fly(0))], t)


def land(t):
    brake = {**FLYING, "pitch": 0.75, "beat": (0.7, 0.75, 0.8), "leg": "reach", "leg_share": 1.0, "grip": -0.3, "fan": 1.4, "bend": 1.0, "neck": (0.0, 0.1, 0.3)}
    down = {**brake, "beat": (-0.15, -0.2, -0.25), "pitch": 0.5}
    touch = dict(rise=-0.75, pitch=0.15, fold=0.15, beat=(0.45, 0.4, 0.4), fan=0.9, neck=(0.1, 0.0, 0.0))

    return along([(0, fly(0)), (0.4, brake), (0.75, down), (1.05, touch), (1.45, {**touch, "rise": -0.2, "fold": 0.7}), (2.0, perch(0))], t)


def threat(t):
    ready = dict(rise=-0.35, pitch=-0.1, fold=0.3, beat=(0.75, 0.75, 0.7), fan=1.2, crest=-0.9, neck=(0.4, 0.2, -0.3), tail=-0.2)
    shake = math.sin(math.tau * t * 9) * 0.03
    cry = {**ready, "neck": (0.1, 0.0, -0.25 + shake), "jaw": 0.62 + shake, "beat": (0.95 + shake, 0.95, 0.9 + shake), "fold": 0.12, "rise": -0.1, "yaw": 0.12 * math.sin(math.tau * t * 1.3)}

    return along([(0, perch(0)), (0.45, ready), (0.75, cry), (1.8, cry), (2.5, perch(0))], t)


def peck(t):
    back = dict(neck=(-0.35, -0.3, 0.3), rise=0.05, pitch=0.22, crest=-0.7, fold=0.8, beat=(0.25, 0.2, 0.1))
    hit = dict(neck=(1.15, 0.6, -0.55), rise=-0.55, forward=-0.6, pitch=-0.3, jaw=0.25, crest=-0.3, fold=0.7, beat=(0.4, 0.3, 0.2))

    return along([(0, perch(0)), (0.6, back), (0.74, {**back, "neck": (-0.42, -0.36, 0.34)}), (0.86, hit), (1.15, {**hit, "jaw": 0.0}), (1.7, perch(0))], t)


def buffet(t):
    up = dict(rise=0.05, pitch=0.35, fold=0.0, beat=(1.0, 0.95, 0.9), fan=1.3, crest=-0.8, neck=(0.0, 0.1, 0.1))
    down = dict(rise=0.25, pitch=0.5, fold=0.08, beat=(-0.25, -0.35, -0.5), sweep=-0.35, bend=1.0, fan=1.4, crest=-0.8, neck=(0.2, 0.1, 0.0), jaw=0.3)

    return along([(0, perch(0)), (0.7, up), (0.85, up), (1.0, down), (1.4, up), (1.55, up), (1.7, down), (2.4, perch(0))], t)


def hurt(t):
    return along([(0, perch(0)), (0.12, dict(neck=(-0.5, -0.3, -0.4), roll=0.12, yaw=-0.7, jaw=0.5, crest=-0.6, fold=0.6, beat=(0.4, 0.3, 0.3))), (0.7, perch(0))], t)


def eat(t):
    low = dict(neck=(1.35, 0.75, -0.2), rise=-0.75, pitch=-0.35, forward=-0.25)
    pull = {**low, "neck": (1.0, 0.45, 0.2), "tilt": 0.3, "jaw": 0.1}

    return along([(0, perch(0)), (0.6, low), (0.8, {**low, "jaw": 0.35}), (1.0, pull), (1.3, {**low, "jaw": 0.3}), (1.55, pull), (2.1, dict(neck=(-0.4, -0.3, -0.6), jaw=0.45)), (2.4, dict(neck=(-0.4, -0.3, -0.7), jaw=0.0)), (3.0, perch(0))], t)


def bow(t):
    """She lowers herself in front of him and leaves one foot open: come."""
    low = dict(rise=-1.0, pitch=-0.18, neck=(1.0, 0.45, -0.75), fold=0.72, beat=(-0.05, -0.1, -0.1), crest=0.1, fan=0.7)

    return along([(0, perch(0)), (0.9, low), (3.2, {**low, "tilt": 0.25}), (4.0, perch(0))], t)


CLIPS = {
    "Perch": (6.0, True, perch), "Sleep": (5.0, True, sleep), "Fly": (1.5, True, fly), "Glide": (4.0, True, glide), "Carry": (1.35, True, carry),
    "Dive": (1.0, True, dive), "Strike": (1.0, False, strike), "TakeOff": (1.6, False, take_off), "Land": (2.0, False, land), "Threat": (2.5, False, threat),
    "Peck": (1.7, False, peck), "Buffet": (2.4, False, buffet), "Hurt": (0.7, False, hurt), "Eat": (3.0, False, eat), "Bow": (4.0, False, bow),
}
