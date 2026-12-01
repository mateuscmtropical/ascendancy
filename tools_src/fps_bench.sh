#!/usr/bin/env bash
# Benchmark de fps por camera (janela 64x64 fora da tela, render 1920x1080), sem foco nem som.
# Uso: tools_src/fps_bench.sh [argumentos do fps_bench.gd: --cameras=A,B --time-of-day=0.8 --disable=ssao,...]
set -euo pipefail

cd "$(dirname "$0")/.."

GODOT=tools/Godot_v4.7.2-stable_win64_console.exe
# Sem APPDATA (shell de fundo) o Godot não acha user:// e desliga o cache de shader: todo shader
# compila no primeiro uso e aparecem travões que o jogo de verdade não tem.
if [ -z "${APPDATA:-}" ]; then
	APPDATA=$(powershell -NoProfile -Command "[Environment]::GetFolderPath('ApplicationData')" | tr -d '\r')
	LOCALAPPDATA=$(powershell -NoProfile -Command "[Environment]::GetFolderPath('LocalApplicationData')" | tr -d '\r')
	export APPDATA LOCALAPPDATA
fi

cat > override.cfg <<'CFG'
[application]

boot_splash/show_image=false

[display]

window/size/no_focus=true
window/size/borderless=true
window/size/window_width_override=64
window/size/window_height_override=64
window/stretch/mode="viewport"
CFG

# GPU de notebook esquentada corta o clock e o fps cai pela metade (65 -> 36 no mesmo código).
# Espera (até 5 min) esfriar a BENCH_COOL_C graus antes de medir e registra temperatura e clock durante a medida.
cool_limit=${BENCH_COOL_C:-65}
gpu_log=$(mktemp)
trap 'rm -f override.cfg "$gpu_log"; kill ${gpu_watch:-} 2>/dev/null || true' EXIT

if command -v nvidia-smi >/dev/null; then
	for _ in $(seq 60); do
		[ "$(nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits)" -le "$cool_limit" ] && break
		sleep 5
	done
	nvidia-smi --query-gpu=temperature.gpu,clocks.gr --format=csv,noheader,nounits -l 2 >"$gpu_log" &
	gpu_watch=$!
fi

timeout ${BENCH_TIMEOUT:-900} "$GODOT" --path . --screen 0 --audio-driver Dummy "${BENCH_SCENE:-res://tests/shots/fps_bench.tscn}" \
	-- "$@" 2>&1 | grep -E "BENCH|PASS|ERROR" || true

if [ -s "$gpu_log" ]; then
	awk -F', ' '{ if ($1 > hot) hot = $1; if (low == "" || ($2 > 300 && $2 < low)) low = $2 }
		END { printf "BENCH gpu temp_max=%d clock_min_mhz=%d%s\n", hot, low, (hot >= 85 ? " QUENTE: numero nao vale" : "") }' "$gpu_log"
fi
