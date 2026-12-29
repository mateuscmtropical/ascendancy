"""The run of the forsworn knight and his forsworn_rush, made out of clips that already exist (Quaternius, CC0):
the run is Sprint_Loop, thrown forward with the arms trailing; the rush is the coil and the sweep of Sword_Dash, the
flight of Sprint_Loop, and the leap and the landing of Sword_Heavy_Combo with the other arm in its mirror. What is ours:
when each part comes, how low he goes, both daggers in both cuts, feet nailed to the ground where they bear weight, and
the hips ahead of the chest, the chest ahead of the arms.

Usage: python tools_src/knight_rush.py [out.glb]   (default art/animations/knight_rush.glb)
Prints what the clips measure: feet that slide, blades under the ground, how far the points reach on each blow.
The seconds are held together with features/floor/knight_moves.gd by tests/unit/test_boss_knight.gd.
"""

import sys
from pathlib import Path

import numpy as np

from clip_poses import RATE, SIDES, Pose, Rig, about, between, carried, ease, slerp, times, unit, write
from clip_sheet import ROOT, Glb

CLIPS = ROOT / "art/animations"
FPS = 30.0
RUSH = "forsworn_rush"
# the run: seconds of a whole cycle, share of it each foot bears, metres the ground goes by under a foot that bears
RUN_SECONDS = 0.5333
SUPPORT = 11.0 / 32.0
RUN_GROUND = 0.98
# frames (30 a second) of the rush
LEAVES, LANDS, SWEEP, GATHERS, JUMPS, SLAM, RISES, ENDS = 6.0, 16.0, 18.0, 25.0, 29.5, 41.0, 59.0, 78.0
# where the blow before runs into it and where it runs into the next
COILED, STOPS = 6.0, 47.0
# from tools_src/knight_chains.py (which only Blender can read): the frame parting_cut stops at, and of each blow the rush
# runs into, the frame of its wound-up pose and how many of its frames are skipped
BEFORE = {"parting_cut": 33.0}
FOLLOWS = {"low_rake": (10, 5), "whirling_fangs": (11, 6), "drawn_judgement": (7, 0), "Dagger_Winded": (8, 0)}
# how many frames each part of the body comes after the hips
LATE = {"pelvis": -1.0, "spine_01": -0.6, "spine_02": -0.3, "spine_03": 0.0, "clavicle": 0.2, "upperarm": 0.5, "lowerarm": 0.8, "hand": 1.1}
TRUNK = ["spine_01", "spine_02", "spine_03", "neck_01", "Head"]
LEGS = [f"{bone}_{side}" for bone in ("thigh", "calf", "foot", "ball") for side in SIDES]
# metres over the floor the point of a blade stays, at least
LEAST_CLEAR = 0.07
# metres from the grip to the point of each weapon he holds
BLADES = {"daggers": 0.52, "sword": 1.415}


class Sources:
    def __init__(self) -> None:
        self.rig = Rig(Glb(CLIPS / "boss_knight.glb"))
        self.libraries = {name: Glb(CLIPS / f"{name}.glb") for name in ("ual1", "ual2", "melee", "boss_knight")}
        self.tracks = {}
        self.guard = self.at("boss_knight", "Dagger_Idle_Loop", 0.0)
        self.stride = run_pose(self, 0.45, "daggers")

    def at(self, library: str, clip: str, frame: float) -> Pose:
        if clip not in self.tracks:
            self.tracks[clip] = self.libraries[library].clip(clip)[0]

        return self.rig.pose(self.tracks[clip], frame)

    def grips(self, pose: Pose, sides: tuple = SIDES) -> Pose:
        """The fingers closed on the handles, as in his guard: the clips came with empty or other hands."""
        for side in sides:
            for name in self.rig.children(f"hand_{side}")[1:]:
                pose.turns[self.rig.at[name]] = self.guard.turns[self.rig.at[name]]

        pose.touch()

        return pose


