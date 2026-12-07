"""Vozes de NPC pela Fish Audio, a partir de gravações com licença que permite síntese (skill npc-voices).

Três passos, um subcomando cada:

  fetch-vctk   baixa só algumas falas de um locutor do corpus VCTK (CC BY 4.0, feito para TTS de vários
               locutores) por pedaços HTTP do zip espelhado, sem baixar os 10 GB, e junta tudo numa amostra
               de referência de 20 a 40 s (mono, silêncio das pontas cortado).
  create-model sobe a amostra para a Fish Audio (POST /model, train_mode fast, privado) e grava o id no
               catálogo tools_src/voices/voice_catalog.json com o papel do personagem e o crédito.
  say          gera uma fala em inglês com o modelo s2.1-pro-free e a voz de um papel do catálogo (ou um
               reference_id) e salva .ogg Vorbis no jogo, com o silêncio cortado e o volume normalizado.

A chave nunca vai para o repositório: vem da variável FISH_AUDIO_API_KEY ou do .env passado em --env.
As gravações cruas ficam fora do repositório (--out numa pasta local, ex. Downloads/jogo/vozes).

Exemplos:
  python tools_src/npc_voice.py fetch-vctk --speaker p281 --out <pasta>
  python tools_src/npc_voice.py create-model --env <.env> --role gruff_smith --sample <pasta>/vctk_p281.wav \
      --source "VCTK p281" --notes "male, 29, Scottish (Edinburgh)"
  python tools_src/npc_voice.py say --env <.env> --role gruff_smith --text "Steel's hot." --out art/audio/voices/x.ogg
"""

import argparse
import io
import json
import os
import subprocess
import tempfile
import urllib.request
import uuid
import zipfile
from pathlib import Path

PROJECT_DIR = Path(__file__).resolve().parent.parent
CATALOG_PATH = PROJECT_DIR / "tools_src" / "voices" / "voice_catalog.json"
TTS_ENDPOINT = "https://api.fish.audio/v1/tts"
MODEL_ENDPOINT = "https://api.fish.audio/model"
TTS_MODEL = "s2.1-pro-free"
# Espelho do VCTK 0.92 a 22 kHz (wav por locutor em pNNN/); licença CC BY 4.0 do corpus original:
# https://datashare.ed.ac.uk/handle/10283/3443 (license_text.txt).
VCTK_ZIP_URL = "https://huggingface.co/datasets/arampacha/vctk_22kHz/resolve/main/raw_data.zip"
# Falas 003 a 024 do locutor (frases de jornal e do parágrafo comum do VCTK): somam bem mais que 32 s de fala variada.
VCTK_UTTERANCES = range(3, 25)
SAMPLE_SECONDS = 32.0
GAP_SECONDS = 0.35
TRIM_FILTER = (
    "silenceremove=start_periods=1:start_threshold=-50dB,areverse,"
    "silenceremove=start_periods=1:start_threshold=-50dB,areverse"
)
LINE_FILTER = TRIM_FILTER + ",loudnorm=I=-18:TP=-2:LRA=7"


class RangeFile(io.RawIOBase):
    """Arquivo remoto lido por pedaços (HTTP Range): o zipfile só busca o índice e as falas pedidas."""

    def __init__(self, url: str):
        super().__init__()
        request = urllib.request.Request(url, method="HEAD")

        with urllib.request.urlopen(request) as response:
            self.size = int(response.headers["Content-Length"])
            self.url = response.url

        self.position = 0

    def seekable(self) -> bool:
        return True

    def readable(self) -> bool:
        return True

    def tell(self) -> int:
        return self.position

    def seek(self, offset: int, whence: int = 0) -> int:
        bases = {0: 0, 1: self.position, 2: self.size}
        self.position = bases[whence] + offset
        return self.position

    def readinto(self, buffer) -> int:
        end = min(self.position + len(buffer), self.size) - 1

        if self.position > end:
            return 0

        request = urllib.request.Request(self.url, headers={"Range": f"bytes={self.position}-{end}"})

        with urllib.request.urlopen(request) as response:
            data = response.read()

        buffer[:len(data)] = data
        self.position += len(data)
        return len(data)


def read_key(env_path: str) -> str:
    key = os.environ.get("FISH_AUDIO_API_KEY", "")
    lines = Path(env_path).read_text(encoding="utf-8").splitlines() if env_path and not key else []
    key = key or next((line.split("=", 1)[1].strip() for line in lines if line.startswith("FISH_AUDIO_API_KEY=")), "")

    if not key:
        raise SystemExit("FISH_AUDIO_API_KEY não achada (variável ou --env)")

    return key


def load_catalog() -> dict:
    return json.loads(CATALOG_PATH.read_text(encoding="utf-8")) if CATALOG_PATH.exists() else {}


def save_catalog(catalog: dict) -> None:
    CATALOG_PATH.parent.mkdir(parents=True, exist_ok=True)
    CATALOG_PATH.write_text(json.dumps(catalog, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")


def ffmpeg(*arguments: str) -> None:
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *arguments], check=True)


