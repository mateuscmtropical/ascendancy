"""Poses of the shared skeleton in numpy: read them out of any clip, mix them, turn a bone in the axes of the body, bring
a hand or a foot to a point, and write the result as an animation library .glb. No Blender, no engine.

The character faces +Z, +X is his left, +Y is up. Rotations are (x, y, z, w).
"""

import json
import struct
from pathlib import Path

import numpy as np

from clip_sheet import Glb, sampled

# keys in a second: at 60 a knee that snaps straight between two of them moves the boot by a centimetre
RATE = 120.0
SIDES = ("l", "r")


def unit(value: np.ndarray) -> np.ndarray:
    return value / (np.linalg.norm(value) + 1e-12)


def times(one: np.ndarray, other: np.ndarray) -> np.ndarray:
    x, y, z, w = one
    a, b, c, d = other

    return np.array([w * a + x * d + y * c - z * b, w * b - x * c + y * d + z * a, w * c + x * b - y * a + z * d, w * d - x * a - y * b - z * c])


def times_each(one: np.ndarray, other: np.ndarray) -> np.ndarray:
    """times() of two rows of turns, all at once."""
    return times(one.T, other.T).T


def back(turn: np.ndarray) -> np.ndarray:
    return turn * (-1.0, -1.0, -1.0, 1.0)


def carried(turn: np.ndarray, place: np.ndarray) -> np.ndarray:
    x, y, z, w = turn
    a, b, c = place
    p, q, r = 2.0 * (y * c - z * b), 2.0 * (z * a - x * c), 2.0 * (x * b - y * a)

    return np.array([a + w * p + y * r - z * q, b + w * q + z * p - x * r, c + w * r + x * q - y * p])


def carried_each(turns: np.ndarray, places: np.ndarray) -> np.ndarray:
    """carried() of rows of turns and places, all at once."""
    return carried(turns.T, places.T).T


def about(axis: tuple, angle: float) -> np.ndarray:
    return np.append(unit(np.array(axis, float)) * np.sin(angle / 2.0), np.cos(angle / 2.0))


def between(one: np.ndarray, other: np.ndarray) -> np.ndarray:
    """The shortest turn that takes the way one to the way other."""
    one, other = unit(one), unit(other)
    half = one + other

    if np.linalg.norm(half) < 1e-6:
        return about(np.cross(one, (0.3, 0.9, 0.1)), np.pi)

    half = unit(half)

    return np.append(np.cross(one, half), one @ half)


def slerp(one: np.ndarray, other: np.ndarray, share: float) -> np.ndarray:
    near = one @ other
    other, near = (-other, -near) if near < 0.0 else (other, near)

    if near > 0.9995:
        return unit(one + (other - one) * share)

    angle = np.arccos(np.clip(near, -1.0, 1.0))

    return unit((np.sin((1.0 - share) * angle) * one + np.sin(share * angle) * other) / np.sin(angle))


def ease(share: float, start: float = 0.0, end: float = 1.0) -> float:
    share = float(np.clip((share - start) / (end - start), 0.0, 1.0))

    return share * share * (3.0 - 2.0 * share)


class Rig:
    """The nodes every clip of the game shares, and how they hang from one another."""

    def __init__(self, source: Glb) -> None:
        self.source = source
        self.names = [node["name"] for node in source.nodes]
        self.at = {name: index for index, name in enumerate(self.names)}
        self.parent = [source.parent.get(index, -1) for index in range(len(self.names))]
        self.order = sorted(range(len(self.names)), key=self.depth)
        # the bones at each depth and what each hangs from, to find a whole depth at once
        depths = [self.depth(index) for index in self.order]
        self.levels = [np.array([index for index, deep in zip(self.order, depths) if deep == level]) for level in range(max(depths) + 1)]
        self.above = np.array(self.parent)
        self.hanging = {}
        self.places = np.array([rest[0] for rest in source.rest])
        self.turns = np.array([rest[1] for rest in source.rest])
        self.rest = Pose(self, self.turns.copy(), self.places[self.at["pelvis"]].copy())
        self.rest_world = self.rest.world()

    def depth(self, index: int) -> int:
        return 0 if self.parent[index] < 0 else 1 + self.depth(self.parent[index])

    def children(self, name: str) -> list:
        """The bone and all that hangs from it."""
        found = [self.at[name]]

        for index in self.order:
            if self.parent[index] in found:
                found.append(index)

        return [self.names[index] for index in found]

    def pose(self, tracks: dict, frame: float) -> "Pose":
        turns = self.turns.copy()

        for name, index in self.at.items():
            if (name, "rotation") in tracks:
                turns[index] = sampled(tracks[(name, "rotation")], frame / 30.0, True)

        return Pose(self, turns, sampled(tracks[("pelvis", "translation")], frame / 30.0, False))


