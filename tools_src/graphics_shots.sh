#!/usr/bin/env bash
# Prints da frente de gráficos, sempre nas mesmas câmeras e horas, para comparar antes e depois.
# Uso: bash tools_src/graphics_shots.sh <rótulo> [pasta]     (rótulo: antes, depois, ...)
# Sai <pasta>/<rótulo>_<vista>_<hora>.png; pasta padrão docs/review/graficos.
# Horas: manha 0.18 (a do jogo ao abrir), dourada 0.45, poente 0.49, noite 0.75.
# Para o "antes" do mesmo dia: rodar num checkout do commit anterior à mudança.
set -euo pipefail

cd "$(dirname "$0")/.."

LABEL="$1"
FOLDER="${2:-docs/review/graficos}"
HUB_CAMERAS="AvenueEye LawnEye SpawnEye OutsideWestEye"
WILDS_VIEWS="horizon forest river"
HOURS="manha:0.18 dourada:0.45 poente:0.49 noite:0.75"

mkdir -p "$FOLDER"

for hour in $HOURS; do
	name="${hour%%:*}"
	time_of_day="${hour##*:}"

	for camera in $HUB_CAMERAS; do
		bash tools_src/shot.sh res://tests/shots/hub_shots.tscn \
			"$FOLDER/${LABEL}_vila_${camera}_${name}.png" "$camera" \
			--character=male --time-of-day="$time_of_day"
	done

	for view in $WILDS_VIEWS; do
		bash tools_src/shot.sh res://tests/shots/wilds_shots.tscn \
			"$FOLDER/${LABEL}_mundo_${view}_${name}.png" "" \
			--view="$view" --time-of-day="$time_of_day"
	done
done
