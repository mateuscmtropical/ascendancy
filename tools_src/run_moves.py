"""The run (W) and the sprint (Shift+W), unarmed, with sword and buckler and behind the raised buckler, written as
key poses in the channels of tools_src/sword_rig.py and baked by build_melee_animations.py.

Studied side by side with Elden Ring and Devil May Cry 5 frame by frame (docs/review/corrida_referencias.md): the
run keeps the chest up with the trunk a little forward, the fists swing low (from beside the hip to the lower chest)
and the knees stay springy, not crouched; the sprint leans the whole trunk well forward, the arms pump from behind
the hip to the chin and the heel kicks up high. Armed, the sword hangs low by the right hip with the blade trailing
back and down, the buckler swings loose at the left side; sprinting, the sword trails straight back and the buckler
arm pumps.

Every clip is one cycle of two steps; the phase runs 0..1 with the left foot landing at 0 and the right one at 0.5.
A channel is a short list of (phase, value) keys over the cycle, eased between them and wrapped round so the loop
closes (sword_rig.eased never overshoots: a swing slows into each end). Arms, chest and head key a little after the
legs (overlap: the body drives, the arms follow, the head trails). The feet are written apart (foot_at): flat on the
ground from contact to toe-off they slide back at exactly the speed the game runs at (GAITS[...].speed), so at the
game's pace (PlayerController.ANIMATION_SPEED_BY_STANCE = 1) the planted foot does not slip; in the air they swing
forward along a curve that leaves and lands with the ground's speed, the heel kicking up behind.
"""

import math
from dataclasses import dataclass

from mathutils import Vector

from sword_rig import P, T, eased, turned

ARM_CHANNELS = ("sword", "blade", "elbow_r", "shield", "face", "elbow_l")
DIRECTION_CHANNELS = ("blade", "face")
# where each wrist swings round, in chest space (about the shoulder): the swing is an arc, not a chord
SWING_PIVOTS = {"sword": P(0.17, 0.0, 0.0), "shield": P(-0.17, 0.0, 0.0)}


@dataclass(frozen=True)
class Gait:
    """One gait: how long the cycle is, how fast the ground passes, how the feet and the body move."""

    seconds: float  # one cycle, two steps (a whole number of frames at 30 a second)
    speed: float  # m/s the planted foot slides back at: the body's speed in the game
    contact_share: float  # share of the cycle each foot is on the ground (the rest is swing)
    reach: float  # how far ahead of its rest place the ball of the foot lands (m)
    lift: float  # how high the ball of the foot rises behind as the heel kicks up (m)
    toe_off_pitch: float  # degrees the heel is up about the ball when the foot leaves the ground
    kick_pitch: float  # degrees the foot points down at the top of the heel kick
    inward: float  # how far each foot lands in toward the middle line (m)
    pelvis_low: float  # pelvis drop at mid-stance (m, below the rest pose)
    pelvis_high: float  # pelvis drop at the top of the flight
    pelvis_forward: float
    pelvis_sway: float  # sideways over the planted foot (m)
    hips_turn: float  # degrees the hips turn with the leg that reaches
    hips_lean: float
    hips_roll: float  # the swing side's hip dips
    chest_turn: float  # degrees the shoulders turn against the hips
    chest_lean: float
    chest_dip: float  # extra lean as the body lands
    head_lean: float


RUN = Gait(
    seconds=0.7, speed=5.2, contact_share=0.24, reach=0.37, lift=0.30, toe_off_pitch=40.0, kick_pitch=70.0,
    inward=0.03, pelvis_low=0.07, pelvis_high=0.02, pelvis_forward=0.0, pelvis_sway=0.015, hips_turn=9.0,
    hips_lean=8.0, hips_roll=3.0, chest_turn=8.0, chest_lean=14.0, chest_dip=2.5, head_lean=-6.0,
)
SPRINT = Gait(
    seconds=0.6, speed=8.2, contact_share=0.18, reach=0.36, lift=0.42, toe_off_pitch=50.0, kick_pitch=85.0,
    inward=0.04, pelvis_low=0.09, pelvis_high=0.04, pelvis_forward=0.03, pelvis_sway=0.012, hips_turn=11.0,
    hips_lean=18.0, hips_roll=3.0, chest_turn=11.0, chest_lean=30.0, chest_dip=3.0, head_lean=0.0,
)

