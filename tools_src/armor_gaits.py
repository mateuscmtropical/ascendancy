"""How the living armours stand, walk and run (tools_src/armor_moves.py says what a table is; here the words are functions
of the frame that go round with the step).

A foot that bears weight goes back exactly as fast as the ground (SPEED, the numbers of CreatureStride): nothing slides. Over
the legs each one keeps its guard: the warrior runs behind the shield with the blade trailing, the assassin nearly lies
on her run with both daggers behind her, the archer carries the crossbow across the chest and the mage the staff at her side.
"""

from typing import Callable

import numpy as np

from armor_blade_moves import A_CHEST, A_LEFT, A_LEFT_TO, A_RIGHT, A_RIGHT_TO, W_FACE, W_POINT, W_RAM, W_SHIELD, W_SWORD, seen
from armor_shot_moves import M_HAND, M_LEFT, M_PALM, M_WAY, R_CHEST, R_HAND, R_WAY
from clip_poses import ease

# metres a second the ground goes by under each step, on a body of the hero's height (they are taller: the game scales it)
SPEED = {"Walk": 1.25, "Run": 3.5, "Prowl": 2.4}
FPS = 30.0


def round_it(length: float, base: tuple, *moves: tuple, starts: bool = False) -> Callable:
    """base, and what goes round over it: (how much, times in the length, what share of a turn late). starts: it is at
    base at the first frame, wherever each one of them is by then."""
    base = np.array(base, float)

    def value(t: float) -> np.ndarray:
        made = base.copy()

        for much, times, late in moves:
            made += np.array(much, float) * (np.sin(2.0 * np.pi * (times * t / length - late)) + starts * np.sin(2.0 * np.pi * late))

        return made

    return value


def footfall(length: float, bears: float, speed: float, late: float, place: tuple, lift: float, heel: tuple, ahead: float) -> Callable:
    """The ball of a foot over a whole step. bears: the share of it the foot is on the ground; place: to its left, the turn
    of the foot; heel: how far up it is as it leaves the ground, and at most behind; ahead: the share of the way in front."""
    way = speed * bears * length / FPS
    side, yaw = place

    def value(t: float) -> np.ndarray:
        own = (t / length - late) % 1.0

        if own <= bears:
            share = own / bears

            return np.array((side, 0.0, way * (ahead - share), yaw, heel[0] * ease(share, 0.45, 1.0) ** 1.4))

        share = (own - bears) / (1.0 - bears)
        s, c = share, 1.0 - share
        pace = way / bears * (1.0 - bears)
        z = way * ((ahead - 1.0) * (1.0 + 2.0 * s) * c * c + ahead * s * s * (3.0 - 2.0 * s)) - pace * s * c * c + pace * s * s * c
        up = lift * np.sin(np.pi * share ** 0.8) ** 1.4
        raised = heel[0] * (1.0 - ease(share, 0.1, 0.75)) + heel[1] * np.sin(np.pi * min(share / 0.7, 1.0)) ** 1.5 * (1.0 - share)
        toes = 0.28 * ease(share, 0.55, 0.85) * (1.0 - ease(share, 0.9, 1.0))

        return np.array((side, up + 0.13 * toes, z, yaw, raised - toes))

    return value


def stepping(length: float, bears: float, speed: float, hips: tuple, turn: tuple, chest: tuple, feet: tuple = (0.09, 0.12), lift: float = 0.09, heel: tuple = (0.8, 0.5), ahead: float = 0.45,
             bounce: float = 0.015, rolls: float = 0.02, swings: float = 0.1, answers: float = 0.1) -> dict:
    """The legs and the trunk of a step. The hips are lowest as each foot takes the weight, go over it, and turn with the
    leg that goes ahead; the chest answers them."""
    # when the hips are lowest: a third of the way through the time a foot bears
    low = bears * 0.35
    dips = 2.0 * low - 0.75

    return {
        "hips": round_it(length, hips, ((0.0, bounce, 0.0), 2, dips), ((rolls, 0.0, 0.0), 1, bears * 0.5 - 0.25)),
        "turn": round_it(length, (*turn, 0.0), ((-swings, 0.0, 0.0), 1, -0.25), ((0.0, 0.025, 0.0), 2, dips + 0.5), ((0.0, 0.0, rolls * 1.6), 1, bears * 0.5 - 0.25)),
        "chest": round_it(length, chest, ((answers, 0.0, 0.0), 1, -0.25), ((0.0, 0.03, 0.0), 2, dips + 0.45)),
        "feet_l": footfall(length, bears, speed, 0.0, feet, lift, heel, ahead),
        "feet_r": footfall(length, bears, speed, 0.5, (-feet[0], -feet[1]), lift, heel, ahead),
    }


