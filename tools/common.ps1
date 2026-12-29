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

# Gets the newest version and the captured animations, which have a private repo of their own.
# Whatever goes wrong here, what is on this PC is used. $Newest says if it worked.
function Update-Game {
    $ErrorActionPreference = "Continue"
    $script:Newest = $false
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Write-Output "Git is not installed, so this may be an old version."; return }
    $env:GIT_TERMINAL_PROMPT = "0"
    Write-Output "Getting the newest version..."
    git -C $Project pull --ff-only --quiet
    if ($LASTEXITCODE -ne 0) { Write-Output "Could not update the game. Using the version on this PC." }
    else { $script:Newest = $true }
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
