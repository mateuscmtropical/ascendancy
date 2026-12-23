"""WIP. Route of the Long Arches beyond the spring: the line from the south mouth to Eastwater and the broken branch to the
middle post, over the ground measured by survey_arches.gd. Cheap where the ground lies 3 to 24 m under the channel; dear
on roads, water and hills. Numbers are Claude's, the owner chose none.

    python tools_src/plan_arches.py <survey.raw> <routes.json>"""

import heapq
import json
import math
import sys

import numpy as np

WEST, NORTH, COLUMNS, ROWS, CELL = 1500, -4000, 341, 891, 20
SOUTH_MOUTH, DROP_TOWER, EASTWATER = (4000, -1940), (2700, 1500), (3120, 2280)
JUNCTION, MIDDLE_POST = (3500, -1120), (1940, -1780)
STEPS = [(row, column) for row in range(-3, 4) for column in range(-3, 4) if math.gcd(row, column) == 1]


def route(survey: np.ndarray, start: tuple, end: tuple, level, least: float) -> list:
    """Cheapest path; level(x, z) is the floor of the channel. Returns [x, z, channel, ground]."""
    first, last = (((spot[1] - NORTH) // CELL, (spot[0] - WEST) // CELL) for spot in (start, end))
    costs, before, queue, known = {first: 0.0}, {}, [(0.0, first)], {}

    def price(cell: tuple) -> float:
        if cell not in known:
            ground, water, edge = survey[cell]
            under = level(WEST + cell[1] * CELL, NORTH + cell[0] * CELL) - ground
            known[cell] = 1.0 + 0.6 * min(max(least - under, 0.0), 25.0) + 0.15 * max(under - 24.0, 0.0) + (water > ground) + 1.2 * (edge < 5.0)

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

    spots = [(WEST + column * CELL, NORTH + row * CELL, survey[row, column, 0]) for row, column in path[::-1]]

    return [[x, z, round(float(level(x, z)), 1), round(float(ground), 1)] for x, z, ground in spots]


def upper(_x: float, z: float) -> float:
    return 36.0 - 3.0 * np.clip((z - SOUTH_MOUTH[1]) / 3000.0, 0.0, 1.0)


def lower(_x: float, z: float) -> float:
    return 15.0 - 10.0 * np.clip((z - DROP_TOWER[1]) / 780.0, 0.0, 1.0)


def main() -> None:
    survey = np.fromfile(sys.argv[1], dtype=np.float32).reshape(ROWS, COLUMNS, 3)[::2, ::2]
    routes = {
        "upper": route(survey, SOUTH_MOUTH, DROP_TOWER, upper, 3.0),
        "lower": route(survey, DROP_TOWER, EASTWATER, lower, 3.0),
        "branch": route(survey, JUNCTION, MIDDLE_POST, lambda _x, _z: 33.0, 5.0),
    }

    for name, spots in routes.items():
        length = sum(math.dist(one[:2], two[:2]) for one, two in zip(spots, spots[1:]))
        under = [spot[2] - spot[3] for spot in spots]
        print(f"{name}: {length:.0f} m, channel over ground {min(under):.0f} to {max(under):.0f} m, buried points {sum(gap < 0 for gap in under)} of {len(under)}")

    with open(sys.argv[2], "w", encoding="utf-8", newline="\n") as file:
        json.dump(routes, file)
        file.write("\n")


if __name__ == "__main__":
    main()