class Pose:
    def __init__(self, rig: Rig, turns: np.ndarray, hips: np.ndarray) -> None:
        self.rig, self.turns, self.hips = rig, turns, hips
        self._known = None

    def touch(self) -> None:
        """Somebody changed turns or hips by hand: the places are to be found again."""
        self._known = None

    def copy(self) -> "Pose":
        return Pose(self.rig, self.turns.copy(), self.hips.copy())

    def world(self) -> tuple:
        """(places, turns) of every bone in the axes of the body."""
        if self._known is not None:
            return self._known

        rig = self.rig
        places, turns = rig.places.copy(), self.turns.copy()
        places[rig.at["pelvis"]] = self.hips

        for level in rig.levels[1:]:
            self.hang(places, turns, level)

        self._known = (places, turns)

        return self._known

    def hang(self, places: np.ndarray, turns: np.ndarray, level: np.ndarray) -> None:
        """The places and turns of these bones (rows of both, still against what they hang from) in the axes of the body."""
        above = self.rig.above[level]
        places[level] = places[above] + carried_each(turns[above], places[level])
        turns[level] = times_each(turns[above], turns[level])

    def place(self, name: str) -> np.ndarray:
        return self.world()[0][self.rig.at[name]]

    def turn(self, name: str) -> np.ndarray:
        return self.world()[1][self.rig.at[name]]

    def mixed(self, other: "Pose", share: float, bones: list | None = None) -> "Pose":
        """This pose with share of the other in it; only in these bones, when given."""
        made = self.copy()

        for name in bones if bones is not None else self.rig.names:
            index = self.rig.at[name]
            made.turns[index] = slerp(self.turns[index], other.turns[index], share)

        if bones is None or "pelvis" in bones:
            made.hips = self.hips + (other.hips - self.hips) * share

        return made

    def lay(self, name: str, turn: np.ndarray) -> "Pose":
        """The bone turned to turn, in the axes of the body."""
        rig = self.rig
        index = rig.at[name]
        places, turns = self.world()
        self.turns[index] = unit(times(back(turns[rig.parent[index]]), turn))

        # only what hangs from it moves: the rest is known already
        if name not in rig.hanging:
            below = {rig.at[bone] for bone in rig.children(name)}
            rig.hanging[name] = [np.array(kept) for level in rig.levels if (kept := [bone for bone in level if bone in below])]

        places, turns = places.copy(), turns.copy()

        for level in rig.hanging[name]:
            places[level] = self.hips if rig.at["pelvis"] in level else rig.places[level]
            turns[level] = self.turns[level]
            self.hang(places, turns, level)

        self._known = (places, turns)

        return self

    def bend(self, name: str, axis: tuple, angle: float) -> "Pose":
        """The bone, and what hangs from it, turned about an axis of the body."""
        return self.lay(name, times(about(axis, angle), self.turn(name)))

    def reach(self, chain: tuple, target: np.ndarray, pole: np.ndarray) -> "Pose":
        """The chain (upper, lower, end) with its end at target and its middle joint toward pole (a way)."""
        places, _ = self.world()
        root, middle, end = (places[self.rig.at[name]] for name in chain)
        upper, lower = np.linalg.norm(middle - root), np.linalg.norm(end - middle)
        way = target - root
        far = float(np.clip(np.linalg.norm(way), abs(upper - lower) + 1e-4, (upper + lower) * 0.9995))
        way = unit(way)
        along = (upper * upper + far * far - lower * lower) / (2.0 * far)
        out = unit(pole - way * (pole @ way))
        elbow = root + way * along + out * np.sqrt(max(upper * upper - along * along, 0.0))
        self.lay(chain[0], times(between(middle - root, elbow - root), self.turn(chain[0])))
        places, _ = self.world()
        middle, end = places[self.rig.at[chain[1]]], places[self.rig.at[chain[2]]]

        return self.lay(chain[1], times(between(end - middle, root + way * far - middle), self.turn(chain[1])))

    def hand(self, side: str, target: tuple, pole: tuple, blade: tuple) -> "Pose":
        """The hand at target, the elbow toward pole and the blade pointing that way; the wrist gives half the roll."""
        self.reach((f"upperarm_{side}", f"lowerarm_{side}", f"hand_{side}"), np.array(target, float), np.array(pole, float))
        hand = self.turn(f"hand_{side}")

        # the blade leaves the fist along the z of the hand
        return self.lay(f"hand_{side}", times(between(carried(hand, np.array((0.0, 0.0, 1.0))), np.array(blade, float)), hand))

    def foot(self, side: str, ankle: np.ndarray, turn: np.ndarray) -> "Pose":
        places, _ = self.world()
        hip, knee, heel = (places[self.rig.at[f"{bone}_{side}"]] for bone in ("thigh", "calf", "foot"))
        pole = knee - (hip + heel) / 2.0 + np.array((0.0, 0.0, 0.05))
        self.reach((f"thigh_{side}", f"calf_{side}", f"foot_{side}"), ankle, pole)

        return self.lay(f"foot_{side}", turn)

    def sink(self, move: tuple) -> "Pose":
        """The hips moved by move with both feet where they are."""
        places, turns = self.world()
        feet = {side: (places[self.rig.at[f"foot_{side}"]].copy(), turns[self.rig.at[f"foot_{side}"]].copy()) for side in SIDES}
        self.shift(move)

        for side in SIDES:
            self.foot(side, *feet[side])

        return self

    def shift(self, move: tuple) -> "Pose":
        above = self.rig.parent[self.rig.at["pelvis"]]
        self.hips = self.hips + carried(back(self.world()[1][above]), np.array(move, float))
        self.touch()

        return self

    def mirror(self, bone: str) -> "Pose":
        """The other side's chain from bone (its name without the side) in the mirror, seen from the chest: right to left."""
        flip = np.array((1.0, -1.0, -1.0, 1.0))
        rest, chest = self.rig.rest_world[1], self.rig.at["spine_03"]
        lean = times(self.world()[1][chest], back(rest[chest]))
        source = self.world()[1]

        for name in self.rig.children(f"{bone}_r"):
            other = f"{name[:-2]}_l"
            one, two = self.rig.at[name], self.rig.at[other]
            told = times(back(lean), times(source[one], back(rest[one])))
            self.lay(other, times(lean, times(told * flip, rest[two])))

        return self