# Phase the arms and the head lag the legs by (share of the cycle): the swing peaks just after the foot lands.
ARM_LAG = 0.04
HEAD_LAG = 0.05
CHEST_LAG = 0.02

# Arms of the unarmed run, at the two ends of the swing, the right one forward (left foot ahead) and back; the left
# arm mirrors them half a cycle later. Fists relaxed: forward at the lower chest, back beside the hip.
FIST_RUN = {
    "forward": {"sword": P(0.09, 0.24, -0.28), "blade": P(-0.3, 0.35, 1.0), "elbow_r": P(0.3, -1.0, -0.5)},
    "back": {"sword": P(0.21, -0.17, -0.40), "blade": P(-0.15, 1.0, 0.35), "elbow_r": P(0.3, -1.0, 0.3)},
}
# sprinting the fists pump from behind the hip to the chin, elbows at about a right angle
FIST_SPRINT = {
    "forward": {"sword": P(0.07, 0.30, -0.06), "blade": P(-0.3, 0.2, 1.0), "elbow_r": P(0.3, -1.0, -0.7)},
    "back": {"sword": P(0.22, -0.30, -0.34), "blade": P(-0.15, 1.0, 0.5), "elbow_r": P(0.3, -1.0, 0.6)},
}
# Armed run, as Elden Ring's one-handed run: the sword hand low by the right hip, swinging a little, the blade
# trailing back and down; the buckler loose at the left side, facing out, swinging opposite.
SWORD_RUN = {
    "forward": {"sword": P(0.25, 0.10, -0.45), "blade": P(0.15, -0.8, -0.55), "elbow_r": P(0.4, -1.0, 0.0)},
    "back": {"sword": P(0.26, -0.08, -0.47), "blade": P(0.15, -0.75, -0.65), "elbow_r": P(0.4, -1.0, 0.2)},
}
BUCKLER_RUN = {
    "forward": {"shield": P(-0.25, 0.13, -0.40), "face": P(-1.0, 0.25, -0.05), "elbow_l": P(-0.4, -1.0, -0.2)},
    "back": {"shield": P(-0.27, -0.10, -0.44), "face": P(-1.0, -0.1, -0.1), "elbow_l": P(-0.4, -1.0, 0.2)},
}
# Armed sprint: the sword arm drawn back, the blade straight back over the ground (keyed down in chest space: the
# chest leans 30 degrees, which tilts its backward up); the buckler arm pumps.
SWORD_SPRINT = {
    "forward": {"sword": P(0.25, -0.02, -0.46), "blade": P(0.1, -1.0, -1.05), "elbow_r": P(0.4, -1.0, 0.3)},
    "back": {"sword": P(0.25, -0.20, -0.44), "blade": P(0.1, -1.0, -0.95), "elbow_r": P(0.4, -1.0, 0.5)},
}
BUCKLER_SPRINT = {
    "forward": {"shield": P(-0.09, 0.28, -0.10), "face": P(-0.7, 0.6, 0.3), "elbow_l": P(-0.3, -1.0, -0.7)},
    "back": {"shield": P(-0.23, -0.26, -0.36), "face": P(-1.0, -0.2, 0.0), "elbow_l": P(-0.3, -1.0, 0.6)},
}
# Shield up while running: the guard of sword_moves.BLOCK rides on the run's trunk.
BLOCK_ARMS = {
    "shield": P(-0.22, 0.27, 0.08), "face": P(-0.55, 0.8, 0.1), "elbow_l": P(-0.5, -0.2, -1.0),
    "sword": P(0.28, -0.06, -0.42), "blade": P(0.05, 0.9, -0.2), "elbow_r": P(0.5, -1.0, 0.1),
}


def mirrored(arm: dict) -> dict:
    """The other arm's channels: right and left swapped across the middle line."""
    names = {"sword": "shield", "blade": "face", "elbow_r": "elbow_l"}
    flip = Vector((-1.0, 1.0, 1.0))

    return {names[channel]: value * flip for channel, value in arm.items()}


