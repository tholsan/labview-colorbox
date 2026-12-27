# Runs the built exe from a folder where the user may not write. Drives the picker with posted mouse messages.
$ErrorActionPreference = 'Stop'
$folder = Join-Path $env:TEMP "PickerGateExe-$PID"
Copy-Item "$PSScriptRoot\..\builds" $folder -Recurse
$me = [Security.Principal.WindowsIdentity]::GetCurrent().Name
& icacls $folder /deny "${me}:(OI)(CI)(WD,AD,WEA,WA)" /Q | Out-Null
try { [IO.File]::WriteAllText("$folder\x.txt", 'x'); 'FAIL  the folder can be written to' } catch { 'PASS  the folder cannot be written to' }
function Browsers { @(Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" | Where-Object CommandLine -match 'ColorPickerHost.*PickerGateTest-x').Count }
Add-Type -ReferencedAssemblies System.Drawing @'
using System; using System.Drawing; using System.Runtime.InteropServices;
public static class Shot {
    [DllImport("user32.dll")] static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r); struct R { public int L, T, Ri, B; }
    public static void Take(IntPtr h, string path) { R r; GetWindowRect(h, out r); using (var b = new Bitmap(Math.Max(1, r.Ri - r.L), Math.Max(1, r.B - r.T))) { using (var g = Graphics.FromImage(b)) { var dc = g.GetHdc(); PrintWindow(h, dc, 2); g.ReleaseHdc(dc); } b.Save(path); } }
}
'@
try {
    $exe = Start-Process "$folder\PickerGateTest.exe" -PassThru
    & "$PSScriptRoot\Drive-Picker.ps1" -Seconds 3 -Process PickerGateTest
    "browser processes just before the end: $(Browsers)"
    Start-Sleep 2; $exe.Refresh()
    "after accept: exe running=$(-not $exe.HasExited) title='$($exe.MainWindowTitle)' browser processes=$(Browsers)"
    if (-not $exe.HasExited) { [Shot]::Take($exe.MainWindowHandle, "$PSScriptRoot\out\exe.png"); [void]$exe.CloseMainWindow(); if (-not $exe.WaitForExit(8000)) { 'FAIL  exe still running 8 s after close'; $exe.Kill() } else { 'PASS  exe closed' } }

    $exe = Start-Process "$folder\PickerGateTest.exe" -PassThru
    & "$PSScriptRoot\Drive-Picker.ps1" -Seconds 1 -LeaveOpen -Process PickerGateTest
    $exe.Refresh(); [void]$exe.CloseMainWindow()
    if ($exe.WaitForExit(10000)) { "PASS  exe ends when closed with the picker open; browser processes 2 s later: $(Start-Sleep 2; Browsers)" } else { 'FAIL  exe still running 10 s after close with the picker open'; $exe.Kill() }
    "files in the folder: $((Get-ChildItem $folder -Recurse -File).Name -join ', ')"
} finally { & icacls $folder /remove:d $me /T /Q | Out-Null; Remove-Item $folder -Recurse -Force }
