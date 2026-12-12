"""Colab: quality check of one window of landmarks + JSON export. analisa.py <id> <first> <last> [tiles]"""
import json
import os
import sys

import cv2
import matplotlib
import numpy as np

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

ROOT = os.environ.get("MOCAP_DIR", "/content/mocap")
EDGES = [(11, 12), (11, 13), (13, 15), (12, 14), (14, 16), (11, 23), (12, 24), (23, 24), (23, 25), (25, 27),
         (24, 26), (26, 28), (27, 31), (28, 32), (16, 20), (16, 18), (15, 19), (15, 17), (0, 7), (0, 8)]
LIMBS = {"upperarm_L": (11, 13), "upperarm_R": (12, 14), "forearm_L": (13, 15), "forearm_R": (14, 16),
         "thigh_L": (23, 25), "thigh_R": (24, 26), "shin_L": (25, 27), "shin_R": (26, 28)}

name, first, last = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
tiles = int(sys.argv[4]) if len(sys.argv) > 4 else 10
data = np.load(f"{ROOT}/{name}.npz")
world, image, fps = data["world"][first:last + 1], data["image"][first:last + 1], float(data["fps"])
# MediaPipe world: x right, y down, z away -> plot space x right, y away, z up
points = np.stack([world[..., 0], world[..., 2], -world[..., 1]], axis=-1)

for limb, (a, b) in LIMBS.items():
    length = np.linalg.norm(points[:, a] - points[:, b], axis=1)
    print(f"{limb:11s} mean {length.mean():.3f} sd {length.std():.3f} min {length.min():.3f} max {length.max():.3f}")

hips = points[:, 23] - points[:, 24]
shoulders = points[:, 11] - points[:, 12]
hip_yaw = np.degrees(np.arctan2(hips[:, 1], hips[:, 0]))
shoulder_yaw = np.degrees(np.arctan2(shoulders[:, 1], shoulders[:, 0]))
image_side = np.sign(image[:, 23, 0] - image[:, 24, 0])
print("hip yaw", np.round(hip_yaw[::3]).astype(int).tolist())
print("shoulder-hip twist", np.round((shoulder_yaw - hip_yaw)[::3]).astype(int).tolist())
print("image L-R hip sign", image_side[::3].astype(int).tolist())
print("vis wrists", np.round(image[::3, 15, 3], 2).tolist(), np.round(image[::3, 16, 3], 2).tolist())

capture = cv2.VideoCapture(f"{ROOT}/videos/{name}.mp4")
capture.set(cv2.CAP_PROP_POS_FRAMES, first)
frames = [capture.read()[1] for _ in range(last - first + 1)]
picks = np.linspace(0, len(points) - 1, tiles).astype(int)
figure, axes = plt.subplots(4, tiles, figsize=(tiles * 1.9, 4 * 2.0))
views = (("camera", 0, 2, 1), ("side", 1, 2, 1), ("top", 0, 1, 1))

for column, index in enumerate(picks):
    frame = cv2.cvtColor(frames[index], cv2.COLOR_BGR2RGB)
    axes[0, column].imshow(frame)
    axes[0, column].set_title(f"{first + index}", fontsize=8)
    for row, (title, h, v, _) in enumerate(views, start=1):
        axis = axes[row, column]
        for a, b in EDGES:
            colour = "red" if a in (12, 14, 16, 24, 26, 28) or b in (12, 14, 16, 24, 26, 28) else "blue"
            axis.plot([points[index, a, h], points[index, b, h]], [points[index, a, v], points[index, b, v]], colour, lw=1.2)
        axis.set_xlim(-1, 1)
        axis.set_ylim(-1.1, 0.9)
        axis.set_aspect("equal")
        axis.set_xticks([])
        axis.set_yticks([])
        if column == 0:
            axis.set_ylabel(title, fontsize=8)
    axes[0, column].axis("off")

plt.tight_layout()
plt.savefig(f"{ROOT}/{name}_{first}_{last}.jpg", dpi=55)
json.dump({
    "source": name, "first_frame": first, "fps": fps, "size": data["size"].tolist(),
    "world": np.round(world, 4).tolist(), "image": np.round(image, 4).tolist(),
}, open(f"{ROOT}/{name}_{first}_{last}.json", "w"))
print("wrote", f"{ROOT}/{name}_{first}_{last}.jpg")
