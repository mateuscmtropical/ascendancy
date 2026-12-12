"""Proposal for the slime of floor 1: `art/creatures/slime_blob/slime_blob.glb`, modelled here (no raw file).
See `creature_pipeline.py`. The slime in the game is still `build_slime.py`; this one waits for the owner.

A slime has to read as a slime: one dome of jelly with a flat foot, a small tip, no limbs, two eyes painted
on. (The first slime came from a generated model of a green jelly humanoid and read as a little man.) The mesh,
its UVs and its texture are made by `sculpt`; the skeleton is three bones up the middle, the first one starting
on the ground, so a squash keeps the foot planted.

Every clip keeps the jelly alive: squash and stretch at constant volume (`jelly`), the top arriving after the
bottom, every stop overshooting and wobbling out. Walk is a creep (lean and stretch, gather). Run is the hop
the game gives the hunting slime (`Creature.SLIME_HOPS_PER_SECOND` 2.5, one hop every 0.4 s; the game lifts the
body, the clip squashes on the landing and stretches in the air). Attack: 0.45 s squash (the game's warning
time), pounce, slam at 0.62 s, wobble out by 1.3 s. Death melts into a puddle.
"""

import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import creature_pipeline as pipeline  # noqa: E402
from creature_pipeline import pulse, ramp, wave  # noqa: E402

HEIGHT = 0.9
RADIUS = 0.5
WAIST = 0.3  # share of the height where the dome is widest
TIP = 0.1
SKIRT_LOBES = 5
SKIRT_DEPTH = 0.045
SEGMENTS = 56
RINGS = 30
TEXTURE = 512
EYE_ACROSS = 24.0  # degrees to each side of the nose
EYE_UP = 20.0  # degrees above the waist
EYE_SIZE = (8.0, 13.0)
WALK_SECONDS = 0.6
HOP_SECONDS = 0.4
PUDDLE_HEIGHT = 0.13
PUDDLE_SPREAD = 1.5


def profile(angle: float, around: float) -> tuple:
    """Radius and height of the dome at `angle` (-90 under the foot .. 90 at the tip, degrees), `around` it."""
    across, up = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    waist = WAIST * HEIGHT
    radius = RADIUS * across ** 0.8
    height = waist + (HEIGHT - TIP - waist) * up if up > 0.0 else waist - waist * (-up) ** 0.55
    height += TIP * pipeline.smooth((angle - 64.0) / 26.0)  # the tip: a soft point on a round dome
    lobes = pipeline.smooth((20.0 - angle) / 60.0)  # the foot spreads in a few uneven lobes

    return radius * (1.0 + SKIRT_DEPTH * lobes * math.cos(SKIRT_LOBES * around + 0.6)), height


def blob_mesh():
    """The dome as rings of quads with a fan at each pole; UVs: around the body across, foot to tip up, the
    nose (-Y) in the middle of the image."""
    edit = bmesh.new()
    uv_layer = edit.loops.layers.uv.new("UVMap")
    angles = [-90.0 + 180.0 * ring / RINGS for ring in range(RINGS + 1)]
    grid = {}

    for ring, angle in enumerate(angles):
        for segment in range(1 if ring in (0, RINGS) else SEGMENTS):
            around = 2.0 * math.pi * segment / SEGMENTS
            radius, height = profile(angle, around)
            # around = 0 is the back (+Y), half a turn is the nose
            grid[ring, segment] = edit.verts.new((radius * math.sin(around), radius * math.cos(around), height))

    for ring in range(RINGS):
        for segment in range(SEGMENTS):
            corners = [(ring, segment), (ring, segment + 1), (ring + 1, segment + 1), (ring + 1, segment)]
            corners = [corner for corner in corners if not (corner[0] in (0, RINGS) and corner[1] != segment)]
            face = edit.faces.new([grid[corner_ring, 0 if corner_ring in (0, RINGS) else column % SEGMENTS] for corner_ring, column in corners])

            for loop, (corner_ring, column) in zip(face.loops, corners):
                loop[uv_layer].uv = ((column + (0.5 if corner_ring in (0, RINGS) else 0.0)) / SEGMENTS, corner_ring / RINGS)

    bmesh.ops.recalc_face_normals(edit, faces=edit.faces)
    mesh = bpy.data.meshes.new("Slime")
    edit.to_mesh(mesh)
    edit.free()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))

    return mesh


