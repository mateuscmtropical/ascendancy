"""Side-by-side proof of a captured clip: source video frames next to our character in the baked clip, seen from the
source camera's direction and from behind (the game camera), rendered on the CPU with Workbench.

Runs on Blender's Python (bpy module or `blender -b --factory-startup -P`) with opencv installed in it:
  MOCAP_DIR=<folder with videos/<id>.mp4> python tools_src/mocap/review_sheet.py <clip> <out.jpg> [source frames...]
The clip is read from art/animations/melee.glb and its source window from MOCAP_CLIPS (build_melee_animations.py).
The blade is drawn as a bar from the sword hand along the hand's turn of the rest blade (forward on the T-pose,
WeaponHands.MAIN_GRIP_BASIS); the buckler as a disc on the shield hand.
"""

import math
import os
import sys
import tempfile
from pathlib import Path

import bpy
import cv2
import numpy as np
from mathutils import Matrix, Vector

PROJECT_DIR = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT_DIR / "tools_src"))

import mocap_retarget  # noqa: E402
from build_melee_animations import MOCAP_CLIPS, MOCAP_DIR, OUTPUT_PATH, RIG_SOURCE  # noqa: E402

VIDEO_DIR = Path(os.environ.get("MOCAP_DIR", ".")) / "videos"
TILE = 300
BLADE_LENGTH = 0.62
GRIP_OFFSET = 0.06
BUCKLER_RADIUS = 0.17
# camera distance (orthographic scale) and height of the views
VIEW_SCALE = 2.6
VIEW_HEIGHT = 1.0
BEHIND_TURN_DEGREES = 20.0


def import_objects(path: Path) -> set:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))

    return set(bpy.data.objects) - before


def add_camera(direction: Vector) -> bpy.types.Object:
    camera = bpy.data.objects.new("View", bpy.data.cameras.new("View"))
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = VIEW_SCALE
    bpy.context.scene.collection.objects.link(camera)
    camera.location = Vector((0.0, 0.0, VIEW_HEIGHT)) - direction.normalized() * 6.0
    camera.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    return camera


def add_prop(name: str, mesh_maker) -> bpy.types.Object:
    mesh_maker()
    prop = bpy.context.active_object
    prop.name = name

    return prop


def place_weapons(armature, blade, buckler) -> None:
    to_world = armature.matrix_world
    sword_hand = armature.pose.bones["hand_r"]
    rest = armature.data.bones["hand_r"].matrix_local.to_3x3()
    turn = sword_hand.matrix.to_3x3() @ rest.inverted()
    direction = (to_world.to_3x3() @ turn @ mocap_retarget.FORWARD).normalized()
    hand = to_world @ sword_hand.head
    blade.matrix_world = Matrix.Translation(hand + direction * (GRIP_OFFSET + BLADE_LENGTH / 2)) @ (
        direction.to_track_quat("Z", "X").to_matrix().to_4x4()
    )
    shield_hand = armature.pose.bones["hand_l"]
    face = (to_world.to_3x3() @ shield_hand.matrix.to_3x3() @ armature.data.bones["hand_l"].matrix_local.to_3x3().inverted()
            @ mocap_retarget.FORWARD).normalized()
    buckler.matrix_world = Matrix.Translation(to_world @ shield_hand.head + face * 0.05) @ (
        face.to_track_quat("Z", "Y").to_matrix().to_4x4()
    )


def render(path: str) -> np.ndarray:
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)

    return cv2.imread(path)


def source_tile(capture, frame: int, label: str) -> np.ndarray:
    capture.set(cv2.CAP_PROP_POS_FRAMES, frame)
    image = capture.read()[1]
    height, width = image.shape[:2]
    side = int(height * 0.9)

    return label_tile(cv2.resize(image[height - side:, (width - side) // 2:(width + side) // 2], (TILE, TILE)), label)


def label_tile(tile: np.ndarray, label: str) -> np.ndarray:
    cv2.putText(tile, label, (6, 22), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 140, 255), 2)

    return tile


def setup_scene() -> None:
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = TILE
    scene.render.resolution_y = TILE
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "OBJECT"
    scene.display.shading.show_shadows = True
    scene.render.fps = 30


def main(clip: str, out: str, picks: list) -> None:
    spec = MOCAP_CLIPS[clip]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup_scene()
    character = import_objects(RIG_SOURCE)
    armature = next(item for item in character if item.type == "ARMATURE")
    clips = import_objects(OUTPUT_PATH)
    action = bpy.data.actions[clip]

    for item in clips:
        bpy.data.objects.remove(item, do_unlink=True)

    armature.animation_data_create()
    armature.animation_data.action = action
    armature.animation_data.action_slot = action.slots[0]
    blade = add_prop("Blade", lambda: bpy.ops.mesh.primitive_cylinder_add(radius=0.012, depth=BLADE_LENGTH))
    buckler = add_prop("Buckler", lambda: bpy.ops.mesh.primitive_cylinder_add(radius=BUCKLER_RADIUS, depth=0.03))
    blade.color = (0.9, 0.2, 0.1, 1.0)
    buckler.color = (0.2, 0.4, 0.9, 1.0)

    landmarks = mocap_retarget.load_landmarks(str(MOCAP_DIR / spec["file"]))
    points = mocap_retarget.to_rig_space(landmarks["world"], spec["mirrored"])
    yaw = mocap_retarget.facing_yaw(points) + spec["yaw"]
    # MediaPipe's camera looks along its +z, the rig's +Y before the turn
    source_view = Vector(mocap_retarget.turned(np.array([[[0.0, 1.0, 0.0]]]), yaw)[0, 0])
    behind = Matrix.Rotation(math.radians(BEHIND_TURN_DEGREES), 3, "Z") @ Vector((0.0, -1.0, -0.25))
    cameras = {"source": add_camera(source_view), "behind": add_camera(behind)}
    capture = cv2.VideoCapture(str(VIDEO_DIR / f"{landmarks['source']}.mp4"))
    picks = picks or list(np.linspace(spec["source_keys"][0], spec["source_keys"][-1], 8).astype(int))
    rows = {"video": [], "source": [], "behind": []}
    scratch = tempfile.mkdtemp()

    for frame in picks:
        clip_frame = float(np.interp(frame, spec["source_keys"], spec["clip_keys"]))
        bpy.context.scene.frame_set(int(clip_frame), subframe=clip_frame - int(clip_frame))
        place_weapons(armature, blade, buckler)
        rows["video"].append(source_tile(capture, frame, f"video {frame}"))

        for view, camera in cameras.items():
            bpy.context.scene.camera = camera
            tile = render(os.path.join(scratch, f"{view}_{frame}.png"))
            rows[view].append(label_tile(tile, f"{view} {clip_frame / 30:.2f}s"))

    sheet = np.vstack([np.hstack(tiles) for tiles in rows.values()])
    cv2.imwrite(out, sheet, [cv2.IMWRITE_JPEG_QUALITY, 72])
    print("WROTE", out)


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    main(arguments[0], arguments[1], [int(value) for value in arguments[2:]])
