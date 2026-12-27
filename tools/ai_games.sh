#!/bin/bash
# The same as ai_games.ps1, for Linux: ai_games.sh GAMES TEAM0 TEAM1 [five] [SEED] [STYLE] [lines]
cd "$(dirname "$0")/.." || exit 1
games=${1:-40}; a=${2:-pro}; b=${3:-pro}; five=$4; seed=${5:-1}; style=${6:-normal}
n=$(nproc); [ "$games" -lt "$n" ] && n=$games
out=$(mktemp -d); files=()
for ((i = 0; i < n; i++)); do
	count=$((games / n + (i < games % n))); files+=("$out/$i.json")
	godot --headless --path . -s res://tests/ai_games.gd -- $seed $count $a $b "$out/$i.json" $five "style=$style" "${@:7}" >/dev/null 2>"$out/$i.err" &
	seed=$((seed + count))
done
wait
cat "$out"/*.err | sort -u | head -20
godot --headless --path . -s res://tests/ai_games.gd -- report "${files[@]}" | grep -v "^Godot Engine"
code=${PIPESTATUS[0]}; rm -rf "$out"; exit $code
