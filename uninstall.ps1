param([switch]$Elevated)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
$code = 0
try {
  if (Get-Process outlook -ErrorAction SilentlyContinue) { throw 'Close Outlook first' }
  if (-not $Elevated) { Remove-Registration 'CurrentUser' }
  if (-not (Test-Admin)) {
    $p = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Elevated"
    if ($p.ExitCode -ne 0) { throw 'Uninstall failed in the administrator window' }
  } else {
    Remove-Registration 'LocalMachine'
    if (Test-Path $target) {
      try { Remove-Item $target -Recurse -Force }
      catch { Write-Host "Registration removed, but the folder is still in use: $target`nRestart Windows, then delete it manually." -ForegroundColor Yellow }
    }
  }
  Write-Host 'Uninstalled.' -ForegroundColor Green
} catch {
  Write-Host $_ -ForegroundColor Red
  $code = 1
}
if ($Elevated) { Read-Host 'Press Enter to close this window' }
exit $code
