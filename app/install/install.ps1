# Installs everything on this computer, or updates it. Can be run again at any time: it only does what is
# missing. Started by install.bat, at the root of the project.
#
#   1. Docker and VeraCrypt are there, and the first version of the vault is not.
#   2. The Windows service, which opens the vaults.
#   3. The settings (.env): address of this computer, secrets.
#   4. The rest, in Docker.
#
# -Quiet: never asks, and never opens a window. For the tests.
param([switch]$Quiet)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'functions.ps1')

$Root = Split-Path (Split-Path $PSScriptRoot)
$ServiceVersion = '0.3.1'
$ServiceName = 'coffre-photos-videos'
$ServiceReleases = 'https://github.com/bguiguen-project/coffre-photos-videos-service-windows/releases'
$ServiceFolder = Join-Path $env:ProgramData 'coffre-photos-videos'
$Guide = 'docs\files\installation.md'

function Write-Step([string]$Text) { Write-Host "`n$Text" -ForegroundColor Cyan }
function Write-Info([string]$Text) { Write-Host "  $Text" }
function Write-Done([string]$Text) { Write-Host "  $Text" -ForegroundColor Green }

# The programs of Docker write their progress where PowerShell sees errors: only their result counts.
function Invoke-Docker {
  $ErrorActionPreference = 'Continue'
  & docker @args
}

function Assert-Requirements {
  Write-Step '1. Ce qui doit déjà être là'
  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Stop-Installation "Docker Desktop n'est pas installé. Installez-le depuis https://www.docker.com/products/docker-desktop, puis recommencez."
  }
  Invoke-Docker info 2>&1 | Out-Null
  if ($LASTEXITCODE -ne 0) {
    Stop-Installation "Docker Desktop n'est pas démarré. Ouvrez-le, attendez qu'il soit prêt, puis recommencez."
  }
  Write-Done 'Docker est prêt'

  if (-not (Test-Path (Join-Path $env:ProgramFiles 'VeraCrypt\VeraCrypt.exe'))) {
    Stop-Installation "VeraCrypt n'est pas installé. Installez-le depuis https://veracrypt.io, puis recommencez."
  }
  Write-Done 'VeraCrypt est installé'

  if (Get-Service 'vaulthostservice.exe' -ErrorAction SilentlyContinue) {
    Stop-Installation "L'ancien coffre (le POC) est encore installé. Suivez d'abord docs\files\from-the-poc.md : vos photos ne sont pas touchées."
  }
  $isStarted = Invoke-Docker ps --quiet --filter 'label=com.docker.compose.project=coffre-photos-videos'
  if (-not $isStarted) {
    foreach ($port in 80, 443) {
      $user = Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue | Select-Object -First 1
      if ($user) {
        $program = (Get-Process -Id $user.OwningProcess -ErrorAction SilentlyContinue).ProcessName
        Stop-Installation "Le port $port est déjà utilisé par « $program ». Arrêtez ce programme, puis recommencez."
      }
    }
  }
}

function Get-InstalledServiceVersion {
  $service = Get-CimInstance Win32_Service -Filter "Name='$ServiceName'"
  if (-not $service) { return $null }
  # Written by the installer beside the program: <env name="APP_VERSION" value="0.3.0" />
  $program = $service.PathName.Trim('"')
  $description = [System.IO.Path]::ChangeExtension($program, 'xml')
  $text = [System.IO.File]::ReadAllText($description)
  if ($text -match 'name="APP_VERSION" value="([^"]+)"') { return $Matches[1] }
  return 'inconnue'
}

# The .msi, from Downloads. When it is not there, says so, opens the page and waits for it.
function Get-ServiceInstaller {
  $folders = $Root, (Join-Path $env:USERPROFILE 'Downloads')
  $installer = Find-Installer $ServiceVersion $folders
  if (-not $installer -and -not $Quiet) {
    Write-Info 'Son fichier .msi n''est pas dans Téléchargements. La page s''ouvre, cliquez sur :'
    Write-Info "coffre-photos-videos-service-windows-$ServiceVersion (...) .msi"
    Write-Info 'Gardez cette fenêtre : elle continue seule dès que le fichier est là.'
    Start-Process $ServiceReleases
    if (Wait-Until { Find-Installer $ServiceVersion $folders } 600) {
      $installer = Find-Installer $ServiceVersion $folders
    }
  }
  if (-not $installer) {
    Stop-Installation "Le service Windows n'est pas installé. Téléchargez le fichier .msi de la version $ServiceVersion, laissez-le dans Téléchargements, puis recommencez.`n  $ServiceReleases"
  }
  return $installer
}

