"""Puts freshly built flower meshes in art/town/ground.gltf and leaves the rest of the ground as it is.

The whole ground needs the stone kit, which is not in the repository; the flowers do not.
Run: blender -b --factory-startup -P tools_src/build_ground.py -- --flowers /tmp/flowers.gltf
     python tools_src/replant_town_flowers.py /tmp/flowers.gltf
"""

import sys
from pathlib import Path

import grow_crowns as crowns

GROUND = crowns.ROOT / "art/town/ground.gltf"


def main():
    ground, flowers = crowns.Model(GROUND), crowns.Model(Path(sys.argv[1]))
    built = {}

    for _, part in flowers.primitives():
        rows = {name: flowers.read(index) for name, index in part["attributes"].items()}
        built[flowers.material_of(part)] = rows | {"indices": flowers.read(part["indices"])}

    planted = {id(part): built[ground.material_of(part)] for _, part in ground.primitives() if "material" in part and ground.material_of(part) in built}

    if len(planted) != len(built):
        sys.exit(f"{len(built)} flower meshes for {len(planted)} places in the ground")

    colors = {material["name"]: material["pbrMetallicRoughness"] for material in flowers.data["materials"]}

    for material in ground.data["materials"]:
        material["pbrMetallicRoughness"] = colors.get(material["name"], material["pbrMetallicRoughness"])

    ground.save(planted)
    print("planted", {name: len(rows["indices"]) // 3 for name, rows in built.items()})


if __name__ == "__main__":
    main()
