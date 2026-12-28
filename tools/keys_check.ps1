# Changes keys in the real game, plays with them, and starts it again to see that
# they were kept. Uses a settings folder of its own, never yours.
. "$PSScriptRoot\common.ps1"
$old = $env:APPDATA
$env:APPDATA = Join-Path $Project ".tools\keys-check"
if (Test-Path "$env:APPDATA\Godot\app_userdata\AHA Hockey\settings.cfg") { Remove-Item "$env:APPDATA\Godot\app_userdata\AHA Hockey\settings.cfg" }
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
try {
    foreach ($start in "change", "again") {
        Invoke-GodotFor 25 "$env:APPDATA\$start.log" "--windowed --resolution 1920x1080 res://tools/keys_check.tscn -- $start" | Where-Object { $_ -match "keys:|ERROR|NO BUTTON|too long" }
    }
} finally { $env:APPDATA = $old }