function Install-Service {
  Write-Step '2. Le service Windows, qui ouvre les coffres'
  $installed = Get-InstalledServiceVersion
  # A version to try ("0.3.0-beta.2") is accepted for the version it prepares.
  if ($installed -and $installed.Split('-')[0] -eq $ServiceVersion) {
    Write-Done "Version $installed déjà installée"
  } else {
    Write-Info $(if ($installed) { "Version $installed installée, à mettre à jour" } else { "Il n'est pas encore installé" })
    $installer = Get-ServiceInstaller
    $log = Join-Path $env:TEMP 'coffre-photos-videos-install.log'
    $options = '/i', "`"$installer`"", '/quiet', '/norestart', '/log', "`"$log`""
    Write-Info "Installation de la version $ServiceVersion, environ une demi-minute"
    $result = Invoke-SilentProgram msiexec.exe $options 300
    if ($null -eq $result) {
      Stop-Installation "L'installation du service n'est pas finie après 5 minutes. Redémarrez l'ordinateur, puis recommencez. Le détail est dans $log"
    }
    # 3010: installed, and Windows would like to restart one day.
    if ($result -notin 0, 3010) {
      Stop-Installation "L'installation du service a échoué (code $result). Le détail est dans $log"
    }
    Write-Done "Version $ServiceVersion installée"
  }

  if ((Get-Service $ServiceName).Status -ne 'Running') { Start-Service $ServiceName }
  # Its first start writes its settings, with its secret.
  $settingsFile = Join-Path $ServiceFolder 'service.env'
  Wait-Until { Test-Path $settingsFile } 30 | Out-Null
  $token = (Read-Settings $settingsFile)['HOST_SERVICE_TOKEN']
  if (-not $token) {
    Stop-Installation "Le service n'a pas démarré. Regardez les dernières lignes de $ServiceFolder\logs"
  }
  return $token
}

function Start-Everything([string]$PortalHost) {
  Write-Step '4. Le reste, dans Docker'
  Push-Location $Root
  try {
    Invoke-Docker compose pull --quiet
    if ($LASTEXITCODE -ne 0) {
      Stop-Installation "GitHub a refusé les images. Si les dépôts sont privés, connectez-vous une fois : voir « Images privées » dans $Guide"
    }
    Invoke-Docker compose up --detach --wait --remove-orphans
    if ($LASTEXITCODE -ne 0) {
      Stop-Installation "Un service n'a pas démarré. Pour savoir lequel : docker compose ps, puis docker compose logs <nom>"
    }
    Write-Done "Le portail est ouvert : https://$PortalHost"

    $logs = Invoke-Docker compose logs --no-log-prefix iam-backend 2>$null
    $found = $logs | Select-String 'Temporary password, shown once: (\S+)' | Select-Object -Last 1
    if ($found) {
      Write-Host "`n  Première connexion : identifiant « admin », mot de passe « $($found.Matches[0].Groups[1].Value) »"
      Write-Host '  Si vous l''avez déjà changé, celui-ci ne sert plus.'
    }
  } finally {
    Pop-Location
  }
}

try {
  $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
  $administrators = [System.Security.Principal.WindowsBuiltInRole]::Administrator
  if (-not [System.Security.Principal.WindowsPrincipal]::new($identity).IsInRole($administrators)) {
    # The service and its secret belong to the administrators. Windows asks for the permission.
    $options = '-NoProfile', '-ExecutionPolicy', 'Bypass', '-NoExit', '-File', "`"$PSCommandPath`""
    Start-Process powershell.exe -Verb RunAs -ArgumentList $options
    return
  }

  Assert-Requirements
  $token = Install-Service
  Write-Step '3. Les réglages (.env)'
  $portalHost = Update-Settings $Root $token (Get-LocalAddresses)
  Protect-File (Join-Path $Root '.env')
  Write-Done "Adresse de cet ordinateur : $portalHost"
  Start-Everything $portalHost
  Write-Host "`nC'est prêt. Sur les autres appareils du réseau : https://$portalHost`n" -ForegroundColor Green
} catch [System.OperationCanceledException] {
  Write-Host "`n$($_.Exception.Message)`n" -ForegroundColor Yellow
  if ($Quiet) { exit 1 }
}
