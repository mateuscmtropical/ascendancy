"""Houses of Glasshaven: coursed stone below, timber frame and plaster above, roofs laid tile by tile.

A house is drawn with its front along x, facing -y, its ground floor at z = 0. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

from haven_mesh import Mesh, srgb, unit

STONE = [srgb(tone) for tone in ("CDBD9F", "BBAA8A", "D9CBB0", "A89A82", "C4AE8C")]
MORTAR = srgb("8D7F69")
TIMBER = srgb("9A7A5E")
PALE_TIMBER = srgb("BD9870")
IRON = srgb("3A3A42")
GLASS = np.ones(3)
PLASTER = {name: srgb(tone) for name, tone in {"cream": "F3E6C8", "ochre": "ECC27A", "rose": "E8B09A", "sage": "CBD6AE", "sky": "BCD0D8", "white": "F4EEE0"}.items()}
TILES = {
    "clay": [srgb(tone) for tone in ("C65F41", "B4513A", "D0714C", "BF5A48")],
    "rust": [srgb(tone) for tone in ("A9503A", "9A4636", "BA6242")],
    "honey": [srgb(tone) for tone in ("D18A4C", "C27B45", "DB9A5B")],
    "teal": [srgb(tone) for tone in ("4E8A8C", "437A80", "5F9C98", "528292")],
    "thatch": [srgb(tone) for tone in ("C9A862", "B8965A", "D8BB78", "A88550")],
}
SHUTTER = {name: srgb(tone) for name, tone in {"green": "5F8F6B", "blue": "4C7AA0", "red": "B24A3C", "ochre": "D79A3E", "plum": "7D5A80"}.items()}
GREENS = [srgb(tone) for tone in ("6FA84F", "4F8A45", "8CBF5C", "3F7440")]
FLOWERS = [srgb(tone) for tone in ("E8607A", "F2C24B", "F4F0E6", "C06BC0", "F08A4B")]
UP = np.array([0.0, 0.0, 1.0])


def stable(number: int, seed: int) -> float:
    """The same 0 to 1 for the same two numbers, in every face."""
    return (math.sin(number * 127.1 + seed * 311.7) * 43758.5453) % 1.0


class Wall:
    """One upright face: `origin` at its lower left seen from outside, `along` to the right, `out` to the viewer.
    top: height, or [(u, height)] for a gable. openings: dicts with at (middle), z, w, h, arch (rise of a round head) and
    steps (straight pieces of that head)."""

    def __init__(self, mesh: Mesh, origin, along, length: float, top, openings=(), bottom: float = 0.0) -> None:
        self.mesh, self.origin, self.along, self.length = mesh, np.asarray(origin, dtype=float), unit(along), length
        self.out = np.cross(self.along, UP)
        self.top = [(0.0, top), (length, top)] if np.isscalar(top) else top
        self.openings = [{"z": 0.0, "arch": 0.0, "steps": 8, **opening} for opening in openings]
        self.bottom = bottom

    def at(self, u: float, z: float, away: float = 0.0) -> np.ndarray:
        return self.origin + self.along * u + UP * z + self.out * away

    def top_at(self, u: float) -> float:
        return float(np.interp(u, [spot for spot, _height in self.top], [height for _spot, height in self.top]))

    @staticmethod
    def head_at(opening: dict, u: float) -> float:
        share = min(1.0, abs(u - opening["at"]) / (opening["w"] * 0.5))

        return opening["z"] + opening["h"] + opening["arch"] * math.sqrt(max(0.0, 1.0 - share * share))

    def _cuts(self, spacing: float) -> list:
        cuts = {0.0, self.length, *(spot for spot, _height in self.top)}

        for opening in self.openings:
            count = opening["steps"] if opening["arch"] else 1
            cuts |= {opening["at"] + opening["w"] * (step / count - 0.5) for step in range(count + 1)}

        ordered = sorted(cut for cut in cuts if -1e-6 <= cut <= self.length + 1e-6)
        found = [ordered[0]]

        for cut in ordered[1:]:
            pieces = max(1, math.ceil((cut - found[-1]) / spacing)) if cut - found[-1] > 1e-4 else 0
            start = found[-1]
            found += [start + (cut - start) * (step + 1) / pieces for step in range(pieces)]

        return found

    def plane(self, key: str, color, away: float = 0.0, spacing: float = 0.8) -> None:
        """The face itself, holes left open."""
        cuts = self._cuts(spacing if self.mesh.detail else 40.0)

        for left, right in zip(cuts, cuts[1:]):
            middle = (left + right) * 0.5
            inside = sorted((opening for opening in self.openings if abs(middle - opening["at"]) < opening["w"] * 0.5), key=lambda opening: opening["z"])
            edges = [(self.bottom, self.bottom)]

            for opening in inside:
                edges += [(opening["z"], opening["z"]), (self.head_at(opening, left), self.head_at(opening, right))]

            edges.append((self.top_at(left), self.top_at(right)))

            for low, high in zip(edges[::2], edges[1::2]):
                self._column(key, color, away, (left, right), low, high, spacing)

    def _column(self, key: str, color, away: float, sides: tuple, low: tuple, high: tuple, spacing: float) -> None:
        tall = max(high[0] - low[0], high[1] - low[1])

        if tall < 0.01:
            return

        rows = max(1, math.ceil(tall / spacing)) if self.mesh.detail else 1
        points = [self.at(side, low[number] + (high[number] - low[number]) * row / rows, away) for row in range(rows + 1) for number, side in enumerate(sides)]
        triangles = [triangle for row in range(rows) for triangle in ((row * 2, row * 2 + 1, row * 2 + 3), (row * 2, row * 2 + 3, row * 2 + 2))]
        self.mesh.add(key, points, np.tile(self.out, (len(points), 1)), triangles, color)

    def stones(self, colors=STONE, course: float = 0.3, long: tuple = (0.38, 0.8), rise: float = 0.05, away: float = 0.0, key: str = "stone", mortar=MORTAR, joints: tuple = (None, None)) -> None:
        """Coursed stones, each its own piece, over a mortar face. The courses lie at the same heights in every face, and
        joints (a number per end shared with the neighbour) toothes two faces of one bent wall together."""
        mesh = self.mesh

        if not mesh.detail:
            self.plane(key, np.mean(colors, axis=0) * 0.96, away)

            return

        self.plane(key, mortar, away, 1.1)
        highest = max(height for _spot, height in self.top)
        number = math.floor(self.bottom / course) - 1
        low = self.bottom

        while low < highest - 0.05:
            number += 1
            high = min(number * course + course * 0.36 * (stable(number, 7) - 0.5), highest)

            if high < low + 0.09:
                continue

            high = highest if highest - high < course * 0.35 else high
            ends = [0.0 if joint is None else 0.5 * (stable(number, joint) - 0.5) for joint in joints]

            for left, right in self._free(low, high):
                u = left + (ends[0] if left == 0.0 else 0.0)
                right += ends[1] if right == self.length else 0.0
                first = mesh.random.uniform(0.5, 1.0)

                while u < right - 0.02:
                    end = u + mesh.random.uniform(*long) * first
                    end = right if right - end < long[0] * 0.6 else end
                    self._stone(key, u, end, low, high, away, rise, colors)
                    u, first = end, 1.0

            low = high

    def _free(self, low: float, high: float) -> list:
        spans = [(0.0, self.length)]

        for opening in self.openings:
            if low >= opening["z"] + opening["h"] + opening["arch"] - 0.03 or high <= opening["z"] + 0.03:
                continue

            half = opening["w"] * 0.5
            over = max(0.0, low - opening["z"] - opening["h"])
            half *= math.sqrt(max(0.0, 1.0 - (over / opening["arch"]) ** 2)) if opening["arch"] and over > 0.0 else 1.0
            cut = (opening["at"] - half, opening["at"] + half)
            spans = [piece for left, right in spans for piece in ((left, min(right, cut[0])), (max(left, cut[1]), right)) if piece[1] - piece[0] > 0.04]

        return spans

    def _stone(self, key: str, left: float, right: float, low: float, high: float, away: float, rise: float, colors: list) -> None:
        mesh, gap = self.mesh, 0.012
        tops = [min(high, self.top_at(side)) for side in (left, right)]

        if max(tops) - low < 0.06:
            return

        tops = [max(top, low + 0.02) for top in tops]
        corners = [self.at(left + gap, low + gap, away), self.at(right - gap, low + gap, away), self.at(right - gap, tops[1] - gap, away), self.at(left + gap, tops[0] - gap, away)]
        mesh.stud(key, corners, self.out, rise * mesh.random.uniform(0.6, 1.25), 0.028, mesh.tone(mesh.random.choice(colors), 0.13))

    # ---------- what goes in the holes ----------

    def outline(self, opening: dict, grow: float = 0.0) -> list:
        """(u, z) from the lower left, over the head, to the lower right."""
        half, low, high = opening["w"] * 0.5 + grow, opening["z"], opening["z"] + opening["h"]
        points = [(opening["at"] - half, low), (opening["at"] - half, high)]

        if opening["arch"]:
            rise = opening["arch"] + grow
            steps = opening["steps"]
            points += [(opening["at"] - half * math.cos(math.pi * step / steps), high + rise * math.sin(math.pi * step / steps)) for step in range(1, steps)]
        else:
            points = [points[0], (points[1][0], high + grow), (opening["at"] + half, high + grow)]

        return points + ([(opening["at"] + half, high)] if opening["arch"] else []) + [(opening["at"] + half, low)]

    def reveal(self, opening: dict, depth: float, key: str, color, away: float = 0.05) -> None:
        """The thickness of the wall seen through the hole."""
        points = self.outline(opening)
        closed = points if opening["z"] <= self.bottom + 0.01 else points + [points[0]]

        for first, second in zip(closed, closed[1:]):
            self.mesh.polygon(key, [self.at(*first, away), self.at(*first, -depth), self.at(*second, -depth), self.at(*second, away)], color)

    def window(self, opening: dict, depth: float = 0.16, frame=PALE_TIMBER, panes: tuple = (2, 3)) -> None:
        points = self.outline(opening)
        fan = [self.at(u, z, -depth) for u, z in points]
        self.mesh.polygon("glass", fan[::-1], GLASS)

        if not self.mesh.detail:
            return

        for first, second in zip(points + [points[0]], points[1:] + [points[0]]):
            if math.dist(first, second) > 0.01:
                self.mesh.beam(self.at(*first, -depth + 0.03), self.at(*second, -depth + 0.03), 0.07, 0.07, self.mesh.tone(frame), self.out, bevel=0.012)

        for step in range(1, panes[0]):
            u = opening["at"] + opening["w"] * (step / panes[0] - 0.5)
            self.mesh.beam(self.at(u, opening["z"], -depth + 0.02), self.at(u, self.head_at(opening, u), -depth + 0.02), 0.045, 0.045, frame, self.out, bevel=0.01)

        for step in range(1, panes[1]):
            z, half = opening["z"] + opening["h"] * step / panes[1], opening["w"] * 0.5
            self.mesh.beam(self.at(opening["at"] - half, z, -depth + 0.02), self.at(opening["at"] + half, z, -depth + 0.02), 0.035, 0.035, frame, self.out, bevel=0.01)

    def surround(self, opening: dict, colors=STONE, size: float = 0.24, rise: float = 0.09) -> None:
        """Dressed stones round the hole: jambs, and a head of wedges or one lintel."""
        mesh, half = self.mesh, opening["w"] * 0.5

        if not mesh.detail:
            return

        count = max(2, round(opening["h"] / 0.32))

        for side in (-1, 1):
            for step in range(count):
                wide = size * (1.25 if step % 2 else 0.85)
                low = opening["z"] + opening["h"] * step / count
                middle = self.at(opening["at"] + side * (half + wide * 0.5), low + opening["h"] / count * 0.5, rise * 0.5)
                mesh.block("stone", middle, (wide, rise + 0.08, opening["h"] / count - 0.02), mesh.tone(mesh.random.choice(colors) * 1.06, 0.07), 0.025, [self.along, -self.out, UP])

        self.head(opening, colors, size, rise)

    def head(self, opening: dict, colors=STONE, size: float = 0.24, rise: float = 0.09) -> None:
        mesh, half, high = self.mesh, opening["w"] * 0.5, opening["z"] + opening["h"]

        if not mesh.detail:
            return

        if not opening["arch"]:
            mesh.block("stone", self.at(opening["at"], high + size * 0.55, rise * 0.5), (opening["w"] + size * 2.2, rise + 0.1, size * 1.1), mesh.tone(colors[2], 0.05), 0.03, [self.along, -self.out, UP])

            return

        count = max(5, round(math.pi * (half + opening["arch"]) * 0.5 / 0.3)) | 1

        for step in range(count):
            first, second = math.pi * (step + 0.03) / count, math.pi * (step + 0.97) / count
            thick = size * (1.35 if step == count // 2 else 1.0)
            corners = []

            for angle, grow in ((first, 0.0), (second, 0.0), (second, thick), (first, thick)):
                corners.append(self.at(opening["at"] - (half + grow) * math.cos(angle), high + (opening["arch"] + grow) * math.sin(angle)))

            color = mesh.tone(mesh.random.choice(colors) * 1.06, 0.08)
            mesh.stud("stone", corners, self.out, rise * (1.3 if step == count // 2 else 1.0), 0.02, color)
            under = [corners[1], corners[0], corners[0] - self.out * 0.3, corners[1] - self.out * 0.3]
            mesh.polygon("stone", under, color * 0.8)
            mesh.polygon("stone", [corners[0], corners[1], corners[1] + self.out * 0.045, corners[0] + self.out * 0.045], color * 0.9)

    def sill(self, opening: dict, key: str = "stone", color=None) -> None:
        if self.mesh.detail:
            color = STONE[2] if color is None else color
            self.mesh.block(key, self.at(opening["at"], opening["z"] - 0.05, 0.07), (opening["w"] + 0.24, 0.26, 0.1), self.mesh.tone(color), 0.02, [self.along, -self.out, UP])

    def shutters(self, opening: dict, color) -> None:
        mesh, wide = self.mesh, opening["w"] * 0.52

        if not mesh.detail:
            for side in (-1, 1):
                mesh.block("wood", self.at(opening["at"] + side * (opening["w"] * 0.5 + wide * 0.5), opening["z"] + opening["h"] * 0.5, 0.07), (wide, 0.05, opening["h"]), color, 0.01, [self.along, -self.out, UP])

            return

        for side in (-1, 1):
            lean = mesh.random.uniform(0.02, 0.14)
            hinge = self.at(opening["at"] + side * (opening["w"] * 0.5 + 0.03), 0.0, 0.06)
            across = unit(self.along * side + self.out * lean)
            out = np.cross(across, UP) * side

            for board in range(3):
                middle = hinge + across * wide * (board + 0.5) / 3 + UP * (opening["z"] + opening["h"] * 0.5)
                mesh.block("wood", middle, (opening["h"], wide / 3 - 0.012, 0.035), mesh.tone(color, 0.1), 0.008, [UP, across, np.cross(UP, across)])

            for share in (0.2, 0.8):
                middle = hinge + across * wide * 0.5 + UP * (opening["z"] + opening["h"] * share) + out * 0.03
                mesh.block("wood", middle, (wide * 0.94, 0.09, 0.03), mesh.tone(color * 0.85, 0.06), 0.008, [across, UP, np.cross(across, UP)])

    def flower_box(self, opening: dict) -> None:
        mesh = self.mesh
        middle = self.at(opening["at"], opening["z"] - 0.18, 0.24)
        mesh.block("wood", middle, (opening["w"] + 0.1, 0.24, 0.2), mesh.tone(TIMBER), 0.015, [self.along, -self.out, UP])

        for step in range(4):
            spot = self.at(opening["at"] + opening["w"] * (step / 3.0 - 0.5) * 0.9, opening["z"] - 0.02, 0.27)
            mesh.leaves(spot, (0.2, 0.18, 0.16), 26, GREENS, 0.11)
            mesh.leaves(spot + UP * 0.06, (0.2, 0.19, 0.17), 16, [mesh.random.choice(FLOWERS)], 0.09)

        mesh.leaves(self.at(opening["at"], opening["z"] - 0.32, 0.36), (opening["w"] * 0.45, 0.1, 0.18), 34, GREENS, 0.1, -0.6)

    def door(self, opening: dict, color, depth: float = 0.2) -> None:
        """Boards, two iron straps and a ring, in the outline of the hole."""
        mesh, half = self.mesh, opening["w"] * 0.5
        boards = 5 if mesh.detail else 1

        for board in range(boards):
            left, right = (opening["at"] - half + opening["w"] * share / boards for share in (board, board + 1))
            tall = min(self.head_at(opening, left + 0.01), self.head_at(opening, right - 0.01)) + (0.06 if opening["arch"] else 0.0)
            low = opening["z"] + 0.02
            mesh.block("wood", self.at((left + right) * 0.5, (low + tall) * 0.5, -depth), (tall - low, right - left - 0.01, 0.07), mesh.tone(color, 0.1), 0.012, [UP, self.along, np.cross(UP, self.along)])

        if not mesh.detail:
            return

        fan = [self.at(u, z, -depth - 0.03) for u, z in self.outline(opening)]
        mesh.polygon("wood", fan[::-1], color * 0.35)

        for share in (0.16, 0.74):
            mesh.block("iron", self.at(opening["at"] - half * 0.12, opening["z"] + opening["h"] * share, -depth + 0.045), (opening["w"] * 0.84, 0.02, 0.07), IRON, 0.008, [self.along, -self.out, UP])

        ring = [self.at(opening["at"] + half * 0.66 + 0.07 * math.cos(angle), opening["z"] + 1.02 + 0.07 * math.sin(angle), -depth + 0.07) for angle in np.linspace(0, math.tau, 9)]
        mesh.tube("iron", ring, 0.012, IRON * 1.6, 5)

    # ---------- timber ----------

    def frame(self, posts: list, rails: list, braces=(), size: float = 0.2, color=TIMBER, proud: float = 0.045) -> None:
        """posts: u of each upright; rails: heights; braces: (u0, z0, u1, z1). Timbers stop at the gable and at openings."""
        width = size if self.mesh.detail else size * 1.1
        middles = proud - 0.05

        for u in posts:
            for low, high in self._clear_along(u, True, width):
                self._timber((u, low), (u, high), width, middles, color)

        for z in rails:
            for left, right in self._clear_along(z, False, width):
                self._timber((left, z), (right, z), width, middles + 0.008, color)

        for u0, z0, u1, z1 in braces:
            self._timber((u0, z0), (u1, z1), width * 0.86, middles - 0.012, color)

    def _timber(self, start: tuple, end: tuple, width: float, away: float, color) -> None:
        if math.dist(start, end) > 0.12:
            self.mesh.beam(self.at(*start, away), self.at(*end, away), width * self.mesh.random.uniform(0.9, 1.1), 0.1, self.mesh.tone(color, 0.13), self.out, bevel=0.022)

    def _clear_along(self, fixed: float, upright: bool, width: float) -> list:
        if upright:
            spans = [(self.bottom, self.top_at(min(max(fixed, 0.0), self.length)))]
            holes = [(opening["z"], opening["z"] + opening["h"] + opening["arch"]) for opening in self.openings if abs(fixed - opening["at"]) < opening["w"] * 0.5 + width * 0.2]
        else:
            steps = np.linspace(0.0, self.length, 81)
            under = [u for u in steps if self.top_at(u) >= fixed - 0.02]

            if not under:
                return []

            spans = [(min(under), max(under))]
            holes = [(opening["at"] - opening["w"] * 0.5, opening["at"] + opening["w"] * 0.5) for opening in self.openings if opening["z"] - width * 0.2 < fixed < opening["z"] + opening["h"] + opening["arch"] + width * 0.2]

        for low, high in holes:
            spans = [piece for first, last in spans for piece in ((first, min(last, low)), (max(first, high), last)) if piece[1] - piece[0] > 0.1]

        return spans


# ---------- roofs ----------

class Slope:
    """One roof face from the eave up: `origin` in the middle of the eave line, `along` to the right seen from outside."""

    def __init__(self, origin, along, rise_way, length: float, left, right, sag: float = 0.0, flare: float = 0.0) -> None:
        self.origin, self.along, self.climb = np.asarray(origin, dtype=float), unit(along), unit(rise_way)
        self.out = np.cross(self.along, self.climb)
        self.length, self.left, self.right, self.sag, self.flare = length, left, right, sag, flare
        self.half = max(abs(left(0.0)), abs(right(0.0)), 0.1)

    def at(self, s: float, share: float, away: float = 0.0) -> np.ndarray:
        kick = self.flare * max(0.0, 1.0 - share / 0.35) ** 2
        dip = self.sag * share * max(0.0, 1.0 - (s / self.half) ** 2)

        return self.origin + self.along * s + self.climb * self.length * share + self.out * (away + kick) - UP * dip

    def deck(self, mesh: Mesh, color, under) -> None:
        columns, rows = (10, 6) if mesh.detail else (4, 4)
        grid = np.array([[self.at(self.left(row / rows) + (self.right(row / rows) - self.left(row / rows)) * column / columns, row / rows, 0.0) for column in range(columns + 1)] for row in range(rows + 1)])
        mesh.sheet("tile", grid, color)
        mesh.sheet("wood", grid - self.out * 0.09, under, flip=True, uv_scale=3.0)

    def tiles(self, mesh: Mesh, colors: list, wide: float = 0.31, step: float = 0.27) -> None:
        if colors is TILES["thatch"]:
            self._thatch(mesh, colors)

            return

        if not mesh.detail:
            return

        rows = max(2, round(self.length / step))
        steep = self.climb * (self.length / rows)

        for row in range(rows):
            share = row / rows
            left, right = self.left(share + 0.4 / rows), self.right(share + 0.4 / rows)
            count = max(1, round((right - left) / wide))
            width = (right - left) / count
            shift = 0.5 * (row % 2)

            for number in range(count + (row % 2)):
                low, high = max(0.0, number - shift), min(count, number + 1 - shift)
                self._tile(mesh, colors, share, left + width * low, left + width * high, steep)

    def _thatch(self, mesh: Mesh, colors: list) -> None:
        """Four courses of straw a hand thick, each with a combed, ragged foot over the one below."""
        courses, columns = (4, 22) if mesh.detail else (2, 5)
        random = mesh.random

        for course in range(courses):
            low, high = course / courses, min(1.0, (course + 1.25) / courses)
            rows = [(low + 0.012, 0.03), (low, 0.2), (low + 0.03, 0.31), ((low + high) * 0.5, 0.25), (high, 0.13)]
            ragged = [random.uniform(-0.018, 0.018) if mesh.detail else 0.0 for _ in range(columns + 1)]
            grid, shades = [], []

            for number, (share, away) in enumerate(rows):
                left, right = self.left(share) - 0.06, self.right(share) + 0.06
                line = [self.at(left + (right - left) * column / columns, share + (ragged[column] if number < 3 else 0.0), away + random.uniform(-0.02, 0.03)) for column in range(columns + 1)]
                grid.append(line)
                shades.append([mesh.tone(random.choice(colors), 0.1) * (0.6, 0.8, 1.1, 1.0, 0.86)[number] for _ in line])

            mesh.sheet("straw", np.array(grid), np.array(shades).reshape(-1, 3))

            if not mesh.detail:
                continue

            for _ in range(int((self.right(low) - self.left(low)) * self.length / courses * 26)):
                share = random.uniform(low - 0.02, min(high, 1.0) - 0.05)
                s = random.uniform(self.left(max(share, 0.0)), self.right(max(share, 0.0)))
                away = 0.33 - 0.2 * max(0.0, (share - low) / (high - low))
                length, slant = random.uniform(0.3, 0.6) / self.length, random.uniform(-0.07, 0.07)
                points = [self.at(s - 0.014, share + length, away), self.at(s + 0.014, share + length, away), self.at(s + slant, share, away + 0.02)]
                mesh.add("straw", points, np.tile(self.out, (3, 1)), [[0, 2, 1]], mesh.tone(random.choice(colors), 0.22) * 1.05)

    def _tile(self, mesh: Mesh, colors: list, share: float, left: float, right: float, steep: np.ndarray) -> None:
        """A flat clay tile with a rounded foot, its foot resting on the tile below."""
        if right - left < 0.05:
            return

        random = mesh.random
        lift = 0.055 + random.uniform(-0.008, 0.016)
        foot = self.at((left + right) * 0.5, share, lift)
        across = self.at(right, share, lift) - self.at(left, share, lift)
        half = across * 0.485
        upper = steep * 1.12 - self.out * 0.042
        slip = steep * random.uniform(-0.05, 0.05)
        ring = np.array([foot - half + steep * 0.17, foot - half * 0.5 - steep * 0.03, foot + half * 0.5 - steep * 0.03, foot + half + steep * 0.17, foot + half + upper, foot - half + upper]) + slip
        normal = unit(np.cross(half, upper))
        color = mesh.tone(random.choice(colors), 0.13)
        points = np.concatenate([ring, ring[:4] - self.out * 0.036])
        normals = np.concatenate([np.tile(normal, (6, 1)), np.tile(unit(normal * 0.2 - self.climb), (4, 1))])
        triangles = [[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 5]]

        for part in range(3):
            triangles += [[part, 6 + part, 7 + part], [part, 7 + part, part + 1]]

        shades = np.concatenate([np.tile(color, (6, 1)), np.tile(color * 0.62, (4, 1))])
        shades[4:6] *= 0.8
        mesh.add("tile", points, normals, triangles, shades)

    def edge(self, mesh: Mesh, side, color, width: float = 0.24) -> None:
        """Barge board under the end of the tiles; side: self.left or self.right."""
        steps = 5 if mesh.detail else 2
        spots = [self.at(side(step / steps), step / steps, -0.08) for step in range(steps + 1)]

        for first, second in zip(spots, spots[1:]):
            mesh.beam(first, second, 0.07, width, mesh.tone(color, 0.06), self.out, bevel=0.015)

    def rafters(self, mesh: Mesh, color, reach: float) -> None:
        if not mesh.detail:
            return

        left, right = self.left(0.0) + 0.25, self.right(0.0) - 0.25
        count = max(2, round((right - left) / 0.75))

        for step in range(count + 1):
            s = left + (right - left) * step / count
            mesh.beam(self.at(s, 0.015, -0.17), self.at(s, reach / self.length, -0.17), 0.11, 0.13, mesh.tone(color), self.out, bevel=0.015)


def ridge_tiles(mesh: Mesh, start, end, colors: list, sag: float = 0.0, radius: float = 0.15) -> None:
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    length = np.linalg.norm(end - start)
    is_thatch = colors is TILES["thatch"]
    radius *= 2.6 if is_thatch else 1.0
    wrap = 1.5 if is_thatch else 1.1  # straw is bent over the ridge and down both sides of it
    count = max(1, round(length / 0.42)) if mesh.detail else 1
    along = unit(end - start)
    side = unit(np.cross(along, UP))
    up = np.cross(side, along)

    for step in range(count):
        first, second = step / count, (step + 1.08) / count
        points, normals = [], []

        for share, grown in ((first, 1.12), (second, 0.95)):
            middle = start + (end - start) * share - UP * (sag * (1.0 - (share * 2 - 1) ** 2) + (0.14 if is_thatch else 0.0))

            for part in range(6):
                angle = math.pi * ((part / 5.0) * wrap - (wrap - 1.0) * 0.5)
                out = side * math.cos(angle) + up * math.sin(angle)
                points.append(middle + out * radius * grown)
                normals.append(out)

        triangles = [triangle for part in range(5) for triangle in ((part, part + 7, part + 1), (part, part + 6, part + 7))]
        mesh.add("straw" if is_thatch else "tile", points, normals, triangles, mesh.tone(mesh.random.choice(colors) * 0.92, 0.1))


def gable_roof(mesh: Mesh, middle, along, length: float, span: float, eave: float, rise: float, colors: list, over: float = 0.5, end: float = 0.45, sag: float = 0.1, hip: float = 0.0, flare: float = 0.16, timber=TIMBER) -> None:
    """Two slopes over a box. middle (x, y): centre of the box; along: direction of the ridge; hip: share of the height cut
    back at both ends (a half-hipped roof), 1 for a full hip."""
    along = unit((along[0], along[1], 0.0))
    side = np.cross(along, UP)
    half, run = length * 0.5 + end, span * 0.5 + over
    drop = rise / (span * 0.5) * over
    climb_length = math.hypot(run, rise + drop)
    cut = 0.0 if hip == 0.0 else hip * (span * 0.5) * (0.9 if hip < 1.0 else 1.0)
    start = 1.0 - hip
    inset = lambda share: 0.0 if hip == 0.0 else cut * max(0.0, share - start) / max(hip, 1e-6)  # noqa: E731
    center = np.array([middle[0], middle[1], eave - drop])

    for way in (1.0, -1.0):
        out = side * way
        slope = Slope(center + out * run, along * way, -out * run + UP * (rise + drop), climb_length, lambda share: -half + inset(share), lambda share: half - inset(share), sag, flare)
        slope.deck(mesh, np.mean(colors, axis=0) * (0.45 if mesh.detail else 0.95), timber * 0.9)
        slope.tiles(mesh, colors)
        slope.rafters(mesh, timber, over + 0.15)

        if hip < 1.0:
            for edge in (slope.left, slope.right):
                slope.edge(mesh, (lambda share, edge=edge: edge(min(share, 1.0) * start)) if hip else edge, timber * 1.1)

    if hip > 0.0:
        _hip_ends(mesh, center, along, half, run, rise + drop, cut, start, colors, timber)

    tip = center + UP * (rise + drop + 0.03)
    ridge_tiles(mesh, tip - along * (half - cut), tip + along * (half - cut), colors, sag)


def _hip_ends(mesh: Mesh, center, along, half: float, run: float, tall: float, cut: float, start: float, colors: list, timber) -> None:
    side = np.cross(along, UP)

    for way in (1.0, -1.0):
        foot = center + along * way * half + UP * tall * start
        climb = -along * way * cut + UP * tall * (1.0 - start)
        wide = run * (1.0 - start)
        slope = Slope(foot, side * -way, climb, np.linalg.norm(climb), lambda share: -wide * (1.0 - share), lambda share: wide * (1.0 - share), 0.0, 0.0)
        slope.deck(mesh, np.mean(colors, axis=0) * (0.45 if mesh.detail else 0.95), timber)
        slope.tiles(mesh, colors)
        peak = center + along * way * (half - cut) + UP * tall

        for edge in (-1.0, 1.0):
            ridge_tiles(mesh, foot + side * edge * wide + UP * 0.05, peak + UP * 0.05, colors, 0.0, 0.12)


def cone_roof(mesh: Mesh, center, radius: float, tall: float, colors: list, sides: int = 14, flare: float = 0.12) -> None:
    """Pointed cap of a round or many-sided tower."""
    center = np.asarray(center, dtype=float)
    chord = 2.0 * radius * math.tan(math.pi / sides)

    for step in range(sides):
        angle = math.tau * (step + 0.5) / sides
        out = np.array([math.cos(angle), math.sin(angle), 0.0])
        slope = Slope(center + out * radius, np.cross(UP, out), -out * radius + UP * tall, math.hypot(radius, tall), lambda share: -chord * 0.5 * (1.0 - share), lambda share: chord * 0.5 * (1.0 - share), 0.0, flare)
        slope.deck(mesh, np.mean(colors, axis=0) * (0.45 if mesh.detail else 0.95), TIMBER)
        slope.tiles(mesh, colors, 0.3, 0.3)

    mesh.lathe("iron", center + UP * (tall - 0.12), [(0.16, 0.0), (0.09, 0.25), (0.05, 0.5), (0.12, 0.62), (0.12, 0.74), (0.02, 1.25), (0.0, 1.26)], 8, IRON * 1.4)


# ---------- extras ----------

def chimney(mesh: Mesh, x: float, y: float, low: float, high: float, size: tuple = (0.9, 0.75), taper: float = 0.0, colors=STONE) -> np.ndarray:
    """Stone stack with a cap and two pots; returns where the smoke leaves (world)."""
    faces = [((-1, -1), (1, 0)), ((1, -1), (0, 1)), ((1, 1), (-1, 0)), ((-1, 1), (0, -1))]
    foot = np.array([size[0], size[1]]) * (1.0 + taper)
    waist = low + (high - low) * 0.55

    for bottom, top, wide in ((low, waist if taper else high, foot), (waist, high, np.array(size))):
        if bottom >= top:
            continue

        for (cx, cy), (ax, ay) in faces:
            length = wide[0] if ax else wide[1]
            Wall(mesh, (x + cx * wide[0] * 0.5, y + cy * wide[1] * 0.5, 0.0), (ax, ay, 0.0), length, top, bottom=bottom).stones(colors, 0.24, (0.25, 0.5), 0.035)

    if taper:
        mesh.block("stone", (x, y, waist), (foot[0] + 0.12, foot[1] + 0.12, 0.14), mesh.tone(STONE[2]), 0.05)

    mesh.block("stone", (x, y, high + 0.06), (size[0] + 0.24, size[1] + 0.24, 0.16), mesh.tone(STONE[2]), 0.04)

    for way in (-0.24, 0.24):
        mesh.lathe("tile", (x + way * size[0], y, high + 0.12), [(0.15, 0.0), (0.12, 0.3), (0.15, 0.42), (0.1, 0.42), (0.09, 0.2)], 8, TILES["clay"][1])

    return mesh.world((x, y, high + 0.6))


def dormer(mesh: Mesh, x: float, front: float, base: float, wide: float, tall: float, depth: float, plaster, colors: list, facing: float = -1.0) -> None:
    """Small window house standing on a slope that falls toward -y (facing -1) or +y."""
    kept = mesh.frame.copy()
    turn = np.eye(4)

    if facing > 0:
        turn[:2, :2] = -np.eye(2)

    turn[:3, 3] = (x, front, base)
    mesh.frame = kept @ turn
    rise = wide * 0.5
    opening = {"at": wide * 0.5, "z": 0.32, "w": wide - 0.62, "h": tall - 0.5}
    wall = Wall(mesh, (-wide * 0.5, 0.0, 0.0), (1, 0, 0), wide, [(0.0, tall), (wide * 0.5, tall + rise), (wide, tall)], [opening], -0.4)
    wall.plane("plaster", plaster)
    wall.window(wall.openings[0], 0.08)
    wall.frame([0.08, wide - 0.08], [0.16, tall], size=0.15)

    for side in (-1, 1):
        ring = [(side * wide * 0.5, 0.0, -0.4), (side * wide * 0.5, depth, tall - 0.05), (side * wide * 0.5, 0.0, tall)]
        mesh.polygon("plaster", ring if side > 0 else ring[::-1], plaster * 0.95)

    gable_roof(mesh, (0.0, depth * 0.5 - 0.1), (0, 1), depth, wide, tall, rise, colors, 0.22, 0.2, 0.0, flare=0.05)
    mesh.frame = kept


def bracket_lamp(mesh: Mesh, wall: Wall, u: float, z: float) -> np.ndarray:
    """Glass lantern on an iron arm; returns the light's place (world)."""
    mesh.beam(wall.at(u, z, 0.0), wall.at(u, z, 0.55), 0.04, 0.04, IRON, key="iron", bevel=0.01)
    mesh.beam(wall.at(u, z - 0.4, 0.02), wall.at(u, z - 0.03, 0.4), 0.03, 0.03, IRON, key="iron", bevel=0.008)

    return lantern(mesh, wall.at(u, z - 0.1, 0.5))


