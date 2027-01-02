"""The blows, the shots, the guards and the steps of the four living armours (features/mobs/arts/armor_arts.gd), made in
numpy: no Blender, no engine. The body comes from the clips of hand animators (Quaternius, CC0: art/animations/ual1.glb
and ual2.glb) wherever one of them has it: the hips go first, he sinks into a lunge and the end of a cut is held. What is
ours: when each blow lands, how one runs into the next, the shield, the second dagger, the crossbow and the staff in both
hands, and what no clip has (the thrust, the flip away, the shots).

A move is a table (tools_src/armor_blade_moves.py, armor_long_moves.py, armor_shot_moves.py, armor_gaits.py, armor_rests.py,
armor_shield_moves.py, armor_falls.py), in frames, 30 a second:
- length; cuts: the frames its blows land on, the ones of the repertoire;
- parts: the clips under it, one after the other: (library/clip, is it in the mirror, ((frame here, frame there), ...));
  between the end of one and the start of the next they run into each other. Without any, it is the guard of the class;
- leaves, home: frames it takes to leave the guard, and from which to which it goes back to it;
- scrapes: from which frame to which the point of the weapon runs along the ground: ((from, to), ...);
- aloft: when the game has him off the ground (its steps and hops): ((leaves it, comes down, metres), ...);
- words: what is laid over the clip, by hand: {word: ((frame, values), ...)}, each one gone through without a jerk. Places
  in metres (to its left, up, ahead), angles in radians.
    sway   the hips moved with the feet where they are     hips, turn   where they are; (to its left, ahead) they turn
    coil   the chest turned to its left, leaned ahead, to its left, more than the clip     chest   the same, whatever it has
    feet_l, feet_r   the ball of a foot: to its left, up, ahead, its turn to its left, how far the heel is up
    right, left    the fist, from the middle of the chest and in its axes
    right_to, left_to    what leaves the fist upward, and what looks ahead in it: (z, y) of the hand, axes of the chest
    right_by, left_by, chest_by, feet_by, body_by (hips and turn)    how much of it is laid by hand (1 when not told)
    right_elbow, left_elbow    where the elbow points, axes of the chest
    grasp    how much the left hand holds the weapon of the right one, how far along it (m), how far round it
    roll, flip, about    the whole body turned about its own length, then rolled ahead about its hips, then turned to its left
    pole     the body lying in the air, hung by both hands on its weapon planted there: how much, where its feet are round it
    planted  how much both hands stay on the weapon planted there, whatever the body does
    look     how much the eyes stay on the prey     prey   where it is, when it is not ahead: how far to its left
    head     how it hangs from the chest once nothing holds it: to its left, ahead, to its left shoulder; head_by, how much
    tip      the whole body tipped to its left about its hips     lying    how much the trunk goes on from the hips, as in one who lies

Usage: python tools_src/armor_moves.py [out.glb] [--only name,name] (default art/animations/armor_moves.glb)
Prints what each one measures: when the weapon is fastest, how low it goes, what it goes through.
"""

import sys
from pathlib import Path

import numpy as np

from armor_body import CLIPS, FPS, LEGS, PALM, Bent, Sources, chest_of, faced, fist, flipped, held, smooth, keyed, stood, turn_of, turned, watching
from clip_poses import SIDES, about, between, carried, ease, slerp, times, unit, write

# poses made in a second and written in one: the engine reads the file at 60
RATE = 60.0
# how many frames before the hands each part of the body goes: what a real blow has and a posed one lacks
EARLY = {"hips": 0.9, "turn": 0.9, "sway": 0.6, "coil": 0.45, "chest": 0.45}
# where an elbow points when nobody says it, in the axes of the chest: down and out
ELBOW = {"r": np.array((-0.75, -0.6, -0.25)), "l": np.array((0.75, -0.6, -0.25))}
# metres over the floor the point of a weapon stays, at least
LEAST_CLEAR = 0.05


