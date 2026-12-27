"""Paint the existing COLOR_0 of the town house kit; deterministic and idempotent.

The orange roof texture already carries terracotta. Multiplying it by the former
red vertex tint twice left the town with saturated red roofs even at noon.
These mineral pigments use that existing texture, with a different firing tone
for each established building family. A few wall plasters sit between the roofs,
dark slate and the brighter limestone of the cathedral.

Only named exterior house/shop files and exact original swatches are changed.
Geometry, UVs, normal maps, material bindings, indices, collision, window colours,
slate roofs and textures remain byte-identical. Far house masses are painted from
the same COLOR_0 in WildsPlaceModels, so their colours follow naturally.

Regenerate with build_town_houses.py as usual, or repaint the existing checked-in
house shell buffers without needing the external modelling kit:
    python tools_src/town_pigments.py
"""
import hashlib
import json
from pathlib import Path

import numpy as np


# Map each currently authored roof finish, not every possible pigment. If a
# designer later chooses another finish for the same family, do not silently
# flatten that intentional variation.
HOUSE_ROOF = {
    "sobrado": ("D0745A", "D8DCCB"),
    "hanseatica": ("D0745A", "BEC9C3"),
    "terrea": ("D0745A", "CABFAB"),
    "mediterranea": ("E59A78", "F2E5D5"),
    "palacete": ("D0745A", "D9D8CC"),
}
SHOP_ROOF = {
    "shop_tavern": ("9A5A48", "A7C0B5"),
    "shop_general": ("D0745A", "D3D7C9"),
    "shop_armor": ("D0745A", "C6CFBC"),
    "shop_tailor": ("E59A78", "E8E1D3"),
}
PLASTER = {
    "E3B76A": "D6C199", "D99A84": "D1B5A3", "9FB6C9": "A6BAC9",
    "A9C19A": "B4C5A2", "C9B6D9": "C3B7C9",
}
HOUSE_FAMILIES = frozenset(HOUSE_ROOF) | {"artdeco"}
COMPONENT = {5126: "<f4", 5123: "<u2", 5121: "u1"}


def linear(hex_color: str) -> np.ndarray:
    """Same vertex-pigment transfer as build_town_houses.srgb."""
    return np.array([(int(hex_color[i:i + 2], 16) / 255.0) ** 2.2 for i in (0, 2, 4)],
                    dtype=np.float32)


def swatches(path: Path, material_name: str) -> dict:
    """Limit the pass to exterior house and shop shells, not props or furniture."""
    if path.parent.name == "houses" and path.parent.parent.name == "town":
        family = path.stem.split("_w")[0]
        if family not in HOUSE_FAMILIES:
            return {}
        if material_name == "M_TownTiles" and family in HOUSE_ROOF:
            return dict([HOUSE_ROOF[family]])
        if material_name == "M_TownPlaster":
            return PLASTER
    if path.parent.name == "shops" and path.parent.parent.name == "town":
        if path.stem in SHOP_ROOF and material_name == "M_TownTiles":
            return dict([SHOP_ROOF[path.stem]])
    return {}


def interesting(path: Path) -> bool:
    return bool(swatches(path, "M_TownTiles") or swatches(path, "M_TownPlaster"))


def repaint(path: Path) -> tuple[int, set[int]]:
    """Rewrite only the RGB channels of selected existing vertex-color accessors.

    Fail closed if the exporter ever introduces shared COLOR_0 between differently
    painted surfaces, interleaves with unsupported types, or stops storing an
    external buffer. If the pigment has already been applied, leave files untouched.
    """
    if not interesting(path):
        return 0, set()
    doc = json.loads(path.read_text(encoding="utf-8"))
    if len(doc["buffers"]) != 1 or doc["buffers"][0]["uri"] != path.with_suffix(".bin").name:
        raise ValueError(f"Unexpected glTF buffer layout: {path}")
    colors_by_id: dict[int, dict] = {}
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            if "COLOR_0" not in primitive["attributes"]:
                continue
            mat = doc["materials"][primitive["material"]]["name"] if "material" in primitive else ""
            wanted = swatches(path, mat)
            color_id = primitive["attributes"]["COLOR_0"]
            if color_id in colors_by_id and colors_by_id[color_id] != wanted:
                raise ValueError(f"Shared colour accessor with different pigments: {path}")
            colors_by_id[color_id] = wanted

    payload = bytearray(path.with_suffix(".bin").read_bytes())
    changed = 0
    touched: set[int] = set()
    for color_id, wanted in colors_by_id.items():
        if not wanted:
            continue
        a = doc["accessors"][color_id]
        view = doc["bufferViews"][a["bufferView"]]
        if a["type"] not in ("VEC3", "VEC4") or "sparse" in a or view["buffer"] != 0:
            raise ValueError(f"Unsupported colour accessor: {path}:{color_id}")
        dtype = np.dtype(COMPONENT[a["componentType"]])
        width = int(a["type"][-1])
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = view.get("byteStride", width * dtype.itemsize)
        colors = np.ndarray((a["count"], width), dtype=dtype, buffer=payload, offset=start,
                            strides=(stride, dtype.itemsize))
        if dtype.kind == "u" and not a.get("normalized", False):
            raise ValueError(f"Integer colour accessor is not normalized: {path}")
        scale = np.iinfo(dtype).max if dtype.kind == "u" else 1.0
        # Match exact source palette (allow the quantization error of integer COLOR_0).
        rgb = colors[:, :3].astype(np.float32) / scale
        count = 0
        for old, new in wanted.items():
            matches = np.max(np.abs(rgb - linear(old)), axis=1) <= max(1e-5, 1.5 / scale if dtype.kind == "u" else 0.0)
            count += int(np.count_nonzero(matches))
            rest = linear(new) * scale
            colors[matches, :3] = np.rint(rest).astype(dtype) if dtype.kind == "u" else rest
        if count:
            changed += count
            touched.add(color_id)
            # glTF accessor bounds, if present, must still describe the authored colour data.
            if "min" in a:
                a["min"] = colors.min(axis=0).tolist()
            if "max" in a:
                a["max"] = colors.max(axis=0).tolist()

    if changed:
        path.with_suffix(".bin").write_bytes(payload)
        doc["asset"].setdefault("extras", {})["buffer_md5"] = hashlib.md5(payload).hexdigest()
        # The builder writes this exact JSON format.
        path.write_text(json.dumps(doc, indent=1) + "\n", encoding="utf-8", newline="\n")
    return changed, touched


def main() -> None:
    root = Path(__file__).resolve().parent.parent / "art" / "town"
    for path in sorted([*root.glob("houses/*.gltf"), *root.glob("shops/*.gltf")]):
        count, ids = repaint(path)
        if count:
            print(f"{path.name}: {count} vertices, {len(ids)} colour surfaces")


if __name__ == "__main__":
    main()
