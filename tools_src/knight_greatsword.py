"""The great sword of the forsworn knight on clips of his own, made out of the sword clips of hand animators (Quaternius,
CC0: art/animations/ual1.glb and ual2.glb), as the hero's are (tools_src/sword_flow.py). Studied on the knights the owner
gave as models: he is very low and then very tall, he winds up with the whole body and stays there, and then the blade is
gone; one hand sweeps with the other flung out against it, and both come down together when he slams.

What is ours: when each cut lands (features/floor/knight_moves.gd says it: the fight does not change), where his hips and his
feet are, his guard, and the way from where one blow stops to where the next is wound up.

Usage: python tools_src/knight_greatsword.py [out.glb] [blow,blow,...]   (default art/animations/knight_greatsword.glb, all)
Prints what the clips measure (points under the ground, blade through the body, how far each cut turns).
"""

import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

import two_hands
from clip_poses import RATE, SIDES, Pose, about, carried, ease, slerp, times, write
from clip_sheet import Glb
from knight_blows import BLADE, BLOWS, DAGGER, FOLLOWS, OWN, TURN, Blow
from knight_fangs import CHAINS, STOP, WOUND
from knight_links import Held, link, standing
from knight_stance import marching, on_guard, shaped, stood
from knight_throne import ON_THE_THRONE, SEATED
from sword_flow import CLIPS, FPS, LIBRARY, TRUNK, Sources, edged, for_two_hands, frames_of, held_chest, measured, off_the_floor, posed, rehilted, rolled, smooth, stepping, turned, watching

# the libraries of his other clips, the last one first: it is the one that plays when two have the same name
HIS = ("knight_fangs", "knight_rush", "boss_knight")
OWN |= SEATED
BLOWS |= ON_THE_THRONE
# How many keys before it lands a cut may be at its fastest, and how far (rad) from its way the edge may be at the ends of it.
NEAR, OFF = 8, 0.12
# The blade is in the ground with its point nearer to it than this (m), and out of it on its flat again after so many keys.
SUNK, LIFTS = -0.02, 40


class Ways:
    """A blow ready to be asked for any of its frames."""

    def __init__(self, blow: Blow) -> None:
        self.blow = blow
        self.parts = [(clip, smooth(way), way[0][0], way[-1][0]) for clip, way in blow.parts]
        self.hips = keyed(tuple((frame, (*place, turn)) for frame, place, turn in blow.hips))
        self.feet = {"l": keyed(blow.left), "r": keyed(blow.right)}
        self.chest, self.hilt, self.both, self.clear = keyed(blow.chest), keyed(blow.hilt), keyed(blow.both), keyed(blow.clear)
        self.spin, self.looks, self.flip, self.opens = keyed(blow.spin), keyed(blow.looks), keyed(blow.flip), keyed(blow.opens)

    def seen(self, sources: Sources, t: float) -> Pose:
        """The clips at frame t."""
        pose = None

        for clip, way, start, end in self.parts:
            if pose is None or t > ended:
                there = clip_at(sources, clip, way(t))
                pose = there if pose is None else pose.mixed(there, ease(t, ended, start))

            ended = end

        return pose


def clip_at(sources: Sources, clip: str, frame: float) -> Pose:
    """A clip of theirs, a row of poses of his own or another clip of his."""
    if clip in OWN:
        return along(sources.own[clip], frame)

    return sources.at(clip, frame) if clip in LIBRARY else his_at(sources, clip, frame)


def his_at(sources: Sources, clip: str, frame: float) -> Pose:
    library = next(library for library in sources.his if clip in {animation["name"] for animation in library.json["animations"]})

    return sources.rig.pose(library.clip(clip)[0], frame)


def keyed(keys: tuple) -> "Callable":
    """The values between these keys, (frame, values), at any frame."""
    if len(keys) == 1:
        return lambda t: np.array(keys[0][1], float)

    axes = [smooth(tuple((key[0], value) for key, value in zip(keys, axis))) for axis in zip(*(key[1] for key in keys))]

    return lambda t: np.array([axis(t) for axis in axes])


def along(poses: list, at: float) -> Pose:
    """At that place of a row of poses (0: the first of them), on a way that does not stop at any."""
    first = int(np.clip(np.floor(at), 0, len(poses) - 2))
    before, one, two, after = (poses[int(np.clip(first + step, 0, len(poses) - 1))] for step in (-1, 0, 1, 2))
    share = at - first
    middle = one.mixed(two, share)
    near = before.mixed(one, share + 1.0).mixed(middle, (share + 1.0) / 2.0)

    return near.mixed(middle.mixed(two.mixed(after, share - 1.0), share / 2.0), share)


