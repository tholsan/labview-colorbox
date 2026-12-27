# Gate 1: WebView2 color picker prototype for LabVIEW 2020

Build a small, throwaway-quality but honest prototype that tells us whether a WebView2-based color picker works in practice when called from LabVIEW 2020. Do not build the real picker. The result of this gate is a decision: go, go with changes, or no-go.

## Background

- Button Creator is a LabVIEW app. Today, clicking a color box opens LabVIEW's own picker. We want to replace that popup with a standalone, reusable picker whose UI is HTML/JavaScript.
- Minimum LabVIEW version: 2020. Windows only.
- LabVIEW code may be generated with labview-mcp (https://github.com/Zuehlke/labview-mcp).
- Work in a new, separate folder. Do not modify any existing Button Creator VI, script or style.

## Architecture to test

A small .NET Framework class library, `ColorPickerHost.dll`, owns the picker window. LabVIEW does not host the browser in a .NET container and registers no .NET event callbacks.

- The library runs its own background STA thread with its own message loop, and shows its own window with a WebView2 control in it. All WebView2 calls happen on that thread.
- LabVIEW only calls simple, thread-safe, non-blocking methods and polls for messages.
- The page is loaded from a local folder.

Reasons: WebView2 needs a UI thread with an unblocked message pump, LabVIEW's UI thread is shared with the rest of the program, and the fewer .NET features the LabVIEW side uses, the easier it is to generate and maintain.

### Public API (strings and simple types only)

| Method | Behavior |
|---|---|
| `ColorPickerHost()` | Constructor. Must be cheap and must not throw because the runtime is missing. |
| `void Open(string optionsJson)` | Starts or shows the window. Returns immediately. |
| `string Poll()` | Returns the next message as JSON, or an empty string. Never blocks. |
| `void Close()` | Hides the window and keeps the browser warm. Returns immediately. |
| `void Dispose()` | Shuts everything down. Safe to call twice. |

Options: `{"color":"#0F6CBD","title":"Bakgrund – På","swatchesLabel":"I knappen","swatches":["#E3E7EC","#242424"],"opacity":{"label":"Bakgrundens opacitet","value":100},"x":400,"y":300}`. Everything except `color` is optional. If `opacity` or `swatches` is missing, that part of the UI is hidden.

Messages: `ready`, `change`, `accept`, `cancel`, `error`. Example: `{"type":"change","color":"#1A7F37","opacity":100,"sent":1790000000000}`. Unread `change` messages are merged so that only the latest is kept. `accept`, `cancel` and `error` are never dropped, and no `change` may arrive after them.

### Requirements for the library

- Target .NET Framework 4.6.2, AnyCPU. It must load in both 32-bit and 64-bit LabVIEW 2020. Use the .NET Framework build of the `Microsoft.Web.WebView2` NuGet package, and pin the version.
- Ship `WebView2Loader.dll` for x86 and x64 and select the right one at run time. Never rely on LabVIEW, the project folder or `LabVIEW.exe`'s folder to find dependencies: register an `AssemblyResolve` handler before any WebView2 type is touched.
- Preferred delivery: one single file. Embed the page and the two managed WebView2 assemblies in `ColorPickerHost.dll`, and extract only what must exist on disk (the native loader and, if needed, the page) to a versioned folder under `%LOCALAPPDATA%`. If this turns out to be fragile, ship the files side by side instead and explain why. Tell me about any antivirus or AppLocker concern.
- No LabVIEW-visible type in the public API may come from a WebView2 assembly.
- Set the user data folder explicitly to a folder under `%LOCALAPPDATA%`. The default is next to the executable, which may be read-only.
- Map the page folder to a virtual HTTPS host name (`SetVirtualHostNameToFolderMapping`), because EyeDropper needs a secure context. Block navigation to anything else, new windows, dev tools and the default context menu.
- Never use `Task.Result`, `Task.Wait` or a nested message loop on the WebView2 thread.
- A missing WebView2 Runtime or a missing file gives an `error` message with a readable text, not an exception dialog or a hang.
- Closing the window with X, or pressing Esc, gives `cancel`. Enter gives `accept`.
- If `Poll` has not been called for 5 seconds while the window is visible (for example an aborted VI), hide the window. The background thread must never keep LabVIEW or a built exe alive.
- Keep the window above the calling window. Report which method you chose and any side effects. Keep the window fully on screen, also on a second monitor.
- Try to make the picker window DPI-aware even if the host process is not. If that is not possible, say so.

## Test page

One plain HTML file, no frameworks, no network access. Only what the gate needs:

- a hue slider and a saturation/brightness area, hex field, before/after swatch
- opacity slider and swatches, driven by the options
- Pipette button using `EyeDropper`
- an area where an image pasted with Ctrl+V is shown, with its pixel size (to prove that Win+Shift+S followed by paste works)
- Use and Cancel buttons, UI text in Swedish (this also tests å, ä, ö)

Send at most one `change` per animation frame.

## Steps

1. **Check the environment.** Report Windows version, display scaling, WebView2 Runtime version, installed LabVIEW versions with bitness, available build tools, and labview-mcp's status. If something essential is missing, stop and tell me. Do not install software without asking.
2. **Library, page and test without LabVIEW.** Write a Windows PowerShell 5.1 script that loads the DLL and uses only the public API, the way LabVIEW will. Run it in both 32-bit and 64-bit PowerShell. Automate what can be automated: open/close 20 times, options, message merging, `Dispose` twice, missing runtime (simulated), invalid JSON.
3. **Find out what labview-mcp can do here.** Its README says LabVIEW 2020 or newer, but does not say that it supports .NET nodes, and a forum post from its author mentions LabVIEW 2026 for some features. Read its tool documentation, then try the smallest possible VI: .NET constructor, one invoke node, close reference. Work on copies and commit first, since its write tools overwrite files. Verify that the VI opens and runs in LabVIEW 2020, not only in a newer version. Do not spend more than a few attempts.
4. **LabVIEW test VI.** `Picker Gate Test.vi`:
   - constructor, `Open`, then a loop that calls `Poll` about every 20 ms, parses the JSON, and ends on `accept` or `cancel` or Stop
   - indicators: a color box showing the live color, last message, number of messages, latest and maximum delay in ms (now minus `sent`), and an error text
   - an unrelated counter that keeps running, to show that the LabVIEW UI is not blocked
   - always call `Dispose` and close the .NET reference, also on error
   - if step 3 failed, write `BUILD-VI.md` instead: exact step-by-step instructions, with every node, method, wire and setting, that I can follow by hand in about 15 minutes. That is an acceptable outcome, not a failure of the gate.
5. **Built exe.** Prepare a LabVIEW build specification, or instructions for one. Note which files, if any, have to be added by hand under Always Included.
6. **VIPM package.** Put the wrapper VIs, their `.lvlib` and the DLL in the same source folder, so that VIPM does not move the DLL to an internal dependencies folder. Prepare a minimal package, or instructions for one, that installs under vi.lib. Do not install it without asking. Test instructions: install it, restart LabVIEW, create a new project somewhere else, drop the VI from the palette, run it, then build an exe from that project. Include Microsoft's license text for the WebView2 files.
7. **`GATE-RESULT.md`.** Fill in what you measured yourself. Leave the rows that need a person for me, with a short instruction for each.

## Gate criteria

| # | Test | Pass when | Who |
|---|---|---|---|
| 1 | Loads in LabVIEW 2020 | Window opens without error in the bitness I use | Me |
| 2 | First open | Usable within 2 s | Both |
| 3 | Reopen | Usable within 0.3 s | Both |
| 4 | Drag slider | LabVIEW's color box follows smoothly, delay normally under 50 ms | Me |
| 5 | LabVIEW not blocked | The counter keeps running while dragging | Me |
| 6 | Pipette | Picks the right color outside the window, over another program | Me |
| 7 | Pipette, second monitor | Same as 6 | Me |
| 8 | Scaling 100, 125, 150 % | Sharp enough, right position, right color | Me |
| 9 | Paste | Win+Shift+S, then Ctrl+V shows the image | Me |
| 10 | Keyboard and focus | Typing in the hex field, Enter, Esc and Tab work | Me |
| 11 | Open and close 20 times | No errors, no growing number of `msedgewebview2` processes | Claude Code |
| 12 | Abort the VI while open | Window disappears, LabVIEW can be closed normally | Me |
| 13 | Built exe | Works from a folder where the user cannot write | Me |
| 14 | VIPM package | Works from the palette in a new, unrelated project, with no broken VIs and no files copied by hand | Me |
| 15 | Exe built from that project | Works on a computer without LabVIEW development system or VIPM | Me |

Must pass: 1, 4, 5, 10, 11, 12, 13, 14. Do 14 and 15 last, and only if the rest looks good. If only 6 to 8 fail, the answer can still be go, with a Windows API pipette instead. The time limits are starting points: report the real values even when they pass.

If the own-window approach fails, do not switch to another design on your own. Describe the failure and compare two fallbacks: the same page hosted in a separate small exe, and WebView2 in a LabVIEW .NET container.

## Rules

- Report honestly what you ran and what you did not. Never mark a row as passed without having tested it.
- Do not add features outside this document. OKLCH, color capture with role suggestions and integration with Button Creator come after the gate.
- Keep the code small. Prefer readable over clever.
- Start by proposing a short plan, including anything here that you think is wrong, and wait for my OK.
