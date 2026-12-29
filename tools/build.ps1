# Gets the newest version and builds build\AHAHockey.exe, the one file to send to friends.
. "$PSScriptRoot\common.ps1"
$exe = Join-Path $Project "build\AHAHockey.exe"
if (Test-Path $exe) {
    # Windows does not let anybody replace a program that is running.
    try { [IO.File]::Open($exe, "Open", "ReadWrite", "None").Close() }
    catch { Write-Output "AHAHockey.exe is still open. Close the game and try again."; exit 1 }
}
Update-Game
$version = [regex]::Match((Get-Content (Join-Path $Project "project.godot") -Raw), 'config/version="([^"]+)"').Groups[1].Value
Write-Output "Building version $version. This takes a minute or two..."
Invoke-Godot @("--headless", "--import", "--quiet") | Out-Null
& "$PSScriptRoot\export.ps1"
Write-Output ""
if (-not $Newest) { Write-Output "CAREFUL: the update did not work, so this may be an old version." }
Write-Output "Done: version $version. Send this file to your friends:"
Write-Output $exe
Start-Process explorer.exe "/select,`"$exe`""
