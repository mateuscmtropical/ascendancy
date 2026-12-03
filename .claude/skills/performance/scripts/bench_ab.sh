#!/usr/bin/env bash
# Fps da explosão no mundo aberto, alternando commits na MESMA pasta e com os mesmos raios.
# Uso: bench_ab.sh <worktree descartável> <rodadas> <commit> [commit...]
# Ambiente: HOLD segundos de carga (8), SECS duração (22), SEED dos raios, PROFILE=1 mede por função,
# EXTRA=<script python> muda os arquivos da rodada (log de depuração), COLD=1 apaga o cache de
# shaders antes da primeira rodada. Saídas em $OUT (padrão: pasta temporária).
# A worktree é limpa a cada rodada: nunca apontar para uma com trabalho dentro.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
worktree=$1
rounds=$2
shift 2
out=${OUT:-$(mktemp -d)}
godot=tools/Godot_v4.7.2-stable_win64_console.exe
# Com perfilador o número é mais baixo: serve para achar o peso, não para comparar com o limpo.
tools=$(mktemp -d)
cp "$here"/* "$tools"
trap 'rm -rf "$tools"' EXIT

cd "$worktree"
[ "$(git rev-parse --show-toplevel)" != "$(cd "$here" && git rev-parse --show-toplevel)" ] || {
	echo "use outra worktree: esta seria limpa"
	exit 1
}

if [ -n "$(git status --porcelain -- features art tests)" ] && [ ! -e .bench_worktree ]; then
	echo "worktree com mudança: limpe antes"
	exit 1
fi

touch .bench_worktree

for round in $(seq "$rounds"); do
	for commit in "$@"; do
		log="$out/${commit//\//_}.$round.txt"
		git checkout -q -- .
		git clean -fdq features art tests
		git checkout -q "$commit"

		if [ -n "${EXTRA:-}" ]; then
			python "$(cygpath -w "$EXTRA")"
		fi

		if [ -n "${PROFILE:-}" ]; then
			python "$(cygpath -w "$tools/profile_functions.py")" "$(cygpath -m "$PWD")" | tail -3
			git apply --ignore-whitespace "$tools/play_bench_phases.patch"
		fi

		sed -i 's/"--spell": "3,[0-9.]*"/"--spell": "3,'"${HOLD:-8}"'"/; s/"--seconds": "\(16\|36\)"/"--seconds": "'"${SECS:-22}"'"/' tests/shots/play_bench.gd

		for file in features/sky/storm.gd features/wilds/lightning_strikes.gd features/sky/storm_bolts.gd; do
			printf '\n\nfunc _init() -> void:\n\t_random.seed = %s\n' "${SEED:-$((100 + round))}" >>"$file"
		done

		# Com erro de script o jogo abriria parado (ou com alerta na tela): a rodada é pulada.
		if timeout 560 $godot --headless --audio-driver Dummy --path . --import 2>&1 | grep -aE "SCRIPT ERROR|Parse Error" | head -5 | tee "$log" | grep -q .; then
			echo "## $commit $round não compila:"
			cat "$log"
			continue
		fi

		if [ -n "${COLD:-}" ] && [ "$round" = 1 ]; then
			rm -f Godot/app_userdata/Ascendancy/vulkan/pipelines.*.cache
		fi

		sleep 8
		env BENCH_SCENE=res://tests/shots/play_bench.tscn BENCH_TIMEOUT=400 bash tools_src/fps_bench.sh --scenarios=mundo_explosao >"$log" 2>&1 || true
		echo "## $commit $round"
		grep -aE "SCRIPT ERROR|fps=|timeline \[" "$log" | cut -c1-220 || true
	done
done

git checkout -q -- .
git clean -fdq features art tests
rm -f .bench_worktree
echo "logs: $out"
