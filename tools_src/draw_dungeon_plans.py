"""Draws the floor plans of the eight boss dungeons of floor 1: docs/review/masmorras/plantas.png.

Each plan is data: shapes in metres (x east, y south, zero at the owner's point), the routes and the marks.

Usage: python tools_src/draw_dungeon_plans.py
"""

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

OUTPUT = Path(__file__).resolve().parent.parent / "docs" / "review" / "masmorras" / "plantas.png"
PANEL = 760
HEADER = 84
COLUMNS = 4
PAPER, INK = (240, 234, 220), (46, 40, 36)
FILL = {
    "room": (214, 203, 180), "upper": (188, 172, 142), "top": (158, 139, 108), "arena": (214, 150, 128),
    "wall": (96, 88, 82), "tower": (74, 66, 62), "water": (140, 178, 196), "rock": (172, 166, 156), "wood": (176, 132, 84),
}
ROUTES = {"A": (196, 62, 44), "B": (40, 96, 168), "S": (60, 140, 70)}
MARKS = {"E": "entrada", "T": "baú", "K": "alavanca do atalho", "G": "guardas", "M": "marco"}


def box(kind, x0, y0, x1, y1, label=""):
    return ("poly", kind, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], label)


def disc(kind, x, y, radius, label="", squash=1.0):
    points = [(x + radius * math.cos(math.tau * i / 32), y + radius * squash * math.sin(math.tau * i / 32)) for i in range(32)]
    return ("poly", kind, points, label)


def cave(kind, x, y, radius, label="", squash=1.0):
    """Uneven round chamber."""
    points = [(x + radius * (1 + 0.12 * math.sin(i * 2.4 + x)) * math.cos(math.tau * i / 18), y + radius * squash * (1 + 0.12 * math.cos(i * 1.9 + y)) * math.sin(math.tau * i / 18)) for i in range(18)]
    return ("poly", kind, points, label)


def path(kind, width, *points):
    return ("path", kind, width, points)


