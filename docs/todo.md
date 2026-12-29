# Todo

The picker is in `source\` (see its README). The first decisions are in `instructions\`. Version 0.5 is built as a VIPM package; its tests are in `version-0.5-result.md`.

## Plan

### 1. Version 0.6: color catcher (gate 4)

- Paste a picture, or capture a part of the screen with Win+Shift+S and Ctrl+V. The main colors in it are shown, and the user chooses which to keep.
- In the picker, a pasted picture gives swatches, as a pasted text with color codes already does.
- New VI `Catch Colors.vi` returns the chosen colors. The caller can give names (such as Background, Text) and the user confirms which color gets which name.

### 2. Button Creator (gate 5)

- Use the picker and the catcher there. The code is in another repository, so agree on the changes first.
- Its backlog item 2 says CIE LCH, but the picker uses OKLCH. Decide on one.

### Not decided

- Save and load palettes. `instructions\fargvaljare-beslut.md` left palette files out. Suggestion, after 0.6: named palettes kept in the picker, and copy and paste
  as text instead of files.

## Tests by hand

Version 0.5, in LabVIEW 2026:

- Click outside the picker: on the panel, on the diagram, on another color box, and in another program (which must not close it).
- Scroll wheel and arrow keys in the fields and on the sliders.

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
