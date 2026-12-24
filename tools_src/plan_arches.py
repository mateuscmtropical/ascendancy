"""Route of the Long Arches: the line from Glasshaven over the gorge and through the cut to the drop tower, the low line to
Eastwater and the broken branch to the middle post, over the ground measured by survey_arches.gd. Writes every pier and
what each bay is; world/long_arches.gd reads it. Numbers are Claude's, the owner chose none.

    python tools_src/plan_arches.py <survey.raw> [picture.png]"""

import heapq
import json
import math
import random
import sys
from pathlib import Path

import numpy as np

WEST, NORTH, COLUMNS, ROWS, CELL = 1500, -4000, 341, 891, 20
BAY = 11.0
CHANNEL = 32.62  # Glasshaven's gate + 19.5
SHAPE = Path(__file__).resolve().parent.parent / "world" / "floors" / "floor1_arches.json"
CITY = [(3713.7, -3246.7), (3840, -3060), (3853, -2900), (3893, -2700), (3900, -2500), (3901.2, -2380)]
CUT = [(3899, -2320), (3890, -2250), (3885, -2205), (3884, -2160), (3886, -2130), (3894, -2080), (3903, -2020), (3908, -1970)]
JUNCTION, DROP_TOWER = (3490, -1120), (2700, 1500)
TANK, MIDDLE_POST = (3112, 2290), (1985, -1772)
TOP_END, LOW_START, LOW_END, BRANCH = 31.0, 13.0, 5.5, 32.0
# The dry branch behind the bandits' fort: from the slope at (x, z) north over the ditch, torn off above the palisade.
FORT, FORT_LEVEL, FORT_BAYS = (4252.5, 880.5), 5.9, "wwwgaP-gax"
STEPS = [(row, column) for row in range(-3, 4) for column in range(-3, 4) if math.gcd(row, column) == 1]
MOST_TURN = 4.5  # degrees from one bay to the next: more shows a wedge in the parapet


class Ground:
    """The survey, read between its points."""

    def __init__(self, path: str) -> None:
        self.cells = np.fromfile(path, dtype=np.float32).reshape(ROWS, COLUMNS, 3)

    def at(self, x: float, z: float, field: int = 0) -> float:
        column, row = (x - WEST) / 10.0, (z - NORTH) / 10.0
        left, top = int(column), int(row)
        right, down = column - left, row - top
        four = self.cells[top : top + 2, left : left + 2, field]

        return float((four[0, 0] * (1 - right) + four[0, 1] * right) * (1 - down) + (four[1, 0] * (1 - right) + four[1, 1] * right) * down)

    def height(self, x: float, z: float) -> float:
        return self.at(x, z)

    def road(self, x: float, z: float) -> float:
        """Metres to the edge of the nearest road, negative on it."""
        return self.at(x, z, 2)


def route(survey: np.ndarray, start: tuple, end: tuple, level, least: float) -> list:
    """Cheapest path: cheap where the ground lies `least` to 24 m under the channel, dear on roads, water and hills."""
    first, last = (((round(spot[1]) - NORTH) // CELL, (round(spot[0]) - WEST) // CELL) for spot in (start, end))
    costs, before, queue, known = {first: 0.0}, {}, [(0.0, first)], {}

    def price(cell: tuple) -> float:
        if cell not in known:
            ground, water, edge = survey[cell]
            under = level(NORTH + cell[0] * CELL) - ground
            known[cell] = 1.0 + 0.6 * min(max(least - under, 0.0), 25.0) + 6.0 * (under < 1.5) + 0.15 * max(under - 24.0, 0.0) + 2.0 * (water > ground) + 3.0 * (edge < 14.0) + 12.0 * (edge < 5.0)

        return known[cell]

    while queue:
        cost, cell = heapq.heappop(queue)

        if cell == last:
            break

        if cost > costs[cell]:
            continue

        for step in STEPS:
            after = (cell[0] + step[0], cell[1] + step[1])

            if not (0 <= after[0] < survey.shape[0] and 0 <= after[1] < survey.shape[1]):
                continue

            total = cost + math.hypot(*step) * (price(cell) + price(after)) / 2

            if total < costs.get(after, math.inf):
                costs[after], before[after] = total, cell
                heapq.heappush(queue, (total, after))

    path = [last]

    while path[-1] != first:
        path.append(before[path[-1]])

    return [start, *((WEST + column * CELL, NORTH + row * CELL) for row, column in path[-2:0:-1]), end]


def even(points: list, apart: float) -> np.ndarray:
    """The same line with a point every `apart` metres."""
    points = np.array(points, dtype=float)
    along = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))])
    spots = np.arange(0.0, along[-1] + 0.01, apart)

    return np.stack([np.interp(spots, along, points[:, axis]) for axis in (0, 1)], 1)


