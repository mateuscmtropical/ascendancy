"""Where each thing woven or drawn for the halls of the living armours' keep lies in its sheet (art/dungeons/arms.png):
what tools_src/paint_arms.py draws there and the kits of the halls hang. In pixels: left, top, wide, tall."""

SIZE = 2048
GAP = 8

# the fourteen who swore, in the order of their stalls; the last is Aldric
SWORN = ("wolf", "boar", "roc", "tower", "sun", "moons", "rose", "key", "oak", "moth", "stars", "flame", "jaws", "aldric")
# the beasts of this land, as they were put among the stars
BEASTS = ("boar", "wolf", "roc", "goblin", "brinebell", "hoarskull", "lockjaw", "murkcap", "shelltick", "slime", "thresher", "armor")

ARMS = {name: (index % 7 * 292, index // 7 * 492, 284, 484) for index, name in enumerate(SWORN)}
SIGNS = {f"sign_{name}": (index % 8 * 256, 988 + index // 8 * 256, 248, 248) for index, name in enumerate(BEASTS)}
REST = {
    "sky_north": (0, 1504, 536, 536), "sky_south": (544, 1504, 536, 536),
    "hunt": (1088, 1504, 472, 536), "feast": (1568, 1504, 472, 536),
    "royal": (1024, 1244, 248, 252), "page": (1280, 1244, 248, 252), "line": (1536, 1244, 504, 252),
}
PLACES = {**ARMS, **SIGNS, **REST}


def uv(name: str, across: float, up: float) -> tuple:
    """The place in the sheet of a point of a drawing, both from 0 to 1, up from its foot."""
    left, top, wide, tall = PLACES[name]

    return ((left + 1.5 + (wide - 3.0) * across) / SIZE, 1.0 - (top + tall - 1.5 - (tall - 3.0) * up) / SIZE)
