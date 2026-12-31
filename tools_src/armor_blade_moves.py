"""The moves of the living armours that fight hand to hand (tools_src/armor_moves.py says what a table is).

The warrior is the knight behind the shield (the Lothric and the Crucible knights of the reference): he takes his time to
draw, drives the whole body into the cut and holds its end, and the shield opens and closes with the chest. The assassin is
the Black Knife one: low, never still between two blows, both daggers in each of them, in the air as much as on the ground.
"""

import numpy as np

from clip_poses import about, back, carried, times

REGULAR, HEAVY, DASH = "ual2/Sword_Regular_Combo", "ual2/Sword_Heavy_Combo", "ual2/Sword_Dash"
HOOK, SCRATCH, THROW, SPRINT = "ual2/Melee_Hook", "ual2/Zombie_Scratch", "ual2/OverhandThrow", "ual1/Sprint_Loop"
LEAP, LANDING = "ual2/NinjaJump_Start", "ual2/NinjaJump_Land"


def seen(chest: tuple, *ways: tuple) -> tuple:
    """Ways and places told in the axes of the body, in those of a chest turned and leaned so."""
    turn = back(times(about((0, 1, 0), chest[0]), about((1, 0, 0), chest[1])))

    return tuple(float(round(value, 4)) for way in ways for value in carried(turn, np.array(way, float)))


def held(frames: tuple, *values: tuple) -> tuple:
    """The same values at each of these frames."""
    return tuple((frame, *values) for frame in frames)


# the shield before the chest, its face to the enemy; the sword by the right hip, its point up and ahead
W_CHEST = (-0.6, 0.14, 0.0)
W_SHIELD, W_FACE = seen(W_CHEST, (0.1, -0.02, 0.4)), seen(W_CHEST, (0.0, 0.98, -0.12), (-1.0, 0.0, 0.05))
W_SWORD, W_POINT = seen(W_CHEST, (-0.36, -0.24, 0.05)), seen(W_CHEST, (-0.2, 0.72, 0.66), (-0.1, -0.6, 0.75))
W_FEET = ((0.09, 0.0, 0.34, 0.05, 0.0), (-0.2, 0.0, -0.32, -0.95, 0.0))
W_GUARD = {
    "length": 1, "words": {
        "hips": ((0, (0.0, 0.86, -0.05)),), "turn": ((0, (-0.42, 0.05)),), "chest": ((0, W_CHEST),), "feet_l": ((0, W_FEET[0]),), "feet_r": ((0, W_FEET[1]),),
        "left": ((0, W_SHIELD),), "left_to": ((0, W_FACE),), "right": ((0, W_SWORD),), "right_to": ((0, W_POINT),),
    },
}
# the shield arm while the sword cuts: part of it goes with the chest, before the body
COVER = {"left": ((0, W_SHIELD),), "left_to": ((0, W_FACE),)}
# where the chest is in the bash, and in the thrust: drawn back, driven in
W_BACK, W_HIT = (0.55, -0.06, 0.0), (-1.12, 0.42, 0.0)
W_DRAWN, W_DRIVEN = (-1.05, 0.12, 0.0), (0.7, 0.34, 0.0)
W_RAM = (-0.8, 0.62, 0.0)
STRAIGHT = ((0.02, 0.03, 1.0), (-0.5, 0.85, 0.0))

