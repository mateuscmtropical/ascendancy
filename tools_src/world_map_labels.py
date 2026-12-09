"""Grid, creature sites and legend over the raw world map from tools_src/world_map.gd.

Usage: uv run --no-project --with pillow python -I tools_src/world_map_labels.py <map without extension> <out.png>
"""
import json
import sys

from PIL import Image, ImageDraw, ImageFont

SCALE = 2
SITE_STYLE = {
    "BOAR": ((150, 90, 40), "Boars"),
    "SLIME": ((90, 230, 120), "Slimes"),
    "WOLF": ((150, 170, 210), "Wolves"),
    "GOBLIN_RAGGED": ((200, 220, 60), "Ragged goblins"),
    "GOBLIN": ((240, 150, 30), "Shield goblins"),
    "BANDIT": ((220, 40, 40), "Bandit camps"),
}
# Outline of each place of the floor plan: thick = built core, thin = cleared ground.
PLACE_COLOR = {
    "CITY_BIG": (60, 40, 20),
    "CITY_MEDIUM": (60, 40, 20),
    "VILLAGE": (60, 40, 20),
    "POST": (30, 60, 150),
    "POST_TAKEN": (150, 20, 20),
    "CAMP": (150, 20, 20),
    "STRONGHOLD": (150, 20, 20),
}
AREA_STYLE = [
    ((170, 138, 98), "Place core"),
    ((214, 196, 168), "Town"),
    ((70, 140, 215), "Water"),
    ((196, 168, 118), "Road"),
    ((126, 178, 86), "Meadow"),
    ((46, 112, 56), "Forest"),
    ((150, 142, 134), "Mountain"),
]


def font(size):
    for name in ("arialbd.ttf", "arial.ttf", "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def main(base, out):
    data = json.load(open(base + ".json", encoding="utf8"))
    half, mpp = data["half"], data["meters_per_pixel"]
    raw = Image.open(base + ".png").convert("RGB")
    size = raw.width * SCALE
    image = raw.resize((size, size), Image.NEAREST)
    draw = ImageDraw.Draw(image, "RGBA")
    small, big = font(16), font(30)

    def to_px(x, z):
        return ((x + half) / mpp * SCALE, (z + half) / mpp * SCALE)

    grid, strong_every, label_every = (100, 500, 200) if half <= 1000 else (500, 1000, 1000)
    for meters in range(-int(half), int(half) + 1, grid):
        px, _ = to_px(meters, 0)
        strong = meters % strong_every == 0
        color = (0, 0, 0, 120 if strong else 45)
        draw.line([(px, 0), (px, size)], fill=color, width=2 if strong else 1)
        draw.line([(0, px), (size, px)], fill=color, width=2 if strong else 1)
        if meters % label_every == 0:
            draw.text((px + 3, 3), f"{meters}", fill=(0, 0, 0), font=small)
            draw.text((3, px + 3), f"{meters}", fill=(0, 0, 0), font=small)

    tx, tz, tw, th = data["town"]
    x0, y0 = to_px(tx, tz)
    x1, y1 = to_px(tx + tw, tz + th)
    draw.rectangle([x0, y0, x1, y1], outline=(60, 40, 20), width=4)
    draw.text(((x0 + x1) / 2, (y0 + y1) / 2), "TOWN", fill=(60, 40, 20), font=big, anchor="mm")

    for place in data.get("places", []):
        color = PLACE_COLOR.get(place["kind"], (60, 40, 20))
        for side, width in ((place["clear"], 1), (place["core"], 4)):
            x0, y0 = to_px(place["x"] - side / 2, place["z"] - side / 2)
            x1, y1 = to_px(place["x"] + side / 2, place["z"] + side / 2)
            draw.rectangle([x0, y0, x1, y1], outline=color + (255,), width=width)
        x, y = to_px(place["x"], place["z"] - place["core"] / 2)
        draw.text((x, y - 4), place["name"], fill=(0, 0, 0), font=small, anchor="mb",
                  stroke_width=3, stroke_fill=(255, 255, 255))

    for site in data["sites"]:
        color, _ = SITE_STYLE[site["species"]]
        x, y = to_px(site["x"], site["z"])
        r = 11 if site["species"] in ("BANDIT", "GOBLIN") else 8
        draw.ellipse([x - r, y - r, x + r, y + r], fill=color + (255,), outline=(0, 0, 0), width=2)

    draw.text((size - 60, 20), "N", fill=(0, 0, 0), font=big)
    draw.polygon([(size - 50, 60), (size - 62, 90), (size - 38, 90)], fill=(0, 0, 0))

    legend = Image.new("RGB", (size, 150), (245, 240, 230))
    ld = ImageDraw.Draw(legend)
    ld.text((15, 10), f"Floor 1 world map  -  seed {data['seed']}  -  grid {grid} m  -  north up",
            fill=(0, 0, 0), font=font(22))
    for i, (color, name) in enumerate(AREA_STYLE):
        x = 15 + i * 200
        ld.rectangle([x, 50, x + 26, 76], fill=color, outline=(0, 0, 0))
        ld.text((x + 34, 52), name, fill=(0, 0, 0), font=small)
    for i, (key, (color, name)) in enumerate(SITE_STYLE.items()):
        x = 15 + i * 220
        ld.ellipse([x, 100, x + 24, 124], fill=color, outline=(0, 0, 0), width=2)
        count = sum(1 for s in data["sites"] if s["species"] == key)
        ld.text((x + 32, 102), f"{name} ({count})", fill=(0, 0, 0), font=small)

    sheet = Image.new("RGB", (size, size + legend.height), (255, 255, 255))
    sheet.paste(image, (0, 0))
    sheet.paste(legend, (0, size))
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
