"""Tabela da medição padrão de fps (fps_standard.sh): a rodada contra a anterior e a meta."""
import csv
import datetime
import pathlib
import re
import sys

HISTORY = pathlib.Path(__file__).parent.parent / "docs" / "fps_padrao.csv"
FIELDS = ["data", "rodada", "etapa", "fps", "pior_segundo", "low1", "gpu_ms", "cpu_ms"]
GOAL = 100
BLAST_GOAL = 80
LINE = re.compile(r"BENCH padrao (\S+) fps=(\S+) pior_segundo=(\S+) low1=(\S+) gpu_ms=(\S+) cpu_ms=(\S+)")

run_name, log_path = sys.argv[1:]
now = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
log = pathlib.Path(log_path).read_text(encoding="utf-8", errors="ignore")
rows = [dict(zip(FIELDS, [now, run_name, *found])) for found in LINE.findall(log)]
assert rows, "nenhuma etapa medida"

history = list(csv.DictReader(HISTORY.open(encoding="utf-8"))) if HISTORY.exists() else []
last = history[-1]["data"] if history else ""
before = {row["etapa"]: row for row in history if row["data"] == last}

print(f"{'etapa':18}{'fps':>6}{'antes':>7}{'pior s':>8}{'antes':>7}{'low1':>6}{'gpu':>6}{'cpu':>6}  meta")
for row in rows:
    old = before.get(row["etapa"], {})
    goal = BLAST_GOAL if row["etapa"].startswith("explosao") else GOAL
    verdict = "ok" if int(row["pior_segundo"]) >= goal else f"falta ({goal})"
    print(
        f"{row['etapa']:18}{row['fps']:>6}{old.get('fps', '-'):>7}{row['pior_segundo']:>8}"
        f"{old.get('pior_segundo', '-'):>7}{row['low1']:>6}{row['gpu_ms']:>6}{row['cpu_ms']:>6}  {verdict}"
    )

with HISTORY.open("a", encoding="utf-8", newline="") as file:
    writer = csv.DictWriter(file, FIELDS, lineterminator="\n")
    if not history:
        writer.writeheader()
    writer.writerows(rows)
