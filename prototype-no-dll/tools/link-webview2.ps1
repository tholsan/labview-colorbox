# LabVIEW MCP writes links to strong-named assemblies as GAC links without a path, and LabVIEW then cannot find the
# WebView2 files. This points the links in a newly generated VI at WebView2\ beside it.
# Needs pylabview, which comes with the LabVIEW MCP plugin (bin\pylabview\pylabview.cmd).
# Writes a new file. Close the VI in LabVIEW, replace it with the new file, then open and save it in LabVIEW.
param([Parameter(Mandatory)][string]$Vi, [Parameter(Mandatory)][string]$Out, [Parameter(Mandatory)][string]$PyLabview)
$ErrorActionPreference = 'Stop'
$version = '1.0.4443.33'
$Vi = (Resolve-Path $Vi).Path
$Out = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Out)
$webview = Join-Path (Split-Path $PSScriptRoot) 'WebView2'
$b = Join-Path ([IO.Path]::GetTempPath()) "link-$([guid]::NewGuid())"
New-Item -ItemType Directory $b | Out-Null
try {
    Copy-Item $Vi "$b\a.vi"
    $ErrorActionPreference = 'Continue'   # pylabview writes warnings to stderr
    & $PyLabview -x -i "$b\a.vi" -m "$b\a.xml" 2>&1 | Out-Null
    $ErrorActionPreference = 'Stop'
    $x = New-Object Xml.XmlDocument
    $x.PreserveWhitespace = $true
    $x.Load("$b\a.xml")
    $n = 0
    foreach ($rec in $x.SelectNodes('//DNVA|//DNDA')) {
        $q = $rec.SelectNodes('LinkSaveQualName/String')
        $name = $q[0].InnerText
        if ($name -notlike 'Microsoft.Web.WebView2.*') { continue }
        $q[1].InnerText = $version
        $absolute = @($webview.Replace(':', '').Split('\')) + "$name.dll"
        foreach ($p in @(@('LinkSavePathRef', '0', $absolute), @('VILSPathRef', '1', @('', 'WebView2', "$name.dll")))) {
            $e = $rec.SelectSingleNode($p[0])
            while ($e.HasChildNodes) { [void]$e.RemoveChild($e.FirstChild) }
            $e.RemoveAttribute('ZeroFill')
            $e.SetAttribute('TpVal', $p[1])
            foreach ($c in $p[2]) { $s = $x.CreateElement('String'); if ($c) { $s.InnerText = $c }; [void]$e.AppendChild($s) }
        }
        $n++
    }
    $x.Save("$b\a.xml")
    $ErrorActionPreference = 'Continue'
    & $PyLabview -c -m "$b\a.xml" -i "$b\out.vi" 2>&1 | Out-Null
    $ErrorActionPreference = 'Stop'
    Copy-Item "$b\out.vi" $Out
    "$n links patched: $Out"
}
finally { Remove-Item $b -Recurse -Force }
