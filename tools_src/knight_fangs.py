"""The blows of the two daggers of the forsworn knight, made out of the sword combos of Quaternius (CC0,
art/animations/ual2.glb): the whole body goes into each cut, turns with it, sinks and steps. What is ours: when each cut
comes (features/floor/knight_moves.gd says it), the second dagger, the cuts of the left hand (the same body in the
mirror), feet nailed where they bear weight, and the hips ahead of the chest, the chest ahead of the arms. The four in
which he leaves the ground are in knight_leaps.py.

Usage: python tools_src/knight_fangs.py [out.glb]   (default art/animations/knight_fangs.glb)
"""

import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

from clip_poses import RATE, SIDES, Pose, back, ease, times, write
from clip_sheet import Glb
from knight_leaps import LEAPS, pitch
from knight_rush import BLADES, CLIPS, FPS, LEGS, RUSH, STOPS, Sources, cleared, joined, mapped, measured, overlapped, short_of

REGULAR, HEAVY = "Sword_Regular_Combo", "Sword_Heavy_Combo"
ARM_L = "clavicle_l"

# Each blow: how many frames (30 a second) it lasts, the frames its cuts land on, and its parts. A part is (clip, is it in
# the mirror, ((frame of the blow, frame of the clip), ...), how much of the other arm follows the one that cuts, and how
# many frames after it). Between the end of one and the start of the next they run into each other.
BLOWS = {
    # up from the right hip with both blades crossing, and out again: the cross opens
    "twin_fangs": (62.0, (22.5, 31.5), (
        (REGULAR, False, ((0, 0), (9, 3.4), (18, 5.2), (20.5, 6.2), (22.5, 8.0), (24.5, 10.0), (27, 15), (29, 19.2), (31.5, 22.4), (34, 24.5), (40, 31)), 0.9, 1.2),
        (None, False, ((55, 0), (62, 0)), 0.0, 0.0),
    )),
    # wound up right round with his back to the prey, and swept knee-high as he comes about
    "low_rake": (52.0, (21.0,), (
        (HEAVY, False, ((0, 40.0), (8, 44.5), (15, 48.5), (18, 51.5), (21, 54.5), (24, 57.2), (31, 62.5)), 0.0, 0.0),
        (None, False, ((45, 0), (52, 0)), 0.0, 0.0),
    )),
    # right, left, right as fast as he can turn, a breath with both on high, and down with both
    "fang_flurry": (87.0, (24.0, 30.0, 36.0, 48.0), (
        (REGULAR, False, ((0, 0), (10, 3.4), (19, 5.2), (22, 6.2), (24, 8.0), (26, 9.4)), 0.0, 0.0),
        (REGULAR, True, ((27.6, 5.6), (28.6, 6.4), (30, 8.0), (32, 9.4)), 0.0, 0.0),
        (REGULAR, False, ((33.6, 5.6), (34.6, 6.4), (36, 8.0), (38, 9.6)), 0.0, 0.0),
        (HEAVY, False, ((41, 73.0), (45, 75.6), (46.5, 76.8), (48, 78.8), (50, 80.5), (59, 88), (66, 101)), 1.0, 0.7),
        (None, False, ((80, 0), (87, 0)), 0.0, 0.0),
    )),
}

