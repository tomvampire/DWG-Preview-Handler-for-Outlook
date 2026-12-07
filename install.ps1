# Machine-wide install: Outlook only lists previewers registered in HKLM. Needs administrator rights.
param([switch]$Elevated)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
$dist = Join-Path $PSScriptRoot 'dist'
$code = 0
try {
  if (-not (Test-Path "$dist\DwgPreview.dll")) { throw 'Folder dist not found. Run build.cmd first' }
  if (Get-Process outlook -ErrorAction SilentlyContinue) { throw 'Close Outlook first' }

  if (-not $Elevated) {
    $before = @(Get-PreviewSnapshot)
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $before | Set-Content (Join-Path $PSScriptRoot "backup-$stamp.txt") -Encoding UTF8
    $others = @(Get-OtherHandler)
    if ($others) {
      Write-Host 'Another product already previews DWG/DXF:' -ForegroundColor Yellow
      $others | ForEach-Object { Write-Host "  $_" }
      if ((Read-Host 'Type Y to use DWG Preview instead (uninstall.cmd restores it)') -ne 'Y') { throw 'Cancelled, nothing was changed' }
    }
    Assert-NotLocked (Join-Path $env:LOCALAPPDATA 'DwgPreview\app\DwgPreview.dll')
    # Remove the old per-user install (it would override the machine-wide one).
    Remove-Registration 'CurrentUser'
    Remove-Item (Join-Path $env:LOCALAPPDATA 'DwgPreview\app') -Recurse -Force -ErrorAction SilentlyContinue
  }

  if (-not (Test-Admin)) {
    Write-Host 'Asking for administrator rights...'
    $p = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Elevated"
    if ($p.ExitCode -ne 0) { throw 'Install failed in the administrator window' }
  } else {
    foreach ($view in $views.Keys) {
      $sur = Get-Surrogate $view
      if (-not (Test-Path -LiteralPath $sur.Path -PathType Leaf)) { throw "prevhost.exe not found: $($sur.Path). Nothing was changed." }
    }
    Assert-NotLocked (Join-Path $target 'DwgPreview.dll')
    if (Test-Path $target) { Remove-Item $target -Recurse -Force }
    New-Item -ItemType Directory -Force $target | Out-Null
    Copy-Item "$dist\*" $target -Recurse -Force

    $dll  = Join-Path $target 'DwgPreview.dll'
    $name = [Reflection.AssemblyName]::GetAssemblyName($dll).FullName
    foreach ($view in $views.Keys) {
      $root = [Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine', $view)
      $base = "SOFTWARE\Classes\CLSID\$clsid"
      $k = $root.CreateSubKey($base)
      $k.SetValue('', 'DWG Preview Handler')
      $k.SetValue('DisplayName', 'DWG Preview Handler')
      $k.SetValue('AppID', $ownAppId)
      $k.SetValue('DisableLowILProcessIsolation', 1, [Microsoft.Win32.RegistryValueKind]::DWord)
      $k.Close()
      $sur = Get-Surrogate $view
      $k = $root.CreateSubKey("SOFTWARE\Classes\AppID\$ownAppId")
      $k.SetValue('', 'DWG Preview Handler')
      $k.SetValue('DllSurrogate', $sur.Value, $sur.Kind)
      $k.Close()
      $k = $root.CreateSubKey("$base\InprocServer32")
      $k.SetValue('', 'mscoree.dll')
      $k.SetValue('ThreadingModel', 'Apartment')
      $k.SetValue('Class', 'DwgPreview.DwgPreviewHandler')
      $k.SetValue('Assembly', $name)
      $k.SetValue('RuntimeVersion', 'v4.0.30319')
      $k.SetValue('CodeBase', 'file:///' + $dll.Replace('\', '/'))
      $k.Close()
      foreach ($ext in '.dwg', '.dxf') {
        $k = $root.CreateSubKey("SOFTWARE\Classes\$ext\shellex\$iid")
        $old = $k.GetValue('')
        if ($old -and $old -ne $clsid) {
          $b = $root.CreateSubKey('SOFTWARE\DwgPreview\Backup'); $b.SetValue($ext, $old); $b.Close()
        }
        $k.SetValue('', $clsid)
        $k.Close()
      }
      $k = $root.CreateSubKey($list)
      $k.SetValue($clsid, 'DWG Preview Handler')
      $k.Close(); $root.Close()
    }
  }
  if (-not $Elevated) {
    Write-Host 'Changes made to previewers and Outlook add-ins (=> added, <= removed):'
    $diff = Compare-Object $before @(Get-PreviewSnapshot)
    if ($diff) { $diff | ForEach-Object { Write-Host "  $($_.SideIndicator) $($_.InputObject)" } } else { Write-Host '  none' }
  }
  Write-Host 'Installed for all users. Open Outlook and click a .dwg attachment.' -ForegroundColor Green
} catch {
  Write-Host $_ -ForegroundColor Red
  $code = 1
}
if ($Elevated) { Read-Host 'Press Enter to close this window' }
exit $code
