"""The shield of the warrior armour as part of how he fights (features/mobs/armor_guard.gd says when; tools_src/armor_moves.py
says what a table is): raised to the eyes between two chains, the sword drawn back by the ear (Shield); driven into him by a
blow it holds (Shield_Hit); hanging at his side once his chain is over, his chest heaving (Winded); and thrown wide when it
has held too much (Guard_Break): two steps back, one knee on the stones and the sword planted to hold him up.

The first three are only seen from the waist up (features/mobs/armor_ward.gd): the legs are of his steps.
"""

from armor_blade_moves import W_CHEST, W_FACE, W_FEET, W_GUARD, W_POINT, W_SHIELD, W_SWORD, seen

# the left shoulder leads and the chest hides behind it
S_CHEST = (-0.92, 0.2, 0.0)
S_SHIELD, S_FACE = (0.03, 0.1, 0.45), ((0.06, 0.97, -0.2), (-1.0, 0.05, 0.05))
S_SWORD, S_POINT = (-0.33, 0.17, -0.12), ((0.1, -0.06, 1.0), (-0.45, 0.88, 0.05))
# bent over himself, both arms let go
T_CHEST = (-0.2, 0.46, 0.05)
T_SHIELD, T_FACE = (0.36, -0.42, 0.2), ((0.1, 0.25, 0.95), (0.12, -0.95, 0.28))
T_SWORD, T_POINT = (-0.36, -0.4, 0.24), ((-0.12, -0.5, 0.85), (0.05, -0.86, -0.5))
STANCE = {word: W_GUARD["words"][word] for word in ("hips", "turn", "feet_l", "feet_r")}
NEVER = (900, 901)


def arms(frame: float, chest: tuple, shield: tuple, face: tuple, sword: tuple, point: tuple) -> dict:
    """Where the chest and both hands are at that frame: places and ways told in the axes of the body."""
    return {
        "chest": (frame, chest), "left": (frame, seen(chest, shield)), "left_to": (frame, seen(chest, *face)),
        "right": (frame, seen(chest, sword)), "right_to": (frame, seen(chest, *point)),
    }


def told(*poses: dict) -> dict:
    return {word: tuple(pose[word] for pose in poses) for word in poses[0]}


def near(place: tuple, *by: float) -> tuple:
    return tuple(round(one + more, 4) for one, more in zip(place, by))


def raised(frame: float, back: float = 0.0, up: float = 0.0, lean: float = 0.0) -> dict:
    """The shield up to the eyes, driven so far back into him: its upper edge goes first."""
    face = (near(S_FACE[0], 0.0, -back * 0.5, -back * 2.2), near(S_FACE[1], back, 0.0, 0.0))

    return arms(frame, near(S_CHEST, back * 1.1, lean, 0.0), near(S_SHIELD, 0.0, up, -back), face, near(S_SWORD, -back * 0.2, up * 0.5, -back * 0.5), S_POINT)


def spent(frame: float, deep: float = 0.0) -> dict:
    """Let go of everything, at that point of a breath."""
    return arms(frame, near(T_CHEST, 0.0, -deep, 0.0), near(T_SHIELD, 0.01 * deep, 0.25 * deep, 0.0), T_FACE, near(T_SWORD, 0.0, 0.25 * deep, 0.0), T_POINT)


