"""Shapes of the hand-finished props (prop_forge.py): clay modelled with signed distances, tubes, turned pieces, boards, straps
and tufts of fur. Every maker returns a Shape in metres, Blender axes (Z up, front toward -Y)."""

import math
from dataclasses import dataclass, field

import numpy
from mathutils import Matrix, Vector


@dataclass
class Shape:
    """points and faces; local: where the paint reads its pattern (None: the points themselves); uvs: {(face, corner): (u, v)}
    in metres (None: unfolded by angle); marks: numbers per point the paint can read; smooth: edges sharper than this stay hard."""

    points: list
    faces: list
    local: list = None
    uvs: dict = None
    marks: dict = field(default_factory=dict)
    smooth: float = 60.0

    def moved(self, place: Matrix) -> "Shape":
        """The same piece somewhere else; the pattern stays glued to it."""
        return Shape([place @ Vector(point) for point in self.points], self.faces, self.local or [tuple(point) for point in self.points], self.uvs, self.marks, self.smooth)


# ---------- clay ----------

class Clay:
    """A block of clay: signed distances in metres on a grid, joined and cut softly, then turned into a mesh."""

    def __init__(self, low: tuple, high: tuple, cell: float, seed: int = 1) -> None:
        self.low, self.cell, self.seed = numpy.array(low, dtype=numpy.float32), cell, seed
        axes = [numpy.arange(start, end + cell, cell, dtype=numpy.float32) for start, end in zip(low, high)]
        self.x, self.y, self.z = numpy.meshgrid(*axes, indexing="ij")
        self.field = numpy.full(self.x.shape, 1.0, dtype=numpy.float32)

    def around(self, center: tuple, turn: Matrix = None) -> tuple:
        """Coordinates seen from `center`, turned the other way round."""
        x, y, z = self.x - center[0], self.y - center[1], self.z - center[2]

        if turn is None:
            return x, y, z

        rows = turn.to_3x3().transposed()

        return tuple(row[0] * x + row[1] * y + row[2] * z for row in rows)

    def ball(self, center: tuple, radii, turn: Matrix = None):
        """Ellipsoid; a single number is a sphere."""
        radii = (radii, radii, radii) if isinstance(radii, (int, float)) else radii
        x, y, z = self.around(center, turn)
        scaled = numpy.sqrt((x / radii[0]) ** 2 + (y / radii[1]) ** 2 + (z / radii[2]) ** 2)
        slope = numpy.sqrt((x / radii[0] ** 2) ** 2 + (y / radii[1] ** 2) ** 2 + (z / radii[2] ** 2) ** 2)

        return scaled * (scaled - 1.0) / numpy.maximum(slope, 1e-6)

    def bar(self, start: tuple, end: tuple, first: float, last: float = None):
        """Round bar from start to end, from radius `first` to `last`."""
        last = first if last is None else last
        start, end = Vector(start), Vector(end)
        along = end - start
        x, y, z = self.around(start)
        share = numpy.clip((x * along.x + y * along.y + z * along.z) / along.length_squared, 0.0, 1.0)

        return numpy.sqrt((x - share * along.x) ** 2 + (y - share * along.y) ** 2 + (z - share * along.z) ** 2) - (first + (last - first) * share)

    def path(self, points: list, radii: list, soft: float = 0.0):
        """Bars joined along a line of points."""
        result = None

        for start, end, first, last in zip(points, points[1:], radii, radii[1:]):
            part = self.bar(start, end, first, last)
            result = part if result is None else soft_low(result, part, soft)

        return result

    def box(self, center: tuple, half: tuple, corner: float = 0.0, turn: Matrix = None):
        gaps = [numpy.abs(axis) - (size - corner) for axis, size in zip(self.around(center, turn), half)]
        outside = numpy.sqrt(sum(numpy.maximum(gap, 0.0) ** 2 for gap in gaps))

        return outside + numpy.minimum(numpy.maximum(numpy.maximum(gaps[0], gaps[1]), gaps[2]), 0.0) - corner

    def side(self, point: tuple, normal: tuple):
        """Distance beyond a flat cut; keep() leaves what is behind it."""
        normal = Vector(normal).normalized()

        return (self.x - point[0]) * normal.x + (self.y - point[1]) * normal.y + (self.z - point[2]) * normal.z

    def noise(self, scale: float, octaves: int = 3, stretch: tuple = (1.0, 1.0, 1.0), seed: int = 0):
        """Soft noise from -1 to 1; `scale` lumps per metre."""
        total, weight = numpy.zeros_like(self.x), 0.0

        for octave in range(octaves):
            generator = numpy.random.default_rng((self.seed, seed, octave))
            total += lattice_noise([axis * scale * 2 ** octave * pull for axis, pull in zip((self.x, self.y, self.z), stretch)], generator) * 0.5 ** octave
            weight += 0.5 ** octave

        return total / weight

    def join(self, distance, soft: float = 0.0) -> "Clay":
        self.field = soft_low(self.field, distance, soft)

        return self

    def cut(self, distance, soft: float = 0.0) -> "Clay":
        self.field = -soft_low(-self.field, distance, soft)

        return self

    def keep(self, distance, soft: float = 0.0) -> "Clay":
        self.field = -soft_low(-self.field, -distance, soft)

        return self

    def swell(self, amount) -> "Clay":
        """Grow (or, below zero, press in) by `amount` metres."""
        self.field = self.field - amount

        return self

    def shape(self, marks: dict = None, smooth: float = 180.0) -> Shape:
        """The surface as quads. marks: {name: grid of numbers} read off where each point lies."""
        import openvdb

        grid = openvdb.FloatGrid(background=self.cell * 4.0)
        grid.copyFromArray(numpy.clip(self.field, -self.cell * 4.0, self.cell * 4.0))
        points, triangles, quads = grid.convertToPolygons(isovalue=0.0, adaptivity=0.0)
        spots = numpy.clip(numpy.rint(points).astype(int), 0, numpy.array(self.field.shape) - 1)
        found = {name: values[spots[:, 0], spots[:, 1], spots[:, 2]].tolist() for name, values in (marks or {}).items()}
        faces = [face[::-1] for face in quads.tolist() + triangles.tolist()]

        return Shape((points * self.cell + self.low).tolist(), faces, marks=found, smooth=smooth)


