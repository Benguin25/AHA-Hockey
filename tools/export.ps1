# Builds build\AHAHockey.exe, one file with everything inside. -Name gives it
# another name, for when the old one is still open.
# Needs Godot's Windows template at .tools\windows_release_x86_64.exe. If it is
# missing, this downloads the official template pack (1.35 GB), checks it
# against Godot's published checksum and keeps only that one file.
param([string]$Name = "AHAHockey")
. "$PSScriptRoot\common.ps1"
$template = Join-Path $Project ".tools\windows_release_x86_64.exe"
if (-not (Test-Path $template)) {
    $base = "https://github.com/godotengine/godot/releases/download/4.8-stable"
    $packed = "Godot_v4.8-stable_export_templates.tpz"
    $pack = Join-Path $Project ".tools\$packed"
    New-Item -ItemType Directory -Force (Split-Path $pack) | Out-Null
    Write-Output "Downloading Godot export templates (1.35 GB)..."
    curl.exe -fL -o $pack "$base/$packed"
    if ($LASTEXITCODE -ne 0) { throw "Download failed" }
    $sums = (curl.exe -fsSL "$base/SHA512-SUMS.txt") -match "  $([regex]::Escape($packed))$"
    if ((Get-FileHash $pack -Algorithm SHA512).Hash -ne ($sums[0] -split " ")[0]) {
        Remove-Item $pack
        throw "Template download does not match Godot's checksum"
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($pack)
    $entry = $zip.GetEntry("templates/windows_release_x86_64.exe")
    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $template)
    $zip.Dispose()
    Remove-Item $pack
}
New-Item -ItemType Directory -Force (Join-Path $Project "build") | Out-Null
$exe = Join-Path $Project "build\$Name.exe"
if (Test-Path $exe) { Remove-Item $exe }
Invoke-Godot @("--headless", "--export-release", "Windows", "build/$Name.exe")
if (-not (Test-Path $exe)) { throw "Export failed" }
Write-Output "Built $exe"