SHIELD = {
    "length": 48, "loops": True, "guarded": True,
    "words": {**STANCE, **told(raised(0), raised(24, 0.012, -0.008, 0.02), raised(48)), "look": ((0, (0.95,)),)},
}
SHIELD_HIT = {
    "length": 13, "guarded": True,
    "words": {
        **STANCE, **told(raised(0), raised(1.6, 0.17, 0.05, -0.36), raised(4.5, 0.11, 0.03, -0.16), raised(8, -0.05, -0.02, 0.08), raised(13)),
        "look": ((0, (0.95,)), (1.6, (0.55,)), (6, (0.95,))),
    },
}
WINDED = {
    "length": 44, "loops": True, "guarded": True,
    "words": {**STANCE, **told(spent(0), spent(16, 0.13), spent(44)), "look": ((0, (0.7,)), (16, (0.9,)), (44, (0.7,)))},
}
BREAK = {
    "length": 57, "leaves": 1.0, "home": (43, 57), "scrapes": ((17, 38),),
    "words": {
        "hips": (
            (0, (0.0, 0.86, -0.05)), (2.5, (0.02, 0.89, -0.16)), (7, (0.03, 0.83, -0.33)), (13, (0.02, 0.72, -0.44)), (18, (0.0, 0.485, -0.44)), (20, (0.0, 0.455, -0.43)),
            (26, (0.0, 0.48, -0.43)), (36, (0.0, 0.48, -0.42)), (43, (0.0, 0.72, -0.28)),
        ),
        "turn": ((0, (-0.42, 0.05)), (2.5, (0.05, -0.14)), (7, (0.3, -0.12)), (13, (0.05, 0.0)), (18, (-0.2, 0.14)), (36, (-0.22, 0.1)), (43, (-0.32, 0.12))),
        "chest": (
            (0, W_CHEST), (2.5, (0.45, -0.44, 0.12)), (6, (0.85, -0.36, 0.18)), (13, (0.3, 0.06, 0.08)), (18.5, (-0.12, 0.58, 0.02)), (22, (-0.14, 0.44, 0.0)),
            (28, (-0.16, 0.54, 0.02)), (36, (-0.24, 0.4, 0.0)), (43, (-0.42, 0.24, 0.0)),
        ),
        "feet_l": ((0, W_FEET[0]), (2, W_FEET[0]), (5, (0.13, 0.1, 0.12, 0.1, 0.3)), (8.5, (0.16, 0.0, -0.1, 0.16, 0.0)), (43, (0.16, 0.0, -0.1, 0.14, 0.0))),
        "feet_r": ((0, W_FEET[1]), (7.5, W_FEET[1]), (10.5, (-0.21, 0.09, -0.62, -0.5, 0.5)), (13.5, (-0.19, 0.0, -0.86, -0.3, 0.8)), (18, (-0.18, 0.0, -0.87, -0.2, 1.3)), (36, (-0.18, 0.0, -0.87, -0.2, 1.3)), (43, (-0.19, 0.0, -0.8, -0.5, 0.7))),
        # the arm goes as far as the shoulder lets it, and then it only hangs
        "left": (
            (0, W_SHIELD), (2.5, seen((0.45, -0.44, 0.12), (0.5, 0.26, 0.24))), (6, seen((0.85, -0.36, 0.18), (0.6, 0.34, -0.14))), (10, seen((0.6, -0.1, 0.12), (0.58, 0.02, -0.14))),
            (18, seen((-0.12, 0.58, 0.0), (0.38, -0.42, 0.1))), (36, seen((-0.24, 0.4, 0.0), (0.38, -0.42, 0.12))), (43, seen((-0.42, 0.24, 0.0), (0.3, -0.2, 0.34))),
        ),
        "left_to": (
            (0, W_FACE), (2.5, seen((0.45, -0.44, 0.12), (-0.1, 0.9, 0.1), (0.55, 0.2, 0.8))), (6, seen((0.85, -0.36, 0.18), (-0.35, 0.87, -0.2), (0.85, 0.45, 0.2))),
            (10, seen((0.6, -0.1, 0.12), (-0.1, 0.9, 0.3), (0.9, -0.2, 0.1))), (18, seen((-0.12, 0.58, 0.0), (0.05, 0.3, 0.95), (0.16, -0.95, 0.25))),
            (36, seen((-0.24, 0.4, 0.0), (0.05, 0.3, 0.95), (0.16, -0.95, 0.25))), (43, seen((-0.42, 0.24, 0.0), (0.1, 0.9, 0.3), (-0.5, -0.3, 0.8))),
        ),
        # and the sword finds the floor in front of him
        "right": (
            (0, W_SWORD), (3, seen((0.45, -0.44, 0.12), (-0.54, 0.06, 0.08))), (8, seen((0.7, -0.24, 0.1), (-0.52, 0.04, 0.16))), (13, seen((0.3, 0.06, 0.08), (-0.34, 0.14, 0.4))),
            (17.5, seen((-0.12, 0.58, 0.0), (-0.22, 0.02, 0.4))), (36, seen((-0.24, 0.4, 0.0), (-0.22, 0.03, 0.4))), (43, seen((-0.42, 0.24, 0.0), (-0.36, -0.1, 0.24))),
        ),
        "right_to": (
            (0, W_POINT), (3, seen((0.45, -0.44, 0.12), (-0.7, 0.45, 0.55), (-0.5, 0.2, 0.8))), (8, seen((0.7, -0.24, 0.1), (-0.5, 0.0, 0.86), (-0.2, 0.3, 0.9))),
            (13, seen((0.3, 0.06, 0.08), (-0.1, -0.7, 0.7), (0.35, 0.4, 0.8))), (17.5, seen((-0.12, 0.58, 0.0), (-0.06, -0.96, 0.26), (0.45, 0.2, 0.87))),
            (36, seen((-0.24, 0.4, 0.0), (-0.06, -0.96, 0.26), (0.45, 0.2, 0.87))), (43, seen((-0.42, 0.24, 0.0), (-0.2, 0.3, 0.93), (-0.1, -0.5, 0.8))),
        ),
        "right_elbow": ((0, (-0.75, -0.6, -0.25)), (13, (-0.85, 0.1, -0.4)), (36, (-0.85, 0.1, -0.4)), (43, (-0.75, -0.6, -0.25))),
        "look": ((0, (0.85,)), (2, (0.0,)), (24, (0.1,)), (36, (0.7,)), (43, (0.85,))),
        "head_by": ((0, (0.0,)), (2, (1.0,)), (26, (1.0,)), (36, (0.25,)), (43, (0.0,))),
        "head": ((0, (0.0, 0.0, 0.0)), (2.5, (0.2, -0.5, 0.1)), (7, (0.3, -0.35, 0.12)), (13, (0.1, 0.1, 0.05)), (18.5, (0.0, 0.6, 0.0)), (28, (0.0, 0.45, 0.0))),
    },
}

WARRIOR = {"Shield": SHIELD, "Shield_Hit": SHIELD_HIT, "Winded": WINDED, "Guard_Break": BREAK}


def of(name: str) -> dict:
    return WARRIOR if name == "Warrior" else {}
