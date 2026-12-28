# LabVIEW ColorBox

A color picker for LabVIEW that replaces the popup palette of the built-in color box. It has sliders for hue, color
strength and lightness, Hex and RGB fields, an eyedropper for the whole screen, opacity, recent colors and live preview.

Status: works in LabVIEW 2026 64-bit. The VIs are saved for LabVIEW 2020 but have not been tested there yet. There is no
VIPM package yet.

## Requirements

- Windows with the Microsoft Edge WebView2 Runtime (included in Windows 11)
- LabVIEW 2020 or later

## Get started

Open `source/Color Picker Dev.lvproj`, run `Examples/Color Picker Example.vi` and click a color box.

To use the picker in your own project, add `source/Color Picker/Color Picker.lvlib`. See
[source/README.md](source/README.md) for how to call it, how to build the DLL and how to run the tests.

## Folders

| | |
|---|---|
| `source/` | The library, example, tests and the DLL's source |
| `docs/gate1-result.md` | Measurements from the first prototype |
| `prototype-no-dll/` | Parked experiment: the picker without a DLL of our own. See [its README](prototype-no-dll/README.md) |
| `instructions/` | Decisions and plan (partly in Swedish) |
| `docs/todo.md` | What remains to be done |

## License

Mozilla Public License 2.0, see [LICENSE](LICENSE).

`ColorPickerHost.dll` contains Microsoft's WebView2 files, which have
[their own license](source/Color%20Picker/WebView2-LICENSE.txt).
