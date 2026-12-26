# Starts two real copies of the game on this PC, playing each other with a fake
# bad connection, and saves pictures of both in screenshots\online.
param([string]$Mode = "versus", [int]$Ping = 120, [string]$Leaver = "friend", [string]$Way = "invite")
. "$PSScriptRoot\common.ps1"
$out = Join-Path $Project "screenshots\online"
New-Item -ItemType Directory -Force $out | Out-Null
Get-ChildItem $out -Include *.jpg, *.txt, *.log, *.err -Recurse | Remove-Item
$godot = Find-Godot
$runs = foreach ($role in "host", "friend") {
    $x = if ($role -eq "host") { 0 } else { 960 }
    $arguments = "--path `"$Project`" --windowed --resolution 960x540 --position $x,100 res://tools/online_check.tscn -- $role $Mode $Ping $Leaver `"$($out -replace '\\', '/')`" $Way"
    $process = Start-Process $godot $arguments -NoNewWindow -PassThru -RedirectStandardOutput "$out\$role.log" -RedirectStandardError "$out\$role.err"
    $null = $process.Handle
    $process
}
foreach ($run in $runs) {
    if (-not $run.WaitForExit(50000)) { Write-Output "Took too long, stopped"; Stop-Process $run }
}
foreach ($role in "host", "friend") {
    Get-Content "$out\$role.log" | Where-Object { $_ -match "^(host|friend):" }
    Get-Content "$out\$role.err" | Where-Object { $_ -notmatch "resources still in use|resource.cpp" } | Select-Object -First 8
}