WARRIOR = {
    # sinks with the blade behind him, and sweeps it up from the ground as he comes round
    "Sweep": {
        "length": 40, "cuts": (15,), "home": (27, 40), "leaves": 5,
        "parts": ((HEAVY, False, ((0, 4.5), (5, 8.2), (10, 10.4), (12.6, 11.8), (15, 14.7), (17, 16.7), (20, 18.2), (28, 21))),),
        "words": {**COVER, "left_by": ((0, 0.9), (9, 0.75), (15, 0.35), (22, 0.45), (30, 0.9))},
    },
    # up from the right hip and back across: the two halves of one turn of the hips
    "Two_Cuts": {
        "length": 47, "cuts": (12.6, 25), "home": (35, 47), "leaves": 5,
        "parts": ((REGULAR, False, ((0, 1.5), (5, 4.2), (9.5, 5.7), (11.2, 6.5), (12.6, 7.55), (14.4, 9.4), (17, 12), (20.5, 16.8), (23, 19.6), (25, 21.7), (27, 24), (30, 27), (36, 30.5))),),
        "words": {**COVER, "left_by": ((0, 0.9), (8, 0.7), (13, 0.35), (20, 0.5), (25, 0.3), (32, 0.4), (38, 0.9))},
    },
    # right round on one foot, and down from over the head with all of it
    "Round_Cut": {
        "length": 42, "cuts": (15,), "home": (29, 42), "leaves": 4,
        "parts": ((REGULAR, False, ((0, 31.5), (3, 34.5), (7, 38.8), (11, 43.2), (13.2, 45.4), (15, 46.95), (17, 49), (20, 52), (30, 57))),),
        "words": {**COVER, "left_by": ((0, 0.8), (6, 0.5), (15, 0.35), (24, 0.5), (31, 0.9))},
    },
    # up from the left hip, round, and the backhand that falls on it
    "Rise_And_Fall": {
        "length": 50, "cuts": (12, 27), "home": (37, 50), "leaves": 5,
        "parts": ((HEAVY, False, ((0, 28.5), (5, 30.4), (9.5, 32.4), (12, 34.15), (14.5, 36.6), (18, 40.5), (21.5, 45.5), (24.5, 50.5), (27, 53.85), (29, 55.2), (37, 58))),),
        "words": {**COVER, "left_by": ((0, 0.8), (6, 0.5), (12, 0.35), (20, 0.4), (27, 0.35), (34, 0.6), (39, 0.9))},
    },
    # one knee up and the sword over the head, held there, and down with the whole weight of the iron
    "Statue_Blow": {
        "length": 62, "cuts": (28.5,), "home": (47, 62), "leaves": 7,
        "parts": ((HEAVY, False, ((0, 62), (6, 66), (12, 70.5), (18, 73.8), (24, 75.3), (26.5, 77), (28.5, 78.72), (30.5, 80.6), (34, 83), (48, 94))),),
        "words": {**COVER, "left_by": ((0, 0.9), (12, 0.6), (24, 0.5), (28.5, 0.3), (40, 0.4), (50, 0.9))},
    },
    # the left shoulder draws back, a long step, and the whole of him goes in behind the shield; the sword stays drawn back
    "Bash": {
        "length": 33, "cuts": (10.2,), "home": (20, 33), "leaves": 1,
        "words": {
            "hips": ((0, (0.0, 0.86, -0.05)), (4.4, (-0.04, 0.74, -0.24)), (7, (-0.02, 0.8, -0.08)), (10.2, (0.03, 0.64, 0.24)), (12.6, (0.03, 0.6, 0.29)), (20, (0.02, 0.66, 0.22))),
            "turn": ((0, (-0.42, 0.05)), (4.4, (0.2, -0.06)), (7, (0.05, 0.1)), (10.2, (-0.85, 0.2)), (12.6, (-0.95, 0.16)), (20, (-0.85, 0.12))),
            "chest": ((0, W_CHEST), (4.4, W_BACK), (6.8, (0.35, 0.16, 0)), (10.2, W_HIT), (12.6, (-1.25, 0.46, 0)), (20, (-1.05, 0.34, 0))),
            "feet_l": ((0, W_FEET[0]), (3, W_FEET[0]), (5.6, (0.12, 0.24, 0.4, 0.1, -0.1)), (7.6, (0.1, 0.16, 0.72, 0.0, -0.35)), (9.4, (0.1, 0.0, 0.82, 0.0, 0.0)), (20, (0.1, 0.0, 0.8, 0.0, 0.0))),
            "feet_r": ((0, W_FEET[1]), (6, W_FEET[1]), (10.2, (-0.19, 0.0, -0.3, -0.7, 0.75)), (20, (-0.19, 0.0, -0.3, -0.7, 0.8))),
            "left": ((0, W_SHIELD), (4.4, seen(W_BACK, (0.4, 0.08, -0.04))), (6.8, seen(W_BACK, (0.38, 0.06, 0.06))), (10.2, seen(W_HIT, (0.02, 0.0, 0.7))), (12.6, seen(W_HIT, (0.0, -0.02, 0.7))), (20, seen(W_HIT, (0.04, -0.06, 0.52)))),
            "left_to": ((0, W_FACE), (4.4, seen(W_BACK, (0.25, 0.95, -0.15), (-0.75, 0.1, 0.65))), (6.8, seen(W_BACK, (0.2, 0.97, -0.1), (-0.85, 0.05, 0.5))), *held((10.2, 20), seen(W_HIT, (0.05, 1.0, 0.05), (-1.0, 0.05, 0.0)))),
            "right": ((0, W_SWORD), (5, seen(W_BACK, (-0.34, -0.14, 0.28))), (10.2, seen(W_HIT, (-0.44, -0.12, -0.4))), (20, seen(W_HIT, (-0.44, -0.18, -0.32)))),
            "right_to": ((0, W_POINT), (5, seen(W_BACK, (-0.1, 0.6, 0.8), (-0.1, -0.8, 0.6))), *held((10.2, 20), seen(W_HIT, (-0.5, 0.35, -0.8), (-0.3, -0.9, -0.2)))),
        },
    },
    # behind the shield, the sword drawn to the hip; one long low leap, and it goes in as he lands
    "Thrust": {
        "length": 40, "cuts": (18,), "home": (27, 40), "leaves": 1,
        "words": {
            "hips": ((0, (0.0, 0.86, -0.05)), (6, (-0.02, 0.7, -0.2)), (8.5, (-0.02, 0.68, -0.18)), (13, (0.0, 0.82, 0.02)), (18, (0.02, 0.64, 0.16)), (21, (0.02, 0.58, 0.2)), (27, (0.02, 0.62, 0.17))),
            "turn": ((0, (-0.42, 0.05)), (6, (-0.8, 0.02)), (12, (-0.7, 0.2)), (18, (0.5, 0.16)), (21, (0.6, 0.1)), (27, (0.55, 0.08))),
            "chest": ((0, W_CHEST), (6, W_DRAWN), (13.5, (-1.0, 0.3, 0)), (18, W_DRIVEN), (21, (0.82, 0.4, 0)), (27, (0.72, 0.32, 0))),
            "feet_l": ((0, W_FEET[0]), (7.5, W_FEET[0]), (11, (0.12, 0.2, -0.3, 0.2, 0.9)), (14.5, (0.17, 0.22, -0.72, 0.45, 1.1)), (17.6, (0.2, 0.0, -0.62, 0.6, 0.8)), (27, (0.2, 0.0, -0.6, 0.65, 0.6))),
            "feet_r": ((0, W_FEET[1]), (5, W_FEET[1]), (7.5, (-0.2, 0.1, -0.2, -0.5, 0.5)), (11.5, (-0.16, 0.36, 0.24, -0.1, 0.4)), (14.8, (-0.14, 0.2, 0.62, 0.0, -0.25)), (17.4, (-0.13, 0.0, 0.7, 0.05, 0.0)), (27, (-0.13, 0.0, 0.68, 0.05, 0.0))),
            "right": ((0, W_SWORD), (6, seen(W_DRAWN, (-0.26, -0.1, -0.3))), (14.4, seen(W_DRAWN, (-0.26, -0.06, -0.34))), (18, seen(W_DRIVEN, (-0.02, 0.0, 0.68))), (21, seen(W_DRIVEN, (-0.02, -0.02, 0.7))), (27, seen(W_DRIVEN, (-0.04, -0.04, 0.6)))),
            "right_to": ((0, W_POINT), (6, seen(W_DRAWN, *STRAIGHT)), (14.4, seen(W_DRAWN, *STRAIGHT)), *held((18, 27), seen(W_DRIVEN, *STRAIGHT))),
            "left": ((0, W_SHIELD), (6, seen(W_DRAWN, (0.16, 0.0, 0.44))), (14, seen(W_DRAWN, (0.14, 0.02, 0.42))), (18, seen(W_DRIVEN, (0.4, -0.12, -0.12))), (27, seen(W_DRIVEN, (0.42, -0.14, -0.04)))),
            "left_to": ((0, W_FACE), *held((6, 14), seen(W_DRAWN, (0.05, 1.0, -0.05), (-1.0, 0.05, 0.05))), *held((18, 27), seen(W_DRIVEN, (0.0, 0.98, 0.1), (-0.35, 0.0, -0.95)))),
        },
    },
    # runs him down behind the shield, rams with it, and the sword that trailed behind comes round after it
    "Rush": {
        "length": 53, "cuts": (21, 32), "home": (39, 53), "leaves": 4,
        "parts": (
            (SPRINT, False, ((0, 3), (4, 6), (18.5, 20.5))),
            (HOOK, True, ((19.6, 6.8), (21, 8), (24, 9.6))),
            (HEAVY, False, ((27, 10.6), (29.8, 12.3), (32, 14.7), (34, 16.2), (37, 17.2), (45, 18))),
        ),
        "words": {
            "sway": ((0, (0, -0.05, 0)), (10, (0, -0.1, 0)), (18, (0, -0.1, 0)), (21, (0, 0.12, -0.04)), (25, (0, 0.08, 0)), (29, (0, 0, 0)), (53, (0, 0, 0))),
            "about": ((0, (0.0,)), (32, (0.0,)), (37, (-0.4,)), (53, (-0.4,))), "coil": ((0, (0, 0, 0)), (32, (0, 0, 0)), (38, (-0.3, 0, 0)), (53, (-0.3, 0, 0))),
            "chest": ((0, W_CHEST), (5, W_RAM), (17.5, W_RAM), (21, W_HIT), (24, (-1.15, 0.42, 0))), "chest_by": ((0, 1), (24, 1), (28.5, 0), (53, 0)),
            "left": ((0, W_SHIELD), (5, seen(W_RAM, (0.06, 0.06, 0.34))), (17.5, seen(W_RAM, (0.08, 0.06, 0.3))), (21, seen(W_HIT, (0.02, -0.04, 0.64))), (24, seen(W_HIT, (0.02, -0.04, 0.58))), (31, W_SHIELD)),
            "left_to": ((0, W_FACE), *held((5, 17.5), seen(W_RAM, (0.0, 1.0, 0.1), (-1.0, 0.0, 0.0))), *held((21, 24), seen(W_HIT, (0.05, 1.0, 0.05), (-1.0, 0.05, 0.0))), (31, W_FACE)),
            "left_by": ((0, 1), (24, 1), (30, 0.4), (36, 0.45), (44, 0.9)),
            "right": ((0, W_SWORD), (6, seen(W_RAM, (-0.4, -0.16, -0.34))), (24, seen(W_HIT, (-0.44, -0.12, -0.36)))),
            "right_to": ((0, W_POINT), *held((6, 24), seen(W_RAM, (-0.4, 0.1, -0.9), (-0.3, -0.95, 0.0)))), "right_by": ((0, 1), (24, 1), (28.5, 0), (53, 0)),
        },
    },
}

