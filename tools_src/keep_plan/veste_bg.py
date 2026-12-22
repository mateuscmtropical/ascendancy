"""The dressing of stretches B to G (and the small rooms of H), called by veste.py: region by region, by hand.

Everything leans on one side of a square (wall) or stands at a spot of it (spot), so a way at least a metre wide stays
open; an item in front of a passage, a chest or an armour stops the script. Each region has its own work: B drills,
C forges, D buries, E drains, F lifts, G feasts. Sizes and places are the Claude's.
"""

import math

TILE, LEVEL = 4.0, 3.2
SIDES = dict(N=(0, -1), S=(0, 1), E=(1, 0), W=(-1, 0))
SCENES = dict(O="res://art/outlaw_camp/%s.gltf", R="res://art/props/%s.gltf", W="res://art/weapons/%s.glb")
# From the middle of the square to the middle of what leans on its side.
REACH = 1.15
# Taller than a storey: nothing may be over them, a floor or a roof.
TALL = ("keep_standard", "keep_dead_tree", "gibbet", "column", "curtain_stub", "tent")


class Dresser:
    def __init__(self, plan: dict):
        self.plan = plan
        self.rooms = {room["name"]: room for room in plan["rooms"]}
        self.owner = {}
        for room in sorted(plan["rooms"], key=lambda one: one["kind"] == "stairs"):
            for x, z, wide, deep in room["at"]:
                for level in range(room.get("low", room["level"]), room["level"] + 1):
                    self.owner.update({(x + i, level, z + j): room["name"] for i in range(wide) for j in range(deep)})
        self.linked = {frozenset(pair) for path in plan["paths"] for pair in zip(path, path[1:])}
        self.kept = {(room, *cell): "chest" for room, cell in plan["chests"]}
        self.kept.update({(post["room"], *who[0]): "armour" for post in plan["posts"] for who in post["who"]})
        self.room = None
        self.wrong = []

    def enter(self, name: str) -> None:
        self.room = self.rooms[name]

    def _refuse(self, is_wrong: bool, *why) -> None:
        if is_wrong:
            self.wrong.append(" ".join(str(word) for word in why))

    def _is_way(self, cell: tuple, beyond: str, side: tuple) -> bool:
        """Two rooms of one path are open to each other; a stair, only at its two ends; a house, only at its door."""
        name = self.owner[cell]
        if beyond is None or frozenset((name, beyond)) not in self.linked:
            return False

        if self.rooms[beyond]["kind"] == "stairs":
            down = self.rooms[beyond]["down"]
            return side in (tuple(down), tuple(-one for one in down))

        if "wood" not in (self.rooms[name]["kind"], self.rooms[beyond]["kind"]):
            return True

        # KeepPlan._open_between: of the edges the two share, in order, the one in the middle.
        edges = sorted((x * 2 + sx, z * 2 + sz) for (x, level, z), owner in self.owner.items() if owner == name for sx, sz in SIDES.values() if self.owner.get((x + sx, level, z + sz)) == beyond)
        return edges[len(edges) // 2] == (cell[0] * 2 + side[0], cell[2] * 2 + side[1])

    def _height(self) -> float:
        return self.room["level"] * LEVEL

    def _put(self, what: str, at: list, turn, size: float) -> None:
        cell = (math.floor(at[0] / TILE), math.floor(at[2] / TILE))
        under = self.room["kind"] == "wood" or (cell[0], self.room["level"] + 1, cell[1]) in self.owner
        self._refuse(what in TALL and under, self.room["name"], cell, what, "goes through what is over it")
        kind, _, name = what.rpartition(":")
        row = [self.room["region"], SCENES[kind] % name if kind in SCENES else name, [round(v, 2) for v in at], turn, size]
        self.plan["props" if kind in SCENES else "statues" if kind == "armour" else "dressing"].append(row)

    def wall(self, x: int, z: int, side: str, what: str, along: float = 0.0, reach: float = REACH, size: float = 1.0, turn: float = 0.0, up: float = 0.0) -> None:
        """Leans on a side of the square, facing into the room."""
        name, level, (sx, sz) = self.room["name"], self.room["level"], SIDES[side]
        beyond = self.owner.get((x + sx, level, z + sz))
        taken = self.kept.get((name, x, z))
        self._refuse(self.owner.get((x, level, z)) != name, name, x, z, "is not a square of it")
        self._refuse(beyond == name, name, x, z, side, "is no side of it")
        self._refuse(self.owner.get((x, level, z)) == name and self._is_way((x, level, z), beyond, (sx, sz)), name, x, z, side, what, "stands in the way to", beyond)
        self._refuse(taken == "chest" or (taken and abs(along) < 1.0), name, x, z, what, "on the square of the", taken)
        spot = [(x + 0.5) * TILE + sx * reach + sz * along, self._height() + up, (z + 0.5) * TILE + sz * reach + sx * along]
        self._put(what, spot, round(math.degrees(math.atan2(-sx, -sz)) + turn, 1) % 360, size)

    def spot(self, x: float, z: float, what: str, turn=0.0, size: float = 1.0, up: float = 0.0) -> None:
        """Anywhere in the room, in squares (12.5 is the middle of square 12)."""
        self._refuse(self.owner.get((math.floor(x), self.room["level"], math.floor(z))) != self.room["name"], self.room["name"], x, z, "is outside it")
        self._put(what, [x * TILE, self._height() + up, z * TILE], turn, size)


def drill(d: Dresser) -> None:
    """B: recruits' house, the drill square with its rank of empty armours, the store."""
    d.enter("Barrack")
    d.wall(17, 9, "N", "weapon_rack", reach=1.2)
    d.wall(20, 9, "N", "R:Crate_Wooden", 0.6), d.wall(20, 9, "N", "R:Barrel", -0.7)
    d.wall(18, 9, "N", "R:Table_Large", reach=1.05), d.wall(18, 9, "N", "candles", up=0.82, reach=1.05), d.wall(18, 9, "N", "R:Stool", 0.4, reach=0.4)
    d.wall(17, 11, "E", "O:cloth_heap", size=0.8), d.wall(20, 11, "E", "R:Barrel", 0.5), d.wall(20, 12, "E", "armour:sit", reach=1.0)
    d.wall(20, 12, "E", "R:Stool", reach=1.0)

    d.enter("Muster square")
    # The review: two ranks of empty armours before the standards, the officers' fire at their back.
    for x in (28.5, 29.25, 30.0, 30.75):
        for z in (10.5, 11.5):
            d.spot(x, z, "armour:attention", 270)
    for z in (9.5, 11.0, 12.5):
        d.spot(31.7, z, "keep_standard", 270, 1.1)
    d.spot(32.5, 9.5, "brazier", size=1.2), d.spot(27.5, 13.5, "brazier", size=1.2), d.spot(22.5, 8.6, "brazier", size=1.1)
    # Loose walls to fight between, as on the owner's map.
    for x, z, turn in ((24.0, 8.5, 90), (24.5, 11.6, 0), (22.5, 12.0, 0), (26.0, 12.5, 90), (30.4, 13.2, 0), (33.0, 12.4, 90), (26.0, 14.5, 90), (29.0, 15.5, 90), (32.0, 14.5, 90), (35.0, 15.5, 90), (37.2, 14.5, 90)):
        d.spot(x, z, "curtain_stub", turn)
    # The drill: stakes for the cut, racks, a tent, a cart of blades.
    for x, z, turn in ((24.0, 9.6, 20), (28.6, 12.4, 80), (29.6, 9.0, 10)):
        d.spot(x, z, "O:stakes", turn)
    d.spot(30.9, 8.55, "tent", 180), d.spot(26.6, 9.0, "O:wagon_wreck", 200), d.spot(38.2, 14.8, "O:loot_cart", 60)
    d.wall(28, 8, "N", "weapon_rack", 0.6), d.wall(22, 7, "N", "weapon_rack"), d.wall(18, 13, "S", "R:Barrel"), d.wall(19, 13, "S", "R:Crate_Wooden", turn=20)
    d.wall(28, 15, "S", "weapon_rack"), d.wall(31, 15, "S", "R:Barrel", 0.8), d.wall(34, 15, "S", "bones"), d.wall(39, 15, "S", "gibbet", reach=0.9)
    d.spot(22.6, 13.4, "keep_dead_tree", 30, 0.9), d.spot(33.5, 10.9, "keep_dead_tree", 160), d.spot(24.6, 15.4, "tuft_c"), d.spot(30.6, 15.5, "tuft_c", 90)
    d.spot(35.2, 8.5, "rubble_s", 40, 0.8), d.spot(23.3, 7.6, "rubble_s", 10, 0.8)
    # What breaks the long straight lines: bare standards, a tomb of the first captain, barrels of the last drill.
    d.spot(22.6, 9.5, "keep_standard", 60), d.spot(23.5, 11.0, "R:Barrel"), d.spot(25.4, 12.0, "keep_standard", 40), d.spot(26.5, 11.5, "O:stakes", 100), d.spot(24.5, 10.5, "keep_standard", 300), d.spot(24.5, 12.6, "R:Barrel"), d.spot(25.5, 11.0, "R:Barrel"), d.spot(35.5, 14.5, "R:Barrel")
    d.spot(28.0, 8.5, "R:Barrel"), d.spot(28.4, 9.5, "R:Crate_Wooden", 20), d.spot(29.5, 12.6, "R:Barrel"), d.spot(31.5, 13.4, "R:Barrel")

    d.enter("Store shed")
    d.wall(34, 9, "W", "R:Barrel", 0.8), d.wall(34, 9, "W", "R:Barrel", -0.2), d.wall(36, 9, "N", "R:Crate_Wooden"), d.wall(36, 9, "N", "R:Crate_Wooden", 1.1, turn=15)
    d.wall(37, 10, "E", "O:woodpile", size=0.7, reach=1.0), d.wall(34, 11, "W", "ore_pile", size=0.7)


def forge(d: Dresser) -> None:
    """C: the armourers' street, from the bridge down the great stair to the viaduct."""
    d.enter("Footbridge")
    d.wall(23, 17, "E", "keep_standard", reach=1.3, turn=90)
    d.wall(23, 18, "W", "keep_crow", up=1.36, reach=1.95)

    d.enter("Armourer house")
    d.wall(24, 20, "E", "forge_hearth", reach=0.95, size=0.85), d.spot(24.1, 21.4, "anvil", 60)
    d.wall(24, 21, "E", "weapon_rack", 0.9), d.wall(23, 23, "W", "O:weapon_rack", reach=1.25), d.wall(24, 23, "S", "R:Crate_Wooden")

    d.enter("West lane")
    d.wall(20, 22, "W", "R:Barrel"), d.wall(20, 21, "W", "O:cloth_heap", size=0.8)
    d.wall(19, 24, "N", "rubble_s", size=0.7), d.wall(20, 24, "N", "bones", reach=1.0), d.wall(17, 24, "W", "candles")

    d.enter("Tarred roofs")
    d.wall(20, 27, "W", "keep_crow", up=1.36, reach=1.95), d.wall(21, 27, "S", "keep_crow", 0.8, up=1.36, reach=1.95), d.wall(24, 26, "E", "R:Barrel")

    d.enter("West dead end")
    d.wall(15, 28, "W", "tomb", reach=1.0, turn=90), d.wall(15, 29, "W", "candles"), d.wall(15, 30, "E", "bones", reach=0.95), d.wall(17, 28, "S", "R:Barrel")
    d.wall(15, 29, "E", "keep_dead_tree", size=0.8, reach=1.2)

    d.enter("Cliff street")
    d.spot(21.5, 29.5, "O:wagon_wreck", 80, 0.9), d.spot(23.2, 29.55, "brazier"), d.wall(25, 29, "S", "R:Crate_Wooden"), d.wall(26, 29, "N", "keep_standard", reach=1.2)
    d.wall(30, 28, "N", "O:woodpile", size=0.8, reach=1.0), d.wall(31, 28, "N", "R:Barrel", 0.4), d.wall(18, 27, "N", "R:Barrel"), d.wall(31, 28, "E", "gibbet", reach=0.9)

    d.enter("Fletcher hut")
    d.wall(32, 29, "S", "R:Table_Large", reach=1.1), d.wall(32, 29, "S", "candles", up=0.82, reach=1.1), d.wall(32, 29, "N", "weapon_rack")

    d.enter("Middle flight")
    for z in (34, 37):
        d.wall(31, z, "E", "keep_standard", reach=1.25, turn=90) if z != 37 else d.wall(30, z, "W", "keep_standard", reach=1.25, turn=90)
    d.wall(31, 32, "E", "R:Barrel"), d.wall(30, 32, "W", "rubble_s", size=0.8), d.spot(30.35, 36.6, "armour:kneel", 20), d.spot(30.6, 33.3, "armour:fallen", 200)

    d.enter("Cliff path")
    d.wall(27, 31, "W", "keep_dead_tree", size=0.8), d.wall(29, 36, "W", "bones", reach=1.0), d.wall(28, 33, "S", "tuft_c", reach=1.0)

    d.enter("Smith loft")
    d.wall(28, 31, "S", "ore_pile", size=0.6, reach=1.25), d.wall(32, 31, "S", "anvil", reach=1.25), d.wall(33, 31, "N", "weapon_rack"), d.wall(34, 32, "E", "R:Barrel")

    d.enter("Inner court")
    # The fire of the inner court: armours that sat round it and never rose.
    for x, z, turn in ((32.75, 36.5, 90), (33.5, 37.4, 180), (34.3, 36.6, 270)):
        d.spot(x, z, "armour:kneel", turn)
    d.wall(34, 35, "E", "O:meat_rack", size=0.7, reach=1.0), d.wall(34, 37, "S", "R:Barrel"), d.wall(34, 37, "S", "R:Crate_Wooden", 1.1), d.wall(32, 35, "N", "tomb", reach=0.9, turn=90)
    d.wall(33, 37, "S", "tuft_c", reach=1.0)

    d.enter("Court roofs")
    d.wall(35, 35, "E", "keep_crow", up=1.36, reach=1.95), d.wall(33, 39, "S", "keep_crow", up=1.36, reach=1.95), d.wall(32, 34, "N", "R:Crate_Wooden")
    d.enter("Court annex")
    d.wall(36, 39, "S", "O:loot_pile", size=0.7, reach=0.9), d.wall(36, 38, "E", "brazier", size=0.9)

    d.enter("Stair foot")
    d.wall(32, 41, "N", "brazier"), d.wall(31, 42, "S", "keep_standard", reach=1.2), d.wall(33, 41, "E", "tomb", reach=1.0, turn=90)

    d.enter("Viaduct")
    for x, side in ((32, "N"), (35, "S"), (38, "N")):
        d.wall(x, 46, side, "keep_standard", reach=1.25)
    d.wall(33, 46, "S", "rubble_s", size=0.8), d.wall(36, 46, "N", "armour:fallen", reach=0.9, turn=90), d.wall(40, 49, "E", "brazier"), d.wall(40, 52, "W", "tomb_open", reach=1.0, turn=90, size=0.8)
    d.wall(40, 51, "E", "keep_crow", up=1.36, reach=1.95), d.wall(34, 46, "N", "keep_crow", up=1.36, reach=1.95), d.wall(40, 54, "E", "bones", reach=1.0)


def bury(d: Dresser) -> None:
    """D: cellar and cistern, the guards' hill, and the long road of graves."""
    d.enter("Shed cellar")
    for z in (9, 10, 13):
        d.wall(34, z, "W", "R:Barrel", 0.5), d.wall(34, z, "W", "R:Barrel", -0.5)
    d.wall(35, 9, "N", "R:Crate_Wooden"), d.wall(35, 15, "S", "O:cloth_heap", size=0.8), d.wall(35, 9, "N", "R:Crate_Wooden", 1.1, turn=12), d.wall(38, 17, "W", "bones", reach=1.0), d.wall(41, 17, "S", "torch", reach=1.6, up=1.9)
    d.spot(35.4, 11.4, "rubble_s", 30), d.spot(38.5, 15.5, "rubble_s", 80, 0.8)

    d.enter("Cistern")
    d.wall(46, 17, "E", "column_broken", reach=0.9, size=0.7), d.wall(45, 20, "W", "column_broken", reach=0.9, size=0.7, turn=70), d.wall(48, 21, "S", "rubble_s"), d.wall(50, 21, "S", "R:Barrel")
    d.wall(46, 18, "E", "candles"), d.wall(48, 20, "N", "keep_standard", reach=1.2), d.wall(45, 21, "S", "tomb_open", reach=1.0, size=0.8)

    d.enter("Outer landing")
    d.wall(53, 21, "E", "O:woodpile", size=0.7, reach=1.0), d.wall(50, 26, "W", "O:cage", size=0.8, reach=0.95), d.wall(50, 24, "W", "keep_standard", reach=1.2), d.wall(53, 22, "E", "R:Barrel")

    d.enter("Sealed hut")
    d.wall(51, 24, "S", "tomb", reach=0.9, turn=90), d.wall(52, 24, "S", "candles"), d.wall(52, 24, "E", "armour:kneel", reach=0.9)

    d.enter("Hill lane")
    d.wall(52, 27, "W", "O:stakes", size=0.7, reach=1.0, turn=90)
    d.wall(50, 29, "W", "tomb", reach=1.0), d.wall(51, 29, "N", "keep_dead_tree", size=0.8), d.wall(53, 30, "E", "O:woodpile", size=0.7, reach=1.0), d.wall(52, 28, "W", "brazier")

    d.enter("Guard hut")
    d.wall(54, 28, "S", "R:Table_Large", reach=1.0), d.wall(54, 28, "S", "candles", up=0.82, reach=1.0), d.wall(54, 27, "N", "weapon_rack")
    d.enter("Tollhouse loft")
    d.wall(52, 31, "S", "R:Barrel"), d.wall(53, 31, "S", "R:Table_Large", reach=1.0)
    d.enter("Tollhouse yard")
    d.wall(52, 33, "W", "O:cage", size=0.8, reach=0.9), d.wall(53, 33, "N", "bones", reach=1.0)

    d.enter("Garrison house")
    d.spot(52.7, 35.0, "R:Table_Large", 90), d.spot(52.4, 35.0, "R:Stool"), d.spot(53.0, 35.0, "R:Stool"), d.spot(52.7, 35.1, "candles", up=0.82)
    d.wall(54, 34, "E", "weapon_rack"), d.wall(54, 35, "E", "O:weapon_rack"), d.wall(54, 37, "E", "R:Barrel", 0.5), d.wall(54, 37, "S", "R:Crate_Wooden"), d.wall(53, 37, "S", "O:cloth_heap", size=0.8)
    d.wall(51, 34, "W", "armour:sit", reach=1.0), d.wall(51, 34, "W", "R:Stool", reach=1.0)

    d.enter("Garrison door")
    d.wall(51, 38, "E", "torch", reach=1.6, up=1.9)
    d.enter("Narrow ledge")
    d.wall(50, 36, "N", "O:loot_pile", size=0.7, reach=0.9), d.wall(50, 39, "W", "keep_crow", up=1.36, reach=1.95)

    d.enter("Broken bridge")
    d.spot(47.6, 40.4, "column_fallen", 70, 0.6), d.wall(47, 39, "W", "rubble_s"), d.wall(48, 41, "E", "keep_standard", reach=1.2), d.wall(47, 35, "W", "keep_dead_tree", size=0.9), d.spot(48.4, 35.4, "armour:sit", 180), d.spot(48.4, 35.4, "tomb", 90, 0.5)
    d.wall(48, 38, "E", "tomb", reach=1.0), d.wall(47, 43, "W", "rubble_s", size=0.8)

    d.enter("Long road")
    # An avenue of graves: a broken pillar, a standard or a fire every few steps, never the same side twice.
    for z, side, what, size in ((44, "E", "tomb", 1), (46, "W", "keep_standard", 1), (47, "E", "tomb_open", 0.9), (49, "W", "tomb", 1), (50, "E", "keep_dead_tree", 0.9), (52, "W", "brazier", 1), (53, "E", "tomb", 1), (54, "E", "keep_standard", 1), (55, "W", "tomb_open", 0.9), (57, "E", "column_broken", 0.7), (58, "W", "tomb", 1), (59, "E", "gibbet", 1), (60, "W", "keep_dead_tree", 0.9), (61, "W", "tomb", 1), (65, "W", "keep_standard", 1), (64, "E", "brazier", 1)):
        d.wall(50 if side == "W" else 51, z, side, what, reach=1.0 if what.startswith(("tomb", "column", "gibbet")) else 1.2, size=size, turn=90 if what in ("keep_standard", "gibbet") else 0)
    d.wall(50, 48, "W", "armour:kneel", reach=0.9), d.wall(51, 58, "E", "armour:kneel", reach=0.9), d.wall(50, 53, "W", "keep_crow", up=1.36, reach=1.95), d.wall(51, 49, "E", "candles"), d.wall(50, 62, "W", "bones", reach=1.0)
    d.spot(50.9, 45.6, "armour:fallen", 20), d.spot(51.0, 60.6, "rubble_s", 70, 0.8), d.wall(51, 46, "E", "tuft_c", reach=1.0), d.wall(50, 57, "W", "tuft_c", reach=1.0)

    d.enter("Bone pit")
    d.spot(48.7, 63.6, "bones", 10, 1.4), d.spot(48.4, 64.4, "bones", 120, 1.2), d.wall(48, 63, "N", "tomb_open", reach=0.9, turn=90, size=0.8), d.wall(48, 64, "S", "candles"), d.wall(49, 64, "S", "O:cage", size=0.8, reach=0.9)

    d.enter("Mourning yard")
    for x, z, side in ((53, 61, "N"), (54, 61, "N"), (53, 64, "W"), (54, 65, "E"), (53, 66, "S"), (54, 66, "S")):
        d.wall(x, z, side, "tomb", reach=0.95)
    d.wall(53, 62, "W", "armour:kneel", reach=0.9), d.spot(54.0, 64.6, "keep_dead_tree", 70), d.wall(54, 62, "E", "candles"), d.wall(53, 65, "W", "brazier"), d.wall(54, 64, "E", "tuft_c", reach=1.0)

    d.enter("Last house")
    d.wall(50, 67, "W", "R:Table_Large", reach=1.0, turn=90), d.wall(50, 67, "W", "candles", up=0.82, reach=1.0), d.wall(52, 67, "E", "O:meat_rack", size=0.7, reach=1.0), d.wall(52, 68, "S", "R:Barrel"), d.wall(50, 68, "S", "R:Crate_Wooden")


def drain(d: Dresser) -> None:
    """E: the sewer, its cells, the ore vault and the pit where broken armours are thrown."""
    d.enter("Grate passage")
    d.wall(45, 38, "N", "R:Barrel"), d.wall(45, 38, "S", "torch", reach=1.6, up=1.9)
    d.enter("Drain")
    d.wall(41, 37, "W", "torch", reach=1.6, up=1.9), d.wall(41, 40, "W", "bones", reach=1.0)
    d.wall(41, 43, "W", "rubble_s"), d.wall(42, 41, "E", "O:cage", size=0.8, reach=0.95), d.wall(41, 46, "W", "torch", reach=1.6, up=1.9), d.wall(42, 46, "E", "rubble_s", size=0.9), d.wall(41, 48, "W", "armour:fallen", reach=0.9), d.wall(42, 48, "E", "bones", reach=1.0)
    d.enter("Drain cells")
    d.wall(38, 41, "W", "O:cloth_heap", size=0.8), d.wall(38, 42, "E", "bones", reach=1.0), d.wall(38, 43, "W", "O:cage", size=0.8, reach=0.95), d.wall(40, 44, "E", "candles"), d.wall(39, 43, "N", "armour:sit", reach=1.0), d.wall(39, 43, "N", "R:Stool", reach=1.0)
    d.enter("Bone loop")
    d.wall(44, 43, "N", "tomb_open", reach=0.95, turn=90, size=0.8), d.wall(45, 45, "E", "bones", reach=1.0), d.wall(45, 49, "E", "torch", reach=1.6, up=1.9), d.wall(45, 50, "E", "tomb", reach=1.0), d.wall(44, 52, "S", "candles"), d.wall(42, 52, "S", "bones", reach=1.0)
    d.wall(45, 48, "W", "armour:fallen", reach=0.9), d.wall(45, 43, "N", "bones", reach=1.0, size=1.2)
    d.enter("Junction")
    d.wall(39, 49, "N", "R:Barrel"), d.wall(39, 54, "E", "torch", reach=1.6, up=1.9)
    d.enter("Gate corridor")
    d.wall(38, 50, "N", "torch", reach=1.6, up=1.9), d.wall(33, 50, "N", "keep_standard", reach=1.2)
    d.enter("Ore vault")
    d.wall(34, 46, "W", "ore_pile", reach=1.0), d.wall(34, 48, "W", "ore_pile", reach=1.0), d.wall(37, 46, "E", "ore_pile", reach=1.0), d.spot(35.9, 47.3, "cart", 70), d.wall(37, 48, "E", "R:Crate_Wooden"), d.wall(37, 48, "E", "R:Crate_Wooden", 1.1, turn=10), d.wall(34, 45, "N", "O:woodpile", size=0.7, reach=1.0), d.spot(35.4, 45.7, "brazier")
    d.enter("Shield nook")
    d.wall(38, 53, "S", "weapon_rack"), d.wall(37, 53, "S", "weapon_rack"), d.wall(35, 52, "S", "torch", reach=1.6, up=1.9)
    d.enter("Scrap pit")
    # The heap: armours past mending, and one of them is waiting.
    for x, z, turn in ((32.0, 56.4, 20), (32.8, 57.3, 130), (31.5, 55.3, 250), (33.6, 55.6, 310)):
        d.spot(x, z, "armour:fallen", turn)
    d.wall(34, 56, "E", "ore_pile", reach=1.0), d.wall(33, 57, "S", "O:loot_pile", size=0.8, reach=1.0), d.wall(31, 54, "N", "brazier"), d.wall(31, 55, "W", "R:Crate_Wooden"), d.spot(33.0, 54.6, "rubble_s", 30, 0.8)


def lift(d: Dresser) -> None:
    """F: the hall of the lift, the champion's hall under it and the tower over it."""
    d.enter("Lift hall")
    for x in (23, 26, 29):
        d.wall(x, 49, "N", "column", reach=0.75, size=0.8), d.wall(x, 52, "S", "column", reach=0.75, size=0.8)
    for x in (24, 30):
        d.wall(x, 49, "N", "banner_short", reach=1.6, up=2.9), d.wall(x, 52, "S", "banner_short", reach=1.6, up=2.9)
    d.spot(23.5, 50.5, "brazier", size=1.2), d.spot(29.5, 51.5, "brazier", size=1.2), d.spot(21.6, 49.4, "R:Barrel"), d.spot(22.5, 52.4, "keep_standard", 90), d.spot(30.5, 52.4, "tomb"), d.spot(30.6, 49.5, "R:Barrel"), d.spot(27.4, 50.9, "column_fallen", 70, 0.9), d.spot(24.4, 51.6, "tomb", 20), d.spot(26.6, 52.5, "R:Barrel"), d.spot(28.4, 50.5, "keep_standard", 270), d.spot(25.5, 50.5, "R:Barrel"), d.spot(31.6, 50.5, "R:Barrel"), d.spot(24.5, 49.4, "R:Crate_Wooden"), d.spot(23.5, 49.6, "R:Barrel"), d.spot(26.4, 49.5, "keep_standard", 270), d.spot(25.4, 52.5, "keep_standard", 90), d.wall(25, 49, "N", "tomb", reach=0.95, turn=90), d.wall(22, 52, "S", "R:Barrel"), d.wall(22, 49, "N", "weapon_rack")
    d.spot(26.3, 51.6, "rubble_s", 60), d.wall(25, 52, "S", "armour:attention", reach=0.8), d.wall(27, 49, "N", "armour:attention", reach=0.8), d.wall(28, 52, "S", "candles")
    d.enter("Chained lane")
    d.wall(27, 54, "W", "O:cage", size=0.8, reach=0.95), d.wall(27, 56, "W", "bones", reach=1.0), d.wall(27, 55, "E", "torch", reach=1.6, up=1.9)
    d.enter("Quiet cell")
    d.wall(28, 60, "S", "candles"), d.wall(28, 59, "E", "armour:sit", reach=1.0), d.wall(28, 59, "E", "R:Stool", reach=1.0), d.wall(27, 60, "W", "O:cloth_heap", size=0.8)
    d.enter("Lift foot")
    d.wall(21, 50, "E", "torch", reach=1.6, up=1.9), d.wall(20, 52, "S", "R:Barrel"), d.wall(19, 49, "N", "rubble_s", size=0.8)
    d.enter("Lower hall")
    d.wall(14, 49, "W", "torch", reach=1.6, up=1.6), d.wall(16, 48, "N", "tomb", reach=0.95, turn=90), d.wall(17, 52, "S", "tomb_open", reach=0.95, turn=90, size=0.8), d.wall(15, 52, "S", "candles"), d.wall(14, 51, "W", "armour:kneel", reach=0.9), d.wall(16, 52, "S", "bones", reach=1.0)
    d.enter("Champion hall")
    for x, side in ((14, "W"), (17, "E")):
        for z in (42, 44, 46):
            d.wall(x, z, side, "column", reach=0.75, size=0.7)
        d.wall(x, 45, side, "brazier"), d.wall(x, 43, side, "banner_short", reach=1.6, up=2.9)
    d.wall(16, 42, "N", "candles"), d.wall(14, 42, "N", "keep_standard", reach=1.2), d.wall(17, 42, "N", "keep_standard", reach=1.2), d.wall(17, 46, "S", "bones", reach=1.0)
    d.enter("Postern")
    d.wall(15, 40, "W", "R:Barrel")
    d.enter("Lift ring")
    d.wall(20, 49, "N", "torch", reach=1.6, up=1.9), d.wall(19, 52, "S", "bones", reach=1.0)
    d.enter("Tower top")
    d.wall(19, 49, "N", "brazier"), d.wall(20, 52, "S", "tomb", reach=1.0, turn=90), d.wall(21, 50, "E", "keep_crow", up=1.36, reach=1.95), d.wall(18, 51, "W", "armour:kneel", reach=1.0)


def feast(d: Dresser) -> None:
    """G: the hollow yard with its pit, the cabins of a feast nobody left, the great roof and the wall walk."""
    d.enter("Lift ledge")
    for x, side in ((10, "N"), (13, "S"), (16, "N")):
        d.wall(x, 51, side, "keep_standard", reach=1.25)
    d.wall(12, 51, "N", "keep_crow", up=1.36, reach=1.95), d.wall(15, 51, "S", "rubble_s", size=0.7)
    d.enter("Ledge house")
    d.wall(7, 51, "N", "R:Table_Large", reach=1.0), d.wall(7, 51, "N", "candles", up=0.82, reach=1.0), d.wall(6, 53, "W", "R:Barrel"), d.wall(7, 52, "W", "O:cloth_heap", size=0.8)
    d.enter("Ledge roof")
    d.wall(5, 55, "W", "keep_crow", up=1.36, reach=1.95), d.wall(7, 56, "S", "R:Crate_Wooden"), d.wall(5, 56, "S", "keep_standard", reach=1.2)

    d.enter("Hollow yard")
    d.spot(12.5, 61.5, "keep_dead_tree", 20, 1.3), d.spot(12.5, 56.5, "gibbet", 200), d.spot(14.5, 59.6, "R:Barrel"), d.spot(16.5, 59.4, "keep_standard", 200), d.spot(8.5, 61.4, "R:Barrel"), d.spot(4.5, 63.5, "tomb"), d.spot(10.4, 63.4, "tomb", 20), d.spot(9.5, 59.4, "tomb"), d.spot(14.5, 62.4, "R:Barrel"), d.spot(15.8, 62.2, "tent", 270)
    for x, z, turn in ((10.5, 62.5, 90), (13.9, 60.5, 90), (15.5, 59.5, 0), (7.2, 62.5, 90), (3.6, 64.8, 0)):
        d.spot(x, z, "curtain_stub", turn)
    d.spot(10.5, 60.4, "brazier", size=1.2), d.spot(15.5, 57.5, "brazier", size=1.2), d.spot(3.4, 63.6, "brazier"), d.spot(6.2, 61.8, "O:wagon_wreck", 30, 0.9), d.spot(9.4, 58.4, "column_fallen", 80, 0.6), d.spot(16.2, 60.4, "O:stakes", 60)
    for x, z, side in ((2, 65, "W"), (2, 66, "W"), (3, 66, "S"), (4, 66, "S")):
        d.wall(x, z, side, "tomb", reach=0.95)
    d.wall(16, 58, "E", "weapon_rack"), d.wall(11, 56, "N", "tuft_c", reach=1.0), d.wall(14, 56, "N", "bones", reach=1.0), d.spot(8.4, 62.7, "armour:fallen", 60, 1.0), d.spot(12.6, 60.4, "bones", 40, 1.3), d.wall(16, 63, "E", "R:Barrel"), d.wall(5, 61, "N", "tuft_c", reach=1.0)

    d.enter("West cabin")
    d.wall(5, 66, "S", "O:meat_rack", size=0.7, reach=1.0), d.wall(7, 66, "S", "R:Barrel"), d.wall(6, 66, "S", "R:Table_Large", reach=1.0), d.wall(6, 66, "S", "candles", up=0.82, reach=1.0)
    d.enter("Covered way")
    d.wall(9, 65, "S", "R:Crate_Wooden")
    d.enter("Long cabin")
    d.spot(15.2, 65.45, "R:Table_Large", 0), d.spot(15.2, 65.75, "R:Stool"), d.spot(15.2, 65.15, "R:Stool"), d.spot(15.2, 65.45, "candles", up=0.82), d.spot(15.2, 65.75, "armour:sit", 180)
    d.wall(12, 66, "S", "R:Barrel"), d.wall(11, 66, "S", "O:woodpile", size=0.7, reach=1.0)
    d.enter("Feast loft")
    d.wall(16, 65, "N", "R:Crate_Wooden"), d.wall(16, 66, "E", "candles"), d.wall(14, 65, "N", "weapon_rack")
    d.enter("Feast hall")
    d.spot(15.5, 68.0, "R:Table_Large", 90), d.spot(15.2, 68.0, "R:Stool"), d.spot(15.5, 68.05, "candles", up=0.82), d.wall(16, 67, "E", "R:Barrel"), d.wall(16, 68, "S", "O:cloth_heap", size=0.8)
    d.enter("Roof landing")
    d.wall(16, 69, "E", "R:Crate_Wooden")
    d.enter("Great roof")
    d.wall(13, 73, "W", "keep_crow", up=1.36, reach=1.95), d.wall(16, 75, "E", "keep_crow", up=1.36, reach=1.95), d.wall(13, 71, "W", "keep_standard", reach=1.2), d.wall(16, 76, "E", "keep_standard", reach=1.2), d.wall(13, 75, "W", "R:Barrel"), d.wall(16, 73, "E", "armour:sit", reach=1.0), d.wall(16, 73, "E", "R:Stool", reach=1.0), d.wall(13, 73, "W", "O:cloth_heap", size=0.8)
    d.enter("Roof ledge")
    d.wall(15, 77, "S", "keep_crow", up=1.36, reach=1.95)
    d.enter("Drop tower")
    d.wall(18, 78, "N", "candles"), d.wall(16, 80, "W", "tomb", reach=1.0)
    d.enter("Drop tower foot")
    d.wall(17, 80, "S", "bones", reach=1.0), d.wall(18, 79, "N", "candles")
    d.enter("Wall walk")
    for x, side, what in ((22, "N", "keep_standard"), (25, "S", "brazier"), (28, "N", "keep_standard"), (30, "S", "weapon_rack")):
        d.wall(x, 79, side, what, reach=1.2)
    for z, side, what in ((76, "W", "keep_standard"), (71, "E", "brazier"), (69, "W", "keep_standard"), (66, "E", "R:Barrel")):
        d.wall(32, z, side, what, reach=1.2)
    d.wall(24, 79, "N", "keep_crow", up=1.36, reach=1.95), d.wall(32, 70, "W", "keep_crow", up=1.36, reach=1.95), d.wall(20, 79, "N", "armour:fallen", reach=0.9, turn=90)


def descent(d: Dresser) -> None:
    """H, before the arena: fewer things and fewer fires at each room, so the last door is the darkest."""
    d.enter("Kennel lane")
    d.wall(38, 58, "W", "O:cage", size=0.8, reach=0.95), d.wall(39, 60, "E", "O:cage", size=0.8, reach=0.95), d.wall(38, 59, "W", "bones", reach=1.0), d.wall(39, 57, "E", "torch", reach=1.6, up=1.9)
    d.enter("Meeting of ways")
    d.wall(38, 67, "W", "keep_standard", reach=1.2), d.wall(39, 69, "E", "armour:kneel", reach=0.9), d.wall(39, 67, "N", "brazier", reach=1.1), d.wall(37, 68, "W", "candles")
    d.enter("Low corridor")
    for x, side, what in ((41, "S", "tomb"), (43, "N", "torch"), (45, "S", "bones"), (47, "N", "tomb"), (48, "S", "torch")):
        d.wall(x, 68, side, what, reach=1.6 if what == "torch" else 1.0, up=1.9 if what == "torch" else 0.0, turn=90 if what == "tomb" else 0)
    d.enter("Hidden tower")
    d.wall(34, 65, "S", "O:loot_pile", size=0.8, reach=1.0), d.wall(34, 62, "N", "candles"), d.wall(35, 65, "S", "armour:kneel", reach=0.9)


# How each waits: the cut-throats crouched, the rest at their work (LivingArmorModel.REST_CLIPS). "" is the guard.
POSES = {
    ("Upper house", "archer"): "", ("Bent ramp", "warrior"): "attention", ("Armourer house", "warrior"): "attention", ("Middle flight", "warrior"): "attention",
    ("Cliff path", "warrior"): "kneel", ("West dead end", "warrior"): "kneel", ("Cistern", "warrior"): "kneel", ("Bone loop", "warrior"): "fallen", ("Mourning yard", "assassin"): "kneel",
    ("Scrap pit", "assassin"): "fallen", ("Last house", "warrior"): "kneel", ("Long cabin", "warrior"): "slump", ("Feast hall", "warrior"): "slump", ("Drain", "warrior"): "slump", ("Wall walk", "warrior"): "attention",
}


def pose_guards(plan: dict) -> None:
    for post in plan["posts"]:
        for who in post["who"]:
            pose = who[3] if len(who) > 3 else POSES.get((post["room"], who[1]), "crouch" if who[1] == "assassin" else "")
            who[3:] = [pose] if pose else []


def dress(plan: dict) -> None:
    dresser = Dresser(plan)

    for region in (drill, forge, bury, drain, lift, feast, descent):
        region(dresser)

    pose_guards(plan)
    assert not dresser.wrong, "\n".join(dresser.wrong)
