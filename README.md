# Color Picker Popup

A modern color picker for LabVIEW, in place of the popup palette of the built-in color box.

![The color picker, with the area to pick in](docs/images/color-picker.png)

## One VI is all you need

Call `Init Color Picker.vi` once when your program starts. Every color box on the panel then opens the picker, also in tab pages and clusters.

![Block diagram: This VI wired to Init Color Picker.vi, followed by your own program](docs/images/simple-example-diagram.png)

- **Works with the color boxes you already have.** No special controls, and nothing to change on the panel.
- **No events to write.** The box changes while the user tries colors. If your program needs to know, it gets an ordinary Value Change event.
- **Nothing to close.** The picker ends when your VI stops.

(Color boxes in arrays keep LabVIEW's own popup.)

## What the user gets

- An area to pick in, or sliders for hue, color strength and lightness
- Hex and RGB fields, and the scroll wheel and arrow keys for fine steps
- An eyedropper for the whole screen
- Colors from a picture: paste one with Ctrl+V, or capture a part of the screen
- The panel's other colors and the recent ones, one click away
- Before and after side by side. Cancel, Esc or a click outside brings the old color back
- English, Swedish, German or French, by default as Windows

![Left: the eyedropper enlarges the pixels under the pointer. Right: the color it took, with before and after](docs/images/eyedropper.png)

![Left: the picker with sliders and opacity. Right: Catch Colors with the colors found in a picture of a button](docs/images/sliders-and-catch-colors.png)

## When you want more

- **`Catch Colors.vi`** (right) takes several colors at once from a picture or a part of the screen. Tell it what you need, such as Background, Text and
  Icon, and it suggests a color for each.
- **`Pick Color.vi`** (left) opens the picker from your own code, with opacity and live preview if you want them.

The library also works in built programs, in 32 and 64-bit LabVIEW.

Status: version 0.7, tested in LabVIEW 2024 (64-bit), 2025 (32-bit) and 2026 (64-bit). The VIs and the VIPM package are saved for LabVIEW 2020
but have not been tested there yet.

## Requirements

- Windows with the Microsoft Edge WebView2 Runtime (included in Windows 11)
- LabVIEW 2020 or later

## Get started

Open `source/Color Picker Dev.lvproj`, run `Examples/Color Picker Simple Example.vi` and click a color box.
`Color Picker Example.vi` also shows opacity and live preview, and `Catch Colors Example.vi` takes several colors from a picture. Uninstall the VIPM
package from that LabVIEW first, see [source/README.md](source/README.md#try-it).

To use the picker in your own project, add `source/Color Picker/Color Picker.lvlib` and call `Init Color Picker.vi` once with a `This VI` reference. See
[source/README.md](source/README.md) for how to call it, how to build the DLL and how to run the tests.

## Folders

| | |
|---|---|
| `source/` | The library, examples, tests and the DLL's source |
| `package/` | Builds the VIPM package. See [its README](package/README.md) |
| `docs/` | What remains to be done, a plan for later, and the pictures above |

## License

Mozilla Public License 2.0, see [LICENSE](LICENSE).

The WebView2 DLLs beside `ColorPickerHost.dll` are Microsoft's and have
[their own license](source/Color%20Picker/WebView2-LICENSE.txt). What each DLL does is described in [source/README.md](source/README.md#the-dlls).
