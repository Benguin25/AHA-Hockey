#!/bin/bash
# Real copies of the game without a window, to time replays: stops_check.sh alone|online [none|both|one] [ping] [goal|hurt]
cd "$(dirname "$0")/.." || exit 1
skip=${2:-none}; ping=${3:-100}; what=${4:-goal}; out=$(mktemp -d)
run() { timeout 60 godot --headless --path . res://tools/stops_check.tscn -- "$1" versus "$ping" "$skip" "$out" invite 2 "$what" 2>&1 | grep -E "^(alone|host|friend):|SCRIPT|at: .*gd"; }
if [ "$1" = online ]; then
	run host & run friend & wait
else
	run alone
fi
rm -rf "$out"
