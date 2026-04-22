param(
  [string]$Distro = "Ubuntu-24.04",
  [int]$WorkerCount = 2,
  [int]$WaitTimeoutSec = 180,
  [switch]$SkipDocker,
  [switch]$NoProxy
)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$targetScript = Join-Path $scriptDir "start_ragflow_local.ps1"

& $targetScript `
  -Distro $Distro `
  -WorkerCount $WorkerCount `
  -WaitTimeoutSec $WaitTimeoutSec `
  -SkipDocker:$SkipDocker `
  -NoProxy:$NoProxy

