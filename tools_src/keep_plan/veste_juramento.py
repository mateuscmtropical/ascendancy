"""The set pieces, the traps and the words of the keep (art/dungeons/oath_kit.glb), called by veste.py after veste_bg.

What the place tells: fourteen swore to hold it, Aldric shut the gate on the other thirteen, and they came home without
their bodies. One thing to remember in each region, traps only where the way was a long straight corridor, and one
secret on the road of graves. Places, traps and words are the Claude's. Squares of 4 m, storeys of 3.2 m.
"""

LEVEL, TILE = 3.2, 4.0


class Mason:
    def __init__(self, plan: dict):
        self.plan = plan

    def clear(self, x: float, y: float, z: float, wide: float, deep: float) -> None:
        """Whatever stood where a set piece goes makes room for it."""
        for key in ("dressing", "props", "statues"):
            self.plan[key] = [row for row in self.plan[key] if not (abs(row[2][0] - x) < wide and abs(row[2][2] - z) < deep and abs(row[2][1] - y) < 3.0)]

    def stand(self, region: str, piece: str, x: float, level: float, z: float, turn: float = 0.0, room: tuple = None, size: float = 1.0) -> None:
        y = round(level * LEVEL, 2)
        if room:
            self.clear(x, y, z, *room)
        self.plan["dressing"].append([region, piece, [x, y, z], turn, size])


