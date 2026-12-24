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
    # The drowned cistern (boss_3): the drain, the cells, the well with its walk down the wall and the chain in the middle,
    # and the cistern's hall under standing water. The gallery on the west comes back to the cells.
    "mire": {
        "seed": 41,
        "mouths": [(0, 0, 1, 3.4, 4.8)],
        "tunnels": [
            (2.8, 4.3, [(0, -2, 0), (0, 10, -0.3), (3, 20, -1.6), (3, 30, -3.4)]),
            (2.6, 4.0, [(9, 49, -4.2), (13, 58, -5.4), (9, 68, -6)]),
            (2.3, 3.5, [(-7, 83, -18), (-22, 80, -16.4), (-31, 67, -12.6), (-29, 53, -8), (-20, 44.6, -4.8), (-9, 44, -4.2)]),
            (2.3, 3.5, [(19, 83, -11.3), (29, 87, -11.6), (37, 90, -11.8)]),
            (3.7, 6.6, [(2, 93, -18), (0, 104, -18.4), (0, 114, -19)]),
        ],
        "rooms": [
            (2, 40, -4, 14, 11, 8),
            (6, 80, -18, 15.5, 15, 25),
            (43, 92, -11.8, 7.5, 7, 6.5),
            (0, 130, -19, 20, 19, 15),
        ],
        "ledges": [
            (2.8, [(9, 66, -6), (14, 70, -7), (18.4, 77, -9.4), (18.6, 84, -11.6), (14.5, 90.6, -14), (7.5, 92.6, -16.2), (1, 91, -17.9)]),
        ],
        "mounts": [
            ("fungus_shelf", 0, 1.6, 9, 90), ("fungus_shelf", 3, 1.8, 22, -90), ("fungus_shelf", 2, 1.8, 40, 60),
            ("fungus_shelf", 2, 1.6, 40, -50), ("fungus_shelf", 2, 2.2, 40, 150), ("fungus_shelf", 12, 1.8, 57, 90),
            ("fungus_shelf", 19, 1.8, 78, 80), ("fungus_shelf", 14, 1.8, 90, 40), ("fungus_shelf", 6, 2.0, 80, -80),
            ("fungus_shelf", 6, 5.0, 80, -20), ("fungus_shelf", 43, 1.6, 92, 60), ("fungus_shelf", 43, 1.6, 92, 170),
            ("fungus_shelf", -30, 1.6, 62, 90), ("fungus_shelf", 1, 2.2, 103, 90), ("fungus_shelf", 0, 2.4, 130, 90),
            ("fungus_shelf", 0, 2.4, 130, -90), ("fungus_shelf", 0, 2.0, 130, 35), ("fungus_shelf", 0, 2.6, 130, -30),
            ("fungus_shelf", 0, 2.4, 130, 140), ("fungus_shelf", 0, 2.2, 130, -135),
            ("goo_curtain", 0, None, 5, 0), ("goo_curtain", 3, None, 25, 40), ("goo_curtain", -4, None, 36, 90),
            ("goo_curtain", 7, None, 42, 20), ("goo_curtain", 1, None, 46, 130), ("goo_curtain", 11, None, 60, 0),
            ("goo_curtain", 1, None, 98, 0), ("goo_curtain", -9, None, 122, 60), ("goo_curtain", 10, None, 126, 110),
            ("goo_curtain", -5, None, 140, 10), ("goo_curtain", 7, None, 139, 70), ("goo_curtain", 40, None, 89, 30),
            ("goo_curtain", -29, None, 58, 90), ("well_chain", 4, None, 80, 0),
        ],
    },
    # The goblin king's town (floor_boss): the guard tunnel, a balcony over the one great room where they all live, the
    # walk down its west wall, the ramp up the east one, the king's hall behind it, and the larder where the loot is. The
    # gallery on the east comes back to the way in.
    "citadel": {
        "seed": 59,
        "mouths": [(0, 0, 1, 3.6, 5.2)],
        "tunnels": [
            (3.1, 4.9, [(0, -2, 0), (0, 10, 0), (2, 18, -0.4), (3, 26, -0.7)]),
            (2.4, 3.7, [(-4, 64, -10), (-10, 74, -9.7), (-18, 81, -9.4)]),
            (2.3, 3.5, [(25.4, 55, -5.7), (30, 55.4, -5.6), (35, 52, -5), (38, 38, -3.4), (32, 23, -1.7), (19, 14.4, -0.7), (3, 12, -0.2)]),
            (3.7, 6.6, [(11, 68, -3), (14, 74, -3.4), (17, 81, -4)]),
        ],
        "rooms": [
            (6, 45, -10, 25, 22, 24),
            (-25, 85, -9.4, 7.5, 7, 6),
            (18, 99, -4, 19, 18.5, 15),
        ],
        "ledges": [
            (3.4, [(2, 20, -0.5), (3, 25, -0.7)]),
            (2.9, [(3, 25.4, -0.7), (-6, 28.4, -1.8), (-13.4, 35.6, -4.4), (-15.6, 45, -7.2), (-12.4, 53.6, -9.7)]),
            (2.9, [(19.6, 37.4, -10), (25, 40.4, -8.8), (27, 46.6, -7.4), (26.8, 52, -5.9), (24.8, 56, -5.7), (18, 62, -4), (10, 64.6, -3)]),
        ],
        "mounts": [
            ("lantern_hook", 0, 2.8, 7, 90), ("lantern_hook", 1, 2.8, 15, -90), ("lantern_hook", 36, 2.4, 46, 90),
            ("lantern_hook", 36, 2.4, 30, 90), ("lantern_hook", 25, 2.4, 18, 0), ("lantern_hook", -9, 2.4, 72, 90),
            ("lantern_hook", 13, 3.4, 72, 90), ("lantern_hook", 15.4, 3.4, 77, -90),
            ("trophy_wall", 6, 3.4, 45, -150), ("trophy_wall", 6, 9.6, 45, 172), ("trophy_wall", 6, 4.4, 45, 100),
            ("trophy_wall", 18, 4.4, 99, 90), ("trophy_wall", 18, 4.4, 99, -90), ("trophy_wall", 18, 4.4, 99, 130),
            ("trophy_wall", 18, 4.4, 99, -130), ("trophy_wall", -25, 2.6, 85, 60),
            ("bone_lamp", 6, None, 45, 0), ("bone_lamp", -5, None, 41, 40), ("bone_lamp", 15, None, 52, 80),
            ("bone_lamp", 18, None, 99, 0),
        ],
    },
    # The broken aqueduct (mini_southwest): the last arch leads under the hill to an orchard where the roof fell in, the
    # old sluice room, and the great tank the boar took for himself. The overflow on the west comes back to the orchard.
    "ravine": {
        "seed": 73,
        "mouths": [(0, 0, 1, 3.3, 4.8)],
        "tunnels": [
            (2.9, 4.5, [(0, -2, 0), (0, 9, 0), (-2, 19, -0.8)]),
            (2.5, 4.0, [(8, 27, -1.6), (18, 24.4, -2), (28, 27, -2.4)]),
            (2.5, 4.0, [(31, 36, -2.8), (26, 42, -3.6), (17, 43.6, -4.4)]),
            (3.6, 6.4, [(17, 43.4, -4.4), (12, 45.6, -4.8), (10, 51, -5)]),
            (2.2, 3.4, [(-12, 30, -1.6), (-17, 34, -1.8), (-20, 37, -2)]),
            (2.6, 4.7, [(-4, 63, -5), (-12, 59, -4.6), (-14.4, 50, -3.4), (-9.6, 42, -2.2), (-6, 35, -1.7), (-4.4, 31, -1.6)]),
        ],
        "rooms": [
            (-2, 27, -1.6, 13, 10.5, 13),
            (32, 31, -2.6, 8.5, 7.5, 8),
            (-21.6, 38.4, -2, 5.5, 5.5, 5),
            (10, 66, -5, 19, 16.5, 14),
        ],
        "ledges": [],
        "mounts": [
            ("lantern_hook", 32, 2.6, 31, 60), ("lantern_hook", 24, 2.5, 41, -20), ("lantern_hook", 13, 2.5, 26, 0),
            ("lantern_hook", -13, 2.4, 54, 90), ("lantern_hook", -21, 2.4, 38, -120),
            ("water_spout", -2, 1.7, 27, 95), ("water_spout", 32, 1.7, 31, 100), ("water_spout", 10, 2.0, 66, 180),
            ("water_spout", 10, 2.0, 66, 40),
            ("ivy_fall", -8, None, 22, 0), ("ivy_fall", 4, None, 31, 60), ("ivy_fall", -5, None, 32, 120),
            ("ivy_fall", 2, None, 21, 30), ("ivy_fall", 0, None, 8, 0), ("ivy_fall", 3, None, 60, 0),
            ("ivy_fall", 17, None, 62, 70), ("ivy_fall", 14, None, 75, 140), ("ivy_fall", 4, None, 74, 20),
            ("root_hang", 8, None, 70, 0), ("root_hang", 22, None, 68, 90), ("root_hang", -3, None, 66, 40),
            ("root_hang", -7, None, 28, 0), ("root_snake", 10, 0, 66, 60),
        ],
    },
    # The smugglers' tower (mini_east), swallowed by a landslide: the stash behind its door, the shaft with the walk that
    # winds up its wall round the lift, a strongroom off the walk, and the captain's hall 16 m above the door. The
    # gallery on the west comes back down to the stash.
    "tower": {
        "seed": 97,
        "mouths": [(0, 0, 1, 3.2, 4.8)],
        "tunnels": [
            (2.9, 4.5, [(0, -2, 0), (0, 10, 0), (2, 20, 0)]),
            (2.7, 4.2, [(9, 32, 0), (12, 38, 0), (13, 44, 0)]),
            (2.9, 4.6, [(3.4, 53, 14), (-3, 56, 14.5), (-5, 57, 14.8), (-11, 62, 15.4)]),
            (3.5, 6.2, [(-11, 62, 15.4), (-14, 68, 15.8), (-14, 76, 16)]),
            (2.2, 3.4, [(14, 65, 8.6), (16, 71, 9), (21, 77, 9.2)]),
            (2.3, 3.5, [(-11, 62, 15.4), (-19, 60, 13.4), (-25, 51, 10), (-25, 40, 6.4), (-20, 31, 3), (-12, 27.6, 0.6), (-5, 27, 0)]),
        ],
        "rooms": [
            (3, 27, 0, 12, 9, 8.5),
            (14, 54, 0, 15, 14.5, 34),
            (24, 82, 9.2, 6.5, 6, 5.5),
            (-14, 92, 16, 18.5, 17.5, 14),
        ],
        "ledges": [
            (2.9, [(20, 44, 0), (24, 49, 1.8), (25.6, 55, 3.9), (22.4, 62, 6.4), (14, 65.4, 8.8), (6, 62.4, 11.4), (2.8, 54, 14), (-3, 56, 14.5)]),
        ],
        "mounts": [
            ("lantern_hook", 0, 2.7, 7, 90), ("lantern_hook", 1, 2.7, 16, -90), ("lantern_hook", 11, 2.6, 36, 90),
            ("lantern_hook", 14, 2.8, 54, 0), ("lantern_hook", 14, 5.4, 54, 70), ("lantern_hook", 14, 8.6, 54, 120),
            ("lantern_hook", 14, 11.6, 54, 180), ("lantern_hook", 14, 14.6, 54, -120), ("lantern_hook", 18, 2.4, 74, 90),
            ("lantern_hook", 24, 2.6, 82, 90), ("lantern_hook", -24, 2.4, 45, 90), ("lantern_hook", -17, 2.4, 29, 180),
            ("lantern_hook", -14, 3.2, 70, 90), ("lantern_hook", -14, 3.4, 92, 90), ("lantern_hook", -14, 3.4, 92, -90),
            ("ship_flag", -14, 6.4, 92, 0), ("ship_flag", -14, 5.6, 92, 60), ("ship_flag", -14, 5.6, 92, -60),
            ("ship_flag", 14, 21, 54, -150), ("great_lift", 14, None, 54, 20),
            ("string_lights", 3, None, 27, 20), ("string_lights", -14, None, 88, 70), ("string_lights", -14, None, 97, 110),
            ("gallows_cage", -22, None, 94, 0), ("gallows_cage", -6, None, 98, 40), ("gallows_cage", 7, None, 24, 0),
        ],
    },
    # The drowned temple (mini_island), under the shell of the island: the stair, the hall of columns under water, the
    # bell chamber, and the sanctum 22 m below the lawn. The gallery on the west comes back to the hall of columns.
    "temple": {
        "seed": 113,
        "mouths": [(0, 0, 1, 3.2, 4.8)],
        "tunnels": [
            (2.9, 4.5, [(0, -2, 0), (0, 4, -0.2), (0, 14, -3.8), (0, 24, -7.6), (0, 32, -10)]),
            (2.6, 4.0, [(12, 43, -10.2), (20, 48, -11.8), (24.4, 57, -14.4), (22, 67, -17.2)]),
            (2.6, 4.0, [(9, 78, -18.2), (3, 82, -19.4), (0, 87, -20.6)]),
            (3.6, 6.2, [(0, 86, -20.4), (0, 92, -21.6), (0, 98, -22)]),
            (2.3, 3.6, [(-12, 43, -10), (-20, 44.4, -10)]),
            (2.6, 4.4, [(0, 85, -20.5), (-5, 84.4, -20.3), (-10, 83, -19.1), (-19, 75, -16.4), (-22, 64, -13.6), (-17, 54, -11.4), (-9, 48, -10.1)]),
        ],
        "rooms": [
            (0, 41, -10, 14.5, 11, 7.4),
            (17, 74, -18, 10, 9, 10),
            (-27, 45, -10, 6.5, 6, 5.5),
            (0, 111, -22, 19, 18, 13),
        ],
        "ledges": [],
        "mounts": [
            ("tide_lamp", 0, 2.6, 12, 90), ("tide_lamp", 0, 2.6, 22, -90), ("tide_lamp", 0, 2.6, 41, 60),
            ("tide_lamp", 0, 2.6, 41, -60), ("tide_lamp", 0, 2.6, 41, 160), ("tide_lamp", 24, 2.4, 55, 90),
            ("tide_lamp", 17, 2.8, 74, 90), ("tide_lamp", 17, 2.8, 74, 180), ("tide_lamp", -27, 2.4, 45, -90),
            ("tide_lamp", -21, 2.4, 68, 90), ("tide_lamp", -13, 2.4, 80, 180), ("tide_lamp", 0, 3.0, 90, 90),
            ("tide_lamp", 0, 3.2, 111, 90), ("tide_lamp", 0, 3.2, 111, -90), ("tide_lamp", 0, 3.2, 111, 45),
            ("tide_lamp", 0, 3.2, 111, -45), ("tide_lamp", 0, 3.2, 111, 135), ("tide_lamp", 0, 3.2, 111, -135),
            ("kelp", -5, None, 36, 0), ("kelp", 6, None, 45, 50), ("kelp", 0, None, 27, 90), ("kelp", 13, None, 70, 0),
            ("kelp", 21, None, 78, 60), ("kelp", -8, None, 104, 0), ("kelp", 9, None, 118, 80), ("kelp", 7, None, 102, 20),
            ("kelp", -7, None, 120, 140), ("kelp", -20, None, 70, 0),
        ],
    },
}
