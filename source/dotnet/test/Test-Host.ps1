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

# The DLL and Microsoft's files in a folder of their own, as LabVIEW would find them.
$alone = Join-Path $env:TEMP "ColorPickerHostTest-$PID"
New-Item -ItemType Directory -Force $alone | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\bin\*') $alone -Recurse -Force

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
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    public static bool AnyVisible() { bool any = false; int me = System.Diagnostics.Process.GetCurrentProcess().Id;
        EnumWindows((h, p) => { int pid; GetWindowThreadProcessId(h, out pid); var s = new StringBuilder(200); GetClassName(h, s, 200);
            if (pid == me && IsWindowVisible(h) && s.ToString().StartsWith("WindowsForms")) any = true; return true; }, IntPtr.Zero); return any; }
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
$full.language = 'sv'
$fullJson = $full | ConvertTo-Json -Compress
function Set-Idle($ms) { [Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll").GetType('ColorPicker.Engine').GetField('IdleMilliseconds').SetValue($null, $ms) }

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
    $p.Preload(); Start-Sleep -Milliseconds 300; $p.Open('{"color":"#112233"}'); $m = Wait-Message $p 'error' 10000
    Check 'Preload is silent, the next open reports it' ($m.text -match 'not installed') $m.text
    Check 'Open returned at once' ($openMs -lt 100) "$openMs ms"
    $p.Dispose()
}

'files' {
    # Microsoft's files beside the DLL: a missing one is named, and the layout of a built LabVIEW program works too
    [void][Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll")
    $core = "$alone\Microsoft.Web.WebView2.Core.dll"; Rename-Item $core 'away'
    $p = New-Picker; $p.Open('{"color":"#112233"}'); $m = Wait-Message $p 'ready'
    Check 'A missing managed file is named' ($m.type -eq 'error' -and $m.text -match 'WebView2\.Core\.dll is missing') $m.text
    Rename-Item "$alone\away" 'Microsoft.Web.WebView2.Core.dll'
    Rename-Item "$alone\runtimes" 'elsewhere'
    $p.Open('{"color":"#112233"}'); $m = Wait-Message $p 'ready'
    Check 'A missing loader is named' ($m.type -eq 'error' -and $m.text -match 'WebView2Loader\.dll is missing') $m.text
    Copy-Item "$alone\elsewhere\win-$bits\native\WebView2Loader.dll" $alone
    $p.Open('{"color":"#112233"}'); $m = Wait-Message $p 'ready'
    Check 'The loader is also found beside the DLL' ($m.type -eq 'ready') "$($m.ms) ms $($m.text)"
    $p.Dispose()
}

'built-program' {
    # An exe built with LabVIEW: all DLLs in one folder, ours loaded from memory, the native loader already loaded by LabVIEW
    Copy-Item "$alone\runtimes\win-$bits\native\WebView2Loader.dll" $alone; Remove-Item "$alone\runtimes" -Recurse
    Add-Type -Namespace Native -Name K -MemberDefinition '[DllImport("kernel32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr LoadLibrary(string path);'
    $loader = [Native.K]::LoadLibrary("$alone\WebView2Loader.dll")
    $dll = [Reflection.Assembly]::Load([IO.File]::ReadAllBytes("$alone\ColorPickerHost.dll"))
    $types = try { $dll.GetTypes().Count } catch { 0 }
    Check 'Loaded from memory: the DLL does not know its folder, and its types can be listed' ($loader -ne 0 -and $dll.Location -eq '' -and $types -gt 0)
    $p = [Activator]::CreateInstance($dll.GetType('ColorPicker.ColorPickerHost')); $p.Open('{"color":"#112233"}'); $m = Wait-Message $p 'ready'
    Check 'Loaded from memory: the picker opens' ($m.type -eq 'ready') "$($m.ms) ms $($m.text)"
    $p.Dispose()
}

'shadow-copy' {
    # LabVIEW's editor runs .NET DLLs from a copy in .NET's cache, so Location is not the folder with the other files. "C#" because a path is also a URL there.
    $library = "$alone\C# library"; New-Item -ItemType Directory $library, "$alone\editor" | Out-Null
    Get-ChildItem $alone -Exclude 'C# library', 'editor' | Move-Item -Destination $library
    $helper = "$alone\editor\ShadowHelper.dll"
    Add-Type -OutputAssembly $helper -TypeDefinition 'using System; using System.Reflection; public static class Shadow { public static string Open(object r, string dll) { return ((ShadowRemote)r).Open(dll); } public static string Poll(object r) { return ((ShadowRemote)r).Poll(); } } public class ShadowRemote : MarshalByRefObject { object p; Type t; public string Open(string dll) { t = Assembly.LoadFrom(dll).GetType("ColorPicker.ColorPickerHost"); p = Activator.CreateInstance(t); t.GetMethod("Open").Invoke(p, new object[] { "{\"color\":\"#112233\"}" }); return t.Assembly.Location; } public string Poll() { return (string)t.GetMethod("Poll").Invoke(p, null); } }'
    [void][Reflection.Assembly]::LoadFrom($helper)
    [AppDomain]::CurrentDomain.add_AssemblyResolve({ param($s, $e) [AppDomain]::CurrentDomain.GetAssemblies() | Where-Object { $_.FullName -eq $e.Name } | Select-Object -First 1 })
    $setup = New-Object AppDomainSetup; $setup.ApplicationBase = "$alone\editor"; $setup.ShadowCopyFiles = 'true'
    $domain = [AppDomain]::CreateDomain('editor', $null, $setup)
    $remote = $domain.CreateInstanceAndUnwrap('ShadowHelper', 'ShadowRemote')
    $location = [Shadow]::Open($remote, "$library\ColorPickerHost.dll")
    $m = $null; for ($i = 0; $i -lt 1000 -and -not $m; $i++) { $m = [Shadow]::Poll($remote); Start-Sleep -Milliseconds 10 }
    $m = "$m" | ConvertFrom-Json
    Check 'Run from the cache: the DLL is not in its own folder' ($location -and $location -notlike "$library*") $location
    Check 'Run from the cache: the picker opens' ($m.type -eq 'ready') "$($m.type) $($m.text)"
    [AppDomain]::Unload($domain)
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
}

'outside' {
    # A click outside. Needs the foreground, so nobody should use the computer meanwhile.
    [void][Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll")
    Add-Type -Namespace Native -Name F -MemberDefinition '[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern bool SetForegroundWindow(System.IntPtr window);'
    function Wait-Front($handle, $ms = 3000) { $clock = [Diagnostics.Stopwatch]::StartNew(); while ($clock.ElapsedMilliseconds -lt $ms) { [Windows.Forms.Application]::DoEvents(); if ([Native.F]::GetForegroundWindow() -eq $handle) { return $true }; Start-Sleep -Milliseconds 10 }; $false }
    $caller = New-Object Windows.Forms.Form -Property @{ Text = 'Caller'; TopMost = $true }; $caller.Show(); $caller.Activate()
    $p = New-Picker; $p.Open('{"color":"#112233","title":"Outside","x":500,"y":300}'); [void](Wait-Message $p 'ready')
    $h = [Win]::Find('Outside')
    if (-not (Wait-Front $h)) { "SKIP  [$bits] Click outside: the picker did not come to the front (locked screen, or somebody uses the computer)" }
    else {
        Start-Sleep -Milliseconds 300       # nobody clicks sooner, and until then the picker takes the focus back
        $clock = [Diagnostics.Stopwatch]::StartNew(); [void][Native.F]::SetForegroundWindow($caller.Handle); [void](Wait-Front $caller.Handle 500); $m = Wait-Message $p 'cancel' 2000
        Check 'Another window of the same program comes to the front: cancel' ($m.type -eq 'cancel' -and $m.reason -eq 'outside') "$($m.type) $($m.reason) after $($clock.ElapsedMilliseconds) ms"
        Check 'The caller keeps the focus' ([Native.F]::GetForegroundWindow() -eq $caller.Handle)
        $p.Open('{"color":"#112233","title":"Outside","x":500,"y":300}'); [void](Wait-Message $p 'ready'); [void](Wait-Front $h)
        $other = Start-Process powershell.exe -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-Command', 'Add-Type -AssemblyName System.Windows.Forms; $f = New-Object Windows.Forms.Form; $f.Text = ''Other''; $f.Add_Shown({ $f.Activate() }); $t = New-Object Windows.Forms.Timer; $t.Interval = 2000; $t.Add_Tick({ $f.Close() }); $t.Start(); [void]$f.ShowDialog()'
        $away = $false; $clock.Restart()
        while ($clock.ElapsedMilliseconds -lt 8000) { [Windows.Forms.Application]::DoEvents(); $all = Drain $p; if ($all.Count) { break }; $front = [Native.F]::GetForegroundWindow(); if ($front -ne $h -and $front -ne $caller.Handle) { $away = $true } elseif ($away -and $other.HasExited) { break }; Start-Sleep -Milliseconds 20 }
        if ($away) { Check 'Another program comes to the front, and goes away: the picker stays open' ($all.Count -eq 0 -and [Win]::Find('Outside') -ne [IntPtr]::Zero) "$($all | ConvertTo-Json -Compress)" }
        else { "SKIP  [$bits] Another program: it did not come to the front" }
    }
    $p.Dispose(); $caller.Dispose()
}

'pictures' {
    # Colors from a picture, in the picker and in the catcher
    $env:WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS = "--remote-debugging-port=$Port"
    $assembly = [Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll")
    $p = New-Picker; $p.Open('{"color":"#112233","title":"Pictures","language":"en","x":300,"y":200}'); [void](Wait-Message $p 'ready')
    $page = Connect-Page
    # The test pictures are drawn in the page. button: text and a symbol on a button on a panel
    [void](Js $page @'
window.make = (w, h, f) => { const c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d', { willReadFrequently: true }); f(g, w, h); return c; };
window.fill = (g, c, ...r) => { g.fillStyle = c; g.fillRect(...r); };
window.drawn = (bg, fg, icon, panel, k = 1) => make(220 * k, 70 * k, (g, w, h) => { fill(g, panel, 0, 0, w, h); g.fillStyle = bg; g.beginPath(); g.roundRect(6 * k, 5 * k, 208 * k, 60 * k, 8 * k); g.fill();
  g.fillStyle = icon; g.beginPath(); g.arc(36 * k, 35 * k, 12 * k, 0, 7); g.fill(); g.fillStyle = fg; g.font = 16 * k + 'px "Segoe UI"'; g.fillText('Start measuring', 62 * k, 41 * k); });
window.found = c => mainColors(c.getContext('2d').getImageData(0, 0, c.width, c.height)).map(x => x.hex).join();
window.pasteFile = (c, extra) => new Promise(r => c.toBlob(b => { const d = new DataTransfer(); d.items.add(new File([b], 'p.png', { type: 'image/png' })); if (extra) d.setData('text', extra); dispatchEvent(new ClipboardEvent('paste', { clipboardData: d, cancelable: true })); setTimeout(r, 400); }));
1
'@)
    $r = Js $page "found(make(100, 100, (g, w, h) => { fill(g, '#0F6CBD', 0, 0, w, h); fill(g, '#FFFFFF', 0, 0, 50, 50); fill(g, '#242424', 0, 0, 20, 20); }))"
    Check 'Plain areas give exactly their colors, largest first' ($r -eq '#0F6CBD,#FFFFFF,#242424') $r
    foreach ($b in @('#0F6CBD', '#FFFFFF', '#FFD23F', '#F0F0F0'), @('#1A7F37', '#FFFFFF', '#FFFFFF', '#2B2B2B'), @('#E3E7EC', '#242424', '#C42B1C', '#FFFFFF')) {
        foreach ($k in 1, 2) {
            $r = Js $page "found(drawn('$($b[0])', '$($b[1])', '$($b[2])', '$($b[3])', $k))"
            $want = $b | Select-Object -Unique
            Check "A button with smoothed text gives its own colors and nothing else ($($b -join ' '), size $k)" (($r -split ',')[0] -eq $b[0] -and -not (Compare-Object $want ($r -split ','))) $r
        }
    }
    $r = Js $page "found(make(200, 100, (g, w, h) => { const l = g.createLinearGradient(0, 0, 0, h); l.addColorStop(0, '#2E86D8'); l.addColorStop(1, '#1F6FBC'); fill(g, l, 0, 0, w, h); fill(g, '#FFFFFF', 80, 40, 40, 20); }))"
    Check 'A light gradient counts as one or two colors' (($r -split ',').Count -in 2, 3 -and $r -match '#FFFFFF') $r
    $r = Js $page "found(make(300, 200, (g, w, h) => { const l = g.createLinearGradient(0, 0, w, 0); ['red', 'yellow', 'lime', 'cyan', 'blue', 'magenta', 'red'].forEach((c, i) => l.addColorStop(i / 6, c)); fill(g, l, 0, 0, w, h); }))"
    Check 'A rainbow gives its main hues' (($r -split ',').Count -in 6, 7, 8) $r
    $r = Js $page "found(make(240, 40, (g, w, h) => ['#000000', '#FFFFFF', '#FF0000', '#00FF00', '#0000FF', '#FFFF00', '#FF00FF', '#00FFFF', '#808080', '#804000', '#004080'].forEach((c, i) => fill(g, c, i * 20, 0, 240, h - i))))"
    Check 'At most 8 colors' (($r -split ',').Count -eq 8) $r
    $r = Js $page "found(make(60, 60, (g, w, h) => { fill(g, '#C42B1C', 20, 20, 10, 10); })) + '|' + found(make(60, 60, () => { })) + '|' + found(make(1, 1, g => fill(g, '#010203', 0, 0, 1, 1)))"
    Check 'Transparent parts are not counted; nothing, and one pixel' ($r -eq '#C42B1C||#010203') $r
    $r = Js $page "(() => { const c = make(3840, 2160, (g, w, h) => { fill(g, '#F3F3F3', 0, 0, w, h); fill(g, '#0F6CBD', 300, 300, 900, 500); fill(g, '#242424', 0, 0, w, 60); }), t = performance.now(), r = found(c); return r + '|' + Math.round(performance.now() - t); })()"
    Check 'A 4K screen, within 2 s' ($r -match '^#F3F3F3,#0F6CBD,#242424\|(\d+)$' -and [int]$Matches[1] -lt 2000) "$r ms"
    $r = Js $page "JSON.stringify([suggest(['Icon', 'Background', 'Text'], [{hex:'#0F6CBD',share:.8},{hex:'#FFFFFF',share:.1},{hex:'#1068B0',share:.05}]), suggest(['A','B','C'], [{hex:'#0F6CBD',share:.8},{hex:'#FFFFFF',share:.1}]), suggest(['A','B'], [{hex:'#0F6CBD',share:1}])])"
    Check 'Suggested names: background largest, then by difference; too few colors are used again' ($r -eq '[["#FFFFFF","#0F6CBD","#1068B0"],["#0F6CBD","#FFFFFF","#FFFFFF"],["#0F6CBD","#0F6CBD"]]') $r

    # In the picker
    $r = Js $page "(async () => { await pasteFile(drawn('#0F6CBD', '#FFFFFF', '#FFD23F', '#F0F0F0')); return hex + '|' + document.querySelector('.source span').textContent + '|' + clipboard.join(); })()"
    Check 'The picker: a pasted picture gives swatches and keeps the color' ($r -eq '#112233|From picture|#0F6CBD,#F0F0F0,#FFD23F,#FFFFFF' -or $r -eq '#112233|From picture|#0F6CBD,#F0F0F0,#FFFFFF,#FFD23F') $r
    $r = Js $page "(async () => { await pasteFile(drawn('#0F6CBD', '#FFFFFF', '#FFD23F', '#F0F0F0'), '#010203 #040506'); return document.querySelector('.source span').textContent + '|' + clipboard.join(); })()"
    Check 'The picker: color codes in the text go before the picture (Excel gives both)' ($r -eq 'Clipboard|#010203,#040506') $r
    Shot $page 'picker-capture'

    # The capture button, with something else than Windows' screen clip
    $capture = $assembly.GetType('ColorPicker.ScreenCapture').GetField('command', [Reflection.BindingFlags]'NonPublic,Static')
    $stand = "$alone\nothing.cmd"; Set-Content $stand '@exit' -Encoding ascii; $capture.SetValue($null, $stand)
    function Wait-Until($ms, $test) { $clock = [Diagnostics.Stopwatch]::StartNew(); while ($clock.ElapsedMilliseconds -lt $ms) { [void]$p.Poll(); if (& $test) { return $true }; Start-Sleep -Milliseconds 50 }; $false }
    $mutex = New-Object Threading.Mutex $false, 'ColorPickerHostTestClipboard'
    try { [void]$mutex.WaitOne(20000) } catch [Threading.AbandonedMutexException] { }
    try {
        $locked = $false; $was = $null; try { $was = [Windows.Forms.Clipboard]::GetDataObject() } catch { if (Get-Process LogonUI -ErrorAction SilentlyContinue) { $locked = $true } else { throw } }
        if ($locked) { "SKIP  [$bits] Capture: the clipboard cannot be used while the screen is locked" }
        elseif ($was -and $was.GetFormats().Count -and -not [Windows.Forms.Clipboard]::ContainsText()) { "SKIP  [$bits] Capture: the clipboard holds something that is not text and is left alone" }
        else {
            $wasText = [Windows.Forms.Clipboard]::GetText()
            [void](Js $page '$("capture").focus(); $("capture").click()')
            $hid = Wait-Until 1000 { [Win]::Find('Pictures') -eq [IntPtr]::Zero }; [void](Wait-Until 700 { $false })
            $bitmap = New-Object Drawing.Bitmap 80, 40; $g = [Drawing.Graphics]::FromImage($bitmap); $g.Clear([Drawing.Color]::FromArgb(26, 127, 55)); $g.FillRectangle([Drawing.Brushes]::White, 0, 0, 20, 40); $g.Dispose()
            [Windows.Forms.Clipboard]::SetDataObject($bitmap, $true, 20, 100)
            $back = Wait-Until 3000 { [Win]::Find('Pictures') -ne [IntPtr]::Zero }; [void](Wait-Until 500 { $false })
            $r = Js $page 'clipboard.join() + "|" + $("note").hidden + "|" + (document.activeElement === document.body)'
            Check 'Capture: the picker hides, comes back, shows the colors of the new picture, and Enter means Use again' ($hid -and $back -and $r -eq '#1A7F37,#FFFFFF|true|true') "hidden $hid, back $back, $r"
            if ($wasText) { [Windows.Forms.Clipboard]::SetDataObject($wasText, $true, 20, 100) } else { [Windows.Forms.Clipboard]::Clear() }
        }
    } finally { $mutex.ReleaseMutex() }
    $capture.SetValue($null, 'no-such-protocol-here:'); [void](Js $page '$("capture").click()')
    $back = (Wait-Until 1000 { [Win]::Find('Pictures') -eq [IntPtr]::Zero }) -and (Wait-Until 12000 { [Win]::Find('Pictures') -ne [IntPtr]::Zero }); [void](Wait-Until 300 { $false }); $r = Js $page '$("note").textContent'
    Check 'Capture that cannot start: the picker comes back with a message' ($back -and $r -like 'The screen could not be captured: *') $r
    $capture.SetValue($null, $stand); [void](Js $page '$("capture").click()'); [void](Wait-Until 600 { $false }); $p.Close(); Start-Sleep -Milliseconds 500
    $p.Open('{"color":"#112233","title":"Pictures"}'); $m = Wait-Message $p 'ready'
    Check 'Close during a capture, then open again' ($m.type -eq 'ready' -and [Win]::Find('Pictures') -ne [IntPtr]::Zero) "$($m.type) $($m.text)"
    $p.Close()

    # The catcher
    $p.Open('{"mode":"catch","names":[],"language":"sv","x":300,"y":200}'); $m = Wait-Message $p 'ready'
    $r = Js $page '[$("accept").disabled, $("picker").hidden, $("names").hidden, $("chips").hidden, innerWidth].join()'
    Check 'The catcher opens empty, with its own title, and Use is off' ($m.type -eq 'ready' -and $r -eq 'true,true,true,true,420' -and [Win]::Find(('H' + [char]0xE4 + 'mta f' + [char]0xE4 + 'rger')) -ne [IntPtr]::Zero) $r
    Key $page 'Enter' 13; Start-Sleep -Milliseconds 200
    Check 'Enter does nothing without a picture' ($p.Poll() -eq '')
    [void](Js $page "pasteFile(drawn('#0F6CBD', '#FFFFFF', '#FFD23F', '#F0F0F0'))"); Start-Sleep -Milliseconds 200; Shot $page 'catcher'
    # Take one away, then add one from the picture: a point in the panel's corner is there already, one on the edge of the button is not
    [void](Js $page '[...$("chips").children].find(b => b.textContent.includes("#F0F0F0")).click(); $("image").getContext("2d"); const q = $("image").getBoundingClientRect(); pixels.data.set([1, 2, 3, 255], 4 * (3 * pixels.width + 5)); $("image").dispatchEvent(new MouseEvent("click", { clientX: q.left + 5.5 * q.width / pixels.width, clientY: q.top + 3.5 * q.height / pixels.height })); 1')
    [void](Js $page '$("accept").click()'); $m = Wait-Message $p 'accept' 2000
    Check 'Without names: the chosen colors, and the one added from the picture last' ($m.colors.Count -eq 4 -and $m.colors[0] -eq '#0F6CBD' -and $m.colors[3] -eq '#010203' -and $m.colors -notcontains '#F0F0F0') ($m | ConvertTo-Json -Compress)
    $names = @('Background', 'Icon "A"', ('F' + [char]0xE4 + 'rg \ text'))
    $p.Open((@{ mode = 'catch'; names = $names; title = 'Named'; language = 'en'; x = 300; y = 200 } | ConvertTo-Json -Compress)); [void](Wait-Message $p 'ready')
    $r = Js $page 'chips.length + "," + [...$("names").children].map(b => b.textContent).join()'
    Check 'With names: they are shown, and the old picture is gone' ($r -eq "0,$($names -join ',')") $r
    [void](Js $page "pasteFile(drawn('#0F6CBD', '#FFFFFF', '#FFD23F', '#F0F0F0'))"); $first = Js $page 'assigned.join()'
    [void](Js $page '$("names").children[1].click(); [...$("chips").children].find(b => b.textContent.includes("#FFD23F")).click(); $("names").children[2].click(); [...$("chips").children].find(b => b.textContent.includes("#FFFFFF")).click()'); Shot $page 'catcher-names'
    Key $page 'Escape' 27; $cancel = Wait-Message $p 'cancel' 2000
    Check 'Esc cancels the catcher' ($cancel.type -eq 'cancel')
    $p.Open((@{ mode = 'catch'; names = $names; title = 'Named'; language = 'en' } | ConvertTo-Json -Compress)); [void](Wait-Message $p 'ready')
    [void](Js $page "pasteFile(drawn('#0F6CBD', '#FFFFFF', '#FFD23F', '#F0F0F0'))")
    [void](Js $page '$("names").children[1].click(); [...$("chips").children].find(b => b.textContent.includes("#FFD23F")).click(); $("names").children[2].click(); [...$("chips").children].find(b => b.textContent.includes("#FFFFFF")).click(); $("accept").click()'); $m = Wait-Message $p 'accept' 2000
    Check 'With names: one color each, in order, as the user changed them' (($m.colors -join ',') -eq '#0F6CBD,#FFD23F,#FFFFFF' -and $first -in '#0F6CBD,#FFD23F,#FFFFFF', '#0F6CBD,#FFFFFF,#FFD23F') "suggested $first, returned $($m.colors -join ',')"
    $p.Open('{"color":"#445566","title":"Pictures","language":"en"}'); [void](Wait-Message $p 'ready'); $r = Js $page '[hex, $("picker").hidden, $("catcher").hidden, $("accept").disabled, innerWidth].join()'
    Check 'Then the ordinary picker again' ($r -eq '#445566,false,true,false,320') $r
    $p.Dispose()
}

'dropped' {
    [void][Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll")
    $shown, $object = & {       # as after an aborted VI
        $q = New-Picker; $q.Open('{"color":"#112233","title":"Dropped"}'); [void](Wait-Message $q 'ready')
        [Win]::Find('Dropped') -ne [IntPtr]::Zero; New-Object WeakReference $q; [GC]::KeepAlive($q)
    }
    # PowerShell sometimes holds the object a little longer, so collect until it is gone
    for ($i = 0; $i -lt 10 -and ($i -eq 0 -or $object.IsAlive); $i++) { [GC]::Collect(); [GC]::WaitForPendingFinalizers(); Start-Sleep -Milliseconds 300 }
    Check 'Dropping the object without Dispose closes the picker' ($shown -and -not $object.IsAlive -and [Win]::Find('Dropped') -eq [IntPtr]::Zero) "shown=$shown, collected=$(-not $object.IsAlive)"
}

'idle' {
    Set-Idle 1500
    $p = New-Picker; $p.Open('{"color":"#112233"}'); [void](Wait-Message $p 'ready')
    for ($i = 0; $i -lt 30; $i++) { [void]$p.Poll(); Start-Sleep -Milliseconds 100 }
    Check 'An open picker is not idle' ((My-Browsers) -gt 0) "$(My-Browsers) browser processes after 3 s open"
    $p.Dispose(); Start-Sleep -Milliseconds 700; $warm = My-Browsers; Start-Sleep 4; $cold = My-Browsers
    Check 'The browser ends when nobody has used it for a while' ($warm -gt 0 -and $cold -eq 0) "$warm processes just after, $cold later"
    $p = New-Picker; $p.Open('{"color":"#112233"}'); $m = Wait-Message $p 'ready'
    Check 'The next open starts it again' ($m.type -eq 'ready') "$($m.ms) ms"
    # Opening around the moment when the thread retires must never lose a request
    $bad = 0
    Set-Idle 40; $p.Dispose(); Start-Sleep 3        # this setting is read when the next window is created
    for ($i = 0; $i -lt 12; $i++) {
        $p = New-Picker; $p.Open('{"color":"#112233"}'); if ((Wait-Message $p 'ready').type -ne 'ready') { $bad++ }
        $p.Dispose(); Start-Sleep -Milliseconds (30 + 3 * $i)
    }
    Check 'No request is lost when the thread is about to end' ($bad -eq 0) "$bad of 12 lost"
}

'domain' {
    # LabVIEW unloads the application domain when a project is closed
    $helper = "$alone\DomainHelper.dll"
    Add-Type -OutputAssembly $helper -TypeDefinition 'using System; using System.Reflection; public static class Local { public static void Open(object r, string dll) { ((Remote)r).Open(dll); } public static string Poll(object r) { return ((Remote)r).Poll(); } } public class Remote : MarshalByRefObject { object p; Type t; public void Open(string dll) { t = Assembly.LoadFrom(dll).GetType("ColorPicker.ColorPickerHost"); p = Activator.CreateInstance(t); t.GetMethod("Open").Invoke(p, new object[] { "{\"color\":\"#112233\"}" }); } public string Poll() { return (string)t.GetMethod("Poll").Invoke(p, null); } }'
    [void][Reflection.Assembly]::LoadFrom($helper)
    [AppDomain]::CurrentDomain.add_AssemblyResolve({ param($s, $e) [AppDomain]::CurrentDomain.GetAssemblies() | Where-Object { $_.FullName -eq $e.Name } | Select-Object -First 1 })
    foreach ($round in 1, 2) {
        $domain = [AppDomain]::CreateDomain("round $round")
        $remote = $domain.CreateInstanceFromAndUnwrap($helper, 'Remote')
        [Local]::Open($remote, "$alone\ColorPickerHost.dll")
        $m = $null; for ($i = 0; $i -lt 1000 -and -not $m; $i++) { $m = [Local]::Poll($remote); Start-Sleep -Milliseconds 10 }
        $m = "$m" | ConvertFrom-Json
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $failure = try { [AppDomain]::Unload($domain); '' } catch { "$_" }
        $ms = $clock.ElapsedMilliseconds; Start-Sleep 2
        Check "Unloading the application domain with the picker open, round $round" ($m.type -eq 'ready' -and -not $failure -and (My-Browsers) -eq 0) "$ms ms, $(My-Browsers) browser processes left $failure"
    }
}

{ $_ -in 'cold', 'preload' } {
    # A new process each time: the first open, without and with Preload
    [void][Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll")
    Set-Idle 1500
    $p = New-Picker; $clock = [Diagnostics.Stopwatch]::StartNew()
    if ($Scenario -eq 'preload') {
        $q = New-Picker; $q.Preload(); $q.Preload(); $callMs = $clock.ElapsedMilliseconds; $q.Dispose(); $q = $null
        Check 'Preload returns at once' ($callMs -lt 100) "$callMs ms"
        Start-Sleep 5
        $forms = [Win]::AnyVisible()
        Check 'Preload shows nothing, and the browser is still there after the idle time' (-not $forms -and (My-Browsers) -gt 0) "$(My-Browsers) browser processes"
    }
    $times = foreach ($i in 1..6) {
        $clock.Restart(); $p.Open($fullJson); $m = Wait-Message $p 'ready'; if ($m.type -ne 'ready') { Check 'Open' $false $m.text }; $clock.ElapsedMilliseconds
        $p.Close(); Start-Sleep -Milliseconds 300
    }
    "INFO  [$bits] $Scenario`: first open $($times[0]) ms, then $($times[1..5] -join ', ') ms"
    if ($Scenario -eq 'preload') {
        Check 'The first open after Preload is quick' ($times[0] -lt 200) "$($times[0]) ms"
        Start-Sleep 4; Check 'Still ready after the idle time' ((My-Browsers) -gt 0)

    }
}

'preload-then-open' {
    [void][Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll")
    $p = New-Picker; $p.Preload(); Start-Sleep -Milliseconds 100; $p.Open('{"color":"#112233","title":"Early"}'); $m = Wait-Message $p 'ready'
    Check 'Open while Preload is still starting' ($m.type -eq 'ready' -and [Win]::Find('Early') -ne [IntPtr]::Zero) "$($m.ms) ms $($m.text)"
}

'exit-after-preload' {
    [void][Reflection.Assembly]::LoadFrom("$alone\ColorPickerHost.dll")
    $p = New-Picker; $p.Preload(); Start-Sleep 2
    # the process must end by itself, and the browser with it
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
    [void](Js $page 'localStorage.clear()')         # left from an earlier run
    $p.Open($fullJson); [void](Wait-Message $p 'ready')
    Shot $page 'full'
    $state = Js $page 'JSON.stringify({hex:$("hex").value,op:$("opacity").value,label:$("opacityLabel").textContent,sw:document.querySelectorAll(".source button").length,secure:isSecureContext,dropper:!!window.EyeDropper,button:$("accept").textContent,dpr:devicePixelRatio})' | ConvertFrom-Json
    Check 'Options reach the page' ($state.hex -eq '#0F6CBD' -and $state.op -eq 80 -and $state.sw -eq 2 -and $state.label -eq 'Bakgrundens opacitet') ($state | ConvertTo-Json -Compress)
    Check 'Secure context with EyeDropper' ($state.secure -and $state.dropper)

    # The opacity slider: a checkerboard that fades into the color
    $at = Js $page '(() => { const r = $("opacity").getBoundingClientRect(); return [r.left, r.top + r.height / 2, r.width, devicePixelRatio].join(); })()'
    $x0, $y0, $wide, $scale = $at -split ',' | ForEach-Object { [double]::Parse($_, [Globalization.CultureInfo]::InvariantCulture) }
    $image = New-Object Drawing.Bitmap (Join-Path $out "full-$bits.png")
    $two = { param($part) $x = [int](($x0 + 1 + [math]::Floor($wide * $part / 14) * 14 + 3.5) * $scale); foreach ($dy in -3.5, 3.5) { $image.GetPixel($x, [int](($y0 + $dy) * $scale)) } }
    $left = & $two 0.08; $right = & $two 0.95; $image.Dispose()
    $gap = { param($p) [math]::Abs($p[0].R - $p[1].R) }
    Check 'Opacity slider: checkerboard on the left, the color on the right' ((& $gap $left) -gt 35 -and (& $gap $right) -lt 12 -and [math]::Abs($right[0].G - 0x6C) -lt 15 -and [math]::Abs($right[0].B - 0xBD) -lt 15) "left $($left.Name -join '/'), right $($right.Name -join '/')"

    # Before / after: the opacity from the start against the present one
    [void](Js $page '$("opacity").value = 30; $("opacity").oninput(); new Promise(r => setTimeout(r, 100))')
    Shot $page 'compare'
    $at = Js $page '["before", "after"].map(id => { const r = $(id).getBoundingClientRect(); return [r.left, r.top, devicePixelRatio].join(); }).join()'
    $n = $at -split ',' | ForEach-Object { [double]::Parse($_, [Globalization.CultureInfo]::InvariantCulture) }
    $image = New-Object Drawing.Bitmap (Join-Path $out "compare-$bits.png")
    $spread = foreach ($k in 0, 3) {                # how much of the checkerboard shows through
        $red = foreach ($dx in 20..43) { $image.GetPixel([int](($n[$k] + $dx) * $n[2]), [int](($n[$k + 1] + 9) * $n[2])).R }
        ($red | Measure-Object -Maximum).Maximum - ($red | Measure-Object -Minimum).Minimum
    }
    $image.Dispose()
    Check 'Before / after: the checkerboard shows through by the opacity (80 and 30 %)' ([math]::Abs($spread[0] - 12) -le 3 -and [math]::Abs($spread[1] - 41) -le 3) "contrast $($spread -join ' and '), expected 12 and 41"
    [void](Js $page '$("opacity").value = 80; $("opacity").oninput(); new Promise(r => setTimeout(r, 100))')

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

    # Color math, against the browser's own oklch()
    $math = Js $page @'
(() => {
  const c = document.createElement('canvas').getContext('2d', { willReadFrequently: true }), e = document.createElement('i'); document.body.append(e);
  const pixel = f => { c.fillStyle = f; c.fillRect(0, 0, 1, 1); return [...c.getImageData(0, 0, 1, 1).data].slice(0, 3); };
  let positions = 0, outside = 0, worst = 0, back = 0, backHue = 0, hues = 0, colors = 0, lost = 0, hsvLost = 0;
  for (let L = 0; L <= 100; L += 4) for (let s = 0; s <= 100; s += 10) for (let H = 0; H <= 360; H += 6) {
    const C = s / 100 * maxChroma(L / 100, H); positions++;
    const shown = rgbToOklch(slidersToRgb(L / 100, s / 100, H)), rad = x => x * Math.PI / 180;      // what is shown, against what was asked for
    outside = Math.max(outside, Math.hypot(shown[0] - L / 100, shown[1] * Math.cos(rad(shown[2])) - C * Math.cos(rad(H)), shown[1] * Math.sin(rad(shown[2])) - C * Math.sin(rad(H))));
    if (!(H % 12)) { const a = pixel(`oklch(${L / 100} ${C} ${H})`), b = slidersToRgb(L / 100, s / 100, H).map(Math.round); worst = Math.max(worst, ...a.map((x, i) => Math.abs(x - b[i]))); }
  }
  for (let r = 0; r < 256; r += 15) for (let g = 0; g < 256; g += 15) for (let b = 0; b < 256; b += 15) {   // with pure blue
    colors++; const h = toHex([r, g, b]), mine = rgbToOklch([r, g, b]);
    setHex(h); if (toHex(slidersToRgb(...ok)) !== h) lost++; if (toHex(hsvToRgb(...hsv)) !== h) hsvLost++;
    e.style.color = `oklch(from ${h} l c h)`;
    const [l, k, d] = getComputedStyle(e).color.match(/[-\d.e]+/g).map(Number); if (isNaN(d)) continue;              // the browser gives no hue so close to white
    back = Math.max(back, Math.abs(mine[0] - l), Math.abs(mine[1] - k));
    if (k > .01) hues++;
    if (k > .01) backHue = Math.max(backHue, Math.abs((mine[2] - d + 540) % 360 - 180));
  }
  e.remove(); setHex('#0F6CBD'); draw();
  return JSON.stringify({ positions, outside, worst, colors, back, backHue, lost, hsvLost, hues });
})()
'@ | ConvertFrom-Json
    Check 'Every slider position is a color that can be shown' ($math.outside -lt 0.01) "$($math.positions) positions, largest shift $($math.outside) (0.02 is just visible)"
    Check 'Slider colors agree with the browser within 1 of 255' ($math.worst -le 1) "largest difference $($math.worst)"
    Check 'Color to OKLCH agrees with the browser' ($math.back -lt 0.001 -and $math.hues -gt 5000 -and $null -ne $math.backHue -and $math.backHue -lt 0.2) "$($math.colors) colors, largest difference $($math.back) in lightness/chroma, $($math.backHue) degrees; $($math.hues) hues"
    Check 'Color to slider position and back gives the same color' ($math.lost -eq 0) "$($math.lost) of $($math.colors) changed"
    Check 'Color to area position and back gives the same color' ($math.hsvLost -eq 0) "$($math.hsvLost) of $($math.colors) changed"

    # Sliders: hue and strength survive black, white and gray
    [void](Drain $p)
    $s3 = Js $page @'
(() => { const slide = (id, v) => { $(id).value = v; $(id).oninput(); };
  setHex('#0F6CBD'); $('modeSliders').click(); const h = $('hex').value, H = Math.round(ok[2]), S = Math.round(ok[1] * 100);
  slide('okLight', 0); const black = $('hex').value; slide('okLight', 100); const white = $('hex').value;
  slide('okChroma', 0); slide('okLight', 50); const gray = $('hex').value; slide('okChroma', S); const same = Math.round(ok[2]) === H && Math.round(ok[1] * 100) === S;
  return [h, black, white, gray, same].join(); })()
'@
    Check 'Sliders reach black, white and gray and keep the hue' ($s3 -match '^#0F6CBD,#000000,#FFFFFF,#(..)\1\1,true$') $s3
    $m = Wait-Message $p 'change' 2000
    Check 'A slider sends a change' ($m.type -eq 'change') ($m | ConvertTo-Json -Compress)
    Shot $page 'sliders'
    $h1 = [Win]::Rect([Win]::Find($full.title)); [void](Js $page '$("modeArea").click()'); Start-Sleep -Milliseconds 200; $h2 = [Win]::Rect([Win]::Find($full.title))
    Check 'The window keeps its size when the mode changes' ("$h1" -eq "$h2") "$h1 / $h2"

    # Fields
    $s4 = Js $page @'
(() => { const type = (id, v) => { $(id).focus(); $(id).value = v; $(id).oninput(); return hex + ($(id).classList.contains('bad') ? '!' : ''); };
  const a = [type('hex', '#abc'), type('hex', '12'), type('hex', '102030'), type('r', '255'), type('g', '300'), type('g', '0'), type('b', 'x')], front = document.hasFocus(); $('b').blur();
  if (!front) $('b').dispatchEvent(new FocusEvent('blur'));     // no blur event comes while the other bitness has the foreground
  return new Promise(r => setTimeout(() => r([...a, $('b').value, $('b').classList.contains('bad'), front].join()), 50)); })()
'@
    Check 'Hex and RGB fields, valid and invalid' ($s4 -like '#AABBCC,#AABBCC!,#102030,#FF2030,#FF2030!,#FF0030,#FF0030!,48,false,*') $s4

    # Scroll wheel and arrow keys
    $s5 = Js $page @'
(async () => {
  const out = [], turn = (dy, on = document.body) => { const e = new WheelEvent('wheel', { deltaY: dy, bubbles: true, cancelable: true }); on.dispatchEvent(e); return e.defaultPrevented; };
  const at = (id, value, from, to, dy) => { setHex('#0F6CBD'); draw(); $(id).focus(); $(id).value = value; $(id).setSelectionRange(from, to); turn(dy); return [$(id).value, $(id).selectionStart, $(id).selectionEnd, hex].join('/'); };
  document.activeElement.blur(); setHex('#0F6CBD'); draw();
  out.push('none ' + turn(-100) + hex);
  $('modeSliders').click(); $('okHue').focus(); const H = ok[2]; turn(-100); out.push('hue ' + Math.round(ok[2] - H)); turn(-40); turn(-40); const small = ok[2]; turn(-40); out.push('touchpad ' + Math.round(ok[2] - small));
  $('opacity').focus(); $('opacity').value = 80; turn(200); out.push('opacity ' + $('opacity').value); $('opacity').value = 80; $('modeArea').click();
  out.push('units ' + at('r', '15', 2, 2, -100), 'tens ' + at('r', '15', 1, 1, -100), 'start ' + at('r', '15', 0, 0, -100), 'selected ' + at('r', '115', 0, 2, -100), 'all ' + at('r', '115', 0, 3, 100));
  out.push('grows ' + at('r', '99', 2, 2, -100), 'shrinks ' + at('r', '10', 1, 1, 100), 'top ' + at('r', '250', 2, 2, -100), 'bottom ' + at('r', '5', 1, 1, 1000));
  out.push('hex1 ' + at('hex', '#0F6CBD', 3, 3, -100), 'hex16 ' + at('hex', '#0F6CBD', 4, 4, -100), 'hexstart ' + at('hex', '#0F6CBD', 0, 0, -100), 'hexall ' + at('hex', '#0F6CBD', 0, 7, -100), 'hexstop ' + at('hex', '#0FFFBD', 5, 5, -100));
  out.push('nohash ' + at('hex', '0F6CBD', 1, 1, -100), 'short ' + at('hex', '#abc', 2, 2, -100), 'bad ' + at('hex', '#12', 2, 2, -100));
  $('b').focus(); $('b').value = '9'; $('b').setSelectionRange(1, 1); $('b').dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowUp', bubbles: true, cancelable: true })); out.push('key ' + $('b').value);
  document.activeElement.blur(); await new Promise(r => setTimeout(r, 50));
  return out.join('; '); })()
'@
    $wanted = 'none false#0F6CBD; hue 1; touchpad 1; opacity 78; units 16/2/2/#106CBD; tens 25/1/1/#196CBD; start 25/0/0/#196CBD; selected 125/0/2/#7D6CBD; all 114/0/3/#726CBD; ' +
        'grows 100/3/3/#646CBD; shrinks 0/1/1/#006CBD; top 255/2/2/#FF6CBD; bottom 0/1/1/#006CBD; hex1 #106CBD/3/3/#106CBD; hex16 #0F7CBD/4/4/#0F7CBD; hexstart #1F6CBD/0/0/#1F6CBD; ' +
        'hexall #0F6CBE/0/7/#0F6CBE; hexstop #0FFFBD/5/5/#0FFFBD; nohash #1F6CBD/2/2/#1F6CBD; short #BBBBCC/3/3/#BBBBCC; bad #12/2/2/#0F6CBD; key 10'
    $got = $s5 -split '; '; $want = $wanted -split '; '
    $differ = 0..($want.Count - 1) | Where-Object { $got[$_] -cne $want[$_] } | ForEach-Object { "$($got[$_]), expected $($want[$_])" }
    Check 'Scroll wheel and arrow keys step the control with the focus, by the digit at the cursor' (-not $differ -and $got.Count -eq $want.Count) $(if ($differ) { $differ -join ' | ' } else { "$($want.Count) cases" })

    # Hex field and keys
    [void](Js $page 'setHex("#0F6CBD"); draw()')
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

    $p.Open('{"color":"#ABCDEF","title":"Bara","language":"en"}'); [void](Wait-Message $p 'ready')
    $s2 = Js $page '[hex, $("opacityPart").hidden, $("after").style.background.includes("rgba"), document.querySelectorAll(".source").length, document.querySelector(".source button").title, $("accept").textContent].join()'
    Check 'Only color: no opacity, only recent colors, in English' ($s2 -eq '#ABCDEF,true,false,1,#1A7F37,Use') $s2
    Shot $page 'color-only'
    $many = @{ color = '#808080'; title = 'Many'; swatches = @(0..59 | ForEach-Object { '#{0:X2}80{1:X2}' -f ($_ * 4), (255 - $_ * 4) }) + 'red', '#80', '#8080FF' } | ConvertTo-Json -Compress
    $p.Open($many); [void](Wait-Message $p 'ready')
    $s2 = Js $page 'document.querySelector(".source button").parentNode.children.length + "," + (document.body.scrollWidth <= innerWidth) + "," + (Math.abs(document.body.getBoundingClientRect().height - innerHeight) <= 1)'
    Check 'Many swatches: invalid ones and repeats are left out, the window fits' ($s2 -match '^6[01],true,true$') $s2
    Shot $page 'many'
    foreach ($language in $null, '') { $p.Open((@{ color = '#808080'; language = $language } | ConvertTo-Json -Compress)); [void](Wait-Message $p 'ready') }
    $titles = @{ sv = 'Välj färg'; de = 'Farbe wählen'; fr = 'Choisir une couleur' }
    $wanted = $titles[[Globalization.CultureInfo]::InstalledUICulture.TwoLetterISOLanguageName]; if (-not $wanted) { $wanted = 'Select color' }
    Check 'Without language and title: the language of Windows' ([Win]::Find($wanted) -ne [IntPtr]::Zero) $wanted
    # Every language: all texts are there, and none is cut off, wrapped in a button or wider than the window
    $keys = Js $page 'Object.values(TEXTS).every(t => Object.keys(t).join() === Object.keys(TEXTS.en).join() && Object.values(t).every(x => x)) + " " + Object.keys(TEXTS)'
    Check 'All languages have all texts' ($keys -eq 'true en,sv,de,fr') $keys
    $fits = '(() => { const wide = [...document.querySelectorAll("button, .dim, .source > span, label.top > span")].filter(e => e.offsetParent && (e.scrollWidth > e.clientWidth + 1 && getComputedStyle(e).display !== "inline" || e.matches("button[data-text], .row > .dim, .source > span") && e.offsetHeight > 34)).map(e => e.textContent); return document.documentElement.lang + " " + (document.body.scrollWidth <= innerWidth) + " " + wide.join("|"); })()'
    foreach ($language in 'en', 'sv', 'de', 'fr') {
        $p.Open((@{ color = '#0F6CBD'; language = $language; swatches = @('#FFFFFF', '#242424'); opacity = @{ value = 60 } } | ConvertTo-Json -Compress)); [void](Wait-Message $p 'ready')
        $title = $(if ($titles[$language]) { $titles[$language] } else { 'Select color' })
        [void](Js $page '$("modeSliders").click()'); $r = Js $page $fits; Shot $page "language-$language"; [void](Js $page '$("modeArea").click()')
        Check "Language $($language): the title, and the texts fit" ([Win]::Find($title) -ne [IntPtr]::Zero -and $r -eq "$language true ") $r
        $p.Open((@{ mode = 'catch'; names = @('A', 'B'); language = $language } | ConvertTo-Json -Compress)); [void](Wait-Message $p 'ready')
        $r = Js $page $fits; Shot $page "language-catch-$language"
        Check "Language $($language): the catcher's texts fit" ($r -eq "$language true ") $r
    }
    $p.Open('{"color":"#ABCDEF","title":"Bara"}'); [void](Wait-Message $p 'ready')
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

    # Two callers: the newest gets the picker
    $q = New-Picker; $q.Open('{"color":"#010203","title":"Second"}'); $m = Wait-Message $q 'ready'; $first = Drain $p
    Check 'A second caller takes over, the first is told' ($m.type -eq 'ready' -and $first[-1].type -eq 'cancel' -and $first[-1].reason -eq 'replaced') "ready in $($m.ms) ms; first: $($first[-1].reason)"
    $p.Close(); $p.Dispose(); Start-Sleep -Milliseconds 100
    Check 'The first caller cannot close the second caller''s picker' ([Win]::Find('Second') -ne [IntPtr]::Zero)
    $q.Dispose(); Start-Sleep -Milliseconds 200
    Check 'Dispose hides the picker' ([Win]::Find('Second') -eq [IntPtr]::Zero)
    $q = New-Picker; $q.Open('{"color":"#010203","title":"Gone"}'); $q.Close(); Start-Sleep -Milliseconds 500
    Check 'Close before the picker is shown: it never appears' ([Win]::Find('Gone') -eq [IntPtr]::Zero -and $q.Poll() -eq ''); $q.Dispose()
    $p = New-Picker; $p.Open('{"color":"#ABCDEF","title":"Again"}'); [void](Wait-Message $p 'ready')

    # Navigation and new windows
    $url = Js $page "location.href='https://example.com/';window.open('https://example.com/');new Promise(r=>setTimeout(()=>r(location.href),700))"
    Check 'Navigation elsewhere is blocked' ($url -eq 'https://picker.example/picker.html') $url

    # Paste, with a made-up event and with the real clipboard
    $paste = 'const paste = t => { const d = new DataTransfer(); d.setData("text", t); const e = new ClipboardEvent("paste", { clipboardData: d, cancelable: true }); dispatchEvent(e); return e.defaultPrevented; };'
    $s5 = Js $page "(() => { $paste const a = [paste(' #1a2b3c;'), hex, paste('color: rgb(1, 2, 300)'), hex, paste('hello #12 #12345678'), hex]; paste('a{color:#fff;background:rgba(10 20 30 / 50%)} #FFFFFF #0a0'); return [...a, clipboard.join('/')].join(); })()"
    Check 'Pasted text: one color is used, several become swatches' ($s5 -eq 'true,#1A2B3C,true,#0102FF,false,#0102FF,#FFFFFF/#0A141E/#00AA00') $s5
    Start-Sleep -Milliseconds 200
    $fits = Js $page 'Math.abs(document.body.getBoundingClientRect().height - innerHeight) <= 1'
    Check 'The window grows with a new row' $fits
    Shot $page 'paste'
    $clipboard = New-Object Threading.Mutex $false, 'ColorPickerHostTestClipboard'
    try { [void]$clipboard.WaitOne(20000) } catch [Threading.AbandonedMutexException] { }
    try {
        $was = [Windows.Forms.Clipboard]::GetDataObject()
        if ($was -and $was.GetFormats().Count -and -not [Windows.Forms.Clipboard]::ContainsText()) { "SKIP  [$bits] Paste from the real clipboard  it holds something that is not text and is left alone" }
        else {
            $wasText = [Windows.Forms.Clipboard]::GetText()
            [Windows.Forms.Clipboard]::SetDataObject('#5A6B7C', $true, 20, 100)
            [void]$page.Call('Input.dispatchKeyEvent', '{"type":"keyDown","key":"v","code":"KeyV","windowsVirtualKeyCode":86,"modifiers":2,"commands":["paste"]}')
            Start-Sleep -Milliseconds 600
            $text = Js $page 'hex'
            if ($wasText) { [Windows.Forms.Clipboard]::SetDataObject($wasText, $true, 20, 100) } else { [Windows.Forms.Clipboard]::Clear() }
            Check 'Paste from the real clipboard' ($text -eq '#5A6B7C') $text
        }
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

    # As LabVIEW does it: a new object for every call
    $before = My-Browsers; $times = @(); $errors = 0; $me = Get-Process -Id $PID; $me.Refresh(); $threads = $me.Threads.Count; $handles = $me.HandleCount
    for ($i = 0; $i -lt 100; $i++) {
        $q = New-Picker; $clock = [Diagnostics.Stopwatch]::StartNew(); $q.Open($fullJson); $m = Wait-Message $q 'ready'; $times += $clock.ElapsedMilliseconds
        if ($m.type -ne 'ready') { $errors++; $m.text }
        $q.Dispose()
    }
    $me.Refresh()
    Check 'New object 100 times' ($errors -eq 0 -and (My-Browsers) -le $before) "median $(($times | Sort-Object)[50]) ms, max $(($times | Measure-Object -Maximum).Maximum) ms; browser processes $before -> $(My-Browsers); threads $threads -> $($me.Threads.Count); handles $handles -> $($me.HandleCount)"
    Check 'Opens within 100 ms' (($times | Sort-Object)[95] -lt 100) "95 % within $(($times | Sort-Object)[95]) ms"
    $ids = @(Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" | Where-Object { $_.CommandLine -match 'ColorPickerHost' -and $_.CommandLine -match "powershell-$bits" }).ProcessId
    $private = (Get-Process -Id $ids | Measure-Object PrivateMemorySize64 -Sum).Sum / 1MB
    "INFO  [$bits] the waiting browser uses $([int]$private) MB of private memory in $($ids.Count) processes"
}
}
} catch { $script:failed++; "FAIL  [$bits] $Scenario stopped: $_ $($_.ScriptStackTrace)" }
[Console]::Out.Flush()
exit $script:failed
