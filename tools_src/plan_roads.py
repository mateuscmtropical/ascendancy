"""Traces the roads of a floor over its real terrain and writes world/floors/floorN_roads.json.

Reads what tools_src/road_survey.gd measured (height, mountains, woods and water every 20 m) and walks the
cheapest way between the places of the owner's plan: it goes around mountains, lakes and closed woods, avoids
steep ground and crosses rivers as seldom as it can. Walking on a road already laid is cheaper, and only the new
stretches are laid, so the result is a net and not a star. The barrow road comes first: it is the loop of the walking hill (Old Barrow).

Usage: python tools_src/plan_roads.py <survey without extension> [floor number]
Then:  godot --headless --path . -s tools_src/bake_trails.gd
"""

import heapq
import json
import math
import sys
from array import array
from pathlib import Path

PROJECT_DIR = Path(__file__).resolve().parent.parent
HALF_BY_KIND = {"barrow": 8.0, "road": 3.2, "path": 1.9}
SLOPE_WEIGHT = {"barrow": 90.0, "road": 60.0, "path": 30.0}
WATER_COST = 14.0
MOUNTAIN_COST = 5.0
WOODS_COST = 0.8
BUILT_COST = 12.0
BLOCKED = 1e6
LAID_SHARE = 0.55
SHORTEST_STRETCH = 5
STEPS = [(x, y) for x in range(-2, 3) for y in range(-2, 3) if (x or y) and math.gcd(x, y) == 1]
POINT_EVERY = 45.0

# The stops of the barrow road, where she lies down to be climbed: name, x, z.
HALTS = [("Home Halt", -40, 172), ("Eastwater Halt", 2790, 2400), ("Lakeside Halt", 190, 3225), ("Westfold Halt", -2330, 1640)]
# The loop with the points that open its turns: she is 34 m long and does not turn on the spot.
LOOP = [(90, 205), (260, 175), (2540, 2250), (2790, 2400), (2640, 2590), (330, 3040), (190, 3225), (-40, 3225), (-2230, 1780), (-2330, 1640), (-2230, 1500)]
# (name, kind, from, to): `to` None = the nearest road already laid.
ROADS = [
    ("West Avenue", "road", (-314, -53), None),
    ("East Avenue", "road", (314, -67), None),
    ("Farm Lane", "path", (380, 17), None),
    ("Westfold Lane", "road", (-2390, 1628), None),
    ("Eastwater Lane", "road", (3050, 2378), None),
    ("North Road", "road", (1796, -1785), None),
    ("Garrison Road", "road", (1920, -4064), (1796, -1785)),
    ("Crown Road", "road", (3296, -3650), (1920, -4064)),
    ("Skyline Road", "road", (-3581, -4000), (1920, -4064)),
    ("Marches Road", "road", (-3810, -3771), (-2618, 1646)),
    ("Watch Road", "road", (3650, -3296), (4214, -1840)),
    ("Ravine Road", "road", (4214, -1840), (3278, 2396)),
    ("Key Road", "road", (4080, 4350), (3278, 2396)),
    ("Oathbreaker's Road", "road", (-4004, 4112), (-2618, 1646)),
    ("Fort Track", "path", (4110, 700), None),
    ("Camp Track 1", "path", (-3892, -2260), None),
    ("Camp Track 2", "path", (240, -1212), None),
    ("Camp Track 3", "path", (-4292, 140), None),
    ("Camp Track 4", "path", (1732, 480), None),
    ("Camp Track 5", "path", (-4082, 3140), None),
    ("Mire Track", "path", (-4000, -1220), None),
    ("North Track", "path", (-1700, -4020), None),
    ("South Track", "path", (110, 1240), None),
    ("Woods Track", "path", (-1070, 2730), None),
    ("Quarry Track", "path", (4200, -380), None),
]


