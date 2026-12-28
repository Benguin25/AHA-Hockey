# Starts two to four real copies of the game on this PC, playing each other with a fake
# bad connection, and saves pictures of all of them in screenshots\online.
param([string]$Mode = "versus", [int]$Ping = 120, [string]$Leaver = "friend", [string]$Way = "invite", [int]$People = 2)
. "$PSScriptRoot\common.ps1"
$out = Join-Path $Project "screenshots\online"
New-Item -ItemType Directory -Force $out | Out-Null
Get-ChildItem $out -Include *.jpg, *.txt, *.log, *.err -Recurse | Remove-Item
$godot = Find-Godot
$roles = @("host", "friend", "friend2", "friend3")[0..($People - 1)]
$runs = foreach ($role in $roles) {
    $at = [array]::IndexOf($roles, $role)
    $place = "$(960 * ($at % 2)),$(40 + 500 * [Math]::Floor($at / 2))"
    $arguments = "--path `"$Project`" --windowed --resolution 960x540 --position $place res://tools/online_check.tscn -- $role $Mode $Ping $Leaver `"$($out -replace '\\', '/')`" $Way $People"
    $process = Start-Process $godot $arguments -NoNewWindow -PassThru -RedirectStandardOutput "$out\$role.log" -RedirectStandardError "$out\$role.err"
    $null = $process.Handle
    $process
}
$until = (Get-Date).AddSeconds(90)
foreach ($run in $runs) {
    $left = [int][Math]::Max(1, ($until - (Get-Date)).TotalMilliseconds)
    if (-not $run.WaitForExit($left)) { Write-Output "Took too long, stopped"; Stop-Process $run }
}
foreach ($role in $roles) {
    Get-Content "$out\$role.log" | Where-Object { $_ -match "^(host|friend\d?):" }
    Get-Content "$out\$role.err" | Where-Object { $_ -notmatch "resources still in use|resource.cpp" } | Select-Object -First 8
}
