#!/usr/bin/env bash
# sim_ai.sh <cena> <minutos> <semente_inicial> <quantas> [pasta_saida] [godot]
# Roda `quantas` simulações de IA em paralelo (sementes inicial, inicial+1, ...) com
# tests/sim/sim_main.gd, sem janela e sem som, e junta os relatórios em <pasta_saida>/resumo.json
# e resumo.txt (tools_src/sim_ai_merge.py). Variáveis: SIM_PARALELO (padrão = quantas),
# SIM_TEMPO_MAX (segundos reais por simulação, padrão 3000), SIM_EXTRA (argumentos a mais).
# Exemplo: bash tools_src/sim_ai.sh hub 10 1 6 sim_out ./godot
set -u
SCENE=${1:?cena (hub|wilds)}; MINUTES=${2:?minutos}; FIRST=${3:?semente}; COUNT=${4:?quantas}
OUT=${5:-sim_out}; GODOT=${6:-godot}
PARALLEL=${SIM_PARALELO:-$COUNT}; LIMIT=${SIM_TEMPO_MAX:-3000}
PY=$(command -v python3 || command -v python)
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$OUT"

run_one() {
  local seed=$1
  timeout "$LIMIT" "$GODOT" --headless --audio-driver Dummy --fixed-fps 60 --path . \
    -s res://tests/sim/sim_main.gd -- --seed="$seed" --minutes="$MINUTES" --scene="$SCENE" \
    --out="$OUT/${SCENE}_seed${seed}.json" ${SIM_EXTRA:-} > "$OUT/log_${SCENE}_seed${seed}.txt" 2>&1
  echo "seed $seed saiu com $?"
}
export -f run_one
export SCENE MINUTES OUT GODOT LIMIT SIM_EXTRA

seq "$FIRST" $((FIRST + COUNT - 1)) | xargs -P "$PARALLEL" -I{} bash -c 'run_one {}'
"$PY" -I "$HERE/sim_ai_merge.py" "$OUT" "$OUT"/${SCENE}_seed*.json
