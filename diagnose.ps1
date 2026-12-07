# Read-only check. Writes diag.txt next to this script.
. (Join-Path $PSScriptRoot 'common.ps1')
$out = @()
$out += "Windows 64-bit: $([Environment]::Is64BitOperatingSystem)"
foreach ($hive in 'LocalMachine', 'CurrentUser') {
  foreach ($view in $views.Keys) {
    $root = [Microsoft.Win32.RegistryKey]::OpenBaseKey($hive, $view)
    foreach ($item in @(
        @("SOFTWARE\Classes\CLSID\$clsid\InprocServer32", 'CodeBase'),
        @("SOFTWARE\Classes\CLSID\$clsid", 'AppID'),
        @("SOFTWARE\Classes\AppID\$ownAppId", 'DllSurrogate'),
        @($list, $clsid),
        @("SOFTWARE\Classes\.dwg\shellex\$iid", ''))) {
      $k = $root.OpenSubKey($item[0])
      $value = if ($k) { $k.GetValue($item[1]) } else { $null }
      if ($k) { $k.Close() }
      $out += "$hive $view $($item[0]) = $value"
    }
    $root.Close()
  }
}
$out += "DLL exists: $(Test-Path (Join-Path $target 'DwgPreview.dll'))"
try {
  $null = [Activator]::CreateInstance([Type]::GetTypeFromCLSID([Guid]$clsid))
  $out += 'Load test: OK'
} catch {
  $out += "Load test: FAILED $($_.Exception.Message)"
}
$out | Set-Content (Join-Path $PSScriptRoot 'diag.txt') -Encoding UTF8
$out
