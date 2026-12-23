"""Route of the Long Arches: the line from Glasshaven over the gorge and through the cut to the drop tower, the low line to
Eastwater and the broken branch to the middle post, over the ground measured by survey_arches.gd. Writes every pier and
what each bay is; world/long_arches.gd reads it. Numbers are Claude's, the owner chose none.

    python tools_src/plan_arches.py <survey.raw> [picture.png]"""

import heapq
import json
import math
import sys
from pathlib import Path

import numpy as np

WEST, NORTH, COLUMNS, ROWS, CELL = 1500, -4000, 341, 891, 20
BAY = 11.0
CHANNEL = 32.32  # Glasshaven's gate + 19.5
SHAPE = Path(__file__).resolve().parent.parent / "world" / "floors" / "floor1_arches.json"
CITY = [(3713.7, -3246.7), (3840, -3060), (3853, -2900), (3893, -2700), (3900, -2500), (3901.2, -2380)]
CUT = [(3899, -2320), (3890, -2250), (3885, -2205), (3884, -2160), (3886, -2130), (3894, -2080), (3903, -2020), (3908, -1970)]
JUNCTION, DROP_TOWER = (3490, -1120), (2700, 1500)
TANK, MIDDLE_POST = (3112, 2290), (1985, -1772)
TOP_END, LOW_START, LOW_END, BRANCH = 31.0, 13.0, 5.5, 32.0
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
    points = [*CITY, *CUT]
    first = len(piers_on(smooth(points, 30.0)))
    south = points + route(survey, CUT[-1], JUNCTION, top, 4.0)[1:-1] + route(survey, JUNCTION, DROP_TOWER, top, 4.0)
    upper = piers_on(np.concatenate([smooth(points, 30.0)[:-25], smooth(south, 50.0)[len(smooth(points, 30.0)) - 25 :]]))
    joint = int(np.argmin(np.linalg.norm(upper - np.array(JUNCTION), axis=1)))
    print("the cut ends at pier", first, "junction at pier", joint)

    return {
        "upper": (upper, top),
        "low": (piers_on(smooth(route(survey, tuple(upper[-1]), TANK, low, 3.0), 40.0)), low),
        "branch": (piers_on(smooth(route(survey, tuple(upper[joint]), MIDDLE_POST, side, 5.0), 45.0)), side),
    }


def main() -> None:
    ground = Ground(sys.argv[1])

    for name, (piers, level) in lines_over(ground).items():
        under = np.array([level(z) - ground.height(x, z) for x, z in piers])
        road = np.array([ground.road(x, z) for x, z in piers])
        print(f"{name}: {len(piers)} piers, under {under.min():.1f}..{under.max():.1f}, turn {turns(piers).max():.1f}, on road {np.nonzero(road < 1.5)[0].tolist()}")
        print("  ", " ".join(f"{index * 4}:{int(x)},{int(z)}:{gap:.0f}{'R' if edge < 9 else ''}" for index, ((x, z), gap, edge) in enumerate(list(zip(piers, under, road))[::4])))


if __name__ == "__main__":
    main()
