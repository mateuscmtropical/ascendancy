"""The blows of two weapons of a kind struck together (the right button with one in each hand: features/player/twin_flow.gd),
made on the power stance of Elden Ring studied frame by frame (the way of moving only). Both weapons go in every blow, and no
blow starts from a stop: the next one comes LINK frames after the one before lands when it was asked in time
(features/combat/attack_windows.gd), so each clip starts there, goes on with what is left of that swing, turns it into its own
wind-up and strikes. Who does not go on sees the same swing end, held low, and come home to the guard.

A blow is told by tables of (frame, values), one for each thing that moves (tools_src/twin_blows.py), and every table passes
through its values without stopping at them: the hips lead, the chest follows, the blades come last.

Usage: python tools_src/twin_flow.py [out.glb] [the kinds to make, for a trial]   (default art/animations/twin_flow.glb)
Prints what the blades touch and how far the wrists bend.
"""

import sys
from pathlib import Path

import numpy as np

from arm_paths import along, steadied
from clip_poses import RATE, SIDES, Pose, Rig, about, carried, ease, times, write
from clip_sheet import ROOT, Glb
from dual_steps import GUARD, SPEARS, standing
from sword_flow import FEET, TRUNK, between_keys, on_feet, stepping
from twin_blows import CLUB, CUT, CUT_ALONE, FINISHES, SMASH, SMASH_ALONE, SPEAR, SPEAR_ALONE, STAB, STAB_ALONE, TURN, Blow, told
from twin_pose import Body, at_least, leaned, made, rested, swept, way_of, worst
from twin_pose import through as passing

CLIPS = ROOT / "art/animations"
FPS, FILE_RATE = 30.0, 60.0
# what an arm takes its blade off the way it was told changes no sooner than this (s)
DRIFT = 0.8 / 30.0
# a blow already asked takes the place of this one so many frames after it lands (AttackWindows.combo_recovery_seconds)
LINK = 1.2
# the button held down so many frames turns the first light blow, on its way, into the heavy one (UnarmedFighter.HEAVY_HOLD_SECONDS)
HELD = 5.4
# a foot caught in the air as another blow starts is down so many frames later
LANDED = 3.0
# faster than this (m/s) his hips do not go back for the wind-up of a blow that follows another
HURRIED = 3.0
# the first frames of a blow that goes on from another are the end of that one's swing: asked late, out of the guard, it has
# the keys after this one
SWINGS_ON = 3.0
# metres from the grip to the point of the longest weapon of each kind, and how far over the ground it stays: he leans to a
# side in the game (StrikeShape)
LENGTHS = {"Cut": (0.97, 0.12), "Stab": (0.34, 0.08), "Thrust": (1.28, 0.12), "Smash": (0.55, 0.08), "Club": (0.61, 0.08)}
# the same of the swords worn on the back, one in each hand, whose clips have this at the end of their names
LONG, LONG_LENGTH = "_Long", (1.415, 0.2)
# what a spear has behind the grip (m)
BEHIND = {"Thrust": 0.8}
# the kinds with an edge on one side only
ONE_EDGE = ("Smash",)
# the feet of a run into a blow that lands at this frame (tools_src/sword_flow.py)
RUN, LANDS = FEET["Run_Slash"], 12.0