# from tools_src/knight_chains.py and knight_rush.py: the frame each blow stops at to run into another, the frame of its
# wound-up pose and how many of its frames it skips when it is run into, and what runs into what
STOP = {
    "twin_fangs": 36.5, "low_rake": 26.0, "fang_flurry": 54.0, "viper_lunge": 30.0, "whirling_fangs": 42.0, "falling_scissors": 36.0,
    "parting_cut": 33.0, "drawn_fangs": 42.0, RUSH: STOPS,
}
WOUND = {
    "twin_fangs": (11, 6), "low_rake": (10, 5), "fang_flurry": (11, 6), "whirling_fangs": (11, 6), "parting_cut": (10, 5),
    "falling_scissors": (8, 3), "viper_lunge": (10, 5), RUSH: (6, 0), "drawn_judgement": (7, 0), "Dagger_Winded": (8, 0),
}
CHAINS = {
    "twin_fangs": ("low_rake", "whirling_fangs", "parting_cut", "drawn_judgement", "Dagger_Winded"),
    "low_rake": ("fang_flurry", "falling_scissors", "drawn_judgement", "Dagger_Winded"),
    "fang_flurry": ("parting_cut", "drawn_judgement", "Dagger_Winded"),
    "whirling_fangs": ("falling_scissors", "parting_cut", "drawn_judgement", "Dagger_Winded"),
    "parting_cut": ("viper_lunge", RUSH, "drawn_judgement", "Dagger_Winded"),
    "falling_scissors": ("twin_fangs", "drawn_judgement", "Dagger_Winded"),
    "viper_lunge": ("twin_fangs", "low_rake", "drawn_judgement", "Dagger_Winded"),
    "drawn_fangs": ("whirling_fangs", "fang_flurry", "parting_cut", "viper_lunge"),
    RUSH: ("low_rake", "whirling_fangs"),
}


def flipped(pose: Pose) -> Pose:
    """The whole body in the mirror: what the right hand did, the left does."""
    rig, flip = pose.rig, np.array((1.0, -1.0, -1.0, 1.0))
    source, rest = pose.world()[1], rig.rest_world[1]
    made, turns = pose.copy(), np.zeros((len(rig.names), 4))

    for index in rig.order:
        name = rig.names[index]
        other = name[:-1] + {"l": "r", "r": "l"}[name[-1]] if name[-2:] in ("_l", "_r") else name
        two = rig.at[other]
        turns[index] = times(times(source[two], back(rest[two])) * flip, rest[index])
        above = rig.parent[index]
        made.turns[index] = turns[index] if above < 0 else times(back(turns[above]), turns[index])

    made.touch()
    place = pose.place("pelvis") * (-1.0, 1.0, 1.0)

    return made.shift(tuple(place - made.place("pelvis")))


def of_part(sources: Sources, part: tuple, t: float) -> Pose:
    clip, mirrored, way, follows, after = part

    if clip is None:
        return sources.guard.copy()

    pose = sources.at("ual2", clip, mapped(t, *way))

    if follows > 0.0:
        late = sources.at("ual2", clip, mapped(t - after, *way)).mirror("clavicle")
        arm = pose.rig.children(ARM_L)
        crossed = pose.copy()

        # in the frame of his own chest, as it is now
        for name in arm:
            crossed.turns[pose.rig.at[name]] = late.turns[pose.rig.at[name]]

        crossed.touch()
        pose = pose.mixed(crossed, follows, arm)

    return flipped(pose) if mirrored else pose


def breathing(name: str, t: float) -> float:
    """How far he sinks after his last cut (m): the weight arrives late, and he pants until he gets up."""
    ends, cuts, parts = BLOWS[name]
    since, rises = t - cuts[-1], parts[-1][2][0][0]

    return (0.07 * ease(since, 1.0, 5.0) + 0.022 * np.sin(since * 0.45) * ease(since, 4.0, 9.0)) * (1.0 - ease(t, rises - 7.0, rises))


def composed(sources: Sources, name: str, t: float) -> Pose:
    pose = None

    for part in BLOWS[name][2]:
        start = part[2][0][0]

        if pose is None:
            pose = sources.guard.mixed(of_part(sources, part, t), ease(t, 0.0, 6.0))
            ended = part[2][-1][0]

            continue

        if t > ended:
            pose = pose.mixed(of_part(sources, part, t), ease(t, ended, start))

        ended = part[2][-1][0]

    low = breathing(name, t)

    if low > 0.0:
        pose.sink((0.0, -low, 0.0))
        pose.bend("spine_02", (1, 0, 0), low * 0.9)

    return sources.grips(pose)


