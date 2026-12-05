#!/usr/bin/env bash
# A medição padrão só de CPU, sem placa nem tela (nuvem Linux, --headless): o mesmo roteiro de
# fps_standard.sh (tests/shots/headless_bench.gd), com tempo de jogo fixo em 60 quadros por segundo.
# Não mexe em docs/fps_padrao.csv (esse é o histórico da placa). Compara ganho relativo, não fps de PC.
# Uso: tools_src/cpu_standard.sh <godot> <saída.json>   (o projeto já importado na pasta atual)
set -euo pipefail

cd "$(dirname "$0")/.."
godot=${1:?caminho do godot}
out=${2:?arquivo .json de saída}

timeout 1500 "$godot" --headless --audio-driver Dummy --fixed-fps 60 --path . \
	res://tests/shots/headless_bench.tscn -- "--out=$out" 2>&1 \
	| grep -a --line-buffered -E "SCRIPT ERROR|Parse Error|BENCH cpu" | cut -c1-400
