#!/usr/bin/env bash
# O Godot escolhe a thread de desenho antes de carregar os scripts do jogo.
# Com o renderer dummy do 4.7.2, criar e liberar malhas em threads diferentes
# pode invalidar RIDs. A opção vale apenas para este processo.
set -eu
cd "$(dirname "$0")/.."

selection=(-gdir=res://tests/unit -ginclude_subdirs)
for arg in "$@"; do
	case "$arg" in
		-gtest|-gtest=*|-gdir|-gdir=*) selection=() ;;
	esac
done

exec "${GODOT:-godot}" --headless --render-thread safe --audio-driver Dummy --path . \
	-s addons/gut/gut_cmdln.gd -gexit "${selection[@]}" "$@"