def lantern(mesh: Mesh, top) -> np.ndarray:
    top = np.asarray(top, dtype=float)
    mesh.lathe("iron", top - UP * 0.1, [(0.2, 0.0), (0.12, 0.07), (0.03, 0.12)], 6, IRON * 1.3, False)
    mesh.lathe("lantern", top - UP * 0.42, [(0.0, 0.0), (0.1, 0.0), (0.155, 0.32), (0.0, 0.32)], 6, np.ones(3), False)
    mesh.lathe("iron", top - UP * 0.46, [(0.05, 0.0), (0.12, 0.02), (0.12, 0.05)], 6, IRON * 1.3, False)

    for step in range(6):
        angle = math.tau * step / 6
        way = np.array([math.cos(angle), math.sin(angle), 0.0])
        mesh.beam(top - UP * 0.42 + way * 0.11, top - UP * 0.1 + way * 0.165, 0.022, 0.022, IRON, way, "iron", 0.005)

    return mesh.world(top - UP * 0.28)


def vine(mesh: Mesh, wall: Wall, u: float, low: float, high: float, spread: float, count: int = 260, blooms=None) -> None:
    """Climbing plant on a face: a stem that forks and leaves lying on the wall."""
    random = mesh.random

    for _ in range(count if mesh.detail else count // 9):
        share = random.random() ** 0.8
        z = low + (high - low) * share
        wide = spread * (0.35 + 0.65 * math.sin(math.pi * min(1.0, share * 0.75 + 0.2)))
        spot = u + random.gauss(0.0, 0.42) * wide

        if not -0.1 < spot < wall.length + 0.1 or z > wall.top_at(min(max(spot, 0), wall.length)) + 0.1 or any(abs(spot - hole["at"]) < hole["w"] * 0.42 and hole["z"] + 0.12 < z < hole["z"] + hole["h"] for hole in wall.openings):
            continue

        out = unit(wall.out + wall.along * random.uniform(-0.5, 0.5) + UP * random.uniform(-0.2, 0.6))
        down = unit(-UP + wall.along * random.uniform(-0.5, 0.5) + wall.out * 0.35)
        across = unit(np.cross(down, out))
        length = random.uniform(0.13, 0.24) * (1.0 if mesh.detail else 2.4)
        middle = wall.at(spot, z, 0.07 + random.uniform(0.0, 0.1))
        points = [middle - down * length * 0.5, middle + across * length * 0.4, middle + down * length * 0.6, middle - across * length * 0.4]
        color = random.choice(blooms) if blooms and random.random() < 0.3 else random.choice(GREENS) * 0.92
        mesh.add("leaf", points, np.tile(out, (4, 1)), [[0, 1, 2], [0, 2, 3]], mesh.tone(color, 0.18) * (0.75 + 0.25 * share))

    if mesh.detail:
        path = [wall.at(u + math.sin(step * 1.3) * 0.08, low + (high - low) * 0.75 * step / 6, 0.05) for step in range(7)]
        mesh.tube("wood", path, 0.03, TIMBER * 0.8, 5)
