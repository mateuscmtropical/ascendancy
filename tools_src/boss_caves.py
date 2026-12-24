"""The caves of the boss places of floor 1 (cave_mesh.py says what each entry is). The plans in world/dungeons place the
pieces, the light and the creatures inside them, on the same axes."""

CAVES = {
    # The goblins' mine (mini_south): the weigh hall, a pit with a ramp round its east wall, a side dig, the way back up
    # and the hall of the sliver, 14 m below the mouth.
    "mine": {
        "seed": 7,
        "mouths": [(0, 0, 1, 3.0, 4.6)],
        "tunnels": [
            (2.9, 4.4, [(0, -2, 0), (0, 10, 0), (-2, 20, -0.6), (-3, 28, -1)]),
            (2.4, 3.9, [(3, 37, -1), (13, 42, -1.4), (17, 50, -2), (15.4, 58, -2.2)]),
            (2.5, 4.0, [(-7, 42, -1), (-9, 51, -1.1), (-9, 59, -1.2)]),
            (2.3, 3.6, [(-15, 80, -13), (-24, 77.5, -12.9), (-30, 73, -11.4), (-34, 62, -8.6), (-32, 49, -5), (-24, 40, -2), (-13, 36, -1)]),
            (2.4, 3.5, [(20, 76.5, -7), (29, 80, -7.8), (35, 82, -8)]),
            (3.6, 6.4, [(0, 90, -13), (0, 100, -13.6), (0, 109, -14)]),
        ],
        "rooms": [
            (-4, 36, -1, 11, 9, 7.5),
            (0, 74, -13, 24, 21, 24),
            (38, 83, -8, 7, 6.5, 5.5),
            (0, 124, -14, 19, 18.5, 15),
        ],
        "ledges": [
            (3.1, [(15, 55, -2.2), (15.6, 61, -2.8), (19.3, 68.5, -4.8), (21.2, 77, -7.4), (17, 87, -10.6), (8, 92, -13.2)]),
            (3.4, [(-9, 52, -1.2), (-9, 59.5, -1.2)]),
            (1.9, [(10.4, 69.5, -6.4)]),
            (1.8, [(4.4, 73, -7.4)]),
        ],
        "mounts": [
            ("lantern_hook", 0, 2.6, 7, 90), ("lantern_hook", -1, 2.6, 17, -90), ("lantern_hook", -4, 3.0, 36, 0),
            ("lantern_hook", 0, 3.0, 33, 90), ("lantern_hook", -9, 3.0, 33, -90), ("lantern_hook", 15, 2.5, 47, -90),
            ("lantern_hook", -8.5, 2.5, 49, 90), ("lantern_hook", 19, 2.8, 66, 90), ("lantern_hook", 20, 2.8, 79, 90),
            ("lantern_hook", 13, 2.8, 89, 40), ("lantern_hook", -27, 2.4, 75, 180), ("lantern_hook", -33, 2.4, 57, 90),
            ("lantern_hook", -22, 2.4, 39, 180), ("lantern_hook", 0, 3.4, 99, 90), ("lantern_hook", 0, 3.4, 104, -90),
            ("lantern_hook", 38, 2.8, 83, 60), ("lantern_hook", 0, 3.2, 124, -90), ("lantern_hook", 0, 3.2, 124, 90),
            ("lantern_hook", 0, 3.2, 124, 140), ("lantern_hook", 0, 3.2, 124, -140),
            ("ore_vein", -10, 0, 78, -110), ("ore_vein", -8, 0, 84, -40), ("ore_vein", -10, 0, 66, -70),
            ("ore_vein", 38, 0, 83, 100), ("ore_vein", 38, 0, 84, 10), ("ore_vein", 0, 0, 124, -65),
            ("ore_vein", 0, 0, 124, 65), ("ore_vein", 0, 0, 124, 100),
        ],
    },
    # The wolves' burrow (mini_north), dug under a dead giant of a tree: the hunters' tunnel, the hall of roots, the
    # frozen fall off to the east (from there one drops into the bone pit), the pit, and the den with its split roof. The
    # gallery on the west comes back to the mouth.
    "burrow": {
        "seed": 23,
        "mouths": [(0, 0, -1, 3.2, 4.8)],
        "tunnels": [
            (2.5, 3.9, [(0, 2, 0), (0, -9, 0), (3, -19, -1), (1, -31, -2.4)]),
            (2.4, 3.7, [(-5, -51, -3.4), (-11.5, -61, -5), (-8, -73, -7.2)]),
            (2.3, 3.5, [(9, -43, -3), (20, -45, -1.6), (27, -52, -0.6)]),
            (2.2, 3.4, [(29, -60, -0.6), (25, -71, -1.8), (13, -80, -3.2)]),
            (2.2, 3.4, [(-11, -82, -7.5), (-23, -77, -6.2), (-28, -62, -4.4), (-27, -42, -2.4), (-20, -24, -0.6), (-12, -14.6, -0.2), (0, -13, -0.2)]),
            (3.5, 6.2, [(-1, -89, -7.8), (0, -98, -8.4), (0, -107, -9)]),
        ],
        "rooms": [
            (-1, -42, -3, 12.5, 12, 12),
            (30, -56, -0.6, 7.5, 7.5, 8.5),
            (-1, -81, -7.5, 13.5, 10.5, 10),
            (0, -122, -9, 19, 18.5, 15),
        ],
        "ledges": [(2.3, [(15, -80, -3.3), (9.4, -80, -3.5)])],
        "mounts": [
            ("root_snake", -1, 0, -42, -120), ("root_snake", -1, 0, -42, 60), ("root_snake", -1, 0, -42, 160),
            ("root_snake", -1, 0, -81, -60), ("root_snake", 0, 0, -122, 45), ("root_snake", 0, 0, -122, -40),
            ("root_snake", 0, 0, -122, 170), ("root_snake", 0, 0, -122, 110),
            ("root_hang", 0.4, None, -10, 0), ("root_hang", 2.4, None, -26, 90), ("root_hang", 3, None, -36, 0),
            ("root_hang", -3.4, None, -44, 60), ("root_hang", -1, None, -39, 200), ("icicles", 27.6, None, -52, 30),
            ("icicles", 31, None, -60.4, 100), ("icicles", 22, None, -46, 0), ("icicles", -10.4, None, -60, 50),
            ("icicles", -3, None, -80, 0), ("icicles", 5, None, -84, 70), ("icicles", -2, None, -92, 0),
            ("icicles", 1.6, None, -99, 90), ("root_hang", -26.4, None, -50, 0), ("icicles", -9, None, -122, 0),
            ("icicles", 8, None, -126, 60), ("icicles", 6, None, -113, 20), ("icicles", -5, None, -132, 120),
            ("root_hang", -11, None, -114, 0), ("root_hang", 10.6, None, -131, 120), ("root_hang", -2, None, -109.4, 60),
        ],
    },
}
