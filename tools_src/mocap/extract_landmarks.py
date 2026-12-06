"""Colab job: MediaPipe Pose Landmarker (heavy) on every frame of each video in /content/mocap/videos.

Writes <id>.npz (image + world landmarks per frame, fps) and a candidate sheet of fast sword-hand swings.
"""
import glob
import os
import sys

import cv2
import mediapipe as mp
import numpy as np
from mediapipe.tasks import python as mp_python
from mediapipe.tasks.python import vision

ROOT = os.environ.get("MOCAP_DIR", "/content/mocap")
MODEL = f"{ROOT}/pose_landmarker_heavy.task"
EDGES = [(11, 12), (11, 13), (13, 15), (12, 14), (14, 16), (11, 23), (12, 24), (23, 24), (23, 25), (25, 27),
         (24, 26), (26, 28), (27, 31), (28, 32), (15, 19), (16, 20), (0, 11), (0, 12)]


def landmarks_of(path):
    options = vision.PoseLandmarkerOptions(
        base_options=mp_python.BaseOptions(model_asset_path=MODEL),
        running_mode=vision.RunningMode.VIDEO, num_poses=1,
        min_pose_detection_confidence=0.3, min_tracking_confidence=0.3,
    )
    capture = cv2.VideoCapture(path)
    fps = capture.get(cv2.CAP_PROP_FPS)
    image_points, world_points, size = [], [], None

    with vision.PoseLandmarker.create_from_options(options) as landmarker:
        index = 0
        while True:
            ok, frame = capture.read()
            if not ok:
                break
            size = frame.shape[1], frame.shape[0]
            rgb = mp.Image(image_format=mp.ImageFormat.SRGB, data=cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))
            result = landmarker.detect_for_video(rgb, int(index * 1000 / fps))
            if result.pose_landmarks:
                image_points.append([[p.x, p.y, p.z, p.visibility] for p in result.pose_landmarks[0]])
                world_points.append([[p.x, p.y, p.z] for p in result.pose_world_landmarks[0]])
            else:
                image_points.append(np.full((33, 4), np.nan).tolist())
                world_points.append(np.full((33, 3), np.nan).tolist())
            index += 1

    return fps, size, np.array(image_points, np.float32), np.array(world_points, np.float32)


def swing_events(image, world, fps):
    """Frames where a wrist sweeps fast across the body, per hand: (peak frame, hand, lateral sweep, speed)."""
    events = []
    hips_l, hips_r = world[:, 23], world[:, 24]
    lateral = hips_l - hips_r
    lateral /= np.linalg.norm(lateral, axis=1, keepdims=True) + 1e-9
    centre = (hips_l + hips_r) / 2
    window = max(1, int(fps * 0.25))

    for hand, wrist_index in (("R", 16), ("L", 15)):
        side = np.nan_to_num(((world[:, wrist_index] - centre) * lateral).sum(axis=1))
        speed = np.nan_to_num(np.linalg.norm(np.diff(image[:, wrist_index, :2], axis=0), axis=1)) * fps
        for peak in range(window, len(speed) - window):
            if speed[peak] == speed[peak - window:peak + window].max() and speed[peak] > 0.6:
                sweep = side[min(len(side) - 1, peak + window)] - side[peak - window]
                events.append((peak, hand, float(sweep), float(speed[peak])))

    return sorted(events, key=lambda event: -event[3])


def draw(frame, points, label):
    height, width = frame.shape[:2]
    for a, b in EDGES:
        if np.isnan(points[a, 0]) or np.isnan(points[b, 0]):
            continue
        colour = (0, 0, 255) if (a % 2 == 0 and a > 10) else (255, 128, 0)
        cv2.line(frame, (int(points[a, 0] * width), int(points[a, 1] * height)),
                 (int(points[b, 0] * width), int(points[b, 1] * height)), colour, 2)
    cv2.putText(frame, label, (8, 28), cv2.FONT_HERSHEY_SIMPLEX, 0.9, (0, 255, 255), 2)
    return frame


def sheet(path, image, events, fps, out):
    capture = cv2.VideoCapture(path)
    frames = []
    while True:
        ok, frame = capture.read()
        if not ok:
            break
        frames.append(frame)
    rows = []
    offsets = np.linspace(-0.6, 0.6, 9)
    for peak, hand, sweep, speed in events[:10]:
        tiles = []
        for offset in offsets:
            index = int(np.clip(peak + offset * fps, 0, len(frames) - 1))
            tile = draw(frames[index].copy(), image[index], f"{index} {hand} {sweep:+.2f}")
            tiles.append(cv2.resize(tile, (200, int(200 * tile.shape[0] / tile.shape[1]))))
        rows.append(np.hstack(tiles))
    if rows:
        cv2.imwrite(out, np.vstack(rows), [cv2.IMWRITE_JPEG_QUALITY, 70])


if __name__ == "__main__":
    for path in sorted(glob.glob(f"{ROOT}/videos/*.mp4")):
        name = os.path.splitext(os.path.basename(path))[0]
        fps, size, image, world = landmarks_of(path)
        np.savez_compressed(f"{ROOT}/{name}.npz", fps=fps, size=size, image=image, world=world)
        events = swing_events(image, world, fps)
        print(name, "fps", fps, "frames", len(image), "size", size, "missing", int(np.isnan(image[:, 0, 0]).sum()))
        for event in events[:20]:
            print("  event", event)
        sheet(path, image, events, fps, f"{ROOT}/{name}_eventos.jpg")
    sys.stdout.flush()
