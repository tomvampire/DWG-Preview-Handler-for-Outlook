# Read-only. Lists previewers and Outlook add-ins into preview-check.txt.
. (Join-Path $PSScriptRoot 'common.ps1')
$out = @(Get-PreviewSnapshot)
$out | Set-Content (Join-Path $PSScriptRoot 'preview-check.txt') -Encoding UTF8
$out
