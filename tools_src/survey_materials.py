"""Levanta os materiais do jogo que não chegam ao padrão PBR (P63), por lugar de uso.

Lê os modelos (glTF e GLB, com as trocas de material feitas no .import), os .tres e os shaders, sem
abrir o Godot. Conta material e triângulo: um material ruim num prego pesa menos que num muro.
Não vê material montado por script em tempo de jogo (conta só os arquivos que o fazem).

Uso: python tools_src/survey_materials.py [--list] [--json saida.json]
     --list mostra cada material com falha, do mais pesado ao mais leve.
"""

import argparse
import json
import re
import struct
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Primeiro prefixo que casa manda.
PLACE_BY_PREFIX = {
    "art/characters/": "heroi",
    "art/apparel/": "heroi",
    "art/weapons/": "armas",
    "art/items/": "itens",
    "art/creatures/": "bichos",
    "art/mobs/": "bichos",
    "art/bosses/": "chefes",
    "art/animations/boss_knight": "chefes",
    "art/town/": "vila",
    "art/props/": "vila",
    "art/glasshaven/": "mundo aberto: cidade de vidro",
    "art/old_barrow/": "mundo aberto: tumulo",
    "art/outlaw_camp/": "mundo aberto: acampamento",
    "art/wilds/": "mundo aberto: natureza",
    "art/nature/": "mundo aberto: natureza",
    "art/dungeons/": "masmorra",
    "art/destruction/": "efeitos e escombros",
    "art/vfx/": "efeitos e escombros",
}
# Só clipe de animação: o modelo que vem junto não aparece no jogo.
CLIPS_ONLY = {"ual1.glb", "ual2.glb", "combat.glb", "melee.glb"}
# Nó que o Godot importa só como colisão, oclusor ou navegação: não se vê.
UNSEEN_NODE = re.compile(r"-(colonly|convcolonly|occonly|navmesh)$", re.I)
# As masmorras vestem as peças pelo nome da superfície (DungeonSurfaces): estas ganham o ruin_stone.
DUNGEON_SURFACES = "features/floor/dungeon_surfaces.gd"
DUNGEON_STONE = "art/shaders/ruin_stone.gdshader"
METAL_FROM = 0.5
TRES_FIELD = re.compile(r"^(\w+(?:/\w+)*) = (.+)$", re.M)
IMPORT_SWAP = re.compile(
    r'"([^"]+)": \{\s*"use_external/enabled": (true|false),'
    r'(?:\s*"use_external/fallback_path": "[^"]*",)?\s*"use_external/path": "([^"]+)"'
)
SHADER_PATH = re.compile(r'type="Shader"[^\n]*path="res://([^"]+)"')
WRITES = {
    "normal": re.compile(r"\bNORMAL(?:_MAP)?\s*="),
    "roughness": re.compile(r"\bROUGHNESS\s*="),
}
VERTEX_WRITE = re.compile(r"\bVERTEX(?:\.\w+)?\s*[-+*/]?=(?!=)")
CLOCK_GLOBAL = re.compile(r"global uniform \w+ (\w+)")
INCLUDE = re.compile(r'#include "(res://)?([^"]+)"')
COMMENT = re.compile(r"//[^\n]*|/\*.*?\*/", re.S)


def place_of(path: str) -> str:
    return next((place for prefix, place in PLACE_BY_PREFIX.items() if path.startswith(prefix)), "outros")


def read_model(path: Path) -> dict:
    raw = path.read_bytes()

    if path.suffix == ".glb":
        length = struct.unpack("<I", raw[12:16])[0]
        raw = raw[20 : 20 + length]

    return json.loads(raw)


def swaps_of(path: Path) -> dict[str, str]:
    """Material do modelo -> .tres que o .import põe no lugar."""
    settings = path.with_name(path.name + ".import")

    if not settings.exists():
        return {}

    found = IMPORT_SWAP.findall(settings.read_text(encoding="utf8"))

    return {name: target.removeprefix("res://") for name, enabled, target in found if enabled == "true"}


def triangles_of(model: dict, primitive: dict) -> int:
    accessor = primitive.get("indices", primitive["attributes"]["POSITION"])

    return model["accessors"][accessor]["count"] // 3


