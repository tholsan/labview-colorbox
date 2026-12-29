# Version 0.6 result

Tested 2026-12-29 on Windows 11, at 100 % scaling. Clicks in the LabVIEW tests were simulated.

## What is new

`Catch Colors.vi` takes several colors from a picture, and the picker accepts a pasted picture and can capture a part of the screen. How it works is in
`..\source\README.md`, and what each VI must do is in `..\source\spec.md`.

## Tests

| Test | Result |
|---|---|
| DLL without LabVIEW, 32 and 64 bit | 210 PASS, 0 FAIL |
| Pictures with known colors: plain areas, smoothed text on buttons, gradients, transparent parts, a 4K screen | Exactly the right colors for areas, buttons and text. A 4K screen takes about 25 ms |
| Windows' real screen clip, without LabVIEW | An area gave the right colors, and the window was back after 0.1 s. After Esc it took 2.5 s; the waiting time was then shortened to 1 s, which has not been measured with the real screen clip |
| Caraya tests in LabVIEW 2026 64-bit | 81 of 81 |
| `Catch Colors.vi` in LabVIEW 2026 64-bit: with and without names, Esc, X, error in, repeated calls | All passed |
| Package 0.6.0.1 installed, all three examples in the editor of a newly started LabVIEW 2025 32-bit | 11 of 11 openings passed |
| An exe of each example, from an unrelated project that uses the installed package, in LabVIEW 2025 32-bit and 2024 64-bit | 22 of 22 openings passed, no browser process left |

## Found on the way

- **The installed package and the source can be mixed up in the same LabVIEW**, because both have a library named `Color Picker.lvlib`. An older picker may open, or
  a VI is not executable, sometimes even after a restart. The DLL's assembly version now follows the release, which helps when only the source is used. The safe
  way is to uninstall the package before working with the source. `Catch Colors.vi` gives error 5001 if an older DLL answers.
- `Color Picker Simple Example.vi` had no `Panel Close?` case in 0.5, although the notes said so. It has now, and was closed with X 15 times without a crash.

## Not tested

- "Capture area" from inside LabVIEW, and Ctrl+V with a real key press. The pictures were pasted with a simulated event.
- Upgrading from an older package, and package 0.6 in LabVIEW 2026 and in 2020-2023.
- Another scaling than 100 %, and a second screen.