def leaned(pose: Pose, turn: float, ahead: float, side: float) -> Pose:
    """The chest turned to his left, thrown ahead of him and bent to his right by so much more, each joint with its part."""
    turned(pose, turn)

    for bone, part in zip(TRUNK, (0.35, 0.35, 0.3)):
        pose.bend(bone, (1, 0, 0), ahead * part).bend(bone, (0, 0, 1), side * part)

    return pose


def upper(sources: Sources, ways: Ways, t: float, is_both: bool) -> Pose:
    """The trunk and the arms of the blow at frame t: with one hand, or as they are for the other one to reach the hilt."""
    blow, pose = ways.blow, ways.seen(sources, t)
    leaned(pose, *ways.chest(t))
    pose = for_two_hands(pose, blow.square) if is_both else held_chest(pose)
    rehilted(pose, ways.hilt(t))

    if blow.comes:
        pose = sources.stances[blow.comes[0]].mixed(pose, ease(t, 0.0, blow.comes[1]))

    if blow.goes:
        pose = pose.mixed(sources.stances[blow.goes[0]], ease(t, blow.frames - blow.goes[1], blow.frames))

    return pose.bend("pelvis", (0, 1, 0), ways.spin(t)[0])


def on_ways(pose: Pose, ways: Ways, t: float) -> Pose:
    *place, turn = ways.hips(t)
    rest = pose.rig.rest_world[1][pose.rig.at["pelvis"]]
    hips = times(about((0, 1, 0), turn + ways.spin(t)[0]), rest)

    return watching(stepping(pose, np.array(place), hips, {side: ways.feet[side](t) for side in SIDES}), 0.85 * ways.looks(t)[0])


def stretches(ways: Ways, frames: np.ndarray) -> list:
    """From which key to which one the left hand is on the hilt, or on its way."""
    held = np.array([ways.both(t)[0] > 0.0 for t in frames])
    edges = np.flatnonzero(np.diff(np.concatenate(([0], held.astype(int), [0]))))

    return [(start, end) for start, end in zip(edges[::2], edges[1::2]) if end - start > 1]


def grounded(poses: list, ways: Ways, frames: np.ndarray) -> list:
    """No point deeper than the blow lets it."""
    return [off_the_floor([pose], BLADE, ways.clear(t)[0])[0] for pose, t in zip(poses, frames)]


def with_edge(poses: list, ways: Ways, frames: np.ndarray) -> list:
    """The poses with the edge ahead in each cut, where the blade is fastest: what is let fall is slower as it lands, and it
    stays on its edge for as long as it is in the ground."""
    points = np.array([pose.place("hand_r") + carried(pose.turn("hand_r"), np.array((0.0, 0.08, BLADE))) for pose in poses])
    speeds = np.linalg.norm(np.gradient(points, axis=0), axis=1)

    for strike in ways.blow.strikes:
        key = round((strike - frames[0]) * RATE / FPS)

        if 2 * NEAR < key < len(poses) - NEAR:
            fastest = key - NEAR + int(speeds[key - NEAR:key + 1].argmax())
            edged(poses, fastest * FPS / RATE, OFF)
            lifted = next((key + index for index, t in enumerate(frames[key:]) if ways.clear(t)[0] >= SUNK), key)

            if lifted > key:
                on_edge(poses, fastest, lifted)

    return poses


def on_edge(poses: list, first: int, last: int) -> None:
    """The edge that goes ahead stays under the blade from the key first to the key last; then the clip has it again."""
    for key, pose in enumerate(poses[first:last + LIFTS], first):
        blade, edge = (carried(pose.turn("hand_r"), np.array(axis)) for axis in ((0.0, 0.0, 1.0), (0.0, 1.0, 0.0)))
        down = blade * blade[1] - (0.0, 1.0, 0.0)
        rolled(pose, np.arctan2(np.cross(edge, down) @ blade, edge @ down) * ease(key, first, first + NEAR / 2) * (1.0 - ease(key, last, last + LIFTS)))


def made(sources: Sources, blow: Blow) -> list:
    """The poses of a blow, one for each key."""
    ways, frames = Ways(blow), frames_of(blow.frames)
    poses = grounded(with_edge([on_ways(upper(sources, ways, t, False), ways, t) for t in frames], ways, frames), ways, frames)

    for start, end in stretches(ways, frames):
        held = with_edge([on_ways(upper(sources, ways, t, True), ways, t) for t in frames[start:end]], ways, frames[start:end])
        held = grounded(two_hands.on_hilt(held, sources.guards["_2H"], None, None), ways, frames[start:end])
        held = two_hands.again(held, sources.guards["_2H"])

        for index, pose in enumerate(held, start):
            poses[index] = poses[index].mixed(pose, ways.both(frames[index])[0])

    # half way between two poses with the point on the ground it is under it
    return [opened(pose.bend("pelvis", (1, 0, 0), ways.flip(t)[0]), ways.opens(t)[0]) for pose, t in zip(grounded(poses, ways, frames), frames)]


