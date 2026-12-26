#!/bin/bash
# Runs a scene that draws, on a machine without a screen: draw.sh res://tools/smash_look.tscn [arguments]
cd "$(dirname "$0")/.." || exit 1
scene=$1; shift
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json}
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --windowed --resolution "${SIZE:-800x450}" "$scene" -- "$@"
