#!/bin/bash
# Real copies of the game without a window play a tournament together: night_check.sh own|shared|season [people] [ping]
cd "$(dirname "$0")/.." || exit 1
people=${2:-3}; ping=${3:-60}; out=$(mktemp -d)
run() { timeout "${LONG:-85}" godot --headless --path . res://tools/night_check.tscn -- "$1" "$2" "$ping" none "$out" invite "$people" 2>&1 | grep -E "^(host|friend.?):|SCRIPT|ERROR|at: .*gd"; }
run host "$1" &
run friend "$1" &
[ "$people" -gt 2 ] && run friend2 "$1" &
[ "$people" -gt 3 ] && run friend3 "$1" &
wait
rm -rf "$out"
