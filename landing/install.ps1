<#
.SYNOPSIS
  Install or uninstall Enjoy Player on Windows.

.DESCRIPTION
  Downloads the latest (or specified) Enjoy Player Windows installer from
  dl.enjoy.bot, verifies its SHA-256 checksum, and runs the Inno Setup
  installer silently.

.EXAMPLE
  irm https://player.enjoy.bot/install.ps1 | iex

.EXAMPLE
  & ([scriptblock]::Create((irm https://player.enjoy.bot/install.ps1))) -Version 0.12.0 -DesktopIcon
#>
[CmdletBinding()]
param(
  [string]$Version = $env:ENJOY_PLAYER_VERSION,
  [string]$InstallDir = $env:ENJOY_PLAYER_INSTALL_DIR,
  [string]$DlBase = $(if ($env:ENJOY_PLAYER_DL_BASE) { $env:ENJOY_PLAYER_DL_BASE } else { 'https://dl.enjoy.bot/player' }),
  [string]$ManifestUrl = $env:ENJOY_PLAYER_MANIFEST_URL,
  [string]$Sha256 = $env:ENJOY_PLAYER_SHA256,
  [switch]$DesktopIcon,
  [switch]$Interactive,
  [switch]$Launch,
  [switch]$Uninstall,
  [switch]$Help
)

$ErrorActionPreference = 'Stop'

function Show-Usage {
  Write-Host @'
Enjoy Player installer for Windows

Usage:
  irm https://player.enjoy.bot/install.ps1 | iex
  & ([scriptblock]::Create((irm https://player.enjoy.bot/install.ps1))) [options]

Options:
  -Version <ver>       Install a specific version (default: latest from manifest)
  -InstallDir <path>   Custom installation directory (passed as /DIR=... to Inno Setup)
  -DlBase <url>        Release CDN base URL (default: https://dl.enjoy.bot/player)
  -ManifestUrl <url>   Manifest JSON URL (default: <DlBase>/latest.json)
  -Sha256 <hex>        Expected SHA-256 checksum override (useful with -Version)
  -DesktopIcon         Create a desktop shortcut
  -Interactive         Show the Inno Setup wizard instead of installing silently
  -Launch              Launch Enjoy Player after installation
  -Uninstall           Uninstall Enjoy Player
  -Help                Show this help message

Environment variables:
  ENJOY_PLAYER_VERSION
  ENJOY_PLAYER_INSTALL_DIR
  ENJOY_PLAYER_DL_BASE
  ENJOY_PLAYER_MANIFEST_URL
  ENJOY_PLAYER_SHA256
'@
}

function Enable-Tls12 {
  try {
    [Net.ServicePointManager]::SecurityProtocol = `
      [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  } catch {
    # Ignore on platforms where SecurityProtocol is already managed by the runtime.
  }
}

function Find-UninstallEntry {
  $appKey = '{8F3C2B1A-9D8E-4F7C-A6B5-4D3C2B1A0F9E}_is1'
  $roots = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'
  )

  foreach ($root in $roots) {
    $keyPath = Join-Path $root $appKey
    if (Test-Path -LiteralPath $keyPath) {
      return Get-ItemProperty -LiteralPath $keyPath
    }
  }
  return $null
}

function Get-ExecutableFromCommandString {
  param([string]$CommandString)

  if ([string]::IsNullOrWhiteSpace($CommandString)) {
    return $null
  }
  $trimmed = $CommandString.Trim()
  if ($trimmed.StartsWith('"')) {
    $endQuote = $trimmed.IndexOf('"', 1)
    if ($endQuote -gt 1) {
      return $trimmed.Substring(1, $endQuote - 1)
    }
  }
  $spaceIdx = $trimmed.IndexOf(' ')
  if ($spaceIdx -gt 0) {
    return $trimmed.Substring(0, $spaceIdx)
  }
  return $trimmed
}

function Invoke-Uninstall {
  $entry = Find-UninstallEntry
  if ($null -eq $entry) {
    Write-Host 'Enjoy Player is not installed.'
    return
  }

  $uninstaller = Get-ExecutableFromCommandString -CommandString $entry.UninstallString
  if ([string]::IsNullOrWhiteSpace($uninstaller) -or -not (Test-Path -LiteralPath $uninstaller)) {
    throw "Found Enjoy Player uninstall registry entry, but uninstaller executable is missing: $uninstaller"
  }

  $argsList = @()
  if (-not $Interactive) {
    $argsList += '/VERYSILENT'
    $argsList += '/SUPPRESSMSGBOXES'
    $argsList += '/NORESTART'
  }

  Write-Host '==> Uninstalling Enjoy Player'
  if ($argsList.Count -gt 0) {
    $proc = Start-Process -FilePath $uninstaller -ArgumentList $argsList -Wait -PassThru
  } else {
    $proc = Start-Process -FilePath $uninstaller -Wait -PassThru
  }

  if ($proc.ExitCode -ne 0) {
    throw "Uninstaller exited with code $($proc.ExitCode)."
  }

  Write-Host 'Uninstalled Enjoy Player.'
}

if ($Help) {
  Show-Usage
  return
}

Enable-Tls12

if ($Uninstall) {
  Invoke-Uninstall
  return
}

if (-not [Environment]::Is64BitOperatingSystem) {
  throw 'Enjoy Player for Windows requires a 64-bit (x64) version of Windows 10 or 11.'
}

$DlBase = $DlBase.TrimEnd('/')
if ([string]::IsNullOrWhiteSpace($ManifestUrl)) {
  $ManifestUrl = "$DlBase/latest.json"
}

if (-not [string]::IsNullOrWhiteSpace($Version)) {
  $Version = $Version.Trim()
  if ($Version.StartsWith('v')) {
    $Version = $Version.Substring(1)
  }
  if ($Version -notmatch '^[0-9]+\.[0-9]+\.[0-9]+([+-][0-9A-Za-z._-]+)?$') {
    throw "Invalid version format: $Version"
  }
}

if (-not [string]::IsNullOrWhiteSpace($Sha256)) {
  $Sha256 = $Sha256.Trim().ToLowerInvariant()
  if ($Sha256 -notmatch '^[0-9a-f]{64}$') {
    throw "Invalid SHA-256 hex digest: $Sha256"
  }
}

$resolvedVersion = $Version
$resolvedUrl = $null
$resolvedSha = $Sha256

if ([string]::IsNullOrWhiteSpace($Version)) {
  Write-Host "==> Fetching release manifest from $ManifestUrl"
  $manifest = Invoke-RestMethod -Uri $ManifestUrl -UseBasicParsing
  if ($null -eq $manifest -or [string]::IsNullOrWhiteSpace($manifest.version)) {
    throw "Could not read version from manifest: $ManifestUrl"
  }
  if ($null -eq $manifest.assets -or $null -eq $manifest.assets.windows -or [string]::IsNullOrWhiteSpace($manifest.assets.windows.url)) {
    throw 'Manifest does not contain a Windows installer asset.'
  }
  $resolvedVersion = [string]$manifest.version
  $resolvedUrl = [string]$manifest.assets.windows.url
  if ([string]::IsNullOrWhiteSpace($resolvedSha) -and -not [string]::IsNullOrWhiteSpace($manifest.assets.windows.sha256)) {
    $resolvedSha = ([string]$manifest.assets.windows.sha256).ToLowerInvariant()
  }
} else {
  if ([string]::IsNullOrWhiteSpace($resolvedSha)) {
    try {
      $manifest = Invoke-RestMethod -Uri $ManifestUrl -UseBasicParsing
      if ($null -ne $manifest -and ([string]$manifest.version) -eq $Version -and $null -ne $manifest.assets -and $null -ne $manifest.assets.windows -and -not [string]::IsNullOrWhiteSpace($manifest.assets.windows.url)) {
        $resolvedUrl = [string]$manifest.assets.windows.url
        if (-not [string]::IsNullOrWhiteSpace($manifest.assets.windows.sha256)) {
          $resolvedSha = ([string]$manifest.assets.windows.sha256).ToLowerInvariant()
        }
      }
    } catch {
      # Fall back to versioned CDN URL when manifest lookup fails for a pinned version.
    }
  }
  if ([string]::IsNullOrWhiteSpace($resolvedUrl)) {
    $resolvedUrl = "$DlBase/$Version/EnjoyPlayerSetup-v$Version.exe"
  }
}

$tempDir = Join-Path ([IO.Path]::GetTempPath()) ("enjoy-player-install-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

$previousProgress = $ProgressPreference
try {
  $installerName = [IO.Path]::GetFileName(($resolvedUrl -split '\?')[0])
  if ([string]::IsNullOrWhiteSpace($installerName)) {
    $installerName = "EnjoyPlayerSetup-v$resolvedVersion.exe"
  }
  $installerPath = Join-Path $tempDir $installerName

  Write-Host "==> Downloading Enjoy Player $resolvedVersion for Windows"
  $ProgressPreference = 'SilentlyContinue'
  Invoke-WebRequest -Uri $resolvedUrl -OutFile $installerPath -UseBasicParsing

  if (-not [string]::IsNullOrWhiteSpace($resolvedSha)) {
    Write-Host '==> Verifying SHA-256 checksum'
    $actualSha = (Get-FileHash -Path $installerPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualSha -ne $resolvedSha) {
      throw "SHA-256 verification failed for ${installerName}: expected $resolvedSha, got $actualSha"
    }
  } else {
    Write-Warning "No SHA-256 checksum available for pinned version $resolvedVersion; skipping verification."
  }

  $innoArgs = @()
  if (-not $Interactive) {
    $innoArgs += '/VERYSILENT'
    $innoArgs += '/SUPPRESSMSGBOXES'
    $innoArgs += '/NORESTART'
    $innoArgs += '/CLOSEAPPLICATIONS'
    $innoArgs += '/SP-'
  }
  if (-not [string]::IsNullOrWhiteSpace($InstallDir)) {
    $innoArgs += "/DIR=$InstallDir"
  }
  if ($DesktopIcon) {
    $innoArgs += '/TASKS=desktopicon'
  }

  Write-Host "==> Running installer ($installerName)"
  if ($innoArgs.Count -gt 0) {
    $proc = Start-Process -FilePath $installerPath -ArgumentList $innoArgs -Wait -PassThru
  } else {
    $proc = Start-Process -FilePath $installerPath -Wait -PassThru
  }

  if ($proc.ExitCode -ne 0) {
    throw "Installer exited with code $($proc.ExitCode)."
  }

  $installedEntry = Find-UninstallEntry
  $installedLocation = $null
  if ($null -ne $installedEntry -and -not [string]::IsNullOrWhiteSpace($installedEntry.InstallLocation)) {
    $installedLocation = ([string]$installedEntry.InstallLocation).TrimEnd('\')
  } elseif (-not [string]::IsNullOrWhiteSpace($InstallDir)) {
    $installedLocation = $InstallDir.TrimEnd('\')
  }

  Write-Host ''
  if (-not [string]::IsNullOrWhiteSpace($installedLocation)) {
    Write-Host "Installed Enjoy Player $resolvedVersion to $installedLocation"
    $exePath = Join-Path $installedLocation 'enjoy_player.exe'
    if ($Launch -and (Test-Path -LiteralPath $exePath)) {
      Start-Process -FilePath $exePath | Out-Null
    }
  } else {
    Write-Host "Installed Enjoy Player $resolvedVersion"
  }
} finally {
  $ProgressPreference = $previousProgress
  if (Test-Path -LiteralPath $tempDir) {
    Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
  }
}
