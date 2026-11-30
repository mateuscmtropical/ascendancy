"""Prévia de tomadas do trailer: grava em meia resolução, monta uma folha 6x5 (4 qps) por tomada e
reprova sozinho o que o dono já pegou de olho. Uso: python tools_src/preview_shots.py <tag> tomada1,tomada2
Folhas em %TEMP%/wa_work/preview. AUTO-FAIL não pode ser aprovado; PASS ainda pede olhar a folha."""
import os
import re
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from lens_check import blocked_tiles  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
WORK = Path(os.environ.get("TEMP", "/tmp")) / "wa_work" / "preview"
DARK_LUMA = 35
LIMITS = [
    ("occluded", lambda v: v > 0.2, "LENS BLOCKED (something in front of her)"),
    ("mean", lambda v: v < 0.25, "TOO SMALL (she must be ~35-50% of frame height)"),
    ("smallest", lambda v: v < 0.12, "LOST ON SCREEN at some moment"),
    ("still", lambda v: v > 2.5, "STATIC (she stands still >2.5 s)"),
    ("pushing", lambda v: v > 0.3, "WALKS INTO SOMETHING (see stuck_at)"),
]


def table() -> dict:
    text = "".join(p.read_text(encoding="utf-8") for p in sorted((REPO / "tests/promo").glob("world_action_shots_*.gd")))
    shots = {}
    for block in re.split(r"\n\t\{\n", text):
        name = re.search(r'"name": "(\w+)"', block)
        if name:
            song = [float(re.search(rf'"song_{k}": ([\d.]+)', block).group(1)) for k in ("in", "out")]
            lead = re.search(r'"lead_in": ([\d.]+)', block)
            shots[name.group(1)] = (float(lead.group(1)) if lead else 0.0, song[1] - song[0])
    return shots


def luma_min(raw: Path, start: float, length: float) -> float:
    out = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{start:.3f}", "-t", f"{length:.3f}", "-i", str(raw),
                          "-vf", "fps=2,scale=160:-1,signalstats,metadata=print:key=lavfi.signalstats.YAVG:file=-",
                          "-an", "-f", "null", "-"], capture_output=True, text=True).stdout
    values = [float(v) for v in re.findall(r"YAVG=([\d.]+)", out)]
    return min(values) if values else 255.0


def verdict(name: str, qa_line: str, dark: float, sheet: Path) -> str:
    metrics = {k: float(v) for k, v in re.findall(r"(\w+)=(-?[\d.]+)", qa_line)}
    fails = [label for key, test, label in LIMITS if key in metrics and test(metrics[key])]
    fails += ["TOO DARK"] if dark < DARK_LUMA else []
    blocked = blocked_tiles(str(sheet))
    fails += [f"FOLIAGE/OBJECT IN LENS (sheet frames {blocked})"] if blocked else []
    return f"{name}: " + ("auto-checks PASS (still judge the image)" if not fails else "AUTO-FAIL: " + "; ".join(fails))


def preview(tag: str, names: list[str]) -> None:
    WORK.mkdir(parents=True, exist_ok=True)
    stamp = time.strftime("%H%M%S")
    raw, cues = WORK / f"{tag}_{stamp}.avi", WORK / f"{tag}_{stamp}.cues.txt"
    run = subprocess.run(["bash", "tools_src/record.sh", "tests/promo/world_action.tscn", raw.as_posix(),
                          f"--shots={','.join(names)}", f"--cues={cues.as_posix()}", "--preview"],
                         cwd=REPO, capture_output=True, text=True,
                         env={**os.environ, "RECORD_FPS": "30", "RECORD_SKIP_CHECK": "1", "RECORD_TIMEOUT": "3000"})
    lines = [line for line in run.stdout.splitlines() if line.startswith("QA ") or "ERROR" in line]
    shots = table()
    cue = dict(line.split() for line in cues.read_text().splitlines() if line.strip()) if cues.exists() else {}
    for name in [n for n in names if n in cue and n in shots]:
        lead, length = shots[name]
        start = float(cue[name]) + lead
        sheet = WORK / f"{tag}_{stamp}_{name}.jpg"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", f"{start:.3f}", "-t", f"{length:.3f}", "-i", str(raw),
                        "-vf", "fps=4,scale=384:-1,tile=6x5", "-frames:v", "1", str(sheet)])
        qa_line = next((line for line in lines if line.startswith(f"QA {name} ")), "")
        print(sheet.as_posix(), qa_line, verdict(name, qa_line, luma_min(raw, start, length), sheet), sep="\n")
    raw.unlink(missing_ok=True)


if __name__ == "__main__":
    preview(sys.argv[1], sys.argv[2].split(","))
