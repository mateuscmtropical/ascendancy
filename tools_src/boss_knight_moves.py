"""The clips of the forsworn knight (features/floor/knight_model.tscn): art/animations/boss_knight.glb.

Same channels and solver as the hero's two-handed clips (sword_rig.py). The first phase fights with two daggers
(knight_dagger_moves.py), the second with a great sword (knight_sword_moves.py) and the third with both, changing
within a chain; knight_chains.py says what runs into what.

Usage:
  blender -b --factory-startup -P tools_src/boss_knight_moves.py [-- --review <folder> [clip...]]
"""

import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_melee_animations as melee  # noqa: E402
import knight_chains as chains  # noqa: E402
import knight_dagger_moves as daggers  # noqa: E402
import knight_rig  # noqa: E402
import knight_sword_moves as sword  # noqa: E402
import sword_review  # noqa: E402
import sword_rig  # noqa: E402
from sword_rig import DUAL, TWO_HANDS  # noqa: E402

OUTPUT_PATH = melee.PROJECT_DIR / "art" / "animations" / "boss_knight.glb"
WEAPON = "espada_renegada"
CLIPS = {**daggers.CLIPS, **sword.CLIPS, **sword.SWAP_CLIPS}
CUTS = daggers.CUTS | sword.CUTS
LINKED = {chains.name_of(clip, before): (clip, before) for before, clips in chains.FOLLOWS.items() for clip in clips}
NAMES = (*CLIPS, *daggers.CARRIED, *LINKED)


def hold_of(clip: str) -> str:
    return TWO_HANDS if clip in sword.CLIPS else DUAL


def holds_sword_after(clip: str) -> bool:
    return hold_of(clip) == TWO_HANDS or clip == "drawn_judgement"


def bake(character, library, fingers: dict) -> knight_rig.KnightRig:
    rig = knight_rig.KnightRig(character, fingers)
    rig.blade_length = sword.BLADE_LENGTH

    for name, (step, arms) in daggers.CARRIED.items():
        frames = melee.library_frames(character, {melee.GRIP_SOURCE.name: library}, melee.GRIP_SOURCE.name, step)
        reshape = melee.RESHAPE_BY_ACTION.get(step)
        frames = [reshape(character, frame) for frame in frames] if reshape else frames
        sword_rig.bake(rig, name, [(0, arms), (len(frames) - 1, arms)], frames, hold=DUAL)
        rig.finish(name)

    for name, keys in CLIPS.items():
        rig.holds = sword.HOLDS.get(name, ())
        rig.floor_keys = sword.floor_keys(name)
        sword_rig.bake(rig, name, keys, cut=name in CUTS, hold=hold_of(name), pinned=chains.pins(name))
        rig.finish(name, chains.pins(name))

    rig.holds = ()

    for name, (clip, before) in LINKED.items():
        bake_link(rig, name, clip, before)

    return rig


def bake_link(rig, name: str, clip: str, before: str) -> None:
    """The short clip that takes him from where `before` stopped to the wound-up pose of `clip`."""
    join, stop = chains.FRAMES[clip][0], chains.FRAMES[before][1]
    start = chains.pose_at(before, CLIPS[before], stop, before in CUTS)
    end = chains.pose_at(clip, CLIPS[clip], join, clip in CUTS)
    start = sword.on_hilt(start) if holds_sword_after(before) and hold_of(clip) == DUAL else start
    last = join - chains.LINKS.get(clip, 0)
    rig.floor_keys = sword.PULLED_OUT if before in sword.PLANTED_CLIPS else sword.SCRAPING

    sword_rig.bake(
        rig, name, chains.link_keys(start, end, last), cut=clip in CUTS, hold=hold_of(clip), pinned=(last,), leads_with_edge=False,
    )
    rig.finish(
        name, start=rig.clips[before][round(stop * sword_rig.SUBSTEPS)], end=rig.clips[clip][round(join * sword_rig.SUBSTEPS)],
    )


def hold_his_weapons() -> None:
    """The working sheets with his weapons in the hands, not the hero's."""
    _, basis, offset = sword_review.HELD["espada_curta"]
    mirrored = Matrix(((0.0, 0.0, -1.0), (-1.0, 0.0, 0.0), (0.0, 1.0, 0.0)))
    sword_review.HELD.clear()
    sword_review.HELD[WEAPON] = ("hand_r", basis, offset)
    sword_review.HELD[daggers.WEAPON] = ("hand_r", basis, offset)
    sword_review.HELD[daggers.WEAPON + ":off"] = ("hand_l", mirrored, Vector((-offset.x, offset.y, offset.z)))


def is_put_away(clip: str, frame: float, weapon: str) -> bool:
    """Whether the weapon is out of the hands then: each clip has its own, and the change of weapon has both."""
    is_sword = weapon == WEAPON

    if clip in (daggers.DRAW_CLIP, "drawn_judgement"):
        away, out = sword.SWAPS.get(clip, (daggers.DAGGERS_AWAY, daggers.SWORD_OUT))

        return frame < out if is_sword else frame > away

    if clip == "drawn_fangs":
        away, out = sword.SWAPS[clip]

        return frame > away if is_sword else frame < out

    return is_sword == (hold_of(clip) == DUAL)


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = melee.FRAMES_PER_SECOND
    character = melee.import_armature(melee.RIG_SOURCE)
    library = melee.import_armature(melee.GRIP_SOURCE)
    library.animation_data_create()
    finger_grip = melee.grip_fingers(character, library)
    melee.reset_pose(character)
    character.animation_data_create()
    character.animation_data.action = None
    bake(character, library, finger_grip)
    melee.reset_pose(character)

    if "--review" in arguments:
        at = arguments.index("--review")
        names = arguments[at + 2 :] or list(sword.CLIPS)
        body = melee.import_armature(melee.PROJECT_DIR / "art" / "bosses" / "forsworn_knight.glb")
        body.animation_data_create()
        lasts = {name: int(bpy.data.actions[name].frame_range[1]) for name in names}
        hold_his_weapons()
        frames = {name: [round(last * tile / 11) for tile in range(12)] for name, last in lasts.items()}
        sword_review.render(body, frames, arguments[at + 1], hides=is_put_away)
        sys.exit(0)

    for action in list(bpy.data.actions):
        if action.name not in NAMES:
            bpy.data.actions.remove(action)

    melee.OUTPUT_PATH = OUTPUT_PATH
    melee.export_clips(character)
    print("WROTE", OUTPUT_PATH)