def swing(ends: dict, lag: float) -> dict:
    """Keys of an arm that is forward at phase `lag` and back half a cycle later."""
    return {channel: [(lag, ends["forward"][channel]), (lag + 0.5, ends["back"][channel])] for channel in ends["forward"]}


def fists(ends: dict) -> dict:
    """Both fists of the unarmed gait: the right one forward as the left foot lands, the left one half a cycle on."""
    right = swing(ends, ARM_LAG)
    left = swing({end: mirrored(arm) for end, arm in ends.items()}, ARM_LAG + 0.5)

    return {**right, **left}


def armed(sword: dict, buckler: dict) -> dict:
    return {**swing(sword, ARM_LAG), **swing(buckler, ARM_LAG + 0.5)}


def held(arms: dict) -> dict:
    return {channel: [(0.0, value)] for channel, value in arms.items()}


def trunk(gait: Gait) -> dict:
    """Keys of the pelvis, hips, chest and head: low on the planted leg, high in the flight, twice a cycle; the hips
    turn with the reaching leg and the shoulders against them, once a cycle."""
    mid_stance = gait.contact_share / 2.0
    flight = mid_stance + 0.25
    low, high = (P(0.0, gait.pelvis_forward, -drop) for drop in (gait.pelvis_low, gait.pelvis_high))
    lean = (gait.chest_lean + gait.chest_dip, gait.chest_lean)

    return {
        "pelvis": [
            (mid_stance, low + P(-gait.pelvis_sway, 0.0, 0.0)), (flight, high),
            (mid_stance + 0.5, low + P(gait.pelvis_sway, 0.0, 0.0)), (flight + 0.5, high),
        ],
        "hips": [
            (0.0, T(-gait.hips_turn, gait.hips_lean)), (mid_stance, T(0.0, gait.hips_lean, -gait.hips_roll)),
            (0.5, T(gait.hips_turn, gait.hips_lean)), (mid_stance + 0.5, T(0.0, gait.hips_lean, gait.hips_roll)),
        ],
        "chest": [
            (CHEST_LAG, T(gait.chest_turn, lean[1])), (mid_stance + CHEST_LAG, T(0.0, lean[0])),
            (CHEST_LAG + 0.5, T(-gait.chest_turn, lean[1])), (mid_stance + CHEST_LAG + 0.5, T(0.0, lean[0])),
        ],
        "head": [
            (HEAD_LAG + mid_stance, T(0.0, gait.head_lean + 1.5)), (HEAD_LAG + flight, T(0.0, gait.head_lean)),
            (HEAD_LAG + mid_stance + 0.5, T(0.0, gait.head_lean + 1.5)), (HEAD_LAG + flight + 0.5, T(0.0, gait.head_lean)),
        ],
    }


def wrapped(keys: list, phase: float, channel: str) -> Vector:
    """A channel's value at a phase, its keys repeated a cycle before and after so the loop closes smoothly."""
    keys = sorted(((at % 1.0, value) for at, value in keys), key=lambda key: key[0])
    around = [(at - 1.0, value) for at, value in keys] + keys + [(at + 1.0, value) for at, value in keys]

    if len(keys) == 1:
        return keys[0][1].copy()

    if channel in SWING_PIVOTS:
        pivot = SWING_PIVOTS[channel]
        return pivot + turned([(at, value - pivot) for at, value in around], phase)

    return turned(around, phase) if channel in DIRECTION_CHANNELS else eased(around, phase)


def hermite(start: float, end: float, leaving: float, landing: float, s: float) -> float:
    """From start to end over s in 0..1, leaving and arriving with the given slopes."""
    return (start * (2 * s**3 - 3 * s**2 + 1) + leaving * (s**3 - 2 * s**2 + s) + end * (-2 * s**3 + 3 * s**2)
            + landing * (s**3 - s**2))