class Played:
    """A blow as it comes after another one (at that frame of it), or out of the guard. anew: one made to come after
    another, out of the guard."""

    def __init__(self, blow: Blow, guard: "Stance", before: "Played | None" = None, at: float | None = None, anew: bool = False):
        self.blow, self.guard, self.anew = blow, guard, anew
        self.at = before.blow.strike + LINK if before and at is None else at
        self.tables = {name: self.whole(name, before) for name in blow.tables}
        self.stood, self.aloft = blow.stood or {side: key[:2] for side, key in guard.feet.items()}, dict.fromkeys(SIDES, 0.0)

        if blow.runs:
            self.stood = {side: ((keys[-1][1][0], keys[-1][1][2]), keys[-1][1][3]) for side, keys in RUN.items()}
        elif before:
            feet = before.feet(self.at)
            self.stood = {side: ((left, ahead), yaw - TURN * before.blow.rounds) for side, (left, _, ahead, yaw, _) in feet.items()}
            self.aloft = {side: high for side, (_, high, *_) in feet.items()}

    def whole(self, name: str, before: "Played | None") -> tuple:
        own = self.blow.tables[name]

        if self.anew:
            own = (*self.blow.gathered.get(name, ()), *(key for key in own if key[0] > SWINGS_ON))

        home = self.turned(name, self.guard.tables[name], self.blow.rounds)

        if own[0][0] == 0.0:
            start = ()
        elif before is None:
            start = ((0.0, self.guard.tables[name]),)
        else:
            came = tuple(
                (g - self.at, self.turned(name, value, -before.blow.rounds)) for g, value in before.tables[name] if before.blow.strike - 3.0 < g < self.at - 0.3
            )
            start = (*came, (0.0, self.turned(name, before.value(name, self.at), -before.blow.rounds)))

            # low over the front foot, he rises into the wind-up, and does not sit back first
            if name == "hips" and np.linalg.norm(np.subtract(own[0][1], start[-1][1])) > HURRIED * own[0][0] / FPS:
                own = own[1:]

        return (*start, *own, (float(self.blow.length), home))

    @staticmethod
    def turned(name: str, value: tuple, rounds: int) -> tuple:
        if name not in ("square", "chest") or rounds == 0:
            return value

        return (value[0] + TURN * rounds, *value[1:])

    def value(self, name: str, g: float) -> np.ndarray:
        if name not in SIDES:
            return passing(self.tables[name], g)

        where, elbow, blade = (tuple((key[0], key[1][at]) for key in self.tables[name]) for at in range(3))

        return np.array((swept(where, g), passing(elbow, g), swept(blade, g, ways=True)))

    def feet(self, g: float) -> dict:
        """{side: (left, how high, ahead, turn, heel up)}, as sword_flow.FEET"""
        if self.blow.runs and g <= self.blow.chain:
            return {side: tuple(between_keys(RUN[side], g + LANDS - self.blow.strike)) for side in SIDES}

        # the heel a run ends on comes down with the first step home
        stood = {side: (np.array(place, float), yaw, 0.0, RUN[side][-1][1][4] * self.blow.runs) for side, (place, yaw) in self.stood.items()}

        for side, first, last, goal, yaw, lift in (*self.blow.steps, *self.home()):
            if g >= first:
                place, was, _, heel = stood[side]
                share = ease(g, first + 0.1 * (last - first), last - 0.12 * (last - first))
                high = lift * np.sin(np.pi * np.clip((g - first) / (last - first), 0.0, 1.0)) ** 1.2
                stood[side] = (place + (np.array(goal, float) - place) * share, was + (yaw - was) * share, high, heel * (1.0 - share))

        left = 1.0 - ease(g, 0.0, LANDED)

        return {side: (place[0], high + self.aloft[side] * left, place[1], yaw, heel) for side, (place, yaw, high, heel) in stood.items()}

    def home(self) -> tuple:
        """Back in the guard one foot after the other."""
        blow, span = self.blow, self.blow.length - self.blow.chain

        return tuple(
            (side, blow.chain + first * span, blow.chain + last * span, *self.guard.at_home(side, blow.rounds), 0.05)
            for side, first, last in (("r", 0.05, 0.5), ("l", 0.45, 0.92))
        )


