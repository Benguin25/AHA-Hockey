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

# The same, but stopped after so many seconds, so a mistake never leaves a window open.
function Invoke-GodotFor([int]$Seconds, [string]$Log, [string]$Arguments) {
    $process = Start-Process (Find-Godot) "--path `"$Project`" $Arguments" -NoNewWindow -PassThru -RedirectStandardOutput $Log -RedirectStandardError "$Log.err"
    $null = $process.Handle
    if (-not $process.WaitForExit($Seconds * 1000)) {
        # The console program starts the real one, so both have to go.
        taskkill /T /F /PID $process.Id | Out-Null
        Write-Output "Took too long, stopped"
    }
    Get-Content $Log, "$Log.err"
}