def lean(pose: Pose, angle: float, look: float = 0.85) -> Pose:
    """The trunk thrown forward from the hips up, a part at each joint, the face still on the prey."""
    for bone, share in (("spine_01", 0.4), ("spine_02", 0.3), ("spine_03", 0.3)):
        pose.bend(bone, (1, 0, 0), angle * share)

    return pose.bend("neck_01", (1, 0, 0), -angle * look * 0.5).bend("Head", (1, 0, 0), -angle * look * 0.5)


def squared(pose: Pose, share: float, angle: float, look: float) -> Pose:
    """The chest turned back to the prey and thrown forward by angle (back, when below zero); the clip twists it away."""
    rest = pose.rig.rest_world[1]

    for bone, part in (("spine_01", 0.45), ("spine_02", 0.75), ("spine_03", 1.0), ("neck_01", 1.0 - look * 0.5), ("Head", 1.0 - look)):
        pose.lay(bone, slerp(pose.turn(bone), times(about((1, 0, 0), angle * part), rest[pose.rig.at[bone]]), share))

    return pose


def trailing(pose: Pose, side: str, sway: float, blade: tuple) -> Pose:
    """The arm flung back behind the shoulder, the blade streaming after it."""
    way = 1.0 if side == "l" else -1.0
    shoulder = pose.place(f"upperarm_{side}")
    target = shoulder + np.array((way * 0.17, -0.2 + 0.03 * sway, -0.43 + 0.05 * sway))

    return pose.hand(side, target, np.array((way * 0.55, 0.35, -0.5)), np.array((way * blade[0], blade[1], blade[2])))


def run_pose(sources: Sources, phase: float, weapon: str) -> Pose:
    # the source bears a foot for a quarter of the cycle: its two halves are stretched to bear for SUPPORT of it
    half, step = phase % 0.5, 0 if phase < 0.5 else 10
    bearing = half < SUPPORT
    frame = step + (half / SUPPORT * 5.0 if bearing else 5.0 + (half - SUPPORT) / (0.5 - SUPPORT) * 5.0)
    pose = sources.at("ual1", "Sprint_Loop", frame)
    pose.shift((0.0, -0.09, 0.05))
    pose.shift((0.022 * np.sin(2.0 * np.pi * phase), 0.0, 0.0))
    pose.bend("pelvis", (1, 0, 0), 0.22)
    lean(pose, 0.42)
    sway = np.sin(2.0 * np.pi * phase - 0.6)

    if weapon == "daggers":
        trailing(pose, "l", sway, (0.28, -0.12, -0.9))
        trailing(pose, "r", -sway, (0.28, -0.12, -0.9))
    else:
        trailing(pose, "l", sway, (0.3, -0.5, -0.6))
        trailing(pose, "r", -sway * 0.6, (0.34, 0.1, -0.9))

    rest_places, rest_turns = sources.rig.rest_world

    for side, offset in (("l", 0.0), ("r", 0.5)):
        own = (phase - offset) % 1.0
        ball = sources.rig.at[f"ball_{side}"]
        ankle = sources.rig.at[f"foot_{side}"]
        flat = rest_turns[ankle]
        arm = rest_places[ankle] - rest_places[ball]
        side_way = 0.075 if side == "l" else -0.075

        if own <= SUPPORT:
            share = own / SUPPORT
            roll = 0.75 * ease(share, 0.45, 1.0)
            place = np.array((side_way, rest_places[ball][1], RUN_GROUND * (0.45 - share)))
        else:
            share = (own - SUPPORT) / (1.0 - SUPPORT)
            # leaves and meets the ground at the pace of the ground, high behind, low in front
            pace = RUN_GROUND / SUPPORT * (1.0 - SUPPORT)
            start, end = -0.55 * RUN_GROUND, 0.45 * RUN_GROUND
            s, c = share, 1.0 - share
            z = start * (1 + 2 * s) * c * c + end * s * s * (3 - 2 * s) - pace * s * c * c + pace * s * s * c
            high = 0.225 * np.sin(np.pi * share ** 0.75) ** 1.5
            roll = 0.75 * (1.0 - ease(share, 0.25, 0.8)) + 0.45 * np.sin(np.pi * min(share / 0.6, 1.0)) - 0.25 * ease(share, 0.5, 0.8) * (1.0 - ease(share, 0.85, 1.0))
            place = np.array((side_way, rest_places[ball][1] + high, z))

        tip = about((1, 0, 0), roll)
        pose.foot(side, place + carried(tip, arm), times(tip, flat))
        pose.lay(f"ball_{side}", times(about((1, 0, 0), min(roll, 0.0) if own > SUPPORT else 0.0), rest_turns[ball]))

    return sources.grips(pose)


