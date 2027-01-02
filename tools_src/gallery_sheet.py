"""Where each picture of the long gallery lies in its sheet (art/dungeons/paintings.jpg): what tools_src/paint_gallery.py
paints there and tools_src/build_dungeon_kit_gallery.py hangs on the walls. In pixels: left, top, wide, tall."""

SIZE = 2048
GAP = 8


def _row(names: tuple, left: int, top: int, wide: int, tall: int, down: bool = False) -> dict:
    step = (0, tall + GAP) if down else (wide + GAP, 0)

    return {name: (left + step[0] * index, top + step[1] * index, wide, tall) for index, name in enumerate(names)}


PICTURES = {
    # the great ones, over the arches
    **_row(("lake", "wheat", "turtle"), 0, 0, 768, 432, True),
    **_row(("autumn", "city", "tree"), 776, 0, 768, 432, True),
    # the ones of a wall or a niche, upright
    **_row(("roc", "warrior", "assassin"), 1552, 0, 300, 420, True),
    **_row(("archer", "mage", "duel", "storm", "aqueduct", "tower"), 0, 1328, 300, 420),
    # long and low
    **_row(("village", "orchard"), 0, 1756, 820, 288),
    # no wider than a hand
    **_row(("bay", "mill", "nest", "farewell", "minaret", "arches"), 1860, 0, 184, 184, True),
    # in what was left of the sheet
    "unfinished": (1860, 1152, 184, 258), "river": (1656, 1756, 392, 220),
}


def uv(name: str, across: float, up: float) -> tuple:
    """The place in the sheet of a point of a picture, both from 0 to 1, up from its foot."""
    left, top, wide, tall = PICTURES[name]

    return ((left + 1.0 + (wide - 2.0) * across) / SIZE, 1.0 - (top + tall - 1.0 - (tall - 2.0) * up) / SIZE)