def carried_along(length: float, much: float, **hands: tuple) -> dict:
    """The hands where the guard has them, rocked by the step."""
    return {word: round_it(length, value, *(() if word.endswith("_to") else (((0.0, much, 0.0), 2, 0.1), ((much * 0.6, 0.0, much), 1, 0.05)))) for word, value in hands.items()}


def breathing(length: float, guard: dict, sway: tuple, breath: float, *more: tuple) -> dict:
    """The guard, alive: the weight goes from one foot to the other and the chest fills. more: (word, much, times, late)."""
    words = {word: list((keys[0][1],)) for word, keys in guard.items()}
    moves = {word: [] for word in words}
    moves["hips"] += [((sway[0], 0.0, sway[2]), 1, 0.0), ((0.0, sway[1], 0.0), 2, 0.1)]
    moves["chest"] += [((0.0, -breath, 0.0), 2, 0.2), ((breath * 0.8, 0.0, 0.0), 1, 0.1)]

    for word, much, times, late in more:
        moves[word].append((much, times, late))

    return {word: round_it(length, value[0], *moves[word], starts=True) for word, value in words.items()}


def warrior() -> dict:
    from armor_blade_moves import W_GUARD

    trailing = {"right": seen(W_RAM, (-0.42, -0.2, -0.3)), "right_to": seen(W_RAM, (-0.42, -0.12, -0.9), (-0.3, -0.95, 0.0))}
    walk, run, idle = 34.0, 22.0, 78.0

    return {
        "Idle": {"length": idle, "words": breathing(idle, W_GUARD["words"], (0.014, 0.006, 0.012), 0.03, ("right_to", (0.1, 0.02, -0.08, 0.0, 0.0, 0.0), 1, 0.2), ("left", (0.0, 0.012, 0.008), 2, 0.3), ("turn", (0.03, 0.0), 1, 0.05))},
        "Walk": {"length": walk, "words": {
            **stepping(walk, 0.62, SPEED["Walk"], (0.0, 0.83, -0.02), (-0.28, 0.06), (-0.5, 0.16, 0.0), feet=(0.11, 0.2), lift=0.085, bounce=0.02, rolls=0.035, swings=0.12, answers=0.07),
            **carried_along(walk, 0.012, left=W_SHIELD, left_to=W_FACE, right=W_SWORD, right_to=W_POINT)}},
        "Run": {"length": run, "words": {
            **stepping(run, 0.37, SPEED["Run"], (0.0, 0.81, 0.02), (-0.2, 0.26), (W_RAM[0] * 0.8, 0.5, 0.0), feet=(0.075, 0.06), lift=0.2, heel=(0.95, 0.75), ahead=0.4, bounce=0.045, rolls=0.03, swings=0.2, answers=0.12),
            **carried_along(run, 0.022, left=seen(W_RAM, (0.08, 0.06, 0.34)), left_to=seen(W_RAM, (0.0, 1.0, 0.1), (-1.0, 0.0, 0.0)), **trailing)}},
    }


def assassin() -> dict:
    from armor_blade_moves import A_GUARD

    low, prone = (0.2, 0.85, 0.0), (0.0, 1.02, 0.0)
    walk, prowl, run, idle = 28.0, 19.0, 17.0, 54.0
    behind = {
        "right": seen(prone, (-0.46, -0.02, -0.36)), "right_to": seen(prone, (-0.42, 0.12, -0.9), (0.0, -0.99, -0.13)),
        "left": seen(prone, (0.46, -0.02, -0.36)), "left_to": seen(prone, (0.42, 0.12, -0.9), (0.0, -0.99, -0.13)),
    }
    ready = {
        "right": seen(low, (-0.34, -0.2, 0.26)), "right_to": seen(low, (0.1, -0.1, 0.98), (0.1, -0.98, -0.1)),
        "left": seen(low, (0.44, -0.14, -0.16)), "left_to": seen(low, (0.5, 0.05, -0.86), (0.0, -0.99, 0.0)),
    }

    return {
        "Idle": {"length": idle, "words": breathing(idle, A_GUARD["words"], (0.045, 0.014, 0.03), 0.035, ("right", (0.03, 0.0, 0.02), 1, 0.3), ("right", (0.0, 0.03, 0.0), 1, 0.05), ("right_to", (0.0, 0.22, 0.0, 0.0, 0.0, 0.0), 1, 0.1),
            ("left", (0.02, 0.025, 0.0), 1, 0.6), ("left_to", (0.0, 0.2, 0.0, 0.0, 0.0, 0.0), 1, 0.55), ("turn", (0.08, 0.02), 1, 0.05))},
        "Walk": {"length": walk, "words": {
            **stepping(walk, 0.6, SPEED["Walk"], (0.0, 0.66, -0.06), (0.25, 0.2), A_CHEST, feet=(0.13, 0.25), lift=0.1, bounce=0.014, rolls=0.03, swings=0.14, answers=0.08),
            **carried_along(walk, 0.016, right=A_RIGHT, right_to=A_RIGHT_TO, left=A_LEFT, left_to=A_LEFT_TO)}},
        "Prowl": {"length": prowl, "words": {
            **stepping(prowl, 0.42, SPEED["Prowl"], (0.0, 0.63, -0.08), (0.08, 0.3), low, feet=(0.1, 0.12), lift=0.16, heel=(0.9, 0.6), ahead=0.46, bounce=0.022, rolls=0.03, swings=0.16, answers=0.1),
            **carried_along(prowl, 0.02, **ready)}},
        "Run": {"length": run, "words": {
            **stepping(run, 0.36, SPEED["Run"], (0.0, 0.69, -0.06), (0.0, 0.4), prone, feet=(0.06, 0.03), lift=0.21, heel=(0.95, 0.8), ahead=0.46, bounce=0.035, rolls=0.025, swings=0.18, answers=0.14),
            **carried_along(run, 0.03, **behind)}},
    }


