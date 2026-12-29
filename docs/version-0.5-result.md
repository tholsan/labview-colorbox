# Version 0.5 result

Tested 2026-12-29 on Windows 11, at 100 % scaling. All clicks in the LabVIEW tests were simulated by posting them to the window.

## What is new

`Init Color Picker.vi`, a click outside means Cancel, scroll wheel and arrow keys, a simple example, and `LICENSE` in the installed library. How it works is
in `..\source\README.md`, and what each VI must do is in `..\source\spec.md`.

## Tests

| Test | Result |
|---|---|
| DLL without LabVIEW, 32 and 64 bit, three times in a row | 160 PASS, 0 FAIL each time |
| Caraya tests in LabVIEW 2026 64-bit | 60 of 60 |
| `Init Color Picker.vi` in LabVIEW 2026 64-bit: one Value Change with the right old and new value after Use, the old color after Cancel, boxes in tabs and clusters, two panels at once, stop and abort | All passed |
| Closing the example's panel with X while it runs, LabVIEW 2026 64-bit | No crash in 50 tries with the full example and 43 with the simple one |
| Package 0.5.0.2 installed, both examples in the editor of a newly started LabVIEW 2025 32-bit | 8 of 8 openings passed |
| An exe of each example, from an unrelated project that uses the installed package, in LabVIEW 2025 32-bit and 2024 64-bit | 16 of 16 openings passed, no browser process left |
| Click to visible picker, in the exe | 9-30 ms, the first time 63-87 ms |
| Uninstall with LabVIEW closed | Nothing left |

## Found on the way

- **LabVIEW can crash when a running VI is closed with X**, if library VIs were saved in the same session. It happened with the example from 0.4.1 too, also with no picker open.
  `Color Picker Example.vi` now handles `Panel Close?`. The simple example does so only from version 0.6; it was closed 43 times without a crash without it.
- **LabVIEW MCP writes a wrong count for controls that have control references on the diagram.** LabVIEW then logs "Could not find space in ReferenceList"
  each time the VI is loaded, and saving the VI again does not help. It is corrected in `Color Picker Example.vi`, but can come back if the VI is generated again.
- **Caraya leaves out a test VI that it cannot load**, and still reports no failures. Check that the number of tests is 60.

## Not tested

- A real mouse click outside the picker in LabVIEW. The DLL tests cover it without LabVIEW.
- Package 0.5 in LabVIEW 2026, and in 2020-2023.
- A computer without LabVIEW, and a second screen.
- `Init Color Picker.vi` for panels in subpanels, and when the WebView2 Runtime is missing.