class Survey:
    def __init__(self, stem: str) -> None:
        self.facts = json.loads(Path(stem + ".json").read_text())
        self.side, self.step, self.half = self.facts["side"], self.facts["step"], self.facts["half"]
        cells = array("f")
        cells.frombytes(Path(stem + ".bin").read_bytes())
        self.height, self.mountain, self.woods, self.water = (cells[part::4] for part in range(4))
        self.extra = [self.toll(index) for index in range(self.side * self.side)]

    def cell(self, x: float, z: float) -> tuple:
        return round((x + self.half) / self.step), round((z + self.half) / self.step)

    def spot(self, cell: tuple) -> tuple:
        return cell[0] * self.step - self.half, cell[1] * self.step - self.half

    def toll(self, index: int) -> float:
        x, z = self.spot((index % self.side, index // self.side))
        cost = 1.0 + MOUNTAIN_COST * self.mountain[index] + WOODS_COST * self.woods[index] + WATER_COST * self.water[index]
        lake = math.hypot(x - 170, z - 4090) < 800

        for place in self.facts["places"]:
            away = max(abs(x - place["x"]), abs(z - place["z"]))
            cost += BUILT_COST * (away < place["core"] + 25.0)

        # The home town, its farms and the ruins field.
        cost += 200.0 * (-135 < x < 250 and -125 < z < 120)

        return BLOCKED if lake else cost

    def cheapest(self, start: tuple, goals: set, kind: str, laid: set = frozenset()) -> list:
        """Dijkstra from a cell to the first of the goal cells."""
        side, height, extra, weight = self.side, self.height, self.extra, SLOPE_WEIGHT[kind]
        best, came, queue = {start: 0.0}, {}, [(0.0, start)]

        while queue:
            spent, here = heapq.heappop(queue)

            if here in goals:
                way = [here]
                while way[-1] in came:
                    way.append(came[way[-1]])
                return way[::-1]

            if spent > best[here]:
                continue

            here_index = here[1] * side + here[0]

            for step_x, step_y in STEPS:
                x, y = here[0] + step_x, here[1] + step_y

                if not (0 <= x < side and 0 <= y < side):
                    continue

                index = y * side + x
                length = math.hypot(step_x, step_y) * self.step
                slope = abs(height[index] - height[here_index]) / length
                share = LAID_SHARE if (x, y) in laid else 1.0
                total = spent + share * length * (0.5 * (extra[index] + extra[here_index]) + weight * slope * slope)

                if total < best.get((x, y), math.inf):
                    best[(x, y)], came[(x, y)] = total, here
                    heapq.heappush(queue, (total, (x, y)))

        raise RuntimeError(f"no way from {start}")


def smoothed(points: list, every: float, passes: int) -> list:
    """Points every `every` metres of the averaged line, the ends where they were."""
    for _ in range(passes):
        points = points[:1] + [tuple((points[index - 1][axis] + 2.0 * points[index][axis] + points[index + 1][axis]) / 4.0 for axis in (0, 1)) for index in range(1, len(points) - 1)] + points[-1:]

    kept = [points[0]]

    for point in points[1:-1]:
        if math.dist(point, kept[-1]) >= every and math.dist(point, points[-1]) > every * 0.5:
            kept.append(point)

    kept.append(points[-1])

    for _ in range(3 if every > POINT_EVERY else 2):
        kept = kept[:1] + [
            tuple(first[axis] * near + second[axis] * (1.0 - near) for axis in (0, 1)) for first, second in zip(kept, kept[1:]) for near in (0.75, 0.25)
        ] + kept[-1:]

    return kept


def stretches(way: list, laid: set) -> list:
    """The parts of the way off the roads already laid, each with the laid cell where it leaves or joins one."""
    found, run = [], []

    for index, cell in enumerate(way):
        if cell not in laid:
            run = run or way[max(index - 1, 0):index]
            run.append(cell)
            continue

        if run:
            found.append(run + [cell])
            run = []

    return [run for run in found + [run] if len(run) >= SHORTEST_STRETCH]


def halt_on(points: list, name: str, x: float, z: float) -> dict:
    """The point of the barrow road nearest to the wished one."""
    near = min((tuple(low + (high - low) * share / 10.0 for low, high in zip(first, second)) for first, second in zip(points, points[1:]) for share in range(10)), key=lambda point: math.dist(point, (x, z)))

    return {"name": name, "x": round(near[0], 1), "z": round(near[1], 1)}


def length_of(points: list) -> float:
    return sum(math.dist(first, second) for first, second in zip(points, points[1:]))


def main() -> None:
    survey = Survey(sys.argv[1])
    number = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    roads, laid = [], set()

    def lay(name: str, kind: str, ways: list, start: tuple = None, end: tuple = None) -> None:
        points = [survey.spot(cell) for cell in ways]
        points[0] = start or points[0]

        if end:
            points[-1] = end

        # Onto the middle of the road it meets, not onto its grid cell.
        for tip, given in ((0, start), (-1, end)):
            if not given and roads:
                points[tip] = min((point for road in roads for point in road["points"]), key=lambda point: math.dist(point, points[tip]))

        points = smoothed(points, *((80.0, 14) if kind == "barrow" else (POINT_EVERY, 4)))
        roads.append({"name": name, "kind": kind, "points": [[round(x, 1), round(z, 1)] for x, z in points]})

        for first, second in zip(points, points[1:]):
            laid.update(survey.cell(*(low + (high - low) * share / 6.0 for low, high in zip(first, second))) for share in range(7))

        print(f"{name:22s} {kind:7s} {length_of(points):7.0f} m")

    loop = []

    for here, there in zip(LOOP, LOOP[1:] + LOOP[:1]):
        loop += survey.cheapest(survey.cell(*here), {survey.cell(*there)}, "barrow")[:-1]

    # The loop closes on itself in a straight, far from every halt.
    loop = loop[len(loop) // 7:] + loop[: len(loop) // 7 + 1]
    lay("Barrow Road", "barrow", loop, end=survey.spot(loop[-1]))
    roads[0]["points"][-1] = roads[0]["points"][0]

    for name, kind, start, goal in ROADS:
        way = survey.cheapest(survey.cell(*start), {survey.cell(*goal)} if goal else set(laid), kind, laid)
        runs = stretches(way, set(laid))

        for index, run in enumerate(runs):
            lay(name, kind, run, start if run[0] == way[0] and index == 0 else None, goal if goal and run[-1] == way[-1] and index == len(runs) - 1 else None)

    print(f"{'total':30s} {sum(length_of(road['points']) for road in roads):7.0f} m")
    plan = {
        "note": "Roads between the places of the floor, traced by tools_src/plan_roads.py; edit the points by hand if needed, then run tools_src/bake_trails.gd.",
        "seed": 20261128,
        "half_by_kind": HALF_BY_KIND,
        "halts": [halt_on(roads[0]["points"], *halt) for halt in HALTS],
        "roads": roads,
    }
    text = json.dumps(plan, indent=1)
    path = PROJECT_DIR / "world" / "floors" / f"floor{number}_roads.json"
    # One road per line keeps the diff readable.
    head = json.dumps({key: value for key, value in plan.items() if key != "roads"}, indent=2)[:-2]
    lines = ",\n".join("    " + json.dumps(road) for road in roads)
    path.write_text(f'{head},\n  "roads": [\n{lines}\n  ]\n}}\n', encoding="utf-8", newline="\n")
    assert json.loads(path.read_text(encoding="utf-8")) == json.loads(text)


if __name__ == "__main__":
    main()