# a hunter's crouch: the right side ahead, one blade before the knee and the other drawn back
A_CHEST = (0.35, 0.6, 0.0)
A_RIGHT, A_RIGHT_TO = seen(A_CHEST, (-0.26, -0.22, 0.46)), seen(A_CHEST, (0.2, 0.25, 0.95), (0.3, -0.9, 0.1))
A_LEFT, A_LEFT_TO = seen(A_CHEST, (0.5, -0.24, 0.02)), seen(A_CHEST, (0.15, -0.1, 0.98), (-0.2, -0.95, 0.0))
A_GUARD = {
    "length": 1, "words": {
        "hips": ((0, (0.0, 0.68, -0.08)),), "turn": ((0, (0.45, 0.16)),), "chest": ((0, A_CHEST),),
        "feet_l": ((0, (0.26, 0.0, -0.4, 0.85, 0.3)),), "feet_r": ((0, (-0.16, 0.0, 0.34, 0.0, 0.0)),),
        "right": ((0, A_RIGHT),), "right_to": ((0, A_RIGHT_TO),), "left": ((0, A_LEFT),), "left_to": ((0, A_LEFT_TO),),
    },
}
# both arms out from the shoulders, the blades going on from them: turning, they draw one ring
WINGS = {
    "right": ((0, (-0.6, -0.12, 0.2)),), "right_to": ((0, (-0.93, -0.05, 0.36, 0.36, -0.1, 0.93)),), "right_elbow": ((0, (-0.4, -0.5, -0.75)),),
    "left": ((0, (0.6, -0.16, 0.05)),), "left_to": ((0, (0.95, -0.05, -0.3, 0.3, -0.1, 0.95)),), "left_elbow": ((0, (0.4, -0.5, -0.75)),),
}
# the dagger that comes down out of the leap, in both hands over the head
A_RISEN, A_FALLEN = (0.0, -0.25, 0.0), (0.1, 0.95, 0.0)
ASSASSIN = {
    "Stabs": {
        "length": 33, "cuts": (8.4, 15), "home": (22, 33), "leaves": 3.5,
        "parts": (
            (HOOK, False, ((0, 0.5), (4, 4.5), (6.2, 6.2), (8.4, 8), (10.6, 9.8))),
            (HOOK, True, ((12.2, 5.2), (13.4, 6.6), (15, 8), (18, 10.4), (22, 13))),
        ),
    },
    # across him from her left hip, and both arms are open: ready to shut
    "Slice": {
        "length": 27, "cuts": (9,), "home": (16, 27), "leaves": 3.5,
        "parts": ((REGULAR, False, ((0, 17.6), (4, 19.2), (7, 20.5), (9, 21.7), (10.6, 23.4), (16, 26))),),
        "words": {
            "left": ((0, A_LEFT), (5, (0.34, -0.2, 0.3)), (9, (0.5, -0.14, 0.24)), (12, (0.62, -0.02, 0.08)), (16, (0.6, -0.06, 0.06))),
            "left_to": ((0, A_LEFT_TO), (5, (-0.3, 0.2, 0.93, -0.6, -0.8, 0.0)), (9, (0.6, 0.1, 0.8, 0.0, -0.95, 0.2)), *held((12, 16), (0.9, 0.15, 0.4, 0.0, -0.95, 0.3))),
            "sway": ((0, (0, 0, 0)), (9, (0, -0.06, 0.04)), (16, (0, -0.06, 0.04)), (27, (0, 0, 0))),
        },
    },
    # nearly lying on the turn, one blade after the other
    "Spin": {
        "length": 32, "cuts": (9.6, 14.4), "home": (21, 32), "leaves": 3,
        "parts": ((REGULAR, False, ((0, 31.5), (4, 33.8), (8, 35.4), (9.6, 36.4), (12, 39.2), (14.4, 42.7), (17, 45), (21, 46))),),
        "words": {**WINGS, "sway": ((0, (0, 0, 0)), (6, (0, -0.2, 0)), (14, (0, -0.3, 0)), (18, (0, -0.24, 0)), (32, (0, -0.1, 0))), "coil": ((0, (0, 0, 0)), (8, (0, 0.35, 0)), (14, (0, 0.55, 0)), (20, (0, 0.5, 0)), (32, (0, 0, 0)))},
    },
    # wound up small, and through: she ends low past the cut with both arms open
    "Dash": {
        "length": 37, "cuts": (12.6,), "home": (25, 37), "leaves": 3.5,
        "parts": ((DASH, False, ((0, 1.5), (4, 4.2), (8, 6.0), (10.6, 7.9), (12.6, 9.8), (14.2, 11.6), (17, 13.5), (25, 19))),),
        "words": {"sway": ((0, (0, 0, 0)), (5, (0, -0.08, 0)), (12.6, (0, -0.1, 0.05)), (25, (0, -0.06, 0)))},
    },
    # both arms flung wide, and shut on him like jaws
    "Rake": {
        "length": 31, "cuts": (11,), "home": (20, 31), "leaves": 4,
        "parts": ((SCRATCH, False, ((0, 7), (5, 12.5), (9, 16), (11, 18.2), (13.4, 19.8), (20, 20.8))),),
        "words": {
            "coil": ((0, (0, 0, 0)), (9, (0, 0, 0)), (12.4, (0, -0.42, 0)), (20, (0, -0.5, 0)), (31, (0, 0, 0))),
            "left": ((0, A_LEFT), (5, (0.6, 0.1, -0.05)), (9, (0.58, 0.16, -0.05)), (11, (0.16, -0.06, 0.5)), (13, (-0.2, -0.2, 0.42)), (20, (-0.16, -0.24, 0.4))),
            "left_to": ((0, A_LEFT_TO), *held((5, 9), (0.5, 0.7, 0.5, -0.4, -0.7, 0.6)), (11, (0.1, 0.1, 1.0, -0.9, -0.3, 0.1)), *held((13, 20), (-0.85, -0.3, 0.4, -0.4, 0.0, -0.9))),
        },
    },
    # off the ground with the arms crossed over her head; they fly open at the top of it, and both blades come down with
    # all her weight and end behind her, like wings
    "Leap": {
        "length": 47, "cuts": (21.6,), "home": (34, 47), "leaves": 3, "aloft": ((6, 21, 1.25),),
        "parts": ((LEAP, False, ((0, 0), (4, 0.4), (6.5, 1.4), (10, 5), (16, 10))), (LANDING, False, ((19.6, 1.8), (21.6, 3.4), (24, 5), (34, 8)))),
        "words": {
            "chest": ((0, A_CHEST), (5, (0.1, 0.75, 0)), (10, A_RISEN), (15, (0.0, -0.34, 0)), (18.6, (0.0, -0.2, 0)), (21.6, A_FALLEN), (25, (0.15, 1.12, 0)), (34, (0.2, 1.0, 0))),
            "right": ((0, A_RIGHT), (5, seen((0.1, 0.75, 0), (-0.42, -0.2, -0.25))), (7.4, (-0.52, 0.12, 0.26)), (10, seen(A_RISEN, (0.12, 0.54, 0.06))), (14.4, seen(A_RISEN, (-0.7, 0.36, 0.02))), (18.4, seen(A_RISEN, (-0.6, 0.48, 0.0))), (21.6, seen(A_FALLEN, (-0.14, -0.2, 0.56))), (24.4, seen(A_FALLEN, (-0.5, -0.3, 0.0))), (34, seen(A_FALLEN, (-0.52, -0.12, -0.2)))),
            "right_to": ((0, A_RIGHT_TO), (5, seen((0.1, 0.75, 0), (-0.1, -0.2, -0.95), (0, -1, 0.2))), (7.4, (-0.5, 0.55, 0.67, 0.1, -0.7, 0.6)), (10, seen(A_RISEN, (0.6, 0.3, -0.74), (0.1, 0.9, 0.42))), *held((14.4, 18.4), seen(A_RISEN, (-0.4, 0.9, -0.12), (0.0, 0.12, 0.99))), (21.6, seen(A_FALLEN, (0.12, -0.36, 0.92), (0.0, -0.92, -0.36))), *held((24.4, 34), seen(A_FALLEN, (-0.5, -0.12, -0.85), (-0.3, -0.9, 0.3)))),
            "left": ((0, A_LEFT), (5, seen((0.1, 0.75, 0), (0.42, -0.2, -0.25))), (7.4, (0.52, 0.12, 0.26)), (10, seen(A_RISEN, (-0.12, 0.5, 0.0))), (14.4, seen(A_RISEN, (0.7, 0.36, 0.02))), (18.4, seen(A_RISEN, (0.6, 0.48, 0.0))), (21.6, seen(A_FALLEN, (0.14, -0.24, 0.54))), (24.4, seen(A_FALLEN, (0.48, -0.4, 0.06))), (34, seen(A_FALLEN, (0.54, -0.26, -0.1)))),
            "left_to": ((0, A_LEFT_TO), (5, seen((0.1, 0.75, 0), (0.1, -0.2, -0.95), (0, -1, 0.2))), (7.4, (0.5, 0.55, 0.67, -0.1, -0.7, 0.6)), (10, seen(A_RISEN, (-0.6, 0.3, -0.74), (-0.1, 0.9, 0.42))), *held((14.4, 18.4), seen(A_RISEN, (0.4, 0.9, -0.12), (0.0, 0.12, 0.99))), (21.6, seen(A_FALLEN, (-0.12, -0.36, 0.92), (0.0, -0.92, -0.36))), *held((24.4, 34), seen(A_FALLEN, (0.55, -0.2, -0.8), (0.3, -0.9, 0.3)))),
        },
    },
    # off both feet and right over backwards; she lands in the crouch she left
    "Away": {
        "length": 27, "home": (17, 27), "leaves": 2.5, "aloft": ((3, 13.2, 1.0),),
        "parts": ((LEAP, False, ((0, 0), (2.5, 1.0), (5, 4), (8, 9))), (LANDING, False, ((11, 1.5), (13.4, 3.6), (17, 6.5)))),
        "words": {"flip": ((0, (0,)), (2.6, (0.2,)), (5, (-1.2,)), (9.5, (-5.2,)), (12.6, (-6.2832,)), (27, (-6.2832,))), "look": ((0, (0.85,)), (3, (0.2,)), (11, (0.2,)), (14, (0.85,)), (27, (0.85,)))},
    },
    # right, left, right, faster than he can count, and both of them down at once
    "Flurry": {
        "length": 48, "cuts": (9, 14, 19, 29.4), "home": (37, 48), "leaves": 3.5,
        "parts": (
            (HOOK, False, ((0, 0.5), (4.2, 4.5), (6.6, 6.2), (9, 8), (10.6, 9))),
            (HOOK, True, ((12, 5.8), (12.8, 6.8), (14, 8), (15.4, 8.8))),
            (HOOK, False, ((16.8, 5.8), (17.7, 6.8), (19, 8), (21, 9.4))),
            (SCRATCH, False, ((24, 13), (26.8, 16), (29.4, 18.3), (31.8, 19.8), (38, 20.8))),
        ),
        "words": {
            "left_by": ((0, 0), (22, 0), (25, 1), (48, 1)), "left": ((22, (0.6, 0.1, -0.05)), (27, (0.58, 0.2, -0.05)), (29.4, (0.16, -0.06, 0.5)), (31.6, (-0.2, -0.2, 0.42)), (38, (-0.16, -0.24, 0.4))),
            "left_to": (*held((22, 27), (0.5, 0.7, 0.5, -0.4, -0.7, 0.6)), (29.4, (0.1, 0.1, 1.0, -0.9, -0.3, 0.1)), *held((31.6, 38), (-0.85, -0.3, 0.4, -0.4, 0.0, -0.9))),
            "sway": ((0, (0, 0, 0)), (22, (0, 0, 0)), (29.4, (0, -0.12, 0.06)), (37, (0, -0.1, 0.04)), (48, (0, 0, 0))), "coil": ((0, (0, 0, 0)), (27.4, (0, 0, 0)), (30.8, (0, -0.42, 0)), (38, (0, -0.5, 0)), (48, (0, 0, 0))),
        },
    },
}

CLASSES = {
    "Warrior": {"guard": W_GUARD, "moves": WARRIOR, "haft": "z", "fingers": "melee/Sword_Idle_Loop", "reach": (("r", 0.97, "z"),)},
    "Assassin": {"guard": A_GUARD, "moves": ASSASSIN, "haft": "z", "fingers": "melee/Dual_Idle_Loop", "reach": (("r", 0.44, "z"), ("l", 0.44, "z"))},
}