# Height of the foot (share of Gait.lift) and its pitch (share of Gait.kick_pitch) along the swing (0: toe-off,
# 1: contact): up fast behind as the heel kicks, forward under the knee, down flat to land.
# The keys before 0 and after 1 only set the slope there: the foot leaves and lands moving, not hovering.
SWING_LIFT = [(-0.1, -0.3), (0.0, 0.0), (0.12, 0.45), (0.32, 1.0), (0.62, 0.55), (0.88, 0.16), (1.0, 0.0), (1.1, -0.6)]
SWING_PITCH = [(0.0, None), (0.3, 1.0), (0.62, 0.3), (0.86, -0.12), (1.0, 0.0)]
# Share of the ground's speed the foot still has as it leaves and as it lands (ground speed matching): it is pulled
# back before it touches down, so it meets the ground already sliding with it.
SWING_LEAVE_SHARE = 0.45
SWING_LAND_SHARE = 0.7
# the heel starts to rise over this last share of the contact
HEEL_RISE_SHARE = 0.45


def foot_at(gait: Gait, phase: float, side: str) -> tuple:
    """(offset of the ball of the foot, sole turn) at a phase of this foot's own cycle (0: it lands)."""
    stride = gait.speed * gait.seconds * gait.contact_share
    toe_off = gait.reach - stride
    inward = P(gait.inward if side == "l" else -gait.inward, 0.0, 0.0)
    out = 4.0 if side == "l" else -4.0

    if phase < gait.contact_share:
        share = phase / gait.contact_share
        rise = max(0.0, (share - 1.0 + HEEL_RISE_SHARE) / HEEL_RISE_SHARE)

        return inward + P(0.0, gait.reach - stride * share, 0.0), T(out, gait.toe_off_pitch * rise * rise)

    s = (phase - gait.contact_share) / (1.0 - gait.contact_share)
    ground = -gait.speed * gait.seconds * (1.0 - gait.contact_share)
    forward = hermite(toe_off, gait.reach, ground * SWING_LEAVE_SHARE, ground * SWING_LAND_SHARE, s)
    lift = eased([(at, Vector((share,) * 3)) for at, share in SWING_LIFT], s).x * gait.lift
    pitch_keys = [(at, gait.toe_off_pitch if share is None else share * gait.kick_pitch) for at, share in SWING_PITCH]
    pitch = eased([(at, Vector((value,) * 3)) for at, value in pitch_keys], s).x

    return inward + P(0.0, forward, lift), T(out, pitch)


def pose_at(gait: Gait, channels: dict, phase: float) -> dict:
    pose = {channel: wrapped(keys, phase, channel) for channel, keys in channels.items()}

    for side, own_phase in (("l", phase), ("r", (phase + 0.5) % 1.0)):
        pose[f"foot_{side}"], pose[f"sole_{side}"] = foot_at(gait, own_phase, side)

    return pose


# clip: (gait, arm keys). The legs and the trunk of a gait are the same in all its clips (the shield run is the
# armed run's legs and trunk), so one pace per gait keeps every foot planted.
CLIPS = {
    "Run_Loop": (RUN, fists(FIST_RUN)),
    "Sprint_Loop": (SPRINT, fists(FIST_SPRINT)),
    "Run_Armed_Loop": (RUN, armed(SWORD_RUN, BUCKLER_RUN)),
    "Sprint_Armed_Loop": (SPRINT, armed(SWORD_SPRINT, BUCKLER_SPRINT)),
    "Block_Run_Loop": (RUN, held(BLOCK_ARMS)),
}
# clips whose hands are empty fists (the rest close the right hand on the sword grip)
UNARMED = {"Run_Loop", "Sprint_Loop"}


def poses(name: str, substeps: int, frames_per_second: int) -> list:
    """(frame, pose) of a clip, `substeps` keys per frame; the last pose is the first one again."""
    gait, arms = CLIPS[name]
    channels = {**trunk(gait), **arms}
    steps = round(gait.seconds * frames_per_second * substeps)

    return [(step / substeps, pose_at(gait, channels, step / steps)) for step in range(steps + 1)]


def cycle_frames(name: str, frames_per_second: int) -> float:
    return CLIPS[name][0].seconds * frames_per_second


assert all(math.isclose(gait.seconds * 30 % 1.0, 0.0, abs_tol=1e-9) for gait in (RUN, SPRINT)), "whole frames"
