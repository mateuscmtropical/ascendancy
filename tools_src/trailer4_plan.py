"""Plano de cortes do trailer "Ascend" e a conferência contra as referências do dono.

A linha do tempo (TIMELINE) diz, em segundos, de qual tomada sai cada plano e quanto ele dura; o corte
(tools_src/cut_trailer4.py) troca cada duração pelo número de batidas mais perto na trilha real.
Atos: 1 alvorada (2,6 s -> 1,6 s por plano), 2 bestiário, 3 magias, 4 noite, 5 clímax (0,8 s) e a
calma final. Sem argumentos confere a linha do tempo contra as tomadas e as referências:

    python tools_src/trailer4_plan.py [--bpm 152]
"""

from __future__ import annotations

import argparse
import re
import statistics
import sys
from pathlib import Path

SHOT_FILES = ("tests/promo/trailer4_shots_a.gd", "tests/promo/trailer4_shots_b.gd")
REFERENCES = {"Elden Ring": (112, 1.20), "Zelda TotK #3": (84, 1.73), "The Contract": (12, 7.0)}
MEDIAN_RANGE = (1.15, 1.8)
OPENING_RANGE = (2.0, 3.0)
CLIMAX_SECONDS = 1.0

# (tomada, início dentro dela em s, duração em s, extras). Extras: speed (câmera lenta < 1), punch.
TIMELINE: list[tuple] = [
    ("dawn_road", 2.0, 2.6, {}),
    ("square_dash", 1.0, 2.0, {}),
    ("cathedral_stride", 1.0, 1.9, {}),
    ("farm_sprint", 1.0, 1.9, {}),
    ("meadow_run", 1.0, 1.6, {}),
    ("farm_sprint", 1.9, 1.6, {}),
    ("river_bank", 1.5, 1.6, {}),
    ("river_bank", 2.8, 1.2, {}),
    ("ridge_climb", 1.0, 1.6, {}),
    ("boar_charge", 1.0, 1.6, {}),
    ("boar_dodge", 1.0, 1.4, {}),
    ("slime_swarm", 0.6, 1.4, {}),
    ("brute_slam", 1.2, 1.4, {}),
    ("wolf_pack", 1.0, 1.6, {}),
    ("wolf_fireball", 0.3, 1.2, {}),
    ("goblin_rabble", 1.0, 1.6, {}),
    ("goblin_war", 1.0, 1.6, {}),
    ("bandit_ambush", 1.0, 1.6, {}),
    ("boar_dodge", 3.2, 1.6, {}),
    ("brute_slam", 3.0, 1.6, {}),
    ("goblin_war", 3.0, 1.6, {}),
    ("wolf_fireball", 2.0, 1.6, {}),
    ("boar_charge", 2.8, 1.2, {"punch": True}),
    ("fireball_temple", 0.5, 1.6, {}),
    ("cleave_wall", 0.6, 1.2, {"punch": True}),
    ("cleave_hill", 0.9, 1.6, {}),
    ("cleave_cottage", 0.8, 1.2, {}),
    ("kick_the_door", 0.9, 1.2, {"punch": True}),
    ("fence_shatter", 0.5, 1.6, {}),
    ("blast_small", 3.6, 1.2, {"punch": True}),
    ("cleave_cottage", 2.6, 1.6, {}),
    ("dusk_ridge", 1.0, 1.2, {}),
    ("wolves_dusk", 1.0, 1.6, {}),
    ("bandits_night", 1.0, 1.2, {}),
    ("goblins_night", 1.0, 1.2, {}),
    ("brute_night", 1.2, 1.6, {}),
    ("pines_fire", 0.7, 1.2, {}),
    ("tavern_night", 0.8, 1.6, {}),
    ("goblins_night", 3.6, 1.2, {}),
    ("wolves_dusk", 3.6, 1.2, {}),
    ("slime_swarm", 2.4, 1.0, {"punch": True}),
    ("wolf_pack", 2.8, 1.0, {"punch": True}),
    ("goblin_rabble", 2.4, 1.0, {}),
    ("bandit_ambush", 2.8, 1.0, {"punch": True}),
    ("fireball_temple", 1.4, 1.0, {}),
    ("cleave_wall", 1.4, 1.0, {"punch": True}),
    ("cleave_cottage", 1.8, 1.0, {}),
    ("cleave_hill", 2.0, 1.0, {"punch": True}),
    ("brute_night", 2.8, 1.0, {}),
    ("goblins_night", 2.8, 1.0, {"punch": True}),
    ("wolves_dusk", 2.4, 1.0, {}),
    ("pines_fire", 1.7, 1.0, {"punch": True}),
    ("bandits_night", 3.0, 0.8, {"punch": True}),
    ("fence_shatter", 1.5, 0.8, {}),
    ("kick_the_door", 1.6, 0.8, {"punch": True}),
    ("dusk_ridge", 2.4, 0.8, {}),
    ("charge_rises", 12.0, 1.2, {}),
    ("charge_rises", 17.0, 1.0, {}),
    ("charge_rises", 20.0, 0.8, {}),
    ("charge_rises", 21.6, 0.8, {"punch": True}),
    ("charge_rises", 22.2, 3.2, {"speed": 0.5, "punch": True}),
    ("charge_rises", 25.5, 4.0, {}),
    ("crest_dawn", 1.0, 3.0, {}),
]


