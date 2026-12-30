"""Bakes the painted cumulus clouds of the sky (art/textures/sky/clouds_side.png and clouds_deep.png).

Each cloud is a pile of spheres that grow smaller toward the skin (the cauliflower of a real
cumulus) with a flat belly, filled into a voxel grid. Light is marched along the six axes of the
grid, so the sky shader (art/shaders/sky.gdshader) can light one drawing from any sun direction:
clouds_side = lit from the right, left, above, below; clouds_deep = lit from the viewer's side,
lit from behind, open to the sky (ambient), alpha.
Run: python tools_src/bake_clouds.py <output folder> [--preview] (needs torch, faster on a GPU).
"""

import sys

import numpy as np
import torch
from PIL import Image

COLUMNS, ROWS = 4, 2
WIDTH, HEIGHT, DEPTH = 1024, 512, 512
# Voxels are half of the drawing's pixels; the drawing is scaled up from the lit volume.
STEP = 2
DEVICE = "cuda" if torch.cuda.is_available() else "cpu"
# Per cloud: seed, tower list (x from -1 to 1, height 0..1, radius share), spread of the base.
CLOUDS = [
    (11, [(-0.45, 0.42, 0.24), (-0.1, 0.78, 0.27), (0.28, 0.55, 0.25), (0.62, 0.3, 0.17)], 0.86),
    (23, [(-0.6, 0.3, 0.18), (-0.25, 0.5, 0.23), (0.12, 0.62, 0.25), (0.5, 0.8, 0.23)], 0.86),
    (37, [(-0.55, 0.8, 0.22), (-0.2, 0.6, 0.25), (0.2, 0.36, 0.2), (0.55, 0.24, 0.15)], 0.86),
    (41, [(-0.7, 0.22, 0.13), (-0.35, 0.34, 0.17), (0.0, 0.42, 0.19), (0.4, 0.33, 0.17), (0.72, 0.2, 0.12)], 0.9),
    (59, [(-0.62, 0.3, 0.16), (-0.2, 0.26, 0.15), (0.22, 0.38, 0.18), (0.6, 0.26, 0.14)], 0.9),
    (67, [(-0.05, 0.84, 0.24), (0.22, 0.6, 0.22), (-0.35, 0.4, 0.2)], 0.6),
    (73, [(-0.2, 0.34, 0.17), (0.18, 0.44, 0.2)], 0.45),
    (89, [(-0.4, 0.2, 0.12), (0.05, 0.3, 0.15), (0.42, 0.18, 0.11)], 0.62),
]


def smooth_noise(shape, cells, rng):
    grid = torch.tensor(rng.random((1, 1, *[c + 1 for c in cells]), np.float32), device=DEVICE)
    return torch.nn.functional.interpolate(grid, size=shape, mode="trilinear", align_corners=True)[0, 0]


def fractal(shape, base, octaves, rng):
    total, weight = 0.0, 0.5
    for octave in range(octaves):
        cells = [max(2, round(n / base * 2**octave)) for n in shape]
        total = total + weight * smooth_noise(shape, cells, rng)
        weight *= 0.5
    return total


