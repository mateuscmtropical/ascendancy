"""The living armours before and between the blows (tools_src/armor_moves.py says what a table is): the statue each one is
until the hero comes (Stand), how it wakes (Rouse: the head first, then the arms, and the feet into the guard), the jolt of
a blow taken (Hit) and of one held on the shield (Block), and the breath the assassin takes at the end of a chain (Winded).
"""

from armor_blade_moves import A_GUARD, W_FACE, W_GUARD, W_SHIELD, seen
from armor_shot_moves import M_GUARD, R_GUARD

UPRIGHT = {"hips": (0.0, 0.945, 0.0), "turn": (0.0, 0.0), "chest": (0.0, 0.02, 0.0), "feet_l": (0.1, 0.0, 0.06, 0.22, 0.0), "feet_r": (-0.1, 0.0, 0.06, -0.22, 0.0)}
CHEST = UPRIGHT["chest"]
STAND = {
    # the sword carried upright at the shoulder, the shield before the hip
    "Warrior": {
        **UPRIGHT, "right": seen(CHEST, (-0.29, -0.31, 0.2)), "right_to": seen(CHEST, (0.03, 0.99, -0.1), (0.1, 0.1, 0.99)),
        "left": seen(CHEST, (0.27, -0.3, 0.24)), "left_to": seen(CHEST, (0.05, 0.98, 0.0), (-0.8, 0.0, 0.6)),
    },
    # the arms crossed on the breast and a dagger at each shoulder, as the dead are laid
    "Assassin": {
        **UPRIGHT, "chest": (0.0, 0.1, 0.0), "right": seen(CHEST, (0.12, -0.02, 0.25)), "right_to": seen(CHEST, (0.42, 0.9, 0.0), (0.3, -0.1, 0.95)),
        "left": seen(CHEST, (-0.12, -0.07, 0.31)), "left_to": seen(CHEST, (-0.42, 0.9, 0.0), (-0.3, -0.1, 0.95)),
    },
    # the crossbow upright before the face, as a sentry presents arms
    "Archer": {**UPRIGHT, "right": seen(CHEST, (-0.03, -0.2, 0.25)), "right_to": seen(CHEST, (0.0, -0.05, 1.0), (0.02, 1.0, 0.05)), "grasp": (1.0, 0.27, 0.35)},
    # both hands on the staff planted before her, the head bowed over it
    "Mage": {
        **UPRIGHT, "chest": (0.0, 0.1, 0.0), "right": seen(CHEST, (-0.03, -0.3, 0.36)), "right_to": seen(CHEST, (0.0, 1.0, 0.0), (0.5, 0.0, 0.86)),
        "left": seen(CHEST, (0.05, -0.12, 0.36)), "left_to": seen(CHEST, (0.0, 1.0, 0.0), (-0.5, 0.0, 0.86)),
    },
}
GUARDS = {"Warrior": W_GUARD, "Assassin": A_GUARD, "Archer": R_GUARD, "Mage": M_GUARD}
# from which frame to which each part wakes; the one that goes past the guard and comes back to it, and how much
WAKES = {"hips": (6, 15), "turn": (6, 15), "chest": (4, 13), "right": (5, 14), "right_to": (5, 14), "left": (5.5, 14.5), "left_to": (5.5, 14.5), "grasp": (5, 14)}
PAST = {"chest": 0.22, "right": 0.12, "left": 0.12, "hips": 0.16}
FEET = {"feet_l": (4.5, 9.5), "feet_r": (9, 14)}
ENDS = 21


def stands(name: str) -> dict:
    return {"length": 1, "words": {**{word: ((0, value),) for word, value in STAND[name].items()}, "look": ((0, (0.35 if name in ("Mage", "Assassin") else 0.85,)),)}}


def rouses(name: str) -> dict:
    guard, words = {word: keys[0][1] for word, keys in GUARDS[name]["words"].items()}, {}

    for word, value in STAND[name].items():
        end = guard[word]

        if word in FEET:
            start, stop = FEET[word]
            half = tuple((a + b) / 2.0 for a, b in zip(value, end))
            words[word] = ((0, value), (start, value), ((start + stop) / 2.0, (half[0], 0.11, *half[2:])), (stop, end), (ENDS, end))
        else:
            start, stop = WAKES[word]
            over = tuple(b + (b - a) * PAST.get(word, 0.0) for a, b in zip(value, end))
            words[word] = ((0, value), (start, value), (stop, over), (ENDS, end))

    # it shudders as what is inside takes hold of it, and the eyes find him before anything else moves
    look = stands(name)["words"]["look"][0][1]
    words["look"] = ((0, look), (1, look), (4.5, (0.85,)), (ENDS, (0.85,)))
    words["coil"] = ((0, (0, 0, 0)), (1.5, (0.05, -0.05, 0)), (3, (-0.05, 0.02, 0)), (4.5, (0.03, -0.03, 0)), (7, (0, 0, 0)), (ENDS, (0, 0, 0)))

    return {"length": ENDS, "words": words}


