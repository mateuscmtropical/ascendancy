"""Corta o trailer "Ascend" na trilha aprovada e entrega os três arquivos (full, leve, whatsapp).

Usa a análise de batidas, os planos e as codificações de cut_contract_trailer.py; a diferença é o
plano: tools_src/trailer4_plan.py dá os cortes em segundos (50+ planos, abertura de 2-3 s
acelerando até ~1 s no clímax) e aqui cada duração vira o número de batidas mais perto da
trilha de verdade. Depois de resolver, imprime quantos planos saíram e a mediana contra as
referências do dono (Elden Ring 112 planos / 1,20 s; Zelda 84 / 1,73 s).

Uso:
    python tools_src/cut_trailer4.py --music trilha.m4a --takes pasta_dos_avi \\
        --cues cues.json --fonts pasta_das_fontes --work pasta_de_trabalho --out saida/ascend
(cues.json = a soma dos user://trailer4_cues.json de cada tomada gravada; --analyze-only para
na análise das batidas; --check só confere o plano contra a trilha, sem renderizar.)
"""

from __future__ import annotations

import argparse
import json
import shutil
from pathlib import Path

import cut_contract_trailer as base
import trailer4_plan as plan_module


def resolved_lengths(segments: list[dict]) -> list[float]:
    """Duração em segundos de cada plano já preso à grade de batidas."""
    return [seg["end_t"] - seg["start_t"] for seg in segments]


def print_pacing(segments: list[dict]) -> None:
    """Planos, mediana e problemas do ritmo contra as referências (a calma final não conta)."""
    lengths = resolved_lengths(segments)
    print("\n=== RITMO CONTRA AS REFERENCIAS ===")
    print("\n".join(plan_module.pacing_report(lengths)))
    for problem in plan_module.pacing_problems(lengths):
        print("PROBLEMA:", problem)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description='Corta o trailer "Ascend".')
    for flag in ("--music", "--takes", "--cues", "--fonts", "--work", "--out"):
        parser.add_argument(flag, required=True, type=Path)
    parser.add_argument("--analyze-only", action="store_true")
    parser.add_argument("--check", action="store_true", help="resolve o plano e mede o ritmo, sem renderizar")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    work_dir, out_prefix = args.work.resolve(), args.out.resolve()
    work_dir.mkdir(parents=True, exist_ok=True)
    out_prefix.parent.mkdir(parents=True, exist_ok=True)

    analysis = base.analyze_music(args.music.resolve(), work_dir)
    if args.analyze_only:
        return

    cues = json.loads(args.cues.resolve().read_text(encoding="utf-8"))
    entries = plan_module.plan_entries(analysis["beat_period"])
    segments, title_frames = base.resolve_plan(entries, cues, analysis)
    print_pacing(segments)
    if args.check:
        return

    font_src = args.fonts.resolve() / base.FONT_NAME
    if not font_src.exists():
        raise FileNotFoundError(f"Fonte não encontrada: {font_src}")
    shutil.copy2(font_src, work_dir / base.FONT_NAME)

    takes_dir = args.takes.resolve()
    rendered = [base.render_segment(seg, takes_dir, work_dir) for seg in segments]
    rendered.append(base.render_title(title_frames, work_dir))
    picture = base.concat_picture(rendered, work_dir)

    outputs = {name: out_prefix.parent / f"{out_prefix.name}_{name}.mp4" for name in ("full", "leve", "whatsapp")}
    music = args.music.resolve()
    base.encode_full(picture, music, outputs["full"], work_dir)
    base.encode_two_pass(picture, music, outputs["leve"], base.LEVE_TARGET_MB, work_dir, "pass_leve")
    base.encode_two_pass(picture, music, outputs["whatsapp"], base.WHATSAPP_TARGET_MB, work_dir, "pass_wa", x264_params="aq-mode=3")
    base.print_quality_report(outputs["full"], list(outputs.values()))


if __name__ == "__main__":
    main()
