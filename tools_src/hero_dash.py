"""The dash of the hero, posed whole: studied frame by frame on Genshin Impact (the way of moving only). In a tenth of a
second he drops to two thirds of his height, chest over the knee and arms flung back; then one kick stretches him into a
single long stride that he HOLDS, low over the floor, one leg folded under him and the other straight behind; no foot
changes until he comes out of it, already on the left foot of the sprint. With nothing asked he nails that foot and slides
to a stop. Only the last stride and the grips of the armed hands come from clips that exist (Quaternius, CC0).

The metres and the speed are not here: they are those of features/player/player_dodge.gd, that also cuts the clip at
RELEASES when he runs on.

Usage: python tools_src/hero_dash.py [out.glb]   (default art/animations/hero_dash.glb)
"""

import sys
from pathlib import Path

import numpy as np

from clip_poses import RATE, SIDES, Pose, Rig, about, ease, slerp, times, write
from clip_sheet import ROOT, Glb
from great_steps import laid_over, over_the_sword
from twin_pose import blade_of, held, rested, through, way_of

CLIPS = ROOT / "art/animations"
SECONDS = 0.6
RELEASES = 0.36
# the seconds of the poses between which he moves
DOWN, KICKS, STRETCHED, HOLDS, LANDS = 0.06, 0.105, 0.165, 0.28, RELEASES
# the frame (30 a second) of the sprint with the left foot furthest ahead: PHASES of features/player/stride_tree.gd
STRIDE = 0.913 * 20.0
ARMS = ["clavicle", "upperarm", "lowerarm", "hand"]
# clip, the sprint its hands come from, how much of the arms is that of the sprint: (right, left)
GRIPS = {
    "Dash": ("ual1", "Sprint_Loop", (0.0, 0.0)),
    "Dash_Armed": ("melee", "Sprint_Armed_Loop", (0.0, 0.75)),
    "Dash_Armed_Free": ("melee", "Sprint_Armed_Free_Loop", (0.0, 0.0)),
    "Dash_Armed_2H": ("melee", "Sprint_Armed_2H_Loop", (1.0, 1.0)),
    "Dash_Shield_2H": ("melee", "Sprint_Shield_2H_Loop", (1.0, 1.0)),
    "Dash_Dual": ("twin", "Sprint_Dual_Loop", (0.0, 0.0)),
    "Dash_Dual_Spears": ("twin", "Sprint_Dual_Spears_Loop", (0.0, 0.0)),
    "Dash_Great": ("great_steps", "Sprint_Loop", (1.0, 0.0)),
}

# At each second: hips (up, ahead), how far the chest is thrown over, the hips with it, turn of the chest to the left,
# ankle of each foot from the middle of the hips on the floor (side, up, ahead), how far its toes hang, and how far
# back the hands are. The two poses of the held stride differ a little: he is never a statue.
KEYS = (
    (0.0, (0.72, 0.0), 0.75, 0.25, 0.1, (0.13, 0.09, 0.2), 0.0, (-0.14, 0.14, -0.3), 0.5, 0.6),
    (DOWN, (0.52, 0.06), 1.15, 0.45, 0.18, (0.14, 0.09, 0.26), 0.0, (-0.16, 0.17, -0.42), 0.75, 1.0),
    (KICKS, (0.53, 0.12), 1.12, 0.52, 0.1, (0.13, 0.12, 0.1), 0.2, (-0.14, 0.18, -0.6), 0.95, 1.0),
    (STRETCHED, (0.71, 0.1), 1.12, 0.56, -0.22, (0.1, 0.4, -0.02), 0.75, (-0.09, 0.3, -0.74), 1.35, 1.0),
    (HOLDS, (0.73, 0.06), 1.0, 0.5, -0.26, (0.1, 0.36, 0.1), 0.5, (-0.09, 0.34, -0.72), 1.4, 0.85),
    (LANDS, (0.78, 0.03), 0.66, 0.3, -0.2, (0.09, 0.16, 0.4), -0.2, (-0.09, 0.36, -0.6), 1.3, 0.3),
    (0.43, (0.7, -0.1), 0.34, 0.16, -0.12, (0.12, 0.09, 0.36), 0.0, (-0.13, 0.17, -0.44), 0.7, 0.25),
    (0.5, (0.74, -0.08), 0.22, 0.1, -0.05, (0.13, 0.09, 0.27), 0.0, (-0.14, 0.12, -0.26), 0.3, 0.1),
    (SECONDS, (0.86, -0.02), 0.08, 0.03, 0.0, (0.13, 0.09, 0.14), 0.0, (-0.13, 0.09, -0.12), 0.0, 0.0),
)