def soft_low(first, second, soft: float):
    """The lower of two distances, melted together within `soft` metres."""
    if soft <= 0.0:
        return numpy.minimum(first, second)

    near = numpy.maximum(soft - numpy.abs(first - second), 0.0) / soft

    return numpy.minimum(first, second) - near ** 3 * soft / 6.0


def lattice_noise(axes: list, generator) -> numpy.ndarray:
    lows = [int(numpy.floor(axis.min())) for axis in axes]
    counts = [int(numpy.floor(axis.max())) - low + 2 for axis, low in zip(axes, lows)]
    values = generator.uniform(-1.0, 1.0, counts).astype(numpy.float32)
    whole = [numpy.floor(axis).astype(numpy.int32) - low for axis, low in zip(axes, lows)]
    shares = [axis - low - cell for axis, low, cell in zip(axes, lows, whole)]
    shares = [share * share * (3.0 - 2.0 * share) for share in shares]
    result = numpy.zeros_like(axes[0])

    for corner in range(8):
        steps = [corner >> index & 1 for index in range(3)]
        weight = numpy.ones_like(result)

        for step, share in zip(steps, shares):
            weight = weight * (share if step else 1.0 - share)

        result += weight * values[tuple(cell + step for cell, step in zip(whole, steps))]

    return result


# ---------- lines ----------

def curve(points: list, count: int, closed: bool = False) -> list:
    """`count` points on a smooth line through `points`, evenly along it."""
    points = [Vector(point) for point in points]
    last = len(points) if closed else len(points) - 1
    pick = lambda index: points[index % len(points)] if closed else points[min(max(index, 0), len(points) - 1)]  # noqa: E731
    fine = []

    for index in range(last):
        before, start, end, after = (pick(index + step) for step in (-1, 0, 1, 2))

        for step in range(24):
            t = step / 24.0
            fine.append(0.5 * (2.0 * start + (end - before) * t + (2.0 * before - 5.0 * start + 4.0 * end - after) * t * t + (3.0 * start - before - 3.0 * end + after) * t ** 3))

    fine.append(points[0].copy() if closed else points[-1])
    lengths = [0.0]

    for start, end in zip(fine, fine[1:]):
        lengths.append(lengths[-1] + (end - start).length)

    wanted = [lengths[-1] * index / (count if closed else count - 1) for index in range(count)]
    result, spot = [], 0

    for target in wanted:
        while spot < len(lengths) - 2 and lengths[spot + 1] < target:
            spot += 1

        span = max(lengths[spot + 1] - lengths[spot], 1e-9)
        result.append(fine[spot].lerp(fine[spot + 1], min(1.0, (target - lengths[spot]) / span)))

    return result