def key(t: float, start: float, end: float) -> float:
    return ease(t, start, end)


def mapped(t: float, *points: tuple) -> float:
    return float(np.interp(t, [point[0] for point in points], [point[1] for point in points]))


def body_at(sources: Sources, t: float) -> Pose:
    """Everything but the daggers of the left hand and where the feet are nailed."""
    dash = sources.at("ual2", "Sword_Dash", mapped(t, (0, 2.0), (5, 5.2), (14.5, 6.6), (SWEEP + 1.0, 12.0), (30, 20.0)))
    flight = sources.at("ual1", "Sprint_Loop", mapped(t, (5, 6.0), (10, 7.5), (16, 9.0)))
    heavy = sources.at("ual2", "Sword_Heavy_Combo", mapped(t, (22, 60.0), (GATHERS + 1, 64.0), (JUMPS, 67.0), (36, 75.0), (38.6, 76.6), (SLAM, 79.6), (46, 84.0), (RISES, 97.0), (ENDS - 5, 114.0), (ENDS, 118.0)))

    # the coil, wound to his left with both blades over the left hip
    pose = sources.guard.mixed(dash, key(t, 0.0, 4.5))
    # the flight: the legs split by the sprint, the trunk of his run, the left dagger trailing; the right stays wound
    flying = key(t, LEAVES - 0.5, LEAVES + 3.0) * (1.0 - key(t, LANDS - 3.0, LANDS + 0.5))
    pose = pose.mixed(flight, flying, [*LEGS, "pelvis"])
    pose = pose.mixed(sources.stride, flying, [*TRUNK, *sources.rig.children("clavicle_l")])
    pose.bend("pelvis", (1, 0, 0), 0.3 * flying).shift((0.0, -0.1 * flying, 0.0))
    pose = pose.mixed(heavy, key(t, 22.5, 27.5))

    return pose.mixed(sources.guard, key(t, ENDS - 9.0, ENDS))


def arms_at(sources: Sources, pose: Pose, t: float) -> Pose:
    """Both daggers in the second cut, where the clip has one sword: up over the head in the leap, crossed in the slam,
    flung back and left there while he is down."""
    risen = key(t, JUMPS - 2.5, 35.5)
    crossed = key(t, SLAM - 3.7, SLAM - 0.7)
    opened, flung = key(t, SLAM + 0.3, SLAM + 3.4), key(t, SLAM + 2.0, SLAM + 6.0)
    left = 1.0 - key(t, RISES - 1.0, RISES + 10.0)

    if risen == 0.0 or left == 0.0:
        return pose

    for side, way in (("l", 1.0), ("r", -1.0)):
        shoulder = pose.place(f"upperarm_{side}")
        arm = sources.rig.children(f"clavicle_{side}")
        sway = 0.035 * np.sin((t - SLAM) * 0.24)
        over = pose.copy().hand(side, shoulder + np.array((-way * 0.05, 0.47, -0.02)), (way * 0.9, 0.1, 0.25), (way * 0.12, 0.35, -0.9))
        cut = pose.copy().hand(side, shoulder + np.array((-way * 0.3, -0.24, 0.42)), (way * 0.9, 0.0, 0.05), (-way * 0.6, -0.4, 0.65))
        wide = pose.copy().hand(side, shoulder + np.array((way * 0.42, -0.2, 0.16)), (way * 0.4, 0.2, -0.5), (way * 0.9, 0.0, 0.42))
        thrown = pose.copy().hand(side, shoulder + np.array((way * 0.34, -0.14 + sway, -0.33)), (way * 0.6, 0.35, -0.3), (way * 0.55, 0.1, -0.8))
        pose = pose.mixed(over.mixed(cut, crossed, arm).mixed(wide, opened, arm).mixed(thrown, flung, arm), risen * left, arm)

    return pose


