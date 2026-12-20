"""The spell dragon as energy (owner, 19/12: "é energia, não um ser mesmo"): the same model as the solid dragon, with
data images that `dragon_body.gdshader` burns. Red = lines of light (rims of the scales, outlines of the plates),
green = how hot the inside burns, blue = white-hot spots (eyes, teeth).
"""

import numpy as np

import dragon_face as face
import dragon_skin as skin

smoothstep, mix = skin.smoothstep, skin.mix

MOUTH = (0.0, 0.03, 0.0)
TONGUE = (0.0, 0.35, 0.0)
TOOTH = (0.3, 0.75, 0.22)


def light(line: np.ndarray, heat: np.ndarray, spark: np.ndarray = None) -> np.ndarray:
    return np.stack((line, heat, np.zeros_like(line) if spark is None else spark), axis=-1)


def scales(around: np.ndarray, along: np.ndarray) -> np.ndarray:
    glow = np.zeros(around.shape + (3,))

    for offset in (0, 1, 2):
        covered, _, down, tint = skin.scale_layer(around / skin.BELLY_START * skin.SCALE_COLUMNS, along * skin.SCALE_ROWS, offset)
        heat = (0.12 + 0.5 * smoothstep(0.3, 1.0, down)) * (0.8 + 0.4 * tint)
        glow = np.where(covered[..., None], light(smoothstep(0.84, 0.93, down), heat), glow)

    return glow


def plates(around: np.ndarray, along: np.ndarray) -> np.ndarray:
    share = (around - skin.BELLY_START) / (1.0 - skin.BELLY_START)
    down = np.mod(along * skin.PLATE_ROWS + 0.22 * share * share, 1.0)

    return light(np.maximum(smoothstep(0.82, 0.92, down), 1.0 - smoothstep(0.02, 0.07, share)), 0.3 + 0.35 * down)


def crest(across: np.ndarray, up: np.ndarray) -> np.ndarray:
    """Flame strands: cooler at the root, burning at the tip."""
    strands = 0.5 + 0.5 * np.cos(across * np.pi * 6.0 + np.sin(up * 4.0) * 0.8)

    return light(strands**3 * (0.35 + 0.65 * up), 0.25 + 0.6 * up)


def body() -> np.ndarray:
    """Same layout as `dragon_skin.paint_body` (rows from v = 0 up)."""
    columns, rows = np.meshgrid((np.arange(skin.SIZE) + 0.5) / skin.SIZE, (np.arange(skin.SIZE) + 0.5) / skin.SIZE)
    around = columns / skin.BODY_SHARE
    glow = np.where((around > skin.BELLY_START)[..., None], plates(around, rows), scales(around, rows))
    fringe = crest((columns - skin.BODY_SHARE) / (1.0 - skin.BODY_SHARE), rows)

    return np.clip(np.where((around > 1.0)[..., None], fringe, glow), 0.0, 1.0)


# ---------------------------------------------------------------- head

def head(x: np.ndarray, y: np.ndarray, z: np.ndarray, crease: np.ndarray, fold: np.ndarray, hair: np.ndarray, horn: np.ndarray, mouth: tuple) -> np.ndarray:
    """Light of every raw vertex. `hair` and `horn`: masks; `mouth`: masks of the inside, the tongue and the teeth."""
    tip = smoothstep(0.15, 0.31, np.hypot(x, z - 0.62))
    rings = (0.5 + 0.5 * np.cos(z * 2.0 * np.pi / 0.012)) ** 4
    snarl = fold * smoothstep(0.645, 0.67, z)
    glow = light(np.clip(crease + 0.8 * snarl, 0.0, 1.0), 0.22 + 0.25 * smoothstep(0.55, 0.75, z) * (1.0 - crease))
    glow = mix(glow, light(0.6 * tip * tip, 0.15 + 0.75 * tip), hair)
    glow = mix(glow, light(rings * 0.8, 0.2 + 0.5 * smoothstep(0.84, 0.95, z)), horn)

    for value, mask in zip((MOUTH, TONGUE, TOOTH), mouth):
        glow = mix(glow, np.array(value) * np.ones_like(glow), mask)

    socket, eye, slit = face.eye_masks(x, y, z)
    glow = glow * (1.0 - socket)[:, None]

    return mix(glow, light(np.zeros_like(x), 1.0 - slit, 1.0 - slit), eye)


def head_image(glow: np.ndarray, shade: np.ndarray) -> np.ndarray:
    """The heat fades where the head is hollow (mouth corners, under the brow, between locks)."""
    made = np.clip(glow, 0.0, 1.0)
    made[..., 1] *= 0.25 + 0.75 * smoothstep(0.15, 0.85, shade.mean(axis=2))

    return made
