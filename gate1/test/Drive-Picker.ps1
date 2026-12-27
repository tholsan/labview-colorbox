# Drives the picker that LabVIEW has open: posts mouse messages to the browser window (works with a locked screen).
# Waits for the window, drags in the color area for some seconds and then clicks "Använd" (or leaves it open).
param([int]$Seconds = 5, [switch]$LeaveOpen, [int]$AcceptX = 271, [int]$AcceptY = 478, [string]$Process = 'LabVIEW')
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public static class W {
    delegate bool Cb(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumWindows(Cb cb, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, Cb cb, IntPtr p);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out int pid);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
    static string Class(IntPtr h) { var s = new StringBuilder(200); GetClassName(h, s, 200); return s.ToString(); }
    public static IntPtr Browser(int[] pids) {
        IntPtr found = IntPtr.Zero;
        EnumWindows((h, p) => { int pid; GetWindowThreadProcessId(h, out pid);
            if (Array.IndexOf(pids, pid) < 0 || !IsWindowVisible(h) || !Class(h).StartsWith("WindowsForms")) return true;
            EnumChildWindows(h, (c, q) => { if (Class(c) == "Chrome_RenderWidgetHostHWND") found = c; return found == IntPtr.Zero; }, IntPtr.Zero);
            return found == IntPtr.Zero; }, IntPtr.Zero);
        return found;
    }
    public static void Mouse(IntPtr h, uint m, int buttons, int x, int y) { PostMessage(h, m, (IntPtr)buttons, (IntPtr)((y << 16) | (x & 0xFFFF))); }
}
'@
$h = [IntPtr]::Zero
for ($i = 0; $i -lt 400 -and $h -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 100; $h = [W]::Browser(@((Get-Process $Process -ErrorAction SilentlyContinue).Id)) }
if ($h -eq [IntPtr]::Zero) { 'No picker window found.'; exit 1 }
"picker window found"; Start-Sleep 1
[W]::Mouse($h, 0x200, 0, 40, 80); [W]::Mouse($h, 0x201, 1, 40, 80)
$clock = [Diagnostics.Stopwatch]::StartNew(); $n = 0
while ($clock.Elapsed.TotalSeconds -lt $Seconds) {
    $t = $clock.Elapsed.TotalSeconds
    [W]::Mouse($h, 0x200, 1, [int](160 + 120 * [math]::Sin(2 * $t)), [int](90 + 60 * [math]::Cos(3 * $t))); $n++
    Start-Sleep -Milliseconds 8
}
[W]::Mouse($h, 0x200, 1, 160, 92); Start-Sleep -Milliseconds 100; [W]::Mouse($h, 0x202, 0, 160, 92)
"$n moves in $Seconds s"
if (-not $LeaveOpen) { Start-Sleep 2; [W]::Mouse($h, 0x200, 0, $AcceptX, $AcceptY); [W]::Mouse($h, 0x201, 1, $AcceptX, $AcceptY); [W]::Mouse($h, 0x202, 0, $AcceptX, $AcceptY); 'accept clicked' }
