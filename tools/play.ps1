# Starts the game from the project files.
. "$PSScriptRoot\common.ps1"
Invoke-Godot @("--headless", "--import", "--quiet") | Out-Null
Start-Process ((Find-Godot) -replace "_console", "") "--path `"$Project`""
