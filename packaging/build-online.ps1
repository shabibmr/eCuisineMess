# Build the online installer:
#   dist\online\ecuisine_mess_payload_<ver>.zip   upload this to -PayloadBaseUrl
#   dist\online\ecuisine_mess_online_setup_<ver>.exe   give this to the client
# The payload is staged from a fresh build, so local config, logs and database dumps never get in.
# Nothing is uploaded by this script.
param(
    [string]$PayloadBaseUrl = "https://algoray.tech/eCusineMess/prod",
    [switch]$SkipFlutter
)

$ErrorActionPreference = "Stop"
$Packaging = $PSScriptRoot
$Root = Split-Path -Parent $Packaging
$FlutterDir = Join-Path $Root "ecuisine_mess"
$Out = Join-Path $Packaging "dist\online"
$Work = Join-Path $Packaging "build\online"
$Stage = Join-Path $Work "stage"
$Venv = Join-Path $Packaging ".venv"

function Assert-Ok($what) { if ($LASTEXITCODE -ne 0) { throw "$what failed (exit $LASTEXITCODE)" } }

$iscc = @(
    "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
    "$env:ProgramFiles\Inno Setup 6\ISCC.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw "Inno Setup 6 (ISCC.exe) not found" }

if ((Get-Content (Join-Path $FlutterDir "pubspec.yaml") -Raw) -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)') {
    throw "No version in pubspec.yaml"
}
$version = $Matches[1]

if (-not $SkipFlutter) {
    Push-Location $FlutterDir
    try { flutter build windows --release; Assert-Ok "flutter build" } finally { Pop-Location }
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
New-Item -ItemType Directory -Force -Path $Out, "$Stage\tools", "$Stage\sql" | Out-Null

$venvPy = Join-Path $Venv "Scripts\python.exe"
if (-not (Test-Path $venvPy)) { py -3.13 -m venv $Venv; Assert-Ok "venv" }
& $venvPy -m pip install -r (Join-Path $Root "backend_api\requirements.txt") pyinstaller --quiet
Assert-Ok "pip install"
Push-Location $Packaging
try {
    & $venvPy -m PyInstaller .\mess-api.spec --distpath "$Work\api" --workpath "$Work\pyi" --noconfirm --clean
    Assert-Ok "PyInstaller"
}
finally { Pop-Location }

Copy-Item "$FlutterDir\build\windows\x64\runner\Release\*" $Stage -Recurse -Exclude *.lib, *.exp
Copy-Item "$Work\api\mess-api" "$Stage\server" -Recurse
foreach ($s in "mess-service.ps1", "install-services.ps1", "uninstall-services.ps1") {
    Copy-Item (Join-Path $Packaging "tools\$s") "$Stage\tools"
}
Copy-Item "$Root\database\schema.sql", "$Root\database\seed.sql" "$Stage\sql"

$zip = Join-Path $Out "ecuisine_mess_payload_$version.zip"
if (Test-Path $zip) { Remove-Item -LiteralPath $zip -Force }
$items = (Get-ChildItem $Stage).Name
& "$env:SystemRoot\System32\tar.exe" -a -cf $zip -C $Stage @items
Assert-Ok "zip"
$sha = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()

$url = "$($PayloadBaseUrl.TrimEnd('/'))/$(Split-Path -Leaf $zip)"
& $iscc "/DMyAppVersion=$version" "/DPayloadUrl=$url" "/DPayloadSha=$sha" (Join-Path $Packaging "ecuisine_mess_online.iss")
Assert-Ok "Inno Setup"

Write-Host "`nSetup:   $Out\ecuisine_mess_online_setup_$version.exe"
Write-Host "Payload: $zip"
Write-Host "Upload the payload so that it is served at: $url"
