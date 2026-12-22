# Ensure the publish toolchain (AWS CLI v2 + jq) is available for release
# publishing on self-hosted Windows runners.
#
# Only the --publish step needs these. Idempotent: installs only what's missing.
$ErrorActionPreference = 'Stop'

function Test-Command {
  param([string]$Name)
  return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Add-DirToGithubPath {
  param([string]$Dir)
  if (-not (Test-Path $Dir)) { return }
  if ($env:GITHUB_PATH) {
    "$Dir" | Out-File -FilePath $env:GITHUB_PATH -Encoding utf8 -Append
  }
  if (-not ($env:Path -split ';' -contains $Dir)) {
    $env:Path = "$Dir;$env:Path"
  }
}

function Ensure-Jq {
  if (Test-Command 'jq') { return }

  $candidates = @()
  if ($env:LOCALAPPDATA) {
    $candidates += (Join-Path $env:LOCALAPPDATA 'enjoy-player\tools\jq')
  }
  if ($env:USERPROFILE) {
    $candidates += (Join-Path $env:USERPROFILE 'scoop\shims')
  }
  if ($env:ProgramData) {
    $candidates += (Join-Path $env:ProgramData 'jq')
  }
  $candidates += 'C:\ProgramData\chocolatey\bin'

  foreach ($dir in $candidates) {
    $exe = Join-Path $dir 'jq.exe'
    if ((Test-Path $exe) -and ((Get-Item $exe).Length -gt 0)) {
      Add-DirToGithubPath $dir
      if (Test-Command 'jq') { return }
    }
  }

  Write-Host '>>> Installing jq'
  $installDir = if ($env:LOCALAPPDATA) {
    Join-Path $env:LOCALAPPDATA 'enjoy-player\tools\jq'
  } elseif ($env:RUNNER_TEMP) {
    Join-Path $env:RUNNER_TEMP 'jq'
  } else {
    Join-Path $env:TEMP 'jq'
  }
  New-Item -ItemType Directory -Path $installDir -Force | Out-Null
  $jqExe = Join-Path $installDir 'jq.exe'
  $jqTmp = "$jqExe.tmp"
  Invoke-WebRequest -Uri 'https://github.com/jqlang/jq/releases/latest/download/jq-windows-amd64.exe' -OutFile $jqTmp
  Move-Item -Path $jqTmp -Destination $jqExe -Force
  Add-DirToGithubPath $installDir
  if (-not (Test-Command 'jq')) { throw 'jq still not on PATH after install' }
}

function Ensure-AwsCli {
  if (Test-Command 'aws') { return }
  Write-Host '>>> Installing AWS CLI v2'

  # Prefer the official MSI (works on self-hosted Windows runners).
  $msi = Join-Path $env:TEMP 'AWSCLI.msi'
  Invoke-WebRequest -Uri 'https://awscli.amazonaws.com/AWSCLIV2.msi' -OutFile $msi
  $log = Join-Path $env:TEMP 'awscli-install.log'
  $proc = Start-Process -FilePath 'msiexec.exe' `
    -ArgumentList "/i `"$msi`" /quiet /qn /norestart /l*v `"$log`"" `
    -Wait -PassThru
  if ($proc.ExitCode -ne 0) {
    throw "AWS CLI MSI install failed (exit $($proc.ExitCode)); see $log"
  }
  Remove-Item $msi -Force -ErrorAction SilentlyContinue

  # The MSI installs into %ProgramFiles%\Amazon\AWSCLIV2 — put it on PATH.
  $awsDir = Join-Path $env:ProgramFiles 'Amazon\AWSCLIV2'
  if (-not (Test-Path $awsDir)) {
    $awsDir = Join-Path ${env:ProgramFiles(x86)} 'Amazon\AWSCLIV2'
  }
  Add-DirToGithubPath $awsDir

  if (-not (Test-Command 'aws')) { throw 'aws still not on PATH after install' }
}

Ensure-AwsCli
Ensure-Jq

Write-Host "AWS CLI: $((Get-Command aws).Source) $(aws --version 2>&1)"
Write-Host "jq: $((Get-Command jq).Source) $(jq --version 2>&1)"