def swear(plan: dict) -> None:
    mason = Mason(plan)
    stand = mason.stand

    # A: the gate he shut, in the yard's west wall, beside the stair one comes in by
    stand("A", "oath_gate", 0.0, 4, 16.0, -90, (3.4, 4.2))
    # B: the first captain on one knee before the ranks that still wait for him
    stand("B", "oath_colossus", 104.5, 8, 48.2, -90, (4.2, 4.2))
    # fires where the big pieces stand, or the night eats them
    for region, x, y, z in (("A", 3.4, 12.8, 21.6), ("B", 100.6, 25.6, 44.2), ("B", 100.6, 25.6, 52.0)):
        plan["dressing"].append([region, "brazier", [x, y, z], 0, 1])
    # C: the melt, still hot
    stand("C", "oath_crucible", 90.6, 6, 117.2, 180, (2.4, 2.4))
    # D: thirteen tombs opened from inside, along both walls so that the lanes stay free, and the last one. Each takes
    # 5.2 m with its lid; none stands before a door of the road, nor where an armour has its post.
    plan["dressing"] = [row for row in plan["dressing"] if not (row[0] == "D" and row[1] in ("tomb", "tomb_open") and 172.0 < row[2][2] < 268.0 and row[2][0] > 200.0)]
    for x, starts in ((200.75, (178.0, 190.5, 203.6, 215.0, 229.0, 241.0, 246.6)), (207.25, (184.0, 196.5, 209.0, 222.0, 235.0, 249.0))):
        for start in starts:
            mason.clear(x, 3.2, start + 2.6, 1.0, 2.7)
            stand("D", "oath_tomb_empty", x, 1, round(start + 1.4, 2))
    # ribs of the roof the road once had: they cut its ninety metres into four, with a flame at the foot of each
    for piece, z, turn in (("rib_arch", 189.9, 0), ("rib_arch_broken", 214.2, 0), ("rib_arch", 228.0, 0), ("rib_arch_broken", 240.4, 180)):
        stand("D", piece, 204.0, 1, z, turn)
    for x, z, turn in ((207.6, 190.6, 270), (200.4, 227.0, 90), (207.6, 241.2, 270)):
        plan["dressing"].append(["D", "torch", [x, 5.3, z], turn, 1])
    mason.clear(216.0, 3.2, 260.8, 2.6, 2.6)
    fires = [[213.6, 12.8, 121.4], [190.4, 3.2, 170.6], [194.2, 3.2, 257.6]]
    for x, y, z in fires:
        mason.clear(x, y, z, 1.6, 1.6)
    plan["oath"] = {"region": "D", "tomb": [216.0, 3.2, 260.8], "turn": 0, "fires": fires}
    # E: what still runs into the canal
    for x, z, turn in ((164.55, 158.0, 90), (171.45, 166.0, -90), (164.55, 190.0, 90)):
        stand("E", "oath_drain", x, 1, z, turn, (1.2, 1.3))
    # F: the wheels over the lift, seen from every yard
    stand("F", "oath_headframe", 80.0, 6, 204.0)
    # G: the table laid for fourteen
    stand("G", "oath_table", 58.4, 3, 262.0, 0, (4.6, 2.0))
    for x in (56.4, 60.0):
        plan["dressing"].append(["G", "candles", [x, 10.62, 262.0], x * 40 % 360, 1])
    plan["dressing"].append(["G", "brazier", [52.4, 9.6, 267.0], 0, 1])
    # H: the shields by the last door, and the window over the throne
    stand("H", "oath_shields", 152.55, 0, 278.0, 90, (1.0, 2.2))
    plan["dressing"].append(["H", "oath_rose", [156.0, 9.0, 340.0], 0, 1])
    # the outline: turrets on the outer corners, boarded galleries outside two walls
    for region, x, y, z in (("H", 139.6, 7.6, 283.6), ("H", 172.4, 7.6, 283.6), ("H", 139.6, 7.6, 340.4), ("H", 172.4, 7.6, 340.4), ("B", 83.6, 30.4, 27.6), ("B", 160.4, 30.4, 64.4), ("G", 7.6, 14.4, 268.4), ("G", 7.6, 14.4, 251.6), ("A", -4.4, 16.4, 84.4), ("G", 132.4, 6.8, 320.4)):
        plan["dressing"].append([region, "keep_bartizan", [x, y, z], round(x * 7 % 360), 1])
    for region, x, y, z, turn in (("A", -4.0, 16.0, 62.0, -90), ("A", -4.0, 16.0, 66.0, -90), ("A", -4.0, 16.0, 70.0, -90), ("G", 132.0, 6.4, 282.0, 90), ("G", 132.0, 6.4, 286.0, 90), ("G", 132.0, 6.4, 290.0, 90)):
        plan["dressing"].append([region, "keep_hoarding", [x, y, z], turn, 1])

    plan["traps"] = [
        # The last corridor, forty metres that had nothing: two pendulums, then the stone that looses the bolts.
        ["H", "blade", [186.0, 0.0, 274.0], 90, 0.0],
        ["H", "blade", [177.5, 0.0, 274.0], 90, 0.45],
        ["H", "bolts", [168.0, 0.0, 274.0], 90, 19.4],
        # The loop of the drain, and the chest at the end of its cells.
        ["E", "spikes", [182.0, 3.2, 187.0], 0, 0.0],
        ["E", "spikes", [182.0, 3.2, 195.0], 0, 0.6],
        ["E", "bolts", [154.0, 3.2, 168.0], 0, 15.3],
    ]
    mason.clear(148.6, 0.0, 274.0, 1.2, 1.4)
    for x in (186.0, 177.5):
        mason.clear(x, 0.0, 274.0, 1.0, 2.0)
    mason.clear(168.0, 0.0, 274.0, 1.0, 1.0)
    read, look = "Read the stone", "Look closer"
    plan["words"] = [
        ["A", [-4.6, 12.8, 20.6], "Thirteen swords, thirteen helms.\nThey laid them down so he would open.", 2.6, look],
        ["A", [2.6, 12.8, 16.0], "Barred from this side.\nNobody ever lifted the beam.", 2.6, look],
        ["B", [100.9, 25.6, 48.2], "THE FIRST OF THE FOURTEEN\nThe face was struck off by the hand that carved it.", 2.8, read],
        ["D", [214.4, 3.2, 260.8], "Thirteen were opened from inside.\nThis one was never used.\nThree watch-fires were promised to whoever lies here.", 2.4, read],
        ["G", [58.4, 9.6, 264.2], "Fourteen places. Thirteen cups still full.", 2.2, look],
        ["H", [153.6, 0.0, 278.0], "Thirteen are split down the middle.\nThe last was never raised.", 2.6, look],
    ]
