"""sim_ai_merge.py <pasta_saida> <relatorio.json ...>: junta os relatórios do simulador de IA.

Escreve <pasta_saida>/resumo.json e resumo.txt: achados por tipo (com quantas sementes tiveram),
os primeiros de cada tipo com semente, segundo e posição para reproduzir, erros do motor somados,
custo por quadro e custo por tipo de ator. Só biblioteca padrão.
"""
import json
import statistics
import sys
from collections import defaultdict
from pathlib import Path

PER_TYPE_LISTED = 8


def load(paths):
    reports = []
    for path in paths:
        try:
            reports.append(json.loads(Path(path).read_text(encoding="utf-8")))
        except (OSError, ValueError) as error:
            print(f"relatório ilegível {path}: {error}", file=sys.stderr)
    return reports


def merge_findings(reports):
    by_type = defaultdict(list)
    for report in reports:
        meta = report["meta"]
        for finding in report["findings"]:
            by_type[finding["type"]].append({**finding, "seed": meta["seed"], "scene": meta["scene"]})
    summary = {}
    for kind, items in by_type.items():
        items.sort(key=lambda item: (-item["detail"].get("stalled_seconds", 0), item["time"]))
        summary[kind] = {
            "total": sum(report["counts"].get(kind, 0) for report in reports),
            "seeds_affected": len({item["seed"] for item in items}),
            "by_actor_kind": dict(_count(item["kind"] for item in items)),
            "examples": items[:PER_TYPE_LISTED],
        }
    return summary


def _count(values):
    counts = defaultdict(int)
    for value in values:
        counts[value] += 1
    return counts


def merge_errors(reports):
    groups = {}
    for report in reports:
        seed = report["meta"]["seed"]
        for error in report["errors"]:
            key = (error["where"], error["text"])
            entry = groups.setdefault(key, {**error, "count": 0, "seeds": []})
            entry["count"] += error["count"]
            entry["seeds"].append(seed)
    return sorted(groups.values(), key=lambda entry: -entry["count"])


def merge_perf(reports):
    ticks = [report["perf"]["tick_wall_ms"] for report in reports]
    costs = defaultdict(list)
    for report in reports:
        probe = report["extra"].get("cost_probe", {})
        for kind, value in probe.get("cost_ms_by_kind", {}).items():
            costs[kind].append(value)
    return {
        "tick_wall_ms_avg": round(statistics.mean(t["avg"] for t in ticks), 3) if ticks else 0,
        "tick_wall_ms_p99_max": max((t["p99"] for t in ticks), default=0),
        "tick_wall_ms_max": max((t["max"] for t in ticks), default=0),
        "cost_ms_by_kind_avg": {k: round(statistics.mean(v), 3) for k, v in costs.items()},
        "sim_seconds_per_wall_second": round(
            sum(r["meta"]["sim_seconds"] for r in reports)
            / max(sum(r["meta"]["wall_seconds"] for r in reports), 0.001), 2),
    }


def describe(finding):
    pos = finding["position"]
    detail = ", ".join(f"{k}={v}" for k, v in finding["detail"].items() if k != "states")
    return (f"    seed={finding['seed']} t={finding['time']}s {finding['actor']} ({finding['kind']}) "
            f"pos=({pos[0]}, {pos[1]}, {pos[2]}) {detail}")


def render_text(summary):
    lines = [f"Simulações: {summary['runs']}  cena(s): {', '.join(summary['scenes'])}",
             f"Tempo de jogo simulado: {summary['sim_seconds']} s", ""]
    for kind, entry in sorted(summary["findings"].items(), key=lambda pair: -pair[1]["total"]):
        lines.append(f"{kind}: {entry['total']} no total, {entry['seeds_affected']} semente(s); "
                     f"por tipo de ator {entry['by_actor_kind']}")
        lines.extend(describe(example) for example in entry["examples"])
    lines.append("")
    lines.append(f"Custo: {json.dumps(summary['perf'], ensure_ascii=False)}")
    lines.append("Erros do motor (mais frequentes):")
    for error in summary["errors"][:15]:
        lines.append(f"  x{error['count']} {error['where']} {error['text'][:140]} sementes={error['seeds']}")
    return "\n".join(lines)


def main():
    out_dir, paths = Path(sys.argv[1]), sys.argv[2:]
    reports = load(paths)
    if not reports:
        sys.exit("nenhum relatório para juntar")
    summary = {
        "runs": len(reports),
        "scenes": sorted({r["meta"]["scene"] for r in reports}),
        "sim_seconds": round(sum(r["meta"]["sim_seconds"] for r in reports), 1),
        "findings": merge_findings(reports),
        "perf": merge_perf(reports),
        "errors": merge_errors(reports),
    }
    (out_dir / "resumo.json").write_text(json.dumps(summary, indent=1, ensure_ascii=False), encoding="utf-8")
    text = render_text(summary)
    (out_dir / "resumo.txt").write_text(text, encoding="utf-8")
    print(text)


if __name__ == "__main__":
    main()