def tucked(pose: Pose, share: float) -> Pose:
    """In the air of the leap one knee drives up at the prey and the other heel is left behind."""
    if share == 0.0:
        return pose

    drawn = pose.copy()

    for side, ankle, tip in (("l", (0.02, -0.56, 0.1), 0.35), ("r", (-0.03, -0.55, -0.46), 1.05)):
        rest = pose.rig.rest_world[1][pose.rig.at[f"foot_{side}"]]
        drawn.foot(side, pose.place(f"thigh_{side}") + np.array(ankle), times(about((1, 0, 0), tip), rest))

    return pose.mixed(drawn, share, LEGS)


def composed(sources: Sources, t: float) -> Pose:
    pose = body_at(sources, t)
    # he goes lower than the clips: into the coil, onto the sweep, and down with the slam
    low = 0.05 * key(t, 0, 5) * (1 - key(t, 8, 12)) + 0.08 * key(t, SWEEP - 2, SWEEP + 2) * (1 - key(t, GATHERS - 1, JUMPS))
    low += 0.26 * key(t, SLAM - 1, SLAM + 2.5) * (1 - key(t, RISES, RISES + 12))
    low += 0.02 * np.sin((t - SLAM) * 0.25) * key(t, SLAM + 3, SLAM + 8) * (1 - key(t, RISES - 4, RISES))
    low += 0.1 * key(t, GATHERS - 1.0, GATHERS + 1.0) * (1.0 - key(t, JUMPS - 1.0, JUMPS + 2.0))
    ahead = 0.12 * key(t, SWEEP - 1, SWEEP + 3) * (1 - key(t, GATHERS, JUMPS))
    pose.sink((0.0, -low, ahead))
    fallen = key(t, SLAM - 3.0, SLAM + 0.5)
    squared(pose, 0.9 * key(t, JUMPS - 3.0, JUMPS + 4.0) * (1.0 - key(t, RISES, RISES + 10.0)), -0.32 * (1.0 - fallen) + 0.95 * fallen, 0.75)
    pose = arms_at(sources, pose, t)
    pose = tucked(pose, key(t, JUMPS + 0.5, JUMPS + 4.0) * (1.0 - key(t, SLAM - 4.0, SLAM - 0.5)))

    return sources.grips(pose)


# where each foot is nailed: (from, to, the frame whose place it takes); between two of them it goes through the air
PLANTED = {
    "l": ((0.0, LEAVES, 0.0), (17.0, 20.5, 19.0), (24.5, JUMPS, 28.5), (SLAM, 63.5, 45.0), (69.0, ENDS, ENDS)),
    "r": ((0.0, LEAVES, 0.0), (LANDS, 24.0, 19.0), (27.0, JUMPS, 28.5), (SLAM, 69.5, 45.0), (75.0, ENDS, ENDS)),
}
STEP_HIGH = 0.09


