# Color Picker library

A color picker for LabVIEW that replaces the popup of an ordinary color box. The page is HTML in Microsoft's WebView2,
owned by a small .NET DLL. For most programs, one call to one VI is enough.

## Try it

1. If `Color Picker\ColorPickerHost.dll` is missing, close LabVIEW and run
   `powershell -ExecutionPolicy Bypass -File dotnet\build.ps1`. It needs Visual Studio Build Tools and, the first time, internet.
2. Open `Color Picker Dev.lvproj` and run `Examples\Color Picker Simple Example.vi`. Click a color box.

Uninstall the VIPM package from that LabVIEW first. Both have a library named `Color Picker.lvlib`, and LabVIEW can mix VIs and DLLs from the two: a VI is
then not executable, or an older picker opens. If that has happened, uninstall the package, clear the compiled object cache (Tools > Advanced) and restart LabVIEW.

## Use it in a project

Install the VIPM package, or add `Color Picker\Color Picker.lvlib` to the project. The DLLs and the `runtimes` folder must stay in the same folder as
the library. When you build an exe, LabVIEW puts the DLLs in its `data` folder by itself.

### The simple way: Init Color Picker.vi

Call `Init Color Picker.vi` once when your program starts, with a `This VI` reference. That is all. Every color box on the panel, also in tab pages and
clusters, now opens the picker instead of LabVIEW's popup:

- The box changes at once while the user tries colors. Your program gets no events for that.
- After Use, the box gets the color with an ordinary Value Change event. After Cancel it has its old color again.
- The panel is not locked, and nothing needs to be stopped or closed: it ends when your VI stops.

`Color Picker Simple Example.vi` shows it. Two inputs are optional: `Color Boxes`, if only some of the boxes should open the picker, and
`Options`, for example your own colors to choose from. Good to know:

- Color boxes in arrays keep LabVIEW's popup.
- Without your own colors in `Options`, the picker shows the present colors of the panel's other color boxes.
- Use gives a Value Change event also when the color is the same as before.
- **Do not let the user close the panel with X while the VI runs.** Otherwise LabVIEW may keep the VI running without a window, or crash. Either turn off
  "Allow user to close window" in VI Properties > Window Appearance > Customize, as `Color Picker Simple Example.vi` does, or handle `Panel Close?` with
  `Discard?` TRUE and stop your loop there, as `Color Picker Example.vi` does.

### Several colors at once: Catch Colors.vi

Opens a window where the user marks a part of the screen, or pastes a picture with Ctrl+V. It shows the main colors in the picture, and the user chooses.
`Catch Colors Example.vi` shows it.

| Terminal | |
|---|---|
| Names | Optional. What you need colors for, such as Background, Icon, Text. The window suggests a color for each, and the user can change them |
| Colors | U32, 0x00RRGGBB. With names: one for each name, in the same order. Without: the ones the user chose |
| Accepted | TRUE when the user pressed Use |
| Options | Optional. The title, language and position are used |

- The suggestions are guesses: the largest area is taken as the background, and the colors that differ most from it as the others.
- **Capture area** uses Windows' own screen clip, the same as Win+Shift+S. The picture replaces what was on the clipboard.
- The picture stays on the computer and is not saved.

### Your own code: Pick Color.vi

For opacity, a button that opens the picker, or a preview somewhere else than in the box. `Pick Color.vi` opens the picker and returns when the user is
done, like LabVIEW's own dialogs:

| Terminal | |
|---|---|
| Color in, Color out | U32, 0x00RRGGBB. `Color out` is `Color in` unless the user accepted |
| Opacity in, Opacity out | 0-100. Only used when the options have an `Opacity Label` |
| Accepted | TRUE when the user pressed Use or Enter |
| Options | `Color Picker Options.ctl`: title, the caller's own colors with a heading, opacity label, language, position. All may be left empty |
| Live Color Event | Optional. Fires while the user drags, and once more with the returned values, so a preview also goes back after Cancel |

- **Replace a color box's popup:** handle `Mouse Down?` for the box, set `Discard?` to TRUE and call `Pick Color.vi`. `Color Picker Example.vi` does this for `Background`.
- **Quick first opening** (`Init Color Picker.vi` does this for you): call `Preload Color Picker.vi` once when the program starts. It returns at once and starts the browser in the
  background. Without it, the first opening takes up to a second. The browser then stays ready until the program ends.
- **Position:** `Position Below Control.vi` gives the X and Y just below a control, in any pane, tab page or cluster. Without `Use Position` the picker opens at the mouse pointer.
- **Live preview needs a loop of its own.** The loop that calls `Pick Color.vi` waits in it and cannot handle the event. Create the event with
  `Create Live Color Event.vi` and destroy it yourself.
- **One picker at a time.** A call from parallel code takes over the picker; the first call returns as cancelled.
- **Errors:** code 5001 with the picker's own text, for example when the WebView2 Runtime is not installed.
- **`Pick Color.vi` locks your panel while the picker is open**, as with LabVIEW's own dialogs. Clicks on it are handled when the picker has closed.
- **A click outside the picker, in the same program, closes it as Cancel.** Switching to another program does not.
- **Stop your VI before you close its project.** LabVIEW 2026 crashes if a project is closed while a VI that has used .NET is running and the VI's
  panel is closed afterwards. NI's own example `Task Monitor Using .NET Objects.vi` does the same, so the picker cannot prevent it.