def paint() -> np.ndarray:
    """The skin as an image (rows from the foot up): jelly green, darker at the foot and pale at the tip, a soft
    shine high on the brow, a few pale bubbles inside, two dark eyes with a glint."""
    around, up = np.meshgrid((np.arange(TEXTURE) + 0.5) / TEXTURE * 360.0 - 180.0, (np.arange(TEXTURE) + 0.5) / TEXTURE * 180.0 - 90.0)
    height = np.clip((up + 90.0) / 180.0, 0.0, 1.0)[..., None]
    low, middle, high = np.array((0.05, 0.36, 0.13)), np.array((0.2, 0.72, 0.26)), np.array((0.6, 0.97, 0.5))
    colour = np.where(height < 0.5, low + (middle - low) * height * 2.0, middle + (high - middle) * (height - 0.5) * 2.0)
    wide = np.cos(np.radians(up))  # a degree around the body is shorter near the tip
    random = np.random.default_rng(7)

    def spot(centre_around: float, centre_up: float, size: tuple) -> np.ndarray:
        apart = np.hypot((around - centre_around) * wide / size[0], (up - centre_up) / size[1])

        return np.clip((1.0 - apart) * 4.0, 0.0, 1.0)[..., None]

    for _ in range(26):
        size = random.uniform(1.5, 4.5)
        colour += 0.1 * spot(random.uniform(-180.0, 180.0), random.uniform(-35.0, 50.0), (size, size)) * (1.0 - colour)

    colour += 0.45 * np.clip(spot(-8.0, 52.0, (30.0, 13.0)) * 0.35, 0.0, 1.0) * (1.0 - colour)

    for side in (-1.0, 1.0):
        eye = spot(side * EYE_ACROSS, EYE_UP, EYE_SIZE)
        colour = colour * (1.0 - eye) + np.array((0.01, 0.05, 0.03)) * eye
        colour += spot(side * EYE_ACROSS - 2.5, EYE_UP + 5.0, (2.4, 3.4)) * (1.0 - colour)

    return np.concatenate([colour, np.ones((TEXTURE, TEXTURE, 1))], axis=2)