def footed(poses: list) -> list:
    """What bears weight does not slide: a foot that is low and slow stays where it first stood until it leaves."""
    rig, rest = poses[0].rig, poses[0].rig.rest_world[0]
    ankles = {side: rig.at[f"foot_{side}"] for side in SIDES}
    places = {side: np.array([pose.world()[0][ankle] for pose in poses]) for side, ankle in ankles.items()}
    turns = {side: [pose.world()[1][ankle].copy() for pose in poses] for side, ankle in ankles.items()}
    step = round(RATE / FPS)

    for side in SIDES:
        own, floor = places[side], rest[ankles[side]][1]
        speed = np.linalg.norm(np.gradient(own, 1.0 / RATE, axis=0), axis=1)
        held = (own[:, 1] < floor + 0.05) & (speed < 1.1)
        nails = np.zeros_like(own)
        weight = np.zeros(len(own))
        index = 0

        while index < len(own):
            if not held[index]:
                index += 1

                continue

            end = index

            while end + 1 < len(own) and held[end + 1]:
                end += 1

            if end - index >= step * 2:
                nail = own[index : end + 1].mean(axis=0)
                nail[1] = floor
                nails[index : end + 1] = nail
                weight[index : end + 1] = 1.0

            index = end + 1

        offset = np.where(weight[:, None] > 0.0, nails - own, 0.0)
        kept = np.zeros_like(own)
        last = np.zeros(3)

        for at in range(len(own)):
            last = offset[at] if weight[at] > 0.0 else last * 0.9
            kept[at] = last

        ahead = np.zeros(3)

        for at in range(len(own) - 1, -1, -1):
            ahead = offset[at] if weight[at] > 0.0 else ahead * 0.9
            kept[at] = kept[at] if weight[at] > 0.0 else kept[at] + ahead

        places[side] = own + kept
        places[side][:, 1] = np.maximum(places[side][:, 1], floor - 0.005)

    for index, pose in enumerate(poses):
        drop = max(short_of(pose.place(f"thigh_{side}"), places[side][index], rig) for side in SIDES)
        pose.shift((0.0, -drop, 0.0))

        for side in SIDES:
            pose.foot(side, places[side][index], turns[side][index])

    return poses


def thrown(name: str, poses: list) -> list:
    """What the feet do not see: the body over itself in the air, and no blade through the floor while he is on it."""
    leaves, lands = LEAPS[name][2]

    for index, pose in enumerate(poses):
        t = index * FPS / RATE
        pose.bend("pelvis", (1, 0, 0), pitch(name, t))

        if not leaves < t < lands:
            cleared([pose], BLADES["daggers"])

    return poses


def linked(sources: Sources, clips: dict) -> dict:
    """The way from where one blow stops to where the next is wound up, wherever one of these blows is at either end."""
    sources.libraries[RUSH] = Glb(CLIPS / "knight_rush.glb")
    made = {}

    def posed(name: str, frame: float) -> Pose:
        if name in clips:
            return clips[name][round(frame * RATE / FPS)]

        return sources.at(RUSH if name == RUSH else "boss_knight", name, frame)

    for before, followers in CHAINS.items():
        for name in followers:
            wound, skipped = WOUND[name]
            made[f"{name}_from_{before}"] = joined(posed(before, STOP[before]), posed(name, wound), (wound - skipped) / FPS)

    return made


def built(name: str) -> tuple:
    """One blow, from its poses to the feet; and what it measures."""
    sources = Sources()
    seconds, cuts = (BLOWS if name in BLOWS else LEAPS)[name][:2]
    frames = [index * FPS / RATE for index in range(round(seconds * RATE / FPS) + 1)]

    if name in BLOWS:
        poses = cleared(footed(overlapped([composed(sources, name, t) for t in frames])), BLADES["daggers"])
    else:
        pose_at = LEAPS[name][3]
        poses = thrown(name, footed(overlapped([sources.grips(pose_at(sources, t)) for t in frames])))

    measured(sources.rig, name, poses, cuts)

    return name, [(pose.turns, pose.hips) for pose in poses]


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "knight_fangs.glb"
    sources = Sources()

    with Pool() as pool:
        clips = {name: [Pose(sources.rig, *kept) for kept in poses] for name, poses in pool.map(built, [*BLOWS, *LEAPS], 1)}

    clips |= linked(sources, clips)
    write(out, sources.rig, clips)
    print(out, f"{out.stat().st_size / 1e6:.2f} MB", len(LEGS))


if __name__ == "__main__":
    main()
