# Shared by install.ps1 and uninstall.ps1
$clsid = '{7B0F2C51-9D4E-4A8B-B6E3-2F1A5C8D9E40}'
$iid   = '{8895b1c6-b41f-4c1c-a562-0d564250836f}'   # IPreviewHandler
$list  = 'SOFTWARE\Microsoft\Windows\CurrentVersion\PreviewHandlers'
$target = Join-Path $env:ProgramFiles 'DwgPreview'

# Our own AppID: gives the handler a private prevhost.exe process, isolated from Foxit, Office, etc.
$ownAppId = '{3C8E1F72-5B0A-4D96-A1C4-7E2D9B6F0A35}'

# Windows' standard prevhost.exe AppIDs (native, and 32-bit on 64-bit Windows).
# Only READ: we copy their DllSurrogate value so ours launches the same prevhost.exe.
if ([Environment]::Is64BitOperatingSystem) {
  $views = [ordered]@{ Registry64 = '{6d2b5079-2f0b-48dd-ab7f-97cec514d30b}'; Registry32 = '{534A1E02-D58F-44f0-B58B-36CBED287C7C}' }
} else {
  $views = [ordered]@{ Registry32 = '{6d2b5079-2f0b-48dd-ab7f-97cec514d30b}' }
}

# DllSurrogate (value + kind) of the standard prevhost AppID for a registry view, with a fallback path.
function Get-Surrogate($view) {
  $root = [Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine', $view)
  $value = $null; $kind = [Microsoft.Win32.RegistryValueKind]::ExpandString
  $k = $root.OpenSubKey("SOFTWARE\Classes\AppID\$($views[$view])")
  if ($k) {
    if ($k.GetValueNames() -contains 'DllSurrogate') {
      $value = $k.GetValue('DllSurrogate', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
      $kind = $k.GetValueKind('DllSurrogate')
    }
    $k.Close()
  }
  $root.Close()
  if (-not $value) {
    $sub = if ($view -eq 'Registry32' -and [Environment]::Is64BitOperatingSystem) { 'SysWOW64' } else { 'System32' }
    $value = Join-Path (Join-Path $env:WINDIR $sub) 'prevhost.exe'
    $kind = [Microsoft.Win32.RegistryValueKind]::String
  }
  [pscustomobject]@{ Value = [string]$value; Kind = $kind; Path = [Environment]::ExpandEnvironmentVariables([string]$value) }
}

function Test-Admin {
  $id = [Security.Principal.WindowsIdentity]::GetCurrent()
  ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Removes our registration from one hive and restores any handler we replaced.
function Remove-Registration($hive) {
  foreach ($view in $views.Keys) {
    $root = [Microsoft.Win32.RegistryKey]::OpenBaseKey($hive, $view)
    foreach ($ext in '.dwg', '.dxf') {
      $key = "SOFTWARE\Classes\$ext\shellex\$iid"
      $k = $root.OpenSubKey($key, $true)
      if (-not $k) { continue }
      if ($k.GetValue('') -eq $clsid) {
        $old = $null
        $b = $root.OpenSubKey('SOFTWARE\DwgPreview\Backup')
        if ($b) { $old = $b.GetValue($ext); $b.Close() }
        if ($old) { $k.SetValue('', $old); $k.Close() }
        else { $k.Close(); $root.DeleteSubKeyTree($key, $false) }
      } else { $k.Close() }
    }
    $root.DeleteSubKeyTree("SOFTWARE\Classes\CLSID\$clsid", $false)
    $root.DeleteSubKeyTree("SOFTWARE\Classes\AppID\$ownAppId", $false)
    $l = $root.OpenSubKey($list, $true)
    if ($l) { $l.DeleteValue($clsid, $false); $l.Close() }
    $root.Close()
  }
  foreach ($view in $views.Keys) {
    $root = [Microsoft.Win32.RegistryKey]::OpenBaseKey($hive, $view)
    $root.DeleteSubKeyTree('SOFTWARE\DwgPreview', $false)
    $root.Close()
  }
}

# Read-only list of previewers and Outlook add-ins, used to prove what an install changed.
function Get-PreviewSnapshot {
  $lines = @()
  foreach ($hive in 'LocalMachine', 'CurrentUser') {
    foreach ($view in $views.Keys) {
      $root = [Microsoft.Win32.RegistryKey]::OpenBaseKey($hive, $view)
      $k = $root.OpenSubKey($list)
      if ($k) {
        foreach ($n in $k.GetValueNames()) { $lines += "$hive $view previewer $n = $($k.GetValue($n))" }
        $k.Close()
      }
      foreach ($ext in '.dwg', '.dxf', '.pdf') {
        $k = $root.OpenSubKey("SOFTWARE\Classes\$ext\shellex\$iid")
        if ($k) { $lines += "$hive $view handler for $ext = $($k.GetValue(''))"; $k.Close() }
      }
      $k = $root.OpenSubKey('SOFTWARE\Microsoft\Office\Outlook\Addins')
      if ($k) {
        foreach ($n in $k.GetSubKeyNames()) {
          $a = $k.OpenSubKey($n)
          $lines += "$hive $view Outlook add-in $n LoadBehavior = $($a.GetValue('LoadBehavior'))"
          $a.Close()
        }
        $k.Close()
      }
      $root.Close()
    }
  }
  $lines | Sort-Object -Unique
}

# Handlers from other products currently set for .dwg / .dxf.
function Get-OtherHandler {
  Get-PreviewSnapshot | Where-Object { $_ -match 'handler for \.(dwg|dxf) = \{' -and $_ -notmatch [regex]::Escape($clsid) }
}

# Stops if a DLL we own is locked (loaded by a preview host). Never kills any process.
function Assert-NotLocked([string]$path) {
  if (-not (Test-Path -LiteralPath $path)) { return }
  try {
    $f = [IO.File]::Open($path, 'Open', 'ReadWrite', 'None'); $f.Close()
  } catch {
    throw "File is in use: $path`nClose Outlook and Explorer preview panes (Alt+P), or restart Windows, then run again. Nothing was changed."
  }
}
