#!/bin/bash
# Runs a scene that draws, on a machine without a screen: draw.sh res://tools/smash_look.tscn [arguments]
# FIXED=1 runs it at 60 frames of game time a second however slowly they are drawn.
cd "$(dirname "$0")/.." || exit 1
scene=$1; shift
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json}
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --windowed --resolution "${SIZE:-800x450}" ${FIXED:+--fixed-fps 60} "$scene" -- "$@"
