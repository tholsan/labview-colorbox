# Color Picker library

A color picker for LabVIEW that replaces the popup of an ordinary color box. The page is HTML in Microsoft's WebView2,
owned by a small .NET DLL. LabVIEW calls one VI.

## Try it

1. If `Color Picker\ColorPickerHost.dll` is missing, close LabVIEW and run
   `powershell -ExecutionPolicy Bypass -File dotnet\build.ps1`. It needs Visual Studio Build Tools and, the first time, internet.
2. Open `Color Picker Dev.lvproj` and run `Examples\Color Picker Example.vi`. Click a color box.

## Use it in a project

Add `Color Picker\Color Picker.lvlib` to the project. The DLLs and the `runtimes` folder must stay in the same folder as the library.
When you build an exe, LabVIEW puts the DLLs in its `data` folder by itself.

`Pick Color.vi` opens the picker and returns when the user is done, like LabVIEW's own dialogs:

| Terminal | |
|---|---|
| Color in, Color out | U32, 0x00RRGGBB. `Color out` is `Color in` unless the user accepted |
| Opacity in, Opacity out | 0-100. Only used when the options have an `Opacity Label` |
| Accepted | TRUE when the user pressed Use or Enter |
| Options | `Color Picker Options.ctl`: title, the caller's own colors with a heading, opacity label, language, position. All may be left empty |
| Live Color Event | Optional. Fires while the user drags, and once more with the returned values, so a preview also goes back after Cancel |

- **Replace a color box's popup:** handle `Mouse Down?` for the box, set `Discard?` to TRUE and call `Pick Color.vi`. The example does this.
- **Quick first opening:** call `Preload Color Picker.vi` once when the program starts. It returns at once and starts the browser in the
  background. Without it, the first opening takes up to a second. The browser then stays ready until the program ends.
- **Position:** `Position Below Control.vi` gives the X and Y just below a control, in any pane, tab page or cluster. Without `Use Position` the picker opens at the mouse pointer.
- **Live preview needs a loop of its own.** The loop that calls `Pick Color.vi` waits in it and cannot handle the event. Create the event with
  `Create Live Color Event.vi` and destroy it yourself.
- **One picker at a time.** A call from parallel code takes over the picker; the first call returns as cancelled.
- **Errors:** code 5001 with the picker's own text, for example when the WebView2 Runtime is not installed.
- **Your panel is locked while the picker is open**, as with LabVIEW's own dialogs. Clicks on it are handled when the picker has closed.
- **Stop your VI before you close its project.** LabVIEW 2026 crashes if a project is closed while a VI that has used .NET is running and the VI's
  panel is closed afterwards. NI's own example `Task Monitor Using .NET Objects.vi` does the same, so the picker cannot prevent it.
- **Paused code:** if nothing asks the picker for 5 s (a breakpoint, for example), it closes and the call returns as cancelled.

## What the user can do in the picker

Pick in an area or with sliders for hue, color strength and lightness; type Hex or RGB; use the eyedropper anywhere on the screen; take one of
the caller's own or the recent colors; paste a color code, or a text with several (such as CSS), with Ctrl+V. The sliders use OKLCH, and color
strength is a percentage of what the screen can show, so every position is a real color. Swedish or English, by default as Windows.

## Files

