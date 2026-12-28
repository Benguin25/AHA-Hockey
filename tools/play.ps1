# Starts the game from the project files.
. "$PSScriptRoot\common.ps1"

# Gets the newest version and the captured animations, which have a private repo of their own.
# Whatever goes wrong here, the game still starts with what is on this PC.
function Update-Game {
    $ErrorActionPreference = "Continue"
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Write-Output "Git is not installed, so this may be an old version."; return }
    $env:GIT_TERMINAL_PROMPT = "0"
    Write-Output "Getting the newest version..."
    git -C $Project pull --ff-only --quiet
    if ($LASTEXITCODE -ne 0) { Write-Output "Could not update the game. Starting the version on this PC." }
    $private = Join-Path $Project "assets\private"
    if (Test-Path "$private\.git") {
        git -C $private pull --ff-only --quiet
    } elseif (Test-Path $private) {
        Write-Output "assets\private is not linked to GitHub, so it was left as it is."
        return
    } else {
        git clone --quiet https://github.com/Benguin25/AHA-Hockey-private.git $private
    }
    if ($LASTEXITCODE -ne 0) { Write-Output "Could not update the animations. Is this PC signed in to GitHub?" }
}

Update-Game
Invoke-Godot @("--headless", "--import", "--quiet") | Out-Null
Start-Process ((Find-Godot) -replace "_console", "") "--path `"$Project`""
