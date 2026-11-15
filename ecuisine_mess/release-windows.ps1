#Requires -Version 7.0
<#
.SYNOPSIS
  One-shot Windows release: bump version, build, package, upload, publish the update doc.
  After it succeeds, every installed eCuisine Mess picks up the update on its next check.

.DESCRIPTION
  1. Bump version in pubspec.yaml and windows_installer\setup_script.iss
  2. flutter build windows --release
  3. Compile the Inno Setup installer
  4. SHA-256 of the installer
  5. scp to algo:/var/www/html/algo_cloud/eCusineMess/prod/ and verify (remote hash + public URL)
  6. Write app_updates/windows_frontend in Firestore (done last, so clients never see a missing file)

  If anything fails before step 6, the version bump is reverted.

.PARAMETER Version
  New x.y.z. Default: current patch + 1.
.PARAMETER Build
  New build number. Default: current build + 1.
.PARAMETER Mandatory
  Force the update (silent install, no skip).
.PARAMETER ReleaseNotes
  Text shown in the update dialog.
.PARAMETER BuildOnly
  Stop after step 4 (keeps the version bump, uploads and publishes nothing).

.EXAMPLE
  pwsh -File .\release-windows.ps1 -ReleaseNotes "Fixed slip printing"
  pwsh -File .\release-windows.ps1 -Version 1.1.0 -Mandatory -ReleaseNotes "Required fix"
  pwsh -File .\release-windows.ps1 -BuildOnly
#>
[CmdletBinding()]
param(
  [string]$Version,
  [int]$Build,
  [switch]$Mandatory,
  [string]$ReleaseNotes = '',
  [switch]$BuildOnly,
  [string]$SshHost = 'algo',
  [string]$RemoteDir = '/var/www/html/algo_cloud/eCusineMess/prod',
  [string]$PublicBaseUrl = 'https://algoray.tech/eCusineMess/prod'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root      = $PSScriptRoot
$pubspec   = Join-Path $root 'pubspec.yaml'
$iss       = Join-Path $root 'windows_installer\setup_script.iss'
$publisher = Join-Path $root 'upload-test-update.ps1'
$utf8      = [System.Text.UTF8Encoding]::new($false)

function Step($n, $text) { Write-Host "`n=== [$n/6] $text ===" -ForegroundColor Cyan }
function Run([string]$exe, [string[]]$arguments) {
  & $exe @arguments
  if ($LASTEXITCODE -ne 0) { throw "'$exe $($arguments -join ' ')' failed with exit code $LASTEXITCODE" }
}

# Locate ISCC.exe
$iscc = @(
  "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
  "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
  "$env:ProgramFiles\Inno Setup 6\ISCC.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw 'Inno Setup 6 (ISCC.exe) not found.' }
if (-not $BuildOnly -and -not (Test-Path $publisher)) { throw "Missing $publisher" }

# ---------------------------------------------------------------- 1. bump
Step 1 'Bump version'
$pubText = [IO.File]::ReadAllText($pubspec)
$issText = [IO.File]::ReadAllText($iss)
if ($pubText -notmatch '(?m)^version:[ \t]*(\d+)\.(\d+)\.(\d+)\+(\d+)[ \t]*$') { throw 'Could not parse version in pubspec.yaml' }
$curVersion = "$($Matches[1]).$($Matches[2]).$($Matches[3])"
$curBuild   = [int]$Matches[4]

if (-not $Version) { $Version = "$($Matches[1]).$($Matches[2]).$([int]$Matches[3] + 1)" }
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Version '$Version' must look like 1.2.3" }
if (-not $PSBoundParameters.ContainsKey('Build')) { $Build = $curBuild + 1 }
if ($issText -notmatch '(?m)^#define MyAppVersion "[^"]*"') { throw 'Could not find MyAppVersion in setup_script.iss' }

Write-Host "$curVersion+$curBuild  ->  $Version+$Build"
$published = $false
try {
  [IO.File]::WriteAllText($pubspec, ($pubText -replace '(?m)^version:[ \t]*\S+[ \t]*$', "version: $Version+$Build"), $utf8)
  [IO.File]::WriteAllText($iss, ($issText -replace '(?m)^#define MyAppVersion "[^"]*"', "#define MyAppVersion `"$Version`""), $utf8)

  # ------------------------------------------------------------ 2. build
  Step 2 'flutter build windows --release'
  Push-Location $root
  try { Run 'flutter' @('build', 'windows', '--release') } finally { Pop-Location }

  # ------------------------------------------------------------ 3. installer
  Step 3 'Compile installer'
  Run $iscc @($iss)
  $fileName  = "ecuisine_mess_setup_$Version.exe"
  $installer = Join-Path $root "build\installer\$fileName"
  if (-not (Test-Path $installer)) { throw "Installer not produced: $installer" }
  Write-Host ("{0}  ({1:N1} MB)" -f $installer, ((Get-Item $installer).Length / 1MB))

  # ------------------------------------------------------------ 4. hash
  Step 4 'SHA-256'
  $hash = (Get-FileHash $installer -Algorithm SHA256).Hash.ToLower()
  Write-Host $hash

  if ($BuildOnly) {
    Write-Host "`nBuildOnly: stopping before upload. Installer: $installer" -ForegroundColor Yellow
    $published = $true   # keep the version bump
    return
  }

  # ------------------------------------------------------------ 5. upload
  Step 5 "Upload to ${SshHost}:$RemoteDir"
  Run 'ssh' @($SshHost, "mkdir -p '$RemoteDir'")
  Run 'scp' @($installer, "${SshHost}:$RemoteDir/$fileName")

  $remoteHash = ((& ssh $SshHost "sha256sum '$RemoteDir/$fileName'") -split '\s+')[0].ToLower()
  if ($remoteHash -ne $hash) { throw "Remote hash mismatch: local $hash, remote $remoteHash" }
  Write-Host 'Remote hash matches.'

  $url = "$PublicBaseUrl/$fileName"
  $head = Invoke-WebRequest -Uri $url -Method Head -MaximumRedirection 5
  if ($head.StatusCode -ne 200) { throw "$url returned HTTP $($head.StatusCode)" }
  $remoteLen = [long]($head.Headers['Content-Length'] | Select-Object -First 1)
  if ($remoteLen -ne (Get-Item $installer).Length) { throw "$url size is $remoteLen, expected $((Get-Item $installer).Length)" }
  Write-Host "Public URL OK: $url"

  # ------------------------------------------------------------ 6. publish
  Step 6 'Publish update doc to Firestore'
  $notes = if ($ReleaseNotes) { $ReleaseNotes } else { "Version $Version" }
  $pubArgs = @{
    Version        = $Version
    Build          = $Build
    DownloadUrl    = $url
    FileName       = $fileName
    ReleaseNotes   = $notes
    ChecksumSha256 = $hash
  }
  if ($Mandatory) { $pubArgs.Mandatory = $true }
  & $publisher @pubArgs
  $published = $true

  Write-Host "`nReleased $Version+$Build. Installed apps will offer it on their next update check." -ForegroundColor Green
}
finally {
  if (-not $published) {
    Write-Host "`nFailed before publishing - reverting version bump." -ForegroundColor Yellow
    [IO.File]::WriteAllText($pubspec, $pubText, $utf8)
    [IO.File]::WriteAllText($iss, $issText, $utf8)
  }
}