def footed(sources: Sources, poses: list) -> list:
    """The soles flat and still where they bear weight; between two such places, the way of the clip bent to join them."""
    rig, rest = sources.rig, sources.rig.rest_world
    worlds = [pose.world() for pose in poses]
    frames = np.arange(len(poses)) * FPS / RATE
    planted = [{} for _ in poses]

    for side in SIDES:
        ankle, ball = rig.at[f"foot_{side}"], rig.at[f"ball_{side}"]
        nails = []

        for start, end, taken in PLANTED[side]:
            at = min(round(taken * RATE / FPS), len(poses) - 1)
            places, turns = worlds[at]
            ahead = carried(turns[ankle], carried(np.array([-1, -1, -1, 1.0]) * rest[1][ankle], np.array((0.0, 0.0, 1.0))))
            flat = times(about((0, 1, 0), np.arctan2(ahead[0], ahead[2])), rest[1][ankle])
            nails.append((start, end, np.array((places[ankle][0], rest[0][ankle][1], places[ankle][2])), flat))

        for index, t in enumerate(frames):
            own = (worlds[index][0][ankle], worlds[index][1][ankle])
            before = [nail for nail in nails if nail[0] <= t + 1e-6][-1]
            after = next((nail for nail in nails if nail[0] > t + 1e-6), before)

            if t <= before[1] + 1e-6:
                place, turn = before[2], before[3]
            else:
                share = (t - before[1]) / (after[0] - before[1])
                steps = {"from": round(before[1] * RATE / FPS), "to": min(round(after[0] * RATE / FPS), len(poses) - 1)}
                off = [before[2] - worlds[steps["from"]][0][ankle], after[2] - worlds[steps["to"]][0][ankle]]
                place = own[0] + off[0] * (1 - ease(share)) + off[1] * ease(share)
                straight = before[2] + (after[2] - before[2]) * ease(share)
                place[1] = max(place[1], straight[1] + STEP_HIGH * np.sin(np.pi * share))
                free = np.sin(np.pi * share) ** 0.5
                turn = slerp(slerp(before[3], after[3], ease(share)), own[1], free)

            planted[index][side] = (place, turn)

            if t <= before[1] + 1e-6:
                poses[index].turns[ball] = rig.turns[ball]
                poses[index].touch()

    for pose, feet in zip(poses, planted):
        # a leg is as long as it is: he sinks until both feet reach where they stand
        hips = {side: pose.place(f"thigh_{side}") for side in SIDES}
        drop = max(short_of(hips[side], feet[side][0], rig) for side in SIDES)
        pose.shift((0.0, -drop, 0.0))

        for side in SIDES:
            pose.foot(side, *feet[side])

    return poses


def short_of(hip: np.ndarray, ankle: np.ndarray, rig: Rig) -> float:
    """How far the hip has to come down for the leg to reach the ankle."""
    leg = 0.985 * sum(np.linalg.norm(rig.places[rig.at[bone]]) for bone in ("calf_l", "foot_l"))
    flat = min(np.linalg.norm((hip - ankle)[[0, 2]]), leg * 0.95)

    return max(hip[1] - ankle[1] - np.sqrt(leg * leg - flat * flat), 0.0)


def late(name: str) -> float:
    return LATE.get(name, LATE.get(name[:-2], LATE["hand"] if name[-2:] in ("_l", "_r") and "leaf" in name else 0.0))


def overlapped(poses: list) -> list:
    """Each part of the body a little after the one that drives it: what a real blow has and a posed one lacks."""
    rig, last = poses[0].rig, len(poses) - 1
    made = [pose.copy() for pose in poses]

    for index, pose in enumerate(made):
        for name in rig.names:
            if name in LEGS or name not in rig.children("pelvis"):
                continue

            # nothing is late at either end: another clip takes over there
            room = min(index, last - index) * FPS / RATE
            at = np.clip(index - np.clip(late(name), -room, room) * RATE / FPS, 0, last)
            low = int(at)
            pose.turns[rig.at[name]] = slerp(poses[low].turns[rig.at[name]], poses[min(low + 1, last)].turns[rig.at[name]], at - low)

        pose.touch()

    return made


def joined(start: Pose, end: Pose, seconds: float, lift: float = 0.09) -> list:
    """From where one blow stops to where the next is wound up, the feet that change place lifted, not dragged."""
    count = round(seconds * RATE)
    poses = []

    for index in range(count + 1):
        share = index / count
        pose = start.mixed(end, ease(share))

        for side in SIDES:
            one, two = start.world(), end.world()
            ankle = start.rig.at[f"foot_{side}"]
            place = one[0][ankle] + (two[0][ankle] - one[0][ankle]) * ease(share)
            far = np.linalg.norm(two[0][ankle] - one[0][ankle])
            place[1] += min(lift, far * 0.4) * np.sin(np.pi * share)
            pose.foot(side, place, slerp(one[1][ankle], two[1][ankle], ease(share)))

        poses.append(pose)

    return poses


def tips(pose: Pose, length: float) -> list:
    places, turns = pose.world()

    return [places[pose.rig.at[f"hand_{side}"]] + carried(turns[pose.rig.at[f"hand_{side}"]], np.array((0.0, 0.08, length))) for side in SIDES]