PLANS = [
    {
        "title": "boss_2 Castelo em ruínas (SO)", "size": "58 x 86 m, 3 alturas", "half": 50,
        "shapes": [
            box("wall", -29, -38, 29, 10), box("room", -11, -35, 24, -7, "pátio de baixo\n(acampamento)"), box("room", -24, -32, -13, -7, "capela"),
            box("upper", -24, -7, 23, 9, "pátio de cima +3,2"), box("top", 24.5, -32, 27.5, 4), box("wall", -16, 9, 16, 42), box("arena", -14.5, 10, 14.5, 41, "salão sem teto\nARENA r 13"),
            box("tower", -27, 9, -17, 19, ""), box("tower", 22, 3, 30, 11), disc("tower", -7.6, -40, 3.6), disc("tower", 7.6, -40, 3.6), disc("tower", -26, -39, 3.6), disc("tower", 26, -39, 3.6),
        ],
        "routes": {"A": [(0, -48), (0, -34), (-18, -31), (-19, -9), (-19, -3), (0, 2), (0, 22)], "B": [(0, -34), (22, -35), (23, -20), (26, -18), (26, -6), (22, 2), (4, 4)], "S": [(0, -34), (0, -3)]},
        "marks": [("E", 0, -44), ("T", 26, 7), ("K", 5.6, -4), ("G", 11, -24), ("G", 26, -10), ("G", 9, 2), ("G", -18, -27), ("M", -22, 14)],
    },
    {
        "title": "floor_boss Cidadela goblin (SE)", "size": "110 x 120 m, 4 patamares", "half": 66,
        "shapes": [
            box("wall", -50, 10, 50, 60), box("room", -47, 13, 47, 57, "pátio das choças 0 m"), box("wall", -44, -24, 44, 12), box("upper", -41, -21, 41, 9, "pátio de dentro +8"),
            box("tower", -14, -20, 14, 6, "torre-labirinto\n3 andares"), box("wall", -24, -60, 24, -22), box("arena", -21, -57, 21, -25, "salão do trono +16\nARENA r 16"),
            disc("tower", -50, 60, 6), disc("tower", 50, 60, 6), disc("tower", -9, 61, 5), disc("tower", 9, 61, 5), box("wood", 33, -16, 40, 14),
        ],
        "routes": {"A": [(0, 66), (0, 50), (-30, 40), (-40, 14), (-32, -6), (-12, -6), (0, -8), (0, -40)], "B": [(0, 50), (26, 44), (30, 20), (22, 4), (12, -2)], "S": [(6, 48), (36, 18), (36, -10), (14, -14)]},
        "marks": [("E", 0, 63), ("T", 8, -16), ("K", 36, -14), ("G", -22, 46), ("G", 26, 30), ("G", -28, -10), ("G", -14, -30), ("M", 0, -2)],
    },
    {
        "title": "boss_3 Masmorra funda (O)", "size": "64 x 70 m, 3 níveis (interno)", "half": 42,
        "shapes": [
            box("room", -6, 24, 6, 36, "arco na rocha"), box("room", -14, 6, 14, 22, "salão dos guardas -4"), disc("water", 0, 4, 5), box("upper", -32, -2, -16, 20, "celas -8"), box("upper", 16, -2, 32, 20, "ralos\nalagados -8"),
            box("top", -30, -12, 30, -3, "cisternas -12"), disc("arena", 0, -25, 14, "salão inundado -16\nARENA r 14"),
        ],
        "routes": {"A": [(0, 40), (0, 14), (-24, 14), (-24, -8), (-6, -9), (0, -22)], "B": [(0, 14), (24, 14), (24, -8), (6, -9)], "S": [(0, -8), (0, 12)]},
        "marks": [("E", 0, 38), ("T", 29, 2), ("K", 3, -7), ("G", -9, 10), ("G", -28, 4), ("G", 20, 0), ("G", -18, -8), ("M", 5, 33)],
    },
    {
        "title": "mini_north Covil dos lobos (N)", "size": "48 x 56 m (interno)", "half": 33,
        "shapes": [
            cave("room", 0, 22, 6, "boca"), path("room", 5, (0, 20), (-12, 12), (-14, 2)), path("upper", 4, (0, 20), (13, 13), (15, 2), (8, -4)), cave("room", -14, 2, 7, "ossário"), cave("upper", 15, 4, 5, "riacho\ngelado +3"),
            path("room", 5, (-14, 2), (-6, -5), (0, -14)), cave("arena", 0, -17, 10.5, "toca, fresta no teto\nARENA r 10"),
        ],
        "routes": {"A": [(0, 30), (0, 20), (-12, 12), (-14, 2), (-6, -5), (0, -14)], "B": [(0, 20), (13, 13), (15, 2), (6, -6), (0, -12)], "S": [(8, -4), (3, 8), (1, 18)]},
        "marks": [("E", 0, 29), ("T", 19, 4), ("K", 8, -2), ("G", -15, 5), ("G", -4, 14), ("G", 12, 10), ("M", -5, 26)],
    },
    {
        "title": "mini_south Mina abandonada (centro-sul)", "size": "46 x 54 m (interno)", "half": 33,
        "shapes": [
            box("wood", -3, 22, 3, 28, ""), path("room", 4, (0, 24), (0, 12)), box("room", -7, 5, 7, 14, "oficina"), path("room", 3.4, (-6, 9), (-18, 8), (-18, -8), (-6, -12)), path("upper", 3, (6, 9), (17, 6), (18, -6), (7, -12)),
            path("room", 3, (-18, 2), (-25, 0)), box("wood", -3, -5, 3, 1, "elevador"), cave("arena", 0, -18, 10.5, "veio aberto\nARENA r 10"),
        ],
        "routes": {"A": [(0, 31), (0, 9), (-18, 8), (-18, -8), (-4, -14)], "B": [(3, 9), (17, 6), (18, -6), (5, -14)], "S": [(0, -9), (0, 7)]},
        "marks": [("E", 0, 30), ("T", -26, 0), ("K", 0, -8), ("G", 4, 11), ("G", -18, 5), ("G", 18, 0), ("M", 6, 26)],
    },
    {
        "title": "mini_southwest Ravina das ruínas (centro-SO)", "size": "40 x 92 m, 2 alturas", "half": 52,
        "shapes": [
            ("poly", "rock", [(-20, 46), (-22, 10), (-18, -14), (-20, -44), (20, -46), (19, -10), (22, 14), (14, 46)], ""), path("room", 8, (0, 46), (-4, 24), (4, 4), (0, -14)), path("water", 2.4, (3, 46), (0, 24), (8, 4), (4, -14)),
            path("top", 3, (12, 34), (14, 10), (12, -10)), box("upper", 8, 14, 17, 24, "aqueduto +6"), disc("arena", 0, -29, 13, "círculo de pedras\nARENA r 12"),
        ],
        "routes": {"A": [(0, 50), (-4, 24), (4, 4), (0, -14), (0, -26)], "B": [(-2, 34), (12, 32), (14, 10), (12, -10), (5, -20)], "S": [(9, -8), (-12, 4), (-6, 34)]},
        "marks": [("E", 0, 47), ("T", 15, 20), ("K", 10, -9), ("G", -5, 18), ("G", 4, 0), ("G", 14, 2), ("M", 13, 37)],
    },
    {
        "title": "mini_east Torre de vigia (L)", "size": "54 x 54 m, torre de 4 andares", "half": 34,
        "shapes": [
            disc("wood", 0, 0, 27), disc("room", 0, 0, 25.5, ""), box("upper", -20, 8, -8, 18, "tendas"), box("upper", 9, 10, 19, 18, "curral"), box("tower", -11, -15, 11, 7), box("arena", -9.5, -13.5, 9.5, 5.5, "torre, terraço\nno topo +16\nARENA r 9"),
            path("wood", 2.4, (14, 4), (15, -12), (4, -19), (-12, -18)),
        ],
        "routes": {"A": [(0, 33), (0, 14), (0, 6)], "B": [(0, 20), (17, 6), (15, -12), (4, -19), (-12, -17), (-8, -8)], "S": [(-9, 0), (-14, 4), (-5, 18)]},
        "marks": [("E", 0, 30), ("T", -7, -12), ("K", -10, 3), ("G", -12, 20), ("G", 10, 22), ("G", 14, -6), ("M", 7, -11)],
    },
    {
        "title": "mini_island Templo afundado (ilha)", "size": "66 x 66 m, 4 m abaixo do lago", "half": 42,
        "shapes": [
            box("water", -41, -41, 41, 41), disc("rock", 0, 0, 35), disc("wall", 0, 0, 30), disc("water", 0, 0, 28), disc("upper", 0, 0, 28, ""), disc("water", 0, 0, 21), disc("wall", 0, 0, 16), disc("arena", 0, 0, 14, "santuário\nARENA r 12"),
            box("room", -4, 28, 4, 41), box("tower", -28, -28, -19, -19),
        ],
        "routes": {"A": [(0, 41), (0, 26), (-24, 10), (-24, -10), (-8, -24), (0, -18), (0, -6)], "B": [(0, 26), (18, 6), (18, -8), (6, -18)], "S": [(0, 12), (0, 22)]},
        "marks": [("E", 0, 38), ("T", -23.5, -23.5), ("K", 4, 13), ("G", 24, 8), ("G", -25, 2), ("G", 8, -23), ("M", -31, -18)],
    },
]


