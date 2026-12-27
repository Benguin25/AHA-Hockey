# Plays AI-vs-AI games with no window, several at once, and prints the numbers
# from CLAUDE.md. Example: tools\ai_games.ps1 -Games 40 -Team0 pro -Team1 pro
# -Try "ai.mark_near=4 sim.wrist_error=1" tries values without touching the files.
param([int]$Games = 40, [string]$Team0 = "pro", [string]$Team1 = "pro", [int]$Seed = 1, [switch]$Five, [string]$Hands = "", [string]$Style = "normal", [int]$AtOnce = 0, [string]$Try = "")
. "$PSScriptRoot\common.ps1"
$godot = Find-Godot
$out = Join-Path $Project ".tools\ai-games\$Team0-$Team1-$PID"
New-Item -ItemType Directory -Force $out | Out-Null
# Leave a couple of cores for everything else on the PC.
$workers = [Math]::Min($Games, [Math]::Max(1, [Environment]::ProcessorCount - 2))
if ($AtOnce -gt 0) { $workers = [Math]::Min($Games, $AtOnce) }
$started = Get-Date
$files = @()
$runs = for ($i = 0; $i -lt $workers; $i++) {
    $count = [Math]::Floor($Games / $workers) + [int]($i -lt $Games % $workers)
    $file = Join-Path $out "$i.json"
    $files += $file
    $arguments = "--headless --path `"$Project`" -s res://tests/ai_games.gd -- $Seed $count $Team0 $Team1 `"$file`" $(if ($Five) { "five" }) $Hands style=$Style $Try"
    $process = Start-Process $godot $arguments -NoNewWindow -PassThru -RedirectStandardOutput "$file.log" -RedirectStandardError "$file.err"
    $null = $process.Handle
    $process
    $Seed += $count
}
$runs | ForEach-Object { $_.WaitForExit() }
$files | ForEach-Object { Get-Content "$_.err" } | Select-Object -Unique -First 20
Write-Output "$Team0 vs $Team1, $Style, $([int]((Get-Date) - $started).TotalSeconds) s"
Invoke-Godot (@("--headless", "-s", "res://tests/ai_games.gd", "--", "report") + $files) | Where-Object { $_ -and $_ -notmatch "^Godot Engine" }
$code = $LASTEXITCODE
Remove-Item -Recurse $out
exit $code
