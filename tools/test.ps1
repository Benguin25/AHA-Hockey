# Runs every headless test, one Godot per test file, all at once.
# Exit code is not 0 if anything fails.
. "$PSScriptRoot\common.ps1"
Invoke-Godot @("--headless", "--import", "--quiet")

$godot = Find-Godot
$logs = Join-Path $Project ".tools\test-logs"
New-Item -ItemType Directory -Force $logs | Out-Null
$runs = foreach ($file in Get-ChildItem "$Project\tests\test_*.gd" | Where-Object Name -ne "test_case.gd") {
    $log = Join-Path $logs "$($file.BaseName).log"
    $arguments = "--headless --path `"$Project`" -s res://tests/run_tests.gd -- $($file.Name)"
    $process = Start-Process $godot $arguments -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    $null = $process.Handle  # Needed so ExitCode is available later.
    [pscustomobject]@{ Name = $file.Name; Process = $process; Log = $log }
}
$failed = 0
foreach ($run in $runs) {
    $run.Process.WaitForExit()
    Write-Output "== $($run.Name)"
    Get-Content $run.Log | Where-Object { $_ -and $_ -notmatch "^Godot Engine" }
    $errors = Get-Content "$($run.Log).err"
    $errors
    if ($run.Process.ExitCode -ne 0 -or ($errors -match "ERROR")) { $failed++ }
}
if ($failed) { Write-Output "FAILED: $failed test file(s)"; exit 1 }
Write-Output "ALL TESTS PASSED"
exit 0
