# What install.ps1 needs to read and write the settings, and to know the computer. Tested by
# app/tests/install.tests.ps1. Written for the PowerShell of Windows (5.1): nothing to install.

# A problem that the person can solve: shown without the technical details.
function Stop-Installation([string]$Message) {
  throw [System.OperationCanceledException]::new($Message)
}

# The values of a file of settings (NAME=value), without the comments.
function Read-Settings([string]$Path) {
  $settings = @{}
  if (Test-Path -LiteralPath $Path) {
    foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
      if ($line -match '^\s*([A-Z_]+)=(.*)$') { $settings[$Matches[1]] = $Matches[2].Trim() }
    }
  }
  return $settings
}

# Changes one value, and nothing else in the file. Without the mark that Windows adds at the start of a
# text file: Docker would read it as a part of the first name.
function Set-Setting([string]$Path, [string]$Name, [string]$Value) {
  $line = "$Name=$Value"
  $isFound = $false
  $lines = foreach ($current in [System.IO.File]::ReadAllLines($Path)) {
    if ($current -match "^\s*$Name=") { $line; $isFound = $true } else { $current }
  }
  if (-not $isFound) { $lines = @($lines) + $line }
  $text = ($lines -join "`n") + "`n"
  [System.IO.File]::WriteAllText($Path, $text, [System.Text.UTF8Encoding]::new($false))
}

# 64 characters that nobody can guess.
function New-Secret {
  $bytes = [byte[]]::new(32)
  $random = [System.Security.Cryptography.RandomNumberGenerator]::Create()
  $random.GetBytes($bytes)
  $random.Dispose()
  return -join ($bytes | ForEach-Object { $_.ToString('x2') })
}

# The addresses of this computer, the one that leads to the Internet first: this leaves out the ones of
# Docker, of virtual machines and of a VPN that is not used.
function Get-LocalAddresses {
  $routes = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
    Sort-Object { $_.RouteMetric + $_.InterfaceMetric }
  $main = foreach ($route in $routes) {
    Get-NetIPAddress -InterfaceIndex $route.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
  }
  $all = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue
  return @(@($main) + @($all) | Where-Object { $_ } | ForEach-Object { $_.IPAddress } | Select-Object -Unique)
}

# The address to write in the settings. An address that someone has chosen is kept as long as it is one
# of this computer, and a name is always kept.
function Select-PortalHost([string]$Current, [string[]]$Addresses) {
  $isName = $Current -and $Current -notmatch '^[0-9.]+$'
  if ($isName -or ($Current -and $Addresses -contains $Current)) { return $Current }
  $usable = @($Addresses | Where-Object { $_ -notmatch '^(127|169\.254)\.' })
  if ($usable.Count -eq 0) {
    Stop-Installation "Cet ordinateur n'est relié à aucun réseau. Reliez-le, puis recommencez."
  }
  return $usable[0]
}

# Completes .env: the address, and a value for each secret that is missing. A secret that exists never
# changes, otherwise the database could not be opened any more. Returns the address.
function Update-Settings([string]$Root, [string]$ServiceToken, [string[]]$Addresses) {
  $path = Join-Path $Root '.env'
  if (-not (Test-Path -LiteralPath $path)) {
    Copy-Item -LiteralPath (Join-Path $Root '.env.example') -Destination $path
  }
  $settings = Read-Settings $path
  $secrets = 'POSTGRES_PASSWORD', 'IAM_DB_PASSWORD', 'IAM_KEY_ENCRYPTION_SECRET', 'COFFRE_SERVICE_TOKEN'
  foreach ($name in $secrets) {
    if (-not $settings[$name]) { Set-Setting $path $name (New-Secret) }
  }
  Set-Setting $path 'HOST_SERVICE_TOKEN' $ServiceToken
  $portalHost = Select-PortalHost $settings['PORTAL_HOST'] $Addresses
  Set-Setting $path 'PORTAL_HOST' $portalHost
  return $portalHost
}

# Only the person who installs, the system and the administrators can read the secrets. The groups are
# given by their number: their name changes with the language of Windows.
function Protect-File([string]$Path) {
  $me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
  & icacls.exe $Path /inheritance:r /grant:r "*${me}:F" '*S-1-5-18:F' '*S-1-5-32-544:F' | Out-Null
  if ($LASTEXITCODE -ne 0) { Stop-Installation "Impossible de protéger le fichier $Path." }
}

# The .msi of the Windows service that the person has downloaded. A version to try ("0.3.0-beta.1") is
# accepted for the version it prepares. The last one downloaded, when there are several. An empty file is a
# download that is not finished.
function Find-Installer([string]$Version, [string[]]$Folders) {
  $pattern = "coffre-photos-videos-service-windows-$Version*-windows-x64.msi"
  return Get-ChildItem -Path $Folders -Filter $pattern -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Length -gt 0 } | Sort-Object LastWriteTime | Select-Object -Last 1 -ExpandProperty FullName
}

# Waits until something is done, with one dot per second: a window where nothing moves looks blocked.
# Returns whether it was done in time.
function Wait-Until([scriptblock]$Test, [int]$Seconds) {
  for ($second = 0; $second -lt $Seconds; $second++) {
    if (& $Test) {
      if ($second) { Write-Host '' }
      return $true
    }
    Write-Host $(if ($second) { '.' } else { '  .' }) -NoNewline
    Start-Sleep 1
  }
  Write-Host ''
  return $false
}

# Runs a program that shows nothing by itself. Returns its result, or nothing when it is still running at
# the end of the time: it is then left alone, because stopping an installer in the middle breaks more.
function Invoke-SilentProgram([string]$Program, [string[]]$Options, [int]$Seconds) {
  $running = Start-Process $Program -ArgumentList $Options -PassThru
  # PowerShell 5.1 only keeps the result of a program whose handle has been read.
  $running.Handle | Out-Null
  if (Wait-Until { $running.HasExited } $Seconds) { return $running.ExitCode }
}
