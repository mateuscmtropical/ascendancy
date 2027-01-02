"""The walk, the run and the sprint of the hero with every hold but two weapons and a great sword (dual_steps.py,
great_steps.py have theirs): a man in armour, after the knight of Elden Ring seen frame by frame from the side and from
behind (the owner, 2027-01-02: "não tem nada haver com a corrida de armadura que o elden ring tem"); the way of moving only.

The clips he had (Quaternius, CC0) turn the chest 38 degrees to either side at every step under arms that go with it: the
blade passed before his face, two hands on a hilt crossed over the chest, and both feet came down on one line. A man who
carries steel goes otherwise: thrown a little ahead from the hips, the feet as wide as them, the weight seen going from one to
the other, the shoulders rolling with it more than they turn, and the arms away from the ribs, swinging from the shoulder.
A blade hangs low and ahead of its hand, never before the face; what both hands hold stays at the hip and rides.

Built into art/animations/hero_moves.glb by tools_src/hero_moves.py.
"""

import numpy as np

from buckler_arm import over_the_knees
from clip_poses import SIDES, Pose, Rig, about, back, carried, slerp, times
from dual_gait import Arm, Carriage, Walk, running, wave
from dual_steps import WALK_PHASE, WALK_SECONDS
from great_steps import chest_of
from hero_strides import RATE, RUN, SPRINT, posed
from twin_pose import held

WALK = Walk(metres=1.6, stands=0.61, lands=0.5, hips=(0.862, 0.019, 0.036), square=-3, turn=7, lean=4, drop=4, feet=(0.118, 10))
GAITS = {"Walk": None, "Run": RUN, "Sprint": SPRINT}
TRUNKS = {
    "Walk": dict(lean=6, square=-5, tilt=1, turn=7, side=4, nod=1, shrug=4),
    "Run": dict(lean=15, square=-4, tilt=1, turn=13, side=7, nod=3, shrug=9),
    "Sprint": dict(lean=20, square=-3, tilt=1, turn=15, side=6, nod=3, shrug=10),
}
# An arm with nothing in its hand, and one with a blade
FREE = {
    "Walk": Arm(swing=(0, 17, 0.03), ahead=(-4, 0, 0), out=(21, 2, 0), inward=(12, 0, 0), bend=(24, 9, 0.08), under=(14, 4, 0.1)),
    "Run": Arm(swing=(0, 32, 0.02), ahead=(-6, 0, 0), out=(28, 4, 0), inward=(26, 0, 0), bend=(76, 12, 0), under=(20, 4, 0)),
    "Sprint": Arm(swing=(0, 42, 0.02), ahead=(-8, 0, 0), out=(28, 4, 0), inward=(26, 0, 0), bend=(84, 14, 0), under=(20, 4, 0)),
}
BLADE = {
    "Walk": Arm(swing=(0, 10, 0.03), ahead=(-20, 0, 0), out=(23, 2, 0), inward=(8, 0, 0), bend=(24, 6, 0.08), thumb=(-6, 0, 0), under=(26, 4, 0.1)),
    "Run": Arm(swing=(0, 23, 0.02), ahead=(-17, 0, 0), out=(36, 4, 0), inward=(30, 0, 0), bend=(42, -12, 0), thumb=(-40, 15, 0.04), under=(40, 4, 0)),
    "Sprint": Arm(swing=(0, 27, 0.02), ahead=(-28, 0, 0), out=(40, 4, 0), inward=(28, 0, 0), bend=(46, -12, 0), thumb=(-34, 15, 0.04), under=(38, 4, 0)),
}


class Gripped:
    """Both hands on one thing: where the right one is from the middle of the shoulders (to his left, up, ahead) and where the
    thing points, both as the chest goes; rides: how far it goes with each step (m, and of a length of 1)."""

    def __init__(self, where: tuple, way: tuple, rides: tuple, elbow: tuple = (-0.7, -0.7, -0.3)):
        self.where, self.way, self.rides, self.elbow = where, way, rides, elbow


SWORD = {
    "Walk": Gripped((-0.03, -0.37, 0.29), (-0.28, 0.42, 0.86), (0.012, 0.03)),
    "Run": Gripped((-0.06, -0.37, 0.27), (-0.45, 0.32, 0.83), (0.03, 0.07)),
    "Sprint": Gripped((-0.08, -0.35, 0.24), (-0.55, 0.24, 0.8), (0.035, 0.08)),
}
# a heavy head is carried up, over the outside of his right shoulder
HEAVY = {
    "Walk": Gripped((-0.07, -0.31, 0.28), (-0.5, 0.83, 0.1), (0.01, 0.025)),
    "Run": Gripped((-0.08, -0.32, 0.27), (-0.62, 0.78, 0.02), (0.025, 0.05)),
    "Sprint": Gripped((-0.09, -0.3, 0.25), (-0.68, 0.73, -0.04), (0.03, 0.06)),
}


class Hold:
    """What each arm does: a table of arms, a table of Gripped, or "clip", as the clip it had holds it. grip: the standing clip
    the hands are closed as."""

    def __init__(self, library: str, grip: str, left, right):
        self.library, self.grip, self.left, self.right = library, grip, left, right