class Class:
    """What is the same in all the moves of one armour: its guard, how its fingers close and how long its weapons are."""

    def __init__(self, sources: Sources, name: str, table: dict) -> None:
        self.sources, self.name, self.table = sources, name, table
        self.reach = table["reach"]
        self.guard = None

        # the eyes turn a share of the way that is left each time: it settles, and the guard laid over itself is the same
        for _ in range(12):
            self.guard = self.at(table["guard"] | {"guarded": True}, 0.0)

    def base(self, move: dict, t: float) -> Bent:
        """The clips one after the other, or the guard."""
        pose, ended = None, 0.0

        for path, mirrored, way in move.get("parts", ()):
            start = way[0][0]

            if pose is None or t >= start or t > ended:
                own = self.sources.at(path, smooth(way)(t))
                own = flipped(own) if mirrored else own
                pose = own if pose is None or t >= start else pose.mixed(own, ease(t, ended, start))

            ended = way[-1][0]

        return pose if pose is not None else (self.guard or self.sources.rig.rest).copy()

    def at(self, move: dict, t: float) -> Bent:
        pose = worded(self.sources, self.base(move, t), move.get("words", {}), t)
        pose = fist(self.sources, pose, SIDES, self.table["fingers"])

        # the hand that holds nothing is open
        if "open" in self.table:
            fist(self.sources, pose, ("l",), self.table["open"])

        if self.guard is None or "guarded" in move:
            return pose

        away = min(ease(t, 0.0, move.get("leaves", 4.0)), 1.0 - ease(t, *move["home"]))

        return pose if away >= 1.0 else joined(self.guard, pose, away)


def joined(guard: Bent, pose: Bent, share: float, lift: float = 0.13) -> Bent:
    """Out of the guard, or back to it; the feet that change place are lifted there one after the other, not dragged."""
    made = guard.mixed(pose, share)
    ways = {side: pose.place(f"ball_{side}") - guard.place(f"ball_{side}") for side in SIDES}
    # the one that has further to go leaves first
    first = max(SIDES, key=lambda side: np.linalg.norm(ways[side]))

    for side, way in ways.items():
        own = ease(share, 0.0, 0.65) if side == first else ease(share, 0.35, 1.0)
        high = min(lift, np.linalg.norm(way[[0, 2]]) * 0.4) * np.sin(np.pi * own)
        balled(made, side, guard.place(f"ball_{side}") + way * own + np.array((0.0, high, 0.0)), slerp(guard.turn(f"foot_{side}"), pose.turn(f"foot_{side}"), own))

    return made


def balled(pose: Bent, side: str, ball: np.ndarray, turn: np.ndarray) -> Bent:
    """The foot so turned with the root of its toes there: that is what stands when the heel is up."""
    return pose.foot(side, ball - carried(turn, pose.rig.places[pose.rig.at[f"ball_{side}"]]), turn)


def soled(poses: list, lifts: list) -> list:
    """No foot under the floor."""
    for pose, lift in zip(poses, lifts):
        for side in SIDES:
            ball, floor = pose.place(f"ball_{side}"), pose.rig.rest_world[0][pose.rig.at[f"ball_{side}"]][1] - lift

            if ball[1] < floor - 0.002:
                balled(pose, side, np.array((ball[0], floor, ball[2])), pose.turn(f"foot_{side}").copy())

    return poses


def value(words: dict, word: str, t: float) -> np.ndarray | None:
    if word not in words:
        return None

    if not callable(words[word]):
        words[word] = keyed(words[word])

    return words[word](t + EARLY.get(word, 0.0))


