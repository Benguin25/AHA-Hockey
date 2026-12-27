#!/bin/bash
# Double-click to play on a Mac. The same as play.bat on Windows.
cd "$(dirname "$0")" || exit 1
app="$PWD/.tools/Godot.app"
if [ ! -d "$app" ]; then
	echo "Godot 4.8 is missing. It should be at: $app"
	exit 1
fi
echo "Starting AHA Hockey 26..."
# Picks up new pictures, models and sounds after an update.
"$app/Contents/MacOS/Godot" --headless --path "$PWD" --import --quiet >/dev/null 2>&1
exec "$app/Contents/MacOS/Godot" --path "$PWD"
