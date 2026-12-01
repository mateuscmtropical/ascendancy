#!/usr/bin/env bash
# Mede fps jogando (tests/shots/play_bench.gd, todos os cenários num lançamento) na base e na mudança,
# uma logo depois da outra, na mesma condição da máquina, e imprime a tabela lado a lado.
# Uso: tools_src/fps_compare.sh <pasta_base> <pasta_mudanca> [argumentos extras do play_bench]
# Exemplo: tools_src/fps_compare.sh ../ascendancy-wt/base . --seconds=12
set -euo pipefail

base_dir=$(cd "$1" && pwd)
change_dir=$(cd "$2" && pwd)
shift 2

measure() {
	(cd "$1" && timeout 300 tools/Godot_v4.7.2-stable_win64_console.exe --headless --audio-driver Dummy \
		--path . --import >/dev/null 2>&1 || true
	env BENCH_SCENE=res://tests/shots/play_bench.tscn BENCH_TIMEOUT=600 bash tools_src/fps_bench.sh \
		--scenarios=all "$@") | grep -E "BENCH [a-z_]+ (fps|timeline)|ERROR"
}

echo "== base: $base_dir"
measure "$base_dir" "$@" | tee /tmp/fps_compare_base.txt
echo "== mudança: $change_dir"
measure "$change_dir" "$@" | tee /tmp/fps_compare_change.txt
echo "== resumo (fps / pior quadro ms)"
paste <(grep " fps=" /tmp/fps_compare_base.txt) <(grep " fps=" /tmp/fps_compare_change.txt) \
	| sed -E 's/BENCH ([a-z_]+) fps=([0-9.]+) .*worst_ms=([0-9.]+).*\tBENCH [a-z_]+ fps=([0-9.]+) .*worst_ms=([0-9.]+).*/\1: \2 -> \4 fps, pior \3 -> \5 ms/'
rm -f /tmp/fps_compare_base.txt /tmp/fps_compare_change.txt