# With a weapon in each hand: both arms alike, the hand from its shoulder, where the elbow points and where the blade does,
# each (out to its own side, up, ahead). Two swords stream behind him and come round his sides to where they rest (the
# last of each, from twin.glb); two spears stay level beside him, the points ahead.
OUT, ASIDE = (0.95, 0.0, 0.1), (0.6, 0.1, -0.8)
TWIN_ARMS = {
    "Dash_Dual": ("Rest_Loop", (
        (0.0, ((0.19, -0.33, -0.2), OUT, (0.52, -0.16, -0.82))), (DOWN, ((0.23, -0.12, -0.38), OUT, (0.52, -0.06, -0.85))),
        (STRETCHED, ((0.21, -0.16, -0.41), OUT, (0.42, -0.08, -0.9))), (HOLDS, ((0.21, -0.2, -0.39), OUT, (0.46, -0.12, -0.88))),
        (LANDS, ((0.18, -0.33, -0.2), OUT, (0.53, -0.17, -0.82))), (0.44, ((0.34, -0.36, -0.02), OUT, (0.96, -0.24, -0.1))),
        (0.51, ((0.28, -0.42, 0.08), ASIDE, (0.78, -0.4, 0.46))),
    )),
    "Dash_Dual_Spears": ("Rest_Spears_Loop", (
        (0.0, ((0.2, -0.38, -0.1), ASIDE, (0.11, -0.04, 1.0))), (DOWN, ((0.23, -0.2, -0.24), ASIDE, (0.1, 0.03, 1.0))),
        (STRETCHED, ((0.22, -0.28, -0.2), ASIDE, (0.1, 0.06, 1.0))), (HOLDS, ((0.22, -0.3, -0.16), ASIDE, (0.1, 0.04, 1.0))),
        (LANDS, ((0.2, -0.39, -0.04), ASIDE, (0.11, -0.02, 1.0))), (0.47, ((0.2, -0.42, 0.06), ASIDE, (0.1, -0.1, 1.0))),
    )),
}
# The great sword, in the right hand alone: it streams behind him, drags as he lands and goes up to his shoulder.
GREAT = "Dash_Great"
GREAT_ARM = (
    (0.0, ((0.22, -0.38, -0.12), OUT, (0.3, -0.36, -0.88))), (DOWN, ((0.24, -0.14, -0.36), OUT, (0.34, -0.1, -0.93))),
    (STRETCHED, ((0.22, -0.16, -0.4), OUT, (0.3, -0.08, -0.95))), (HOLDS, ((0.22, -0.22, -0.36), OUT, (0.32, -0.14, -0.93))),
    (LANDS, ((0.24, -0.36, -0.16), OUT, (0.46, -0.3, -0.83))), (0.47, ((0.26, -0.24, 0.12), ASIDE, (0.7, 0.4, -0.55))),
)


def between_keys(t: float) -> list:
    """The numbers of KEYS at t, passing through each one without stopping at it (a monotone cubic)."""
    seconds = np.array([key[0] for key in KEYS])
    table = np.array([np.hstack([np.ravel(value) for value in key[1:]]) for key in KEYS])
    slopes = np.diff(table, axis=0) / np.diff(seconds)[:, None]
    tangents = np.vstack([slopes[:1], np.zeros((len(KEYS) - 2, table.shape[1])), slopes[-1:] * 0.0])

    for at in range(1, len(KEYS) - 1):
        one, other = slopes[at - 1], slopes[at]
        same = one * other > 0.0
        tangents[at] = np.where(same, 2.0 * one * other / np.where(same, one + other, 1.0), 0.0)

    at = int(np.clip(np.searchsorted(seconds, t, "right") - 1, 0, len(KEYS) - 2))
    span = seconds[at + 1] - seconds[at]
    share = float(np.clip((t - seconds[at]) / span, 0.0, 1.0))
    square, cube = share**2, share**3

    return list(
        (2 * cube - 3 * square + 1) * table[at] + (cube - 2 * square + share) * span * tangents[at]
        + (3 * square - 2 * cube) * table[at + 1] + (cube - square) * span * tangents[at + 1]
    )


def flung(pose: Pose, side: str, far: float, share: float, has_sword: bool = False) -> Pose:
    """The arm behind him, long, close to the body, the palm in: the blade, if there is one, streams after it, and comes back
    ahead around his side (straight down its point went into the floor)."""
    way = 1.0 if side == "l" else -1.0
    near = 1.0 - far
    spot = np.array(((0.2 - 0.04 * near) * way, -0.2 - 0.24 * near, -0.47 * far + 0.12 * near))
    out = 0.06 + (2.6 * max(far * near, 0.0) if has_sword else 0.0)
    held = pose.copy()
    # the shoulders of the sprint are up by the ears
    held.turns[held.rig.at[f"clavicle_{side}"]] = held.rig.turns[held.rig.at[f"clavicle_{side}"]]
    held.touch()
    held.hand(side, held.place(f"upperarm_{side}") + spot, (0.6 * way, 0.2, -0.5), (out * way, -0.16 - 0.4 * near, -far + 0.5 * near))

    return pose.mixed(held, share, pose.rig.children(f"clavicle_{side}"))


