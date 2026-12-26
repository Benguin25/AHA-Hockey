#!/bin/bash
# Puts the Mixamo files on our skeleton, several at a time. Needs assets/private/mixamo (ASSETS.md).
cd "$(dirname "$0")/.." || exit 1
n=${1:-7}
for ((i = 0; i < n; i++)); do timeout 60 godot --headless --path . -s res://tools/bake_mocap.gd -- $i $n 2>&1 | grep -v "^Godot\|^$" & done
wait
