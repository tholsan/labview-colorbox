# Prototype: the color picker without a DLL of our own

**Parked 2026-12-28.** It works, but the picker in `..\source` is quicker and stays that way. This folder is kept for anyone
who wants to take the idea further. It is not maintained and nothing in `..\source` uses it.

## Why it was tried

Some users do not want an unknown DLL in their project ("what is it for, and what does it do?"), and an unsigned DLL may be
blocked. LabVIEW can call .NET, so can it run WebView2 directly? Yes, but Microsoft's own WebView2 files must then come with
it. Windows includes the WebView2 *Runtime*, not `Microsoft.Web.WebView2.Core.dll`, `...WinForms.dll` or `WebView2Loader.dll`.
Those are signed by Microsoft.

## Try it

Made and tested in LabVIEW 2026 64-bit. The VIs are saved in that version, not for 2020.

1. In a fresh clone, run `powershell -ExecutionPolicy Bypass -File get-webview2.ps1`. It downloads Microsoft's files to `WebView2\`.
2. Open `No DLL Demo.lvproj`, run `No DLL Demo.vi` and click a color box.
3. **Save other work first, and stop the demo before you close the project.** See the LabVIEW crash below.

`No DLL Demo.lvproj` also has a build specification for an exe. It goes to `builds\`, which is not in git.
The demo uses some VIs from `..\source\Color Picker`, but not its DLL.

## How it works

- `Pick Color No DLL.vi` has the same connector pane as `Pick Color.vi`. It runs in the **user interface** execution system,
  because WebView2 needs an STA thread and that is the only one LabVIEW has. The others are MTA and WebView2 fails there
  with `RPC_E_CHANGED_MODE`.
- It makes a WinForms `Form` with a `WebView2` control: a window of its own, not a .NET container on a panel.
  `SetThreadDpiAwarenessContext(-4)` around the creation makes the window per-monitor DPI-aware, though LabVIEW's windows are not.
- No callbacks. `picker.html` writes its state as JSON to `document.title`, and LabVIEW reads `CoreWebView2.DocumentTitle`
  every 20 ms. Options go in with `PostWebMessageAsJson`. Apart from that `host` object the page is a copy of
  `..\source\dotnet\src\picker.html` from the same day.
- `Picker Window Spike.vi` is the first, smallest version: only the window.

## Compared with the DLL

Measured 2026-12-28 in LabVIEW 2026 64-bit, one monitor at 100 % scaling, with simulated clicks on a locked computer.

| | Without our DLL | With the DLL |
|---|---|---|
| Click to visible window | About 250 ms; the first time 370-600 ms | 15-24 ms when preloaded |
| Picker's delay while LabVIEW's UI thread is busy for 200 ms | Median 189 ms, at most 201 ms | Median 0.08 ms, at most 4.5 ms |
| Memory between openings | None, the browser ends | 150-250 MB while the browser is kept warm |
| Files to ship | Three from Microsoft (one bitness) and the page | One, unsigned |
| VI aborted while open | Cleaned up within 3 s | Cleaned up |
| Built exe | Works, also from a read-only folder | Works, also from a read-only folder |

The user then tried it by hand: it works, but does not respond as quickly.

**The main problem is the shared thread.** The picker's window lives on LabVIEW's UI thread, so everything that occupies that
thread (a modal dialog, a slow property node, another UI-thread VI) freezes the picker. The DLL has a thread of its own.

## Known problems

- **Eyedropper:** a click with it ended the browser process (error 1172) in the test on the locked computer. No result
  from a normal, unlocked computer has been written down.
- **LabVIEW crash:** closing the project while the demo runs, and then closing its panel or opening the project again, crashed
  LabVIEW. This is not specific to the prototype: the example in `..\source` and NI's own `Task Monitor Using .NET Objects.vi` crash
  LabVIEW 2026 in the same way. In the tests a helper VI had started the VIs; a run started by hand was not tested.
- If the WebView2 Runtime is missing, the error comes only after a 20 s timeout.
- The picker is on top of other programs' windows too.
- 64-bit only so far. The block diagrams are very wide.
- Not tested: scaling above 100 %, 32-bit LabVIEW, LabVIEW 2020, a computer without the WebView2 Runtime.

## Ideas for the UI thread

Only the compilation in the first idea has been tried.

1. **Compile the DLL's C# source on the user's computer, at run time.** Readable source is shipped instead of a DLL, and the
   picker keeps its own thread and its speed. .NET Framework includes a C# compiler, and it compiled `..\source\dotnet\src\*.cs`
   without errors in about 0.2 s (`%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe`). To find out: how LabVIEW calls a class
   that does not exist until run time (probably through reflection), how the page and Microsoft's files are found without being
   embedded, and whether security software accepts a program that compiles code. The result is still an unsigned DLL,
   but made locally.
2. **Run the picker in a process of its own**, for example a PowerShell script (`-STA`) or a small exe built in LabVIEW, and talk to it
   over a pipe or TCP. It is then unaffected by LabVIEW's UI thread. It starts slowly, so it needs preloading, and scripts may
   be blocked by policy.
3. **Keep the window hidden between openings.** This should shorten the opening, but does not help with the blocking.

## If you generate the VIs again

They were made with LabVIEW MCP 4.2.0. It writes the links to the WebView2 assemblies without a path, and LabVIEW then cannot
find them. Run `tools\link-webview2.ps1` on each newly generated VI that uses WebView2. It could not make static .NET members or
.NET refnums on panels, which has shaped the diagrams.
