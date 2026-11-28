<#
.SYNOPSIS
Downloads official AMD FidelityFX SDK DX12 runtime DLLs from GPUOpen's GitHub
releases into the target folder for use with VICTORY_FIDELITYFX_DIR.
#>
param(
    [string]$OutDir = ".\fidelityfx"
)

$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$headers = @{ "User-Agent" = "victory-bygone-setup" }
$releases = Invoke-RestMethod -Uri "https://api.github.com/repos/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/releases" -Headers $headers
$asset = $null
foreach ($rel in $releases) {
    $asset = $rel.assets | Where-Object { $_.name -match '\.zip$' } | Select-Object -First 1
    if ($asset) { break }
}
if (-not $asset) {
    throw "No prebuilt FidelityFX SDK .zip release asset found on GPUOpen GitHub."
}

$zip = Join-Path $env:TEMP "fidelityfx_sdk.zip"
$ext = Join-Path $env:TEMP "fidelityfx_sdk_ext"
Write-Host "Downloading $($asset.name)..."
Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -UseBasicParsing
if (Test-Path $ext) { Remove-Item -Recurse -Force $ext }
Expand-Archive -Path $zip -DestinationPath $ext -Force

Get-ChildItem $ext -Recurse -Filter "amd_fidelityfx_*_dx12.dll" |
    Where-Object { $_.FullName -notmatch 'arm64|x86\\|32' } |
    ForEach-Object {
        Copy-Item -Force $_.FullName (Join-Path $OutDir $_.Name)
        Write-Host "Installed $($_.Name) ($($_.Length) bytes) -> $OutDir"
    }

Remove-Item -Force $zip
Remove-Item -Recurse -Force $ext
Write-Host "Done. Set VICTORY_FIDELITYFX_DIR=$((Resolve-Path $OutDir).Path)"
