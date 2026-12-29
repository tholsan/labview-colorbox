# Builds the VIPM package into ..\builds\. Collects only what a user needs in builds\stage first: the library without its
# tests (and without the friend entry that points to them), and the examples. Needs VIPM Community or Pro.
# -For2024 builds for LabVIEW 2024 and later instead of 2020, without VIPM's preview feature "Save Version".
param([switch]$For2024, [string]$LabVIEW = '2024')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$stage = Join-Path $root 'builds\stage'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory "$stage\Examples" | Out-Null
Copy-Item "$root\source\Color Picker" $stage -Recurse
Copy-Item "$root\source\Examples\Color Picker Simple Example.vi", "$root\source\Examples\Color Picker Example.vi" "$stage\Examples"
Copy-Item "$root\LICENSE" "$stage\Color Picker"
# VIPM saves every VI, here in 64-bit LabVIEW, which changes the link to the 32-bit WebView2Loader.dll. Post-Install.vi puts this copy
# back in 32-bit LabVIEW. See README.md.
Copy-Item "$root\source\Color Picker\Link WebView2 Loader x86.vi" "$stage\Color Picker\Link WebView2 Loader x86.original"
Copy-Item "$PSScriptRoot\Post-Install.vi" "$root\builds"
Set-Content "$stage\.lvversion" '20.0' -NoNewline -Encoding ascii

$library = "$stage\Color Picker\Color Picker.lvlib"
$text = [IO.File]::ReadAllText($library)
$without = [regex]::Replace($text, '(?s)\t<Item Name="Friends List".*?\n\t</Item>\r?\n', '')
if ($without -eq $text) { throw 'The friend list was not found in the library.' }
[IO.File]::WriteAllText($library, $without)

$spec = "$root\builds\LabVIEW ColorBox.vipb"      # a copy: VIPM writes to the file it builds
$text = [IO.File]::ReadAllText("$PSScriptRoot\LabVIEW ColorBox.vipb").Replace('24.0 (64-bit)', "$($LabVIEW.Substring(2)).0 (64-bit)")
if ($For2024) { $text = $text.Replace('<Package_LabVIEW_Save_Version>true', '<Package_LabVIEW_Save_Version>false').Replace('<LabVIEW_Save_Version>20.0</LabVIEW_Save_Version>', '<LabVIEW_Save_Version/>') }
[IO.File]::WriteAllText($spec, $text)
vipm build $spec --labview-version $LabVIEW --labview-bitness 64 --timeout 280
if ($LASTEXITCODE) { exit $LASTEXITCODE }

# Check the parts that make built programs work in both bitnesses.
$package = Get-ChildItem "$root\builds\*.vip" | Sort-Object LastWriteTime | Select-Object -Last 1
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead($package.FullName)
function Read-Entry($name) {
    $entry = @($zip.Entries | Where-Object Name -eq $name)
    if ($entry.Count -ne 1) { throw "Expected one $name in the package, found $($entry.Count)." }
    $stream = $entry[0].Open(); $bytes = New-Object IO.MemoryStream
    $stream.CopyTo($bytes); $stream.Dispose()
    [Text.Encoding]::GetEncoding(28591).GetString($bytes.ToArray())
}
try {
    $x64 = Read-Entry 'Link WebView2 Loader x64.vi'
    if ($x64.Contains('win-x86') -or $x64.Contains('.stage') -or -not $x64.Contains('win-x64')) { throw 'Link WebView2 Loader x64.vi has the wrong link.' }
    $source = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes("$root\source\Color Picker\Link WebView2 Loader x86.vi"))
    if ((Read-Entry 'Link WebView2 Loader x86.original') -cne $source) { throw 'Link WebView2 Loader x86.original differs from the VI in source.' }
    [void](Read-Entry 'PostInstall.vi')
}
finally { $zip.Dispose() }
"OK: $($package.Name)"
