"""Mede um trailer: cortes (PySceneDetect), duração dos planos por trecho, BPM e folhas com um quadro
do meio de cada plano (para marcar o conteúdo à mão). Roda na L4, nunca no PC do dono.

python3 trailer_measure.py <video> <pasta_saida>   (pip install "scenedetect[opencv]" librosa)
Compare com docs/trailer_referencias.md: Elden Ring mediana 1,2 s, Zelda 1,7 s.
"""

import csv
import statistics
import subprocess
import sys
from pathlib import Path

SPANS = [(0, 15), (15, 60), (60, 120), (120, 9999)]
PER_SHEET = 48


def detect(video: Path, out: Path) -> list[tuple[float, float]]:
    subprocess.run(
        ["scenedetect", "-q", "-i", str(video), "-o", str(out), "detect-adaptive", "-t", "2.5",
         "list-scenes", "-f", "cenas.csv"], check=True, capture_output=True)
    rows = list(csv.reader((out / "cenas.csv").open()))
    head = next(i for i, row in enumerate(rows) if row and row[0] == "Scene Number")
    start, length = rows[head].index("Start Time (seconds)"), rows[head].index("Length (seconds)")
    return [(float(row[start]), float(row[length])) for row in rows[head + 1:] if row]


def report(shots: list[tuple[float, float]], video: Path) -> None:
    import librosa

    lengths = [length for _, length in shots]
    samples, rate = librosa.load(str(video), sr=22050, mono=True)
    tempo = float(librosa.beat.beat_track(y=samples, sr=rate)[0].ravel()[0])
    print(f"{video.name}: {len(shots)} planos, mediana {statistics.median(lengths):.2f} s, "
          f"média {statistics.mean(lengths):.2f} s, {tempo:.0f} BPM, {len(samples) / rate:.0f} s")
    for low, high in SPANS:
        span = [length for begin, length in shots if low <= begin < high]
        if span:
            print(f"  {low:>3}-{high:<4}s: {len(span):3d} planos, mediana {statistics.median(span):.2f} s")


def frame(video: Path, out: Path, index: int, shot: tuple[float, float]) -> None:
    begin, length = shot
    label = f"{index + 1} {begin:.0f}s {length:.1f}"
    subprocess.run(
        ["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-ss", f"{begin + length / 2:.2f}",
         "-i", str(video), "-frames:v", "1", "-vf",
         f"scale=400:-1,drawtext=text='{label}':x=4:y=4:fontsize=18:fontcolor=yellow"
         ":box=1:boxcolor=black@0.6", str(out / "quadros" / f"{index:03d}.png")], check=True)


def sheets(out: Path, count: int) -> None:
    for first in range(0, count, PER_SHEET):
        subprocess.run(
            ["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-start_number", str(first), "-i",
             str(out / "quadros" / "%03d.png"), "-frames:v", "1", "-vf", "tile=8x6",
             str(out / f"planos_{first // PER_SHEET}.png")], check=True)


def main() -> None:
    video, out = Path(sys.argv[1]), Path(sys.argv[2])
    (out / "quadros").mkdir(parents=True, exist_ok=True)
    shots = detect(video, out)
    report(shots, video)
    for index, shot in enumerate(shots):
        frame(video, out, index, shot)
    sheets(out, len(shots))


if __name__ == "__main__":
    main()