def streaming(pose: Pose, keys: tuple, t: float, sides: tuple = SIDES) -> Pose:
    """Both arms, or one of them, as in TWIN_ARMS."""
    for side in sides:
        where, elbow, blade = through(keys, t) * (way_of(side), 1.0, 1.0)
        rested(pose, side)
        held(pose, side, pose.place(f"upperarm_{side}") + where, elbow, blade)

    return pose


def resting(rest: Pose, side: str = "l", elbow: tuple = (0.5, 0.0, -0.8)) -> tuple:
    """Where the hands rest, as TWIN_ARMS tells it."""
    out = (way_of(side), 1.0, 1.0)

    return (rest.place(f"hand_{side}") - rest.place(f"upperarm_{side}")) * out, elbow, blade_of(rest, side)[1] * out


def posed(rig: Rig, stride: Pose, kept: tuple, t: float, has_sword: bool = False) -> Pose:
    up, ahead, over, tilt, turn, *left, left_tip, right_side, right_up, right_ahead, right_tip, far = between_keys(t)
    rest_places, rest = rig.rest_world
    hips = rig.at["pelvis"]
    pose = stride.copy()
    # everything below the arms is written, not mixed
    pose.shift(np.array((0.0, up, ahead)) - pose.place("pelvis"))
    pose.lay("pelvis", times(about((0, 1, 0), -turn * 0.7), times(about((1, 0, 0), tilt), rest[hips])))

    for bone, part in (("spine_01", 0.45), ("spine_02", 0.75), ("spine_03", 1.0), ("neck_01", 0.6), ("Head", 0.4)):
        lean = times(about((0, 1, 0), turn * part if bone.startswith("spine") else 0.0), about((1, 0, 0), over * part + tilt * (1.0 - part) * 0.4))
        pose.lay(bone, times(lean, rest[rig.at[bone]]))

    for side, ankle, tip in (("l", left, left_tip), ("r", (right_side, right_up, right_ahead), right_tip)):
        pose.foot(side, np.array(ankle), times(about((1, 0, 0), tip), rest[rig.at[f"foot_{side}"]]))
        # on the floor the toes stay flat under a heel that rises; in the air they hang with the foot
        flat = 1.0 - ease(ankle[1], 0.17, 0.3)
        ball = rig.at[f"ball_{side}"]
        hung = times(about((1, 0, 0), tip), rest[ball])
        pose.lay(f"ball_{side}", slerp(hung, rest[ball], flat))

    for side, share in zip(("r", "l"), kept):
        pose = flung(pose, side, far, 1.0 - share, has_sword and side == "r")

    return pose


def built(libraries: dict, rig: Rig, name: str) -> list:
    library, clip, kept = GRIPS[name]
    tracks = libraries[library].clip(clip)[0]
    stride = rig.pose(tracks, STRIDE)
    poses = []

    for index in range(round(SECONDS * RATE) + 1):
        poses.append(posed(rig, stride, kept, index / RATE, name != "Dash"))

    if name == GREAT:
        keys = (*GREAT_ARM, (SECONDS, resting(rig.pose(libraries[library].clip("Rest_Loop")[0], 0.0), "r", (0.5, -0.8, 0.2))))
        ends = keys[-2][0]

        return [laid_over(over_the_sword(streaming(pose, keys, index / RATE, ("r",))), ease(index / RATE, ends, SECONDS)) for index, pose in enumerate(poses)]

    if name not in TWIN_ARMS:
        return poses

    rest, keys = TWIN_ARMS[name]
    keys += ((SECONDS, resting(rig.pose(libraries[library].clip(rest)[0], 0.0))),)

    return [streaming(pose, keys, index / RATE) for index, pose in enumerate(poses)]


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "hero_dash.glb"
    libraries = {name: Glb(CLIPS / f"{name}.glb") for name in ("ual1", "melee", "twin", "great_steps")}
    # the same skeleton, in a file with nothing but it: ual1 brings a mesh along
    rig = Rig(Glb(CLIPS / "boss_knight.glb"))
    clips = {name: built(libraries, rig, name) for name in GRIPS}

    for pose, t in ((clips["Dash"][round(t * RATE)], t) for t in (0.0, DOWN, KICKS, STRETCHED, HOLDS, LANDS, 0.43, SECONDS)):
        lowest = min(pose.place(f"ball_{side}")[1] for side in SIDES)
        print(f"{t:.3f} s: head {pose.place('Head')[1]:.2f} m, hips {pose.place('pelvis')[1]:.2f} m, lowest toe {lowest:.3f} m")

    write(out, rig, clips)
    print(out, f"{out.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
