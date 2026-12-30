"""Score one complete Linux CPU panel or an ABBA block. Input: the raw Godot run.log files."""
import argparse, json, statistics, re
from pathlib import Path

GROUPS = {
    "mundo": ["vila", "mata", "acampamento", "forte"],
    "cidade": [p + s for p in ("rua", "avenida", "largo", "canal") for s in ("_andando", "_parado")],
    "masmorra": [p + s for p in ("entrada", "praca_das_armas", "estrada", "viaduto", "sala_do_trono")
                 for s in ("_andando", "_parado")] + ["luta_do_trono"],
}


def read(log):
    text = Path(log).read_text()
    rows = [json.loads(line[6:]) for line in text.splitlines() if line.startswith("PANEL ")]
    obs = {r["stage"]: r for r in rows}
    expected = sum(GROUPS.values(), [])
    if sorted(obs) != sorted(expected) or len(rows) != len(expected):
        raise ValueError(f"incomplete/duplicate panel: {log}: {sorted(set(expected) - set(obs))}")
    if "SCRIPT ERROR" in text or any(not r["valid_clock"] or r["frames"] < 1 for r in rows):
        raise ValueError(f"invalid code/clock: {log}")
    costs = {g: sum(obs[k]["cpu_ms"] for k in ks) / sum(obs[k]["frames"] for k in ks)
             for g, ks in GROUPS.items()}
    return {"score_ms": statistics.mean(costs.values()), "groups_ms": costs,
            "stages": obs, "not_settled": text.count("BENCH mundo pronto=false")}


def comparable(a, b):
    bad = []
    if a["not_settled"] or b["not_settled"]:
        bad.append("streaming timed out in one or both runs")
    for k, ar in a["stages"].items():
        br = b["stages"][k]
        if ar["frames"] != br["frames"]:
            bad.append(k + ":frames")
        for name in ("before", "after"):
            for field in ("census", "chunks", "stream", "horizon", "far", "player"):
                if ar[name][field] != br[name][field]:
                    bad.append(f"{k}:{name}:{field}")
    return bad


def compare(logs):
    p = [read(l) for l in logs]
    if len(p) == 1:
        return p[0]
    if len(p) != 4:
        raise ValueError("supply 1 log or 4 logs in A-B-B-A order")
    pairs = [(p[0], p[1]), (p[3], p[2])]
    gains = [100.0 * (1.0 - b["score_ms"] / a["score_ms"]) for a, b in pairs]
    gain = 100.0 * (1.0 - sum(b["score_ms"] for a, b in pairs) / sum(a["score_ms"] for a, b in pairs))
    bad = [comparable(a, b) for a, b in pairs]
    return {"scores_ms": [v["score_ms"] for v in p], "groups": [v["groups_ms"] for v in p],
            "raw_gain_pct": gain, "pair_gain_pct": gains, "mismatches": bad,
            "status": ("non-comparable" if any(bad) else "repeat-block" if (gains[0] > 10) != (gains[1] > 10) else
                       "above-10" if gain > 10 else "at-or-below-10")}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("logs", nargs="+", type=Path)
    args = parser.parse_args()
    print(json.dumps(compare(args.logs), ensure_ascii=False, indent=2))