| | |
|---|---|
| `Color Picker\` | The library, all that a project needs |
| `Examples\Color Picker Example.vi` | Three color boxes, opacity and live preview |
| `Tests\` | Caraya tests, see below |
| `Color Picker Dev.lvproj` | Project for working on the library. Save version 2020 |
| `spec.md` | What each VI must do. The tests take their expected values from here |
| `dotnet\src\` | `ColorPickerHost.cs` (what LabVIEW calls), `PickerWindow.cs`, `PickerOptions.cs`, `Files.cs`, `picker.html` |
| `dotnet\test\` | Tests of the DLL without LabVIEW, and scripts that press the picker's buttons |

How it fits together: `Pick Color.vi` turns the options into JSON (`Picker Options To JSON.vi`), loads the DLL (`Load Color Picker DLL.vi`),
creates a `ColorPickerHost`, calls `Open`, asks `Poll` every 20 ms and reads the answers (`Parse Picker Message.vi`), and always calls `Dispose`.
The DLL owns the window on a thread of its own. The browser stays warm for 5 minutes after the last picker, or until the program ends if it called
`Preload Color Picker.vi`, so the next one opens at once. It uses about 150-250 MB of memory meanwhile. It also ends when the program that called the picker stops, because LabVIEW then unloads the DLL.
The browser's data, with the recent colors, is in `%LOCALAPPDATA%\ColorPickerHost`.

## The DLLs

| | |
|---|---|
| `ColorPickerHost.dll` | Ours, not signed. It owns the picker's window on a thread of its own, so that LabVIEW does not block the picker and the picker does not block LabVIEW. The source is in `dotnet\src\` |
| `Microsoft.Web.WebView2.Core.dll`, `Microsoft.Web.WebView2.WinForms.dll` | Microsoft's, unchanged and signed. They connect .NET to the Edge browser in Windows |
| `runtimes\win-x64\native\WebView2Loader.dll`, `runtimes\win-x86\native\WebView2Loader.dll` | Microsoft's, unchanged and signed. One for 64-bit and one for 32-bit LabVIEW |

Why it is done this way:

- **Microsoft's files lie beside our DLL**, in Microsoft's own layout. Until version 0.3.2 they were packed inside it, loaded from memory
  and partly unpacked in the user's profile. Then nobody could see what was in the DLL, and security software may object to it.
- **The DLL is not compiled on the user's computer.** That would replace a DLL by source code, but the result is still an unsigned DLL, and
  delivering source and compiling it with `csc.exe` is a known malware technique (MITRE ATT&CK T1027.004).
- **LabVIEW's application builder only takes the files that a VI links to.** `Load Color Picker DLL.vi` therefore calls one of
  `Link WebView2 Loader x64.vi` and `Link WebView2 Loader x86.vi`, in a case that never runs. They hold the links to Microsoft's files.
- **LabVIEW's editor runs our DLL from a copy in .NET's cache.** `Assembly.Location` is then in the cache, so the DLL uses `CodeBase` to find Microsoft's files.
- **A built exe loads our DLL from memory**, so the DLL does not know its own folder. It then looks where `WebView2Loader.dll` was loaded from,
  and in the program's `data` folder.

## Tests

- **LabVIEW:** run `Tests\Run Color Picker Tests.vi`. It should report 37 tests and 0 failures. A failed test shows the expected and the actual value.
- **Many calls:** start `powershell -File dotnet\test\Answer-Pickers.ps1`, then run `Tests\Pick Color Soak.vi` with `Runs` set to 100.
  The script presses Use in every picker. `Accepted Count` should be 100 and `Error out` empty.
- **DLL, without LabVIEW:** `powershell -File dotnet\test\Run-All.ps1`, about a minute, 32 and 64 bit. Every line should say PASS; SKIP means that the
  screen was locked.
- **As a user of the library would have it:** `dotnet\test\New-RelocatedProject.ps1 -Folder <new folder>` makes an unrelated project with a build
  specification for an exe.

Not covered by the automatic tests: LabVIEW 2020, picking a color with the eyedropper, several screens or scaling other than this
computer's, a computer without the WebView2 Runtime (only simulated), and how it feels to use.

## If you change something

- **`Load Color Picker DLL.vi` holds the link to the DLL.** LabVIEW otherwise looks for a DLL beside the *top-level* VI, and a program in another
  folder gets error 1386. Saving the VI in LabVIEW keeps the link. If the VI is made again with LabVIEW MCP, check that a caller in another folder works in a newly started LabVIEW. An earlier run in the same
  session hides the error, because the DLL is then already loaded.
- **`Color Picker Example.vi`** has one event setting that LabVIEW MCP writes wrongly (`Discard?` for color boxes). Edit it in LabVIEW, do not generate it again.
- **`Link WebView2 Loader x64.vi` and `... x86.vi`** link to two files with the same name, and LabVIEW can mix them up. Save the x64 one only in 64-bit
  LabVIEW and the x86 one only in 32-bit. Afterwards, build an exe in both: `data\WebView2Loader.dll` should be 195,440 bytes in 64-bit and 155,504 in 32-bit.
  Mass compiling did not mix them up when tested, but VIPM does; `..\package\README.md` says how the package handles it.
- Close LabVIEW before `build.ps1`: it cannot replace a loaded DLL.

The VIs were generated with LabVIEW MCP 4.2.0 in LabVIEW 2026 and saved for LabVIEW 2020.