- **Paused code:** if nothing asks the picker for 5 s (a breakpoint, for example), it closes and the call returns as cancelled.

## What the user can do in the picker

Pick in an area or with sliders for hue, color strength and lightness; type Hex or RGB; use the eyedropper anywhere on the screen; take one of
the caller's own or the recent colors; paste a color code, a text with several (such as CSS) or a picture, with Ctrl+V; or press the
button with a frame to capture a part of the screen and get its colors. The scroll wheel
and arrow up/down step the control that has focus. In a field they step the digit to the left of the cursor, or the lowest of the selected digits. The sliders use OKLCH, and color
strength is a percentage of what the screen can show, so every position is a real color. English, Swedish, German or French, by default as Windows.

## Files

| | |
|---|---|
| `Color Picker\` | The library, all that a project needs |
| `Examples\Color Picker Simple Example.vi` | One call to `Init Color Picker.vi`, nothing more |
| `Examples\Color Picker Example.vi` | The same for two color boxes, and `Pick Color.vi` with opacity and live preview for the third |
| `Examples\Catch Colors Example.vi` | One button that calls `Catch Colors.vi`, and the colors it returned |
| `Tests\` | Caraya tests, see below |
| `Color Picker Dev.lvproj` | Project for working on the library. Save version 2020 |
| `spec.md` | What each VI must do. The tests take their expected values from here |
| `dotnet\src\` | `ColorPickerHost.cs` (what LabVIEW calls), `PickerWindow.cs`, `ScreenCapture.cs`, `PickerOptions.cs`, `Files.cs`, `picker.html` |
| `dotnet\test\` | Tests of the DLL without LabVIEW, and scripts that press the picker's buttons |

How it fits together: `Pick Color.vi` turns the options into JSON (`Picker Options To JSON.vi`), loads the DLL (`Load Color Picker DLL.vi`),
creates a `ColorPickerHost`, calls `Open`, asks `Poll` every 20 ms and reads the answers (`Parse Picker Message.vi`), and always calls `Dispose`.
`Init Color Picker.vi` starts `Color Box Handler.vi` in the background. It catches the clicks on the color boxes and runs `Edit Color Box.vi`, which does the same as `Pick Color.vi` for one box.
`Catch Colors.vi` uses the same DLL, window and page, with `"mode":"catch"` in the options. The colors are found by the page (`mainColors` in `picker.html`).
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

- **LabVIEW can run WebView2 without a DLL of ours, but slower.** We tried it: the window then shares LabVIEW's user interface thread. It opened in about 250 ms
  instead of 15-24 ms, and it froze whenever LabVIEW was busy. Microsoft's files are needed anyway. The prototype is not maintained, but remains in the history:
  [prototype-no-dll](https://github.com/tholsan/labview-colorbox/tree/66065ce/prototype-no-dll).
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

- **LabVIEW:** run `Tests\Run Color Picker Tests.vi`. It should report 83 tests and 0 failures. Check the number too: Caraya leaves out a test it cannot load, without a failure. A failed test shows the expected and the actual value.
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
- **Answer "Don't Save" for the library's VIs** when LabVIEW 2026 asks on closing, unless you changed them. Saved VIs may otherwise no longer open in LabVIEW 2020.
- **`Link WebView2 Loader x64.vi` and `... x86.vi`** link to two files with the same name, and LabVIEW can mix them up. Save the x64 one only in 64-bit
  LabVIEW and the x86 one only in 32-bit. Afterwards, build an exe in both: `data\WebView2Loader.dll` should be 195,440 bytes in 64-bit and 155,504 in 32-bit.
  Mass compiling did not mix them up when tested, but VIPM does; `..\package\README.md` says how the package handles it.
- **A new language** needs three changes: `TEXTS` in `picker.html`, `Titles` in `PickerOptions.cs`, and last in the list `Language` in `Color Picker Options.ctl` and in
  `language codes` in `Picker Options To JSON.vi`. Never change the order of the list: the programs that use the library have the number saved.
- Close LabVIEW before `build.ps1`: it cannot replace a loaded DLL.
- **Raise `AssemblyVersion` and `AssemblyFileVersion` in `ColorPickerHost.cs` for each release**, build, and then run `powershell -ExecutionPolicy Bypass -File dotnet\Set-AssemblyVersion.ps1` with LabVIEW
  closed. It writes the new version in the VIs that use the DLL. Without that, LabVIEW may use an older, installed DLL. The version must
  keep its number of characters, such as 0.8.0.0.
- **If LabVIEW logs "Could not find space in ReferenceList"** when a VI is loaded, LabVIEW MCP has written a wrong count for a control that has a control
  reference on the diagram. Saving the VI again does not help.

The VIs were generated with LabVIEW MCP 4.2.0 in LabVIEW 2026 and saved for LabVIEW 2020. Test results up to version 0.6 are in the history:
[docs](https://github.com/tholsan/labview-colorbox/tree/66065ce/docs).