def pile_of_spheres(towers, spread, rng):
    """(x, y, z, radius) in units of the drawing's height; y grows upward from the belly."""
    aspect = WIDTH / HEIGHT
    balls = []

    def grow(center, radius, level):
        balls.append((*center, radius))
        if level == 0:
            return
        for _ in range({3: 16, 2: 11, 1: 7}[level]):
            way = rng.normal(size=3)
            way /= np.linalg.norm(way)
            way[1] = way[1] * 0.9 + 0.32
            size = radius * rng.uniform(0.34, 0.56)
            child = np.array(center) + way * radius * rng.uniform(0.72, 0.96)
            if child[1] < size * 0.25:
                continue
            grow(tuple(child), size, level - 1)

    for x, top, radius in towers:
        reach = top * 0.86
        height = radius * 0.55
        while True:
            taper = 1.0 - 0.32 * height / max(reach, 0.01)
            size = radius * taper * rng.uniform(0.86, 1.08)
            place = (
                x * aspect * 0.5 * 0.86 + rng.normal() * radius * 0.22,
                height,
                rng.normal() * radius * 0.25,
            )
            grow(place, size, 2)
            if height + size >= reach:
                break
            height = min(height + size * rng.uniform(0.62, 0.9), reach - size * 0.6 + 0.001)
    # The low shelf that ties the towers together.
    for _ in range(26):
        x = rng.uniform(-1, 1) * spread * aspect * 0.5 * 0.86
        edge = 1.0 - (abs(x) / (spread * aspect * 0.45)) ** 2
        size = rng.uniform(0.05, 0.11) * (0.5 + 0.7 * max(edge, 0.0))
        grow((x, size * rng.uniform(0.5, 1.1), rng.normal() * 0.13), size, 1)
    return torch.tensor(np.array(balls, np.float32), device=DEVICE)


def fill_volume(balls, rng):
    nx, ny, nz = WIDTH // STEP, HEIGHT // STEP, DEPTH // STEP
    unit = STEP / HEIGHT
    xs = (torch.arange(nx, device=DEVICE) + 0.5) * unit - WIDTH / HEIGHT / 2
    ys = (torch.arange(ny, device=DEVICE) + 0.5) * unit - 0.1
    zs = (torch.arange(nz, device=DEVICE) + 0.5) * unit - DEPTH / HEIGHT / 2
    inside = torch.full((nx, ny, nz), -1.0, device=DEVICE)
    # Each ball only touches its own box of voxels.
    for x, y, z, r in balls.tolist():
        reach = r + 0.14
        i0, i1 = [int(np.clip((v + WIDTH / HEIGHT / 2) / unit, 0, nx)) for v in (x - reach, x + reach)]
        j0, j1 = [int(np.clip((v + 0.1) / unit, 0, ny)) for v in (y - reach, y + reach)]
        k0, k1 = [int(np.clip((v + DEPTH / HEIGHT / 2) / unit, 0, nz)) for v in (z - reach, z + reach)]
        if i1 <= i0 or j1 <= j0 or k1 <= k0:
            continue
        away = torch.sqrt(
            (xs[i0:i1, None, None] - x) ** 2 + (ys[None, j0:j1, None] - y) ** 2 + (zs[None, None, k0:k1] - z) ** 2
        )
        box = inside[i0:i1, j0:j1, k0:k1]
        torch.maximum(box, r - away, out=box)
    broad = fractal((nx, ny, nz), 60, 3, rng) / 0.875
    rough = fractal((nx, ny, nz), 22, 4, rng) / 0.9375
    fine = fractal((nx, ny, nz), 7, 2, rng) / 0.75
    skin = inside + (broad - 0.5) * 0.12 + (rough - 0.5) * 0.1 + (fine - 0.5) * 0.028
    # The belly is flat and frays into wisps.
    belly = ys[None, :, None] - 0.02 + (broad - 0.5) * 0.2 + (rough - 0.5) * 0.12
    skin = torch.minimum(skin, belly * 0.5)
    # Crisp heads, soft where the big noise is low and near the belly.
    low = torch.clamp(1.0 - ys / 0.22, 0.0, 1.0)[None, :, None]
    softness = 0.012 + 0.05 * torch.clamp(0.62 - broad, 0.0, 1.0) * 2.0 + 0.045 * low
    return torch.clamp(skin / softness, 0.0, 1.0) * (0.45 + 1.1 * rough), unit


def passed(density, axis, forward):
    """Light left at each voxel after coming from the end (forward) or start of the axis."""
    if forward:
        thick = torch.flip(torch.cumsum(torch.flip(density, [axis]), axis), [axis])
    else:
        thick = torch.cumsum(density, axis)
    return thick