def write(path: Path, rig: Rig, clips: dict, rate: float = RATE) -> None:
    """An animation library with the skeleton of the rig: {name: poses, rate of them in a second}."""
    skin = rig.source.json["skins"][0]
    keep = {key: rig.source.json[key] for key in ("asset", "scene", "scenes", "nodes")}
    chunks, views, accessors, animations = [], [], [], []

    def stored(values: np.ndarray, kind: str) -> int:
        values = values.astype("<f4")
        views.append({"buffer": 0, "byteOffset": sum(map(len, chunks)), "byteLength": values.nbytes})
        accessor = {"bufferView": len(views) - 1, "componentType": 5126, "count": len(values), "type": kind}

        if kind == "SCALAR":
            accessor |= {"min": [float(values.min())], "max": [float(values.max())]}

        accessors.append(accessor)
        chunks.append(values.tobytes())

        return len(accessors) - 1

    inverse = stored(rig.source.read(skin["inverseBindMatrices"]), "MAT4")

    for name, poses in clips.items():
        seconds = stored(np.arange(len(poses)) / rate, "SCALAR")
        samplers, channels = [], []

        for bone in [rig.names[index] for index in rig.order]:
            index = rig.at[bone]
            values = np.array([pose.turns[index] for pose in poses])

            for at in range(1, len(values)):
                values[at] *= -1.0 if values[at] @ values[at - 1] < 0.0 else 1.0

            samplers.append({"input": seconds, "output": stored(values, "VEC4"), "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": index, "path": "rotation"}})

        samplers.append({"input": seconds, "output": stored(np.array([pose.hips for pose in poses]), "VEC3"), "interpolation": "LINEAR"})
        channels.append({"sampler": len(samplers) - 1, "target": {"node": rig.at["pelvis"], "path": "translation"}})
        animations.append({"name": name, "samplers": samplers, "channels": channels})

    binary = b"".join(chunks)
    keep |= {
        "skins": [skin | {"inverseBindMatrices": inverse}], "animations": animations, "accessors": accessors,
        "bufferViews": views, "buffers": [{"byteLength": len(binary)}],
    }
    text = json.dumps(keep, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(
        struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(binary))
        + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(binary), b"BIN\0") + binary
    )
