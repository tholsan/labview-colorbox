# Clicks "Use" (or "Cancel") in every picker that LabVIEW opens, until none has appeared for some seconds.
# Posts mouse messages, so it works with a locked screen and never moves the real mouse.
param([switch]$Cancel, [int]$QuietSeconds = 8, [int]$MaxSeconds = 100, [string]$Process = 'LabVIEW')
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public static class A {
    delegate bool Cb(IntPtr h, IntPtr p);
    public struct R { public int L, T, Ri, B; }
    [DllImport("user32.dll")] static extern bool EnumWindows(Cb cb, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, Cb cb, IntPtr p);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out int pid);
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h, out R r);
    [DllImport("user32.dll")] static extern uint GetDpiForWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr SetProcessDpiAwarenessContext(IntPtr v);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
    static string Class(IntPtr h) { var s = new StringBuilder(200); GetClassName(h, s, 200); return s.ToString(); }
    public static IntPtr Picker(int[] pids) {
        IntPtr found = IntPtr.Zero;
        EnumWindows((h, p) => { int pid; GetWindowThreadProcessId(h, out pid);
            if (Array.IndexOf(pids, pid) < 0 || !IsWindowVisible(h) || !Class(h).StartsWith("WindowsForms")) return true;
            EnumChildWindows(h, (c, q) => { if (Class(c) == "Chrome_RenderWidgetHostHWND") found = c; return found == IntPtr.Zero; }, IntPtr.Zero);
            return found == IntPtr.Zero; }, IntPtr.Zero);
        return found;
    }
    public static void Click(IntPtr h, int cssX, int cssFromBottom) {      // the buttons are in the bottom row
        R r; GetClientRect(h, out r); double s = GetDpiForWindow(h) / 96.0;
        IntPtr at = (IntPtr)(((r.B - (int)(cssFromBottom * s)) << 16) | (int)(cssX * s));
        PostMessage(h, 0x200, IntPtr.Zero, at); PostMessage(h, 0x201, (IntPtr)1, at); PostMessage(h, 0x202, IntPtr.Zero, at);
    }
}
'@
[void][A]::SetProcessDpiAwarenessContext([IntPtr](-4))
$total = [Diagnostics.Stopwatch]::StartNew(); $quiet = [Diagnostics.Stopwatch]::StartNew(); $clicks = 0; $pickers = 0; $open = $false; $first = $true
while ($total.Elapsed.TotalSeconds -lt $MaxSeconds -and ($first -or $quiet.Elapsed.TotalSeconds -lt $QuietSeconds)) {
    $h = [A]::Picker(@((Get-Process $Process -ErrorAction SilentlyContinue).Id))
    if ($h -ne [IntPtr]::Zero) {
        if (-not $open) { $pickers++; $open = $true; $first = $false }
        [A]::Click($h, $(if ($Cancel) { 195 } else { 271 }), 29); $clicks++; $quiet.Restart()
    } else { $open = $false }
    Start-Sleep -Milliseconds 30
}
"$pickers pickers seen, $clicks clicks, $([int]$total.Elapsed.TotalSeconds) s"
