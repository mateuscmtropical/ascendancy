"""Proposal for the wolf of floor 1: `art/creatures/wolf_grey/wolf_grey.glb`. See `creature_pipeline.py`.
The wolf in the game is still `build_wolf.py`; this one waits for the owner.

The raw model reads as a pale blue lion: a mane as tall as the body, a short broad muzzle, no ears to see and a
thin upright tail with a tuft (loose from the body in the raw file). Before the skin is rebuilt (`reshape`):
the mane is pressed into the neck and back, the muzzle is pulled longer and narrower, two pointed ears and a
low brush of a tail are added, and the lion's tail is dropped. The coat is tinted grey-brown. Without the mane
the animal is lower, so it is built a little larger (`SIZE`). Same skeleton and clips as `build_wolf.py`; the
tail bones follow the new tail, which is carried low behind the rump, and the lower jaw has a bone of its own: it
drops as the wolf springs and snaps shut on the bite (the raw mouth is modelled half open).
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_wolf  # noqa: E402
import creature_pipeline as pipeline  # noqa: E402
from creature_pipeline import pulse, ramp  # noqa: E402

SIZE = 1.2
FUR_AT = (0.2, 0.1, 0.45)
build_wolf.LYING_SAG = 0.26  # the larger body has to lie as low as the smaller one did


def sized(*values: float) -> tuple:
    return tuple(value * SIZE for value in values)


def sized_leg(leg: dict) -> dict:
    return {**leg, "top": sized(*leg["top"]), **{key: leg[key] * SIZE for key in ("ankle_height", "bend", "skin_below", "fence_band")}}


# carried behind the rump and clear of the hocks: a tail hanging against a hind leg grows into its skin
TAIL = [sized(0, 0.30, 0.42), sized(0, 0.43, 0.40), sized(0, 0.55, 0.34), sized(0, 0.64, 0.25)]
TAIL_BONES = {"tail": (TAIL[0], TAIL[1]), "tail_tip": (TAIL[1], TAIL[2]), "tail_end": (TAIL[2], TAIL[3])}

JAW_SHUT = 14.0  # degrees from the half-open rest to closed


def attack(time: float) -> dict:
    gape = pulse(time, 0.36, 0.46, 0.52)
    bite = ramp(time, 0.5, 0.54) * (1.0 - ramp(time, 0.7, 0.9))

    return {**build_wolf.attack(time), "jaw": {"rot": (JAW_SHUT * bite - 26.0 * gape, 0.0, 0.0)}}


def hit(time: float) -> dict:
    return {**build_wolf.hit(time), "jaw": {"rot": (-18.0 * build_wolf.hit_jolt(time), 0.0, 0.0)}}


def death(time: float) -> dict:
    return {**build_wolf.death(time), "jaw": {"rot": (-20.0 * pulse(time, 0.0, 0.12, 0.4) - 10.0 * ramp(time, 0.8, 1.3), 0.0, 0.0)}}


CONFIG = {
    **build_wolf.CONFIG,
    "species": "wolf_grey",
    "source": "wolf",
    "height": 0.9 * SIZE,
    "review_span": 1.9,
    # the lion's tail goes far under the ground and is cut off with the display base
    "move_islands": [{"box": ((-0.4, 0.2, 0.1), (0.0, 0.6, 0.8)), "by": (0.0, 0.0, -5.0), "least_vertices": 5000}],
    "reshape": [
        {"kind": "tube", "below": 0.1 * SIZE,
         "path": [sized(0, 0.34, 0.36), sized(0, 0.10, 0.45), sized(0, -0.12, 0.48), sized(0, -0.28, 0.49), sized(0, -0.40, 0.47)],
         "across": sized(0.17, 0.16, 0.15, 0.11, 0.09), "up": sized(0.14, 0.16, 0.15, 0.11, 0.09)},
        {"kind": "stretch", "from_y": -0.36 * SIZE, "by": 1.45, "taper": 0.15, "reach": 0.15 * SIZE, "centre": sized(0.0, 0.46)},
        {"kind": "lathe", "path": [sized(0.07, -0.27, 0.56), sized(0.085, -0.26, 0.65), sized(0.095, -0.25, 0.715)], "radii": sized(0.05, 0.036, 0.0), "thin": 0.6, "colour_at": sized(*FUR_AT)},
        {"kind": "lathe", "path": [sized(-0.07, -0.27, 0.56), sized(-0.085, -0.26, 0.65), sized(-0.095, -0.25, 0.715)], "radii": sized(0.05, 0.036, 0.0), "thin": 0.6, "colour_at": sized(*FUR_AT)},
        {"kind": "lathe", "path": [sized(0, 0.22, 0.42), TAIL[0], TAIL[1], sized(0, 0.49, 0.375), TAIL[2], sized(0, 0.60, 0.30), TAIL[3]],
         "radii": sized(0.03, 0.036, 0.05, 0.058, 0.055, 0.04, 0.008), "colour_at": sized(*FUR_AT)},
    ],
    "tint": {"grey": 0.8, "by": (0.82, 0.78, 0.72)},
    "bones": [(name, parent, *TAIL_BONES.get(name, (sized(*head), sized(*tail)))) for name, parent, head, tail in build_wolf.CONFIG["bones"]]
    + [("jaw", "head", (0, -0.37, 0.52), (0, -0.475, 0.495))],
    "clips": {**build_wolf.CONFIG["clips"], "Attack": (1.1, attack), "Hit": (0.45, hit), "Death": (1.5, death)},
    "legs": {name: sized_leg(leg) for name, leg in build_wolf.CONFIG["legs"].items()},
}

if __name__ == "__main__":
    pipeline.build(CONFIG)
