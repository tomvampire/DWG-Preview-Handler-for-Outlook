# Read-only. Collects the handler log and recent crash events into report.txt.
$out = @('--- handler log ---')
$log = Join-Path $env:LOCALAPPDATA 'DwgPreview\log.txt'
if (Test-Path $log) { $out += Get-Content $log -Tail 150 -Encoding UTF8 } else { $out += 'No log file: the handler code did not run.' }
$out += '--- Windows events ---'
$events = Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = '.NET Runtime', 'Application Error'; StartTime = (Get-Date).AddHours(-1) } -ErrorAction SilentlyContinue |
  Where-Object { $_.Message -match 'prevhost|DwgPreview' } | Select-Object -First 5
if ($events) { $out += $events | ForEach-Object { "$($_.TimeCreated) $($_.ProviderName)"; $_.Message } } else { $out += 'none' }
$out | Set-Content (Join-Path $PSScriptRoot 'report.txt') -Encoding UTF8
Write-Host 'Saved report.txt'
