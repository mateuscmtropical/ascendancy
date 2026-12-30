#!/usr/bin/env bash
# Confere os shaders da primeira vez: abre o jogo de verdade (cena principal) com os caches de
# shader apagados e conta o que compila em cada lugar e magia (tests/shots/first_sight_check.gd
# entra como autoload).
# Uso: GODOT=<binário> tools_src/first_sight.sh [argumentos da cena: --only=mata,...]
# Usa uma pasta de usuário própria: o jogo salvo e as opções de quem joga ficam como estão.
# GRAPHICS troca as opções gráficas gravadas ("MSAA=1 INDIRECT_LIGHT=1 SHADOWS=1", as do dono).
set -euo pipefail

cd "$(dirname "$0")/.."

GODOT=${GODOT:-tools/Godot_v4.7.2-stable_win64_console.exe}
GRAPHICS=${GRAPHICS:-MSAA=1 INDIRECT_LIGHT=1 SHADOWS=1}
USER_NAME=ascendancy_first_sight

if [ -n "${APPDATA:-}" ]; then
	user_dir="$APPDATA/$USER_NAME"
else
	user_dir="${XDG_DATA_HOME:-$HOME/.local/share}/$USER_NAME"
fi

export __GL_SHADER_DISK_CACHE_PATH="$user_dir/driver"

rm -rf "$user_dir"
mkdir -p "$user_dir/driver"
{
	echo "[settings]"
	echo "GRAPHICS_DEFAULTS_VERSION=2"

	for choice in $GRAPHICS; do
		echo "$choice"
	done
} >"$user_dir/settings.cfg"

cat >override.cfg <<CFG
[application]

config/use_custom_user_dir=true
config/custom_user_dir_name="$USER_NAME"

[autoload]

FirstSight="*res://tests/shots/first_sight_check.gd"

[display]

window/size/no_focus=true
CFG
trap 'rm -f override.cfg' EXIT

timeout "${CHECK_TIMEOUT:-1500}" "$GODOT" ${CHECK_FLAGS:-} --path . --audio-driver Dummy -- "$@" 2>&1 |
	grep -aE "CHECK|SCRIPT ERROR|ERROR|at:" || true