def scattered(thick):
    # Three octaves of scattering: the core goes dim, never black.
    return 0.6 * torch.exp(-thick) + 0.28 * torch.exp(-0.22 * thick) + 0.12 * torch.exp(-0.05 * thick)


def draw_cloud(seed, towers, spread):
    rng = np.random.default_rng(seed)
    density, unit = fill_volume(pile_of_spheres(towers, spread, rng), rng)
    light = density * unit * 36.0
    seen = density * unit * 70.0
    # The viewer stands at +z.
    before = passed(seen, 2, True) - seen
    share = torch.exp(-before) * (1.0 - torch.exp(-seen))
    alpha = share.sum(2)
    paths = [
        passed(light, 0, True), passed(light, 0, False),
        passed(light, 1, True), passed(light, 1, False),
        passed(light, 2, True), passed(light, 2, False),
    ]
    layers = [(scattered(path) * share).sum(2) / alpha.clamp(min=1e-4) for path in paths]
    above = paths[2]
    around = (torch.exp(-0.5 * above) + torch.exp(-0.5 * paths[0]) + torch.exp(-0.5 * paths[1])
              + torch.exp(-0.5 * paths[4])) / 4.0
    layers.append((around * share).sum(2) / alpha.clamp(min=1e-4))
    layers.append(alpha)
    image = torch.stack(layers)[None]
    image = spread_colors(image)
    image = torch.nn.functional.interpolate(image, size=(WIDTH, HEIGHT), mode="bicubic", align_corners=False)
    return image[0].clamp(0, 1).permute(2, 1, 0).flip(0).cpu().numpy()


def spread_colors(image):
    """Pushes the lit values out past the edge, so the filtered edge never picks up black."""
    alpha = image[:, 7:8]
    known = (alpha > 0.03).float()
    values = image[:, :7] * known
    for _ in range(24):
        total = torch.nn.functional.avg_pool2d(values, 3, 1, 1)
        weight = torch.nn.functional.avg_pool2d(known, 3, 1, 1)
        filled = total / weight.clamp(min=1e-4)
        fresh = ((known < 0.5) & (weight > 0)).float()
        values = values * (1 - fresh) + filled * fresh
        known = torch.maximum(known, fresh)
    mean = (image[:, :7] * alpha).sum((2, 3), keepdim=True) / alpha.sum((2, 3), keepdim=True)
    values = values * known + mean * (1 - known)
    return torch.cat([values, alpha], 1)


def main():
    out = sys.argv[1]
    atlas = np.zeros((HEIGHT * ROWS, WIDTH * COLUMNS, 8), np.float32)
    for index, cloud in enumerate(CLOUDS):
        column, row = index % COLUMNS, index // COLUMNS
        atlas[row * HEIGHT : (row + 1) * HEIGHT, column * WIDTH : (column + 1) * WIDTH] = draw_cloud(*cloud)
        print("cloud", index, flush=True)
    # A clear rim of a few pixels keeps neighbours from bleeding into each other in the mips.
    pixels = (atlas * 255 + 0.5).astype(np.uint8)
    Image.fromarray(pixels[..., [0, 1, 2, 3]], "RGBA").save(out + "/clouds_side.png")
    Image.fromarray(pixels[..., [4, 5, 6, 7]], "RGBA").save(out + "/clouds_deep.png")
    if "--preview" in sys.argv:
        sun = 0.5 * atlas[..., 0:1] + 0.55 * atlas[..., 2:3] + 0.1 * atlas[..., 4:5]
        sky = np.array([0.3, 0.55, 0.95])
        cloud = np.array([0.55, 0.62, 0.85]) * (0.55 + 0.6 * atlas[..., 6:7]) * (1 - sun) + np.array([1.05, 1.0, 0.94]) * sun
        view = sky * (1 - atlas[..., 7:8]) + cloud * atlas[..., 7:8]
        Image.fromarray((view.clip(0, 1) * 255).astype(np.uint8)).resize((2048, 512)).save(out + "/preview.jpg", quality=90)


main()
