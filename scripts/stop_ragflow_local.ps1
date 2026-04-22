param(
  [string]$Distro = "Ubuntu-24.04",
  [switch]$SkipDocker,
  [switch]$DownDocker
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path $PSScriptRoot -Parent
$LogDir = Join-Path $RepoRoot ".codex-logs"
$ComposeFile = Join-Path $RepoRoot "docker\docker-compose-base.yml"
$ProxyPidFile = Join-Path $LogDir "proxy_9222.pid"
$WslRepoRoot = "/mnt/" + $RepoRoot.Substring(0,1).ToLower() + $RepoRoot.Substring(2).Replace("\","/")

function Invoke-WslScript {
  param([string]$Command)
  & wsl.exe -d $Distro -- bash -lc $Command
}

if (Test-Path $ProxyPidFile) {
  $pidText = (Get-Content $ProxyPidFile -ErrorAction SilentlyContinue | Select-Object -First 1).Trim()
  Remove-Item $ProxyPidFile -ErrorAction SilentlyContinue
  if ($pidText) {
    try {
      Stop-Process -Id ([int]$pidText) -Force -ErrorAction Stop
    } catch {
    }
  }
}

Invoke-WslScript "cd '$WslRepoRoot' && bash scripts/stop_ragflow_local.sh"

if (-not $SkipDocker) {
  if ($DownDocker) {
    docker compose -f $ComposeFile down
  } else {
    docker compose -f $ComposeFile stop
  }
}

Write-Host ""
Write-Host "RAGFlow local services have been stopped."