def flags_of_gltf(material: dict, has_vertex_color: bool) -> dict[str, bool]:
    pbr = material.get("pbrMetallicRoughness", {})
    has_albedo = "baseColorTexture" in pbr
    metallic = pbr.get("metallicFactor", 1.0)

    return {
        "sem_normal": "normalTexture" not in material,
        "sem_roughness": "metallicRoughnessTexture" not in pbr,
        "cor_chapada": not has_albedo and not has_vertex_color,
        "cor_so_no_vertice": not has_albedo and has_vertex_color,
        "metal_liso": metallic >= METAL_FROM and "metallicRoughnessTexture" not in pbr,
    }


def shader_text(path: str, seen: frozenset[str] = frozenset()) -> str:
    """Código do shader com os includes dentro e sem comentários."""
    if path in seen:
        return ""

    # O include sai antes dos comentários: o // de "res://" passaria por um.
    folder = Path(path).parent
    text = INCLUDE.sub(
        lambda match: shader_text(match[2] if match[1] else (folder / match[2]).as_posix(), seen | {path}),
        (ROOT / path).read_text(encoding="utf8"),
    )

    return COMMENT.sub("", text)


def flags_of_shader(path: str) -> dict[str, bool]:
    text = shader_text(path)
    is_unlit = "unshaded" in text

    return {
        "sem_normal": not is_unlit and not WRITES["normal"].search(text),
        "sem_roughness": not is_unlit and not WRITES["roughness"].search(text),
        "cor_chapada": False,
        "cor_so_no_vertice": False,
        "metal_liso": False,
    }


def flags_of_tres(path: str) -> dict[str, bool]:
    text = (ROOT / path).read_text(encoding="utf8")
    fields = dict(TRES_FIELD.findall(text))
    shader = SHADER_PATH.search(text)

    if shader:
        return flags_of_shader(shader[1])

    has_vertex_color = fields.get("vertex_color_use_as_albedo") == "true"
    has_albedo = "albedo_texture" in fields
    is_unlit = fields.get("shading_mode") == "0"
    metallic = float(fields.get("metallic", 0.0))

    return {
        "sem_normal": not is_unlit and "normal_texture" not in fields,
        "sem_roughness": not is_unlit and "roughness_texture" not in fields,
        "cor_chapada": not is_unlit and not has_albedo and not has_vertex_color,
        "cor_so_no_vertice": not is_unlit and not has_albedo and has_vertex_color,
        "metal_liso": metallic >= METAL_FROM and "roughness_texture" not in fields,
    }


def dungeon_stones() -> set[str]:
    table = (ROOT / DUNGEON_SURFACES).read_text(encoding="utf8").split("const STONES")[1].split("\n}")[0]

    return set(re.findall(r'^\t"(\w+)":$', table, re.M))


def seen_meshes(model: dict) -> list[dict]:
    seen = {
        node["mesh"]
        for node in model.get("nodes", [])
        if "mesh" in node and not UNSEEN_NODE.search(node.get("name", ""))
    }

    return [mesh for index, mesh in enumerate(model.get("meshes", [])) if index in seen]


def survey_model(path: Path) -> list[dict]:
    """Uma linha por material usado no modelo, com os triângulos que ele veste."""
    model = read_model(path)
    relative = path.relative_to(ROOT).as_posix()
    swaps = swaps_of(path)
    stones = dungeon_stones()
    materials = model.get("materials", [])
    primitives = [part for mesh in seen_meshes(model) for part in mesh["primitives"]]
    triangles: Counter = Counter()
    colored: set[int] = set()

    for part in primitives:
        index = part.get("material", -1)
        triangles[index] += triangles_of(model, part)

        if "COLOR_0" in part["attributes"]:
            colored.add(index)

    rows = []

    for index, count in triangles.items():
        material = materials[index] if index >= 0 else {"name": "(sem material)"}
        name = material.get("name", f"#{index}")
        swap = swaps.get(name)
        flags = flags_of_tres(swap) if swap else flags_of_gltf(material, index in colored)

        if relative.startswith("art/dungeons/") and name in stones:
            flags = flags_of_shader(DUNGEON_STONE)

        rows.append(
            {
                "lugar": place_of(relative),
                "modelo": relative,
                "material": name,
                "trocado_por": swap,
                "triangulos": count,
                **flags,
            }
        )

    return rows