class Stance:
    """The guard, as the tables have it."""

    def __init__(self, rig: Rig, grip: Pose, body: Body):
        pose = made(rig, grip, body)
        self.rig, self.grip = rig, grip
        self.tables = {"hips": tuple(body.hips), "square": tuple(body.square), "chest": tuple(body.chest)}
        self.feet = {side: ((left, ahead), yaw, 0.0) for side, (left, _, ahead, yaw, _) in body.feet.items()}

        for side in SIDES:
            where, elbow, blade = body.hands[side]
            self.tables[side] = (
                told(np.array(where) - pose.place(f"upperarm_{side}"), side, body.chest[0]), told(elbow, side, body.chest[0]), told(blade, side, body.chest[0])
            )

    def at_home(self, side: str, rounds: int) -> tuple:
        place, yaw, _ = self.feet[side]

        return place, yaw + TURN * rounds


def shrugged(pose: Pose, side: str, faced: float, where: np.ndarray) -> Pose:
    """The shoulder goes with the hand: up with one over it, ahead with one that reaches."""
    ahead, out = carried(about((0, 1, 0), faced), np.array((0.0, 0.0, 1.0))), way_of(side)
    bone = f"clavicle_{side}"
    rested(pose, side)
    pose.bend(bone, (0, 1, 0), -out * (0.3 * np.clip(where[2] / 0.45, -0.5, 1.0)))

    return pose.bend(bone, tuple(ahead), out * 0.38 * ease(where[1], -0.1, 0.42))


def standing_in(rig: Rig, grip: Pose, blow: Played, g: float) -> tuple:
    """He without his arms, and where each of them goes: {side: (hand, elbow, blade)}."""
    rest = rig.rest_world
    hips, square, chest = (blow.value(name, g) for name in ("hips", "square", "chest"))
    pose, feet = grip.copy(), blow.feet(g)
    turned = times(leaned(*square), rest[1][rig.at["pelvis"]])

    if blow.blow.runs:
        stepping(pose, hips, turned, feet)
    else:
        ground = {side: rest[0][rig.at[f"ball_{side}"]][1] for side in SIDES}
        on_feet(pose, hips, turned, {side: (np.array((left, ground[side] + high, ahead)), yaw) for side, (left, high, ahead, yaw, _) in feet.items()})

    for bone, part in zip(TRUNK, (0.33, 0.66, 1.0)):
        pose.lay(bone, times(leaned(*(square + (chest - square) * part)), rest[1][rig.at[bone]]))

    # his eyes stay on the enemy as far as a neck goes, and come round the other way when he turns his back
    look = np.array((chest[0] - 1.2 * np.sin(chest[0]), 0.06 + 0.15 * chest[1], 0.0))

    for bone, part in (("neck_01", 0.5), ("Head", 0.92)):
        pose.lay(bone, times(leaned(*(chest + (look - chest) * part)), rest[1][rig.at[bone]]))

    facing, ways = about((0, 1, 0), chest[0]), {}

    for side in SIDES:
        rested(pose, side)
        shoulder, (where, elbow, blade), mirror = pose.place(f"upperarm_{side}"), blow.value(side, g), np.array((way_of(side), 1.0, 1.0))
        shrugged(pose, side, chest[0], where)
        ways[side] = (shoulder + carried(facing, where * mirror), carried(facing, elbow * mirror), carried(facing, blade * mirror))

    return pose, ways


def frames_of(length: float) -> np.ndarray:
    return np.arange(round(length * RATE / FPS) + 1) * FPS / RATE


def cutting(blow: Blow, kind: str) -> np.ndarray:
    """How much the edge counts in each pose of a blow. Of an axe it is the one that lands, and not the one of the wind-up."""
    frames = frames_of(blow.length)

    if kind == "Thrust" or blow.thrusts:
        return np.zeros(len(frames))

    if kind not in ONE_EDGE:
        return np.ones(len(frames))

    return np.array([ease(g, blow.strike - 7.0, blow.strike - 5.0) * (1.0 - ease(g, blow.strike + 0.8, blow.strike + 2.6)) for g in frames])