def sculpt(config: dict) -> None:
    """Leaves the scene as the pipeline's stage A does: `Source` and the game mesh with its material."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    name = config["species"].capitalize()
    game = bpy.data.objects.new(name, blob_mesh())
    image = bpy.data.images.new(f"T_{name}_BC", TEXTURE, TEXTURE, alpha=False)
    material = bpy.data.materials.new(f"M_{name}")

    image.pixels.foreach_set(paint().astype(np.float32).ravel())
    image.pack()
    material.use_nodes = True
    nodes = material.node_tree.nodes
    shader = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    # wet and a little lit from inside: the nearest an opaque skin gets to jelly
    material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Emission Color"])
    shader.inputs["Emission Strength"].default_value = 0.3
    shader.inputs["Roughness"].default_value = 0.18
    shader.inputs["Metallic"].default_value = 0.0
    game.data.materials.append(material)
    bpy.context.scene.collection.objects.link(game)
    source = game.copy()
    source.name = "Source"
    bpy.context.scene.collection.objects.link(source)
    pipeline.say("MESH", {"triangles": sum(len(polygon.vertices) - 2 for polygon in game.data.polygons), "vertices": len(game.data.vertices)})


def jelly(height: float) -> tuple:
    """Scale of an upright bone squashed to `height` of itself, widening so the volume stays."""
    width = 1.0 / math.sqrt(height)

    return (width, height, width)


def wobble(time: float, start: float, period: float, fade: float) -> float:
    """A spring let go at `start`: swings with `period` and dies out in about `fade` seconds."""
    if time < start:
        return 0.0

    return math.exp(-3.0 * (time - start) / fade) * math.sin(2.0 * math.pi * (time - start) / period)


def idle(time: float) -> dict:
    breath = wave(time, 1.2)
    late = wave(time, 1.2, -0.15)
    sway = wave(time, 2.4)

    return {
        "hips": {"scale": jelly(1.0 - 0.05 * breath)},
        "spine": {"rot": (0.0, 0.0, 3.0 * sway), "scale": jelly(1.0 + 0.04 * late)},
        "head": {"rot": (4.0 * late, 0.0, 5.0 * wave(time, 2.4, -0.12)), "scale": jelly(1.0 + 0.04 * wave(time, 1.2, -0.3))},
    }


def walk(time: float) -> dict:
    """Creep: the body leans and stretches forward, then the foot gathers under it and it bunches up."""
    reach = wave(time, WALK_SECONDS)
    late = wave(time, WALK_SECONDS, -0.15)
    later = wave(time, WALK_SECONDS, -0.28)

    return {
        "hips": {"loc": (0.0, -0.04 * reach, 0.0), "scale": jelly(1.0 - 0.14 * reach)},
        "spine": {"rot": (-12.0 * late, 0.0, 0.0), "scale": jelly(1.0 + 0.06 * late)},
        "head": {"rot": (-10.0 * later, 0.0, 4.0 * wave(time, WALK_SECONDS, 0.1)), "scale": jelly(1.0 + 0.05 * later)},
    }


def run(time: float) -> dict:
    """One hop of the hunting slime: lands flat at 0 s, springs, stretches in the air at 0.2 s, gathers."""
    air = 0.5 - 0.5 * math.cos(2.0 * math.pi * time / HOP_SECONDS)
    late = 0.5 - 0.5 * math.cos(2.0 * math.pi * (time / HOP_SECONDS - 0.12))
    later = 0.5 - 0.5 * math.cos(2.0 * math.pi * (time / HOP_SECONDS - 0.22))

    return {
        "hips": {"scale": jelly(0.66 + 0.58 * air)},
        "spine": {"rot": (8.0 - 16.0 * late, 0.0, 0.0), "scale": jelly(0.94 + 0.14 * late)},
        "head": {"rot": (10.0 - 18.0 * later, 0.0, 0.0), "scale": jelly(0.9 + 0.22 * later)},
    }


def attack(time: float) -> dict:
    """Pounce: squashes down (0-0.45 s), springs up and forward, slams flat at 0.62 s, wobbles out."""
    coil = ramp(time, 0.0, 0.32) * (1.0 - ramp(time, 0.43, 0.5))
    rise = pulse(time, 0.43, 0.53, 0.62)
    slam = ramp(time, 0.58, 0.63) * (1.0 - ramp(time, 0.75, 1.1))
    ring = wobble(time, 0.63, 0.22, 0.5)
    reach = ramp(time, 0.43, 0.6) * (1.0 - ramp(time, 0.85, 1.25))
    shiver = coil * wave(time, 0.09)

    return {
        "hips": {"loc": (0.0, 0.05 * coil - 0.42 * reach, 0.3 * rise), "rot": (-26.0 * rise, 0.0, 0.0),
                 "scale": jelly(1.0 - 0.42 * coil + 0.4 * rise - 0.45 * slam + 0.12 * ring)},
        "spine": {"rot": (14.0 * coil - 14.0 * rise - 8.0 * slam + 6.0 * ring, 0.0, 2.0 * shiver)},
        "head": {"rot": (12.0 * coil - 16.0 * rise - 12.0 * slam - 10.0 * ring, 0.0, 3.0 * shiver), "scale": jelly(1.0 + 0.2 * rise - 0.1 * slam + 0.1 * ring)},
    }


def hit(time: float) -> dict:
    """The blow dents the jelly backwards and it rings back and forth twice."""
    dent = ramp(time, 0.0, 0.06) * (1.0 - ramp(time, 0.08, 0.2))
    ring = wobble(time, 0.1, 0.18, 0.3) * (1.0 - ramp(time, 0.38, 0.5))
    late = wobble(time, 0.13, 0.18, 0.3) * (1.0 - ramp(time, 0.38, 0.5))

    return {
        "hips": {"loc": (0.0, 0.07 * dent - 0.02 * ring, 0.0), "scale": jelly(1.0 - 0.2 * dent + 0.1 * ring)},
        "spine": {"rot": (12.0 * dent - 8.0 * ring, 0.0, 0.0)},
        "head": {"rot": (15.0 * dent - 12.0 * late, 0.0, 0.0), "scale": jelly(1.0 + 0.12 * dent - 0.08 * late)},
    }


def death(time: float) -> dict:
    """Shudders, loses its shape from the top down and melts into a puddle; still from 1.25 s on."""
    shudder = pulse(time, 0.0, 0.1, 0.45) * wave(time, 0.12)
    droop = ramp(time, 0.15, 0.7)
    melt = ramp(time, 0.3, 1.2)
    flat = 1.0 - (1.0 - PUDDLE_HEIGHT) * melt
    spread = 1.0 + (PUDDLE_SPREAD - 1.0) * melt

    return {
        "hips": {"loc": (0.02 * shudder, 0.0, 0.0), "rot": (0.0, 0.0, 3.0 * shudder), "scale": (spread, flat, spread)},
        "spine": {"rot": (-14.0 * droop * (1.0 - melt), 0.0, 5.0 * shudder), "scale": jelly(1.0 - 0.2 * droop * (1.0 - melt))},
        "head": {"rot": (-34.0 * droop * (1.0 - melt), 0.0, 10.0 * droop * (1.0 - melt)), "scale": jelly(1.0 - 0.3 * droop)},
    }


def death_burst(time: float) -> dict:
    """The blow squashes it flat, it springs back taller than it was, quivering, cannot hold and bursts: it slaps
    down into a wide puddle that rings twice and draws in a little. Still from 1.4 s on."""
    squash = pulse(time, 0.0, 0.08, 0.24)
    swell = pulse(time, 0.14, 0.36, 0.56)
    quiver = swell * wave(time, 0.07)
    burst = ramp(time, 0.5, 0.62)
    ring = wobble(time, 0.62, 0.22, 0.5)
    height = (1.0 - 0.4 * squash + 0.3 * swell + 0.03 * quiver) * (1.0 - (1.0 - PUDDLE_HEIGHT) * burst) + 0.05 * ring
    spread = min(1.0 / math.sqrt(height), PUDDLE_SPREAD + 0.35 - 0.35 * ramp(time, 0.7, 1.4)) + 0.08 * ring

    return {
        "hips": {"loc": (0.02 * quiver, 0.06 * squash, 0.0), "rot": (8.0 * squash, 0.0, 4.0 * quiver), "scale": (spread, height, spread)},
        "spine": {"rot": (10.0 * squash * (1.0 - burst), 0.0, 5.0 * quiver), "scale": jelly(1.0 + 0.15 * swell * (1.0 - burst))},
        "head": {"rot": (16.0 * squash - 10.0 * swell * (1.0 - burst), 0.0, 8.0 * quiver), "scale": jelly(1.0 + 0.2 * swell * (1.0 - burst) - 0.3 * burst)},
    }


def death_thrown(time: float) -> dict:
    """Knocked over backwards: the top is thrown back and stretches after it, the whole body tips over and slaps
    down behind where it stood, then the heap levels out, ringing, and melts. Still from 1.5 s on."""
    tip = ramp(time, 0.0, 0.4)
    flail = pulse(time, 0.0, 0.2, 0.5)
    slap = pulse(time, 0.38, 0.46, 0.7)
    melt = ramp(time, 0.4, 1.05)
    ring = wobble(time, 0.44, 0.24, 0.6)
    height = (1.0 - 0.3 * slap) * (1.0 - (1.0 - PUDDLE_HEIGHT) * melt) + 0.04 * ring * (1.0 - melt)
    spread = 1.0 + (PUDDLE_SPREAD - 1.0) * melt + 0.12 * slap
    lean = tip * (1.0 - ramp(time, 0.72, 1.15))

    return {
        "hips": {"loc": (0.0, 0.3 * tip, 0.0), "rot": (72.0 * lean, 0.0, 3.0 * ring), "scale": (spread, height, spread)},
        "spine": {"rot": (16.0 * flail - 10.0 * ring * (1.0 - melt), 0.0, 0.0), "scale": jelly(1.0 + 0.2 * flail - 0.15 * slap)},
        "head": {"rot": (26.0 * flail - 16.0 * ring * (1.0 - melt), 0.0, 6.0 * ring), "scale": jelly(1.0 + 0.25 * flail - 0.3 * melt)},
    }


CONFIG = {
    "species": "slime_blob",
    "sculpt": sculpt,
    "cut_z": 0.0,  # nothing to cut: says the numbers are in
    "review_span": 1.6,
    "bones": [
        ("root", None, (0, 0, 0), (0, -0.2, 0)),
        ("hips", "root", (0, 0, 0.0), (0, 0, 0.3)),
        ("spine", "hips", (0, 0, 0.3), (0, 0, 0.56)),
        ("head", "spine", (0, 0, 0.56), (0, 0, HEIGHT)),
    ],
    "legs": {},
    "weight_smooth": 12,  # wide soft blends between the three bones: jelly has no joints
    "clips": {"Idle": (2.4, idle), "Walk": (WALK_SECONDS, walk), "Run": (HOP_SECONDS, run), "Attack": (1.3, attack), "Hit": (0.5, hit), 
              "Death": (1.4, death), "Death_B": (1.5, death_burst), "Death_C": (1.6, death_thrown)},
}

if __name__ == "__main__":
    pipeline.build(CONFIG)
