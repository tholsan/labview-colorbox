# Todo

The picker is in `source\` (see its README). Version 0.7 is the first package named Color Picker Popup.

## Plan

### Publish version 0.7

The package `tholsan_lib_color_picker_popup` 0.7.0.2 is built and tested. Look at the palette by hand, then publish it as a GitHub release.

### Later

- Use the picker in Button Creator, see `button-creator-plan.md`. Waits until this project is finished.
- Save and load palettes. Suggestion: named palettes kept in the picker, and copy and paste as text instead of files.

## Tests by hand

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
- `ColorPickerHost.dll` is not signed and will not be, so strict computers may block it.
- A picker without a DLL of our own was tried and dropped, see "The DLLs" in `..\source\README.md`.