def worded(sources: Sources, pose: Bent, words: dict, t: float) -> Bent:
    """What is laid by hand over the pose of the clip."""
    said = {word: value(words, word, t) for word in words}
    rig = pose.rig
    much = {word: float(said[f"{word}_by"][0]) if f"{word}_by" in said else 1.0 for word in ("body", "chest", "feet")}

    if "turn" in said:
        yaw, lean, *side = said["turn"]
        there = times(about((0, 1, 0), yaw), times(about((1, 0, 0), lean), times(about((0, 0, 1), -sum(side)), rig.rest_world[1][rig.at["pelvis"]])))
        pose.lay("pelvis", slerp(pose.turn("pelvis"), there, much["body"]))

    if "hips" in said:
        pose.shift(tuple((said["hips"] - pose.place("pelvis")) * much["body"]))

    if "sway" in said:
        pose.sink(tuple(said["sway"]))

    if "chest" in said:
        faced(pose, *said["chest"], share=much["chest"], lying=float(said["lying"][0]) if "lying" in said else 0.0, hips_lean=float(said["turn"][1]) if "turn" in said else 0.0)

    if "coil" in said:
        turned(pose, *said["coil"])

    if "feet_l" in said and much["feet"] > 0.0:
        on_them = stood(pose.copy(), {"l": said["feet_l"], "r": said["feet_r"]}, much["feet"])
        pose = on_them if much["feet"] >= 1.0 else pose.mixed(on_them, much["feet"], ["pelvis", *LEGS])

    armed(pose, said)
    watching(pose, float(said["look"][0]) if "look" in said else 0.85, prey=float(said["prey"][0]) if "prey" in said else 0.0)

    if "head" in said:
        hanging(pose, *said["head"], share=float(said["head_by"][0]) if "head_by" in said else 1.0)

    if "roll" in said:
        pose.bend("pelvis", (0, 1, 0), float(said["roll"][0]))

    if "flip" in said:
        pose.bend("pelvis", (1, 0, 0), float(said["flip"][0]))

    if "tip" in said:
        pose.bend("pelvis", (0, 0, 1), -float(said["tip"][0]))

    if "about" in said:
        yaw, hips = about((0, 1, 0), float(said["about"][0])), pose.place("pelvis")
        pose.lay("pelvis", times(yaw, pose.turn("pelvis"))).shift(tuple(carried(yaw, hips) - hips))

    if "pole" in said and said["pole"][0] > 0.0:
        pose = pose.mixed(hung(pose.rig, float(said["pole"][1])), float(said["pole"][0]))

    if "planted" in said and said["planted"][0] > 0.0:
        front = carried(chest_of(pose), np.array((0.0, 0.0, 1.0))) * (1.0, 0.0, 1.0)
        side = np.cross((0.0, 1.0, 0.0), front)
        on_it = gripping(pose.copy(), unit(front), -unit(side), -0.5)
        arms = pose.rig.children("clavicle_r") + pose.rig.children("clavicle_l")
        pose = pose.mixed(on_it, float(said["planted"][0]), arms)

    return pose


def hanging(pose: Bent, yaw: float, nod: float, side: float, share: float = 1.0) -> Bent:
    """The head let go: half of the way at the neck, the rest at the skull."""
    chest, rest = chest_of(pose), pose.rig.rest_world[1]

    for bone, part in (("neck_01", 0.5), ("Head", 1.0)):
        turn = times(about((0, 1, 0), yaw * part), times(about((1, 0, 0), nod * part), about((0, 0, 1), -side * part)))
        pose.lay(bone, slerp(pose.turn(bone), times(chest, times(turn, rest[pose.rig.at[bone]])), share))

    return pose


def armed(pose: Bent, said: dict) -> Bent:
    """The arms laid by hand, in the axes of the chest; the left one on the weapon when it grasps it."""
    chest, middle = chest_of(pose), pose.place("spine_03")

    for side, word in (("r", "right"), ("l", "left")):
        if word not in said:
            continue

        share = float(said[f"{word}_by"][0]) if f"{word}_by" in said else 1.0

        if share <= 0.0:
            continue

        z, y = said[f"{word}_to"][:3], said[f"{word}_to"][3:]
        elbow = said[f"{word}_elbow"] if f"{word}_elbow" in said else ELBOW[side]
        bones = pose.rig.children(f"clavicle_{side}")
        laid = pose if share >= 1.0 else pose.copy()
        shrugged(laid, side, carried(chest, said[word]) + middle)
        held(laid, side, carried(chest, said[word]) + middle, carried(chest, elbow), times(chest, turn_of(z, y)))

        if share < 1.0:
            pose.turns[:] = pose.mixed(laid, share, bones).turns
            pose.touch()

    if "grasp" in said and said["grasp"][0] > 0.0:
        grasped(pose, *said["grasp"], said.get("left_elbow", ELBOW["l"]))

    return pose


