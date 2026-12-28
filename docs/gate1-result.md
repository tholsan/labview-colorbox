# Gate 1 result: WebView2 color picker

The prototype this describes has been removed. It is in the git history: `git show 4fdd115:gate1/README.md`. The task is in
`..\instructions\webview2-gate-prompt.md`.

Measured 2026-12-26 on `PC2023`: Windows 11 Home (build 26300), one monitor 2560 x 1440 at 100 %, WebView2 Runtime
159.0.4402.78, LabVIEW 2026 64-bit (26.3.1f1), WebView2 SDK 1.0.4443.33, LabVIEW MCP 4.2.0.

**Result: go.** The own-window idea works from LabVIEW and from a built exe. The user tested the prototype by hand on
2026-12-27 and reported that all tests were OK. That covers rows 2-13, also where the table says "Not tested" or "You":
the table shows what had been measured before that, with the screen locked. Rows 14 and 15 (VIPM package, clean
computer) were not part of it and move to gate 3.

## Gate table

| # | Test | Status | Measured, or what you do |
|---|---|---|---|
| 1 | Loads in LabVIEW | **Works in 2026 64-bit.** | The VIs are saved for 2020. 2020 itself and 32-bit LabVIEW were not run |
| 2 | First open within 2 s | **Pass by measurement** | 0.38-0.39 s in LabVIEW, 0.3-0.4 s in PowerShell. *You:* does it feel right? |
| 3 | Reopen within 0.3 s | **Pass by measurement** | About 15 ms, at most 31 ms, when the same picker object is kept (Close, then Open). A new object each time, as the test VI does: 0.11 s, at most 0.26 s, in PowerShell; 0.38 s in LabVIEW |
| 4 | Drag slider, delay under 50 ms | Measured: at most 21 ms, 20 ms poll included | *You:* drag in the color area and look at `Live color` and `Max delay (ms)` |
| 5 | LabVIEW not blocked | Measured: `Counter` kept about 100 counts/s during a drag | *You:* watch `Counter` while you drag |
| 6 | Pipette | Not tested | *You:* click Pipett, pick a known color in another program |
| 7 | Pipette, second monitor | Not tested | *You:* the same on the second monitor |
| 8 | Scaling 100, 125, 150 % | Not tested. The window reports itself as per-monitor DPI-aware | *You:* change the scaling in Windows, restart LabVIEW, check sharpness, position and pipette |
| 9 | Paste | Only the page was tested, with a made-up paste event | *You:* Win+Shift+S, then Ctrl+V in the picker. The picture and its size are shown |
| 10 | Keyboard and focus | Typing, Enter and Esc work when sent through the browser's debugging port | *You:* hex field, Tab, Enter, Esc, directly after opening the picker from LabVIEW |
| 11 | Open and close 20 times | **Pass** | 32 and 64 bit: no errors, 6 browser processes all the way, 0 after Dispose. Also 20 runs of the VI in one LabVIEW session: no growth in processes, threads or memory |
| 12 | Abort the VI while open | Aborted from outside: window and browser gone within 1 s, next run worked, LabVIEW closed normally afterwards | *You:* press the abort button in LabVIEW |
| 13 | Built exe, read-only folder | Works here: opened, dragged, accepted, and ended when closed with the picker open | *You:* start `builds\PickerGateTest.exe` from such a folder and look at the values |
| 14 | VIPM package | Not started | Agreed to wait until the rows above are done |
| 15 | Exe from that project, clean computer | Not started | The same |

The mouse in rows 4, 5 and 13 was simulated: a script posted mouse messages to the picker's window.

## Answers the instructions ask for

- **One file:** yes. `ColorPickerHost.dll` (1.1 MB) holds the page, both managed WebView2 assemblies and the native
  loader for x86 and x64. The page and the loader are extracted to `%LOCALAPPDATA%\ColorPickerHost\<version>-<build>`
  and compared byte for byte at every start.
- **Antivirus and AppLocker:** the DLL is unsigned and writes a (Microsoft-signed) DLL to a folder the user can write
  to, then loads it. AppLocker or WDAC rules for DLLs may block that, and some antivirus programs may react. If a customer
  has such rules: sign our DLL and install the loader beside it instead. Not tested against any such product.
- **Above the calling window:** the picker is topmost while LabVIEW (or the exe) is the active program, and moves behind
  the other program when you switch. An owner window on LabVIEW's thread would tie the two threads' input together. Side
  effect: the picker also covers LabVIEW's own dialogs.
- **DPI:** the picker's thread is per-monitor DPI-aware even though the host may not be. x and y are converted from the
  caller's pixels. Seen only at 100 %.
- **No poll for 5 s:** the window hides and the next `Poll` returns `cancel` with `"reason":"no-poll"`. A breakpoint or
  anything else that stops the loop for 5 s therefore also closes the picker.
- **.NET nodes with LabVIEW MCP:** the constructor and invoke nodes were generated and ran at the first attempt.
- **Built exe:** LabVIEW adds `data\ColorPickerHost.dll` by itself. Nothing under Always Included.

## Found and fixed on the way

1. The picker worked only once per LabVIEW session (WebView2 accepts its loader folder once per process).
2. A blocked navigation shut the browser down.
3. A close message other than the X destroyed the window.

## Open points

- **LabVIEW disappeared once**, at about 18:15, when the test VI was started for the first time. No crash dump, no Windows
  event, cause unknown. It has not happened again in about 30 runs. Tell me if you see it.
- Another WebView2 package (`examples\sklein\WebView2`) is installed in this LabVIEW 2026. The DLL is written to coexist
  with it; running both at once was not tested.
- For the real picker: keep one picker object alive between openings. That is the difference between 0.4 s and 15 ms.
- `ready` messages also carry `ms` and `cancel` messages may carry `reason`. Both are additions to the specification.