def cleared(poses: list, length: float) -> list:
    """No point goes through the floor: the wrist lifts the blade as much as it takes."""
    for pose in poses:
        for side in SIDES:
            place, turn = pose.place(f"hand_{side}"), pose.turn(f"hand_{side}")
            grip, way = place + carried(turn, np.array((0.0, 0.08, 0.0))), carried(turn, np.array((0.0, 0.0, 1.0)))
            least = (LEAST_CLEAR - grip[1]) / length

            if way[1] < least < 1.0:
                level = unit(way * (1.0, 0.0, 1.0)) * np.sqrt(1.0 - least * least)
                pose.lay(f"hand_{side}", times(between(way, level + np.array((0.0, least, 0.0))), turn))

    return poses


def measured(rig: Rig, name: str, poses: list, blows: tuple = ()) -> None:
    points = np.array([tips(pose, BLADES["sword" if name.startswith("Sword") else "daggers"]) for pose in poses])
    balls = np.array([[pose.place(f"ball_{side}") for side in SIDES] for pose in poses])
    print(f"{name}: {(len(poses) - 1) / RATE:.3f} s, lowest point {points[..., 1].min():.2f} m, lowest ball {balls[..., 1].min():.3f} m")

    for frame in blows:
        reach = np.linalg.norm(points[round(frame * RATE / FPS)][:, (0, 2)], axis=1)
        print(f"  blow at frame {frame:g} ({frame / FPS:.3f} s): points reach {reach.round(2)}")

    if name == RUSH:
        for side, own in PLANTED.items():
            slides = [np.ptp(balls[round(a * RATE / FPS) : round(b * RATE / FPS) + 1, SIDES.index(side)], axis=0).max() * 100 for a, b, _ in own]
            print(f"  foot {side}: slides {np.round(slides, 1)} cm while it bears weight")

    sixtieth = round(RATE / 60.0)

    for bone in ("lowerarm_l", "lowerarm_r", "hand_l", "hand_r"):
        turns = np.array([pose.turn(bone) if "hand" in bone else pose.turns[rig.at[bone]] for pose in poses])
        fastest = np.degrees(2 * np.arccos(np.clip(np.abs((turns[sixtieth:] * turns[:-sixtieth]).sum(1)), 0, 1)))
        print(f"  {bone}: fastest {fastest.max():.0f} degrees in a sixtieth, at frame {fastest.argmax() * FPS / RATE:g}")


def linked(sources: Sources, rush: list) -> dict:
    """What runs into the rush and what it runs into, as knight_chains.py does for the rest of his blows."""
    stop, coil = rush[round(STOPS * RATE / FPS)], rush[round(COILED * RATE / FPS)]
    clips = {f"{RUSH}_from_{name}": joined(sources.at("boss_knight", name, frame), coil, COILED / FPS) for name, frame in BEFORE.items()}

    for name, (wound, skipped) in FOLLOWS.items():
        clips[f"{name}_from_{RUSH}"] = joined(stop, sources.at("boss_knight", name, wound), (wound - skipped) / FPS)

    return clips


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "knight_rush.glb"
    sources = Sources()
    clips = {}

    for clip, weapon in (("Dagger_Run_Loop", "daggers"), ("Sword_Run_Loop", "sword")):
        count = round(RUN_SECONDS * RATE)
        clips[clip] = cleared([run_pose(sources, index / count % 1.0, weapon) for index in range(count + 1)], BLADES[weapon])

    raw = [composed(sources, index * FPS / RATE) for index in range(round(ENDS * RATE / FPS) + 1)]
    clips[RUSH] = cleared(footed(sources, overlapped(raw)), BLADES["daggers"])
    clips |= linked(sources, clips[RUSH])

    for name, poses in clips.items():
        measured(sources.rig, name, poses, (SWEEP, SLAM) if name == RUSH else ())

    write(out, sources.rig, clips)
    print(f"{out} {out.stat().st_size / 1e6:.2f} MB; the run is made for {RUN_GROUND / SUPPORT / RUN_SECONDS:.3f} m/s")


if __name__ == "__main__":
    main()
