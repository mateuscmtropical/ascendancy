"""Folhagem/objeto colado na lente: quadro da folha onde quase tudo é verde forte ou uma só cor lisa.
Árvore e capim da vila não têm colisão, então o QA (raio até ela) não vê; a folha de quadros vê."""
import sys
from PIL import Image

TILE_COLUMNS, TILE_ROWS = 6, 5
GREEN_SHARE = 0.85


def blocked_tiles(sheet_path: str) -> list[int]:
    sheet = Image.open(sheet_path).convert("RGB")
    width, height = sheet.width // TILE_COLUMNS, sheet.height // TILE_ROWS
    blocked = []
    for index in range(TILE_COLUMNS * TILE_ROWS):
        box = ((index % TILE_COLUMNS) * width, (index // TILE_COLUMNS) * height)
        tile = sheet.crop((*box, box[0] + width, box[1] + height)).resize((64, 36))
        pixels = list(tile.get_flattened_data())
        if max(pixels) == (0, 0, 0):
            continue
        green = sum(1 for r, g, b in pixels if g > r * 1.3 and g > b * 1.3)
        if green / len(pixels) > GREEN_SHARE:
            blocked.append(index)
    return blocked


if __name__ == "__main__":
    for path in sys.argv[1:]:
        print(path, blocked_tiles(path))
