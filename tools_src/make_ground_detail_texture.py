"""Paint the close-up detail of the generated world's ground: one seamless square, one subject per channel.

R = turf (layered blade strokes), G = packed earth (soft blotches and grains),
B = pebbles (0.5 = none, below = their shadow, above = the stone), A = flagstones (0 = joint, above = the stone's tone).
Used by art/shaders/wilds_ground_color.gdshaderinc. Everything wraps around the borders.

Usage:
  python tools_src/make_ground_detail_texture.py
"""

from pathlib import Path

import numpy
from PIL import Image, ImageDraw

SIZE = 1024
OUTPUT = Path(__file__).resolve().parent.parent / "art" / "wilds" / "T_GroundDetail.png"
TURF_LAYERS = 5
STROKES_PER_LAYER = 2600
PEBBLE_COUNT = 190
FLAGSTONE_GRID = 5
random = numpy.random.default_rng(20261202)


def wrapped_blur(values: numpy.ndarray, radius: float) -> numpy.ndarray:
    """Gaussian blur on a torus (through the frequencies)."""
    frequency = numpy.fft.fftfreq(SIZE)
    squared = frequency[:, None] ** 2 + frequency[None, :] ** 2

    return numpy.fft.ifft2(numpy.fft.fft2(values) * numpy.exp(-2.0 * (numpy.pi * radius) ** 2 * squared)).real


def normalized(values: numpy.ndarray) -> numpy.ndarray:
    low, high = numpy.percentile(values, (1, 99))

    return numpy.clip((values - low) / (high - low), 0.0, 1.0)


def blotches(radius: float) -> numpy.ndarray:
    return normalized(wrapped_blur(random.standard_normal((SIZE, SIZE)), radius))


def wrapped_offsets(x: float, y: float, reach: float) -> list:
    return [(x + dx, y + dy) for dx in (-SIZE, 0, SIZE) for dy in (-SIZE, 0, SIZE) if -reach < x + dx < SIZE + reach and -reach < y + dy < SIZE + reach]


def paint_turf() -> numpy.ndarray:
    """Short leaning strokes, the deep ones dark and the top ones lit, in clumps that lean together."""
    canvas = Image.new("L", (SIZE, SIZE), 62)
    draw = ImageDraw.Draw(canvas)
    lean = blotches(70.0)
    clump = blotches(38.0)

    for stroke in range(TURF_LAYERS * STROKES_PER_LAYER):
        layer = stroke // STROKES_PER_LAYER
        x, y = random.uniform(0, SIZE, 2)
        angle = (lean[int(y), int(x)] - 0.5) * 3.4 + random.normal(0.0, 0.35)
        length = random.uniform(26.0, 58.0)
        width = random.uniform(3.0, 6.5)
        tone = int(numpy.clip(70 + layer * 24 + (clump[int(y), int(x)] - 0.5) * 70 + random.normal(0.0, 12.0), 20, 235))
        tip = numpy.array([numpy.sin(angle), -numpy.cos(angle)]) * length
        side = numpy.array([numpy.cos(angle), numpy.sin(angle)]) * width

        for base_x, base_y in wrapped_offsets(x, y, length):
            base = numpy.array([base_x, base_y])
            draw.polygon([tuple(base - side), tuple(base + side), tuple(base + tip)], fill=tone)

    return wrapped_blur(numpy.asarray(canvas, dtype=float) / 255.0, 0.8)


