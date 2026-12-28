# Runs every headless test, several Godots at once: one per test file, and one
# per test in the slow files.
# Exit code is not 0 if anything fails.
. "$PSScriptRoot\common.ps1"
Invoke-Godot @("--headless", "--import", "--quiet")

$godot = Find-Godot
$logs = Join-Path $Project ".tools\test-logs"
New-Item -ItemType Directory -Force $logs | Out-Null
$slow = "test_net_play.gd", "test_net.gd", "test_people.gd", "test_fight.gd", "test_goalies.gd", "test_puck.gd", "test_shifts.gd", "test_pro.gd", "test_smash.gd", "test_penalties.gd"
$jobs = foreach ($file in Get-ChildItem "$Project\tests\test_*.gd" | Where-Object Name -ne "test_case.gd" |
    Sort-Object Name) {
    if ($file.Name -in $slow) {
        Select-String -Path $file.FullName -Pattern "^func (test_\w+)" |
            ForEach-Object { "$($file.Name):$($_.Matches[0].Groups[1].Value)" }
    } else { $file.Name }
}
# The longest first, so nothing is left waiting for one of them at the end.
$long = "test_four_people", "test_one_bad", "test_a_shout", "test_whole_games", "test_level_games", "test_net_play", "test_pro", "test_fight", "test_rules", "test_the_friends_replay", "test_ai_fights", "test_no_two", "test_goalies"
$jobs = $jobs | Sort-Object { $job = $_; $at = 0; while ($at -lt $long.Count -and $job -notlike "*$($long[$at])*") { $at++ }; $at }
# Leave a couple of cores for everything else on the PC.
$limit = [Math]::Max(1, [Environment]::ProcessorCount - 2)
$runs = @()
foreach ($job in $jobs) {
    while (@($runs | Where-Object { -not $_.Process.HasExited }).Count -ge $limit) { Start-Sleep -Milliseconds 100 }
    $log = Join-Path $logs "$($job -replace '[:.]', '_').log"
    $arguments = "--headless --path `"$Project`" -s res://tests/run_tests.gd -- $job"
    $process = Start-Process $godot $arguments -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    $null = $process.Handle  # Needed so ExitCode is available later.
    $runs += [pscustomobject]@{ Name = $job; Process = $process; Log = $log }
}
$failed = 0
foreach ($run in $runs) {
    $run.Process.WaitForExit()
    Write-Output "== $($run.Name)"
    Get-Content $run.Log | Where-Object { $_ -and $_ -notmatch "^Godot Engine" }
    $errors = Get-Content "$($run.Log).err"
    $errors
    if ($run.Process.ExitCode -ne 0 -or ($errors -match "ERROR")) {
        $failed++
        Write-Output "FAILED: $($run.Name), exit code $($run.Process.ExitCode)"
    }
}
if ($failed) { Write-Output "FAILED: $failed test file(s)"; exit 1 }
Write-Output "ALL TESTS PASSED"
exit 0