def opened(pose: Pose, share: float) -> Pose:
    """The fingers of the sword hand so far from the hilt: open, they are as the body rests, a little bent."""
    if share > 0.0:
        for name in pose.rig.children("hand_r")[1:]:
            index = pose.rig.at[name]
            pose.turns[index] = slerp(pose.turns[index], pose.rig.turns[index], 0.85 * min(share, 1.0))

        pose.touch()

    return pose


def with_own(sources: Sources) -> Sources:
    """The clips, and what is only his: the poses of OWN, the clips he has already and how he stands with each weapon."""
    sources.own = {clip: [shaped(sources, shape) for shape in shapes] for clip, shapes in OWN.items()}
    sources.his = [Glb(CLIPS / f"{name}.glb") for name in HIS]
    sources.stances = {"sword": on_guard(sources), "daggers": his_at(sources, "Dagger_Idle_Loop", 0.0), "march": marching(sources, 0.0)}

    return sources


def kept(poses: list) -> list:
    """The poses without the skeleton they share, to go from one process to another."""
    return [(pose.turns, pose.hips) for pose in poses]


def built(name: str) -> tuple:
    """One blow."""
    return name, kept(made(with_own(Sources()), BLOWS[name]))


def held_at(poses: list, name: str, frame: float) -> Held:
    """The blow at that frame of it, to run out of it or into it."""
    ways = Ways(BLOWS[name])
    *place, turn = ways.hips(frame)
    # whoever went all the way round is where he was
    spun = np.array((0.0, 0.0, 0.0, TURN * np.round(ways.spin(frame)[0] / TURN), 0.0))
    turn += ways.spin(frame)[0] - spun[3]

    return Held(poses[round(frame * RATE / FPS)], np.array(place), turn, {side: ways.feet[side](frame) - spun for side in SIDES}, ways.both(frame)[0] > 0.999, ways.clear(frame)[0])


def ends_of(sources: Sources, given: dict, blow: str, is_start: bool) -> Held:
    """How that blow stops, or how it is wound up: one of these, or one of the daggers."""
    if blow in BLOWS:
        frame = BLOWS[blow].stops if is_start else BLOWS[blow].wound

        return held_at({round(frame * RATE / FPS): Pose(sources.rig, *given[blow, is_start])}, blow, frame)

    return standing(his_at(sources, blow, STOP[blow] if is_start else WOUND[blow][0]))


def run_into(work: tuple) -> tuple:
    """The link from one blow to another."""
    name, before, given = work
    sources = with_own(Sources())
    start, end = ends_of(sources, given, before, True), ends_of(sources, given, name, False)
    wound, skips = (BLOWS[name].wound, BLOWS[name].skips) if name in BLOWS else WOUND[name]
    is_sword = before in BLOWS and before != "drawn_fangs"
    way, poses = link(sources, start, end, wound - skips, BLADE if is_sword else DAGGER, is_sword)

    return f"{name}_from_{before}", way, kept(poses)


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "knight_greatsword.glb"
    names = sys.argv[2].split(",") if len(sys.argv) > 2 else list(BLOWS)
    sources = Sources()

    with Pool(2) as pool:
        clips = {name: [Pose(sources.rig, *pose) for pose in poses] for name, poses in pool.map(built, names, 1)}

        for name, poses in clips.items():
            for index, strike in enumerate(BLOWS[name].strikes or (BLOWS[name].wound or BLOWS[name].stops,)):
                measured(f"{name} {index + 1}", poses, strike, BLOWS[name].stops, BLADE)

        at = {(name, is_start): kept([clips[name][round((BLOWS[name].stops if is_start else BLOWS[name].wound) * RATE / FPS)]])[0] for name in names for is_start in (True, False)}
        # what is not remade now stays as it is in the game
        pairs = [(name, before) for before in {**CHAINS, **FOLLOWS} for name in dict.fromkeys((*CHAINS.get(before, ()), *FOLLOWS.get(before, ())))
                 if (name in names or before in names) and all(blow in names or blow not in BLOWS for blow in (name, before))]

        for name, way, poses in pool.map(run_into, [(*pair, at) for pair in pairs], 1):
            clips[name] = [Pose(sources.rig, *pose) for pose in poses]
            measured(f"{name} ({way})", clips[name], len(poses) * FPS / RATE / 2.0, len(poses) * FPS / RATE, BLADE)

    clips.update(stood(sources))
    write(out, sources.rig, {name: poses[::2] for name, poses in clips.items()}, RATE / 2.0)
    print(f"{out} {out.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