def frames(path: list, closed: bool = False, up: tuple = (0.0, 0.0, 1.0)) -> list:
    """(ahead, side, other) along a path, turning as little as possible."""
    path = [Vector(point) for point in path]
    count = len(path)
    aheads = []

    for index in range(count):
        after = path[(index + 1) % count] if closed else path[min(index + 1, count - 1)]
        before = path[index - 1] if closed else path[max(index - 1, 0)]
        aheads.append((after - before).normalized())

    guide = Vector(up)
    side = aheads[0].cross(guide)
    side = side.normalized() if side.length > 0.2 else aheads[0].cross(Vector((1.0, 0.13, 0.07))).normalized()
    result = []

    for ahead in aheads:
        side = (side - ahead * side.dot(ahead)).normalized()
        result.append((ahead, side, ahead.cross(side)))

    return result


# ---------- pieces ----------

def tube(path: list, radii, sides: int = 8, closed: bool = False, squash: tuple = (1.0, 1.0), turn: float = 0.0, smooth: float = 60.0, up: tuple = (0.0, 0.0, 1.0), pointed: bool = False) -> Shape:
    """Round tube along a path; radii: one number, a list or a function of the share 0..1 along it. squash: width and height of
    the section; pointed: the end closes in a point. The pattern runs along local X."""
    path = [Vector(point) for point in path]
    count = len(path)
    radius_at = radii if callable(radii) else (lambda share: radii) if isinstance(radii, (int, float)) else (lambda share: radii[round(share * (count - 1))])
    points, local, faces, uvs, travelled = [], [], [], {}, [0.0]

    for start, end in zip(path, path[1:]):
        travelled.append(travelled[-1] + (end - start).length)

    for index, (center, (_ahead, side, other)) in enumerate(zip(path, frames(path, closed, up))):
        radius = radius_at(index / (count - 1))
        radius = max(radius, 1e-5) if not (pointed and index == count - 1) else 1e-5

        for step in range(sides):
            angle = math.tau * step / sides + turn
            across, along = math.cos(angle) * radius * squash[0], math.sin(angle) * radius * squash[1]
            points.append(center + side * across + other * along)
            local.append((travelled[index], across, along))

    girth = math.tau * max(radius_at(share / 8.0) for share in range(9)) * (squash[0] + squash[1]) * 0.5
    length = travelled[-1] / (count - 1)

    for index in range(count if closed else count - 1):
        following = (index + 1) % count

        for step in range(sides):
            face, beside = len(faces), (step + 1) % sides
            faces.append([index * sides + step, index * sides + beside, following * sides + beside, following * sides + step])
            uvs.update({(face, 0): (index * length, step / sides * girth), (face, 1): (index * length, (step + 1) / sides * girth), (face, 2): ((index + 1) * length, (step + 1) / sides * girth), (face, 3): ((index + 1) * length, step / sides * girth)})

    if not closed:
        for ring, center in ((list(range(sides))[::-1], 0.0), ([(count - 1) * sides + step for step in range(sides)], girth)):
            radius = girth / math.tau
            uvs.update({(len(faces), corner): (-radius * 1.5 + radius * math.cos(math.tau * corner / sides), center + radius * math.sin(math.tau * corner / sides)) for corner in range(sides)})
            faces.append(ring)

    return Shape(points, faces, local, uvs, smooth=smooth)


