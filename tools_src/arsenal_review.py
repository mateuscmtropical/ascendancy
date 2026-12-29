"""Organizar duas capturas do estúdio, sem recodificar as fotografias.

python3 tools_src/arsenal_review.py ANTES.zip DEPOIS.zip PASTA
Os ZIPs contêm os JPEGs e um log do Godot por execução. Se houver filmes
NOME_test.mov ao lado de NOME.zip, o programa também confere o último quadro.
"""
import argparse
import json
import re
import subprocess
import zipfile
from pathlib import Path

PHOTO = re.compile(r"(cape|gear|roll)_(\d{2})_(\d{3})\.jpg")
TAKE = re.compile(r"RANGE ((?:cape|gear|roll)_\d{2}) (\d+) (\d+)")
CUE = re.compile(r"CUE (\d+) (-?\d+) (start|strike) (\w+)")


def dimensions(photo):
    """O JPEG do motor tem um segmento SOF com largura e altura em big-endian."""
    if photo[:2] != b"\xff\xd8" or photo[-2:] != b"\xff\xd9":
        raise ValueError("JPEG incompleto")
    pos = 2
    while pos + 9 < len(photo) and photo[pos] == 255:
        kind = photo[pos + 1]
        if kind in (0xc0, 0xc1, 0xc2):
            return (int.from_bytes(photo[pos + 7:pos + 9], "big"),
                    int.from_bytes(photo[pos + 5:pos + 7], "big"))
        if kind == 0xda:
            break
        length = int.from_bytes(photo[pos + 2:pos + 4], "big")
        if length < 2:
            break
        pos += 2 + length
    raise ValueError("Dimensões ausentes do JPEG")


def check_video(path, ranges):
    output = subprocess.check_output([
        "ffprobe", "-v", "error", "-show_streams", "-of", "json", str(path)
    ])
    streams = {s["codec_type"]: s for s in json.loads(output)["streams"]}
    video = streams["video"]
    if "audio" not in streams:
        raise ValueError(f"{path.name} sem faixa de áudio")
    if (video["width"], video["height"], video["avg_frame_rate"]) != (1920, 1080, "30/1"):
        raise ValueError(f"Formato inesperado em {path.name}")
    if max(end for start, end in ranges.values()) > int(video["nb_frames"]) + 1:
        raise ValueError(f"Última tomada incompleta em {path.name}")


def load(path, folder):
    folder.mkdir(parents=True, exist_ok=True)
    files = set()
    with zipfile.ZipFile(path) as archive:
        logs = [name for name in archive.namelist() if name.endswith(".log")]
        if len(logs) != 1:
            raise ValueError(f"{path.name} precisa do log desta captura")
        log = archive.read(logs[0]).decode("utf-8", "replace")
        for name in archive.namelist():
            if not PHOTO.fullmatch(name):
                continue
            data = archive.read(name)
            if dimensions(data) != (1920, 1080):
                raise ValueError(f"Resolução inesperada em {name}")
            (folder / name).write_bytes(data)
            files.add(name)
    if not re.search("Using Device.*NVIDIA", log):
        raise ValueError(f"Sem identificação da GPU em {path.name}")
    if "PROOF_END" not in log or "SCRIPT ERROR" in log:
        raise ValueError(f"Rever o log de {path.name} antes da montagem")
    ranges = {key: (int(a), int(b)) for key, a, b in TAKE.findall(log)}
    if not ranges or not files or any(a >= b for a, b in ranges.values()):
        raise ValueError(f"Faltam tomadas ou fotos em {path.name}")
    for key in ranges:
        if not any(name.startswith(key + "_") for name in files):
            raise ValueError(f"Sem foto da tomada {key}")
    (folder / "ranges.json").write_text(json.dumps(ranges, indent=2) + "\n")
    (folder / "cues.tsv").write_text("".join("\t".join(cue) + "\n" for cue in CUE.findall(log)))
    movie = path.with_name(path.stem + "_test.mov")
    if movie.exists():
        check_video(movie, ranges)
    return files, ranges


def compare(before, after, destination):
    old, left = load(before, destination / "antes")
    new, right = load(after, destination / "depois")
    pairs = sorted(old & new)
    if not pairs or left.keys() != right.keys():
        raise ValueError("As duas capturas precisam usar as mesmas tomadas")
    with (destination / "pares.tsv").open("w") as table:
        table.write("foto\tinício_antes\tinício_depois\tquadros_em_comum\n")
        for name in pairs:
            key = name.rsplit("_", 1)[0]
            a, end_a = left[key]
            b, end_b = right[key]
            table.write(f"{name}\t{a}\t{b}\t{min(end_a - a, end_b - b)}\n")
    print(f"{len(pairs)} pares em 1920x1080, {len(old ^ new)} fotos sem par")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("antes", "depois", "pasta"):
        parser.add_argument(arg, type=Path)
    args = parser.parse_args()
    compare(args.antes, args.depois, args.pasta)