def archer() -> dict:
    from armor_shot_moves import R_GUARD

    across = (-0.22, 0.34, 0.0)
    walk, run, idle = 33.0, 20.0, 96.0
    grasp = round_it(1.0, (1.0, 0.27, 0.35))

    return {
        "Idle": {"length": idle, "words": breathing(idle, R_GUARD["words"], (0.012, 0.005, 0.01), 0.022, ("chest", (0.09, 0.0, 0.0), 1, 0.0), ("turn", (0.04, 0.0), 1, 0.96))},
        "Walk": {"length": walk, "words": {
            **stepping(walk, 0.61, SPEED["Walk"], (0.0, 0.82, -0.03), (-0.3, 0.05), (R_CHEST[0], 0.16, 0.0), feet=(0.1, 0.15), lift=0.08, bounce=0.013, rolls=0.026, swings=0.1, answers=0.05),
            **carried_along(walk, 0.01, right=R_HAND, right_to=R_WAY), "grasp": grasp}},
        "Run": {"length": run, "words": {
            **stepping(run, 0.36, SPEED["Run"], (0.0, 0.83, 0.0), (0.0, 0.2), across, feet=(0.075, 0.06), lift=0.21, heel=(0.95, 0.75), ahead=0.42, bounce=0.042, rolls=0.025, swings=0.18, answers=0.16),
            **carried_along(run, 0.024, right=seen(across, (-0.17, -0.2, 0.26)), right_to=seen(across, (-0.42, 0.62, -0.66), (0.68, 0.62, 0.38))), "grasp": grasp}},
    }


def mage() -> dict:
    from armor_shot_moves import M_GUARD

    ahead = (-0.18, 0.36, 0.0)
    walk, run, idle = 36.0, 21.0, 90.0
    run_words = stepping(run, 0.37, SPEED["Run"], (0.0, 0.85, 0.0), (-0.05, 0.2), ahead, feet=(0.07, 0.05), lift=0.17, heel=(0.95, 0.65), ahead=0.42, bounce=0.03, rolls=0.02, swings=0.18, answers=0.12)

    return {
        "Idle": {"length": idle, "words": breathing(idle, M_GUARD["words"], (0.012, 0.01, 0.01), 0.025, ("left", (0.05, 0.0, 0.03), 1, 0.25), ("left", (0.0, 0.045, 0.0), 1, 0.0), ("left_to", (0.0, 0.0, 0.2, 0.15, 0.0, 0.0), 1, 0.3),
            ("right", (0.0, 0.014, 0.0), 2, 0.3), ("right_to", (0.03, 0.0, 0.05, 0.0, 0.0, 0.0), 1, 0.15))},
        "Walk": {"length": walk, "words": {
            **stepping(walk, 0.62, SPEED["Walk"], (0.0, 0.885, -0.02), (-0.2, 0.03), (-0.28, 0.1, 0.0), feet=(0.09, 0.12), lift=0.07, bounce=0.014, rolls=0.024, swings=0.12, answers=0.08),
            **carried_along(walk, 0.014, right=M_HAND, right_to=M_WAY, left=M_LEFT, left_to=M_PALM)}},
        "Run": {"length": run, "words": {
            **run_words,
            **carried_along(run, 0.02, right=seen(ahead, (-0.4, -0.18, 0.06)), right_to=seen(ahead, (0.05, 0.3, 0.95), (0.1, -0.95, 0.3))),
            "left": round_it(run, seen(ahead, (0.36, -0.18, 0.06)), ((0.0, 0.05, -0.2), 1, -0.25)), "left_to": round_it(run, seen(ahead, (0.5, 0.45, 0.74), (0.5, -0.86, 0.15)))}},
    }


MADE = {"Warrior": warrior, "Assassin": assassin, "Archer": archer, "Mage": mage}


def of(name: str) -> dict:
    """The gaits of one class: they go round, and are not blended out of the guard."""
    return {move: {**told, "loops": True, "guarded": True} for move, told in MADE[name]().items()}
