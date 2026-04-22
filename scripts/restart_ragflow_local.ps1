param(
  [string]$Distro = "Ubuntu-24.04",
  [ValidateSet("all", "frontend", "backend")]
  [string]$Target = "all",
  [int]$WorkerCount = 2,
  [int]$WaitTimeoutSec = 180,
  [switch]$SkipDocker,
  [switch]$NoProxy
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path $PSScriptRoot -Parent
$LogDir = Join-Path $RepoRoot ".codex-logs"
$ComposeFile = Join-Path $RepoRoot "docker\docker-compose-base.yml"
$DockerEnvFile = Join-Path $RepoRoot "docker\.env"
$ProxyPidFile = Join-Path $LogDir "proxy_9222.pid"
$ProxyScript = Join-Path $RepoRoot "proxy_9222.ps1"
$WslRepoRoot = "/mnt/" + $RepoRoot.Substring(0,1).ToLower() + $RepoRoot.Substring(2).Replace("\","/")

New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

function Invoke-WslScript {
  param([string]$Command)
  & wsl.exe -d $Distro -- bash -lc $Command
}

function Test-HttpReady {
  param(
    [string]$Url,
    [int]$TimeoutSec = 5
  )

  try {
    Invoke-WebRequest -UseBasicParsing -Uri $Url -TimeoutSec $TimeoutSec | Out-Null
    return $true
  } catch {
    if ($_.Exception.Response) {
      return $true
    }
    return $false
  }
}

function Wait-HttpReady {
  param(
    [string]$Url,
    [int]$TimeoutSec
  )

  $deadline = (Get-Date).AddSeconds($TimeoutSec)
  while ((Get-Date) -lt $deadline) {
    if (Test-HttpReady -Url $Url -TimeoutSec 5) {
      return $true
    }
    Start-Sleep -Seconds 2
  }
  return $false
}

function Stop-ProxyIfManaged {
  if (-not (Test-Path $ProxyPidFile)) {
    return
  }

  $pidText = (Get-Content $ProxyPidFile -ErrorAction SilentlyContinue | Select-Object -First 1).Trim()
  Remove-Item $ProxyPidFile -ErrorAction SilentlyContinue
  if (-not $pidText) {
    return
  }

  try {
    Stop-Process -Id ([int]$pidText) -Force -ErrorAction Stop
  } catch {
  }
}

function Start-FrontendProxy {
  Stop-ProxyIfManaged

  $wslIpOutput = (& wsl.exe -d $Distro -- hostname -I).Trim()
  $wslIp = ($wslIpOutput -split '\s+' | Where-Object { $_ } | Select-Object -First 1)
  if (-not $wslIp) {
    throw "Failed to detect WSL IP for frontend proxy."
  }

  $process = Start-Process -FilePath "powershell.exe" `
    -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $ProxyScript, "-RemoteHost", $wslIp) `
    -WindowStyle Hidden -PassThru

  Set-Content -Path $ProxyPidFile -Value $process.Id -Encoding ASCII
}

function Get-ComposeProfilesFromEnvFile {
  param([string]$EnvFilePath)

  if (-not (Test-Path $EnvFilePath)) {
    return $null
  }

  $lines = Get-Content $EnvFilePath |
    Where-Object { $_ -match '^\s*COMPOSE_PROFILES=' }

  if (-not $lines) {
    return $null
  }

  $profiles = New-Object System.Collections.Generic.List[string]
  foreach ($line in $lines) {
    $value = $line -replace '^\s*COMPOSE_PROFILES=', ''
    $value = $value -replace '\$\{COMPOSE_PROFILES\},?', ''
    $value = $value -replace '\$\{[^}]+\}', ''
    $value = $value -replace '\r', ''
    foreach ($profile in ($value -split ',')) {
      $trimmed = $profile.Trim()
      if ($trimmed -and -not $profiles.Contains($trimmed)) {
        $profiles.Add($trimmed)
      }
    }
  }

  $value = $profiles -join ','
  if ([string]::IsNullOrWhiteSpace($value)) {
    return $null
  }

  return $value
}

if (-not $SkipDocker -and $Target -ne "frontend") {
  $composeProfiles = Get-ComposeProfilesFromEnvFile -EnvFilePath $DockerEnvFile
  if ($composeProfiles) {
    $env:COMPOSE_PROFILES = $composeProfiles
  }
  docker compose --env-file $DockerEnvFile -f $ComposeFile up -d
}

Invoke-WslScript "cd '$WslRepoRoot' && bash scripts/restart_ragflow_local.sh --target '$Target' --workers '$WorkerCount'"

if ($Target -in @("all", "backend")) {
  if (-not (Wait-HttpReady -Url "http://127.0.0.1:9380/" -TimeoutSec $WaitTimeoutSec)) {
    throw "Backend did not become ready within $WaitTimeoutSec seconds."
  }
}

if ($Target -in @("all", "frontend")) {
  $frontendReady = Wait-HttpReady -Url "http://127.0.0.1:9222/" -TimeoutSec 20
  if (-not $frontendReady -and -not $NoProxy) {
    Start-FrontendProxy
    $frontendReady = Wait-HttpReady -Url "http://127.0.0.1:9222/" -TimeoutSec 30
  }

  if (-not $frontendReady) {
    throw "Frontend did not become ready within the expected time."
  }
}

Write-Host ""
switch ($Target) {
  "frontend" {
    Write-Host "RAGFlow frontend runner restarted."
    Write-Host "Frontend: http://127.0.0.1:9222"
  }
  "backend" {
    Write-Host "RAGFlow backend runner restarted."
    Write-Host "Backend : http://127.0.0.1:9380"
  }
  default {
    Write-Host "RAGFlow local services restarted."
    Write-Host "Frontend: http://127.0.0.1:9222"
    Write-Host "Backend : http://127.0.0.1:9380"
  }
}
