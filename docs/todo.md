# Todo

The picker is in `source\` (see its README). The first decisions are in `instructions\`. Version 0.6 is built as a VIPM package; its tests are in `version-0.6-result.md`.

## Plan

### 1. Button Creator (gate 5)

- Use the picker and the catcher there. The code is in another repository, so agree on the changes first.
- Its backlog item 2 says CIE LCH, but the picker uses OKLCH. Decide on one.

### Not decided

- Save and load palettes. `instructions\fargvaljare-beslut.md` left palette files out. Suggestion: named palettes kept in the picker, and copy and paste
  as text instead of files.

## Tests by hand

Version 0.6, in LabVIEW 2026:

- `Catch Colors Example.vi`: Capture area, and Ctrl+V after Win+Shift+S. Do the suggested colors for Background, Icon and Text suit your own buttons?
- The capture button and Ctrl+V with a picture in the ordinary picker.

On other computers:

- LabVIEW 2020: install the package, look at the palette, run the example.
- The example exe on a computer without LabVIEW and developer tools.
- A second screen, also with another scaling.
- Together with another WebView2 package in the same LabVIEW.

## Known limits, no plan

- The picker lies on top of LabVIEW's own dialogs.
- It closes as cancelled when nothing has asked it for 5 s, for example at a breakpoint.
- Two calls to `Init Color Picker.vi` for the same VI: the later one replaces the earlier for the same boxes.
- Use without a changed color still gives a Value Change event.
- `ColorPickerHost.dll` is not signed, so strict computers may block it.
- Parked: the picker without a DLL of our own, see `..\prototype-no-dll\README.md`.
