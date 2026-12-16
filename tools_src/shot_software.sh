#!/usr/bin/env bash
# Print sem placa de vídeo (nuvem): Vulkan por software (lavapipe) dentro de um Xvfb.
# Serve para conferir cor, névoa e luz; não serve para fps. O mundo aberto leva ~5 min por print.
# Uma vez por máquina: apt-get update && apt-get install -y mesa-vulkan-drivers xvfb
# Uso: GODOT=<godot linux> bash tools_src/shot_software.sh <cena.tscn> <saida.png> [argumentos da cena...]
#   ex.: ... res://tests/shots/wilds_shots.tscn /tmp/poente.png --view=horizon --time-of-day=0.46
#   ex.: ... res://tests/shots/hub_shots.tscn /tmp/vila.png --camera=SpawnEye --character=male
set -euo pipefail

cd "$(dirname "$0")/.."

GODOT="${GODOT:?diga o caminho do Godot em GODOT=}"
SCENE="$1"
OUTPUT="$(realpath -m "$2")"
EXTRA_ARGUMENTS=("${@:3}")

xvfb-run -a -s "-screen 0 1280x720x24" timeout 900 "$GODOT" --path . --rendering-driver vulkan \
	--audio-driver Dummy --resolution 960x540 "$SCENE" \
	-- --shot-out="$OUTPUT" "${EXTRA_ARGUMENTS[@]}" 2>&1 | grep -E "SHOT|MEASURE|SCRIPT ERROR" || true