def braid(path: list, radius: float, strands: int = 3, pitch: float = 0.03, sides: int = 6, closed: bool = False) -> list:
    """Twisted cord: one tube per strand winding around the path."""
    steps = frames(path, closed)
    path = [Vector(point) for point in path]
    lengths = [0.0]

    for start, end in zip(path, path[1:]):
        lengths.append(lengths[-1] + (end - start).length)

    turns = max(1, round(lengths[-1] / pitch)) if closed else lengths[-1] / pitch
    result = []

    for strand in range(strands):
        line = []

        for center, (_ahead, side, other), travelled in zip(path, steps, lengths):
            angle = math.tau * (strand / strands + turns * travelled / lengths[-1])
            line.append(center + (side * math.cos(angle) + other * math.sin(angle)) * radius * 0.5)

        result.append(tube(line, radius * 0.56, sides, closed))

    return result


def turned(profile: list, sides: int = 24, smooth: float = 40.0, squash: float = 1.0) -> Shape:
    """Turned on a lathe around Z: profile [(radius, z)] from the bottom up. The pattern runs around as on turned wood."""
    points, faces, uvs, travelled = [], [], {}, [0.0]
    girth = math.tau * max(radius for radius, _z in profile)

    for start, end in zip(profile, profile[1:]):
        travelled.append(travelled[-1] + math.dist(start, end))

    for radius, z in profile:
        points += [(radius * math.cos(math.tau * step / sides), radius * squash * math.sin(math.tau * step / sides), z) for step in range(sides)]

    for ring in range(len(profile) - 1):
        for step in range(sides):
            face, beside = len(faces), (step + 1) % sides
            faces.append([ring * sides + step, ring * sides + beside, (ring + 1) * sides + beside, (ring + 1) * sides + step])
            uvs.update({(face, corner): (travelled[ring + up] , (step + on) / sides * girth) for corner, (up, on) in enumerate(((0, 0), (0, 1), (1, 1), (1, 0)))})

    for ring, (radius, _z), place in ((list(range(sides))[::-1], profile[0], -1.0), ([(len(profile) - 1) * sides + step for step in range(sides)], profile[-1], 1.0)):
        if radius > 1e-4:
            uvs.update({(len(faces), corner): (place * (travelled[-1] + radius * 1.5) + radius * math.cos(math.tau * corner / sides), radius * math.sin(math.tau * corner / sides) + radius) for corner in range(sides)})
            faces.append(ring)

    return Shape(points, faces, None, uvs, smooth=smooth)


def slab(outline: list, thick: float, crown: float = 0.0) -> Shape:
    """A flat piece cut to an outline [(x, y)] and `thick` metres high; crown lifts its middle."""
    count = len(outline)
    center = Vector((sum(x for x, _y in outline) / count, sum(y for _x, y in outline) / count, 0.0))
    points = [(x, y, z) for z in (-thick / 2.0, thick / 2.0) for x, y in outline]
    points += [center - Vector((0.0, 0.0, thick / 2.0 + crown)), center + Vector((0.0, 0.0, thick / 2.0 + crown))]
    faces = [[step, (step + 1) % count, count + (step + 1) % count, count + step] for step in range(count)]
    faces += [[(step + 1) % count, step, 2 * count] for step in range(count)] + [[count + step, count + (step + 1) % count, 2 * count + 1] for step in range(count)]

    return Shape(points, faces, smooth=30.0)


