# Build DWG Preview. Requires: Windows 10/11, .NET Framework 4.7.2+, Node.js 22+, internet.
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$root = $PSScriptRoot
$dist = Join-Path $root 'dist'
$pkg  = Join-Path $root 'packages\webview2'
$ver  = '1.0.2903.40'

if (-not (Get-Command npm.cmd -ErrorAction SilentlyContinue)) { throw 'Node.js is not installed (https://nodejs.org)' }
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { throw "C# compiler not found: $csc" }

Write-Host '1/3 Building web viewer...'
Push-Location (Join-Path $root 'web')
try {
  & npm.cmd install --no-audit --no-fund
  if ($LASTEXITCODE -ne 0) { throw 'npm install failed' }
  & npm.cmd run build
  if ($LASTEXITCODE -ne 0) { throw 'web build failed' }
} finally { Pop-Location }

Write-Host '2/3 Downloading WebView2 SDK...'
if (-not (Test-Path (Join-Path $pkg 'lib'))) {
  New-Item -ItemType Directory -Force $pkg | Out-Null
  $zip = Join-Path $root 'packages\webview2.zip'
  Invoke-WebRequest "https://www.nuget.org/api/v2/package/Microsoft.Web.WebView2/$ver" -OutFile $zip -UseBasicParsing
  Expand-Archive $zip $pkg -Force
}

Write-Host '3/3 Compiling handler...'
if (Test-Path $dist) { Remove-Item $dist -Recurse -Force }
New-Item -ItemType Directory -Force $dist | Out-Null
Copy-Item "$pkg\lib\net462\Microsoft.Web.WebView2.Core.dll" $dist
Copy-Item "$pkg\lib\net462\Microsoft.Web.WebView2.WinForms.dll" $dist
foreach ($pair in @(@('x86','x86'), @('x64','amd64'), @('arm64','arm64'))) {
  New-Item -ItemType Directory -Force "$dist\$($pair[1])" | Out-Null
  Copy-Item "$pkg\runtimes\win-$($pair[0])\native\WebView2Loader.dll" "$dist\$($pair[1])"
}
Copy-Item (Join-Path $root 'web\dist') (Join-Path $dist 'web') -Recurse
& $csc /nologo /target:library /platform:anycpu /codepage:65001 /utf8output `
  "/out:$dist\DwgPreview.dll" `
  /r:System.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll `
  "/r:$dist\Microsoft.Web.WebView2.Core.dll" "/r:$dist\Microsoft.Web.WebView2.WinForms.dll" `
  (Join-Path $root 'src\DwgPreviewHandler.cs')
if ($LASTEXITCODE -ne 0) { throw 'C# compile failed' }
Write-Host 'Build OK. Now run install.cmd' -ForegroundColor Green
