# Builds bin\ColorPickerHost.dll. Downloads the pinned NuGet packages into packages\ if they are missing.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$packages = @{ 'microsoft.web.webview2' = '1.0.4443.33'; 'microsoft.netframework.referenceassemblies.net462' = '1.0.3' }
foreach ($id in $packages.Keys) {
    $dir = Join-Path $root "packages\$id"
    if (Test-Path $dir) { continue }
    $zip = Join-Path $root "$id.zip"
    [Net.ServicePointManager]::SecurityProtocol = 'Tls12'
    Invoke-WebRequest "https://api.nuget.org/v3-flatcontainer/$id/$($packages[$id])/$id.$($packages[$id]).nupkg" -OutFile $zip -UseBasicParsing
    Expand-Archive $zip $dir
    Remove-Item $zip
}
$wv  = Join-Path $root 'packages\microsoft.web.webview2'
$ref = Join-Path $root 'packages\microsoft.netframework.referenceassemblies.net462\build\.NETFramework\v4.6.2'
$vs  = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
$csc = Join-Path $vs 'MSBuild\Current\Bin\Roslyn\csc.exe'
$bin = Join-Path $root 'bin'
New-Item -ItemType Directory -Force $bin | Out-Null

$arguments = @('/nologo', '/noconfig', '/nostdlib', '/target:library', '/platform:anycpu', '/optimize', '/warn:4', '/utf8output', '/codepage:65001',
    "/out:$bin\ColorPickerHost.dll")
$arguments += 'mscorlib', 'System', 'System.Core', 'System.Drawing', 'System.Windows.Forms', 'System.Web.Extensions' | ForEach-Object { "/reference:$ref\$_.dll" }
$arguments += 'Core', 'WinForms' | ForEach-Object { "/reference:$wv\lib\net462\Microsoft.Web.WebView2.$_.dll" }
$arguments += "/resource:$root\src\picker.html,picker.html"
$arguments += (Get-ChildItem "$root\src\*.cs").FullName
& $csc $arguments
if ($LASTEXITCODE) { throw "The build failed ($LASTEXITCODE)." }
# Microsoft's files go beside the DLL, unchanged and in Microsoft's own layout.
'Core', 'WinForms' | ForEach-Object { Copy-Item "$wv\lib\net462\Microsoft.Web.WebView2.$_.dll" $bin }
foreach ($a in 'x64', 'x86') {
    New-Item -ItemType Directory -Force "$bin\runtimes\win-$a\native" | Out-Null
    Copy-Item "$wv\build\native\$a\WebView2Loader.dll" "$bin\runtimes\win-$a\native"
}
Copy-Item "$wv\LICENSE.txt" "$bin\WebView2-LICENSE.txt"
Copy-Item "$wv\NOTICE.txt" "$bin\WebView2-NOTICE.txt"
try { Copy-Item "$bin\*" "$root\..\Color Picker" -Recurse -Force }
catch { Write-Warning 'The files in Color Picker\ were NOT all updated: LabVIEW has them open. Close LabVIEW and build again.' }
Get-ChildItem $bin -Recurse -File | Select-Object Length, FullName