# where the weapon is planted, to its left and ahead; how high each hand holds it, how far off it and how far down it the
# hips hang, and how far each leg is opened and each knee bent
POLE = {"at": (-0.04, 0.0, 0.6), "low": 0.95, "high": 1.42, "off": 0.36, "down": 0.4, "legs": {"l": (0.2, 0.62), "r": (-0.06, 0.12)}}


def hung(rig: "Body", angle: float) -> Bent:
    """The body lying on its right side in the air, both hands on the weapon planted before it, its feet away from it at
    that angle round it (0 is ahead): what turns that way kicks with its shins."""
    feet = np.array((np.sin(angle), 0.0, np.cos(angle)))
    front = np.array((-feet[2], 0.0, feet[0]))
    lying, pole, pose = turn_of(tuple(front), tuple(-feet)), np.array(POLE["at"]), rig.rest.copy()
    hips = pole - front * POLE["off"] + feet * POLE["down"] + (0.0, (POLE["low"] + POLE["high"]) * 0.5, 0.0)
    pose.lay("pelvis", times(lying, rig.rest_world[1][rig.at["pelvis"]]))
    pose.shift(tuple(hips - pose.place("pelvis")))

    for side, (opened, bent) in POLE["legs"].items():
        pose.bend(f"thigh_{side}", tuple(front), opened - 0.1)
        pose.bend(f"thigh_{side}", (0, 1, 0), -bent * 0.4)
        pose.bend(f"calf_{side}", (0, 1, 0), bent)
        pose.bend(f"foot_{side}", (0, 1, 0), 0.5)

    return gripping(pose, front, feet, 1.0)


def gripping(pose: Bent, front: np.ndarray, aside: np.ndarray, spread: float) -> Bent:
    """Both hands on the weapon planted in the ground: front is where the chest looks, aside where the right elbow does not."""
    up, grip = np.array((0.0, 1.0, 0.0)), np.array(POLE["at"]) + (0.0, POLE["low"], 0.0)

    for side, high, sign in (("r", 0.0, -1.0), ("l", POLE["high"] - POLE["low"], 1.0)):
        place = grip + up * high
        elbow = -front * 0.4 - aside * 0.2 + up * sign if spread > 0.0 else -front * 0.3 + aside * sign - up * 0.7
        shrugged(pose, side, place)
        held(pose, side, place, elbow, turn_of(tuple(up), tuple(front + aside * 0.6 * sign * spread)))

    return pose


def shrugged(pose: Bent, side: str, place: np.ndarray, most: float = 0.35) -> Bent:
    """The shoulder goes a little toward where the hand goes: an arm raised from its joint alone looks like a doll's."""
    rig, chest = pose.rig, chest_of(pose)
    clavicle, shoulder = rig.at[f"clavicle_{side}"], rig.at[f"upperarm_{side}"]
    rest = carried(chest, rig.rest_world[0][shoulder] - rig.rest_world[0][clavicle])
    away = place - pose.place(f"clavicle_{side}")
    far = float(np.clip((np.linalg.norm(away) - 0.3) / 0.35, 0.0, 1.0))
    turn = between(rest, unit(rest) + unit(away) * 0.45)
    angle = 2.0 * np.arccos(np.clip(abs(turn[3]), 0.0, 1.0))
    part = far * min(1.0, most / max(angle, 1e-6))
    eased = unit(np.append(turn[:3] * part, turn[3] * part + (1.0 - part)))

    return pose.lay(f"clavicle_{side}", times(eased, times(chest, rig.rest_world[1][clavicle])))


