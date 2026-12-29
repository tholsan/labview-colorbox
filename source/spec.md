# Color Picker library: specification for the LabVIEW part

The tests in `Tests` take their expected values from here.

Folder: `C:\Development\labview-colorbox\source\Color Picker`. The .NET part is done: `ColorPickerHost.dll` (file version 0.6.0.0,
assembly version 0.6.0.0, which the VIs refer to) lies there.
Built and run in LabVIEW 2026 64-bit; only functions that exist in LabVIEW 2020. Every VI is finally saved as 20.0.
Model for .NET nodes, error handling and style: `Pick Color.vi`.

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

Comes unchanged from the gate 1 prototype.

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

## Init Color Picker.vi (public, the first one on the palette)

The whole job for most users: call it once when the program starts, and every color box on the panel opens this picker instead of LabVIEW's popup. No event code
is needed. Returns at once.

| Terminal | Type | |
|---|---|---|
| VI | VI refnum | required. The VI whose panel has the color boxes, normally a `This VI` reference |
| Color Boxes | array of control refnums | optional. Only these, and the boxes inside a tab control or cluster in the list; empty: every color box control on the panel, also in tab pages and clusters, but not in arrays |
| Options | the typedef | optional. Title, position and opacity in it are not used, see below |
| Error in, Error out | | recommended |

It preloads the browser and starts `Color Box Handler.vi` in the background, one for each call. An invalid VI reference gives LabVIEW's own error. A panel
without color boxes is not an error.

## Color Box Handler.vi (private, reentrant, runs in the background)

- Registers the filter event `Mouse Down?` for the color boxes. Left button on a box that is an enabled control: `Discard?` = TRUE, and the picker
  opens. Indicators, disabled boxes and the right button work as usual.
- The event case only hands the click over and returns, because LabVIEW's user interface waits for a filter event. The picker is polled
  while events are still handled, so the caller's panel is never locked.
- For the clicked box it runs `Edit Color Box.vi`. A click on the same box while its picker is open only closes the picker. A click on another box closes it and opens for that box.
- It ends by itself, and closes an open picker, within a second after the VI has stopped running or left memory. No stop call is needed. It must not
  keep LabVIEW, a project or a built program open.
- Errors in it, such as a missing WebView2 Runtime, are shown once in a dialog with the picker's text, since no caller is there to handle them.

## Edit Color Box.vi (private)

Opens the picker for one color box and waits until the user is done, as `Pick Color.vi` does, with the same messages and the same rule that `Dispose()` always runs.

- Title: the caption, or the label when there is no caption. Position: just below the box. Swatches: the ones in Options, or the present colors of the other boxes.
- While the user tries colors, the box shows them (property `Value`, no event).
- Use: the box gets the color through `Value (Signaling)`, so the program gets an ordinary Value Change event. The box first gets its old
  color back, so that OldVal in the event is right.
- Cancel or error: the box gets exactly the value it had, also a transparent one (above 0xFFFFFF).

## Catch Colors.vi (public; reentrant with shared clones)

Takes several colors at once from a picture: a part of the screen or a pasted image. Blocks its caller until the user is done, like `Pick Color.vi`.

| Terminal | Type | |
|---|---|---|
| Names | array of strings | optional. What the colors are for, such as Background, Icon, Text. Empty: the user chooses any number of colors |
| Options | the typedef | optional. Only title, language and position are used |
| Error in | | recommended |
| Colors | array of U32, 0x00RRGGBB | with names: exactly one for each name, in the same order. Without: the chosen ones, largest area first, then those the user added. Empty when not accepted |
| Accepted | boolean | TRUE when the user pressed Use |
| Error out | | |

1. With an error in: nothing opens, Colors empty, Accepted FALSE, the error passed on.
2. Same loop, error code 5001 and `Dispose()` rule as `Pick Color.vi`. There are no `change` messages.
3. An accepted answer without colors, or with another number than there are names, is error 5001 too, with Accepted FALSE: an older DLL is then loaded.

## Catch Options To JSON.vi (community)

In: `Names`, `Options`, `Error in`. Out: `JSON`, `Error out`. The text of `Picker Options To JSON.vi` with color 0, plus `"mode":"catch"` and `"names":["...",...]`
(always there, `[]` when empty). Names must survive quotes, backslashes and national letters, as in `Picker Options To JSON.vi`.

## Parse Caught Colors.vi (community)

In: `Message` (`{"type":"accept","colors":["#0F6CBD","#FFFFFF"],"sent":1}`), `Error in`. Out: `Colors` (array of U32), `Error out`. In order, upper or lower case.
No `colors` in the message: an empty array and no error.

## Pictures in the picker and the catcher (the DLL's page)

- At most 8 colors, largest area first. Nearly equal colors become one. A plain area gives exactly its own color.
- Mixed colors on smoothed edges, such as around text, are left out. Transparent parts are not counted.
- Suggestions for names: the one that contains "backgr" or "bakgr", otherwise the first, gets the largest area. The others get the colors that differ most
  from it, in order; a color around the whole picture (the panel behind a button) comes last. With too few colors, the last one is used again (icon and text are often equal).
- A capture hides the picker, starts Windows' own screen clip and shows the picker again when a new picture is on the clipboard or the user has stopped it.

## Helpers

`Escape JSON String.vi` and `Fire Live Color.vi` are private. `Picker Options To JSON.vi`, `Parse Picker Message.vi`, `Catch Options To JSON.vi`,
`Parse Caught Colors.vi`, `Get Color Boxes.vi` and `Prepare Box Options.vi` have community
scope, so that `Tests\Color Picker Tests.lvlib` (a friend) can call them.

`Get Color Boxes.vi` finds the boxes for `Init Color Picker.vi`. Indicators are included, since the handler decides at each click. With an error in, both lists are empty.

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