# thrown back over the back foot, and the guard again
HIT = {
    "length": 17, "leaves": 1.4, "home": (6, 17),
    "words": {
        "sway": ((0, (0, 0, 0)), (2.2, (0.02, -0.07, -0.15)), (6, (0.01, -0.05, -0.1)), (17, (0, 0, 0))),
        "coil": ((0, (0, 0, 0)), (2, (0.42, -0.46, 0.14)), (6, (0.22, -0.2, 0.06)), (11, (-0.04, 0.05, 0)), (17, (0, 0, 0))),
        "look": ((0, (0.85,)), (2, (0.0,)), (7, (0.6,)), (17, (0.85,))),
    },
}
# the shield driven into him, the knees take it, and he pushes back
BLOCK = {
    "length": 15, "leaves": 1.2, "home": (7, 15),
    "words": {
        "sway": ((0, (0, 0, 0)), (2, (0, -0.1, -0.1)), (6, (0, -0.07, -0.03)), (15, (0, 0, 0))),
        "coil": ((0, (0, 0, 0)), (1.8, (0.14, -0.16, 0)), (5, (-0.1, 0.1, 0)), (15, (0, 0, 0))),
        "left": ((0, W_SHIELD), (1.8, (W_SHIELD[0], W_SHIELD[1] + 0.02, W_SHIELD[2] - 0.11)), (5, (W_SHIELD[0], W_SHIELD[1] + 0.02, W_SHIELD[2] + 0.06)), (15, W_SHIELD)), "left_to": ((0, W_FACE),),
    },
}


# her chain is over: she comes down on one fist, the other arm let go, and gets her breath back before she rises into the
# guard. It is his turn then, and it has to be seen from afar (features/mobs/arts/armor_arts.gd, ends)
P_CHEST = (0.3, 1.24, 0.08)
P_FIST, P_FIST_TO = seen(P_CHEST, (-0.17, -0.5, 0.24)), seen(P_CHEST, (0.62, 0.06, 0.78), (0.0, -0.99, 0.14))
P_LOOSE, P_LOOSE_TO = seen(P_CHEST, (0.44, -0.3, -0.02)), seen(P_CHEST, (0.34, -0.32, -0.88), (0.25, -0.93, 0.27))
P_RISES, P_ENDS = 26, 36


def winded() -> dict:
    guard = {word: keys[0][1] for word, keys in A_GUARD["words"].items()}
    heave = ((0, 0.1, 0.05), (5, 0.12, -0.03), (11, -0.2, 0.035), (17, 0.1, -0.02), (23, -0.16, 0.03))

    def breath(lean: float, high: float) -> dict:
        """At that point of a breath: how much more bent, and how much higher the hips."""
        chest = (P_CHEST[0], P_CHEST[1] + lean, P_CHEST[2])

        return {
            "hips": (0.02, 0.47 + high, -0.1), "turn": (0.42, 0.4), "chest": chest, "feet_l": guard["feet_l"][:4] + (0.55,), "feet_r": guard["feet_r"],
            "right": P_FIST, "right_to": P_FIST_TO, "left": P_LOOSE, "left_to": P_LOOSE_TO,
        }

    poses = [(frame, breath(lean, high)) for frame, lean, high in heave] + [(P_RISES, breath(0.0, 0.03)), (P_ENDS, guard)]
    words = {word: tuple((frame, pose[word]) for frame, pose in poses) for word in guard}
    words["look"] = ((0, (0.0,)), (19, (0.0,)), (P_RISES, (0.85,)), (P_ENDS, (0.85,)))
    words["head"] = ((0, (0.0, 0.5, 0.0)), (5, (0.05, 0.62, 0.05)), (11, (0.0, 0.34, 0.0)), (17, (-0.04, 0.56, -0.04)), (23, (0.0, 0.1, 0.0)))
    words["head_by"] = ((0, (0.8,)), (18, (0.8,)), (P_RISES - 1, (0.0,)))

    return {"length": P_ENDS, "guarded": True, "words": words}


OWN = {"Warrior": {"Block": BLOCK}, "Assassin": {"Winded": winded()}}


def of(name: str) -> dict:
    made = {"Stand": {**stands(name), "loops": True, "guarded": True}, "Rouse": {**rouses(name), "guarded": True}, "Hit": HIT}


    return {**made, **OWN.get(name, {})}