def smooth(points: list, reach: float) -> np.ndarray:
    """Round the corners, both ends held (the line is mirrored through them)."""
    line = even(points, 5.0)
    count = int(reach * 3 / 5.0)
    weights = np.exp(-0.5 * (np.arange(-count, count + 1) * 5.0 / reach) ** 2)
    padded = np.concatenate([2 * line[0] - line[count:0:-1], line, 2 * line[-1] - line[-2 : -count - 2 : -1]])

    return np.stack([np.convolve(padded[:, axis], weights / weights.sum(), "valid") for axis in (0, 1)], 1)


def piers_on(line: np.ndarray, start: float = 0.0) -> np.ndarray:
    """A pier every BAY metres, measured straight from one to the next."""
    fine = even(line, 0.05)
    found, index = [fine[round(start / 0.05)]], round(start / 0.05)

    while True:
        ahead = np.linalg.norm(fine[index : index + 400] - found[-1], axis=1)
        reached = np.nonzero(ahead >= BAY)[0]

        if len(reached) == 0:
            return np.array(found)

        index += int(reached[0])
        found.append(fine[index])


def turns(piers: np.ndarray) -> np.ndarray:
    ways = np.diff(piers, axis=0)
    angles = np.degrees(np.unwrap(np.arctan2(ways[:, 1], ways[:, 0])))

    return np.abs(np.diff(angles))


def lines_over(ground: Ground) -> dict:
    """Name -> (its piers, the level of the channel at a z)."""
    survey = ground.cells[::2, ::2]
    top = lambda z: CHANNEL + (TOP_END - CHANNEL) * min(max((z - CUT[-1][1]) / 3400, 0), 1)
    low = lambda z: LOW_START + (LOW_END - LOW_START) * min(max((z - DROP_TOWER[1]) / 750, 0), 1)
    side = lambda z: BRANCH
    spare = lambda z: top(z) - 0.3  # the route is sought with a little air under the channel
    points = [*CITY, *CUT]
    first = len(piers_on(smooth(points, 30.0)))
    south = points + route(survey, CUT[-1], JUNCTION, spare, 4.0)[1:-1] + route(survey, JUNCTION, DROP_TOWER, spare, 4.0)
    upper = piers_on(np.concatenate([smooth(points, 30.0)[:-25], smooth(south, 50.0)[len(smooth(points, 30.0)) - 25 :]]))
    joint = int(np.argmin(np.linalg.norm(upper - np.array(JUNCTION), axis=1)))
    print("the cut ends at pier", first, "junction at pier", joint)

    return {
        "upper": (upper, top),
        "low": (piers_on(smooth(route(survey, tuple(upper[-1]), TANK, low, 3.0), 40.0)), low),
        "branch": (piers_on(smooth(route(survey, tuple(upper[joint]), MIDDLE_POST, side, 5.0), 45.0)), side),
    }


# What a bay is, one letter each; "-" is the rest of a unit of more than one:
#   a arch   g overgrown arch   w low wall   d trench in the rock   x nothing (buried or gone)   W wide arch over a road (2)
#   P torn ends and a rope bridge (2)   S torn ends to leap between (1)   F both sides fallen as ramps (4)
#   c runs into the tower at its end   C leaves the tower at its start
CUT_Z = (-2380.0, -1970.0)
LOW, BURIED = 4.7, 0.25  # metres under the channel
APART = {"upper": (17, 15), "low": 12, "branch": 7}
CYCLE = {"upper": "PSFPSSPF", "low": "SFPS", "branch": "SPSFSPSS"}
WIDE = {"W": 2, "P": 2, "S": 1, "F": 4}


def fits(kind: str, under: np.ndarray, index: int) -> bool:
    ends = under[index : index + WIDE[kind] + 1]

    if kind == "F":  # a slab of 16 m reaches the ground at a slope one walks up
        return bool(LOW < ends[0] < 9.6 and LOW < ends[-1] < 9.6 and 3.6 < ends[2] < 10.0)

    return bool(ends.min() > 6.5)


