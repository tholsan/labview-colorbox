# Gate 1: WebView2 color picker prototype

A throwaway prototype that answers one question: does a color picker written in HTML work in practice when LabVIEW calls
it? The task is in `..\instructions\webview2-gate-prompt.md`, the answer so far in `GATE-RESULT.md`.

## Try it

1. If `labview\ColorPickerHost.dll` is missing (git does not store it), close LabVIEW and run
   `powershell -ExecutionPolicy Bypass -File build.ps1`. It needs Visual Studio Build Tools and, the first time, internet.
2. Open `labview\Picker Gate Test.vi` in LabVIEW 2026 and run it. The picker opens at the position given in `Options`.
3. Drag, type or use the pipette. End with **Använd**, **Avbryt**, Esc, Enter, the X, or Stop in the VI.

**How to read it:** `Live color` follows the picker. `Max delay (ms)` should normally stay under 50. `Counter` must keep running.
`Result` ends as `accept`, `cancel`, `stopped` or `error`; for `error` see `Error text` and `Error out`.

## Files

| File | What it is |
|---|---|
| `labview\Picker Gate Test.vi` | The test VI: creates the picker, polls it every 20 ms, always disposes it |
| `labview\Parse Picker Message.vi` | Called by it: reads one JSON message |
| `labview\Message Delay.vi` | Called by it: now minus the time in the message |
| `src\ColorPickerHost.cs` | The public class LabVIEW uses, the message queue, embedded files |
| `src\PickerWindow.cs`, `src\PickerOptions.cs` | The window with its browser, and the options |
| `src\picker.html` | The page |
| `build.ps1` | Builds the DLL to `bin\` and copies it to `labview\` |
| `test\Run-All.ps1` | Tests the DLL without LabVIEW, 32 and 64 bit, about 25 s. Every line should say PASS; SKIP is explained |
| `test\Test-Exe.ps1` | Tests `builds\PickerGateTest.exe` from a read-only folder |
| `test\Drive-Picker.ps1`, `test\Watch-LabVIEW.ps1` | Simulated mouse, and a process monitor |
| `exe-test\Picker Gate Exe.lvproj` | Only for building the exe (output in `builds\`). Not the real project |

LabVIEW calls only `Open`, `Poll`, `Close` and `Dispose`. The DLL owns the window on a thread of its own, so LabVIEW never
waits for it. The options and messages are described in the task.

## Covered, and not covered

The DLL tests cover options, message merging, open and close, errors, a missing runtime and the shutdown. **Not covered:** pipette, a
second monitor, scaling, the real clipboard and real keyboard focus, because they need a person; LabVIEW 2020 and 32-bit
LabVIEW, because only 2026 64-bit was run; the VIPM package, which waits for your evaluation.

## How it was made

2026-12-26 with Claude Code and LabVIEW MCP 4.2.0 (pylabview) in LabVIEW 2026 64-bit. The VIs are saved for LabVIEW 2020 with
LabVIEW's own Save for Previous. If you save them from a project without the 2020 setting, they become 2026 files.
JSON fields are read one by one, because LabVIEW gives an error for a field that is missing from the message. WebView2 is
Microsoft's; its license is in `packages\microsoft.web.webview2` and is copied to `bin\` by the build.
