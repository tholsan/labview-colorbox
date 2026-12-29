# Gate 3 result: delivery

Tested 2026-12-28 on Windows 11 with version 0.4.0. The screen was locked, so all clicks were simulated, at 100 % scaling.

## What changed

Microsoft's WebView2 files now lie beside `ColorPickerHost.dll` instead of inside it. Why, and why the DLL is not compiled on the user's
computer, is in `..\source\README.md` under "The DLLs".

## Tests

| Test | Result |
|---|---|
| DLL without LabVIEW, 32 and 64 bit | 148 PASS, 0 FAIL |
| Caraya tests in LabVIEW 2026 64-bit | 37 of 37 |
| Copy in an unrelated folder: mass compile and build an exe, in LabVIEW 2024 64-bit, 2025 32-bit, 2026 32 and 64-bit | Works. The right four DLLs are included without any setting |
| The exe from each of the four: open the picker, live preview, accept, cancel | All passed (3-5 openings each), no browser process left |
| Click to visible picker in the exe | 7-28 ms, the first time 70-124 ms |
| By hand, by the user, in the exe: the eyedropper and scaling | Works |
| By hand, by the user: the project saved for LabVIEW 2020 | No errors, so nothing newer than 2020 is used. Not yet opened or run in 2020 |

## The LabVIEW crash

LabVIEW 2026 crashes when a project is closed while a VI that uses .NET is running, and the VI's panel is then closed. Run once each with
the same steps, started by a helper VI:

| VI | Uses .NET | LabVIEW |
|---|---|---|
| `Color Picker Example.vi` | yes | crashed |
| NI's `Task Monitor Using .NET Objects.vi` | yes | crashed |
| NI's `Handling Mouse Events.vi` | no | kept running |

It is therefore not caused by the picker. A run started with the Run button has not been tested.

## The VIPM package

Version 0.4.0.1, built with VIPM 2026.3 Community in LabVIEW 2024 64-bit. First for LabVIEW 2024 and later, tested as in the table. Then for LabVIEW 2020
and later, tested the same way in 2024 64-bit and 2025 32-bit, also without remaining errors.

| Test, in LabVIEW 2024 64-bit, 2025 32-bit, 2026 32 and 64-bit | Result |
|---|---|
| Install | Works. In 2024 the first try stopped while LabVIEW was still open from the build; after a restart it worked |
| Build an exe from an unrelated project that uses the installed library | Works, with the right `WebView2Loader.dll` for the bitness |
| The exe: open the picker, accept, cancel | All passed (3 openings each), no browser process left |
| Uninstall with LabVIEW closed | Nothing left. With LabVIEW 2025 open, three DLLs stayed in `vi.lib` |

In LabVIEW 2026 64-bit the installed example and the four palette VIs are executable, and the palette file names the four VIs. The palette has not been
looked at by hand. The first package could not build an exe in 32-bit LabVIEW; `..\package\README.md` says why, and how it was solved.

## Not done

- Installing the package in LabVIEW 2020-2023.
- Running in LabVIEW 2020, a computer without LabVIEW, and a second screen.