def bays_of(name: str, under: np.ndarray, piers: np.ndarray, road: np.ndarray, towers: dict) -> str:
    count = len(piers) - 1
    bays = [""] * count
    chance = random.Random(name)

    for index in range(count):
        low, high = sorted((under[index], under[index + 1]))
        middle = (piers[index][1] + piers[index + 1][1]) * 0.5
        green = 0.12 + (0.6 * index / count if name == "upper" else 0.5)
        bays[index] = "d" if name == "upper" and CUT_Z[0] < middle < CUT_Z[1] else "x" if low < BURIED else "w" if low < LOW else "g" if chance.random() < green else "a"

    for index in np.nonzero(road < 2.6)[0]:  # a pier on a road
        if under[index] > LOW and not any(bays[spot] in "W-" for spot in (index - 1, index)):
            bays[index - 1 : index + 1] = "W-"
        elif under[index] <= LOW:
            bays[max(index - 1, 0) : index + 1] = "x" * (index + 1 - max(index - 1, 0))

    for place, index in towers.items():
        if place == name:
            if index < count:
                bays[index] = "C"

            if index > 0:
                bays[index - 1] = "c"

    for index in range(count):  # a long low wall lost some of its length to whoever needed stone
        if set(bays[max(index - 6, 0) : index + 9]) == {"w"} and index % 13 < 2 and "x" not in bays[max(index - 9, 0) : index - 1]:
            bays[index] = "x"

    turn, last, fallen = 0, 0 if name != "upper" else 126, -40

    for index in range(4, count - 4):
        apart = APART[name] if name != "upper" else APART[name][index > towers["upper"]]
        kind = CYCLE[name][turn % len(CYCLE[name])]
        kind = "F" if fits("F", under, index) and index - fallen > 40 else "P" if kind == "F" else kind

        if index - last >= apart and set(bays[index - 2 : index + WIDE[kind] + 2]) <= {"a", "g"} and fits(kind, under, index):
            bays[index : index + WIDE[kind]] = kind + "-" * (WIDE[kind] - 1)
            turn, last = turn + 1, index + WIDE[kind]
            fallen = index if kind == "F" else fallen

    return "".join(bays)


def stairs_of(bays: str, under: np.ndarray, towers: list) -> list:
    """Piers with a timber stair: before each leap (or the nearest that can hold one), by each road and tower."""
    can = [5.0 < under[index] < 27.0 and index > 0 and set(bays[index - 1 : index + 1]) <= set("ag") for index in range(len(bays))]
    wanted = [index - 2 for index, bay in enumerate(bays) if bay == "S"] + [index + 3 for index, bay in enumerate(bays) if bay == "W"] + [index - 3 if index > 3 else index + 3 for index in towers]
    found = []

    for index in sorted(wanted):
        near = [spot for spot in sorted(range(max(index - 14, 1), min(index + 12, len(bays))), key=lambda spot: abs(spot - index)) if can[spot]]

        if near and all(abs(near[0] - other) > 14 for other in found):
            found.append(near[0])

    return found


def fort_line() -> dict:
    """Straight and level, so that it needs no survey."""
    piers = [[FORT[0], round(FORT[1] - BAY * index, 2), FORT_LEVEL] for index in range(len(FORT_BAYS) + 1)]

    return {"name": "fort", "piers": piers, "bays": FORT_BAYS, "stairs": []}


def main() -> None:
    ground = Ground(sys.argv[1])
    lines = lines_over(ground)
    joint = int(np.argmin(np.linalg.norm(lines["upper"][0] - lines["branch"][0][0], axis=1)))
    ends = {"upper": len(lines["upper"][0]) - 1, "low": 0, "branch": 0}
    written = []

    for name, (piers, level) in lines.items():
        levels = np.array([level(z) for _x, z in piers])
        under = levels - np.array([ground.height(x, z) for x, z in piers])
        road = np.array([ground.road(x, z) for x, z in piers])
        towers = {"upper": joint} if name == "upper" else {name: 0}
        bays = bays_of(name, under, piers, road, towers)

        if name == "upper":
            bays = bays[:-1] + "c"

        stairs = stairs_of(bays, under, [joint, ends["upper"]] if name == "upper" else [0])
        written.append({"name": name, "piers": [[round(float(x), 2), round(float(z), 2), round(float(high), 2)] for (x, z), high in zip(piers, levels)], "bays": bays, "stairs": stairs})
        print(f"{name}: {len(piers)} piers, under {under.min():.1f}..{under.max():.1f}, turn {turns(piers).max():.1f}, stairs {stairs}")
        print("  ", bays)

    written.append(fort_line())
    note = "The Long Arches, traced by tools_src/plan_arches.py over tools_src/survey_arches.gd. piers: x, z, floor of the channel. bays: one letter each, explained in the planner."
    SHAPE.write_text(json.dumps({"note": note, "beacon": joint, "lines": written}, separators=(",", ":")).replace('{"name"', '\n{"name"') + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
