# Plan: use the picker in Button Creator

Put off on 2026-12-29 until this project is finished. Not approved yet. The code is in another repository, `labview-button-creator`; it has only been read so far.

## Where the color boxes are

| VI | Color box | Window |
|---|---|---|
| `Button Creator\Button creator.vi` | `Canvas Color` | Main window |
| `Button Creator\Color Cells\UI\Color Cell Popup.vi` | `Color` | Modal popup |
| `Button Creator\Effects\UI\Effect Cell Popup.vi` | `Color` | Modal popup |

All three already have a Value Change event for the box. The color cells on the Colors tab are string indicators and open the first popup.

## Steps

1. Build and test the package, and install it in the LabVIEW that Button Creator is developed in. Button Creator then depends on the package: simpler
   than a copy of the library, but everyone who opens its source must install it.
2. Try the picker on top of a modal window first. That has not been tested.
3. Add one call to `Init Color Picker.vi` in each of the three VIs. Add only the node; do not generate the VIs again, which would lose their layout. The
   events for color and hex should be able to stay as they are. In the popups, wire only `Color` to `Color Boxes`: the other boxes are only shown.
4. Run the Color Cells tests, and click through all three windows.
5. Later, with a plan of its own: a button on the Colors tab that calls `Catch Colors.vi` for background, icon and text. To decide: which of the six
   states get the colors.

Before starting: commit what is in progress in Button Creator, so that these changes can be seen on their own.
