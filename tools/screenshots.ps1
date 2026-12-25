# Plays the real game in a window with scripted input and saves screenshots/.
. "$PSScriptRoot\common.ps1"
Invoke-Godot @("--windowed", "--resolution", "1920x1080", "res://tools/capture.tscn")
exit $LASTEXITCODE
