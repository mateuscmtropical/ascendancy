#!/usr/bin/env bash
# Placar de balanceamento dos bichos do andar 1: roda tests/shots/creature_fight.tscn headless, no
# passo fixo de 60 quadros por segundo (mais rápido que o tempo real), para cada bicho, tamanho de
# bando e tática (sword = só espada; guard = espada, escudo e esquiva; magic = guard e bola de fogo).
# Uso: tools_src/creature_balance.sh [godot]   (padrão: o Godot portátil de tools/ ou "godot")
set -uo pipefail

cd "$(dirname "$0")/.."

GODOT="${1:-}"

if [ -z "$GODOT" ]; then
	GODOT=tools/Godot_v4.7.2-stable_win64_console.exe
	[ -x "$GODOT" ] || GODOT=godot
fi

# bicho:bando[:bandos] (bandos separados, cada um de um lado: "puxar dois bandos")
MATCHUPS="${MATCHUPS:-boar:2 boar:2:2 slime:5 slime:5:2 wolf:4 wolf:4:2 goblin:1 goblin:4 goblin:4:2}"
TACTICS="sword guard magic"

for matchup in $MATCHUPS; do
	for tactic in $TACTICS; do
		IFS=: read -r creature pack groups <<<"$matchup"
		groups="${groups:-1}"
		line="$(timeout 300 "$GODOT" --headless --audio-driver Dummy --fixed-fps 60 --path . \
			res://tests/shots/creature_fight.tscn -- \
			--creature="$creature" --tactic="$tactic" --pack="$pack" --groups="$groups" 2>&1 | grep '^LUTA')"
		echo "${line:-LUTA $creature $tactic x$pack: sem placar (erro?)} (bando $pack x $groups)"
	done
done