def paint_brushed_turf(legacy: numpy.ndarray) -> numpy.ndarray:
    """Grouped curved leaf strokes, retaining the old channel's tonal range and coarse variation.

    The original turf is generated first to keep the exact random stream for
    packed earth, pebbles and flagstones. This independent stream cannot change
    those three channels. Match the old quantized histogram so mips converge
    to the same turf_mean, without increasing texture size or sample count.
    """
    brush_random = numpy.random.default_rng(20261227)
    flow = normalized(wrapped_blur(brush_random.standard_normal((SIZE, SIZE)), 62.0))
    depth = normalized(wrapped_blur(brush_random.standard_normal((SIZE, SIZE)), 28.0))
    coverage = normalized(wrapped_blur(brush_random.standard_normal((SIZE, SIZE)), 34.0))
    grain = normalized(wrapped_blur(brush_random.standard_normal((SIZE, SIZE)), 6.5))
    cover = numpy.clip((coverage - 0.26) / 0.48, 0.0, 1.0)
    cover = cover * cover * (3.0 - 2.0 * cover)
    # Retain low-frequency colour variation from the old map; the new strokes
    # replace the angular, independent blades at the frequencies seen close up.
    broad = wrapped_blur(legacy, 18.0)
    # Sparse places are a softly mottled bed of matted/flattened blades
    # instead of more angular grass fragments filling every pixel.
    bed = 0.46 + (broad - legacy.mean()) * 0.5 + (0.5 - cover) * 0.095 + (grain - 0.5) * 0.058
    canvas = Image.fromarray(numpy.uint8(numpy.clip(bed * 255.0, 0.0, 255.0)), "L")
    draw = ImageDraw.Draw(canvas)

    # Tufts share an anchor and bend direction. Leaves vary in width, length
    # and fan angle, with broad darker roots and tapering lit tip planes.
    for layer, count in enumerate((850, 1320, 1190)):
        for _ in range(count):
            x, y = brush_random.uniform(0.0, SIZE, 2)
            clump_share = cover[int(y), int(x)]
            # More clumped living leaves and flattened intervals: no tiled
            # stamps or actual terrain/grass placement change.
            chance = (0.30 + 0.70 * clump_share) if layer == 0 else (0.12 + 0.88 * clump_share)
            if brush_random.random() > chance:
                continue
            local_angle = (flow[int(y), int(x)] - 0.5) * 2.35 + brush_random.normal(0.0, 0.45)
            local_depth = (depth[int(y), int(x)] - 0.5) * 46.0 - (1.0 - clump_share) * 12.0
            fan = brush_random.uniform(0.35, 0.82)
            tuft_scale = brush_random.uniform(0.72, 1.28) * (0.72 + 0.28 * clump_share)
            leaves = int(brush_random.integers(3, 6))
            for leaf in range(leaves):
                fraction = 2.0 * leaf / (leaves - 1) - 1.0
                angle = local_angle + fraction * fan + brush_random.normal(0.0, 0.12)
                length = brush_random.uniform(30.0, 74.0) * tuft_scale * (1.0 - abs(fraction) * 0.18)
                width = brush_random.uniform(2.8, 8.9) * tuft_scale
                bend = brush_random.uniform(0.24, 0.48) * (0.4 + fraction)
                direction = numpy.array([numpy.sin(angle), -numpy.cos(angle)])
                sideways = numpy.array([numpy.cos(angle), numpy.sin(angle)])
                origin = (
                    numpy.array([x, y]) + sideways * brush_random.uniform(-7.0, 7.0)
                    + direction * brush_random.uniform(-3.0, 3.0)
                )
                dark = float(numpy.clip(
                    68.0 + layer * 33.0 + local_depth + brush_random.normal(0.0, 8.0),
                    25.0, 182.0,
                ))
                light = int(numpy.clip(dark + brush_random.uniform(23.0, 38.0), 35.0, 232.0))
                # The silhouette is curved and broad in the middle, not a
                # stack of triangular flecks; an inset top plane echoes the
                # lit faces of the actual R3 grass mesh.
                t = numpy.array([0.0, 0.18, 0.44, 0.72, 1.0])
                center = direction * length * t[:, None] + sideways * (length * bend * t * t)[:, None]
                profile = numpy.array([0.24, 0.73, 1.0, 0.62, 0.0]) * width
                sides = sideways[None, :] * profile[:, None]
                silhouette = numpy.concatenate((center - sides, (center + sides)[-2::-1]))
                tint_center = center[1:] - sides[1:] * 0.14
                tint_side = sides[1:] * 0.68
                tint = numpy.concatenate((tint_center - tint_side, (tint_center + tint_side)[-2::-1]))
                for px, py in wrapped_offsets(float(origin[0]), float(origin[1]), length * 1.6 + width):
                    offset = numpy.array([px, py])
                    draw.polygon([tuple(point) for point in silhouette + offset], fill=int(dark))
                    draw.polygon([tuple(point) for point in tint + offset], fill=light)

    painted = wrapped_blur(numpy.asarray(canvas, dtype=float) / 255.0, 1.15)
    detail = painted - wrapped_blur(painted, 34.0)
    result = (broad - legacy.mean()) * 0.73 + detail * 1.05
    # Histogram transfer in the final 8-bit domain (including rounding).
    # Stable ordering avoids any RNG dependence, while preserving every old
    # R-channel value's population and its precise mean in the source.
    # The lossless importer retains the same dimensions and mip chain.
    old_quantized = numpy.rint(numpy.clip(legacy, 0.0, 1.0) * 255.0).astype(numpy.uint8)
    order = numpy.argsort(result.ravel(), kind="stable")
    quantized = numpy.empty(SIZE * SIZE, dtype=numpy.uint8)
    quantized[order] = numpy.sort(old_quantized.ravel())
    return quantized.reshape((SIZE, SIZE)).astype(float) / 255.0


