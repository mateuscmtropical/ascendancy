"""Bake Volt Snap from the project's Quick Cast rig and poses. Requires NumPy."""

import json
import struct
import sys
from pathlib import Path

import numpy as np

folder = Path(__file__).resolve().parents[1] / "art/animations"
source = Path(sys.argv[1]) if len(sys.argv) > 1 else folder / "quick_cast.glb"
raw = source.read_bytes()
end = 20 + struct.unpack_from("<I", raw, 12)[0]
doc = json.loads(raw[20:end])
data = raw[end + 8 :]
clips = {a["name"]: a for a in doc["animations"]}
views, accessors, output = [], [], bytearray()


def read(index):
    acc = doc["accessors"][index]
    offset = doc["bufferViews"][acc["bufferView"]].get("byteOffset", 0) + acc.get(
        "byteOffset", 0
    )
    return np.frombuffer(
        data,
        "<f",
        acc["count"] * {"MAT4": 16, "VEC3": 3, "VEC4": 4}[acc["type"]],
        offset,
    ).reshape(acc["count"], -1)


def add(values, kind):
    blob = np.array(values, "<f").tobytes()
    acc = dict(bufferView=len(views), componentType=5126, count=len(values), type=kind)
    if kind == "SCALAR":
        acc.update(min=[0], max=[float(values[-1])])
    accessors.append(acc)
    views.append(dict(buffer=0, byteOffset=len(output), byteLength=len(blob)))
    output.extend(blob)
    return len(views) - 1


for skin in doc["skins"]:
    skin["inverseBindMatrices"] = add(read(skin["inverseBindMatrices"]), "MAT4")

# 60 Hz. Curl across the body, jab from the elbow at frame 9, recoil,
# catch the wrist again and ease back into guard. Keep the legs under the hips.
timeline = np.arange(43)
times = add(timeline / 60, "SCALAR")
doc["animations"] = []
for name, suffix in [
    (name, suffix)
    for name in ("Snap", "Return", "Break", "Gather")
    for suffix in ("", "_Free")
]:
    poses = [
        clips[name + suffix]
        for name in ("Dart_Out", "Gust_Push", "Dart_In", "Frost_Down", "Gust_Sweep")
    ]
    anim = dict(name=name + suffix, channels=[], samplers=[])
    for i, channel in enumerate(poses[0]["channels"]):
        target = channel["target"]
        if target["path"] == "scale":
            continue
        bone = doc["nodes"][target["node"]]["name"]
        tracks = [
            read(a["samplers"][a["channels"][i]["sampler"]]["output"]) for a in poses
        ]
        wind, jab, catch, drop, sweep = tracks
        keys = [wind[0], wind[3], jab[9], catch[6], jab[12], jab[23], jab[-1]]
        if name == "Return":
            # Open from the outside, fold back across the chest and settle.
            keys = [jab[0], catch[3], wind[6], jab[10], catch[10], catch[16], jab[-1]]
        if name == "Break":
            keys = [sweep[0], drop[4], drop[12], drop[16], drop[18], drop[19], jab[-1]]
        if name == "Gather":
            keys = [jab[0], wind[1], drop[1], drop[2], drop[3], drop[3], drop[3]]
        if name in ("Snap", "Return") and (
            bone.endswith(("_l", "_r"))
            and bone.startswith(("thigh", "calf", "foot", "ball"))
            or bone == "pelvis"
        ):
            keys = (
                [jab[n] for n in (0, 3, 9, 8, 10, 25, 48)]
                if name == "Snap"
                else [catch[n] for n in (0, 3, 6, 8, 10, 20, 36)]
            )
        keys = np.array(keys)
        rotation = target["path"] == "rotation"
        if rotation:
            for k in range(1, len(keys)):
                if keys[k] @ keys[k - 1] < 0:
                    keys[k] *= -1
        values = np.stack(
            [np.interp(timeline, [0, 4, 9, 13, 17, 24, 42], col) for col in keys.T], 1
        )
        if rotation:
            values /= np.linalg.norm(values, axis=1, keepdims=True)
        anim["channels"].append(dict(sampler=len(anim["samplers"]), target=target))
        anim["samplers"].append(
            dict(input=times, output=add(values, "VEC4" if rotation else "VEC3"))
        )
    doc["animations"].append(anim)

doc.update(
    accessors=accessors, bufferViews=views, buffers=[dict(byteLength=len(output))]
)
header = json.dumps(doc, separators=(",", ":")).encode()
header += b" " * (-len(header) % 4)
(folder / "volt_snap.glb").write_bytes(
    struct.pack(
        "<4sIII4s", b"glTF", 2, 28 + len(header) + len(output), len(header), b"JSON"
    )
    + header
    + struct.pack("<I4s", len(output), b"BIN\0")
    + output
)
