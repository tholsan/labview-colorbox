# Puts Microsoft's WebView2 files in WebView2\ (git ignores DLLs, so a fresh clone does not have them).
$ErrorActionPreference = 'Stop'
$version = '1.0.4443.33'   # the VIs link to exactly this assembly version
$to  = Join-Path $PSScriptRoot 'WebView2'
$tmp = Join-Path ([IO.Path]::GetTempPath()) "webview2-$([guid]::NewGuid())"
New-Item -ItemType Directory $tmp | Out-Null
try {
    [Net.ServicePointManager]::SecurityProtocol = 'Tls12'
    Invoke-WebRequest "https://api.nuget.org/v3-flatcontainer/microsoft.web.webview2/$version/microsoft.web.webview2.$version.nupkg" -OutFile "$tmp\p.zip" -UseBasicParsing
    Expand-Archive "$tmp\p.zip" "$tmp\p"
    foreach ($a in 'x64', 'x86') { New-Item -ItemType Directory -Force "$to\runtimes\win-$a\native" | Out-Null }
    Copy-Item "$tmp\p\lib\net462\Microsoft.Web.WebView2.Core.dll", "$tmp\p\lib\net462\Microsoft.Web.WebView2.WinForms.dll", "$tmp\p\LICENSE.txt" $to
    foreach ($a in 'x64', 'x86') { Copy-Item "$tmp\p\build\native\$a\WebView2Loader.dll" "$to\runtimes\win-$a\native" }
}
finally { Remove-Item $tmp -Recurse -Force }
Get-ChildItem $to -Recurse -File | Select-Object FullName, Length