def motion_of(path: str) -> str:
    """Se o shader mexe o vértice, o motor sabe onde ele estava? Só o TIME tem valor do quadro
    anterior (scene_forward_clustered.glsl, 4.7.2); uniform e global mudados por script, não."""
    text = shader_text(path)

    if "shader_type spatial" not in text or not VERTEX_WRITE.search(text):
        return "nao mexe"

    if re.search(r"depth_draw_never|blend_(add|mix|premul_alpha|mul)", text):
        return "transparente (nunca grava vetor)"

    clocks = CLOCK_GLOBAL.findall(text)
    uses_time = re.search(r"\bTIME\b", text) is not None

    if clocks:
        return "misto: TIME e global de script" if uses_time else "so global ou uniform de script"

    return "TIME (vetor certo)" if uses_time else "so global ou uniform de script"


def fault_cell(group: list[dict], kind: str) -> str:
    bad = [row["triangulos"] for row in group if row[kind]]
    total = max(sum(row["triangulos"] for row in group), 1)

    return f"{len(bad)} / {100 * sum(bad) / total:.0f}%"


def print_table(rows: list[dict]) -> None:
    kinds = ["sem_normal", "sem_roughness", "cor_chapada", "cor_so_no_vertice", "metal_liso"]
    by_place = defaultdict(list)

    for row in rows:
        by_place[row["lugar"]].append(row)

    by_place["TOTAL"] = rows
    print("lugar | materiais | triangulos | " + " | ".join(f"{kind} (mat / % tri)" for kind in kinds))

    for place, group in by_place.items():
        triangles = sum(row["triangulos"] for row in group)
        cells = " | ".join(fault_cell(group, kind) for kind in kinds)
        print(f"{place} | {len(group)} | {triangles} | {cells}")


def print_list(rows: list[dict]) -> None:
    for row in sorted(rows, key=lambda one: -one["triangulos"]):
        faults = [key for key, value in row.items() if value is True]

        if faults:
            print(f"{row['triangulos']:>8} {row['modelo']} [{row['material']}] {', '.join(faults)}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--json", type=Path)
    options = parser.parse_args()
    models = [
        path
        for path in sorted([*ROOT.glob("art/**/*.glb"), *ROOT.glob("art/**/*.gltf")])
        if path.name not in CLIPS_ONLY
    ]
    rows = [row for path in models for row in survey_model(path)]
    shaders = sorted(
        path.relative_to(ROOT).as_posix()
        for folder in ("art", "features")
        for path in ROOT.glob(f"{folder}/**/*.gdshader")
    )
    spatial = [path for path in shaders if "shader_type spatial" in shader_text(path)]
    lit = [path for path in spatial if "unshaded" not in shader_text(path)]

    print_table(rows)
    print(f"\nshaders 3D: {len(spatial)}, com luz: {len(lit)}")

    for kind in ("sem_normal", "sem_roughness"):
        names = [Path(path).stem for path in lit if flags_of_shader(path)[kind]]
        print(f"  {kind}: {len(names)}: {', '.join(names)}")

    motion = defaultdict(list)

    for path in spatial:
        motion[motion_of(path)].append(Path(path).stem)

    print("\nshader que mexe o vertice, para TAA e motion blur:")

    for kind, names in motion.items():
        print(f"  {kind}: {len(names)}: {', '.join(names)}")

    made = [
        path.relative_to(ROOT).as_posix()
        for path in ROOT.glob("features/**/*.gd")
        if re.search(r"(StandardMaterial3D|ORMMaterial3D)\.new\(\)", path.read_text(encoding="utf8"))
    ]
    print(f"\nscripts que montam material padrao em jogo (fora da conta): {len(made)}: {', '.join(made)}")

    if options.list:
        print_list(rows)

    if options.json:
        options.json.write_text(json.dumps(rows, indent=1, ensure_ascii=False), encoding="utf8")


if __name__ == "__main__":
    main()
