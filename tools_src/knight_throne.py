"""The forsworn knight on his throne, until he is woken, and how he leaves it: bowed over the great sword that lies across
his knees; then he looks up, stands with it, throws it on his back as he comes down and draws the daggers he fights with
first. Made into clips by knight_greatsword.py.

He stands where the fight starts, on the floor before the throne, and sits behind that: the seat is 0.58 m over the floor and
begins 0.94 m behind him, and the slab under his feet, 0.18 m high, ends 0.5 m behind him (KeepDungeon.SEAT; m of the clip: his
body is 0.94 as wide and 1.06 as tall as what it plays, and 1.35 as big).
"""

from knight_blows import CLEAR, DAGGER_HIPS, DAGGER_LEFT, DAGGER_RIGHT, GUARD_HIPS, GUARD_LEFT, GUARD_RIGHT, Blow, Shape

# How long a breath takes, and all of the rise (frames; rise_seconds in the BossCatalog).
BREATH, RISE = 108, 126
# When the point of the great sword goes into the floor, and how deep (m) it stays there.
DRIVEN, DEEP = 68, 0.34
# How deep the point of a sword may be that is not there (m).
NO_BLADE = 9.0
# The call of it: when it comes out of the floor, when it is in his hand and when he is on guard with it.
RIPS, CAUGHT, CALL = 34, 76, 114
# Where he sits, and the ball of each foot on the slab: to his left, over the floor, ahead (m), its turn and its heel (rad).
SITS, SITS_TURN = (0.02, 0.693, -1.213), 0.06
SLAB_LEFT, SLAB_RIGHT = (0.21, 0.175, -0.643, 0.2, 0), (-0.25, 0.175, -0.703, -0.3, 0)

# On the floor: over the sword he drives in; beside it; and with the legs apart against what he pulls.
PLANT_LEFT, PLANT_RIGHT = (0.0, 0, 0.26, -0.15, 0), (-0.44, 0, -0.2, -0.95, 0.1)
STANDS_LEFT, STANDS_RIGHT = (0.16, 0, 0.08, 0.15, 0), (-0.18, 0, -0.06, -0.3, 0)
WIDE_LEFT, WIDE_RIGHT = (0.3, 0, 0.24, 0.2, 0), (-0.34, 0, -0.26, -0.95, 0)

