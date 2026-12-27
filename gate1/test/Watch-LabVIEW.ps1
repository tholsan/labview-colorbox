# Once a second: is LabVIEW alive, is a picker window visible, how many browser processes does it have?
param([int]$Seconds = 50)
$source = (Get-Content "$PSScriptRoot\Drive-Picker.ps1" -Raw) -replace '(?s)^.*?Add-Type @''\r?\n(.*?)\r?\n''@.*$', '$1'
Add-Type $source
$last = ''
$clock = [Diagnostics.Stopwatch]::StartNew()
while ($clock.Elapsed.TotalSeconds -lt $Seconds) {
    $lv = @(Get-Process LabVIEW -ErrorAction SilentlyContinue)
    $n = @(Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" | Where-Object CommandLine -match 'ColorPickerHost.*LabVIEW-x').Count
    $line = "LabVIEW=$($lv.Id) window=$([W]::Browser(@($lv.Id)) -ne [IntPtr]::Zero) browser processes=$n memory=$([int]($lv.WorkingSet64 / 1MB)) MB threads=$($lv.Threads.Count)"
    '{0,5:n1} s  {1}' -f $clock.Elapsed.TotalSeconds, $line
    Start-Sleep -Milliseconds 700
}