def grasped(pose: Bent, share: float, along: float, round_it: float, elbow: np.ndarray) -> Bent:
    """The left hand on the weapon of the right one, that far along it. The weapon runs along the y of the hand that pulls
    a trigger and along the z of the one that holds a haft: the class says which (HAFT)."""
    right, axis = pose.turn("hand_r"), HAFT[0]
    way, over = carried(right, AXES[axis]), carried(right, AXES["z" if axis == "y" else "y"])
    place = pose.place("hand_r") + carried(right, PALM["r"]) + way * along
    # the palm up under a stock, or closed round a haft
    turn = turn_of(way, carried(about(tuple(way), round_it), np.cross(way, over) if axis == "y" else over))

    laid = pose.copy()
    chest = chest_of(pose)
    shrugged(laid, "l", place)
    held(laid, "l", place, carried(chest, np.array(elbow, float)), turn)
    mixed = pose.mixed(laid, share, pose.rig.children("clavicle_l"))
    pose.turns[:] = mixed.turns
    pose.touch()

    return pose


AXES = {"y": np.array((0.0, 1.0, 0.0)), "z": np.array((0.0, 0.0, 1.0))}
HAFT = ["z"]


def aloft(move: dict, t: float) -> float:
    """How high the game has the whole body then (ArtBody._hop_height)."""
    return max((float(np.sin(np.pi * (t - start) / (end - start)) * high) for start, end, high in move.get("aloft", ()) if start < t < end), default=0.0)


def scraped(poses: list, reach: tuple, move: dict) -> list:
    """The point of the weapon kept on the ground, whatever the arm does over it: the wrist gives what is missing."""
    side, length, axis = reach[0]

    for index, pose in enumerate(poses):
        t = index * FPS / RATE
        share = max((min(ease(t, start, start + 2.0), 1.0 - ease(t, end - 2.0, end)) for start, end in move.get("scrapes", ())), default=0.0)

        if share > 0.0:
            turn = pose.turn(f"hand_{side}").copy()
            grip, way = pose.place(f"hand_{side}") + carried(turn, PALM[side]), carried(turn, AXES[axis])
            low = float(np.clip((LEAST_CLEAR - grip[1]) / length, -0.95, 0.95))
            aimed = unit(way * (1.0, 0.0, 1.0)) * np.sqrt(1.0 - low * low) + np.array((0.0, low, 0.0))
            pose.lay(f"hand_{side}", slerp(turn, times(between(way, aimed), turn), share))

    return poses


def cleared(poses: list, reach: tuple, lifts: list) -> list:
    """No end of a weapon goes through the floor: the wrist lifts it as much as it takes."""
    for pose, lift in zip(poses, lifts):
        for side, length, axis in reach:
            place, turn = pose.place(f"hand_{side}"), pose.turn(f"hand_{side}")
            grip, way = place + carried(turn, PALM[side]), carried(turn, AXES[axis]) * np.sign(length)
            least = (LEAST_CLEAR - lift - grip[1]) / abs(length)

            if way[1] < least < 1.0:
                level = unit(way * (1.0, 0.0, 1.0)) * np.sqrt(1.0 - least * least)
                pose.lay(f"hand_{side}", times(between(way, level + np.array((0.0, least, 0.0))), turn))

    return poses


def made(one: Class, move: dict) -> list:
    count = round(move["length"] * RATE / FPS)
    poses = [one.at(move, index * FPS / RATE) for index in range(count + 1)]
    lifts = [aloft(move, index * FPS / RATE) for index in range(count + 1)]

    if move.get("loops"):
        poses[-1] = poses[0].copy()

    return cleared(scraped(soled(poses, lifts), one.reach, move), one.reach, lifts)


