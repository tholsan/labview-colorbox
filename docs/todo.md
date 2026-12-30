# Todo

The picker is in `source\` (see its README). Version 0.6 was built as a VIPM package, with the old name.

## Plan

### 1. Run the Caraya tests again

The layout of all VIs has been tidied since the last run. It should report 81 tests and 0 failures. Uninstall the package from that LabVIEW first.

### 2. First package named Color Picker Popup

The name is changed in `package\`, but no package has been built since. Raise `Library_Version`, build, uninstall LabVIEW ColorBox, and test as in
`package\README.md`: the palette name, the folder in `vi.lib\tholsan` and the exes. Then publish it as a GitHub release.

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
