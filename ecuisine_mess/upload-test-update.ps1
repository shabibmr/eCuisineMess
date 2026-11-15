<#
.SYNOPSIS
  Writes (or removes) an update doc at app_updates/<DocId> in Firestore, to test the in-app auto-update.

.EXAMPLES
  # Offer 1.0.1+2 as an optional update
  .\upload-test-update.ps1 -Version 1.0.1 -Build 2 -DownloadUrl https://example.com/ecuisine_mess_setup.exe

  # Force the update (silent install)
  .\upload-test-update.ps1 -Version 1.0.1 -Build 2 -DownloadUrl https://example.com/setup.exe -Mandatory

  # Show the request body without sending
  .\upload-test-update.ps1 -Version 1.0.1 -DownloadUrl https://example.com/setup.exe -DryRun

  # Remove the doc again (app then reports "up to date")
  .\upload-test-update.ps1 -Remove
#>
[CmdletBinding()]
param(
  [string]$Version,
  [int]$Build,
  [string]$DownloadUrl,
  [string]$FileName = 'ecuisine_mess_setup.exe',
  [string]$ReleaseNotes = 'Test update',
  [string]$ChecksumSha256,
  [string]$MinimumSupportedVersion,
  [switch]$Mandatory,
  [string]$DocId = 'windows_frontend',
  [string]$ProjectId = 'ecuisine-mess',
  [string]$ApiKey = 'AIzaSyBc9r6E7ooDtG8-P-ABbA-0kyI4IJ8fLWU',
  [switch]$Remove,
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$uri = "https://firestore.googleapis.com/v1/projects/$ProjectId/databases/(default)/documents/app_updates/$DocId"

if ($Remove) {
  if ($DryRun) { Write-Host "DRY RUN: DELETE $uri"; return }
  Invoke-RestMethod -Method Delete -Uri "${uri}?key=$ApiKey" | Out-Null
  Write-Host "Deleted app_updates/$DocId"
  return
}

if (-not $Version -or -not $DownloadUrl) {
  throw 'Both -Version and -DownloadUrl are required (or use -Remove).'
}

$fields = [ordered]@{
  version       = @{ stringValue = $Version }
  mandatory     = @{ booleanValue = [bool]$Mandatory }
  download_url  = @{ stringValue = $DownloadUrl }
  file_name     = @{ stringValue = $FileName }
  release_notes = @{ stringValue = $ReleaseNotes }
  released_at   = @{ timestampValue = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }
}
if ($PSBoundParameters.ContainsKey('Build'))   { $fields.build_number = @{ integerValue = "$Build" } }
if ($ChecksumSha256)                           { $fields.checksum_sha256 = @{ stringValue = $ChecksumSha256.Trim().ToLower() } }
if ($MinimumSupportedVersion)                  { $fields.minimum_supported_version = @{ stringValue = $MinimumSupportedVersion } }

$body = @{ fields = $fields } | ConvertTo-Json -Depth 5

if ($DryRun) {
  Write-Host "DRY RUN: PATCH $uri"
  Write-Host $body
  return
}

# PATCH without an updateMask replaces the whole doc, so stale fields don't linger.
Invoke-RestMethod -Method Patch -Uri "${uri}?key=$ApiKey" -ContentType 'application/json' -Body $body | Out-Null
Write-Host "Wrote app_updates/$DocId -> version $Version$(if ($PSBoundParameters.ContainsKey('Build')) { "+$Build" }), mandatory=$([bool]$Mandatory)"
