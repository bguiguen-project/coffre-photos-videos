# Tests what install.ps1 does to the settings. Run by the CI on Windows, with the PowerShell that every
# Windows has:  powershell -File app\tests\install.tests.ps1
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\install\functions.ps1')

$script:failures = 0
function Assert-Equal([string]$What, $Actual, $Expected) {
  $isEqual = (ConvertTo-Json -Compress @($Actual)) -eq (ConvertTo-Json -Compress @($Expected))
  if ($isEqual) { Write-Host "ok    $What"; return }
  Write-Host "FAIL  $What`n      got      $Actual`n      expected $Expected"
  $script:failures++
}

$root = Join-Path ([System.IO.Path]::GetTempPath()) "install tests $(Get-Random)"
New-Item -ItemType Directory $root | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\..\.env.example') $root
$file = Join-Path $root '.env'
$lan = '192.168.1.20', '172.17.0.1', '127.0.0.1'

# --- The first installation

Assert-Equal 'gives the address of the network' (Update-Settings $root 'token-of-the-service' $lan) '192.168.1.20'
$first = Read-Settings $file
$secrets = 'POSTGRES_PASSWORD', 'IAM_DB_PASSWORD', 'IAM_KEY_ENCRYPTION_SECRET', 'COFFRE_SERVICE_TOKEN'
foreach ($name in $secrets) {
  Assert-Equal "creates $name" ($first[$name] -match '^[0-9a-f]{64}$') $true
}
Assert-Equal 'never uses the same secret twice' @($secrets | ForEach-Object { $first[$_] } | Select-Object -Unique).Count 4
Assert-Equal 'copies the secret of the service' $first['HOST_SERVICE_TOKEN'] 'token-of-the-service'

$bytes = [System.IO.File]::ReadAllBytes($file)
Assert-Equal 'writes a file that Docker can read: no mark at the start' ($bytes[0] -eq 0xEF) $false
Assert-Equal 'writes a file that Docker can read: line endings' ($bytes -contains 13) $false
$comments = { param($path) @([System.IO.File]::ReadAllLines($path) | Where-Object { $_ -match '^#' }).Count }
Assert-Equal 'keeps the comments' (& $comments $file) (& $comments (Join-Path $root '.env.example'))

# --- Run again

Set-Setting $file 'CHANNEL' 'beta'
Update-Settings $root 'new-token-of-the-service' $lan | Out-Null
$second = Read-Settings $file
Assert-Equal 'never changes a secret that exists' @($secrets | ForEach-Object { $second[$_] }) @($secrets | ForEach-Object { $first[$_] })
Assert-Equal 'never changes a choice of the person' $second['CHANNEL'] 'beta'
Assert-Equal 'follows the secret of the service' $second['HOST_SERVICE_TOKEN'] 'new-token-of-the-service'

Assert-Equal 'follows the address of the computer' (Update-Settings $root 't' '192.168.1.33', '127.0.0.1') '192.168.1.33'
Set-Setting $file 'PORTAL_HOST' 'coffre.local'
Assert-Equal 'keeps a name' (Update-Settings $root 't' $lan) 'coffre.local'
Assert-Equal 'keeps an address that someone has chosen' (Select-PortalHost '172.17.0.1' $lan) '172.17.0.1'

$message = try { Select-PortalHost '' '127.0.0.1', '169.254.3.4' } catch { $_.Exception.Message }
Assert-Equal 'says when there is no network' ($message -like '*aucun réseau*') $true

# --- The installer

$name = 'coffre-photos-videos-service-windows-{0}-windows-x64.msi'
foreach ($version in '0.2.0', '0.3.0-beta.1') { Set-Content (Join-Path $root ($name -f $version)) 'content' }
$found = Find-Installer '0.3.0' @($root, (Join-Path $root 'missing'))
Assert-Equal 'finds the installer of this version' (Split-Path $found -Leaf) ($name -f '0.3.0-beta.1')
Assert-Equal 'finds no other one' (Find-Installer '0.4.0' @($root)) $null
New-Item (Join-Path $root ($name -f '0.4.0')) | Out-Null
Assert-Equal 'waits for the end of a download' (Find-Installer '0.4.0' @($root)) $null

# --- What takes time

$script:tries = 0
Assert-Equal 'waits until it is done' (Wait-Until { (++$script:tries) -eq 3 } 10) $true
Assert-Equal 'does not wait for ever' (Wait-Until { $false } 2) $false

# --- Only on Windows

if ($env:OS -eq 'Windows_NT') {
  Assert-Equal 'finds an address' ((Get-LocalAddresses).Count -gt 0) $true
  $shell = (Get-Process -Id $PID).Path
  $slow = '-NoProfile', '-Command', '"Start-Sleep 3; exit 7"'
  Assert-Equal 'gives the result of a program' (Invoke-SilentProgram $shell $slow 60) 7
  Assert-Equal 'says when it is not finished' (Invoke-SilentProgram $shell $slow 1) $null
  # 1619: the real installer of Windows cannot open this file.
  $missing = '/i', "`"$(Join-Path $root 'missing.msi')`"", '/quiet'
  Assert-Equal 'gives the result of msiexec' (Invoke-SilentProgram msiexec.exe $missing 60) 1619
  Protect-File $file
  $rights = (Get-Acl $file).Access
  Assert-Equal 'protects the secrets' @($rights | Where-Object { $_.IsInherited }).Count 0
  Assert-Equal 'the person can still read them' ((Read-Settings $file)['HOST_SERVICE_TOKEN']) 't'
}

Remove-Item -Recurse -Force $root
if ($script:failures) { Write-Host "$($script:failures) failures"; exit 1 }
Write-Host 'Everything is fine'