def sheet(place, columns: int, rows: int, thick: float, smooth: float = 80.0) -> Shape:
    """Cloth or skin: place(u, v) gives the point for u, v in 0..1. Two faces and a rim, `thick` metres apart. The mark "face" is
    1 on the side the normal of place points to, 0 behind."""
    grid = [[Vector(place(column / columns, row / rows)) for column in range(columns + 1)] for row in range(rows + 1)]
    points, local, sides = [], [], []

    for face in (0.5, -0.5):
        for row in range(rows + 1):
            for column in range(columns + 1):
                across = grid[row][min(column + 1, columns)] - grid[row][max(column - 1, 0)]
                down = grid[min(row + 1, rows)][column] - grid[max(row - 1, 0)][column]
                normal = across.cross(down)
                normal = normal.normalized() if normal.length > 1e-12 else Vector((0.0, 0.0, 1.0))
                points.append(grid[row][column] + normal * thick * face)
                local.append((column / columns, row / rows))
                sides.append(1.0 if face > 0.0 else 0.0)

    width = columns + 1
    back = (rows + 1) * width
    faces = [[row * width + column, row * width + column + 1, (row + 1) * width + column + 1, (row + 1) * width + column] for row in range(rows) for column in range(columns)]
    size = (sum((grid[rows // 2][column + 1] - grid[rows // 2][column]).length for column in range(columns)), sum((grid[row + 1][columns // 2] - grid[row][columns // 2]).length for row in range(rows)))
    local = [(u * size[0], v * size[1], 0.0 if side else 0.05) for (u, v), side in zip(local, sides)]
    uvs = {(face, corner): local[vertex][:2] for face, corners in enumerate(faces) for corner, vertex in enumerate(corners)}
    fronts = len(faces)
    faces += [[corner + back for corner in face[::-1]] for face in faces]
    uvs.update({(fronts + face, corner): (local[vertex][0] + size[0] * 1.1, local[vertex][1]) for face in range(fronts) for corner, vertex in enumerate(faces[fronts + face])})
    rim = [(column, column + 1) for column in range(columns)] + [(row * width + columns, (row + 1) * width + columns) for row in range(rows)]
    rim += [(rows * width + column + 1, rows * width + column) for column in range(columns)] + [((row + 1) * width, row * width) for row in range(rows)]

    for step, (start, end) in enumerate(rim):
        spot = step * (size[0] + size[1]) * 2.0 / len(rim)
        reach = spot + (size[0] + size[1]) * 2.0 / len(rim)
        uvs.update({(len(faces), corner): (along, -thick * 4.0 - thick * deep) for corner, (along, deep) in enumerate(((reach, 0), (spot, 0), (spot, 1), (reach, 1)))})
        faces.append([end, start, start + back, end + back])

    return Shape(points, faces, local, uvs, {"face": sides}, smooth)


def tuft(root: Vector, out: Vector, along: Vector, length: float, width: float, lift: float, sides: int = 5, rings: int = 4, curl: float = 0.0) -> Shape:
    """One lock of fur: leaves the skin along `out`, lies down along `along` and ends in a point. Mark "tip": 0 root .. 1 point."""
    out, along = out.normalized(), (along - out * along.dot(out)).normalized()
    across = out.cross(along)
    points, faces, tips, local = [], [], [], []

    for ring in range(rings):
        share = ring / rings
        center = root + along * length * share + out * lift * math.sin(math.pi * min(1.0, share * 0.8 + 0.12)) + across * curl * length * share * share
        wide = width * (0.72 + 0.6 * share) * (1.0 - share ** 2.2)

        for step in range(sides):
            angle = math.tau * step / sides
            points.append(center + across * math.cos(angle) * wide + out * math.sin(angle) * wide * 0.5)
            tips.append(share)
            local.append((share * length, math.cos(angle) * wide, math.sin(angle) * wide))

    points.append(root + along * length + out * lift * 0.12 + across * curl * length)
    tips.append(1.0)
    local.append((length, 0.0, 0.0))
    faces = [[ring * sides + step, ring * sides + (step + 1) % sides, (ring + 1) * sides + (step + 1) % sides, (ring + 1) * sides + step] for ring in range(rings - 1) for step in range(sides)]
    faces += [[(rings - 1) * sides + step, (rings - 1) * sides + (step + 1) % sides, rings * sides] for step in range(sides)]

    return Shape(points, faces, local, marks={"tip": tips}, smooth=120.0)


def heap(shapes: list) -> Shape:
    """Several pieces as one (same paint, one island set)."""
    points, faces, local, uvs = [], [], [], {}
    marks = {name: [] for shape in shapes for name in shape.marks}
    has_uvs = all(shape.uvs is not None for shape in shapes)

    for index, shape in enumerate(shapes):
        base, first = len(points), len(faces)
        points += list(shape.points)
        local += list(shape.local or shape.points)
        faces += [[base + corner for corner in face] for face in shape.faces]

        if has_uvs:
            uvs.update({(first + face, corner): (u + index * 10.0, v) for (face, corner), (u, v) in shape.uvs.items()})

        for name in marks:
            marks[name] += shape.marks.get(name, [0.0] * len(shape.points))

    return Shape(points, faces, local, uvs if has_uvs else None, marks, shapes[0].smooth)