# The poses he goes through, each as if his hips were over the middle of the floor: where he is with them is said below.
SEATED = {
    "throne": (
        # bowed over the blade that lies across his knees, the hilt in one hand and the other on the flat; and with the breath in
        Shape((0.0, 0.693, 0.0), SITS_TURN, (0.05, 0.86, 0.04), (-0.4, 0.93, 0.4), (-0.9, 0.0, -0.4), (0.99, -0.03, 0.08), (0.24, 0.96, 0.42), (0.9, 0.0, -0.4), (-0.7, -0.1, 0.6)),
        Shape((0.0, 0.693, 0.0), SITS_TURN, (0.05, 0.78, 0.04), (-0.4, 0.935, 0.395), (-0.9, 0.0, -0.4), (0.99, -0.03, 0.08), (0.24, 0.965, 0.415), (0.9, 0.0, -0.4), (-0.7, -0.1, 0.6)),
        # who is it
        Shape((0.0, 0.693, 0.0), SITS_TURN, (0.0, 0.5, 0.0), (-0.42, 0.95, 0.37), (-0.9, 0.0, -0.4), (0.98, -0.02, 0.18), (0.26, 0.97, 0.38), (0.9, 0.0, -0.4), (-0.7, -0.1, 0.6)),
        # over his feet with a hand on the knee, the blade off the other, and up
        Shape((0.0, 0.7, 0.0), 0.0, (0.05, 1.0, 0.0), (-0.48, 0.92, 0.36), (-0.9, 0.0, -0.5), (0.5, -0.05, 0.86), (0.24, 0.82, 0.4), (0.9, 0.1, -0.4), (-0.4, -0.4, 0.8)),
        Shape((0.0, 0.87, 0.0), -0.1, (-0.15, 0.05, 0.0), (-0.5, 0.9, 0.18), (-0.8, 0.1, -0.7), (-0.2, -0.42, 0.88), (0.4, 0.84, 0.06), (0.7, -0.2, -0.5), (0.3, -0.5, 0.8)),
        # all of his height, the blade hanging before him; then the hilt up before his face in both hands, the point down
        Shape((-0.04, 0.92, -0.02), -0.3, (-0.3, -0.05, 0.0), (-0.52, 1.1, 0.34), (-0.9, 0.1, -0.5), (0.1, -0.8, 0.58), (0.1, 1.05, 0.3), (0.7, -0.2, -0.3), (0.2, -0.4, 0.8)),
        Shape((-0.08, 0.96, -0.05), -0.5, (-0.5, -0.2, 0.0), (-0.42, 1.84, 0.32), (-1.0, 0.3, 0.1), (-0.06, -1.0, 0.1), (-0.2, 1.78, 0.32), (1.0, 0.3, 0.1), (0.0, -1.0, 0.0)),
        # driven in with all his weight, and the weight on it
        Shape((-0.1, 0.72, 0.04), -0.62, (-0.62, 0.5, 0.0), (-0.5, 1.07, 0.44), (-1.0, 0.45, -0.1), (0.0, -1.0, 0.0), (-0.3, 1.0, 0.44), (1.0, 0.4, 0.0), (0.0, -1.0, 0.0)),
        Shape((-0.1, 0.77, 0.03), -0.6, (-0.6, 0.42, 0.0), (-0.5, 1.07, 0.44), (-1.0, 0.4, -0.1), (0.0, -1.0, 0.0), (-0.3, 1.0, 0.44), (1.0, 0.35, 0.0), (0.0, -1.0, 0.0)),
        # upright over it, the hands still on the hilt, and the hands off it
        Shape((-0.07, 0.88, -0.02), -0.45, (-0.45, 0.02, 0.0), (-0.5, 1.07, 0.44), (-1.0, 0.2, -0.1), (0.0, -1.0, 0.0), (-0.3, 1.0, 0.44), (1.0, 0.2, 0.0), (0.0, -1.0, 0.0)),
        Shape((-0.01, 0.92, -0.03), -0.2, (-0.25, -0.03, 0.0), (-0.52, 1.04, 0.22), (-0.9, -0.3, -0.5), (-0.3, -0.5, 0.8), (0.34, 1.0, 0.2), (0.8, -0.3, -0.5), (0.2, -0.3, 0.9)),
        # both on the daggers at the hips, and out with them, low
        Shape((0.03, 0.88, -0.03), 0.05, (0.05, 0.14, 0.0), (-0.3, 0.9, -0.06), (-0.6, 0.4, 0.4), (-0.19, -0.69, -0.7), (0.3, 0.9, -0.03), (0.6, 0.4, 0.4), (0.34, -0.68, -0.65), True),
        Shape((0.02, 0.88, 0.0), 0.0, (0.0, 0.02, 0.0), (-0.56, 0.9, 0.12), (-0.6, 0.0, -0.8), (-0.55, -0.55, 0.62), (0.56, 0.9, 0.12), (0.6, 0.0, -0.8), (0.55, -0.55, 0.62), True),
    ),
    # the daggers flung down and put away; the hand flung out for the great sword and open, the other a fist; shut, and the
    # whole of him pulls; up again for what comes; the sword lands in it and carries the arm with it; round over the head, and
    # down to his side
    "call": (
        Shape((0.0, 0.84, -0.04), -0.1, (-0.05, 0.2, 0.0), (-0.5, 0.9, 0.16), (-0.6, 0.0, -0.8), (-0.6, -0.6, 0.5), (0.5, 0.9, 0.16), (0.6, 0.0, -0.8), (0.6, -0.6, 0.5), True),
        Shape((0.0, 0.8, -0.05), -0.14, (-0.1, 0.22, 0.0), (-0.3, 0.88, -0.08), (-0.6, 0.4, 0.4), (-0.19, -0.69, -0.7), (0.3, 0.88, -0.03), (0.6, 0.4, 0.4), (0.34, -0.68, -0.65), True),
        Shape((-0.03, 0.82, -0.02), -0.35, (-0.6, -0.05, 0.04), (-0.78, 1.4, 0.16), (-0.5, -0.9, -0.2), (-0.2, 0.95, 0.25), (0.34, 0.98, 0.16), (0.8, -0.3, -0.5), (0.1, 0.5, 0.8), True),
        Shape((-0.04, 0.8, -0.02), -0.38, (-0.66, -0.07, 0.05), (-0.82, 1.43, 0.14), (-0.5, -0.9, -0.2), (-0.2, 0.95, 0.25), (0.32, 0.96, 0.14), (0.8, -0.3, -0.5), (0.1, 0.5, 0.8), True),
        Shape((0.06, 0.72, 0.0), 0.1, (0.15, 0.24, -0.05), (-0.42, 1.06, 0.2), (-0.8, -0.6, -0.4), (-0.3, 0.9, 0.3), (0.4, 0.9, -0.1), (0.8, -0.2, -0.6), (0.2, 0.4, 0.8), True),
        Shape((-0.02, 0.9, -0.04), -0.4, (-0.62, -0.16, 0.05), (-0.66, 1.78, 0.12), (-0.7, -0.7, -0.1), (-0.35, 0.9, -0.2), (0.44, 1.0, 0.1), (0.8, -0.3, -0.4), (0.2, 0.5, 0.8), True),
        Shape((-0.06, 0.83, -0.12), -0.6, (-0.95, -0.22, 0.08), (-0.66, 1.56, -0.18), (-0.9, -0.5, -0.2), (-0.45, 0.72, -0.55), (0.5, 1.12, 0.24), (0.8, -0.3, -0.3), (0.2, 0.5, 0.8), True),
        Shape((0.0, 0.93, -0.02), -0.2, (-0.1, -0.1, 0.0), (-0.16, 1.82, 0.22), (-1.0, 0.1, 0.2), (0.2, 0.85, -0.5), (0.44, 1.05, 0.16), (0.7, -0.3, -0.3), (0.3, 0.3, 0.8), True),
        Shape((0.0, 0.76, 0.03), 0.05, (0.1, 0.25, 0.0), (-0.36, 1.1, 0.52), (-0.8, -0.5, 0.0), (-0.28, 0.5, 0.82), (0.5, 0.94, -0.06), (0.6, -0.4, -0.4), (0.5, 0.1, 0.8)),
        Shape((0.0, 0.76, 0.0), -0.2, (-0.25, 0.3, 0.0), (-0.52, 0.82, 0.14), (-0.6, 0.1, -0.8), (-0.6, -0.5, 0.6), (0.46, 0.9, 0.05), (0.6, -0.3, -0.4), (0.5, 0.2, 0.7)),
    ),
}