# how much of the swing an arm had in its clip is left to it
KEPT = 0.3
# end of the names: (names of the three steps, hold)
HOLDS = {
    ("Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop"): Hold("ual1", "Idle_Loop", FREE, FREE),
    ("Walk_Armed_Free_Loop", "Run_Armed_Free_Loop", "Sprint_Armed_Free_Loop"): Hold("melee", "Idle_Armed_Free_Loop", FREE, BLADE),
    ("Walk_Armed_Loop", "Run_Armed_Loop", "Sprint_Armed_Loop"): Hold("melee", "Idle_Armed_Loop", "clip", BLADE),
    ("Walk_Armed_2H_Loop", "Run_Armed_2H_Loop", "Sprint_Armed_2H_Loop"): Hold("melee", "Idle_Armed_2H_Loop", SWORD, SWORD),
    ("Walk_Heavy_2H_Loop", "Run_Heavy_2H_Loop", "Sprint_Heavy_2H_Loop"): Hold("melee", "Idle_Heavy_2H_Loop", HEAVY, HEAVY),
    ("Walk_Shield_2H_Loop", "Run_Shield_2H_Loop", "Sprint_Shield_2H_Loop"): Hold("melee", "Idle_Shield_2H_Loop", "clip", "clip"),
    ("Block_Walk_Loop", "Block_Run_Loop"): Hold("melee", "Blocking_Loop", "clip", "clip"),
    ("Block_Walk_Shield_2H_Loop", "Block_Run_Shield_2H_Loop"): Hold("melee", "Blocking_Loop", "clip", "clip"),
}


def gripped(pose: Pose, grip: Pose, told: Gripped, stride: float) -> Pose:
    """Both hands on it, the left one where the grip has it against the right one."""
    chest = chest_of(pose)
    down, side = wave(2.0 * stride, 0.3), wave(stride, 0.15)
    middle = (pose.place("upperarm_l") + pose.place("upperarm_r")) / 2.0
    where = np.array(told.where) + np.array((0.7 * side, -down, 0.5 * side)) * told.rides[0]
    way = np.array(told.way) + np.array((side, 0.6 * down, 0.0)) * told.rides[1]
    held(pose, "r", middle + carried(chest, where), carried(chest, np.array(told.elbow)), carried(chest, way))
    # the other hand, as the grip has it from the right one
    gone = times(pose.turn("hand_r"), back(grip.turn("hand_r")))
    hand = pose.place("hand_r") + carried(gone, grip.place("hand_l") - grip.place("hand_r"))
    pose.reach(("upperarm_l", "lowerarm_l", "hand_l"), hand, carried(chest, np.array((0.8, -0.6, -0.1))))

    return pose.lay("hand_l", times(gone, grip.turn("hand_l")))


def as_the_clip(pose: Pose, side: str, ends: dict, stride: float) -> Pose:
    """That arm as the clip it had holds it on the chest, with a little of its swing."""
    share = 0.5 - 0.5 * KEPT * wave(stride, 0.0 if side == "l" else 0.5)

    for name in pose.rig.children(f"clavicle_{side}"):
        index = pose.rig.at[name]
        pose.turns[index] = slerp(ends["r"].turns[index], ends["l"].turns[index], share)

    pose.touch()

    return pose


def fingers(pose: Pose, grip: Pose) -> Pose:
    for side in SIDES:
        for name in pose.rig.children(f"hand_{side}")[1:]:
            pose.turns[pose.rig.at[name]] = grip.turns[pose.rig.at[name]]

    pose.touch()

    return pose


def steps(libraries: dict, rig: Rig) -> dict:
    """{name: poses} of every step, a whole cycle and its first pose again."""
    made = {}

    for names, hold in HOLDS.items():
        library = libraries[hold.library]
        grip = rig.pose(library.clip(hold.grip)[0], 0.0)

        for name, step in zip(names, GAITS):
            made[name] = stepped(rig, library.clip(name)[0], grip, hold, step)

            if hold.left == "clip" and hold.right is BLADE:
                made[name] = over_the_knees(made[name][:-1], True)
                made[name].append(made[name][0])

    return made


def stepped(rig: Rig, tracks: dict, grip: Pose, hold: Hold, step: str) -> list:
    gait = GAITS[step]
    seconds, phase = (gait.seconds, gait.phase) if gait else (WALK_SECONDS, WALK_PHASE)
    frames = round(seconds * RATE)
    arms = {side: told[step] if told in (FREE, BLADE) else FREE[step] for side, told in (("l", hold.left), ("r", hold.right))}
    way = Carriage(arms=arms, **TRUNKS[step])
    # the clip it had with each arm furthest ahead: the left one goes with the right foot
    ends = {side: rig.pose(tracks, ((phase + half) % 1.0) * seconds * 30.0) for side, half in (("l", 0.5), ("r", 0.0))}
    poses = []

    for index in range(frames):
        stride = index / frames - phase

        if gait:
            pose = running(posed(rig, rig.pose(tracks, index / RATE * 30.0), gait, stride), grip, gait, stride, way)
        else:
            pose = WALK.posed(rig, grip, stride, way)

        for side, told in (("l", hold.left), ("r", hold.right)):
            if told == "clip":
                as_the_clip(pose, side, ends, stride)

        if hold.right in (SWORD, HEAVY):
            gripped(pose, grip, hold.right[step], stride)

        poses.append(fingers(pose, grip) if "clip" not in (hold.left, hold.right) else pose)

    return poses + poses[:1]
