param(
  [string]$Distro = "Ubuntu-24.04",
  [int]$WaitTimeoutSec = 180,
  [switch]$SkipDocker,
  [switch]$NoProxy
)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$targetScript = Join-Path $scriptDir "restart_ragflow_local.ps1"

& $targetScript `
  -Distro $Distro `
  -Target frontend `
  -WaitTimeoutSec $WaitTimeoutSec `
  -SkipDocker:$SkipDocker `
  -NoProxy:$NoProxy

