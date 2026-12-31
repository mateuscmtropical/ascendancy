"""The forsworn knight on his throne, until he is woken, and how he leaves it: bowed over the great sword that lies across
his knees; then he looks up, stands with it, throws it on his back as he comes down and draws the daggers he fights with
first. Made into clips by knight_greatsword.py.

He stands where the fight starts, on the floor before the throne, and sits behind that: the seat is 0.58 m over the floor and
begins 0.94 m behind him, and the slab under his feet, 0.18 m high, ends 0.5 m behind him (KeepDungeon.SEAT; m of the clip: his
body is 0.94 as wide and 1.06 as tall as what it plays, and 1.35 as big).
"""

from knight_blows import DAGGER_HIPS, DAGGER_LEFT, DAGGER_RIGHT, Blow, Shape

# How long a breath takes, and all of the rise (frames; Boss.RISE_SECONDS).
BREATH, RISE = 108, 72
# Where he sits, and the ball of each foot on the slab: to his left, over the floor, ahead (m), its turn and its heel (rad).
SITS, SITS_TURN = (0.02, 0.693, -1.213), 0.06
SLAB_LEFT, SLAB_RIGHT = (0.21, 0.175, -0.643, 0.2, 0), (-0.25, 0.175, -0.703, -0.3, 0)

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
        # up by his side with the point behind him, and the hilt over the shoulder, the blade down along his back; the other hand
        # goes to its dagger
        Shape((0.0, 0.88, 0.0), -0.2, (-0.35, 0.0, 0.0), (-0.5, 1.46, 0.08), (-1.0, 0.1, 0.0), (-0.3, 0.72, -0.62), (0.36, 0.9, 0.12), (0.7, 0.1, -0.4), (0.35, -0.65, 0.2)),
        Shape((0.0, 0.84, 0.0), -0.3, (-0.5, 0.0, 0.05), (-0.25, 1.6, -0.08), (-1.0, 0.1, 0.2), (0.4, -0.84, -0.36), (0.29, 0.88, 0.1), (0.7, 0.3, -0.2), (0.39, -0.77, -0.5), True),
        # both on the daggers at the hips, and out with them
        Shape((0.0, 0.8, -0.05), -0.14, (-0.1, 0.3, 0.0), (-0.3, 0.88, -0.08), (-0.6, 0.4, 0.4), (-0.19, -0.69, -0.7), (0.3, 0.88, -0.03), (0.6, 0.4, 0.4), (0.34, -0.68, -0.65), True),
        Shape((0.0, 0.76, 0.0), -0.1, (-0.1, 0.35, 0.0), (-0.58, 0.88, 0.16), (-0.6, 0.0, -0.8), (-0.6, -0.5, 0.6), (0.58, 0.88, 0.16), (0.6, 0.0, -0.8), (0.6, -0.5, 0.6), True),
    ),
}

ON_THE_THRONE = {
    "Throne_Loop": Blow(
        BREATH, (), BREATH, 0, 0,
        (("throne", ((0, 0), (0.45 * BREATH, 1), (BREATH, 0))),),
        ((0, SITS, SITS_TURN),), ((0, SLAB_LEFT),), ((0, SLAB_RIGHT),),
        looks=((0, (0.0,)),), comes=(), goes=(),
    ),
    "Throne_Rise": Blow(
        RISE, (), RISE, 0, 0,
        (("throne", ((0, 0), (9, 2), (12, 2.1), (20, 3), (28, 4), (33.5, 5), (37.5, 6), (39, 6.1), (48, 7), (50, 7), (58, 8), (RISE, 8))),),
        ((0, SITS, SITS_TURN), (10, SITS, SITS_TURN), (20, (0.0, 0.84, -0.93), 0.0), (28, (0.0, 1.05, -0.7), -0.1), (33, (0.02, 1.05, -0.54), -0.2), (38, (0.04, 0.84, -0.2), -0.3), (44, (0.02, 0.8, -0.07), -0.25), (50, (0.0, 0.8, -0.05), -0.14), (58, (0.0, 0.77, 0.0), -0.1), (RISE, *DAGGER_HIPS)),
        ((0, SLAB_LEFT), (30, SLAB_LEFT), (33, (0.21, 0.27, -0.25, 0.15, 0.1)), (37, DAGGER_LEFT), (RISE, DAGGER_LEFT)),
        ((0, SLAB_RIGHT), (33, SLAB_RIGHT), (37, (*SLAB_RIGHT[:4], 0.4)), (40.5, (-0.25, 0.28, -0.38, -0.45, 0.4)), (45, DAGGER_RIGHT), (RISE, DAGGER_RIGHT)),
        looks=((0, (0.0,)), (9, (0.9,)), (20, (1,)), (RISE, (1,))), comes=(), goes=("daggers", 13.0),
    ),
}
