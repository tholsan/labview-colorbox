# Color Picker library: specification for the LabVIEW part

The tests in `Tests` take their expected values from here.

Folder: `C:\Development\labview-colorbox\source\Color Picker`. The .NET part is done: `ColorPickerHost.dll` (file version 0.3.2.0,
assembly version 0.2.0.0, which the VIs refer to) lies there.
Built and run in LabVIEW 2026 64-bit; only functions that exist in LabVIEW 2020. Every VI is finally saved as 20.0.
Model for .NET nodes, error handling and style: `C:\Development\labview-colorbox\gate1\labview\Picker Gate Test.vi` (do not change gate1).

Conventions: `Error in` / `Error out` are instances of `<vilib>\errclust.llb\Error In 3D.ctl` / `Error Out 3D.ctl`, bottom left and
bottom right of the pane. All text in VIs is English. Every VI and terminal has a description. Text icon through
`Text-Based VI Icon.lvlib:Set Icon.vi` with empty label text. A .NET refnum may only be on a wire, never on a panel.

## Color Picker Options.ctl (strict or plain type definition, cluster)

| Element | Type | Meaning (default) |
|---|---|---|
| Title | string | Window title (empty: the picker's own text) |
| Swatches Label | string | Heading of the caller's own colors, e.g. "In the button" (empty: the picker's own text) |
| Swatches | array of U32 | The caller's own colors, as in a color box (empty: none shown) |
| Opacity Label | string | Name of the opacity slider. Empty: no opacity slider |
| Language | enum U16: Windows, English, Swedish | Language of the picker (Windows) |
| Use Position | boolean | FALSE: the picker opens at the mouse pointer |
| X, Y | I32 | Screen coordinates of the picker's top left corner, used when Use Position is TRUE |

## Picker Options To JSON.vi (community)

In: `Color` U32, `Opacity` DBL, `Options` (the typedef), `Error in`. Out: `JSON` string, `Error out`.
Produces the options text for `ColorPickerHost.Open`:

- `"color":"#RRGGBB"`: the low 24 bits, upper case, always 6 digits. Higher bits are ignored.
- `"title"`, `"swatchesLabel"`: strings. Quotes, backslashes, line breaks and national letters must survive.
- `"swatches":["#RRGGBB",...]`: in order. Values above 0xFFFFFF (LabVIEW's transparent) are left out.
- `"language"`: `""`, `"en"` or `"sv"`.
- `"opacity":{"label":"...","value":n}` ONLY when Opacity Label is not empty; Opacity limited to 0-100.
- `"x":n,"y":n` ONLY when Use Position is TRUE.

The result goes to .NET as an ordinary LabVIEW string (system code page), NOT UTF-8: `å` must reach .NET as `å`.
The decimal point is a point whatever the Windows language.

## Parse Picker Message.vi (community)

Exists (copied from gate 1, tested). Not changed.

## Create Live Color Event.vi (public)

In: `Error in`. Out: `Live Color Event` (user event refnum), `Error out`. Creates the user event that Pick Color.vi can fire.
Event data: a cluster named `Live Color` with `Color` (U32) and `Opacity` (DBL).

## Pick Color.vi (public, the main VI; reentrant with shared clones)

| Terminal | Type | |
|---|---|---|
| Color in | U32 | recommended. Start color as 0x00RRGGBB. Preferably shown as a color box |
| Options | typedef | optional |
| Opacity in | DBL, default 100 | optional |
| Live Color Event | user event refnum, exactly the type Create Live Color Event.vi returns | optional |
| Error in | | recommended |
| Color out | U32 | the chosen color, or `Color in` unchanged when not accepted |
| Opacity out | DBL | the chosen opacity, or `Opacity in` unchanged when not accepted or without slider |
| Accepted | boolean | TRUE when the user chose the color |
| Error out | | |

Behavior:

1. With an error in: nothing opens; Color out = Color in, Opacity out = Opacity in, Accepted FALSE, the error passed on.
2. Picker Options To JSON, constructor `ColorPicker.ColorPickerHost`, `Open(json)`.
3. Loop, 20 ms: `Poll()`, Parse Picker Message. `change`: fire Live Color Event, if it is a valid refnum, with the color and opacity.
   `accept`: end with the new values. `cancel`: end with the start values. `error`: end with the start values and a
   LabVIEW error, code 5001, source: the VI's name and the picker's text. Empty or `ready`: go on. A LabVIEW error also ends the loop.
4. After the loop, fire Live Color Event once more, if valid, with exactly `Color out` and `Opacity out`. So a listener always ends
   on the returned color, also after a cancel. (The picker may drop the last `change` just before accept.)
5. `Dispose()` always, also after an error in the loop, then close the reference. Errors are merged, the first one wins.
6. An unwired or invalid Live Color Event is not an error.

The VI has a normal, never shown panel. It blocks its caller until the user is done, like LabVIEW's own dialogs.

## Preload Color Picker.vi (public)

In: `Error in`. Out: `Error out`. Load Color Picker DLL, constructor, `Preload()`, `Dispose()`, close. Returns at once; the browser starts in the
background and stays ready until the program ends, with no idle time. If the browser cannot start, nothing is reported here: Pick Color.vi does.
Called once at the start of a program. Optional.

## Position Below Control.vi (public)

In: `Control` (reference to a panel control), `Error in`. Out: `X`, `Y` (I32): screen coordinates just below the control, for the options. Works in any pane, scrolled or not, and
for controls in tab pages and clusters. No deprecated properties.

## Helpers

`Escape JSON String.vi` and `Fire Live Color.vi` are private. `Picker Options To JSON.vi` and `Parse Picker Message.vi` have community
scope, so that `Tests\Color Picker Tests.lvlib` (a friend) can call them.

## Color Picker Example.vi (folder `C:\Development\labview-colorbox\source\Examples`)

Shows how to replace the popup of an ordinary color box.

Panel: color boxes `Background`, `Icon`, `Text` (defaults 0x0F6CBD, 0xFFFFFF, 0x242424); a numeric `Background Opacity` (DBL, indicator or
control, 100); an indicator color box `Live Preview`; a boolean `Last Accepted`; a `Stop` button; a short text telling the user to click a color box.

- UI loop with an event structure. For each of the three color boxes the FILTER event `Mouse Down?` is used: `Discard?` = TRUE, so that LabVIEW's own
  popup never opens. Pick Color.vi is called with the box's color, a title such as "Background", Swatches = the three current colors,
  Swatches Label "In this example"; for Background also Opacity Label "Background opacity" and the current opacity. When accepted, the
  box (and the opacity) gets the new value.
- Preload Color Picker.vi runs at the start, before the loops.
- Position: the picker opens just below the clicked box if that is simple with the event data or property nodes, else at the mouse pointer.
- A second loop with its own event structure receives Live Color Event and writes `Live Preview`. Both loops end on Stop, the user
  event is unregistered and destroyed.
