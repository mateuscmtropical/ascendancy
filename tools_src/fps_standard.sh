#!/usr/bin/env bash
# A medição padrão de fps: um lançamento, sempre o mesmo roteiro (tests/shots/standard_bench.gd), ~3 min.
# Imprime cada etapa ao lado da rodada anterior e da meta, e guarda a rodada em docs/fps_padrao.csv.
# Uso: tools_src/fps_standard.sh [nome da rodada]   (padrão: o commit; com mudança por cima, commit+)
# Rodada suja (outro programa pesado aberto): apagar as linhas dela do csv.
set -euo pipefail

cd "$(dirname "$0")/.."

log=$(mktemp)
trap 'rm -f "$log"' EXIT
changed=$(git status --porcelain -- features art world core | head -1)
name=${1:-$(git rev-parse --short HEAD)${changed:++}}

timeout 300 tools/Godot_v4.7.2-stable_win64_console.exe --headless --audio-driver Dummy --path . --import 2>&1 \
	| grep -aE "SCRIPT ERROR|Parse Error" && exit 1
env BENCH_SCENE=res://tests/shots/standard_bench.tscn BENCH_TIMEOUT=500 bash tools_src/fps_bench.sh >"$log"
grep -E "SCRIPT ERROR|segundos|BENCH gpu|not settled" "$log" | cut -c1-240 || true
python tools_src/fps_standard.py "$name" "$(cygpath -w "$log")"