BODY = {
    "head": (("Head", (0.0, 0.03, 0.03)), ("Head", (0.0, 0.17, 0.02)), 0.11), "trunk": (("spine_01", None), ("neck_01", None), 0.15),
    "thigh_l": (("thigh_l", None), ("calf_l", None), 0.085), "thigh_r": (("thigh_r", None), ("calf_r", None), 0.085),
    "calf_l": (("calf_l", None), ("foot_l", None), 0.06), "calf_r": (("calf_r", None), ("foot_r", None), 0.06),
}


def through(pose: Bent, side: str, length: float, axis: str) -> dict:
    """How far (m) that weapon is from each part of the body; below 0 it goes through it."""
    turn, hand = pose.turn(f"hand_{side}"), pose.place(f"hand_{side}")
    line = hand + carried(turn, PALM[side]) + carried(turn, AXES[axis]) * length * np.linspace(0.15, 1.0, 24)[:, None]
    found = {}

    for part, (one, two, thick) in BODY.items():
        a, b = (pose.place(bone) if offset is None else pose.place(bone) + carried(pose.turn(bone), np.array(offset)) for bone, offset in (one, two))
        bone = a + (b - a) * np.linspace(0.0, 1.0, 16)[:, None]
        found[part] = np.sqrt(((line[:, None] - bone[None]) ** 2).sum(-1)).min() - thick

    return found


def measured(name: str, one: Class, move: dict, poses: list) -> None:
    said = []

    for side, length, axis in one.reach:
        points = np.array([pose.place(f"hand_{side}") + carried(pose.turn(f"hand_{side}"), PALM[side] + AXES[axis] * length) for pose in poses])
        speed = np.linalg.norm(np.diff(points, axis=0), axis=1) * RATE
        touched = {}

        for index in range(0, len(poses), 2):
            for part, far in through(poses[index], side, length, axis).items():
                if far < touched.get(part, (-0.02, 0))[0]:
                    touched[part] = (far, index * FPS / RATE)

        near = [f"{speed[max(0, round(cut * RATE / FPS) - 3):round(cut * RATE / FPS) + 3].max():.0f}" for cut in move.get("cuts", ())]
        said.append(f"{side}: fastest {speed.max():.0f} m/s at {speed.argmax() * FPS / RATE:.1f}, at the blows {'/'.join(near)}, lowest {points[:, 1].min():.2f}"
            + "".join(f", THROUGH {part} {far:.2f} at {when:g}" for part, (far, when) in touched.items()))

    balls = np.array([[pose.place(f"ball_{side}")[1] for side in SIDES] for pose in poses])
    hips = [pose.place("pelvis")[1] for pose in poses]
    print(f"{name:20s} {(len(poses) - 1) / RATE:.2f} s, hips {min(hips):.2f} to {max(hips):.2f}, lowest ball {balls.min():.3f}; " + "; ".join(said), flush=True)


def main() -> None:
    import armor_blade_moves
    import armor_falls
    import armor_gaits
    import armor_long_moves
    import armor_rests
    import armor_shield_moves
    import armor_shot_moves

    only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else []
    out = Path(sys.argv[1]) if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else CLIPS / "armor_moves.glb"
    sources, clips = Sources(), {}

    for name, table in (armor_blade_moves.CLASSES | armor_shot_moves.CLASSES).items():
        moves = table["moves"] | armor_long_moves.of(name) | armor_gaits.of(name) | armor_rests.of(name) | armor_shield_moves.of(name) | armor_falls.of(name)
        wanted = {move: told for move, told in moves.items() if not only or any(f"{name}_{move}".startswith(each) for each in only)}

        if not wanted:
            continue

        HAFT[0] = table["haft"]
        one = Class(sources, name, table)

        for move, told in wanted.items():
            # the engine makes a loop of what is called so, and takes it out of the name
            clip = f"{name}_{move}" + ("_Loop" if told.get("loops") else "")
            clips[clip] = made(one, told)
            measured(clip, one, told, clips[clip])

    write(out, sources.rig, clips, RATE)
    print(f"{out} {out.stat().st_size / 1e6:.2f} MB, {len(clips)} clips")


if __name__ == "__main__":
    main()