def shot_seconds() -> dict[str, float]:
    """Lê (nome -> segundos de ação) das tabelas de tomadas, sem rodar o Godot."""
    root = Path(__file__).resolve().parent.parent
    found: dict[str, float] = {}
    for file in SHOT_FILES:
        text = (root / file).read_text(encoding="utf-8")
        pairs = re.findall(r'"name":\s*"(\w+)".*?"seconds":\s*([\d.]+)', text, flags=re.S)
        found.update({name: float(seconds) for name, seconds in pairs})
    return found


def snapped_lengths(bpm: float) -> list[float]:
    """Duração de cada plano depois de ir para o número inteiro de batidas mais perto."""
    beat = 60.0 / bpm
    return [max(1, round(duration / beat)) * beat for _, _, duration, _ in TIMELINE]


def validate(takes: dict[str, float]) -> list[str]:
    """Erros da linha do tempo: tomada que não existe, plano que passa do fim, tomada sem uso."""
    errors = []
    for shot, start, duration, _ in TIMELINE:
        if shot not in takes:
            errors.append(f"{shot}: não existe nas tabelas")
        elif start + duration > takes[shot] + 0.05:
            errors.append(f"{shot}: pede {start + duration:.1f} s e a tomada tem {takes[shot]:.1f} s")
    unused = sorted(set(takes) - {shot for shot, *_ in TIMELINE})
    errors.extend(f"{shot}: tomada sem plano" for shot in unused)
    return errors


def pacing_report(lengths: list[float]) -> list[str]:
    """Linhas do relatório: planos, mediana, abertura e clímax contra as referências."""
    median = statistics.median(lengths)
    lines = [f"planos: {len(lengths)}  total: {sum(lengths):.1f} s  mediana: {median:.2f} s"]
    lines += [f"  {name}: {count} planos, mediana {value:.2f} s" for name, (count, value) in REFERENCES.items()]
    lines.append(f"abertura (3 primeiros): {[round(v, 2) for v in lengths[:3]]}")
    lines.append(f"clímax (9 antes da câmera lenta): {[round(v, 2) for v in lengths[-12:-3]]}")
    return lines


def pacing_problems(lengths: list[float]) -> list[str]:
    """O que fica fora da meta: mediana 1,2-1,8 s, abertura 2-3 s, clímax perto de 1 s."""
    problems = []
    median = statistics.median(lengths)
    if not MEDIAN_RANGE[0] <= median <= MEDIAN_RANGE[1]:
        problems.append(f"mediana {median:.2f} s fora de {MEDIAN_RANGE}")
    if not OPENING_RANGE[0] <= lengths[0] <= OPENING_RANGE[1] + 0.4:
        problems.append(f"primeiro plano {lengths[0]:.2f} s fora de {OPENING_RANGE}")
    climax = statistics.mean(lengths[-12:-3])
    if climax > CLIMAX_SECONDS + 0.3:
        problems.append(f"clímax com {climax:.2f} s por plano (meta ~{CLIMAX_SECONDS})")
    if len(lengths) < 50:
        problems.append(f"só {len(lengths)} planos (Elden Ring 112, Zelda 84; meta 50+)")
    return problems


def plan_entries(beat_period: float) -> list[dict]:
    """A linha do tempo no formato do cut_contract_trailer.resolve_plan (batidas, não segundos)."""
    entries = []
    for shot, start, duration, extras in TIMELINE:
        entry = {"shot": shot, "in": start, "beats": max(1, round(duration / beat_period))}
        entry.update(extras)
        entries.append(entry)
    return entries


def main() -> int:
    parser = argparse.ArgumentParser(description="Confere a linha do tempo do trailer Ascend.")
    parser.add_argument("--bpm", type=float, default=152.0, help="tempo da trilha (só para a conta)")
    args = parser.parse_args()
    errors = validate(shot_seconds())
    lengths = snapped_lengths(args.bpm)
    print("\n".join(pacing_report(lengths)))
    for message in errors + pacing_problems(lengths):
        print("PROBLEMA:", message)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