def poses_of(rig: Rig, grip: Pose, blow: Played, blade: tuple, kind: str) -> list:
    """blade: (how long the weapons are, how far over the ground their points stay), m."""
    told = [standing_in(rig, grip, blow, g) for g in frames_of(blow.blow.length)]
    poses, edges = [pose for pose, _ in told], cutting(blow.blow, kind)
    lands = np.array([1.0 - ease(abs(g - blow.blow.strike), 0.6, 3.0) for g in frames_of(blow.blow.length)]) * (blow.blow.strike > 0)
    length, clear = blade

    for side in SIDES:
        hands, elbows, blades = (np.array([ways[side][at] for _, ways in told]) for at in range(3))
        blades /= np.linalg.norm(blades, axis=1, keepdims=True)

        for hand, way in zip(hands, blades):
            high = at_least(way[1], min((clear - hand[1]) / length, 0.0))
            way[:] = np.array((way[0], 0.0, way[2])) / max(np.hypot(way[0], way[2]), 1e-6) * np.sqrt(max(1.0 - high * high, 0.0)) + np.array((0.0, high, 0.0))

        along(poses, side, hands, elbows, blades, RATE, edges=edges, lands=lands, single=kind in ONE_EDGE)

        # a dagger is so quick to turn that the same would take its edge off the cut
        if kind != "Stab":
            steadied(poses, side, blades, DRIFT * RATE)

    return poses


# of each kind: the combo, the blows outside it, and the way back after the last one of the combo
KINDS = {
    "Cut": (CUT, CUT_ALONE), "Stab": (STAB, STAB_ALONE), "Thrust": (SPEAR, SPEAR_ALONE),
    "Smash": (SMASH, {f"{name}_Axe": blow for name, blow in SMASH_ALONE.items()}), "Club": (CLUB, {f"{name}_Club": blow for name, blow in SMASH_ALONE.items()}),
}
ON, ANEW, FINISH = "_On", "_Anew", "Finish_"


def built(rig: Rig, grip: Pose, kind: str, blade: tuple) -> dict:
    """{name: poses} of the blows of that kind, each of the combo after the one before it and out of the guard, the first one
    after the last, and the heavy one out of the wind-up of the first."""
    guard, before, clips = Stance(rig, grip, standing(GUARD, SPEARS["Guard"]) if kind == "Thrust" else GUARD), None, {}
    chain, alone = KINDS[kind]

    def made(name: str, blow: Blow, *after, **more) -> Played:
        played = Played(blow, guard, *after, **more)
        clips[name] = poses_of(rig, grip, played, blade, kind)

        return played

    for name, blow in chain.items():
        if before:
            made(name + ANEW, blow, anew=True)

        before = made(name, blow, before)

    first, last = next(iter(chain)), before
    light = Played(chain[first], guard)
    made(first + ON, chain[first], last)
    made(FINISH + name, FINISHES[name][1], last, FINISHES[name][0])

    for name, blow in alone.items():
        made(name, blow, *((light, HELD) if name.startswith("Heavy") else ()))

    return clips


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "twin_flow.glb"
    rig = Rig(Glb(CLIPS / "boss_knight.glb"))
    grip = rig.pose(Glb(CLIPS / "melee.glb").clip("Dual_Idle_Loop")[0], 0.0)
    clips = {}

    for kind in sys.argv[2:] or (*KINDS, LONG):
        end, kind = (LONG, "Cut") if kind == LONG else ("", kind)
        blade = LONG_LENGTH if end else LENGTHS[kind]

        for name, poses in built(rig, grip, kind, blade).items():
            clips[name + end] = poses
            print(f"{name + end:16s} {worst(poses[::2], blade[0], BEHIND.get(kind, 0.0))}")

    every = round(RATE / FILE_RATE)
    write(out, rig, {name: poses[::every] for name, poses in clips.items()}, FILE_RATE)
    print(out, len(clips), "clips", f"{out.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