def font(size):
    for name in ("arial.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default(size)


def draw_panel(sheet, plan, left, top):
    draw = ImageDraw.Draw(sheet)
    scale = (PANEL - 60) / (plan["half"] * 2)

    def at(point):
        return (left + PANEL / 2 + point[0] * scale, top + HEADER + (PANEL - 30) / 2 + point[1] * scale)

    for shape in plan["shapes"]:
        if shape[0] == "path":
            _, kind, width, points = shape
            draw.line([at(p) for p in points], fill=INK, width=round(width * scale) + 4, joint="curve")
            draw.line([at(p) for p in points], fill=FILL[kind], width=round(width * scale), joint="curve")
            continue
        _, kind, points, _ = shape
        draw.polygon([at(p) for p in points], fill=FILL[kind], outline=INK)

    for name, points in plan["routes"].items():
        shift = {"A": (-0.5, 0), "B": (0.5, 0), "S": (0.9, 0)}[name]
        line = [at((p[0] + shift[0], p[1] + shift[1])) for p in points]
        draw.line(line, fill=ROUTES[name], width=6, joint="curve")
        end, before = line[-1], line[-2]
        angle = math.atan2(end[1] - before[1], end[0] - before[0])
        draw.polygon([(end[0] + 14 * math.cos(angle + turn), end[1] + 14 * math.sin(angle + turn)) for turn in (0, 2.4, -2.4)], fill=ROUTES[name])

    for shape in plan["shapes"]:
        if shape[0] == "poly" and shape[3]:
            xs, ys = [p[0] for p in shape[2]], [p[1] for p in shape[2]]
            draw.multiline_text(at(((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2)), shape[3], fill=INK, font=font(17), anchor="mm", align="center", stroke_width=3, stroke_fill=PAPER)

    for mark, x, y in plan["marks"]:
        cx, cy = at((x, y))
        draw.ellipse([cx - 13, cy - 13, cx + 13, cy + 13], fill=PAPER, outline=INK, width=3)
        draw.text((cx, cy), mark, fill=INK, font=font(17), anchor="mm")

    draw.text((left + 20, top + 14), plan["title"], fill=INK, font=font(28))
    draw.text((left + 20, top + 50), plan["size"], fill=INK, font=font(20))
    ten = 10 * scale
    draw.line([(left + PANEL - 30 - ten, top + 66), (left + PANEL - 30, top + 66)], fill=INK, width=5)
    draw.text((left + PANEL - 30 - ten / 2, top + 46), "10 m", fill=INK, font=font(18), anchor="mm")
    draw.rectangle([left, top, left + PANEL, top + PANEL + HEADER], outline=INK, width=2)


def main():
    rows = math.ceil(len(PLANS) / COLUMNS)
    sheet = Image.new("RGB", (PANEL * COLUMNS, (PANEL + HEADER) * rows + 50), PAPER)

    for index, plan in enumerate(PLANS):
        draw_panel(sheet, plan, PANEL * (index % COLUMNS), (PANEL + HEADER) * (index // COLUMNS))

    legend = "  ".join(f"{mark} {name}" for mark, name in MARKS.items())
    ImageDraw.Draw(sheet).text((20, (PANEL + HEADER) * rows + 12), f"vermelho: caminho A   azul: caminho B   verde: atalho (abre por dentro)   {legend}   norte para cima", fill=INK, font=font(22))
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    sheet.quantize(48).save(OUTPUT, optimize=True)


if __name__ == "__main__":
    main()