def fetch_vctk(speaker: str, out_dir: Path) -> Path:
    """Junta falas do locutor até SAMPLE_SECONDS numa amostra wav mono 22 kHz em out_dir."""
    archive = zipfile.ZipFile(io.BufferedReader(RangeFile(VCTK_ZIP_URL), buffer_size=1 << 20))
    names = set(archive.namelist())
    wanted = [f"{speaker}/{speaker}_{number:03d}.wav" for number in VCTK_UTTERANCES]
    sample = out_dir / f"vctk_{speaker}.wav"

    out_dir.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory() as folder:
        pieces = []

        for name in (wanted_name for wanted_name in wanted if wanted_name in names):
            piece = Path(folder) / f"{len(pieces):02d}.wav"
            raw = Path(folder) / "raw.wav"
            raw.write_bytes(archive.read(name))
            ffmpeg("-i", str(raw), "-af", TRIM_FILTER + f",apad=pad_dur={GAP_SECONDS}", "-ac", "1", "-ar", "22050",
                   str(piece))
            pieces.append(piece)

        listing = Path(folder) / "list.txt"
        listing.write_text("".join(f"file '{piece.as_posix()}'\n" for piece in pieces), encoding="utf-8")
        ffmpeg("-f", "concat", "-safe", "0", "-i", str(listing), "-t", str(SAMPLE_SECONDS), str(sample))

    return sample


def multipart(fields: list, files: list) -> tuple:
    """Corpo multipart/form-data: fields [(nome, valor)], files [(nome, caminho)]."""
    boundary = uuid.uuid4().hex
    parts = []

    for name, value in fields:
        parts.append(f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"\r\n\r\n{value}\r\n'.encode())

    for name, path in files:
        header = (f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"; filename="{path.name}"\r\n'
                  "Content-Type: audio/wav\r\n\r\n")
        parts.append(header.encode() + path.read_bytes() + b"\r\n")

    parts.append(f"--{boundary}--\r\n".encode())
    return b"".join(parts), f"multipart/form-data; boundary={boundary}"


def create_model(key: str, role: str, sample: Path, source: str, notes: str, license_name: str) -> str:
    fields = [("type", "tts"), ("title", f"Ascendancy NPC {role}"), ("train_mode", "fast"),
              ("visibility", "private"), ("enhance_audio_quality", "true"),
              ("description", f"Game NPC voice ({role}). Source: {source}, {license_name}.")]
    body, content_type = multipart(fields, [("voices", sample)])
    request = urllib.request.Request(MODEL_ENDPOINT, data=body, method="POST",
                                     headers={"Authorization": f"Bearer {key}", "Content-Type": content_type})

    with urllib.request.urlopen(request, timeout=300) as response:
        model = json.load(response)

    catalog = load_catalog()
    catalog[role] = {"reference_id": model["_id"], "source": source, "notes": notes, "license": license_name}
    save_catalog(catalog)
    return model["_id"]


def speak(key: str, reference_id: str, text: str) -> bytes:
    body = json.dumps({"text": text, "reference_id": reference_id, "format": "wav"}, ensure_ascii=False)
    request = urllib.request.Request(TTS_ENDPOINT, data=body.encode("utf-8"), method="POST", headers={
        "Authorization": f"Bearer {key}",
        "Content-Type": "application/json; charset=utf-8",
        "model": TTS_MODEL,
    })

    with urllib.request.urlopen(request, timeout=120) as response:
        return response.read()


def reference_of(role_or_id: str) -> str:
    return load_catalog().get(role_or_id, {}).get("reference_id", role_or_id)


def say(key: str, role_or_id: str, text: str, out: Path) -> None:
    """Gera a fala e salva .ogg Vorbis mono 44,1 kHz (o importador de .ogg do Godot quer Vorbis)."""
    out.parent.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder) / "line.wav"
        source.write_bytes(speak(key, reference_of(role_or_id), text))
        ffmpeg("-i", str(source), "-af", LINE_FILTER, "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5",
               str(out))


def main() -> None:
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    fetch = commands.add_parser("fetch-vctk")
    fetch.add_argument("--speaker", required=True)
    fetch.add_argument("--out", required=True)
    create = commands.add_parser("create-model")
    create.add_argument("--env", default="")
    create.add_argument("--role", required=True)
    create.add_argument("--sample", required=True)
    create.add_argument("--source", required=True)
    create.add_argument("--notes", default="")
    create.add_argument("--license", default="CC BY 4.0")
    line = commands.add_parser("say")
    line.add_argument("--env", default="")
    line.add_argument("--role", required=True)
    line.add_argument("--text", required=True)
    line.add_argument("--out", required=True)
    arguments = parser.parse_args()

    if arguments.command == "fetch-vctk":
        print(fetch_vctk(arguments.speaker, Path(arguments.out)))
    elif arguments.command == "create-model":
        print(create_model(read_key(arguments.env), arguments.role, Path(arguments.sample), arguments.source,
                           arguments.notes, arguments.license))
    else:
        say(read_key(arguments.env), arguments.role, arguments.text, Path(arguments.out))
        print(arguments.out)


if __name__ == "__main__":
    main()
