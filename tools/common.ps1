# Shared by the other scripts: finds Godot and runs it.
$ErrorActionPreference = "Stop"
$Project = Split-Path $PSScriptRoot -Parent

function Find-Godot {
    $found = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_v4.8*_console.exe" -ErrorAction SilentlyContinue |
        Sort-Object Name | Select-Object -Last 1
    if (-not $found) {
        throw "Godot 4.8 not found. Install it with: winget install --id GodotEngine.GodotEngine -e"
    }
    return $found.FullName
}

function Invoke-Godot([string[]]$GodotArgs) {
    & (Find-Godot) --path $Project @GodotArgs
    return
}
