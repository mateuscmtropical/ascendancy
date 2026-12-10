"""Copies clips from a freshly built creature GLB into the model the game ships, leaving its mesh and skin alone.

The models in `art/creatures` were built on another machine; a rebuild here remeshes the raw model a little
differently (other vertex count, the walk stretches skin), so a new clip must not cost the approved body.
Bones are the same by name, so the clip goes over as it is: rotations and scales of every bone, and the
positions only of the bones that really travel (the others keep the rest of the shipped skeleton).

    blender -b --factory-startup --python-exit-code 1 -P tools_src/build_boar.py   # writes art/creatures/boar
    mv art/creatures/boar/boar.glb tools_src/_out/deaths/boar.glb && git checkout art/creatures/boar
    python tools_src/graft_creature_clips.py boar Death_B Death_C

A clip the shipped model already has is left as it is, unless it is named after `--replace`:

    python tools_src/graft_creature_clips.py slime --replace Attack
"""

import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILT = ROOT / "tools_src/_out/deaths"
TRAVEL = 1e-4  # metres a bone's position must change over the clip to count as travelling
SIZES = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}


def read(path: Path) -> tuple:
    data = path.read_bytes()
    json_size = struct.unpack_from("<I", data, 12)[0]
    binary_at = 20 + json_size + 8

    return json.loads(data[20:20 + json_size]), bytearray(data[binary_at:binary_at + struct.unpack_from("<I", data, 20 + json_size)[0]])


def write(path: Path, document: dict, binary: bytearray) -> None:
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    binary += b"\0" * (-len(binary) % 4)
    document_size = 12 + 8 + len(text) + 8 + len(binary)
    path.write_bytes(b"glTF" + struct.pack("<II", 2, document_size) + struct.pack("<I", len(text)) + b"JSON" + text
                     + struct.pack("<I", len(binary)) + b"BIN\0" + bytes(binary))


def floats_of(document: dict, binary: bytearray, accessor: dict) -> list:
    view = document["bufferViews"][accessor["bufferView"]]
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)

    return list(struct.unpack_from(f"<{accessor['count'] * SIZES[accessor['type']]}f", binary, start))


def travels(values: list) -> bool:
    return any(max(values[axis::3]) - min(values[axis::3]) > TRAVEL for axis in range(3))


def graft(species: str, clips: list, replaced: list) -> None:
    shipped_path = ROOT / f"art/creatures/{species}/{species}.glb"
    shipped, shipped_binary = read(shipped_path)
    built, built_binary = read(BUILT / f"{species}.glb")
    node_of = {node.get("name"): index for index, node in enumerate(shipped["nodes"])}
    # ponytail: the keys of a replaced clip stay in the buffer as dead bytes (a few KB a clip); rebuild the model
    # on the machine that made it if that ever adds up
    shipped["animations"] = [clip for clip in shipped["animations"] if clip["name"] not in replaced]
    has = {clip["name"] for clip in shipped["animations"]}
    copied = {}

    def copy(index: int) -> int:
        if index not in copied:
            accessor = dict(built["accessors"][index])
            values = floats_of(built, built_binary, accessor)

            shipped_binary.extend(b"\0" * (-len(shipped_binary) % 4))
            shipped["bufferViews"].append({"buffer": 0, "byteOffset": len(shipped_binary), "byteLength": 4 * len(values)})
            shipped_binary.extend(struct.pack(f"<{len(values)}f", *values))
            accessor.pop("byteOffset", None)
            accessor["bufferView"] = len(shipped["bufferViews"]) - 1
            shipped["accessors"].append(accessor)
            copied[index] = len(shipped["accessors"]) - 1

        return copied[index]

    for clip in built["animations"]:
        if clip["name"] not in clips or clip["name"] in has:
            continue

        samplers, channels = [], []

        for channel in clip["channels"]:
            sampler = clip["samplers"][channel["sampler"]]
            name = built["nodes"][channel["target"]["node"]].get("name")
            path = channel["target"]["path"]

            if name not in node_of or (path == "translation" and not travels(floats_of(built, built_binary, built["accessors"][sampler["output"]]))):
                continue

            samplers.append({**sampler, "input": copy(sampler["input"]), "output": copy(sampler["output"])})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": node_of[name], "path": path}})

        shipped["animations"].append({"name": clip["name"], "samplers": samplers, "channels": channels})
        print("GRAFT", species, clip["name"], len(channels), "channels")

    shipped["buffers"][0]["byteLength"] = len(shipped_binary) + (-len(shipped_binary) % 4)
    write(shipped_path, shipped, shipped_binary)


if __name__ == "__main__":
    names = sys.argv[2:]
    cut = names.index("--replace") if "--replace" in names else len(names)

    graft(sys.argv[1], names[:cut] + names[cut + 1:], names[cut + 1:])