def paint_earth() -> numpy.ndarray:
    broad = blotches(60.0)
    middle = blotches(14.0)
    grain = blotches(1.6)
    tone = 0.45 * broad + 0.35 * middle
    banded = numpy.floor(tone * 6.0) / 6.0 * 0.6 + tone * 0.4

    return numpy.clip(0.3 + banded * 0.6 + (grain - 0.5) * 0.16, 0.0, 1.0)


def paint_pebbles() -> numpy.ndarray:
    shade = Image.new("L", (SIZE, SIZE), 128)
    draw = ImageDraw.Draw(shade)
    crowd = blotches(90.0)
    placed = 0

    while placed < PEBBLE_COUNT:
        x, y = random.uniform(0, SIZE, 2)

        if random.random() > crowd[int(y), int(x)] ** 1.5:
            continue

        radius = random.uniform(5.0, 12.0) if random.random() < 0.8 else random.uniform(14.0, 26.0)
        corners = random.integers(6, 9)
        angles = numpy.sort(random.uniform(0, 2 * numpy.pi, corners)) * 0.3 + numpy.linspace(0, 2 * numpy.pi, corners, endpoint=False)
        outline = numpy.stack([numpy.cos(angles), numpy.sin(angles) * 0.8], axis=1) * radius * random.uniform(0.85, 1.1, (corners, 1))
        tone = int(random.uniform(170, 215))
        placed += 1

        for center in wrapped_offsets(x, y, radius * 2.0):
            middle = numpy.array(center)

            draw.polygon([tuple(point) for point in middle + outline * 1.14 + radius * 0.2], fill=40)
            draw.polygon([tuple(point) for point in middle + outline], fill=tone - 30)
            draw.polygon([tuple(point) for point in middle + outline * 0.72 - radius * 0.14], fill=tone + 30)

    return wrapped_blur(numpy.asarray(shade, dtype=float) / 255.0, 0.9)


def paint_flagstones() -> numpy.ndarray:
    """Jittered grid of stones (cells of the nearest seed), rounded joints and a tone of their own."""
    axis = numpy.arange(SIZE)
    warp = (blotches(40.0) - 0.5) * 26.0
    grid_x, grid_y = numpy.meshgrid(axis, axis)
    cell = SIZE / FLAGSTONE_GRID
    nearest = numpy.full((SIZE, SIZE), numpy.inf)
    second = numpy.full((SIZE, SIZE), numpy.inf)
    tones = numpy.zeros((SIZE, SIZE))

    for index in range(FLAGSTONE_GRID * FLAGSTONE_GRID):
        row, column = divmod(index, FLAGSTONE_GRID)
        x = (column + 0.5 * (row % 2) * (FLAGSTONE_GRID % 2 == 0) + random.uniform(0.2, 0.8)) * cell
        y = (row + random.uniform(0.25, 0.75)) * cell
        delta_x = numpy.abs(grid_x + warp - x) % SIZE
        delta_y = numpy.abs(grid_y + warp.T - y) % SIZE
        distance = numpy.hypot(numpy.minimum(delta_x, SIZE - delta_x), numpy.minimum(delta_y, SIZE - delta_y))
        is_nearest = distance < nearest
        second = numpy.where(is_nearest, nearest, numpy.minimum(second, distance))
        tones = numpy.where(is_nearest, random.uniform(0.6, 0.9), tones)
        nearest = numpy.where(is_nearest, distance, nearest)

    border = second - nearest
    stone = numpy.clip((border - 9.0) / 7.0, 0.0, 1.0)
    rim = numpy.clip(1.0 - (border - 16.0) / 16.0, 0.0, 1.0)

    return numpy.clip(stone * (tones + rim * 0.07 + (blotches(14.0) - 0.5) * 0.07), 0.0, 1.0)


def main() -> None:
    legacy_turf = paint_turf()
    channels = [paint_brushed_turf(legacy_turf), paint_earth(), paint_pebbles(), paint_flagstones()]
    pixels = (numpy.clip(numpy.stack(channels, axis=2), 0.0, 1.0) * 255.0).round().astype(numpy.uint8)

    Image.fromarray(pixels, "RGBA").save(OUTPUT, optimize=True)
    print("means", [round(float(channel.mean()), 3) for channel in channels], OUTPUT.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