ON_THE_THRONE = {
    "Throne_Loop": Blow(
        BREATH, (), BREATH, 0, 0,
        (("throne", ((0, 0), (0.45 * BREATH, 1), (BREATH, 0))),),
        ((0, SITS, SITS_TURN),), ((0, SLAB_LEFT),), ((0, SLAB_RIGHT),),
        looks=((0, (0.0,)),), comes=(), goes=(),
    ),
    # the sword goes into the floor at DRIVEN and stays there; the daggers are in his hands at 108
    "Throne_Rise": Blow(
        RISE, (), RISE, 0, 0,
        (("throne", ((0, 0), (12, 2), (17, 2.1), (27, 3), (36, 4), (46, 5), (58, 6), (62, 6.1), (DRIVEN, 7), (78, 8), (83, 8), (91, 9), (92, 9), (99, 10), (106, 11), (109, 11), (117, 12), (RISE, 12))),),
        ((0, SITS, SITS_TURN), (14, SITS, SITS_TURN), (26, (0.0, 0.84, -0.93), 0.0), (36, (0.0, 1.05, -0.7), -0.1), (42, (0.0, 1.03, -0.5), -0.2), (50, (-0.1, 0.88, -0.14), -0.35), (58, (-0.19, 0.95, -0.05), -0.5), (62, (-0.21, 0.95, -0.05), -0.5),
         (DRIVEN, (-0.24, 0.72, 0.04), -0.62), (78, (-0.24, 0.77, 0.03), -0.6), (84, (-0.24, 0.78, 0.03), -0.58), (91, (-0.19, 0.88, -0.02), -0.45), (99, (-0.04, 0.92, -0.03), -0.2), (108, (0.03, 0.88, -0.03), 0.05), (RISE, (0.0, 0.9, -0.03), 0.0)),
        ((0, SLAB_LEFT), (38, SLAB_LEFT), (43, (0.18, 0.27, -0.2, 0.15, 0.1)), (48, PLANT_LEFT), (96, PLANT_LEFT), (101, (0.17, 0.05, 0.18, 0.0, 0.2)), (105, STANDS_LEFT), (RISE, STANDS_LEFT)),
        ((0, SLAB_RIGHT), (42, SLAB_RIGHT), (47, (*SLAB_RIGHT[:4], 0.4)), (51, (-0.26, 0.28, -0.4, -0.5, 0.4)), (56, PLANT_RIGHT), (88, PLANT_RIGHT), (93, (-0.24, 0.06, -0.14, -0.4, 0.2)), (97, STANDS_RIGHT), (RISE, STANDS_RIGHT)),
        both=((0, (0,)), (47, (0,)), (56, (1,)), (91, (1,)), (98, (0,)), (RISE, (0,))),
        # the flat of it to the hall all the way down: without this it went round in his hands and stood on its edge
        hilt=tuple((frame, (0, 0, 0, 0, 0, roll)) for frame, roll in ((0, 0), (46, 0), (50, 0.6), (52, 1.8), (54, 2.45), (56, 2.75), (62, 2.78), (64, 2.45), (66, 1.3), (68, 0.95), (70, 0.55), (76, -0.3), (84, -0.38), (90, -0.25), (95, 0), (RISE, 0))),
        # once it is out of his hands there is no blade to keep off the floor
        clear=((0, (0.06,)), (60, (0.06,)), (DRIVEN, (-DEEP,)), (91, (-DEEP,)), (91.5, (-NO_BLADE,)), (RISE, (-NO_BLADE,))),
        looks=((0, (0.0,)), (12, (0.9,)), (26, (1,)), (50, (1,)), (62, (0.5,)), (DRIVEN, (0.2,)), (78, (0.3,)), (86, (1,)), (RISE, (1,))), comes=(), goes=("march", 7.0),
        opens=((0, (0,)), (90, (0,)), (94, (0.8,)), (101, (0.8,)), (106, (0.0,)), (RISE, (0,))),
    ),
    # the second phase: the sword is out of the floor at RIPS and in his hand at CAUGHT (KnightSwordPost flies it between)
    "Call_Sword": Blow(
        CALL, (), CALL, 0, 0,
        (("call", ((0, 0), (6, 0), (12, 1), (15, 1), (24, 2), (RIPS - 4, 3), (RIPS, 3.4), (RIPS + 5, 4), (RIPS + 10, 4.1), (RIPS + 22, 5), (CAUGHT, 5), (CAUGHT + 6, 6), (CAUGHT + 9, 6.1), (CAUGHT + 16, 7), (CAUGHT + 22, 8), (CAUGHT + 28, 9), (CALL, 9))),),
        ((0, *DAGGER_HIPS), (6, (0.0, 0.84, -0.04), -0.1), (13, (0.0, 0.8, -0.05), -0.14), (24, (-0.03, 0.82, -0.02), -0.35), (RIPS - 4, (-0.04, 0.79, -0.02), -0.38), (RIPS + 5, (0.06, 0.72, 0.0), 0.1), (RIPS + 10, (0.06, 0.73, 0.0), 0.08),
         (RIPS + 22, (-0.02, 0.9, -0.04), -0.4), (CAUGHT, (-0.02, 0.9, -0.05), -0.42), (CAUGHT + 6, (-0.06, 0.81, -0.14), -0.6), (CAUGHT + 16, (0.0, 0.92, -0.02), -0.2), (CAUGHT + 22, (0.0, 0.76, 0.03), 0.05), (CAUGHT + 28, (0.0, 0.75, 0.0), -0.2), (CALL, *GUARD_HIPS)),
        ((0, DAGGER_LEFT), (16, DAGGER_LEFT), (20, (0.24, 0.08, 0.26, 0.15, 0.1)), (24, WIDE_LEFT), (CAUGHT + 15, WIDE_LEFT), (CAUGHT + 19, (0.2, 0.1, 0.36, 0.15, 0.0)), (CAUGHT + 22, (0.18, 0, 0.42, 0.15, 0)), (CAUGHT + 30, (0.18, 0, 0.42, 0.15, 0)), (CAUGHT + 33, GUARD_LEFT), (CALL, GUARD_LEFT)),
        ((0, DAGGER_RIGHT), (18, DAGGER_RIGHT), (23, (-0.3, 0.08, -0.22, -0.7, 0.2)), (27, WIDE_RIGHT), (CAUGHT + 23, WIDE_RIGHT), (CAUGHT + 27, (-0.26, 0.05, -0.3, -0.85, 0.2)), (CAUGHT + 30, GUARD_RIGHT), (CALL, GUARD_RIGHT)),
        looks=((0, (1,)), (16, (1,)), (26, (0.6,)), (RIPS, (0.6,)), (RIPS + 8, (1,)), (CAUGHT - 6, (0.5,)), (CAUGHT + 8, (0.6,)), (CAUGHT + 18, (1,)), (CALL, (1,))),
        comes=("daggers", 6.0), goes=("sword", 9.0),
        clear=((0, (-NO_BLADE,)), (CAUGHT, (-NO_BLADE,)), (CAUGHT + 0.5, (CLEAR,)), (CALL, (CLEAR,))),
        opens=((0, (0,)), (15, (0,)), (20, (1,)), (RIPS, (1,)), (RIPS + 4, (0.0,)), (RIPS + 10, (0.0,)), (RIPS + 18, (1,)), (CAUGHT - 1, (1,)), (CAUGHT + 1.5, (0,)), (CALL, (0,))),
    ),
}
