# Read-only: look for a MariaDB server already on this PC and write the result to an INI file.
# MySQL does not count. The bundle's own EcuisineMessDb service is ignored.
param([Parameter(Mandatory = $true)][string]$OutFile)

$ErrorActionPreference = "SilentlyContinue"
$lines = @("[mariadb]", "found=0")

$services = Get-CimInstance Win32_Service |
    Where-Object { $_.Name -ne "EcuisineMessDb" -and $_.PathName -match '(mariadbd|mysqld)(\.exe)?' } |
    Sort-Object { $_.State -ne "Running" }

foreach ($svc in $services) {
    if ($svc.PathName -notmatch '^\s*"([^"]+)"|^\s*(.+?(mariadbd|mysqld)(\.exe)?)') { continue }
    $exe = if ($Matches[1]) { $Matches[1] } else { $Matches[2] }
    if ($exe -notmatch '\.exe$') { $exe = "$exe.exe" }
    if (-not (Test-Path $exe)) { continue }
    if ("$(& $exe --version)" -notmatch "MariaDB") { continue }

    $running = $svc.State -eq "Running"
    $port = 3306
    if ($running) {
        $listen = Get-NetTCPConnection -State Listen -OwningProcess $svc.ProcessId |
            Sort-Object LocalPort | Select-Object -First 1
        if ($listen) { $port = $listen.LocalPort }
    }
    $lines = @(
        "[mariadb]",
        "found=1",
        "running=$([int]$running)",
        "service=$($svc.Name)",
        "bindir=$(Split-Path -Parent $exe)",
        "port=$port"
    )
    break
}

Set-Content -Path $OutFile -Value $lines -Encoding Unicode
