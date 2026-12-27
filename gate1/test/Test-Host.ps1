# Tests ColorPickerHost.dll without LabVIEW, through its public API only.
# Run with Windows PowerShell 5.1, once per bitness (Run-All.ps1 does both).
# The page is driven over the browser's own debugging port, switched on from outside with an environment variable.
param([string]$Scenario = 'main', [int]$Port = 9333)
$ErrorActionPreference = 'Stop'
$bits = if ([Environment]::Is64BitProcess) { 'x64' } else { 'x86' }
$out = Join-Path $PSScriptRoot 'out'; New-Item -ItemType Directory -Force $out | Out-Null
$script:failed = 0
function Check($name, $ok, $detail = '') {
    if (-not $ok) { $script:failed++ }
    '{0}  [{1}] {2}  {3}' -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $bits, $name, $detail
}

# The DLL alone in an empty folder, as LabVIEW would find it: proves that nothing beside it is needed.
$alone = Join-Path $env:TEMP "ColorPickerHostTest-$PID"
New-Item -ItemType Directory -Force $alone | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\bin\ColorPickerHost.dll') $alone

function New-Picker { New-Object ColorPicker.ColorPickerHost }
function Wait-Message($picker, $type, $ms = 15000) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    while ($clock.ElapsedMilliseconds -lt $ms) {
        $m = $picker.Poll()
        if ($m) { $o = $m | ConvertFrom-Json; if ($o.type -eq $type -or $o.type -eq 'error') { return $o } }
        Start-Sleep -Milliseconds 5
    }
    return [pscustomobject]@{ type = 'TIMEOUT' }
}
function Drain($picker) { $all = @(); while ($m = $picker.Poll()) { $all += ($m | ConvertFrom-Json) }; , $all }
function My-Browsers {
    $all = Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'"
    @($all | Where-Object { $_.CommandLine -match 'ColorPickerHost' -and $_.CommandLine -match "powershell-$bits" }).Count
}

Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System; using System.Net.WebSockets; using System.Runtime.InteropServices; using System.Text; using System.Threading;
public class Page {
    ClientWebSocket s = new ClientWebSocket(); int id;
    public Page(string url) { s.ConnectAsync(new Uri(url), CancellationToken.None).Wait(); }
    public string Call(string method, string args) {
        int my = ++id;
        var b = Encoding.UTF8.GetBytes("{\"id\":" + my + ",\"method\":\"" + method + "\",\"params\":" + args + "}");
        s.SendAsync(new ArraySegment<byte>(b), WebSocketMessageType.Text, true, CancellationToken.None).Wait();
        while (true) {
            var sb = new StringBuilder(); var buf = new byte[65536]; WebSocketReceiveResult r;
            do { r = s.ReceiveAsync(new ArraySegment<byte>(buf), CancellationToken.None).Result; sb.Append(Encoding.UTF8.GetString(buf, 0, r.Count)); } while (!r.EndOfMessage);
            string t = sb.ToString();
            if (t.StartsWith("{\"id\":" + my + ",")) return t;
        }
    }
}
public static class Win {
    delegate bool Cb(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumWindows(Cb cb, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out int pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint t, out IntPtr r);
    [DllImport("user32.dll")] public static extern IntPtr GetWindowDpiAwarenessContext(IntPtr h);
    [DllImport("user32.dll")] public static extern int GetAwarenessFromDpiAwarenessContext(IntPtr c);
    public struct RECT { public int L, T, R, B; }
    public static IntPtr Find(string title) {
        IntPtr found = IntPtr.Zero; int me = System.Diagnostics.Process.GetCurrentProcess().Id;
        EnumWindows((h, p) => { int pid; GetWindowThreadProcessId(h, out pid); if (pid != me || !IsWindowVisible(h)) return true;
            var s = new StringBuilder(200); GetWindowText(h, s, 200); if (s.ToString() == title) { found = h; return false; } return true; }, IntPtr.Zero);
        return found;
    }
    public static int[] Rect(IntPtr h) { RECT r; GetWindowRect(h, out r); return new[] { r.L, r.T, r.R, r.B }; }
    public static void X(IntPtr h) { IntPtr r; SendMessageTimeout(h, 0x10, IntPtr.Zero, IntPtr.Zero, 2, 2000, out r); }
}
'@
function Connect-Page {
    for ($i = 0; $i -lt 50; $i++) {
        try {
            $target = (Invoke-RestMethod "http://127.0.0.1:$Port/json" -TimeoutSec 2) | ForEach-Object { $_ } | Where-Object { $_.url -like 'https://picker.example/*' } | Select-Object -First 1
            if ($target) { return New-Object Page $target.webSocketDebuggerUrl }
        } catch { }
        Start-Sleep -Milliseconds 100
    }
    throw 'No debugging connection to the page.'
}
function Js($page, $code) {
    $r = $page.Call('Runtime.evaluate', (@{ expression = $code; returnByValue = $true; awaitPromise = $true; userGesture = $true } | ConvertTo-Json -Compress)) | ConvertFrom-Json
    if ($r.result.exceptionDetails) { throw ($r.result.exceptionDetails | ConvertTo-Json -Depth 6) }
    $r.result.result.value
}
function Mouse($page, $type, $x, $y, $buttons = 1) { [void]$page.Call('Input.dispatchMouseEvent', (@{ type = $type; x = $x; y = $y; button = 'left'; buttons = $buttons; clickCount = 1 } | ConvertTo-Json -Compress)) }
function Key($page, $key, $code) { foreach ($t in 'rawKeyDown', 'keyUp') { [void]$page.Call('Input.dispatchKeyEvent', (@{ type = $t; key = $key; code = $key; windowsVirtualKeyCode = $code } | ConvertTo-Json -Compress)) } }
function Shot($page, $name) { $r = $page.Call('Page.captureScreenshot', '{}') | ConvertFrom-Json; [IO.File]::WriteAllBytes((Join-Path $out "$name-$bits.png"), [Convert]::FromBase64String($r.result.data)) }

$full = @{ color = '#0F6CBD'; title = 'Bakgrund - ' + [char]0xE5 + [char]0xE4 + [char]0xF6; swatchesLabel = 'I knappen'; swatches = @('#E3E7EC', '#242424'); opacity = @{ label = 'Bakgrundens opacitet'; value = 80 }; x = 400; y = 300 }
$fullJson = $full | ConvertTo-Json -Compress

try {
switch ($Scenario) {

'missing-runtime' {
    $env:WEBVIEW2_BROWSER_EXECUTABLE_FOLDER = 'C:\no-such-webview2'
    [void][Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll")
    $p = New-Picker
    $clock = [Diagnostics.Stopwatch]::StartNew(); $p.Open('{"color":"#112233"}'); $openMs = $clock.ElapsedMilliseconds
    $m = Wait-Message $p 'error' 10000
    Check 'Missing runtime gives an error message' ($m.type -eq 'error' -and $m.text -match 'not installed') $m.text
    $p.Open('{"color":"#112233"}'); $m = Wait-Message $p 'error' 10000
    Check 'The second attempt gives the same message' ($m.text -match 'not installed') $m.text
    Check 'Open returned at once' ($openMs -lt 100) "$openMs ms"
    $p.Dispose()
}

'no-poll' {
    [void][Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll")
    $p = New-Picker; $p.Open('{"color":"#112233","title":"NoPoll"}')
    [void](Wait-Message $p 'ready')
    $shown = [Win]::Find('NoPoll') -ne [IntPtr]::Zero
    Start-Sleep 4; $at4 = [Win]::Find('NoPoll') -ne [IntPtr]::Zero
    Start-Sleep 2; $at6 = [Win]::Find('NoPoll') -ne [IntPtr]::Zero
    Check 'Window hides after 5 s without Poll' ($shown -and $at4 -and -not $at6) "shown=$shown, 4 s=$at4, 6 s=$at6"
    $all = Drain $p
    Check 'The next Poll says cancel' ($all.Count -eq 1 -and $all[0].type -eq 'cancel' -and $all[0].reason -eq 'no-poll')
    $p = $null; $before = My-Browsers       # dropped without Dispose, as after an aborted VI
    [GC]::Collect(); [GC]::WaitForPendingFinalizers(); Start-Sleep 3
    Check 'Dropping the reference without Dispose ends the browser' ((My-Browsers) -eq 0) "$before processes before, $(My-Browsers) after"
}

'exit-while-open' {
    [void][Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll")
    $p = New-Picker; $p.Open('{"color":"#112233"}'); [void](Wait-Message $p 'ready')
    # no Close and no Dispose: the process must still end by itself (Run-All.ps1 checks that)
}

'main' {
    $env:WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS = "--remote-debugging-port=$Port"
    $dll = [Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll")
    $types = try { $dll.GetTypes().Count } catch { 0 }
    Check 'All types can be listed before anything is started' ($types -gt 0) "$types types"
    $foreign = $dll.GetExportedTypes() | ForEach-Object { $_.GetMembers() } | Where-Object { "$_" -match 'WebView2' }
    Check 'Only ColorPickerHost is public, without WebView2 types' (@($dll.GetExportedTypes()).Count -eq 1 -and -not $foreign)

    $p = New-Picker
    Check 'Poll before Open is empty' ($p.Poll() -eq '')
    $clock = [Diagnostics.Stopwatch]::StartNew(); $p.Open($fullJson); $openMs = $clock.Elapsed.TotalMilliseconds
    $m = Wait-Message $p 'ready'; $firstMs = $clock.ElapsedMilliseconds
    Check 'First open' ($m.type -eq 'ready') "$firstMs ms to ready; Open itself $([math]::Round($openMs, 1)) ms; $($m.text)"
    $h = [Win]::Find($full.title); $r = [Win]::Rect($h)
    Check 'Title with Swedish letters, at x=400 y=300' ($h -ne [IntPtr]::Zero -and $r[0] -eq 400 -and $r[1] -eq 300) "rect $r"
    Check 'Picker window is per-monitor DPI-aware' ([Win]::GetAwarenessFromDpiAwarenessContext([Win]::GetWindowDpiAwarenessContext($h)) -eq 2)

    $page = Connect-Page
    Shot $page 'full'
    $state = Js $page 'JSON.stringify({hex:$("hex").value,op:$("opacity").value,label:$("opacityLabel").textContent,sw:$("swatches").children.length,secure:isSecureContext,dropper:!!window.EyeDropper,button:$("accept").textContent,dpr:devicePixelRatio})' | ConvertFrom-Json
    Check 'Options reach the page' ($state.hex -eq '#0F6CBD' -and $state.op -eq 80 -and $state.sw -eq 2 -and $state.label -eq 'Bakgrundens opacitet') ($state | ConvertTo-Json -Compress)
    Check 'Secure context with EyeDropper' ($state.secure -and $state.dropper)

    # Dragging in the color area with real mouse input
    [void](Drain $p)
    Mouse $page 'mousePressed' 40 40
    for ($i = 0; $i -lt 60; $i++) { Mouse $page 'mouseMoved' (40 + 4 * $i) (40 + $i) }
    Start-Sleep -Milliseconds 200
    $all = Drain $p
    Check 'Unread changes are merged' ($all.Count -eq 1 -and $all[0].type -eq 'change') "$($all.Count) message(s) after 60 moves: $($all[0].color)"
    $delays = @(); $n = 0
    for ($i = 0; $i -lt 100; $i++) {
        Mouse $page 'mouseMoved' (40 + 2 * $i) (140 - $i)
        $w = [Diagnostics.Stopwatch]::StartNew()
        while ($w.ElapsedMilliseconds -lt 20) { $t = $p.Poll(); if ($t) { $delays += [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() - ($t | ConvertFrom-Json).sent; $n++ }; Start-Sleep -Milliseconds 1 }
    }
    Mouse $page 'mouseReleased' 238 40 0
    $sorted = $delays | Sort-Object
    Check 'Delay from page to Poll' ($n -gt 50 -and $sorted[[int]($n * .95) - 1] -lt 50) "$n messages, median $($sorted[[int]($n / 2)]) ms, 95 % $($sorted[[int]($n * .95) - 1]) ms, max $($sorted[-1]) ms (poll 1 ms)"

    # Hex field and keys
    [void](Drain $p)
    [void](Js $page "document.getElementById('hex').focus();document.getElementById('hex').select()")
    [void]$page.Call('Input.insertText', '{"text":"1A7F37"}')
    $m = Wait-Message $p 'change' 2000
    Check 'Typing a hex color' ($m.color -eq '#1A7F37' -and $m.opacity -eq 80) ($m | ConvertTo-Json -Compress)
    Key $page 'Enter' 13
    $m = Wait-Message $p 'accept' 2000
    Check 'Enter accepts' ($m.type -eq 'accept' -and $m.color -eq '#1A7F37') ($m | ConvertTo-Json -Compress)
    Start-Sleep -Milliseconds 100
    Check 'Window hidden after accept' ([Win]::Find($full.title) -eq [IntPtr]::Zero)

    $p.Open('{"color":"#ABCDEF","title":"Bara"}'); [void](Wait-Message $p 'ready')
    $s2 = Js $page "[document.getElementById('hex').value,document.getElementById('opacityPart').hidden,document.getElementById('swatchPart').hidden].join()"
    Check 'Only color: opacity and swatches are hidden' ($s2 -eq '#ABCDEF,true,true') $s2
    Shot $page 'color-only'
    # change and cancel in the same task: cancel must be last and nothing may follow it
    [void](Js $page "document.getElementById('hue').value=200;document.getElementById('hue').oninput();document.getElementById('cancel').click();document.getElementById('hue').oninput()")
    Start-Sleep -Milliseconds 300
    $all = Drain $p
    Check 'Nothing arrives after cancel' ($all[-1].type -eq 'cancel' -and @($all | Where-Object type -eq 'cancel').Count -eq 1) (($all | ForEach-Object type) -join ',')

    $p.Open('{"color":"#ABCDEF","title":"Esc"}'); [void](Wait-Message $p 'ready'); Key $page 'Escape' 27
    Check 'Esc cancels' ((Wait-Message $p 'cancel' 2000).type -eq 'cancel')
    $p.Open('{"color":"#ABCDEF","title":"X"}'); [void](Wait-Message $p 'ready'); [Win]::X([Win]::Find('X'))
    Check 'X cancels' ((Wait-Message $p 'cancel' 2000).type -eq 'cancel')

    $p.Open('{"color":"#ABCDEF","title":"Kant","x":99999,"y":99999}'); [void](Wait-Message $p 'ready')
    $r = [Win]::Rect([Win]::Find('Kant')); Add-Type -AssemblyName System.Windows.Forms
    $area = [Windows.Forms.Screen]::FromPoint((New-Object Drawing.Point $r[0], $r[1])).WorkingArea
    Check 'Stays on screen' ($r[2] -gt $r[0] -and $r[2] -le $area.Right -and $r[3] -le $area.Bottom -and $r[0] -ge $area.Left -and $r[1] -ge $area.Top) "rect $r, work area $area"

    # Navigation and new windows
    $url = Js $page "location.href='https://example.com/';window.open('https://example.com/');new Promise(r=>setTimeout(()=>r(location.href),700))"
    Check 'Navigation elsewhere is blocked' ($url -eq 'https://picker.example/picker.html') $url

    # Paste. First the page alone, with a made-up paste event; then the real clipboard and a real paste command.
    $made = @'
new Promise(done => { const c = document.createElement('canvas'); c.width = 200; c.height = 80; c.toBlob(b => {
  const d = new DataTransfer(); d.items.add(new File([b], 'a.png', { type: 'image/png' }));
  dispatchEvent(new ClipboardEvent('paste', { clipboardData: d })); setTimeout(() => done($('paste').textContent), 400); }); })
'@
    $text = Js $page $made
    Check 'The page shows a pasted picture and its size (made-up event)' ($text -match '200 . 80') $text
    Shot $page 'paste'
    $clipboard = New-Object Threading.Mutex $false, 'ColorPickerHostTestClipboard'
    try { [void]$clipboard.WaitOne(20000) } catch [Threading.AbandonedMutexException] { }
    try {
        $wasText = [Windows.Forms.Clipboard]::GetText()
        [Windows.Forms.Clipboard]::SetDataObject((New-Object Drawing.Bitmap 123, 45), $true, 20, 100)
        [void]$page.Call('Input.dispatchKeyEvent', '{"type":"keyDown","key":"v","code":"KeyV","windowsVirtualKeyCode":86,"modifiers":2,"commands":["paste"]}')
        Start-Sleep -Milliseconds 600
        $text = Js $page "document.getElementById('paste').textContent"
        Check 'Paste from the real clipboard' ($text -match '123 . 45') $text
        if ($wasText) { [Windows.Forms.Clipboard]::SetDataObject($wasText, $true, 20, 100) } else { [Windows.Forms.Clipboard]::Clear() }
    } catch [Runtime.InteropServices.ExternalException] {
        "SKIP  [$bits] Paste from the real clipboard  the clipboard cannot be opened (Windows blocks it while the screen is locked)"
    } finally { $clipboard.ReleaseMutex() }

    foreach ($bad in '{"color":', '[]', '{"color":"red"}', '{}', '', $null) {
        $p.Open($bad); $m = Wait-Message $p 'error' 1000
        Check "Invalid options: '$bad'" ($m.type -eq 'error') $m.text
    }

    $times = @(); $counts = @(); $errors = 0
    for ($i = 0; $i -lt 20; $i++) {
        $clock = [Diagnostics.Stopwatch]::StartNew(); $p.Open($fullJson); $m = Wait-Message $p 'ready'; $times += $clock.ElapsedMilliseconds
        if ($m.type -ne 'ready') { $errors++ }
        $p.Close(); Start-Sleep -Milliseconds 60
        if ($i % 5 -eq 0 -or $i -eq 19) { $counts += My-Browsers }
    }
    Check 'Open and close 20 times, same instance' ($errors -eq 0 -and $counts[-1] -le $counts[0]) "reopen median $(($times | Sort-Object)[10]) ms, max $(($times | Measure-Object -Maximum).Maximum) ms; browser processes $($counts -join ',')"
    Check 'Close leaves nothing to read' ($p.Poll() -eq '')
    $p.Dispose(); $p.Dispose()
    Check 'Dispose twice' $true
    $p.Open('{"color":"#ABCDEF"}'); $m = $p.Poll() | ConvertFrom-Json
    Check 'Open after Dispose gives an error message' ($m.type -eq 'error') $m.text
    Start-Sleep 3
    Check 'No browser processes left after Dispose' ((My-Browsers) -eq 0) "$(My-Browsers)"

    $times = @(); $errors = 0
    for ($i = 0; $i -lt 20; $i++) {
        $q = New-Picker; $clock = [Diagnostics.Stopwatch]::StartNew(); $q.Open($fullJson); $m = Wait-Message $q 'ready'; $times += $clock.ElapsedMilliseconds
        if ($m.type -ne 'ready') { $errors++; $m.text }
        $q.Dispose()
    }
    Start-Sleep 3
    Check 'New instance and Dispose 20 times' ($errors -eq 0 -and (My-Browsers) -eq 0) "median $(($times | Sort-Object)[10]) ms, max $(($times | Measure-Object -Maximum).Maximum) ms, $(My-Browsers) processes left"
}
}
} catch { $script:failed++; "FAIL  [$bits] $Scenario stopped: $_ $($_.ScriptStackTrace)" }
[Console]::Out.Flush()
exit $script:failed
