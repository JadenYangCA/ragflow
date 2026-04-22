param(
  [string]$Distro = "Ubuntu-24.04",
  [switch]$SkipDocker,
  [switch]$DownDocker
)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$targetScript = Join-Path $scriptDir "stop_ragflow_local.ps1"

& $targetScript `
  -Distro $Distro `
  -SkipDocker:$SkipDocker `
  -DownDocker:$DownDocker

